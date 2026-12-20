/* The notification bell in the header, and the "Report" button used on posts, comments and profiles.
   Notifications are made by the database (a marked assignment, a new class post, a closed report, an approved
   account); the browser can only read its own and mark them read. Reports go to the school's teachers and admins. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;

/* ---------- Bell ---------- */
const BELL = 'M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0';
let count = 0, timer = null, panel = null;
const ago = iso => { const s = (Date.now() - Date.parse(iso)) / 1000; if (s < 60) return 'just now'; if (s < 3600) return Math.floor(s / 60) + ' min ago'; if (s < 86400) return Math.floor(s / 3600) + ' h ago'; return ui.fmtDate(iso); };
const usable = () => STEM.state.user && STEM.store && typeof STEM.store.unreadCount === 'function' && STEM.store.mode !== 'unavailable';
const btn = () => document.querySelector('#bellBtn .bell');
const paint = () => { const b = btn(); if (!b) return; const c = b.querySelector('.count'); c.hidden = !count; c.textContent = count > 9 ? '9+' : String(count); b.setAttribute('aria-label', count ? `Notifications: ${count} new` : 'Notifications'); };
const refresh = async () => { if (!usable()) return; try { count = await store().unreadCount(); paint(); } catch (e) { /* offline, or the database is not updated yet: keep quiet */ } };
STEM.bellRefresh = () => refresh();
const stop = () => { if (timer) clearInterval(timer); timer = null; };
const close = () => { if (!panel) return; panel.remove(); panel = null; const b = btn(); if (b) { b.setAttribute('aria-expanded', 'false'); } };
const item = (n, wasUnread) => `<li class="${wasUnread ? 'unread' : ''}" data-id="${E(n.id)}">${n.link ? `<a href="${E(n.link)}">${E(n.title)}</a>` : `<span class="t">${E(n.title)}</span>`}
  <button class="x" aria-label="Remove this notification">×</button>${n.body ? `<p>${E(n.body)}</p>` : ''}<time datetime="${E(n.created_at)}">${E(ago(n.created_at))}</time></li>`;
const open = async () => {
  const box = document.getElementById('bellBtn'); if (!box) return;
  panel = document.createElement('div'); panel.className = 'bellpanel'; panel.setAttribute('role', 'dialog'); panel.setAttribute('aria-label', 'Notifications');
  panel.innerHTML = `<header><b>Notifications</b><button class="linkbtn mall">Mark all as read</button></header><div class="nlist">${STEM.ui.skeleton('Loading…', 3)}</div>`;
  box.appendChild(panel); btn().setAttribute('aria-expanded', 'true');
  let list = [];
  try { list = await store().listNotifications(30); } catch (e) { panel.querySelector('.nlist').innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  if (!panel) return;
  const unread = new Set(list.filter(n => !n.read_at).map(n => n.id));
  panel.querySelector('.nlist').innerHTML = list.length ? `<ul>${list.map(n => item(n, unread.has(n.id))).join('')}</ul>` : '<p class="empty">Nothing new. Marked work, class posts and replies to your reports appear here.</p>';
  panel.querySelectorAll('li a').forEach(a => a.onclick = () => close());
  panel.querySelectorAll('.x').forEach(x => x.onclick = async e => { e.stopPropagation(); const li = x.closest('li'); try { await store().deleteNotification(li.dataset.id); li.remove(); } catch (er) { ui.toast(ui.err(er), 'bad'); } });
  panel.querySelector('.mall').onclick = async e => { e.stopPropagation(); try { await store().markNotificationsRead(null); panel.querySelectorAll('li.unread').forEach(li => li.classList.remove('unread')); count = 0; paint(); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  // opening the list counts as seeing what is in it
  if (unread.size) { try { await store().markNotificationsRead([...unread]); count = Math.max(0, count - unread.size); paint(); } catch (e) {} }
};
STEM.renderBell = () => {
  const box = document.getElementById('bellBtn'); if (!box) return;
  close();
  if (!usable()) { box.innerHTML = ''; stop(); return; }
  box.innerHTML = `<button class="bell" type="button" aria-label="Notifications" aria-haspopup="dialog" aria-expanded="false"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${BELL}"/></svg><span class="count" hidden></span></button>`;
  btn().onclick = e => { e.stopPropagation(); panel ? close() : open(); };
  refresh(); stop();
  timer = setInterval(() => { if (document.visibilityState === 'visible' && navigator.onLine !== false) refresh(); }, 60000);
};
document.addEventListener('click', e => { if (panel && !e.target.closest('#bellBtn')) close(); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && panel) { close(); const b = btn(); if (b) b.focus(); } });
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') refresh(); });
STEM.onLeave = STEM.onLeave || []; STEM.onLeave.push(close);

/* ---------- Report ---------- */
STEM.report = {
  button: ({ type, id, label = '', link = '' }) => `<button type="button" class="reportlink" data-rt="${E(type)}" data-rid="${E(id)}" data-rl="${E(String(label).slice(0, 200))}" data-rk="${E(link)}">Report</button>`,
  wire(root) { root.querySelectorAll('.reportlink:not([data-wired])').forEach(b => { b.dataset.wired = '1'; b.onclick = () => STEM.report.open({ target_type: b.dataset.rt, target_id: b.dataset.rid, target_label: b.dataset.rl, target_link: b.dataset.rk }); }); },
  open(target) {
    if (!STEM.state.user) {
      const m = ui.modal(`<h3>Report something</h3><p>Please <a href="#login">log in</a> to send a report, so a teacher can follow up with you.</p><p class="note">If someone is in danger, tell a teacher or another adult you trust straight away.</p><div class="row end"><button class="btn ghost c">Close</button></div>`);
      m.el.querySelector('.c').onclick = () => m.close(); m.el.querySelector('a').onclick = () => m.close(); return;
    }
    const m = ui.modal(`<h3>Report this</h3><p class="note">Your report goes to the school’s teachers and admins. The person you report is not told who sent it.</p>
      ${target.target_label ? `<blockquote class="rquote">${E(String(target.target_label).slice(0, 200))}</blockquote>` : ''}
      <form class="stackform rform"><fieldset><legend>What is wrong?</legend><div class="checks rreasons">${STEM.REPORT_REASONS.map(([k, t], i) => `<label><input type="radio" name="reason" value="${k}" ${i === 0 ? 'required' : ''}> ${t}</label>`).join('')}</div></fieldset>
      <label>Anything else a teacher should know (optional)<textarea name="details" rows="3" maxlength="2000"></textarea></label>
      <p class="note">If someone is in danger, tell a teacher or another adult you trust straight away.</p>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Send report</button></div><p class="formmsg" aria-live="polite"></p></form>`);
    const f = m.el.querySelector('.rform'); m.el.querySelector('.c').onclick = () => m.close();
    f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'), go = f.querySelector('.btn.y'); go.disabled = true; msg.textContent = 'Sending…';
      try { await store().sendReport({ ...target, reason: f.reason.value, details: f.details.value }); m.close(); ui.toast('Thank you. A teacher will look at it.'); }
      catch (er) { msg.textContent = ui.err(er); go.disabled = false; } };
  }
};
})();
