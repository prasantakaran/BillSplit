import test from 'node:test';
import assert from 'node:assert/strict';
import { messageFor } from '../src/delivery.js';
import { listenForPayments, validateRequest } from '../src/settlements.js';

test('the queue starts a single transaction for a repeated request snapshot', async () => {
  let onPage;
  let stopped = false;
  const calls = [];
  const ref = { id: 'receipt' };
  const queue = {
    orderBy(field) { assert.equal(field, 'queuedAt'); return this; },
    limit(count) { assert.equal(count, 20); return this; },
    onSnapshot(handler) { onPage = handler; return () => { stopped = true; }; },
  };
  const db = {
    collection(name) { assert.equal(name, 'roomPaymentRequests'); return queue; },
    runTransaction: handler => handler({
      async get(request) {
        calls.push(request);
        return { data: () => ({ status: 'confirmed' }) };
      },
    }),
  };
  const stop = listenForPayments(db);
  const page = { docChanges: () => [
    { type: 'added', doc: { ref } }, { type: 'removed', doc: { ref: { id: 'old' } } },
  ] };
  onPage(page);
  onPage(page);
  await new Promise(resolve => setImmediate(resolve));
  assert.deepEqual(calls, [ref]);
  stop();
  assert.equal(stopped, true);
});

test('item-level splits, partial payments, closed cycles and incorrect receivers', () => {
  const members = ['a', 'b', 'c'];
  const expenses = [{ payerUid: 'c', participantUids: ['b', 'a'], items: [
    { amountPaise: 901 }, { amountPaise: 100, participantUids: ['b'] },
  ] }];
  const request = { fromUid: 'a', toUid: 'c', amountPaise: 451, expectedCount: 0, expectedPaise: 451 };
  const check = (changes = {}, receipts = [], status = 'open') =>
    validateRequest({ ...request, ...changes }, members, { status }, expenses, receipts);
  assert.equal(check(), null);
  assert.equal(check({ amountPaise: 452 }), 'changed');
  assert.equal(check({ toUid: 'b' }), 'changed');
  assert.equal(check({}, [], 'closed'), 'closed');
  assert.equal(check({ expectedCount: 1, amountPaise: 351, expectedPaise: 351 },
    [{ fromUid: 'a', toUid: 'c', amountPaise: 100 }]), null);
});

const item = { type: 'expenseAdded', roomId: 'flat', roomName: 'Flat',
  actorName: 'Sam', amountPaise: 45000, description: 'Food' };
test('creates a visible, high-priority Android message with account-bound routing', () => {
  const m = messageFor(item, 'recipient', 'event', 'token', 9000);
  assert.equal(m.notification.body, 'Sam added ₹450.00 · Food');
  assert.equal(m.notification.title, 'Flat');
  assert.equal(m.android.notification.channelId, 'room_activity');
  assert.equal(m.android.notification.icon, 'ic_notification');
  assert.equal(m.android.priority, 'high');
  assert.equal(m.android.ttl, 9000);
  assert.equal(m.android.notification.tag, 'event');
  assert.deepEqual(m.data, { recipientUid: 'recipient', notificationId: 'event',
    roomName: 'Flat', roomId: 'flat' });
});
test('edits and deletes use different copy and omit deleted item names', () => {
  const text = type => messageFor({ ...item, type }, 'user', 'id', 'token', 1000).notification.body;
  assert.equal(text('expenseEdited'), 'Sam corrected an expense to ₹450.00 · Food');
  assert.equal(text('expenseDeleted'), 'Sam deleted an expense of ₹450.00');
});
test('limits long Unicode notification content', () => {
  const many = '🧾'.repeat(2000);
  const m = messageFor({ ...item, roomName: many, actorName: many, description: many },
    'user', 'id', 'token', 1000);
  assert.ok(Buffer.byteLength(JSON.stringify(m)) < 4096);
  assert.equal([...m.notification.title].length, 80);
});

test('payment notifications describe the correct side and omit private notes', () => {
  const body = type => messageFor({ ...item, type, description: '' },
    'user', 'payment', 'token', 1000).notification.body;
  assert.equal(body('paymentSent'), 'Sam confirmed your payment of ₹450.00');
  assert.equal(body('paymentReceived'), 'Sam paid you ₹450.00');
  assert.equal(body('paymentReversed'), 'Sam reversed your payment of ₹450.00');
  assert.equal(body('receiptReversed'), 'You reversed a payment of ₹450.00 from Sam');
});
