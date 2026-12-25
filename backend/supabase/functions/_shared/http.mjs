// What every API endpoint shares: one error shape, safe body reading, CORS, and the addresses.
// Runtime-neutral (web Request and Response only), so Node tests it and Supabase Edge runs it.

export const CODES = {
  unauthenticated: 401, forbidden: 403, age_rule: 403, not_found: 404, invalid: 422, conflict: 409,
  too_large: 413, payment_failed: 402, rate_limited: 429, not_enabled: 503, unavailable: 503, server_error: 500,
};

export class ApiError extends Error {
  constructor(code, message, retryAfter) {
    super(message);
    this.code = code; this.retryAfter = retryAfter;
  }
}

export const json = (body, status = 200, headers = {}) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...headers } });

export const errorResponse = e => {
  const known = e instanceof ApiError && CODES[e.code];
  const code = known ? e.code : 'server_error';
  const body = { code, message: known ? e.message : 'Something went wrong on the server. Please try again.' };
  if (known && e.retryAfter) body.retry_after = e.retryAfter;
  return json(body, CODES[code], body.retry_after ? { 'Retry-After': String(body.retry_after) } : {});
};

export const MAX_BODY = 64 * 1024;
export const readText = async req => {
  const raw = await req.text();
  if (raw.length > MAX_BODY) throw new ApiError('too_large', 'The request is too large.');
  return raw;
};
export const parseJson = raw => {
  if (!raw) return {};
  let b; try { b = JSON.parse(raw); } catch { throw new ApiError('invalid', 'The request is not valid JSON.'); }
  if (!b || typeof b !== 'object' || Array.isArray(b)) throw new ApiError('invalid', 'The request must be a JSON object.');
  return b;
};

export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// The caller's network address, only for limiting anonymous requests (never logged).
export const addressOf = req => (req.headers.get('x-forwarded-for') || '').split(',')[0].trim() || 'unknown';

// Browsers on another address may call the API only from the site itself (and any extra ALLOWED_ORIGINS). Phone apps need no CORS.
export const corsHeaders = (req, env) => {
  const origin = req.headers.get('origin');
  if (!origin) return {};
  const allowed = [env.SITE_URL, ...String(env.ALLOWED_ORIGINS || '').split(',')].map(s => String(s || '').trim().replace(/\/+$/, '')).filter(Boolean);
  if (!allowed.includes(origin)) return {};
  return {
    'Access-Control-Allow-Origin': origin, 'Vary': 'Origin',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'authorization, content-type, idempotency-key, apikey',
    'Access-Control-Max-Age': '86400',
  };
};

// Compare two texts without giving away, by the time taken, how much of them matched.
export const sameText = (a, b) => {
  const x = new TextEncoder().encode(String(a)), y = new TextEncoder().encode(String(b));
  let diff = x.length ^ y.length;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i % (y.length || 1)];
  return diff === 0;
};

export const hmacHex = async (secret, text) => {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return [...new Uint8Array(await crypto.subtle.sign('HMAC', key, enc.encode(text)))].map(b => b.toString(16).padStart(2, '0')).join('');
};

// Error reports and server logs: everything personal cut out.
export const scrub = (v, max = 200) => String(v == null ? '' : v)
  .replace(/eyJ[\w-]{8,}\.[\w-]{8,}\.[\w-]{4,}/g, '[token]')
  .replace(/[\w.+-]+@[\w-]+\.[\w.-]+/g, '[email]')
  .replace(/https?:\/\/[^\s"')]+/g, u => { try { return new URL(u).origin + new URL(u).pathname.replace(/[0-9a-f-]{20,}/gi, ':id'); } catch { return '[url]'; } })
  .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '[id]')
  .replace(/\+?\d[\d ()-]{7,}\d/g, '[number]')
  .replace(/\b[A-Za-z0-9_-]{32,}\b/g, '[secret]')
  .replace(/\s+/g, ' ').trim().slice(0, max);
