/* Askolar product landing pages: #studio, #tutors, #projects, #academy, #challenges and #community.
   They replace the simpler pages in pages.js (the school and club pages there stay).
   Each page has its own shape: a hero with a real or example preview, what it does, who it is for, how it works,
   and a way into the app (#my/<product>). Anything shown as an example is labelled "Example screen":
   live parts (the Studio lab, schools, clubs, stories, notices, lab counts) come from the real data. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, ico = STEM.ico;
const me = () => STEM.state.user;
const safe = async (f, d) => { try { return await f(); } catch (e) { return d; } };
const initials = n => String(n || '?').split(/\s+/).map(x => x[0] || '').join('').slice(0, 2).toUpperCase();

/* ---------- Building blocks ---------- */
const L = STEM.lp = {
  hero: ({ p, title, lead, ctas, visual, tone = '' }) => `<section class="lhero ${tone}" style="--pc:${p.color}"><div class="lwrap">
    <div class="lhtext"><p class="lkicker"><span class="lkicon">${ico(p.id)}</span>${E(p.name)}<span class="lam" lang="am">${E(p.am)}</span>${STEM.products.state(p.id) === 'preview' ? '<span class="chip2 amber">Coming soon</span>' : ''}</p>
      <h1>${title}</h1><p class="llead">${lead}</p><div class="lctas">${ctas}</div></div>
    <div class="lhvis">${visual}</div></div></section>`,
  sec: (title, sub, body, cls = '') => `<section class="lsec ${cls}"><div class="lwrap">${title ? `<div class="lsh"><h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}</div>` : ''}${body}</div></section>`,
  feats: list => `<div class="lfeats">${list.map(([i, t, s]) => `<div class="lfeat"><span class="lfi">${ico(i)}</span><h3>${t}</h3><p>${s}</p></div>`).join('')}</div>`,
  uses: list => `<div class="luses">${list.map(([who, i, pts]) => `<div class="luse"><p class="lwho">${ico(i)}${who}</p><ul class="checks">${pts.map(x => `<li>${x}</li>`).join('')}</ul></div>`).join('')}</div>`,
  steps: list => `<ol class="lsteps">${list.map(([t, s], n) => `<li><span class="lsn">${n + 1}</span><b>${t}</b><p>${s}</p></li>`).join('')}</ol>`,
  faq: list => `<div class="lfaq">${list.map(([q, a]) => `<details><summary>${q}</summary><p>${a}</p></details>`).join('')}</div>`,
  frame: (body, label = 'Example screen') => `<div class="lframe"><div class="lbar"><i></i><i></i><i></i>${label ? `<span class="exlabel">${label}</span>` : ''}</div><div class="lfbody">${body}</div></div>`,
  cta: (p, line, extra = '') => `<section class="lsec"><div class="lwrap"><div class="lcta" style="--pc:${p.color}"><div><h2>${line}</h2><p>One Askolar account opens every product. Switch between them without logging in again.</p></div><div class="lctas">${open(p)}${extra}</div></div></div></section>`,
  others: id => L.sec('Everything in Askolar', 'Five products, one account.', `<div class="pcards">${STEM.productCards(id)}</div>`),
  stats: list => `<div class="lstats">${list.map(([v, l]) => `<div><b>${v}</b><span>${l}</span></div>`).join('')}</div>`
};
const open = (p, label) => me() ? `<a class="btn y" href="#my/${p.id}">${label || 'Open ' + E(p.name)} ${ico('arrow')}</a>` : `<a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#my/${p.id}">Log in to ${E(p.short)}</a>`;
const counts = () => { const pub = STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
  return { labs: pub.length, subjects: STEM.state.subjects.filter(s => s.published !== false).length, studios: STEM.STUDIOS.filter(x => pub.some(l => l.id === x.id)).length }; };

// Replace the simple product pages from pages.js with these
const page = (id, render) => {
  const i = STEM.pages.findIndex(x => x.name === 'product-' + id); if (i >= 0) STEM.pages.splice(i, 1);
  STEM.pages.push({ name: 'product-' + id, match: r => r === id ? {} : null, title: () => STEM.products.get(id).name, async render(el) {
    const p = STEM.products.get(id);
    if (STEM.products.state(id) === 'off') { el.innerHTML = ui.band(E(p.name), 'This part of Askolar is switched off at the moment.') + '<div class="band"><div class="wrap"><a class="btn" href="#home">Go home</a></div></div>'; return; }
    el.classList.add('landing'); el.style.setProperty('--pc', p.color); await render(el, p);
  } });
};

