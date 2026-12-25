// The parts of the push sender that need no network, so they can be tested with plain Node:  node tests/tools/push_test.mjs
// index.ts (the Supabase Edge Function) uses these and does the talking.

/** A link may travel in a push only if it is one of the website's own pages ("#assignment-3", "#my/family"). Anything else is dropped. */
export const LINK_RE = /^#[A-Za-z0-9/_.-]{1,200}$/;
export const safeLink = link => (typeof link === 'string' && LINK_RE.test(link) ? link : '');

const clip = (s, n) => {
  const t = String(s ?? '').replace(/\s+/g, ' ').trim();
  return t.length <= n ? t : t.slice(0, n - 1).trimEnd() + '…';
};

/**
 * The FCM v1 message for one notification on one phone. `n` is what render_notification() returned, already in the reader's language.
 * The title and body show on the lock screen, so they are clipped; the link rides in `data` so the app opens the right page.
 */
export function buildMessage(token, n) {
  const link = safeLink(n.link);
  return {
    message: {
      token,
      notification: { title: clip(n.title, 80), body: clip(n.body, 200) },
      data: link ? { link } : {},
      android: { priority: 'HIGH', notification: { channel_id: 'askolar' } },
      apns: { payload: { aps: { sound: 'default' } } },
    },
  };
}

/**
 * What an FCM answer means for this one phone:
 *  sent  - it was accepted
 *  dead  - the token is no longer valid (app removed, token changed): forget it
 *  retry - FCM or the network had a problem: try again later
 *  stop  - our own setup is wrong (bad key, wrong project): stop the whole run and keep every row pending
 *  bad   - FCM refused this message for another reason: do not retry it
 */
export function classifyFcm(status, body) {
  if (status >= 200 && status < 300) return 'sent';
  const err = body && body.error ? body.error : {};
  const code = ((err.details || []).find(d => d && d.errorCode) || {}).errorCode || err.status || '';
  if (code === 'UNREGISTERED' || status === 404) return 'dead';
  if (code === 'INVALID_ARGUMENT' && /token/i.test(String(err.message || ''))) return 'dead';
  if (status === 401 || status === 403 || code === 'SENDER_ID_MISMATCH' || code === 'THIRD_PARTY_AUTH_ERROR') return 'stop';
  if (status === 429 || status >= 500 || code === 'UNAVAILABLE' || code === 'INTERNAL' || code === 'QUOTA_EXCEEDED') return 'retry';
  return 'bad';
}

/** One row's final state after trying every phone the person has. A person with no phone left is "skipped", not "failed". */
export function outcome(results, attempts, maxAttempts = 5) {
  if (!results.length) return { status: 'skipped', error: 'no phone registered' };
  if (results.some(r => r === 'sent')) return { status: 'sent', error: null };
  if (results.every(r => r === 'dead')) return { status: 'skipped', error: 'every phone was removed' };
  if (results.some(r => r === 'retry') && attempts + 1 < maxAttempts) return { status: 'pending', error: 'will try again' };
  return { status: 'failed', error: results.includes('retry') ? 'gave up after several tries' : 'refused' };
}

/** Compares two secrets without stopping at the first different letter. */
export function safeEqual(a, b) {
  const x = new TextEncoder().encode(String(a ?? '')), y = new TextEncoder().encode(String(b ?? ''));
  let d = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) d |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return d === 0;
}

export const b64url = input => {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : new Uint8Array(input);
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
};

/** The service account key as FCM wants it: only the PEM body, as bytes. */
export function pemToDer(pem) {
  const body = String(pem).replace(/-----[A-Z ]+-----/g, '').replace(/\s+/g, '');
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** The claims of the sign-in request to Google (valid for one hour, for the messaging scope only). */
export const jwtClaims = (sa, nowSeconds) => ({
  iss: sa.client_email,
  scope: 'https://www.googleapis.com/auth/firebase.messaging',
  aud: 'https://oauth2.googleapis.com/token',
  iat: nowSeconds,
  exp: nowSeconds + 3600,
});

/** Reads the FCM_SERVICE_ACCOUNT secret. Returns null (never throws, never echoes the secret) when it is missing or not usable. */
export function parseServiceAccount(raw) {
  try {
    const sa = JSON.parse(raw || '');
    return sa && typeof sa.client_email === 'string' && typeof sa.private_key === 'string' && sa.private_key.includes('PRIVATE KEY') ? sa : null;
  } catch { return null; }
}
