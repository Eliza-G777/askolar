/* Supademy product pages: #labs, #tutors, #projects, #academy, #challenges, #community, a school's page
   (#academy/<school>) and a community's page (#community/<community>), plus the product cards on the home page.
   Each page says plainly what works today and what is still being built: nothing here pretends to work. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, safe = async (f, d) => { try { return await f(); } catch (e) { return d; } };
const ICONS = STEM.PRODUCT_ICONS = {
  studio: 'M9 3h6M10 3v6L4.5 18.5A1.6 1.6 0 0 0 6 21h12a1.6 1.6 0 0 0 1.5-2.5L14 9V3M7.5 15h9',
  tutors: 'M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM2 21v-1a6 6 0 0 1 12 0v1M15 4h7v8h-4M17 8h3',
  projects: 'M9 18h6M10 21h4M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2.1h5c0-.9.4-1.6 1-2.1A6 6 0 0 0 12 3z',
  academy: 'M3 9l9-5 9 5-9 5-9-5zM7 11v5c0 1.5 2.2 3 5 3s5-1.5 5-3v-5M21 9v6',
  // Studio (id "create"), Explore and School had no entry here, so their cards drew an empty icon. School is a building, so it differs from Learn's cap.
  create: 'M8 8l-4 4 4 4M16 8l4 4-4 4M14 5l-4 14',
  explore: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM15.5 8.5l-2 5-5 2 2-5z',
  school: 'M3 21h18M5 21V9l7-5 7 5v12M9 21v-5h6v5M9 11.5h.01M15 11.5h.01M12 8.5h.01',
  live: 'M12 13a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3zM8.5 8.5a5 5 0 0 0 0 7M15.5 8.5a5 5 0 0 1 0 7M5.5 5.5a9 9 0 0 0 0 13M18.5 5.5a9 9 0 0 1 0 13',
  target: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 16.5a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zM12 12h.01',
  challenges: 'M8 4h8v5a4 4 0 0 1-8 0V4zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8 21h8M9.5 17h5',
  community: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM17 11a2.5 2.5 0 1 0 0-5M3 20a6 6 0 0 1 12 0M15.5 14.2A5 5 0 0 1 21 19'
};
// every product has a drawn icon; STEM.hasIcon lets a test (apps/web/tests/e2e/regression_polish.py) prove it
STEM.hasIcon = n => !!(ICONS[n] || (STEM.UI_ICONS && STEM.UI_ICONS[n] && n !== 'dot'));
const icon = id => `<svg class="picon" viewBox="0 0 24 24" aria-hidden="true"><path d="${ICONS[id] || (STEM.UI_ICONS && STEM.UI_ICONS[id]) || ICONS.community}"/></svg>`;
const am = () => STEM.i18n && STEM.i18n.lang === 'am';
const pname = p => p.name;
const soon = id => STEM.products.state(id) === 'preview' ? '<span class="pill soon">Coming soon</span>' : '';
const me = () => STEM.state.user;
const isMember = () => { const u = me(); return !!u && ['student', 'teacher', 'admin'].includes(u.role); };

// Product cards (home page and the "Everything in Supademy" strip)
STEM.productCards = (skip = '') => STEM.products.visible().filter(p => p.id !== skip).map(p => `
  <a class="pcard" href="${STEM.products.pub(p.id)}" style="--pc:${p.color}">${icon(p.id)}<span class="pctext"><b>${E(pname(p))}</b><small lang="am">${E(p.am)}</small><span>${E(p.line)}</span></span>${soon(p.id)}</a>`).join('');
STEM.renderHomeProducts = () => {
  const box = document.getElementById('productCards'); if (box) box.innerHTML = STEM.productCards();
  // the places on the home page are written in the page: a product switched off leaves them too
  const part = { '#schools': 'school', '#learn': 'academy', '#labs': 'studio', '#competitions': 'challenges', '#tutors': 'tutors' };
  document.querySelectorAll('.places a').forEach(a => { const id = part[a.getAttribute('href')]; if (id) a.hidden = STEM.products.state(id) === 'off'; });
  const f = document.getElementById('fProducts'); if (f) f.innerHTML = STEM.products.visible().map(p => `<li><a href="${STEM.products.pub(p.id)}">${E(p.name)}</a></li>`).join('');
};

const hero = (p, lead, extra = '') => `<div class="band phero" style="--pc:${p.color}"><div class="wrap">
  <p class="eyebrow">${icon(p.id)}<span>Supademy</span></p><h2>${E(pname(p))} ${soon(p.id)}</h2><p class="am" lang="am">${E(p.am)}</p><p class="plead">${lead}</p>${extra}</div></div>`;
const tile = (href, title, text, opts = {}) => `<a class="ptile${opts.muted ? ' muted' : ''}" href="${href}"><b>${title}</b><span>${text}</span></a>`;
const coming = items => `<section class="coming"><h3>Being built next</h3><ul>${items.map(t => `<li>${t}</li>`).join('')}</ul>
  <p class="note">These are not switched on yet. Each one arrives with its own safety checks, and the menu shows it once it works.</p></section>`;
const offPage = (el, p) => { el.innerHTML = ui.band(E(pname(p)), 'This part of Supademy is switched off at the moment.') + '<div class="band"><div class="wrap"><a class="btn" href="#home">Go home</a></div></div>'; };
const section = (title, body, sub = '') => `<div class="band" style="padding-top:0"><div class="wrap">${title ? `<div class="sechead"><div><h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}</div></div>` : ''}${body}</div></div>`;
const others = id => section('Everything in Supademy', `<div class="pcards">${STEM.productCards(id)}</div>`);

const page = (id, render) => STEM.pages.push({
  name: 'product-' + id, match: r => r === id ? {} : null,
  async render(el) { const p = STEM.products.get(id); if (STEM.products.state(id) === 'off') return offPage(el, p); await render(el, p); }
});

/* ---------- Privacy: its words are loaded when the page is opened ---------- */
STEM.pages.push({ name: 'privacy', match: r => r === 'privacy' ? {} : null, async render(el) { await STEM.loadScript('assets/js/space/account-privacy.js'); await STEM.loadScript('assets/js/space/privacy.js'); await STEM.privacy.open(el); } });

