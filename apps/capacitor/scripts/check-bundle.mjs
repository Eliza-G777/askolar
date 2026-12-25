// Checks the bundle in www/ without a phone: every local file the page asks for is there,
// the app shim is added once and in the right place, and nothing that must stay out got in.
import { readFileSync, existsSync, statSync, readdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const www = resolve(here, '..', 'www');
let bad = 0;
const ok = (c, m) => { console.log((c ? 'ok   ' : 'FAIL ') + m); if (!c) bad++; };

if (!existsSync(join(www, 'index.html'))) { console.log('FAIL www/index.html is missing. Run: npm run bundle'); process.exit(1); }
const html = readFileSync(join(www, 'index.html'), 'utf8');

const refs = [...html.matchAll(/(?:src|href)="([^"#?]+)(?:[?#][^"]*)?"/g)].map(m => m[1])
  .filter(r => !/^(https?:|data:|mailto:|tel:|\/\/)/.test(r));
const missing = [...new Set(refs)].filter(r => !existsSync(join(www, r.replace(/^\//, ''))));
ok(refs.length > 50, `the page asks for ${refs.length} local files`);
ok(missing.length === 0, missing.length ? `missing: ${missing.join(', ')}` : 'every local file the page asks for is in the bundle');

const scripts = [...html.matchAll(/<script[^>]*\ssrc="([^"]+)"/g)].map(m => m[1].split('?')[0]);
const at = n => scripts.findIndex(s => s.endsWith(n));
const tagCount = (html.match(/assets\/js\/native\.js/g) || []).length;
ok(tagCount === 1, 'the app shim (native.js) is added exactly once');
ok(at('config.js') >= 0 && at('native.js') > at('config.js'), 'native.js comes after config.js');
ok(at('pwa.js') > at('native.js'), 'native.js comes before pwa.js');
ok(existsSync(join(www, 'assets/js/native.js')), 'native.js is in the bundle');
const css = [...html.matchAll(/<link[^>]*rel="stylesheet"[^>]*href="([^"]+)"/g)].map(m => m[1]).filter(h => !/^https?:/.test(h));
ok((html.match(/assets\/css\/native\.css/g) || []).length === 1 && css[css.length - 1].endsWith('native.css'), 'native.css is added once, after every other stylesheet, so it wins');
ok((html.match(/assets\/js\/supabase-sdk\.js/g) || []).length === 1 && at('supabase-sdk.js') > at('config.js') && at('supabase-sdk.js') < at('pwa.js'), 'the bundled sign-in library is added once, before the site starts');

ok(!existsSync(join(www, 'sw.js')), 'the service worker file is not in the bundle (the bundle is the offline copy)');
for (const bad_ of ['supabase', 'tests', 'tools', 'netlify', 'mobile', 'docs', '.github', 'capacitor', 'apps', 'backend', 'packages'])
  ok(!existsSync(join(www, bad_)), `no ${bad_}/ folder in the bundle`);

const walk = d => readdirSync(d, { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(join(d, e.name)) : [join(d, e.name)]);
const files = walk(www), size = files.reduce((n, f) => n + statSync(f).size, 0);
const secrets = files.filter(f => /\.(js|html|json)$/.test(f)).filter(f => /eyJ[A-Za-z0-9_-]{30,}\.[A-Za-z0-9_-]{30,}\.[A-Za-z0-9_-]{20,}|sk_live_[A-Za-z0-9]{10,}|sb_secret_[A-Za-z0-9_]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----/.test(readFileSync(f, 'utf8')));
ok(secrets.length === 0, secrets.length ? `possible secret in: ${secrets.join(', ')}` : 'no key-shaped secret (JWT, live payment key, private key) in the bundle');
console.log(`bundle: ${files.length} files, ${(size / 1048576).toFixed(1)} MB`);
ok(size < 12 * 1048576, 'the bundle is under 12 MB');
console.log(bad ? `\n${bad} check(s) failed` : '\nall bundle checks passed');
process.exit(bad ? 1 : 0);
