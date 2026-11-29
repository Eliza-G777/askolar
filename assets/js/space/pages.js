/* Askolar product pages: #studio, #tutors, #projects, #academy, #challenges, #community, a school's page
   (#academy/<school>) and a community's page (#community/<community>), plus the product cards on the home page.
   Each page says plainly what works today and what is still being built: nothing here pretends to work. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const ICONS = STEM.PRODUCT_ICONS = {
  studio: 'M9 3h6M10 3v6L4.5 18.5A1.6 1.6 0 0 0 6 21h12a1.6 1.6 0 0 0 1.5-2.5L14 9V3M7.5 15h9',
  tutors: 'M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM2 21v-1a6 6 0 0 1 12 0v1M15 4h7v8h-4M17 8h3',
  projects: 'M9 18h6M10 21h4M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2.1h5c0-.9.4-1.6 1-2.1A6 6 0 0 0 12 3z',
  academy: 'M3 9l9-5 9 5-9 5-9-5zM7 11v5c0 1.5 2.2 3 5 3s5-1.5 5-3v-5M21 9v6',
  challenges: 'M8 4h8v5a4 4 0 0 1-8 0V4zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8 21h8M9.5 17h5',
  community: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM17 11a2.5 2.5 0 1 0 0-5M3 20a6 6 0 0 1 12 0M15.5 14.2A5 5 0 0 1 21 19'
};
const icon = id => `<svg class="picon" viewBox="0 0 24 24" aria-hidden="true"><path d="${ICONS[id] || ''}"/></svg>`;
const am = () => STEM.i18n && STEM.i18n.lang === 'am';
const pname = p => p.name;
const soon = id => STEM.products.state(id) === 'preview' ? '<span class="pill soon">Coming soon</span>' : '';
const me = () => STEM.state.user;
const isMember = () => { const u = me(); return !!u && ['student', 'teacher', 'admin'].includes(u.role); };

// Product cards (home page and the "Everything in Askolar" strip)
STEM.productCards = (skip = '') => STEM.products.visible().filter(p => p.id !== skip).map(p => `
  <a class="pcard" href="#${p.id}" style="--pc:${p.color}">${icon(p.id)}<span class="pctext"><b>${E(pname(p))}</b><small lang="am">${E(p.am)}</small><span>${E(p.line)}</span></span>${soon(p.id)}</a>`).join('');
STEM.renderHomeProducts = () => {
  const box = document.getElementById('productCards'); if (box) box.innerHTML = STEM.productCards();
  const f = document.getElementById('fProducts'); if (f) f.innerHTML = STEM.products.visible().map(p => `<li><a href="#${p.id}">${E(p.name)}</a></li>`).join('');
};

const hero = (p, lead, extra = '') => `<div class="band phero" style="--pc:${p.color}"><div class="wrap">
  <p class="eyebrow">${icon(p.id)}<span>Askolar</span></p><h2>${E(pname(p))} ${soon(p.id)}</h2><p class="am" lang="am">${E(p.am)}</p><p class="plead">${lead}</p>${extra}</div></div>`;
const tile = (href, title, text, opts = {}) => `<a class="ptile${opts.muted ? ' muted' : ''}" href="${href}"><b>${title}</b><span>${text}</span></a>`;
const coming = items => `<section class="coming"><h3>Being built next</h3><ul>${items.map(t => `<li>${t}</li>`).join('')}</ul>
  <p class="note">These are not switched on yet. Each one arrives with its own safety checks, and the menu shows it once it works.</p></section>`;
const offPage = (el, p) => { el.innerHTML = ui.band(E(pname(p)), 'This part of Askolar is switched off at the moment.') + '<div class="band"><div class="wrap"><a class="btn" href="#home">Go home</a></div></div>'; };
const section = (title, body, sub = '') => `<div class="band" style="padding-top:0"><div class="wrap">${title ? `<div class="sechead"><div><h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}</div></div>` : ''}${body}</div></div>`;
const others = id => section('Everything in Askolar', `<div class="pcards">${STEM.productCards(id)}</div>`);

const page = (id, render) => STEM.pages.push({
  name: 'product-' + id, match: r => r === id ? {} : null,
  async render(el) { const p = STEM.products.get(id); if (STEM.products.state(id) === 'off') return offPage(el, p); await render(el, p); }
});

/* ---------- Askolar Studio ---------- */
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
      ${u ? tile('#certificates', 'My certificates', 'Explorer, Investigator, Scientist and STEM Scholar.') : tile('#verify', 'Check a certificate', 'Every certificate has a code anyone can check.')}
    </div>`) +
    section('All labs', '<div class="search"><input type="search" class="sq" placeholder="Search labs, e.g. acid, circuit, enzyme" aria-label="Search labs"><select class="sfilter" aria-label="Filter by subject"></select></div><ul class="list slist"></ul>') +
    others('studio');
  let prog = []; if (u) { try { prog = await store().myProgress(); } catch (e) {} }
  STEM.renderHomeLabs(prog, { root: el, cards: '.scards', stats: null, studios: '.sstudios', q: '.sq', filter: '.sfilter', list: '.slist' });
  if (sessionStorage.getItem('branaFocusSearch')) { sessionStorage.removeItem('branaFocusSearch'); const i = el.querySelector('.sq'); if (i) { i.closest('.band').scrollIntoView({ behavior: 'smooth' }); i.focus({ preventScroll: true }); } }
});

/* ---------- Askolar Tutors (being built: honest preview, no buttons that do nothing) ---------- */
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
        <li>Every tutor is approved by Askolar after a Fayda ID check, their documents and a reference check.</li>
        <li>The guardian and the tutor both accept a safety agreement before a home visit.</li>
        <li>A home address is shared only after a booking is confirmed, and only with that tutor.</li>
        <li>Messages stay on Askolar, and phone numbers are hidden until a booking is confirmed.</li>
        <li>Anyone can report a problem, and an admin reviews it.</li></ul></section>
    </div></div>` +
    (STEM.products.state('tutors') === 'preview' ? `<div class="band" style="padding-top:0"><div class="wrap"><p class="note">Askolar Tutors is not open yet. When it opens, this page becomes the tutor search.</p></div></div>` : '') +
    others('tutors');
});

