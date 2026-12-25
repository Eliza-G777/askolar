// Every database call in the website, the phone app and the server functions, checked against
// packages/contracts/db.json (the database as the migrations build it): function names and their parameters,
// table names, and the columns named in select, filter, order, insert and update. No database is needed here.
//   node tests/contracts/check_calls.mjs [--list]
// The demo mode of each app never reaches the database, so without this a misspelt name shows only on the live site.
import { readFileSync, readdirSync } from 'node:fs';
import { join, resolve, dirname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

// CONTRACT_ROOT checks another copy of the repository (used to prove the check catches mistakes)
const ROOT = resolve(process.env.CONTRACT_ROOT || join(dirname(fileURLToPath(import.meta.url)), '..', '..'));
const DB = JSON.parse(readFileSync(join(ROOT, 'packages', 'contracts', 'db.json'), 'utf8'));
const problems = [], seen = { rpc: 0, table: 0, column: 0, dynamic: [] };

const walk = (d, ext, skip = []) => readdirSync(join(ROOT, d), { withFileTypes: true }).flatMap(e => {
  const p = `${d}/${e.name}`;
  if (skip.some(s => p.startsWith(s))) return [];
  return e.isDirectory() ? walk(p, ext, skip) : ext.test(e.name) ? [p] : [];
});
const FILES = [
  ...walk('apps/web/assets/js', /\.js$/, ['apps/web/assets/js/lang', 'apps/web/assets/js/sims']),
  ...walk('apps/mobile/lib', /\.dart$/),
  ...walk('netlify', /\.(mjs|js|ts)$/),
  ...walk('backend/supabase/functions', /\.(mjs|js|ts)$/),
];

// helpers that are handed a table's name as a word: each is checked where it is called
const HELPERS = { 'apps/web/assets/js/space/store-arena.js': /\b(list|replace)\(\s*'([a-z0-9_]+)'\s*,(?:\s*id\s*,\s*'([a-z0-9_]+)')?/g };

/* ---------- a small reader that understands strings and comments, so brackets inside them do not count ---------- */
const skipString = (s, i) => {            // i is at the opening quote; returns the index just after the closing one
  const q = s[i];
  for (let j = i + 1; j < s.length; j++) {
    if (s[j] === '\\') { j++; continue; }
    if (q === '`' && s[j] === '$' && s[j + 1] === '{') { j = matching(s, j + 1); continue; }
    if (s[j] === q) return j + 1;
  }
  return s.length;
};
const skipComment = (s, i) => {           // the index just after the comment that starts at i, or 0 when none does
  if (s[i + 1] === '/') return s.indexOf('\n', i) + 1 || s.length;
  if (s[i + 1] !== '*') return 0;
  const end = s.indexOf('*/', i + 2);
  return end < 0 ? s.length : end + 2;
};
const skipRegex = (s, i) => {             // only called where a regular expression can start
  let cls = false;
  for (let j = i + 1; j < s.length && s[j] !== '\n'; j++) {
    if (s[j] === '\\') { j++; continue; }
    if (s[j] === '[') cls = true; else if (s[j] === ']') cls = false; else if (s[j] === '/' && !cls) return j + 1;
  }
  return 0;
};
function matching(s, open) {              // index of the bracket that closes s[open]
  const pairs = { '(': ')', '{': '}', '[': ']' }, stack = [];
  let prev = '';
  for (let i = open; i < s.length; i++) {
    const c = s[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(s, i) - 1; prev = 'a'; continue; }
    if (c === '/') {
      const k = skipComment(s, i);
      if (k) { i = k - 1; continue; }
      if (!prev || '(,=:;!&|?{}[+-*%<>~^'.includes(prev)) { const r = skipRegex(s, i); if (r) { i = r - 1; prev = 'a'; continue; } }
    }
    if (pairs[c]) stack.push(pairs[c]);
    else if (c === stack[stack.length - 1]) { stack.pop(); if (!stack.length) return i; }
    if (!/\s/.test(c)) prev = c;
  }
  return s.length;
}
// the source with its comments turned to spaces, so a call written in a comment is not counted (lines keep their numbers)
const withoutComments = s => {
  const out = s.split('');
  let prev = '';
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(s, i) - 1; prev = 'a'; continue; }
    if (c === '/') {
      const k = skipComment(s, i);
      if (k) { for (let j = i; j < k; j++) if (out[j] !== '\n') out[j] = ' '; i = k - 1; continue; }
      if (!prev || '(,=:;!&|?{}[+-*%<>~^'.includes(prev)) { const r = skipRegex(s, i); if (r) { i = r - 1; prev = 'a'; continue; } }
    }
    if (!/\s/.test(c)) prev = c;
  }
  return out.join('');
};
// split the inside of a bracket at its own commas
const split = body => {
  const parts = []; let from = 0;
  for (let i = 0; i < body.length; i++) {
    const c = body[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(body, i) - 1; continue; }
    if (c === '/') { const k = skipComment(body, i); if (k) { i = k - 1; continue; } }
    if (c === '(' || c === '{' || c === '[') { i = matching(body, i); continue; }
    if (c === ',') { parts.push(body.slice(from, i)); from = i + 1; }
  }
  parts.push(body.slice(from));
  return parts.map(x => x.replace(/^\s*(\/\/[^\n]*\n\s*|\/\*[\s\S]*?\*\/\s*)*/, '').trim()).filter(Boolean);
};
const literal = x => { const m = /^(['"`])((?:\\.|(?!\1)[^\\])*)\1$/.exec(x || ''); return m && !(m[1] === '`' && m[2].includes('${')) ? m[2] : null; };
// the keys of an object or map literal; null when some cannot be known (a spread, a computed name, a variable)
const keys = text => {
  if (!text || text[0] !== '{') return null;
  const out = [];
  for (const part of split(text.slice(1, matching(text, 0)))) {
    if (part.startsWith('...') || part.startsWith('[') || part.startsWith('if ') || part.startsWith('for ')) return null;
    const m = /^(?:(['"])([A-Za-z_]\w*)\1|([A-Za-z_]\w*))\s*(?::|$)/.exec(part);
    if (!m) return null;
    out.push(m[2] || m[3]);
  }
  return out;
};

/* ---------- checks ---------- */
const where = (file, src, i) => `${file}:${src.slice(0, i).split('\n').length}`;
const col = (table, name, at, how) => {
  const t = DB.tables[table];
  if (!t || !name || name === '*' || name.includes('.') || name.includes('->')) return;
  seen.column++;
  if (!(name in t.columns)) problems.push(`${at}: ${how} names the column "${name}", which "${table}" does not have`);
};
// the columns of a select list such as "id, title, author:profiles!courses_owner_fkey(full_name)"
const selected = (table, list, at) => {
  for (let item of split(list)) {
    if (item.includes('(')) {
      const head = item.slice(0, item.indexOf('(')).trim().split(':').pop().split('!')[0].trim();
      const inner = item.slice(item.indexOf('(') + 1, item.lastIndexOf(')'));
      if (DB.tables[head]) selected(head, inner, at);
      else if (head && !DB.tables[table]?.columns[head]) problems.push(`${at}: select embeds "${head}", which is not a table`);
      continue;
    }
    item = item.split('::')[0].trim();
    if (item.includes(':')) item = item.split(':')[1].trim();
    if (item !== 'count' && /^[a-z_*][a-z0-9_]*$/i.test(item)) col(table, item, at, 'select');
  }
};
const FILTERS = new Set(['eq', 'neq', 'gt', 'gte', 'lt', 'lte', 'like', 'ilike', 'is', 'in', 'inFilter', 'isFilter', 'order', 'contains', 'not', 'filter', 'overlaps']);

// follow the calls chained on a .from('table'): .select(…).eq(…).order(…); returns them
const chain = (file, src, i, table) => {
  const calls = [];
  while (true) {
    const m = /^(?:\s|\/\/[^\n]*\n|\/\*[\s\S]*?\*\/)*\??\.\s*([A-Za-z_]\w*)\s*(?:<[^()]*>)?\s*\(/.exec(src.slice(i, i + 400));
    if (!m) return calls;
    const open = i + m[0].length - 1, close = matching(src, open), args = split(src.slice(open + 1, close)), name = m[1], at = where(file, src, open);
    calls.push({ name, args });
    if (name === 'select' && args[0] && literal(args[0]) !== null) selected(table, literal(args[0]), at);
    else if (FILTERS.has(name) && literal(args[0]) !== null) col(table, literal(args[0]), at, name);
    else if ((name === 'insert' || name === 'update' || name === 'upsert') && args[0]) {
      const objects = args[0][0] === '[' ? split(args[0].slice(1, -1)) : [args[0]];
      for (const o of objects) for (const k of keys(o) || []) col(table, k, at, name);
    }
    i = close + 1;
  }
};

/* ---------- every list must be bounded: a screen's cost must not grow with the number of schools ---------- */
// bounded: one row, a limit or range, a count only, or filtered to something that belongs to one person, course, class,
// school and so on. Small reference tables may be read whole. Anything else must be listed, with why, in
// unbounded_lists.json, so a new one cannot slip in unnoticed.
const OWNERS = new Set(['id', 'user_id', 'payer_id', 'author_id', 'owner_id', 'created_by', 'tutor_id', 'student_id', 'guardian_id', 'course_id', 'class_id',
  'exam_id', 'assignment_id', 'lesson_id', 'section_id', 'school_id', 'requester_id', 'term_id', 'question_id', 'competition_id', 'challenge_id', 'post_id', 'assessment_id', 'room_id', 'session_id',
  'community_id', 'thread_id', 'entry_id', 'team_id', 'request_id', 'slug', 'code', 'username', 'tx_ref', 'key']);
const SMALL = new Set(['subjects', 'labs', 'app_settings', 'team_members']);
const bounded = (table, calls) => {
  if (calls.some(c => ['insert', 'update', 'upsert', 'delete'].includes(c.name))) return true;
  if (!calls.some(c => c.name === 'select')) return true;       // nothing is read here (a helper adds it, and is checked there)
  if (calls.some(c => ['limit', 'range', 'single', 'maybeSingle'].includes(c.name))) return true;
  if (calls.some(c => c.name === 'select' && /\bhead\s*:\s*true/.test(c.args.join(',')))) return true;
  if (calls.some(c => ['eq', 'in', 'inFilter'].includes(c.name) && OWNERS.has(literal(c.args[0])))) return true;
  return SMALL.has(table);
};
const lists = {};

const rpc = (file, src, index, name, paramsText) => {
  seen.rpc++;
  const at = where(file, src, index), overloads = DB.functions[name];
  if (!overloads) { problems.push(`${at}: calls the function "${name}", which the database does not have`); return; }
  const given = paramsText ? keys(paramsText) : [];
  if (given === null) return;
  const fits = overloads.some(o => given.every(k => o.args.includes(k)) && o.args.slice(0, o.required).every(k => given.includes(k)));
  if (!fits) problems.push(`${at}: calls ${name}(${given.join(', ')}), but it takes ${overloads.map(o => `(${o.args.map((a, i) => i < o.required ? a : a + '?').join(', ')})`).join(' or ')}`);
};

for (const file of FILES) {
  const src = withoutComments(readFileSync(join(ROOT, file), 'utf8')), dart = file.endsWith('.dart');
  // functions: rpc('name', {…}) in JavaScript, .rpc('name', params: {…}) in Dart
  for (const m of src.matchAll(/(?<![A-Za-z0-9_])rpc\s*(?:<[^()]*>)?\(/g)) {
    const open = m.index + m[0].length - 1, args = split(src.slice(open + 1, matching(src, open)));
    const name = literal(args[0]);
    if (name === null) { if (args[0] && !/^\(?\s*fn\b/.test(args[0])) seen.dynamic.push(`${where(file, src, m.index)} rpc(${args[0].slice(0, 30)})`); continue; }
    const params = dart ? (args.find(a => a.startsWith('params:')) || '').replace(/^params:\s*(const\s+)?/, '') : args[1];
    rpc(file, src, m.index, name, params || '');
  }
  // tables: .from('name') followed by its chain (storage.from names a file bucket, not a table)
  for (const m of src.matchAll(/(?<!storage)\.\s*from\s*\(\s*(['"])([a-z0-9_]+)\1\s*\)/g)) {
    seen.table++;
    if (!DB.tables[m[2]]) { problems.push(`${where(file, src, m.index)}: reads the table "${m[2]}", which the database does not have`); continue; }
    const calls = chain(file, src, m.index + m[0].length, m[2]);
    if (!file.startsWith('netlify/') && !bounded(m[2], calls)) (lists[`${file} ${m[2]}`] ||= []).push(where(file, src, m.index));
  }
  // a table name held in a variable: reported, and checked at the helper's callers when the helper is listed above
  if (!HELPERS[file]) for (const m of src.matchAll(/(?:\bsb\(\)|\bsb|\b_?client)\s*\.from\(\s*([A-Za-z_]\w*)\s*\)/g)) seen.dynamic.push(`${where(file, src, m.index)} from(${m[1]})`);
  for (const m of HELPERS[file] ? src.matchAll(HELPERS[file]) : []) {
    const at = where(file, src, m.index);
    seen.table++;
    if (!DB.tables[m[2]]) { problems.push(`${at}: reads the table "${m[2]}", which the database does not have`); continue; }
    col(m[2], 'competition_id', at, m[1]); if (m[3]) col(m[2], m[3], at, 'order');
  }
  // the server functions call the REST address directly
  for (const m of src.matchAll(/rest\/v1\/(rpc\/)?([a-z0-9_]+)([?][^'"`\s]*)?/g)) {
    const at = where(file, src, m.index);
    if (m[1]) { seen.rpc++; if (!DB.functions[m[2]]) problems.push(`${at}: calls the function "${m[2]}", which the database does not have`); continue; }
    if (m[2] === 'rpc') continue;
    seen.table++;
    if (!DB.tables[m[2]]) { problems.push(`${at}: reads the table "${m[2]}", which the database does not have`); continue; }
    const q = new URLSearchParams((m[3] || '').slice(1));
    const sel = q.get('select'); if (sel && !sel.includes('${')) selected(m[2], sel, at);
    for (const [k] of q) if (!['select', 'order', 'limit', 'offset', 'on_conflict', 'or', 'and'].includes(k) && !k.includes('$')) col(m[2], k, at, 'the filter');
  }
  // live updates subscribe to tables by name
  for (const m of src.matchAll(/schema:\s*(['"])public\1\s*,\s*table:\s*(['"])([a-z0-9_]+)\2/g)) {
    seen.table++;
    if (!DB.tables[m[3]]) problems.push(`${where(file, src, m.index)}: listens to the table "${m[3]}", which the database does not have`);
  }
}

const ALLOWED = JSON.parse(readFileSync(join(ROOT, 'tests', 'contracts', 'unbounded_lists.json'), 'utf8')).lists;
for (const [key, at] of Object.entries(lists)) {
  const ok = ALLOWED[key]?.count || 0;
  if (at.length > ok) problems.push(`${at.join(', ')}: reads a whole "${key.split(' ')[1]}" list with no limit and no owner filter (${at.length} here, ${ok} listed in tests/contracts/unbounded_lists.json). Bound it, or list it there with the reason`);
}
for (const [key, entry] of Object.entries(ALLOWED)) if ((lists[key]?.length || 0) < entry.count)
  problems.push(`tests/contracts/unbounded_lists.json lists ${entry.count} unbounded read(s) for "${key}", but there are ${lists[key]?.length || 0} now: lower or remove it`);
if (process.argv.includes('--list')) {
  for (const d of seen.dynamic) console.log('not checked (the name is built at run time):', d);
  for (const [key, at] of Object.entries(lists)) console.log('unbounded:', key, at.join(' '));
}
if (problems.length) { for (const p of problems) console.log('FAIL ' + p); console.log(`\n${problems.length} call(s) do not match the database`); process.exit(1); }
console.log(`ok: ${seen.rpc} function calls, ${seen.table} table uses and ${seen.column} columns match the database (${seen.dynamic.length} built at run time, --list shows them)`);
