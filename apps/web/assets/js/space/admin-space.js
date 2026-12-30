/* Admin tabs for Supademy: Products (switch each product on, preview or off), Schools, Reports (moderation queue,
   also for teachers) and the Audit log. The database checks every change again; these tabs only make it easy. */
(() => {
const ui = STEM.ui, { E, fmtDate } = ui, store = () => STEM.store;
const tabs = STEM.adminTabs = STEM.adminTabs || [];
const LABEL = { on: 'On', preview: 'Preview (page only, marked “coming soon”)', off: 'Off (hidden)' };

/* ---------- Products ---------- */
tabs.push({ key: 'products', name: 'Products', async render(el) {
  let sw = STEM.products.switches(); try { sw = { ...STEM.DEFAULT_PRODUCT_SWITCHES, ...(await store().getProducts() || {}) }; } catch (e) {}
  el.innerHTML = `<p class="note">Choose which parts of Supademy people can use. “Preview” shows only the product’s page, which explains what is coming. Labs is always on. Changes are saved in the audit log.</p>
    <form class="stackform pform">${STEM.PRODUCTS.map(p => `<div class="card" style="border-left:5px solid ${p.color}"><div class="row between"><div><b>${E(p.name)}</b><br><small class="muted">${E(p.line)}</small></div>
      <select name="${p.id}" aria-label="${E(p.name)}" ${p.id === 'studio' ? 'disabled' : ''}>${['on', 'preview', 'off'].map(v => `<option value="${v}" ${sw[p.id] === v ? 'selected' : ''}>${LABEL[v]}</option>`).join('')}</select></div></div>`).join('')}
      <div class="row end"><button class="btn y">Save</button></div><p class="formmsg" aria-live="polite"></p></form>`;
  const f = el.querySelector('.pform');
  f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Saving…';
    const v = Object.fromEntries(STEM.PRODUCTS.map(p => [p.id, p.id === 'studio' ? 'on' : f.elements[p.id].value]));
    try { await store().saveProducts(v); STEM.products.apply(v); STEM.renderNav(); msg.textContent = ''; ui.toast('Saved'); }
    catch (er) { msg.textContent = ui.err(er); } };
} });

/* ---------- Accounts people asked to have deleted ---------- */
tabs.push({ key: 'deletions', name: 'Account requests', async render(el) { await STEM.loadScript('assets/js/space/account-privacy.js'); await STEM.privacy.requests(el); } });

/* ---------- Schools ---------- */
const RSTATUS = { new: ['New', 'amber'], contacted: ['Contacted', ''], approved: ['Approved', 'green'], declined: ['Declined', 'red'] };
tabs.push({ key: 'schools', name: 'Schools', async render(el) {
  const [list, reqs] = await Promise.all([store().listSchools(), store().listSchoolRequests ? store().listSchoolRequests().catch(() => []) : []]);
  const chip = st => `<span class="chip2 ${RSTATUS[st] ? RSTATUS[st][1] : ''}">${E(RSTATUS[st] ? RSTATUS[st][0] : st)}</span>`;
  el.innerHTML = `<h3>Schools that asked to join <span class="badge">${reqs.filter(r => r.status === 'new').length} new</span></h3>
    <p class="note">From the “We are a school” sign-up. Contact each one, then mark what happened. Each school's own space (supademy.netlify.app/school-name) arrives with the next phase.</p>
    ${reqs.length ? `<div class="scroll">${ui.table([
      { h: 'School', v: r => `<b>${E(r.school_name)}</b><br><small class="muted">${E([r.city, r.region, r.country].filter(Boolean).join(', '))}${r.students ? ' · ' + r.students + ' students' : ''}</small>${r.message ? `<br><small>${E(r.message)}</small>` : ''}` },
      { h: 'Contact', v: r => `${E(r.contact_name)}${r.contact_role ? ` <small class="muted">(${E(r.contact_role)})</small>` : ''}<br>${r.phone ? `<a href="tel:${E(r.phone.replace(/\s/g, ''))}">${E(r.phone)}</a> ` : ''}${r.email ? `<a href="mailto:${E(r.email)}">${E(r.email)}</a>` : ''}${r.account ? `<br><small class="muted">account: ${E(r.account.username)}</small>` : ''}` },
      { h: 'Sent', v: r => E(ui.fmtDate(r.created_at)) },
      { h: 'Status', v: r => `${chip(r.status)}<br><select class="rqs" data-id="${E(r.id)}" aria-label="Status of ${E(r.school_name)}">${Object.entries(RSTATUS).map(([k, [t]]) => `<option value="${k}" ${k === r.status ? 'selected' : ''}>${t}</option>`).join('')}</select>` }], reqs)}</div>` : '<p class="empty">No school has asked to join yet.</p>'}
    <h3 style="margin-top:28px">Schools on Supademy</h3>
    ${ui.table([{ h: 'School', v: s => `<a href="#academy/${E(s.slug)}"><b>${E(s.name)}</b></a>${s.name_am ? `<br><small lang="am">${E(s.name_am)}</small>` : ''}` },
      { h: 'Where', v: s => E([s.city, s.region].filter(Boolean).join(', ')) }, { h: 'Status', v: s => E(s.status) },
      { h: '', v: s => `<a class="btn ghost sm" href="#academy/${E(s.slug)}">Open and edit</a>` }], list)}`;
  el.querySelectorAll('.rqs').forEach(sel => sel.onchange = async () => {
    try { await store().setSchoolRequestStatus(sel.dataset.id, sel.value); ui.toast('Saved'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
} });

/* ---------- Reports (moderation queue): admins and teachers ---------- */
const TYPE = { blog_post: 'Blog post', blog_comment: 'Blog comment', class_post: 'Class post', post_comment: 'Class comment', profile: 'Profile', lab_report: 'Lab report', project: 'Project', other: 'Other' };
const REASON = Object.fromEntries((STEM.REPORT_REASONS || []).map(([k, t]) => [k, t]));
let rfilter = 'open';
tabs.push({ key: 'reports', name: 'Reports', staff: true, async render(el) {
  el.innerHTML = `<div class="row between"><p class="note" style="margin:0">Reports from students and teachers about posts, comments and profiles. Look at the item, act if needed (for example delete it), then close the report. The person who reported is told it was handled.</p>
    <select class="rf" aria-label="Show">${[['open', 'Open'], ['reviewing', 'Being looked at'], ['resolved', 'Resolved'], ['dismissed', 'No action needed'], ['', 'All']].map(([v, t]) => `<option value="${v}" ${v === rfilter ? 'selected' : ''}>${t}</option>`).join('')}</select></div><div class="modlist">${ui.loading}</div>`;
  el.querySelector('.rf').onchange = e => { rfilter = e.target.value; STEM.route({ keepScroll: true }); };
  const box = el.querySelector('.modlist');
  let rows = []; try { rows = await store().listModeration(rfilter || null); } catch (e) { box.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  box.innerHTML = rows.length ? rows.map(r => `<article class="ritem st-${E(r.status)}" data-id="${E(r.id)}">
      <div class="row between"><b>${E(TYPE[r.target_type] || r.target_type)}: ${E(REASON[r.reason] || r.reason)}</b><span class="pill">${E({ open: 'Open', reviewing: 'Being looked at', resolved: 'Resolved', dismissed: 'No action needed' }[r.status] || r.status)}</span></div>
      ${r.target_label ? `<blockquote class="rquote">${E(r.target_label)}</blockquote>` : ''}
      ${r.details ? `<p>${E(r.details)}</p>` : ''}
      <p class="meta">Sent ${E(fmtDate(r.created_at))}${r.reporter ? ` by ${E(r.reporter.full_name || r.reporter.username)}` : ''}${r.target_link ? ` · <a href="${E(r.target_link)}">Open the item</a>` : ''}${r.handled_at ? ` · handled ${E(fmtDate(r.handled_at))}${r.handler ? ' by ' + E(r.handler.full_name || r.handler.username) : ''}` : ''}</p>
      ${r.resolution ? `<p class="meta">Note: ${E(r.resolution)}</p>` : ''}
      ${['open', 'reviewing'].includes(r.status) ? `<div class="row">${r.status === 'open' ? '<button class="btn ghost sm rv">I am looking at it</button>' : ''}<button class="btn y sm rs">Resolved</button><button class="btn ghost sm rd">No action needed</button></div>` : ''}
    </article>`).join('') : `<p class="empty">${rfilter === 'open' ? 'No open reports.' : 'Nothing here.'}</p>`;
  const act = async (b, status) => { const id = b.closest('.ritem').dataset.id;
    let note = ''; if (status !== 'reviewing') { const m = ui.modal(`<h3>${status === 'resolved' ? 'Resolved' : 'No action needed'}</h3><form class="stackform nf"><label>A short note for the record (optional)<textarea name="n" rows="3" maxlength="2000"></textarea></label><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Close the report</button></div></form>`);
      note = await new Promise(res => { m.el.querySelector('.c').onclick = () => { m.close(); res(null); }; m.el.querySelector('.nf').onsubmit = e => { e.preventDefault(); const v = m.el.querySelector('textarea').value; m.close(); res(v); }; });
      if (note === null) return; }
    try { await store().resolveReport(id, status, note); ui.toast('Saved'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  box.querySelectorAll('.rv').forEach(b => b.onclick = () => act(b, 'reviewing'));
  box.querySelectorAll('.rs').forEach(b => b.onclick = () => act(b, 'resolved'));
  box.querySelectorAll('.rd').forEach(b => b.onclick = () => act(b, 'dismissed'));
} });

/* ---------- Audit log: admins ---------- */
const ACTION = { 'user.role': 'Changed a role', 'user.age_band': 'Changed an age group', 'user.create': 'Created an account', 'user.delete': 'Deleted an account', 'user.reset': 'Reset a password', 'user.update': 'Edited an account',
  'settings.update': 'Changed a setting', 'settings.insert': 'Added a setting', 'settings.delete': 'Removed a setting', 'schools.update': 'Edited a school', 'schools.insert': 'Added a school', 'communities.update': 'Edited a club',
  'memberships.insert': 'Added a membership', 'memberships.update': 'Changed a membership', 'memberships.delete': 'Removed a membership', 'report.reviewing': 'Started looking at a report', 'report.resolved': 'Resolved a report',
  'report.dismissed': 'Closed a report (no action)', 'content.removed': 'Removed someone’s post or comment', 'setup.admin': 'Created or repaired the admin account' };
const detail = a => { const d = a.details || {}; const bits = [];
  if (d.username) bits.push(d.username); if (d.from !== undefined || d.to !== undefined) bits.push(`${d.from || '—'} → ${d.to || '—'}`);
  if (a.target_type === 'setting') bits.push(a.target_id); if (d.title) bits.push(`“${d.title}”`); if (d.name) bits.push(d.name); if (d.reason) bits.push(d.reason); if (d.count) bits.push(`${d.count} accounts`);
  return bits.map(E).join(' · '); };
tabs.push({ key: 'audit', name: 'Audit log', async render(el) {
  el.innerHTML = `<p class="note">Who changed what, and when. Entries can be added but never changed or deleted, not even by an admin.</p><div class="alog">${ui.loading}</div>`;
  const box = el.querySelector('.alog'); let rows = [];
  const draw = () => { box.innerHTML = rows.length ? `<div class="scroll"><table class="audit"><thead><tr><th>When</th><th>Who</th><th>What</th><th>Details</th></tr></thead><tbody>${rows.map(a => `<tr><td>${E(new Date(a.at).toLocaleString())}</td><td>${E(a.actor_name || '—')}</td><td>${E(ACTION[a.action] || a.action)}</td><td>${detail(a)}</td></tr>`).join('')}</tbody></table></div>${rows.length % 100 === 0 ? '<div class="row" style="margin-top:12px"><button class="btn ghost sm more">Older entries</button></div>' : ''}` : '<p class="empty">Nothing logged yet.</p>';
    const m = box.querySelector('.more'); if (m) m.onclick = async () => { m.disabled = true; try { const older = await store().listAudit(100, rows[rows.length - 1].id); rows = rows.concat(older); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; };
  try { rows = await store().listAudit(100); draw(); } catch (e) { box.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; }
} });
})();
