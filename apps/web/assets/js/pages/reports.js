/* Guided lab reports: a "Lab report" drawer under every lab and studio.
   Students write a hypothesis and method, add snapshots and data from their run, write a conclusion,
   then print it as a PDF, save it to their profile, or hand it in for a class challenge.
   Drafts are kept in this browser (work offline); saving needs a login.
   Also here: the #reports and #report-<id> pages, and the offline "progress file" for shared school computers. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const DKEY = id => 'branaReport:' + id;
const loadDraft = id => { try { return JSON.parse(localStorage.getItem(DKEY(id)) || 'null'); } catch (e) { return null; } };
const saveDraft = (id, d) => { try { localStorage.setItem(DKEY(id), JSON.stringify(d)); } catch (e) { if (d.results && d.results.length) { STEM.ui.toast('This browser is full: remove a snapshot', 'bad'); } } };
const blank = lab => ({ id: null, lab_id: lab.id, title: `${lab.title}: lab report`, hypothesis: '', method: '', results: [], conclusion: '', shared: false });

// a picture of the lab: the biggest canvas in the lab, as a small JPEG
const snapshot = article => {
  const cvs = [...article.querySelectorAll('canvas')].filter(c => c.width > 50 && c.height > 50).sort((a, b) => b.width * b.height - a.width * a.height);
  if (!cvs.length) return null;
  const src = cvs[0].__snap ? cvs[0].__snap() : cvs[0], scale = Math.min(1, 720 / src.width), out = document.createElement('canvas');
  out.width = Math.round(src.width * scale); out.height = Math.round(src.height * scale);
  const c = out.getContext('2d'); c.fillStyle = '#fff'; c.fillRect(0, 0, out.width, out.height); c.drawImage(src, 0, 0, out.width, out.height);
  try { return out.toDataURL('image/jpeg', 0.72); } catch (e) { return null; }
};
const tableOf = article => { const b = article.querySelector('.klog'); const L = b && b.__log; return L && L.rows.length ? { type: 'table', cols: ['#', ...L.cols], rows: L.rows.map((r, i) => [i + 1, ...r]).slice(-60) } : null; };

const itemHTML = (it, i, edit) => it.type === 'image'
  ? `<figure class="rimg"><img src="${E(it.src)}" alt="Snapshot of the simulation"><figcaption>${edit ? `<input class="cap" data-i="${i}" maxlength="140" placeholder="Caption: what does this show?" value="${E(it.caption || '')}">` : E(it.caption || '')}</figcaption>${edit ? `<button type="button" class="linkbtn rdel" data-i="${i}">Remove</button>` : ''}</figure>`
  : `<div class="rtable"><div class="scroll"><table class="ktable"><thead><tr>${it.cols.map(c => `<th>${E(c)}</th>`).join('')}</tr></thead><tbody>${it.rows.map(r => `<tr>${r.map(v => `<td>${E(v)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>${edit ? `<button type="button" class="linkbtn rdel" data-i="${i}">Remove table</button>` : ''}</div>`;
const reportHTML = (r, who) => `<article class="reportdoc">
  <header><p class="rkind">Lab report · ${E(STEM.CONFIG.clubName)}</p><h1>${E(r.title || 'Lab report')}</h1>
    <p class="rmeta">${who ? E(who) + ' · ' : ''}${E((STEM.state.labs.find(l => l.id === r.lab_id) || {}).title || r.lab_id || '')} · ${ui.fmtDate((r.updated_at || new Date().toISOString()).slice(0, 10))}</p></header>
  <section><h2>1. Hypothesis</h2>${ui.richText(r.hypothesis) || '<p class="muted">–</p>'}</section>
  ${r.method ? `<section><h2>2. Method</h2>${ui.richText(r.method)}</section>` : ''}
  <section><h2>${r.method ? 3 : 2}. Results</h2>${(r.results || []).map((it, i) => itemHTML(it, i, false)).join('') || '<p class="muted">No snapshots or data added.</p>'}</section>
  <section><h2>${r.method ? 4 : 3}. Conclusion</h2>${ui.richText(r.conclusion) || '<p class="muted">–</p>'}</section></article>`;
const printReport = (r, who) => {
  const sheet = document.createElement('div'); sheet.className = 'printsheet'; sheet.innerHTML = reportHTML(r, who);
  document.body.appendChild(sheet); document.body.classList.add('printing-report');
  const done = () => { document.body.classList.remove('printing-report'); sheet.remove(); window.removeEventListener('afterprint', done); };
  window.addEventListener('afterprint', done);
  setTimeout(() => { window.print(); setTimeout(done, 1500); }, 300); // images need a moment to decode
};

STEM.reports = {
  print: printReport, html: reportHTML,
  attach(article, lab) {
    if (article.querySelector('.lreport')) return;
    article.insertAdjacentHTML('beforeend', `<details class="lreport"><summary><span>Lab report</span><small>Write up your experiment: hypothesis, snapshots, data and conclusion</small></summary><div class="lrbody"></div></details>`);
    const det = article.querySelector('.lreport'), body = det.querySelector('.lrbody');
    let r = null;
    det.addEventListener('toggle', () => { if (det.open && !r) { r = loadDraft(lab.id) || blank(lab); draw(); } });
    const persist = () => saveDraft(lab.id, r);
    const draw = () => {
      const u = STEM.state.user;
      body.innerHTML = `<div class="rform">
        <label><b>Title</b><input class="rt" maxlength="150" value="${E(r.title)}"></label>
        <label><b>1. Hypothesis</b><small class="note">What do you think will happen, and why? “If I … then … because …”</small><textarea class="rh" rows="3" maxlength="4000">${E(r.hypothesis)}</textarea></label>
        <label><b>2. Method</b> <small class="note">(optional) What did you change, what did you measure, what did you keep the same?</small><textarea class="rm" rows="3" maxlength="4000">${E(r.method)}</textarea></label>
        <div><b>3. Results</b><div class="row tight"><button type="button" class="btn ghost sm rsnap">📷 Add a snapshot of the lab</button><button type="button" class="btn ghost sm rdata">📊 Add my data table</button></div>
          <div class="ritems">${r.results.map((it, i) => itemHTML(it, i, true)).join('')}</div></div>
        <label><b>4. Conclusion</b><small class="note">Was your hypothesis right? Use your data as evidence. What would you test next?</small><textarea class="rc" rows="3" maxlength="4000">${E(r.conclusion)}</textarea></label>
        <div class="row"><button type="button" class="btn ghost rprint">🖨 Print or save as PDF</button>
          ${u ? `<button type="button" class="btn y rsave">${r.id ? 'Save changes' : 'Save to my profile'}</button><label class="check"><input type="checkbox" class="rshare" ${r.shared ? 'checked' : ''}> Show on my shared CV</label>` : '<a class="btn ghost" href="#login">Log in to save it to your profile</a>'}
          ${u && u.role === 'student' ? '<button type="button" class="btn ghost rhand">Hand in for a challenge</button>' : ''}
          <button type="button" class="linkbtn rnew">Start a new report</button></div>
        <p class="note rstate">${r.id ? 'Saved to your profile. ' : ''}Your draft is kept in this browser, even offline.</p></div>`;
      const bind = (sel, k) => body.querySelector(sel).addEventListener('input', e => { r[k] = e.target.value; persist(); });
      bind('.rt', 'title'); bind('.rh', 'hypothesis'); bind('.rm', 'method'); bind('.rc', 'conclusion');
      body.querySelectorAll('.cap').forEach(i => i.addEventListener('input', () => { r.results[+i.dataset.i].caption = i.value; persist(); }));
      body.querySelectorAll('.rdel').forEach(b => b.onclick = () => { r.results.splice(+b.dataset.i, 1); persist(); draw(); });
      body.querySelector('.rsnap').onclick = () => { if (r.results.filter(x => x.type === 'image').length >= 4) return ui.toast('Up to 4 snapshots per report', 'bad'); const src = snapshot(article); if (!src) return ui.toast('This lab has no picture to capture', 'bad'); r.results.push({ type: 'image', src, caption: '' }); persist(); draw(); if (STEM.sound) STEM.sound.play('click'); };
      body.querySelector('.rdata').onclick = () => { const t = tableOf(article); if (!t) return ui.toast('Record some data in the lab’s data log first', 'bad'); r.results.push(t); persist(); draw(); };
      body.querySelector('.rprint').onclick = () => printReport(r, u ? u.full_name : '');
      body.querySelector('.rnew').onclick = async () => { if (!(await ui.confirm('Start a new, empty report? (A saved report stays on your profile.)', 'New report'))) return; r = blank(lab); persist(); draw(); };
      const sv = body.querySelector('.rsave'); if (sv) sv.onclick = async () => { sv.disabled = true; try { r.shared = body.querySelector('.rshare').checked; const row = await store().saveReport({ ...r }); r.id = row.id; persist(); ui.toast('Report saved to your profile'); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); sv.disabled = false; } };
      const hb = body.querySelector('.rhand'); if (hb) hb.onclick = () => handIn(r, lab, () => { persist(); draw(); });
    };
  }
};

// Hand a report in for one of the student's "report" challenges on this lab
async function handIn(r, lab, after) {
  let list = [];
  try { const classes = await store().listClasses(); for (const c of classes) { (await store().listChallenges(c.id)).filter(x => x.kind === 'report' && (!x.lab_id || x.lab_id === lab.id)).forEach(x => list.push({ ...x, cname: c.name })); } } catch (e) { return ui.toast(ui.err(e), 'bad'); }
  if (!list.length) return ui.toast('No report challenge for this lab in your classes', 'bad');
  const m = ui.modal(`<h3>Hand in your report</h3><label>Challenge<select class="hc">${list.map(x => `<option value="${E(x.id)}">${E(x.title)} (${E(x.cname)})</option>`).join('')}</select></label><div class="row end"><button class="btn ghost c">Cancel</button><button class="btn y ok">Hand in</button></div>`);
  m.el.querySelector('.c').onclick = m.close;
  m.el.querySelector('.ok').onclick = async () => { try { if (!r.id) { const row = await store().saveReport({ ...r }); r.id = row.id; } await store().submitChallenge(m.el.querySelector('.hc').value, { report_id: r.id }); m.close(); ui.toast('Handed in. Your teacher will mark it.'); after(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
}

STEM.pages.push({
  name: 'reports', match: r => r === 'reports' ? {} : null, roles: ['student', 'teacher', 'admin', 'pending', 'educator'],
  async render(el) {
    el.innerHTML = ui.band('My lab reports', 'Write a report from the “Lab report” drawer under any lab.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const list = await store().listReports(), w = el.querySelector('.band:last-child .wrap');
    w.innerHTML = list.length ? `<ul class="list">${list.map(r => `<li><a href="#report-${E(r.id)}"><div><b>${E(r.title || 'Lab report')}</b><small>${E((STEM.state.labs.find(l => l.id === r.lab_id) || {}).title || '')} · ${ui.fmtDate(String(r.updated_at).slice(0, 10))}${r.shared ? ' · on my CV' : ''}</small></div></a></li>`).join('')}</ul>` : '<p class="empty">No reports yet. Open any lab, then the “Lab report” drawer under it.</p>';
  }
});
STEM.pages.push({
  name: 'report', match: r => r.startsWith('report-') ? { id: r.slice(7) } : null,
  async render(el, { id }) {
    let r; try { r = await store().getReport(id); } catch (e) { el.innerHTML = ui.band('Report not found', 'It may be private.') + '<div class="band"><div class="wrap"><a class="btn" href="#home">Go home</a></div></div>'; return; }
    const me = STEM.state.user, mine = me && me.id === r.user_id;
    el.innerHTML = `<div class="band"><div class="wrap narrow"><div class="row noprint">${mine ? '<a class="btn ghost" href="#reports">← My reports</a>' : ''}<button class="btn y pr">🖨 Print or save as PDF</button>${mine ? `<a class="btn ghost" href="#${E(r.lab_id)}">Open the lab</a><button class="btn ghost del">Delete</button>` : ''}</div>${reportHTML(r, r.author_name)}</div></div>`;
    el.querySelector('.pr').onclick = () => window.print();
    const d = el.querySelector('.del'); if (d) d.onclick = async () => { if (!(await ui.confirm('Delete this report?', 'Delete', true))) return; await store().deleteReport(id); STEM.at.hash = 'reports'; };
  }
});

/* ---------- Offline progress file (shared school computers with poor internet) ----------
   Lab time that could not be saved is queued in this browser and sent when the internet comes back.
   Students can also download everything to a file and load it on another computer. */
