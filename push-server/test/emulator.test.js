import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Firestore, Timestamp } from '@google-cloud/firestore';
import { createMockUserToken } from '@firebase/util';
import { deliver } from '../src/delivery.js';
import { listenForPayments, settle } from '../src/settlements.js';

const host = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = 'demo-billsplit';
test('rules and delivery across two accounts', { skip: !host, timeout: 45000 }, async t => {
  assert.match(host, /^127\.0\.0\.1:\d+$/);
  const db = new Firestore({ projectId });
  t.after(() => db.terminate());
  const key = randomUUID();
  const actor = 'actor-' + key;
  const recipient = 'member-' + key;
  const room = db.doc('rooms/' + key);
  const expense = room.collection('expenses').doc('expense');
  const device = db.doc('users/' + recipient + '/devices/phone');
  const event = () => db.collection('roomPushEvents').doc();
  await room.set({ name: 'Flat', memberUids: [actor, recipient] });
  await room.collection('members').doc(actor).set({ displayName: 'Sam' });
  await room.collection('members').doc(recipient).set({ displayName: 'Ava' });
  const base = 'projects/' + projectId + '/databases/(default)/documents';
  function write(ref, values, timestamps = []) {
    const fields = Object.fromEntries(Object.entries(values).map(([k, v]) =>
      [k, typeof v === 'number' ? { integerValue: String(v) } :
        typeof v === 'boolean' ? { booleanValue: v } : { stringValue: v }]));
    return { update: { name: base + '/' + ref.path, fields },
      updateTransforms: timestamps.map(fieldPath => ({ fieldPath, setToServerValue: 'REQUEST_TIME' })) };
  }
  async function commit(uid, writes, expected = 200) {
    const result = await fetch('http://' + host + '/v1/' + base + ':commit', {
      method: 'POST', headers: { 'Content-Type': 'application/json',
        Authorization: 'Bearer ' + createMockUserToken({ sub: uid }, projectId) },
      body: JSON.stringify({ writes }),
    });
    assert.equal(result.status, expected, await result.text());
  }
  function job(ref, type, amountPaise = 12300, actorUid = actor) {
    return write(ref, { type, amountPaise, actorUid, roomId: key, expenseId: expense.id,
      description: type === 'expenseDeleted' ? '' : 'Milk' }, ['createdAt', 'availableAt']);
  }
  const change = ref => write(expense, { amountPaise: 12300, description: 'Milk', activityId: ref.id });
  const phone = write(device, { platform: 'android', token: 'phone' }, ['updatedAt']);
  await commit(actor, [phone], 403);
  await commit(recipient, [phone]);
  await commit(actor, [job(event(), 'expenseAdded')], 403);
  const added = event();
  await commit(actor, [change(added), job(added, 'expenseAdded', 999)], 403);
  await commit(actor, [change(added), job(added, 'expenseAdded', 12300, recipient)], 403);
  assert.equal((await expense.get()).exists, false);
  await commit(actor, [change(added), job(added, 'expenseAdded')]);
  const inbox = db.doc('users/' + recipient + '/notifications/' + added.id);
  await commit(actor, [write(inbox, { read: false })], 403);
  const messages = [];
  const service = { db, send: async m => messages.push(m) };
  const snap = await added.get();
  const now = snap.get('createdAt').toMillis() + 20;
  const results = await Promise.all([deliver(service, snap, now), deliver(service, snap, now)]);
  assert.ok(results.includes('busy'));
  assert.equal(messages.length, 1);
  assert.equal(messages[0].data.recipientUid, recipient);
  assert.equal((await inbox.get()).get('amountPaise'), 12300);
  assert.equal((await db.doc('users/' + actor + '/notifications/' + added.id).get()).exists, false);
  assert.equal((await added.get()).exists, false);
  const read = write(inbox, { read: true });
  read.updateMask = { fieldPaths: ['read'] };
  await commit(actor, [read], 403);
  await commit(recipient, [read]);

  const edited = event();
  await commit(actor, [change(edited), job(edited, 'expenseEdited')]);
  await device.parent.doc('second').set({ token: 'second' });
  const editSnap = await edited.get();
  const when = editSnap.get('createdAt').toMillis() + 10;
  const failure = async m => {
    if (m.token === 'second') throw Object.assign(new Error(), { code: 'unavailable' });
    messages.push(m);
  };
  assert.equal(await deliver({ db, send: failure }, editSnap, when), 'retry');
  const retry = await edited.get();
  assert.equal(await deliver(service, retry, when), 'waiting');
  assert.match(await deliver(service, retry, when + 16000), /complete/);
  assert.deepEqual(messages.map(m => m.token), ['phone', 'phone', 'second']);
  const deleted = event();
  await commit(actor, [job(deleted, 'expenseDeleted')], 403);
  await commit(actor, [{ delete: base + '/' + expense.path }, job(deleted, 'expenseDeleted')]);
  const deletion = await deleted.get();
  const invalid = async () => {
    throw Object.assign(new Error(), { code: 'messaging/registration-token-not-registered' });
  };
  await deliver({ db, send: invalid }, deletion, deletion.get('createdAt').toMillis() + 10);
  assert.equal((await device.get()).exists, false);
  assert.equal((await inbox.get()).get('read'), true);

  // An event can arrive while a new installation is still registering.
  const waiting = event();
  await commit(actor, [change(waiting), job(waiting, 'expenseAdded')]);
  const pending = await waiting.get();
  const created = pending.get('createdAt').toMillis();
  assert.equal(await deliver(service, pending, created), 'retry');
  await commit(recipient, [phone]);
  assert.match(await deliver(service, await waiting.get(), created + 16000), /1 accepted/);
  assert.equal(messages.at(-1).data.notificationId, waiting.id);

  // On a reconnect, expired events create history without a stale tray alert.
  const old = event();
  await commit(actor, [change(old), job(old, 'expenseEdited')]);
  const stale = await old.get();
  const before = messages.length;
  await deliver(service, stale, stale.get('createdAt').toMillis() + 86400001);
  assert.equal(messages.length, before);
  assert.equal((await inbox.parent.doc(old.id).get()).exists, true);

  // Only the receiver can submit a request. No client can forge receipts.
  const other = 'other-' + key;
  await room.update({ memberUids: [actor, recipient, other] });
  await room.collection('members').doc(other).set({ displayName: 'Lee' });
  await expense.set({ amountPaise: 12300, cycleId: '2024-02', payerUid: actor,
    participantUids: [recipient], spentAtMillis: 0 });
  const request = () => db.collection('roomPaymentRequests').doc();
  const payment = id => room.collection('payments').doc(id);
  const values = { roomId: key, cycleId: '2024-02', fromUid: recipient, toUid: actor,
    amountPaise: 2300, expectedPaise: 12300, expectedCount: 0,
    method: 'upi', note: 'Private memo', reversalOf: '' };
  const submit = (ref, changes = {}) => write(ref, { ...values, ...changes }, ['queuedAt']);
  async function readStatus(ref, uid, expected) {
    const response = await fetch('http://' + host + '/v1/' + base + '/' + ref.path, {
      headers: { Authorization: 'Bearer ' + createMockUserToken({ sub: uid }, projectId) },
    });
    assert.equal(response.status, expected);
    if (expected === 200) return (await response.json()).fields.status.stringValue;
  }
  const first = request();
  const duplicate = request();
  await commit(recipient, [submit(first)], 403);
  await commit(actor, [write(payment(first.id), values)], 403);
  await commit(actor, [submit(first, { amountPaise: 12301 })], 403);
  await commit(actor, [submit(first), submit(duplicate)]);
  const outcomes = await Promise.all([settle(db, first), settle(db, duplicate)]);
  assert.deepEqual([...outcomes].sort(), ['changed', 'confirmed']);
  assert.equal(await readStatus(first, actor, 200), outcomes[0]);
  await readStatus(first, recipient, 403);
  const [receipt] = (await room.collection('payments').get()).docs;
  assert.equal(receipt.get('amountPaise'), 2300);
  assert.equal(await settle(db, first), 'handled');
  await commit(actor, [{ delete: base + '/' + receipt.ref.path }], 403);
  const jobRef = db.doc('roomPushEvents/payment-' + receipt.id);
  const receiptEvent = await jobRef.get();
  await deliver(service, receiptEvent, receiptEvent.get('createdAt').toMillis() + 10);
  for (const [uid, type] of [[actor, 'paymentReceived'], [recipient, 'paymentSent'], [other, null]]) {
    const entry = await db.doc('users/' + uid + '/notifications/' + jobRef.id).get();
    assert.equal(entry.exists, type !== null);
    if (type) {
      assert.equal(entry.get('type'), type);
      assert.equal(entry.get('description'), '');
    }
  }
  const over = request();
  await commit(actor, [submit(over, { expectedCount: 1, amountPaise: 12300 })]);
  assert.equal(await settle(db, over), 'changed');
  const reverse = request();
  await commit(actor, [submit(reverse, { expectedCount: 1, reversalOf: receipt.id, note: 'Incorrect entry' })]);
  assert.equal(await settle(db, reverse), 'confirmed');
  assert.equal((await payment(reverse.id).get()).get('reversalOf'), receipt.id);
  const again = request();
  await commit(actor, [submit(again, { expectedCount: 2, reversalOf: receipt.id })]);
  assert.equal(await settle(db, again), 'invalid');
  // Exercise the real queue listener as well as the transaction itself.
  const finalRequest = request();
  const stopListening = listenForPayments(db);
  try {
    await commit(actor, [submit(finalRequest, { amountPaise: 12300, expectedCount: 2 })]);
    for (let i = 0; i < 60; i++) {
      if ((await finalRequest.get()).get('status')) break;
      await new Promise(resolve => setTimeout(resolve, 100));
    }
    assert.equal(await readStatus(finalRequest, actor, 200), 'confirmed');
    assert.equal((await payment(finalRequest.id).get()).get('amountPaise'), 12300);
  } finally {
    stopListening();
  }
  const afterPayments = messages.length;

  // A member who left during a delivery outage no longer receives the event.
  const departed = event();
  await commit(actor, [change(departed), job(departed, 'expenseEdited')]);
  await room.update({ memberUids: [actor] });
  await room.collection('members').doc(recipient).update({ leftAtMillis: Timestamp.now().toMillis() });
  const last = await departed.get();
  await deliver(service, last, last.get('createdAt').toMillis() + 25);
  assert.equal(messages.length, afterPayments);
  assert.equal((await inbox.parent.doc(departed.id).get()).exists, false);
});
