/* Coding in many languages, all on the student's own device (nothing is sent away):
   - Python: Pyodide in a Web Worker (assets/js/python.js)
   - JavaScript: a Web Worker made for each run, so a stuck program can be stopped
   - Web page (HTML, CSS and JavaScript): a sandboxed frame with no access to Supademy, the login or the database
   - SQL: SQLite (sql.js) in a Web Worker; every run starts from an empty database
   Every runner answers run({ code, input, onOut, onErr, onStatus }) → Promise<{ error, images, tables, stopped }>. */
(() => {
const TIME_LIMIT = 20000;
const SQLJS = 'https://cdn.jsdelivr.net/npm/sql.js@1.10.3/dist/';

/* ---------- a small helper for "one worker per run" runners ---------- */
const workerRunner = (source, { label, startText = 'Running…' }) => {
  let worker = null, current = null;
  const end = result => { const c = current; current = null; if (!c) return; clearTimeout(c.timer); c.resolve(result); };
  const kill = () => { if (worker) { worker.terminate(); worker = null; } };
  return {
    get busy() { return !!current; },
    run(opts) {
      if (current) return Promise.reject(new Error('Another program is still running'));
      kill();
      worker = new Worker(URL.createObjectURL(new Blob([source], { type: 'text/javascript' })));
      return new Promise(resolve => {
        current = { ...opts, resolve, timer: setTimeout(() => this.stop(`Stopped: the program ran for more than ${TIME_LIMIT / 1000} seconds. Is there a loop that never ends?`), TIME_LIMIT) };
        const me = current;
        worker.onmessage = e => {
          const m = e.data;
          if (m.type === 'out') (me.onOut || (() => {}))(m.text);
          if (m.type === 'err') (me.onErr || (() => {}))(m.text);
          if (m.type === 'status') (me.onStatus || (() => {}))(m.text);
          if (m.type === 'done' && current === me) end({ images: [], tables: [], ...m.result });
        };
        worker.onerror = e => { e.preventDefault && e.preventDefault(); if (current === me) end({ error: /importScripts|NetworkError|load/i.test(e.message || '') ? `${label} could not be downloaded. Check your internet connection and press Run again.` : (e.message || `${label} stopped unexpectedly`), images: [], tables: [] }); };
        opts.onStatus && opts.onStatus(startText);
        worker.postMessage({ code: opts.code, input: opts.input || '' });
      });
    },
    stop(reason = 'Stopped.') { kill(); end({ error: reason, images: [], tables: [], stopped: true }); }
  };
};

/* ---------- JavaScript ---------- */
const JS_WORKER = `
const show = v => { if (typeof v === 'string') return v; if (v instanceof Error) return v.name + ': ' + v.message; if (typeof v === 'function') return String(v); if (v === undefined) return 'undefined';
  try { const s = JSON.stringify(v, (k, x) => typeof x === 'bigint' ? x + 'n' : x instanceof Map ? Object.fromEntries(x) : x instanceof Set ? [...x] : x, 2); return s === undefined ? String(v) : s; } catch (e) { return String(v); } };
const send = (type, a) => postMessage({ type, text: a.map(show).join(' ') + '\\n' });
console.log = console.info = console.debug = (...a) => send('out', a);
console.warn = console.error = (...a) => send('err', a);
console.table = d => send('out', [d]);
let answers = [];
self.prompt = self.input = (q = '') => { const v = answers.length ? answers.shift() : null; postMessage({ type: 'out', text: String(q) + (v == null ? '' : v) + '\\n' });
  if (v == null) throw new Error('prompt() needs a value. Type it in the "Program input" box, one answer per line.'); return v; };
self.alert = m => send('out', [String(m)]);
const where = err => { const m = /<anonymous>:(\\d+):(\\d+)/.exec(err && err.stack || ''); return m && +m[1] > 2 ? ' (line ' + (m[1] - 2) + ')' : ''; };
onmessage = async e => {
  answers = String(e.data.input || '').split('\\n'); if (answers[answers.length - 1] === '') answers.pop();
  try {
    const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
    await new AsyncFunction(e.data.code)();
    postMessage({ type: 'done', result: { error: null } });
  } catch (err) { postMessage({ type: 'done', result: { error: (err && err.name ? err.name + ': ' + err.message : String(err)) + where(err) } }); }
};`;

/* ---------- SQL ---------- */
const SQL_WORKER = `
importScripts('${SQLJS}sql-wasm.js');
const ready = initSqlJs({ locateFile: f => '${SQLJS}' + f });
onmessage = async e => {
  let SQL;
  try { SQL = await ready; } catch (err) { postMessage({ type: 'done', result: { error: 'The SQL engine could not be downloaded. Check your internet connection and press Run again.' } }); return; }
  const db = new SQL.Database();
  try {
    const res = db.exec(e.data.code);
    const tables = res.map(r => ({ columns: r.columns, rows: r.values.slice(0, 500), more: Math.max(0, r.values.length - 500) }));
    const changed = db.getRowsModified();
    if (!tables.length) postMessage({ type: 'out', text: 'Done. ' + (changed ? changed + ' row' + (changed === 1 ? '' : 's') + ' changed.' : 'Add a SELECT to see rows.') + '\\n' });
    postMessage({ type: 'done', result: { error: null, tables } });
  } catch (err) { postMessage({ type: 'done', result: { error: 'SQL error: ' + (err && err.message || err) } }); }
  finally { db.close(); }
};`;

/* ---------- Web page ---------- */
// What runs inside the page frame first: it passes console output up to Supademy. The frame is sandboxed without
// allow-same-origin, so it cannot read Supademy's storage, cookies or login.
const FRAME_HEAD = `<script>(()=>{const up=(l,a)=>{try{parent.postMessage({askolarFrame:1,level:l,text:a.map(v=>{try{return typeof v==='string'?v:JSON.stringify(v)}catch(e){return String(v)}}).join(' ')},'*')}catch(e){}};
['log','info','warn','error'].forEach(k=>{const o=console[k];console[k]=(...a)=>{up(k,a);o.apply(console,a)}});
window.alert=m=>up('log',[String(m)]);window.addEventListener('error',e=>up('error',[e.message+(e.lineno?' (line '+e.lineno+')':'')]));})();<\/script>`;
const pageDoc = (code, scripts) => {
  const body = scripts ? code : String(code).replace(/<script[\s\S]*?<\/script\s*>/gi, '');
  return /<head[^>]*>/i.test(body) ? body.replace(/<head[^>]*>/i, m => m + FRAME_HEAD) : FRAME_HEAD + body;
};

/* ---------- Languages ---------- */
const PY_EXAMPLES = [
  ['Hello and input', 'name = input("What is your name? ")\nprint("Selam,", name + "!")\nprint("Welcome to the Supademy coding lab.")\n', 'Abebe'],
  ['Times table (loops)', 'n = 7\nfor i in range(1, 11):\n    print(n, "x", i, "=", n * i)\n', ''],
  ['Falling ball (physics graph)', 'import matplotlib.pyplot as plt\n\ng = 9.8          # m/s²\ntimes = [t / 10 for t in range(0, 31)]   # 0 to 3 seconds\ndistance = [0.5 * g * t**2 for t in times]\n\nfor t, d in zip(times[::5], distance[::5]):\n    print(f"after {t:.1f} s the ball has fallen {d:.1f} m")\n\nplt.plot(times, distance)\nplt.xlabel("Time (s)")\nplt.ylabel("Distance fallen (m)")\nplt.title("A ball dropped from rest")\nplt.show()\n', ''],
  ['Rolling two dice (probability)', 'import random\nimport matplotlib.pyplot as plt\n\nrolls = 1000\ncounts = {total: 0 for total in range(2, 13)}\nfor _ in range(rolls):\n    counts[random.randint(1, 6) + random.randint(1, 6)] += 1\n\nfor total, c in counts.items():\n    print(total, "#" * (c // 10))\n\nplt.bar(list(counts.keys()), list(counts.values()))\nplt.xlabel("Total of two dice")\nplt.ylabel("How many times")\nplt.show()\n', ''],
  ['Savings that grow (compound interest)', 'birr = 1000      # starting savings\nrate = 0.07      # 7% interest each year\n\nfor year in range(1, 11):\n    birr = birr * (1 + rate)\n    print("Year", year, ":", round(birr, 2), "birr")\n', ''],
  ['Lake Tana fish population (biology)', '# A simple model: fish grow by 30% a year, but the lake can hold at most 5000.\nimport matplotlib.pyplot as plt\n\nfish = 200\ncapacity = 5000\nyears, sizes = [], []\nfor year in range(25):\n    years.append(year)\n    sizes.append(fish)\n    fish = fish + 0.3 * fish * (1 - fish / capacity)\n\nprint("After 25 years:", round(fish), "fish")\nplt.plot(years, sizes)\nplt.xlabel("Year")\nplt.ylabel("Number of fish")\nplt.show()\n', '']
];
const JS_EXAMPLES = [
  ['Hello and input', 'const name = prompt("What is your name? ");\nconsole.log(`Selam, ${name}!`);\nconsole.log("Welcome to JavaScript on Supademy.");\n', 'Hirut'],
  ['Arrays and averages', 'const marks = [78, 91, 64, 88, 70];\nconst total = marks.reduce((sum, m) => sum + m, 0);\nconsole.log("Average:", (total / marks.length).toFixed(1));\nconsole.log("Best mark:", Math.max(...marks));\nconsole.log("Passed:", marks.filter(m => m >= 70));\n', ''],
  ['Objects (a class list)', 'const students = [\n  { name: "Abebe", grade: 9, score: 82 },\n  { name: "Meseret", grade: 10, score: 95 },\n  { name: "Dawit", grade: 9, score: 67 }\n];\n\nstudents.sort((a, b) => b.score - a.score);\nfor (const s of students) {\n  console.log(`${s.name} (grade ${s.grade}): ${s.score}`);\n}\n', ''],
  ['Functions (temperature)', 'function toFahrenheit(c) {\n  return c * 9 / 5 + 32;\n}\n\nfor (const c of [0, 15, 25, 37, 100]) {\n  console.log(`${c} °C = ${toFahrenheit(c)} °F`);\n}\n', ''],
  ['Waiting (async)', 'const wait = ms => new Promise(r => setTimeout(r, ms));\n\nfor (let i = 3; i > 0; i--) {\n  console.log(i + "…");\n  await wait(500);\n}\nconsole.log("Launch! 🚀");\n', '']
];
const WEB_EXAMPLES = [
  ['A first web page', '<!doctype html>\n<html>\n<head>\n  <style>\n    body { font-family: system-ui, sans-serif; margin: 24px; background: #f5f7ff; }\n    h1 { color: #4338ca; }\n    .card { background: white; padding: 16px; border-radius: 12px; box-shadow: 0 2px 8px #0001; }\n  </style>\n</head>\n<body>\n  <h1>Hello from my page</h1>\n  <div class="card">\n    <p>I am learning HTML and CSS on Supademy.</p>\n    <button id="btn">Click me</button>\n    <p id="out"></p>\n  </div>\n  <script>\n    let clicks = 0;\n    document.getElementById("btn").onclick = () => {\n      clicks++;\n      document.getElementById("out").textContent = "Clicked " + clicks + " times";\n      console.log("click", clicks);\n    };\n  </script>\n</body>\n</html>\n'],
  ['Drawing on a canvas', '<!doctype html>\n<html>\n<body style="margin:0;background:#0f172a">\n  <canvas id="c" width="400" height="300"></canvas>\n  <script>\n    const ctx = document.getElementById("c").getContext("2d");\n    // the Sun and three planets\n    ctx.fillStyle = "#facc15";\n    ctx.beginPath(); ctx.arc(200, 150, 30, 0, Math.PI * 2); ctx.fill();\n    const planets = [[70, "#60a5fa", 8], [110, "#f87171", 10], [140, "#34d399", 6]];\n    planets.forEach(([r, color, size], i) => {\n      ctx.strokeStyle = "#334155";\n      ctx.beginPath(); ctx.arc(200, 150, r, 0, Math.PI * 2); ctx.stroke();\n      const a = i * 2;\n      ctx.fillStyle = color;\n      ctx.beginPath(); ctx.arc(200 + r * Math.cos(a), 150 + r * Math.sin(a), size, 0, Math.PI * 2); ctx.fill();\n    });\n  </script>\n</body>\n</html>\n'],
  ['A tiny quiz', '<!doctype html>\n<html>\n<head>\n  <style>\n    body { font-family: system-ui, sans-serif; margin: 24px; }\n    button { margin: 4px; padding: 8px 14px; border-radius: 8px; border: 1px solid #c7d2fe; background: #eef2ff; cursor: pointer; }\n  </style>\n</head>\n<body>\n  <h2>What gas do plants take in?</h2>\n  <button>Oxygen</button><button>Carbon dioxide</button><button>Nitrogen</button>\n  <p id="msg"></p>\n  <script>\n    document.querySelectorAll("button").forEach(b => b.onclick = () => {\n      document.getElementById("msg").textContent = b.textContent === "Carbon dioxide" ? "Correct! 🌱" : "Try again.";\n    });\n  </script>\n</body>\n</html>\n']
];
const SQL_EXAMPLES = [
  ['A class table', '-- Make a table, fill it, then ask questions about it.\nCREATE TABLE students (name TEXT, grade INTEGER, score INTEGER);\n\nINSERT INTO students VALUES\n  (\'Abebe\', 9, 82),\n  (\'Meseret\', 10, 95),\n  (\'Dawit\', 9, 67),\n  (\'Hana\', 10, 74);\n\nSELECT name, score FROM students WHERE score >= 70 ORDER BY score DESC;\n'],
  ['Counting and averages', 'CREATE TABLE students (name TEXT, grade INTEGER, score INTEGER);\nINSERT INTO students VALUES (\'Abebe\', 9, 82), (\'Meseret\', 10, 95), (\'Dawit\', 9, 67), (\'Hana\', 10, 74), (\'Yonas\', 11, 88);\n\nSELECT grade, COUNT(*) AS students, ROUND(AVG(score), 1) AS average\nFROM students\nGROUP BY grade\nORDER BY grade;\n'],
  ['Joining two tables', 'CREATE TABLE clubs (id INTEGER PRIMARY KEY, name TEXT);\nCREATE TABLE members (student TEXT, club_id INTEGER);\n\nINSERT INTO clubs VALUES (1, \'STEM club\'), (2, \'Chess club\');\nINSERT INTO members VALUES (\'Abebe\', 1), (\'Hana\', 1), (\'Dawit\', 2);\n\nSELECT clubs.name AS club, members.student\nFROM members JOIN clubs ON clubs.id = members.club_id\nORDER BY club;\n']
];

STEM.langs = {
  python: { id: 'python', name: 'Python', note: 'Maths, science, data and graphs', ext: 'py', mime: 'text/x-python', tab: 4, indentAfter: /:\s*$/, input: true, examples: PY_EXAMPLES, color: '#0f766e',
    first: 'The first run downloads Python (about 10 MB), so it can be slow on a weak connection. After that it is fast.',
    get busy() { return STEM.python.busy; }, run: o => STEM.python.run(o), stop: r => STEM.python.stop(r) },
  javascript: { id: 'javascript', name: 'JavaScript', note: 'The language of the web', ext: 'js', mime: 'text/javascript', tab: 2, indentAfter: /[{([]\s*$/, input: true, examples: JS_EXAMPLES, color: '#ca8a04',
    first: 'Use console.log() to show results and prompt() to read the program input. You can use await.', ...(() => { const r = workerRunner(JS_WORKER, { label: 'JavaScript' }); return { get busy() { return r.busy; }, run: o => r.run(o), stop: x => r.stop(x) }; })() },
  web: { id: 'web', name: 'Web page', note: 'HTML, CSS and JavaScript', ext: 'html', mime: 'text/html', tab: 2, indentAfter: /(<(?!\/|!|br|hr|img|input|meta|link)[a-z][^<>]*[^/]>\s*$)|[{(]\s*$/i, examples: WEB_EXAMPLES, color: '#e11d48', page: true,
    first: 'The preview updates as you type. Scripts run when you press Run. The page runs in a sealed box: it cannot see your Supademy account.' },
  sql: { id: 'sql', name: 'SQL', note: 'Databases and questions about data', ext: 'sql', mime: 'application/sql', tab: 2, indentAfter: /\(\s*$/, examples: SQL_EXAMPLES, color: '#2563eb',
    first: 'Every run starts with an empty database, so create and fill your tables in the same program. The first run downloads the SQL engine (about 1 MB).', ...(() => { const r = workerRunner(SQL_WORKER, { label: 'The SQL engine', startText: 'Starting the database…' }); return { get busy() { return r.busy; }, run: o => r.run(o), stop: x => r.stop(x) }; })() }
};
STEM.langList = ['python', 'javascript', 'web', 'sql'];

/* Web page preview: write the page into a sandboxed frame and pass its console to onOut/onErr */
STEM.webPreview = (frame, code, { scripts = false, onOut, onErr } = {}) => {
  if (frame._listen) window.removeEventListener('message', frame._listen);
  frame._listen = e => { if (e.source !== frame.contentWindow || !e.data || !e.data.askolarFrame) return; const f = /warn|error/.test(e.data.level) ? onErr : onOut; if (f) f(String(e.data.text || '').slice(0, 4000) + '\n'); };
  window.addEventListener('message', frame._listen);
  frame.setAttribute('sandbox', scripts ? 'allow-scripts' : '');
  frame.srcdoc = pageDoc(code, scripts);
};
STEM.onLeave = STEM.onLeave || [];
STEM.onLeave.push(() => document.querySelectorAll('iframe.webframe').forEach(f => { if (f._listen) window.removeEventListener('message', f._listen); }));

STEM.renderTables = (tables) => (tables || []).map(t => `<div class="sqltable"><table><thead><tr>${t.columns.map(c => `<th>${STEM.escapeHTML(String(c))}</th>`).join('')}</tr></thead>
  <tbody>${t.rows.map(r => `<tr>${r.map(v => `<td${v === null ? ' class="nul"' : ''}>${v === null ? 'NULL' : STEM.escapeHTML(String(v))}</td>`).join('')}</tr>`).join('')}</tbody></table>
  <p class="note">${t.rows.length} row${t.rows.length === 1 ? '' : 's'}${t.more ? ` shown (${t.more} more not shown)` : ''}</p></div>`).join('');
})();
