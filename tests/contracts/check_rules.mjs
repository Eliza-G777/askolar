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

/* ---------- attendance rate ---------- */
const helper = /STEM\.attendancePercent = (c => \{[^\n]*\});/.exec(src);
ok(!!helper, 'the website works out the attendance rate in one function');
if (helper) {
  const pct = vm.runInNewContext('(' + helper[1] + ')');
  const off = RULES.attendanceRate.examples.filter(e => pct(e) !== e.percent).map(e => `${JSON.stringify(e)} gave ${pct(e)}`);
  ok(!off.length, 'the website gets every example rate' + (off.length ? ' — ' + off.join('; ') : ''));
}
const ownSums = walk('apps/web/assets/js', /\.js$/).flatMap(f => read(f).split('\n').map((line, i) => ({ f, i, line })))
  .filter(x => /present/.test(x.line) && /late/.test(x.line) && /100 \*/.test(x.line) && !/STEM\.attendancePercent = /.test(x.line));
ok(!ownSums.length, 'no page works out its own attendance rate' + (ownSums.length ? ' — ' + ownSums.map(x => `${x.f}:${x.i + 1}`).join(', ') : ''));

/* ---------- competition phase ---------- */
const ph = /STEM\.competitionPhase = (c => [^\n]*);/.exec(read('apps/web/assets/js/space/compete.js'));
ok(!!ph, 'the website works out a competition\'s phase in one function');
if (ph) {
  const NOW = Date.UTC(2026, 5, 1, 12), at = m => new Date(NOW + m * 60000).toISOString();
  const phase = vm.runInNewContext('(' + ph[1] + ')', { now: () => NOW, t: iso => new Date(iso).getTime() });
  const off = RULES.competitionPhase.examples.map(e => [e, phase({ status: e.status, starts_at: at(e.starts), ends_at: at(e.ends) })]).filter(([e, got]) => got !== e.phase);
  ok(!off.length, 'the website gets every example phase' + (off.length ? ' — ' + off.map(([e, got]) => `${JSON.stringify(e)} gave ${got}`).join('; ') : ''));
}

/* ---------- the phone bar ---------- */
const tabs = /STEM\.tabSet = (\(u = STEM\.state\.user\) => \{[\s\S]*?\n\});/.exec(read('apps/web/assets/js/pwa.js'));
ok(!!tabs, 'the website bar function is found');
if (tabs) {
  const off = RULES.bars.cases.map(c => {
    const user = c.role ? { role: c.role, school_id: 's1' } : null;
    const STEM = { state: { user, mySchool: c.role ? { id: 's1', admin: !!c.schoolAdmin } : null }, productHref: id => '#' + id };
    const got = vm.runInNewContext('(' + tabs[1] + ')', { STEM })(user).map(t => t.short);
    return JSON.stringify(got) === JSON.stringify(c.labels) ? '' : `${c.who}: ${got.join(', ')}`;
  }).filter(Boolean);
  ok(!off.length, 'the website shows each kind of person the same places' + (off.length ? ' — ' + off.join('; ') : ''));
}

/* ---------- a tutoring session's limits: the database refuses the rest ---------- */
const sessionSql = walk('backend/supabase/migrations', /\.sql$/).sort().map(read).filter(t => t.includes('function public.schedule_session(')).pop() || '';
const S = RULES.sessions;
ok([`p_minutes not between ${S.minMinutes} and ${S.maxMinutes} `, `not between 0 and ${S.maxFeeMinor} `, `interval '${S.maxDaysAhead} days'`, `'')), ${S.maxNote})`].every(x => sessionSql.includes(x)),
  'the database refuses a session outside the shared limits');

/* ---------- one data layer ---------- */
const asks = /\.from\('[a-z_]+'\)|\.rpc\('[a-z_0-9]+'/;
const matches = (file, rule) => new RegExp('^' + rule.replace(/[.]/g, '\\.').replace(/\*/g, '[^/]*') + '$').test(file);
for (const [name, dir, ext, allowed] of [['website', 'apps/web/assets/js', /\.js$/, RULES.dataLayer.website], ['phone app', 'apps/mobile/lib', /\.dart$/, RULES.dataLayer.app]]) {
  const stray = walk(dir, ext).filter(f => !allowed.some(a => matches(f, a)) && asks.test(read(f)));
  ok(!stray.length, `${name}: only the data layer asks the database` + (stray.length ? ' — ' + stray.join(', ') : ''));
}

/* ---------- addresses no school may take ---------- */
const listed = /STEM\.reservedSchoolNames = \(([^)]*)\)\.split\(' '\)/.exec(read('apps/web/assets/js/space/store-space.js'));
const words = listed ? [...listed[1].matchAll(/'([^']*)'/g)].map(m => m[1]).join('').trim().split(/\s+/) : [];
ok(JSON.stringify(words) === JSON.stringify(RULES.reservedSchoolNames.names), 'website: the same addresses are kept for Supademy');

/* ---------- every built-in lab has its row in the database: a lab without one works in the demo and is missing on the live site ---------- */
const allSql = walk('backend/supabase/migrations', /\.sql$/).map(read).join('\n'), simList = read('apps/web/assets/js/sims/index.js');
const rowless = JSON.parse(simList.slice(simList.indexOf('push(...') + 8, simList.lastIndexOf(']);') + 1)).map(x => x.id).filter(id => !allSql.includes(`'${id}',`));
ok(!rowless.length, 'every built-in lab is in the database’s list of labs' + (rowless.length ? ' — ' + rowless.join(', ') : ''));

if (bad) { console.log(`\n${bad} rule(s) differ from packages/contracts/rules.json`); process.exit(1); }
console.log('\nall copies match packages/contracts/rules.json');