/* ---------- Askolar Projects ---------- */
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

/* ---------- Askolar Academy ---------- */
const schoolCard = s => `<a class="pcard school" href="#academy/${E(s.slug)}" style="--pc:#7c3aed">${s.logo ? `<img class="slogo" src="${E(s.logo)}" alt="">` : icon('academy')}<span class="pctext"><b>${E(s.name)}</b>${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}<span>${E([s.city, s.region].filter(Boolean).join(', '))}</span></span></a>`;
page('academy', async (el, p) => {
  const u = me(), staff = ui.isStaff();
  el.innerHTML = hero(p, 'Each school has its own space for classes, courses, assignments, exams and notices. Teachers see their classes; students see their own work.') +
    (isMember() ? section('My school work', `<div class="ptiles">
      ${tile('#classes', staff ? 'My classes' : 'My classes', staff ? 'Post announcements and classwork, and see who joined.' : 'Announcements, classwork and your class leaderboard.')}
      ${tile('#learn', 'Courses', staff ? 'Build courses from lessons, labs and exams.' : 'Lessons, assignments and your marks.')}
      ${tile('#exams', staff ? 'Exams and results' : 'Exams', staff ? 'Build, publish and read the question analysis.' : 'Timed exams, marked straight away.')}
      ${staff ? tile('#students', 'Students', 'Progress and reports for each student.') : tile('#certificates', 'Certificates', 'Your certificates and their codes.')}
    </div>`) : '') +
    section('Schools on Askolar', `<div class="pcards schools">${ui.loading}</div>`) +
    section('', coming(['More schools, each in its own private space', 'Academic years, terms, grades and sections', 'Attendance and a gradebook across classes', 'Report cards and parent access', 'School branding and settings'])) +
    others('academy');
  const box = el.querySelector('.schools');
  try { const list = await store().listSchools(); box.innerHTML = list.length ? list.map(schoolCard).join('') : '<p class="empty">No schools yet.</p>'; }
  catch (e) { box.innerHTML = schoolCard(STEM.DEFAULT_SCHOOL); }
});