/* ---------- Askolar Studio: a real lab runs in the hero ---------- */
const pj = (t, k, c, st) => `<div class="pjcard" style="--c:${c}"><span class="pjthumb">${ico(k)}</span><b>${t}</b><small>${st}</small></div>`;
const DEMOS = [['pendulum-energy', 'Pendulum'], ['reaction-mixer', 'Reactions'], ['unit-circle', 'Unit circle'], ['heart-detail', 'Heart']];
page('studio', async (el, p) => {
  const c = counts(), u = me();
  const demos = DEMOS.filter(([id]) => STEM.SIMS.some(s => s.id === id) && STEM.state.labs.some(l => l.id === id && l.published !== false));
  el.innerHTML = L.hero({ p, title: 'Do the experiment, not just read about it.', lead: `${c.labs} interactive labs in ${c.subjects} subjects, project studios that save your work as projects, real Python and an AI study helper. Once the app is installed, the labs work without internet.`,
      ctas: `${open(p, 'Open my Studio')}<a class="btn ghost" href="#physics">Try the physics lab</a>`,
      visual: `<div class="lframe live"><div class="lbar"><i></i><i></i><i></i><div class="dtabs" role="tablist" aria-label="Try a lab">${demos.map(([id, n], k) => `<button role="tab" data-id="${id}" aria-selected="${k === 0}">${n}</button>`).join('')}</div></div><div class="lfbody demo"><p class="empty">Loading a lab…</p></div></div>
        <div class="lfloat a">${ico('check')}<span><b>Works offline</b><small>after the first visit</small></span></div><div class="lfloat b">${ico('award')}<span><b>Certificates</b><small>anyone can check the code</small></span></div>` }) +
    `<div class="lband"><div class="lwrap">${L.stats([[c.labs, 'interactive labs'], [c.subjects, 'subjects'], [c.studios, 'project studios'], ['3', 'languages: English, Amharic, Afaan Oromoo']])}</div></div>` +
    L.sec('Choose a subject', 'Each subject has its own benches, grouped by topic, with a quick quiz at the end.', '<div class="labs lscards"></div>') +
    L.sec('More than simulations', '', L.feats([['flask', 'Real experiments', 'Change one thing at a time and see what happens: titration, circuits, projectiles, enzymes and more.'],
      ['cube', 'Project studios', 'Design circuits, 3D parts and molecules, take dissection notes and work through calculus. Save it as a project.'],
      ['code', 'Python in the browser', 'Exercises that check themselves, from a class average to projectile graphs. No install needed.'],
      ['file', 'Lab reports', 'Write up what you found in any lab and share the link with your teacher for marking.'],
      ['spark', 'AI Studio', 'Step-by-step explanations, flashcards and practice quizzes, with limits your school sets.'],
      ['award', 'Progress that counts', 'A lab counts as done after real use. Earn Explorer, Investigator and Scientist in each subject.']])) +
    L.sec('Project studios', 'Make your own work, save it as a project and keep it on your portfolio.', '<div class="studios lsstudios"></div>') +
    `<section class="lsec"><div class="lwrap lsplit"><div><h2>From idea to portfolio</h2><p>Every studio saves straight into your projects. Projects stay private until you choose to publish them.</p>
      ${L.steps([['Build and save', 'Press Save in any studio: it becomes a draft only you and your teachers see.'], ['Publish', 'Choose the projects that go on your profile.'], ['Share', 'Send your portfolio link with a college or scholarship application.']])}</div>
      ${L.frame(`<div class="pjgrid">${pj('Traffic light circuit', 'flask', '#d97706', 'Physics · Published')}${pj('Phone stand', 'cube', '#2563eb', 'CAD · Draft')}${pj('Alkanes to octane', 'spark', '#dc2626', 'Chemistry · Draft')}${pj('Volume of a vase', 'chart', '#7c3aed', 'Calculus · Published')}</div>`)}</div></section>` +
    L.sec('Who it is for', '', L.uses([['Students', 'user', ['Practise any lab as often as you like', 'See your progress in every subject', 'Earn certificates and badges']],
      ['Teachers', 'school', ['Use a lab on the projector in class', 'Set challenges and lab reports', 'See which students completed what']],
      ['Schools without a full lab', 'flask', ['Every student gets the same experiments', 'Works on old computers and phones', 'Offline once installed']]])) +
    L.cta(p, 'Your lab bench is ready.', `<a class="btn ghost" href="#app">Install the app</a>`) + L.others('studio');
  STEM.renderHomeLabs(u ? await safe(() => store().myProgress(), []) : [], { root: el, cards: '.lscards', stats: null, studios: '.lsstudios', q: null, filter: null, list: null });
  const box = el.querySelector('.demo');
  const show = async id => {
    el.querySelectorAll('.dtabs button').forEach(b => b.setAttribute('aria-selected', String(b.dataset.id === id)));
    box.innerHTML = '<p class="empty">Loading a lab…</p>';
    const sim = await STEM.loadSim(id).catch(() => null); if (!el.isConnected) return;
    if (!sim || sim.lazy) { box.innerHTML = '<p class="empty simfail">The lab could not be loaded. Check the internet connection.</p>'; return; }
    box.innerHTML = '<div class="simbody"></div>'; const b = box.firstChild;
    try { const api = sim.mount(b) || {}; api.__el = b; STEM.activeSims = [api]; STEM.watchSims(STEM.activeSims); } catch (e) { console.error(e); box.innerHTML = '<p class="empty">This lab could not start.</p>'; }
    box.insertAdjacentHTML('beforeend', `<p class="demolink"><a href="#${E(id)}">Open the full lab with its tasks ${ico('arrow')}</a></p>`);
  };
  el.querySelectorAll('.dtabs button').forEach(b => b.onclick = () => show(b.dataset.id));
  if (demos.length) show(demos[0][0]); else box.innerHTML = '<p class="empty">No labs are published yet.</p>';
});

