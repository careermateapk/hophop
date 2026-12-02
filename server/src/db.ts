import type { Env } from './util';

// Tables are created on the first request (no manual database setup needed).
const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY, google_sub TEXT UNIQUE, email TEXT, name TEXT, phone TEXT,
    gender TEXT, dob TEXT, photo_id TEXT, lang TEXT DEFAULT 'en', emergency TEXT DEFAULT '[]',
    driver_status TEXT DEFAULT 'none', driver_note TEXT, blocked INTEGER DEFAULT 0,
    rating_sum INTEGER DEFAULT 0, rating_count INTEGER DEFAULT 0, deleted INTEGER DEFAULT 0,
    created_at TEXT, last_seen TEXT)`,
  `CREATE TABLE IF NOT EXISTS driver_docs (
    user_id TEXT PRIMARY KEY, aadhaar_last4 TEXT, pan TEXT, dl_number TEXT,
    car_model TEXT, car_color TEXT, car_number TEXT, consent_at TEXT, submitted_at TEXT, reviewed_at TEXT, reviewed_by TEXT)`,
  `CREATE TABLE IF NOT EXISTS files (
    id TEXT PRIMARY KEY, owner_id TEXT, kind TEXT, mime TEXT, data TEXT, created_at TEXT)`,
  `CREATE INDEX IF NOT EXISTS files_owner ON files(owner_id, kind)`,
  `CREATE TABLE IF NOT EXISTS rides (
    id TEXT PRIMARY KEY, driver_id TEXT, kind TEXT, from_name TEXT, from_city TEXT, to_name TEXT, to_city TEXT,
    stops TEXT DEFAULT '[]', date TEXT, days TEXT, start_date TEXT, end_date TEXT, time TEXT,
    seats INTEGER, price INTEGER, instant INTEGER, ladies_only INTEGER, no_smoking INTEGER, ac INTEGER, pets INTEGER,
    notes TEXT, status TEXT DEFAULT 'active', created_at TEXT)`,
  `CREATE INDEX IF NOT EXISTS rides_route ON rides(status, from_city, to_city)`,
  `CREATE INDEX IF NOT EXISTS rides_driver ON rides(driver_id, status)`,
  `CREATE TABLE IF NOT EXISTS bookings (
    id TEXT PRIMARY KEY, ride_id TEXT, trip_date TEXT, passenger_id TEXT, driver_id TEXT, seats INTEGER,
    price INTEGER, status TEXT, created_at TEXT, updated_at TEXT)`,
  `CREATE INDEX IF NOT EXISTS bookings_ride ON bookings(ride_id, trip_date, status)`,
  `CREATE INDEX IF NOT EXISTS bookings_passenger ON bookings(passenger_id, trip_date)`,
  `CREATE INDEX IF NOT EXISTS bookings_driver ON bookings(driver_id, trip_date)`,
  `CREATE TABLE IF NOT EXISTS messages (
    id TEXT PRIMARY KEY, booking_id TEXT, sender_id TEXT, text TEXT, created_at TEXT)`,
  `CREATE INDEX IF NOT EXISTS messages_booking ON messages(booking_id, created_at)`,
  `CREATE TABLE IF NOT EXISTS ratings (
    id TEXT PRIMARY KEY, booking_id TEXT, from_id TEXT, to_id TEXT, stars INTEGER, tags TEXT, comment TEXT, created_at TEXT,
    UNIQUE(booking_id, from_id))`,
  `CREATE INDEX IF NOT EXISTS ratings_to ON ratings(to_id, created_at)`,
  `CREATE TABLE IF NOT EXISTS reports (
    id TEXT PRIMARY KEY, reporter_id TEXT, against_id TEXT, booking_id TEXT, reason TEXT, details TEXT,
    status TEXT DEFAULT 'new', admin_note TEXT, created_at TEXT)`,
  `CREATE TABLE IF NOT EXISTS notifications (
    id TEXT PRIMARY KEY, user_id TEXT, title TEXT, body TEXT, go TEXT, read INTEGER DEFAULT 0, created_at TEXT)`,
  `CREATE INDEX IF NOT EXISTS notifications_user ON notifications(user_id, created_at)`,
  `CREATE TABLE IF NOT EXISTS support (
    id TEXT PRIMARY KEY, user_id TEXT, from_admin INTEGER, text TEXT, created_at TEXT, read INTEGER DEFAULT 0)`,
  `CREATE INDEX IF NOT EXISTS support_user ON support(user_id, created_at)`,
  `CREATE TABLE IF NOT EXISTS ads (
    id TEXT PRIMARY KEY, title TEXT, subtitle TEXT, cta TEXT, color TEXT, image_id TEXT, action TEXT, link TEXT,
    start_date TEXT, end_date TEXT, audience TEXT DEFAULT 'all', active INTEGER DEFAULT 1, views INTEGER DEFAULT 0, taps INTEGER DEFAULT 0, created_at TEXT)`,
  `CREATE TABLE IF NOT EXISTS festivals (
    key TEXT PRIMARY KEY, start_date TEXT, end_date TEXT, enabled INTEGER DEFAULT 0, lights INTEGER DEFAULT 1, greeting INTEGER DEFAULT 1, updated_at TEXT)`,
  `CREATE TABLE IF NOT EXISTS blocks (user_id TEXT, blocked_id TEXT, PRIMARY KEY(user_id, blocked_id))`,
];

// New columns for databases created before they existed. "duplicate column" errors are expected and ignored.
const MIGRATIONS = [
  `ALTER TABLE users ADD COLUMN bio TEXT`,
  `ALTER TABLE users ADD COLUMN prefs TEXT DEFAULT '{}'`,
  `ALTER TABLE users ADD COLUMN id_status TEXT DEFAULT 'none'`,
  `ALTER TABLE users ADD COLUMN id_type TEXT`,
  `ALTER TABLE users ADD COLUMN id_note TEXT`,
  `ALTER TABLE users ADD COLUMN id_submitted_at TEXT`,
  `ALTER TABLE bookings ADD COLUMN cancelled_by TEXT`,
  `ALTER TABLE ads ADD COLUMN updated_at TEXT`,
];

let ready: Promise<void> | null = null;
export function ensureSchema(env: Env): Promise<void> {
  if (!ready) {
    ready = env.DB.batch(SCHEMA.map((s) => env.DB.prepare(s)))
      .then(async () => {
        for (const m of MIGRATIONS) {
          try {
            await env.DB.prepare(m).run();
          } catch {
            /* column already there */
          }
        }
      })
    ready.catch(() => (ready = null));
  }
  return ready;
}
export function resetSchemaCache() {
  ready = null;
}

export async function one<T = Record<string, any>>(env: Env, sql: string, ...args: unknown[]): Promise<T | null> {
  return env.DB.prepare(sql).bind(...args).first<T>();
}
export async function many<T = Record<string, any>>(env: Env, sql: string, ...args: unknown[]): Promise<T[]> {
  const r = await env.DB.prepare(sql).bind(...args).all<T>();
  return r.results || [];
}
export async function run(env: Env, sql: string, ...args: unknown[]) {
  return env.DB.prepare(sql).bind(...args).run();
}
