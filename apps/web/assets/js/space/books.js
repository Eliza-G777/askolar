/* #books: textbooks, national exam information and free guides, with a place for teachers to share their own copy.
   Links to official sources; Supademy does not host the official books. Shared books are checked by the Supademy team before anyone else sees them. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, me = () => STEM.state.user;
const KIND = { textbook: 'Textbooks', teacher_guide: 'Teacher guides', exam: 'National exam', framework: 'Curriculum', guide: 'Guides' };
const SUBJECT = { mathematics: 'Mathematics', physics: 'Physics', chemistry: 'Chemistry', biology: 'Biology', ict: 'Information technology', 'technical-drawing': 'Technical drawing', 'general-science': 'General science', english: 'English', all: 'Every subject' };
const ORDER = Object.keys(SUBJECT);
const shared = b => !!b.added_by;
const SPINE = { mathematics: '#3d7dca', physics: '#c98a1b', chemistry: '#d0583d', biology: '#3f9b66', ict: '#2a8fb0', 'technical-drawing': '#8f7a63', 'general-science': '#d08a3a', english: '#9a62b3', all: '#7a8a7f' };
const gradeName = g => g === 'all' ? 'All grades' : /^\d+-\d+$/.test(String(g)) ? 'Grades ' + String(g).replace('-', ' to ') : 'Grade ' + g;
// a book opens in the reader when there is a PDF: a shared file, a link a Supademy admin gave, or a link straight to a PDF
const inReader = b => !!(b.file_path || b.read_url || /\.pdf($|[?#])/i.test(b.url || ''));
const isAdmin = () => !!me() && me().role === 'admin';
const readerCode = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/reader-words.js').catch(() => {}); for (const f of ['reader-core', 'reader-look', 'pick-help', 'reader']) await STEM.loadScript(`assets/js/space/${f}.js`); return STEM.reader; };
// tap a sentence for help, in any text of the site (pick-help.js)
STEM.readHelp = async (root, areas, title) => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/reader-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/pick-help.js'); return STEM.lessonHelp(root, areas, title); };
const kit = () => ({ SUBJECT, ORDER, KIND, SPINE, gradeName, inReader, shared, readerCode, deskCode });
// the forms and the library desk load only for the people who use them
const deskCode = async () => { STEM.booksKit = kit(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/maker-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/library-desk.js'); return STEM.libraryDesk; };
STEM.pages.push({ name: 'library-desk', match: r => r === 'books/desk' ? {} : null, title: () => 'Library desk', async render(el) { if (STEM.authReady && !STEM.authReady.done) await STEM.authReady; (await deskCode()).open(el); } });
STEM.pages.push({ name: 'read', match: r => { const m = /^read\/([a-z0-9-]{1,80})$/.exec(r); return m ? { id: m[1] } : null; }, title: () => 'Book reader', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  if (id !== 'device' && STEM.authReady && !STEM.authReady.done) await STEM.authReady;   // a waiting book shows only to the person who shared it and the team
  const b = id === 'device' ? null : (await store().listBooks()).find(x => x.id === id);
  if (id !== 'device' && !b) { el.innerHTML = ui.band('Book not found', 'This book is not in the library.') + '<div class="band"><div class="wrap"><a class="btn" href="#books">Books and exams</a></div></div>'; return; }
  const reader = await readerCode(); if (location.hash === '#read/' + id) reader.start(id, b); } });
// the page itself (library.js) loads when the library is opened
STEM.pages.push({ name: 'books', match: r => r === 'books' ? {} : null, title: () => 'Books and exams', async render(el) {
  const u = me(), canShare = !!(u && store().canShare && store().canShare());
  el.innerHTML = ui.band('Books and exams', 'Textbooks, exam help and free guides. Supademy links to the official copies and does not host them, unless the publisher allows it.', 'var(--ac)', (canShare ? '<button type="button" class="btn y bkopen">' + ico('plus') + ' Share a book</button>' : '') + (isAdmin() ? ' <a class="btn ghost" href="#books/desk">Library desk</a>' : '')) + `<div class="band"><div class="wrap"><div class="bkbox">${ui.loading}</div></div></div>`;
  const band = el.querySelector('.band'); if (band) band.dataset.p = 'books';
  await STEM.loadScript('assets/js/space/library.js'); if (!el.querySelector('.bkbox')) return;
  const again = await STEM.library(el, kit()), open = el.querySelector('.bkopen');
  if (open && again) open.onclick = async () => (await deskCode()).share(again); } });
})();
