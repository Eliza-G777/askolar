// One-word addresses: a school opens as before, a made-up address answers 404, and nothing breaks when the check cannot be made.
//   node tests/tools/address_test.mjs
import address, { config } from '../../netlify/edge-functions/address.mjs';
import { readdirSync, existsSync } from 'node:fs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const APP = '<title>Home</title>\n<link rel="canonical" href="https://supademy.com/">\n<p>app</p>';
const SHELL = '<html lang="en" data-page=""><head><!--head--><title>Supademy</title><meta name="robots" content="noindex"><!--/head--></head><section id="dyn"><!--words--></section></html>';
const TEXT = 'A secondary school for Grades 9 to 12. '.repeat(7);
const SCHOOLS = { 'tana-demo': { slug: 'tana-demo', name: 'Tana Demo', about: TEXT, listed: true, is_demo: true },
  hillside: { slug: 'hillside', name: 'Hillside <School>', tagline: 'Learn **well**', about: '# Who we are\n\n' + TEXT + '\n<script>x</script>', city: 'Kisumu', region: 'Kisumu', country: 'Kenya', email: 'office@hillside.example', website: 'https://hillside.example', listed: true, is_demo: false, pages: [{ title: 'Fees', position: 2 }, { title: 'Our labs', position: 1 }] } };
let settings = { SUPABASE_URL: 'https://abc.supabase.co/', SUPABASE_ANON_KEY: 'public-key' }, mode = 'ok', asked = [];
globalThis.Netlify = { env: { get: k => settings[k] } };
globalThis.fetch = async (url, init = {}) => {
  url = String(url);
  if (url.endsWith('/404.html')) return new Response('<p>404 page</p>', { headers: { 'content-type': 'text/html; charset=UTF-8', etag: 'x' } });
  if (url.endsWith('/app.html')) return new Response(SHELL, { status: mode === 'noapp' ? 500 : 200, headers: { 'content-type': 'text/html; charset=UTF-8', etag: 'y', 'x-frame-options': 'SAMEORIGIN' } });
  asked.push({ url, init });
  if (mode === 'down') throw new Error('no network');
  if (mode === 'error') return new Response('{"message":"x"}', { status: 500 });
  const slug = /slug=eq\.([^&]+)$/.exec(url)[1];
  return new Response(JSON.stringify(SCHOOLS[slug] ? [SCHOOLS[slug]] : []));
};
const context = { next: async () => new Response(APP, { headers: { 'content-type': 'text/html; charset=UTF-8', etag: 'y', 'x-frame-options': 'SAMEORIGIN' } }) };
const get = async path => { const r = await address(new Request('https://supademy.com' + path), context); return { status: r.status, robots: r.headers.get('x-robots-tag'), etag: r.headers.get('etag'), frame: r.headers.get('x-frame-options'), to: r.headers.get('location'), text: await r.text() }; };

