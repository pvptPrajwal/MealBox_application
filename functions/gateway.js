'use strict';
const {requireThat, Fault} = require('./domain');

function razorpay(key, secret) {
  async function request(path, body) {
    const response = await fetch('https://api.razorpay.com/v1/' + path, {
      method:body ? 'POST' : 'GET',
      headers:{Authorization:'Basic ' + Buffer.from(key + ':' + secret).toString('base64'),
        'Content-Type':'application/json'},
      redirect:'error', signal:AbortSignal.timeout(12000),
      body:body ? JSON.stringify(body) : undefined
    });
    if (!response.ok) throw new Fault('unavailable', 'Payment service unavailable. Try again later.');
    return response.json();
  }
  return {
    key, secret,
    async create(paise, receipt) {
      const result = await request('orders', {amount:paise, currency:'INR', receipt});
      requireThat(/^order_[A-Za-z0-9]+$/.test(result.id) && result.amount === paise &&
        result.currency === 'INR', 'unavailable');
      return result.id;
    },
    payment: paymentId => request('payments/' + paymentId)
  };
}
module.exports = {razorpay};
