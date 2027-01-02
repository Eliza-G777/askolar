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
let lastAsk = 0;
const refresh = async () => { if (!usable()) return; lastAsk = Date.now(); try { count = await store().unreadCount(); paint(); } catch (e) { /* offline, or the database is not updated yet: keep quiet */ } };
STEM.bellRefresh = () => refresh();
// How often the bell asks: every two minutes, more slowly (up to ten) while nothing new arrives. A little random
// spread keeps thousands of open pages from asking at the same moment. When it finds something new, the page on
// screen is drawn again (live.js), because what matters to a person arrives as a notification.
const EVERY = 120000, SLOWEST = 600000;
let wait = EVERY;
const stop = () => { if (timer) clearTimeout(timer); timer = null; };
const schedule = () => { stop(); timer = setTimeout(tick, wait * (0.85 + Math.random() * 0.3)); };
const tick = async () => {
  if (document.visibilityState === 'visible' && navigator.onLine !== false && STEM.lowData.due('bell')) {
    const before = count;
    await refresh();
    if (count > before) { wait = EVERY; if (STEM.live) STEM.live.refresh('bell'); } else wait = Math.min(SLOWEST, wait * 1.5);
  }
  if (usable()) schedule();
};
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
  if (Date.now() - lastAsk > 3000) refresh(); else paint();   // the bar is drawn again when the second part of the site arrives: the number is still fresh
  STEM.syncLanguage();
  wait = EVERY; schedule();
};
document.addEventListener('click', e => { if (panel && !e.target.closest('#bellBtn')) close(); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && panel) { close(); const b = btn(); if (b) b.focus(); } });
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && usable()) { wait = EVERY; refresh(); schedule(); } });
STEM.onLeave = STEM.onLeave || []; STEM.onLeave.push(close);

/* ---------- Settings: which notifications I get ---------- */
const GROUP_TEXT = [
  ['school', 'School and classes', 'Marked work, class posts, lectures, notices and clubs'],
  ['tutors', 'Tutors', 'Requests, messages, sessions and tutor courses'],
  ['compete', 'Competitions', 'Teams, judging and prizes'],
  ['family', 'Family', 'Linked children and parents']];
STEM.notifySettings = async grid => {
  if (!grid || !usable() || typeof store().getNotifyPrefs !== 'function') return;
  let prefs; try { prefs = await store().getNotifyPrefs(); } catch (e) { return; }
  if (!grid.isConnected) return;
  const off = !!prefs._missing, sw = (g, k, on, t) => `<label class="nswl"><span>${t}</span><button type="button" class="nsw" role="switch" aria-label="${t}" data-g="${g}" data-k="${k}" aria-checked="${on}"${off ? ' disabled' : ''}><i></i></button></label>`;
  const body = `<div class="nset">${GROUP_TEXT.map(([g, t, s]) => `<div class="setrow" role="group" aria-labelledby="ng-${g}"><span><b id="ng-${g}">${t}</b><small>${s}</small></span>
      <span class="nsws">${sw(g, 'in_app', prefs[g].in_app, 'In the app')}${sw(g, 'push', prefs[g].push, 'On my phone')}</span></div>`).join('')}</div>
    <p class="note">Messages about your account, payments and safety always arrive.</p>
    <p class="note">Phone alerts start working when the Supademy phone app turns them on. Your choice is saved now.</p>
    ${off ? '<p class="note nmiss">This needs the latest database update. Ask the site admin to run ALL_IN_ONE.sql in Supabase.</p>' : ''}`;
  const html = STEM.ds.panel('Notifications', body), kids = grid.children;
  if (kids.length > 2) kids[1].insertAdjacentHTML('afterend', html); else grid.insertAdjacentHTML('beforeend', html);
  grid.querySelectorAll('.nsw').forEach(b => b.onclick = async () => {
    const g = b.dataset.g, was = b.getAttribute('aria-checked') === 'true', next = { in_app: true, push: true };
    grid.querySelectorAll(`.nsw[data-g="${g}"]`).forEach(x => { next[x.dataset.k] = x.getAttribute('aria-checked') === 'true'; });
    next[b.dataset.k] = !was; b.setAttribute('aria-checked', String(!was)); b.disabled = true;
    try { await store().setNotifyPref(g, next); } catch (e) { b.setAttribute('aria-checked', String(was)); ui.toast(ui.err(e), 'bad'); }
    b.disabled = false; });
};

/* ---------- Open this page on a computer ---------- */
STEM.sendToComputer = async (hash) => {
  const link = STEM.handoffLink(hash);
  await store().sendToMyComputer(link);
  refresh();
  return link;
};

