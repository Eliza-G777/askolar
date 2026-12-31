/* The investigation beside every lab: predict, test, explain, with a data notebook that reads the lab's own controls
   and readouts and draws the graph, classroom tools (pause, slow motion, hide the numbers, a pen, a class vote), a printable
   worksheet and report. It works from the page, so a new simulation gets it by adding a lesson in lab-lessons.js. Loaded only when a
   lab page is open; its styles come with it, so the first visit pays nothing. */
(() => {
const ui = STEM.ui, { E } = ui;
const MAX = 30;

const TEXT = {
  en: { go: 'Investigate', predict: 'Predict', test: 'Test', explain: 'Explain', lock: 'This is my prediction', change: 'Change my prediction', mine: 'Your prediction',
    steps: 'Try this', note: 'What do you notice? (optional)', record: 'Record this reading', recorded: 'Reading {n} recorded', full: 'The notebook holds 30 readings. Clear some first.',
    book: 'Data notebook', empty: 'Set the lab the way you want it, then record. Change one thing and record again.', clear: 'Clear readings', sure: 'Remove every reading in this notebook?',
    csv: 'Download the table', across: 'Across', up: 'Up', graphNeed: 'Record two readings with different numbers to draw a graph.', next: 'Now explain it', say: 'Explain what happened. Use your readings as evidence.',
    check: 'Check my prediction', right: 'Your prediction was right.', wrong: 'Not what you predicted. That is how science moves.', answer: 'What happens', life: 'Where this matters', report: 'Print my report', toreport: 'Add to my lab report', added: 'Added to your lab report, below the lab',
    none: 'You have not made a prediction yet.', pause: 'Pause', play: 'Play', slow: 'Slow motion', hide: 'Hide the numbers', show: 'Show the numbers', pen: 'Pen', wipe: 'Wipe the pen', tools: 'Lab tools', seen: 'Seen', yes: 'Yes', no: 'No', rname: 'lab report',
    vote: 'Class vote', reveal: 'Show the answer', vclear: 'Clear votes', more: 'One more vote', less: 'One vote fewer', sheet: 'Print a worksheet', name: 'Name', date: 'Date',
    shape: 'shown as', fit: 'Best straight line', slope: 'Gradient', cuts: 'Crosses the up axis at', r2: 'How close to a straight line (R²)', third: 'Two points always make a straight line. Record a third to test it.' },
  am: { go: 'መርምር', predict: 'ገምት', test: 'ሞክር', explain: 'አብራራ', lock: 'ይህ የእኔ ግምት ነው', change: 'ግምቴን ልቀይር', mine: 'የእርስዎ ግምት',
    steps: 'ይህን ይሞክሩ', note: 'ምን አስተዋሉ? (አማራጭ)', record: 'ይህን ንባብ መዝግብ', recorded: 'ንባብ {n} ተመዝግቧል', full: 'ማስታወሻው 30 ንባቦች ይይዛል። መጀመሪያ ጥቂት ያጥፉ።',
    book: 'የመረጃ ማስታወሻ', empty: 'ቤተ ሙከራውን እንደሚፈልጉት ያዘጋጁና ይመዝግቡ። አንድ ነገር ቀይረው እንደገና ይመዝግቡ።', clear: 'ንባቦችን አጥፋ', sure: 'በዚህ ማስታወሻ ያሉት ንባቦች በሙሉ ይጥፉ?',
    csv: 'ሠንጠረዡን አውርድ', across: 'አግድም', up: 'ቁልቁል', graphNeed: 'ግራፍ ለመሳል የተለያዩ ቁጥሮች ያሏቸው ሁለት ንባቦች ይመዝግቡ።', next: 'አሁን ያብራሩ', say: 'ምን እንደተከሰተ ያብራሩ። ንባቦችዎን እንደ ማስረጃ ይጠቀሙ።',
    check: 'ግምቴን አረጋግጥ', right: 'ግምትዎ ትክክል ነበር።', wrong: 'ከገመቱት የተለየ ነው። ሳይንስ የሚያድገው እንዲህ ነው።', answer: 'የሚሆነው', life: 'ይህ የሚጠቅምበት', report: 'ሪፖርቴን አትም', toreport: 'ወደ ቤተ ሙከራ ሪፖርቴ ጨምር', added: 'ከቤተ ሙከራው በታች ወዳለው ሪፖርትዎ ተጨምሯል',
    none: 'እስካሁን ግምት አልሰጡም።', pause: 'አቁም', play: 'ቀጥል', slow: 'ቀስ ብሎ', hide: 'ቁጥሮቹን ደብቅ', show: 'ቁጥሮቹን አሳይ', pen: 'ብዕር', wipe: 'የብዕሩን ጽሑፍ አጥፋ', tools: 'የቤተ ሙከራ መሣሪያዎች', seen: 'የታየው', yes: 'አዎ', no: 'አይ', rname: 'የቤተ ሙከራ ሪፖርት',
    vote: 'የክፍል ድምፅ', reveal: 'መልሱን አሳይ', vclear: 'ድምፆችን አጥፋ', more: 'አንድ ድምፅ ጨምር', less: 'አንድ ድምፅ ቀንስ', sheet: 'የሥራ ወረቀት አትም', name: 'ስም', date: 'ቀን',
    shape: 'የሚታየው እንደ', fit: 'ምርጥ ቀጥተኛ መስመር', slope: 'ዘንበል (ግራዲየንት)', cuts: 'ቁልቁል ዘንጉን የሚቆርጥበት', r2: 'ለቀጥተኛ መስመር ያለው ቅርበት (R²)', third: 'ሁለት ነጥቦች ሁልጊዜ ቀጥተኛ መስመር ይሠራሉ። ለመፈተን ሦስተኛ ንባብ ይመዝግቡ።' },
  om: { go: 'Qoradhu', predict: 'Tilmaami', test: 'Yaali', explain: 'Ibsi', lock: 'Kun tilmaama kooti', change: 'Tilmaama koo jijjiiri', mine: 'Tilmaama kee',
    steps: 'Kana yaali', note: 'Maal hubatte? (filannoo)', record: 'Dubbisa kana galmeessi', recorded: 'Dubbisni {n} galmaa’eera', full: 'Yaadannoon dubbisa 30 qabata. Dura muraasa haqi.',
    book: 'Yaadannoo ragaa', empty: 'Laaboraatorii akka barbaaddutti qopheessii galmeessi. Waan tokko jijjiirii ammas galmeessi.', clear: 'Dubbisa haqi', sure: 'Dubbisni yaadannoo kana keessa jiru hundi haa haqamuu?',
    csv: 'Gabatee buufadhu', across: 'Dalgee', up: 'Ol', graphNeed: 'Giraafii kaasuuf dubbisa lakkoofsa adda addaa qaban lama galmeessi.', next: 'Amma ibsi', say: 'Maaltu akka ta’e ibsi. Dubbisa kee akka ragaatti fayyadami.',
    check: 'Tilmaama koo mirkaneessi', right: 'Tilmaamni kee sirrii ture.', wrong: 'Waan tilmaamte irraa adda. Saayinsiin akkasitti guddata.', answer: 'Wanti ta’u', life: 'Bakka itti fayyadu', report: 'Gabaasa koo maxxansi', toreport: 'Gabaasa laaboraatorii kootti dabali', added: 'Gabaasa kee laaboraatorii jala jiru keessatti dabalameera',
    none: 'Hamma ammaatti tilmaama hin kennine.', pause: 'Dhaabi', play: 'Itti fufi', slow: 'Suuta', hide: 'Lakkoofsota dhoksi', show: 'Lakkoofsota agarsiisi', pen: 'Qalama', wipe: 'Barreeffama qalamaa haqi', tools: 'Meeshaalee laaboraatorii', seen: 'Kan mul’ate', yes: 'Eeyyee', no: 'Lakki', rname: 'gabaasa laaboraatorii',
    vote: 'Sagalee daree', reveal: 'Deebii agarsiisi', vclear: 'Sagalee haqi', more: 'Sagalee tokko dabali', less: 'Sagalee tokko hir’isi', sheet: 'Waraqaa hojii maxxansi', name: 'Maqaa', date: 'Guyyaa',
    shape: 'akkaataa agarsiisaa', fit: 'Sarara qajeelaa hunda caalu', slope: 'Jallina (gradient)', cuts: 'Bakka siiqqee ol-aanaa itti muru', r2: 'Sarara qajeelaatti dhiheenya (R²)', third: 'Tuqaaleen lama yeroo hunda sarara qajeelaa uumu. Qorachuuf dubbisa sadaffaa galmeessi.' }
};
const t = k => (TEXT[STEM.i18n.lang] || TEXT.en)[k];

const CSS_TEXT = `
.labbar{display:flex;flex-wrap:wrap;align-items:center;gap:2px;margin:0 0 12px;padding:3px;border:1px solid var(--line);border-radius:12px;background:var(--panel,var(--bg))}
.sim:not(.staged) .simbody :is(.split>.panel,.klab .kpanel){padding:14px 16px}
.sim>header>p{flex:1 0 100%;max-width:100%;box-sizing:border-box;padding-inline-end:max(0px,calc(100% - 78ch))}
.simbody .checks label{display:flex!important;flex-direction:row;align-items:center;gap:8px}
@media(min-width:981px){.sim:not(.staged) .kfigwrap .fig,.sim:not(.staged) .kfigwrap .fig.tall{height:clamp(330px,calc(100vh - var(--figtop,320px) - 12px),660px);min-height:0}}
@media(min-width:981px) and (max-height:900px){.sim:not(.staged)>header{margin-bottom:8px}.sim:not(.staged)>header>p{padding-inline-end:0}.sim:not(.staged) .labbar{margin-bottom:8px}}
.staged .labbar{display:contents}.staged .labmore{display:none}
.labmore{display:flex;flex-wrap:wrap;gap:2px;margin-inline-start:auto}
.labtools{display:flex;flex-wrap:wrap;gap:2px}
:is(.labtools,.labmore) button{display:inline-flex;align-items:center;gap:8px;font:inherit;font-size:14px;font-weight:600;min-height:44px;padding:6px 12px;border-radius:9px;border:0;background:none;color:var(--ink);text-decoration:none;cursor:pointer}
:is(.labtools,.labmore) button:hover{background:color-mix(in srgb,var(--tint) 9%,transparent)}
.labtools button:not(.lc-go)::before{content:"";width:18px;height:18px;flex:none;background:currentColor;-webkit-mask:var(--i) center/contain no-repeat;mask:var(--i) center/contain no-repeat}
.labtools button[aria-pressed=true]{background:color-mix(in srgb,var(--tint) 15%,transparent)}
.labtools .lc-go{background:#35558a;border-color:#35558a;color:#fff;font-weight:600}
.labtools .lc-go[aria-expanded=true]{box-shadow:inset 0 -3px 0 #e3b341}
.labstagebox{position:relative;min-width:0}
.labpen{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:3}
.labpen.on{pointer-events:auto;cursor:crosshair;touch-action:none}
.labwork{display:grid;gap:16px;min-width:0}
.coach{border:1px solid var(--line);border-radius:14px;background:var(--bg);overflow:hidden;min-width:0;align-content:start}
.coach::before{content:"";display:block;height:4px;background:linear-gradient(90deg,#2f7d4f 0 33.4%,#e3b341 0 66.7%,#c0473a 0)}
.lc-tabs{display:grid;grid-template-columns:repeat(3,1fr);border-bottom:1px solid var(--line)}
.lc-tabs button{font:inherit;font-weight:600;min-height:48px;border:0;border-bottom:3px solid transparent;background:none;color:var(--mut);cursor:pointer}
.lc-tabs button[aria-selected=true]{color:var(--ink);border-bottom-color:var(--blue)}
.lc-tabs i{font-style:normal;display:inline-grid;place-items:center;width:22px;height:22px;margin-inline-end:6px;border-radius:50%;border:2px solid currentColor;font-size:12px}
.lc-tabs button.done i{background:#35558a;border-color:#35558a;color:#fff}
.lc-body{padding:16px;display:grid;gap:12px;justify-items:stretch}
.lc-q{font-size:18px;line-height:1.45;font-weight:600;margin:0;max-width:60ch}
.lc-opts{display:grid;gap:8px;border:0;padding:0;margin:0}
.lc-opts label{display:flex;flex-direction:row;align-items:center;gap:10px;min-height:48px;padding:8px 12px;border:1px solid var(--line);border-radius:10px;font-weight:400;cursor:pointer}
.lc-opts input{width:20px;height:20px;flex:none;accent-color:var(--blue)}
.lc-opts label:has(input:checked){border-color:var(--blue);box-shadow:inset 3px 0 0 var(--blue)}
.lc-steps{margin:0;padding-inline-start:22px;display:grid;gap:6px;line-height:1.5;max-width:68ch}
.lc-body h4{margin:4px 0 0;font-size:15px}
.lc-body input[type=text],.lc-body textarea,.lc-body select{font:inherit;width:100%;padding:10px 12px;border:1px solid var(--line);border-radius:10px;background:var(--bg);color:var(--ink);min-height:44px}
.lc-body .btn{min-height:44px;justify-self:start}
.lc-table{overflow:auto;max-height:240px;border:1px solid var(--line);border-radius:10px}
.lc-table table{border-collapse:collapse;width:100%;font-size:13px;font-variant-numeric:tabular-nums}
.lc-table th,.lc-table td{padding:6px 10px;border-bottom:1px solid var(--line);text-align:start;vertical-align:top;white-space:nowrap}
.lc-table th{position:sticky;top:0;background:var(--card)}
.lc-table td.wide{white-space:normal;min-width:180px}
.lc-axes{display:grid;grid-template-columns:minmax(0,1fr);gap:8px}
.lc-axes label{font-size:13px;font-weight:600;min-width:0}
.lc-pick{display:grid;grid-template-columns:minmax(0,1fr) 72px;gap:4px}
.lc-graph{width:100%;height:240px;display:block}
.labwork .lc-fitb[aria-pressed=true]{border-color:var(--blue);box-shadow:inset 0 -3px 0 var(--blue);font-weight:600}
.lc-fit{margin:0;font-variant-numeric:tabular-nums;line-height:1.6}
.lc-row{display:flex;flex-wrap:wrap;gap:8px}
.lc-verdict{border-inline-start:4px solid var(--blue);padding:8px 14px;background:var(--card);border-radius:0 10px 10px 0;line-height:1.55;max-width:68ch}
.lc-verdict p{margin:4px 0}
body.labfocus article.sim.focused .focusBtn{display:none}
.sim.hush .stat b,.sim.hush .ph-big,.sim.hush .klog td,.sim.hush .lc-table td{filter:blur(9px);user-select:none}
.lc-vrow{display:grid;grid-template-columns:minmax(0,1fr) 44px 32px 44px;align-items:center;gap:8px;padding:8px 8px 8px 12px;border:1px solid var(--line);border-radius:10px;background:linear-gradient(90deg,color-mix(in srgb,var(--blue) 16%,transparent) var(--w),transparent 0)}
.lc-vrow button{font:inherit;font-size:20px;width:44px;height:44px;border:1px solid var(--line);border-radius:10px;background:var(--bg);color:var(--ink);cursor:pointer}
.lc-vrow b{text-align:center;font-size:18px;font-variant-numeric:tabular-nums}
.lc-vrow.right{border-color:#2f7d4f;border-width:2px;font-weight:600}
.printsheet.lc-sheet{color:#000;font:13px/1.5 system-ui,sans-serif}
.lc-sheet h1{font-size:22px;margin:0 0 8px}.lc-sheet h2{font-size:15px;margin:14px 0 4px}
.lc-sheet ul{list-style:none;padding:0;margin:4px 0}
.lc-sheet table{width:100%;border-collapse:collapse;margin-top:8px}.lc-sheet th,.lc-sheet td{border:1px solid #000;padding:4px 6px;height:9mm;text-align:start;font-size:12px}
.lc-sheet .line{border-bottom:1px solid #000;height:9mm}`;
const style = () => { if (document.getElementById('labCoachCss')) return; const s = document.createElement('style'); s.id = 'labCoachCss'; s.textContent = CSS_TEXT; document.head.appendChild(s); };

/* ---------- What the lab shows right now ---------- */
const flat = s => String(s || '').replace(/\s+/g, ' ').trim();
// switches that only change the picture, and helper boxes, are not measurements
const SKIP = /label|tangent|curve|shading|slow motion|white light|my notes|points taken|^move |^turn /i;
const seen = n => n && n.offsetParent !== null;
const nameOf = c => { const l = c.closest('label'); if (!l) return flat(c.getAttribute('aria-label')); const b = l.querySelector('b') || l; const em = b.querySelector('em');
  return flat([...b.childNodes].filter(n => n !== em && !/^(SELECT|INPUT|TEXTAREA)$/.test(n.nodeName)).map(n => n.textContent).join('')); };
function snapshot(box, lesson) {
  const out = [], add = (label, value, input) => { if (!label || out.some(c => c.label === label)) return; out.push({ label: label.slice(0, 60), value: flat(value).slice(0, 120), input }); };
  box.querySelectorAll('input[type=range], input[type=number], input[type=checkbox], select').forEach(c => {
    if (!seen(c)) return; const label = nameOf(c); if (!label || SKIP.test(label)) return;
    if (c.type === 'checkbox') add(label, c.checked ? t('yes') : t('no'), true);
    else if (c.tagName === 'SELECT') add(label, c.selectedOptions[0] ? c.selectedOptions[0].textContent : '', true);
    else { const em = c.closest('label') && c.closest('label').querySelector('em'); add(label, c.value + (em ? flat(em.textContent).replace(/^[−-]?[\d.,]+/, '') : ''), true); }
  });
  let measured = 0;
  box.querySelectorAll('.stat').forEach(s => { if (!seen(s)) return; const k = s.querySelector('small'), v = s.querySelector('b'); if (!k || !v) return;
    const val = flat(v.textContent); if (/^[–—-]?$|…$/.test(val)) return; add(flat(k.textContent), val, false); measured++; });
  (lesson.read || []).forEach(([label, sel]) => { const n = box.querySelector(sel); if (n && seen(n)) { add(label, n.textContent, false); measured++; } });
  // a lab that shows pictures and words rather than numbers: keep what it says about what is selected
  if (!measured) { const o = [...box.querySelectorAll('.out')].find(n => seen(n) && !n.querySelector('input, select, button') && flat(n.textContent)); if (o) add(t('seen'), o.textContent, false); }
  return out;
}

const num = v => { const m = /^\s*([−-]?\d[\d,]*(\.\d+)?)/.exec(v || ''); return m ? parseFloat(m[1].replace('−', '-').replace(/,/g, '')) : null; };
const columns = rows => { const all = []; rows.forEach(r => r.cells.forEach(c => { if (!all.some(a => a.label === c.label)) all.push({ label: c.label, input: c.input }); })); return all; };
const cell = (r, label) => (r.cells.find(c => c.label === label) || {}).value || '';
// columns a graph can use: a number in at least two readings
const numeric = rows => columns(rows).filter(c => rows.filter(r => num(cell(r, c.label)) !== null).length > 1);
const varies = (rows, label) => new Set(rows.map(r => num(cell(r, label))).filter(v => v !== null)).size > 1;

/* ---------- The graph ---------- */
// A curve often becomes a straight line when one side is squared, rooted or turned over: that is how the law is found
const SHAPES = { v: ['x', v => v, n => n, u => u], sq: ['x²', v => v * v, n => `${n}²`, u => `${u}²`], sqrt: ['√x', v => (v < 0 ? null : Math.sqrt(v)), n => `√ ${n}`, u => `√${u}`], inv: ['1/x', v => (v ? 1 / v : null), n => `1 ÷ ${n}`, u => `1/${u}`] };
const shape = k => SHAPES[k] || SHAPES.v;
const points = (rows, x, y, o) => rows.map(r => { const a = num(cell(r, x)), b = num(cell(r, y)); return [a === null ? null : shape(o.tx)[1](a), b === null ? null : shape(o.ty)[1](b)]; })
  .filter(p => p[0] !== null && p[1] !== null).sort((a, b) => a[0] - b[0]);
// least squares: the straight line that passes closest to the points
const line = pts => {
  const n = pts.length, mx = pts.reduce((t, p) => t + p[0], 0) / n, my = pts.reduce((t, p) => t + p[1], 0) / n;
  const sxx = pts.reduce((t, p) => t + (p[0] - mx) ** 2, 0), sxy = pts.reduce((t, p) => t + (p[0] - mx) * (p[1] - my), 0), syy = pts.reduce((t, p) => t + (p[1] - my) ** 2, 0);
  if (n < 2 || !sxx) return null;
  const m = sxy / sxx; return { m, c: my - m * mx, r2: syy ? (sxy * sxy) / (sxx * syy) : 1, n };
};
const short = v => String(+v.toPrecision(3)).replace('-', '−');
// the unit every reading of a column shares, such as V or s
const unitOf = (rows, label) => { const u = new Set(rows.map(r => cell(r, label)).filter(v => num(v) !== null).map(v => v.replace(/^\s*[−-]?[\d.,]+\s*/, ''))); const only = u.size === 1 ? [...u][0] : ''; return only.length <= 8 ? only : ''; };
const nice = (lo, hi) => { if (lo === hi) { lo -= 1; hi += 1; } const step0 = (hi - lo) / 4, mag = Math.pow(10, Math.floor(Math.log10(step0))), step = [1, 2, 2.5, 5, 10].map(m => m * mag).find(s => s >= step0);
  const a = Math.floor(lo / step) * step, out = []; for (let v = a; v < hi + step * .999; v += step) out.push(+v.toFixed(10)); return out; };
function plot(cv, rows, x, y, paper, o = {}) {
  const css = getComputedStyle(cv), ink = paper ? '#111' : css.color, grid = paper ? '#ccc' : css.borderTopColor, dot = paper ? '#1d3f73' : css.outlineColor;
  const w = paper ? 640 : cv.clientWidth, h = paper ? 320 : cv.clientHeight, k = paper ? 1 : devicePixelRatio || 1;
  if (!w) return;
  cv.width = w * k; cv.height = h * k; const c = cv.getContext('2d'); c.setTransform(k, 0, 0, k, 0, 0); c.clearRect(0, 0, w, h);
  if (paper) { c.fillStyle = '#fff'; c.fillRect(0, 0, w, h); }
  const pts = points(rows, x, y, o), best = o.fit ? line(pts) : null;
  if (!pts.length) return;
  const xs = nice(Math.min(...pts.map(p => p[0])), Math.max(...pts.map(p => p[0]))), ys = nice(Math.min(...pts.map(p => p[1])), Math.max(...pts.map(p => p[1])));
  const L = 56, R = 14, T = 22, B = 40, X = v => L + (v - xs[0]) / (xs[xs.length - 1] - xs[0]) * (w - L - R), Y = v => h - B - (v - ys[0]) / (ys[ys.length - 1] - ys[0]) * (h - T - B);
  c.font = '12px system-ui, sans-serif'; c.lineWidth = 1; c.strokeStyle = grid; c.fillStyle = ink;
  c.textAlign = 'right'; c.textBaseline = 'middle';
  ys.forEach(v => { c.beginPath(); c.moveTo(L, Y(v)); c.lineTo(w - R, Y(v)); c.stroke(); c.fillText(String(v), L - 6, Y(v)); });
  c.textAlign = 'center'; c.textBaseline = 'top';
  xs.forEach(v => { c.beginPath(); c.moveTo(X(v), T); c.lineTo(X(v), h - B); c.stroke(); c.fillText(String(v), X(v), h - B + 6); });
  c.textBaseline = 'bottom'; c.fillText(shape(o.tx)[2](x), L + (w - L - R) / 2, h - 2); c.textAlign = 'left'; c.textBaseline = 'top'; c.fillText(shape(o.ty)[2](y), 4, 4);
  c.strokeStyle = dot; c.fillStyle = dot; c.lineWidth = 2;
  if (best) {   // the points stay as they were measured; the line is what they suggest
    c.save(); c.beginPath(); c.rect(L, T, w - L - R, h - T - B); c.clip(); c.setLineDash([7, 5]);
    const a = xs[0], b = xs[xs.length - 1]; c.beginPath(); c.moveTo(X(a), Y(best.m * a + best.c)); c.lineTo(X(b), Y(best.m * b + best.c)); c.stroke(); c.restore();
  } else { c.beginPath(); pts.forEach(([a, b], i) => c[i ? 'lineTo' : 'moveTo'](X(a), Y(b))); c.stroke(); }
  pts.forEach(([a, b]) => { c.beginPath(); c.arc(X(a), Y(b), 5, 0, 7); c.fill(); });
}

/* ---------- One lab ---------- */
const mounted = new Set();
function attach(art, lab, api) {
  const lesson = STEM.LESSONS[lab.id], body = art.querySelector('.simbody');
  if (!lesson || !body || art.querySelector('.labtools')) return;
  style();
  const uid = STEM.state.user && STEM.state.user.id;
  // a signed-in person's notebook stays on this device under their own id; a visitor's goes when the tab is closed
  const store = () => (uid ? localStorage : sessionStorage), key = `askolarLab:${uid || 'guest'}:${lab.id}`;
  let st = { pick: null, locked: false, rows: [], text: '', checked: false, x: '', y: '' };
  try { st = { ...st, ...JSON.parse(store().getItem(key) || '{}') }; } catch (e) {}
  const save = () => { try { store().setItem(key, JSON.stringify(st)); } catch (e) {} };
  let tab = 'predict', open = false, hidden = false, penOn = false, shown = { x: '', y: '' };

  const tools = document.createElement('div'); tools.className = 'labtools'; tools.setAttribute('role', 'toolbar'); tools.setAttribute('data-noi18n', '');
  const work = document.createElement('div'); work.className = 'labwork';
  const stage = document.createElement('div'); stage.className = 'labstagebox';
  const coach = document.createElement('section'); coach.className = 'coach'; coach.hidden = true; coach.setAttribute('data-noi18n', '');
  const pen = document.createElement('canvas'); pen.className = 'labpen'; pen.setAttribute('aria-hidden', 'true');
  // the lab's own buttons, all of them in one row: how to look at it on the left, the whole-screen view and its projects on the right
  const row = document.createElement('div'), acts = document.createElement('span'); row.className = 'labbar'; acts.className = 'labmore';
  acts.append(...['.projBtn', '.focusBtn'].map(q => art.querySelector('header ' + q)).filter(Boolean)); row.append(tools, acts);
  const menu = STEM.kit && STEM.kit.openMenu && STEM.kit.openMenu(body);
  body.before(row, work); stage.append(body, pen); work.append(stage, coach); if (menu) menu();
  // on a computer the whole picture fits in the window, under everything that stands above it
  const fitStage = () => { if (!art.isConnected) { removeEventListener('resize', fitStage); return; } const f = body.querySelector('.kfigwrap .fig'); if (!f || art.classList.contains('staged')) return; const head = document.querySelector('header.top'); art.style.setProperty('--figtop', Math.round(f.getBoundingClientRect().top - art.getBoundingClientRect().top + (head ? head.offsetHeight : 64) + 22) + 'px'); };
  addEventListener('resize', fitStage); [0, 250, 1200].forEach(ms => setTimeout(fitStage, ms));
  const uidTab = 'lc-' + lab.id;

  const drawTools = () => {
    const speed = api && api.speed !== undefined ? api.speed : 1, motion = lesson.motion && api && api.frame;
    tools.setAttribute('aria-label', t('tools'));
    tools.innerHTML = `<button type="button" class="lc-go" aria-expanded="${open}">${E(t('go'))}</button>
      ${motion ? `<button type="button" class="lc-pause" aria-pressed="${speed === 0}">${E(t(speed === 0 ? 'play' : 'pause'))}</button><button type="button" class="lc-slow" aria-pressed="${speed === .25}">${E(t('slow'))}</button>` : ''}
      <button type="button" class="lc-hide" aria-pressed="${hidden}">${E(t(hidden ? 'show' : 'hide'))}</button>
      <button type="button" class="lc-pen" aria-pressed="${penOn}">${E(t('pen'))}</button>${penOn ? `<button type="button" class="lc-wipe">${E(t('wipe'))}</button>` : ''}`;
    tools.querySelector('.lc-go').onclick = () => show(!open);
    const pause = tools.querySelector('.lc-pause'), slow = tools.querySelector('.lc-slow');
    if (pause) pause.onclick = () => { api.speed = speed === 0 ? 1 : 0; work.parentNode.classList.toggle('labpaused', !api.speed); drawTools(); tools.querySelector('.lc-pause').focus(); };
    if (slow) slow.onclick = () => { api.speed = speed === .25 ? 1 : .25; work.parentNode.classList.remove('labpaused'); drawTools(); tools.querySelector('.lc-slow').focus(); };
    tools.querySelector('.lc-hide').onclick = () => { hidden = !hidden; art.classList.toggle('hush', hidden); drawTools(); tools.querySelector('.lc-hide').focus(); };
    tools.querySelector('.lc-pen').onclick = () => { penOn = !penOn; setPen(); drawTools(); tools.querySelector('.lc-pen').focus(); };
    const wipe = tools.querySelector('.lc-wipe'); if (wipe) wipe.onclick = () => pen.getContext('2d').clearRect(0, 0, pen.width, pen.height);
  };

  // The pen: a teacher circles things on the projector without leaving the lab
  const setPen = () => {
    pen.classList.toggle('on', penOn);
    if (penOn && (pen.width !== pen.clientWidth || pen.height !== pen.clientHeight)) { pen.width = pen.clientWidth; pen.height = pen.clientHeight; }
  };
  let last = null;
  const at = e => { const r = pen.getBoundingClientRect(); return [(e.clientX - r.left) * pen.width / r.width, (e.clientY - r.top) * pen.height / r.height]; };
  pen.onpointerdown = e => { last = at(e); pen.setPointerCapture(e.pointerId); };
  pen.onpointermove = e => { if (!last) return; const p = at(e), c = pen.getContext('2d'); c.strokeStyle = '#e8590c'; c.lineWidth = 4; c.lineCap = 'round';
    c.beginPath(); c.moveTo(...last); c.lineTo(...p); c.stroke(); last = p; };
  pen.onpointerup = pen.onpointercancel = () => { last = null; };

  const show = v => { open = v; coach.hidden = !v; art.classList.toggle('coaching', v); drawTools(); if (v) drawCoach(); dispatchEvent(new Event('resize')); };

  const look = () => ({ tx: st.tx, ty: st.ty, fit: st.fit });
  const found = () => {
    const best = st.fit && line(points(st.rows, shown.x, shown.y, look())); if (!best) return null;
    const ux = unitOf(st.rows, shown.x), uy = unitOf(st.rows, shown.y), u = [uy && shape(st.ty)[3](uy), ux && shape(st.tx)[3](ux)];
    // rounding in the meters leaves a crumb where the line meets the axis: show it as the zero it is
    const top = Math.max(...points(st.rows, shown.x, shown.y, look()).map(p => Math.abs(p[1])));
    if (Math.abs(best.c) < top * .005) best.c = 0;
    const per = u[0] === u[1] ? '' : `${u[0] || '1'}${u[1] ? ` / ${u[1]}` : ''}`;   // the same unit above and below cancels
    return { ...best, slope: `${short(best.m)}${per ? ` ${per}` : ''}`, cut: `${short(best.c)}${u[0] ? ` ${u[0]}` : ''}` };
  };
  const graph = () => {
    const cv = coach.querySelector('.lc-graph'); if (!cv) return;
    plot(cv, st.rows, shown.x, shown.y, false, look());
    const out = coach.querySelector('.lc-fit'); if (!out) return;
    const best = found();
    out.innerHTML = !best ? '' : `${E(t('slope'))}: <b>${E(best.slope)}</b><br>${E(t('cuts'))}: <b>${E(best.cut)}</b><br>${best.n > 2 ? `${E(t('r2'))}: <b>${best.r2.toFixed(3)}</b>` : E(t('third'))}`;
  };
  const axes = () => {
    const cols = numeric(st.rows); if (cols.length < 2 || !cols.some(c => varies(st.rows, c.label))) return null;
    const pick = (want, fallback) => cols.some(c => c.label === want) ? want : fallback.label;
    const x = pick(st.x, cols.find(c => c.input && varies(st.rows, c.label)) || cols.find(c => varies(st.rows, c.label)));
    const results = cols.filter(c => !c.input && c.label !== x && varies(st.rows, c.label));
    const y = pick(st.y, results.find(c => !/formula|theory/i.test(c.label)) || results[0] || cols.find(c => c.label !== x));
    shown = { x, y }; return cols;
  };
  const bookHTML = () => {
    const cols = columns(st.rows), ax = axes();
    if (!st.rows.length) return `<p class="muted">${E(t('empty'))}</p>`;
    const opts = sel => ax.map(c => `<option${c.label === sel ? ' selected' : ''}>${E(c.label)}</option>`).join('');
    const pick = (cls, name, sel, k) => `<label>${E(name)}<span class="lc-pick"><select class="lc-${cls}">${opts(sel)}</select><select class="lc-t${cls}" aria-label="${E(name)}: ${E(t('shape'))}">${Object.keys(SHAPES).map(s => `<option value="${s}"${(k || 'v') === s ? ' selected' : ''}>${SHAPES[s][0]}</option>`).join('')}</select></span></label>`;
    return `<div class="lc-table" tabindex="0"><table><thead><tr><th>#</th>${cols.map(c => `<th>${E(c.label)}</th>`).join('')}</tr></thead><tbody>
      ${st.rows.map((r, i) => `<tr><td>${i + 1}</td>${cols.map(c => { const v = cell(r, c.label); return `<td${v.length > 40 ? ' class="wide"' : ''}>${E(v)}</td>`; }).join('')}</tr>`).join('')}</tbody></table></div>
      ${ax ? `<div class="lc-axes">${pick('y', t('up'), shown.y, st.ty)}${pick('x', t('across'), shown.x, st.tx)}</div>
        <button type="button" class="btn ghost sm lc-fitb" aria-pressed="${!!st.fit}">${E(t('fit'))}</button>
        <canvas class="lc-graph" role="img" aria-label="${E(shown.y)} / ${E(shown.x)}" style="color:var(--ink);border-top-color:var(--line);outline-color:var(--blue)"></canvas><p class="lc-fit" role="status"></p>`
        : st.rows.length > 1 && columns(st.rows).filter(c => st.rows.some(r => num(cell(r, c.label)) !== null)).length < 2 ? '' : `<p class="muted">${E(t('graphNeed'))}</p>`}
      <div class="lc-row"><button type="button" class="btn ghost sm lc-csv">${E(t('csv'))}</button><button type="button" class="btn ghost sm lc-clear">${E(t('clear'))}</button></div>`;
  };

  const verdictHTML = () => `<div class="lc-verdict" role="status">${st.pick === null ? '' : `<p><b>${E(t(st.pick === lesson.r ? 'right' : 'wrong'))}</b></p>`}
    <p><b>${E(t('answer'))}:</b> <span lang="en">${E(lesson.a[lesson.r])}. ${E(lesson.why)}</span></p><p><b>${E(t('life'))}:</b> <span lang="en">${E(lesson.life)}</span></p></div>`;

  // A teacher counts hands for each answer on the projector, then shows which one happens
  const asksClass = () => !art.querySelector('.lreport');
  const voteHTML = () => { const n = lesson.a.map((_, i) => (st.votes || [])[i] || 0), top = Math.max(1, ...n);
    return `<p class="lc-q" lang="en">${E(lesson.q)}</p>${lesson.a.map((o, i) => { const right = st.revealed && i === lesson.r; return `<div class="lc-vrow${right ? ' right' : ''}" style="--w:${Math.round(n[i] / top * 100 * (n[i] ? 1 : 0))}%">
      <span lang="en">${right ? '✓ ' : ''}${E(o)}</span><button type="button" class="lc-less" data-i="${i}" aria-label="${E(t('less'))}: ${E(o)}">−</button><b>${n[i]}</b><button type="button" class="lc-more" data-i="${i}" aria-label="${E(t('more'))}: ${E(o)}">+</button></div>`; }).join('')}
      ${st.revealed ? `<div class="lc-verdict" role="status"><p lang="en">${E(lesson.why)}</p><p lang="en">${E(lesson.life)}</p></div>` : `<button type="button" class="btn y lc-reveal">${E(t('reveal'))}</button>`}
      <div class="lc-row"><button type="button" class="btn ghost sm lc-vclear">${E(t('vclear'))}</button><button type="button" class="btn ghost sm lc-vote" aria-pressed="true">${E(t('vote'))} ✓</button></div>`; };

  // A worksheet for a class with one screen or none: the question, the steps, an empty table with this lab's own columns
  const worksheet = () => {
    const cols = snapshot(body, lesson).filter(c => c.label !== t('seen')).map(c => c.label).slice(0, 5);
    const d = document.createElement('div'); d.className = 'printsheet lc-sheet'; d.setAttribute('data-noi18n', '');
    d.innerHTML = `<h1>${E(lab.title)}</h1><p>${E(t('name'))}: ______________________ &nbsp; ${E(t('date'))}: ______________</p>
      <h2>${E(t('predict'))}</h2><p lang="en">${E(lesson.q)}</p><ul lang="en">${lesson.a.map(o => `<li>☐ ${E(o)}</li>`).join('')}</ul>
      <h2>${E(t('test'))}</h2><ol lang="en">${lesson.steps.map(x => `<li>${E(x)}</li>`).join('')}</ol>
      <table><thead><tr><th>#</th>${cols.map(c => `<th>${E(c)}</th>`).join('')}<th>${E(t('note').replace(/\?.*$/, '?'))}</th></tr></thead><tbody>${Array.from({ length: 6 }, (_, i) => `<tr><td>${i + 1}</td>${cols.map(() => '<td></td>').join('')}<td></td></tr>`).join('')}</tbody></table>
      <h2>${E(t('explain'))}</h2><p lang="en">${E(lesson.ask)}</p>${'<div class="line"></div>'.repeat(5)}`;
    document.body.appendChild(d); document.body.classList.add('printing-report');
    const done = () => { d.remove(); document.body.classList.remove('printing-report'); removeEventListener('afterprint', done); };
    addEventListener('afterprint', done); window.print();
  };

  const panes = {
    predict: () => st.vote && asksClass() ? voteHTML() : `<p class="lc-q" lang="en">${E(lesson.q)}</p><fieldset class="lc-opts" lang="en">${lesson.a.map((o, i) => `<label><input type="radio" name="${uidTab}" value="${i}"${st.pick === i ? ' checked' : ''}${st.locked ? ' disabled' : ''}> ${E(o)}</label>`).join('')}</fieldset>
      <button type="button" class="btn ${st.locked ? 'ghost' : 'y'} lc-lock"${st.pick === null ? ' disabled' : ''}>${E(t(st.locked ? 'change' : 'lock'))}</button>${asksClass() ? `<button type="button" class="btn ghost lc-vote" aria-pressed="false">${E(t('vote'))}</button>` : ''}`,
    test: () => `<h4>${E(t('steps'))}</h4><ol class="lc-steps" lang="en">${lesson.steps.map(s => `<li>${E(s)}</li>`).join('')}</ol>
      <input type="text" class="lc-note" maxlength="120" placeholder="${E(t('note'))}" aria-label="${E(t('note'))}">
      <button type="button" class="btn y lc-rec">${E(t('record'))}</button><h4>${E(t('book'))}</h4><div class="lc-book">${bookHTML()}</div>
      <div class="lc-row"><button type="button" class="btn ghost lc-next">${E(t('next'))}</button><button type="button" class="btn ghost lc-ws">${E(t('sheet'))}</button></div>`,
    explain: () => `<p class="lc-q" lang="en">${E(lesson.ask)}</p><p class="muted">${st.pick === null ? E(t('none')) : `${E(t('mine'))}: <b lang="en">${E(lesson.a[st.pick])}</b>`}</p>
      <textarea class="lc-text" rows="4" maxlength="2000" aria-label="${E(t('say'))}" placeholder="${E(t('say'))}">${E(st.text)}</textarea>
      ${st.checked ? verdictHTML() : `<button type="button" class="btn y lc-check">${E(t('check'))}</button>`}
      <button type="button" class="btn ghost lc-print">${E(t(art.querySelector('.lreport') ? 'toreport' : 'report'))}</button>`
  };

  const done = k => (k === 'predict' ? st.locked : k === 'test' ? st.rows.length > 1 : st.checked);
  const go = k => { tab = k; drawCoach(); coach.querySelector('[aria-selected=true]').focus(); };
  const drawCoach = () => {
    coach.setAttribute('aria-label', t('go'));
    coach.innerHTML = `<div class="lc-tabs" role="tablist">${['predict', 'test', 'explain'].map((k, i) => `<button type="button" role="tab" data-k="${k}" aria-selected="${tab === k}" class="${done(k) ? 'done' : ''}"><i>${done(k) ? '✓' : i + 1}</i>${E(t(k))}</button>`).join('')}</div>
      <div class="lc-body" role="tabpanel">${panes[tab]()}</div>`;
    coach.querySelectorAll('.lc-tabs button').forEach(b => b.onclick = () => go(b.dataset.k));
    const q = s => coach.querySelector(s);
    coach.querySelectorAll('.lc-opts input').forEach(i => i.onchange = () => { st.pick = +i.value; save(); q('.lc-lock').disabled = false; });
    if (q('.lc-lock')) q('.lc-lock').onclick = () => { st.locked = !st.locked; if (!st.locked) st.checked = false; save(); if (st.locked) go('test'); else drawCoach(); };
    if (q('.lc-rec')) q('.lc-rec').onclick = () => {
      if (st.rows.length >= MAX) return ui.toast(t('full'), 'bad');
      const cells = snapshot(body, lesson), note = flat(q('.lc-note').value);
      if (note) cells.push({ label: t('note').replace(/\?.*$/, '?'), value: note, input: false });
      st.rows.push({ cells }); save(); const n = st.rows.length; drawCoach(); ui.toast(t('recorded').replace('{n}', n)); coach.querySelector('.lc-rec').focus();
    };
    if (q('.lc-next')) q('.lc-next').onclick = () => go('explain');
    if (q('.lc-ws')) q('.lc-ws').onclick = worksheet;
    const again = sel => { save(); drawCoach(); const n = coach.querySelector(sel); if (n) n.focus(); };
    if (q('.lc-vote')) q('.lc-vote').onclick = () => { st.vote = !st.vote; again('.lc-vote'); };
    if (q('.lc-reveal')) q('.lc-reveal').onclick = () => { st.revealed = true; again('.lc-vclear'); };
    if (q('.lc-vclear')) q('.lc-vclear').onclick = () => { st.votes = []; st.revealed = false; again('.lc-vclear'); };
    coach.querySelectorAll('.lc-more, .lc-less').forEach(b => b.onclick = () => { const i = +b.dataset.i, more = b.classList.contains('lc-more');
      st.votes = lesson.a.map((_, j) => Math.max(0, ((st.votes || [])[j] || 0) + (j === i ? (more ? 1 : -1) : 0))); again(`.${more ? 'lc-more' : 'lc-less'}[data-i="${i}"]`); });
    if (q('.lc-x')) { q('.lc-x').onchange = e => { st.x = e.target.value; save(); axes(); graph(); }; q('.lc-y').onchange = e => { st.y = e.target.value; save(); axes(); graph(); }; }
    if (q('.lc-fitb')) q('.lc-fitb').onclick = e => { st.fit = !st.fit; save(); e.currentTarget.setAttribute('aria-pressed', st.fit); graph(); };
    ['tx', 'ty'].forEach(k => { const sel = q('.lc-' + k); if (sel) sel.onchange = e => { st[k] = e.target.value; save(); graph(); }; });
    if (q('.lc-clear')) q('.lc-clear').onclick = async () => { if (!await ui.confirm(t('sure'), t('clear'), true)) return; st.rows = []; st.x = st.y = ''; save(); drawCoach(); };
    if (q('.lc-csv')) q('.lc-csv').onclick = () => {
      const cols = columns(st.rows), esc = v => `"${String(v).replace(/"/g, '""').replace(/^([=+\-@])(?![\d.])/, "'$1")}"`;
      const csv = [cols.map(c => esc(c.label)).join(','), ...st.rows.map(r => cols.map(c => esc(cell(r, c.label))).join(','))].join('\r\n');
      const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob(['﻿' + csv], { type: 'text/csv' })); a.download = `${lab.id}.csv`; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    };
    if (q('.lc-text')) q('.lc-text').oninput = e => { st.text = e.target.value; save(); };
    if (q('.lc-check')) q('.lc-check').onclick = () => { st.checked = true; save(); drawCoach(); };
    if (q('.lc-print')) q('.lc-print').onclick = report;
    requestAnimationFrame(graph);
  };

  // What is in the notebook, as the parts of a lab report: the prediction is the hypothesis, the readings and the graph
  // are the results, the explanation is the conclusion. Marked parts are replaced when sent again; the rest stays.
  const parts = () => {
    const out = { hypothesis: st.pick === null ? '' : `${lesson.q}\n${t('mine')}: ${lesson.a[st.pick]}`, results: [], conclusion: st.text.trim() };
    const cols = columns(st.rows);
    if (st.rows.length) out.results.push({ type: 'table', from: 'notebook', cols: ['#', ...cols.map(c => c.label)], rows: st.rows.map((r, i) => [i + 1, ...cols.map(c => cell(r, c.label))]) });
    if (axes()) {
      const cv = document.createElement('canvas'), best = found(); plot(cv, st.rows, shown.x, shown.y, true, look());
      const caption = `${shape(st.ty)[2](shown.y)} / ${shape(st.tx)[2](shown.x)}${best ? ` · ${t('slope')}: ${best.slope}` : ''}`;
      out.results.push({ type: 'image', from: 'notebook', src: cv.toDataURL('image/jpeg', 0.8), caption });
    }
    return out;
  };
  const report = () => {
    const now = parts(), drawer = art.querySelector('.lreport');
    if (!drawer) return STEM.reports.print({ lab_id: lab.id, title: `${lab.title}: ${t('rname')}`, ...now }, STEM.state.user ? STEM.state.user.full_name : '');
    const dkey = 'branaReport:' + lab.id;
    let r = null; try { r = JSON.parse(localStorage.getItem(dkey) || 'null'); } catch (e) {}
    r = r || { id: null, lab_id: lab.id, title: `${lab.title}: ${t('rname')}`, hypothesis: '', method: '', results: [], conclusion: '', shared: false };
    // words the student has since changed in the report itself are theirs: they are not written over
    ['hypothesis', 'conclusion'].forEach(k => { if (now[k] && (!r[k] || r[k] === (st.sent || {})[k])) r[k] = now[k]; });
    r.results = [...(r.results || []).filter(x => x.from !== 'notebook'), ...now.results];
    try { localStorage.setItem(dkey, JSON.stringify(r)); } catch (e) { return ui.toast(ui.err(e), 'bad'); }
    st.sent = { hypothesis: now.hypothesis, conclusion: now.conclusion }; save();
    drawer.remove(); STEM.reports.attach(art, lab);   // a fresh drawer reads the new draft
    const fresh = art.querySelector('.lreport'); fresh.open = true; fresh.scrollIntoView({ block: 'start', behavior: 'smooth' });
    ui.toast(t('added'));
  };

  // "Focus" is the lab stage: the investigation opens beside the lab
  art.__coach = v => { if (v !== open) show(v); };   // the theatre view's Investigate tab (pages/labs.js)
  drawTools();
  mounted.add({ art, redraw: () => { drawTools(); if (open) drawCoach(); } });
}

// a change of language or of day and night redraws what is on the screen
new MutationObserver(() => mounted.forEach(m => (m.art.isConnected ? m.redraw() : mounted.delete(m)))).observe(document.documentElement, { attributes: true, attributeFilter: ['lang', 'data-theme'] });
addEventListener('resize', () => mounted.forEach(m => { if (!m.art.isConnected) mounted.delete(m); }));

STEM.labCoach = { attach };
})();
