import { ensureSchema, one, many, run } from './db';
import { signToken, verifyToken, verifyGoogle, isAdminEmail, type Claims } from './auth';
import { searchPlaces, reversePlace, cityFrom } from './places';
import { legalPage } from './legal';
import {
  type Env, HttpError, bad, forbidden, notFound, unauthorized, json, id, nowIso, todayIST, timeIST, weekday, addDays,
  isDate, isTime, str, int, bool, ageOn, b64ToBytes, imageMime, PAN_RE, PHONE_RE, VEHICLE_RE,
} from './util';

type U = Record<string, any>;
interface Ctx {
  env: Env;
  req: Request;
  url: URL;
  params: Record<string, string>;
  body: any;
  claims: Claims | null;
  me: U | null;
  adminApp: boolean;
  bg: (p: Promise<unknown>) => void;
}
type Handler = (c: Ctx) => Promise<Response | unknown>;
interface Route { method: string; re: RegExp; keys: string[]; auth: 'none' | 'user' | 'admin'; h: Handler }
const routes: Route[] = [];
function on(method: string, path: string, auth: Route['auth'], h: Handler) {
  const keys: string[] = [];
  const re = new RegExp('^' + path.replace(/:(\w+)/g, (_, k) => (keys.push(k), '([^/]+)')) + '/?$');
  routes.push({ method, re, keys, auth, h });
}

const MAX_FILE_B64 = 700_000; // ~500 KB image
const DOC_KINDS = ['aadhaar_front', 'aadhaar_back', 'pan', 'dl_front', 'dl_back', 'rc'] as const;
const REQUIRED_DOCS = ['aadhaar_front', 'aadhaar_back', 'pan', 'dl_front', 'dl_back'];
const ACTIVE = `('pending','confirmed')`;
const MAX_ID_B64 = 1_500_000; // camera photos of ID cards (~1.1 MB)
const ID_TYPES: Record<string, { back: boolean }> = {
  aadhaar: { back: true }, dl: { back: true }, passport: { back: false }, voter: { back: true }, pan: { back: false },
};
const ID_KINDS = ['id_front', 'id_back', 'id_selfie'];
// An ID photo also counts as the matching driver document, so drivers don't upload it twice.
const ID_TO_DRIVER: Record<string, Record<string, string>> = {
  aadhaar: { id_front: 'aadhaar_front', id_back: 'aadhaar_back' },
  dl: { id_front: 'dl_front', id_back: 'dl_back' },
  pan: { id_front: 'pan' },
};

// ---------- helpers ----------
function fileUrl(fid: string | null | undefined) {
  return fid ? `/api/files/${fid}` : null;
}
function firstName(n: string | null | undefined) {
  return (n || 'User').split(' ')[0];
}
function rating(u: U) {
  return u.rating_count ? Math.round((u.rating_sum / u.rating_count) * 10) / 10 : null;
}
function profileComplete(u: U) {
  return !!(u.name && u.phone && u.gender && u.dob && ageOn(u.dob) >= 18);
}
function publicUser(u: U) {
  return {
    id: u.id,
    name: u.deleted ? 'Deleted user' : u.name,
    photo: u.deleted ? null : fileUrl(u.photo_id),
    rating: rating(u),
    ratingCount: u.rating_count || 0,
    verified: { phone: !!u.phone, driver: u.driver_status === 'approved', id: u.id_status === 'approved' || u.driver_status === 'approved' },
    bio: u.deleted ? null : u.bio || null,
    prefs: JSON.parse(u.prefs || '{}'),
    memberSince: (u.created_at || '').slice(0, 4),
  };
}
function meView(u: U, env: Env) {
  return {
    ...publicUser(u),
    email: u.email,
    phone: u.phone,
    gender: u.gender,
    dob: u.dob,
    lang: u.lang || 'en',
    emergency: JSON.parse(u.emergency || '[]'),
    driverStatus: u.driver_status,
    driverNote: u.driver_note,
    idStatus: u.driver_status === 'approved' && (u.id_status || 'none') !== 'approved' ? 'approved' : u.id_status || 'none',
    idType: u.id_type,
    idNote: u.id_note,
    profileComplete: profileComplete(u),
    isAdmin: isAdminEmail(env, u.email),
  };
}
function maskPlate(p: string | null) {
  if (!p) return null;
  const s = p.replace(/\s+/g, '');
  return s.length > 6 ? `${s.slice(0, 4)} ••• ${s.slice(-2)}` : s;
}
async function notify(env: Env, userId: string, title: string, body: string, go = '') {
  await run(env, 'INSERT INTO notifications (id,user_id,title,body,go,read,created_at) VALUES (?,?,?,?,?,0,?)', id('n'), userId, title, body, go, nowIso());
}
function rideDates(r: U, from: string, count: number): string[] {
  if (r.kind !== 'commute') return r.date >= from ? [r.date] : [];
  const out: string[] = [];
  let d = from < r.start_date ? r.start_date : from;
  for (let i = 0; i < 60 && out.length < count; i++, d = addDays(d, 1)) {
    if (r.end_date && d > r.end_date) break;
    if (r.days[weekday(d)] === '1') out.push(d);
  }
  return out;
}
function runsOn(r: U, date: string) {
  if (r.kind !== 'commute') return r.date === date;
  return date >= r.start_date && (!r.end_date || date <= r.end_date) && r.days[weekday(date)] === '1';
}
function hasDeparted(r: U, date: string) {
  const t = todayIST();
  return date < t || (date === t && r.time <= timeIST());
}
async function seatsTaken(env: Env, rideId: string, date: string) {
  const row = await one<{ n: number }>(env, `SELECT COALESCE(SUM(seats),0) AS n FROM bookings WHERE ride_id=? AND trip_date=? AND status IN ${ACTIVE}`, rideId, date);
  return row?.n || 0;
}
function rideView(r: U, extra: U = {}): U {
  return {
    id: r.id,
    kind: r.kind,
    fromName: r.from_name,
    fromCity: r.from_city,
    toName: r.to_name,
    toCity: r.to_city,
    stops: JSON.parse(r.stops || '[]'),
    date: r.date,
    days: r.days,
    startDate: r.start_date,
    endDate: r.end_date,
    time: r.time,
    seats: r.seats,
    price: r.price,
    instant: !!r.instant,
    ladiesOnly: !!r.ladies_only,
    prefs: { noSmoking: !!r.no_smoking, ac: !!r.ac, pets: !!r.pets },
    notes: r.notes || '',
    status: r.status,
    ...extra,
  };
}
// Reliability: how often someone cancels, counting only the cancellations they made themselves.
function relLevel(total: number, cancelled: number) {
  if (total < 3) return 'new';
  const r = cancelled / total;
  return cancelled === 0 ? 'never' : r < 0.1 ? 'rarely' : r <= 0.25 ? 'sometimes' : 'often';
}
async function reliability(env: Env, uid: string) {
  const s = await one<{ pt: number; pc: number; dt: number; dc: number }>(
    env,
    `SELECT
      COALESCE(SUM(CASE WHEN passenger_id=?1 AND status IN ('confirmed','cancelled') THEN 1 ELSE 0 END),0) AS pt,
      COALESCE(SUM(CASE WHEN passenger_id=?1 AND status='cancelled' AND cancelled_by=?1 THEN 1 ELSE 0 END),0) AS pc,
      COALESCE(SUM(CASE WHEN driver_id=?1 AND status IN ('confirmed','cancelled') THEN 1 ELSE 0 END),0) AS dt,
      COALESCE(SUM(CASE WHEN driver_id=?1 AND status='cancelled' AND cancelled_by=?1 THEN 1 ELSE 0 END),0) AS dc
     FROM bookings WHERE passenger_id=?1 OR driver_id=?1`,
    uid,
  );
  const pt = s?.pt || 0, pc = s?.pc || 0, dt = s?.dt || 0, dc = s?.dc || 0;
  return { passenger: { total: pt, cancelled: pc, level: relLevel(pt, pc) }, driver: { total: dt, cancelled: dc, level: relLevel(dt, dc) } };
}
async function getRide(env: Env, rid: string) {
  const r = await one(env, 'SELECT * FROM rides WHERE id=?', rid);
  if (!r) throw notFound('Ride not found');
  return r;
}
async function getUser(env: Env, uid: string) {
  const u = await one(env, 'SELECT * FROM users WHERE id=?', uid);
  if (!u) throw notFound('User not found');
  return u;
}
async function blockedBetween(env: Env, a: string, b: string) {
  return !!(await one(env, 'SELECT 1 AS x FROM blocks WHERE (user_id=? AND blocked_id=?) OR (user_id=? AND blocked_id=?)', a, b, b, a));
}
function needComplete(me: U) {
  if (!profileComplete(me)) throw bad('Please complete your profile first (name, mobile, gender, date of birth)', 'PROFILE_INCOMPLETE');
}
async function saveFile(env: Env, owner: string, kind: string, b64: unknown, replace = true, max = MAX_FILE_B64) {
  if (typeof b64 !== 'string' || b64.length < 100) throw bad('Please choose a photo');
  if (b64.length > max) throw bad('Photo is too big. Please choose a smaller photo');
  let bytes: Uint8Array;
  try {
    bytes = b64ToBytes(b64);
  } catch {
    throw bad('Photo could not be read');
  }
  const mime = imageMime(bytes);
  if (!mime) throw bad('Only JPG or PNG photos are allowed');
  if (replace) await run(env, 'DELETE FROM files WHERE owner_id=? AND kind=?', owner, kind);
  const fid = id('f');
  await run(env, 'INSERT INTO files (id,owner_id,kind,mime,data,created_at) VALUES (?,?,?,?,?,?)', fid, owner, kind, mime, b64, nowIso());
  return fid;
}

