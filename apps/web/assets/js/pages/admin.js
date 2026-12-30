/* Admin: labs, subjects, users and notices. Teachers see the Notices tab only. */
(() => {
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store;
let tab = 'labs';
STEM.userListeners.push(() => { tab = 'labs'; });
const slug = s => String(s || '').toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40);
const refresh = async () => { await ui.loadSiteData(); STEM.renderNav(); STEM.route({ keepScroll: true }); };

STEM.adminPage = async el => {   // its place among the pages: space/staff-pages.js
    const admin = ui.isAdmin(); if (!admin && !(STEM.adminTabs || []).some(t => t.staff && t.key === tab)) tab = 'news';
    const want = sessionStorage.getItem('dscAdminTab'); if (want) { tab = want; sessionStorage.removeItem('dscAdminTab'); }
    // more tabs come from other parts of Supademy (assets/js/space/admin-space.js): { key, name, render(el), staff }
    const extra = (STEM.adminTabs || []).filter(t => admin || t.staff);
    const tabs = (admin ? [['labs', 'Labs'], ['subjects', 'Subjects'], ['users', 'Users'], ['brand', 'Site & Branding'], ['about', 'About & team'], ['ai', 'AI tutor'], ['news', 'Notices']] : [['news', 'Notices']]).concat(extra.map(t => [t.key, t.name]));
    if (!tabs.some(t => t[0] === tab)) tab = tabs[0][0];
    el.innerHTML = ui.band(admin ? 'Admin' : 'Notices and reports', admin ? 'Add labs and subjects, manage accounts, switch products on, read reports and the audit log. Changes appear on the site straight away.' : 'Post news for the notice board, and look at reports from students.') +
      `<div class="band"><div class="wrap"><div class="tabs" role="tablist">${tabs.map(([k, n]) => `<button role="tab" class="${k === tab ? 'on' : ''}" data-t="${k}" aria-selected="${k === tab}">${n}</button>`).join('')}</div><div class="tabbody">${ui.loading}</div></div></div>`;
    el.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { tab = b.dataset.t; STEM.route(); });
    const body = el.querySelector('.tabbody');
    try { await ({ labs: labsTab, subjects: subjectsTab, users: usersTab, brand: brandTab, about: STEM.aboutAdminTab, ai: aiTab, news: newsTab, ...Object.fromEntries(extra.map(t => [t.key, t.render])) })[tab](body); }
    catch (e) { body.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; }
};

/* ---------- Bulk student import from a CSV file (a whole class at once) ---------- */
const parseCSV = text => { const rows = []; let row = [], cur = '', q = false;
  for (let i = 0; i < text.length; i++) { const ch = text[i];
    if (q) { if (ch === '"') { if (text[i + 1] === '"') { cur += '"'; i++; } else q = false; } else cur += ch; }
    else if (ch === '"') q = true; else if (ch === ',' || ch === ';' || ch === '\t') { row.push(cur.trim()); cur = ''; }
    else if (ch === '\n' || ch === '\r') { if (ch === '\r' && text[i + 1] === '\n') i++; row.push(cur.trim()); if (row.some(Boolean)) rows.push(row); row = []; cur = ''; }
    else cur += ch; }
  row.push(cur.trim()); if (row.some(Boolean)) rows.push(row); return rows; };
async function csvImport() {
  let classes = []; try { classes = await store().listClasses(); } catch (e) {}
  const m = ui.modal(`<h3>Import students from a CSV file</h3>
    <p class="note">One student per line. Columns: <b>full_name</b> (needed), <b>username</b>, <b>password</b>, <b>grade</b>, <b>class_code</b>. Only the name is required: usernames and passwords are made for you if empty. Export from Excel or Google Sheets as CSV.</p>
    <div class="row"><button type="button" class="btn ghost sm pickf">Choose a CSV file</button><button type="button" class="btn ghost sm tmpl">Download a template</button></div>
    <textarea class="csvt" rows="8" spellcheck="false" placeholder="full_name,username,password,grade,class_code&#10;Abebe Kebede,abebe.k,,Grade 10,${E((classes[0] || {}).code || 'AB12CD')}"></textarea>
    <label>Put everyone in this class (optional)<select class="cls"><option value="">No class (or use the class_code column)</option>${classes.map(c => `<option value="${E(c.id)}">${E(c.name)} (${E(c.code || '')})</option>`).join('')}</select></label>
    <div class="csvprev note"></div>
    <div class="row end"><button class="btn ghost c">Cancel</button><button class="btn y go" disabled>Import</button></div><p class="formmsg"></p>`, { wide: true });
  const t = m.el.querySelector('.csvt'), prev = m.el.querySelector('.csvprev'), go = m.el.querySelector('.go');
  const read = () => { const rows = parseCSV(t.value); if (!rows.length) return []; const head = rows[0].map(h => h.toLowerCase().replace(/[^a-z_]/g, ''));
    const hasHead = head.includes('full_name') || head.includes('name'); const idx = k => head.indexOf(k);
    const col = hasHead ? { n: idx('full_name') >= 0 ? idx('full_name') : idx('name'), u: idx('username'), p: idx('password'), g: idx('grade'), c: idx('class_code') } : { n: 0, u: 1, p: 2, g: 3, c: 4 };
    return (hasHead ? rows.slice(1) : rows).map(r => ({ full_name: r[col.n] || '', username: col.u >= 0 ? r[col.u] || '' : '', password: col.p >= 0 ? r[col.p] || '' : '', grade: col.g >= 0 ? r[col.g] || '' : '', class_code: col.c >= 0 ? (r[col.c] || '').toUpperCase() : '' })).filter(x => x.full_name); };
  const show = () => { const list = read(); go.disabled = !list.length; prev.innerHTML = list.length ? `${list.length} student${list.length === 1 ? '' : 's'} ready: ${list.slice(0, 5).map(x => E(x.full_name)).join(', ')}${list.length > 5 ? '…' : ''}` : ''; };
  t.oninput = show;
  m.el.querySelector('.pickf').onclick = () => { const i = document.createElement('input'); i.type = 'file'; i.accept = '.csv,text/csv,.txt'; i.onchange = async () => { const f = i.files[0]; if (f) { t.value = await f.text(); show(); } }; i.click(); };
  m.el.querySelector('.tmpl').onclick = () => ui.download('students-template.csv', 'full_name,username,password,grade,class_code\nAbebe Kebede,,,Grade 10,\nHana Tesfaye,hana.t,MyPass123,Grade 10,\n', 'text/csv');
  m.el.querySelector('.c').onclick = m.close;
  go.onclick = async () => { const list = read(), msg = m.el.querySelector('.formmsg'); go.disabled = true; let created = [], failed = [];
    try {
      for (let i = 0; i < list.length; i += 150) { msg.textContent = `Creating ${Math.min(i + 150, list.length)} of ${list.length}…`; const r = await store().manageUsers({ action: 'create', users: list.slice(i, i + 150).map(x => ({ full_name: x.full_name, username: x.username, password: x.password, grade: x.grade })) }); created = created.concat(r.created || []); failed = failed.concat(r.failed || []); }
      // classes: the chosen class, or each student's class_code
      const cid = m.el.querySelector('.cls').value, byClass = {};
      created.forEach(c => { const src = list.find(x => x.full_name === c.full_name && (!x.username || x.username.toLowerCase() === c.username)); const cls = cid || (src && src.class_code ? (classes.find(k => (k.code || '').toUpperCase() === src.class_code) || {}).id : ''); if (cls) (byClass[cls] = byClass[cls] || []).push(c.id); });
      for (const [k, ids] of Object.entries(byClass)) { try { await store().addClassMembers(k, ids); } catch (e) { failed.push({ full_name: `class ${k}`, error: ui.err(e) }); } }
      m.close(); await STEM.route({ keepScroll: true }); STEM.showSlips(created, failed);
    } catch (e) { msg.textContent = ui.err(e); go.disabled = false; } };
}

