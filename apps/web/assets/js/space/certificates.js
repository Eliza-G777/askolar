/* Certificates (contract F): the list, one certificate (a card on a phone, A4 on paper), the public check (/v/CODE on the live site), and the share picture.
   Loaded by name from the stubs in pages/account.js. Words of the new lines: lang/cert-words.js.
   STEM.shareCard({ title, line, name, look, link, file }) is for every page that wants a picture to share (contract F).
   STEM.certs.collectCourse(courseId) and STEM.certs.collectProject(projectId) ask for the certificate of a finished course or a published project. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, fmtDate = ui.fmtDate;
const subj = id => STEM.state.subjects.find(s => s.id === id) || { name: id, color: '#888' };
const me = () => STEM.state.user;
const isChild = u => !!u && (u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role));
const first = n => String(n || '').trim().split(/\s+/)[0];
const kindOf = c => c.kind || (String(c.subject_id).startsWith('competition:') ? 'competition' : String(c.subject_id).startsWith('course:') ? 'course' : String(c.subject_id).startsWith('project:') ? 'project' : 'level');
const NTH = { 1: 'First place', 2: 'Second place', 3: 'Third place' };
const link = c => ui.shareUrl('verify-' + c.code);   // on the live site: /v/CODE, the card a chat app shows (netlify/functions/card.mjs)

/* what the certificate says it was for */
const reason = (c, subjName) => { const k = kindOf(c);
  if (k === 'competition') return `${NTH[c.place] || (c.level === 2 ? 'For reaching the last round' : 'For taking part')}${c.team ? ', with the team ' + c.team : ''}.`;
  if (k === 'course') return 'For finishing every lesson of the course.';
  if (k === 'project') return 'For making a project and publishing it.';
  const r = c.subject_id === 'all' ? STEM.LEVELS.scholar.rule : STEM.LEVELS[c.level].rule; return `For this: ${r.charAt(0).toLowerCase() + r.slice(1)}.`; };
const heading = c => { const k = kindOf(c);
  if (k === 'competition') return [ui.levelName(c.subject_id, c.level), c.title];
  if (k === 'course') return ['Course finished', c.title];
  if (k === 'project') return ['Published project', c.title];
  return [ui.levelName(c.subject_id, c.level), c.subject_id === 'all' ? '' : subj(c.subject_id).name]; };
const kindLine = c => ({ level: 'Certificate of achievement', competition: 'Competition certificate', course: 'Course certificate', project: 'Project certificate' })[kindOf(c)];

