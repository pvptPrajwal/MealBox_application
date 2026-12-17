const {before, after, test} = require('node:test');
const {readFileSync} = require('node:fs');
const {initializeTestEnvironment, assertSucceeds: yes, assertFails: no} = require('@firebase/rules-unit-testing');
const {doc,getDoc,updateDoc,setDoc,serverTimestamp,collection,query,getDocs,where} = require('firebase/firestore');
let env, db, other, cook;
function user(uid,claims={}) {
  return env.authenticatedContext(uid,{phone_number:'+910000000000',firebase:{sign_in_provider:'phone'},...claims}).firestore();
}
before(async () => {
  env = await initializeTestEnvironment({projectId:'demo-mealbox',firestore:{
    rules:readFileSync(__dirname + '/../../firebase/firestore.rules','utf8')}});
  db=user('a'); other=user('b'); cook=user('owner',{role:'provider',providerId:'k'});
  await env.withSecurityRulesDisabled(async ctx => {
    const f=ctx.firestore();
    for (const uid of ['a','b','owner']) await setDoc(doc(f,'users',uid),{status:'active',phone:'+910000000000'});
    await setDoc(doc(f,'orders/o'),{customerId:'a',paid:true,providerId:'k'});
    await setDoc(doc(f,'providers/k'),{publicListing:true,status:'verified'});
    await setDoc(doc(f,'meal_plans/p'),{available:true,providerId:'k'});
  });
});
after(async () => { await env.cleanup(); });
test('phone profile creation binds the token and forbids elevated fields',async () => {
  const me=doc(user('new'),'users/new');
  const d={role:'customer', phone:'+910000000000', status:'active', name:'',email:'',address:'',
    photoUrl:'',cityId:'',isVerified:true,createdAt:serverTimestamp(),updatedAt:serverTimestamp(),lastLogin:serverTimestamp()};
  await no(setDoc(me,{...d,role:'admin'}));
  await no(setDoc(me,{...d,phone:'+911111111111'}));
  await yes(setDoc(me,d));
  await no(updateDoc(me,{role:'provider',updatedAt:serverTimestamp()}));
  await yes(updateDoc(me,{name:'Test',updatedAt:serverTimestamp()}));
});
test('only the customer and assigned kitchen can see this order',async () => {
  await yes(getDoc(doc(db,'orders/o')));
  await yes(getDoc(doc(cook,'orders/o')));
  await no(getDoc(doc(other,'orders/o')));
  await no(getDoc(doc(env.unauthenticatedContext().firestore(),'orders/o')));
  await no(getDocs(collection(db,'orders')));
  await yes(getDocs(query(collection(db,'orders'),where('customerId','==','a'))));
  await yes(getDocs(query(collection(cook,'orders'),where('providerId','==','k'),where('paid','==',true))));
});
test('no direct sensitive writes or cross-account favorites',async () => {
  for (const path of ['orders/o','providers/k','payments/x','subscriptions/s','meal_plans/p','reviews/x','_limits/l']) {
    await no(setDoc(doc(db,path),{customerId:'a',status:'pending',paymentId:''}));
  }
  await no(updateDoc(doc(cook,'orders/o'),{status:'delivered'}));
  await yes(setDoc(doc(db,'users/a/saved/p'),{savedAt:serverTimestamp()}));
  await no(getDoc(doc(other,'users/a/saved/p')));
});
