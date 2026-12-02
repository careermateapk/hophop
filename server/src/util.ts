export interface Env {
  DB: D1Database;
  JWT_SECRET?: string;
  GOOGLE_CLIENT_IDS?: string; // comma separated (the Web client ID used as serverClientId)
  ADMIN_EMAILS?: string; // comma separated
  OLA_MAPS_KEY?: string;
  DEV_LOGIN?: string; // "1" only in local tests
}

export class HttpError extends Error {
  constructor(public status: number, message: string, public code = 'ERROR') {
    super(message);
  }
}
export const bad = (m: string, code = 'BAD_REQUEST') => new HttpError(400, m, code);
export const unauthorized = (m = 'Please log in again') => new HttpError(401, m, 'UNAUTHORIZED');
export const forbidden = (m = 'Not allowed') => new HttpError(403, m, 'FORBIDDEN');
export const notFound = (m = 'Not found') => new HttpError(404, m, 'NOT_FOUND');

export const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });

export function id(prefix = ''): string {
  const b = new Uint8Array(12);
  crypto.getRandomValues(b);
  return prefix + Array.from(b, (x) => x.toString(36).padStart(2, '0')).join('').slice(0, 18);
}

export const nowIso = () => new Date().toISOString();

/** Today's date in India (YYYY-MM-DD). */
export function todayIST(d = new Date()): string {
  return new Date(d.getTime() + 330 * 60000).toISOString().slice(0, 10);
}
/** Current time in India (HH:MM). */
export function timeIST(d = new Date()): string {
  return new Date(d.getTime() + 330 * 60000).toISOString().slice(11, 16);
}
/** 0 = Monday … 6 = Sunday for a YYYY-MM-DD date. */
export function weekday(date: string): number {
  const d = new Date(date + 'T00:00:00Z').getUTCDay(); // 0 = Sunday
  return (d + 6) % 7;
}
export function addDays(date: string, n: number): string {
  const d = new Date(date + 'T00:00:00Z');
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}
export const isDate = (s: unknown): s is string => typeof s === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(s) && !isNaN(Date.parse(s + 'T00:00:00Z'));
export const isTime = (s: unknown): s is string => typeof s === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(s);

export function str(v: unknown, field: string, max = 200, required = true): string {
  if (v === undefined || v === null || v === '') {
    if (required) throw bad(`${field} is required`);
    return '';
  }
  if (typeof v !== 'string') throw bad(`${field} must be text`);
  const s = v.trim();
  if (required && !s) throw bad(`${field} is required`);
  if (s.length > max) throw bad(`${field} is too long`);
  return s;
}
export function int(v: unknown, field: string, min: number, max: number): number {
  const n = typeof v === 'string' ? Number(v) : v;
  if (typeof n !== 'number' || !Number.isInteger(n) || n < min || n > max) throw bad(`${field} must be between ${min} and ${max}`);
  return n;
}
export const bool = (v: unknown) => v === true || v === 1 || v === '1' || v === 'true';

export function ageOn(dob: string, today = todayIST()): number {
  const [y, m, d] = dob.split('-').map(Number);
  const [ty, tm, td] = today.split('-').map(Number);
  let a = ty - y;
  if (tm < m || (tm === m && td < d)) a--;
  return a;
}

export function b64ToBytes(b64: string): Uint8Array<ArrayBuffer> {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
export function bytesToB64(b: Uint8Array): string {
  let s = '';
  for (let i = 0; i < b.length; i += 0x8000) s += String.fromCharCode(...b.subarray(i, i + 0x8000));
  return btoa(s);
}
export function b64url(b: Uint8Array | string): string {
  const bytes = typeof b === 'string' ? new TextEncoder().encode(b) : b;
  return bytesToB64(bytes).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
export function fromB64url(s: string): Uint8Array<ArrayBuffer> {
  s = s.replace(/-/g, '+').replace(/_/g, '/');
  while (s.length % 4) s += '=';
  return b64ToBytes(s);
}

/** JPEG or PNG check by the first bytes. */
export function imageMime(bytes: Uint8Array): string | null {
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) return 'image/jpeg';
  if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) return 'image/png';
  return null;
}

export const PAN_RE = /^[A-Z]{5}[0-9]{4}[A-Z]$/;
export const PHONE_RE = /^[6-9]\d{9}$/;
export const VEHICLE_RE = /^[A-Z]{2}\s?\d{1,2}\s?[A-Z]{0,3}\s?\d{1,4}$/;
