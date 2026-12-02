// End-to-end API test on a local SQLite copy of D1. Run: bash server/test/test.sh
import { DatabaseSync } from 'node:sqlite';
import assert from 'node:assert/strict';
import { handle } from '../.build/app.js';

const sql = new DatabaseSync(':memory:');
function stmt(q, args = []) {
  return {
    bind: (...a) => stmt(q, a),
    first: async () => sql.prepare(q).get(...args) ?? null,
    all: async () => ({ results: sql.prepare(q).all(...args), success: true, meta: {} }),
    run: async () => { const r = sql.prepare(q).run(...args); return { results: [], success: true, meta: { changes: Number(r.changes) } }; },
    _exec: () => sql.prepare(q).run(...args),
  };
}
const DB = {
  prepare: (q) => stmt(q),
  batch: async (list) => { sql.exec('BEGIN'); try { for (const s of list) s._exec(); sql.exec('COMMIT'); } catch (e) { sql.exec('ROLLBACK'); throw e; } return []; },
};
const env = { DB, JWT_SECRET: 'test-secret-1234567890', DEV_LOGIN: '1', ADMIN_EMAILS: 'admin@x.com' };

async function call(method, path, token, body, admin = false) {
  const headers = { 'content-type': 'application/json' };
  if (token) headers.authorization = 'Bearer ' + token;
  if (admin) headers['x-hh-client'] = 'admin';
  const res = await handle(new Request('https://t.dev/api' + path, { method, headers, body: body ? JSON.stringify(body) : undefined }), env);
  const ct = res.headers.get('content-type') || '';
  const data = ct.includes('json') ? await res.json() : await res.text();
  return { status: res.status, data };
}
const ok = async (...a) => { const r = await call(...a); if (r.status !== 200) throw new Error(`${a[0]} ${a[1]} -> ${r.status} ${JSON.stringify(r.data)}`); return r.data; };
const fail = async (code, ...a) => { const r = await call(...a); assert.equal(r.status, code, `${a[0]} ${a[1]} expected ${code} got ${r.status} ${JSON.stringify(r.data)}`); return r.data; };

const today = new Date(Date.now() + 330 * 60000).toISOString().slice(0, 10);
const plus = (n) => { const d = new Date(today + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); };
// a tiny valid PNG
const PNG = Buffer.from('89504E470D0A1A0A0000000D4948445200000001000000010806000000' + '1F15C4890000000D49444154789C6360000002000154A24F5D0000000049454E44AE426082'.repeat(3), 'hex').toString('base64');

// pages
let r = await call('GET', '/../privacy'); // not api
const page = await handle(new Request('https://t.dev/privacy'), env);
assert.equal(page.status, 200);
assert.match(await page.text(), /Suraj Kumar Thakur/);

// login
const A = await ok('POST', '/auth/google', null, { idToken: 'dev:a:amit@x.com:Amit Kumar' });
const B = await ok('POST', '/auth/google', null, { idToken: 'dev:b:rahul@x.com:Rahul Verma' });
const W = await ok('POST', '/auth/google', null, { idToken: 'dev:w:priya@x.com:Priya S' });
assert.equal(A.user.profileComplete, false);
await fail(403, 'POST', '/auth/google', null, { idToken: 'dev:b:rahul@x.com:Rahul' }, true); // not admin
const ADM = await ok('POST', '/auth/google', null, { idToken: 'dev:z:admin@x.com:Admin' }, true);

// profiles
await fail(400, 'PUT', '/me', A.token, { dob: plus(-365 * 10) });
await ok('PUT', '/me', A.token, { name: 'Amit Kumar', phone: '+91 98765 43210', gender: 'male', dob: '1990-01-01' });
await ok('PUT', '/me', B.token, { name: 'Rahul Verma', phone: '9876500000', gender: 'male', dob: '1996-08-14', emergency: [{ name: 'Mummy', phone: '9811111111' }] });
await ok('PUT', '/me', W.token, { name: 'Priya S', phone: '9812345678', gender: 'female', dob: '1995-03-03' });
const me = await ok('GET', '/me', B.token);
assert.equal(me.user.profileComplete, true);
await ok('PUT', '/me/photo', A.token, { base64: PNG });

