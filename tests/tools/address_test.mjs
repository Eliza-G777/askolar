// One-word addresses: a school opens as before, a made-up address answers 404, and nothing breaks when the check cannot be made.
//   node tests/tools/address_test.mjs
import address, { config } from '../../netlify/edge-functions/address.mjs';
import { readdirSync, existsSync } from 'node:fs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const APP = '<title>Home</title>\n<link rel="canonical" href="https://supademy.com/">\n<p>app</p>';
let settings = { SUPABASE_URL: 'https://abc.supabase.co/', SUPABASE_ANON_KEY: 'public-key' }, schools = ['tana-demo'], mode = 'ok', asked = [];
globalThis.Netlify = { env: { get: k => settings[k] } };
globalThis.fetch = async (url, init = {}) => {
  url = String(url);
  if (url.endsWith('/404.html')) return new Response('<p>404 page</p>', { headers: { 'content-type': 'text/html; charset=UTF-8', etag: 'x' } });
  asked.push({ url, init });
  if (mode === 'down') throw new Error('no network');
  if (mode === 'error') return new Response('{"message":"x"}', { status: 500 });
  const slug = /slug=eq\.([^&]+)$/.exec(url)[1];
  return new Response(JSON.stringify(schools.includes(slug) ? [{ slug }] : []));
};
const context = { next: async () => new Response(APP, { headers: { 'content-type': 'text/html; charset=UTF-8', etag: 'y', 'x-frame-options': 'SAMEORIGIN' } }) };
const get = async path => { const r = await address(new Request('https://supademy.com' + path), context); return { status: r.status, robots: r.headers.get('x-robots-tag'), etag: r.headers.get('etag'), frame: r.headers.get('x-frame-options'), to: r.headers.get('location'), text: await r.text() }; };

let r = await get('/tana-demo');
check(r.status === 200 && r.text.includes('<p>app</p>'), 'a school opens the app with status 200');
check(r.robots === 'noindex' && !r.text.includes('canonical'), 'a search engine is told not to list it, and it no longer calls itself the home page');
check(r.frame === 'SAMEORIGIN' && !r.etag, 'the security headers stay; the old page\'s mark does not');
check(asked.length === 1 && asked[0].init.headers.apikey === 'public-key' && /select=slug&limit=1&status=eq\.active&slug=eq\.tana-demo$/.test(asked[0].url), 'only the address of one open school is asked for, with the public key');
await get('/tana-demo/'); check(asked.length === 1, 'the same school is not asked for again; a trailing slash is the same school');
r = await get('/nobody-here');
check(r.status === 404 && r.text.includes('<p>app</p>') && r.robots === 'noindex', 'an unknown name answers 404 and still opens the app, which says so');
r = await get('/Tana-Demo?x=1');
check(r.status === 301 && r.to === 'https://supademy.com/tana-demo?x=1', 'capital letters lead to the school');
for (const bad of ['/wp-login.php', '/favicon.ico', '/a', '/%E1%88%80', '/a_b', '/x%27--']) { asked = []; r = await get(bad); check(r.status === 404 && r.text === '<p>404 page</p>' && !asked.length, `${bad} is the 404 page, and the database is not asked`); }

const passed = await address(new Request('https://supademy.com/labs/'), context); asked = [];
check(passed === undefined, 'a page of the site is left alone');
check(await address(new Request('https://supademy.com/app/'), context) === undefined && !new RegExp(config.pattern).test('/app/my/school'), 'the app\'s own addresses are left alone');
for (const [from, to] of [['/labs', '/labs/'], ['/Tutors/', '/tutors/'], ['/about?x=1', '/about/?x=1']]) { r = await get(from); check(r.status === 301 && r.to === 'https://supademy.com' + to && !asked.length, `${from} leads to ${to}`); }

const same = async label => { r = await get('/other-school'); check(r.status === 200 && r.text === APP && !r.robots, label + ': the address answers as it did before'); };
mode = 'down'; await same('the database cannot be reached');
mode = 'error'; await same('the database answers with an error');
mode = 'ok'; settings = {}; await same('no settings'); delete globalThis.Netlify; await same('no environment');

const runs = p => new RegExp(config.pattern).test(p) && !config.excludedPattern.some(x => new RegExp(x).test(p));
for (const p of ['/tana-demo', '/tana-demo/', '/nope.php']) check(runs(p), 'looked at: ' + p);
for (const p of ['/', '/index.html', '/sw.js', '/favicon.ico', '/manifest.webmanifest', '/robots.txt', '/indexnow.txt', '/sitemap.xml', '/404.html', '/speedtest.html', '/api/config', '/c/abc', '/share/tutors.html', '/assets/js/labkit.js', '/.well-known/assetlinks.json']) check(!runs(p), 'left alone: ' + p);
check(config.onError === 'bypass', 'an error in this check never stops a page');
check([].concat(config.method || []).every(m => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'].includes(m)), 'the methods are ones Netlify builds with (one it does not know stops the deploy)');
check(await address(new Request('https://supademy.com/nope.php', { method: 'POST' }), {}) === undefined, 'a request that sends something is left alone');
const DIST = new URL('../../apps/web/dist/', import.meta.url);
if (existsSync(DIST)) for (const e of readdirSync(DIST, { withFileTypes: true })) if (e.isFile()) check(!runs('/' + e.name), `the published file /${e.name} is left alone`);
console.log(failed ? `FAILED: ${failed}` : 'all checks passed'); process.exit(failed ? 1 : 0);
