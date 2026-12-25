// Who is asking, how often, and whether this request was already carried out.
import { ApiError, addressOf, hmacHex, json } from './http.mjs';

export const bearer = req => {
  const h = req.headers.get('authorization') || '';
  if (/^Bearer\s+/i.test(h)) return h.replace(/^Bearer\s+/i, '').trim();
  return (req.headers.get('x-brana-auth') || '').trim();   // the header the website used before; goes when both apps have moved
};

// The signed-in person, checked with Supabase for every request (a signed-out or removed account is refused at once),
// with their role read from the database, never from the request.
export const signedIn = async (ctx, req) => {
  const token = bearer(req);
  if (!token) throw new ApiError('unauthenticated', 'Please log in.');
  const user = await ctx.db.userOf(token);
  if (!user || !user.id) throw new ApiError('unauthenticated', 'Your session has expired. Please log in again.');
  return { id: user.id, token };
};
export const profileOf = (ctx, id) => ctx.db.one(`/rest/v1/profiles?id=eq.${encodeURIComponent(id)}&select=id,username,role,school_id`);

// rules: [[seconds, max], …]. Counted per person, or per network address for people who are not signed in.
export const limit = async (ctx, req, name, rules, person) => {
  const who = person || `ip:${addressOf(req)}`;
  for (const [seconds, max] of rules) {
    const wait = await ctx.db.rpc('rate_hit', { p_key: `${name}:${seconds}:${who}`, p_seconds: seconds, p_max: max });
    if (wait > 0) throw new ApiError('rate_limited', 'Too many tries. Please wait a little and try again.', wait);
  }
};

// Carries `work` out once for each Idempotency-Key. `keep` decides what may be stored (never a password).
export const once = async (ctx, req, person, raw, work, keep = body => body) => {
  const key = (req.headers.get('idempotency-key') || '').trim();
  if (!key) return work();
  if (key.length < 8 || key.length > 100) throw new ApiError('invalid', 'The Idempotency-Key must have 8 to 100 characters.');
  // a keyed hash: the request may hold a password, and a plain hash of a short password can be guessed
  const hash = await hmacHex(ctx.env.SUPABASE_SERVICE_ROLE_KEY, `${req.method} ${new URL(req.url).pathname} ${raw}`);
  const seen = await ctx.db.rpc('idem_begin', { p_person: person, p_key: key, p_hash: hash });
  if (seen.state === 'done') return json(seen.response, seen.status, { 'Idempotent-Replayed': 'true' });
  if (seen.state === 'busy') throw new ApiError('conflict', 'This request is still being carried out.', 2);
  if (seen.state === 'mismatch') throw new ApiError('conflict', 'This Idempotency-Key was already used for another request.');
  let res;
  try { res = await work(); }
  catch (e) { await ctx.db.rpc('idem_finish', { p_person: person, p_key: key }); throw e; }
  if (res.status < 300) await ctx.db.rpc('idem_finish', { p_person: person, p_key: key, p_status: res.status, p_response: keep(await res.clone().json()) });
  else await ctx.db.rpc('idem_finish', { p_person: person, p_key: key });
  return res;
};
