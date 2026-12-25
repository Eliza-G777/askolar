/* Live updates: Askolar keeps itself up to date, so nobody has to press reload.
   - New versions of the site install themselves (see pwa.js) and switch over at a safe moment.
   - When something changes in the database that this person is allowed to see (a mark, a class post, a new entry
     in a competition, an approved account…), the page they are looking at is drawn again with the new data.
     Changes arrive through Supabase Realtime, which applies the same row-level security as every other read.
   - Fallbacks when Realtime is not available: re-check when the tab comes back into view, when the internet comes
     back, and every few minutes.
   Safety rule: a page is never redrawn under someone's hands. If they are typing, have a dialog open, are running a
   lab, or have changed something on the page (a filter, a tab, an answer), we show "New updates · Show" instead. */
(() => {
const ui = STEM.ui;
// Pages that show shared information that changes while you look at it. Labs, code, exams being taken, the AI
// studio and editors are left out on purpose: those are workspaces, not views.
const LIVE = new Set(['dashboard', 'my', 'class', 'classes', 'competitions', 'competition', 'community-page', 'reports', 'results', 'students', 'student',
  'admin', 'schools', 'course-report', 'certificates', 'product-tutors', 'assignment', 'learn', 'exams', 'course', 'schoolsite', 'post', 'lectures']);
// Tables whose changes are worth a redraw. Answer keys, secrets, audit logs and usage counters are never listened to.
const TABLES = ['class_posts', 'post_comments', 'assignments', 'submissions', 'attendance', 'assessment_scores', 'report_cards', 'attempts', 'exams',
  'competitions', 'competition_entries', 'tutor_requests', 'tutor_messages', 'school_events', 'school_requests', 'memberships', 'class_members',
  'news', 'lab_reports', 'projects', 'certificates', 'course_announcements', 'lecture_questions', 'lessons', 'course_units', 'community_posts', 'community_comments'];
const POLL_MS = 60000, STALE_MS = 3 * 60000, SAFE_MS = 15 * 60000;

let touched = false, pending = false, lastDraw = Date.now(), hiddenAt = 0, channel = null, rtOK = false, debounce = null, pill = null, chUser = '';
const dyn = () => document.getElementById('dyn');
const u = () => STEM.state.user;
const isLive = () => !!u() && STEM.current && LIVE.has(STEM.current.page);
const busyNow = () => {
  const a = document.activeElement;
  if (a && (a.matches('input, textarea, select, [contenteditable="true"]') && !a.closest('header, #nav, .searchbox'))) return true;
  if (document.querySelector('.modal, .bellpanel, .tutor:not([hidden])')) return true;
  if ((STEM.activeSims || []).length) return true;
  return false;
};
const hidePill = () => { if (pill) { pill.remove(); pill = null; } };
const showPill = () => {
  if (pill) return;
  pill = document.createElement('div'); pill.className = 'livepill'; pill.setAttribute('role', 'status');
  pill.innerHTML = '<span>There are new updates on this page.</span><button type="button" class="go">Show</button><button type="button" class="x" aria-label="Dismiss">×</button>';
  pill.querySelector('.go').onclick = () => { hidePill(); draw(); };
  pill.querySelector('.x').onclick = hidePill;
  document.body.appendChild(pill);
};
const fyi = () => {
  if (pill) return;
  const p = document.createElement('div'); p.className = 'livepill fyi'; p.setAttribute('role', 'status'); p.textContent = 'Updated just now';
  document.body.appendChild(p); setTimeout(() => p.remove(), 1800);
};
const draw = () => STEM.route({ soft: true, keepScroll: true, keepModal: true, live: true });

// A pending account that was approved somewhere else: switch to the real account straight away.
const checkMe = async () => {
  const me = u(); if (!me || me.role !== 'pending' || !STEM.store.refreshMe) return false;
  try {
    const fresh = await STEM.store.refreshMe();
    if (fresh && fresh.role !== me.role) { STEM.state.user = fresh; if (STEM.renderNav) STEM.renderNav(); ui.toast('Your account is ready. Welcome!'); STEM.route(); return true; }
  } catch (e) {}
  return false;
};

/* why: 'change' (the database told us), 'back' (tab in view again / online again), 'poll' */
const refresh = async why => {
  if (STEM.bellRefresh) STEM.bellRefresh();
  if (await checkMe()) return;
  if (document.visibilityState !== 'visible' || !isLive()) { pending = why === 'change'; return; }
  if (touched) { if (why === 'change') showPill(); return; }
  if (busyNow()) { pending = true; return; }
  pending = false; await draw(); if (why === 'change') fyi();
};

STEM.live = {
  rendered(opts = {}) { touched = false; pending = false; lastDraw = Date.now(); if (!opts.live) hidePill(); },
  refresh, get connected() { return rtOK; },
  // true when nothing would be lost by redrawing or reloading right now
  quiet: () => !touched && !busyNow() && !(STEM.current && /^(code|exam|competition-play|ai|subject|project|edit|course-edit|write|welcome|login|signup|setup)$/.test(STEM.current.page)),
  // tables a page or feature wants to hear about, in addition to the defaults (e.g. a future chat)
  tables: TABLES
};

// Anything the person does on the page counts as "touched", so we never redraw under their hands.
['input', 'change', 'keydown'].forEach(t => document.addEventListener(t, e => { if (dyn() && dyn().contains(e.target)) touched = true; }, true));
document.addEventListener('click', e => { const d = dyn(); if (d && d.contains(e.target) && e.target.closest('button, summary, select, label, [role="tab"], input')) touched = true; }, true);

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'hidden') { hiddenAt = Date.now(); return; }
  if (pending || (hiddenAt && Date.now() - hiddenAt > 60000)) refresh('back');
  hiddenAt = 0;
});
window.addEventListener('online', () => refresh('back'));
// Something was waiting for a quiet moment (the person was typing, a dialog was open): try again when they stop.
document.addEventListener('focusout', () => { if (pending) setTimeout(() => { if (pending && !busyNow()) refresh('poll'); }, 1500); });
setInterval(() => {
  if (document.visibilityState !== 'visible' || navigator.onLine === false) return;
  const age = Date.now() - lastDraw;
  if (u() && u().role === 'pending') { checkMe(); return; }
  if (pending && !busyNow() && !touched) { refresh('poll'); return; }
  if (age > STEM.lowData.every(rtOK ? SAFE_MS : STALE_MS)) refresh('poll');
}, POLL_MS);

