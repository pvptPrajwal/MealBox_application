'use strict';
// Run exclusively against a disposable Firebase Emulator Suite project.
// Phone login and the profile write use the real Firebase client SDK.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase/app');
const {getAuth, connectAuthEmulator, PhoneAuthProvider, signInWithCredential, signOut} = require('firebase/auth');
const {getFirestore, connectFirestoreEmulator, doc, setDoc, getDocFromServer,
  serverTimestamp, terminate} = require('firebase/firestore');
const {identity} = require('../domain');

const projectId = 'demo-mealbox';
const phoneNumber = '+16505550128'; // reserved, fictional NANP number
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST || '';
const dbHost = process.env.FIRESTORE_EMULATOR_HOST || '';
for (const host of [authHost, dbHost]) {
  assert.match(host, /^(?:localhost|127\.0\.0\.1):\d+$/, 'Start both emulators locally first');
}
const authUrl = 'http://' + authHost;
const options = {apiKey:'demo-key', projectId, appId:'1:123:web:test'};

async function challenge() {
  const response = await fetch(authUrl + '/identitytoolkit.googleapis.com/v1/accounts:sendVerificationCode?key=demo-key', {
    method:'POST', redirect:'error', headers:{'Content-Type':'application/json'},
    body:JSON.stringify({phoneNumber})
  });
  assert.equal(response.status, 200);
  const {sessionInfo} = await response.json();
  const messages = await fetch(authUrl + '/emulator/v1/projects/' + projectId + '/verificationCodes',
    {redirect:'error'});
  assert.equal(messages.status, 200);
  const entry = (await messages.json()).verificationCodes.find(
    row => row.phoneNumber === phoneNumber && row.sessionInfo === sessionInfo
  );
  assert.ok(entry && /^\d{6}$/.test(entry.code), 'Missing local verification message');
  return {sessionInfo, code:entry.code};
}

test('Phone Auth emulator rejects an incorrect OTP and then signs in with the valid code',async t=>{
  const app = initializeApp(options,'mealbox-phone');
  const auth = getAuth(app);
  connectAuthEmulator(auth,authUrl,{disableWarnings:true});
  const db = getFirestore(app);
  connectFirestoreEmulator(db,dbHost.split(':')[0],Number(dbHost.split(':')[1]));
  t.after(async()=>{await terminate(db);await deleteApp(app);});

  const {sessionInfo,code} = await challenge();
  const invalid = (code[0] === '1' ? '2' : '1') + code.slice(1);
  await assert.rejects(signInWithCredential(auth,PhoneAuthProvider.credential(sessionInfo,invalid)),
    {code:'auth/invalid-verification-code'});
  assert.equal(auth.currentUser,null);
  const result = await signInWithCredential(auth,PhoneAuthProvider.credential(sessionInfo,code));
  assert.equal(result.user.phoneNumber,phoneNumber);
  const {uid} = result.user;
  const {claims} = await result.user.getIdTokenResult();
  const profile = doc(db,'users',uid);
  await t.test('Authenticated phone claim creates only its own customer profile',async()=>{
    const d={name:'',email:'',phone:phoneNumber,photoUrl:'',role:'customer',address:'',cityId:'',
      isVerified:true,status:'active',createdAt:serverTimestamp(),updatedAt:serverTimestamp(),lastLogin:serverTimestamp()};
    await setDoc(profile,d);
    const data=(await getDocFromServer(profile)).data();
    const actor=identity({uid,token:claims},data);
    assert.equal(actor.uid,uid);
    assert.equal(actor.role,'customer');
    assert.equal(actor.admin,false);
    await assert.rejects(setDoc(doc(db,'users','other-user'),d),{code:'permission-denied'});
  });
  await t.test('Sign-out revokes this client’s access to server-side profile reads',async()=>{
    await signOut(auth);
    await assert.rejects(getDocFromServer(profile),{code:'permission-denied'});
  });
});
