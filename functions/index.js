'use strict';
const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getAuth} = require('firebase-admin/auth');
const {onCall, onRequest, HttpsError} = require('firebase-functions/v2/https');
const {defineSecret, defineString} = require('firebase-functions/params');
const {Fault} = require('./domain');
const {marketplace} = require('./service');
const {razorpay} = require('./gateway');

initializeApp();
const service = marketplace(getFirestore(),getAuth());
const key = defineSecret('RAZORPAY_KEY_ID');
const secret = defineSecret('RAZORPAY_KEY_SECRET');
const webhookSecret = defineSecret('RAZORPAY_WEBHOOK_SECRET');
const paymentMode = defineString('RAZORPAY_MODE', {default:'test'});
const gateway = () => razorpay(key.value(),secret.value(),paymentMode.value());
const options = {region:'asia-south1', maxInstances:10, timeoutSeconds:45};

function callable(name, limit, payments = false) {
  return onCall({...options, enforceAppCheck:true, secrets:payments ? [key,secret] : []}, async request => {
    try {
      const who = await service.actor(request.auth,name,limit);
      return await service[name](who, request.data, payments ? gateway() : undefined);
    } catch (err) {
      if (err instanceof Fault) throw new HttpsError(err.code,err.message);
      if (err.code === 6) throw new HttpsError('already-exists','Already submitted.');
      console.error('MealBox operation failed',name,err.name);
      throw new HttpsError('internal','Unable to complete the request. Check your orders before retrying.');
    }
  });
}
exports.startCheckout = callable('begin',6,true);
exports.verifyCheckout = callable('verify',15,true);
exports.updateOrder = callable('orderAction',40);
exports.manageKitchen = callable('manage',20);

exports.razorpayWebhook = onRequest({...options,secrets:[key,secret,webhookSecret]}, async (req,res) => {
  if (req.method !== 'POST') return res.sendStatus(405);
  if (!req.rawBody || req.rawBody.length > 262144) return res.sendStatus(400);
  try {
    await service.webhook(req.rawBody,req.get('x-razorpay-signature'),webhookSecret.value(),gateway());
    res.sendStatus(200);
  } catch (err) {
    res.sendStatus(err instanceof Fault && err.code === 'permission-denied' ? 403 : 500);
  }
});