// driver verification
await fail(403, 'POST', '/rides', A.token, {});
await fail(400, 'POST', '/driver/submit', A.token, { consent: true, aadhaarLast4: '4821', pan: 'ABCDE1234F', dlNumber: 'UP32 2015 0012345', carModel: 'Swift Dzire', carColor: 'White', carNumber: 'UP32 AB 4242' });
for (const k of ['aadhaar_front', 'aadhaar_back', 'pan', 'dl_front', 'dl_back']) await ok('PUT', '/driver/files/' + k, A.token, { base64: PNG });
await fail(400, 'POST', '/driver/submit', A.token, { consent: true, aadhaarLast4: '4821', pan: 'BAD', dlNumber: 'UP32 2015 0012345', carModel: 'Swift', carColor: 'White', carNumber: 'UP32 AB 4242' });
await ok('POST', '/driver/submit', A.token, { consent: true, aadhaarLast4: '4821', pan: 'abcde1234f', dlNumber: 'UP32 2015 0012345', carModel: 'Swift Dzire', carColor: 'White', carNumber: 'up32 ab 4242' });
const stats = await ok('GET', '/admin/stats', ADM.token);
assert.equal(stats.pendingDrivers, 1);
await fail(403, 'GET', '/admin/stats', B.token);
const dl = await ok('GET', '/admin/drivers', ADM.token);
const dd = await ok('GET', '/admin/drivers/' + dl.drivers[0].id, ADM.token);
assert.equal(dd.docs.pan, 'ABCDE1234F');
const docUrl = dd.files.pan.replace('/api', '');
const f1 = await call('GET', docUrl, ADM.token);
assert.equal(f1.status, 200);
await fail(403, 'GET', docUrl, B.token);
await ok('POST', `/admin/drivers/${A.user.id}/approve`, ADM.token);

// rides
const ride = await ok('POST', '/rides', A.token, { kind: 'city', fromName: 'Charbagh, Lucknow, Uttar Pradesh', fromCity: 'Lucknow', toName: 'Rawatpur, Kanpur', toCity: 'Kanpur', date: plus(1), time: '07:30', seats: 2, price: 220, instant: true, noSmoking: true, ac: true });
const commute = await ok('POST', '/rides', A.token, { kind: 'commute', fromName: 'Gomti Nagar, Lucknow', fromCity: 'Lucknow', toName: 'Hazratganj, Lucknow', toCity: 'Lucknow', days: '1111111', time: '09:00', returnTime: '18:30', seats: 3, price: 60, instant: false });
assert.equal(commute.ids.length, 2);
await fail(400, 'POST', '/rides', A.token, { kind: 'city', fromName: 'X', toName: 'Y', fromCity: 'Lucknow', toCity: 'Kanpur', date: plus(1), time: '07:30', seats: 2, price: 100, ladiesOnly: true });

let s = await ok('GET', `/rides/search?from=lucknow&to=Kanpur&date=${plus(1)}`, B.token);
assert.equal(s.rides.length, 1);
assert.equal(s.rides[0].seatsLeft, 2);
s = await ok('GET', `/rides/search?from=Lucknow&to=Kanpur&date=${plus(1)}`, A.token);
assert.equal(s.rides.length, 0, 'own rides hidden');
s = await ok('GET', `/rides/search?from=Lucknow&to=Lucknow&date=${plus(2)}&kind=commute`, B.token);
assert.equal(s.rides.length, 2);

// booking (instant)
const bk = await ok('POST', `/rides/${ride.ids[0]}/book`, B.token, { date: plus(1), seats: 1 });
assert.equal(bk.booking.status, 'confirmed');
await fail(400, 'POST', `/rides/${ride.ids[0]}/book`, B.token, { date: plus(1), seats: 1 });
await fail(400, 'POST', `/rides/${ride.ids[0]}/book`, W.token, { date: plus(1), seats: 2 });
const det = await ok('GET', `/rides/${ride.ids[0]}?date=${plus(1)}`, B.token);
assert.equal(det.driver.phone, '9876543210');
assert.equal(det.car.number, 'UP32 AB 4242');
const det2 = await ok('GET', `/rides/${ride.ids[0]}?date=${plus(1)}`, W.token);
assert.equal(det2.driver.phone, null);
assert.equal(det2.car.number, 'UP32 ••• 42');
assert.equal(det2.ride.seatsLeft, 1);

// request booking on commute
const rq = await ok('POST', `/rides/${commute.ids[0]}/book`, W.token, { date: plus(3), seats: 1 });
assert.equal(rq.booking.status, 'pending');
let trips = await ok('GET', '/trips', A.token);
assert.ok(trips.upcoming.some((t) => t.role === 'driver' && t.bookings.some((b) => b.status === 'pending')));
await ok('POST', `/bookings/${rq.booking.id}/accept`, A.token);
await fail(403, 'POST', `/bookings/${rq.booking.id}/accept`, B.token);