/* ---------- Labs ---------- */
page('studio', async (el, p) => {
  const u = me();
  el.innerHTML = hero(p, 'Run experiments on screen, build circuits and 3D parts, write Python and watch maths move. Once the app is installed, the labs work without internet.',
    `<div class="ctas"><a class="btn y" href="#physics">Open the physics lab</a><a class="btn ghost" href="#code">Python playground</a></div>`) +
    section('Subjects', '<div class="labs scards"></div>', 'Each subject has its own lab benches, from quick experiments to full projects.') +
    `<div class="band" style="padding-top:0"><div class="wrap"><div class="sechead"><div><h2>Project studios</h2><p>Make your own work, save it as a project and show it on your profile.</p></div></div><div class="studios sstudios"></div></div></div>` +
    section('Tools', `<div class="ptiles">
      ${tile('#code', 'Coding lab', 'Real Python in the browser, with exercises that check themselves.')}
      ${tile('#library', 'Simulation library', 'PhET, GeoGebra and other free simulations, ready to add to a lesson.')}
      ${u ? tile('#ai', 'AI Studio', 'Explanations, step-by-step help, flashcards and practice quizzes.') : tile('#login', 'AI Studio', 'Log in to use the AI tools.', { muted: true })}
      ${u ? tile('#reports', 'Lab reports', 'Write up what you found in any lab and share it.') : ''}
      ${u ? tile('#certificates', 'My certificates', 'Explorer, Investigator, Scientist and Scholar.') : tile('#verify', 'Check a certificate', 'Every certificate has a code anyone can check.')}
    </div>`) +
    section('All labs', '<div class="search"><input type="search" class="sq" placeholder="Search labs, e.g. acid, circuit, enzyme" aria-label="Search labs"><select class="sfilter" aria-label="Filter by subject"></select></div><ul class="list slist"></ul>') +
    others('studio');
  let prog = []; if (u) { try { prog = await store().myProgress(); } catch (e) {} }
  STEM.renderHomeLabs(prog, { root: el, cards: '.scards', stats: null, studios: '.sstudios', q: '.sq', filter: '.sfilter', list: '.slist' });
  if (sessionStorage.getItem('branaFocusSearch')) { sessionStorage.removeItem('branaFocusSearch'); const i = el.querySelector('.sq'); if (i) { i.closest('.band').scrollIntoView({ behavior: 'smooth' }); i.focus({ preventScroll: true }); } }
});

