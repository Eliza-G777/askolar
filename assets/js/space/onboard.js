/* A smooth start: #welcome after signing in.
   1. Accounts made with Google (or any self sign-up) choose what they are: student, teacher, independent teacher,
      parent, tutor or a school (the database applies the same rules as the sign-up form).
   2. Everyone picks the products they want; menus, the product switcher and the top bar then show those first.
   "My products" in Account settings changes the choice later. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const PRODUCT_IDS = ['studio', 'academy', 'tutors', 'challenges', 'school', 'create', 'explore'];
// what each product means for each kind of account (one short line)
const LINE = {
  student: { academy: 'Your courses, lectures, homework, exams and marks', studio: 'Experiments and simulations in every science', create: 'Coding, projects and your portfolio', tutors: 'Find a checked tutor and join tutor courses', challenges: 'Quizzes and hackathons, for you or your school', explore: 'Clubs, stories and learning together', school: 'Your school: calendar, notices, report cards' },
  teacher: { academy: 'Classes, courses, exams and marking', studio: 'Show labs in class and assign them', create: 'Python and projects with your students', tutors: 'Find a tutor for a student', challenges: 'Run a competition for your school', explore: 'Clubs and the community', school: 'Attendance, marks, report cards and your school' },
  parent: { academy: 'What your child learns', studio: 'Try the labs with your child', create: 'Projects your child can make', tutors: 'Find a checked tutor for your child', challenges: 'Competitions your child can join', explore: 'Clubs and stories', school: 'Your children: marks, attendance and report cards' },
  tutor: { academy: 'Teaching tools', studio: 'Use labs in your lessons', create: 'Python and projects', tutors: 'Your tutor profile, requests and courses', challenges: 'Competitions for your students', explore: 'Clubs and the community', school: 'Schools on Askolar' },
  admin: { academy: 'Classes and courses (most of the Askolar team does not need this)', studio: 'The labs everyone uses', create: 'Projects and Python', tutors: 'Check tutors and read reports', challenges: 'Competitions and judging', explore: 'Clubs, stories and moderation', school: 'Manage a school' }
};
const lineFor = (id, role) => ((LINE[role === 'educator' ? 'teacher' : role] || LINE.student)[id]) || (STEM.products.get(id) || {}).line || '';
// The products a person chose, first one first. The database keeps the order; until the 3.2 update is applied it keeps only the old five products,
// so this browser's own copy is used while it says the same thing.
STEM.interestsOf = (u = me()) => { if (!u) return []; const n = STEM.normalizeInterests(u.interests); if (!n || !n.length) return STEM.defaultInterests(u.role);
  const mine = STEM.recalledProducts(u); return mine && mine.length && STEM.sameProducts(mine, u.interests) ? mine : n; };
// a product grid people tick (used here and in Account settings)
STEM.productPicker = (box, chosen, role) => {
  const list = PRODUCT_IDS.map(id => STEM.products.get(id)).filter(p => p && STEM.products.state(p.id) !== 'off');
  box.innerHTML = `<div class="ppick" role="group" aria-label="Products">${list.map(p => `<button type="button" class="ppcard${chosen.includes(p.id) ? ' on' : ''}" data-p="${p.id}" aria-pressed="${chosen.includes(p.id)}" style="--pc:${p.color}">
    <span class="ppicon">${ico(p.id)}</span><span class="pptext"><b>${E(p.name)}</b><small>${E(lineFor(p.id, role))}</small></span><span class="pptick" aria-hidden="true">${ico('check')}</span></button>`).join('')}</div>`;
  box.querySelectorAll('.ppcard').forEach(b => b.onclick = () => { const on = !b.classList.contains('on'); b.classList.toggle('on', on); b.setAttribute('aria-pressed', String(on)); });
  return () => [...box.querySelectorAll('.ppcard.on')].map(b => b.dataset.p);
};

/* ---------- Who are you? (accounts made with Google) ---------- */
const KINDS = [
  ['student', 'user', 'Student', 'Learn with a class code from your teacher, or on your own'],
  ['teacher', 'users', 'Teacher at a school', 'Join your school with its teacher code, or ask to join'],
  ['educator', 'book', 'Independent teacher', 'Teach your own classes, without a school'],
  ['parent', 'home', 'Parent', 'Follow your children and find a tutor'],
  ['tutor', 'star', 'Tutor', 'Offer lessons to students and families'],
  ['school', 'school', 'A school', 'Bring your whole school to Askolar']
];
const GRADES = ['', 'Grade 7', 'Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University', 'Other'];
const kindForm = async (kind, schools) => ({
  student: `<label>Class code <small class="muted">(from your teacher; leave empty to learn on your own)</small><input name="code" maxlength="20" autocapitalize="characters" spellcheck="false" placeholder="e.g. AB12CD" class="codein"></label>
    <label>Grade<select name="grade">${GRADES.map(g => `<option value="${g}">${g || 'Choose…'}</option>`).join('')}</select></label>`,
  teacher: `<label>Your school<input name="schoolq" list="wschools" placeholder="Type to find your school" autocomplete="off"><datalist id="wschools">${schools.map(s => `<option value="${E(s.name)}">`).join('')}</datalist></label>
    <label>Teacher code <small class="muted">(from your school admin; leave empty to ask to join)</small><input name="code" maxlength="20" autocapitalize="characters" spellcheck="false" class="codein"></label>`,
  educator: '<p class="note">You get your own classes, courses, exams and the gradebook. Your students join with your class codes.</p>',
  parent: '<p class="note">Next, link each child with the family code from their school or from their own account.</p>',
  tutor: '<p class="note">Next, fill in your tutor profile. The Askolar team checks it before families can find you.</p>',
  school: `<div class="grid2"><label>School name<input name="name" required maxlength="120"></label><label>City or town<input name="city" maxlength="80"></label>
    <label>Region<input name="region" maxlength="80"></label><label>Your role at the school<input name="role" maxlength="80" placeholder="Director, ICT teacher…"></label>
    <label>Phone<input name="phone" maxlength="40" inputmode="tel"></label><label>Email<input name="email" type="email" maxlength="120"></label></div>
    <label>Anything we should know?<textarea name="message" rows="2" maxlength="2000"></textarea></label>`
}[kind]);

