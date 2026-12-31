// A competition's address (supademy.com/compete/<id>). netlify.toml answers it with the app. This puts the competition's own title, dates and
// rules into that page, so that a search engine and a chat app can read them (netlify/lib/live-pages.mjs). The database answers a visitor
// only about a public one. A draft, a competition of one school, an unknown id, or no answer in time: the app as it is, which is never
// listed (app.html says noindex) and shows the page to the people who may see it.
import { fill } from '../lib/shell.mjs';
import { SCHOOL, UUID, asker, competitionPage } from '../lib/live-pages.mjs';
const KEEP = 10 * 60 * 1000, known = new Map();
const env = k => { try { return String(Netlify.env.get(k) || '').trim(); } catch (e) { return ''; } };

const competition = async id => {
  const had = known.get(id); if (had && had.until > Date.now()) return had.page;
  const ask = asker(env); if (!ask) return null;
  const c = await ask('rpc/competition_public', { p_comp: id }); if (!c || !c.id) return null;
  const slug = (c.host || {}).slug, host = SCHOOL.test(slug || '') ? (await ask(`schools?select=is_demo&limit=1&slug=eq.${slug}`))[0] : null;
  const page = competitionPage(c, !!slug && (!host || host.is_demo));   // a host that cannot be seen counts as a demo
  if (known.size > 500) known.clear(); known.set(id, { page, until: Date.now() + KEEP });
  return page;
};

export default async (req) => {
  if (req.method !== 'GET' && req.method !== 'HEAD') return;
  const url = new URL(req.url), id = url.pathname.split('/')[2].toLowerCase();
  if (!UUID.test(id)) return;
  try {
    const [page, app] = await Promise.all([competition(id), fetch(new URL('/app.html', url))]);
    if (!page || app.status !== 200) return;
    const h = new Headers(app.headers); for (const k of ['content-length', 'content-encoding', 'etag']) h.delete(k);
    if (page.hidden) h.set('X-Robots-Tag', 'noindex');
    return new Response(fill(await app.text(), page), { status: 200, headers: h });
  } catch (e) { console.error('competition', e.message); }
};

export const config = { pattern: '^/compete/[^/]+/?$', onError: 'bypass' };
