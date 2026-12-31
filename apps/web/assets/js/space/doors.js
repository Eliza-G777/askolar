/* Supademy 3.2: front doors.
   Each product has a public address that works without an account: #labs, #learn, #tutors, #competitions, #schools, #studio.
   A front door has a clear headline, what you can do, ONE main button, a link to share it and a printable poster with a QR code.
   Signing up from a door remembers the product (?from=<id> or a click on a door button) and makes it the person's first product.
   Also here: the small public pages the menus point to (Labs by subject and by grade, Tutor courses, How tutoring works, Help)
   and the printable poster page (#poster/<product>). */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store;
const me = () => STEM.state.user;
const safe = async (f, d) => { try { return await f(); } catch (e) { return d; } };

/* ---------- The five doors ---------- */
// main: the one button a visitor sees. go: where it leads for a visitor (sign-up keeps the product); 'find' focuses the search box on the page.
STEM.DOORS = {
  studio: { route: 'labs', name: 'Labs', head: 'Do the experiment, not just read about it.', can: ['Run real labs in your browser, free', 'Practise any lab as often as you like', 'Works offline once installed'], main: 'Try a lab', go: 'labs', signup: false },
  academy: { route: 'learn', name: 'Learn', head: 'Your lessons, assignments and marks in one place.', can: ['Join your class with a code', 'See what is due and your marks', 'Take exams and earn certificates'], main: 'Start learning', go: '#signup-student', signup: true },
  tutors: { route: 'tutors', name: 'Tutors', head: 'A checked tutor, online or at home.', can: ['Find a tutor who is checked by Supademy', 'Join a tutor course for a weekly lecture', 'Parents see and agree to everything'], main: 'Find a tutor', go: '#signup-parent', signup: true },
  challenges: { route: 'competitions', name: 'Compete', head: 'Compete. Learn. Represent your school.', can: ['Join quizzes and hackathons', 'Compete alone, in a team, or for your school', 'Climb the board and earn certificates'], main: 'Join a competition', go: '#signup-student', signup: true },
  school: { route: 'schools', name: 'Schools', head: 'Every school has its own page.', can: ['Find a school and read its notices', 'Log in to your school portal', 'Bring your own school to Supademy'], main: 'Find your school', go: 'find', signup: false }
};
const ROUTES = Object.fromEntries(Object.entries(STEM.DOORS).map(([id, d]) => [d.route, id]));
const valid = id => { if (id === 'create') id = 'studio'; return id && STEM.DOORS[id] ? id : ''; };   // Studio was merged into Labs: old ?from=create links open Labs

