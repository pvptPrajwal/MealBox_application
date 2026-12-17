'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {razorpay} = require('../gateway');

const key = 'rzp_test_fixture';
const secret = 'dummy-test-value';

test('Razorpay defaults to test mode and rejects live or ambiguous credentials before checkout',()=>{
  assert.equal(razorpay(key,secret).mode, 'test');
  for (const args of [['rzp_live_fixture',secret],['rzp_test_',secret],[key,''],
    [key,secret,'live'],[key,secret,'other'],[null,secret]]) {
    assert.throws(()=>razorpay(...args), {code:'failed-precondition'});
  }
});

test('Razorpay adapter sends INR paise and retrieves the payment from the expected host',async t=>{
  const gateway = razorpay(key,secret);
  const mock = t.mock.method(globalThis,'fetch',async (url,options)=>{
    assert.equal(options.redirect,'error');
    assert.equal(options.headers.Authorization,'Basic ' + Buffer.from(key + ':' + secret).toString('base64'));
    if (options.method === 'POST') {
      assert.equal(url,'https://api.razorpay.com/v1/orders');
      assert.deepEqual(JSON.parse(options.body),{amount:70000,currency:'INR',receipt:'receipt1'});
      return Response.json({id:'order_Fixture',amount:70000,currency:'INR'});
    }
    assert.equal(options.method,'GET');
    assert.equal(url,'https://api.razorpay.com/v1/payments/pay_Fixture');
    return Response.json({id:'pay_Fixture',order_id:'order_Fixture'});
  });
  assert.equal(await gateway.create(70000,'receipt1'),'order_Fixture');
  assert.equal((await gateway.payment('pay_Fixture')).order_id,'order_Fixture');
  assert.equal(mock.mock.callCount(),2);
});

test('Razorpay adapter blocks inconsistent orders and keeps provider errors private',async t=>{
  const gateway = razorpay(key,secret);
  const replies = [Response.json({id:'order_X',amount:70000,currency:'USD'}),
    Response.json({id:'order_X',amount:1,currency:'INR'}),new Response('private detail',{status:401})];
  t.mock.method(globalThis,'fetch',async()=>replies.shift());
  await assert.rejects(gateway.create(70000,'r'),{code:'unavailable'});
  await assert.rejects(gateway.create(70000,'r'),{code:'unavailable'});
  await assert.rejects(gateway.payment('pay_X'),{code:'unavailable',
    message:'Payment service unavailable. Try again later.'});
});
