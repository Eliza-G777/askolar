/* Askolar inside the live room (Askolar 3.2, stage 3): "Show to class", the shared whiteboard, and low-bandwidth mode.
   STEM.studioRoom.mount(box, { lid, host, slides, title }) is drawn by classroom-ui.js under the video while a class is live.
   One private channel per class ("class:<lecture id>"): only people who may be in that class can join it and only the teacher sends (database rules).
   The teacher's page repeats the whole state every few seconds, so a student who comes late catches up. Students only read.
   Low bandwidth: the video is turned off (audio only) and the teacher's slides, lab or whiteboard stay in step. */
(() => {
// a page opened inside the class frame shows only the lab or quiz, without the menus
if (window.top !== window.self && /[?&]embed=1/.test(location.search)) document.documentElement.classList.add('embedded');

const ui = STEM.ui, { E } = ui, store = () => STEM.store, ico = STEM.ico, safe = STEM.ds.safe;
const COLORS = ['#111827', '#dc2626', '#2563eb', '#16a34a', '#d97706'];
const W = 800, H = 450, BOARD_MAX = 100000;
let room = null;           // the room that is open: one at a time

const slidesOf = t => String(t || '').split(/\n\s*---+\s*\n/).map(s => s.trim()).filter(Boolean);
const frameSrc = r => location.pathname + '?embed=1#' + r;

/* ---------- Drawing the whiteboard ---------- */
const drawOp = (g, o) => { g.lineCap = g.lineJoin = 'round'; g.strokeStyle = g.fillStyle = o.c || '#111827'; g.lineWidth = o.w || 3;
  if (o.k === 'pen' && o.p && o.p.length) { g.beginPath(); g.moveTo(o.p[0][0], o.p[0][1]); o.p.slice(1).forEach(p => g.lineTo(p[0], p[1])); if (o.p.length === 1) g.lineTo(o.p[0][0] + .1, o.p[0][1]); g.stroke(); }
  else if (o.k === 'line') { g.beginPath(); g.moveTo(o.a[0], o.a[1]); g.lineTo(o.b[0], o.b[1]); g.stroke(); }
  else if (o.k === 'rect') g.strokeRect(o.a[0], o.a[1], o.b[0] - o.a[0], o.b[1] - o.a[1]);
  else if (o.k === 'ell') { g.beginPath(); g.ellipse((o.a[0] + o.b[0]) / 2, (o.a[1] + o.b[1]) / 2, Math.abs(o.b[0] - o.a[0]) / 2, Math.abs(o.b[1] - o.a[1]) / 2, 0, 0, 7); g.stroke(); }
  else if (o.k === 'text') { g.font = '600 ' + (o.z || 28) + 'px system-ui, sans-serif'; g.textBaseline = 'top'; String(o.s || '').split('\n').forEach((ln, i) => g.fillText(ln, o.a[0], o.a[1] + i * (o.z || 28) * 1.25)); } };
const paint = (cv, ops, extra) => { const g = cv.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, W, H); (ops || []).forEach(o => drawOp(g, o)); if (extra) drawOp(g, extra); };
const clean = o => { if (!o || typeof o !== 'object') return null; const num = n => Number.isFinite(+n) ? Math.max(-50, Math.min(W + 50, +n)) : 0, pt = p => [num(p && p[0]), num(p && p[1])];
  const c = COLORS.includes(o.c) ? o.c : COLORS[0], w = Math.max(1, Math.min(12, +o.w || 3));
  if (o.k === 'pen') return { k: 'pen', c, w, p: (o.p || []).slice(0, 2000).map(pt) };
  if (['line', 'rect', 'ell'].includes(o.k)) return { k: o.k, c, w, a: pt(o.a), b: pt(o.b) };
  if (o.k === 'text') return { k: 'text', c, a: pt(o.a), s: String(o.s || '').slice(0, 300), z: Math.max(12, Math.min(72, +o.z || 28)) };
  return null; };

/* ---------- The room ---------- */
const mount = (box, o) => {
  if (!box) return; if (room) room.close();
  const { lid, host } = o, deckOf = () => slidesOf(o.slides), d = store().mode === 'demo';
  const S = { show: null, slide: 0, board: [], low: false, follow: true, mine: 0, sid: '' };
  const tabs = [['show', 'On screen', 'image'], ['board', 'Whiteboard', 'pen']];
  box.innerHTML = `<section class="lhcard stroomc" aria-label="In the class"><div class="row between"><h3>${ico('layers')} In the class</h3>
      <div class="row tight"><label class="check stlow"><input type="checkbox" class="lowb"> Audio and slides only <small class="muted">(for slow internet)</small></label>
      ${host ? `<button type="button" class="btn ghost sm strec">${ico('video')} Record this class</button>` : ''}</div></div>
    <div class="lhstabs stabs" role="tablist">${tabs.map(([k, t, ic], i) => `<button type="button" role="tab" data-k="${k}" aria-selected="${i === 0}" class="${i === 0 ? 'on' : ''}">${ico(ic)} ${t}</button>`).join('')}</div>
    <p class="note stfollow" hidden aria-live="polite"></p>
    <div class="stpane" data-k="show">${host ? `<div class="row stpick"><button type="button" class="btn y sm stshow">${ico('eye')} Show to class</button><button type="button" class="btn ghost sm stnone">Stop showing</button></div>` : ''}
      <div class="stscreen"><p class="muted">${host ? 'Choose a lab, a quiz or your slides, then press Show to class.' : 'The teacher has not shown anything yet.'}</p></div></div>
    <div class="stpane" data-k="board" hidden>${host ? `<div class="row tight stbar" role="toolbar" aria-label="Whiteboard tools">
        ${[['pen', 'Pen', 'pen'], ['line', 'Line', 'minus'], ['rect', 'Box', 'grid'], ['ell', 'Circle', 'globe'], ['text', 'Text', 'file']].map(([k, t]) => `<button type="button" class="btn ghost sm tool ${k === 'pen' ? 'on' : ''}" data-t="${k}" aria-pressed="${k === 'pen'}">${t}</button>`).join('')}
        <span class="stcol">${COLORS.map((c, i) => `<button type="button" class="swatch ${i ? '' : 'on'}" data-c="${c}" style="background:${c}" aria-label="Colour ${i + 1}"></button>`).join('')}</span>
        <button type="button" class="btn ghost sm stundo">Undo</button><button type="button" class="btn ghost sm stclear">Clear</button></div>` : ''}
      <canvas class="stboard" width="${W}" height="${H}" role="img" aria-label="Shared whiteboard"></canvas></div>
    <p class="note">${ico('shield')} ${host ? 'Only people in this class see what you show and draw. The whiteboard is saved to the lecture when you end the class.' : 'Only this class sees this. You can look around freely, and come back to the teacher at any time.'}</p></section>`;
  const q = s => box.querySelector(s), cv = q('.stboard'), screen = q('.stscreen'), fol = q('.stfollow');
  const openTab = k => { box.querySelectorAll('.stabs button').forEach(b => { const on = b.dataset.k === k; b.classList.toggle('on', on); b.setAttribute('aria-selected', on); }); box.querySelectorAll('.stpane').forEach(p => { p.hidden = p.dataset.k !== k; }); };
  box.querySelectorAll('.stabs button').forEach(b => b.onclick = () => openTab(b.dataset.k));

  /* channel */
  const ch = store().classChannel(lid, host, m => { if (!host) receive(m); });
  const say = m => { if (host) ch.send(m); };
  const state = () => { const s = { t: 'state', sid: S.sid, show: S.show, slide: S.slide, low: S.low }; if (JSON.stringify(S.board).length <= BOARD_MAX) s.board = S.board; return s; };
  const beat = host ? setInterval(() => say(state()), 3000) : null;

  /* what is on the screen */
  const labTitle = id => ((STEM.state.labs || []).find(l => l.id === id) || {}).title || id;
  const drawShow = () => { const sh = S.show, i = Math.min(S.slide, Math.max(0, (sh && sh.slides ? sh.slides.length : 1) - 1));
    if (!sh) { screen.innerHTML = `<p class="muted">${host ? 'Choose a lab, a quiz or your slides, then press Show to class.' : 'The teacher has not shown anything yet.'}</p>`; return; }
    if (sh.kind === 'deck') {
      const mine = S.follow || host ? i : Math.min(S.mine, sh.slides.length - 1);
      screen.innerHTML = `<h4>${E(sh.title || 'Slides')}</h4><div class="lhmd stslide" tabindex="0" aria-live="polite">${ui.richText(sh.slides[mine] || '')}</div>
        <div class="lhdeckbar"><button type="button" class="btn ghost sm stp" aria-label="Previous slide" ${mine <= 0 ? 'disabled' : ''}>←</button><span class="sno">${mine + 1} / ${sh.slides.length}</span><button type="button" class="btn ghost sm stn" aria-label="Next slide" ${mine >= sh.slides.length - 1 ? 'disabled' : ''}>→</button></div>`;
      const go = n => { n = Math.max(0, Math.min(sh.slides.length - 1, n)); if (host) { S.slide = n; say({ t: 'slide', n }); } else { S.follow = false; S.mine = n; fol.hidden = false; fol.innerHTML = 'You are looking around. <button type="button" class="linkbtn stback">Go back to the teacher</button>'; } drawShow(); wireBack(); };
      screen.querySelector('.stp').onclick = () => go(mine - 1); screen.querySelector('.stn').onclick = () => go(mine + 1);
    } else { screen.innerHTML = `<div class="row between"><h4>${E(sh.title || 'On screen')}</h4><a class="btn ghost sm" target="_blank" rel="noopener" href="${E(frameSrc(sh.ref))}">Open in a new window</a></div><iframe class="stframe" title="${E(sh.title || 'Shown by the teacher')}" src="${E(frameSrc(sh.ref))}" referrerpolicy="no-referrer"></iframe>`; } };
  const wireBack = () => { const b = box.querySelector('.stback'); if (b) b.onclick = () => { S.follow = true; fol.hidden = true; drawShow(); }; };
  const setShow = (show, announce) => { S.show = show; S.sid = show ? show.sid : ''; S.slide = 0; S.mine = 0; drawShow(); if (!host) { fol.hidden = true; S.follow = true; if (show && announce) { openTab('show'); ui.toast('The teacher is showing: ' + (show.title || 'something')); } } };
  const receive = m => { if (!m || typeof m !== 'object') return;
    if (m.t === 'state') { if ((m.sid || '') !== S.sid) { const sh = m.show && ['deck', 'lab', 'exam', 'lecture', 'course'].includes(m.show.kind) ? cleanShow(m.show) : null; if (S.follow) { setShow(sh, true); S.slide = +m.slide || 0; drawShow(); } else { fol.hidden = false; fol.innerHTML = 'The teacher is now showing ' + E(sh ? sh.title : 'nothing') + '. <button type="button" class="linkbtn stback">Follow</button>'; wireBack(); S.pending = sh; S.pendingSlide = +m.slide || 0; } }
      else if (S.follow && (+m.slide || 0) !== S.slide) { S.slide = +m.slide || 0; drawShow(); }
      if (Array.isArray(m.board) && m.board.length !== S.board.length) { S.board = m.board.map(clean).filter(Boolean); paint(cv, S.board); }
      if (!!m.low !== S.low) { S.low = !!m.low; if (S.low) lowMode(true, true); } }
    else if (m.t === 'show') { const sh = cleanShow(m.show); if (S.follow) setShow(sh, true); else { fol.hidden = false; fol.innerHTML = 'The teacher is now showing ' + E(sh ? sh.title : 'nothing') + '. <button type="button" class="linkbtn stback">Follow</button>'; wireBack(); S.pending = sh; } }
    else if (m.t === 'slide') { S.slide = +m.n || 0; if (S.follow) drawShow(); }
    else if (m.t === 'op') { const op = clean(m.op); if (op) { S.board.push(op); paint(cv, S.board); } }
    else if (m.t === 'undo') { S.board.pop(); paint(cv, S.board); }
    else if (m.t === 'clear') { S.board = []; paint(cv, S.board); }
    else if (m.t === 'low') { if (m.on) lowMode(true, true); } };
  const cleanShow = s => { if (!s) return null; const sid = String(s.sid || '').slice(0, 60), title = String(s.title || '').slice(0, 160);
    if (s.kind === 'deck') return { kind: 'deck', sid, title, slides: (Array.isArray(s.slides) ? s.slides : []).slice(0, 200).map(x => String(x).slice(0, 4000)) };
    const ref = String(s.ref || ''); return /^(?:[a-z0-9][a-z0-9-]{1,60}|exam-[0-9a-f-]{36}|lesson-[0-9a-f-]{36}-[0-9a-f-]{36}|course-[0-9a-f-]{36})$/.test(ref) ? { kind: s.kind, sid, title, ref } : null; };
  const origFollow = () => { if (S.pending !== undefined) { setShow(S.pending, false); S.slide = S.pendingSlide || 0; drawShow(); S.pending = undefined; } };
  box.addEventListener('click', e => { if (e.target.classList && e.target.classList.contains('stback')) origFollow(); });

  /* low bandwidth: the video is turned off for this person; the shared picture stays */
  const lowMode = (on, quiet) => { box.querySelector('.lowb').checked = on; if (STEM.classroom && STEM.classroom.setLow) STEM.classroom.setLow(on); if (on) { openTab('show'); if (!quiet) ui.toast('Audio and slides only. The video is off.'); } };
  box.querySelector('.lowb').onchange = e => { lowMode(e.target.checked); if (host) { S.low = e.target.checked; say({ t: 'low', on: S.low }); } };

  /* the teacher's choices */
  if (host) {
    const sid = () => (crypto.randomUUID ? crypto.randomUUID() : String(Date.now()));
    const publish = sh => { S.show = sh; S.sid = sh ? sh.sid : ''; S.slide = 0; drawShow(); say({ t: 'show', show: sh }); say(state()); };
    q('.stnone').onclick = () => publish(null);
    q('.stshow').onclick = async () => {
      const labs = (STEM.state.labs || []).map(l => ({ kind: 'lab', ref: l.id, title: l.title })), exams = (await safe(() => store().listExams(), [])).map(e => ({ kind: 'exam', ref: 'exam-' + e.id, title: e.title })), items = await safe(() => store().lessonItems(lid), []);
      const mine = []; if (deckOf().length) mine.push({ kind: 'deck', title: 'My slides: ' + (o.title || 'this lecture') });
      items.filter(i => i.kind === 'lab' || i.kind === 'exam').forEach(i => mine.push({ kind: i.kind, ref: i.kind === 'exam' ? 'exam-' + i.ref : i.ref, title: i.title || i.ref }));
      const m = ui.modal(`<h3>Show to class</h3><p class="muted">Everyone in the class sees the same page. They can look around and come back to you.</p>
        <label>Search<input class="stq" type="search" placeholder="Search labs, simulations and quizzes" aria-label="Search"></label><ul class="stlist" aria-live="polite"></ul><div class="row end"><button type="button" class="btn ghost c">Close</button></div>`);
      const ul = m.el.querySelector('.stlist'), all = [...mine.map(x => ({ ...x, tag: 'In this lecture' })), ...exams.map(x => ({ ...x, tag: 'Quiz' })), ...labs.map(x => ({ ...x, tag: 'Lab or simulation' }))];
      const draw = () => { const t = m.el.querySelector('.stq').value.trim().toLowerCase(), rows = all.filter(x => !t || x.title.toLowerCase().includes(t)).slice(0, 60);
        ul.innerHTML = rows.length ? rows.map((x, i) => `<li><button type="button" class="btn ghost sm" data-i="${i}"><b>${E(x.title)}</b> <small class="muted">${E(x.tag)}</small></button></li>`).join('') : '<li class="muted">Nothing found.</li>';
        ul.querySelectorAll('button').forEach(b => b.onclick = () => { const x = rows[+b.dataset.i]; m.close(); publish(x.kind === 'deck' ? { kind: 'deck', sid: sid(), title: x.title, slides: deckOf() } : { kind: x.kind, sid: sid(), title: x.title, ref: x.ref }); openTab('show'); }); };
      m.el.querySelector('.stq').oninput = draw; m.el.querySelector('.c').onclick = () => m.close(); draw();
    };
    if (deckOf().length) { S.show = { kind: 'deck', sid: sid(), title: 'My slides: ' + (o.title || 'this lecture'), slides: deckOf() }; S.sid = S.show.sid; }
    // the whiteboard
    let tool = 'pen', col = COLORS[0], drawing = null; const pos = e => { const r = cv.getBoundingClientRect(); return [Math.round((e.clientX - r.left) * W / r.width), Math.round((e.clientY - r.top) * H / r.height)]; };
    box.querySelectorAll('.tool').forEach(b => b.onclick = () => { tool = b.dataset.t; box.querySelectorAll('.tool').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-pressed', x === b); }); });
    box.querySelectorAll('.swatch').forEach(b => b.onclick = () => { col = b.dataset.c; box.querySelectorAll('.swatch').forEach(x => x.classList.toggle('on', x === b)); });
    const add = op => { op = clean(op); if (!op) return; S.board.push(op); say({ t: 'op', op }); paint(cv, S.board); };
    cv.style.touchAction = 'none';
    cv.onpointerdown = e => { e.preventDefault(); const p = pos(e);
      if (tool === 'text') { const s = window.prompt('Write on the whiteboard'); if (s) add({ k: 'text', c: col, a: p, s }); return; }
      cv.setPointerCapture(e.pointerId); drawing = tool === 'pen' ? { k: 'pen', c: col, w: 3, p: [p] } : { k: tool, c: col, w: 3, a: p, b: p }; };
    cv.onpointermove = e => { if (!drawing) return; const p = pos(e); if (drawing.k === 'pen') drawing.p.push(p); else drawing.b = p; paint(cv, S.board, drawing); };
    cv.onpointerup = cv.onpointercancel = e => { if (!drawing) return; const p = pos(e); if (drawing.k !== 'pen') drawing.b = p; const op = drawing; drawing = null; add(op); };
    q('.stundo').onclick = () => { S.board.pop(); say({ t: 'undo' }); paint(cv, S.board); };
    q('.stclear').onclick = async () => { if (!S.board.length || await ui.confirm('Clear the whiteboard for everyone?', 'Clear', true)) { S.board = []; say({ t: 'clear' }); paint(cv, S.board); } };
    q('.strec').onclick = () => STEM.recorder ? STEM.recorder.start({ lessonId: lid, title: (o.title || 'Class') + ' (class)', kinds: [['class', 'Class recording: only this course\'s students and parents, for 30 days'], ['solo', 'A lesson I recorded alone: I can publish it']], onsaved: () => ui.toast('Saved. It is under "Recordings and files" of this lecture.') }) : 0;
    setTimeout(() => say(state()), 800);
  }
  paint(cv, S.board); drawShow();
  room = { close() { clearInterval(beat); ch.close(); room = null; }, async save() { if (host && S.board.length) await store().saveBoard(lid, S.board); } };
  const chk = setInterval(() => { if (!document.body.contains(box)) { clearInterval(chk); if (room && !document.body.contains(box)) room.close(); } }, 3000);
};

STEM.studioRoom = { mount, save: async () => { if (room) await safe(() => room.save(), null); }, close: () => room && room.close(), paint, slidesOf };
})();