const PKEY = window.STEM_TRY ? 'tryPending' : 'branaPending';
const getQ = () => { try { return JSON.parse(localStorage.getItem(PKEY) || '[]'); } catch (e) { return []; } };
const setQ = q => { try { localStorage.setItem(PKEY, JSON.stringify(q.slice(-500))); } catch (e) {} };
STEM.offline = {
  queue(row) { const u = STEM.state.user; if (!u) return; setQ([...getQ(), { ...row, user: u.username, at: Date.now() }]); },
  pending: () => getQ().length,
  async flush() {
    const u = STEM.state.user; if (!u || !navigator.onLine) return 0;
    const q = getQ(), mineNow = q.filter(x => x.user === u.username), rest = q.filter(x => x.user !== u.username); let sent = 0;
    for (const x of mineNow) { try { await store().trackLab(x.lab, x.subject, x.kind, x.secs, x.inter); sent++; } catch (e) { rest.push(x); } }
    setQ(rest); return sent;
  },
  exportFile() {
    const u = STEM.state.user, drafts = {};
    try { for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k && k.startsWith('branaReport:')) drafts[k.slice(12)] = JSON.parse(localStorage.getItem(k)); } } catch (e) {}
    let tried = {}; try { tried = JSON.parse(localStorage.getItem('stemTried') || '{}'); } catch (e) {}
    const data = { app: 'brana-stem', version: 1, user: u ? u.username : '', exported_at: new Date().toISOString(), pending: getQ().filter(x => !u || x.user === u.username), tried, drafts };
    ui.download(`progress-${u ? u.username : 'guest'}-${new Date().toISOString().slice(0, 10)}.json`, JSON.stringify(data), 'application/json');
  },
  importFile() {
    const inp = document.createElement('input'); inp.type = 'file'; inp.accept = '.json,application/json';
    inp.onchange = async () => { const f = inp.files && inp.files[0]; if (!f) return;
      try { const d = JSON.parse(await f.text()); if (d.app !== 'brana-stem') throw new Error('This is not a Supademy progress file');
        const u = STEM.state.user; if (u && d.user && d.user !== u.username && !(await ui.confirm(`This file belongs to “${d.user}”, but you are logged in as “${u.username}”. Load it anyway?`, 'Load'))) return;
        let tried = {}; try { tried = JSON.parse(localStorage.getItem('stemTried') || '{}'); } catch (e) {}
        try { localStorage.setItem('stemTried', JSON.stringify({ ...tried, ...(d.tried || {}) })); } catch (e) {}
        Object.entries(d.drafts || {}).forEach(([k, v]) => { if (!loadDraft(k)) saveDraft(k, v); });
        const known = new Set(getQ().map(x => x.lab + x.at)); setQ([...getQ(), ...(d.pending || []).filter(x => !known.has(x.lab + x.at)).map(x => ({ ...x, user: u ? u.username : x.user }))]);
        const sent = await STEM.offline.flush();
        ui.toast(`Progress file loaded${sent ? `: ${sent} lab session${sent === 1 ? '' : 's'} saved to your account` : ''}.`);
      } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    inp.click();
  },
  card: () => `<div class="card progfile"><h3>Progress file</h3><p class="note">On a shared computer with poor internet? Lab time that could not be saved waits in this browser (<b class="pq">${getQ().length}</b> waiting) and is sent when you are back online. You can also take it to another computer as a file.</p>
    <div class="row"><button class="btn ghost sm pexp">Download my progress file</button><button class="btn ghost sm pimp">Load a progress file</button><button class="btn ghost sm psend">Send waiting progress now</button></div></div>`,
  wire(root) { const b = (s, f) => { const x = root.querySelector(s); if (x) x.onclick = f; };
    b('.pexp', () => STEM.offline.exportFile()); b('.pimp', () => STEM.offline.importFile());
    b('.psend', async () => { const n = await STEM.offline.flush(); ui.toast(n ? `${n} saved` : getQ().length ? 'Still offline: try again later' : 'Nothing waiting'); const q = root.querySelector('.pq'); if (q) q.textContent = getQ().length; }); }
};
window.addEventListener('online', () => STEM.offline.flush());
})();