/* ---------- Tutors (being built: honest preview, no buttons that do nothing) ---------- */
page('tutors', async (el, p) => {
  el.innerHTML = hero(p, 'Parents and students in Ethiopia will find checked tutors for kindergarten to grade 12, for lessons at home or online.') +
    `<div class="band"><div class="wrap pgrid">
      <section class="card"><h3>How it will work</h3><ol class="steps">
        <li>Search by subject, grade, language and area (region, city, sub-city or neighbourhood).</li>
        <li>Compare tutors’ checked qualifications, prices in Birr and reviews from real lessons.</li>
        <li>Request a trial, one lesson or weekly lessons, at home or online.</li>
        <li>A parent or guardian approves every booking for a child.</li>
        <li>Pay with telebirr, CBE Birr or a card. A booking is confirmed only when the payment is checked.</li></ol></section>
      <section class="card"><h3>Safety comes first</h3><ul class="checks">
        <li>Every tutor is approved by Supademy after a official ID check, their documents and a reference check.</li>
        <li>The guardian and the tutor both accept a safety agreement before a home visit.</li>
        <li>A home address is shared only after a booking is confirmed, and only with that tutor.</li>
        <li>Messages stay on Supademy, and phone numbers are hidden until a booking is confirmed.</li>
        <li>Anyone can report a problem, and an admin reviews it.</li></ul></section>
    </div></div>` +
    (STEM.products.state('tutors') === 'preview' ? `<div class="band" style="padding-top:0"><div class="wrap"><p class="note">Tutors is not open yet. When it opens, this page becomes the tutor search.</p></div></div>` : '') +
    others('tutors');
});

/* ---------- Projects ---------- */
page('projects', async (el, p) => {
  const u = me();
  el.innerHTML = hero(p, 'Build something in the studios, save it as a project, and keep your best work on your profile. Projects stay private unless you choose to share them.') +
    `<div class="band" style="padding-top:0"><div class="wrap"><div class="sechead"><div><h2>Start a project in a studio</h2></div></div><div class="studios pstudios"></div></div></div>` +
    section('Your work', `<div class="ptiles">
      ${u ? tile('#profile', 'My projects and profile', 'Your saved projects, badges, certificates and lab reports. You choose what is shared.') : tile('#login', 'My projects', 'Log in to save and see your projects.', { muted: true })}
      ${u ? tile('#reports', 'Lab reports', 'Write up an experiment and share the link with your teacher.') : ''}
      ${tile('#blog', 'Write about it', 'Tell the story of how you made it on the blog.')}
    </div>`) +
    section('', coming(['Team projects with members and roles', 'Milestones, photos, videos and files', 'Feedback from teachers and mentors', 'Showcases and project competitions', 'A guardian or teacher approves a student’s project before it becomes public'])) +
    others('projects');
  STEM.renderHomeLabs([], { root: el, cards: null, stats: null, studios: '.pstudios', q: null, filter: null, list: null });
});

