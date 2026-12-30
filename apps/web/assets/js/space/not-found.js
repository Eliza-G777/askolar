/* An address that is not a page. Everyday words (#courses, #join, #maths) go to the page they mean.
   Anything else gets a page that helps: close matches, search and the main places. The router asks here only after every real page said no. */
(() => {
const ui = STEM.ui, { E } = ui;
// word: 'page', or 'page for a guest | page for someone who is logged in'
const MEANS = {
  courses: 'learn', course: 'learn', lessons: 'learn', lesson: 'learn', subjects: 'labs/subjects', lab: 'labs', simulations: 'labs', simulation: 'labs', experiments: 'labs',
  maths: 'math', mathematics: 'math', tutor: 'tutors', tutoring: 'tutors', school: 'schools|my/school', exam: 'exams', tests: 'exams', test: 'exams', quiz: 'exams',
  book: 'books', reader: 'books', textbooks: 'books', textbook: 'books', stories: 'blog', posts: 'blog', clubs: 'community|my/community/clubs', events: 'community|my/community/events',
  news: 'club', notices: 'club|my/community/notices', compete: 'competitions', competition: 'competitions', contests: 'competitions', arena: 'competitions|my/challenges', certificate: 'certificates',
  account: 'login|profile', settings: 'login|my/home/settings', signin: 'login|dashboard', 'log-in': 'login|dashboard', register: 'signup|dashboard', 'sign-up': 'signup|dashboard',
  join: 'signup|my/school/join', support: 'help', faq: 'help', contact: 'help', terms: 'privacy', teachers: 'schools', parents: 'signup|my/family', parent: 'signup|my/family', family: 'signup|my/family',
  download: 'app', install: 'app', mobile: 'app', offline: 'app', notifications: 'login|my/home/notifications', messages: 'login|my/home/notifications', calendar: 'login|my/academy/calendar',
  assignments: 'login|my/academy/assignments', homework: 'login|my/academy/assignments', marks: 'login|my/academy/grades', grades: 'login|my/academy/grades', live: 'lectures'
};
const words = r => r.toLowerCase().replace(/[-_/]+/g, ' ').trim();
STEM.notFound = {
  means(r) { const k = r.toLowerCase().replace(/\/+$/, ''), m = Object.prototype.hasOwnProperty.call(MEANS, k) && MEANS[k].split('|'); return m && STEM.state.user && STEM.state.user.role === 'parent' && /^my\/academy/.test(m[m.length - 1]) ? 'my/family' : m ? m[STEM.state.user ? m.length - 1 : 0] : k !== r ? k : ''; },
  draw(el, r) {
    const near = STEM.search && STEM.search.find ? STEM.search.find(words(r)).slice(0, 4) : [], me = STEM.state.user;
    const places = [['labs', 'Labs'], ['learn', 'Learn'], ['books', 'Books and exams'], ['competitions', 'Compete'], ['tutors', 'Tutors'], ['schools', 'Schools'], ['help', 'Help']];
    el.innerHTML = ui.band('Page not found', 'The address may be old or have a typing mistake. Search, or choose a place below.') + `<div class="band"><div class="wrap nfound">
      <div class="row"><button type="button" class="btn y nfs">Search Supademy</button><a class="btn ghost" href="#${me ? 'dashboard' : 'home'}">Go home</a></div>
      ${near.length ? `<h3>Did you mean</h3><div class="row">${near.map(x => `<a class="btn ghost" href="${E(x.h)}">${E(x.t)}</a>`).join('')}</div>` : ''}
      <h3>Main places</h3><div class="row">${places.map(([h, n]) => `<a class="btn ghost" href="#${h}">${n}</a>`).join('')}</div></div></div>`;
    el.querySelector('.nfs').onclick = () => STEM.search.open();
  }
};
})();