const STYLE = `.c2w{container-type:inline-size;max-width:1000px;margin:16px auto 0}.cert2{background:#fff;color:#101a3a;aspect-ratio:1.414/1;padding:3.4cqw;display:flex;font-size:1.7cqw;line-height:1.35}
.cert2 .c2i{flex:1;border:.25cqw solid var(--lc);padding:3.6cqw 5cqw;display:grid;grid-template-rows:auto 1fr auto;gap:2cqw}
.cert2 .c2t{display:flex;align-items:center;gap:1.4cqw;font-weight:700;font-size:2.2cqw}.cert2 .c2t svg{width:4.6cqw;height:4.6cqw}.cert2 .c2t small{margin-inline-start:auto;font-weight:500;font-size:1.7cqw;color:#4a5578}
.cert2 .c2m{display:flex;flex-direction:column;justify-content:center;gap:1.1cqw}.cert2 .c2k{margin:0;color:#4a5578;font-size:1.8cqw}
.cert2 .c2l{margin:0;font-size:6cqw;line-height:1.05;font-weight:700;color:var(--lc)}.cert2 .c2l span{display:block;font-size:.42em;color:#101a3a;font-weight:600;margin-top:.5cqw}
.cert2 .c2n{margin:1.4cqw 0 0;font-size:4.4cqw;font-weight:600;line-height:1.1}.cert2 .c2r{margin:0;max-width:62cqw;color:#2a3558;font-size:1.9cqw}
.cert2 .c2f{display:flex;align-items:flex-end;gap:3cqw;border-top:1px solid #c5cbdb;padding-top:1.6cqw}.cert2 .c2f>div{display:grid;gap:.3cqw}.cert2 .c2f small{color:#4a5578;font-size:1.5cqw}
.cert2 .c2f b{font-size:1.9cqw}.cert2 .c2f>.c2q{margin-inline-start:auto;display:flex;gap:1.4cqw;align-items:center;text-align:end}.cert2 .c2q>div{display:grid;gap:.3cqw}.cert2 .c2q svg{width:11cqw;height:11cqw;flex:none;border:1px solid #c5cbdb}
@container (max-width:560px){.cert2{aspect-ratio:auto;padding:14px;font-size:14px}.cert2 .c2i{padding:18px 16px;gap:16px}.cert2 .c2t{font-size:16px}.cert2 .c2t svg{width:30px;height:30px}.cert2 .c2t small{font-size:13px}.cert2 .c2k{font-size:13px}
 .cert2 .c2l{font-size:30px}.cert2 .c2l span{font-size:18px}.cert2 .c2n{font-size:24px;margin-top:10px}.cert2 .c2r{font-size:15px;max-width:none}.cert2 .c2f{flex-direction:column;align-items:stretch;gap:12px;padding-top:12px}.cert2 .c2f small{font-size:13px}.cert2 .c2f b{font-size:14px}.cert2 .c2f>.c2q{margin:0;flex-direction:row-reverse;justify-content:flex-end;text-align:start}.cert2 .c2q>div{display:grid;gap:.3cqw}.cert2 .c2q svg{width:84px;height:84px}}
.cert2 .c2spons{margin:0;font-size:1.6cqw;color:#4a5578}@container (max-width:560px){.cert2 .c2spons{font-size:13px}}
.certacts{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:4px}.ctry{margin-top:16px;padding:14px 16px;border:1px solid var(--line);border-radius:var(--r,12px);background:var(--card,#fff)}
.ctry b{display:block;margin-bottom:6px}.vdone{margin:0 0 10px;color:var(--muted)}.lvbar{display:flex;align-items:center;gap:10px;font-size:var(--small,13px)}.lvbar i{display:block;height:6px;border-radius:3px;background:var(--lc,var(--accent));flex:none}.lvbar span{flex:1;height:6px;border-radius:3px;background:var(--line2);overflow:hidden}
@media print{@page{size:A4 landscape;margin:10mm}.c2w{max-width:none;margin:0}.cert2{border:0;width:100%;aspect-ratio:1.414/1;padding:0}.cert2 .c2i{border-width:.3mm}header.top,.acct,.demobar,footer,.noprint,.toast,#acctBtn,.ctry{display:none!important}body{background:#fff}}`;
const style = () => { if (!document.getElementById('cert2css')) { const s = document.createElement('style'); s.id = 'cert2css'; s.textContent = STYLE; document.head.appendChild(s); } };

/* one certificate. name: shown as given (the caller decides whether a child's name is cut). */
const card = (c, name, extra = {}) => { const [h1, h2] = heading(c), qr = STEM.qr ? STEM.qr.svg(link(c), { margin: 1, label: 'QR code that checks this certificate' }) : '';
  return `<div class="c2w"><article class="cert2" style="--lc:${ui.levelColor(c.subject_id, c.level)}" aria-label="Certificate"><div class="c2i">
    <div class="c2t"><svg aria-hidden="true" viewBox="0 0 40 40" fill="currentColor"><use href="#logoMark"/></svg><span>Supademy</span><small>${E(kindLine(c))}</small></div>
    <div class="c2m"><p class="c2k">This is to say that</p><p class="c2n" data-noi18n>${E(name)}</p><p class="c2r">${E(reason(c))}</p>
      <p class="c2l">${E(h1)}${h2 ? `<span data-noi18n>${E(h2)}</span>` : ''}</p>${(extra.sponsors || []).length ? `<p class="c2spons">With thanks to ${(extra.sponsors).map(E).join(', ')}</p>` : ''}</div>
    <div class="c2f"><div><b>${E(fmtDate(c.issued_at))}</b><small>Date</small></div>${c.signer ? `<div><b data-noi18n>${E(c.signer)}</b><small>Signed by the teacher</small></div>` : ''}
      <div class="c2q"><div><b data-noi18n>${E(c.code)}</b><small>Check it: scan, or enter the code at ${E(location.host || 'supademy.com')}</small></div>${qr}</div></div></div></article></div>`; };

