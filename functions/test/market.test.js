'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const {marketplace} = require('../service');
const {identity,day,advance,quote,checkCapture} = require('../domain');

const buyer={uid:'buyer',role:'customer'};
const cook={uid:'chef',role:'provider',providerId:'shop'};
const plan={providerId:'shop',title:'Thali',description:'Rice and dal',available:true,
  price:700,image:0,mealType:'veg',duration:'weekly',deliveryIncluded:true};
const shop={businessName:'The Kitchen',status:'verified',publicListing:true,totalReviews:0,rating:0};
const payload={address:'2 College Road',mealPlanId:'p',requestId:'a'.repeat(32),expectedPrice:700};
const digest=bytes=>crypto.createHmac('sha256','unit-test').update(bytes).digest('hex');
const captured={id:'pay_A',order_id:'order_B',amount:70000,status:'captured',captured:true,currency:'INR',amount_refunded:0};
function fixture() {
  let now=Date.parse('2026-12-17T20:00:00Z'), calls=0;
  const rows=new Map([['providers/shop',shop],['meal_plans/p',plan],['users/buyer',{phone:'123',status:'active'}]]);
  const db={
    collection:name=>({doc:(key=crypto.randomUUID())=>{
      const path=name+'/'+key;
      return {path,get:async()=>({data:()=>rows.get(path)}),update:async d=>rows.set(path,{...rows.get(path),...d}),
        create:async d=>{assert(!rows.has(path)); rows.set(path,d);}};
    }}),
    runTransaction:async run=>{
      const writes=[];
      const value=await run({get:doc=>doc.get(),set:(doc,d)=>writes.push(()=>rows.set(doc.path,d)),
        create:(doc,d)=>writes.push(()=>doc.create(d)),update:(doc,d)=>writes.push(()=>doc.update(d))});
      for (const write of writes) await write();
      return value;
    }
  };
  const gateway={mode:'test',key:'test',secret:'unit-test',create:async money=>{
    assert.equal(money,70000); calls++; return 'order_B';
  },payment:async()=>captured};
  const claims={};
  const service=marketplace(db,{getUser:async()=>({phoneNumber:'123'}),
    setCustomUserClaims:async (uid,role)=>{claims[uid]=role;}},()=>now);
  const begin=()=>service.begin(buyer,payload,gateway);
  const proof=orderId=>({orderId,paymentId:'pay_A',signature:digest('order_B|pay_A')});
  const paid=async()=>{const {orderId}=await begin(); await service.verify(buyer,proof(orderId),gateway);return orderId;};
  return {service,rows,gateway,begin,proof,paid,claims,tick:()=>{now+=86400000;},calls:()=>calls};
}
test('phone identity, active accounts and claims only',()=>{
  const auth={uid:'a',token:{firebase:{sign_in_provider:'phone'},phone_number:'123'}};
  const account={phone:'123',status:'active',role:'admin'};
  assert.equal(identity(auth,account).admin,false);
  for (const u of [null,{...account,status:'suspended'},{...account,phone:'456'}]) assert.throws(()=>identity(auth,u));
  assert.throws(()=>identity(null,account));
});
test('rate limit expires and is independent per action',async()=>{
  const f=fixture(), auth={uid:'buyer',token:{firebase:{sign_in_provider:'phone'},phone_number:'123'}};
  await f.service.actor(auth,'begin',1);
  await assert.rejects(f.service.actor(auth,'begin',1),{code:'resource-exhausted'});
  await f.service.actor(auth,'verify',1);
  f.tick(); await f.service.actor(auth,'begin',1);
});
test('invalid, unavailable or unverified menus cannot be priced',()=>{
  for(const diff of [{price:-5},{price:1.2},{available:false},{duration:'other'},{deliveryIncluded:false}]) {
    assert.throws(()=>quote({...plan,...diff},shop));
  }
  assert.throws(()=>quote(plan,{...shop,status:'pending'}));
});
test('price, order id, customer and status are server-owned',async()=>{
  const f=fixture();
  for(const diff of [{expectedPrice:1},{amount:1},{customerId:'other'},{mealPlanId:'x/y'},{status:'paid'},{address:'short'}]){
    await assert.rejects(f.service.begin(buyer,{...payload,...diff},f.gateway));
  }
  assert.equal(f.calls(),0);
});
test('duplicate starts share a gateway order and cannot mutate checkout',async()=>{
  const f=fixture();
  assert.deepEqual(await f.begin(),await f.begin());
  assert.equal(f.calls(),1);
  await assert.rejects(f.service.begin(buyer,{...payload,address:'3 College Road'},f.gateway));
});
test('callback is bound to owner, server order and signature',async()=>{
  const f=fixture(), {orderId}=await f.begin();
  const p=f.proof(orderId);
  await assert.rejects(f.service.verify(cook,p,f.gateway));
  await assert.rejects(f.service.verify(buyer,{...p,signature:digest('order_X|pay_A')},f.gateway));
  await assert.rejects(f.service.verify(buyer,{...p,signature:'x'},f.gateway));
  assert(!f.rows.has('subscriptions/'+orderId));
});
test('capture validation rejects partial, refunded or wrong currency payments',()=>{
  for(const diff of [{amount:1},{status:'authorized'},{currency:'USD'},{order_id:'order_X'},{amount_refunded:2},{captured:false}]){
    assert.throws(()=>checkCapture({gatewayOrderId:'order_B',paise:70000},{...captured,...diff}));
  }
});
test('signed webhook recovers checkout and is idempotent with repeated callbacks',async()=>{
  const f=fixture(), {orderId}=await f.begin();
  const bytes=Buffer.from(JSON.stringify({event:'payment.captured',payload:{payment:{entity:captured}}}));
  await assert.rejects(f.service.webhook(bytes,digest('bad'),'unit-test',f.gateway));
  await f.service.webhook(bytes,digest(bytes),'unit-test',f.gateway);
  await f.service.verify(buyer,f.proof(orderId),f.gateway);
  await f.service.webhook(bytes,digest(bytes),'unit-test',f.gateway);
  assert.equal(f.rows.get('subscriptions/'+orderId).remainingMeals,7);
  assert.equal([...f.rows.keys()].filter(k=>k.startsWith('notifications/')).length,1);
});
test('delivery is restricted to assigned kitchen, calendar and sequence',async()=>{
  const f=fixture(), orderId=await f.paid();
  const run=(user,action)=>f.service.orderAction(user,{action,orderId});
  await assert.rejects(run(cook,'accepted'));
  f.tick();
  await assert.rejects(run(buyer,'accepted'));
  await assert.rejects(run({...cook,providerId:'other'},'accepted'));
  await assert.rejects(run(cook,'delivered'));
  await run(buyer,'pause'); await assert.rejects(run(cook,'accepted'));
  await run(buyer,'resume');f.tick();
  for(const status of ['accepted','preparing','outForDelivery','delivered']) await run(cook,status);
  await assert.rejects(run(cook,'accepted'));
  assert.equal(f.rows.get('subscriptions/'+orderId).remainingMeals,6);
  assert.equal(day(Date.parse('2026-12-17T18:30:00Z')),'2026-12-18');
  assert.throws(()=>advance({paid:false},'accepted','2026-12-17'));
});
test('single meals allow one owner review after delivery and no subscription',async()=>{
  const f=fixture(); f.rows.set('meal_plans/p',{...plan,duration:'daily'});
  const orderId=await f.paid();f.tick();
  const review={orderId,action:'review',stars:5,comment:'Lovely'};
  await assert.rejects(f.service.orderAction(buyer,review));
  for(const action of ['accepted','preparing','outForDelivery','delivered']) await f.service.orderAction(cook,{orderId,action});
  await assert.rejects(f.service.orderAction(cook,review));
  await f.service.orderAction(buyer,review);
  await assert.rejects(f.service.orderAction(buyer,review));
  assert.equal(f.rows.get('providers/shop').rating,5);
  assert(!f.rows.has('subscriptions/'+orderId));
});
test('providers cannot approve themselves, assign roles or edit someone else’s menu',async()=>{
  const f=fixture();
  await f.service.manage(buyer,{action:'apply',businessName:'Lunch Co',address:'CIDCO'});
  const approve={action:'approve',uid:'buyer'};
  await assert.rejects(f.service.manage(buyer,approve));
  await assert.rejects(f.service.manage({...buyer,admin:true},approve));
  await f.service.manage({uid:'staff',admin:true},approve);
  assert.equal(f.claims.buyer.role,'provider');
  await assert.rejects(f.service.manage({uid:'buyer',...f.claims.buyer},{action:'availability',mealPlanId:'p',available:false}));
  await f.service.manage(cook,{action:'availability',mealPlanId:'p',available:false});
  assert(!f.rows.get('meal_plans/p').available);
});

test('declined and cross-environment confirmations cannot unlock meals',async()=>{
  const f=fixture(), {orderId}=await f.begin();
  const proof=f.proof(orderId);
  const other={...f.gateway,mode:'live'};
  await assert.rejects(f.service.begin(buyer,payload,other),{code:'failed-precondition'});
  await assert.rejects(f.service.verify(buyer,proof,other),{code:'failed-precondition'});
  const bytes=Buffer.from(JSON.stringify({event:'payment.captured',payload:{payment:{entity:captured}}}));
  await assert.rejects(f.service.webhook(bytes,digest(bytes),'unit-test',other),{code:'failed-precondition'});
  const declined={...f.gateway,payment:async()=>({...captured,status:'failed',captured:false})};
  await assert.rejects(f.service.verify(buyer,proof,declined),{code:'failed-precondition'});
  assert.equal(f.rows.get('orders/'+orderId).paid,false);
  assert(!f.rows.has('subscriptions/'+orderId));
  assert(!f.rows.has('payments/pay_A'));
  await f.service.verify(buyer,proof,f.gateway);
  assert.equal(f.rows.get('payments/pay_A').paymentMode,'test');
});
