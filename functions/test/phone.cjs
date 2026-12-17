'use strict';
// Disposable Firebase Auth and Firestore emulators only. No live API or SMS.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {identity} = require('../domain');

const projectId = 'demo-mealbox';
const phoneNumber = '+16505550128'; // fictional, reserved NANP number
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST || '';
const dbHost = process.env.FIRESTORE_EMULATOR_HOST || '';
for (const host of [authHost, dbHost]) {
  assert.match(host, /^(?:localhost|127\.0\.0\.1):\d+$/, 'Start both emulators locally first');
}
const authUrl = 'http://' + authHost;
const documents = 'projects/' + projectId + '/databases/(default)/documents';
const dbUrl = 'http://' + dbHost + '/v1/' + documents;

function authPost(method, body) {
  return fetch(authUrl + '/identitytoolkit.googleapis.com/v1/accounts:' + method + '?key=demo-key', {
    method:'POST', redirect:'error', headers:{'Content-Type':'application/json'},
    body:JSON.stringify(body)
  });
}

async function challenge() {
  const response = await authPost('sendVerificationCode',{phoneNumber});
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

function writeProfile(uid, headers) {
  const fields = {isVerified:{booleanValue:true}};
  for (const [name,value] of Object.entries({name:'',email:'',phone:phoneNumber,photoUrl:'',
    role:'customer',address:'',cityId:'',status:'active'})) fields[name] = {stringValue:value};
  const updateTransforms = ['createdAt','updatedAt','lastLogin'].map(
    fieldPath=>({fieldPath,setToServerValue:'REQUEST_TIME'}));
  const update = {name:documents + '/users/' + uid,fields};
  return fetch(dbUrl+':commit',{method:'POST',redirect:'error',headers,
    body:JSON.stringify({writes:[{update,updateTransforms,currentDocument:{exists:false}}]})});
}

test('Phone Auth emulator rejects an incorrect OTP and then signs in with the valid code',async t=>{
  const app = initializeApp({projectId},'mealbox-phone');
  t.after(()=>deleteApp(app));
  const {sessionInfo,code} = await challenge();
  const invalid = (code[0] === '1' ? '2' : '1') + code.slice(1);
  const rejected = await authPost('signInWithPhoneNumber',{sessionInfo,code:invalid});
  assert.equal(rejected.status,400);
  assert.ok(!(await rejected.json()).idToken);
  const response = await authPost('signInWithPhoneNumber',{sessionInfo,code});
  assert.equal(response.status,200);
  const {idToken,localId:uid} = await response.json();
  const claims = await getAuth(app).verifyIdToken(idToken);
  assert.equal(claims.uid,uid);
  assert.equal(claims.phone_number,phoneNumber);
  assert.equal(claims.firebase.sign_in_provider,'phone');

  const headers = {'Content-Type':'application/json',Authorization:'Bearer ' + idToken};
  const profile = dbUrl + '/users/' + uid;
  await t.test('The phone token can create only its own customer profile',async()=>{
    const created = await writeProfile(uid,headers);
    assert.equal(created.status,200);
    const result = await fetch(profile,{headers,redirect:'error'});
    assert.equal(result.status,200);
    const {fields} = await result.json();
    const actor = identity({uid,token:claims},{status:fields.status.stringValue,phone:fields.phone.stringValue});
    assert.equal(actor.uid,uid);
    assert.equal(actor.role,'customer');
    assert.equal(actor.admin,false);
    assert.equal((await writeProfile('other-user',headers)).status,403);
  });
  await t.test('A signed-out client without a token cannot read the profile',async()=>{
    const read = await fetch(profile,{redirect:'error'});
    assert.equal(read.status,403);
  });
});
