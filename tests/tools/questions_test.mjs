// The browser marks questions with the same rules as the database: both read the cases in backend/tests/sql/questions_test.sql.
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
const root = new URL('../../', import.meta.url), read = p => readFileSync(new URL(p, root), 'utf8');
const ctx = vm.createContext({ STEM: {}, console }); vm.runInContext(read('apps/web/assets/js/space/questions.js'), ctx);
const Q = ctx.STEM.questions, cases = JSON.parse(/\$cases\$([\s\S]*?)\$cases\$/.exec(read('backend/tests/sql/questions_test.sql'))[1]);
let bad = 0; const check = (ok, label) => { if (!ok) { bad++; console.log('FAIL ' + label); } };
check(cases.length >= 45, 'the cases were read');
cases.forEach((c, i) => {
  if (c.fault) { const f = Q.fault(c.fault); check(f === c.says, `case ${i + 1} says "${f}" instead of "${c.says}"`); return; }
  const k = Q.check(c.q, c.a, c.trust !== false);
  check(k.why === c.why && k.got === c.got && k.pending === !!c.pending && k.ok === (c.why === 'right') && k.hit === c.hit && k.of === c.of, `case ${i + 1} ${JSON.stringify(c)} gives ${JSON.stringify(k)}`);
});
const open = (q, seed) => JSON.stringify(Q.open(q, seed));
check(!/9\.8/.test(open({ kind: 'number', question: 'g', spec: { value: '9.8' } })), 'a number question does not give its number');
for (let i = 0; i < 40; i++) check(Q.open({ kind: 'order', question: 'o', spec: { items: ['a', 'b', 'c'] } }, 's' + i).spec.mixed.join('') !== 'abc', 'things to order never arrive in the right order');
check(!/solution|pairs/.test(open({ kind: 'code', question: 'c', spec: { solution: 's' } }) + open({ kind: 'match', question: 'm', spec: { pairs: [['a', '1'], ['b', '2']] } })), 'no key in code and pairs');
if (bad) { console.log(bad + ' failed'); process.exit(1); } console.log(`questions: all ${cases.length} cases mark as in the database`);