// ---------- auth ----------
on('POST', '/auth/google', 'none', async (c) => {
  const idToken = str(c.body.idToken, 'idToken', 5000);
  const g = await verifyGoogle(c.env, idToken);
  if (c.adminApp && !isAdminEmail(c.env, g.email)) throw forbidden('This app is only for HopHop admins');
  let u = await one(c.env, 'SELECT * FROM users WHERE google_sub=?', g.sub);
  if (!u) {
    const uid = id('u');
    await run(c.env, 'INSERT INTO users (id,google_sub,email,name,created_at,last_seen) VALUES (?,?,?,?,?,?)', uid, g.sub, g.email, g.name.slice(0, 60), nowIso(), nowIso());
    u = await getUser(c.env, uid);
  } else {
    if (u.blocked) throw forbidden('Your account is blocked. Please contact HopHop support');
    await run(c.env, 'UPDATE users SET email=?, last_seen=? WHERE id=?', g.email, nowIso(), u.id);
    u.email = g.email;
  }
  const token = await signToken(c.env, c.adminApp ? { uid: u.id, adm: 1 } : { uid: u.id });
  return { token, user: meView(u, c.env) };
});

// ---------- me ----------
on('GET', '/me', 'user', async (c) => {
  const unread = await one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM notifications WHERE user_id=? AND read=0', c.me!.id);
  return {
    user: { ...meView(c.me!, c.env), reliability: await reliability(c.env, c.me!.id) },
    unread: unread?.n || 0,
    festival: await activeFestival(c.env),
    adsVersion: await adsVersion(c.env),
  };
});
on('PUT', '/me', 'user', async (c) => {
  const b = c.body, me = c.me!;
  const name = b.name !== undefined ? str(b.name, 'Name', 60) : me.name;
  if (name.length < 2) throw bad('Please enter your full name');
  let phone = me.phone;
  if (b.phone !== undefined) {
    phone = String(b.phone).replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');
    if (!PHONE_RE.test(phone)) throw bad('Please enter a valid 10-digit mobile number');
  }
  let gender = me.gender;
  if (b.gender !== undefined) {
    if (!['male', 'female', 'other'].includes(b.gender)) throw bad('Please choose gender');
    if (me.gender && me.gender !== b.gender && me.driver_status === 'approved') throw bad('Gender cannot be changed after driver verification. Contact support');
    gender = b.gender;
  }
  let dob = me.dob;
  if (b.dob !== undefined) {
    if (!isDate(b.dob)) throw bad('Please enter date of birth');
    if (ageOn(b.dob) < 18) throw bad('You must be 18 or older to use HopHop');
    if (ageOn(b.dob) > 100) throw bad('Please check your date of birth');
    dob = b.dob;
  }
  const lang = b.lang === 'hi' ? 'hi' : b.lang === 'en' ? 'en' : me.lang;
  let emergency = me.emergency;
  if (b.emergency !== undefined) {
    if (!Array.isArray(b.emergency) || b.emergency.length > 3) throw bad('Up to 3 emergency contacts');
    emergency = JSON.stringify(
      b.emergency.map((e: any) => {
        const p = String(e?.phone || '').replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');
        if (!PHONE_RE.test(p)) throw bad('Emergency contact mobile is not valid');
        const relation = e?.relation ? str(e.relation, 'Relation', 20, false) : '';
        return relation ? { name: str(e?.name, 'Contact name', 40), phone: p, relation } : { name: str(e?.name, 'Contact name', 40), phone: p };
      }),
    );
  }
  const bio = b.bio !== undefined ? str(b.bio, 'Mini bio', 300, false) || null : me.bio;
  let prefs = me.prefs || '{}';
  if (b.prefs !== undefined) {
    const q = b.prefs || {};
    const pick = (v: unknown, ok: string[]) => (typeof v === 'string' && ok.includes(v) ? v : undefined);
    prefs = JSON.stringify({
      chat: pick(q.chat, ['quiet', 'some', 'chatty']),
      music: pick(q.music, ['none', 'some', 'all']),
      smoking: pick(q.smoking, ['no', 'stops', 'yes']),
      pets: pick(q.pets, ['no', 'some', 'yes']),
    });
  }
  await run(c.env, 'UPDATE users SET name=?, phone=?, gender=?, dob=?, lang=?, emergency=?, bio=?, prefs=? WHERE id=?', name, phone, gender, dob, lang, emergency, bio, prefs, me.id);
  return { user: meView(await getUser(c.env, me.id), c.env) };
});
on('PUT', '/me/photo', 'user', async (c) => {
  const fid = await saveFile(c.env, c.me!.id, 'photo', c.body.base64);
  await run(c.env, 'UPDATE users SET photo_id=? WHERE id=?', fid, c.me!.id);
  return { photo: fileUrl(fid) };
});
on('DELETE', '/me', 'user', async (c) => {
  const me = c.me!;
  const today = todayIST();
  // Cancel everything still coming up.
  const mine = await many(c.env, `SELECT * FROM bookings WHERE (passenger_id=? OR driver_id=?) AND trip_date>=? AND status IN ${ACTIVE}`, me.id, me.id, today);
  for (const b of mine) {
    await run(c.env, "UPDATE bookings SET status='cancelled', updated_at=? WHERE id=?", nowIso(), b.id);
    const other = b.passenger_id === me.id ? b.driver_id : b.passenger_id;
    await notify(c.env, other, 'Booking cancelled', `A ride on ${b.trip_date} was cancelled because the other person deleted their account.`, 'trips');
  }
  await run(c.env, "UPDATE rides SET status='cancelled' WHERE driver_id=? AND status='active'", me.id);
  await c.env.DB.batch([
    c.env.DB.prepare('DELETE FROM files WHERE owner_id=?').bind(me.id),
    c.env.DB.prepare('DELETE FROM driver_docs WHERE user_id=?').bind(me.id),
    c.env.DB.prepare('DELETE FROM notifications WHERE user_id=?').bind(me.id),
    c.env.DB.prepare(
      "UPDATE users SET google_sub=NULL, email=NULL, name='Deleted user', phone=NULL, dob=NULL, photo_id=NULL, emergency='[]', driver_status='none', bio=NULL, id_status='none', id_type=NULL, deleted=1 WHERE id=?",
    ).bind(me.id),
  ]);
  return { ok: true };
});

// ---------- files ----------
on('GET', '/files/:id', 'user', async (c) => {
  const f = await one(c.env, 'SELECT * FROM files WHERE id=?', c.params.id);
  if (!f) throw notFound();
  const admin = !!c.claims?.adm && isAdminEmail(c.env, c.me!.email);
  if (f.kind !== 'photo' && !f.kind.startsWith('ad_') && f.owner_id !== c.me!.id && !admin) throw forbidden();
  return new Response(b64ToBytes(f.data), {
    headers: { 'content-type': f.mime, 'cache-control': f.kind === 'photo' || f.kind.startsWith('ad_') ? 'private, max-age=86400' : 'no-store' },
  });
});

// ---------- users ----------
on('GET', '/users/:id', 'user', async (c) => {
  const u = await getUser(c.env, c.params.id);
  const given = await one<{ n: number }>(c.env, "SELECT COUNT(DISTINCT ride_id||trip_date) AS n FROM bookings WHERE driver_id=? AND status='confirmed' AND trip_date<?", u.id, todayIST());
  const taken = await one<{ n: number }>(c.env, "SELECT COUNT(*) AS n FROM bookings WHERE passenger_id=? AND status='confirmed' AND trip_date<?", u.id, todayIST());
  const reviews = await many(c.env, 'SELECT r.stars, r.tags, r.comment, r.created_at, u.name, u.photo_id FROM ratings r JOIN users u ON u.id=r.from_id WHERE r.to_id=? ORDER BY r.created_at DESC LIMIT 20', u.id);
  const car = u.driver_status === 'approved' ? await one(c.env, 'SELECT car_model, car_color FROM driver_docs WHERE user_id=?', u.id) : null;
  return {
    user: publicUser(u),
    reliability: await reliability(c.env, u.id),
    ridesGiven: given?.n || 0,
    ridesTaken: taken?.n || 0,
    car: car ? { model: car.car_model, color: car.car_color } : null,
    reviews: reviews.map((r) => ({ stars: r.stars, tags: JSON.parse(r.tags || '[]'), comment: r.comment, at: r.created_at, by: firstName(r.name), photo: fileUrl(r.photo_id) })),
  };
});
on('POST', '/users/:id/block', 'user', async (c) => {
  if (c.params.id === c.me!.id) throw bad('You cannot block yourself');
  await getUser(c.env, c.params.id);
  await run(c.env, 'INSERT OR IGNORE INTO blocks (user_id, blocked_id) VALUES (?,?)', c.me!.id, c.params.id);
  return { ok: true };
});

// ---------- places ----------
on('GET', '/places', 'user', async (c) => ({ places: await searchPlaces(c.env, c.url.searchParams.get('q') || '') }));
on('GET', '/places/reverse', 'user', async (c) => {
  const lat = Number(c.url.searchParams.get('lat')), lng = Number(c.url.searchParams.get('lng'));
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) throw bad('Location is not valid');
  const place = await reversePlace(c.env, lat, lng);
  if (!place) throw bad('Could not find this location. Please type it');
  return { place };
});

