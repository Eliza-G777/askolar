/* Starts the site: menus, router, home page, notices, forms and the animation loop. Loaded last. */
// supademy.com/<school> is a school's address: show its site (#s/<school>)
(() => { const r = STEM.at.page || (location.hash && location.hash !== '#') ? '' : STEM.at.routeOf(location.pathname);
  if (r) try { history.replaceState(null, '', '/#' + r); } catch (e) {} })();
(async () => {
const { $, readTheme } = STEM, ui = STEM.ui, { E } = ui;
const ownTitle = document.title;   // the page's own title: what a search engine and a visitor who opened this address read
// A public address arrives with its words in it. They stay until its page of the app is drawn; then the page carries on with what it does not say itself.
const asSent = document.querySelector('#dyn > .pgwords'), sent = asSent ? asSent.dataset.words : '', rest = asSent && asSent.querySelector('.pgrest');
if (sent === 'only') STEM.pages.push({ name: 'words', match: r => r === STEM.at.page ? {} : null, render(el) { el.append(asSent); } });
else if (sent) rest.querySelectorAll('[data-first]').forEach(x => x.remove());
const readOn = (el, r) => {
  if (!rest || !sent || sent === 'only' || r !== STEM.at.page || STEM.state.user || STEM.i18n.lang !== 'en') return;
  const lab = sent === 'lab' && el.querySelector('#' + CSS.escape(r)), box = document.createElement(lab ? 'details' : 'section'); box.className = lab ? 'pgmore' : 'pgmore band';
  if (lab) { box.innerHTML = '<summary>About this lab: the idea, the steps and the answer</summary>'; box.append(rest); lab.after(box); } else { box.append(rest); el.append(box); }
};
STEM.configSource = await STEM.resolveConfig();
// <school>.<your domain> is a school's address too (off until a domain is set)
const siteSlug = STEM.schoolFromHost && STEM.schoolFromHost(location.hostname, STEM.CONFIG.schoolDomain);
if (siteSlug) { const front = () => { if (/^#?(home)?$/.test(STEM.at.hash)) try { history.replaceState(null, '', '#s/' + siteSlug); } catch (e) {} }; front(); window.addEventListener('hashchange', front, true); }
// The built site leaves the sample data out of what a live visitor downloads. The demo, and a visit with no server, fetch it now.
if (window.STEM_DEMO && STEM.demoAllowed() && !(STEM.CONFIG.supabaseUrl && STEM.CONFIG.supabaseAnonKey && !window.STEM_TRY)) {
  try { await STEM.loadScript(window.STEM_DEMO).catch(() => STEM.loadScript(window.STEM_DEMO)); }
  catch (e) {
    document.body.insertAdjacentHTML('afterbegin', '<div role="alert" style="padding:14px;text-align:center">Supademy could not load fully. Check your internet, then <a href="" onclick="location.reload();return false">try again</a>.</div>');
    return;
  }
}
STEM.store = STEM.makeStore();
if (STEM.store.mode !== 'unavailable') STEM.shareReads(STEM.store);
// What a visitor did in a lab before signing in: kept for this browser session only, and only sent if the person says yes.
STEM.carry = (() => { const K = 'supademyCarry', get = () => { try { return JSON.parse(sessionStorage.getItem(K) || '[]'); } catch (e) { return []; } }, set = q => { try { q.length ? sessionStorage.setItem(K, JSON.stringify(q.slice(-200))) : sessionStorage.removeItem(K); } catch (e) {} };
  return { add(row) { if (window.STEM_TRY || STEM.state.user) return; set([...get(), row]); }, count: () => get().length,
    async offer(u) { const q = get(); if (!q.length || !u || !['student', 'pending'].includes(u.role) || window.STEM_TRY) return; set([]);
      if (!await STEM.ui.confirm('You did some lab work before signing in. Keep this in your account?', 'Keep it')) return;
      for (const x of q) { try { await STEM.store.trackLab(x.lab, x.subject, x.kind, x.secs, x.inter); } catch (e) { break; } } } }; })();
{ const signIn = STEM.store.signIn; if (signIn) STEM.store.signIn = (...a) => { if (STEM.labsMenu) STEM.labsMenu.forget(); else try { sessionStorage.removeItem('askolarLabIntent'); } catch (e) {} return signIn.apply(STEM.store, a); }; }
const store = STEM.store;
STEM.onLeave = STEM.onLeave || [];
if (siteSlug) STEM.look.fromAddress(siteSlug).then(() => { if (STEM.renderNav) STEM.renderNav(); });   // its name, colours and choice of products

/* ---------- Menus ---------- */
// The person's own products (in their order) and the rest (they sit under More). Visitors: every product on the bar, none under More.
STEM.productSplit = u => {
  const canOpen = p => !u || p.id === 'school' || (STEM.shell && STEM.shell.allowed(STEM.shell.appOf(p.id, u.role), u.role));
  const barAll = STEM.products.bar().filter(canOpen);
  const mineIds = u && STEM.interestsOf ? STEM.interestsOf(u) : null;
  const mine = mineIds ? mineIds.map(id => barAll.find(p => p.id === id)).filter(Boolean) : barAll, rest = mineIds ? barAll.filter(p => !mine.includes(p)) : [];
  return { mine, rest };
};
STEM.renderNav = () => {
  const u = STEM.state.user;
  // Admin-only links (site setup) are shown to admins only; the server checks again on every request
  document.querySelectorAll('.adminonly').forEach(a => { a.hidden = !(u && u.role === 'admin'); });
  const pstate = id => STEM.products.state(id);
  const chev = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><path d="M2 4.5 6 8.5 10 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
  // Supademy 3.2: Labs · Learn · Tutors · Compete · Schools · Studio · More. Logged in: the person's own products come first (the one they came for is first), the rest sit under More.
  const { mine, rest } = STEM.productSplit(u);
  const link = p => { const soon = pstate(p.id) === 'preview' ? '<small class="soon">soon</small>' : '';
    if (p.id === 'studio') return `<div class="navdd" data-p="studio"><button type="button" class="ddbtn" aria-expanded="false" aria-haspopup="true">${E(p.short)} ${chev}</button><div class="ddmenu lm" hidden>${STEM.labsMenu ? STEM.labsMenu.html(u) : '<a class="ddall" href="#labs">Labs →</a>'}</div></div>`;
    return `<div class="navdd pdd" data-p="${p.id}"><a class="ddlink" href="${STEM.productHref(p, u)}" data-p="${p.id}" style="--pc:${p.color}">${E(p.short)}${soon}</a><button type="button" class="ddbtn ddchev" aria-expanded="false" aria-haspopup="true" aria-label="What is in ${E(p.name)}">${chev}</button><div class="ddmenu pm" hidden>${STEM.productMenu(p.id, u)}</div></div>`; };
  const was = document.querySelector('#nav .navdd.open'), stay = was && was.dataset.p;   // a menu opened while the page was still loading stays open
  $('#nav').innerHTML = `${mine.map(link).join('')}<div class="navdd pdd" data-p="more"><button type="button" class="ddbtn" aria-expanded="false" aria-haspopup="true">More ${chev}</button><div class="ddmenu pm" hidden>${STEM.moreMenu(u, rest)}</div></div>`;
  wireDropdown(stay);
  // the Labs menu arrives once the page stands, or as soon as someone reaches for it
  const labs = $('#nav .navdd[data-p="studio"] .ddmenu');
  if (labs && STEM.labsMenu) STEM.labsMenu.wire(labs, u);
  else if (labs) { const fill = () => (STEM.i18n.lang === 'en' ? Promise.resolve() : STEM.loadScript('assets/js/lang/menu-words.js').catch(() => {})).then(() => STEM.loadScript('assets/js/space/labsmenu.js')).then(() => { if (labs.isConnected && !labs.dataset.on) { labs.dataset.on = 1; labs.innerHTML = STEM.labsMenu.html(u); STEM.labsMenu.wire(labs, u); } }).catch(() => {}); ['pointerenter', 'focusin', 'click'].forEach(e => labs.parentElement.addEventListener(e, fill, { once: true })); setTimeout(() => (window.requestIdleCallback || setTimeout)(fill), 1500); }
  requestAnimationFrame(STEM.fitNav);
  // the school the person belongs to, next to their name (students: their school portal)
  const sc = u && STEM.state.mySchool, scol = sc && /^#[0-9a-f]{6}$/i.test(sc.color || '') ? sc.color : '#4f46e5';
  const first = u ? (u.full_name || u.username).split(' ')[0] : '', inits = u ? (u.full_name || u.username || '?').split(' ').map(x => x[0]).join('').slice(0, 2).toUpperCase() : '';
  const profile = !u ? '' : u.role === 'tutor' ? '#my/tutors/profile' : u.role === 'parent' ? '#my/home/settings' : '#profile';
  const dark = STEM.theme && STEM.theme.mode === 'dark';
  $('#acctBtn').innerHTML = u ? `${sc ? `<a class="schip${sc.managing ? ' managing' : ''}" href="#my/school" title="${E(sc.managing ? 'Managing ' + sc.name : sc.name)}" aria-label="${E(sc.managing ? 'Managing ' + sc.name : sc.name)}" style="--sc:${scol};--son:${ui.onColor(scol)}">${sc.logo && !STEM.lowData.skip(sc.logo) ? `<img src="${E(sc.logo)}" alt="">` : `<span class="schipl">${E((sc.name || '?').trim().charAt(0))}</span>`}<span class="schipn">${E(sc.name)}</span></a>` : ''}
    <div class="acctmenu"><button type="button" class="acctb btn ghost sm" aria-haspopup="menu" aria-expanded="false" aria-label="Account menu for ${E(first)}"><span class="acctav" aria-hidden="true">${E(inits)}</span><span class="acctn">${E(first)}</span>${chev}</button>
      <div class="acctpanel" role="menu" hidden><p class="acctwho"><span class="acctav" aria-hidden="true">${E(inits)}</span><span><b>${E(u.full_name || u.username)}</b><small>${E({ student: 'Student', teacher: 'Teacher', admin: 'Supademy team', pending: 'Waiting for approval', educator: 'Independent teacher', parent: 'Parent', tutor: 'Tutor' }[u.role] || u.role)}</small></span></p>
        <a role="menuitem" href="#dashboard">${STEM.ico('home')}My Supademy</a><a role="menuitem" href="${profile}">${STEM.ico('user')}My profile</a>${sc ? `<a role="menuitem" class="acctsch" href="#my/school">${STEM.ico('school')}<span>${E(sc.name)}</span></a>` : ''}${u.role === 'admin' ? `<a role="menuitem" href="#my/admin">${STEM.ico('shield')}Administration</a>` : ''}
        <hr role="separator"><a role="menuitem" href="#my/home/settings">${STEM.ico('gear')}Settings</a><a role="menuitem" href="#look">${STEM.ico('spark')}Colours and text</a><a role="menuitem" href="#privacy">${STEM.ico('shield')}Privacy</a>
        <div class="acctset acctlang" role="group" aria-label="Language"><span>${STEM.ico('globe')}Language</span><span class="seg">${(STEM.i18n.LANGS || []).map(x => `<button type="button" data-setlang="${x[0]}" lang="${x[0]}" aria-pressed="${x[0] === STEM.i18n.lang}">${x[2]}</button>`).join('')}</span></div>
        <div class="acctset"><span>${STEM.ico('eye')}Dark mode</span><button type="button" class="acctdark" role="switch" aria-checked="${dark}" aria-label="Dark mode"><i></i></button></div>
        <hr role="separator"><button type="button" role="menuitem" class="acctsend">${STEM.ico('switch')}Open this page on my computer</button>
        <button type="button" role="menuitem" class="acctswap">${STEM.ico('users')}Switch account</button>
        <button type="button" role="menuitem" class="acctout">${STEM.ico('out')}Log out</button></div></div>`
    : `<a class="btn ghost sm" href="#login">Log in</a><a class="btn y sm" href="#signup" data-from-here>Sign up</a>`;
  wireAccount();
  // the old second bar of links is gone: the account menu and the product menus replace it
  $('#acct').hidden = true; $('#acct').innerHTML = '';
  if (STEM.renderTabbar) STEM.renderTabbar();
  STEM.renderDrawer(u, []);
  if (STEM.renderFooter) STEM.renderFooter();
  $('#heroCtas').innerHTML = (u ? `<a class="btn y" href="#dashboard">Open my Supademy</a><a class="btn ghost" href="#my/labs/labs">Explore labs</a>` : `<a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#labs">Try a lab now</a>`);
  if (STEM.renderHomeProducts) STEM.renderHomeProducts();
  if (STEM.renderBell) STEM.renderBell();
  if (STEM.navAt) STEM.markNav(STEM.navAt, true);   // drawn again after the page: the place is marked again
};
// The account menu (the avatar at the right of the bar)
function wireAccount() {
  const box = document.querySelector('#acctBtn .acctmenu'); if (!box) return;
  const b = box.querySelector('.acctb'), panel = box.querySelector('.acctpanel');
  const set = v => { panel.hidden = !v; b.setAttribute('aria-expanded', String(v)); };
  STEM.closeAccount = () => set(false);
  b.onclick = e => { e.stopPropagation(); set(panel.hidden); if (!panel.hidden && e.detail === 0) { const f = panel.querySelector('a'); if (f) f.focus(); } };
  panel.onclick = e => { e.stopPropagation(); if (e.target.closest('a')) set(false);
    const dk = e.target.closest('.acctdark'); if (dk) { const on = dk.getAttribute('aria-checked') !== 'true'; STEM.theme.set(on ? 'dark' : 'light'); dk.setAttribute('aria-checked', String(on)); }
    const lg = e.target.closest('[data-setlang]'); if (lg) setTimeout(() => { STEM.renderNav(); const p = document.querySelector('#acctBtn .acctpanel'); if (p) { p.hidden = false; document.querySelector('#acctBtn .acctb').setAttribute('aria-expanded', 'true'); } }, 60); };
  panel.querySelector('.acctsend').onclick = async () => { set(false); try { await STEM.sendToComputer(); ui.toast('Sent. Open Notifications on your computer to continue.'); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  panel.querySelector('.acctswap').onclick = () => { set(false); STEM.switchAccount(); };
  panel.querySelector('.acctout').onclick = async () => { set(false); await store.signOut(); ui.toast('Logged out'); STEM.at.hash = 'home'; };
  panel.onkeydown = e => { if (e.key === 'Escape') { set(false); b.focus(); } };
}
document.addEventListener('click', e => { if (!e.target.closest('.acctmenu') && STEM.closeAccount) STEM.closeAccount(); }, true);   // first, so a menu that keeps its click to itself closes this one too
document.addEventListener('keydown', e => { if (e.key === 'Escape' && STEM.closeAccount) STEM.closeAccount(); });
addEventListener('hashchange', () => { if (STEM.closeAccount) STEM.closeAccount(); });

/* ---------- Simulations drop-down ---------- */
function wireDropdown(stay) {
  const all = [...document.querySelectorAll('#nav .navdd')]; if (!all.length) return;
  const fine = matchMedia('(hover: hover) and (pointer: fine)').matches;
  const set = (dd, v) => { const menu = dd.querySelector('.ddmenu'), btn = dd.querySelector('.ddbtn'); menu.hidden = !v; btn.setAttribute('aria-expanded', String(v)); dd.classList.toggle('open', v); if (v) { menu.style.marginInlineStart = ''; const r = menu.getBoundingClientRect(); const dx = r.left < 8 ? 8 - r.left : r.right > innerWidth - 8 ? innerWidth - 8 - r.right : 0; if (dx) menu.style.marginInlineStart = Math.round(dx) + 'px'; }
    if (v && dd.classList.contains('pdd') && STEM.productMenuFill) STEM.productMenuFill(menu); };
  all.forEach(dd => {
    const btn = dd.querySelector('.ddbtn'), menu = dd.querySelector('.ddmenu');
    const open = v => { if (v) all.forEach(o => o !== dd && set(o, false)); set(dd, v); };
    btn.onclick = e => { e.stopPropagation(); e.preventDefault(); open(menu.hidden); if (!menu.hidden) { const f = menu.querySelector('a'); if (f && e.detail === 0) f.focus(); } };
    let t; if (fine) { dd.onmouseenter = () => { clearTimeout(t); t = setTimeout(() => open(true), dd.classList.contains('pdd') ? 120 : 0); }; dd.onmouseleave = () => { clearTimeout(t); t = setTimeout(() => open(false), 180); }; }
    dd.onkeydown = e => { if (e.key === 'Escape') { open(false); btn.focus(); } };
    menu.onclick = e => { const a = e.target.closest('a'); if (!a) return; open(false);
      if (a.dataset.to === 'studio-search') { try { sessionStorage.setItem('branaFocusSearch', '1'); } catch (er) {} if (STEM.at.hash === '#labs') { e.preventDefault(); STEM.route(); } } };
  });
  STEM.closeDD = () => all.forEach(dd => set(dd, false));
  const was = stay && all.find(dd => dd.dataset.p === stay); if (was) set(was, true);
}
document.addEventListener('click', e => { if (STEM.closeDD && !e.target.closest('.navdd')) STEM.closeDD(); });
document.addEventListener('click', e => { document.querySelectorAll('details.navmore[open]').forEach(d => { if (!d.contains(e.target) || e.target.closest('.nmlist a')) d.open = false; }); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && STEM.closeDD) STEM.closeDD(); });
STEM.markNav = (r, again) => { STEM.navAt = r;
  const dd = $('#nav .navdd[data-p="studio"]'); document.querySelectorAll('#nav .pdd').forEach(d => d.classList.toggle('cur', d.dataset.p === (r === 'schools' || /^s\//.test(r) ? 'school' : (STEM.products ? STEM.products.of(r) : '')))); if (!dd) return;
  const isSim = STEM.state.subjects.some(s => s.id === r) || STEM.state.labs.some(l => l.id === r);
  const sub = STEM.state.subjects.find(s => s.id === r) || STEM.ui.subj((STEM.state.labs.find(l => l.id === r) || {}).subject_id);
  const pid = STEM.products ? STEM.products.of(r) : '';
  const here = r === 'schools' || /^s\//.test(r) ? 'school' : pid;   // schools live in Academy
  document.querySelectorAll('#nav a[data-p]').forEach(a => a.dataset.p === here ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  dd.classList.toggle('cur', isSim || pid === 'studio' || r === 'library');
  dd.querySelectorAll('.ddmenu a:not(.ddall)').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  if (STEM.closeDD && !again) STEM.closeDD();
};

/* ---------- Keep the top menu on one line: if the links still do not fit (long names, Amharic, many subjects), use the ☰ menu */
STEM.fitNav = () => {
  const root = document.documentElement, nav = $('#nav'); if (!nav) return;
  root.classList.remove('navtight');
  if (innerWidth < 1024) return;
  const open = nav.querySelector('.navdd.open .ddmenu'); if (open) open.style.display = 'none';   // only the links are measured: an open menu is wider than they are
  const tight = nav.scrollWidth > nav.clientWidth + 2; if (open) open.style.display = '';
  if (tight) root.classList.add('navtight');
};
addEventListener('resize', () => { clearTimeout(STEM._fitT); STEM._fitT = setTimeout(STEM.fitNav, 80); });

/* ---------- Menu drawer (the ☰ button on smaller screens) ---------- */
const drawer = $('#drawer'), back = document.querySelector('.drawerback'), menuBtn = document.querySelector('.menubtn');
STEM.renderDrawer = (u, links) => {
  const ico = STEM.ico || (() => ''), split = STEM.productSplit(u), staff = u && u.role === 'teacher';
  const seg = (attr, list, cur) => `<div class="seg" role="group">${list.map(([k, t]) => `<button type="button" ${attr}="${k}" aria-pressed="${k === cur}"${attr === 'data-setlang' ? ` lang="${k}"` : ''}>${t}</button>`).join('')}</div>`;
  const link = (h, i, t) => `<a href="${h}">${ico(i)}${t}</a>`, was = drawer.querySelector('.dmore'), open = was && was.open;
  // Short on purpose: who you are, the places, your own few links, the language. Everything used once in a while is under More.
  drawer.innerHTML = `<div class="dhead">${u ? `<a class="dwho" href="${u.role === 'tutor' ? '#my/tutors/profile' : u.role === 'parent' ? '#my/home/settings' : '#profile'}"><span class="avatar">${E((u.full_name || u.username || '?').split(' ').map(x => x[0]).join('').slice(0, 2))}</span><span><b>${E(u.full_name || u.username)}</b><small>My profile</small></span></a>`
      : `<div class="dauth"><a class="btn y sm" href="#signup">Sign up</a><a class="btn ghost sm" href="#login">Log in</a></div>`}<button class="iconbtn dclose" aria-label="Close menu">✕</button></div>
    <nav class="dprods" aria-label="Places">${[...split.mine, ...split.rest].map(p => `<a href="${STEM.productHref(p, u)}" style="--pc:${p.color}">${ico(p.id)}<span>${E(p.short)}</span></a>`).join('')}</nav>
    <nav class="dlinks">${u ? `${STEM.state.mySchool ? link('#my/school', 'academy', E(STEM.state.mySchool.name)) : ''}${link('#my/home/notifications', 'bell', 'Notifications')}${u.role === 'admin' ? link('#my/admin', 'shield', 'Administration') : staff ? link('#my/community/moderation', 'shield', 'Reports to review') : ''}${link('#my/home/settings', 'gear', 'Settings')}` : ''}${link('#help', 'flag', 'Help')}</nav>
    <div class="dbox"><div class="dset"><span>Language</span><select class="dlang" aria-label="Language" data-noi18n>${(STEM.i18n.LANGS || []).map(x => `<option value="${x[0]}" lang="${x[0]}"${x[0] === STEM.i18n.lang ? ' selected' : ''}>${x[1]}</option>`).join('')}</select></div>
    <details class="dmore"${open ? ' open' : ''}><summary>More</summary>
      <div class="dset"><span>Theme</span>${seg('data-settheme', [['light', 'Light'], ['dark', 'Dark'], ['auto', 'Auto']], STEM.theme.mode)}</div>
      <div class="dset"><span>Save data</span>${seg('data-setdata', [['auto', 'Auto'], ['on', 'On'], ['off', 'Off']], STEM.lowData.setting())}</div>
      <div class="dset"><span>Lab sounds</span><button class="btn ghost sm soundbtn" aria-pressed="${STEM.sound && STEM.sound.on}">${STEM.sound && STEM.sound.on ? STEM.ico('sound') : STEM.ico('mute')}</button></div>
      <nav class="dlinks">${link('#look', 'spark', 'Colours and text')}${link('#app', 'studio', 'Get the app')}${link('#blog', 'book', 'Blog')}${link('#about', 'community', 'About Supademy')}</nav></details></div>
    ${u ? '<div class="dend"><button class="btn ghost sm dswap">Switch account</button><button class="btn ghost sm dout">Log out</button></div>' : ''}`;
  drawer.querySelector('.dlang').onchange = e => { STEM.i18n.set(e.target.value); setTimeout(() => STEM.renderNav(), 50); };
  if (STEM.theme) STEM.theme.apply();
  const swap = drawer.querySelector('.dswap'); if (swap) swap.onclick = () => { STEM.closeMenu(); STEM.switchAccount(); };
  const out = drawer.querySelector('.dout'); if (out) out.onclick = async () => { STEM.closeMenu(); await store.signOut(); ui.toast('Logged out'); STEM.at.hash = 'home'; };
  drawer.querySelector('.dclose').onclick = () => STEM.closeMenu();
  STEM.markDrawer();
};
STEM.markDrawer = () => { const r = decodeURIComponent((STEM.at.hash || '#home').slice(1)) || 'home'; drawer.querySelectorAll('a[href^="#"]').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current')); };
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
  STEM.at.tidy();
  const early = document.documentElement.dataset.early === 'page';
  let r = decodeURIComponent((STEM.at.hash || '#home').slice(1)) || 'home';
  if (STEM.LAB_MOVED[r]) { r = STEM.LAB_MOVED[r]; history.replaceState(null, '', '#' + r); STEM.at.tidy(); }   // an old link to a lab that was merged into another
  const u = STEM.state.user;
  if (u && STEM.siteReady) STEM.drawnFor = STEM.at.hash;   // drawn with the person and their school known
  if (STEM.forgetReads && STEM.current && !opts.keepReads) STEM.forgetReads();   // the next screen asks afresh
  // Logged-in pages show inside the app shell (sidebar, product switcher, search, breadcrumbs); public pages keep the website layout
  if (STEM.shell) { try { STEM.shell.apply(r); } catch (e) { console.error(e); } }
  document.documentElement.removeAttribute('data-early');   // theme-boot.js: the home page shown before the scripts were here
  document.querySelectorAll('.view').forEach(v => v.classList.remove('on'));
  document.querySelectorAll('#nav > a, #acct a').forEach(a => a.getAttribute('href') === '#' + r ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  STEM.markNav(r);
  const fixed = document.querySelector(`.view[data-view="${CSS.escape(r)}"]:not(#dyn)`);
  let title = '';
  if (fixed) {
    fixed.classList.add('on');
    if (r === 'home') renderNews('#homeNews', 2);
    if (r === 'club') renderNews('#allNews', 50);
    title = r === 'home' ? '' : r[0].toUpperCase() + r.slice(1);
  } else {
    const dyn = $('#dyn'); dyn.classList.add('on');
    let page = null, params = null;
    for (const p of STEM.pages) { params = p.match(r); if (params) { page = p; break; } }
    // opts.soft (live updates): draw the new copy out of sight next to the old one, then swap, so the page does not blink or jump
    const old = opts.soft && page && dyn.firstElementChild && (!page.roles || (u && page.roles.includes(u.role))) ? dyn.firstElementChild : early && page && sent !== 'only' ? asSent : null;
    const waited = dyn.querySelector('.pgload'), holder = document.createElement('div'); if (old) { holder.className = 'softnext'; dyn.appendChild(holder); } else dyn.replaceChildren(holder);
    if (!page) { const to = STEM.notFound.means(r); if (to) { location.replace('#' + to); return; } STEM.notFound.draw(holder, r); }
    else if (page.roles && !u && !STEM.authReady.done) { holder.innerHTML = ui.loading; await STEM.authReady; if (no === routeNo) return STEM.route(opts); return; }
    else if (page.roles && !u) { try { sessionStorage.setItem('dscNext', r); } catch (e) {} STEM.at.hash = 'login'; return; }
    // an account made with Google or an email that has not said who it is yet (pending): always choose first, never land inside a teacher's menus
    else if (page.roles && u.role === 'pending' && u.via && page.name !== 'welcome') { location.replace('#welcome'); return; }
    else if (page.name === 'profile' && u.role === 'parent') { location.replace('#my/home/settings'); return; }   // a parent has no student CV
    else if (page.roles && !page.roles.includes(u.role)) { holder.innerHTML = ui.band('Not available', 'Your account does not have access to this page.') + '<div class="band"><div class="wrap"><a class="btn" href="#dashboard">Go to my dashboard</a></div></div>'; }
    else {
      // Many pages ask for their data before they draw anything. After a moment a loading sign stands there instead of an empty page.
      let sign = null, eye = null;
      const signOff = () => { if (eye) eye.disconnect(); if (sign) sign.remove(); }, signOn = () => {
        if (no !== routeNo || !holder.isConnected || holder.firstElementChild) return;
        sign = document.createElement('div'); sign.className = 'band pgload'; sign.innerHTML = `<div class="wrap">${ui.loading}</div>`; holder.after(sign);
        eye = new MutationObserver(() => { if (holder.firstElementChild) signOff(); }); eye.observe(holder, { childList: true });
      };
      const soon = old ? 0 : setTimeout(signOn, waited ? 0 : 200);
      const slow = setTimeout(() => {
        if (old || no !== routeNo || !holder.isConnected || dyn.querySelector('.skslow:not([hidden])')) return;
        const w = document.createElement('div'); w.className = 'slowbar';
        w.innerHTML = `<span>This page is taking longer than usual. The internet may be slow.</span><button class="btn sm">Try again</button><a class="btn ghost sm" href="#home">Go home</a>`;
        w.querySelector('button').onclick = () => STEM.route(); holder.prepend(w);
      }, 10000);
      try { await page.render(holder, params); } catch (e) { console.error(e); if (old) { holder.remove(); return; } holder.innerHTML = ui.band('Something went wrong', E(ui.err(e))) + '<div class="band"><div class="wrap"><button class="btn" onclick="STEM.route()">Try again</button> <a class="btn ghost" href="#home">Go home</a></div></div>'; }
      clearTimeout(soon); signOff(); clearTimeout(slow); const sb = holder.querySelector('.slowbar'); if (sb) sb.remove();
      if (no !== routeNo) { if (old) holder.remove(); return; }
      if (old) { const y = window.scrollY; old.remove(); dyn.querySelectorAll('.pgload').forEach(x => x.remove()); holder.className = ''; window.scrollTo(0, y); }
      readOn(holder, r);
      title = page.title ? page.title(params) : page.name === 'subject' ? params.s.name : (holder.querySelector('h2') || {}).textContent || '';
    }
  }
  ui.pageTitle($('#dyn'));
  if (STEM.shell) { try { STEM.shell.title(title); } catch (e) {} }
  document.title = !u && r === (STEM.at.page || 'home') ? ownTitle : title ? (STEM.SIMS.find(s => s.id === r) || { title }).title + ' · ' + STEM.CONFIG.clubName : STEM.CONFIG.clubName;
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
  const h = a.getAttribute('href'); if (h.length > 1 && h === (STEM.at.hash || '#home')) { e.preventDefault(); STEM.route(); }
});
// A real address (/labs/ohms-law/) that is a page of the app opens in place, without loading the site again.
document.addEventListener('click', e => {
  const a = e.target.closest('a[href^="/"]'); if (!a || e.defaultPrevented || e.button || e.ctrlKey || e.metaKey || e.shiftKey || a.target || a.hasAttribute('download')) return;
  const to = a.getAttribute('href'), r = STEM.at.routeOf(to, true) || (a.dataset.r || ''); if (!r) return;
  e.preventDefault(); if ('#' + r === STEM.at.hash) STEM.route(); else STEM.at.hash = r;
});
// Any unexpected error: tell the user and offer a way out instead of a frozen page.
let lastErr = 0;
const oops = () => { if (Date.now() - lastErr < 8000) return; lastErr = Date.now(); ui.toast('Something went wrong on this page. Click the menu link again, or go Home.', 'bad'); };
window.addEventListener('unhandledrejection', e => { console.error(e.reason); if (!/abort|timeout|Failed to fetch|NetworkError/i.test(String(e.reason && (e.reason.message || e.reason)))) oops(); });

/* ---------- Start ---------- */
if (store.mode === 'unavailable') setTimeout(() => ui.toast('The server cannot be reached right now: the labs work, but logging in is paused.', 'bad'), 800);
if (store.mode === 'demo' && window.STEM_TRY) STEM.loadScript('assets/js/space/try.js').then(() => STEM.tryStart()).catch(() => {});   // /try: its own bar and its own start
else if (store.mode === 'demo') {
  $('#demoBar').hidden = false;
  $('#demoBar .reset').onclick = async () => { if (await ui.confirm('Reset all demo data (accounts, results, labs) to the starting example?', 'Reset', true)) { store.resetDemo(); await ui.loadSiteData(); STEM.state.user = null; STEM.renderNav(); STEM.at.hash = 'home'; STEM.route(); } };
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
const firstPage = () => STEM.route().then(() => STEM.i18n.set(STEM.i18n.lang)).finally(() => document.documentElement.removeAttribute('data-wait'));
const words = STEM.i18n.ready(); if (words) words.then(firstPage); else firstPage();
(async () => {
  if (store.mode === 'demo') { store.onChange(async u => { STEM.state.user = u; await ui.loadSiteData(); STEM.renderNav(); if (u && STEM.offline && !window.STEM_TRY) { STEM.offline.flush(); STEM.carry.offer(u); } if (u) { let next = null; try { next = sessionStorage.getItem('dscNext'); if (next) sessionStorage.removeItem('dscNext'); } catch (e) {} if (next) STEM.at.hash = next; } }); return; }
  // Listening from the start: a slow start-up is still loading while someone signs in, and that sign-in must not be lost.
  const signedIn = async u => {
    STEM.state.user = u; await ui.loadSiteData(); STEM.renderNav(); if (u && STEM.offline) { STEM.offline.flush(); STEM.carry.offer(u); }
    if (u) { let next = null; try { next = sessionStorage.getItem('dscNext'); if (next) sessionStorage.removeItem('dscNext'); } catch (e) {} if (next) STEM.at.hash = next; }
  };
  store.onChange(signedIn);
  const started = store.init();
  try { STEM.state.user = await Promise.race([started, new Promise((_, rej) => setTimeout(() => rej(new Error('The database took too long to answer')), 9000))]); }
  catch (e) {
    console.error(e); ui.toast(navigator.onLine === false ? 'No internet. The labs work; log in again when you are back online.' : 'Could not reach the database. The labs still work.', 'bad');
    started.then(u => { if (u && !STEM.state.user) signedIn(u); }, () => {});   // a saved login that arrives late still counts
  }
  STEM.brand.load();
  const before = JSON.stringify([STEM.state.subjects, STEM.state.labs]);
  const site = ui.loadSiteData().finally(() => { STEM.siteReady = true; });
  // A signed-in page waits for sign-in. It is drawn once, when the person's school, subjects and labs are here too (after 3 s on a slow link).
  await Promise.race([site.catch(() => {}), new Promise(done => setTimeout(done, 3000))]);
  STEM.authReady.done = true; authDone();
  await site;
  const changed = before !== JSON.stringify([STEM.state.subjects, STEM.state.labs]);
  STEM.renderNav();
  const r = (STEM.at.hash || '#home').slice(1) || 'home';
  // Draw again only what was drawn before the person and their school were known (a page that waited for them is already right: drawing it again
  // would ask for everything twice). Never with a lab running, so a student's experiment is not restarted.
  const hasLab = !!document.querySelector('.view.on canvas'), fresh = STEM.drawnFor === STEM.at.hash;
  if (!fresh && (!STEM.live || STEM.live.quiet()) && (r === 'home' || (!hasLab && (changed || STEM.state.user)))) await STEM.route({ keepScroll: true, keepModal: true, keepReads: true });
  STEM.i18n.set(STEM.i18n.lang);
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
    for (const s of sims) if (s.frame && s.__vis !== false) { try { s.frame(dt * (s.speed ?? 1)); } catch (e) { if (!s.__err) { s.__err = 1; console.error(e); } } }
  }
  requestAnimationFrame(loop);
};
requestAnimationFrame(loop);
})();