/* ---------- Askolar Tutors: an example of the booking screen, and the safety rules ---------- */
const days = () => { const out = [], d = new Date(); for (let i = 0; i < 6; i++) { const x = new Date(d.getTime() + i * 864e5); out.push([x.toLocaleDateString('en', { weekday: 'short' }), x.getDate()]); } return out; };
const tcard = (n, s, w, r, star) => `<div class="tcard2"><span class="avatar">${initials(n)}</span><div><b>${n}</b><small>${s}</small><small>${ico('compass')} ${w}</small></div><div class="tside"><b>${r}</b><small>${ico('star')} ${star}</small></div></div>`;
page('tutors', async (el, p) => {
  const ds = days(), preview = STEM.products.state('tutors') === 'preview';
  const mock = L.frame(`<div class="bk"><p class="bkh"><b>Book a session</b><small>Mathematics · Grade 10</small></p>
      <div class="dstrip">${ds.map(([w, n], i) => `<span class="${i === 1 ? 'on' : ''}"><small>${w}</small><b>${n}</b></span>`).join('')}</div>
      <div class="slots">${['9:00', '10:30', '14:00', '16:00'].map((t, i) => `<span class="${i === 2 ? 'on' : ''}">${t}</span>`).join('')}</div>
      ${tcard('Hana T.', 'Mathematics · Grades 9–12', 'Bahir Dar · home or online', '350 Br/h', '4.9')}${tcard('Dawit M.', 'Physics · Grades 11–12', 'Adama · online', '300 Br/h', '4.8')}
      <p class="bkfoot">${ico('shield')} Guardian approval needed · Pay after the tutor accepts</p></div>`);
  el.innerHTML = L.hero({ p, title: 'The right tutor, checked and close by.', lead: 'Parents and students will find approved tutors for kindergarten to grade 12, for lessons at home or online, with a guardian in charge of every booking for a child.',
      ctas: preview ? `${me() ? `<a class="btn y" href="#my/tutors">See what is coming ${ico('arrow')}</a>` : '<a class="btn y" href="#signup">Create a free account</a>'}<a class="btn ghost" href="#studio">Meanwhile, try Askolar Studio</a>` : open(p),
      visual: mock + `<div class="lfloat a">${ico('shield')}<span><b>Fayda ID checked</b><small>and references</small></span></div>` }) +
    (preview ? `<div class="lband soonb"><div class="lwrap"><p>${ico('clock')} <b>Askolar Tutors is not open yet.</b> The screens above are examples. Bookings and payments open in Phase 3, after the safety checks are in place.</p></div></div>` : '') +
    L.sec('How it will work', '', L.steps([['Search', 'By subject, grade, language and area: region, city, sub-city or neighbourhood.'], ['Compare', 'Checked qualifications, prices in Birr and reviews from real lessons only.'],
      ['Request', 'A trial, one lesson or weekly lessons, at home or online.'], ['Approve and pay', 'A guardian approves a child’s booking. Pay with telebirr, CBE Birr or a card; a booking is confirmed only when the payment is checked.']])) +
    L.sec('Safety comes first', 'Lessons often happen in a family’s home, so every rule below is built in, not optional.', L.feats([['shield', 'Approved tutors only', 'Askolar checks each tutor’s Fayda ID, documents and references before their profile appears.'],
      ['key', 'Addresses stay private', 'A home address is shared only after a booking is confirmed, and only with that tutor.'], ['message', 'Messages on Askolar', 'Phone numbers stay hidden until a booking is confirmed.'],
      ['users', 'Guardians decide', 'A parent or guardian approves every booking for a child and can see the messages.'], ['file', 'A safety agreement', 'The guardian and the tutor both accept it before a home visit.'], ['flag', 'Report a problem', 'Anyone can report a tutor or a lesson; an admin reviews every report.']])) +
    L.sec('For families and for tutors', '', L.uses([['Parents and guardians', 'users', ['Find checked tutors near you', 'Approve and pay for each booking', 'See lessons, notes and reviews']],
      ['Students', 'user', ['Help with the subject you find hard', 'Lessons at home or online', 'Practise in Askolar Studio between lessons']],
      ['Tutors', 'school', ['A profile with your checked qualifications', 'Set your own hours and prices', 'Get paid for confirmed lessons']]])) +
    L.sec('Questions', '', L.faq([['When does it open?', 'In Phase 3, once tutor approval, guardian approval and payments are all working and checked.'], ['How do I become a tutor?', 'When it opens you apply with your Fayda ID, documents and two references. Askolar approves each tutor by hand.'],
      ['Is it only for one city?', 'No. Tutors and families anywhere will be able to use it, with search by region, city and neighbourhood.']])) + L.others('tutors');
});

