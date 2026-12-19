// Recalculate from Firestore inside the transaction. The balance displayed by
// the client may be stale, and is never authority to record a payment.
function transfers(members, opening, expenses, payments) {
  const balances = new Map(Object.entries(opening));
  const add = (uid, delta) => balances.set(uid, (balances.get(uid) ?? 0) + delta);
  function split(amount, participants) {
    const sorted = [...participants].sort();
    if (!sorted.length) return;
    const base = Math.trunc(amount / sorted.length);
    const remainder = amount % sorted.length;
    sorted.forEach((uid, i) => add(uid, -base - (i < Math.abs(remainder) ? Math.sign(remainder) : 0)));
  }
  for (const expense of expenses) {
    const participants = expense.participantUids?.length ? expense.participantUids : members;
    const items = expense.items?.length ? expense.items : [expense];
    for (const item of items) {
      add(expense.payerUid, item.amountPaise);
      split(item.amountPaise, item.participantUids?.length ? item.participantUids : participants);
    }
  }
  for (const p of payments) {
    const amount = p.reversalOf ? -p.amountPaise : p.amountPaise;
    add(p.fromUid, amount);
    add(p.toUid, -amount);
  }
  // Same ordering and remainder allocation as RoomSettlementCalculator.
  const positions = [...balances].map(([uid, net]) => ({ uid, net }))
    .sort((a, b) => b.net - a.net || (a.uid < b.uid ? -1 : 1));
  const creditors = positions.filter(p => p.net > 0);
  const debtors = positions.filter(p => p.net < 0);
  let i = 0;
  const result = [];
  for (const debtor of debtors) {
    while (debtor.net < 0 && i < creditors.length) {
      const creditor = creditors[i];
      const amount = Math.min(creditor.net, -debtor.net);
      result.push({ fromUid: debtor.uid, toUid: creditor.uid, amount });
      debtor.net += amount;
      creditor.net -= amount;
      if (!creditor.net) i++;
    }
  }
  return result;
}

export function validateRequest(request, members, cycle, expenses, payments) {
  const { fromUid, toUid, amountPaise, reversalOf } = request;
  if (!members.includes(toUid) || fromUid === toUid) return 'forbidden';
  if (cycle?.status === 'closed') return 'closed';
  if (request.expectedCount !== payments.length) return 'changed';
  if (!Number.isSafeInteger(amountPaise) || amountPaise <= 0) return 'invalid';
  if (reversalOf) {
    const original = payments.find(p => p.id === reversalOf);
    if (!request.note.trim() || !original || original.reversalOf || original.fromUid !== fromUid ||
        original.toUid !== toUid || original.amountPaise !== amountPaise ||
        payments.some(p => p.reversalOf === reversalOf)) return 'invalid';
    return null;
  }
  const due = transfers(members, cycle?.openingBalancesPaise ?? {}, expenses, payments)
    .find(t => t.fromUid === fromUid && t.toUid === toUid);
  if (!due || due.amount !== request.expectedPaise || amountPaise > due.amount) return 'changed';
  return null;
}

export async function settle(db, ref) {
  return db.runTransaction(async tx => {
    const snapshot = await tx.get(ref);
    const r = snapshot.data();
    if (!r?.queuedAt) return 'handled';
    const room = db.collection('rooms').doc(r.roomId);
    const payments = room.collection('payments');
    // Serialize even the first two requests, when the payment query is empty.
    const revision = room.collection('paymentVersions').doc(r.cycleId);
    await tx.get(revision);
    const [info, cycle, profiles, expenses, records] = await Promise.all([
      tx.get(room), tx.get(room.collection('cycles').doc(r.cycleId)),
      tx.get(room.collection('members')),
      tx.get(room.collection('expenses').where('cycleId', '==', r.cycleId)),
      tx.get(payments.where('cycleId', '==', r.cycleId)),
    ]);
    const members = profiles.docs.filter(p => p.get('leftAtMillis') == null).map(p => p.id);
    const rows = records.docs.map(d => ({ ...d.data(), id: d.id }));
    const error = !info.data()?.memberUids?.includes(r.toUid) ? 'forbidden' :
      validateRequest(r, members, cycle.data(), expenses.docs.map(d => d.data()), rows);
    // Replacing the request removes queuedAt and the duplicate private note.
    tx.set(ref, { toUid: r.toUid, status: error ?? 'confirmed' });
    if (error) return error;
    const original = rows.find(p => p.id === r.reversalOf);
    const payment = {
      cycleId: r.cycleId, fromUid: r.fromUid, toUid: r.toUid,
      amountPaise: r.amountPaise, paidAtMillis: r.queuedAt.toMillis(),
      method: original?.method ?? r.method, note: r.note,
      ...(r.reversalOf ? { reversalOf: r.reversalOf } : {}),
    };
    tx.create(payments.doc(ref.id), payment);
    tx.set(revision, { count: rows.length + 1 });
    tx.create(db.collection('roomPushEvents').doc('payment-' + ref.id), {
      roomId: r.roomId, actorUid: r.toUid, payerUid: r.fromUid,
      amountPaise: r.amountPaise, type: r.reversalOf ? 'paymentReversed' : 'paymentConfirmed',
      createdAt: r.queuedAt, availableAt: r.queuedAt,
    });
    return 'confirmed';
  });
}

// A listener costs no periodic polling reads. Transactions protect retries
// and two hosts processing the same request concurrently.
export function listenForPayments(db) {
  const queue = db.collection('roomPaymentRequests').orderBy('queuedAt').limit(20);
  let ready = false;
  const running = new Set();
  const process = async ref => {
    if (running.has(ref.id)) return;
    running.add(ref.id);
    try {
      await settle(db, ref);
    } catch (error) {
      console.error('Payment processing deferred', error.code ?? error.name);
      setTimeout(() => process(ref), 30000);
    } finally {
      running.delete(ref.id);
    }
  };
  return queue.onSnapshot(page => {
    if (!ready) {
      console.log('BillSplit payment verification listening');
      ready = true;
    }
    for (const change of page.docChanges()) {
      if (change.type === 'added') void process(change.doc.ref);
    }
  }, error => {
    console.error('Reconnecting payment listener', error.code ?? error.name);
    setTimeout(() => listenForPayments(db), 30000);
  });
}