// chat
await ok('POST', `/bookings/${bk.booking.id}/messages`, B.token, { text: 'Hi Amit ji' });
await ok('POST', `/bookings/${bk.booking.id}/messages`, A.token, { text: 'Hello! Gate 2 at 7:25' });
const msgs = await ok('GET', `/bookings/${bk.booking.id}/messages`, B.token);
assert.equal(msgs.messages.length, 2);
assert.equal(msgs.messages[0].mine, true);
await fail(403, 'GET', `/bookings/${bk.booking.id}/messages`, W.token);
const notes = await ok('GET', '/notifications', A.token);
assert.ok(notes.notifications.length >= 2);

// rate before ride -> refused
await fail(400, 'POST', `/bookings/${bk.booking.id}/rate`, B.token, { stars: 5 });
// move the booking to the past and rate
sql.prepare('UPDATE bookings SET trip_date=? WHERE id=?').run(plus(-1), bk.booking.id);
sql.prepare('UPDATE rides SET date=? WHERE id=?').run(plus(-1), ride.ids[0]);
await ok('POST', `/bookings/${bk.booking.id}/rate`, B.token, { stars: 5, tags: ['On time'], comment: 'Great' });
await fail(400, 'POST', `/bookings/${bk.booking.id}/rate`, B.token, { stars: 4 });
const prof = await ok('GET', `/users/${A.user.id}`, B.token);
assert.equal(prof.user.rating, 5);
assert.equal(prof.ridesGiven, 1);
const earn = await ok('GET', `/earnings?month=${plus(-1).slice(0, 7)}`, A.token);
assert.equal(earn.total, 220);
trips = await ok('GET', '/trips', B.token);
assert.ok(trips.past.some((t) => t.booking?.id === bk.booking.id));

// cancel, report, support, places
await ok('POST', `/bookings/${rq.booking.id}/cancel`, W.token);
await ok('POST', '/reports', W.token, { againstId: A.user.id, reason: 'Rude behaviour' });
assert.equal((await ok('GET', '/admin/reports', ADM.token)).reports.length, 1);
await ok('POST', '/support', B.token, { text: 'How do I change my car?' });
const th = await ok('GET', '/admin/support', ADM.token);
assert.equal(th.threads[0].unread, 1);
await ok('POST', `/admin/support/${B.user.id}`, ADM.token, { text: 'Go to Profile' });
assert.equal((await ok('GET', '/support', B.token)).messages.length, 2);
const pl = await ok('GET', '/places?q=luck', B.token);
assert.equal(pl.places[0].city, 'Lucknow');

// ladies-only
for (const k of ['aadhaar_front', 'aadhaar_back', 'pan', 'dl_front', 'dl_back']) await ok('PUT', '/driver/files/' + k, W.token, { base64: PNG });
await fail(400, 'POST', '/driver/submit', W.token, { consent: true, aadhaarLast4: '1111', pan: 'ABCDE1234G', dlNumber: 'UP32 2015 0099999', carModel: 'i20', carColor: 'Red', carNumber: 'UP32 CD 1111' }); // no photo
await ok('PUT', '/me/photo', W.token, { base64: PNG });
await ok('POST', '/driver/submit', W.token, { consent: true, aadhaarLast4: '1111', pan: 'ABCDE1234G', dlNumber: 'UP32 2015 0099999', carModel: 'i20', carColor: 'Red', carNumber: 'UP32 CD 1111' });
await ok('POST', `/admin/drivers/${W.user.id}/approve`, ADM.token);
const lr = await ok('POST', '/rides', W.token, { kind: 'city', fromName: 'Alambagh, Lucknow', fromCity: 'Lucknow', toName: 'Kanpur Central', toCity: 'Kanpur', date: plus(2), time: '08:15', seats: 3, price: 199, ladiesOnly: true });
await fail(403, 'POST', `/rides/${lr.ids[0]}/book`, B.token, { date: plus(2), seats: 1 });
s = await ok('GET', `/rides/search?from=Lucknow&to=Kanpur&date=${plus(2)}`, B.token);
assert.equal(s.rides.length, 0, 'ladies-only hidden from men');

// bio, travel preferences, emergency relation
let me2 = await ok('PUT', '/me', B.token, { bio: 'Office goer, Lucknow', prefs: { chat: 'some', music: 'all', smoking: 'no', pets: 'bad' }, emergency: [{ name: 'Mummy', phone: '9876543210', relation: 'Maa' }] });
assert.equal(me2.user.bio, 'Office goer, Lucknow');
assert.equal(me2.user.prefs.chat, 'some');
assert.equal(me2.user.prefs.pets, undefined);
assert.equal(me2.user.emergency[0].relation, 'Maa');

