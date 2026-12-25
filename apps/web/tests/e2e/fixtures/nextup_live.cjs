// Runs the LIVE side of "Next up" (the store function) against a fake Supabase, so it is checked without a database.
// Used by apps/web/tests/e2e/regression_nextup.py. Prints "ok ..." and "FAIL ..." lines.
const fs = require('fs'), vm = require('vm'), path = require('path');
const src = fs.readFileSync(path.join(__dirname, '..', '..', '..', 'assets', 'js', 'space', 'store-space.js'), 'utf8');
let fails = 0;
const ok = (c, m) => { console.log((c ? 'ok   ' : 'FAIL ') + m); if (!c) fails++; };
const make = (rpcImpl, user = { id: 'u1' }) => {
  const calls = [];
  const rpc = async (fn, args) => { calls.push([fn, args]); return rpcImpl(fn, args); };
  const STEM = { i18n: {}, state: {} };
  STEM.makeStore = () => ({ mode: 'live', _space: { sb: () => ({}), me: () => user, q: async p => p, rpc } });
  vm.runInNewContext(src, { STEM, console, location: { hash: '' }, Promise, JSON, Object, Array, Math, Date, String, Number, RegExp, Error, Set, Map });
  return { s: STEM.makeStore(), calls };
};
(async () => {
  let t = make(async fn => fn === 'next_up' ? [{ kind: 'mark', n: 3, link: '#my/academy/assignments', weight: 15 }] : null);
  let r = await t.s.nextUp(4);
  ok(r.length === 1 && r[0].kind === 'mark' && t.calls.length === 1 && t.calls[0][0] === 'next_up' && t.calls[0][1].p_limit === 4, 'live: the list comes from next_up(), with the limit');
  r = await t.s.nextUp();
  ok(t.calls[1][1].p_limit === 6, 'live: the default is six lines');
  t = make(async () => { throw new Error('Could not find the function public.next_up(p_limit) in the schema cache'); });
  r = await t.s.nextUp(4);
  ok(Array.isArray(r) && r.length === 0, 'live: before the database is updated there is simply no list');
  t = make(async () => { throw new Error('permission denied for function next_up'); });
  let msg = ''; try { await t.s.nextUp(4); } catch (e) { msg = e.message; }
  ok(msg.includes('permission denied'), 'live: a permission error is shown too (only a function that does not exist yet is quietly empty)');
  t = make(async () => { throw new Error('JWT expired'); });
  msg = ''; try { await t.s.nextUp(4); } catch (e) { msg = e.message; }
  ok(msg === 'JWT expired', 'live: a real error (such as an expired sign-in) is shown, not swallowed');
  t = make(async () => { throw new Error('should not be asked'); }, null);
  r = await t.s.nextUp(4);
  ok(Array.isArray(r) && r.length === 0 && t.calls.length === 0, 'live: a visitor gets nothing and the database is not asked');
  console.log(fails ? `\n${fails} check(s) failed` : '\nAll next up live checks passed');
  process.exit(fails ? 1 : 0);
})();