let r = await get('/tana-demo');
check(r.status === 200 && r.text.includes('data-page="s/tana-demo"') && r.text.includes('<h1>Tana Demo</h1>'), 'a school opens the app, with its own name in the page');
check(r.robots === 'noindex' && r.text.includes('content="noindex"') && !r.text.includes('canonical'), 'a demo school is kept out of a search');
check(r.frame === 'SAMEORIGIN' && !r.etag, 'the security headers stay; the old page\'s mark does not');
check(asked.length === 1 && asked[0].init.headers.apikey === 'public-key' && asked[0].init.headers.Authorization === 'Bearer public-key' && /limit=1&status=eq\.active&slug=eq\.tana-demo$/.test(asked[0].url), 'only one open school is asked for, with the public key');
check(!/news|notice|profile|member|logo|cover/.test(asked[0].url), 'no notices, no people and no large pictures are asked for');
await get('/tana-demo/'); check(asked.length === 1, 'the same school is not asked for again; a trailing slash is the same school');
r = await get('/hillside'); const says = r.text;
check(r.status === 200 && !r.robots && !says.includes('noindex') && says.includes('<link rel="canonical" href="https://supademy.com/hillside">'), 'a listed school that has written about itself may be listed, at its own address');
check(says.includes('<title>Hillside &lt;School&gt;, Kisumu · Supademy</title>') && says.includes('<p>Learn well</p>') && says.includes('<p>Who we are</p>') && says.includes('<li>Our labs</li><li>Fees</li>') && says.includes('<p>Kisumu, Kenya</p>'), 'with its name, town, words and pages in the file');
check(!says.includes('<script>x') && says.includes('&lt;script&gt;x'), 'what a school writes is only ever text');
const facts = JSON.parse(/ld\+json">(.*?)<\/script>/s.exec(says)[1])['@graph'].pop(); check(facts['@type'] === 'EducationalOrganization' && facts.address.addressCountry === 'Kenya', 'and the facts for search engines name a school');
for (const [what, change] of [['a school that is not on the list', { listed: false }], ['a school with next to nothing written', { about: 'A school.', tagline: '' }]]) {
  SCHOOLS['s-' + Object.keys(change)[0]] = { ...SCHOOLS.hillside, ...change, slug: 's-' + Object.keys(change)[0] };
  r = await get('/s-' + Object.keys(change)[0]); check(r.status === 200 && r.robots === 'noindex' && !r.text.includes('canonical'), what + ' opens, and is kept out of a search'); }
r = await get('/nobody-here');
check(r.status === 404 && r.text.includes('<p>app</p>') && r.robots === 'noindex', 'an unknown name answers 404 and still opens the app, which says so');
r = await get('/Tana-Demo?x=1');
check(r.status === 301 && r.to === 'https://supademy.com/tana-demo?x=1', 'capital letters lead to the school');
for (const bad of ['/wp-login.php', '/favicon.ico', '/a', '/%E1%88%80', '/a_b', '/x%27--']) { asked = []; r = await get(bad); check(r.status === 404 && r.text === '<p>404 page</p>' && !asked.length, `${bad} is the 404 page, and the database is not asked`); }

const passed = await address(new Request('https://supademy.com/labs/'), context); asked = [];
check(passed === undefined, 'a page of the site is left alone');
check(await address(new Request('https://supademy.com/try'), context) === undefined, '/try is left alone: it is the sample school, not a school');
check(await address(new Request('https://supademy.com/app/'), context) === undefined && !new RegExp(config.pattern).test('/app/my/school'), 'the app\'s own addresses are left alone');
for (const [from, to] of [['/labs', '/labs/'], ['/Tutors/', '/tutors/'], ['/about?x=1', '/about/?x=1']]) { r = await get(from); check(r.status === 301 && r.to === 'https://supademy.com' + to && !asked.length, `${from} leads to ${to}`); }

const same = async label => { r = await get('/other-school'); check(r.status === 200 && r.text === APP && !r.robots, label + ': the address answers as it did before'); };
mode = 'down'; await same('the database cannot be reached');
mode = 'error'; await same('the database answers with an error');
mode = 'noapp'; SCHOOLS['late-one'] = { ...SCHOOLS.hillside, slug: 'late-one' }; r = await get('/late-one'); check(r.status === 200 && r.text.includes('<p>app</p>') && r.robots === 'noindex', 'without the page to fill in, a school still opens as it did');
mode = 'ok'; settings = {}; await same('no settings'); delete globalThis.Netlify; await same('no environment');

const runs = p => new RegExp(config.pattern).test(p) && !config.excludedPattern.some(x => new RegExp(x).test(p));
for (const p of ['/tana-demo', '/tana-demo/', '/nope.php']) check(runs(p), 'looked at: ' + p);
for (const p of ['/', '/index.html', '/sw.js', '/favicon.ico', '/manifest.webmanifest', '/robots.txt', '/indexnow.txt', '/sitemap.xml', '/sitemap-live.xml', '/404.html', '/speedtest.html', '/api/config', '/c/abc', '/share/tutors.html', '/assets/js/labkit.js', '/.well-known/assetlinks.json']) check(!runs(p), 'left alone: ' + p);
check(config.onError === 'bypass', 'an error in this check never stops a page');
check([].concat(config.method || []).every(m => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'].includes(m)), 'the methods are ones Netlify builds with (one it does not know stops the deploy)');
check(await address(new Request('https://supademy.com/nope.php', { method: 'POST' }), {}) === undefined, 'a request that sends something is left alone');
const DIST = new URL('../../apps/web/dist/', import.meta.url);
if (existsSync(DIST)) for (const e of readdirSync(DIST, { withFileTypes: true })) if (e.isFile()) check(!runs('/' + e.name), `the published file /${e.name} is left alone`);
console.log(failed ? `FAILED: ${failed}` : 'all checks passed'); process.exit(failed ? 1 : 0);
