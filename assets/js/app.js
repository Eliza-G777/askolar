/* Starts the site: menus, router, home page, notices, forms and the animation loop. Loaded last. */
// askolar.com/<school> is a school's address: show its site (#s/<school>)
(() => { const m = /^\/([a-z0-9][a-z0-9-]{1,48}[a-z0-9])\/?$/.exec(location.pathname);
  if (m && m[1] !== 'index' && (!location.hash || location.hash === '#')) try { history.replaceState(null, '', '/#s/' + m[1]); } catch (e) {} })();
(async () => {
const { $, readTheme } = STEM, ui = STEM.ui, { E } = ui;
STEM.configSource = await STEM.resolveConfig();
STEM.store = STEM.makeStore();
{ const signIn = STEM.store.signIn; if (signIn) STEM.store.signIn = (...a) => { if (STEM.labsMenu) STEM.labsMenu.forget(); return signIn.apply(STEM.store, a); }; }
const store = STEM.store;
STEM.onLeave = STEM.onLeave || [];

/* ---------- Menus ---------- */
STEM.renderNav = () => {
  const u = STEM.state.user;
  // Admin-only links (site setup) are shown to admins only; the server checks again on every request
  document.querySelectorAll('.adminonly').forEach(a => { a.hidden = !(u && u.role === 'admin'); });
  const subs = STEM.state.subjects.filter(s => s.published !== false), pub = STEM.state.labs.filter(l => l.published !== false);
  const studios = STEM.STUDIOS.map(x => pub.find(l => l.id === x.id)).filter(Boolean);
  const pstate = id => STEM.products.state(id);
  // logged in: the products the person chose; the others wait under "More" (guests see every product)
  const mine = u && STEM.interestsOf ? STEM.interestsOf(u) : null, wants = id => !mine || mine.includes(id);
  const vis = STEM.products.visible(), others = vis.filter(p => p.id !== 'studio' && wants(p.id)), more = mine ? vis.filter(p => !wants(p.id)) : [];
  const chev = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><path d="M2 4.5 6 8.5 10 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
  // each product: its name goes there; hovering (or the arrow) opens a menu of what is inside, like Labs
  const link = p => { const a = `<a class="ddlink" href="${STEM.productHref(p, u)}" data-p="${p.id}" style="--pc:${p.color}">${E(p.short)}${pstate(p.id) === 'preview' ? '<small class="soon">soon</small>' : ''}</a>`;
    const menu = STEM.productMenu ? STEM.productMenu(p.id, u) : '';
    return menu ? `<div class="navdd pdd" data-p="${p.id}">${a}<button type="button" class="ddbtn ddchev" aria-expanded="false" aria-haspopup="true" aria-label="What is in ${E(p.name)}">${chev}</button><div class="ddmenu pm" hidden>${menu}</div></div>` : a; };
  $('#nav').innerHTML = `<a href="${u ? '#dashboard' : '#home'}">Home</a>${others.filter(p => p.id === 'academy').map(link).join('')}
    <div class="navdd" data-p="studio"${wants('studio') ? '' : ' hidden'}><button type="button" class="ddbtn" aria-expanded="false" aria-haspopup="true">Labs <svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><path d="M2 4.5 6 8.5 10 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg></button>
      <div class="ddmenu lm" hidden>${STEM.labsMenu.html(u)}</div></div>
    ${others.filter(p => p.id !== 'academy').map(link).join('')}
    ${more.length ? `<details class="navmore"><summary>More</summary><div class="nmlist">${more.map(p => `<a href="${STEM.productHref(p, u)}" data-p="${p.id}" style="--pc:${p.color}">${STEM.ico ? STEM.ico(p.id) : ''}${E(p.short)}</a>`).join('')}<a class="nmset" href="#my/home/settings">Change in My Space</a></div></details>` : ''}`;
  wireDropdown();
  STEM.labsMenu.wire($('#nav .navdd[data-p="studio"] .ddmenu'), u);
  requestAnimationFrame(STEM.fitNav);
  // the school the person belongs to, next to their name (students: their school portal)
  const sc = u && STEM.state.mySchool, scol = sc && /^#[0-9a-f]{6}$/i.test(sc.color || '') ? sc.color : '#7c3aed';
  $('#acctBtn').innerHTML = u ? `${sc ? `<a class="schip${sc.managing ? ' managing' : ''}" href="#my/school" title="${E(sc.managing ? 'Managing ' + sc.name : sc.name)}" style="--sc:${scol};--son:${ui.onColor(scol)}">${sc.logo ? `<img src="${E(sc.logo)}" alt="">` : `<span class="schipl">${E((sc.name || '?').trim().charAt(0))}</span>`}<span class="schipn">${E(sc.name)}</span></a>` : ''}<a class="btn y sm" href="${u.role === 'admin' ? '#my/admin' : u.role === 'parent' ? '#my/family' : u.role === 'tutor' ? '#my/tutors' : '#dashboard'}">${E((u.full_name || u.username).split(' ')[0])}</a>` : `<a class="btn y sm" href="#login">Log in</a>`;
  // Askolar 2.0: the same places as the top bar and the switcher, for each kind of account (pages still check the role themselves)
  const isSA = !!(STEM.state.mySchool && STEM.state.mySchool.admin), school = STEM.state.mySchool ? [['my/school', isSA ? 'School: ' + STEM.state.mySchool.name : STEM.state.mySchool.name]] : [];
  const links = !u ? [] : u.role === 'pending' ? [['dashboard', 'Home'], ['my/labs', 'Labs'], ['my/studio', 'Studio'], ['my/home/space', 'My Space']]
    : u.role === 'student' ? [['dashboard', 'Home'], ['my/academy', 'Learn'], ['my/labs', 'Labs'], ['my/studio', 'Studio'], ['my/explore', 'Explore'], ...school, ['my/home/journey', 'My Journey'], ['my/home/space', 'My Space']]
    : u.role === 'teacher' ? [['dashboard', 'Home'], ...school, ['my/academy', 'Learn'], ['my/academy/gradebook', 'Gradebook'], ['learn', 'Courses and activities'], ['exams', 'Exams'], ['my/labs', 'Labs'], ['my/explore', 'Explore'], ['my/home/space', 'My Space']]
    : u.role === 'admin' ? [['my/admin', 'Administration'], ...school, ['my/explore', 'Explore'], ['my/labs', 'Labs'], ['my/home/space', 'My Space']]
    : u.role === 'educator' ? [['dashboard', 'Home'], ['my/academy', 'Learn'], ['my/academy/gradebook', 'Gradebook'], ['learn', 'Courses and activities'], ['exams', 'Exams'], ['my/labs', 'Labs'], ['my/studio', 'Studio'], ['my/home/space', 'My Space']]
    : u.role === 'parent' ? [['my/family', 'My children'], ['my/family/link', 'Link a child'], ['my/tutors', 'Find a tutor'], ['my/explore', 'Explore'], ['my/home/space', 'My Space']]
    : [['my/tutors', 'My tutoring'], ['my/tutors/requests', 'Requests'], ['my/studio', 'Studio'], ['my/explore', 'Explore'], ['my/home/space', 'My Space']];
  const roleName = { student: 'Student', teacher: isSA ? 'School admin' : 'Teacher', admin: 'Askolar team', pending: 'Waiting for approval', educator: 'Independent teacher', parent: 'Parent', tutor: 'Tutor' };
  $('#acct').hidden = !u;
  $('#acct').innerHTML = u ? `<div class="wrap"><span class="who">${E(u.full_name || u.username)} <small>${E(roleName[u.role] || u.role)}${u.grade ? ' · ' + E(u.grade) : ''}</small></span><nav>${links.map(([h, t]) => `<a href="#${h}">${t}</a>`).join('')}<button class="linkbtn out">Log out</button></nav></div>` : '';
  const out = $('#acct .out'); if (out) out.onclick = async () => { await store.signOut(); ui.toast('Logged out'); location.hash = 'home'; };
  if (STEM.renderTabbar) STEM.renderTabbar();
  STEM.renderDrawer(u, links);
  if (STEM.renderFooter) STEM.renderFooter();
  $('#heroCtas').innerHTML = (u ? `<a class="btn y" href="#dashboard">Open my Askolar</a><a class="btn ghost" href="#my/labs/labs">Explore labs</a>` : `<a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#labs">Try a lab now</a><a class="btn ghost" href="#login">Log in</a>`);
  if (STEM.renderHomeProducts) STEM.renderHomeProducts();
  if (STEM.renderBell) STEM.renderBell();
};

/* ---------- Simulations drop-down ---------- */
function wireDropdown() {
  const all = [...document.querySelectorAll('#nav .navdd')]; if (!all.length) return;
  const fine = matchMedia('(hover: hover) and (pointer: fine)').matches;
  const set = (dd, v) => { const menu = dd.querySelector('.ddmenu'), btn = dd.querySelector('.ddbtn'); menu.hidden = !v; btn.setAttribute('aria-expanded', String(v)); dd.classList.toggle('open', v);
    if (v && dd.classList.contains('pdd') && STEM.productMenuFill) STEM.productMenuFill(menu); };
  all.forEach(dd => {
    const btn = dd.querySelector('.ddbtn'), menu = dd.querySelector('.ddmenu');
    const open = v => { if (v) all.forEach(o => o !== dd && set(o, false)); set(dd, v); };
    btn.onclick = e => { e.stopPropagation(); e.preventDefault(); open(menu.hidden); if (!menu.hidden) { const f = menu.querySelector('a'); if (f && e.detail === 0) f.focus(); } };
    let t; if (fine) { dd.onmouseenter = () => { clearTimeout(t); t = setTimeout(() => open(true), dd.classList.contains('pdd') ? 120 : 0); }; dd.onmouseleave = () => { clearTimeout(t); t = setTimeout(() => open(false), 180); }; }
    dd.onkeydown = e => { if (e.key === 'Escape') { open(false); btn.focus(); } };
    menu.onclick = e => { const a = e.target.closest('a'); if (!a) return; open(false);
      if (a.dataset.to === 'studio-search') { try { sessionStorage.setItem('branaFocusSearch', '1'); } catch (er) {} if (location.hash === '#labs') { e.preventDefault(); STEM.route(); } } };
  });
  STEM.closeDD = () => all.forEach(dd => set(dd, false));
}
document.addEventListener('click', e => { if (STEM.closeDD && !e.target.closest('.navdd')) STEM.closeDD(); });
document.addEventListener('click', e => { document.querySelectorAll('details.navmore[open]').forEach(d => { if (!d.contains(e.target) || e.target.closest('.nmlist a')) d.open = false; }); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && STEM.closeDD) STEM.closeDD(); });
STEM.markNav = r => {
  const dd = $('#nav .navdd[data-p="studio"]'); document.querySelectorAll('#nav .pdd').forEach(d => d.classList.toggle('cur', d.dataset.p === (r === 'schools' || /^s\//.test(r) ? 'school' : (STEM.products ? STEM.products.of(r) : '')))); if (!dd) return;
  const isSim = STEM.state.subjects.some(s => s.id === r) || STEM.state.labs.some(l => l.id === r);
  const sub = STEM.state.subjects.find(s => s.id === r) || STEM.ui.subj((STEM.state.labs.find(l => l.id === r) || {}).subject_id);
  const pid = STEM.products ? STEM.products.of(r) : '';
  const here = r === 'schools' || /^s\//.test(r) ? 'school' : pid;   // schools live in Academy
  document.querySelectorAll('#nav a[data-p]').forEach(a => a.dataset.p === here ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  dd.classList.toggle('cur', isSim || pid === 'studio'); if (isSim && sub) dd.style.setProperty('--cur', sub.color); else dd.style.removeProperty('--cur');
  dd.querySelectorAll('.ddmenu a:not(.ddall)').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  if (STEM.closeDD) STEM.closeDD();
};

/* ---------- Keep the top menu on one line: if the links still do not fit (long names, Amharic, many subjects), use the ☰ menu */
STEM.fitNav = () => {
  const root = document.documentElement, nav = $('#nav'); if (!nav) return;
  root.classList.remove('navtight');
  if (innerWidth < 1024) return;
  if (nav.scrollWidth > nav.clientWidth + 2) root.classList.add('navtight');
};
addEventListener('resize', () => { clearTimeout(STEM._fitT); STEM._fitT = setTimeout(STEM.fitNav, 80); });

/* ---------- Menu drawer (the ☰ button on smaller screens) ---------- */
const drawer = $('#drawer'), back = document.querySelector('.drawerback'), menuBtn = document.querySelector('.menubtn');
STEM.renderDrawer = (u, links) => {
  const subjects = STEM.state.subjects.filter(s => s.published !== false), ico = STEM.ico || (() => '');
  const staff = u && (u.role === 'teacher' || u.role === 'admin');
  const seg = (attr, list, cur) => `<div class="seg" role="group">${list.map(([k, t]) => `<button type="button" ${attr}="${k}" aria-pressed="${k === cur}"${attr === 'data-setlang' ? ` lang="${k}"` : ''}>${t}</button>`).join('')}</div>`;
  drawer.innerHTML = `<div class="dhead"><a class="brand" href="#home"><svg viewBox="0 0 40 40" aria-hidden="true"><use href="#logoMark"/></svg><span class="bname"><b>${E(STEM.CONFIG.clubName)}</b></span></a><button class="iconbtn dclose" aria-label="Close menu">✕</button></div>
    ${u ? `<a class="dwho" href="#my/home/settings"><span class="avatar">${E((u.full_name || u.username || '?').split(' ').map(x => x[0]).join('').slice(0, 2))}</span><div><b>${E(u.full_name || u.username)}</b><small>${E(u.role === 'pending' ? 'waiting for approval' : u.role)}${u.grade ? ' · ' + E(u.grade) : ''}</small></div></a>`
      : `<div class="dauth"><a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#login">Log in</a></div>`}
    <button type="button" class="dsearch searchbtn">${ico('search')}<span>Search labs, pages and subjects</span></button>
    <p class="dlabel">Products</p><nav class="dprods">${STEM.products.visible().map(p => `<a href="${STEM.productHref(p, u)}" style="--pc:${p.color}">${ico(p.id)}<span>${E(p.short)}</span>${STEM.products.state(p.id) === 'preview' ? '<small class="soon">soon</small>' : ''}</a>`).join('')}</nav>
    ${u ? `<p class="dlabel">My Askolar</p><nav class="dlinks">${STEM.state.mySchool ? `<a href="#my/school">${ico('academy')}${E(STEM.state.mySchool.name)}</a>` : ''}<a href="#dashboard">${ico('grid')}Overview</a><a href="#my/home/notifications">${ico('bell')}Notifications</a><a href="#profile">${ico('user')}Profile and portfolio</a>${u.role === 'admin' ? `<a href="#my/admin">${ico('shield')}Administration</a>` : staff ? `<a href="#my/community/moderation">${ico('shield')}Reports to review</a>` : ''}<a href="#my/home/settings">${ico('gear')}Account settings</a></nav>` : ''}
    <p class="dlabel">Studio subjects</p><nav class="dchips">${subjects.map(s => `<a href="#${E(s.id)}" style="--c:${E(s.color)}"><i></i>${E(s.name)}</a>`).join('')}<a href="#library" style="--c:#64748b"><i></i>Simulation library</a></nav>
    <p class="dlabel">Community</p><nav class="dlinks"><a href="#community">${ico('community')}Clubs and stories</a><a href="#blog">${ico('book')}Blog</a><a href="#club">${ico('megaphone')}Notices</a><a href="#schools">${ico('academy')}Schools</a><a href="#about">${ico('community')}About Askolar</a></nav>
    <p class="dlabel">Settings</p>
    <div class="dset"><span>Language</span>${seg('data-setlang', (STEM.i18n.LANGS || []).map(x => [x[0], x[2]]), STEM.i18n.lang)}</div>
    <div class="dset"><span>Theme</span>${seg('data-settheme', [['light', 'Light'], ['dark', 'Dark'], ['auto', 'Auto']], STEM.theme.mode)}</div>
    <div class="dset"><span>Lab sounds</span><button class="btn ghost sm soundbtn" aria-pressed="${STEM.sound && STEM.sound.on}">${STEM.sound && STEM.sound.on ? '🔊' : '🔈'}</button></div>
    <div class="dset"><span>App</span><a class="btn ghost sm" href="#app">Get the app</a></div>
    ${u ? '<button class="btn ghost dout">Log out</button>' : ''}`;
  if (STEM.theme) STEM.theme.apply();
  const out = drawer.querySelector('.dout'); if (out) out.onclick = async () => { STEM.closeMenu(); await store.signOut(); ui.toast('Logged out'); location.hash = 'home'; };
  drawer.querySelector('.dclose').onclick = () => STEM.closeMenu();
  drawer.querySelector('.dsearch').addEventListener('click', () => STEM.closeMenu());
  STEM.markDrawer();
};
STEM.markDrawer = () => { const r = decodeURIComponent((location.hash || '#home').slice(1)) || 'home'; drawer.querySelectorAll('a[href^="#"]').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current')); };
STEM.openMenu = () => { drawer.hidden = false; back.hidden = false; requestAnimationFrame(() => { drawer.classList.add('open'); back.classList.add('open'); }); menuBtn.setAttribute('aria-expanded', 'true'); document.body.classList.add('menuopen'); const f = drawer.querySelector('a,button'); if (f) f.focus(); };
STEM.closeMenu = () => { if (drawer.hidden) return; drawer.classList.remove('open'); back.classList.remove('open'); menuBtn.setAttribute('aria-expanded', 'false'); document.body.classList.remove('menuopen'); setTimeout(() => { if (!drawer.classList.contains('open')) { drawer.hidden = true; back.hidden = true; } }, 220); };
menuBtn.onclick = () => drawer.hidden ? STEM.openMenu() : STEM.closeMenu();
back.onclick = () => STEM.closeMenu();
drawer.addEventListener('click', e => { if (e.target.closest('a[href]')) STEM.closeMenu(); if (e.target.closest('[data-setlang],[data-settheme]')) setTimeout(() => STEM.renderNav(), 50); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && !drawer.hidden) { STEM.closeMenu(); menuBtn.focus(); } });
matchMedia('(min-width: 1280px)').addEventListener('change', e => { if (e.matches) STEM.closeMenu(); });

/* ---------- Notices ---------- */
const noticeHTML = STEM.noticeHTML = n => `<article class="notice"><div class="nd"><b>${ui.fmtDate(n.date)}</b>${n.tag ? `<span>${E(n.tag)}</span>` : ''}</div><div><h3>${E(n.title)}</h3><p>${E(n.body)}</p>${n.link ? `<a href="${/^(https:\/\/|#)/.test(n.link) ? E(n.link) : '#'}">${E(n.link_text || 'Open')}</a>` : ''}</div></article>`;
const renderNews = async (sel, max) => {
  try { const n = await store.getNews(); $(sel).innerHTML = n.length ? n.slice(0, max).map(noticeHTML).join('') : '<p class="empty">No notices yet.</p>'; }
  catch (e) { $(sel).innerHTML = '<p class="empty">Notices could not be loaded.</p>'; }
};

/* ---------- Netlify forms (join club, suggest experiment) ---------- */
document.querySelectorAll('form[data-netlify]').forEach(form => form.addEventListener('submit', async e => {
  e.preventDefault();
  const msg = form.querySelector('.formmsg'), btn = form.querySelector('[type=submit]'); btn.disabled = true; msg.textContent = 'Sending…';
  try {
    const res = await fetch('/', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams(new FormData(form)).toString() });
    if (!res.ok) throw new Error(res.status); form.reset(); msg.textContent = 'Thank you! The club leaders will see your message.';
  } catch (err) { msg.textContent = 'Could not send right now. Please try again, or tell a club leader in person.'; }
  btn.disabled = false;
}));

/* ---------- Router ---------- */
let routeNo = 0;
STEM.route = async (opts = {}) => {
  const no = ++routeNo;
  STEM.onLeave.forEach(f => { try { f(); } catch (e) {} });
  STEM.tracker.stop(); STEM.activeSims = []; STEM.themeDirty = true;
  if (STEM.tutor) STEM.tutor.hideAll();
  if (!opts.keepModal) document.querySelectorAll('.modal').forEach(m => m.remove());
  const r = decodeURIComponent((location.hash || '#home').slice(1)) || 'home';
  const u = STEM.state.user;
  // Logged-in pages show inside the app shell (sidebar, product switcher, search, breadcrumbs); public pages keep the website layout
  if (STEM.shell) { try { STEM.shell.apply(r); } catch (e) { console.error(e); } }
  document.querySelectorAll('.view').forEach(v => v.classList.remove('on'));
  document.querySelectorAll('#nav > a, #acct a').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  STEM.markNav(r); if (r === 'library') { const dd = $('#nav .navdd[data-p="studio"]'); if (dd) dd.classList.add('cur'); }
  const fixed = document.querySelector(`.view[data-view="${CSS.escape(r)}"]:not(#dyn)`);
  let title = '';
  if (fixed) {
    fixed.classList.add('on');
    if (r === 'home') { renderNews('#homeNews', 3); let prog = []; if (u) { try { prog = await store.myProgress(); } catch (e) {} } if (no === routeNo) STEM.renderHomeLabs(prog); }
    if (r === 'club') renderNews('#allNews', 50);
    title = r === 'home' ? '' : r[0].toUpperCase() + r.slice(1);
  } else {
    const dyn = $('#dyn'); dyn.classList.add('on');
    let page = null, params = null;
    for (const p of STEM.pages) { params = p.match(r); if (params) { page = p; break; } }
    // opts.soft (live updates): draw the new copy out of sight next to the old one, then swap, so the page does not blink or jump
    const old = opts.soft && page && dyn.firstElementChild && (!page.roles || (u && page.roles.includes(u.role))) ? dyn.firstElementChild : null;
    const holder = document.createElement('div'); if (old) { holder.className = 'softnext'; dyn.appendChild(holder); } else dyn.replaceChildren(holder);
    if (!page) { holder.innerHTML = ui.band('Page not found', 'That page does not exist.') + '<div class="band"><div class="wrap"><a class="btn" href="#home">Go home</a></div></div>'; }
    else if (page.roles && !u && !STEM.authReady.done) { holder.innerHTML = ui.loading; await STEM.authReady; if (no === routeNo) return STEM.route(opts); return; }
    else if (page.roles && !u) { try { sessionStorage.setItem('dscNext', r); } catch (e) {} location.hash = 'login'; return; }
    else if (page.roles && !page.roles.includes(u.role)) { holder.innerHTML = ui.band('Not available', 'Your account does not have access to this page.') + '<div class="band"><div class="wrap"><a class="btn" href="#dashboard">Go to my dashboard</a></div></div>'; }
    else {
      const slow = setTimeout(() => {
        if (old || no !== routeNo || !holder.isConnected) return;
        const w = document.createElement('div'); w.className = 'slowbar';
        w.innerHTML = `<span>This page is taking longer than usual. The internet may be slow.</span><button class="btn sm">Try again</button><a class="btn ghost sm" href="#home">Go home</a>`;
        w.querySelector('button').onclick = () => STEM.route(); holder.prepend(w);
      }, 10000);
      try { await page.render(holder, params); } catch (e) { console.error(e); if (old) { holder.remove(); return; } holder.innerHTML = ui.band('Something went wrong', E(ui.err(e))) + '<div class="band"><div class="wrap"><button class="btn" onclick="STEM.route()">Try again</button> <a class="btn ghost" href="#home">Go home</a></div></div>'; }
      clearTimeout(slow); const sb = holder.querySelector('.slowbar'); if (sb) sb.remove();
      if (no !== routeNo) { if (old) holder.remove(); return; }
      if (old) { const y = window.scrollY; old.remove(); holder.className = ''; window.scrollTo(0, y); }
      title = page.title ? page.title(params) : page.name === 'subject' ? params.s.name : (holder.querySelector('h2') || {}).textContent || '';
    }
  }
  if (STEM.shell) { try { STEM.shell.title(title); } catch (e) {} }
  document.title = (title ? title + ' · ' : '') + STEM.CONFIG.clubName;
  if (STEM.renderTabbar) STEM.renderTabbar();
  if (STEM.markDrawer) STEM.markDrawer(); if (STEM.closeMenu) STEM.closeMenu();
  if (!opts.keepScroll) window.scrollTo(0, 0);
  STEM.current = { r, page: fixed ? r : ((STEM.pages.find(p => { try { return p.match(r); } catch (e) { return false; } }) || {}).name || '') };
  if (STEM.live) STEM.live.rendered(opts);
};
window.addEventListener('hashchange', () => STEM.route());
// Clicking the link of the page you are already on reloads that page (no full reload needed if it got stuck).
document.addEventListener('click', e => {
  const a = e.target.closest('a[href^="#"]'); if (!a || e.ctrlKey || e.metaKey) return;
  const h = a.getAttribute('href'); if (h.length > 1 && h === (location.hash || '#home')) { e.preventDefault(); STEM.route(); }
});
// Any unexpected error: tell the user and offer a way out instead of a frozen page.
let lastErr = 0;
const oops = () => { if (Date.now() - lastErr < 8000) return; lastErr = Date.now(); ui.toast('Something went wrong on this page. Click the menu link again, or go Home.', 'bad'); };
window.addEventListener('unhandledrejection', e => { console.error(e.reason); if (!/abort|timeout|Failed to fetch|NetworkError/i.test(String(e.reason && (e.reason.message || e.reason)))) oops(); });

/* ---------- Start ---------- */
if (store.mode === 'unavailable') setTimeout(() => ui.toast('The server cannot be reached right now: the labs work, but logging in is paused.', 'bad'), 800);
if (store.mode === 'demo') {
  $('#demoBar').hidden = false;
  $('#demoBar .reset').onclick = async () => { if (await ui.confirm('Reset all demo data (accounts, results, labs) to the starting example?', 'Reset', true)) { store.resetDemo(); await ui.loadSiteData(); STEM.state.user = null; STEM.renderNav(); location.hash = 'home'; STEM.route(); } };
}
// Fast start: show the page at once with the subjects and labs saved last time (or the built-in ones),
// then connect to the database in the background and refresh what changed.
// Coming back from Google sign-in with an error: say it in plain words and clean the address bar
(() => { try {
  const q = new URLSearchParams(location.search), h = new URLSearchParams(location.hash.replace(/^#/, ''));
  const err = q.get('error_description') || h.get('error_description') || q.get('error') || '';
  if (err) {
    const msg = /not enabled|unsupported provider/i.test(err) ? 'Sign in with Google is not switched on for this site yet. Log in with your username and password.'
      : /access_denied|cancel/i.test(err) ? 'Google sign-in was cancelled.' : 'Google sign-in did not work. Please try again, or log in with your username and password.';
    setTimeout(() => ui.toast(msg, 'bad'), 600);
    history.replaceState(null, '', location.pathname + '#login');
  }
} catch (e) {} })();
let authDone; STEM.authReady = new Promise(r => { authDone = r; });
if (store.mode === 'demo') { // demo data lives in this browser: instant, so load it before the first page
  try { STEM.state.user = await store.init(); } catch (e) { console.error(e); }
  await STEM.brand.load();
  STEM.authReady.done = true; authDone(); await ui.loadSiteData();
} else ui.loadCachedSiteData();
STEM.renderNav();
STEM.theme.apply();
STEM.route().then(() => STEM.i18n.set(STEM.i18n.lang));
(async () => {
  if (store.mode === 'demo') { store.onChange(async u => { STEM.state.user = u; await ui.loadSiteData(); STEM.renderNav(); if (u) { let next = null; try { next = sessionStorage.getItem('dscNext'); if (next) sessionStorage.removeItem('dscNext'); } catch (e) {} if (next) location.hash = next; } }); return; }
  try { STEM.state.user = await Promise.race([store.init(), new Promise((_, rej) => setTimeout(() => rej(new Error('The database took too long to answer')), 9000))]); }
  catch (e) { console.error(e); ui.toast(navigator.onLine === false ? 'No internet. The labs work; log in again when you are back online.' : 'Could not reach the database. The labs still work.', 'bad'); }
  STEM.authReady.done = true; authDone();
  STEM.brand.load();
  const before = JSON.stringify([STEM.state.subjects, STEM.state.labs]);
  await ui.loadSiteData();
  const changed = before !== JSON.stringify([STEM.state.subjects, STEM.state.labs]);
  STEM.renderNav();
  const r = (location.hash || '#home').slice(1) || 'home';
  // Re-draw the page only if it changed and has no lab running, so a student's experiment is never restarted.
  const hasLab = !!document.querySelector('.view.on canvas');
  if (r === 'home' || (!hasLab && (changed || STEM.state.user))) await STEM.route({ keepScroll: true, keepModal: true });
  STEM.i18n.set(STEM.i18n.lang);
  store.onChange(async u => {
    STEM.state.user = u; await ui.loadSiteData(); STEM.renderNav(); if (u && STEM.offline) STEM.offline.flush();
    if (u) { let next = null; try { next = sessionStorage.getItem('dscNext'); if (next) sessionStorage.removeItem('dscNext'); } catch (e) {} if (next) location.hash = next; }
  });
})();

/* ---------- Animation loop for the simulations ---------- */
// Only labs that are on the screen are drawn, so a page with many labs stays smooth on school computers and phones.
let last = 0, themeTick = 0;
STEM.themeDirty = true;
const loop = t => {
  const dt = Math.min(.05, last ? (t - last) / 1000 : 0); last = t;
  const sims = STEM.activeSims;
  if (sims && sims.length) {
    if (STEM.themeDirty || ++themeTick > 90) { readTheme(); STEM.themeDirty = false; themeTick = 0; }
    for (const s of sims) if (s.frame && s.__vis !== false) { try { s.frame(dt); } catch (e) { if (!s.__err) { s.__err = 1; console.error(e); } } }
  }
  requestAnimationFrame(loop);
};
requestAnimationFrame(loop);
})();