// ---------- festival themes ----------
const FESTIVALS = ['diwali', 'holi', 'christmas', 'newyear', 'eid', 'independence'];
async function activeFestival(env: Env) {
  const today = todayIST();
  const f = await one(env, 'SELECT * FROM festivals WHERE enabled=1 AND (start_date IS NULL OR start_date<=?) AND (end_date IS NULL OR end_date>=?) ORDER BY updated_at DESC LIMIT 1', today, today);
  return f ? { key: f.key, lights: !!f.lights, greeting: !!f.greeting } : null;
}
async function adsVersion(env: Env) {
  const v = await one<{ n: number; t: string; a: number }>(env, 'SELECT COUNT(*) AS n, MAX(COALESCE(updated_at, created_at)) AS t, COALESCE(SUM(active),0) AS a FROM ads');
  return `${v?.n || 0}-${v?.a || 0}-${v?.t || ''}-${todayIST()}`;
}
on('GET', '/admin/festivals', 'admin', async (c) => {
  const rows = await many(c.env, 'SELECT * FROM festivals');
  const by = new Map(rows.map((r) => [r.key, r]));
  const today = todayIST();
  return {
    festivals: FESTIVALS.map((k) => {
      const f = by.get(k) || {};
      const state = !f.enabled ? 'off' : f.end_date && f.end_date < today ? 'ended' : f.start_date && f.start_date > today ? 'scheduled' : 'live';
      return { key: k, enabled: !!f.enabled, startDate: f.start_date || null, endDate: f.end_date || null, lights: f.lights === undefined ? true : !!f.lights, greeting: f.greeting === undefined ? true : !!f.greeting, state };
    }),
    active: await activeFestival(c.env),
  };
});
on('PUT', '/admin/festivals/:key', 'admin', async (c) => {
  const k = c.params.key;
  if (!FESTIVALS.includes(k)) throw notFound();
  const b = c.body;
  const start = b.startDate ? (isDate(b.startDate) ? b.startDate : (() => { throw bad('Start date is not valid'); })()) : null;
  const end = b.endDate ? (isDate(b.endDate) ? b.endDate : (() => { throw bad('End date is not valid'); })()) : null;
  if (start && end && end < start) throw bad('End date is before start date');
  if (b.enabled) await run(c.env, 'UPDATE festivals SET enabled=0 WHERE key<>?', k); // one festival at a time
  await run(
    c.env,
    `INSERT INTO festivals (key,start_date,end_date,enabled,lights,greeting,updated_at) VALUES (?,?,?,?,?,?,?)
     ON CONFLICT(key) DO UPDATE SET start_date=excluded.start_date, end_date=excluded.end_date, enabled=excluded.enabled, lights=excluded.lights, greeting=excluded.greeting, updated_at=excluded.updated_at`,
    k, start, end, b.enabled ? 1 : 0, b.lights === false ? 0 : 1, b.greeting === false ? 0 : 1, nowIso(),
  );
  return { ok: true };
});

