// The demo people's accounts. Supabase makes logins only through its admin API, so this is a script and not SQL.
// Without --apply it only reads and says what it would do.
//
//   node tools/pilot/accounts.mjs                          what would be made
//   node tools/pilot/accounts.mjs --apply --project <ref>  CHANGES THE LIVE PROJECT: makes the missing accounts
//   node tools/pilot/accounts.mjs --remove                 what would be deleted (add --apply --project <ref> to delete)
//
// Needs SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY and LOGIN_DOMAIN (the same values as in Netlify) in the environment.
// <ref> is the project's reference (the first part of its address): typing it avoids changing the wrong project.
// Passwords are random and shown once. Accounts are marked in app_metadata, which only the server can write.
import { readFileSync } from 'node:fs';
import { randomInt } from 'node:crypto';

const args = process.argv.slice(2), has = f => args.includes(f), after = f => args[args.indexOf(f) + 1];
const stop = m => { throw new Error(m); };
async function main() {
const URL_ = (process.env.SUPABASE_URL || '').trim().replace(/\/+$/, ''), KEY = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim(), DOMAIN = (process.env.LOGIN_DOMAIN || '').trim();
if (!URL_ || !KEY || !DOMAIN) stop('Set SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY and LOGIN_DOMAIN first.');
const ref = new URL(URL_).hostname.split('.')[0], apply = has('--apply');
if (apply && (!has('--project') || after('--project') !== ref)) stop(`Nothing was changed. To change this project, add: --project ${ref}`);

const api = async (path, opt = {}) => {
  const r = await fetch(URL_ + path, { ...opt, headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json' } });
  const body = await r.json().catch(() => null);
  if (!r.ok) throw new Error(`${r.status} ${(body && (body.msg || body.message)) || ''}`.trim());
  return body;
};
const users = [];
for (let page = 1; ; page++) { const b = await api(`/auth/v1/admin/users?page=${page}&per_page=200`); users.push(...(b.users || [])); if ((b.users || []).length < 200) break; }
const mark = u => (u.app_metadata || {}).askolar_demo;
const people = JSON.parse(readFileSync(new URL('./pilot.json', import.meta.url), 'utf8')).schools.flatMap(s => s.people.map(p => ({ ...p, ref: `${s.key}/${p.key}`, school: s.name })));   // demo_only people (a tutor, an Askolar-team account) are browser-only and never made here
console.log(`Project ${ref}${apply ? '' : ' (only looking: nothing is changed)'}`);

if (has('--remove')) {
  for (const u of users.filter(mark)) { if (apply) await api(`/auth/v1/admin/users/${u.id}`, { method: 'DELETE' }); console.log(`${apply ? 'deleted' : 'would delete'}  ${u.email}`); }
  return;
}
// The very first account of a project becomes its admin, so a demo person must never be the first
if (!(await api('/rest/v1/profiles?role=eq.admin&select=id&limit=1')).length) stop('This project has no admin yet. Make your own account first.');
const WORDS = ['lion', 'river', 'atom', 'cell', 'volt', 'prism', 'orbit', 'eagle', 'cloud', 'comet', 'delta', 'zebra'];
const password = () => `${WORDS[randomInt(WORDS.length)]}-${WORDS[randomInt(WORDS.length)]}-${randomInt(1000, 10000)}`;
const clash = people.map(p => [p, users.find(u => u.email === `${p.username}@${DOMAIN}`)]).filter(([p, u]) => u && mark(u) !== p.ref);
if (clash.length) stop(`Nothing was changed. These usernames belong to accounts that are not demo accounts: ${clash.map(([p]) => p.username).join(', ')}`);
for (const p of people) {
  if (users.some(u => mark(u) === p.ref)) { console.log(`exists        ${p.username}`); continue; }
  if (!apply) { console.log(`would make    ${p.username}  (${p.role}, ${p.school})`); continue; }
  const pw = password();
  await api('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email: `${p.username}@${DOMAIN}`, password: pw, email_confirm: true,
    app_metadata: { brana: true, askolar_demo: p.ref }, user_metadata: { username: p.username, full_name: p.name, grade: p.grade || '' } }) });
  console.log(`made          ${p.username}  ${pw}  (${p.role}, ${p.school})`);
}
if (apply) console.log('\nKeep these passwords: they are not shown again. Now run backend/supabase/demo/load_demo_schools.sql to put the people in their schools.');
}
// Ends by itself (process.exit while a request is still closing crashes Node on Windows)
main().catch(e => { console.error(e.message); process.exitCode = 1; });