/* ---------- Projects are part of Askolar Studio now: the old address opens Studio ---------- */
{ const i = STEM.pages.findIndex(x => x.name === 'product-projects'); if (i >= 0) STEM.pages.splice(i, 1);
  STEM.pages.push({ name: 'product-projects', match: r => r === 'projects' ? {} : null, render() { location.replace('#studio'); } }); }

/* ---------- Askolar Academy ---------- */
const schoolCard = s => `<a class="pcard school" href="#s/${E(s.slug)}" style="--pc:${/^#[0-9a-f]{6}$/i.test(s.color || '') ? s.color : '#7c3aed'}">${s.logo ? `<img class="slogo" src="${E(s.logo)}" alt="">` : ico('academy', 'picon')}<span class="pctext"><b>${E(s.name)}</b>${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}<span>${E([s.city, s.region].filter(Boolean).join(', '))}</span></span></a>`;
page('academy', async (el, p) => {
  const st = (v, l, c) => `<div class="mstat" style="--c:${c}"><small>${l}</small><b>${v}</b></div>`;
  const act = (n, t, w) => `<li><span class="avatar sm">${initials(n)}</span><span><b>${n}</b> ${t}</span><small>${w}</small></li>`;
  el.innerHTML = L.hero({ p, title: 'Your whole school, in one calm place.', lead: 'Classes, courses, assignments, exams and notices for each school. Teachers see their classes and marking; students see their own work and grades.',
      ctas: `${open(p, 'Open my Academy')}<a class="btn ghost" href="#s/${E(STEM.DEFAULT_SCHOOL.slug)}">See a school's site</a>`,
      visual: L.frame(`<div class="mdash"><p class="bkh"><b>Good morning, teacher</b><small>Grade 10 · Physics</small></p><div class="mstats">${st('42', 'Students', '#7c3aed')}${st('7', 'To mark', '#d97706')}${st('86%', 'Average', '#16a34a')}</div>
        <ul class="mact">${act('Abebe K.', 'sent a lab report', '2 min')}${act('Meron A.', 'passed the circuits exam', '1 h')}${act('Yared T.', 'joined Grade 10 A', 'today')}</ul></div>`) +
        `<div class="lfloat a">${ico('check')}<span><b>Marked at once</b><small>timed exams</small></span></div>` }) +
    L.sec('One space, three views', '', L.uses([['Students', 'user', ['Classes, courses and assignments', 'Timed exams marked straight away', 'Grades, feedback and a calendar']],
      ['Teachers', 'school', ['Classes with codes students join', 'A question bank and exam builder', 'Marking, reports and CSV export']],
      ['School admins', 'shield', ['Teachers, students and classes', 'Reports across the school', 'The school page and settings']]])) +
    L.sec('What is inside', '', L.feats([['users', 'Classes', 'Announcements, classwork and a class leaderboard.'], ['book', 'Courses', 'Lessons, labs and assignments in order.'], ['edit', 'Exams', 'Timed, shuffled, marked at once, with question analysis.'],
      ['chart', 'Results', 'Each student’s progress, ready to export.'], ['award', 'Certificates', 'With a code anyone can check.'], ['bell', 'Notifications', 'Marked work and new class posts, as they happen.']])) +
    L.sec('Schools on Askolar', '', `<div class="pcards lschools">${ui.loading}</div>`) +
    L.sec('Coming next', '', `<div class="roadmap">${['Academic years, terms and sections', 'Attendance and a gradebook', 'Report cards and parent access', 'School branding'].map(x => `<span>${ico('clock')}${x}</span>`).join('')}</div>`) +
    L.cta(p, 'Bring your school to Askolar.') + L.others('academy');
  const box = el.querySelector('.lschools'), list = await safe(() => store().listSchools(), null);
  box.innerHTML = (list && list.length ? list : [STEM.DEFAULT_SCHOOL]).map(schoolCard).join('');
});

