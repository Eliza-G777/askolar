/* Live updates: Supademy keeps itself up to date, so nobody has to press reload.
   - New versions of the site install themselves (see pwa.js) and switch over at a safe moment.
   - What matters to a person arrives as a notification; when the bell (space/notify.js) finds a new one, the page
     they are looking at is drawn again with the new data.
   - Rooms: a page where things should show at once (a class's posts, one chat) listens to just that, through
     Supabase Realtime, which applies the same row-level security as every other read, only while it is on screen.
   - Besides that: re-check when the tab comes back into view, when the internet comes back, and every few minutes.
   There is deliberately no standing subscription to every table: the server checks each change against each
   subscriber, so it would not survive thousands of people online.
   Safety rule: a page is never redrawn under someone's hands. If they are typing, have a dialog open, are running a
   lab, or have changed something on the page (a filter, a tab, an answer), we show "New updates · Show" instead. */
(() => {
const ui = STEM.ui;
// Pages that show shared information that changes while you look at it. Labs, code, exams being taken, the AI
// studio and editors are left out on purpose: those are workspaces, not views.
const LIVE = new Set(['dashboard', 'my', 'class', 'classes', 'competitions', 'competition', 'community-page', 'reports', 'results', 'students', 'student',
  'admin', 'schools', 'course-report', 'certificates', 'product-tutors', 'assignment', 'learn', 'exams', 'course', 'schoolsite', 'post', 'lectures']);
const POLL_MS = 60000, STALE_MS = 10 * 60000;

let touched = false, pending = false, lastDraw = Date.now(), hiddenAt = 0, pill = null;
let room = null, roomName = '', roomWanted = false, roomDo = null, roomWait = null, rtOK = false;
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

/* why: 'change' (a room or the bell told us), 'bell' (the same, from the bell: it is already up to date),
   'back' (tab in view again / online again), 'poll' */
const refresh = async why => {
  if (why === 'bell') why = 'change'; else if (STEM.bellRefresh) STEM.bellRefresh();
  if (await checkMe()) return;
  if (document.visibilityState !== 'visible' || !isLive()) { pending = why === 'change'; return; }
  if (touched) { if (why === 'change') showPill(); return; }
  if (busyNow()) { pending = true; return; }
  pending = false; await draw(); if (why === 'change') fyi();
};

/* ---------- Rooms ---------- */
const leaveRoom = () => {
  clearTimeout(roomWait);
  if (room) { try { STEM.store._space.sb().removeChannel(room); } catch (e) {} }
  room = null; roomName = ''; roomDo = null; rtOK = false;
};
// Listen to one thing while this page is on screen. name: what it is (the same name keeps the connection);
// watch: [{ table, filter }]; then: what to do when something arrives (the default draws the page again).
const joinRoom = (name, watch, then) => {
  roomWanted = true;
  const st = STEM.store;
  if (!u() || !st || st.mode !== 'live' || !st._space || !st._space.sb) { leaveRoom(); return; }
  if (roomName !== name) {
    leaveRoom();
    let sb; try { sb = st._space.sb(); } catch (e) { return; }
    if (!sb || !sb.channel) return;
    const arrived = () => { if (STEM.forgetReads) STEM.forgetReads(); clearTimeout(roomWait); roomWait = setTimeout(() => { if (roomDo) roomDo(); }, 600); };
    room = sb.channel('room:' + name);
    // Only inserts and updates: deletes are sent to every listener without the row-level check, and are not needed here.
    watch.forEach(w => ['INSERT', 'UPDATE'].forEach(ev => room.on('postgres_changes', { event: ev, schema: 'public', table: w.table, filter: w.filter }, arrived)));
    room.subscribe(status => { rtOK = status === 'SUBSCRIBED'; });
    roomName = name;
  }
  roomDo = then || (() => refresh('change'));
};
// A new page starts with no room; if it did not ask for one while it was drawn, the old one is left.
STEM.onLeave = STEM.onLeave || []; STEM.onLeave.push(() => { roomWanted = false; });

STEM.live = {
  rendered(opts = {}) { touched = false; pending = false; lastDraw = Date.now(); if (!opts.live) hidePill(); if (!roomWanted) leaveRoom(); },
  refresh, room: joinRoom, get connected() { return rtOK; },
  // true when nothing would be lost by redrawing or reloading right now
  quiet: () => !touched && !busyNow() && !(STEM.current && /^(code|exam|competition-play|ai|subject|project|edit|course-edit|write|welcome|login|signup|setup)$/.test(STEM.current.page))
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
  if (age > STEM.lowData.every(STALE_MS)) refresh('poll');
}, POLL_MS);

// signed out: nothing is listened to
(async () => {
  try { await STEM.authReady; } catch (e) {}
  if (STEM.store && STEM.store.onChange) STEM.store.onChange(() => setTimeout(() => { if (!u()) leaveRoom(); }, 0));
})();
})();
