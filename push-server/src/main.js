import { connect } from './firebase.js';
import { deliver } from './delivery.js';
import { listenForPayments } from './settlements.js';

const service = await connect();
const queue = service.db.collection('roomPushEvents').orderBy('availableAt').limit(25);
if (process.argv.includes('--check')) {
  const page = await queue.get();
  console.log('Firestore connected. Pending events on first page:', page.size);
  await service.db.terminate();
} else {
  listen();
  listenForPayments(service.db);
}

// A single ordered listener wakes on a new event or an expiring lease. Idle
// time does not consume a read every few seconds on the Spark plan.
function listen() {
  let timer;
  let pending = [];
  let running = false;
  let closed = false;
  let ready = false;
  async function drain() {
    if (closed || running) return;
    clearTimeout(timer);
    const next = pending[0];
    if (!next) return;
    const wait = next.get('availableAt').toMillis() - Date.now();
    if (wait > 0) {
      timer = setTimeout(drain, Math.min(wait, 900000));
      return;
    }
    running = true;
    pending.shift();
    try {
      const status = await deliver(service, next);
      console.log(new Date().toISOString(), status);
    } catch (error) {
      console.error('Push processing failed', error.code ?? error.name);
      // A failure before claim may leave the snapshot unchanged.
      if (!pending.some(s => s.id === next.id)) pending.push(next);
      timer = setTimeout(drain, 15000);
      return;
    } finally {
      running = false;
    }
    void drain();
  }
  queue.onSnapshot(page => {
    if (!ready) {
      console.log('BillSplit push sender listening');
      ready = true;
    }
    pending = page.docs;
    void drain();
  }, error => {
    closed = true;
    clearTimeout(timer);
    console.error('Reconnecting to Firestore', error.code ?? error.name);
    setTimeout(listen, 30000);
  });
}