const steps = (n, of) => `<ol class="wsteps" aria-label="Step ${n} of ${of}">${Array.from({ length: of }, (_, i) => `<li class="${i + 1 < n ? 'done' : i + 1 === n ? 'on' : ''}"></li>`).join('')}</ol>`;
const whoStep = async (el, u) => {
  let pre = ''; try { pre = localStorage.getItem('askolarWho') || ''; } catch (e) {}
  const schools = STEM.joinable(await safe(() => store().listSchools(), []));
  el.innerHTML = `<div class="band welcomeband"><div class="wrap narrow"><div class="card welcome">${steps(1, 1)}
    <h2>Welcome to Askolar, ${E((u.full_name || u.username || '').split(' ')[0])}!</h2><p class="lead">What brings you here? Choose one. It decides what you see.</p>
    <div class="wkinds" role="radiogroup" aria-label="I am">${KINDS.map(([k, i, t, s]) => `<button type="button" role="radio" class="wkind${k === pre ? ' on' : ''}" data-k="${k}" aria-checked="${k === pre}">${ico(i)}<b>${t}</b><small>${s}</small></button>`).join('')}</div>
    <form class="wform stackform" hidden><div class="wfields"></div><div class="row"><button class="btn y">Continue</button></div><p class="formmsg" aria-live="polite"></p></form>
    <p class="note">Signed in as <b>${E(u.username)}</b>. <button type="button" class="linkbtn wout">Not you? Sign out</button></p></div></div></div>`;
  const f = el.querySelector('.wform'), msg = f.querySelector('.formmsg'); let kind = '';
  const pick = async k => { kind = k; el.querySelectorAll('.wkind').forEach(b => { b.classList.toggle('on', b.dataset.k === k); b.setAttribute('aria-checked', String(b.dataset.k === k)); });
    f.querySelector('.wfields').innerHTML = await kindForm(k, schools); f.hidden = false; msg.textContent = ''; const first = f.querySelector('input,select'); if (first) first.focus(); };
  el.querySelectorAll('.wkind').forEach(b => b.onclick = () => pick(b.dataset.k));
  if (pre && KINDS.some(([k]) => k === pre)) pick(pre);
  el.querySelector('.wout').onclick = async () => { await store().signOut(); location.hash = 'login'; };
  f.onsubmit = async e => { e.preventDefault(); msg.textContent = 'One moment…';
    const v = n => (f.elements[n] ? f.elements[n].value : '').trim();
    let slug = '';
    if (kind === 'teacher') { const s = schools.find(x => x.name.toLowerCase() === v('schoolq').toLowerCase() || x.slug === v('schoolq').toLowerCase()); if (!s) { msg.textContent = 'Choose your school from the list.'; return; } slug = s.slug; }
    const details = kind === 'school' ? { name: v('name'), city: v('city'), region: v('region'), role: v('role'), phone: v('phone'), email: v('email'), message: v('message') } : kind === 'student' ? { grade: v('grade') } : {};
    try { const role = await store().chooseAccount(kind, v('code'), slug, details); const nu = await store().refreshMe(); STEM.state.user = nu; await STEM.reloadMySchool(); STEM.renderNav();
      if (role === 'pending') { ui.toast(kind === 'school' ? 'Thank you! We will contact you about your school.' : 'Your school\'s admins will approve you soon.'); location.hash = 'dashboard'; return; }
      ui.toast('Welcome! Your space is ready.'); location.hash = (STEM.signupFrom ? await STEM.signupFrom({ role }) : '') || await STEM.homeFor(nu); }
    catch (er) { const m = ui.err(er); msg.textContent = /choose_account|function|schema cache|PGRST202/i.test(m) ? 'This step needs the latest database update. Ask the site admin to run ALL_IN_ONE.sql in Supabase, then try again.' : m; } };
};