// ---------- ads (promotions shown on the Home screen) ----------
function adView(a: U) {
  return { id: a.id, title: a.title, subtitle: a.subtitle || '', image: fileUrl(a.image_id), action: a.action, link: a.link || null, cta: a.cta || null, color: a.color || 'green' };
}
on('GET', '/ads', 'user', async (c) => {
  const today = todayIST();
  const role = c.me!.driver_status === 'approved' ? 'drivers' : 'passengers';
  const rows = await many(
    c.env,
    `SELECT * FROM ads WHERE active=1 AND (start_date IS NULL OR start_date<=?) AND (end_date IS NULL OR end_date>=?) AND audience IN ('all', ?) ORDER BY created_at DESC LIMIT 5`,
    today, today, role,
  );
  if (rows.length) c.bg(run(c.env, `UPDATE ads SET views=views+1 WHERE id IN (${rows.map(() => '?').join(',')})`, ...rows.map((r) => r.id)));
  return { ads: rows.map(adView) };
});
on('POST', '/ads/:id/tap', 'user', async (c) => {
  await run(c.env, 'UPDATE ads SET taps=taps+1 WHERE id=?', c.params.id);
  return { ok: true };
});
function readAd(b: any) {
  const action = ['search', 'offer', 'link'].includes(b.action) ? b.action : 'search';
  const link = action === 'link' ? str(b.link, 'Website link', 300) : null;
  if (link && !/^https:\/\//i.test(link)) throw bad('Website link must start with https://');
  const start = b.startDate ? (isDate(b.startDate) ? b.startDate : (() => { throw bad('Start date is not valid'); })()) : null;
  const end = b.endDate ? (isDate(b.endDate) ? b.endDate : (() => { throw bad('End date is not valid'); })()) : null;
  if (start && end && end < start) throw bad('End date is before start date');
  return {
    title: str(b.title, 'Title', 60),
    subtitle: str(b.subtitle, 'Subtitle', 120, false),
    cta: str(b.cta, 'Button text', 24, false) || null,
    color: ['green', 'orange', 'blue', 'purple', 'dark'].includes(b.color) ? b.color : 'green',
    action, link, start, end,
    audience: ['all', 'passengers', 'drivers'].includes(b.audience) ? b.audience : 'all',
  };
}
on('GET', '/admin/ads', 'admin', async (c) => {
  const rows = await many(c.env, 'SELECT * FROM ads ORDER BY created_at DESC LIMIT 100');
  const today = todayIST();
  return {
    ads: rows.map((a) => ({
      ...adView(a), active: !!a.active, audience: a.audience, link: a.link, startDate: a.start_date, endDate: a.end_date, views: a.views || 0, taps: a.taps || 0,
      state: !a.active ? 'paused' : a.end_date && a.end_date < today ? 'ended' : a.start_date && a.start_date > today ? 'scheduled' : 'live',
    })),
  };
});
on('POST', '/admin/ads', 'admin', async (c) => {
  const a = readAd(c.body);
  const aid = id('ad');
  const img = c.body.imageBase64 ? await saveFile(c.env, 'ads', `ad_${aid}`, c.body.imageBase64) : null;
  await run(
    c.env,
    'INSERT INTO ads (id,title,subtitle,cta,color,image_id,action,link,start_date,end_date,audience,active,views,taps,created_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,1,0,0,?)',
    aid, a.title, a.subtitle, a.cta, a.color, img, a.action, a.link, a.start, a.end, a.audience, nowIso(),
  );
  return { id: aid };
});
on('PUT', '/admin/ads/:id', 'admin', async (c) => {
  const old = await one(c.env, 'SELECT * FROM ads WHERE id=?', c.params.id);
  if (!old) throw notFound();
  const a = readAd(c.body);
  let img = old.image_id;
  if (c.body.imageBase64) {
    img = await saveFile(c.env, 'ads', `ad_${old.id}`, c.body.imageBase64);
  } else if (c.body.removeImage && img) {
    await run(c.env, 'DELETE FROM files WHERE id=?', img);
    img = null;
  }
  await run(
    c.env,
    'UPDATE ads SET title=?, subtitle=?, cta=?, color=?, image_id=?, action=?, link=?, start_date=?, end_date=?, audience=?, updated_at=? WHERE id=?',
    a.title, a.subtitle, a.cta, a.color, img, a.action, a.link, a.start, a.end, a.audience, nowIso(), old.id,
  );
  return { ok: true };
});
on('POST', '/admin/ads/:id/active', 'admin', async (c) => {
  const r = await run(c.env, 'UPDATE ads SET active=?, updated_at=? WHERE id=?', c.body.active ? 1 : 0, nowIso(), c.params.id);
  if (!r.meta.changes) throw notFound();
  return { ok: true };
});
on('DELETE', '/admin/ads/:id', 'admin', async (c) => {
  const a = await one(c.env, 'SELECT image_id FROM ads WHERE id=?', c.params.id);
  if (!a) throw notFound();
  await run(c.env, 'DELETE FROM ads WHERE id=?', c.params.id);
  if (a.image_id) await run(c.env, 'DELETE FROM files WHERE id=?', a.image_id);
  return { ok: true };
});

// ---------- ID verification (every member) ----------
on('GET', '/id', 'user', async (c) => {
  const files = await many(c.env, 'SELECT kind FROM files WHERE owner_id=? AND kind IN (?,?,?)', c.me!.id, ...ID_KINDS);
  return { status: meView(c.me!, c.env).idStatus, type: c.me!.id_type, note: c.me!.id_note, files: files.map((f) => f.kind) };
});
on('PUT', '/id/files/:kind', 'user', async (c) => {
  if (!ID_KINDS.includes(c.params.kind)) throw bad('Unknown photo');
  if (c.me!.id_status === 'approved') throw bad('Your ID is already verified');
  await saveFile(c.env, c.me!.id, c.params.kind, c.body.base64, true, MAX_ID_B64);
  return { ok: true };
});
on('POST', '/id/submit', 'user', async (c) => {
  const me = c.me!;
  needComplete(me);
  if (me.id_status === 'approved') throw bad('Your ID is already verified');
  const type = String(c.body.type || '');
  const t = ID_TYPES[type];
  if (!t) throw bad('Please choose an ID type');
  if (c.body.consent !== true) throw bad('Please agree to ID verification');
  const have = (await many(c.env, 'SELECT kind FROM files WHERE owner_id=?', me.id)).map((f) => f.kind);
  const need = ['id_front', 'id_selfie', ...(t.back ? ['id_back'] : [])];
  if (need.some((k) => !have.includes(k))) throw bad('Please take all the photos', 'ID_PHOTOS_MISSING');
  if (!t.back) await run(c.env, "DELETE FROM files WHERE owner_id=? AND kind='id_back'", me.id);
  // Re-use the photos as driver documents when the member has none yet.
  for (const [from, to] of Object.entries(ID_TO_DRIVER[type] || {})) {
    if (!have.includes(to) && me.driver_status !== 'approved') {
      await run(c.env, 'INSERT INTO files (id,owner_id,kind,mime,data,created_at) SELECT ?,owner_id,?,mime,data,? FROM files WHERE owner_id=? AND kind=?', id('f'), to, nowIso(), me.id, from);
    }
  }
  await run(c.env, "UPDATE users SET id_status='pending', id_type=?, id_note=NULL, id_submitted_at=? WHERE id=?", type, nowIso(), me.id);
  return { status: 'pending' };
});

// ---------- driver verification ----------
on('GET', '/driver', 'user', async (c) => {
  const d = await one(c.env, 'SELECT * FROM driver_docs WHERE user_id=?', c.me!.id);
  const files = await many(c.env, 'SELECT kind FROM files WHERE owner_id=? AND kind<>?', c.me!.id, 'photo');
  return {
    status: c.me!.driver_status,
    note: c.me!.driver_note,
    docs: d ? { aadhaarLast4: d.aadhaar_last4, pan: d.pan, dlNumber: d.dl_number, carModel: d.car_model, carColor: d.car_color, carNumber: d.car_number } : null,
    files: files.map((f) => f.kind),
  };
});
on('PUT', '/driver/files/:kind', 'user', async (c) => {
  if (!(DOC_KINDS as readonly string[]).includes(c.params.kind)) throw bad('Unknown document');
  if (c.me!.driver_status === 'approved') throw bad('You are already verified. Contact support to change documents');
  await saveFile(c.env, c.me!.id, c.params.kind, c.body.base64);
  return { ok: true };
});
on('POST', '/driver/submit', 'user', async (c) => {
  const me = c.me!, b = c.body;
  needComplete(me);
  if (me.driver_status === 'approved') throw bad('You are already a verified driver');
  if (!c.me!.photo_id) throw bad('Please add a clear profile photo first', 'PHOTO_NEEDED');
  if (b.consent !== true) throw bad('Please agree to document verification');
  const last4 = String(b.aadhaarLast4 || '').replace(/\D/g, '');
  if (!/^\d{4}$/.test(last4)) throw bad('Enter the last 4 digits of Aadhaar');
  const pan = String(b.pan || '').toUpperCase().replace(/\s/g, '');
  if (!PAN_RE.test(pan)) throw bad('PAN number is not valid (example ABCDE1234F)');
  const dl = str(b.dlNumber, 'DL number', 25).toUpperCase();
  if (dl.replace(/[\s-]/g, '').length < 10) throw bad('DL number is not valid');
  const plate = str(b.carNumber, 'Vehicle number', 15).toUpperCase().replace(/\s+/g, ' ');
  if (!VEHICLE_RE.test(plate)) throw bad('Vehicle number is not valid (example UP32 AB 4242)');
  const model = str(b.carModel, 'Car model', 40);
  const color = str(b.carColor, 'Colour', 20);
  const have = (await many(c.env, 'SELECT kind FROM files WHERE owner_id=?', me.id)).map((f) => f.kind);
  const missing = REQUIRED_DOCS.filter((k) => !have.includes(k));
  if (missing.length) throw bad('Please upload all document photos', 'DOCS_MISSING');
  await run(
    c.env,
    `INSERT INTO driver_docs (user_id,aadhaar_last4,pan,dl_number,car_model,car_color,car_number,consent_at,submitted_at) VALUES (?,?,?,?,?,?,?,?,?)
     ON CONFLICT(user_id) DO UPDATE SET aadhaar_last4=excluded.aadhaar_last4, pan=excluded.pan, dl_number=excluded.dl_number, car_model=excluded.car_model,
     car_color=excluded.car_color, car_number=excluded.car_number, consent_at=excluded.consent_at, submitted_at=excluded.submitted_at, reviewed_at=NULL`,
    me.id, last4, pan, dl, model, color, plate, nowIso(), nowIso(),
  );
  await run(c.env, "UPDATE users SET driver_status='pending', driver_note=NULL WHERE id=?", me.id);
  return { status: 'pending' };
});

// ---------- rides ----------
function readRideBody(b: any, me: U) {
  const kind = b.kind === 'commute' ? 'commute' : 'city';
  const fromName = str(b.fromName, 'Pickup', 160);
  const toName = str(b.toName, 'Drop', 160);
  const fromCity = str(b.fromCity || cityFrom(fromName), 'Pickup city', 60);
  const toCity = str(b.toCity || cityFrom(toName), 'Drop city', 60);
  if (kind === 'city' && fromCity.toLowerCase() === toCity.toLowerCase()) throw bad('Pickup and drop are in the same city. Choose "Office commute" for rides inside a city');
  if (fromName.toLowerCase() === toName.toLowerCase()) throw bad('Pickup and drop cannot be the same');
  const time = b.time;
  if (!isTime(time)) throw bad('Please choose the time');
  const stops = Array.isArray(b.stops) ? b.stops.slice(0, 5).map((s: any) => ({ name: str(s?.name, 'Stop', 160), time: isTime(s?.time) ? s.time : null })) : [];
  const seats = int(b.seats, 'Seats', 1, 8);
  const price = int(b.price, 'Price', 0, 5000);
  const ladies = bool(b.ladiesOnly);
  if (ladies && me.gender !== 'female') throw bad('Only women drivers can offer ladies-only rides');
  const today = todayIST();
  let date: string | null = null, days: string | null = null, startDate: string | null = null, endDate: string | null = null;
  if (kind === 'city') {
    if (!isDate(b.date)) throw bad('Please choose the date');
    if (b.date < today || b.date > addDays(today, 90)) throw bad('Date must be within the next 90 days');
    if (b.date === today && time <= timeIST()) throw bad('This time has already passed');
    date = b.date;
  } else {
    days = String(b.days || '');
    if (!/^[01]{7}$/.test(days) || !days.includes('1')) throw bad('Please choose the days');
    const sd: string = isDate(b.startDate) ? b.startDate : today;
    if (sd < today || sd > addDays(today, 60)) throw bad('Start date must be within the next 60 days');
    startDate = sd;
    endDate = isDate(b.endDate) ? b.endDate : null;
    if (endDate && endDate < sd) throw bad('End date is before the start date');
  }
  return {
    kind, fromName, toName, fromCity, toCity, time, stops, seats, price, date, days, startDate, endDate,
    instant: bool(b.instant ?? true), ladies, noSmoking: bool(b.noSmoking), ac: bool(b.ac), pets: bool(b.pets),
    notes: str(b.notes, 'Notes', 300, false),
  };
}
async function insertRide(env: Env, me: U, r: ReturnType<typeof readRideBody>) {
  const rid = id('r');
  await run(
    env,
    `INSERT INTO rides (id,driver_id,kind,from_name,from_city,to_name,to_city,stops,date,days,start_date,end_date,time,seats,price,instant,ladies_only,no_smoking,ac,pets,notes,status,created_at)
     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,'active',?)`,
    rid, me.id, r.kind, r.fromName, r.fromCity, r.toName, r.toCity, JSON.stringify(r.stops), r.date, r.days, r.startDate, r.endDate, r.time,
    r.seats, r.price, r.instant ? 1 : 0, r.ladies ? 1 : 0, r.noSmoking ? 1 : 0, r.ac ? 1 : 0, r.pets ? 1 : 0, r.notes, nowIso(),
  );
  return rid;
}
on('POST', '/rides', 'user', async (c) => {
  const me = c.me!;
  needComplete(me);
  if (me.driver_status !== 'approved') throw forbidden('Please verify as a driver first');
  const active = await one<{ n: number }>(c.env, "SELECT COUNT(*) AS n FROM rides WHERE driver_id=? AND status='active'", me.id);
  if ((active?.n || 0) >= 20) throw bad('You have too many active rides. Cancel old ones first');
  const r = readRideBody(c.body, me);
  const ids = [await insertRide(c.env, me, r)];
  if (r.kind === 'commute' && isTime(c.body.returnTime)) {
    ids.push(await insertRide(c.env, me, { ...r, fromName: r.toName, toName: r.fromName, fromCity: r.toCity, toCity: r.fromCity, time: c.body.returnTime, stops: [...r.stops].reverse() }));
  }
  return { ids };
});
on('GET', '/rides/search', 'user', async (c) => {
  const q = c.url.searchParams;
  const from = (q.get('from') || '').trim(), to = (q.get('to') || '').trim();
  const date = q.get('date') || todayIST();
  const seats = Math.max(1, Math.min(8, Number(q.get('seats') || 1)));
  if (!from || !to) throw bad('Choose where from and where to');
  if (!isDate(date) || date < todayIST()) throw bad('Choose a date from today');
  const kind = q.get('kind') === 'commute' ? 'commute' : 'city';
  const wd = weekday(date);
  const rows = await many(
    c.env,
    `SELECT r.*, u.name AS d_name, u.photo_id AS d_photo, u.rating_sum AS d_rs, u.rating_count AS d_rc, u.gender AS d_gender, u.driver_status AS d_status, d.car_model, d.car_color
     FROM rides r JOIN users u ON u.id=r.driver_id LEFT JOIN driver_docs d ON d.user_id=r.driver_id
     WHERE r.status='active' AND r.kind=? AND lower(r.from_city)=lower(?) AND lower(r.to_city)=lower(?) AND u.blocked=0 AND r.driver_id<>?
     AND ((r.kind='city' AND r.date=?) OR (r.kind='commute' AND r.start_date<=? AND (r.end_date IS NULL OR r.end_date>=?) AND substr(r.days, ?, 1)='1'))
     AND r.driver_id NOT IN (SELECT blocked_id FROM blocks WHERE user_id=?) AND r.driver_id NOT IN (SELECT user_id FROM blocks WHERE blocked_id=?)
     LIMIT 200`,
    kind, from, to, c.me!.id, date, date, date, wd + 1, c.me!.id, c.me!.id,
  );
  const taken = await many<{ ride_id: string; n: number }>(c.env, `SELECT ride_id, SUM(seats) AS n FROM bookings WHERE trip_date=? AND status IN ${ACTIVE} GROUP BY ride_id`, date);
  const takenBy = new Map(taken.map((t) => [t.ride_id, t.n]));
  const driverIds = [...new Set(rows.map((r) => r.driver_id as string))];
  const relBy = new Map<string, string>();
  if (driverIds.length) {
    const st = await many<{ driver_id: string; t: number; c: number }>(
      c.env,
      `SELECT driver_id, SUM(CASE WHEN status IN ('confirmed','cancelled') THEN 1 ELSE 0 END) AS t, SUM(CASE WHEN status='cancelled' AND cancelled_by=driver_id THEN 1 ELSE 0 END) AS c
       FROM bookings WHERE driver_id IN (${driverIds.map(() => '?').join(',')}) GROUP BY driver_id`,
      ...driverIds,
    );
    for (const x of st) relBy.set(x.driver_id, relLevel(x.t || 0, x.c || 0));
  }
  let list = rows
    .filter((r) => !hasDeparted(r, date))
    .map((r) => {
      const left = r.seats - (takenBy.get(r.id) || 0);
      return rideView(r, {
        date,
        seatsLeft: left,
        driver: { id: r.driver_id, name: firstName(r.d_name), photo: fileUrl(r.d_photo), rating: r.d_rc ? Math.round((r.d_rs / r.d_rc) * 10) / 10 : null, ratingCount: r.d_rc || 0, verified: r.d_status === 'approved', reliability: relBy.get(r.driver_id) || 'new' },
        car: r.car_model ? `${r.car_model}` : null,
      });
    })
    .filter((r) => r.seatsLeft >= seats);
  if (c.me!.gender !== 'female') list = list.filter((r) => !r.ladiesOnly);
  if (q.get('ladies') === '1') list = list.filter((r) => r.ladiesOnly);
  if (q.get('instant') === '1') list = list.filter((r) => r.instant);
  const sort = q.get('sort');
  list.sort(sort === 'price' ? (a, b) => a.price - b.price || a.time.localeCompare(b.time) : (a, b) => a.time.localeCompare(b.time));
  return { rides: list };
});
on('GET', '/rides/:id', 'user', async (c) => {
  const r = await getRide(c.env, c.params.id);
  const driver = await getUser(c.env, r.driver_id);
  const isDriver = r.driver_id === c.me!.id;
  let date = c.url.searchParams.get('date') || '';
  if (!isDate(date) || !runsOn(r, date)) date = rideDates(r, todayIST(), 1)[0] || r.date || r.start_date;
  const docs = await one(c.env, 'SELECT car_model, car_color, car_number FROM driver_docs WHERE user_id=?', r.driver_id);
  const passengers = await many(
    c.env,
    `SELECT b.id, b.seats, b.status, b.passenger_id, u.name, u.photo_id, u.rating_sum, u.rating_count, u.phone FROM bookings b JOIN users u ON u.id=b.passenger_id WHERE b.ride_id=? AND b.trip_date=? AND b.status IN ${ACTIVE}`,
    r.id, date,
  );
  const myBooking = await one(c.env, `SELECT * FROM bookings WHERE ride_id=? AND trip_date=? AND passenger_id=? ORDER BY created_at DESC LIMIT 1`, r.id, date, c.me!.id);
  const confirmedMe = myBooking?.status === 'confirmed';
  return {
    ride: rideView(r, {
      date,
      seatsLeft: r.seats - passengers.reduce((s, p) => s + p.seats, 0),
      departed: hasDeparted(r, date),
      nextDates: rideDates(r, todayIST(), 14),
    }),
    driver: { ...publicUser(driver), phone: isDriver || confirmedMe ? driver.phone : null, reliability: (await reliability(c.env, driver.id)).driver.level },
    car: docs ? { model: docs.car_model, color: docs.car_color, number: isDriver || confirmedMe ? docs.car_number : maskPlate(docs.car_number) } : null,
    passengers: passengers
      .filter((p) => isDriver || p.status === 'confirmed')
      .map((p) => ({
        bookingId: isDriver ? p.id : undefined,
        id: p.passenger_id,
        name: isDriver ? p.name : firstName(p.name),
        photo: fileUrl(p.photo_id),
        rating: p.rating_count ? Math.round((p.rating_sum / p.rating_count) * 10) / 10 : null,
        seats: p.seats,
        status: p.status,
        phone: isDriver && p.status === 'confirmed' ? p.phone : null,
      })),
    isDriver,
    myBooking: myBooking ? { id: myBooking.id, status: myBooking.status, seats: myBooking.seats } : null,
  };
});
on('DELETE', '/rides/:id', 'user', async (c) => {
  const r = await getRide(c.env, c.params.id);
  if (r.driver_id !== c.me!.id) throw forbidden();
  if (r.status !== 'active') throw bad('This ride is not active');
  await run(c.env, "UPDATE rides SET status='cancelled' WHERE id=?", r.id);
  const bs = await many(c.env, `SELECT * FROM bookings WHERE ride_id=? AND trip_date>=? AND status IN ${ACTIVE}`, r.id, todayIST());
  for (const b of bs) {
    await run(c.env, "UPDATE bookings SET status='cancelled', cancelled_by=?, updated_at=? WHERE id=?", c.me!.id, nowIso(), b.id);
    await notify(c.env, b.passenger_id, 'Ride cancelled by driver', `${r.from_city} → ${r.to_city} on ${b.trip_date} was cancelled. Please book another ride.`, 'trips');
  }
  return { ok: true, cancelledBookings: bs.length };
});

// ---------- bookings ----------
on('POST', '/rides/:id/book', 'user', async (c) => {
  const me = c.me!;
  needComplete(me);
  const r = await getRide(c.env, c.params.id);
  if (r.status !== 'active') throw bad('This ride is no longer available');
  if (r.driver_id === me.id) throw bad('You cannot book your own ride');
  const date = c.body.date;
  if (!isDate(date) || !runsOn(r, date)) throw bad('This ride does not run on that date');
  if (hasDeparted(r, date)) throw bad('This ride has already left');
  if (r.ladies_only && me.gender !== 'female') throw forbidden('This is a ladies-only ride');
  if (await blockedBetween(c.env, me.id, r.driver_id)) throw forbidden('You cannot book this ride');
  const driver = await getUser(c.env, r.driver_id);
  if (driver.blocked || driver.deleted) throw bad('This ride is no longer available');
  const seats = int(c.body.seats ?? 1, 'Seats', 1, 8);
  const existing = await one(c.env, `SELECT id FROM bookings WHERE ride_id=? AND trip_date=? AND passenger_id=? AND status IN ${ACTIVE}`, r.id, date, me.id);
  if (existing) throw bad('You already have a booking on this ride', 'ALREADY_BOOKED');
  if (r.seats - (await seatsTaken(c.env, r.id, date)) < seats) throw bad('Not enough seats left', 'NO_SEATS');
  const bid = id('b');
  const status = r.instant ? 'confirmed' : 'pending';
  await run(c.env, 'INSERT INTO bookings (id,ride_id,trip_date,passenger_id,driver_id,seats,price,status,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?,?)', bid, r.id, date, me.id, r.driver_id, seats, r.price, status, nowIso(), nowIso());
  // Seats can run out between the check and the insert: undo if over.
  if ((await seatsTaken(c.env, r.id, date)) > r.seats) {
    await run(c.env, "UPDATE bookings SET status='cancelled' WHERE id=?", bid);
    throw bad('Not enough seats left', 'NO_SEATS');
  }
  await notify(
    c.env, r.driver_id,
    status === 'confirmed' ? 'New booking' : 'New booking request',
    `${firstName(me.name)} ${status === 'confirmed' ? 'booked' : 'wants'} ${seats} seat${seats > 1 ? 's' : ''} for ${r.from_city} → ${r.to_city} on ${date}.`,
    `ride:${r.id}:${date}`,
  );
  return { booking: { id: bid, status, seats, price: r.price, date } };
});
async function getBooking(c: Ctx) {
  const b = await one(c.env, 'SELECT * FROM bookings WHERE id=?', c.params.id);
  if (!b) throw notFound('Booking not found');
  if (b.passenger_id !== c.me!.id && b.driver_id !== c.me!.id) throw forbidden();
  return b;
}
on('GET', '/bookings/:id', 'user', async (c) => {
  const b = await getBooking(c);
  const r = await getRide(c.env, b.ride_id);
  const amDriver = b.driver_id === c.me!.id;
  const other = await getUser(c.env, amDriver ? b.passenger_id : b.driver_id);
  const myRating = await one(c.env, 'SELECT stars FROM ratings WHERE booking_id=? AND from_id=?', b.id, c.me!.id);
  return {
    booking: { id: b.id, status: b.status, seats: b.seats, price: b.price, date: b.trip_date },
    ride: rideView(r, { date: b.trip_date, departed: hasDeparted(r, b.trip_date) }),
    role: amDriver ? 'driver' : 'passenger',
    other: { ...publicUser(other), phone: b.status === 'confirmed' ? other.phone : null },
    canRate: b.status === 'confirmed' && hasDeparted(r, b.trip_date) && !myRating,
    rated: !!myRating,
  };
});
on('POST', '/bookings/:id/accept', 'user', async (c) => {
  const b = await getBooking(c);
  if (b.driver_id !== c.me!.id) throw forbidden();
  if (b.status !== 'pending') throw bad('This request is no longer waiting');
  const r = await getRide(c.env, b.ride_id);
  if (hasDeparted(r, b.trip_date)) throw bad('This ride has already left');
  const takenOthers = (await seatsTaken(c.env, r.id, b.trip_date)) - b.seats;
  if (r.seats - takenOthers < b.seats) throw bad('Not enough seats left', 'NO_SEATS');
  await run(c.env, "UPDATE bookings SET status='confirmed', updated_at=? WHERE id=?", nowIso(), b.id);
  await notify(c.env, b.passenger_id, 'Booking confirmed', `${firstName(c.me!.name)} accepted your seat for ${r.from_city} → ${r.to_city} on ${b.trip_date}.`, `booking:${b.id}`);
  return { ok: true };
});
on('POST', '/bookings/:id/reject', 'user', async (c) => {
  const b = await getBooking(c);
  if (b.driver_id !== c.me!.id) throw forbidden();
  if (b.status !== 'pending') throw bad('This request is no longer waiting');
  const r = await getRide(c.env, b.ride_id);
  await run(c.env, "UPDATE bookings SET status='rejected', updated_at=? WHERE id=?", nowIso(), b.id);
  await notify(c.env, b.passenger_id, 'Request declined', `Your request for ${r.from_city} → ${r.to_city} on ${b.trip_date} was declined. Try another ride.`, 'trips');
  return { ok: true };
});
on('POST', '/bookings/:id/cancel', 'user', async (c) => {
  const b = await getBooking(c);
  if (!['pending', 'confirmed'].includes(b.status)) throw bad('This booking is already closed');
  const r = await getRide(c.env, b.ride_id);
  if (hasDeparted(r, b.trip_date)) throw bad('The ride has already left');
  await run(c.env, "UPDATE bookings SET status='cancelled', cancelled_by=?, updated_at=? WHERE id=?", c.me!.id, nowIso(), b.id);
  const byDriver = b.driver_id === c.me!.id;
  await notify(
    c.env, byDriver ? b.passenger_id : b.driver_id, 'Booking cancelled',
    `${firstName(c.me!.name)} cancelled the booking for ${r.from_city} → ${r.to_city} on ${b.trip_date}.`,
    byDriver ? 'trips' : `ride:${r.id}:${b.trip_date}`,
  );
  return { ok: true };
});
on('GET', '/bookings/:id/messages', 'user', async (c) => {
  const b = await getBooking(c);
  const after = c.url.searchParams.get('after') || '';
  const msgs = await many(c.env, 'SELECT id, sender_id, text, created_at FROM messages WHERE booking_id=? AND created_at>? ORDER BY created_at ASC LIMIT 200', b.id, after);
  return { messages: msgs.map((m) => ({ id: m.id, mine: m.sender_id === c.me!.id, text: m.text, at: m.created_at })), open: ['pending', 'confirmed'].includes(b.status) };
});
on('POST', '/bookings/:id/messages', 'user', async (c) => {
  const b = await getBooking(c);
  if (!['pending', 'confirmed'].includes(b.status)) throw bad('Chat is closed for this booking');
  const text = str(c.body.text, 'Message', 500);
  const mid = id('m');
  const at = nowIso();
  await run(c.env, 'INSERT INTO messages (id,booking_id,sender_id,text,created_at) VALUES (?,?,?,?,?)', mid, b.id, c.me!.id, text, at);
  const other = b.passenger_id === c.me!.id ? b.driver_id : b.passenger_id;
  const go = `chat:${b.id}`;
  const waiting = await one(c.env, 'SELECT id FROM notifications WHERE user_id=? AND go=? AND read=0', other, go);
  if (!waiting) await notify(c.env, other, `Message from ${firstName(c.me!.name)}`, text.slice(0, 80), go);
  return { message: { id: mid, mine: true, text, at } };
});
on('POST', '/bookings/:id/rate', 'user', async (c) => {
  const b = await getBooking(c);
  if (b.status !== 'confirmed') throw bad('Only completed rides can be rated');
  const r = await getRide(c.env, b.ride_id);
  if (!hasDeparted(r, b.trip_date)) throw bad('You can rate after the ride');
  const stars = int(c.body.stars, 'Stars', 1, 5);
  const tags = Array.isArray(c.body.tags) ? c.body.tags.filter((t: unknown) => typeof t === 'string').slice(0, 6).map((t: string) => t.slice(0, 30)) : [];
  const comment = str(c.body.comment, 'Review', 400, false);
  const to = b.passenger_id === c.me!.id ? b.driver_id : b.passenger_id;
  const res = await run(c.env, 'INSERT OR IGNORE INTO ratings (id,booking_id,from_id,to_id,stars,tags,comment,created_at) VALUES (?,?,?,?,?,?,?,?)', id('g'), b.id, c.me!.id, to, stars, JSON.stringify(tags), comment, nowIso());
  if (!res.meta.changes) throw bad('You have already rated this ride');
  await run(c.env, 'UPDATE users SET rating_sum=rating_sum+?, rating_count=rating_count+1 WHERE id=?', stars, to);
  await notify(c.env, to, 'New rating', `${firstName(c.me!.name)} rated you ${stars} star${stars > 1 ? 's' : ''}.`, 'profile');
  return { ok: true };
});

// ---------- trips ----------
on('GET', '/trips', 'user', async (c) => {
  const me = c.me!, today = todayIST();
  const myRides = await many(c.env, "SELECT * FROM rides WHERE driver_id=? AND (status='active' OR created_at>?) ORDER BY created_at DESC LIMIT 60", me.id, addDays(today, -60));
  const driverBookings = myRides.length
    ? await many(
        c.env,
        `SELECT b.*, u.name, u.photo_id, u.rating_sum, u.rating_count FROM bookings b JOIN users u ON u.id=b.passenger_id WHERE b.driver_id=? AND b.trip_date>=? ORDER BY b.trip_date, b.created_at`,
        me.id, addDays(today, -60),
      )
    : [];
  const upcoming: U[] = [], past: U[] = [];
  for (const r of myRides) {
    const bs = driverBookings.filter((b) => b.ride_id === r.id);
    const view = (date: string) => ({
      role: 'driver',
      ride: rideView(r, { date, departed: hasDeparted(r, date) }),
      date,
      bookings: bs
        .filter((b) => b.trip_date === date)
        .map((b) => ({ id: b.id, status: b.status, seats: b.seats, passenger: { id: b.passenger_id, name: b.name, photo: fileUrl(b.photo_id), rating: b.rating_count ? Math.round((b.rating_sum / b.rating_count) * 10) / 10 : null } })),
    });
    if (r.status === 'active') {
      const next = rideDates(r, today, 30).filter((d) => !hasDeparted(r, d));
      if (r.kind === 'city') {
        if (next.length) upcoming.push(view(next[0]));
        else past.push(view(r.date));
      } else {
        // Commute: the next run, plus any other day that already has passengers.
        const withPeople = new Set(bs.filter((b) => ['pending', 'confirmed'].includes(b.status) && next.includes(b.trip_date)).map((b) => b.trip_date));
        if (next.length) withPeople.add(next[0]);
        for (const d of [...withPeople].sort()) upcoming.push(view(d));
      }
    } else if (r.kind === 'city') past.push(view(r.date));
    else past.push(view(r.start_date));
    // Commute days already done with passengers
    if (r.kind === 'commute') {
      const doneDays = [...new Set(bs.filter((b) => b.status === 'confirmed' && hasDeparted(r, b.trip_date)).map((b) => b.trip_date))].sort().reverse().slice(0, 10);
      for (const d of doneDays) past.push(view(d));
    }
  }
  const pb = await many(
    c.env,
    `SELECT b.*, r.from_name, r.from_city, r.to_name, r.to_city, r.time, r.kind, u.name AS d_name, u.photo_id AS d_photo FROM bookings b JOIN rides r ON r.id=b.ride_id JOIN users u ON u.id=b.driver_id
     WHERE b.passenger_id=? ORDER BY b.trip_date DESC, b.created_at DESC LIMIT 80`,
    me.id,
  );
  for (const b of pb) {
    const item = {
      role: 'passenger',
      date: b.trip_date,
      booking: { id: b.id, status: b.status, seats: b.seats, price: b.price },
      ride: { id: b.ride_id, kind: b.kind, fromName: b.from_name, fromCity: b.from_city, toName: b.to_name, toCity: b.to_city, time: b.time },
      driver: { id: b.driver_id, name: firstName(b.d_name), photo: fileUrl(b.d_photo) },
    };
    const departed = hasDeparted({ time: b.time }, b.trip_date);
    if (['pending', 'confirmed'].includes(b.status) && !departed) upcoming.push(item);
    else past.push(item);
  }
  const key = (x: U) => `${x.date} ${x.ride.time}`;
  upcoming.sort((a, b) => key(a).localeCompare(key(b)));
  past.sort((a, b) => key(b).localeCompare(key(a)));
  return { upcoming, past: past.slice(0, 60) };
});

// ---------- earnings ----------
on('GET', '/earnings', 'user', async (c) => {
  const month = /^\d{4}-\d{2}$/.test(c.url.searchParams.get('month') || '') ? c.url.searchParams.get('month')! : todayIST().slice(0, 7);
  const rows = await many(
    c.env,
    `SELECT b.trip_date, b.ride_id, r.from_city, r.to_city, r.from_name, r.to_name, r.time, SUM(b.seats) AS people, SUM(b.seats*b.price) AS amount
     FROM bookings b JOIN rides r ON r.id=b.ride_id WHERE b.driver_id=? AND b.status='confirmed' AND substr(b.trip_date,1,7)=?
     GROUP BY b.ride_id, b.trip_date ORDER BY b.trip_date DESC`,
    c.me!.id, month,
  );
  const done = rows.filter((r) => hasDeparted(r, r.trip_date));
  return {
    month,
    total: done.reduce((s, r) => s + r.amount, 0),
    rides: done.length,
    passengers: done.reduce((s, r) => s + r.people, 0),
    items: done.map((r) => ({ date: r.trip_date, from: r.from_city === r.to_city ? r.from_name.split(',')[0] : r.from_city, to: r.from_city === r.to_city ? r.to_name.split(',')[0] : r.to_city, passengers: r.people, amount: r.amount })),
  };
});

// ---------- notifications ----------
on('GET', '/notifications', 'user', async (c) => {
  const list = await many(c.env, 'SELECT id,title,body,go,read,created_at FROM notifications WHERE user_id=? ORDER BY created_at DESC LIMIT 60', c.me!.id);
  return { notifications: list.map((n) => ({ id: n.id, title: n.title, body: n.body, go: n.go, read: !!n.read, at: n.created_at })) };
});
on('POST', '/notifications/read', 'user', async (c) => {
  if (typeof c.body.id === 'string') await run(c.env, 'UPDATE notifications SET read=1 WHERE user_id=? AND id=?', c.me!.id, c.body.id);
  else if (typeof c.body.go === 'string') await run(c.env, 'UPDATE notifications SET read=1 WHERE user_id=? AND go=?', c.me!.id, c.body.go);
  else await run(c.env, 'UPDATE notifications SET read=1 WHERE user_id=?', c.me!.id);
  return { ok: true };
});

// ---------- reports & support ----------
on('POST', '/reports', 'user', async (c) => {
  const against = str(c.body.againstId, 'Person', 40);
  if (against === c.me!.id) throw bad('You cannot report yourself');
  await getUser(c.env, against);
  const reason = str(c.body.reason, 'Reason', 80);
  const recent = await one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM reports WHERE reporter_id=? AND created_at>?', c.me!.id, new Date(Date.now() - 86400_000).toISOString());
  if ((recent?.n || 0) >= 10) throw bad('Too many reports today. Please contact support');
  await run(c.env, 'INSERT INTO reports (id,reporter_id,against_id,booking_id,reason,details,status,created_at) VALUES (?,?,?,?,?,?,?,?)', id('p'), c.me!.id, against, c.body.bookingId || null, reason, str(c.body.details, 'Details', 1000, false), 'new', nowIso());
  return { ok: true };
});
on('GET', '/support', 'user', async (c) => {
  const msgs = await many(c.env, 'SELECT id, from_admin, text, created_at FROM support WHERE user_id=? ORDER BY created_at ASC LIMIT 300', c.me!.id);
  return { messages: msgs.map((m) => ({ id: m.id, fromSupport: !!m.from_admin, text: m.text, at: m.created_at })) };
});
on('POST', '/support', 'user', async (c) => {
  const text = str(c.body.text, 'Message', 1500);
  await run(c.env, 'INSERT INTO support (id,user_id,from_admin,text,created_at,read) VALUES (?,?,0,?,?,0)', id('s'), c.me!.id, text, nowIso());
  return { ok: true };
});

// ---------- admin ----------
on('GET', '/admin/stats', 'admin', async (c) => {
  const today = todayIST();
  const ids = await one<{ n: number }>(c.env, "SELECT COUNT(*) AS n FROM users WHERE deleted=0 AND id_status='pending'");
  const today0 = todayIST();
  const liveAds = await one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM ads WHERE active=1 AND (start_date IS NULL OR start_date<=?) AND (end_date IS NULL OR end_date>=?)', today0, today0);
  const [users, rides, bookings, pending, reports, support] = await Promise.all([
    one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM users WHERE deleted=0'),
    one<{ n: number }>(c.env, "SELECT COUNT(*) AS n FROM rides WHERE status='active'"),
    one<{ n: number }>(c.env, `SELECT COUNT(*) AS n FROM bookings WHERE trip_date=? AND status IN ${ACTIVE}`, today),
    one<{ n: number; oldest: string }>(c.env, "SELECT COUNT(*) AS n, MIN(d.submitted_at) AS oldest FROM users u JOIN driver_docs d ON d.user_id=u.id WHERE u.driver_status='pending'"),
    one<{ n: number }>(c.env, "SELECT COUNT(*) AS n FROM reports WHERE status<>'closed'"),
    one<{ n: number }>(c.env, 'SELECT COUNT(DISTINCT user_id) AS n FROM support WHERE from_admin=0 AND read=0'),
  ]);
  return { users: users?.n || 0, activeRides: rides?.n || 0, bookingsToday: bookings?.n || 0, pendingDrivers: pending?.n || 0, oldestPending: pending?.oldest || null, openReports: reports?.n || 0, supportWaiting: support?.n || 0, pendingIds: ids?.n || 0, liveAds: liveAds?.n || 0, festival: await activeFestival(c.env) };
});
on('GET', '/admin/drivers', 'admin', async (c) => {
  const status = c.url.searchParams.get('status') || 'pending';
  const rows = await many(c.env, 'SELECT u.id, u.name, u.phone, u.photo_id, u.driver_status, d.submitted_at, d.car_model FROM users u JOIN driver_docs d ON d.user_id=u.id WHERE u.driver_status=? ORDER BY d.submitted_at ASC LIMIT 200', status);
  return { drivers: rows.map((r) => ({ id: r.id, name: r.name, phone: r.phone, photo: fileUrl(r.photo_id), status: r.driver_status, submittedAt: r.submitted_at, car: r.car_model })) };
});
on('GET', '/admin/drivers/:id', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  const d = await one(c.env, 'SELECT * FROM driver_docs WHERE user_id=?', u.id);
  const files = await many(c.env, 'SELECT id, kind FROM files WHERE owner_id=?', u.id);
  return {
    user: { ...publicUser(u), email: u.email, phone: u.phone, gender: u.gender, dob: u.dob, age: u.dob ? ageOn(u.dob) : null, createdAt: u.created_at, status: u.driver_status, note: u.driver_note },
    docs: d ? { aadhaarLast4: d.aadhaar_last4, pan: d.pan, dlNumber: d.dl_number, carModel: d.car_model, carColor: d.car_color, carNumber: d.car_number, submittedAt: d.submitted_at } : null,
    files: Object.fromEntries(files.map((f) => [f.kind, fileUrl(f.id)])),
  };
});
on('POST', '/admin/drivers/:id/approve', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  if (u.driver_status !== 'pending') throw bad('This request is not waiting');
  await run(c.env, "UPDATE users SET driver_status='approved', driver_note=NULL WHERE id=?", u.id);
  await run(c.env, 'UPDATE driver_docs SET reviewed_at=?, reviewed_by=? WHERE user_id=?', nowIso(), c.me!.email, u.id);
  await notify(c.env, u.id, 'You are a verified driver', 'Your documents are approved. You can now offer rides on HopHop.', 'offer');
  return { ok: true };
});
on('POST', '/admin/drivers/:id/reject', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  if (u.driver_status !== 'pending') throw bad('This request is not waiting');
  const note = str(c.body.note, 'Reason', 300);
  await run(c.env, "UPDATE users SET driver_status='rejected', driver_note=? WHERE id=?", note, u.id);
  await run(c.env, 'UPDATE driver_docs SET reviewed_at=?, reviewed_by=? WHERE user_id=?', nowIso(), c.me!.email, u.id);
  await notify(c.env, u.id, 'Driver verification not approved', note, 'driver');
  return { ok: true };
});
on('POST', '/admin/drivers/:id/revoke', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  const note = str(c.body.note, 'Reason', 300);
  await run(c.env, "UPDATE users SET driver_status='rejected', driver_note=? WHERE id=?", note, u.id);
  await run(c.env, "UPDATE rides SET status='cancelled' WHERE driver_id=? AND status='active'", u.id);
  await notify(c.env, u.id, 'Driver access removed', note, 'driver');
  return { ok: true };
});
on('GET', '/admin/ids', 'admin', async (c) => {
  const status = c.url.searchParams.get('status') || 'pending';
  const rows = await many(c.env, 'SELECT id, name, phone, photo_id, id_type, id_submitted_at FROM users WHERE deleted=0 AND id_status=? ORDER BY id_submitted_at ASC LIMIT 200', status);
  return { members: rows.map((r) => ({ id: r.id, name: r.name, phone: r.phone, photo: fileUrl(r.photo_id), type: r.id_type, submittedAt: r.id_submitted_at })) };
});
on('GET', '/admin/ids/:id', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  const files = await many(c.env, 'SELECT id, kind FROM files WHERE owner_id=? AND kind IN (?,?,?)', u.id, ...ID_KINDS);
  return {
    user: { ...publicUser(u), email: u.email, phone: u.phone, gender: u.gender, dob: u.dob, age: u.dob ? ageOn(u.dob) : null, status: u.id_status, type: u.id_type, note: u.id_note, submittedAt: u.id_submitted_at },
    files: Object.fromEntries(files.map((f) => [f.kind, fileUrl(f.id)])),
  };
});
on('POST', '/admin/ids/:id/approve', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  if (u.id_status !== 'pending') throw bad('This request is not waiting');
  await run(c.env, "UPDATE users SET id_status='approved', id_note=NULL WHERE id=?", u.id);
  await notify(c.env, u.id, 'Your ID is verified', 'You now have the Verified ID badge on your profile.', 'profile');
  return { ok: true };
});
on('POST', '/admin/ids/:id/reject', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  if (u.id_status !== 'pending') throw bad('This request is not waiting');
  const note = str(c.body.note, 'Reason', 300);
  await run(c.env, "UPDATE users SET id_status='rejected', id_note=? WHERE id=?", note, u.id);
  await notify(c.env, u.id, 'ID verification not approved', note, 'id');
  return { ok: true };
});
on('GET', '/admin/reports', 'admin', async (c) => {
  const all = c.url.searchParams.get('status') === 'all';
  const rows = await many(
    c.env,
    `SELECT p.*, a.name AS a_name, r.name AS r_name FROM reports p LEFT JOIN users a ON a.id=p.against_id LEFT JOIN users r ON r.id=p.reporter_id ${all ? '' : "WHERE p.status<>'closed'"} ORDER BY p.created_at DESC LIMIT 200`,
  );
  return { reports: rows.map((p) => ({ id: p.id, reason: p.reason, details: p.details, status: p.status, note: p.admin_note, at: p.created_at, against: { id: p.against_id, name: p.a_name }, reporter: { id: p.reporter_id, name: p.r_name }, bookingId: p.booking_id })) };
});
on('POST', '/admin/reports/:id', 'admin', async (c) => {
  const status = ['new', 'checking', 'closed'].includes(c.body.status) ? c.body.status : null;
  if (!status) throw bad('Choose a status');
  const res = await run(c.env, 'UPDATE reports SET status=?, admin_note=? WHERE id=?', status, str(c.body.note, 'Note', 500, false), c.params.id);
  if (!res.meta.changes) throw notFound();
  return { ok: true };
});
on('GET', '/admin/users', 'admin', async (c) => {
  const q = `%${(c.url.searchParams.get('q') || '').trim().toLowerCase()}%`;
  const rows = await many(c.env, 'SELECT * FROM users WHERE deleted=0 AND (lower(name) LIKE ? OR lower(email) LIKE ? OR phone LIKE ?) ORDER BY created_at DESC LIMIT 100', q, q, q);
  return { users: rows.map((u) => ({ ...publicUser(u), email: u.email, phone: u.phone, blocked: !!u.blocked, driverStatus: u.driver_status, createdAt: u.created_at })) };
});
on('GET', '/admin/users/:id', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  const rides = await one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM rides WHERE driver_id=?', u.id);
  const bookings = await one<{ n: number }>(c.env, 'SELECT COUNT(*) AS n FROM bookings WHERE passenger_id=?', u.id);
  const reports = await many(c.env, 'SELECT reason, status, created_at FROM reports WHERE against_id=? ORDER BY created_at DESC LIMIT 20', u.id);
  return {
    user: { ...publicUser(u), email: u.email, phone: u.phone, gender: u.gender, dob: u.dob, blocked: !!u.blocked, driverStatus: u.driver_status, createdAt: u.created_at, lastSeen: u.last_seen },
    ridesOffered: rides?.n || 0,
    bookingsMade: bookings?.n || 0,
    reports,
  };
});
on('POST', '/admin/users/:id/block', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.id);
  if (isAdminEmail(c.env, u.email)) throw bad('Admins cannot be blocked');
  const blocked = bool(c.body.blocked);
  await run(c.env, 'UPDATE users SET blocked=? WHERE id=?', blocked ? 1 : 0, u.id);
  if (blocked) {
    await run(c.env, "UPDATE rides SET status='cancelled' WHERE driver_id=? AND status='active'", u.id);
    const bs = await many(c.env, `SELECT * FROM bookings WHERE (driver_id=? OR passenger_id=?) AND trip_date>=? AND status IN ${ACTIVE}`, u.id, u.id, todayIST());
    for (const b of bs) {
      await run(c.env, "UPDATE bookings SET status='cancelled', updated_at=? WHERE id=?", nowIso(), b.id);
      const other = b.driver_id === u.id ? b.passenger_id : b.driver_id;
      await notify(c.env, other, 'Booking cancelled', `Your ride on ${b.trip_date} was cancelled by HopHop for safety reasons.`, 'trips');
    }
  }
  return { ok: true };
});
on('GET', '/admin/support', 'admin', async (c) => {
  const rows = await many(
    c.env,
    `SELECT s.user_id, u.name, u.photo_id, MAX(s.created_at) AS last_at, SUM(CASE WHEN s.from_admin=0 AND s.read=0 THEN 1 ELSE 0 END) AS unread,
     (SELECT text FROM support x WHERE x.user_id=s.user_id ORDER BY created_at DESC LIMIT 1) AS last_text
     FROM support s JOIN users u ON u.id=s.user_id GROUP BY s.user_id ORDER BY unread DESC, last_at DESC LIMIT 200`,
  );
  return { threads: rows.map((r) => ({ userId: r.user_id, name: r.name, photo: fileUrl(r.photo_id), lastAt: r.last_at, lastText: r.last_text, unread: r.unread })) };
});
on('GET', '/admin/support/:uid', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.uid);
  await run(c.env, 'UPDATE support SET read=1 WHERE user_id=? AND from_admin=0', u.id);
  const msgs = await many(c.env, 'SELECT id, from_admin, text, created_at FROM support WHERE user_id=? ORDER BY created_at ASC LIMIT 300', u.id);
  return { user: publicUser(u), messages: msgs.map((m) => ({ id: m.id, fromSupport: !!m.from_admin, text: m.text, at: m.created_at })) };
});
on('POST', '/admin/support/:uid', 'admin', async (c) => {
  const u = await getUser(c.env, c.params.uid);
  const text = str(c.body.text, 'Message', 1500);
  await run(c.env, 'INSERT INTO support (id,user_id,from_admin,text,created_at,read) VALUES (?,?,1,?,?,0)', id('s'), u.id, text, nowIso());
  await notify(c.env, u.id, 'Reply from HopHop support', text.slice(0, 80), 'support');
  return { ok: true };
});

