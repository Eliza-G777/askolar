// Runs the LIVE side of the notification store functions against a fake Supabase, so they are checked without a database.
// Used by apps/web/tests/e2e/regression_notify.py. Prints "ok ..." and "FAIL ..." lines.
const fs = require('fs'), vm = require('vm'), path = require('path');
const src = fs.readFileSync(path.join(__dirname, '..', '..', '..', 'assets', 'js', 'space', 'store-space.js'), 'utf8');
// the website's one rule for in-app links lives in core.js; read it from there so this fixture cannot drift
const APP_LINK = vm.runInNewContext(fs.readFileSync(path.join(__dirname, '..', '..', '..', 'assets', 'js', 'core.js'), 'utf8').match(/^STEM\.APP_LINK = (.+);\s*$/m)[1]);
let fails = 0;
const ok = (c, m) => { console.log((c ? 'ok   ' : 'FAIL ') + m); if (!c) fails++; };
const make = (rpcImpl, tableRows = {}, tableError = null) => {
  const calls = [];
  const builder = table => { const b = { _t: table, _ops: [] };
    ['select', 'order', 'limit', 'eq', 'is'].forEach(k => { b[k] = (...a) => { b._ops.push([k, ...a]); return b; }; });
    b.upsert = (row, opt) => { calls.push(['upsert', table, row, opt]); b._ops.push(['upsert']); return b; };
    b.then = (res, rej) => Promise.resolve(tableError ? { data: null, error: { message: tableError } } : { data: tableRows[table] || [], error: null }).then(res, rej);
    return b; };
  const sb = { from: t => { calls.push(['from', t]); return builder(t); } };
  const q = async p => { const { data, error } = await p; if (error) throw new Error(error.message); return data; };
  const rpc = async (fn, args) => { calls.push(['rpc', fn, args]); return rpcImpl(fn, args); };
  const STEM = { i18n: {}, state: {}, APP_LINK };
  STEM.makeStore = () => ({ mode: 'live', _space: { sb: () => sb, me: () => ({ id: 'u1' }), q, rpc } });
  vm.runInNewContext(src, { STEM, console, location: { hash: '' }, Promise, JSON, Object, Array, Math, Date, String, Number, RegExp, Error, Set, Map });
  return { s: STEM.makeStore(), calls, STEM };
};
(async () => {
  // 1. the database is updated: the notifications come from my_notifications
  let t = make(async fn => fn === 'my_notifications' ? [{ id: 'n1', title: 'Hi' }] : null);
  let r = await t.s.listNotifications(5);
  ok(r.length === 1 && r[0].id === 'n1' && t.calls.some(c => c[0] === 'rpc' && c[1] === 'my_notifications' && c[2].p_limit === 5), 'live: notifications come from my_notifications');
  // 2. the database is not updated yet: fall back to the table
  t = make(async fn => { throw new Error('Could not find the function public.my_notifications(p_limit) in the schema cache'); }, { notifications: [{ id: 'n2', title: 'Old' }] });
  r = await t.s.listNotifications(5);
  ok(r.length === 1 && r[0].id === 'n2' && t.calls.some(c => c[0] === 'from' && c[1] === 'notifications'), 'live: before the update the plain table is used');
  // 3. any other error is not hidden
  t = make(async () => { throw new Error('permission denied'); });
  let msg = ''; try { await t.s.listNotifications(5); } catch (e) { msg = e.message; }
  ok(msg === 'permission denied', 'live: a real error is shown, not swallowed');
  // 4. settings
  t = make(async () => null, { notification_prefs: [{ grp: 'school', in_app: false, push: true }, { grp: 'tutors', in_app: true, push: false }, { grp: 'bogus', in_app: false, push: false }] });
  const p = await t.s.getNotifyPrefs();
  ok(p.school.in_app === false && p.school.push === true && p.tutors.push === false && p.compete.in_app === true && p.family.push === true && !p.bogus, 'live: settings are read, the rest default to on, unknown groups are ignored');
  ok(!p._missing, 'live: settings are available');
  t = make(async () => null, {}, 'relation "public.notification_prefs" does not exist');
  const d = await t.s.getNotifyPrefs();
  ok(d._missing === true && d.school.in_app === true, 'live: before the update every setting is on and the panel is told the update is missing');
  t = make(async () => null);
  await t.s.setNotifyPref('compete', { in_app: false, push: true });
  const up = t.calls.find(c => c[0] === 'upsert');
  ok(up && up[1] === 'notification_prefs' && up[2].user_id === 'u1' && up[2].grp === 'compete' && up[2].in_app === false && up[2].push === true && up[3].onConflict === 'user_id,grp', 'live: a setting is saved for the signed-in person only');
  let bad = ''; try { await t.s.setNotifyPref('system', { in_app: false }); } catch (e) { bad = e.message; }
  ok(/unknown kind/i.test(bad), 'live: the system group cannot be turned off from the page');
  // 5. send to my computer
  t = make(async () => null);
  await t.s.sendToMyComputer('#my/learn/work');
  ok(t.calls.some(c => c[0] === 'rpc' && c[1] === 'send_to_my_computer' && c[2].p_link === '#my/learn/work'), 'live: a page is sent with the database function');
  for (const badLink of ['javascript:alert(1)', 'https://evil.example', '#a b', '', null]) {
    t = make(async () => null); let m = ''; try { await t.s.sendToMyComputer(badLink); } catch (e) { m = e.message; }
    ok(/not a page of Supademy/.test(m) && !t.calls.some(c => c[0] === 'rpc'), 'live: a bad link is refused before anything is sent: ' + JSON.stringify(badLink));
  }
  // 6. language
  t = make(async () => null);
  await t.s.setMyLanguage('am');
  ok(t.calls.some(c => c[0] === 'rpc' && c[1] === 'set_my_language' && c[2].p_lang === 'am'), 'live: the language is saved with set_my_language');
  // 7. the page address helper
  const H = t.STEM.handoffLink;
  ok(H('#my/learn/work') === '#my/learn/work' && H('#my/x?y=1') === '#my/x' && H('javascript:alert(1)') === '#dashboard' && H('') === '#dashboard' && H('#a b') === '#dashboard' && H('#' + 'a'.repeat(201)) === '#dashboard', 'the page address helper keeps safe addresses and falls back to the home page');
  // 8. the same grouping as the database function
  const G = t.STEM.notifyGroup;
  const want = { 'assignment.marked': 'school', 'class.post': 'school', 'community.joined': 'school', 'classroom.started': 'school', 'lecture.answer': 'school', 'report.published': 'school',
    'tutor.request': 'tutors', 'tutor.message': 'tutors', 'tutor.course.invited': 'tutors', 'competition.team': 'compete', 'competition.prize': 'compete', 'challenge.marked': 'compete',
    'family.linked': 'family', 'tutor.course.guardian': 'system', 'payment.paid': 'system', 'account.approved': 'system', 'school.ready': 'system', 'handoff.computer': 'system' };
  const wrong = Object.entries(want).filter(([k, v]) => G(k) !== v).map(([k]) => k);
  ok(!wrong.length, 'the page groups notifications like the database does' + (wrong.length ? ': ' + wrong.join(', ') : ''));
  process.exit(fails ? 1 : 0);
})().catch(e => { console.log('FAIL crashed: ' + e.stack); process.exit(1); });
