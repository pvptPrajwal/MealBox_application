'use strict';
const {before,after,test} = require('node:test');
const {initializeTestEnvironment,assertSucceeds:yes,assertFails:no} = require('@firebase/rules-unit-testing');
const {readFileSync} = require('node:fs');
const {setDoc,doc} = require('firebase/firestore');
const {ref,uploadBytes,deleteObject,getMetadata} = require('firebase/storage');
let env;
const image = new Uint8Array([255,216,255,217]);
const jpg = {contentType:'image/jpeg'};
const user = (uid,claims={})=>env.authenticatedContext(uid,{
  phone_number:'+910000000000',firebase:{sign_in_provider:'phone'},...claims
}).storage('gs://demo-mealbox.appspot.com');

before(async()=>{
  env=await initializeTestEnvironment({projectId:'demo-mealbox',storage:{
    rules:readFileSync(__dirname+'/../../firebase/storage.rules','utf8')}});
  await env.withSecurityRulesDisabled(async ctx=>{
    const db=ctx.firestore();
    for(const uid of ['alice','bob','inactive']) {
      await setDoc(doc(db,'users',uid),{status:uid==='inactive'?'suspended':'active'});
    }
    await setDoc(doc(db,'providers/store'),{status:'verified'});
  });
});
after(async()=>{await env.cleanup();});

test('profile images are private, size bounded and unavailable to suspended users',async()=>{
  const path='users/alice/profile.jpg';
  const own=ref(user('alice'),path);
  await yes(uploadBytes(own,image,jpg));
  await no(getMetadata(ref(user('bob'),path)));
  await no(uploadBytes(ref(user('bob'),path),image,jpg));
  await no(uploadBytes(own,image,{contentType:'text/plain'}));
  await no(uploadBytes(own,new Uint8Array(5*1024*1024),jpg));
  await no(uploadBytes(ref(user('inactive'),'users/inactive/profile.jpg'),image,jpg));
  await yes(deleteObject(own));
});

test('only verified kitchen claims permit catalog media, verification uploads stay closed',async()=>{
  const path='providers/store/images/dal.jpg';
  const owner=user('alice',{role:'provider',providerId:'store'});
  await yes(uploadBytes(ref(owner,path),image,jpg));
  await no(uploadBytes(ref(user('bob',{providerId:'store'}),path),image,jpg));
  await no(uploadBytes(ref(owner,'providers/store/documents/license.jpg'),image,jpg));
});
