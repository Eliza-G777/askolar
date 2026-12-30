/* Supademy products: their names, colours and short descriptions, and whether each one is switched on.
   An admin switches products on, to "preview" (its page only, marked as coming) or off in Admin → Products.
   The switches are saved in the database and kept in this browser, so the menus are right at once, even offline.
   Hiding a menu link is only for convenience: the database and the server check every request on their own. */
(() => {
const P = STEM.PRODUCTS = [
  // Supademy 3.2: five products with a front door each, in the order of the top bar (Labs, Learn, Tutors, Compete, Schools). Studio was merged into Labs.
  // id: kept in saved settings; path: the address (#my/<path>); pub: the public front door; bar: shown in the top bar (Explore sits under "More")
  { id: 'studio',     path: 'labs',       pub: '#labs',         bar: 1, name: 'Labs',     short: 'Labs',     am: 'ቤተ ሙከራዎች', color: 'var(--brand)', line: 'Simulations, experiments, code and project studios: try it, then build it.' },
  { id: 'academy',    path: 'academy',    pub: '#learn',        bar: 1, name: 'Learn',    short: 'Learn',    am: 'ትምህርት',    color: 'var(--brand)', line: 'Courses, lectures, assignments and exams.' },
  { id: 'tutors',     path: 'tutors',     pub: '#tutors',       bar: 1, name: 'Tutors',   short: 'Tutors',   am: 'አስጠኚዎች',   color: 'var(--brand)', line: 'Find a checked tutor for lessons online or at home.' },
  { id: 'challenges', path: 'challenges', pub: '#competitions', bar: 1, name: 'Compete',  short: 'Compete',  am: 'ውድድሮች',    color: 'var(--brand)', line: 'Quizzes and hackathons in any subject, for you or your school.' },
  { id: 'school',     path: 'school',     pub: '#schools',      bar: 1, name: 'Schools',  short: 'Schools',  am: 'ትምህርት ቤቶች', color: 'var(--brand)', line: 'Your school: classes, attendance, marks, report cards and parents.' },
  { id: 'explore',    path: 'explore',    pub: '#explore',               name: 'Explore',  short: 'Explore',  am: 'ያስሱ',      color: 'var(--brand)', line: 'Clubs, stories and learning together, safely.' },
  // Part of Explore: it keeps its own page and switch, but is not a separate product in the menus
  { id: 'community',  path: 'community',  pub: '#community',    sub: 'explore', name: 'Community', short: 'Community', am: 'ማኅበረሰብ', color: 'var(--brand)', line: 'Clubs, stories and learning together, safely.' }
];
STEM.productPath = id => (P.find(p => p.id === id) || {}).path || id;
// Projects became part of Studio (labs and projects together). Old #projects links still work.
const DEF = STEM.DEFAULT_PRODUCT_SWITCHES = { academy: 'on', studio: 'on', explore: 'on', school: 'on', tutors: 'on', challenges: 'on', community: 'on' };
const KEY = 'branaProducts';
const clean = v => { const o = { ...DEF }; if (v && typeof v === 'object') P.forEach(p => { if (['on', 'preview', 'off'].includes(v[p.id])) o[p.id] = v[p.id]; }); if (o.studio === 'off') o.studio = 'on'; return o; };
let SW = { ...DEF };
try { SW = clean(JSON.parse(localStorage.getItem(KEY) || 'null')); } catch (e) {}

// Which product a page belongs to, so the right menu item is marked
const OWN = [
  ['studio', r => r === 'studio' || r === 'projects' || r.startsWith('projects/') || r === 'profile' || r.startsWith('project-') || r.startsWith('u-') || r === 'code' || r.startsWith('code/') || r === 'ai'],
  ['school', r => r === 'schools' || r.startsWith('s/')],
  ['tutors', r => r === 'tutors' || r.startsWith('tutors/') || r.startsWith('tutor/') || r.startsWith('tutor-course/')],
  ['challenges', r => r === 'challenges' || r.startsWith('challenges/') || r === 'competitions' || r.startsWith('competitions/') || r.startsWith('competition/')],
  ['explore', r => r === 'explore' || r === 'community' || r.startsWith('community/') || r === 'blog' || r === 'club' || r === 'write' || /^(post|blog|write)-/.test(r)],
  ['studio', r => r === 'labs' || r.startsWith('labs/') || r === 'library' || r === 'reports' || r.startsWith('report-') || STEM.state.subjects.some(s => s.id === r) || STEM.state.labs.some(l => l.id === r)],
  ['academy', r => r.startsWith('books') || r === 'academy' || r.startsWith('academy/') || r === 'classes' || r.startsWith('lectures') || r.startsWith('class-') || r === 'learn' || /^(course|lesson|assignment|exam|results|edit)-/.test(r) || r === 'exams' || r === 'students' || r.startsWith('student-')]
];

// where a product opens: your own space when logged in (School only if you have a school, or children), its public page otherwise
STEM.productHref = (p, u = STEM.state.user) => { if (typeof p === 'string') p = P.find(x => x.id === p); if (!p) return '#home';
  if (!u) return p.pub || '#' + p.path;
  if (p.id === 'school' && !(STEM.state.mySchool || u.school_id || u.role === 'parent')) return '#schools';
  return '#my/' + p.path; };
STEM.products = {
  list: () => P,
  get: id => P.find(p => p.id === id),
  state: id => STEM.look && STEM.look.hides(id) ? 'off' : SW[id] || 'off',   // a school can leave out what it does not use
  isOn: id => STEM.products.state(id) === 'on',
  visible: () => P.filter(p => !p.sub && STEM.products.state(p.id) !== 'off'),
  // the products of the top bar, in its order (Explore is not one of them: it sits under "More")
  bar: () => P.filter(p => p.bar && STEM.products.state(p.id) !== 'off'),
  parts: id => P.filter(p => p.sub === id && STEM.products.state(p.id) !== 'off'),
  pub: id => { const p = P.find(x => x.id === id); return p ? p.pub || '#' + p.path : '#home'; },
  switches: () => ({ ...SW }),
  of: r => { for (const [id, f] of OWN) { try { if (f(r)) return id; } catch (e) {} } return ''; },
  name: id => { const p = P.find(x => x.id === id); return p ? (STEM.i18n && STEM.i18n.lang === 'am' ? p.am : p.name) : ''; },
  apply(v) { SW = clean(v); try { localStorage.setItem(KEY, JSON.stringify(SW)); } catch (e) {} },
  async load() {
    try { const v = await Promise.race([STEM.store.getProducts(), new Promise((_, r) => setTimeout(() => r(new Error('timeout')), 8000))]); if (v) STEM.products.apply(v); }
    catch (e) { /* keep the saved copy */ }
  }
};

// Load the switches together with the subjects and labs
const ui = STEM.ui, base = ui.loadSiteData.bind(ui);
ui.loadSiteData = async (...a) => { await Promise.all([base(...a), STEM.products.load()]); };
})();
