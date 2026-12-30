/* The book reader (#read/<book>): a school book read as a story, one topic at a time.
   - Each topic is one flowing scene in the book's own words. The sentence that carries the main point lights up when the reader gets there.
   - The picture a paragraph talks about stays in view beside it, and changes as the story moves on.
   - The main points gather into a thread. At the end the reader tells them back with the key words hidden, then meets the next topic.
   - Activities are set apart as "Your turn"; formulas and scanned pages are shown as they are printed.
   All of this is worked out on the phone (reader-core.js), and needs no internet once a page is saved. AI help is extra (mode "read" in
   netlify/functions/tutor.mjs) and always says that it is AI.
   The PDF comes from the publisher through /api/book (netlify/functions/book.mjs), a part at a time, or from a file on this device.
   Loaded by name from books.js, after reader-core.js and reader-look.js; PDF.js is in assets/vendor. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, core = STEM.readerCore, { frame, RING, X } = STEM.readerLook, store = () => STEM.store, me = () => STEM.state.user;
const LIB = new URL('assets/vendor/pdfjs-4.10.38/', document.baseURI).href, PART = 524288, GOAL = 600, KEEP_BOOKS = 4, PRINT = 1.6;   // PRINT: a book's 11-point print, shown at the size of the reading text
const calm = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
let R = null;   // the open reader
const $ = (s, r = R.el) => r.querySelector(s), $$ = (s, r = R.el) => [...r.querySelectorAll(s)];

/* ---------- What the reader remembers, on this device, for each person ---------- */
const KEY = () => 'askRead:' + ((me() || {}).id || 'guest');
const memory = () => { let m = {}; try { m = JSON.parse(localStorage.getItem(KEY()) || '{}') || {}; } catch (e) {} return { books: {}, days: {}, prefs: {}, ...m }; };
const remember = f => { const m = memory(); f(m); try { localStorage.setItem(KEY(), JSON.stringify(m)); } catch (e) {} };
const book = (m, id) => m.books[id] = m.books[id] || {};
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };

