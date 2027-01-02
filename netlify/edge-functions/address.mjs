// One-word addresses (supademy.com/<school>). netlify.toml answers every one of them with the app and status 200, so a search
// engine takes any made-up address for a copy of the home page. This runs in front of that rule and only corrects the answer:
//   a school's address        the app, with the school's own title and words in it (netlify/lib/live-pages.mjs); a demo, a school that
//                             is not on the list of schools, or one that has written next to nothing is kept out of search engines
//   no such school            the app, which says "School not found", with status 404
//   not a school's name       the 404 page, with status 404
//   a page of the site's own  (/labs, /tutors: netlify/lib/site.mjs) left alone; without its last / it is sent to the one with it
// The app is still sent with a 404 because the admin of a school that is not open yet can see it once signed in, and this check,
// which asks with the public key, cannot. If the check cannot be made, the address answers exactly as it did without this file.
import { PAGES } from '../lib/site.mjs';
import { fill } from '../lib/shell.mjs';
import { SCHOOL, SCHOOL_FIELDS, asker, schoolPage } from '../lib/live-pages.mjs';
const OWN = new Set(PAGES.map(p => p.path));
const KEEP = 10 * 60 * 1000, known = new Map();           // schools found lately, so a busy address does not ask each time

const env = k => { try { return String(Netlify.env.get(k) || '').trim(); } catch (e) { return ''; } };

// the school, false if there is none, or null when it cannot be known
const schoolOf = async slug => {
  const had = known.get(slug); if (had && had.until > Date.now()) return had.school;
  const ask = asker(env); if (!ask) return null;
  try {
    const rows = await ask(`schools?select=${SCHOOL_FIELDS}&limit=1&status=eq.active&slug=eq.${slug}`);
    if (!Array.isArray(rows)) return null;
    if (rows.length) { if (known.size > 500) known.clear(); known.set(slug, { school: rows[0], until: Date.now() + KEEP }); }
    return rows[0] || false;
  } catch (e) { return null; }
};

const answer = (body, res, status, hidden) => {
  const h = new Headers(res.headers);
  for (const k of ['content-length', 'content-encoding', 'etag']) h.delete(k);
  if (hidden) h.set('X-Robots-Tag', 'noindex');
  if (status === 404) h.set('Cache-Control', 'no-store');
  return new Response(body, { status, headers: h });
};
const isPage = res => res.status === 200 && /^text\/html/.test(res.headers.get('content-type') || '');

export default async (req, context) => {
  if (req.method !== 'GET' && req.method !== 'HEAD') return;   // here and not in config: Netlify's build refuses HEAD there, and with it the whole deploy
  const url = new URL(req.url), name = url.pathname.replace(/^\/|\/$/g, '');
  if (OWN.has(url.pathname) || name === 'app' || name === 'try') return;   // /app is the app itself, /try the sample school (netlify.toml)
  if (OWN.has(`/${name.toLowerCase()}/`)) return Response.redirect(new URL(`/${name.toLowerCase()}/${url.search}`, url), 301);
  if (SCHOOL.test(name)) {
    const [app, school] = await Promise.all([fetch(new URL('/app.html', url)).catch(() => null), schoolOf(name)]);
    if (school && app && isPage(app)) {
      try { const p = schoolPage(school); return answer(fill(await app.text(), p), app, 200, p.hidden); } catch (e) { console.error('address', e.message); }
    }
    const res = await context.next();
    if (school === null || !isPage(res)) return res;
    // the page says it is the home page; a school's address is not
    return answer((await res.text()).replace(/<link rel="canonical"[^>]*>\s*/, ''), res, school ? 200 : 404, true);
  }
  if (SCHOOL.test(name.toLowerCase())) return Response.redirect(new URL('/' + name.toLowerCase() + url.search, url), 301);   // phones like to start a word with a capital
  const page = await fetch(new URL('/404.html', url));
  return answer(await page.text(), page, 404, true);
};

// Every file at the top of the published folder must be left out here: tests/tools/address_test.mjs checks it.
export const config = {
  pattern: '^/[^/]+/?$',
  excludedPattern: ['^/(index|app|404|speedtest|try)\\.html$', '^/(sw\\.js|favicon\\.ico|manifest\\.webmanifest|robots\\.txt|indexnow\\.txt|sitemap(-live)?\\.xml)$'],
  onError: 'bypass',
};
