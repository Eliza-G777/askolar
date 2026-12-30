/* Small helpers used by every page. */
(() => {
const E = STEM.escapeHTML;
const $ = STEM.$;
STEM.pages = [];                 // each page file adds { name, match(route) → params|null, roles, render(el, params) }
STEM.state = { subjects: [], labs: [], user: null };

// A loading screen is a skeleton of the page (not a bare "Loading…"): grey bars where the text will be, announced once to a screen reader.
// After a few seconds on a slow network it says so and offers "Try again" (the watcher at the bottom of this file). Spans only, so it is valid anywhere.
const skeleton = (label = 'Loading…', rows = 3) => `<span class="skel" role="status" aria-live="polite" aria-busy="true"><span class="sr">${E(label)}</span><span class="skbar sktitle" aria-hidden="true"></span>${Array.from({ length: rows }, (_, i) => `<span class="skbar" style="--w:${[92, 78, 64, 85][i % 4]}%" aria-hidden="true"></span>`).join('')}<span class="skslow" hidden><span>This page is taking longer than usual. The internet may be slow.</span> <button type="button" class="btn sm skretry">Try again</button></span></span>`;

const ui = STEM.ui = {
  E,
  /* Supademy 3.3: every page has one visible level-1 title. If a page was written with only a level-2 heading, the first one becomes the title for screen readers (same look). */
  pageTitle(root) { try { if (!root) return; const shown = h => !!(h.offsetWidth || h.offsetHeight) && !h.closest('[role=dialog],.modal,.skel'); if ([...root.querySelectorAll('h1,[role=heading][aria-level="1"]')].some(shown)) return; const h = [...root.querySelectorAll('h2,h3')].find(shown); if (h) { h.setAttribute('role', 'heading'); h.setAttribute('aria-level', '1'); } } catch (e) {} },
  skeleton,
  fmtDate: d => { if (!d) return ''; const t = new Date(String(d).length === 10 ? d + 'T12:00:00' : d); return isNaN(t) ? E(d) : STEM.fmt.date(t); },
  fmtDur: s => { s = Math.round(s || 0); if (s < 60) return s + ' s'; const m = Math.round(s / 60); return m < 60 ? m + ' min' : Math.floor(m / 60) + ' h ' + (m % 60) + ' min'; },
  pct: (a, b) => b ? Math.round(100 * a / b) : 0,
  subj: id => String(id).startsWith('competition:') ? { id, name: 'Competition', color: '#e11d48', am: '' } : STEM.state.subjects.find(s => s.id === (id === 'electricity' ? 'physics' : id)) || { id, name: id === 'all' ? 'All subjects' : (id || 'General'), color: '#5a6278', am: '' },
  // readable text colour on a background colour
  onColor: hex => { const m = /^#?([0-9a-f]{6})$/i.exec(hex || ''); if (!m) return '#fff'; const n = parseInt(m[1], 16), r = n >> 16, g = n >> 8 & 255, b = n & 255; return (0.299 * r + 0.587 * g + 0.114 * b) > 165 ? '#141a2c' : '#fff'; },
  icon: id => STEM.ICONS[id] || STEM.ICONS.default,
  bar: (v, max, color) => `<div class="meter" role="img" aria-label="${ui.pct(v, max)}%"><i style="width:${Math.min(100, ui.pct(v, max))}%;${color ? 'background:' + color : ''}"></i></div>`,
  // isStaff: anyone who teaches (school teachers, admins, independent teachers). The database limits an independent
  // teacher to their own classes and students. isSchoolStaff: school teachers and admins only (notices, moderation).
  isStaff: () => !!STEM.state.user && ['teacher', 'admin', 'educator'].includes(STEM.state.user.role),
  isSchoolStaff: () => !!STEM.state.user && ['teacher', 'admin'].includes(STEM.state.user.role),
  isEducator: () => !!STEM.state.user && STEM.state.user.role === 'educator',
  isAdmin: () => !!STEM.state.user && STEM.state.user.role === 'admin',
  // a school admin: manages their school's site, pages and people (the platform admin is one for their own school)
  isSchoolAdmin: () => !!STEM.state.mySchool && !!STEM.state.mySchool.admin,
  inSchool: () => !!STEM.state.mySchool,
  levelName: (sub, l) => String(sub).startsWith('competition:') ? { 1: 'Took part', 2: 'Finalist', 3: 'Prize winner' }[l] || '' : sub === 'all' ? STEM.LEVELS.scholar.name : (STEM.LEVELS[l] || {}).name || '',
  levelColor: (sub, l) => sub === 'all' ? STEM.LEVELS.scholar.color : (STEM.LEVELS[l] || {}).color || '#888',
  grades: ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'],

  toast(msg, kind = '') {
    const t = $('#toast'); t.textContent = msg; t.className = 'toast on ' + kind;
    clearTimeout(ui._tt); ui._tt = setTimeout(() => { t.className = 'toast'; ui._tt = setTimeout(() => t.textContent = '', 300); }, 3600);   // empty = hidden: a tall message would peep out above the phone's bottom bar
  },
  // in-page dialog (browser alert/confirm are not used)
  modal(html, { wide = false } = {}) {
    const wrap = document.createElement('div'); wrap.className = 'modal';
    wrap.innerHTML = `<div class="box ${wide ? 'wide' : ''}" role="dialog" aria-modal="true"><button class="x" aria-label="Close">×</button>${html}</div>`;
    document.body.appendChild(wrap);
    const close = () => { wrap.remove(); document.removeEventListener('keydown', esc); };
    const esc = e => { if (e.key === 'Escape') close(); };
    document.addEventListener('keydown', esc);
    wrap.addEventListener('click', e => { if (e.target === wrap || e.target.classList.contains('x')) close(); });
    const f = wrap.querySelector('input,select,textarea,button:not(.x)'); if (f) setTimeout(() => { if (!wrap.contains(document.activeElement)) f.focus(); }, 30);   // never pulls away someone who is already typing in another box
    return { el: wrap.querySelector('.box'), close };
  },
  confirm(msg, yes = 'Yes', danger = false) {
    return new Promise(res => {
      const m = ui.modal(`<p class="lead">${E(msg)}</p><div class="row end"><button class="btn ghost no">Cancel</button><button class="btn ${danger ? 'danger' : ''} yes">${E(yes)}</button></div>`);
      m.el.querySelector('.no').onclick = () => { m.close(); res(false); };
      m.el.querySelector('.yes').onclick = () => { m.close(); res(true); };
    });
  },
  download(name, text, type = 'text/csv') {
    try {
      const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([(type.includes('csv') ? '\ufeff' : '') + text], { type })); a.download = name;
      document.body.appendChild(a); a.click(); setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 500);
    } catch (e) { ui.copy(text); }
  },
  // The address to hand out for a public page. On the live site that is its preview card (/c/, /t/, /s/, /v/), so a chat app shows a
  // title and a picture; anywhere else it is the page itself.
  shareUrl(route) {
    const m = /^(?:(competition|tutor-course|tutor|s)\/|(verify)-)([A-Za-z0-9._-]+)$/.exec(route);
    const kind = m && { competition: 'c', tutor: 't', 'tutor-course': 'k', s: 's', verify: 'v' }[m[1] || m[2]];
    return STEM.served && kind ? location.origin + '/' + kind + '/' + encodeURIComponent(m[3])
      : location.href.split('#')[0].split('?')[0].replace(/[^/]*$/, '') + '#' + route;
  },
  async share(route, title, text) {
    const url = ui.shareUrl(route);
    try { if (navigator.share) { await navigator.share({ title, text: text || title, url }); return; } } catch (e) { if (e && e.name === 'AbortError') return; }
    await ui.copy(url);
  },
  async copy(text) { try { await navigator.clipboard.writeText(text); ui.toast('Copied'); } catch (e) { ui.toast('Could not copy. Select the text and copy it yourself.'); } },
  csv: rows => rows.map(r => r.map(v => { const s = String(v ?? ''); return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }).join(',')).join('\n'),
  // table: cols = [{h:'Name', v: row => html, cls}], rows
  table(cols, rows, empty = 'Nothing here yet.') {
    if (!rows.length) return `<p class="empty">${empty}</p>`;
    return `<div class="tablewrap"><table class="stack"><thead><tr>${cols.map(c => `<th class="${c.cls || ''}">${c.h}</th>`).join('')}</tr></thead><tbody>${rows.map(r => `<tr>${cols.map(c => `<td class="${c.cls || ''}">${c.v(r)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
  },
  band: (title, sub = '', color = 'var(--blue)', extra = '') =>
    `<div class="band subhead" style="--c:${color};--on:${ui.onColor(color.startsWith('#') ? color : '')}"><div class="wrap">${extra}<h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}</div></div>`,
  err: e => { let m = (e && e.message) || String(e); if (/^(Failed to fetch|Load failed|NetworkError)/.test(m)) m = 'No connection. Check your internet and try again.'; const r = STEM.REFUSALS && STEM.REFUSALS[STEM.i18n.lang]; return (r && r[m]) || m; },
  loading: skeleton(),
  slowMs: 8000,

  // A lab that was merged into another keeps a hidden row under its old name, so work saved with that name still shows a title and a link
  movedLabs(labs) {
    const out = labs.filter(l => !STEM.LAB_MOVED[l.id]);
    Object.entries(STEM.LAB_MOVED).forEach(([old, to]) => { const l = out.find(x => x.id === to); if (l) out.push({ ...l, id: old, published: false, moved: to }); });
    return out;
  },
  // subjects + labs from the database, falling back to the built-in list
  // Instant first paint: last good copy from this browser, or the built-in list
  loadCachedSiteData() {
    const st = STEM.state; let saved = null;
    try { saved = JSON.parse(localStorage.getItem('branaSiteData') || 'null'); } catch (e) {}
    st.subjects = saved && saved.subjects && saved.subjects.length ? saved.subjects : STEM.DEFAULT_SUBJECTS.map((s, i) => ({ ...s, position: i, published: true }));
    st.labs = saved && saved.labs && saved.labs.length ? saved.labs : STEM.SIMS.map((x, i) => ({ id: x.id, subject_id: x.subject, kind: 'builtin', title: x.title, level: x.level, blurb: x.blurb, position: i, published: true }));
    st.labs = this.movedLabs(st.labs);
    if (STEM.openLabs) st.labs = st.labs.concat(STEM.openLabs(st.labs, st.subjects));
    if (STEM.store.mode === 'demo') return; // demo data is local and instant anyway
  },
  async loadSiteData() {
    const st = STEM.state, KEY = 'branaSiteData';
    // the signed-in person's school (with admin: true for its school admins), for "My school"
    const school = STEM.reloadMySchool();   // asked alongside the subjects and labs, not before them
    // Never wait forever on a slow or broken connection: after 8 s use the last good copy, or the built-in list.
    const wait = (p, ms = 8000) => Promise.race([p, new Promise((_, rej) => setTimeout(() => rej(new Error('timeout')), ms))]);
    let saved = null; try { saved = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) {}
    let okS = true, okL = true;
    const [subjects, labs] = await Promise.all([
      wait(STEM.store.getSubjects()).catch(e => { console.warn('subjects:', e); okS = false; return []; }),
      wait(STEM.store.getLabs()).catch(e => { console.warn('labs:', e); okL = false; return []; })]);
    st.subjects = subjects; st.labs = labs;
    await school;
    if (!okS && saved && saved.subjects && saved.subjects.length) st.subjects = saved.subjects;
    if (!okL && saved && saved.labs && saved.labs.length) st.labs = saved.labs;
    // Old databases had "Electricity" as its own subject. It is part of Physics now.
    if (st.subjects.some(x => x.id === 'electricity')) {
      const phys = st.subjects.find(x => x.id === 'physics');
      if (phys) st.subjects = st.subjects.filter(x => x.id !== 'electricity');
      else st.subjects = st.subjects.map(x => x.id === 'electricity' ? { ...x, id: 'physics', name: 'Physics', am: 'ፊዚክስ' } : x);
      st.labs = st.labs.map(l => l.subject_id === 'electricity' ? { ...l, subject_id: 'physics' } : l);
    }
    if (!st.subjects.length) st.subjects = STEM.DEFAULT_SUBJECTS.map((s, i) => ({ ...s, position: i, published: true }));
    if (!st.labs.length) st.labs = STEM.SIMS.map((x, i) => ({ id: x.id, subject_id: x.subject, kind: 'builtin', title: x.title, level: x.level, blurb: x.blurb, position: i, published: true }));
    // A built-in subject with no labs in the database (e.g. a half-set-up database) still shows its built-in labs
    const have = new Set(st.labs.map(l => l.subject_id));
    STEM.SIMS.forEach((x, i) => { if (!have.has(x.subject) && st.subjects.some(s => s.id === x.subject)) st.labs.push({ id: x.id, subject_id: x.subject, kind: 'builtin', title: x.title, level: x.level, blurb: x.blurb, position: 100 + i, published: true }); });
    if (okS && okL && STEM.store.mode === 'live') { try { localStorage.setItem(KEY, JSON.stringify({ subjects: st.subjects, labs: st.labs })); } catch (e) {} }
    st.labs = this.movedLabs(st.labs);
    // Supademy 2.0: the open-source library joins each subject (not saved, so the library list stays the one source)
    if (STEM.openLabs) st.labs = st.labs.concat(STEM.openLabs(st.labs, st.subjects));
  },
  labsOf: (subjectId, includeHidden = false) => STEM.state.labs.filter(l => l.subject_id === subjectId && !l.moved && (includeHidden || l.published)).sort((a, b) => (a.position || 0) - (b.position || 0)),
  // text with line breaks and numbered steps → HTML
  richText(t) {
    const lines = String(t || '').split(/\n/).map(s => s.trim()).filter(Boolean);
    let out = '', list = null;
    lines.forEach(l => {
      const m = /^(\d+)[.)]\s+(.*)$/.exec(l) || /^[-•*]\s+(.*)$/.exec(l);
      if (m) { const type = /^\d/.test(l) ? 'ol' : 'ul'; if (list !== type) { if (list) out += `</${list}>`; out += `<${type}>`; list = type; } out += `<li>${E(m[m.length - 1])}</li>`; }
      else { if (list) { out += `</${list}>`; list = null; } out += `<p>${E(l)}</p>`; }
    });
    if (list) out += `</${list}>`; return out;
  }
};
})();
/* On phones, tables become stacked cards: label each cell with its column heading. */
// Phone tables: label each cell with its column name. Runs only when a table is added (not on every live number change).
let labelPending = false;
const labelCells = () => { labelPending = false;
  for (const c of document.querySelectorAll('.stack td:not([data-l])')) {
    let i = 0, p = c; while ((p = p.previousElementSibling)) i += p.colSpan;
    c.dataset.l = (c.closest('table').rows[0].cells[i] || {}).textContent || '';
  }
};
new MutationObserver(ms => {
  if (labelPending) return;
  for (const m of ms) for (const n of m.addedNodes) if (n.nodeType === 1 && (n.tagName === 'TABLE' || n.tagName === 'TR' || n.tagName === 'TBODY' || n.querySelector('td'))) { labelPending = true; setTimeout(labelCells, 30); return; }
}).observe(document.documentElement, { childList: true, subtree: true });

/* ---------- "My school" ----------
   Teachers and students: the school their account belongs to (with admin: true for its school admins).
   The Supademy team (platform admins) belongs to no school; they can "Manage" any school from Administration → Schools,
   which opens that school's dashboard for them until they stop (kept for this browser tab only). */
const MANAGE = 'askolarManageSchool';
STEM.reloadMySchool = async () => {
  const st = STEM.state, u = st.user; st.mySchool = null;
  if (u && u.role === 'admin') {
    let id = null; try { id = sessionStorage.getItem(MANAGE); } catch (e) {}
    if (id && STEM.store.getSchoolById) { try { const sc = await STEM.store.getSchoolById(id); if (sc) st.mySchool = { ...sc, admin: true, managing: true }; } catch (e) {} }
  } else if (u && u.school_id && STEM.store.mySchool) { try { st.mySchool = await STEM.store.mySchool(); } catch (e) {} }
  if (STEM.shell && STEM.shell.applySchool) STEM.shell.applySchool();
  return st.mySchool;
};
STEM.manageSchool = async (id, stay) => {
  if (id && !(STEM.state.user && STEM.state.user.role === 'admin')) return null;   // only the Supademy team can work in a school it does not belong to
  try { if (id) sessionStorage.setItem(MANAGE, id); else sessionStorage.removeItem(MANAGE); } catch (e) {}
  const sc = await STEM.reloadMySchool(); STEM.renderNav();
  if (stay) return sc;   // the Site Admin hub changes the school context and stays where it is
  if (id && sc) { STEM.ui.toast(`Managing ${sc.name}`); location.hash = 'my/school'; } else { STEM.ui.toast('Stopped managing the school'); location.hash = 'my/admin/schools'; }
};
// Skeletons still on screen after ui.slowMs show their "taking longer" line and a Try again button (which draws the page again).
setInterval(() => {
  document.querySelectorAll('.skel:not([data-t])').forEach(s => { s.dataset.t = Date.now(); });
  document.querySelectorAll('.skel[data-t]').forEach(s => { const slow = s.querySelector('.skslow'); if (slow && slow.hidden && Date.now() - s.dataset.t > STEM.ui.slowMs) slow.hidden = false; });
}, 1000);
document.addEventListener('click', e => { if (e.target.closest('.skretry') && STEM.route) STEM.route(); });