/* ---------- The PDF ---------- */
const tag = s => { let h = 5381; for (const c of String(s)) h = (h * 33 ^ c.codePointAt(0)) >>> 0; return h.toString(36); };   // the same as in book.mjs
const linkOf = b => b.read_url || (/\.pdf($|[?#])/i.test(b.url || '') ? b.url : ''), sourceOf = b => b.file_path || linkOf(b);
const lib = STEM.pdfLib || (async () => { const L = await import(LIB + 'pdf.min.js'); L.GlobalWorkerOptions.workerSrc = LIB + 'pdf.worker.min.js'; return L; });   // the phone app carries its own copy (apps/mobile/reader/host.js)
const wait = ms => new Promise(r => setTimeout(r, ms));
const files = (mode, f) => new Promise((res, rej) => { const r = indexedDB.open('askolarReader', 1); r.onupgradeneeded = () => r.result.createObjectStore('files'); r.onerror = () => rej(r.error);
  r.onsuccess = () => { const t = r.result.transaction('files', mode), q = f(t.objectStore('files')); t.oncomplete = () => { r.result.close(); res(q.result); }; t.onerror = t.onabort = () => rej(t.error); }; });

// the parts of a book, saved on this device as they are read, so a page opened once opens again with no internet
const partsOf = b => {
  const from = tag(sourceOf(b)), name = 'askolar-book-' + b.id + '-' + from, live = new Map(); let size = 0;
  const box = async () => { try { return window.caches ? await caches.open(name) : null; } catch (e) { return null; } };
  const lost = (status, text) => Object.assign(new Error(text || 'The book could not be fetched. Try again in a minute.'), { status });
  const load = async n => {
    const url = `/api/book?id=${encodeURIComponent(b.id)}&part=${n}&v=${from}`, c = await box(), hit = c && await c.match(url); let r = hit;
    if (!r) { r = await fetch(url); if (!r.ok) { const j = await r.json().catch(() => null); throw lost(j ? r.status : 0, j && j.error); } }
    const s = +r.headers.get('X-Book-Size'); if (!s) throw lost(0);
    size = s; if (!hit && c) { try { await c.put(url, r.clone()); } catch (e) {} }
    return new Uint8Array(await r.arrayBuffer());
  };
  const get = n => { if (!live.has(n)) { const p = load(n); live.set(n, p); p.catch(() => live.delete(n)); if (live.size > 24) live.delete(live.keys().next().value); } return live.get(n); };
  return { name, get, size: () => size, count: () => Math.ceil(size / PART), async saved() { const c = await box(); return c ? (await c.keys()).length : 0; } };
};
// only the last few books stay on the device, besides those saved on purpose
const tidy = async now => { try {
  const m = memory(), names = (await caches.keys()).filter(k => k.startsWith('askolar-book-') && k !== now); if (names.length < KEEP_BOOKS) return;
  const of = n => (Object.entries(m.books).find(([id]) => n.startsWith('askolar-book-' + id + '-')) || [0, {}])[1];
  for (const n of names.filter(k => !of(k).saved).sort((a, b) => (of(b).at || 0) - (of(a).at || 0)).slice(KEEP_BOOKS - 1)) await caches.delete(n);
} catch (e) {} };

async function openPdf(b, L) {
  const opt = { isEvalSupported: false, enableXfa: false, verbosity: 0 }, open = async o => ({ doc: await L.getDocument({ ...o, ...opt }).promise });
  if (b.file) return open({ data: await b.file.arrayBuffer() });
  const upload = async () => open({ url: await store().bookFileUrl(b) });   // the whole file at once
  if (b.file_path && (store().mode === 'demo' || (b.status && b.status !== 'approved'))) return upload();   // only a published book comes in parts
  if (!sourceOf(b)) throw new Error('This book has no PDF link yet.');
  const parts = partsOf(b); let first;
  try { first = await parts.get(0); }
  catch (e) {   // no relay here (a copy of the site without its server functions): a few publishers let any site read their files
    if (e.status && !b.file_path) throw e; try { return await (b.file_path ? upload() : open({ url: linkOf(b) })); } catch (x) { throw navigator.onLine === false ? new Error('No internet. The parts of this book you have already read open without it.') : e; } }
  tidy(parts.name);
  if (parts.size() <= first.length) return { ...await open({ data: first.slice() }), parts };
  for (const n of [parts.count() - 1, parts.count() - 2]) if (n > 0) parts.get(n).catch(() => {});   // a PDF keeps its index at the end: ask for it at once, not one part after another
  const range = new L.PDFDataRangeTransport(parts.size(), first.slice()), r = R;
  range.requestDataRange = async (from, to) => {
    const a = Math.floor(from / PART), z = Math.floor((to - 1) / PART);
    for (let go = 0; R === r; go++) {
      try {
        const got = await Promise.all(Array.from({ length: z - a + 1 }, (_, i) => parts.get(a + i))), out = new Uint8Array(to - from);
        got.forEach((g, i) => { const at = (a + i) * PART, s = Math.max(from, at), e = Math.min(to, at + g.length); if (e > s) out.set(g.subarray(s - at, e - at), s - from); });
        range.onDataRange(from, out); return;
      } catch (e) { if (R === r && go === 1) ui.toast(navigator.onLine === false ? 'No internet. The reader will carry on when it is back.' : 'The book is slow to arrive. Still trying…', 'bad'); await wait(Math.min(15000, 1200 * 2 ** go)); }
    }
  };
  return { ...await open({ range, rangeChunkSize: PART, disableAutoFetch: true, disableStream: true }), parts };
}

/* ---------- One page, read by the machine ---------- */
const pad = (b, n) => ({ x: Math.max(0, b.x - n), y: Math.max(0, b.y - n), w: b.w + 2 * n, h: b.h + 2 * n });
async function draw(p, a, scale) {   // a page, or a part of it, as a picture
  const pg = await R.doc.getPage(p), v = pg.getViewport({ scale: 1 }), area = a || { x: 0, y: 0, w: v.width, h: v.height };
  const s = Math.min(scale, Math.sqrt(6e6 / (area.w * area.h))), cv = document.createElement('canvas'); cv.width = Math.max(1, Math.round(area.w * s)); cv.height = Math.max(1, Math.round(area.h * s));
  await pg.render({ canvasContext: cv.getContext('2d', { willReadFrequently: true }), viewport: pg.getViewport({ scale: s, offsetX: -area.x * s, offsetY: -area.y * s }) }).promise; return cv;
}
const info = p => {
  if (p < 1 || p > R.n) return Promise.resolve(null);
  if (!R.pages.has(p)) { const { pages } = R, q = read(p); pages.set(p, q); q.catch(() => pages.delete(p)); }
  return R.pages.get(p);
};
async function read(p) {
  const { L, titles } = R, pg = await R.doc.getPage(p), v = pg.getViewport({ scale: 1 }), [t, o] = await Promise.all([pg.getTextContent(), pg.getOperatorList()]), M = L.Util.transform, O = L.OPS;
  const items = t.items.filter(i => i.str).map(i => { const m = M(v.transform, i.transform); return { str: i.str, x: m[4], base: m[5], w: i.width, h: Math.hypot(m[2], m[3]), font: i.fontName, turned: Math.abs(m[1]) > .1 * Math.abs(m[0]) }; });
  const images = [], st = []; let m = v.transform.slice();
  o.fnArray.forEach((f, i) => { const a = o.argsArray[i];
    if (f === O.save) st.push(m); else if (f === O.restore || f === O.paintFormXObjectEnd) m = st.pop() || m; else if (f === O.transform) m = M(m, a);
    else if (f === O.paintFormXObjectBegin) { st.push(m); if (a && a[0]) m = M(m, a[0]); }
    else if (f === O.paintImageXObject || f === O.paintInlineImageXObject || f === O.paintImageMaskXObject) {
      const c = [[0, 0], [1, 0], [0, 1], [1, 1]].map(q => L.Util.applyTransform(q, m)), xs = c.map(q => q[0]), ys = c.map(q => q[1]), x = Math.min(...xs), y = Math.min(...ys);
      images.push({ x, y, w: Math.max(...xs) - x, h: Math.max(...ys) - y }); } });
  const a = core.analyse({ w: v.width, h: v.height, items, images }, titles);
  if (a.scanned) {   // only a photo of a page: find the paragraphs by the white space between them
    const cv = await draw(p, null, 700 / v.height), c = cv.getContext('2d').getImageData(0, 0, cv.width, cv.height).data, g = new Uint8Array(cv.width * cv.height);
    for (let i = 0; i < g.length; i++) g[i] = (c[i * 4] * 3 + c[i * 4 + 1] * 6 + c[i * 4 + 2]) / 10;
    a.figures = []; a.steps = core.bands(g, cv.width, cv.height).map(b => { const q = { x: b.x * v.width, y: b.y * v.height, w: b.w * v.width, h: b.h * v.height }; return { text: '', box: q, boxes: [q], refs: [], words: 40, print: true }; });
  }
  a.steps.forEach(s => { s.p = p; if (s.text && core.unreadable(s.text)) s.print = true; s.text = core.clean(s.text); if (s.head) s.head = core.clean(s.head); });
  a.figures.forEach(f => { f.p = p; });
  return a;
}
// a picture named in the text may be a page or two away
async function figure(key, p) { for (const q of [p, p + 1, p - 1, p + 2, p - 2]) { const a = await info(q).catch(() => null), f = a && a.figures.find(x => x.key === key); if (f) return f; } return null; }
// a stored picture gets a little air around it; a drawing has words right above and below it
const shot = f => f.url || (f.url = draw(f.p, pad(f.area, f.area.drawn ? -1 : 4), Math.min(3, 1000 / f.area.w)).then(c => c.toDataURL('image/jpeg', .86)).catch(e => { f.url = null; throw e; }));
const photo = async (p, a) => (await draw(p, pad(a, 4), Math.min(2, 900 / a.w))).toDataURL('image/jpeg', .72);

/* ---------- A topic: from one heading to the next ---------- */
async function gather(p, i) {
  const t = { p, i, title: '', parts: [], next: null, words: 0 };
  for (let q = p, k = i; q <= R.n; q++, k = 0) {
    const a = await info(q); if (a.contents && q > p) continue;   // the contents pages are not part of the story
    for (; k < a.steps.length; k++) {
      const s = a.steps[k], first = !t.parts.length;
      // a new heading starts the next topic once this one is long enough to be a scene; with no headings, a scene ends at a comfortable length
      if (!first && ((s.head && !core.minor(s.head) && t.words > [0, 20, 60, 110][s.level]) || t.words > 900 || (t.words > 650 && s.words > 25))) { t.next = { p: q, i: k, step: s }; return t; }
      if (first) t.title = s.head || '';
      t.parts.push(s); t.words += s.words;
    }
  }
  return t;
}

/* ---------- The scene on the screen ---------- */
const REF = /(^|[^\p{L}&#])((?:figure|fig|table|diagram|picture|map|chart|graph)s?\.?\s*[a-z]?\d+(?:[.\-–]\d+)*[a-z]?)/giu;
const linked = (text, s) => s.refs.length ? E(text).replace(REF, (all, a, w) => { const k = core.refsOf(w)[0]; return s.refs.includes(k) ? `${a}<button type="button" class="rdref" data-key="${E(k)}">${w}</button>` : all; }) : E(text);
function passage(s, i, main) {
  let body = '';
  if (s.print) body = `<img class="print" data-i="${i}" alt="${E(s.text.slice(0, 160) || 'A part of the page, as it is printed')}" width="${Math.round(s.box.w * PRINT)}" height="${Math.round(s.box.h * PRINT)}">`;
  else if (s.text) { let left = s.text; body = '<p>' + core.sentences(s.text).map((t, k) => { const j = Math.max(0, left.indexOf(t)), gap = left.slice(0, j), h = linked(t, s); left = left.slice(j + t.length); return `${gap}<span data-s="${k}">${main && k === main.i ? `<mark>${h}</mark>` : h}</span>`; }).join('') + '</p>'; }
  return `<section class="rdp${s.task ? ' task' : ''}" data-i="${i}">${s.first ? '<small>Your turn</small>' : ''}${i && s.head ? `<h3 data-noi18n>${E(s.head)}</h3>` : ''}<div data-noi18n>${body}</div></section>`;
}
const short = (t, n) => t.length > n ? t.slice(0, n - 5).replace(/\s\S*$/, '') + '…' : t;
const teaser = s => s.print ? '' : short(core.sentences(s.text).find(x => x.length > 20) || '', 170);
const told = p => { const b = core.blank(p.text, R.topic.keys); return `<li>${b ? `${E(b.before)}<button type="button" class="rdgap" aria-label="Show the missing word"><span aria-hidden="true">${E(b.word)}</span></button>${E(b.after)}` : E(p.text)}</li>`; };

async function show(p, i, { from = false, near = '' } = {}) {
  const r = R, no = ++R.turn, box = $('.rdscroll'); hush(); sheet();
  const slow = setTimeout(() => { if (R === r && no === r.turn) box.innerHTML = '<div class="rdmid"><div class="rdspin"></div><p role="status">Turning the page…</p></div>'; }, 350);
  let t; try { t = await gather(p, i); } finally { clearTimeout(slow); }
  if (R !== r || no !== r.turn) return;
  if (!t.parts.length) { box.innerHTML = '<div class="rdmid"><h2>The end of the book</h2><p>You have reached the last page.</p><button type="button" class="rdb again">Read it from the start</button></div>'; $('.again').onclick = () => go(1, 0); return; }
  if (from && R.topic) R.trail.push([R.topic.p, R.topic.i]);
  R.topic = t; R.fig = null; const texts = t.texts = t.parts.map(s => s.text).filter(Boolean); t.keys = core.keyWords(texts);
  // the activities of a school book are set apart from its story
  let task = false; t.parts.forEach(s => { const own = !s.print && core.isTask(s.text), more = task && !s.head && /^\W*([0-9]{1,2}|[a-z])[.)]\s/i.test(s.text); s.first = own && !task; s.task = task = own || more; });
  // the few sentences that carry the topic
  const lines = t.parts.map(s => s.print || s.task || s.words < 18 || /^\W*(worked )?examples?\b/i.test(s.head || '') ? null : core.mainPoint(s.text, t.keys)), best = lines.filter(Boolean).sort((a, b) => b.score - a.score).slice(0, 8);
  t.lines = lines.map(l => best.includes(l) ? l : null); t.points = t.lines.map((l, k) => l && { i: k, text: l.text }).filter(Boolean); t.met = new Set();
  const lab = core.labFor(STEM.SIMS || [], R.book.subject, texts), last = t.parts[t.parts.length - 1].p, n = t.next;
  box.innerHTML = `<article class="rdscene nopic"><header class="rdhead"><p><span>Page</span> <span data-noi18n>${t.p}${last > t.p ? '–' + last : ''}</span> · <span>about</span> <span data-noi18n>${core.minutes(t.words)}</span> <span>min</span></p><h2 data-noi18n>${E(t.title || R.book.title)}</h2>
      ${texts.join('').length > 160 ? `<div class="hook"><button type="button" class="rdopen">${ico('star')}<span>Open this topic with a story</span></button></div>` : ''}</header>
    <aside class="rdthread" aria-label="The thread of this topic"><div${t.points.length ? '' : ' hidden'}><h3>The thread so far</h3><ol data-noi18n></ol></div></aside>
    <div class="rdtext">${t.parts.map((s, k) => passage(s, k, t.lines[k])).join('')}</div>
    <aside class="rdpic"><figure><button type="button" aria-label="Look at the picture closely"></button><figcaption data-noi18n></figcaption></figure></aside>
    <footer class="rdend">${t.points.length > 1 ? `<h3>Tell it back</h3><p>Say each missing word to yourself, then tap to check.</p><ol class="rdback" data-noi18n>${t.points.slice(0, 6).map(told).join('')}</ol>` : ''}
      ${lab ? `<a class="rdlab" href="#${E(lab.id)}">${ico('cube')}<span><small>Try it with your own hands</small><b>${E(lab.title)}</b></span></a>` : ''}
      ${n ? `<button type="button" class="rdnext"><small>${n.step.head ? 'Next in the story' : 'The story goes on'}</small><b data-noi18n>${E(n.step.head || t.title || R.book.title)}</b><span data-noi18n>${E(teaser(n.step))}</span><em><span>Keep reading</span> ${ico('arrow')}</em></button>` : '<h3>The end of the book</h3><p>You have reached the last page.</p>'}
      ${R.trail.length ? '<button type="button" class="rdprev">Go back to the topic before</button>' : ''}</footer></article>`;
  $('.where').textContent = `${t.title ? t.title + ' · ' : ''}${t.p} / ${R.n}`; $$('.rdbar button').forEach(b => { b.disabled = false; });
  box.scrollTop = 0; box.focus({ preventScroll: true }); $('.rdbar .line').style.transform = 'scaleX(0)';
  $$('.rdgap').forEach(g => { g.onclick = () => { g.classList.add('open'); g.firstChild.removeAttribute('aria-hidden'); g.removeAttribute('aria-label'); }; });
  if (n) $('.rdnext').onclick = () => go(n.p, n.i, { from: true });
  const pv = $('.rdprev'), op = $('.rdopen'), had = R.hooks[t.p + '.' + t.i]; if (pv) pv.onclick = () => { const q = R.trail.pop(); go(q[0], q[1]); };
  if (op) { op.onclick = () => story(op); if (had) hook(had); }
  $$('.rdref').forEach(b => { b.onclick = () => light(+b.closest('.rdp').dataset.i, b.dataset.key); });
  $('.rdpic button').onclick = () => { if (R.fig) closer(R.fig); };
  prints(); keptMarks(); arrive(0); if (near) { const k = t.parts.findIndex(s => s.text.startsWith(near)); if (k > 0) into(k, true); }
  if (n) info(n.p + 1).catch(() => {});   // the next scene is ready before it is asked for
}
const go = (p, i, o) => show(p, i, o).catch(e => { console.error(e); if (R) trouble(e); });
// parts shown as they are printed are drawn when they come near
function prints() {
  const t = R.topic, seen = new IntersectionObserver(es => es.forEach(e => { if (!e.isIntersecting || !R) return; seen.unobserve(e.target); const s = t.parts[+e.target.dataset.i];
    draw(s.p, pad(s.box, 3), Math.min(3, 1300 / s.box.w)).then(c => { e.target.src = c.toDataURL('image/jpeg', .85); }).catch(() => {}); }), { root: $('.rdscroll'), rootMargin: '600px' });
  $$('img.print').forEach(x => seen.observe(x));
}

/* the reader has reached passage i */
function arrive(i) {
  const t = R.topic; if (!t || t.at === i) return; t.at = i; R.act = Date.now();
  $$('.rdp').forEach((x, k) => { x.classList.toggle('on', k === i); if (k <= i) x.classList.add('met'); });
  const ol = $('.rdthread ol');
  t.points.forEach(q => { if (q.i > i || t.met.has(q.i)) return; t.met.add(q.i); const li = document.createElement('li'), b = document.createElement('button'); b.type = 'button'; b.textContent = short(q.text, 110); b.onclick = () => into(q.i); li.append(b); ol.append(li); if (ol.children.length > 5) ol.firstChild.remove(); });
  light(i); $('[data-t=keep]').setAttribute('aria-pressed', String(!!keptHere())); save();
}
async function light(i, key) {   // the picture this passage talks about
  const r = R, t = R.topic, s = t.parts[i], no = ++R.lit; let f = null, url;
  for (const k of key ? [key] : s.refs) { f = await figure(k, s.p); if (f || R !== r) break; }
  if (!f && !key && s.near && R === r) f = (await info(s.p)).figures[s.near[0]];
  const gone = () => R !== r || no !== r.lit || t !== r.topic; if (gone()) return;
  $('.rdpic').classList.toggle('lit', !!f);
  if (!f) { if (key) ui.toast('That picture is not on the pages near this one.'); return; }
  if (R.fig === f) return;
  try { url = await shot(f); } catch (e) { return; } if (gone()) return;
  R.fig = f; const x = $(`.rdp[data-i="${i}"]`), box = $('.rdscroll'), was = x.getBoundingClientRect().top;
  $('.rdscene').classList.remove('nopic'); $('.rdpic figure').classList.toggle('bare', !f.caption);
  const img = new Image(); img.alt = f.caption || 'Picture from the book'; img.src = url; try { await img.decode(); } catch (e) {} if (gone()) return;
  $('.rdpic button').replaceChildren(img); $('.rdpic figcaption').textContent = f.caption;
  if (box.scrollTop > 0) box.scrollTop += x.getBoundingClientRect().top - was;   // the line being read stays where it is
}
const into = (i, now) => { const x = $(`.rdp[data-i="${i}"]`), box = $('.rdscroll'); if (!x) return; R.jump = Date.now(); box.scrollTo({ top: box.scrollTop + x.getBoundingClientRect().top - box.getBoundingClientRect().top - box.clientHeight * .3, behavior: now || calm() ? 'auto' : 'smooth' }); arrive(i); };
function scrolled() {
  if (!R || !R.topic) return; const box = $('.rdscroll'), max = box.scrollHeight - box.clientHeight; R.act = Date.now();
  $('.rdbar .line').style.transform = `scaleX(${(max > 0 ? box.scrollTop / max : 1).toFixed(3)})`; if (Date.now() - (R.jump || 0) < 700 || box.scrollTop < 4) return;
  const line = box.getBoundingClientRect().top + box.clientHeight * .42, ps = $$('.rdp'), i = ps.findIndex(x => x.getBoundingClientRect().bottom > line); arrive(i < 0 ? ps.length - 1 : i);
}
const save = () => { const t = R && R.topic; if (!t) return; const s = t.parts[t.at || 0];
  remember(m => { Object.assign(book(m, R.id), { title: R.book.title, subject: R.book.subject, p: t.p, i: t.i, near: t.at ? s.text.slice(0, 40) : '', on: s.p, n: R.n, at: Date.now() });
    const all = Object.entries(m.books); if (all.length > 30) all.filter(x => !(x[1].kept || []).length).sort((a, c) => a[1].at - c[1].at).slice(0, all.length - 30).forEach(([k]) => { delete m.books[k]; }); }); };

/* ---------- The panel: AI answers, contents, letters and colours ---------- */
function sheet(title, html) {
  const old = $('.rdsheet'); if (old) old.remove(); if (!title) return null;
  if (R.help) R.help.shut(); const el = document.createElement('section'); el.className = 'rdsheet'; el.setAttribute('role', 'region'); el.setAttribute('aria-label', title);
  el.innerHTML = `<header><h3>${E(title)}</h3><button type="button" class="rdib" aria-label="Close">${X}</button></header><div class="in" aria-live="polite">${html}</div>`;
  el.querySelector('header button').onclick = () => { el.remove(); $('.rdscroll').focus({ preventScroll: true }); }; R.el.append(el); return el.querySelector('.in');
}
const SPIN = '<div class="rdspin" role="status" aria-label="One moment…"></div>', BY = '<small class="ai">Written by AI. It can make mistakes; the book is the one to trust.</small>';
const failed = e => `<p>${E(ui.err(e))}</p>${e.login ? '<p><a class="rdb" href="#login">Log in</a></p>' : ''}`;
async function ai(body) {
  const s = R.topic.parts[R.topic.at || 0], id = R.book.subject === 'mathematics' ? 'math' : R.book.subject;
  if (store().mode === 'live' && !me()) throw Object.assign(new Error('Log in to use the AI help. Everything else in the reader works without an account.'), { login: true });
  const b = { mode: 'read', subject_id: (STEM.state.subjects || []).some(x => x.id === id) ? id : undefined, title: R.book.title, head: R.topic.title, ...body, text: body.text === undefined ? s.text : body.text };
  if (!b.image && (s.print || !b.text) && body.task !== 'story') b.image = await photo(s.p, s.box);   // a formula or a scanned page: the AI looks at it
  return store().ai(b);
}
async function answer(title, body, key) {
  const r = R, box = sheet(title, SPIN);
  try { const got = r.said[key] || (r.said[key] = await ai(body)); if (R === r && box.isConnected) box.innerHTML = `<div data-noi18n>${STEM.tutor.fmt(got.reply)}</div>${BY}`; }
  catch (e) { if (R === r) box.innerHTML = failed(e); }
}
const hook = h => { const x = $('.rdhead .hook'); if (x) x.innerHTML = `<div class="rdhook"><span class="hk" data-noi18n>${E(h.hook)}</span>${h.ask ? `<p class="hq" data-noi18n>${E(h.ask)}</p>` : ''}<small>This opening was written by AI. From here on, these are the book’s own words.</small></div>`; };
async function story(b) {
  const r = R, t = R.topic, say = x => { b.querySelector('span').textContent = x; }; b.disabled = true; say('One moment…');
  try { const h = await ai({ task: 'story', text: t.texts.join('\n').slice(0, 5000) }); if (R !== r) return; r.hooks[t.p + '.' + t.i] = h; if (r.topic === t) hook(h); }
  catch (e) { if (R === r && b.isConnected) { b.disabled = false; say('Open this topic with a story'); sheet('Open this topic with a story', failed(e)); } }
}
const at = () => `${R.topic.p}.${R.topic.i}.${R.topic.at || 0}`;
const keptHere = () => { const s = R.topic.parts[R.topic.at || 0]; return ((memory().books[R.id] || {}).kept || []).find(k => k.p === s.p && k.near === s.text.slice(0, 40)); };
const keptWords = text => { const s = R.topic.parts[R.topic.at || 0]; return ((memory().books[R.id] || {}).kept || []).find(k => k.p === s.p && k.text === text); };
// the sentences this reader kept stay underlined in the text
const flat = x => x.replace(/\s+/g, ' ').trim();
const keptMarks = () => { const ks = (memory().books[R.id] || {}).kept || []; $$('.rdp [data-s]').forEach(x => { const s = R.topic.parts[+x.closest('.rdp').dataset.i], t = flat(x.textContent).slice(0, 240); x.classList.toggle('whkept', ks.some(k => k.p === s.p && k.near === s.text.slice(0, 40) && flat(k.text) === t)); }); };
/* ---------- Help with one sentence, one paragraph or the words chosen (pick-help.js) ---------- */
const here = () => R.help.para($(`.rdp[data-i="${R.topic.at || 0}"]`));
const helper = () => STEM.pickHelp({ root: $('.rdscroll'), host: R.el, scroll: $('.rdscroll'), unit: '[data-s]', block: '.rdp', at: b => { R.jump = Date.now(); arrive(+b.dataset.i); }, back: () => $('.rdscroll').focus({ preventScroll: true }),
  ask: ({ pick, ...b }) => { const on = pick.block && pick.block.isConnected; if (on) arrive(+pick.block.dataset.i); else if (pick.text) b.text = pick.text; if (pick.whole && on) b.text = undefined; return ai(b); },
  listen: p => { hush(); speakWords(p.text); }, keep: p => { if (p.block) arrive(+p.block.dataset.i); TOOLS.keep(p); }, kept: p => p.whole ? keptHere() : keptWords(p.text.slice(0, 240)) });
const TOOLS = {
  listen: () => R.voice ? hush() : speak(R.topic.at || 0),
  explain: () => R.help.run('explain', here()),
  translate: () => { const l = STEM.i18n.lang; if (l !== 'en') { R.help.run(l, here()); return; }
    const box = sheet('Translate this part', '<p>Into which language?</p><p><button type="button" class="rdb" data-to="am" data-noi18n>አማርኛ</button> <button type="button" class="rdb" data-to="om" data-noi18n>Afaan Oromoo</button></p>');
    box.querySelectorAll('[data-to]').forEach(b => { b.onclick = () => { sheet(); R.help.run(b.dataset.to, here()); }; }); },
  ask: () => { sheet(); R.help.panel(here()); $('.whside input').focus(); },
  // the whole paragraph's line from the bar, or just the words that were chosen
  keep: pick => { const t = R.topic, s = t.parts[t.at || 0], l = t.lines[t.at || 0], some = pick && !pick.whole ? pick.text.slice(0, 240) : '', had = some ? keptWords(some) : keptHere(), near = s.text.slice(0, 40);
    remember(m => { const b = book(m, R.id); b.kept = (b.kept || []).filter(k => !(k.p === s.p && k.near === near && (!some || k.text === some))); if (!had) b.kept = [...b.kept, { p: s.p, tp: t.p, ti: t.i, near, text: some || (l ? l.text : s.text || t.title || R.book.title).slice(0, 240) }].slice(-100); });
    keptMarks(); $('[data-t=keep]').setAttribute('aria-pressed', String(!!keptHere())); ui.toast(had ? 'Taken out of your kept lines' : 'Kept. Find it under Contents.'); },
  page: () => realPage()
};
function cover(label, html) {   // something shown over the story, until "Back to the story"
  const w = document.createElement('section'); w.className = 'rdpage'; w.setAttribute('aria-label', label); w.innerHTML = html; R.el.append(w);
  const b = w.querySelector('.back'); b.onclick = () => { sheet(); w.remove(); $('.rdscroll').focus({ preventScroll: true }); }; b.focus(); return w;
}
async function realPage() {   // the page as printed: this passage and its picture stay bright, the rest goes quiet
  const r = R, t = R.topic, s = t.parts[t.at || 0], a = await info(s.p), { w: W, h: H } = a, f = a.figures.find(x => x.key && s.refs.includes(x.key)) || (s.near ? a.figures[s.near[0]] : null); if (R !== r) return;
  const w = cover('The real page', `<header><b><span>Page</span> <span data-noi18n>${s.p}</span></b><button type="button" class="rdb back">Back to the story</button></header><div class="hold"><div class="sheet" style="width:${innerWidth < 640 ? '640px' : 'min(100%,900px)'};aspect-ratio:${W}/${H}"></div></div>`), hold = w.querySelector('.hold'), page = w.querySelector('.sheet');
  const hole = b => { const q = pad(b, 6); return `M${q.x} ${q.y}h${q.w}v${q.h}h${-q.w}z`; }, bright = [...s.boxes, ...(f ? [f.area, ...(f.capBox ? [f.capBox] : [])] : [])]; let tie = '';
  if (f) { const b = s.box, c = f.area, down = c.y > b.y + b.h, up = c.y + c.h < b.y, x1 = down || up ? b.x + b.w / 2 : b.x + b.w + 6, y1 = down ? b.y + b.h + 6 : up ? b.y - 6 : b.y + b.h / 2, x2 = down || up ? c.x + c.w / 2 : c.x > b.x ? c.x - 6 : c.x + c.w + 6, y2 = down ? c.y - 6 : up ? c.y + c.h + 6 : c.y + c.h / 2, y = (y1 + y2) / 2; tie = `<path class="tie" d="M${x1} ${y1}C${x1} ${y} ${x2} ${y} ${x2} ${y2}"/>`; }
  try {
    const cv = await draw(s.p, null, Math.min(3, page.clientWidth * (devicePixelRatio || 1) / W)); if (R !== r || !w.isConnected) return;
    page.innerHTML = `<svg class="over" viewBox="0 0 ${W} ${H}" aria-hidden="true"><path class="dim" d="M0 0h${W}v${H}h${-W}z${bright.map(hole).join('')}"/>${tie}</svg>`; page.prepend(cv);
    hold.scrollTop = s.box.y / H * page.clientHeight - hold.clientHeight * .25; hold.scrollLeft = s.box.x / W * page.clientWidth - 12;
  } catch (e) { if (R === r) { ui.toast(ui.err(e), 'bad'); w.remove(); } }
}
async function closer(f) {   // the picture on its own, with help to read it
  const r = R, t = R.topic, url = await shot(f); if (R !== r) return;
  const w = cover('Picture from the book', `<header><button type="button" class="rdb what">What does this show?</button><button type="button" class="rdb quiet back">Back to the story</button></header><div class="hold"><div class="sheet" style="width:min(100%,1000px)"><img alt="${E(f.caption || 'Picture from the book')}" src="${url}"></div><p data-noi18n style="max-width:1000px;margin:12px auto">${E(f.caption)}</p></div>`);
  w.querySelector('.what').onclick = async () => { const s = t.parts.find(x => x.refs.includes(f.key)) || t.parts[t.at || 0]; answer('What does this show?', { task: 'picture', text: s.text, caption: f.caption, image: await photo(f.p, f.area) }, `p${f.p}.${f.id}`); };
}
async function contents() {
  const r = R, box = sheet('Contents and kept lines', SPIN), rows = [];
  const flat = async (l, d) => { for (const x of l || []) { if (rows.length > 150) return; try { const dest = typeof x.dest === 'string' ? await r.doc.getDestination(x.dest) : x.dest; if (dest) rows.push({ t: x.title, p: (typeof dest[0] === 'object' ? await r.doc.getPageIndex(dest[0]) : dest[0]) + 1, d }); } catch (e) {} if (d < 1) await flat(x.items, d + 1); } };
  try { await flat(await r.doc.getOutline(), 0); } catch (e) {}
  if (!rows.length) for (const q of [...r.pages.keys()].sort((a, b) => a - b)) { const a = await Promise.resolve(r.pages.get(q)).catch(() => null); if (a && !a.contents) a.steps.forEach((s, i) => { if (s.head) rows.push({ t: s.head, p: q, i, d: 0 }); }); }
  if (R !== r || !box.isConnected) return;
  const kept = (memory().books[R.id] || {}).kept || [], list = (l, a) => `<ul class="rdlist">${l.map((x, k) => `<li><button type="button" data-${a}="${k}"><span data-noi18n${x.d ? ' style="padding-left:16px"' : ''}>${E(x.t || x.text)}</span><small data-noi18n>${x.p}</small></button></li>`).join('')}</ul>`;
  box.innerHTML = `<form><input name="p" type="number" min="1" max="${R.n}" aria-label="Page number" placeholder="Page number"><button class="rdb">Go</button></form><br>${kept.length ? '<b>Lines you kept</b>' + list(kept, 'k') : ''}${rows.length ? '<b>Topics</b>' + list(rows, 'r') : ''}${R.parts ? '<button type="button" class="rdb quiet all">Save the whole book on this device</button><p class="svd" role="status"></p>' : ''}`;
  box.querySelector('form').onsubmit = e => { e.preventDefault(); const p = Math.round(+e.target.elements.p.value); if (p >= 1 && p <= R.n) go(p, 0, { from: true }); };
  box.querySelectorAll('[data-r]').forEach(b => { b.onclick = () => { const x = rows[+b.dataset.r]; go(x.p, x.i || 0, { from: true }); }; });
  box.querySelectorAll('[data-k]').forEach(b => { b.onclick = () => { const x = kept[+b.dataset.k]; go(x.tp, x.ti, { from: true, near: x.near }); }; });
  const all = box.querySelector('.all'), out = box.querySelector('.svd'), P = R.parts; if (!all) return;
  out.textContent = Math.max(1, Math.round(P.size() / 1048576)) + ' MB';
  all.onclick = async () => { all.disabled = true; const n = P.count();
    try { for (let k = 0; k < n; k++) { if (R !== r) return; await P.get(k); out.textContent = Math.round((k + 1) / n * 100) + '%'; } if (await P.saved() < n) throw new Error('There is not enough space on this device.'); remember(m => { book(m, r.id).saved = true; }); out.textContent = 'Saved. This book now opens without internet.'; }
    catch (e) { all.disabled = false; out.textContent = ui.err(e); } };
}
const size = m => m.prefs.size || (innerWidth < 820 ? 18 : 20);
const looks = () => { const m = memory(), th = document.documentElement.dataset.theme, dark = th ? th === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches; R.el.dataset.tint = m.prefs.tint || (dark ? 'night' : 'day'); R.el.style.setProperty('--fs', size(m) + 'px'); };
const look = () => { const box = sheet('Letters and colours', '<p><button type="button" class="rdb quiet" data-z="-2" aria-label="Smaller letters" data-noi18n>A−</button> <button type="button" class="rdb quiet" data-z="2" aria-label="Larger letters" data-noi18n>A+</button></p><p><button type="button" class="rdb quiet" data-c="day">Day</button> <button type="button" class="rdb quiet" data-c="night">Night</button></p>');
  box.onclick = e => { const b = e.target.closest('button'); if (!b) return; remember(m => { if (b.dataset.z) m.prefs.size = Math.max(14, Math.min(32, size(m) + +b.dataset.z)); else m.prefs.tint = b.dataset.c; }); looks(); }; };

/* ---------- Reading aloud ---------- */
function hush() { if (!R) return; const was = R.voice; R.voice = null; if (was) speechSynthesis.cancel(); $$('.say').forEach(x => x.classList.remove('say')); $('[data-t=listen]').setAttribute('aria-pressed', 'false'); }
function speak(from) {
  const lang = R.book.lang || 'en', S = window.speechSynthesis; if (!S || typeof SpeechSynthesisUtterance === 'undefined') { ui.toast('This device cannot read aloud.'); return; }
  const vs = S.getVoices(); if (vs.length && !vs.some(v => v.lang.toLowerCase().startsWith(lang))) { ui.toast('This device has no voice for the language of this book.'); return; }
  const mine = R.voice = {}, t = R.topic, on = () => R && R.voice === mine && R.topic === t; $('[data-t=listen]').setAttribute('aria-pressed', 'true');
  const say = (k, j) => {
    if (!on()) return; if (k >= t.parts.length) { hush(); return; }
    const s = t.parts[k], ss = s.print ? [] : core.sentences(s.text), list = s.head && k ? [s.head, ...ss] : ss;
    if (j === 0) into(k); if (j >= list.length) { setTimeout(() => say(k + 1, 0), s.print ? 2500 : 350); return; }
    $$('.say').forEach(x => x.classList.remove('say')); const el = $(`.rdp[data-i="${k}"] [data-s="${j - (list.length - ss.length)}"]`); if (el) el.classList.add('say'); R.act = Date.now();
    const u = new SpeechSynthesisUtterance(list[j]); u.lang = lang === 'en' ? 'en-GB' : lang; u.rate = .92; u.onend = () => say(k, j + 1); u.onerror = () => { if (on()) hush(); }; S.speak(u); };
  S.cancel(); say(from, 0);
}

function speakWords(text) {   // only the words that were chosen
  const S = window.speechSynthesis; if (!S || typeof SpeechSynthesisUtterance === 'undefined') { ui.toast('This device cannot read aloud.'); return; }
  const lang = R.book.lang || 'en', mine = R.voice = {}, u = new SpeechSynthesisUtterance(text); u.lang = lang === 'en' ? 'en-GB' : lang; u.rate = .85; u.onend = u.onerror = () => { if (R && R.voice === mine) hush(); };
  $('[data-t=listen]').setAttribute('aria-pressed', 'true'); S.cancel(); S.speak(u);
}

/* ---------- Keys, clock, opening and closing ---------- */
function keys(e) {
  if (!R || document.querySelector('.modal')) return;
  if (e.key === 'Escape') { e.preventDefault(); if (R.help && R.help.open()) R.help.hide(); else if ($('.whside')) R.help.shut(); else if ($('.rdsheet')) sheet(); else if ($('.rdpage')) $('.rdpage').remove(); else close(); return; }
  if (e.key === 'Tab') { const f = $$('button:not(:disabled),a[href],input').filter(x => x.offsetParent), a = f[0], z = f[f.length - 1], now = document.activeElement; if (e.shiftKey ? now === a : now === z) { e.preventDefault(); (e.shiftKey ? z : a).focus(); } return; }
  if (/INPUT|TEXTAREA/.test(e.target.tagName) || e.ctrlKey || e.metaKey || e.altKey || !R.topic || $('.rdpage')) return; const i = R.topic.at || 0;
  if (e.key === 'ArrowRight') { e.preventDefault(); if (i < R.topic.parts.length - 1) into(i + 1); else $('.rdend').scrollIntoView({ behavior: calm() ? 'auto' : 'smooth' }); }
  else if (e.key === 'ArrowLeft') { e.preventDefault(); if (i) into(i - 1); }
}
const tick = () => {
  if (!R) return; const on = !document.hidden && R.topic && (R.voice || Date.now() - R.act < 75000); if (on) R.secs++;
  if (on && R.secs % 10 === 0) { remember(m => { m.days[today()] = R.secs; Object.keys(m.days).sort().slice(0, -60).forEach(k => delete m.days[k]); }); if (R.secs === GOAL) ui.toast('Ten minutes of reading today. Well done.'); }
  $('.mins').textContent = Math.floor(R.secs / 60); $('.go').style.strokeDashoffset = RING * (1 - Math.min(1, R.secs / GOAL));
};
function trouble(e, head = 'The book did not open') {
  const { id0, book: b } = R;
  $('.rdscroll').innerHTML = `<div class="rdmid"><h2>${head}</h2><p>${E(ui.err(e))}</p>${b.file ? '' : '<p>If you have this book as a PDF on this device, you can read it here too.</p>'}<div class="row"><button type="button" class="rdb re">Try again</button><button type="button" class="rdb quiet own">Choose a PDF from this device</button>${/^https:/.test(b.url || '') ? `<a class="rdb quiet" href="${E(b.url)}" target="_blank" rel="noopener noreferrer">Open the publisher’s site</a>` : ''}</div></div>`;
  $('.re').onclick = () => { close(true); start(id0, b); }; $('.own').onclick = pick;
}
const pick = () => { const f = document.createElement('input'); f.type = 'file'; f.accept = 'application/pdf,.pdf';
  f.onchange = async () => { const file = f.files[0]; if (!file) return; try { await files('readwrite', st => st.put(file, 'device')); } catch (e) { ui.toast('There is not enough space on this device.', 'bad'); return; }
    if (location.hash === '#read/device') { close(true); start('device'); } else location.hash = 'read/device'; }; f.click(); };
function close(silent) {
  if (!R) return; const r = R; hush(); save(); clearInterval(r.clock); document.removeEventListener('keydown', keys, true); r.el.remove(); document.documentElement.style.overflow = '';
  if (r.help) r.help.stop(); r.asleep.forEach(x => { x.inert = false; }); R = null; if (r.doc) r.doc.destroy().catch(() => {}); if (!silent) location.hash = 'books';
}
async function start(id, given) {
  if (R && R.id0 === id) return; close(true); let b = given;
  if (id === 'device') { const file = await files('readonly', st => st.get('device')).catch(() => null); if (!file) { location.hash = 'books'; return; } b = { id, title: String(file.name || 'My PDF').replace(/\.pdf$/i, ''), subject: 'all', file, lang: 'en' }; }
  const el = frame(b), r = R = { el, id0: id, id: b.file ? 'device-' + tag(b.title + b.file.size) : id, book: b, pages: new Map(), titles: new Set(), trail: [], hooks: {}, said: {}, turn: 0, lit: 0, act: Date.now(), secs: memory().days[today()] || 0 };
  r.asleep = [...document.body.children].filter(x => x.id !== 'toast' && !x.inert && !/SCRIPT|STYLE/.test(x.tagName)); r.asleep.forEach(x => { x.inert = true; });
  document.body.append(el); document.documentElement.style.overflow = 'hidden'; looks(); $('.x').onclick = () => close(); $('.toc').onclick = contents; $('.look').onclick = look; r.help = helper();
  $$('.rdbar button').forEach(x => { x.onclick = () => TOOLS[x.dataset.t](); }); let q = 0; $('.rdscroll').addEventListener('scroll', () => { if (!q) q = requestAnimationFrame(() => { q = 0; scrolled(); }); }, { passive: true });
  document.addEventListener('keydown', keys, true); r.clock = setInterval(tick, 1000); tick();
  r.slow = setTimeout(() => { if (R === r && !r.n && $('.rdspin')) trouble(new Error('The book is slow to arrive. Still trying…'), 'This is taking a while'); }, 20000);   // it still opens by itself when it comes
  try {
    r.L = await lib().catch(() => { throw new Error('The reader could not start. It needs the internet the first time, and a browser from the last few years.'); }); if (R !== r) return;
    const got = await openPdf(b, r.L); if (R !== r) { got.doc.destroy(); return; } r.doc = got.doc; r.parts = got.parts || null; r.n = r.doc.numPages;
    const m = memory().books[r.id], ok = m && m.p >= 1 && m.p <= r.n; await show(ok ? m.p : 1, ok ? m.i || 0 : 0, { near: ok ? m.near : '' });
  } catch (e) { console.warn(e); if (R === r) trouble(e.name === 'PasswordException' ? new Error('This PDF is locked with a password.') : e.name === 'InvalidPDFException' ? new Error('This file is not a PDF the reader can open.') : e); }
}
window.addEventListener('hashchange', () => { if (R && location.hash !== '#read/' + R.id0) close(true); });
window.addEventListener('pagehide', () => { if (R) save(); });
STEM.reader = { start, pick, state: () => R };
})();
