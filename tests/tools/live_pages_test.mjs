// The pages of competitions and the live sitemap: what they say, whose name they never say, and that nothing breaks when the database is away.
//   node tests/tools/live_pages_test.mjs
import competition, { config } from '../../netlify/edge-functions/competition.mjs';
import sitemap from '../../netlify/functions/sitemap-live.mjs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const SHELL = '<html lang="en" data-page=""><head><!--head--><title>Supademy</title><meta name="robots" content="noindex"><!--/head--></head><section id="dyn"><!--words--></section></html>';
const env = { SUPABASE_URL: 'https://abc.supabase.co', SUPABASE_ANON_KEY: 'public-key' };
globalThis.Netlify = { env: { get: k => env[k] } }; Object.assign(process.env, env);
const id = n => `123e4567-e89b-12d3-a456-42661417400${n}`, TEXT = 'Answer thirty questions about the sky above your town. '.repeat(5);
const cup = { title: 'Night <Sky> Cup', subject: 'Astronomy', kind: 'quiz', summary: 'Thirty questions.', rules: '1. Work alone.\n2. ' + TEXT, starts_at: '2027-01-05T08:00:00Z', ends_at: '2027-01-19T20:00:00Z', minutes: 30, team_min: 1, team_max: 1, eligibility: 'Grades 9 to 12',
  host: { name: 'Hillside', slug: 'hillside' }, prizes: [{ place: 1, title: 'A telescope' }], rubric: [], entrants: 12, winners: [{ place: 1, name: 'Liya T.' }], boards: { people: [{ name: 'Yared B.' }], schools: [] } };
const COMPS = { [id(1)]: { ...cup, id: id(1) }, [id(2)]: { ...cup, id: id(2), host: { name: 'Tana Demo', slug: 'tana-demo' } }, [id(3)]: { ...cup, id: id(3), rules: '', host: { name: 'Askolar' } }, [id(5)]: { ...cup, id: id(5), host: { name: 'Askolar' }, kind: 'project', team_min: 2, team_max: 4 } };
let mode = 'ok', asked = [];
globalThis.fetch = async (url, init = {}) => {
  url = String(url); if (url.endsWith('/app.html')) return new Response(SHELL, { headers: { 'content-type': 'text/html', etag: 'x', 'x-frame-options': 'SAMEORIGIN' } });
  asked.push({ url, init }); if (mode === 'down') throw new Error('no network');
  const j = x => new Response(JSON.stringify(x));
  if (url.includes('/rpc/competition_public')) return j(COMPS[JSON.parse(init.body).p_comp] || null);
  if (url.includes('/competitions?')) return j([{ id: id(1), summary: '', details: TEXT, school_id: 's1', host: { is_demo: false } }, { id: id(2), details: TEXT, school_id: 's2', host: { is_demo: true } }, { id: id(3), details: 'Soon.', school_id: null, host: null }, { id: id(4), details: TEXT, school_id: 's9', host: null }, { id: id(5), details: TEXT, school_id: null, host: null }]);
  if (url.includes('select=is_demo')) return j([{ is_demo: url.endsWith('tana-demo') }]);
  return j([{ slug: 'hillside', tagline: '', about: TEXT, listed: true, is_demo: false, updated_at: '2026-12-30T10:00:00+00:00' }, { slug: 'short-one', about: 'Hello.', listed: true, is_demo: false }, { slug: 'bad slug', about: TEXT, listed: true }]);
};
const get = async p => { const r = await competition(new Request('https://supademy.com' + p)); return r && { status: r.status, robots: r.headers.get('x-robots-tag'), frame: r.headers.get('x-frame-options'), text: await r.text() }; };

let r = await get('/compete/' + id(1));
check(r.status === 200 && !r.robots && !r.text.includes('noindex') && r.text.includes(`<link rel="canonical" href="https://supademy.com/compete/${id(1)}">`) && r.text.includes(`data-page="competition/${id(1)}"`) && r.frame === 'SAMEORIGIN', 'a public competition opens the app at its own address, and may be listed');
check(['<title>Night &lt;Sky&gt; Cup · Supademy</title>', '<h1>Night &lt;Sky&gt; Cup</h1>', '5 January 2027', '19 January 2027', '30 minutes', 'Grades 9 to 12', 'A telescope', '<p>Work alone.</p>', '<a href="/hillside">Hillside</a>'].every(x => r.text.includes(x)), 'with its title, dates, rules, prize and host in the file');
check(!/Liya|Yared/.test(r.text), 'and nobody\'s name: no winners, no entrants');
const ev = JSON.parse(/ld\+json">(.*?)<\/script>/s.exec(r.text)[1])['@graph'].pop(); check(ev['@type'] === 'Event' && ev.startDate === cup.starts_at && ev.organizer.name === 'Hillside', 'the facts for search engines say when it is and who holds it');
check(asked.every(a => a.init.headers.apikey === 'public-key' && a.init.headers.Authorization === 'Bearer public-key'), 'everything is asked for with the public key');
r = await get('/compete/' + id(2)); check(r.robots === 'noindex' && r.text.includes('noindex') && !r.text.includes('canonical'), 'one held by a demo school is kept out of a search');
r = await get('/compete/' + id(3)); check(r.robots === 'noindex', 'and so is one with next to nothing written');
r = await get('/compete/' + id(5)); check(!r.robots && r.text.includes('<dd>Supademy</dd>') && !r.text.includes('Askolar') && r.text.includes('2 to 4 people'), 'one of the site\'s own names the site as its host');
check(await get('/compete/' + id(4)) === undefined, 'a draft, a competition of one school or an unknown id is left to the app');
asked = []; for (const p of ['/compete/demo-comp-1', '/compete/x', '/compete/' + id(1) + '%27']) check(await get(p) === undefined && !asked.length, p + ' is left alone, and nothing is asked');
mode = 'down'; COMPS[id(6)] = { ...cup, id: id(6) }; check(await get('/compete/' + id(6)) === undefined, 'without the database the app opens as it is'); mode = 'ok';
check(await competition(new Request('https://supademy.com/compete/' + id(1), { method: 'POST' })) === undefined, 'a request that sends something is left alone');
const runs = p => new RegExp(config.pattern).test(p); check(runs('/compete/' + id(1)) && !runs('/compete/') && !runs('/compete') && !runs('/app/competition/x') && config.onError === 'bypass', 'it looks at the competitions only, never at the list, and an error never stops a page');

let s = await sitemap(), xml = await s.text(), locs = [...xml.matchAll(/<loc>([^<]+)/g)].map(m => m[1].replace('https://supademy.com', ''));
check(s.status === 200 && s.headers.get('content-type').startsWith('application/xml') && locs.join() === ['/hillside', '/compete/' + id(1), '/compete/' + id(5)].join(), `the sitemap holds what may be listed and nothing else: ${locs.length}`);
check(xml.includes('<lastmod>2026-12-30</lastmod>'), 'with the day a school last changed');
mode = 'down'; s = await sitemap(); check(s.status === 503 && s.headers.get('retry-after'), 'without the database it says "try again later", not "no schools"');
console.log(failed ? `FAILED: ${failed}` : 'all checks passed'); process.exit(failed ? 1 : 0);
