'use strict';
// Run in a disposable Firebase demo project with the Firestore emulator.
const {test,after} = require('node:test');
const assert = require('node:assert/strict');
const {createHmac} = require('node:crypto');
const {initializeApp,deleteApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {marketplace} = require('../service');
assert.match(process.env.FIRESTORE_EMULATOR_HOST || '',/^(localhost|127\.0\.0\.1):[0-9]+$/);
const app = initializeApp({projectId:'demo-mealbox'});
const db = getFirestore(app);
after(async () => {await db.terminate();await deleteApp(app);});

test('Firestore transactions provision a kitchen, capture once and advance the subscription',async()=>{
  let now=Date.parse('2026-12-01T07:00:00Z');
  let assigned;
  const svc=marketplace(db,{
    getUser:async()=>({phoneNumber:'+910000000000'}),
    setCustomUserClaims:async(uid,claims)=>{assigned={uid,...claims};}
  },()=>now);
  const buyer={uid:'integrationBuyer',role:'customer'};
  const vendor={uid:'integrationKitchen',role:'customer'};
  await db.doc('users/'+vendor.uid).set({status:'active'});
  await svc.manage(vendor,{action:'apply',businessName:'Test kitchen',address:'Example area'});
  await svc.manage({uid:'manager',admin:true},{uid:vendor.uid,action:'approve'});
  await svc.manage(assigned,{action:'publish',title:'Test menu',description:'Rice and dal',
    image:0,price:700,duration:'weekly',mealType:'veg'});
  const plans=await db.collection('meal_plans').where('providerId','==',assigned.providerId).get();
  const gateway={mode:'test',key:'test',secret:'test-fixture',create:async()=>'order_Test',
    payment:async()=>({id:'pay_Test',order_id:'order_Test',currency:'INR',amount:70000,
      captured:true,status:'captured',amount_refunded:0})};
  const {orderId}=await svc.begin(buyer,{address:'12 College Road',requestId:'f'.repeat(32),
    mealPlanId:plans.docs[0].id,expectedPrice:700},gateway);
  const proof={orderId,paymentId:'pay_Test',signature:createHmac('sha256',gateway.secret)
    .update('order_Test|pay_Test').digest('hex')};
  const body=Buffer.from(JSON.stringify({event:'payment.captured',
    payload:{payment:{entity:await gateway.payment()}}}));
  const hookSecret='fixture-only-webhook';
  const signature=createHmac('sha256',hookSecret).update(body).digest('hex');
  await Promise.all([svc.verify(buyer,proof,gateway),svc.webhook(body,signature,hookSecret,gateway)]);
  await svc.verify(buyer,proof,gateway);
  assert.equal((await db.doc('payments/pay_Test').get()).get('paymentMode'),'test');
  const notices=await db.collection('notifications').where('userId','==',buyer.uid).get();
  assert.equal(notices.size,1);
  const subscription=db.doc('subscriptions/'+orderId);
  assert.equal((await subscription.get()).get('remainingMeals'),7);
  now+=86400000;
  for (const action of ['accepted','preparing','outForDelivery','delivered']) {
    await svc.orderAction(assigned,{orderId,action});
  }
  assert.equal((await subscription.get()).get('remainingMeals'),6);
  assert.equal((await db.doc('orders/'+orderId).get()).get('nextDay'),'2026-12-03');
});