/* ---------- A school's page ---------- */
STEM.pages.push({
  name: 'school', match: r => r.startsWith('academy/') && r.length > 8 ? { slug: r.slice(8) } : null,
  async render(el, { slug }) {
    let s = null; try { s = await store().getSchool(slug); } catch (e) {}
    if (!s && slug === STEM.DEFAULT_SCHOOL.slug) s = STEM.DEFAULT_SCHOOL;
    if (!s) { el.innerHTML = ui.band('School not found', 'That school is not on Askolar.') + '<div class="band"><div class="wrap"><a class="btn" href="#academy">All schools</a></div></div>'; return; }
    const p = STEM.products.get('academy'), canEdit = ui.isAdmin();
    el.innerHTML = `<div class="band phero" style="--pc:${p.color}"><div class="wrap"><p class="eyebrow">${icon('academy')}<a href="#academy">Askolar Academy</a></p>
        <h2>${E(s.name)}</h2>${s.name_am ? `<p class="am" lang="am">${E(s.name_am)}</p>` : ''}<p class="plead">${E([s.city, s.region, 'Ethiopia'].filter(Boolean).join(', '))}</p>
        ${canEdit ? '<div class="ctas"><button class="btn ghost editSchool">Edit this page</button></div>' : ''}</div></div>
      <div class="band"><div class="wrap pgrid">
        <section class="card"><h3>About the school</h3>${ui.richText(s.about || 'No description yet.')}</section>
        <section class="card"><h3>Clubs</h3><div class="clubs">${ui.loading}</div></section>
      </div></div>
      ${isMember() ? section('For students and teachers', `<div class="ptiles">${tile('#classes', 'Classes', 'Your classes and their classwork.')}${tile('#learn', 'Courses', 'Lessons and assignments.')}${tile('#exams', 'Exams', 'Timed exams and results.')}</div>`) : ''}
      ${section('Notices', '<div class="notices snews"><p class="empty">Loading notices…</p></div>', '')}`;
    const clubs = el.querySelector('.clubs');
    try { const list = await store().listCommunities(s.id); clubs.innerHTML = list.length ? `<ul class="plain">${list.map(c => `<li><a href="#community/${E(c.slug)}"><b>${E(c.name)}</b></a><br><small class="muted">${E(c.description)}</small></li>`).join('')}</ul>` : '<p class="empty">No clubs yet.</p>'; }
    catch (e) { clubs.innerHTML = '<p class="empty">Clubs could not be loaded.</p>'; }
    const nb = el.querySelector('.snews');
    try { const n = (await store().getNews()).filter(x => !x.school_id || x.school_id === s.id).slice(0, 5); nb.innerHTML = n.length ? n.map(STEM.noticeHTML).join('') + '<p><a href="#club">All notices →</a></p>' : '<p class="empty">No notices yet.</p>'; }
    catch (e) { nb.innerHTML = '<p class="empty">Notices could not be loaded.</p>'; }
    const eb = el.querySelector('.editSchool'); if (eb) eb.onclick = () => editSchool(s);
  }
});
const editSchool = s => {
  const m = ui.modal(`<h3>Edit the school page</h3><form class="stackform sform">
    <label>Name<input name="name" required maxlength="120" value="${E(s.name)}"></label>
    <label>Name in Amharic<input name="name_am" maxlength="120" lang="am" value="${E(s.name_am || '')}"></label>
    <div class="row"><label>City<input name="city" maxlength="80" value="${E(s.city || '')}"></label><label>Region<input name="region" maxlength="80" value="${E(s.region || '')}"></label></div>
    <label>About the school<textarea name="about" rows="5" maxlength="4000">${E(s.about || '')}</textarea></label>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = m.el.querySelector('.sform'); m.el.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Saving…';
    try { await store().saveSchool(s.id, { name: f.elements.name.value, name_am: f.name_am.value, city: f.city.value, region: f.region.value, about: f.about.value }); m.close(); ui.toast('Saved'); STEM.route({ keepScroll: true }); }
    catch (err) { msg.textContent = ui.err(err); } };
};

/* ---------- Askolar Challenges ---------- */
page('challenges', async (el, p) => {
  const u = me(), staff = ui.isStaff();
  el.innerHTML = hero(p, 'Teachers set challenges inside a lab: find a value, finish a mission or write a report. Students who pass earn badges and climb their class leaderboard.') +
    section('Today', `<div class="ptiles">
      ${u ? tile('#classes', staff ? 'Set a challenge' : 'My class challenges', staff ? 'Open a class, then Challenges, to set one from any lab.' : 'Open your class to see its challenges and leaderboard.') : tile('#login', 'Class challenges', 'Log in to see your class’s challenges.', { muted: true })}
      ${u ? tile('#exams', 'Timed exams', 'Exams with a time limit, marked straight away.') : ''}
      ${u ? tile('#profile', 'My badges', 'Badges you earned from challenges appear on your profile.') : ''}
      ${tile('#verify', 'Check a certificate', 'Every certificate and award has a code anyone can check.')}
    </div>`) +
    section('', coming(['Competitions for the whole school or the whole platform', 'Registration, rounds and results pages', 'School-against-school rankings', 'Sponsored competitions with certificates'])) +
    others('challenges');
});

/* ---------- Askolar Community ---------- */
const clubCard = c => `<a class="pcard" href="#community/${E(c.slug)}" style="--pc:#0891b2">${icon('community')}<span class="pctext"><b>${E(c.name)}</b>${c.name_am ? `<small lang="am">${E(c.name_am)}</small>` : ''}<span>${E(c.description)}</span></span></a>`;
page('community', async (el, p) => {
  el.innerHTML = hero(p, 'Clubs, stories and notices from learners and teachers. Posts by students are checked by teachers, and anyone can report something that is not right.') +
    section('Clubs', `<div class="pcards clubs">${ui.loading}</div>`) +
    section('Read and share', `<div class="ptiles">
      ${tile('#blog', 'Blog', 'Stories, project write-ups and ideas from students and teachers.')}
      ${tile('#club', 'Notices and joining', 'News, ways to join a club, and ideas for the next experiment.')}
    </div>`) +
    section('', coming(['Discussions in each club', 'Events and workshops', 'Mentors for students, with guardian approval', 'A moderation queue for every school'])) +
    others('community');
  const box = el.querySelector('.clubs');
  try { const list = await store().listCommunities(); box.innerHTML = list.length ? list.map(clubCard).join('') : '<p class="empty">No clubs yet.</p>'; }
  catch (e) { box.innerHTML = clubCard(STEM.DEFAULT_CLUB); }
});

/* ---------- Any other community (the Brana STEM Club has its own page in about.js) ---------- */
STEM.pages.push({
  name: 'community-page', match: r => r.startsWith('community/') && r.length > 10 && r !== 'community/' + STEM.DEFAULT_CLUB.slug ? { slug: r.slice(10) } : null,
  async render(el, { slug }) {
    let c = null; try { c = await store().getCommunity(slug); } catch (e) {}
    if (!c) { el.innerHTML = ui.band('Not found', 'That club or group is not on Askolar.') + '<div class="band"><div class="wrap"><a class="btn" href="#community">All clubs</a></div></div>'; return; }
    el.innerHTML = `<div class="band phero" style="--pc:#0891b2"><div class="wrap"><p class="eyebrow">${icon('community')}<a href="#community">Askolar Community</a></p><h2>${E(c.name)}</h2>${c.name_am ? `<p class="am" lang="am">${E(c.name_am)}</p>` : ''}<p class="plead">${E(c.description)}</p></div></div>`;
  }
});
})();
