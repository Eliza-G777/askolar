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
  const box = $('.kmis', el), done = new Set();
  if (labId) (STEM.MISSIONS = STEM.MISSIONS || {})[labId] = list.map(m => ({ id: m.id, title: m.title }));
  const draw = () => { box.innerHTML = `<div class="kmhead"><b>Missions</b><span class="note">${done.size} of ${list.length} done</span></div><ol>${list.map(m => `<li class="${done.has(m.id) ? 'done' : ''}"><span class="mk" aria-hidden="true">${done.has(m.id) ? '✓' : ''}</span><div><b>${E(m.title)}</b>${m.hint ? `<small>${E(m.hint)}</small>` : ''}</div></li>`).join('')}</ol>`; };
  draw();
  return { check(state) { let changed = false; list.forEach(m => { if (!done.has(m.id)) { let ok = false; try { ok = m.check(state); } catch (e) {} if (ok) { done.add(m.id); changed = true; STEM.ui && STEM.ui.toast && STEM.ui.toast(`Mission complete: ${m.title}`); if (STEM.sound) STEM.sound.play('ding'); if (labId && STEM.challenges) STEM.challenges.onMission(labId, m.id); } } }); if (changed) { draw(); if (labId) STEM.markTried(labId); } }, done };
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

// The standard layout for a big lab: [views] [canvas] | [panel] ; then missions + log
K.shell = ({ views = [], panel = '', aria = 'Simulation', tall = false, extra = '' }) => `
  <div class="klab">
    <div class="kmain">
      <div class="kfigwrap">${views.length ? '<div class="kviews" role="tablist" aria-label="View"></div>' : ''}<button type="button" class="ksound" aria-pressed="${STEM.sound && STEM.sound.on}" title="Lab sounds">${STEM.sound && STEM.sound.on ? '🔊' : '🔈'}</button><div class="kwarn" hidden role="alert"></div>
        <div class="fig${tall ? ' tall' : ''}"><canvas aria-label="${E(aria)}"></canvas></div></div>
      <div class="panel kpanel">${panel}</div>
    </div>
    ${extra}
    <div class="kbottom"><div class="kmis"></div><div class="klog"></div></div>
  </div>`;

/* ---------- Projects (studios) ---------- */
K.projects = (el, { kind, getData, setData, defaultTitle = 'My project', describe }) => {
  const bar = $('.kproj', el); if (!bar) return {};
  let current = null; // {id,title,notes,is_public}
  const user = () => STEM.state.user;
  const draw = () => {
    bar.innerHTML = `<div class="kpinfo">${current ? `<b>${E(current.title)}</b><small>${current.is_public ? 'Shared on your profile' : 'Private'} · saved</small>` : `<b>New project</b><small>${user() ? 'Not saved yet' : 'Log in to save your work'}</small>`}</div>
      <div class="row tight"><button type="button" class="btn ghost sm knew">New</button>${user() ? `<button type="button" class="btn ghost sm kopen">Open</button><button type="button" class="btn y sm ksave">${current ? 'Save' : 'Save project'}</button>${current ? '<button type="button" class="btn ghost sm kshare">Share</button>' : ''}` : '<a class="btn y sm" href="#login">Log in to save</a>'}</div>`;
    $('.knew', bar).onclick = async () => { if (!await STEM.ui.confirm('Start a new, empty project? Unsaved changes are lost.', 'Start new')) return; current = null; setData(null); draw(); };
    const o = $('.kopen', bar); if (o) o.onclick = openDialog;
    const s = $('.ksave', bar); if (s) s.onclick = () => saveDialog(false);
    const sh = $('.kshare', bar); if (sh) sh.onclick = () => saveDialog(true);
  };
  const saveDialog = share => {
    const p = current || { title: defaultTitle, notes: describe ? describe() : '', is_public: false };
    const m = STEM.ui.modal(`<h3>${share ? 'Share your project' : 'Save your project'}</h3><form class="stackform">
      <label>Title<input name="title" required maxlength="100" value="${E(p.title)}"></label>
      <label>Notes: what it does and what you learned<textarea name="notes" rows="3" maxlength="2000">${E(p.notes || '')}</textarea></label>
      <label class="check"><input type="checkbox" name="pub" ${p.is_public || share ? 'checked' : ''}> Show it on my profile (anyone with the link can see it)</label>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></form>`);
    m.el.querySelector('.c').onclick = m.close;
    m.el.querySelector('form').onsubmit = async e => { e.preventDefault(); const f = e.target;
      try { const row = await STEM.store.saveProject({ ...(current ? { id: current.id } : {}), kind, title: f.title.value.trim(), notes: f.notes.value.trim(), data: getData(), is_public: f.pub.checked });
        current = { id: row.id, title: row.title, notes: row.notes, is_public: row.is_public }; m.close(); draw();
        if (current.is_public) { const url = `${location.origin}${location.pathname}#project-${current.id}`; STEM.ui.copy(url); STEM.ui.toast('Saved. The share link is copied.'); } else STEM.ui.toast('Saved to your projects');
      } catch (er) { STEM.ui.toast(STEM.ui.err(er), 'bad'); } };
  };
  const openDialog = async () => {
    let list = []; try { list = (await STEM.store.listProjects()).filter(p => p.kind === kind); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); return; }
    const m = STEM.ui.modal(`<h3>My ${E(kind)} projects</h3>${list.length ? `<ul class="plist">${list.map(p => `<li><span><b>${E(p.title)}</b> <small class="muted">${STEM.ui.fmtDate(p.updated_at)}${p.is_public ? ' · shared' : ''}</small></span><span class="row tight"><button class="btn sm y op" data-id="${E(p.id)}">Open</button><button class="btn sm ghost dl" data-id="${E(p.id)}">Delete</button></span></li>`).join('')}</ul>` : '<p class="empty">No saved projects yet.</p>'}`);
    m.el.querySelectorAll('.op').forEach(b => b.onclick = async () => { try { const p = await STEM.store.getProject(b.dataset.id); setData(p.data); current = { id: p.id, title: p.title, notes: p.notes, is_public: p.is_public }; m.close(); draw(); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); } });
    m.el.querySelectorAll('.dl').forEach(b => b.onclick = async () => { if (!await STEM.ui.confirm('Delete this project?', 'Delete', true)) return; try { await STEM.store.deleteProject(b.dataset.id); m.close(); if (current && current.id === b.dataset.id) { current = null; draw(); } openDialog(); } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); } });
  };
  draw();
  STEM.userListeners.push(() => draw());
  // Open a project passed in the address (#cad-studio?p=<id>) — used by "Open in studio" on shared projects
  const want = sessionStorage.getItem('branaOpenProject');
  if (want) { try { const w = JSON.parse(want); if (w.kind === kind) { setTimeout(() => sessionStorage.removeItem('branaOpenProject'), 4000); setData(w.data); current = w.mine ? { id: w.id, title: w.title, notes: w.notes, is_public: w.is_public } : null; draw(); } } catch (e) {} }
  return { draw };
};
})();
