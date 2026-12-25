// The copies of packages/contracts/rules.json in the website, the phone app and the push function.
// (The database's own copies are checked by python tools/gen-db-contract.py --check.)
//   node tests/contracts/check_rules.mjs
import { readFileSync, readdirSync } from 'node:fs';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const ROOT = resolve(process.env.CONTRACT_ROOT || join(dirname(fileURLToPath(import.meta.url)), '..', '..'));
const RULES = JSON.parse(readFileSync(join(ROOT, 'packages', 'contracts', 'rules.json'), 'utf8'));
let bad = 0;
const ok = (cond, msg) => { if (!cond) { bad++; console.log('FAIL ' + msg); } else console.log('ok   ' + msg); };
const read = f => readFileSync(join(ROOT, f), 'utf8');
const walk = (d, ext) => readdirSync(join(ROOT, d), { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(`${d}/${e.name}`, ext) : ext.test(e.name) ? [`${d}/${e.name}`] : []);

/* ---------- the in-app link ---------- */
const { pattern, good, bad: refused } = RULES.appLink;
const re = new RegExp(pattern);
ok(good.every(x => re.test(x)) && refused.every(x => !re.test(x)), 'the link pattern accepts the good examples and refuses the bad ones');
ok(!re.test('#' + 'a'.repeat(201)), 'the link pattern refuses more than 200 characters');
// written once on each side: exactly one regular expression for it, and it must be the same one
const copies = (files, find) => files.flatMap(f => [...read(f).matchAll(find)].map(m => ({ f, text: m[1] })));
const surfaces = [
  ['website', walk('apps/web/assets/js', /\.js$/), /\/(\^#?\[A-Za-z0-9[^\n]*?\$)\/[gimsuy]*/g],
  ['phone app', walk('apps/mobile/lib', /\.dart$/), /r'(\^#?\[A-Za-z0-9\/_[^']*\$)'/g],
  ['push function', walk('backend/supabase/functions', /\.(js|ts)$/), /\/(\^#?\[A-Za-z0-9[^\n]*?\$)\/[gimsuy]*/g],
];
for (const [name, files, find] of surfaces) {
  const found = copies(files, find).filter(c => c.text.includes('/_'));   // the link patterns (usernames and codes have no "/")
  ok(found.length === 1 && found[0].text === pattern, `${name}: the link pattern is written once, and the same` +
    (found.length === 1 && found[0].text === pattern ? '' : ' — found ' + (found.map(w => `${w.f}: ${w.text}`).join(', ') || 'none')));
}

/* ---------- notification groups ---------- */
const list = (file, name) => { const m = new RegExp(`${name}\\s*=\\s*(?:STEM\\.\\w+\\s*=\\s*)?\\[([^\\]]*)\\]`).exec(read(file)); return m ? [...m[1].matchAll(/'([^']*)'/g)].map(x => x[1]) : null; };
const same = (a, b) => !!a && a.length === b.length && a.every((x, i) => x === b[i]);
ok(same(list('apps/web/assets/js/space/store-space.js', 'NOTIFY_GROUPS'), RULES.notificationGroups), 'the website offers the same notification groups');
ok(same(list('apps/mobile/lib/models.dart', 'notifyGroups'), RULES.notificationGroups), 'the phone app offers the same notification groups');
// run the website's own grouping function on the shared examples
const src = read('apps/web/assets/js/space/store-space.js');
const fn = /STEM\.notifyGroup\s*=\s*(kind\s*=>\s*\{[\s\S]*?\n\};)/.exec(src);
ok(!!fn, 'the website grouping function is found');
if (fn) {
  const group = vm.runInNewContext('(' + fn[1].replace(/;\s*$/, '') + ')');
  const off = Object.entries(RULES.notificationKinds).filter(([k, g]) => group(k) !== g).map(([k, g]) => `${k}: ${group(k)} instead of ${g}`);
  ok(!off.length, 'the website groups every example kind as the database does' + (off.length ? ' — ' + off.join('; ') : ''));
}

if (bad) { console.log(`\n${bad} rule(s) differ from packages/contracts/rules.json`); process.exit(1); }
console.log('\nall copies match packages/contracts/rules.json');