/* ---------- My language is kept with my account, so notifications arrive in it ---------- */
let langSent = '', langFor = '';
// When the database does not send the saved language back (it has not been updated yet), every page load used to ask it to save the same
// language again. This device now remembers what it sent: for good when it worked, for a day when it did not (the update may arrive).
const langKey = u => 'askolar.lang.' + u.id;
const langKnown = (u, l) => { try { const m = JSON.parse(localStorage.getItem(langKey(u)) || 'null'); return !!m && m.l === l && (m.ok || Date.now() - m.t < 864e5); } catch (e) { return false; } };
const langNote = (u, l, ok) => { try { localStorage.setItem(langKey(u), JSON.stringify({ l, ok, t: Date.now() })); } catch (e) { /* storage full or blocked */ } };
STEM.syncLanguage = async () => {
  const u = STEM.state.user, l = STEM.i18n && STEM.i18n.lang;
  if (u && langFor !== u.id) { langFor = u.id; langSent = ''; }       // another person signed in on this browser
  if (!usable() || !u || !l || l === langSent || typeof store().setMyLanguage !== 'function') return;
  if (u.lang !== undefined && u.lang === l) { langSent = l; return; }          // already saved ('undefined' means the database is not updated yet)
  if (u.lang === undefined && langKnown(u, l)) { langSent = l; return; }      // asked before from this device
  try { await store().setMyLanguage(l); langSent = l; if (u.lang !== undefined) u.lang = l; langNote(u, l, true); } catch (e) { langNote(u, l, false); /* offline, or the database is not updated yet: keep quiet */ }
};
STEM.syncLanguage.forget = () => { langSent = ''; langFor = ''; };    // what a new page load starts with (used by the test)

/* ---------- Report ---------- */
STEM.report = {
  button: ({ type, id, label = '', link = '', block = false }) => `<button type="button" class="reportlink" data-rt="${E(type)}" data-rid="${E(id)}" data-rl="${E(String(label).slice(0, 200))}" data-rk="${E(link)}"${block ? ' data-rb="1"' : ''}>Report</button>`,
  wire(root) { root.querySelectorAll('.reportlink:not([data-wired])').forEach(b => { b.dataset.wired = '1'; b.onclick = () => STEM.report.open({ target_type: b.dataset.rt, target_id: b.dataset.rid, target_label: b.dataset.rl, target_link: b.dataset.rk }, b.dataset.rb === '1'); }); },
  // block: this was written by one person in a club or a class I do not look after, so I may also stop seeing them
  open(target, block = false) {
    if (!STEM.state.user) {
      const m = ui.modal(`<h3>Report something</h3><p>Please <a href="#login">log in</a> to send a report, so a teacher can follow up with you.</p><p class="note">If someone is in danger, tell a teacher or another adult you trust straight away.</p><div class="row end"><button class="btn ghost c">Close</button></div>`);
      m.el.querySelector('.c').onclick = () => m.close(); m.el.querySelector('a').onclick = () => m.close(); return;
    }
    const m = ui.modal(`<h3>Report this</h3><p class="note">Your report goes to the school’s teachers and admins. The person you report is not told who sent it.</p>
      ${target.target_label ? `<blockquote class="rquote">${E(String(target.target_label).slice(0, 200))}</blockquote>` : ''}
      <form class="stackform rform"><fieldset><legend>What is wrong?</legend><div class="checks rreasons">${STEM.REPORT_REASONS.map(([k, t], i) => `<label style="display:flex;align-items:center;gap:12px;min-height:44px;width:100%"><input type="radio" name="reason" value="${k}" style="width:20px;height:20px;flex:none;margin:0" ${i === 0 ? 'required' : ''}><span>${t}</span></label>`).join('')}</div></fieldset>
      <label>Anything else a teacher should know (optional)<textarea name="details" rows="3" maxlength="2000"></textarea></label>
      <p class="note">If someone is in danger, tell a teacher or another adult you trust straight away.</p>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Send report</button></div><p class="formmsg" aria-live="polite"></p></form>${block && store().blockAuthor ? `<div style="border-top:1px solid var(--line2);margin-top:16px;padding-top:16px"><p style="margin:0 0 12px">You can also stop seeing what this person writes in clubs and under class posts. They are not told.</p><button type="button" class="btn ghost sm rblock">Block this person</button></div>` : ''}`);
    const f = m.el.querySelector('.rform');
    const bl = m.el.querySelector('.rblock');
    if (bl) bl.onclick = async () => { bl.disabled = true;
      try { await store().blockAuthor(target.target_type, target.target_id); m.close(); ui.toast('Blocked. You can undo this in Account settings.'); STEM.route({ keepScroll: true }); }
      catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); bl.disabled = false; } }; m.el.querySelector('.c').onclick = () => m.close();
    f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'), go = f.querySelector('.btn.y'); go.disabled = true; msg.textContent = 'Sending…';
      try { await store().sendReport({ ...target, reason: f.reason.value, details: f.details.value }); m.close(); ui.toast('Thank you. A teacher will look at it.'); }
      catch (er) { msg.textContent = ui.err(er); go.disabled = false; } };
  }
};
})();
