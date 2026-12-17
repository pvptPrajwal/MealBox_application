'use strict';
// Run manually with trusted operator credentials. Never expose this as an HTTP endpoint.
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');

async function grant() {
  const [projectId,uid,confirm] = process.argv.slice(2);
  if (!projectId || !/^[A-Za-z0-9_-]{1,128}$/.test(uid || '') || confirm !== '--grant-admin') {
    throw Error('Usage: node grant-admin.cjs PROJECT_ID VERIFIED_UID --grant-admin');
  }
  initializeApp({projectId});
  const auth = getAuth();
  const user = await auth.getUser(uid);
  const account = (await getFirestore().collection('users').doc(uid).get()).data();
  if (user.disabled || !user.phoneNumber || account?.phone !== user.phoneNumber ||
      account.status !== 'active' || user.customClaims?.providerId ||
      !['customer','admin'].includes(user.customClaims?.role ?? 'customer')) {
    throw Error('Expected an active, verified phone account without a kitchen or other staff role.');
  }
  await auth.setCustomUserClaims(uid,{...user.customClaims,role:'admin'});
  console.log('Admin granted. Sign out and sign back in to refresh the token.');
}
grant().catch(err=>{console.error(err.message);process.exitCode=1;});