/* ---------- the share picture ---------- */
const lines = (g, text, max) => { const out = []; let cur = ''; String(text || '').split(/\s+/).forEach(w => { const t = cur ? cur + ' ' + w : w; if (g.measureText(t).width > max && cur) { out.push(cur); cur = w; } else cur = t; }); if (cur) out.push(cur); return out; };
const toImage = svg => new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg); });
const css = (n, d) => (getComputedStyle(document.documentElement).getPropertyValue(n) || '').trim() || d;
async function shareBlob({ title, line, name, look, link: url }) {
  const W = 1080, H = 1350, cv = document.createElement('canvas'); cv.width = W; cv.height = H; const g = cv.getContext('2d');
  const L = Object.assign({ bg: '#ffffff', ink: '#101a3a', accent: css('--fresh', '#1b2c66'), soft: '#4a5578' }, look || {});
  g.fillStyle = L.bg; g.fillRect(0, 0, W, H); g.strokeStyle = L.accent; g.lineWidth = 6; g.strokeRect(48, 48, W - 96, H - 96);
  const mark = document.getElementById('logoMark');
  if (mark) { try { const im = await toImage(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40" width="120" height="120" fill="${L.ink}">${mark.innerHTML}</svg>`); g.drawImage(im, 110, 110, 96, 96); } catch (e) { /* no logo */ } }
  const F = 'Inter, "Segoe UI", system-ui, sans-serif'; g.textBaseline = 'alphabetic';
  g.fillStyle = L.ink; g.font = `700 46px ${F}`; g.fillText('Supademy', 226, 176);
  let y = 420; g.fillStyle = L.soft; g.font = `500 40px ${F}`; g.fillText(name ? 'Awarded to' : '', 110, y); y += 86;
  g.fillStyle = L.ink; g.font = `700 84px ${F}`; lines(g, name, W - 220).forEach(t => { g.fillText(t, 110, y); y += 96; });
  y += 40; g.fillStyle = L.accent; g.font = `700 64px ${F}`; lines(g, title, W - 220).slice(0, 3).forEach(t => { g.fillText(t, 110, y); y += 76; });
  y += 20; g.fillStyle = L.ink; g.font = `500 42px ${F}`; lines(g, line, W - 220).slice(0, 4).forEach(t => { g.fillText(t, 110, y); y += 58; });
  if (STEM.qr && url) { try { const q = await toImage(STEM.qr.svg(url, { margin: 1 }).replace('<svg ', '<svg width="260" height="260" ')); g.drawImage(q, W - 110 - 230, H - 110 - 230, 230, 230); } catch (e) { /* no code */ } }
  g.fillStyle = L.soft; g.font = `500 30px ${F}`; let u = url ? url.replace(/^https?:\/\//, '') : ''; while (u.length > 8 && g.measureText(u).width > 560) u = u.slice(0, -1); g.fillText(u, 110, H - 125);
  return new Promise(r => cv.toBlob(r, 'image/png'));
}
STEM.shareCard = async opts => {
  const blob = await shareBlob(opts), file = new File([blob], (opts.file || 'supademy') + '.png', { type: 'image/png' });
  try { if (navigator.canShare && navigator.canShare({ files: [file] })) { await navigator.share({ files: [file], title: opts.title, url: opts.link }); return 'shared'; } } catch (e) { if (e && e.name === 'AbortError') return 'cancelled'; }
  const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = file.name; document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); return 'saved';
};
STEM.shareCard.blob = shareBlob;

/* ---------- pages ---------- */
const words = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/cert-words.js').catch(() => {}); };
const bar = (n, of) => `<span class="lvbar" style="--lc:${'var(--fresh)'}"><span><i style="width:${of ? Math.min(100, Math.round(100 * n / of)) : 0}%"></i></span><b data-noi18n>${n} of ${of}</b></span>`;

async function list(el) {
  style(); await words();
  el.innerHTML = ui.band('My certificates', 'Earn certificates by working in labs, finishing courses and taking part.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const box = el.querySelector('.band:last-child .wrap'); let certs = [], status = [], projects = [];
  try { certs = await store().claimCertificates(); status = await store().certStatus(); } catch (e) { box.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  try { projects = (await store().listProjects()).filter(p => p.is_public && !certs.some(c => c.project_id === p.id || c.subject_id === 'project:' + p.id)); } catch (e) { /* no projects here */ }
  const L = STEM.LEVELS, child = isChild(me());
  box.innerHTML = `<div class="levels">${[1, 2, 3, 'scholar'].map(k => `<div class="levelcard" style="--lc:${L[k].color}"><div class="seal">${k === 'scholar' ? '★' : k}</div><b>${L[k].name}</b><p>${L[k].rule}.</p></div>`).join('')}</div>
    <h3 class="sec">Earned</h3>
    ${certs.length ? `<div class="certs big">${certs.map(c => { const [h1, h2] = heading(c); return `<a class="certchip" href="#cert-${E(c.id)}" style="--lc:${ui.levelColor(c.subject_id, c.level)}"><b>${E(h1)}</b><small data-noi18n>${E(h2 || kindLine(c))}</small><small>${E(fmtDate(c.issued_at))} · <span data-noi18n>${E(c.code)}</span></small></a>`; }).join('')}</div>`
      : `<p class="empty">No certificates yet. Work in ten labs of a subject to become an Explorer.</p>`}
    ${projects.length ? `<h3 class="sec">Ready to collect</h3><div class="certs big">${projects.map(p => `<button type="button" class="certchip" data-proj="${E(p.id)}"><b>Published project</b><small data-noi18n>${E(p.title)}</small><small>Get the certificate</small></button>`).join('')}</div>` : ''}
    <h3 class="sec">Next levels</h3>
    <div class="sgrid">${status.filter(s => s.labs_total).map(s => { const need = s.labs_need == null ? s.labs_total : s.labs_need, next = s.level < 1 ? 'saved' : s.level < 2 ? 'done' : null;
      return `<div class="scard" style="--c:${subj(s.subject_id).color}"><div class="shead"><b>${E(subj(s.subject_id).name)}</b><span class="lvlchip ${s.level ? '' : 'none'}" style="--lc:${ui.levelColor(s.subject_id, s.level)}">${s.level ? ui.levelName(s.subject_id, s.level) : 'Not yet'}</span></div>
        <p class="vdone">${s.level < 1 ? 'Labs with saved work' : s.level < 2 ? 'Labs finished' : 'Exams passed'}</p>${s.level < 1 ? bar(Math.min(s.labs_saved == null ? s.labs_opened : s.labs_saved, need), need) : s.level < 2 ? bar(Math.min(s.labs_completed, need), need) : bar(Math.min(s.exams_passed, 2), 2)}</div>`; }).join('')}</div>
    ${child ? '' : ''}`;
  box.querySelectorAll('[data-proj]').forEach(b => b.onclick = async () => { try { const c = await collectProject(b.dataset.proj); STEM.at.hash = 'cert-' + c.id; } catch (e) { ui.toast(ui.err(e), 'bad'); } });
}

async function view(el, { id }) {
  style(); await words();
  const certs = ui.isStaff() ? await store().allCertificates() : await store().myCertificates(), c = certs.find(x => x.id === id);
  if (!c) { el.innerHTML = ui.band('Certificate not found') + '<div class="band"><div class="wrap"><a href="#certificates">Back to certificates</a></div></div>'; return; }
  let who = me(), name = who.full_name;
  if (c.user_id !== who.id) { const p = (await store().listProfiles()).find(x => x.id === c.user_id); who = p || {}; name = p ? p.full_name : ''; }
  let sponsors = []; if (kindOf(c) === 'competition') { try { sponsors = (await store().verifyCertificate(c.code)).sponsors || []; } catch (e) { /* none */ } }
  const mine = c.user_id === me().id, kid = isChild(who), [h1, h2] = heading(c);
  el.innerHTML = `<div class="band certband"><div class="wrap"><div class="row noprint certacts"><a class="btn ghost" href="#certificates">Back</a><button class="btn y pr" type="button">Print or save as PDF</button><button class="btn ghost sh" type="button">Share a picture</button><button class="btn ghost cp" type="button">Copy the link</button></div>${card(c, name, { sponsors })}${kid ? '<p class="note noprint">The picture to share has your first name only.</p>' : ''}</div></div>`;
  el.querySelector('.pr').onclick = () => { try { window.print(); } catch (e) { ui.toast('Printing is not available here. Open the live site to print.'); } };
  el.querySelector('.cp').onclick = () => ui.copy(link(c));
  el.querySelector('.sh').onclick = async () => { try { const r = await STEM.shareCard({ title: h2 ? `${h1}: ${h2}` : h1, line: reason(c), name: kid ? first(name) : name, link: link(c), file: 'supademy-certificate' }); if (r === 'saved') ui.toast('The picture is saved'); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
}

async function check(el, { code } = {}) {
  style(); await words();
  el.innerHTML = ui.band('Check a certificate', 'Every Supademy certificate has a code. Enter it to see that it is real and what it was for.') + `<div class="band"><div class="wrap narrow">
    <form class="card"><label>Certificate code<input name="c" required placeholder="SUP-CHEM-2-AB12CD" autocapitalize="characters" spellcheck="false"></label><button class="btn y" type="submit">Check</button></form><div class="vres"></div></div></div>`;
  const f = el.querySelector('form'); if (code) { f.c.value = code; setTimeout(() => f.requestSubmit(), 0); }
  f.onsubmit = async e => { e.preventDefault(); const out = el.querySelector('.vres'); out.innerHTML = ui.loading;
    try { const r = await store().verifyCertificate(f.c.value);
      if (!r.valid) { out.innerHTML = '<div class="out badbox"><p class="eq">No certificate found</p><p>Check the code and try again. Codes look like SUP-CHEM-2-AB12CD.</p></div>'; return; }
      const c = { subject_id: r.subject_id, level: r.level, kind: r.kind, title: r.title, place: r.place, team: r.team, code: r.code, issued_at: r.issued_at, signer: r.signer }, [h1, h2] = heading(c);
      out.innerHTML = `<div class="out okbox"><p class="eq">Valid certificate</p><p><b data-noi18n>${E(r.full_name)}</b> earned <b>${E(h1)}</b>${h2 ? ` <span data-noi18n>(${E(h2)})</span>` : ''} on ${E(fmtDate(r.issued_at))}.</p>
        <p class="vdone">${E(reason(c))}</p>${r.signer ? `<p class="vdone">Signed by <span data-noi18n>${E(r.signer)}</span>.</p>` : ''}${(r.sponsors || []).length ? `<p class="vdone">With thanks to <span data-noi18n>${r.sponsors.map(E).join(', ')}</span>.</p>` : ''}
        ${r.lab_id && kindOf(c) === 'level' ? `<div class="ctry"><b>Try the lab behind it</b><a class="btn sm" href="#${E(r.lab_id)}">Open a ${E(r.subject_name || 'science')} lab</a></div>` : ''}</div>`;
    } catch (err) { out.innerHTML = `<p class="empty">${E(ui.err(err))}</p>`; } };
}

/* ---------- asking for the new kinds ---------- */
const mk = (live, demo) => async arg => { const S = store(); if (S.mode === 'live') return S._space.rpc(live[0], { [live[1]]: arg }); return demo(S, arg); };
const collectCourse = mk(['claim_course_certificate', 'p_course'], (S, id) => { const d = S._space.db(), u = S._space.me(); if (!u) throw new Error('Please log in');
  const c = (d.courses || []).find(x => x.id === id && x.published); if (!c) throw new Error('That course is not open');
  const ls = (d.lessons || []).filter(l => l.course_id === id), k = ls.filter(l => (d.lesson_progress || []).some(p => p.user_id === u.id && p.lesson_id === l.id)).length;
  if (!ls.length || k < ls.length) throw new Error(`Finish every lesson of the course first (${k} of ${ls.length})`);
  let r = d.certificates.find(x => x.user_id === u.id && x.subject_id === 'course:' + id);
  if (!r) { const by = (d.users || []).find(x => x.id === c.created_by); d.certificates.push(r = { id: S._space.uid(), user_id: u.id, subject_id: 'course:' + id, level: 1, kind: 'course', course_id: id, title: c.title, signer: by ? by.full_name : '', code: 'SUP-COURSE-' + Math.random().toString(36).slice(2, 10).toUpperCase(), issued_at: S._space.nowISO() }); S._space.save(); }
  return r; });
const collectProject = mk(['claim_project_certificate', 'p_project'], (S, id) => { const d = S._space.db(), u = S._space.me(); if (!u) throw new Error('Please log in');
  const p = (d.projects || []).find(x => x.id === id && x.user_id === u.id); if (!p) throw new Error('That is not your project'); if (!p.is_public) throw new Error('Publish the project first');
  let r = d.certificates.find(x => x.user_id === u.id && x.subject_id === 'project:' + id);
  if (!r) { d.certificates.push(r = { id: S._space.uid(), user_id: u.id, subject_id: 'project:' + id, level: 1, kind: 'project', project_id: id, title: p.title, signer: '', code: 'SUP-PROJ-' + Math.random().toString(36).slice(2, 10).toUpperCase(), issued_at: S._space.nowISO() }); S._space.save(); }
  return r; });

STEM.certs = { list, view, check, card, collectCourse, collectProject, link, kindOf };
STEM.certHTML = (c, name) => { style(); return card(c, name); };
})();
