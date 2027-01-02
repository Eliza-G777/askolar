/* Lab kit: shared parts for the bigger labs and the project studios.
   - views: two-view switch (e.g. Lab view / Molecule view)
   - logger: data table with Record, Download CSV, Copy and Clear
   - missions: three challenges that tick themselves when reached
   - warn: a warning badge
   - plot: a small live graph on a canvas
   - projects: Save / Open / Share a student project (studios) */
(() => {
const E = STEM.escapeHTML, $ = STEM.$;
const K = STEM.kit = {};

// Maths text: clean formulas from numbers. A zero term is left out, a coefficient of 1 is not written, and a minus is a real minus sign.
// poly([-1, 0, 3, 0]) is "−x³ + 3x"; poly([0, 0, 0, 0]) is "0". The labs add "f(x) = " themselves, so every lab words its formulas alike.
const SUP = { 2: '²', 3: '³', 4: '⁴', 5: '⁵', 6: '⁶', 7: '⁷', 8: '⁸', 9: '⁹' };
const abs2 = v => String(Math.round(Math.abs(v) * 100) / 100);
K.coef = v => Math.abs(Math.abs(v) - 1) < 0.005 ? '' : abs2(v);
K.sum = parts => { const live = parts.filter(([v]) => Math.abs(v) >= 0.005); return live.length ? live.map(([v, t], i) => (v < 0 ? (i ? ' − ' : '−') : (i ? ' + ' : '')) + t).join('') : '0'; };
K.poly = (cs, x = 'x') => K.sum(cs.map((c, i) => { const n = cs.length - 1 - i; return [c, n === 0 ? abs2(c) : K.coef(c) + x + (n === 1 ? '' : SUP[n] || '^' + n)]; }));
K.arg = (b, x = 'x') => (b < 0 ? '−' : '') + K.coef(b) + x;   // "2x", "−x", "0.5x" for the inside of sin( ), e^( )
K.shift = (x, b) => Math.abs(b) < 0.005 ? x : b < 0 ? `${x} + ${abs2(b)}` : `${x} − ${abs2(b)}`;  // x − b, written as x + |b| when b is negative

K.views = (el, names, onChange) => {
  const box = $('.kviews', el);
  box.innerHTML = names.map((n, i) => `<button type="button" role="tab" aria-selected="${!i}" class="${i ? '' : 'on'}" data-v="${i}">${E(n)}</button>`).join('');
  let cur = 0;
  box.querySelectorAll('button').forEach(b => b.onclick = () => { cur = +b.dataset.v; box.querySelectorAll('button').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-selected', x === b); }); onChange && onChange(cur); });
  return { get: () => cur };
};

K.logger = (el, cols, { name = 'lab-data', max = 200 } = {}) => {
  const box = $('.klog', el), rows = [];
  const draw = () => {
    box.innerHTML = `<div class="klhead"><b>Data log</b><span class="note">${rows.length} row${rows.length === 1 ? '' : 's'}</span><span class="row tight"><button type="button" class="btn ghost sm kcsv"${rows.length ? '' : ' disabled'}>Download CSV</button><button type="button" class="btn ghost sm kcopy"${rows.length ? '' : ' disabled'}>Copy</button><button type="button" class="btn ghost sm kclr"${rows.length ? '' : ' disabled'}>Clear</button></span></div>
      <div class="scroll"><table class="ktable"><thead><tr><th>#</th>${cols.map(c => `<th>${E(c)}</th>`).join('')}</tr></thead><tbody>${rows.length ? rows.map((r, i) => `<tr><td>${i + 1}</td>${r.map(v => `<td>${E(v)}</td>`).join('')}</tr>`).join('') : `<tr><td colspan="${cols.length + 1}" class="empty">Nothing recorded yet.</td></tr>`}</tbody></table></div>`;
    const csv = () => [['#', ...cols], ...rows.map((r, i) => [i + 1, ...r])].map(r => r.map(v => /[",\n]/.test(String(v)) ? `"${String(v).replace(/"/g, '""')}"` : v).join(',')).join('\n');
    $('.kcsv', box).onclick = () => STEM.ui.download(`${name}.csv`, csv(), 'text/csv');
    $('.kcopy', box).onclick = () => STEM.ui.copy(csv().replace(/,/g, '\t'));
    $('.kclr', box).onclick = () => { rows.length = 0; draw(); };
  };
  draw();
  box.__log = { cols, rows, name };
  return { add: r => { rows.push(r); if (rows.length > max) rows.shift(); draw(); const s = $('.scroll', box); s.scrollTop = s.scrollHeight; }, rows, get length() { return rows.length; } };
};

K.missions = (el, list, labId) => {
  // a lab without a place for its missions gets one under its picture and controls
  if (!$('.kmis', el)) { const at = document.createElement('div'); at.className = 'kbottom'; at.style.gridTemplateColumns = 'minmax(0,1fr)'; at.innerHTML = '<div class="kmis"></div>'; el.append(at); }
  const box = $('.kmis', el), done = new Set();
  if (labId) (STEM.MISSIONS = STEM.MISSIONS || {})[labId] = list.map(m => ({ id: m.id, title: m.title }));
  const draw = () => { box.innerHTML = `<div class="kmhead"><b>Missions</b><span class="note">${done.size} of ${list.length} done</span></div><ol>${list.map(m => `<li class="${done.has(m.id) ? 'done' : ''}"><span class="mk" aria-hidden="true">${done.has(m.id) ? '✓' : ''}</span><div><b>${E(m.title)}</b>${m.hint ? `<small>${E(m.hint)}</small>` : ''}</div></li>`).join('')}</ol>`; };
  draw();
  // the example a lab opens with earns nothing: missions count from the student's first touch
  let used = false; const first = () => { used = true; }; ['pointerdown', 'click', 'input', 'change', 'keydown'].forEach(k => el.addEventListener(k, first, { capture: true, once: true }));
  return { check(state) { if (!used) return; let changed = false; list.forEach(m => { if (!done.has(m.id)) { let ok = false; try { ok = m.check(state); } catch (e) {} if (ok) { done.add(m.id); changed = true; STEM.ui && STEM.ui.toast && STEM.ui.toast(`Mission complete: ${m.title}`); if (STEM.sound) STEM.sound.play('ding'); if (labId && STEM.challenges) STEM.challenges.onMission(labId, m.id); } } }); if (changed) { draw(); if (labId) STEM.markTried(labId); } }, done };
};

K.warn = (el, text) => { const w = $('.kwarn', el); if (!w) return; if (text) { w.hidden = false; if (w.__t !== text) { w.innerHTML = text; w.__t = text; } } else { w.hidden = true; w.__t = ''; } };

// Small graph: series = [{ pts:[[x,y]...], color, width, dash }], marks = [{x,y,color,label}]
K.plot = (c, x0, y0, w, h, { xr, yr, xl = '', yl = '', series = [], marks = [], grid = true, xticks = 5, yticks = 4, vline }) => {
  const T = STEM.T, X = v => x0 + (v - xr[0]) / (xr[1] - xr[0]) * w, Y = v => y0 + h - (v - yr[0]) / (yr[1] - yr[0]) * h;
  c.save(); c.fillStyle = T.bg; c.fillRect(x0, y0, w, h);
  c.strokeStyle = T.mut; c.globalAlpha = .25; c.lineWidth = 1;
  if (grid) { for (let i = 0; i <= xticks; i++) { const xv = x0 + w * i / xticks; c.beginPath(); c.moveTo(xv, y0); c.lineTo(xv, y0 + h); c.stroke(); } for (let i = 0; i <= yticks; i++) { const yv = y0 + h * i / yticks; c.beginPath(); c.moveTo(x0, yv); c.lineTo(x0 + w, yv); c.stroke(); } }
  c.globalAlpha = 1; c.strokeStyle = T.mut; c.strokeRect(x0, y0, w, h);
  c.fillStyle = T.mut; c.font = '10.5px system-ui,sans-serif'; c.textAlign = 'center';
  for (let i = 0; i <= xticks; i++) { const v = xr[0] + (xr[1] - xr[0]) * i / xticks; c.fillText(+v.toFixed(Math.abs(xr[1] - xr[0]) < 10 ? 1 : 0), x0 + w * i / xticks, y0 + h + 13); }
  c.textAlign = 'right'; for (let i = 0; i <= yticks; i++) { const v = yr[0] + (yr[1] - yr[0]) * i / yticks; c.fillText(+v.toFixed(Math.abs(yr[1] - yr[0]) < 10 ? 1 : 0), x0 - 4, y0 + h - h * i / yticks + 3); }
  c.textAlign = 'center'; c.fillText(xl, x0 + w / 2, y0 + h + 26);
  c.save(); c.translate(x0 - 30, y0 + h / 2); c.rotate(-Math.PI / 2); c.fillText(yl, 0, 0); c.restore();
  c.beginPath(); c.rect(x0, y0, w, h); c.clip();
  if (vline != null) { c.strokeStyle = T.ink; c.globalAlpha = .4; c.setLineDash([3, 3]); c.beginPath(); c.moveTo(X(vline), y0); c.lineTo(X(vline), y0 + h); c.stroke(); c.setLineDash([]); c.globalAlpha = 1; }
  series.forEach(s => { if (!s.pts.length) return; c.strokeStyle = s.color; c.lineWidth = s.width || 2; c.setLineDash(s.dash || []); c.beginPath(); let pen = false; s.pts.forEach(([a, b]) => { if (!isFinite(b)) { pen = false; return; } pen ? c.lineTo(X(a), Y(b)) : c.moveTo(X(a), Y(b)); pen = true; }); c.stroke(); c.setLineDash([]); });
  marks.forEach(m => { c.fillStyle = m.color; c.beginPath(); c.arc(X(m.x), Y(m.y), m.r || 4, 0, 7); c.fill(); if (m.label) { c.fillStyle = T.ink; c.textAlign = 'left'; c.fillText(m.label, X(m.x) + 6, Y(m.y) - 6); } });
  c.restore();
  return { X, Y };
};

/* Taking hold of the thing itself. A lab names what can be moved once, and says every frame where it is:
     const hand = K.grab(canvas, { bob: { move: (x, y) => …, down: () => …, up: () => … } });
     in frame(): hand.at('bob', x, y, radius); … hand.draw(c);
   A move goes through the lab's own slider (K.put), so readouts, the notebook and the keyboard stay in step.
   A touch that misses every handle still scrolls the page. '*' answers a tap anywhere else.
   For a picture in 3D: pick(x, y) names the handle under a point when no circle is there, and turn { down, move, up(cancelled) } gets every
   other drag (up and down still scrolls the page on a phone). A handle given a radius below 0 is only found by pick. */
K.put = (el, cls, v) => { const i = $('.' + cls, el), was = i.value; i.value = v; if (i.value !== was) i.dispatchEvent(new Event('input', { bubbles: true })); return +i.value; };
K.calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
document.head.insertAdjacentHTML('beforeend', '<style>.grabtip{position:absolute;left:0;top:0;z-index:2;pointer-events:none;padding:7px 11px;border-radius:9px;background:#14233a;color:#fff;font-weight:600;font-size:var(--text);line-height:1.2;white-space:nowrap;box-shadow:0 2px 8px rgba(10,20,40,.25)}</style>');
// a lab filling a phone's screen: the view buttons keep clear of the sound button, and a message comes at the top, not over the controls in use
document.head.insertAdjacentHTML('beforeend', '<style>@media(max-width:760px){.staged .fstage:not(.fig)>.kviews{margin-inline-end:56px}.staged .kviews button{font-size:var(--text);padding:7px 8px}body.labfocus .toast{top:calc(64px + env(safe-area-inset-top));bottom:auto!important}body.labfocus .toast:not(.on){transform:translate(-50%,-260px)}}</style>');
K.grab = (cv, can, tip = 'Drag this') => {
  const at = {}; let held = null, over = null, used = false, off = [0, 0], t = 0, put = '', half = 62;
  const note = document.createElement('span'); note.className = 'grabtip'; note.setAttribute('aria-hidden', 'true'); note.textContent = tip; note.hidden = true; cv.after(note);
  cv.style.touchAction = 'pan-y';
  const where = e => { const r = cv.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
  const inZone = (x, y) => { const k = Object.keys(at).find(k => { const q = at[k].zone; return q && x >= q[0] && x <= q[2] && y >= q[1] && y <= q[3]; }); return k ? [k, 0, true] : null; };
  const hit = (x, y, wide) => Object.keys(at).reduce((best, k) => { const p = at[k], d = Math.hypot(x - p.x, y - p.y); return p.r >= 0 && d <= Math.max(p.r + 6, wide ? 30 : 16) && (!best || d < best[1]) ? [k, d] : best; }, null) || inZone(x, y);
  const done = () => { used = true; note.remove(); };
  const seen = (x, y) => { const k = can.pick && can.pick(x, y); return k && can[k] ? [k, 0, true] : can.turn ? ['turn', 0, true] : null; };
  cv.addEventListener('touchstart', e => { if (e.touches.length === 1 && (held ? held !== 'turn' : hit(...where(e.touches[0]), true))) e.preventDefault(); }, { passive: false });
  cv.addEventListener('pointerdown', e => {
    const [x, y] = where(e), h = held ? null : hit(x, y, e.pointerType !== 'mouse') || seen(x, y); if (!h) return;
    held = h[0]; const turn = held === 'turn', p = at[held] || { x, y }, c = can[held]; if (!turn) done(); off = h[2] ? [0, 0] : [p.x - x, p.y - y];
    try { cv.setPointerCapture(e.pointerId); } catch (err) {}
    cv.style.cursor = 'grabbing'; if (!turn && e.pointerType === 'touch' && navigator.vibrate) navigator.vibrate(8);
    if (c.down) c.down(...(h[2] && !p.zone ? [x, y] : [p.x, p.y])); if (c.move) c.move(x + off[0], y + off[1]);
  });
  cv.addEventListener('pointermove', e => { const [x, y] = where(e); if (held) { const c = can[held]; if (c.move) c.move(x + off[0], y + off[1]); return; } const h = hit(x, y, false); over = h && h[0]; cv.style.cursor = over ? 'grab' : can['*'] ? 'pointer' : ''; });
  let ended = 0;
  const drop = e => { if (!held) return; const c = can[held]; held = null; ended = performance.now(); cv.style.cursor = over ? 'grab' : ''; if (c.up) c.up(e.type === 'pointercancel'); };
  ['pointerup', 'pointercancel', 'lostpointercapture'].forEach(n => cv.addEventListener(n, drop));
  if (can['*']) cv.addEventListener('click', e => { if (performance.now() - ended < 250) return; done(); can['*'](...where(e)); });
  cv.__hand = at;   // where everything is (the tests take hold of it too)
  return {
    get held() { return held; },
    get over() { return over; },
    at(k, x, y, r = 12, quiet = false, zone = null) { at[k] = { x, y, r, quiet, zone }; },   // zone [x0, y0, x1, y1]: touching anywhere in it brings the handle there   // quiet: no ring (the lab lights it up itself)
    off(k) { delete at[k]; if (over === k) over = null; },
    // a ring round what can be moved: until it has been moved once, then while the pointer is on it
    draw(c, tx, ty) {
      if (!cv.closest('.labpaused')) t += .016;   // Pause holds the ring still too
      for (const k in at) {
        const p = at[k]; if (p.quiet || (used && k !== held && k !== over)) continue; const r = p.r + 6 + (k === held || K.calm ? 0 : 2.5 + 2.5 * Math.sin(t * 4));
        c.save(); c.setLineDash([]); c.globalAlpha = 1; [[5, 'rgba(255,255,255,.8)'], [2.5, '#1f5fd0']].forEach(([wd, col]) => { c.lineWidth = wd; c.strokeStyle = col; c.beginPath(); c.arc(p.x, p.y, r, 0, 7); c.stroke(); }); c.restore();
      }
      if (used) return; const p = tx != null ? { x: tx, y: ty, r: 0 } : at[Object.keys(at)[0]]; if (!p) { note.hidden = true; put = ''; return; }
      const w = cv.clientWidth, up = p.y - p.r > 60, to = `translate(${Math.round(Math.max(half, Math.min(w - half, p.x)))}px,${Math.round(up ? p.y - p.r - 16 : p.y + p.r + 16)}px) translate(-50%,${up ? '-100%' : '0'})`;
      if (to !== put) { note.style.transform = put = to; note.hidden = false; half = Math.max(62, note.offsetWidth / 2 + 8); }
    }
  };
};
// A thermometer to pull up and down: draws it and returns where its handle is
K.thermo = (c, x, y, h, v, lo, hi) => {
  const f = (v - lo) / (hi - lo), top = y + h - f * h; c.save(); c.setLineDash([]); c.globalAlpha = 1;
  c.fillStyle = 'rgba(255,255,255,.9)'; c.strokeStyle = '#33415c'; c.lineWidth = 2; c.beginPath(); c.roundRect(x - 7, y - 10, 14, h + 22, 7); c.fill(); c.stroke();
  c.fillStyle = '#d9372b'; c.beginPath(); c.arc(x, y + h + 16, 12, 0, 7); c.fill(); c.stroke(); c.fillRect(x - 3.5, top, 7, y + h + 8 - top);
  c.fillStyle = '#33415c'; for (let i = 0; i <= 4; i++) c.fillRect(x + 8, y + h * i / 4, 6, 1.5);
  c.fillStyle = '#d9372b'; c.beginPath(); c.arc(x, top, 9, 0, 7); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 2; c.stroke(); c.restore();
  return top;
};

// The standard layout for a big lab: [views] [canvas] | [panel] ; then missions + log
K.shell = ({ views = [], panel = '', aria = 'Simulation', tall = false, extra = '' }) => `
  <div class="klab">
    <div class="kmain">
      <div class="kfigwrap">${views.length ? '<div class="kviews" role="tablist" aria-label="View"></div>' : ''}<button type="button" class="ksound" aria-pressed="${STEM.sound && STEM.sound.on}" title="Lab sounds">${STEM.sound && STEM.sound.on ? (STEM.ico ? STEM.ico('sound') : 'On') : (STEM.ico ? STEM.ico('mute') : 'Off')}</button><div class="kwarn" hidden role="alert"></div>
        <div class="fig${tall ? ' tall' : ''}"><canvas aria-label="${E(aria)}"></canvas></div></div>
      <div class="panel kpanel">${panel}</div>
    </div>
    ${extra}
    <div class="kbottom"><div class="kmis"></div><div class="klog"></div></div>
  </div>`;

/* ---------- Projects (studios) ---------- */
// A small picture of the lab for the project's page; labs drawn in 3D offer __snap
K.picture = el => {
  const src = [...el.querySelectorAll('canvas')].filter(c => c.width > 50 && c.height > 50 && c.getClientRects().length).sort((a, b) => b.width * b.height - a.width * a.height)[0]; if (!src) return '';
  try { const from = src.__snap ? src.__snap() : src, k = Math.min(1, 560 / from.width), out = document.createElement('canvas'), c = out.getContext('2d'); out.width = Math.round(from.width * k); out.height = Math.round(from.height * k);
    c.fillStyle = getComputedStyle(document.body).backgroundColor; c.fillRect(0, 0, out.width, out.height); c.drawImage(from, 0, 0, out.width, out.height);
    const pic = out.toDataURL('image/jpeg', .72); return pic.length < 90000 ? pic : out.toDataURL('image/jpeg', .4); } catch (e) { return ''; }
};
const inSchool = u => ['student', 'teacher'].includes(u.role) && (!!u.school_id || (STEM.store.mode === 'demo' && u.school_id === undefined && !u.independent));
K.projects = (el, { kind, lab = (el.closest('article.sim') || {}).id || null, getData, setData, defaultTitle = 'My project', describe }) => {
  const bar = $('.kproj', el); if (!bar) return {};
  el.__work = { getData, setData };   // undo and redo (lab-bench.js) read and put back the same data
  let current = null, story = {}, from = null; // {id,title,notes,is_public}; the project's own words; the project it was made from
  const took = d => { const r = (d && d.report) || {}; story = {}; STEM.STORY.forEach(([k]) => { if (r[k]) story[k] = String(r[k]).slice(0, 1500); }); from = d && d.from && d.from.id ? { id: String(d.from.id), title: String(d.from.title || '').slice(0, 100) } : null; };
  const user = () => STEM.state.user, told = () => document.dispatchEvent(new CustomEvent('askolar:project', { detail: lab }));   // the lab's own list (space/lab-projects.js) reads again
  const draw = () => {
    bar.innerHTML = `<div class="kpinfo">${current ? `<b>${E(current.title)}</b><small>${current.is_public ? 'Shared on your profile' : 'Private'} · saved</small>` : `<b>New project</b><small>${user() ? 'Not saved yet' : 'Log in to save your work'}</small>`}</div>
      <div class="row tight"><button type="button" class="btn ghost sm knew">New</button>${user() ? `<button type="button" class="btn ghost sm kopen">Open</button><button type="button" class="btn y sm ksave">${current ? 'Save' : 'Save project'}</button>${current ? '<button type="button" class="btn ghost sm kshare">Share</button>' : ''}` : '<a class="btn y sm" href="#login">Log in to save</a>'}</div>`;
    $('.knew', bar).onclick = async () => { if (!await STEM.ui.confirm('Start a new, empty project? Unsaved changes are lost.', 'Start new')) return; current = null; took(null); setData(null); draw(); };
    const o = $('.kopen', bar); if (o) o.onclick = openDialog;
    const s = $('.ksave', bar); if (s) s.onclick = () => saveDialog(false);
    const sh = $('.kshare', bar); if (sh) sh.onclick = () => saveDialog(true);
  };
  const saveDialog = share => {
    const p = current || { title: defaultTitle, notes: describe ? describe() : '', is_public: false };
    const pic = K.picture(el.closest('article.sim') || el), m = STEM.ui.modal(`<h3>${share ? 'Share your project' : 'Save your project'}</h3><form class="stackform">
      <label>Title<input name="title" required maxlength="100" value="${E(p.title)}"></label>
      <label>Notes: what it does and what you learned<textarea name="notes" rows="3" maxlength="2000">${E(p.notes || '')}</textarea></label>
      <details ${share || Object.keys(story).length ? 'open' : ''}><summary><b>Project page</b>: tell people about it</summary>${STEM.STORY.map(([k, h, tip]) => `<label>${h}<textarea name="st_${k}" rows="2" maxlength="1500" placeholder="${tip}">${E(story[k] || '')}</textarea></label>`).join('')}</details>
      <label class="check"><input type="checkbox" name="pub" ${p.is_public || share ? 'checked' : ''}> Show it on my profile (anyone with the link can see it)</label>${lab && inSchool(user()) ? `<label class="check"><input type="checkbox" name="listed" ${p.listed ? 'checked' : ''}> Show it to my school on this lab’s page</label>` : ''}
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></form>`);
    m.el.querySelector('.c').onclick = m.close;
    m.el.querySelector('form').onsubmit = async e => { e.preventDefault(); const f = e.target; story = {}; STEM.STORY.forEach(([k]) => { const v = f['st_' + k].value.trim(); if (v) story[k] = v; });
      try { const row = await STEM.store.saveProject({ ...(current ? { id: current.id } : {}), kind, title: f.title.value.trim(), notes: f.notes.value.trim(), data: { ...getData(), ...(pic ? { pic } : {}), ...(Object.keys(story).length ? { report: story } : {}), ...(from ? { from } : {}) }, is_public: f.pub.checked, lab_id: lab, listed: !!(f.listed && f.listed.checked) });
        current = { id: row.id, title: row.title, notes: row.notes, is_public: row.is_public, listed: row.listed }; m.close(); draw(); told();
        if (current.is_public) { STEM.ui.copy(STEM.ui.shareUrl('project-' + current.id)); STEM.ui.toast('Saved. The share link is copied.'); } else STEM.ui.toast('Saved to your projects');
      } catch (er) { STEM.ui.toast(STEM.ui.err(er), 'bad'); } };
  };
  const openDialog = async () => {
    let list = []; try { list = (await STEM.store.listProjects()).filter(p => p.kind === kind && (kind !== 'lab' || p.lab_id === lab)); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); return; }
    const m = STEM.ui.modal(`<h3>My projects</h3>${list.length ? `<ul class="plist">${list.map(p => `<li><span><b>${E(p.title)}</b> <small class="muted">${STEM.ui.fmtDate(p.updated_at)}${p.is_public ? ' · shared' : ''}</small></span><span class="row tight"><button class="btn sm y op" data-id="${E(p.id)}">Open</button><button class="btn sm ghost dl" data-id="${E(p.id)}">Delete</button></span></li>`).join('')}</ul>` : '<p class="empty">No saved projects yet.</p>'}`);
    m.el.querySelectorAll('.op').forEach(b => b.onclick = async () => { try { const p = await STEM.store.getProject(b.dataset.id); took(p.data); setData(p.data); current = { id: p.id, title: p.title, notes: p.notes, is_public: p.is_public, listed: p.listed }; m.close(); draw(); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); } });
    m.el.querySelectorAll('.dl').forEach(b => b.onclick = async () => { if (!await STEM.ui.confirm('Delete this project?', 'Delete', true)) return; try { await STEM.store.deleteProject(b.dataset.id); told(); m.close(); if (current && current.id === b.dataset.id) { current = null; draw(); } openDialog(); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); } });
  };
  draw();
  STEM.userListeners.push(() => draw());
  // Open a project passed in the address (#cad-studio?p=<id>) — used by "Open in studio" on shared projects
  const want = sessionStorage.getItem('branaOpenProject');
  if (want) { try { const w = JSON.parse(want); if (w.kind === kind && (kind !== 'lab' || w.lab_id === lab)) { setTimeout(() => { if (sessionStorage.getItem('branaOpenProject') === want) sessionStorage.removeItem('branaOpenProject'); }, 4000);   /* unless another one was asked for meanwhile */ took(w.data); if (!w.mine && w.id) from = { id: String(w.id), title: String(w.title || '').slice(0, 100) }; setData(w.data); current = w.mine ? { id: w.id, title: w.title, notes: w.notes, is_public: w.is_public, listed: w.listed } : null; draw(); } } catch (e) {} }
  return { draw };
};
})();
