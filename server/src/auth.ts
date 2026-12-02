import { b64url, fromB64url, unauthorized, bad, type Env } from './util';

const enc = new TextEncoder();

async function hmacKey(secret: string) {
  return crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign', 'verify']);
}

function secretOf(env: Env): string {
  const s = env.JWT_SECRET || '';
  if (s.length < 16) throw new Error('JWT_SECRET is missing or shorter than 16 characters');
  return s;
}

export interface Claims { uid: string; adm?: 1; exp: number }

export async function signToken(env: Env, claims: Omit<Claims, 'exp'>, days = 60): Promise<string> {
  const head = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64url(JSON.stringify({ ...claims, exp: Math.floor(Date.now() / 1000) + days * 86400 }));
  const sig = new Uint8Array(await crypto.subtle.sign('HMAC', await hmacKey(secretOf(env)), enc.encode(`${head}.${body}`)));
  return `${head}.${body}.${b64url(sig)}`;
}

export async function verifyToken(env: Env, token: string): Promise<Claims> {
  const parts = token.split('.');
  if (parts.length !== 3) throw unauthorized();
  const ok = await crypto.subtle.verify('HMAC', await hmacKey(secretOf(env)), fromB64url(parts[2]), enc.encode(`${parts[0]}.${parts[1]}`));
  if (!ok) throw unauthorized();
  let c: Claims;
  try {
    c = JSON.parse(new TextDecoder().decode(fromB64url(parts[1])));
  } catch {
    throw unauthorized();
  }
  if (!c.uid || !c.exp || c.exp < Date.now() / 1000) throw unauthorized();
  return c;
}

// ---------- Google ID token ----------
interface Jwk { kid: string; n: string; e: string; kty: string; alg?: string }
let jwks: { at: number; keys: Jwk[] } | null = null;

async function googleKeys(force = false): Promise<Jwk[]> {
  if (!force && jwks && Date.now() - jwks.at < 3600_000) return jwks.keys;
  const r = await fetch('https://www.googleapis.com/oauth2/v3/certs');
  if (!r.ok) throw new Error('Could not load Google keys');
  const j = (await r.json()) as { keys: Jwk[] };
  jwks = { at: Date.now(), keys: j.keys };
  return j.keys;
}

export interface GoogleProfile { sub: string; email: string; name: string; picture: string | null }

export async function verifyGoogle(env: Env, idToken: string): Promise<GoogleProfile> {
  if (env.DEV_LOGIN === '1' && idToken.startsWith('dev:')) {
    // Local tests only: "dev:<sub>:<email>:<name>"
    const [, sub, email, name] = idToken.split(':');
    return { sub, email, name: name || 'Test User', picture: null };
  }
  const audiences = (env.GOOGLE_CLIENT_IDS || '').split(',').map((s) => s.trim()).filter(Boolean);
  if (!audiences.length) throw bad('Google login is not set up yet', 'GOOGLE_NOT_SET');
  const parts = idToken.split('.');
  if (parts.length !== 3) throw unauthorized('Google login failed. Please try again');
  let head: { kid?: string; alg?: string }, p: Record<string, any>;
  try {
    head = JSON.parse(new TextDecoder().decode(fromB64url(parts[0])));
    p = JSON.parse(new TextDecoder().decode(fromB64url(parts[1])));
  } catch {
    throw unauthorized('Google login failed. Please try again');
  }
  if (head.alg !== 'RS256') throw unauthorized('Google login failed. Please try again');
  let key = (await googleKeys()).find((k) => k.kid === head.kid);
  if (!key) key = (await googleKeys(true)).find((k) => k.kid === head.kid);
  if (!key) throw unauthorized('Google login failed. Please try again');
  const ck = await crypto.subtle.importKey('jwk', { kty: 'RSA', n: key.n, e: key.e, alg: 'RS256', ext: true }, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', ck, fromB64url(parts[2]), enc.encode(`${parts[0]}.${parts[1]}`));
  if (!ok) throw unauthorized('Google login failed. Please try again');
  if (!['https://accounts.google.com', 'accounts.google.com'].includes(p.iss)) throw unauthorized('Google login failed. Please try again');
  if (!audiences.includes(p.aud)) throw unauthorized('Google login failed. Please try again');
  if (!p.exp || p.exp < Date.now() / 1000 - 60) throw unauthorized('Google login expired. Please try again');
  if (!p.email || p.email_verified === false || p.email_verified === 'false') throw unauthorized('Your Google email is not verified');
  return { sub: String(p.sub), email: String(p.email).toLowerCase(), name: String(p.name || p.email.split('@')[0]), picture: p.picture || null };
}

export function isAdminEmail(env: Env, email: string | null | undefined): boolean {
  if (!email) return false;
  return (env.ADMIN_EMAILS || '').split(',').map((s) => s.trim().toLowerCase()).filter(Boolean).includes(email.toLowerCase());
}
