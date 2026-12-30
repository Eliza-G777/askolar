/* Supademy 2.0: one family of products.
   Learn (classes, courses, exams) · Labs (simulations) · Studio (projects, Python, AI studio, portfolio) ·
   Explore (competitions, tutors, clubs, community) · School (the school's own space; the family space for parents) · My Space.
   This file gives Studio and Explore their home pages and public pages; the menus live in shell.js. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const P = STEM.appPages = STEM.appPages || {};
const tiles = list => `<div class="ftiles">${list.map(([href, icon, title, line, color]) => `<a class="ftile" href="${href}" style="--pc:${color}"><span class="fti">${ico(icon)}</span><span><b>${E(title)}</b><small>${E(line)}</small></span>${ico('arrow', 'fta')}</a>`).join('')}</div>`;

/* ---------- Explore: competitions, tutors, clubs and community ---------- */
P.explore = P.explore || {};
P.explore.overview = async (el, u) => {
  const parts = STEM.products.parts('explore').map(p => p.id);
  const T = [
    parts.includes('challenges') && ['#my/challenges/competitions', 'trophy', 'Competitions', 'Quizzes and hackathons in any subject', '#e11d48'],
    parts.includes('tutors') && ['#my/tutors', 'tutors', u.role === 'tutor' ? 'My tutoring' : 'Tutors', u.role === 'tutor' ? 'Your profile, requests and reviews' : 'Find a checked tutor', '#059669'],
    parts.includes('community') && ['#my/community/clubs', 'users', 'Clubs', 'Join a club at your school', '#0891b2'],
    parts.includes('community') && ['#my/community', 'list', 'Community', 'Stories and posts from learners', '#4338ca']].filter(Boolean);
  el.innerHTML = D.head('Explore', 'Competitions, tutors, clubs and the community: where learning meets other people.') + tiles(T) + `<div class="fopen">${ui.loading}</div>`;
  const box = el.querySelector('.fopen');
  if (!parts.includes('challenges') || !store().listCompetitions) { box.innerHTML = ''; return; }
  const open = (await safe(() => store().listCompetitions(), [])).filter(c => STEM.competitionPhase(c) !== 'past').slice(0, 3);
  box.innerHTML = D.panel('Competitions you can join', open.length ? `<div class="kgrid">${open.map(STEM.competitionCard).join('')}</div>` : D.empty('No competition is open right now.'), '<a href="#my/challenges/competitions">All →</a>');
};

/* ---------- My Space: your own page ---------- */
P.home = P.home || {};
P.home.space = async (el, u) => { // 3.3: My Space was a page of links that the Home menu already has; old links go to the person's home
  location.replace('#' + (await STEM.homeFor(u))); return;
  const learner = ['student', 'teacher', 'admin', 'educator'].includes(u.role), sc = STEM.state.mySchool;
  const role = { student: 'Student', teacher: 'Teacher', admin: 'Supademy team', pending: 'Waiting for approval', parent: 'Parent', tutor: 'Tutor', educator: 'Independent teacher' }[u.role] || '';
  el.innerHTML = `<section class="spacehead"><span class="avatar big" style="--pc:#4338ca">${E((u.full_name || u.username || '?').split(/\s+/).map(x => x[0] || '').join('').slice(0, 2).toUpperCase())}</span>
    <div><h2>${E(u.full_name || u.username)}</h2><p>${E(role)}${sc ? ' · ' + E(sc.name) : ''}${u.grade ? ' · ' + E(u.grade) : ''}</p></div></section>` + tiles([
      learner && ['#profile', 'user', 'Portfolio', 'Your projects, certificates and CV', '#4338ca'],
      ['student', 'pending'].includes(u.role) && ['#certificates', 'award', 'Certificates', 'What you have earned', '#4f46e5'],
      ['#my/home/notifications', 'bell', 'Notifications', 'Marked work, messages and news', '#d97706'],
      u.role === 'student' && ['#my/home/family', 'users', 'My family', 'Let a parent follow your progress', '#0f766e'],
      u.role === 'parent' && ['#my/family', 'users', 'My children', 'Marks, attendance and report cards', '#0f766e'],
      ['#my/home/settings', 'gear', 'Settings and my products', 'Your account, password and the products in your menus', '#475569']].filter(Boolean));
};

/* ---------- Public pages: #studio and #explore ---------- */
const L = STEM.lp;
const landing = (id, render) => {
  STEM.pages.push({ name: 'product-' + id, match: r => r === STEM.productPath(id) ? {} : null, title: () => STEM.products.get(id).name, async render(el) {
    const p = STEM.products.get(id);
    if (STEM.products.state(id) === 'off') { el.innerHTML = ui.band(E(p.name), 'This part of Supademy is switched off at the moment.'); return; }
    el.classList.add('landing'); el.style.setProperty('--pc', p.color); await render(el, p);
  } });
};
const go = (p, label) => me() ? `<a class="btn y" href="#my/${p.path}">${label} ${ico('arrow')}</a>` : `<a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#login">Log in</a>`;
landing('explore', async (el, p) => {
  el.innerHTML = L.hero({ p, title: 'Learning is better <span class="hl">together.</span>', lead: 'Explore brings people into your learning: compete for yourself or your school, find a checked tutor, join a club, and share what you made.',
    ctas: go(p, 'Open Explore'), visual: `<div class="kgrid lcompx">${ui.skeleton('Loading…', 2)}</div>` }) +
    L.sec('Four ways in', '', tiles([['#competitions', 'trophy', 'Competitions', 'Quizzes and hackathons in any subject', '#e11d48'], ['#tutors', 'tutors', 'Tutors', 'Checked tutors, online or at home', '#059669'],
      ['#community', 'users', 'Clubs and community', 'Clubs, stories and learning together, safely', '#0891b2'], ['#schools', 'school', 'Schools', 'Every school on Supademy', '#0f766e']])) +
    L.cta(p, 'One account opens everything.') + L.others('explore');
  const box = el.querySelector('.lcompx');
  if (box && store().listCompetitions) { const list = (await safe(() => store().listCompetitions(), [])).filter(c => STEM.competitionPhase(c) === 'open').slice(0, 2);
    box.innerHTML = list.length ? list.map(STEM.competitionCard).join('') : '<p class="note">New competitions are on the way.</p>'; }
});
})();