/* ---------- Askolar Challenges: bold, with an example table and leaderboard ---------- */
page('challenges', async (el, p) => {
  const c = counts(), row = (t, l, k, pts, st) => `<tr><td><b>${t}</b><small>${l}</small></td><td><span class="chip2">${k}</span></td><td><b>${pts}</b></td><td>${st}</td></tr>`;
  const lb = (n, pts, i) => `<li><span class="rank r${i}">${i}</span><span class="avatar sm">${initials(n)}</span><span class="bname">${n}</span><b>${pts}</b></li>`;
  el.innerHTML = L.hero({ p, tone: 'dark', title: 'Think it. Test it. <span class="hl">Win it.</span>', lead: 'Teachers set challenges inside the labs: find a value, finish a mission or write a report. Pass them to earn points and badges and climb your class leaderboard.',
      ctas: `${open(p, 'See my challenges')}<a class="btn ghost" href="#studio">Practise in the labs</a>`,
      visual: L.frame(`<table class="mtable"><thead><tr><th>Challenge</th><th>Kind</th><th>Points</th><th></th></tr></thead><tbody>
        ${row('Find g with a pendulum', 'Pendulum and energy', 'Find a value', 30, '<span class="chip2 green">Passed</span>')}${row('Neutralise the acid', 'Titration lab', 'Lab mission', 20, '<span class="chip2 amber">Open</span>')}${row('Ohm’s law report', 'Ohm’s law', 'Lab report', 40, '<span class="chip2">New</span>')}</tbody></table>`) }) +
    `<div class="lband dark"><div class="lwrap">${L.stats([[c.labs, 'labs to set challenges in'], ['3', 'kinds of challenge'], ['Instant', 'marking when the answer is a value'], ['✓', 'answer keys stay on the server']])}</div></div>` +
    L.sec('Three kinds of challenge', '', L.feats([['compass', 'Find a value', 'Measure a number in a lab. The answer key stays on the server, so marking is instant and fair.'], ['flag', 'Lab mission', 'Finish one of the lab’s built-in missions.'], ['file', 'Lab report', 'Write up the experiment; your teacher marks it.']])) +
    `<section class="lsec"><div class="lwrap lsplit"><div><h2>Climb the leaderboard</h2><p>Points from labs, lessons, exams and certificates. Teachers can switch a class’s leaderboard off.</p><ul class="checks"><li>10 points for each completed lab</li><li>20 points for a passed exam</li><li>30 points for a certificate</li><li>Badges for the challenges that give them</li></ul></div>
      ${L.frame(`<ol class="board">${lb('Meron A.', 420, 1)}${lb('Abebe K.', 385, 2)}${lb('Hana T.', 340, 3)}${lb('Yared T.', 290, 4)}</ol>`)}</div></section>` +
    L.sec('For teachers', '', L.uses([['Set', 'plus', ['Pick a class and a lab', 'Choose the kind and the points', 'Add a due date and a badge']], ['Review', 'check', ['Values mark themselves', 'Reports wait for you', 'Students see the result at once']], ['Coming next', 'clock', ['School-wide competitions', 'Rounds and results pages', 'School-against-school rankings']]])) +
    L.cta(p, 'Ready for the next one?') + L.others('challenges');
});