// ID verification for every member
assert.equal(me2.user.idStatus, 'none');
await fail(400, 'POST', '/id/submit', B.token, { type: 'aadhaar', consent: true });
await ok('PUT', '/id/files/id_front', B.token, { base64: PNG });
await ok('PUT', '/id/files/id_back', B.token, { base64: PNG });
await ok('PUT', '/id/files/id_selfie', B.token, { base64: PNG });
await fail(400, 'PUT', '/id/files/other', B.token, { base64: PNG });
await ok('POST', '/id/submit', B.token, { type: 'aadhaar', consent: true });
assert.equal((await ok('GET', '/me', B.token)).user.idStatus, 'pending');
assert.ok((await ok('GET', '/driver', B.token)).files.includes('aadhaar_front'), 'ID photo reused for driver docs');
assert.equal((await ok('GET', '/admin/stats', ADM.token)).pendingIds, 1);
const il = await ok('GET', '/admin/ids', ADM.token);
assert.equal(il.members.length, 1);
const idd = await ok('GET', '/admin/ids/' + B.user.id, ADM.token);
assert.ok(idd.files.id_selfie);
await fail(403, 'GET', '/admin/ids', B.token);
await ok('POST', `/admin/ids/${B.user.id}/approve`, ADM.token);
const bu = await ok('GET', '/users/' + B.user.id, A.token).catch(() => ok('GET', '/users/' + B.user.id, W.token));
assert.equal(bu.user.verified.id, true);

// reliability
const relMe = (await ok('GET', '/me', B.token)).user.reliability;
assert.ok(relMe.passenger && relMe.driver && typeof relMe.passenger.level === 'string');
assert.ok((await ok('GET', '/users/' + A.user.id, W.token)).reliability.driver);

// ads
await fail(403, 'POST', '/admin/ads', B.token, { title: 'x' });
const ad = await ok('POST', '/admin/ads', ADM.token, { title: 'Weekend trip?', subtitle: 'Save', action: 'search', imageBase64: PNG }, true);
let ads = await ok('GET', '/ads', W.token);
assert.equal(ads.ads.length, 1);
assert.ok(ads.ads[0].image);
const imgRes = await call('GET', ads.ads[0].image.replace('/api', ''), W.token);
assert.equal(imgRes.status, 200, 'ad image visible to members');
await ok('POST', `/ads/${ad.id}/tap`, W.token);
const al = await ok('GET', '/admin/ads', ADM.token);
assert.equal(al.ads[0].taps, 1);
await ok('POST', `/admin/ads/${ad.id}/active`, ADM.token, { active: false });
assert.equal((await ok('GET', '/ads', W.token)).ads.length, 0);
await fail(400, 'POST', '/admin/ads', ADM.token, { title: 'x', action: 'link', link: 'http://bad' });
await ok('PUT', `/admin/ads/${ad.id}`, ADM.token, { title: 'Edited', action: 'search', removeImage: true });
assert.equal((await ok('GET', '/admin/ads', ADM.token)).ads[0].title, 'Edited');
const v1 = (await ok('GET', '/me', W.token)).adsVersion;
await ok('DELETE', `/admin/ads/${ad.id}`, ADM.token);
assert.notEqual((await ok('GET', '/me', W.token)).adsVersion, v1, 'ads version changes');
// festival themes
assert.equal((await ok('GET', '/me', W.token)).festival, null);
await ok('PUT', '/admin/festivals/diwali', ADM.token, { enabled: true, lights: true });
assert.equal((await ok('GET', '/me', W.token)).festival.key, 'diwali');
await ok('PUT', '/admin/festivals/holi', ADM.token, { enabled: true, startDate: plus(5) });
assert.equal((await ok('GET', '/me', W.token)).festival, null, 'only one festival; holi not started');
const fl = await ok('GET', '/admin/festivals', ADM.token);
assert.equal(fl.festivals.find((f) => f.key === 'holi').state, 'scheduled');
await ok('PUT', '/admin/festivals/holi', ADM.token, { enabled: false });

// driver cancels ride → passengers told; block; delete account
await ok('POST', `/rides/${lr.ids[0]}/book`, ADM.token, { date: plus(2), seats: 1 }).catch(() => null);
await ok('DELETE', `/rides/${commute.ids[0]}`, A.token);
await ok('POST', `/admin/users/${A.user.id}/block`, ADM.token, { blocked: true });
await fail(403, 'GET', '/me', A.token);
await ok('DELETE', '/me', B.token);
await fail(401, 'GET', '/me', B.token);
const again = await ok('POST', '/auth/google', null, { idToken: 'dev:b:rahul@x.com:Rahul Verma' });
assert.notEqual(again.user.id, B.user.id);
console.log('ALL API TESTS PASSED');