/* ---------- Academy ---------- */
const schoolCard = s => `<a class="pcard school" href="#s/${E(s.slug)}" style="--pc:${/^#[0-9a-f]{6}$/i.test(s.color || '') ? s.color : '#4f46e5'}">${s.logo && !STEM.lowData.skip(s.logo) ? `<img class="slogo" src="${E(s.logo)}" alt="">` : icon('academy')}<span class="pctext"><b>${E(s.name)}</b>${STEM.demoTag(s)}${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}<span>${E([s.city, s.region].filter(Boolean).join(', '))}</span></span></a>`;
page('academy', async (el, p) => {
  const u = me(), staff = ui.isStaff();
  el.innerHTML = hero(p, 'Each school has its own space for classes, courses, assignments, exams and notices. Teachers see their classes; students see their own work.') +
    (isMember() ? section('My school work', `<div class="ptiles">
      ${tile('#classes', staff ? 'My classes' : 'My classes', staff ? 'Post announcements and classwork, and see who joined.' : 'Announcements, classwork and your class leaderboard.')}
      ${tile('#learn', 'Courses', staff ? 'Build courses from lessons, labs and exams.' : 'Lessons, assignments and your marks.')}
      ${tile('#exams', staff ? 'Exams and results' : 'Exams', staff ? 'Build, publish and read the question analysis.' : 'Timed exams, marked straight away.')}
      ${staff ? tile('#students', 'Students', 'Progress and reports for each student.') : tile('#certificates', 'Certificates', 'Your certificates and their codes.')}
    </div>`) : '') +
    section('Schools on Supademy', `<div class="pcards schools">${ui.loading}</div>`) +
    section('Bring your school', `<div class="ptiles">${tile('#signup-school', 'We are a school', 'Your own school space at supademy.com/your-school, with your own pages, teachers and admin dashboard.')}${tile('#signup-teacher', 'I teach at a school on Supademy', 'Join your school with its teacher code, or ask its admin.')}${tile('#signup-educator', 'I teach on my own', 'Your own classes, courses and exams, without a school.')}</div>`) +
    section('', coming(['Notices to parents by Telegram or SMS', 'Parent–teacher messages', 'Each school at its own web address'])) +
    others('academy');
  const box = el.querySelector('.schools');
  try { const list = await store().listSchools(); box.innerHTML = list.length ? list.map(schoolCard).join('') : '<p class="empty">No schools yet.</p>'; }
  catch (e) { box.innerHTML = '<p class="empty">The list of schools could not be loaded.</p>'; }
});

/* ---------- Challenges ---------- */
page('challenges', async (el, p) => {
  const u = me(), staff = ui.isStaff();
  el.innerHTML = hero(p, 'Teachers set challenges inside a lab: find a value, finish a mission or write a report. Students who pass earn badges and climb their class leaderboard.') +
    section('Today', `<div class="ptiles">
      ${u ? tile('#classes', staff ? 'Set a challenge' : 'My class challenges', staff ? 'Open a class, then Challenges, to set one from any lab.' : 'Open your class to see its challenges and leaderboard.') : tile('#login', 'Class challenges', 'Log in to see your class’s challenges.', { muted: true })}
      ${u ? tile('#exams', 'Timed exams', 'Exams with a time limit, marked straight away.') : ''}
      ${u ? tile('#profile', 'My badges', 'Badges you earned from challenges appear on your profile.') : ''}
      ${tile('#verify', 'Check a certificate', 'Every certificate and award has a code anyone can check.')}
    </div>`) +
    others('challenges');
});

/* ---------- Community ---------- */
const clubCard = c => `<a class="pcard" href="#community/${E(c.slug)}" style="--pc:#0891b2">${icon('community')}<span class="pctext"><b>${E(c.name)}</b>${c.name_am ? `<small lang="am">${E(c.name_am)}</small>` : ''}<span>${E(c.description)}</span></span></a>`;
page('community', async (el, p) => {
  el.innerHTML = hero(p, 'Clubs, stories and notices from learners and teachers. Posts by students are checked by teachers, and anyone can report something that is not right.') +
    section('Clubs', `<div class="pcards clubs">${ui.loading}</div>`) +
    section('Read and share', `<div class="ptiles">
      ${tile('#blog', 'Blog', 'Stories, project write-ups and ideas from students and teachers.')}
      ${tile('#club', 'Notices and joining', 'News, ways to join a club, and ideas for the next experiment.')}
    </div>`) +
    others('community');
  const box = el.querySelector('.clubs');
  try { const list = await store().listCommunities(); box.innerHTML = list.length ? list.map(clubCard).join('') : '<p class="empty">No clubs yet.</p>'; }
  catch (e) { box.innerHTML = '<p class="empty">The list of clubs could not be loaded.</p>'; }
});

/* A club or group's page: see community.js */

/* ---------- #look: colours and text, for everybody (space/look-panel.js) ---------- */
STEM.pages.push({ name: 'look', match: r => r === 'look' ? {} : null, title: () => 'Colours and text', async render(el) {
  el.innerHTML = STEM.ui.band('Colours and text', 'Make Supademy easy on your eyes. Every change shows at once.') + `<div class="band"><div class="wrap lkbox">${STEM.ui.loading}</div></div>`;
  await STEM.loadScript('assets/js/space/look-panel.js'); const b = el.querySelector('.lkbox'); if (b) STEM.lookPanel(b); } });
})();
