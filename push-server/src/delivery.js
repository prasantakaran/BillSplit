import { createHash } from 'node:crypto';
import { Timestamp } from '@google-cloud/firestore';

const DAY = 86_400_000;
const money = new Intl.NumberFormat('en-IN', { style: 'currency', currency: 'INR' });
const short = (value, max) => Array.from(String(value ?? '').trim()).slice(0, max).join('');
const hash = token => createHash('sha256').update(token).digest('hex');
const verbs = {
  expenseAdded: 'added',
  expenseEdited: 'corrected an expense to',
  expenseDeleted: 'deleted an expense of',
  paymentSent: 'confirmed your payment of',
  paymentReceived: 'paid you',
  paymentReversed: 'reversed your payment of',
};

export function messageFor(item, uid, id, token, ttl) {
  const who = short(item.actorName, 64) || 'Someone';
  const title = short(item.roomName, 80) || 'Room activity';
  const amount = money.format(item.amountPaise / 100);
  const detail = item.type === 'expenseDeleted' ? '' : short(item.description, 100);
  const body = item.type === 'receiptReversed'
    ? 'You reversed a payment of ' + amount + ' from ' + who
    : [who, verbs[item.type], amount].join(' ') + (detail ? ' · ' + detail : '');
  return {
    token,
    notification: { title, body },
    android: {
      priority: 'high', ttl,
      notification: {
        channelId: 'room_activity', icon: 'ic_notification', sound: 'default',
        tag: id, priority: 'high', visibility: 'private',
      },
    },
    data: { notificationId: id, recipientUid: uid, roomId: item.roomId, roomName: title },
  };
}

// The same event ID identifies the inbox entry and the Android tray item.
// A retry never overwrites the user's read status.
async function createOnce(ref, item) {
  try {
    await ref.create(item);
  } catch (error) {
    if (error.code !== 6) throw error; // ALREADY_EXISTS
  }
}

async function recipients(db, event) {
  const room = db.collection('rooms').doc(event.roomId);
  const [info, profiles] = await Promise.all([room.get(), room.collection('members').get()]);
  const members = new Set(info.get('memberUids') ?? []);
  const active = profiles.docs.filter(profile =>
    members.has(profile.id) && profile.get('leftAtMillis') == null &&
    profile.createTime.toMillis() <= event.createdAt.toMillis());
  const actor = active.find(profile => profile.id === event.actorUid);
  if (!actor) return [];
  const item = {
    roomId: event.roomId, roomName: short(info.get('name'), 200) || 'Room',
    actorUid: actor.id, actorName: short(actor.get('displayName'), 200) || 'Someone',
    type: event.type, amountPaise: event.amountPaise, description: short(event.description, 2000),
    createdAtMillis: event.createdAt.toMillis(), read: false,
  };
  if (event.type === 'paymentConfirmed' || event.type === 'paymentReversed') {
    const reversed = event.type === 'paymentReversed';
    const payer = active.find(p => p.id === event.payerUid);
    const targets = [{
      uid: actor.id,
      item: { ...item, type: reversed ? 'receiptReversed' : 'paymentReceived',
        actorUid: event.payerUid, actorName: short(payer?.get('displayName'), 200) || 'Former member' },
    }];
    if (payer) targets.push({ uid: payer.id,
      item: { ...item, type: reversed ? 'paymentReversed' : 'paymentSent' } });
    return targets;
  }
  return active.filter(p => p.id !== actor.id).map(p => ({ uid: p.id, item }));
}

const conflict = error => [5, 9].includes(error.code); // NOT_FOUND, FAILED_PRECONDITION

export async function deliver({ db, send }, snapshot, now = Date.now()) {
  const event = snapshot.data();
  if (event.availableAt.toMillis() > now) return 'waiting';
  const ref = snapshot.ref;
  let lease;
  try {
    lease = await ref.update({ availableAt: Timestamp.fromMillis(now + 120000) },
      { lastUpdateTime: snapshot.updateTime });
  } catch (error) {
    if (conflict(error)) return 'busy';
    throw error;
  }

  const precondition = { lastUpdateTime: lease.writeTime };
  const sent = new Set(event.delivered ?? []);
  const attempts = (event.attempts ?? 0) + 1;
  const age = now - event.createdAt.toMillis();
  let retry = false;
  let count = 0;
  try {
    const targets = await recipients(db, event);
    for (const { uid, item } of targets) {
      const user = db.collection('users').doc(uid);
      const entry = user.collection('notifications').doc(ref.id);
      if (!event.inboxCreated) await createOnce(entry, item);
      if (age >= DAY) continue; // Keep history, suppress stale alerts.
      const devices = await user.collection('devices').get();
      if (devices.empty && age < 180000) retry = true;
      for (const device of devices.docs) {
        const token = device.get('token');
        if (typeof token !== 'string' || !token || sent.has(hash(token))) continue;
        try {
          await send(messageFor(item, uid, ref.id, token, Math.min(DAY, DAY - age)));
          sent.add(hash(token));
          count++;
        } catch (error) {
          if (error.code === 'messaging/registration-token-not-registered') {
            try {
              await device.ref.delete({ lastUpdateTime: device.updateTime });
            } catch (race) {
              if (!conflict(race)) throw race;
              retry = true;
            }
          } else {
            console.warn('FCM delivery deferred', error.code ?? 'transport');
            retry = true;
          }
        }
      }
    }
  } catch (error) {
    // The lease expires automatically if Firestore itself is unavailable.
    await ref.update({ delivered: [...sent], attempts,
      availableAt: Timestamp.fromMillis(now + 60000) }, precondition);
    throw error;
  }
  if (retry && age < DAY) {
    const backoff = Math.min(900000, 15000 * 2 ** Math.min(6, attempts - 1));
    await ref.update({ delivered: [...sent], attempts, inboxCreated: true,
      availableAt: Timestamp.fromMillis(now + backoff) }, precondition);
    return 'retry';
  }
  await ref.delete(precondition);
  return 'complete (' + count + ' accepted by FCM)';
}
