'use strict';
const { createHash, createHmac, timingSafeEqual } = require('node:crypto');

class Fault extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
function requireThat(ok, code = 'invalid-argument', message = 'Check the information and try again.') {
  if (!ok) throw new Fault(code, message);
}
function fields(data, keys) {
  requireThat(data && typeof data === 'object' && !Array.isArray(data) &&
    Object.keys(data).every(key => keys.includes(key)));
}
function text(value, min, max) {
  requireThat(typeof value === 'string' && !/[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(value));
  const clean = value.trim();
  requireThat(clean.length >= min && clean.length <= max);
  return clean;
}
function id(value) {
  requireThat(typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value));
  return value;
}
function hash(value) { return createHash('sha256').update(value).digest('hex'); }
function identity(auth, account) {
  requireThat(auth?.uid && auth.token?.phone_number && auth.token?.firebase?.sign_in_provider === 'phone',
    'unauthenticated', 'Sign in with your phone to continue.');
  requireThat(account?.status === 'active' && account.phone === auth.token.phone_number,
    'permission-denied', 'This account is unavailable.');
  const role = auth.token.role ?? 'customer';
  return {uid:id(auth.uid), admin:['admin', 'superAdmin'].includes(role),
    providerId:role === 'provider' ? id(auth.token.providerId) : null, role};
}
const lengths = {daily:1, weekly:7, monthly:30};
function validatePlan(data) {
  requireThat(['veg','non_veg','jain','mixed'].includes(data.mealType));
  requireThat(Object.hasOwn(lengths, data.duration));
  requireThat(Number.isSafeInteger(data.price) && data.price > 0 && data.price <= 100000);
  requireThat(Number.isInteger(data.image) && data.image >= 0 && data.image <= 5);
  return {title:text(data.title, 2, 80), description:text(data.description, 1, 300),
    mealType:data.mealType, duration:data.duration, price:data.price, image:data.image};
}
function quote(plan, kitchen) {
  requireThat(plan?.available === true && plan.deliveryIncluded === true &&
    kitchen?.publicListing === true && kitchen.status === 'verified',
    'failed-precondition', 'This meal is unavailable. Refresh the menu.');
  const valid = validatePlan(plan);
  return {title:valid.title, providerId:id(plan.providerId), businessName:kitchen.businessName,
    duration:valid.duration, count:lengths[valid.duration], image:valid.image,
    amount:valid.price, paise:valid.price * 100};
}
function checkMac(secret, bytes, signature) {
  requireThat(typeof signature === 'string' && /^[a-f0-9]{64}$/.test(signature) &&
    timingSafeEqual(createHmac('sha256', secret).update(bytes).digest(), Buffer.from(signature, 'hex')),
    'permission-denied', 'Payment could not be verified.');
}
function checkCapture(order, payment) {
  requireThat(payment && /^pay_[a-zA-Z0-9]+$/.test(payment.id) &&
    payment.order_id === order.gatewayOrderId && payment.status === 'captured' &&
    payment.captured === true && payment.amount === order.paise && payment.currency === 'INR' &&
    payment.amount_refunded === 0, 'failed-precondition', 'Payment is not confirmed yet.');
}
function day(ms) { return new Date(ms + 19800000).toISOString().slice(0, 10); }
const nextStatus = {pending:'accepted', accepted:'preparing', preparing:'outForDelivery', outForDelivery:'delivered'};
function advance(order, requested, today) {
  requireThat(order.paid === true && !order.paused && order.nextDay <= today &&
    Object.hasOwn(nextStatus, order.status) && nextStatus[order.status] === requested,
    'failed-precondition', 'Refresh the order and check the delivery date.');
  if (requested !== 'delivered') return {status:requested};
  const remainingMeals = order.remainingMeals - 1;
  requireThat(remainingMeals >= 0, 'failed-precondition');
  return {remainingMeals, status:remainingMeals ? 'pending' : 'delivered',
    nextDay:day(Date.parse(today + 'T00:00:00Z') + 86400000), lastDelivered:today};
}
module.exports = {Fault, requireThat, fields, text, id, hash, identity, validatePlan, quote,
  checkMac, checkCapture, day, advance};
