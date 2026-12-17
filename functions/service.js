'use strict';
const {requireThat: check, fields, text, id, hash, identity, validatePlan, quote, checkMac,
  checkCapture, day, advance} = require('./domain');

// The Admin SDK bypasses Firestore rules. All entry points check the authenticated
// identity, and resource ownership is checked against the stored record.
function marketplace(db, users, now = Date.now) {
  const ref = (collection, key) => db.collection(collection).doc(id(key));
  const read = async (tx, doc) => (await tx.get(doc)).data();
  const notify = (tx, userId, message) => tx.create(db.collection('notifications').doc(),
    {userId, message, isRead:false, createdAt:new Date(now())});

  async function actor(auth, bucket, limit) {
    check(auth?.uid, 'unauthenticated', 'Please sign in again.');
    return db.runTransaction(async tx => {
      const who = identity(auth, await read(tx, ref('users',auth.uid)));
      const rate = ref('_limits', hash(who.uid + ':' + bucket));
      const current = await read(tx, rate);
      const time = now();
      const count = current?.until > time ? current.count + 1 : 1;
      check(count <= limit, 'resource-exhausted', 'Too many requests. Please wait a minute.');
      tx.set(rate, {count, until:count === 1 ? time + 60000 : current.until});
      return who;
    });
  }

  async function begin(who, data, gateway) {
    fields(data,['mealPlanId','address','requestId','expectedPrice']);
    const address = text(data.address, 10, 240);
    const planId = id(data.mealPlanId);
    check(typeof data.requestId === 'string' && /^[a-f0-9]{32}$/.test(data.requestId));
    const key = hash(who.uid + ':' + data.requestId).slice(0,36);
    const doc = ref('orders', key);
    const draft = await db.runTransaction(async tx => {
      const existing = await read(tx,doc);
      if (existing) {
        check(existing.customerId === who.uid && existing.mealPlanId === planId &&
          existing.deliveryAddress === address && existing.amount === data.expectedPrice,
          'already-exists', 'Order details changed. Check your orders.');
        check(existing.paymentMode === gateway.mode && !existing.paid && existing.gatewayOrderId, 'failed-precondition',
          'This checkout has already started. Check your orders.');
        return existing;
      }
      const plan = await read(tx, ref('meal_plans',planId));
      check(plan, 'not-found', 'This meal is no longer available.');
      const kitchen = await read(tx, ref('providers',plan.providerId));
      const price = quote(plan,kitchen);
      check(price.providerId !== who.providerId,'permission-denied','You cannot order from your own kitchen.');
      check(price.amount === data.expectedPrice, 'failed-precondition','The price changed. Refresh the menu.');
      const order = {...price, paymentMode:gateway.mode, customerId:who.uid, mealPlanId:planId, deliveryAddress:address,
        createdAt:new Date(now()), status:'creating', paid:false, paused:false,
        remainingMeals:price.count, paymentId:''};
      tx.create(doc,order);
      return order;
    });
    let gatewayOrderId = draft.gatewayOrderId;
    if (!gatewayOrderId) {
      // Never call a payment provider inside a retryable transaction.
      try {
        gatewayOrderId = await gateway.create(draft.paise,key);
      } catch (err) {
        await doc.update({status:'failed'});
        throw err;
      }
      await db.runTransaction(async tx => {
        tx.create(ref('_gatewayOrders',gatewayOrderId),{orderId:key});
        tx.update(doc,{gatewayOrderId,status:'awaitingPayment'});
      });
    }
    return {key:gateway.key, orderId:key, gatewayOrderId, paise:draft.paise};
  }

  async function capture(key, payment, mode) {
    const doc = ref('orders',key);
    return db.runTransaction(async tx => {
      const order = await read(tx,doc);
      check(order, 'not-found');
      check(order.paymentMode === mode,'failed-precondition');
      checkCapture(order,payment);
      if (order.paid) {
        check(order.paymentId === payment.id, 'already-exists');
        return {paid:true};
      }
      check(order.status === 'awaitingPayment','failed-precondition');
      const stamp = new Date(now());
      const nextDay = day(stamp.getTime()+86400000);
      const common = {customerId:order.customerId, providerId:order.providerId, orderId:key};
      tx.create(ref('payments',payment.id),{...common, gateway:'razorpay', paymentMode:mode,
        gatewayPaymentId:payment.id,
        amount:order.amount,currency:'INR',status:'success',createdAt:stamp});
      tx.update(doc,{paid:true, paymentId:payment.id, status:'pending', nextDay, updatedAt:stamp});
      if (order.count > 1) {
        tx.create(ref('subscriptions',key),{...common, mealPlanId:order.mealPlanId,
          remainingMeals:order.count, status:'active', autoRenew:false, nextDay, createdAt:stamp});
      }
      notify(tx,order.customerId,order.title + ' confirmed. First delivery on ' + nextDay + '.');
      return {paid:true};
    });
  }

  async function verify(who, data, gateway) {
    fields(data,['orderId','paymentId','signature']);
    const key = id(data.orderId);
    const order = (await ref('orders',key).get()).data();
    check(order && order.customerId === who.uid && order.gatewayOrderId,'permission-denied');
    check(order.paymentMode === gateway.mode,'failed-precondition');
    const paymentId = id(data.paymentId);
    checkMac(gateway.secret, order.gatewayOrderId + '|' + paymentId, data.signature);
    const payment = await gateway.payment(paymentId);
    check(payment.id === paymentId, 'failed-precondition');
    return capture(key,payment,gateway.mode);
  }

  async function webhook(raw, signature, secret, gateway) {
    checkMac(secret,raw,signature);
    const event = JSON.parse(raw.toString('utf8'));
    if (event.event !== 'payment.captured') return;
    const payment = event.payload.payment.entity;
    const binding = (await ref('_gatewayOrders',payment.order_id).get()).data();
    if (!binding) return; // Other apps may share this merchant account.
    const record = await gateway.payment(id(payment.id));
    check(record.id === payment.id,'failed-precondition');
    await capture(binding.orderId,record,gateway.mode);
  }

  async function orderAction(who, data) {
    fields(data,['orderId','action','stars','comment']);
    const key = id(data.orderId);
    const doc = ref('orders',key);
    await db.runTransaction(async tx => {
      const order = await read(tx,doc);
      check(order?.paid, 'failed-precondition');
      const own = order.customerId === who.uid;
      const today = day(now());
      const stamp = new Date(now());
      let changes;
      if (data.action === 'review') {
        check(own && order.status === 'delivered' && !order.reviewed,'permission-denied');
        check(Number.isInteger(data.stars) && data.stars >= 1 && data.stars <= 5);
        const kitchen = ref('providers',order.providerId);
        const old = await read(tx,kitchen);
        const total = old.totalReviews + 1;
        tx.create(ref('reviews',key),{providerId:order.providerId, stars:data.stars,
          comment:text(data.comment,0,300),createdAt:stamp});
        tx.update(kitchen,{totalReviews:total, rating:(old.rating * old.totalReviews + data.stars)/total});
        tx.update(doc,{reviewed:true,updatedAt:stamp});
        return;
      }
      if (['pause','resume'].includes(data.action)) {
        check(own && order.count > 1 && order.status === 'pending' &&
          order.paused === (data.action === 'resume'), 'failed-precondition');
        changes = {paused:!order.paused};
        if (order.paused) changes.nextDay = day(now()+86400000);
      } else {
        check(who.providerId === order.providerId && !own,'permission-denied');
        const kitchen = await read(tx,ref('providers',who.providerId));
        check(kitchen?.status === 'verified','permission-denied');
        changes = advance(order,data.action,today);
      }
      const after = {...order,...changes};
      tx.update(doc,{...changes,updatedAt:stamp});
      if (after.count > 1) tx.update(ref('subscriptions',key),{remainingMeals:after.remainingMeals,
        nextDay:after.nextDay, status:after.paused ? 'paused' : after.remainingMeals ? 'active' : 'expired'});
      const label = {pause:'paused',resume:'resumed',outForDelivery:'out for delivery'}[data.action] || data.action;
      notify(tx,order.customerId,order.title + ' • ' + label);
    });
    return {ok:true};
  }

  async function manage(who, data) {
    if (data.action === 'apply') {
      fields(data,['action','businessName','address']);
      check(who.role === 'customer','permission-denied');
      await ref('applications',who.uid).create({businessName:text(data.businessName,2,60),
        address:text(data.address,3,100), status:'pending', createdAt:new Date(now())});
    } else if (data.action === 'approve') {
      fields(data,['action','uid']);
      check(who.admin && who.uid !== data.uid,'permission-denied');
      const application = ref('applications',data.uid);
      const providerId = hash('kitchen:' + data.uid).slice(0,32);
      const owner = await users.getUser(data.uid);
      check(!owner.disabled && owner.phoneNumber && ['customer','provider'].includes(owner.customClaims?.role ?? 'customer')
        && (!owner.customClaims?.providerId || owner.customClaims.providerId === providerId),'failed-precondition');
      await db.runTransaction(async tx => {
        const app = await read(tx,application);
        const account = await read(tx,ref('users',data.uid));
        check(account?.status === 'active' && app && ['pending','provisioning'].includes(app.status),
          'failed-precondition');
        if (app.status === 'pending') {
          tx.create(ref('providers',providerId),{businessName:app.businessName,address:app.address,
            status:'pending',publicListing:false,rating:0,totalReviews:0});
          tx.update(application,{status:'provisioning',providerId});
        }
      });
      // If Auth is unavailable an admin can retry. Pending kitchens cannot trade.
      await users.setCustomUserClaims(data.uid,{...owner.customClaims, role:'provider', providerId});
      await db.runTransaction(async tx => {
        const app = await read(tx,application);
        if (app.status !== 'provisioning') return;
        tx.update(ref('providers',providerId),{status:'verified',isVerified:true,publicListing:true});
        tx.update(application,{status:'approved'});
        notify(tx,data.uid,'Kitchen approved. Sign out and back in to open your dashboard.');
      });
    } else if (data.action === 'publish') {
      fields(data,['action','title','description','price','duration','mealType','image']);
      check(who.providerId, 'permission-denied');
      const plan = validatePlan(data);
      await db.runTransaction(async tx => {
        const kitchen = await read(tx,ref('providers',who.providerId));
        check(kitchen?.status === 'verified','permission-denied');
        tx.create(db.collection('meal_plans').doc(),{...plan,providerId:who.providerId,
          available:true,deliveryIncluded:true,createdAt:new Date(now())});
      });
    } else if (data.action === 'availability') {
      fields(data,['action','mealPlanId','available']);
      check(typeof data.available === 'boolean');
      const doc = ref('meal_plans',data.mealPlanId);
      await db.runTransaction(async tx => {
        const plan = await read(tx,doc);
        check(who.providerId && plan?.providerId === who.providerId,'permission-denied');
        const kitchen = await read(tx,ref('providers',who.providerId));
        check(kitchen?.status === 'verified','permission-denied');
        tx.update(doc,{available:data.available});
      });
    } else check(false);
    return {ok:true};
  }
  return {actor,begin,verify,webhook,manage,orderAction};
}
module.exports = {marketplace};
