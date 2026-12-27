/* The thinking part of the book reader (no screen work, so tests/tools/book_reader_test.mjs can run it on its own).
   It turns what a PDF page holds (pieces of text with positions, and pictures) into steps a reader can follow:
   paragraphs in reading order, each with its heading, its box on the page and the pictures it talks about.
   All positions are in page points, measured from the top left. Loaded by name with the reader (reader.js). */
(() => {
const S = window.STEM = window.STEM || {};
const median = a => { if (!a.length) return 0; const b = [...a].sort((x, y) => x - y); return b[b.length >> 1]; };
const union = (a, b) => { const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y); return { x, y, w: Math.max(a.x + a.w, b.x + b.w) - x, h: Math.max(a.y + a.h, b.y + b.h) - y }; };
const overlapX = (a, b) => Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
const overlapY = (a, b) => Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
const box = o => ({ x: o.x, y: o.y, w: o.w, h: o.h });
const letters = s => (s.match(/\p{L}/gu) || []).length;

const FIG_WORD = 'figure|fig|table|diagram|picture|map|chart|graph|ምስል|ሠንጠረዥ|fakkii|gabatee';
const FIG_KEY = '([A-Za-z]?\\d+(?:[.\\-–]\\d+)*[a-z]?)';
const CAPTION = new RegExp('^\\s*(' + FIG_WORD + ')\\.?\\s*' + FIG_KEY + '(?=$|[\\s:.,)–-])', 'iu');
const REFS = new RegExp('(?<!\\p{L})(' + FIG_WORD + ')s?\\.?\\s*' + FIG_KEY, 'giu');
// "Fig. 2.3", "figure 2-3" and "Figure 2.3" are the same picture
const figKey = (word, no) => { const w = word.toLowerCase(); return (w === 'fig' ? 'figure' : w) + ' ' + no.toLowerCase().replace(/[-–]/g, '.').replace(/\.$/, ''); };
const refsOf = text => [...new Set([...String(text).matchAll(REFS)].map(m => figKey(m[1], m[2])))];
const HEAD_START = /^\s*(unit|chapter|section|lesson|part|topic|ምዕራፍ|ክፍል|boqonnaa)\s+[\dA-Z]|^\s*\d{1,2}(\.\d{1,2}){1,3}\.?\s+\p{Lu}/iu;
const LEADERS = /\.{4,}|…{2,}|(?:\s\.){4,}/;   // the dots of a contents page
const BULLET = /^\s*([•■▪●◦‣➢✓❖\-–]|\uf0b7|\uf0a7|\uf0d8|\(?[a-zA-Z0-9]{1,2}[.)])\s+/u;

/* ---------- Lines: pieces of text that sit side by side ---------- */
const toLines = items => {
  const its = items.filter(i => i.str && i.str.trim() && !i.turned && i.h > 0).sort((a, b) => a.base - b.base || a.x - b.x), rows = [];
  for (const it of its) {
    const r = rows.slice(-8).reverse().find(q => Math.abs(q.base - it.base) < Math.min(q.h, it.h) * .45);
    if (r) { r.items.push(it); r.h = Math.max(r.h, it.h); } else rows.push({ base: it.base, h: it.h, items: [it] });
  }
  const lines = [];
  for (const r of rows) {
    r.items.sort((a, b) => a.x - b.x);
    let cur = null;
    for (const it of r.items) {
      const gap = cur ? it.x - (cur.x + cur.w) : 0;
      // printed twice for a bold look or a shadow: once is enough
      if (cur && it.str === cur.last && Math.abs(it.x - cur.lastX) < it.h * .3) continue;
      if (!cur || gap > Math.max(it.h, cur.h) * 1.6) { cur = { x: it.x, y: it.base - it.h * .82, w: it.w, h: it.h * 1.08, base: it.base, size: it.h, text: it.str.trimEnd(), fonts: {} }; lines.push(cur); }
      else {
        cur.text += (gap > it.h * .14 && !/\s$/.test(cur.text) && !/^\s/.test(it.str) ? ' ' : '') + it.str;
        const u = union(cur, { x: it.x, y: it.base - it.h * .82, w: it.w, h: it.h * 1.08 }); Object.assign(cur, u); cur.size = Math.max(cur.size, it.h);
      }
      cur.last = it.str; cur.lastX = it.x; cur.fonts[it.font] = (cur.fonts[it.font] || 0) + it.str.length;
    }
  }
  return lines.map(l => ({ x: l.x, y: l.y, w: l.w, h: l.h, base: l.base, size: l.size, text: l.text.replace(/\s+/g, ' ').trim(), font: Object.entries(l.fonts).sort((a, b) => b[1] - a[1])[0][0] })).filter(l => l.text);
};

/* ---------- Reading order: columns one after the other, not across ---------- */
const gutter = bs => {
  const e = [...bs].sort((a, b) => a.x - b.x); let right = e[0].x + e[0].w, best = null;
  for (let i = 1; i < e.length; i++) { const g = e[i].x - right; if (g > 8 && (!best || g > best.g)) best = { g, i }; right = Math.max(right, e[i].x + e[i].w); }
  if (!best) return null;
  const L = e.slice(0, best.i), R = e.slice(best.i), h = l => l.reduce(union);
  return overlapY(h(L), h(R)) > 0 ? [L, R] : null;
};
const order = bs => {
  if (bs.length < 2) return bs;
  const g = gutter(bs); if (g) return [...order(g[0]), ...order(g[1])];
  const s = [...bs].sort((a, b) => a.y - b.y || a.x - b.x); let low = s[0].y + s[0].h;
  // a heading or picture across both columns hides the gap between them: cut the page there and look again
  for (let i = 1; i < s.length; i++) {
    if (s[i].y >= low - 1) { const a = s.slice(0, i), b = s.slice(i); if ((a.length > 1 && gutter(a)) || (b.length > 1 && gutter(b))) return [...order(a), ...order(b)]; }
    low = Math.max(low, s[i].y + s[i].h);
  }
  return s;
};

const glue = (a, b) => /\p{L}-$/u.test(a) && /^\p{Ll}/u.test(b) ? a.slice(0, -1) + b : a + ' ' + b;

/* page: { w, h, items: [{ str, x, base, w, h, font, turned }], images: [{ x, y, w, h }] } → { steps, figures, scanned, title }
   seen: the running titles met on other pages, which are not read again (a Set; analyse adds to it). "1.2 Reading Skills" on one page makes
   "Reading Skills" at the top of the next one a running title. */
const same = s => s.toLowerCase().replace(/[^\p{L}]/gu, '');
const analyse = (page, seen) => {
  const { w: W, h: H } = page;
  let lines = toLines(page.items || []);
  // page numbers and running titles: short lines alone at the very top or bottom, and the name of the book beside the page number
  const num = lines.find(l => l.y > H * .86 && /^\W*(\d{1,4}|[ivxlc]{1,6})\W*$/i.test(l.text)), beside = l => num && l.base > H * .88 && Math.abs(l.base - num.base) < Math.max(12, num.size * .5);
  lines = lines.filter(l => !((l.y > H * .91 || l.y + l.h < H * .06 || beside(l)) && l.text.length < 90));
  const first = lines.filter(l => letters(l.text) > 2).sort((a, b) => a.y - b.y)[0], title = first && first.y + first.h < H * .1 && first.text.length < 70 ? first.text : '';
  const again = title && !HEAD_START.test(title) && lines.some(l => l !== first && HEAD_START.test(l.text) && same(l.text) === same(title));
  if (title && (again || (seen && !HEAD_START.test(title) && seen.has(same(title))))) lines = lines.filter(l => l !== first);
  const all = lines.map(l => l.text.length).reduce((a, b) => a + b, 0), sizes = {}, fonts = {};
  lines.forEach(l => { const k = Math.round(l.size * 2) / 2; sizes[k] = (sizes[k] || 0) + l.text.length; fonts[l.font] = (fonts[l.font] || 0) + l.text.length; });
  const top = o => (Object.entries(o).sort((a, b) => b[1] - a[1])[0] || [0])[0], body = +top(sizes) || 11, bodyFont = top(fonts);
  const big = l => l.size > body * 1.13, own = l => l.font !== bodyFont;
  const pitches = [];
  for (const a of lines) { const n = lines.filter(b => b.base > a.base + 2 && overlapX(a, b) > Math.min(a.w, b.w) * .5).sort((p, q) => p.base - q.base)[0]; if (n) pitches.push((n.base - a.base) / a.size); }
  const reach = Math.max(1.3, Math.min(2.1, (median(pitches) || 1.3) * 1.22));

  /* paragraphs */
  let blocks = [];
  for (const l of [...lines].sort((a, b) => a.base - b.base || a.x - b.x)) {
    const fit = blocks.filter(b => { const p = b.lines[b.lines.length - 1], gap = l.base - p.base;
      return gap > 0 && gap < reach * Math.max(p.size, l.size) && overlapX(b, l) > Math.min(b.w, l.w) * .45 && Math.abs(p.size - l.size) < body * .14; }).sort((a, b) => overlapX(b, l) - overlapX(a, l))[0];
    let join = !!fit;
    if (fit) {
      const p = fit.lines[fit.lines.length - 1], short = p.x + p.w < fit.x + fit.w - fit.w * .12, headish = own(p) || big(p);
      if (BULLET.test(l.text) || CAPTION.test(l.text) || HEAD_START.test(l.text)) join = false;
      else if (Math.abs(l.x - p.x) > body && unreadable(l.text) !== unreadable(p.text) && /=/.test(l.text + p.text)) join = false;   // a formula on a line of its own
      else if (short && /[.!?:።]["”’)]?$/.test(p.text)) join = false;                       // the last line of a paragraph
      else if (headish && l.font !== p.font && !/^\p{Ll}/u.test(l.text) && p.text.length < 75 && fit.lines.length <= 2 && !BULLET.test(p.text)) join = false;   // a bold line, then plain text
      else if (l.x > fit.x + body * .9 && /[.!?።]$/.test(p.text) && fit.lines.length > 1 && !BULLET.test(fit.lines[0].text)) join = false;   // indented first line
    }
    if (join) { Object.assign(fit, union(fit, l)); fit.lines.push(l); fit.text = glue(fit.text, l.text); }
    else blocks.push({ ...box(l), lines: [l], text: l.text, size: l.size, font: l.font });
  }
  // sideways tabs ("u n i t 1") and stray marks are not something to read
  const real = blocks.filter(b => !(b.lines.every(l => l.text.length <= 2) && b.w < body * 3)); if (real.length) blocks = real;

  /* pictures */
  const min = Math.min(W, H) * .09;
  let pics = (page.images || []).map(i => { const x = Math.max(0, i.x), y = Math.max(0, i.y); return { x, y, w: Math.min(W, i.x + i.w) - x, h: Math.min(H, i.y + i.h) - y }; }).filter(i => i.w > 4 && i.h > 4);
  const scanned = pics.some(i => i.w * i.h > W * H * .8) && all < 40;
  pics = pics.filter(i => i.w * i.h < W * H * .8);
  for (let again = true; again;) { again = false;   // one picture is often stored as many strips
    outer: for (let i = 0; i < pics.length; i++) for (let j = i + 1; j < pics.length; j++) if (overlapX(pics[i], pics[j]) > -4 && overlapY(pics[i], pics[j]) > -4) { pics[i] = union(pics[i], pics[j]); pics.splice(j, 1); again = true; break outer; } }
  pics = pics.filter(i => i.w > min && i.h > min && !(i.w / i.h > 14 || i.h / i.w > 14));
  // a panel behind the text (a tinted box) is not a picture
  pics = pics.filter(p => blocks.filter(b => overlapX(p, b) > b.w * .8 && overlapY(p, b) > b.h * .8).reduce((n, b) => n + b.text.length, 0) < 160);

  const caps = blocks.filter(b => CAPTION.test(b.text) && b.text.length < 260), figures = [];
  for (const c of caps) {
    const m = CAPTION.exec(c.text), key = figKey(m[1], m[2]);
    const far = p => overlapX(p, c) > Math.min(p.w, c.w) * .3 ? Math.min(Math.abs(c.y - (p.y + p.h)), Math.abs(p.y - (c.y + c.h))) : 1e9;
    const pic = pics.filter(p => !p.taken).sort((a, b) => far(a) - far(b))[0];
    let area = null;
    if (pic && far(pic) < H * .09) { pic.taken = true; area = box(pic); }
    else {   // drawn with lines, not stored as a picture: the empty space above the caption (below it, for a table)
      const others = blocks.filter(b => b !== c && b.text.length > 45 && overlapX(b, { x: c.x - 20, w: c.w + 40 }) > 0), table = /^table|^ሠንጠረዥ|^gabatee/i.test(key);
      const above = Math.max(H * .05, ...others.filter(b => b.y + b.h <= c.y + 2).map(b => b.y + b.h)), below = Math.min(H * .93, ...others.filter(b => b.y >= c.y + c.h - 2).map(b => b.y));
      const x = Math.max(0, Math.min(c.x, ...blocks.map(b => b.x)) - 4), w = Math.min(W - x, Math.max(...blocks.map(b => b.x + b.w)) - x + 4);
      const up = { x, y: above + 3, w, h: c.y - above - 5 }, down = { x, y: c.y + c.h + 2, w, h: below - c.y - c.h - 5 }, best = table ? (down.h > 30 ? down : up) : (up.h > 45 ? up : down);
      if (best.h > 30) area = { ...best, drawn: true };
    }
    if (area) figures.push({ key, caption: c.text, area, capBox: box(c) }); else c.isText = true;
  }
  pics.filter(p => !p.taken).forEach(p => figures.push({ key: '', caption: '', area: box(p) }));
  const inside = (b, a) => overlapX(b, a) > b.w * .7 && overlapY(b, a) > b.h * .7;
  // captions belong to their picture, and so do the labels printed on it
  let text = blocks.filter(b => !(caps.includes(b) && !b.isText) && !figures.some(f => (b.text.length < 60 && inside(b, f.area)) || (b.text.length < 40 && b.font !== bodyFont && b.y < f.area.y + f.area.h + body * .6 && b.y > f.area.y + f.area.h * .5 && overlapX(b, f.area) > b.w * .9)));

  /* headings, then short neighbours read together */
  const isHead = b => b.lines.length <= 3 && b.text.length < 110 && letters(b.text) > 2 && !LEADERS.test(b.text) && !/[.;,]$/.test(b.text) && !BULLET.test(b.text) &&
    (b.size > body * 1.13 || (HEAD_START.test(b.text) && b.text.length < 90) || (b.font !== bodyFont && b.lines.length === 1 && b.text.length < 60 && b.w < W * .6 && !/[:?]$/.test(b.text) && !/^\p{L}[\p{L}. ]{0,20}:\s/u.test(b.text) && /^[§\s]*[\p{Lu}\d]/u.test(b.text)));
  text = order(text); const steps = []; let head = null;
  const push = s => { if (head) { s.head = head.text.replace(/^[§\s]+/, ''); s.level = head.size > body * 1.3 ? 1 : HEAD_START.test(head.text) ? 2 : 3; s.headBox = head.box; s.boxes.unshift(head.box); head = null; } steps.push(s); };
  for (const [i, b] of text.entries()) {
    const next = text[i + 1], asks = /\?$/.test(b.text) && b.font !== bodyFont && b.lines.length === 1 && b.text.length < 70 && !BULLET.test(b.text) && next && next.text.length > 90 && next.font === bodyFont && next.y - (b.y + b.h) < body;   // "What is mathematics about?"
    if (isHead(b) || asks) {
      if (head && head.box.y < H * .1 && HEAD_START.test(b.text) && head.text === title) head = null;   // the running title above the real heading
      if (head && b.y - (head.box.y + head.box.h) < body * 2.4 && overlapX(b, head.box) > 0 && !HEAD_START.test(b.text)) { head = { text: head.text + ' · ' + b.text, size: Math.max(head.size, b.size), box: union(head.box, b) }; continue; }
      if (head) push({ text: '', boxes: [] });
      head = { text: b.text, size: b.size, box: box(b) }; continue;
    }
    const p = steps[steps.length - 1], last = p && p.boxes[p.boxes.length - 1];
    // a list, or lines of dialogue: a few short pieces make one step
    const list = LEADERS.test(b.text) && p && LEADERS.test(p.text);
    if (p && !head && p.text && (list || unreadable(p.text) === unreadable(b.text)) && b.text.length < 130 && p.lastLen < 130 && (list || p.text.length + b.text.length < 420) && b.y >= last.y && b.y - (last.y + last.h) < body * (list ? 4 : 1.5) && overlapX(b, last) > Math.min(b.w, last.w) * .4) {
      p.text += '\n' + b.text; p.boxes[p.boxes.length - 1] = union(last, b); p.lastLen = b.text.length; continue; }
    push({ text: b.text, boxes: [box(b)], lastLen: b.text.length });
  }
  if (head) push({ text: '', boxes: [] });
  steps.forEach(s => { s.box = s.boxes.reduce(union); s.refs = refsOf(s.text); s.words = (s.text.match(/[\p{L}\d]+/gu) || []).length; delete s.lastLen; });

  /* which paragraph goes with which picture: one that names it, else the nearest one just before it */
  figures.forEach((f, i) => {
    f.id = i;
    if (f.key && steps.some(s => s.refs.includes(f.key))) return;
    const c = f.capBox ? union(f.area, f.capBox) : f.area;
    const near = steps.map(s => ({ s, d: Math.min(...s.boxes.map(b => { const dx = Math.max(0, -overlapX(b, c)), dy = Math.max(0, -overlapY(b, c)); return Math.hypot(dx, dy) + (b.y > c.y + c.h ? H * .06 : 0); })) })).sort((a, b) => a.d - b.d)[0];
    if (near) (near.s.near = near.s.near || []).push(i); else steps.push({ text: '', boxes: [box(c)], box: box(c), refs: [], words: 0, near: [i], picture: true });
  });
  if (seen) [title, ...steps.map(s => s.head).filter(t => t && HEAD_START.test(t))].forEach(t => { if (t && same(t)) seen.add(same(t)); });
  return { w: W, h: H, body, steps, figures, contents: steps.some(s => LEADERS.test(s.text) && s.text.split('\n').length > 3), scanned: scanned || (!steps.length && all < 40), title };
};

/* A scanned page has no text to read, only ink. data: grey levels (0 to 255), one per pixel, w × h.
   Bands of ink between white gaps become the boxes. Returned in fractions of the page. */
const bands = (data, w, h) => {
  const ink = new Float32Array(h), x0 = Math.floor(w * .04), x1 = Math.ceil(w * .96);
  for (let y = 0; y < h; y++) { let n = 0; for (let x = x0; x < x1; x++) if (data[y * w + x] < 140) n++; ink[y] = n; }
  const rows = []; let s = -1;
  for (let y = 0; y <= h; y++) { const on = y < h && ink[y] > (x1 - x0) * .004; if (on && s < 0) s = y; if (!on && s >= 0) { if (y - s > 1) rows.push([s, y]); s = -1; } }
  if (!rows.length) return [];
  const gaps = rows.slice(1).map((r, i) => r[0] - rows[i][1]), usual = median(gaps) || 1, out = [rows[0].slice()];
  rows.slice(1).forEach((r, i) => { const last = out[out.length - 1]; if (gaps[i] <= Math.max(usual * 1.55, 2) && r[1] - last[0] < h * .34) last[1] = r[1]; else out.push(r.slice()); });
  return out.filter(b => b[1] - b[0] > h * .008).map(([a, b]) => {
    let l = x1, r = x0; for (let y = a; y < b; y++) for (let x = x0; x < x1; x++) if (data[y * w + x] < 140) { if (x < l) l = x; if (x > r) r = x; }
    return { x: Math.max(0, l / w - .012), y: Math.max(0, a / h - .006), w: Math.min(1, (r - l) / w + .024), h: (b - a) / h + .012 }; }).filter(b => b.w > .06);
};

/* ---------- Words worth remembering, and the quick check made from them ---------- */
const STOP = new Set(('about above after again against almost along already also although always among another answer answers around because become becomes been before being below between both called cannot could different does doing done down during each either enough even every example examples exercise activity figure first following follow found from further given gives giving have having here however into itself just know known large like made make makes making many might more most much must need never number often only other others page part people questions question read same second section several shall should show shown shows since small some something still such table take taken than that their them then there these they thing things this those though three through together under unit until upon used useful uses using usually very want well were what when where whether which while will with within without words word would write your yours yourself partner group groups teacher student students sentence sentences').split(' '));
const wordsOf = t => String(t).toLowerCase().match(/[\p{L}][\p{L}'’]*/gu) || [];
const stem = w => w.replace(/(ies)$/, 'y').replace(/(ing|ed|es|s)$/, '');
const keyWords = (texts, max = 40) => {
  const n = new Map(); texts.forEach(t => wordsOf(t).forEach(w => { if (w.length > 4 && !STOP.has(w)) { const k = stem(w), e = n.get(k) || { word: w, n: 0 }; e.n++; n.set(k, e); } }));
  return [...n.values()].filter(e => e.word.length > 4).sort((a, b) => b.n * Math.sqrt(b.word.length) - a.n * Math.sqrt(a.word.length)).slice(0, max);
};
const sentences = t => (String(t).match(/(?:\d\.\d|\b(?:e\.g|i\.e|etc|vs|Dr|Mr|Mrs|Fig|fig|No)\.|[^.!?።\n])+(?:[.!?።]+["”’)]*|\n|$)/g) || []).map(s => s.trim()).filter(Boolean);
/* The one sentence of a paragraph that carries its point, or -1. A definition or a "therefore" counts most, then the topic's own key words. */
const SAYS = /\b(is|are) (called|known as|defined as|said to be)\b|\b(means|refers to|consists? of|is made (up )?of|depends? on|results? in|leads? to)\b|\bis (the|a|an) (process|study|science|branch|measure|amount|rate|ability|force|unit|type|kind|place|way)\b|\b(therefore|as a result|in other words|this is why|in short|the main|most important|states that)\b|ይባላል|ማለት ነው|jedhama/i;
const ASKS = /^\W*(\(?[a-z0-9]{1,2}[.)]\s*)?(activity|exercise|look|discuss|write|answer|read|complete|listen|choose|match|fill|work|copy|find|give|list|describe|explain|make|use|try|draw|calculate|compare|identify|state|name|study|form|share|tell|construct|decide|in pairs|in groups?|with your)\b(?!\s+(is|are|was|were|can|may|means|of|has|have|depends|and energy)\b)/i;   // "Work is done when …" is a statement, not a task
const mainPoint = (text, keys) => {
  const ss = sentences(text), at = new Map(keys.map((k, i) => [stem(k.word), 1 - i / (keys.length + 4)])); let best = -1, top = 0;
  ss.forEach((t, i) => { const ws = wordsOf(t); if (ws.length < 6 || ws.length > 42 || /\?$/.test(t) || ASKS.test(t) || LEADERS.test(t) || /_{3,}/.test(t)) return;
    const hits = [...new Set(ws.map(stem))].reduce((a, k) => a + (at.get(k) || 0), 0);
    const score = (SAYS.test(t) ? 2.4 : 0) + Math.min(3, hits) + (i === 0 ? .7 : 0) + (ws.length > 32 ? -.6 : 0); if (score > top) { top = score; best = i; } });
  return top >= 2 ? { i: best, text: ss[best], score: top } : null;
};
/* A main point with its key word taken out, to be told back from memory. Made from the book's own words, so it works with no internet. */
const blank = (text, keys) => {
  for (const k of keys) { const w = wordsOf(text).find(x => x.length > 4 && stem(x) === stem(k.word)); if (!w) continue;
    const at = text.toLowerCase().search(new RegExp('(?<!\\p{L})' + w.replace(/[^\p{L}]/gu, '.') + '(?!\\p{L})', 'u')); if (at < 3) continue;
    return { before: text.slice(0, at), word: text.slice(at, at + w.length), after: text.slice(at + w.length) }; }
  return null;
};
const TASK = /^\W*(activity|exercise|review (questions|exercise)|self[- ]?test|check ?point|experiment|project work|think[- ]pair|ተግባር|መልመጃ|gilgaala|shaakala)\b/i;
// "Look at Figure 2.1. The rope pulls the cart." points at a picture and goes on with the story
const points = text => /^\W*(look|see|study|observe|notice)\b/i.test(text) && refsOf(text).length > 0 && !/\?/.test(text) && (s => s.length > 1 && !s.slice(1).some(x => ASKS.test(x)))(sentences(text));
const isTask = text => TASK.test(text) || (ASKS.test(text) && !points(text));
/* Marks the fonts of a book cannot say in letters: a formula, or a drawing font. Such a piece is shown as it is printed. */
const unreadable = text => { const c = text.replace(/\s/g, ''); if (!c) return true; const odd = (c.match(/[\ue000-\uf8ff\ufffd\u0000-\u001f]/g) || []).length, l = letters(c);
  return (odd > 3 && odd / c.length > .05) || (/[=+×÷√∫∑±≤≥]/.test(c) && l / c.length < .62) || l / c.length < .3; };
// "Example", "Note", "Column A": a heading inside a topic, never the start of a new one
const minor = head => /^\W*(worked )?(examples?|notes?|solutions?|column [a-z]|remember|hints?|key ?(words|terms|points))\b[\s\d.:]*($|·)/i.test(head);
const clean = t => t.replace(/[\ue000-\uf8ff\ufffdʯ§\u0000-\u0008\u000b-\u001f\u007f-\u009f]/g, ' ').replace(/[ \t]+/g, ' ').replace(/^ | $/gm, '').trim();

/* The lab that goes with what was just read: its title must share a word the section keeps using. */
const SAME = { mathematics: 'math', physics: 'physics', chemistry: 'chemistry', biology: 'biology' };
const PLAIN = new Set('builder bench explorer inside virtual kit basic basics working change changes simple function functions energy'.split(' ').map(stem));
const labFor = (sims, subject, texts) => {
  const subj = SAME[subject]; if (!subj && !['general-science', 'all'].includes(subject)) return null;
  const n = {}; wordsOf(texts.join(' ')).forEach(w => { const k = stem(w); n[k] = (n[k] || 0) + 1; });
  const best = sims.filter(s => !subj || s.subject === subj).map(s => {
    const own = [...new Set(wordsOf(s.title).filter(w => w.length > 4 && !STOP.has(w)).map(stem))].filter(k => !PLAIN.has(k)), more = [...new Set(wordsOf(s.blurb).filter(w => w.length > 5 && !STOP.has(w)).map(stem))].filter(k => !own.includes(k));
    const hit = own.reduce((a, k) => a + Math.min(4, n[k] || 0), 0); return { s, score: hit < 2 ? 0 : hit * 2 + more.filter(k => n[k]).length };
  }).sort((a, b) => b.score - a.score)[0];
  return best && best.score >= 5 ? best.s : null;
};
const minutes = words => Math.max(1, Math.round(words / 130));   // an unhurried pace for reading in a second language

S.readerCore = { analyse, bands, mainPoint, blank, isTask, minor, unreadable, clean, keyWords, labFor, refsOf, figKey, sentences, minutes, union, overlapX, overlapY, order };
})();
