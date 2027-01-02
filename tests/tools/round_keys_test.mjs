// This repository is public, so an answer of a real competition round must never be in it: not a quiz key, a lab target, a hidden test
// or the hidden half of a data challenge. Examples in the tests, in the demo data and in the sample store are made up and may stay.
//   node tests/tools/round_keys_test.mjs
// With SUPADEMY_PRIVATE=<folder of the private answer files> it also looks for the real texts themselves.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

let fails = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) fails++; };
const TABLES = ['competition_keys', 'competition_lab_keys', 'arena_hidden_tests', 'quest_versions', 'data_challenge_keys'];
const MADE_UP = [/^backend\/tests\//, /^backend\/supabase\/demo\//, /^apps\/web\/tests\//, /^tests\//];
// a row written out in SQL: insert into … values ('id', 2) or a select of plain values. Functions that copy variables are fine.
const ROW = new RegExp(String.raw`insert\s+into\s+(?:public\.)?(${TABLES.join('|')})\b[^;]{0,300}?\bvalues\s*\(\s*(?:'[^']*'|[a-z_0-9]+)(?:::\w+)?\s*,\s*[^;]*?(?<![\w$])(?:-?\d|'|array\[)`, 'i');
const KEYED = /\b(quiz\s*=\s*\[|target\s*=\s*-?\d|hidden\s*=\s*\[)/;
export const findKeys = (file, text) => {
  if (MADE_UP.some(r => r.test(file))) return [];
  const out = [];
  if (/\.(sql|py|mjs|js|json|md|ts)$/.test(file)) for (const part of text.split(';')) { const m = ROW.exec(part + ';'); if (m && !/\bnew\.|\bp_\w+/.test(part)) out.push(`a row of ${m[1]}`); }
  if (/^tools\/starter\/|^tools\/arena\//.test(file) && KEYED.test(text)) out.push('an answer list in a content tool');
  return out;
};

const id = "'50ade300-0014-4000-8000-000000000001'";
check(findKeys('backend/supabase/content/x.sql', `insert into public.competition_keys (question_id, correct) values (${id}, 1) on conflict do nothing;`).length === 1, 'a quiz key written out in SQL is found');
check(findKeys('backend/supabase/content/x.sql', `insert into competition_lab_keys (competition_id, target, tolerance) values (${id}, 1.0, 0.05);`).length === 1, 'a lab target is found');
check(findKeys('tools/starter/content.py', " quiz=[('What is 1 + 1?', ['1', '2'], 1)]").length === 1, 'an answer list in the starter tool is found');
check(findKeys('backend/tests/sql/x_test.sql', `insert into competition_keys values (${id}, 1);`).length === 0, 'made-up answers in a test may stay');
check(findKeys('backend/supabase/migrations/x.sql', 'insert into competition_keys (question_id, correct) values (qid, p_correct);').length === 0, 'a function that saves what an organizer typed is fine');

const files = execFileSync('git', ['ls-files'], { encoding: 'utf8', maxBuffer: 1 << 25 }).split('\n').filter(f => f && !/\.(png|jpe?g|webp|gif|ico|ttf|woff2?|mp4|mp3|pdf|jar|glb|bin|wasm)$/i.test(f) && existsSync(f));
const text = new Map(files.map(f => [f, readFileSync(f, 'utf8')]));
const found = [...text].flatMap(([f, t]) => findKeys(f, t).map(w => `${f}: ${w}`));
check(found.length === 0, `no answer of a real round is in the repository${found.length ? '\n     ' + found.join('\n     ') : ''}`);

const dir = process.env.SUPADEMY_PRIVATE;
if (dir) {
  const words = new Set(); const grab = x => typeof x === 'string' ? x.length > 24 && !x.startsWith('PRIVATE') && words.add(x.trim()) : x && typeof x === 'object' && Object.values(x).forEach(grab);
  for (const f of readdirSync(dir)) if (f.endsWith('.json') && statSync(join(dir, f)).isFile()) grab(JSON.parse(readFileSync(join(dir, f), 'utf8')));
  const seen = [...words].filter(w => [...text].some(([, t]) => t.includes(w)));
  check(words.size > 0 && seen.length === 0, `none of the ${words.size} private texts is in the repository${seen.length ? ': ' + seen.slice(0, 5).join(' | ') : ''}`);
}
console.log(fails ? `${fails} failed` : 'All round-key tests passed'); process.exit(fails ? 1 : 0);
