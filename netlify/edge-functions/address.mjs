// One-word addresses (supademy.com/<school>). netlify.toml answers every one of them with the app and status 200, so a search
// engine takes any made-up address for a copy of the home page. This runs in front of that rule and only corrects the answer:
//   a school's address        the app, as before, but not for search engines
//   no such school            the app, which says "School not found", with status 404
//   not a school's name       the 404 page, with status 404
//   a page of the site's own  (/labs, /tutors: netlify/lib/site.mjs) left alone; without its last / it is sent to the one with it
// The app is still sent with a 404 because the admin of a school that is not open yet can see it once signed in, and this check,
// which asks with the public key, cannot. If the check cannot be made, the address answers exactly as it did without this file.
import { PAGES } from '../lib/site.mjs';
const OWN = new Set(PAGES.map(p => p.path));
const SCHOOL = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/;      // the database's rule for a school's address (also in functions/card.mjs)
const KEEP = 10 * 60 * 1000, known = new Map();           // schools found lately, so a busy address does not ask each time

const env = k => { try { return String(Netlify.env.get(k) || '').trim(); } catch (e) { return ''; } };

// true, false, or null when it cannot be known
const isSchool = async slug => {
  if (known.get(slug) > Date.now()) return true;
  const m = /^(https?:\/\/[^/\s]+)/i.exec(env('SUPABASE_URL')), key = env('SUPABASE_ANON_KEY');
  if (!m || !key) return null;
  try {
    const res = await fetch(`${m[1]}/rest/v1/schools?select=slug&limit=1&status=eq.active&slug=eq.${slug}`, { headers: { apikey: key, Authorization: 'Bearer ' + key }, signal: AbortSignal.timeout(2000) });
    const rows = res.ok ? await res.json() : null;
    if (!Array.isArray(rows)) return null;
    if (rows.length) { if (known.size > 2000) known.clear(); known.set(slug, Date.now() + KEEP); }
    return rows.length > 0;
  } catch (e) { return null; }
};

const answer = (body, res, status) => {
  const h = new Headers(res.headers);
  for (const k of ['content-length', 'content-encoding', 'etag']) h.delete(k);
  h.set('X-Robots-Tag', 'noindex');
  if (status === 404) h.set('Cache-Control', 'no-store');
  return new Response(body, { status, headers: h });
};

export default async (req, context) => {
  if (req.method !== 'GET' && req.method !== 'HEAD') return;   // here and not in config: Netlify's build refuses HEAD there, and with it the whole deploy
  const url = new URL(req.url), name = url.pathname.replace(/^\/|\/$/g, '');
  if (OWN.has(url.pathname) || name === 'app') return;   // /app is the app itself (netlify.toml)
  if (OWN.has(`/${name.toLowerCase()}/`)) return Response.redirect(new URL(`/${name.toLowerCase()}/${url.search}`, url), 301);
  if (SCHOOL.test(name)) {
    const [res, found] = await Promise.all([context.next(), isSchool(name)]);
    if (found === null || res.status !== 200 || !/^text\/html/.test(res.headers.get('content-type') || '')) return res;
    // the page says it is the home page; a school's address is not
    const html = (await res.text()).replace(/<link rel="canonical"[^>]*>\s*/, '');
    return answer(html, res, found ? 200 : 404);
  }
  if (SCHOOL.test(name.toLowerCase())) return Response.redirect(new URL('/' + name.toLowerCase() + url.search, url), 301);   // phones like to start a word with a capital
  const page = await fetch(new URL('/404.html', url));
  return answer(await page.text(), page, 404);
};

// Every file at the top of the published folder must be left out here: tests/tools/address_test.mjs checks it.
export const config = {
  pattern: '^/[^/]+/?$',
  excludedPattern: ['^/(index|app|404|speedtest)\\.html$', '^/(sw\\.js|favicon\\.ico|manifest\\.webmanifest|robots\\.txt|indexnow\\.txt|sitemap\\.xml)$'],
  onError: 'bypass',
};