/* ---------- Supabase Realtime ---------- */
const stopChannel = () => { if (channel) { try { STEM.store._space.sb().removeChannel(channel); } catch (e) {} } channel = null; rtOK = false; chUser = ''; };
const startChannel = () => {
  const me = u(), st = STEM.store;
  if (!me || !st || st.mode !== 'live' || !st._space || !st._space.sb) { stopChannel(); return; }
  if (channel && chUser === me.id) return;
  stopChannel();
  let sb; try { sb = st._space.sb(); } catch (e) { return; }
  if (!sb || !sb.channel) return;
  const onChange = () => { clearTimeout(debounce); debounce = setTimeout(() => refresh('change'), 1200); };
  chUser = me.id;
  channel = sb.channel('askolar-live-' + me.id.slice(0, 8));
  // Only inserts and updates: deletes are sent to every listener without the row-level check, and are not needed here.
  channel.on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'notifications', filter: 'user_id=eq.' + me.id }, onChange);
  TABLES.forEach(t => ['INSERT', 'UPDATE'].forEach(ev => channel.on('postgres_changes', { event: ev, schema: 'public', table: t }, onChange)));
  channel.subscribe(status => { rtOK = status === 'SUBSCRIBED'; });
};
const watchUser = () => { if (u()) startChannel(); else stopChannel(); };
(async () => {
  try { await STEM.authReady; } catch (e) {}
  watchUser();
  if (STEM.store && STEM.store.onChange) STEM.store.onChange(() => setTimeout(watchUser, 0));
})();
})();