/* ---------- Askolar Community: real stories, notices and clubs ---------- */
page('community', async (el, p) => {
  el.innerHTML = L.hero({ p, title: 'Learn together, safely.', lead: 'Clubs, stories and notices from students and teachers. Students’ posts are checked by teachers, and anyone can report something that is not right.',
      ctas: `${me() ? `<a class="btn y" href="#my/community">Open the community ${ico('arrow')}</a><a class="btn ghost" href="#write">Write a story</a>` : '<a class="btn y" href="#signup">Join Askolar</a><a class="btn ghost" href="#blog">Read the blog</a>'}`,
      visual: `<div class="lstack lposts">${ui.loading}</div>` }) +
    L.sec('Clubs', '', `<div class="pcards lclubs">${ui.loading}</div>`) +
    L.sec('Latest notices', 'News from schools and clubs on Askolar.', '<div class="notices lnews"></div><p><a href="#club">All notices and the join form →</a></p>') +
    L.sec('Safe by design', '', L.feats([['shield', 'Checked posts', 'Teachers see students’ posts and can hide them.'], ['flag', 'Report anything', 'Every post and comment has a Report link; staff review each one.'], ['key', 'Private details stay private', 'No phone numbers or home addresses, ever.'], ['user', 'First names only', 'Visitors see a student’s first name and initial.']])) +
    L.sec('Coming next', '', `<div class="roadmap">${['Discussions in each club', 'Events and workshops', 'Mentors, with guardian approval', 'A moderation queue for every school'].map(x => `<span>${ico('clock')}${x}</span>`).join('')}</div>`) + L.others('community');
  const [posts, clubs, news] = await Promise.all([safe(() => store().blogList(null), []), safe(() => store().listCommunities(), [STEM.DEFAULT_CLUB]), safe(() => store().getNews(), [])]);
  if (!el.isConnected) return;
  const pub = posts.filter(x => x.published !== false).slice(0, 3);
  el.querySelector('.lposts').innerHTML = pub.length ? pub.map(x => `<a class="lpost" href="#post-${E(x.id)}"><span class="avatar">${E(initials(x.author_name))}</span><span><small>${E(x.author_name || '')} · ${E(ui.fmtDate(x.created_at))}</small><b>${E(x.title)}</b><span>${E(String(x.excerpt || '').slice(0, 110))}</span></span></a>`).join('')
    : L.frame(`<p class="empty">No stories yet. The first ones will appear here.</p>`, '');
  el.querySelector('.lclubs').innerHTML = (clubs.length ? clubs : [STEM.DEFAULT_CLUB]).map(c => `<a class="pcard" href="#community/${E(c.slug)}" style="--pc:#0891b2">${ico('community', 'picon')}<span class="pctext"><b>${E(c.name)}</b>${c.name_am ? `<small lang="am">${E(c.name_am)}</small>` : ''}<span>${E(c.description || '')}</span></span></a>`).join('');
  el.querySelector('.lnews').innerHTML = news.length ? news.slice(0, 3).map(STEM.noticeHTML).join('') : '<p class="empty">No notices yet.</p>';
});
})();