/* ---------- Where a person came from ---------- */
const FROM = 'askolarFrom';
const remember = id => { id = valid(id); try { if (id) sessionStorage.setItem(FROM, id); } catch (e) {} };
STEM.from = { get: () => { try { return valid(sessionStorage.getItem(FROM)); } catch (e) { return ''; } }, set: remember, clear: () => { try { sessionStorage.removeItem(FROM); } catch (e) {} } };
// ?from=tutors (from a shared link or a poster): keep it, and open that product's door when nothing else is asked for
(() => { let q = ''; try { q = new URLSearchParams(location.search).get('from') || ''; } catch (e) {}
  q = valid(q); if (!q) return; remember(q);
  const h = STEM.at.hash.replace(/^#/, ''); if (!h || h === 'home') history.replaceState(null, '', location.pathname + '#' + STEM.DOORS[q].route);
  else history.replaceState(null, '', location.pathname + location.hash); })();
// a click on a sign-up button on a door (data-from="tutors") or in a product menu or the bar (data-from-here): the product is remembered
document.addEventListener('click', e => {
  const a = e.target.closest('[data-from],[data-from-here]'); if (!a) return;
  const id = a.dataset.from || STEM.products.of(STEM.at.hash.replace(/^#/, ''));
  remember(id);
}, true);

/* ---------- Share and poster ---------- */
STEM.doorUrl = id => `${STEM.at.base()}share/${id}.html`;                  // the short address: a small page with the share picture that opens the door
STEM.doorShare = async id => { const d = STEM.DOORS[id], url = STEM.doorUrl(id);
  try { if (navigator.share) { await navigator.share({ title: 'Supademy ' + d.name, text: d.head, url }); return; } } catch (e) { if (e && e.name === 'AbortError') return; }
  try { await navigator.clipboard.writeText(url); ui.toast('Link copied. Paste it in a message.'); } catch (e) { prompt('Copy this link', url); } };
document.addEventListener('click', e => { const b = e.target.closest('[data-share]'); if (b) { e.preventDefault(); STEM.doorShare(b.dataset.share); } });

// the parts of the public pages that answer to a press (fronts.js and lively.js): fetched when one of those pages opens. Without them the page still reads well.
// A part whose name starts with "s-" is the sliding panel beside the title (slides.js, with the graphs it can show).
STEM.front = async (part, el, ...a) => { if (!el) return; const s = part.startsWith('s-') && part.slice(2);
  try { await Promise.all([STEM.loadScript('assets/js/space/fronts.js'), STEM.loadScript('assets/js/space/lively.js'), s && STEM.loadScript('assets/js/space/slides.js'), s && STEM.loadScript('assets/js/space/graphs.js'), STEM.i18n.lang !== 'en' && STEM.loadScript('assets/js/lang/fronts-words.js').catch(() => {})]); await (s ? STEM.slides[s] : STEM.fronts[part] || STEM.lively[part])(el, ...a); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }
  catch (e) { console.warn('front', part, e); el.querySelectorAll('.slhost,.frcsec').forEach(x => { x.hidden = true; }); if (el.matches('.frquiz,.frmore')) el.hidden = true; } };

// a progress graph (graphs.js) in a box that is already on the page; without it the page reads as before
STEM.graphs = async (who, box, ...a) => { if (!box) return;
  try { await Promise.all([STEM.loadScript('assets/js/space/graphs.js'), STEM.i18n.lang !== 'en' && STEM.loadScript('assets/js/lang/fronts-words.js').catch(() => {})]); await STEM.graph[who](box, ...a); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }
  catch (e) { console.warn('graph', who, e); box.remove(); } };
// one cell of the joined filter bar (.fbar): its name above its choices
STEM.fcell = (name, attr, opts, now) => `<label class="fcell"><span>${name}</span><select ${attr}>${opts.map(([v, l]) => `<option value="${E(v)}"${String(v) === String(now) ? ' selected' : ''}>${E(l)}</option>`).join('')}</select></label>`;

// the one main button, with the small links under it
STEM.doorCtas = id => { const d = STEM.DOORS[id]; if (!d) return '';
  const main = d.go === 'labs' ? `<button type="button" class="btn y" data-find="labs">${E(d.main)} ${ico('arrow')}</button>` : d.go === 'find' ? `<button type="button" class="btn y" data-find>${E(d.main)} ${ico('arrow')}</button>` : `<a class="btn y" href="${d.go}"${d.signup ? ` data-from="${id}"` : ''}>${E(d.main)} ${ico('arrow')}</a>`;
  return `<div class="doorcta">${main}<p class="doorlinks"><a href="#login" data-from="${id}">Log in</a><button type="button" class="linkbtn" data-share="${id}">${ico('link')} Share this page</button><a href="#poster/${id}">${ico('file')} Print a poster</a></p></div>`; };
STEM.doorCan = id => { const d = STEM.DOORS[id]; return d ? `<ul class="doorcan">${d.can.map(x => `<li>${E(x)}</li>`).join('')}</ul>` : ''; };
// the same, as a slim bar for pages that already have their own heading
STEM.doorBar = id => { const d = STEM.DOORS[id]; if (!d || me()) return '';
  return `<section class="doorbar" style="--pc:${(STEM.products.get(id) || {}).color || '#1d4ed8'}"><div class="lwrap"><div><b>${E(d.head)}</b><ul class="doorcan">${d.can.map(x => `<li>${E(x)}</li>`).join('')}</ul></div>${STEM.doorCtas(id)}</div></section>`; };
document.addEventListener('click', e => { const b = e.target.closest('[data-find]'); if (!b) return;
  if (b.dataset.find) { if (!document.getElementById('findlab')) STEM.at.hash = '#labs'; return; }   // the Labs page moves to its own list of labs
  const q = document.querySelector('#dyn .sq, #dyn input[type=search]'); if (q) { q.scrollIntoView({ block: 'center' }); q.focus(); } });

// visitors see one main button on every product landing page (they are built with STEM.lp.hero)
const L = STEM.lp;
if (L && L.hero) { const hero = L.hero; L.hero = o => { const id = o.p && o.p.id;
  if (!me() && STEM.DOORS[id]) { const d = STEM.DOORS[id]; o = { ...o, ctas: STEM.doorCtas(id) + `<ul class="doorcan">${d.can.map(x => `<li>${E(x)}</li>`).join('')}</ul>` }; }
  return hero(o); }; }

/* ---------- After sign-up: the product they came for is their first product ---------- */
const FIRST = { studio: 'my/labs', academy: 'my/academy', tutors: 'my/tutors', challenges: 'competitions', school: 'my/school' };
// r: what the sign-up returned ({ role }). Returns the place to go to, or '' when nothing was remembered.
STEM.signupFrom = async r => {
  const enter = STEM.enterNow ? STEM.enterNow(r) : '';          // from a competition page: the entry form comes first
  const id = STEM.from.get(); if (!id) return enter; STEM.from.clear();
  const role = r && r.role; if (!role || role === 'pending' || (r && r.request)) return enter;
  try { await store().setInterests([id]); const u = STEM.state.user; if (u) u.interests = [id]; STEM.renderNav(); } catch (e) { /* the menus still work from the role */ }
  if (enter) return enter;
  if (id === 'tutors') return role === 'tutor' ? 'my/tutors/profile' : role === 'parent' ? 'my/tutors' : 'my/tutors';
  if (id === 'school') return STEM.state.mySchool ? 'my/school' : 'schools';
  return FIRST[id] || '';
};

/* ---------- Pages ---------- */
const add = p => STEM.pages.unshift(p);
const pageHead = (title, lead, color) => `<section class="lsec"><div class="lwrap"><div class="lsh"><h1>${title}</h1>${lead ? `<p>${lead}</p>` : ''}</div></div></section>`;

// #learn for visitors, and for parents and tutors, who have no courses list of their own (students and staff keep theirs, in learn.js)
const LEARNERS = ['student', 'teacher', 'admin', 'educator'];
add({ name: 'learn-door', match: r => r === 'learn' && (me() ? !LEARNERS.includes(me().role) : STEM.authReady && STEM.authReady.done) ? {} : null, title: () => 'Learn', async render(el) {
  const pg = STEM.pages.find(x => x.name === 'product-academy'); if (pg) return pg.render(el, {});
  el.innerHTML = ui.band('Learn', STEM.DOORS.academy.head) + `<div class="band"><div class="wrap">${STEM.doorCtas('academy')}</div></div>`; } });

// Labs by subject and by grade (public)
const labCards = labs => `<div class="lgrid">${labs.map(l => { const s = ui.subj(l.subject_id); return `<a class="lcard" href="#${E(l.id)}" style="--c:${E(s.color)}"><span class="lsub">${E(s.name)}</span><b>${E(l.title)}</b><small>${E(l.blurb || l.level || '')}</small></a>`; }).join('')}</div>`;
const publicLabs = () => STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
add({ name: 'labs-subjects', match: r => r === 'labs/subjects' && !me() ? {} : r === 'labs/subjects' ? { signed: true } : null, title: () => 'Labs by subject', async render(el, p) {
  if (p.signed) { location.replace('#my/labs/subjects'); return; }
  const subs = STEM.state.subjects.filter(s => s.published !== false), labs = publicLabs();
  el.innerHTML = ui.band('Labs by subject', 'Pick a subject to open its lab benches. No account needed.', '#1b6f8f') + `<div class="band"><div class="wrap"><div class="subgrid">${subs.map(s => `<a class="subcard" href="#${E(s.id)}" style="--c:${E(s.color)}"><span class="subtop"><b>${E(s.name)}</b>${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}</span><p>${E(s.description || s.blurb || '')}</p><span class="subfoot"><span>${labs.filter(l => l.subject_id === s.id).length} labs</span></span></a>`).join('')}</div>${me() ? '' : STEM.doorBar('studio')}</div></div>`; } });
add({ name: 'labs-grade', match: r => r === 'labs/grade' ? {} : null, title: () => 'Labs by grade', async render(el) {
  const labs = publicLabs(), by = {};
  labs.forEach(l => { const k = (l.level || 'Any grade').trim(); (by[k] = by[k] || []).push(l); });
  const keys = Object.keys(by).sort((a, b) => (parseInt(a.replace(/\D+/, '')) || 99) - (parseInt(b.replace(/\D+/, '')) || 99) || a.localeCompare(b));
  el.innerHTML = ui.band('Labs by grade', 'Find labs that fit your grade. Labs for a range of grades are listed under that range.', '#1b6f8f') + `<div class="band"><div class="wrap">${keys.map(k => `<h2 class="dh2">${E(k)}</h2>${labCards(by[k])}`).join('') || '<p class="empty">No labs yet.</p>'}</div></div>`; } });

// Tutors: the courses anyone can see, and how it works
add({ name: 'tutors-courses', match: r => r === 'tutors/courses' ? {} : null, title: () => 'Tutor courses', async render(el) {
  el.innerHTML = ui.band('Tutor courses', 'Weekly lectures with a checked tutor. Ask for a place; the tutor and (for children) a parent say yes.', '#059669') + `<div class="band"><div class="wrap"><div class="tcbox">${ui.loading}</div>${me() ? '' : STEM.doorBar('tutors')}</div></div>`;
  const box = el.querySelector('.tcbox'); await (STEM.tutorCourses ? STEM.tutorCourses.list(box, { limit: 60 }) : null);
  if (!box.querySelector('.tugrid')) box.innerHTML = '<p class="empty">No tutor course is open right now. Check again soon, or find a tutor for private lessons.</p><p><a class="btn" href="#tutors">Find a tutor</a></p>'; } });
// for people who teach: what lessons could come to, how to start, and what they can sell
add({ name: 'tutors-teach', match: r => r === 'tutors/teach' ? {} : null, title: () => 'Teach on Supademy', async render(el) {
  const u = me(), mine = u && u.role === 'tutor', p = STEM.products.get('tutors'); el.classList.add('landing');
  el.innerHTML = `<section class="lhero" data-p="tutors"><div class="lwrap"><div class="lhtext"><h1>Teach on Supademy.</h1><p class="llead">Online or in person, at the times and the price you choose. Move the sliders to see what your lessons could come to.</p><div class="lctas">${mine ? '<a class="btn y" href="#my/tutors/profile">My tutor profile</a>' : u ? '' : '<a class="btn y" href="#signup-tutor" data-from="tutors">Start teaching</a><a class="btn ghost" href="#login" data-from="tutors">Log in</a>'}</div></div>
      <div class="lhvis"><div class="lframe frpad"><h2>What your lessons could come to</h2><div class="frearn"></div></div></div></div></section>` +
    L.sec('How to start', '', L.steps([['Sign up', 'Write a short profile and accept the safety rules.'], ['Get checked', 'The Supademy team sees your ID in person and calls one reference.'], ['Take requests', 'Go available when you are free. The first tutor to accept a request gets it.'], ['Get paid', 'Families pay you directly. You confirm it on Supademy.']])) +
    L.sec('What you can offer', '', L.feats([['users', 'Lessons with one student', 'Online, or in person when a parent asks for it.'], ['video', 'Courses of your own', 'Make a course from your videos, set your price, and let students join at any time.'], ['calendar', 'Weekly lectures', 'Teach a small group at a fixed time each week.'], ['shield', 'Rules that protect you too', 'Requests and messages stay on Supademy, and anybody can report a problem.']])) +
    L.sec('Questions', '', L.faq([['Who can teach here?', 'Anyone who passes the checks: a teacher, a university student or somebody who knows a subject well.'], ['Do I choose what I charge?', 'Yes. You set your price, and you can change it at any time.'], ['Which requests do I have to take?', 'None. You decide which requests to take and when you are free.']])) + L.others('tutors');
  STEM.front('s-teach', el); } });
add({ name: 'tutors-how', match: r => r === 'tutors/how' ? {} : null, title: () => 'How tutoring works', async render(el) {
  el.innerHTML = ui.band('How tutoring works', 'Four steps, and a parent is always in the loop for children.', '#059669') + `<div class="band"><div class="wrap narrow">${L.steps([
    ['Find', 'Look at tutors the Supademy team has checked: their subjects, grades, languages and prices.'], ['Ask', 'Send a request. The tutor answers in the app, and you can ask a question first.'],
    ['Agree', 'Agree on the time, the place (online or at home) and the price. A parent says yes for a child.'], ['Review', 'After the lessons, say how it went. Reviews help other families.']])}
    <p class="note">${ico('shield')} Every tutor shows an ID check and a reference to the Supademy team before families can find them. The Supademy team never sees your payment details.</p>
    <div class="row"><a class="btn y" href="${me() ? '#my/tutors' : '#signup-parent'}"${me() ? '' : ' data-from="tutors"'}>Find a tutor</a>${!me() ? '<a class="btn ghost" href="#tutors/teach">Become a tutor</a>' : me().role === 'tutor' ? '<a class="btn ghost" href="#my/tutors/profile">My tutor profile</a>' : ''}</div></div></div>`; } });

// Help
add({ name: 'help', match: r => r === 'help' ? {} : null, title: () => 'Help', async render(el) { if (!STEM.helpPage) { el.innerHTML = ui.loading; await STEM.loadScript('assets/js/pages/help.js'); } STEM.helpPage(el); } });

// The printable poster: #poster/<product>
add({ name: 'poster', match: r => { const m = /^poster\/([a-z]+)$/.exec(r); return m && STEM.DOORS[m[1]] ? { id: m[1] } : null; }, title: p => 'Poster', async render(el, { id }) {
  const d = STEM.DOORS[id], p = STEM.products.get(id) || {}, url = STEM.doorUrl(id);
  let qr = ''; try { qr = STEM.qr.svg(url, { label: 'QR code that opens ' + d.name + ' on Supademy' }); } catch (e) { qr = ''; }
  el.innerHTML = `<div class="band noprint"><div class="wrap"><a class="backlink" href="#${d.route}">${ico('arrow', 'flip')} Back to ${E(d.name)}</a><h2>Poster: ${E(d.name)}</h2><p class="muted">Print this page (A4, portrait) and put it on a notice board. Anyone who scans the code opens ${E(d.name)} on Supademy.</p>
    <div class="row"><button type="button" class="btn y" id="posterPrint">${ico('file')} Print the poster</button><button type="button" class="btn ghost" data-share="${id}">${ico('link')} Share the link</button></div></div></div>
    <article class="poster" style="--pc:${p.color || '#1d4ed8'}"><p class="pkick">Supademy · ${E(d.name)}</p><h1>${E(d.head)}</h1>
      <ul>${d.can.map(x => `<li>${E(x)}</li>`).join('')}</ul>
      <div class="pscan"><div class="pqr">${qr}</div><div><b>Scan to start</b><p>Free. Works on a phone, even with slow internet.</p><p class="purl">${E(url.replace(/^https?:\/\//, ''))}</p></div></div>
      <p class="pfoot">English · አማርኛ · Afaan Oromoo</p></article>`;
  el.querySelector('#posterPrint').onclick = () => window.print(); } });

// the Competitions and Schools pages (compete.js, portal.js) add the door bar themselves through STEM.doorBar
STEM.doorRoutes = ROUTES;
})();

/* ---------- Guests: Compete and Schools get the same kind of front page as Labs, Learn, Tutors and Studio ----------
   A hero with a live preview and one main button, what you can do, how it works, then the live list. Signed-in people keep their own pages. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, L = STEM.lp, store = () => STEM.store;
const safe = async (f, d) => { try { return await f(); } catch (e) { return d; } };
const wrap = (name, build) => { const pg = STEM.pages.find(x => x.name === name); if (!pg || pg._door) return; const base = pg.render;
  pg.render = async function (el, p) {
    if (STEM.state.user) return base.call(this, el, p);
    const id = name === 'competitions' ? 'challenges' : 'school', pr = STEM.products.get(id);
    el.classList.add('landing'); el.style.setProperty('--pc', pr.color);
    const holder = document.createElement('div'); await base.call(this, holder, p);      // the live list, built by the page itself
    await build(el, holder, pr);
  }; pg._door = true; };

wrap('competitions', async (el, holder, p) => {
  const all = (await safe(() => store().listCompetitions(), [])).filter(c => c.status !== 'draft' && !c.previous_id), open = all.filter(c => new Date(c.starts_at) <= Date.now() && new Date(c.ends_at) > Date.now());
  const visual = '<div class="slhost" style="min-height:430px"></div>';
    el.innerHTML = L.hero({ p, title: 'Compete. Learn. Represent your school.', lead: 'Quizzes and hackathons in every subject, from maths and coding to history and art. Anyone with a free account can join, alone, in a team or for their school.', ctas: '', visual }) +
    `<div class="lband"><div class="lwrap">${L.stats([[open.length, 'open now'], [all.reduce((n, c) => n + (c.entrants || 0), 0), 'entries'], [new Set(all.map(c => c.subject).filter(Boolean)).size, 'subjects'], [new Set(all.map(c => c.school_id).filter(Boolean)).size, 'schools hosting']].filter(x => x[0]))}</div></div>` +
    L.sec('Find a competition', 'Open now, coming soon, and finished. Pick a subject to narrow it down.', '<div class="doorlist"></div>') +
    L.sec('How it works', '', L.steps([['Join', 'Log in and press Join. Students of a school can compete for it.'], ['Take part', 'Answer the quiz before the time runs out, or hand in your project.'], ['Rise', 'Climb the board for yourself and for your school, then earn a certificate.']])) +
    L.sec('Who it is for', '', L.uses([['Students', 'user', ['Join alone or in a team', 'Practise with real questions', 'Keep every certificate on your profile']], ['Teachers', 'school', ['Host a quiz for your own school', 'See who took part', 'Share the results']], ['Schools', 'trophy', ['Climb the school board', 'Host public competitions', 'Show your school to everyone']]])) +
    L.cta(p, 'Your first competition is waiting.') + L.others('challenges');
  const box = el.querySelector('.doorlist'); box.appendChild(holder); const ch = holder.querySelector('.chero'); if (ch) ch.remove(); holder.querySelectorAll('.chow, .chost').forEach(x => { x.hidden = true; });
  const heroCta = el.querySelector('.lctas'); if (heroCta) heroCta.innerHTML = STEM.doorCtas('challenges') + STEM.doorCan('challenges');
  STEM.front('s-compete', el, all);
});

wrap('schools', async (el, holder, p) => {
  const visual = '<div class="slhost" style="min-height:400px"></div>';
  const dir = holder.querySelector('.band:last-child');
  el.innerHTML = L.hero({ p, title: 'Every school has its own page.', lead: 'Notices, calendar, clubs and how to join, in one place for students, teachers and parents. Find your school, or bring it to Supademy.', ctas: '', visual }) +
    L.sec('Find your school', 'Search by name or town.', '<div class="doorlist"></div>') +
    L.sec('What a school gets', '', L.feats([['school', 'Its own site', 'Colours, logo, pages and news, at supademy.com/your-school.'], ['calendar', 'Terms and attendance', 'Classes by grade and term, with who was there.'], ['award', 'Report cards', 'Marks in one table and a printed card for each term.'], ['users', 'Parents in the loop', 'A family code links a parent to their child.']])) +
    L.sec('One answer, seen by everyone who needs it', 'Try it: answer the question, then change the screen.', '<div class="frviews">' + L.uses([['Students', 'user', ['See your school’s notices', 'Open your classes and marks', 'Compete for your school']], ['Teachers', 'school', ['Run classes and marking', 'Post to your class', 'Take attendance']], ['School leaders', 'shield', ['Run the school site', 'Manage people and terms', 'Print report cards']]]) + '</div>') +
    L.cta(p, 'Bring your school to Supademy.', '<a class="btn ghost" href="#signup-school" data-from="school">Bring your school</a>') + L.others('school');
  const box = el.querySelector('.doorlist'); box.appendChild(holder); const head = holder.querySelector('.band'); if (head && head !== dir) head.hidden = true; holder.querySelectorAll('.schcta').forEach(x => { x.hidden = true; });
  const heroCta = el.querySelector('.lctas'); if (heroCta) heroCta.innerHTML = STEM.doorCtas('school') + STEM.doorCan('school');
  STEM.front('s-schools', el); STEM.front('views', el.querySelector('.frviews'));
});
})();