/* ---------- Site & Branding ---------- */
async function brandTab(el) {
  let b = { ...STEM.brand.get() };
  try { b = { ...b, ...(await STEM.store.getBrand()) }; } catch (e) {}
  const D = STEM.DEFAULT_BRAND;
  const logoBox = () => b.logo ? `<img src="${E(b.logo)}" alt="" class="blogo big">` : `<svg viewBox="0 0 40 40" class="blogo big" aria-hidden="true"><use href="#logoMark"/></svg>`;
  el.innerHTML = `<p class="note">Change the platform name, colour and logo here. The header, footer, About page, page titles and certificates change at once, for everyone. No code needed.</p>
    <form class="card form brandform">
      <div class="grid2"><label>Platform name (English)<input name="name" required maxlength="40" value="${E(b.name)}"></label><label>Platform name (Amharic)<input name="name_am" maxlength="40" value="${E(b.name_am)}" lang="am"></label></div>
      <div class="grid2"><label>Tagline (English)<input name="tagline" maxlength="90" value="${E(b.tagline)}"></label><label>Tagline (Amharic)<input name="tagline_am" maxlength="90" value="${E(b.tagline_am)}" lang="am"></label></div>
      <fieldset class="skinset"><legend>Look of the site</legend><div class="skinpick">${Object.entries(STEM.SKINS).map(([k, s]) => `<button type="button" class="skinopt" data-skin="${k}" aria-pressed="${(b.skin || STEM.DEFAULT_SKIN) === k}"><span class="skinsw">${s.swatch.map(c => `<i style="background:${c}"></i>`).join('')}</span><b>${E(s.name)}</b><small>${E(s.line)}</small></button>`).join('')}</div><small class="note">Everyone sees it on their next visit. The colour below, if you change it, is used on top of the look.</small></fieldset>
      <fieldset class="skinset"><legend>Colours by language</legend>${Object.entries(STEM.TONGUES).map(([k, [n, line, band]]) => `<label class="check"><input type="checkbox" name="tongue" value="${k}"${(b.tongues || D.tongues).includes(k) ? ' checked' : ''}><span><b>${n}</b> <small class="muted">${line}</small><i class="tband" style="background:${band}"></i></span></label>`).join('')}<small class="note">Each language shows its own band and small accents. Buttons keep the brand colour. It works with the Supademy look, and a school’s own colours come first.</small></fieldset>
      <div class="grid2"><label>Brand colour<span class="row tight"><input type="color" name="color" value="${E(b.color || D.color)}"><button type="button" class="btn ghost sm cdef">Default navy</button></span></label>
        <label>Certificate issuer<input name="issuer" maxlength="120" value="${E(b.issuer)}" placeholder="${E(b.name)}"><small class="note">Printed at the top of every certificate. Leave empty for the default.</small></label></div>
      <div class="row"><span class="lbox">${logoBox()}</span><button type="button" class="btn ghost sm lpick">Upload logo</button><button type="button" class="btn ghost sm lclear"${b.logo ? '' : ' hidden'}>Use the default logo</button><small class="note">Square picture, at least 128 × 128 px.</small></div>
      <div class="bprev"></div>
      <div class="row"><button class="btn y">Save branding</button><button type="button" class="btn ghost reset">Back to “${E(D.name)}”</button></div>
    </form>`;
  const f = el.querySelector('form');
  const read = () => ({ name: f.name.value.trim() || D.name, name_am: f.name_am.value.trim(), tagline: f.tagline.value.trim(), tagline_am: f.tagline_am.value.trim(), color: f.color.value, logo: b.logo || '', issuer: f.issuer.value.trim(), skin: b.skin || STEM.DEFAULT_SKIN, tongues: [...f.querySelectorAll('[name=tongue]:checked')].map(c => c.value) });
  const prev = () => { const x = read(); el.querySelector('.bprev').innerHTML = `<div class="brandprev" style="--bc:${E(x.color)}"><span class="lbox">${logoBox()}</span><div><b>${E(x.name)}</b><small>${E(x.tagline)}</small></div><span class="btn sm" style="background:${E(x.color)};color:#fff">Button</span></div>`; };
  f.querySelectorAll('.skinopt').forEach(o => o.onclick = () => { b.skin = o.dataset.skin; f.querySelectorAll('.skinopt').forEach(x => x.setAttribute('aria-pressed', String(x === o))); document.documentElement.dataset.skin = b.skin; });   // a preview: it is saved with the button below
  f.addEventListener('input', prev); prev();
  f.querySelector('.cdef').onclick = () => { f.color.value = D.color; prev(); };
  f.querySelector('.lpick').onclick = async () => { try { const img = await STEM.pickImage(192); if (img) { b.logo = img; el.querySelectorAll('.lbox').forEach(x => x.innerHTML = logoBox()); f.querySelector('.lclear').hidden = false; prev(); } } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  f.querySelector('.lclear').onclick = () => { b.logo = ''; el.querySelectorAll('.lbox').forEach(x => x.innerHTML = logoBox()); f.querySelector('.lclear').hidden = true; prev(); };
  f.querySelector('.reset').onclick = async () => { if (!(await ui.confirm(`Go back to the name “${D.name}”, the navy colour and the default logo?`, 'Reset'))) return; await STEM.store.saveSettings('brand', {}); STEM.brand.apply({}); location.reload(); };
  f.onsubmit = async e => {
    e.preventDefault(); const x = read();
    try { await STEM.store.saveSettings('brand', x); STEM.brand.apply(x); STEM.renderNav(); ui.toast('Branding saved. Everyone sees the new look on their next visit.'); }
    catch (err) { ui.toast(ui.err(err), 'bad'); }
  };
}

/* ---------- Labs ---------- */
const labView = { q: '', open: new Set() };   // the search and the open subjects stay as they were when a change draws the list again
async function labsTab(el) {
  const known = new Set(STEM.state.labs.map(l => l.id));
  const missing = STEM.SIMS.filter(s => !known.has(s.id));
  el.innerHTML = `<div class="row between"><p class="note">Four kinds of lab: <b>built-in</b> simulations (from the code), <b>outside simulations</b> (any https link, e.g. PhET or GeoGebra), <b>hands-on guides</b> for real experiments, and <b>coding exercises</b> in Python that check students' answers automatically.</p><button class="btn y add">+ Add a lab</button></div>
    ${missing.length ? `<div class="out"><b>New simulation files found:</b> ${missing.map(s => E(s.title)).join(', ')}. <button class="btn sm reg">Add them to the site</button></div>` : ''}
    <div class="filters" style="margin:16px 0"><div class="fsearch">${STEM.ico('search')}<input type="search" class="labq" style="padding-left:36px" placeholder="Search labs" aria-label="Search labs" value="${E(labView.q)}"></div></div><p class="empty nolab" hidden>No lab matches. Try another word or subject.</p>
    ${STEM.state.subjects.map(s => { const labs = ui.labsOf(s.id, true), hid = labs.filter(l => !l.published).length; return `<details class="lgroup" data-s="${E(s.id)}" style="--c:${E(s.color)}"${labView.open.has(s.id) ? ' open' : ''}><summary><span class="lgt"><b>${E(s.name)}</b><small>${labs.length} lab${labs.length === 1 ? '' : 's'}${hid ? ` · ${hid} hidden` : ''}</small></span><span style="margin-left:auto">${STEM.ico('chev')}</span></summary>
      ${ui.table([{ h: 'Lab', v: l => `<b>${E(l.title)}</b> <span class="rsum" data-rsum="lab:${E(l.id)}" data-title="${E(l.title)}"></span><br><small class="muted">${E(l.id)} · ${({ builtin: 'built-in', embed: 'outside simulation', guide: 'hands-on guide', code: 'coding exercise' })[l.kind] || l.kind}</small>` },
        { h: 'Level', v: l => E(l.level || '') }, { h: 'Shown', v: l => l.published ? '<span class="badge ok">Visible</span>' : '<span class="badge soft">Hidden</span>' },
        { h: '', v: l => `<div class="row tight"><button class="btn ghost sm mv" data-id="${E(l.id)}" data-d="-1" aria-label="Move up">↑</button><button class="btn ghost sm mv" data-id="${E(l.id)}" data-d="1" aria-label="Move down">↓</button><button class="btn ghost sm tg" data-id="${E(l.id)}">${l.published ? 'Hide' : 'Show'}</button><button class="btn ghost sm ed" data-id="${E(l.id)}">Edit</button>${l.kind !== 'builtin' ? `<button class="btn ghost sm rm" data-id="${E(l.id)}">Delete</button>` : ''}</div>` }], labs, 'No labs yet.')}</details>`; }).join('')}`;
  // searching opens the subjects that have a match and hides the other rows; emptying the box puts the folded list back
  const box = el.querySelector('.labq'), groups = [...el.querySelectorAll('.lgroup')];
  const sift = () => { let any = !labView.q;
    groups.forEach(g => { let n = 0; g.querySelectorAll('tbody tr').forEach(r => { const hit = !labView.q || r.textContent.toLowerCase().includes(labView.q); r.style.display = hit ? '' : 'none'; n += hit; });
      g.hidden = !!labView.q && !n; g.open = labView.q ? n > 0 : labView.open.has(g.dataset.s); any = any || n > 0; });
    el.querySelector('.nolab').hidden = any; };
  groups.forEach(g => g.querySelector('summary').addEventListener('click', () => { if (!labView.q) labView.open[g.open ? 'delete' : 'add'](g.dataset.s); }));
  box.oninput = () => { labView.q = box.value.toLowerCase().trim(); sift(); }; if (labView.q) sift();
  const find = id => STEM.state.labs.find(l => l.id === id);
  el.querySelector('.add').onclick = () => labDialog();
  STEM.stars.fill(el);
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => labDialog(find(b.dataset.id)));
  el.querySelectorAll('.tg').forEach(b => b.onclick = async () => { const l = find(b.dataset.id); try { await store().saveLab({ ...l, published: !l.published }); refresh(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  el.querySelectorAll('.rm').forEach(b => b.onclick = async () => { if (!await ui.confirm('Delete this lab? Student progress on it will no longer count.', 'Delete', true)) return; try { await store().deleteLab(b.dataset.id); refresh(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  el.querySelectorAll('.mv').forEach(b => b.onclick = async () => {
    const l = find(b.dataset.id), list = ui.labsOf(l.subject_id, true), i = list.indexOf(l), j = i + +b.dataset.d; if (j < 0 || j >= list.length) return;
    [list[i], list[j]] = [list[j], list[i]];
    try { for (let k = 0; k < list.length; k++) if (list[k].position !== k + 1) await store().saveLab({ ...list[k], position: k + 1 }); refresh(); } catch (e) { ui.toast(ui.err(e), 'bad'); }
  });
  const reg = el.querySelector('.reg');
  if (reg) reg.onclick = async () => { try { for (const s of missing) await store().saveLab({ id: s.id, subject_id: s.subject, kind: 'builtin', title: s.title, level: s.level, blurb: s.blurb, instructions: '', embed_url: '', position: s.position ?? 50, published: true, ...(STEM.LAB_BRANCH[s.id] ? { branch: STEM.LAB_BRANCH[s.id] } : {}) }); ui.toast('Added'); refresh(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
}

function labDialog(l) {
  const isNew = !l; l = l || { id: '', subject_id: STEM.state.subjects[0].id, kind: 'embed', title: '', level: '', blurb: '', instructions: '', embed_url: '', published: true, position: 99 };
  const m = ui.modal(`<h3>${isNew ? 'Add a lab' : 'Edit lab'}</h3>
    <form class="stackform">
      ${isNew ? `<label>Kind<select name="kind"><option value="embed">Outside simulation (link)</option><option value="guide">Hands-on guide (instructions only)</option><option value="code">Coding exercise (Python)</option></select></label>` : `<p class="note">Kind: ${({ builtin: 'built-in simulation', embed: 'outside simulation', guide: 'hands-on guide', code: 'coding exercise (Python)' })[l.kind]}</p>`}
      <label>Subject<select name="subject_id">${STEM.state.subjects.map(s => `<option value="${E(s.id)}" ${s.id === l.subject_id ? 'selected' : ''}>${E(s.name)}</option>`).join('')}</select></label>
      <label>Title<input name="title" required maxlength="100" value="${E(l.title)}"></label>
      <label>Grade level<input name="level" maxlength="30" placeholder="e.g. Grade 9–10" value="${E(l.level)}"></label>
      <label>Branch (part of the subject, e.g. Electricity, Mechanics)<input name="branch" maxlength="40" list="branchList" value="${E(STEM.branchOf(l))}"><datalist id="branchList">${[...new Set(STEM.state.labs.map(STEM.branchOf).filter(Boolean))].map(b => `<option value="${E(b)}">`).join('')}</datalist></label>
      <label>Short description<textarea name="blurb" rows="2" maxlength="300">${E(l.blurb)}</textarea></label>
      <label class="kembed">Link to the simulation (https)<input name="embed_url" type="url" placeholder="https://phet.colorado.edu/sims/html/…" value="${E(l.embed_url)}"></label>
      <label class="kinstr">${l.kind === 'guide' ? 'Steps' : 'Task or instructions'} <small class="muted">(start lines with 1. 2. 3. for numbered steps)</small><textarea name="instructions" rows="6">${E(l.instructions)}</textarea></label>
      <label class="kcode">Starting code students see<textarea name="starter_code" rows="8" class="mono" spellcheck="false">${E(l.starter_code || '')}</textarea></label>
      <label class="kcode">Checks <small class="muted">(one per line, e.g. <code>assert add(2, 3) == 5, "add(2, 3) should be 5"</code>; the text after the comma is shown to the student)</small><textarea name="tests" rows="5" class="mono" spellcheck="false">${E(l.tests || '')}</textarea></label>
      <label class="check"><input type="checkbox" name="published" ${l.published ? 'checked' : ''}> Visible to students</label>
      <p class="note kembed">Good free sources: PhET (phet.colorado.edu, open a simulation and copy its HTML5 link), GeoGebra (geogebra.org, use the “embed” link).</p>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save lab</button></div>
    </form>`, { wide: true });
  const f = m.el.querySelector('form');
  const kind = () => isNew ? f.kind.value : l.kind;
  const sync = () => { m.el.querySelectorAll('.kembed').forEach(x => x.hidden = kind() !== 'embed'); m.el.querySelectorAll('.kcode').forEach(x => x.hidden = kind() !== 'code'); m.el.querySelector('.kinstr').hidden = kind() === 'builtin' && !l.instructions; };
  if (isNew) f.kind.onchange = sync; sync();
  m.el.querySelector('.c').onclick = m.close;
  f.onsubmit = async e => {
    e.preventDefault();
    const data = { ...l, kind: kind(), subject_id: f.subject_id.value, title: f.title.value.trim(), level: f.level.value.trim(), ...(f.branch.value.trim() !== STEM.branchOf(l) || l.branch !== undefined ? { branch: f.branch.value.trim() } : {}), blurb: f.blurb.value.trim(), instructions: f.instructions.value.trim(), embed_url: f.embed_url.value.trim(), published: f.published.checked };
    if (data.kind === 'code') { data.starter_code = f.starter_code.value; data.tests = f.tests.value.trim(); }
    if (data.kind === 'embed' && !/^https:\/\//i.test(data.embed_url)) { ui.toast('The link must start with https://', 'bad'); return; }
    if (isNew) { let id = slug(data.title) || 'lab', n = 2; while (STEM.state.labs.some(x => x.id === id) || STEM.state.subjects.some(x => x.id === id)) id = slug(data.title) + '-' + n++; data.id = id; data.position = ui.labsOf(data.subject_id, true).length + 1; }
    try { await store().saveLab(data); m.close(); ui.toast('Lab saved'); refresh(); } catch (err) { ui.toast(ui.err(err), 'bad'); }
  };
}

/* ---------- Subjects ---------- */
async function subjectsTab(el) {
  el.innerHTML = `<div class="row between"><p class="note">Each subject becomes a lab page and a menu item. Add physics, Earth science, coding or anything else.</p><button class="btn y add">+ Add a subject</button></div>
    ${ui.table([{ h: 'Subject', v: s => `<span class="dot" style="background:${s.color}"></span> <b>${E(s.name)}</b> <small class="muted">${E(s.am || '')}</small><br><small class="muted">${E(s.description)}</small>` },
      { h: 'Labs', v: s => ui.labsOf(s.id, true).length, cls: 'num' }, { h: 'AI tutor', v: s => s.ai_enabled !== false ? 'On' : 'Off' }, { h: 'Shown', v: s => s.published !== false ? '<span class="badge ok">Visible</span>' : '<span class="badge soft">Hidden</span>' },
      { h: '', v: s => `<div class="row tight"><button class="btn ghost sm ed" data-id="${E(s.id)}">Edit</button><button class="btn ghost sm rm" data-id="${E(s.id)}">Delete</button></div>` }], STEM.state.subjects)}`;
  const dlg = s => {
    const isNew = !s; s = s || { id: '', name: '', am: '', color: '#7a4fd6', description: '', published: true, position: STEM.state.subjects.length + 1 };
    const m = ui.modal(`<h3>${isNew ? 'Add a subject' : 'Edit subject'}</h3><form class="stackform">
      <label>Name<input name="name" required maxlength="40" value="${E(s.name)}"></label>
      <label>Name in Amharic (optional)<input name="am" maxlength="40" value="${E(s.am || '')}"></label>
      <label>Colour<input name="color" type="color" value="${E(s.color)}"></label>
      <label>Short description<textarea name="description" rows="2" maxlength="200">${E(s.description)}</textarea></label>
      <label>Order in menu<input name="position" type="number" min="0" value="${s.position || 0}"></label>
      <label class="check"><input type="checkbox" name="published" ${s.published !== false ? 'checked' : ''}> Visible</label>
      <label class="check"><input type="checkbox" name="ai_enabled" ${s.ai_enabled !== false ? 'checked' : ''}> AI tutor available in this subject</label>
      <label>Extra instructions for the AI tutor <small class="muted">(optional, e.g. "Follow the Ethiopian grade 10 chemistry textbook. Use Celsius.")</small><textarea name="ai_instructions" rows="3" maxlength="1500">${E(s.ai_instructions || '')}</textarea></label>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></form>`, { wide: true });
    const f = m.el.querySelector('form'); m.el.querySelector('.c').onclick = m.close;
    f.onsubmit = async e => {
      e.preventDefault();
      const d = { id: s.id || slug(f.name.value), name: f.name.value.trim(), am: f.am.value.trim(), color: f.color.value, description: f.description.value.trim(), position: +f.position.value || 0, published: f.published.checked, ai_enabled: f.ai_enabled.checked, ai_instructions: f.ai_instructions.value.trim() };
      if (!d.id) { ui.toast('Give the subject a name', 'bad'); return; }
      if (isNew && STEM.state.subjects.some(x => x.id === d.id)) { ui.toast('A subject with that name already exists', 'bad'); return; }
      try { await store().saveSubject(d); m.close(); ui.toast('Subject saved'); refresh(); } catch (err) { ui.toast(ui.err(err), 'bad'); }
    };
  };
  el.querySelector('.add').onclick = () => dlg();
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => dlg(STEM.state.subjects.find(s => s.id === b.dataset.id)));
  el.querySelectorAll('.rm').forEach(b => b.onclick = async () => {
    if (!await ui.confirm('Delete this subject and all its labs? Built-in simulation files are not deleted.', 'Delete', true)) return;
    try { await store().deleteSubject(b.dataset.id); refresh(); } catch (e) { ui.toast(ui.err(e), 'bad'); }
  });
}

/* ---------- Users ---------- */
async function usersTab(el) {
  const people = await store().listProfiles();
  el.innerHTML = `<div class="row between"><div class="row"><input type="search" class="uq" placeholder="Search" aria-label="Search users"><select class="ur" aria-label="Role"><option value="">All roles</option><option>student</option><option>teacher</option><option>admin</option><option value="pending">waiting for approval</option></select></div>
    <div class="row"><button class="btn ghost csvimp">⇪ Import students (CSV)</button><button class="btn ghost at">+ Add teachers</button><button class="btn y as">+ Add students</button></div></div><div class="ut"></div>`;
  el.querySelector('.csvimp').onclick = () => csvImport();
  const draw = () => {
    const q = el.querySelector('.uq').value.toLowerCase(), r = el.querySelector('.ur').value;
    const rows = people.filter(p => (!r || p.role === r) && (!q || (p.full_name + p.username).toLowerCase().includes(q))).sort((a, b) => a.role.localeCompare(b.role) || a.full_name.localeCompare(b.full_name));
    el.querySelector('.ut').innerHTML = ui.table([{ h: 'Name', v: p => `<b>${E(p.full_name)}</b><br><small class="muted">${E(p.username)}</small>` }, { h: 'Grade', v: p => E(p.grade) },
      { h: 'Age', v: p => `<select class="ageb" data-id="${E(p.id)}" aria-label="Age group for ${E(p.full_name)}" title="Children's full names are hidden from visitors" ${p.id === STEM.state.user.id ? 'disabled' : ''}>${[['', p.role === 'student' || p.role === 'pending' ? 'Child (not set)' : 'Not set'], ['under13', 'Under 13'], ['13to17', '13 to 17'], ['adult', 'Adult']].map(([v, t]) => `<option value="${v}" ${(p.age_band || '') === v ? 'selected' : ''}>${t}</option>`).join('')}</select>` },
      { h: 'Role', v: p => `<select class="role" data-id="${E(p.id)}" aria-label="Role for ${E(p.full_name)}" ${p.id === STEM.state.user.id ? 'disabled' : ''}>${['student', 'teacher', 'educator', 'admin', 'pending'].map(x => `<option value="${x}" ${x === p.role ? 'selected' : ''}>${({ pending: 'waiting', educator: 'independent teacher', teacher: 'school teacher' })[x] || x}${x === 'student' && p.independent ? ' (independent)' : ''}</option>`).join('')}</select>` },
      { h: 'Created', v: p => fmtDate(p.created_at) },
      { h: '', v: p => p.id === STEM.state.user.id ? '<small class="muted">You</small>' : `<div class="row tight">${p.role === 'student' ? `<a class="btn ghost sm" href="#student-${E(p.id)}">Report</a>` : ''}<button class="btn ghost sm rp" data-id="${E(p.id)}">Reset password</button><button class="btn ghost sm del" data-id="${E(p.id)}">Delete</button></div>` }], rows);
    el.querySelectorAll('.role').forEach(s => s.onchange = async () => { try { await store().manageUsers({ action: 'role', user_id: s.dataset.id, role: s.value }); people.find(p => p.id === s.dataset.id).role = s.value; ui.toast('Role changed'); } catch (e) { ui.toast(ui.err(e), 'bad'); draw(); } });
    el.querySelectorAll('.ageb').forEach(s => s.onchange = async () => { try { await store().setAgeBand(s.dataset.id, s.value || null); people.find(p => p.id === s.dataset.id).age_band = s.value || null; ui.toast('Saved'); } catch (e) { ui.toast(ui.err(e), 'bad'); draw(); } });
    el.querySelectorAll('.rp').forEach(b => b.onclick = async () => { const p = people.find(x => x.id === b.dataset.id); if (!await ui.confirm(`Make a new password for ${p.full_name}?`, 'Reset')) return; try { const r = await store().manageUsers({ action: 'reset', user_id: p.id }); STEM.showSlips([{ ...p, password: r.password }]); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
    el.querySelectorAll('.del').forEach(b => b.onclick = async () => { const p = people.find(x => x.id === b.dataset.id); if (!await ui.confirm(`Delete ${p.full_name}'s account and all their results? This cannot be undone.`, 'Delete', true)) return; try { await store().manageUsers({ action: 'delete', user_id: p.id }); people.splice(people.indexOf(p), 1); draw(); ui.toast('Deleted'); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  };
  el.querySelector('.uq').oninput = draw; el.querySelector('.ur').onchange = draw; draw();
  const settings = await store().getSettings().catch(() => ({}));
  const tc = settings.teacher_code || null, pending = people.filter(p => p.role === 'pending');
  el.insertAdjacentHTML('afterbegin', `${pending.length ? `<div class="card approvals"><h3>⏳ Waiting for approval <span class="badge">${pending.length}</span></h3><p class="note">They signed up as teachers without their school's teacher code. Approve only people you know are teachers: teachers can see student names and results.</p>
      <ul class="plist">${pending.map(p => `<li><span class="av">${E((p.full_name || '?')[0])}</span><span><b>${E(p.full_name)}</b> <small class="muted">${E(p.username)}${p.grade ? ' · teaches ' + E(p.grade) : ''} · signed up ${fmtDate(p.created_at)}</small></span><span class="row tight">${p.via ? `<small class="badge soft">${E(p.via === 'google' ? 'Google' : 'self sign-up')}</small><button class="btn sm ghost apvs" data-id="${E(p.id)}">Approve as student</button>` : ''}<button class="btn sm y apv" data-id="${E(p.id)}">${p.via ? 'Approve as teacher' : 'Approve'}</button><button class="btn sm ghost rjt" data-id="${E(p.id)}">Reject</button></span></li>`).join('')}</ul></div>` : ''}
    <div class="out signupset"><label class="check"><input type="checkbox" class="sgn" ${(settings.signup || {}).enabled === false ? '' : 'checked'}> Students may create their own account with a class code (on the login page)</label>
    <label class="check"><input type="checkbox" class="tsg" ${tc && tc.enabled === false ? '' : 'checked'}> Teachers may sign up at their school (they type their school's teacher code, or wait for the school's admins to approve them)</label>
      <p class="note">Each school has its own teacher code, in My school → How people join.</p>
    ${[['educator_signup', 'Independent teachers may sign up'], ['school_signup', 'Schools may ask to join'], ['tutor_signup', 'Tutors may sign up (the Supademy team still checks each one)'], ['parent_signup', 'Parents may sign up']].map(([k, t]) => `<label class="check"><input type="checkbox" class="sgx" data-k="${k}" ${(settings[k] || {}).enabled === false ? '' : 'checked'}> ${t}</label>`).join('')}</div>`);
  el.querySelectorAll('.apv').forEach(b => b.onclick = async () => { try { await store().manageUsers({ action: 'role', user_id: b.dataset.id, role: 'teacher' }); ui.toast('Approved: they can now log in as a teacher'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  el.querySelectorAll('.apvs').forEach(b => b.onclick = async () => { try { await store().manageUsers({ action: 'role', user_id: b.dataset.id, role: 'student' }); ui.toast('Approved as a student'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  el.querySelectorAll('.rjt').forEach(b => b.onclick = async () => { const p = people.find(x => x.id === b.dataset.id); if (!await ui.confirm(`Reject and delete the account of ${p.full_name}?`, 'Reject', true)) return; try { await store().manageUsers({ action: 'delete', user_id: p.id }); ui.toast('Rejected'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  // the platform-wide switch for teacher sign-up (the codes themselves belong to each school)
  el.querySelector('.tsg').onchange = async e => { try { await store().saveSettings('teacher_code', { enabled: e.target.checked }); ui.toast(e.target.checked ? 'Teacher sign-up is on' : 'Teacher sign-up is off'); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  el.querySelectorAll('.sgx').forEach(c => c.onchange = async e => { try { await store().saveSettings(c.dataset.k, { enabled: e.target.checked }); ui.toast((e.target.checked ? 'Turned on: ' : 'Turned off: ') + c.parentElement.textContent.trim().split(' (')[0]); } catch (er) { ui.toast(ui.err(er), 'bad'); e.target.checked = !e.target.checked; } });
  el.querySelector('.sgn').onchange = async e => { try { await store().saveSettings('signup', { enabled: e.target.checked }); ui.toast(e.target.checked ? 'Student sign-up is on' : 'Student sign-up is off'); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  el.querySelector('.as').onclick = () => STEM.addUsersDialog('student');
  el.querySelector('.at').onclick = () => STEM.addUsersDialog('teacher');
}

/* ---------- AI tutor settings ---------- */
async function aiTab(el) {
  const [settings, usage, people] = await Promise.all([store().getSettings(), store().aiUsage().catch(() => []), store().listProfiles()]);
  const ai = { enabled: true, student_daily: 20, teacher_daily: 100, ...(settings.ai || {}) };
  const who = id => people.find(p => p.id === id) || { full_name: '?', role: '' };
  const total = usage.reduce((t, u) => t + u.count, 0);
  el.innerHTML = `<div class="grid2 top"><form class="card stackform aiform">
      <h3>Settings</h3>
      <label class="check"><input type="checkbox" name="enabled" ${ai.enabled ? 'checked' : ''}> AI tutor switched on for the whole site</label>
      <label>Questions per student per day<input name="student_daily" type="number" min="0" max="500" value="${ai.student_daily}"></label>
      <label>Questions per teacher per day <small class="muted">(includes generating exam questions)</small><input name="teacher_daily" type="number" min="0" max="2000" value="${ai.teacher_daily}"></label>
      <p class="note">Turn the tutor on or off for one subject, and give it subject instructions, in the Subjects tab.</p>
      <button class="btn y">Save settings</button></form>
    <div><h3>Today</h3><div class="stats"><div class="stat"><small>Questions asked today</small><b>${total}</b></div><div class="stat"><small>People using it</small><b>${usage.length}</b></div></div>
      ${ui.table([{ h: 'Name', v: u => E(who(u.user_id).full_name) }, { h: 'Role', v: u => E(who(u.user_id).role) }, { h: 'Questions', v: u => u.count, cls: 'num' }], [...usage].sort((a, b) => b.count - a.count).slice(0, 30), store().mode === 'demo' ? 'Usage appears here on the live site.' : 'No one has used the tutor today.')}
      <p class="note">Each question costs a small number of Netlify credits. Check your balance in Netlify → Billing. Lower the daily limits if credits run low.</p></div></div>`;
  let models = JSON.parse(JSON.stringify(settings.ai_models || STEM.DEFAULT_AI_MODELS));
  el.insertAdjacentHTML('beforeend', `<h3 class="sec">AI models in AI Studio</h3>
    <p class="note">Students choose from these models in AI Studio. Netlify AI Gateway provides Anthropic (Claude), OpenAI (ChatGPT) and Google (Gemini) with no API keys. Model names change over time: check Netlify's AI Gateway documentation for current names. "Teachers only" hides a model from students, which is useful for more expensive models.</p>
    <div class="mtable"></div><div class="row between"><button class="btn ghost addm">+ Add model</button><button class="btn y savem">Save models</button></div>`);
  const drawM = () => {
    el.querySelector('.mtable').innerHTML = `<div class="tablewrap"><table><thead><tr><th>Name shown</th><th>Provider</th><th>Model name</th><th>On</th><th>Teachers only</th><th>Live status</th><th></th></tr></thead><tbody>${models.map((m, i) => `<tr data-i="${i}">
      <td><input class="ml" value="${E(m.label)}" aria-label="Name shown"></td>
      <td><select class="mp" aria-label="Provider">${['anthropic', 'openai', 'gemini'].map(p => `<option ${p === m.provider ? 'selected' : ''}>${p}</option>`).join('')}</select></td>
      <td><input class="mm mono" value="${E(m.model)}" aria-label="Model name"></td>
      <td><input type="checkbox" class="me" ${m.enabled !== false ? 'checked' : ''} aria-label="On"></td>
      <td><input type="checkbox" class="ms" ${m.staff_only ? 'checked' : ''} aria-label="Teachers only"></td>
      <td><span class="mstat" data-k="${E(m.key)}"></span></td><td><button class="btn ghost sm rmm">Remove</button></td></tr>`).join('')}</tbody></table></div>`;
    el.querySelectorAll('.mtable tr[data-i]').forEach(tr => { const m = models[+tr.dataset.i];
      tr.querySelector('.ml').oninput = e => m.label = e.target.value; tr.querySelector('.mp').onchange = e => m.provider = e.target.value;
      tr.querySelector('.mm').oninput = e => m.model = e.target.value.trim(); tr.querySelector('.me').onchange = e => m.enabled = e.target.checked;
      tr.querySelector('.ms').onchange = e => m.staff_only = e.target.checked; tr.querySelector('.rmm').onclick = () => { models.splice(+tr.dataset.i, 1); drawM(); }; });
  };
  drawM();
  // Which saved models the live site can really use (a provider listed here may still be switched off in Netlify AI Gateway)
  const status = async () => { if (store().mode !== 'live') return; try { const r = await store().ai({ mode: 'models', all: true });
    (r.models || []).forEach(x => { const c = el.querySelector(`.mstat[data-k="${CSS.escape(x.key)}"]`); if (c) c.innerHTML = x.available ? '<span class="badge ok">Ready</span>' : `<span class="badge bad" title="${E(x.why)}">Not available</span><small class="muted"> ${E(x.why)}</small>`; }); } catch (e) { el.querySelectorAll('.mstat').forEach(c => c.innerHTML = `<small class="muted">${E(ui.err(e))}</small>`); } };
  status();
  el.querySelector('.addm').onclick = () => { models.push({ key: 'model-' + Date.now().toString(36), label: 'New model', provider: 'anthropic', model: '', enabled: true, staff_only: false }); drawM(); };
  el.querySelector('.savem').onclick = async () => {
    const clean = models.filter(m => m.label.trim() && m.model.trim()).map(m => ({ ...m, key: m.key || slug(m.label) }));
    try { await store().saveSettings('ai_models', clean); ui.toast('Models saved'); } catch (e) { ui.toast(ui.err(e), 'bad'); }
  };
  const f = el.querySelector('.aiform');
  f.onsubmit = async e => { e.preventDefault(); try { await store().saveSettings('ai', { enabled: f.enabled.checked, student_daily: Math.max(0, +f.student_daily.value || 0), teacher_daily: Math.max(0, +f.teacher_daily.value || 0) }); ui.toast('AI settings saved'); } catch (err) { ui.toast(ui.err(err), 'bad'); } };
}

/* ---------- Notices ---------- */
async function newsTab(el) {
  const news = await store().getNews();
  el.innerHTML = `<div class="row between"><p class="note">Notices show on the home page and the Club page, newest first.</p><button class="btn y add">+ New notice</button></div>
    ${ui.table([{ h: 'Date', v: n => fmtDate(n.date) }, { h: 'Notice', v: n => `<b>${E(n.title)}</b>${n.tag ? ` <span class="badge soft">${E(n.tag)}</span>` : ''}<br><small class="muted">${E(n.body).slice(0, 140)}</small>` },
      { h: '', v: n => `<div class="row tight"><button class="btn ghost sm ed" data-id="${E(n.id)}">Edit</button><button class="btn ghost sm rm" data-id="${E(n.id)}">Delete</button></div>` }], news, 'No notices yet.')}`;
  const dlg = n => {
    n = n || { date: new Date().toISOString().slice(0, 10), tag: '', title: '', body: '', link: '', link_text: '' };
    const m = ui.modal(`<h3>${n.id ? 'Edit notice' : 'New notice'}</h3><form class="stackform">
      <div class="grid2"><label>Date<input name="date" type="date" required value="${E(n.date)}"></label><label>Tag (optional)<input name="tag" maxlength="20" placeholder="Meeting, Exam, News" value="${E(n.tag)}"></label></div>
      <label>Title<input name="title" required maxlength="120" value="${E(n.title)}"></label>
      <label>Message<textarea name="body" rows="4" maxlength="1000">${E(n.body)}</textarea></label>
      <div class="grid2"><label>Link (optional)<input name="link" placeholder="#chemistry or https://…" value="${E(n.link)}"></label><label>Link text<input name="link_text" maxlength="40" value="${E(n.link_text)}"></label></div>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save notice</button></div></form>`, { wide: true });
    const f = m.el.querySelector('form'); m.el.querySelector('.c').onclick = m.close;
    f.onsubmit = async e => { e.preventDefault(); const d = { ...(n.id ? { id: n.id } : {}), date: f.date.value, tag: f.tag.value.trim(), title: f.title.value.trim(), body: f.body.value.trim(), link: f.link.value.trim(), link_text: f.link_text.value.trim() };
      try { await store().saveNews(d); m.close(); ui.toast('Notice saved'); STEM.route(); } catch (err) { ui.toast(ui.err(err), 'bad'); } };
  };
  el.querySelector('.add').onclick = () => dlg();
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => dlg(news.find(n => n.id === b.dataset.id)));
  el.querySelectorAll('.rm').forEach(b => b.onclick = async () => { if (!await ui.confirm('Delete this notice?', 'Delete', true)) return; try { await store().deleteNews(b.dataset.id); STEM.route(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
}
})();