// ---------- dispatcher ----------
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, content-type, x-hh-client', 'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS' };

export async function handle(req: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
  const url = new URL(req.url);
  if (req.method === 'OPTIONS') return new Response(null, { headers: CORS });
  const page = legalPage(url.pathname);
  if (page) return new Response(page, { headers: { 'content-type': 'text/html; charset=utf-8' } });
  if (url.pathname === '/' || url.pathname === '') return Response.redirect(url.origin + '/privacy', 302);
  if (!url.pathname.startsWith('/api/')) return json({ error: 'Not found' }, 404);
  const path = url.pathname.slice(4);
  try {
    await ensureSchema(env);
    if (path === '/config') return json({ googleClientId: (env.GOOGLE_CLIENT_IDS || '').split(',')[0].trim() || null, maps: !!env.OLA_MAPS_KEY });
    if (path === '/health') return json({ ok: true, google: !!env.GOOGLE_CLIENT_IDS, maps: !!env.OLA_MAPS_KEY, secret: (env.JWT_SECRET || '').length >= 16 });
    const route = routes.find((r) => r.method === req.method && r.re.test(path));
    if (!route) throw notFound();
    const m = path.match(route.re)!;
    const params: Record<string, string> = {};
    route.keys.forEach((k, i) => (params[k] = decodeURIComponent(m[i + 1])));
    let body: any = {};
    if (req.method === 'POST' || req.method === 'PUT') {
      const text = await req.text();
      if (text.length > 1_000_000) throw bad('Request is too big');
      if (text) {
        try {
          body = JSON.parse(text);
        } catch {
          throw bad('Bad request');
        }
      }
      if (typeof body !== 'object' || body === null) body = {};
    }
    const c: Ctx = { env, req, url, params, body, claims: null, me: null, adminApp: req.headers.get('x-hh-client') === 'admin', bg: (p) => ctx?.waitUntil(p) };
    if (route.auth !== 'none') {
      const h = req.headers.get('authorization') || '';
      if (!h.startsWith('Bearer ')) throw unauthorized();
      c.claims = await verifyToken(env, h.slice(7));
      const me = await one(env, 'SELECT * FROM users WHERE id=?', c.claims.uid);
      if (!me || me.deleted) throw unauthorized();
      if (me.blocked) throw new HttpError(403, 'Your account is blocked. Please contact HopHop support', 'BLOCKED');
      c.me = me;
      if (route.auth === 'admin' && !(c.claims.adm && isAdminEmail(env, me.email))) throw forbidden('Admins only');
    }
    const out = await route.h(c);
    return out instanceof Response ? out : json(out);
  } catch (e) {
    if (e instanceof HttpError) return json({ error: e.message, code: e.code }, e.status);
    const ref = Math.random().toString(36).slice(2, 8).toUpperCase();
    console.error('ERR', ref, e);
    return json({ error: `Something went wrong. Error ID: ${ref}`, code: 'SERVER' }, 500);
  }
}