STEM.pages.push({
  name: 'welcome', match: r => r === 'welcome' || r === 'welcome/products' ? { only: r.endsWith('products') } : null, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'],
  title: () => 'Welcome', async render(el, { only }) {
    const u = me();
    if (u.role === 'pending' && u.via && !only) return whoStep(el, u);
    if (u.role === 'pending') { location.replace('#dashboard'); return; }
    // products are set up from the role; people change them in My Space
    if (only) { location.replace('#my/home/settings'); return; }
    location.replace('#' + ((STEM.enterNow && STEM.enterNow(u)) || await STEM.homeFor(u)));
  }
});

// Where to go after signing in: finish the account first, then choose products once, then the person's home
STEM.afterLogin = async (u, next) => {
  if (u.role === 'pending' && u.via) return 'welcome';
  const enter = STEM.enterNow && STEM.enterNow(u); if (enter) return enter;        // they came from a competition page: back to its entry form
  return next && next !== 'login' && next !== 'welcome' ? next : STEM.homeFor(u);
};

/* ---------- Account settings: My products ---------- */
const P = STEM.appPages = STEM.appPages || {};
const wrap = () => { const base = P.home && P.home.settings; if (!base || base._products) return; const f = async (el, u, rest) => { await base(el, u, rest);
  if (u.role === 'pending') return;
  const grid = el.querySelector('.dgrid2'); if (!grid) return;
  grid.insertAdjacentHTML('afterbegin', D.panel('My products', '<p class="note">Askolar set these up for your role. Your menus show the products you choose; the rest stay one click away under “More”.</p><div class="spick"></div><div class="row"><button type="button" class="btn sm ssave">Save my products</button></div><p class="formmsg" aria-live="polite"></p>', '', 'span2'));
  const get = STEM.productPicker(grid.querySelector('.spick'), STEM.interestsOf(u), u.role), msg = grid.querySelector('.formmsg');
  grid.querySelector('.ssave').onclick = async () => { const list = get(); if (!list.length) { msg.textContent = 'Choose at least one.'; return; }
    try { await store().setInterests(list); STEM.state.user.interests = list; STEM.renderNav(); msg.textContent = ''; ui.toast('Saved'); } catch (er) { msg.textContent = ui.err(er); } }; };
  f._products = true; P.home.settings = f; };
wrap(); setTimeout(wrap, 0);
})();
