/* #books: textbooks, national exam information and free guides, with a place for teachers to share their own copy.
   Links to official sources; Askolar does not host the official books. Shared books are checked by the Askolar team before anyone else sees them. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, me = () => STEM.state.user;
const COUNTRY = { ET: 'Ethiopia', ALL: 'Free, for any country' };
const KIND = { textbook: 'Textbooks', teacher_guide: 'Teacher guides', exam: 'National exam', framework: 'Curriculum', guide: 'Guides' };
const SUBJECT = { mathematics: 'Mathematics', physics: 'Physics', chemistry: 'Chemistry', biology: 'Biology', ict: 'Information technology', 'technical-drawing': 'Technical drawing', 'general-science': 'General science', english: 'English', all: 'Every subject' };
const ORDER = Object.keys(SUBJECT), gradeNo = g => parseInt(String(g), 10) || 99;
const STATUS = { pending: ['Waiting for review', 'amber'], approved: ['Approved', 'green'], rejected: ['Not approved', 'red'] };
const shared = b => !!b.added_by;
const SPINE = { mathematics: '#3d7dca', physics: '#c98a1b', chemistry: '#d0583d', biology: '#3f9b66', ict: '#2a8fb0', 'technical-drawing': '#8f7a63', 'general-science': '#d08a3a', english: '#9a62b3', all: '#7a8a7f' };
const SHELF = { textbook: 'Student books by subject, STEM first. Ministry books open the eLearn portal: choose the subject and the grade.', teacher_guide: 'Guides that go with the textbooks, for teachers.', exam: 'National exam information and practice, including the Grade 12 exam.', framework: 'How the national curriculum is planned.', guide: 'Free study guides and tools from other publishers.' };
const gradeName = g => g === 'all' ? 'All grades' : /^\d+-\d+$/.test(String(g)) ? 'Grades ' + String(g).replace('-', ' to ') : 'Grade ' + g;
// a book opens in the reader when there is a PDF: a shared file, a link an Askolar admin gave, or a link straight to a PDF
const inReader = b => !!(b.file_path || b.read_url || /\.pdf($|[?#])/i.test(b.url || ''));
const isAdmin = () => !!me() && me().role === 'admin';
const card = b => `<li class="bkrow" data-id="${E(b.id)}" style="--sp:${SPINE[b.subject] || SPINE.all}"><div class="bktop"><span class="bkg">${E(gradeName(b.grade))}</span><span class="bks">${E(SUBJECT[b.subject] || b.subject)}</span></div>
  <div class="bkmain"><b>${E(b.title)}</b><small>${E(b.source || '')}${b.note && b.how !== 'portal' ? ' · ' + E(b.note) : ''}${b.review_note ? ' · Team note: ' + E(b.review_note) : ''}</small>
  <span class="bkchips">${shared(b) ? `<em class="bkshared">Shared by a teacher</em>` : ''}${b.status && b.status !== 'approved' ? `<em class="bkst ${STATUS[b.status] ? STATUS[b.status][1] : ''}">${E(STATUS[b.status] ? STATUS[b.status][0] : b.status)}</em>` : ''}${b.country === 'ALL' ? `<em>${E(COUNTRY.ALL)}</em>` : ''}</span></div>
  <div class="bkact">${inReader(b) ? '<button type="button" class="btn y sm bkread">Read here</button>' : ''}${b.file_path ? `<button type="button" class="btn ghost sm bkfile">${E('Open the PDF')} ${ico('arrow')}</button>` : `<a class="btn ghost sm" href="${E(b.url)}" target="_blank" rel="noopener noreferrer">${E(b.how === 'file' ? 'Open the PDF' : 'Open the site')} ${ico('arrow')}</a>`}
  ${b.status === 'pending' && me() && me().role === 'admin' ? '<button type="button" class="btn sm bkok">Approve</button><button type="button" class="btn ghost sm bkno">Turn down</button>' : ''}
  ${isAdmin() && !shared(b) ? `<button type="button" class="btn ghost sm bklink">${b.read_url ? 'Change the PDF link' : 'Add the PDF link'}</button>` : ''}
  ${shared(b) && me() && b.added_by === me().id ? '<button type="button" class="btn ghost sm bkback">Take back</button>' : ''}</div></li>`;
const shareForm = (subs) => `<h3>Share a book</h3><p class="note">Share a link to a book, or a PDF you have the right to share. The Askolar team checks it before others can see it.</p>
  <form class="stackform bkshare"><label>Title<input name="title" required minlength="3" maxlength="200"></label>
  <div class="grid2"><label>Kind<select name="kind"><option value="textbook">Textbook</option><option value="teacher_guide">Teacher guide</option><option value="exam">National exam</option><option value="guide" selected>Guide or notes</option></select></label>
  <label>Subject<select name="subject">${subs.filter(s => s !== 'all').map(s => `<option value="${s}">${E(SUBJECT[s])}</option>`).join('')}</select></label>
  <label>Grade<select name="grade">${[7, 8, 9, 10, 11, 12].map(g => `<option>${g}</option>`).join('')}<option value="all">All grades</option></select></label></div>
  <label>Link <small class="muted">(starts with https://)</small><input name="url" type="url" maxlength="500" placeholder="https://"></label>
  <label>or a PDF file <small class="muted">(up to 20 MB)</small><input name="file" type="file" accept="application/pdf,.pdf"></label>
  <label>A short note <small class="muted">(optional)</small><input name="note" maxlength="300"></label>
  <label class="check"><input type="checkbox" name="rights"> I made this, or I am allowed to share it. It has no student names, marks or private information.</label>
  <div class="row"><button class="btn y">Send for review</button></div><p class="formmsg" aria-live="polite"></p></form>`;
// books being read on this device (written by reader.js), newest first
const reading = () => { try { const m = JSON.parse(localStorage.getItem('askRead:' + ((me() || {}).id || 'guest')) || '{}'); return Object.entries(m.books || {}).filter(([, b]) => b.n && b.at).map(([id, b]) => ({ id, ...b })).sort((a, b) => b.at - a.at); } catch (e) { return []; } };
const readerCode = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/reader-words.js').catch(() => {}); for (const f of ['reader-core', 'reader-look', 'reader']) await STEM.loadScript(`assets/js/space/${f}.js`); return STEM.reader; };
STEM.pages.push({ name: 'read', match: r => { const m = /^read\/([a-z0-9-]{1,80})$/.exec(r); return m ? { id: m[1] } : null; }, title: () => 'Book reader', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  if (id !== 'device' && STEM.authReady && !STEM.authReady.done) await STEM.authReady;   // a waiting book shows only to the person who shared it and the team
  const b = id === 'device' ? null : (await store().listBooks()).find(x => x.id === id);
  if (id !== 'device' && !b) { el.innerHTML = ui.band('Book not found', 'This book is not in the library.') + '<div class="band"><div class="wrap"><a class="btn" href="#books">Books and exams</a></div></div>'; return; }
  const reader = await readerCode(); if (location.hash === '#read/' + id) reader.start(id, b); } });
STEM.pages.push({ name: 'books', match: r => r === 'books' ? {} : null, title: () => 'Books and exams', async render(el) {
  const u = me(), canShare = !!(u && store().canShare && store().canShare());
  el.innerHTML = ui.band('Books and exams', 'Textbooks, national exam information and free guides, with STEM first. Askolar links to the official copies. It does not host them, because they belong to their publishers. Teachers can share their own copy.', 'var(--ac)', canShare ? '<button type="button" class="btn y bkopen">' + ico('plus') + ' Share a book</button>' : '') + `<div class="band"><div class="wrap"><div class="bkbox">${ui.loading}</div></div></div>`;
  const band = el.querySelector('.band'); if (band) band.dataset.p = 'books';
  let all = []; const load = async () => { try { all = await store().listBooks(); } catch (e) { all = STEM.BOOKS || []; } };
  await load();
  const box = el.querySelector('.bkbox'), st = { c: 'ET', k: '', s: '', g: '', q: '' };
  const countries = [...new Set(all.map(b => b.country))].filter(c => c !== 'ALL'), subs = ORDER.filter(s => s !== 'all');
  const grades = [...new Set(all.map(b => b.grade))].filter(g => /^\d+$/.test(g)).sort((a, b) => a - b);
  const fits = b => (b.country === st.c || b.country === 'ALL' || !st.c) && (!st.k || b.kind === st.k) && (!st.s || b.subject === st.s || b.subject === 'all') &&
    (!st.g || b.grade === st.g || b.grade === 'all' || (/^\d+-\d+$/.test(b.grade) && +b.grade.split('-')[0] <= +st.g && +st.g <= +b.grade.split('-')[1])) && (!st.q || (b.title + ' ' + (b.note || '')).toLowerCase().includes(st.q));
  const on = reading().filter(x => x.id.startsWith('device-') || all.some(b => b.id === x.id)).filter((x, i, l) => !x.id.startsWith('device-') || l.findIndex(y => y.id.startsWith('device-')) === i).slice(0, 3);
  box.innerHTML = `<section class="bkgo"><div><h3>${on.length ? 'Go on reading' : 'Read a book like a story'}</h3><p>One topic at a time: the main points light up, the pictures stay beside the words, and you tell it back at the end.</p></div>
      ${on.map(x => `<button type="button" class="bkon" data-on="${E(x.id.startsWith('device-') ? 'device' : x.id)}" style="--sp:${SPINE[x.subject] || SPINE.all}"><b data-noi18n>${E(x.title)}</b><small><span>Page</span> <span data-noi18n>${+x.on || 1} / ${+x.n}</span></small><i style="--w:${Math.round((+x.on || 1) / x.n * 100)}%"></i></button>`).join('')}
      <button type="button" class="btn ghost bkown">${ico('upload')} Read a PDF from this device</button></section><div class="bkpanels"></div><form class="bkfilter" role="search" aria-label="Find a book"><label>Country<select name="c">${countries.map(c => `<option value="${c}">${E(COUNTRY[c] || c)}</option>`).join('')}<option value="">Every country</option></select></label>
    <label>Kind<select name="k"><option value="">All kinds</option>${Object.entries(KIND).map(([k, v]) => `<option value="${k}">${E(v)}</option>`).join('')}</select></label>
    <label>Subject<select name="s"><option value="">All subjects</option>${subs.map(s => `<option value="${s}">${E(SUBJECT[s])}</option>`).join('')}</select></label>
    <label>Grade<select name="g"><option value="">All grades</option>${grades.map(g => `<option value="${g}">Grade ${g}</option>`).join('')}</select></label>
    <label class="bkq">Search<input name="q" type="search" placeholder="Title or word" autocomplete="off"></label></form><p class="bkcount" aria-live="polite"></p><div class="bklay"><nav class="bkrail" aria-label="Shelves"></nav><div class="bkall"></div></div>
    <p class="note">${ico('shield')} Links go to the Ministry of Education and other publishers. If a link does not open, search the title on the publisher's site.</p>`;
  const f = box.querySelector('form'); f.elements.c.value = countries.includes('ET') ? 'ET' : countries[0] || ''; st.c = f.elements.c.value;
  box.querySelectorAll('.bkon').forEach(b => { b.onclick = () => { location.hash = 'read/' + b.dataset.on; }; });
  box.querySelector('.bkown').onclick = async e => { const t = e.currentTarget; t.disabled = true; try { (await readerCode()).pick(); } catch (x) { ui.toast(ui.err(x), 'bad'); } t.disabled = false; };
  const wire = root => {
    root.querySelectorAll('.bkread').forEach(b => { b.onclick = () => { location.hash = 'read/' + b.closest('.bkrow').dataset.id; }; });
    root.querySelectorAll('.bklink').forEach(b => { b.onclick = async () => { await STEM.loadScript('assets/js/space/reader-link.js'); STEM.readerLink(all.find(x => x.id === b.closest('.bkrow').dataset.id), async () => { await load(); draw(); }); }; });
    root.querySelectorAll('.bkfile').forEach(b => b.onclick = async () => { const id = b.closest('.bkrow').dataset.id, bk = all.find(x => x.id === id); b.disabled = true;
      try { const url = await store().bookFileUrl(bk); window.open(url, '_blank', 'noopener'); } catch (e) { ui.toast(ui.err(e), 'bad'); } b.disabled = false; });
    root.querySelectorAll('.bkok,.bkno').forEach(b => b.onclick = async () => { const id = b.closest('.bkrow').dataset.id, yes = b.classList.contains('bkok');
      try { await store().reviewBook(id, yes, yes ? '' : (prompt('A short reason for the teacher (optional)') || '')); ui.toast(yes ? 'Approved' : 'Turned down'); await load(); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
    root.querySelectorAll('.bkback').forEach(b => b.onclick = async () => { try { await store().unshareBook(b.closest('.bkrow').dataset.id); ui.toast('Taken back'); await load(); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  };
  const draw = () => {
    const list = all.filter(b => b.status === 'approved' || !b.status).filter(fits).sort((a, b) => ORDER.indexOf(a.subject) - ORDER.indexOf(b.subject) || gradeNo(a.grade) - gradeNo(b.grade) || (a.position || 0) - (b.position || 0));
    box.querySelector('.bkcount').textContent = `${list.length} book${list.length === 1 ? '' : 's'} and guide${list.length === 1 ? '' : 's'}`;
    const shelves = Object.keys(KIND).map(k => [k, list.filter(b => b.kind === k)]).filter(x => x[1].length);
    box.querySelector('.bkall').innerHTML = shelves.map(([k, items]) => `<section class="bkshelf" id="shelf-${k}" data-shelf="${k}"><header><h3>${E(KIND[k])}</h3><span class="bkn">${items.length}</span><p>${E(SHELF[k] || '')}</p></header>` +
      (k === 'textbook' ? ORDER.filter(s2 => items.some(b => b.subject === s2)).map(s2 => { const g = items.filter(b => b.subject === s2); return `<div class="bksub" style="--sp:${SPINE[s2] || SPINE.all}"><h4><i></i>${E(SUBJECT[s2])} <small>${g.length}</small></h4><ul class="bkgrid plain">${g.map(card).join('')}</ul></div>`; }).join('')
        : `<ul class="bkgrid plain">${items.map(card).join('')}</ul>`) + '</section>').join('') || '<p class="empty">Nothing matches. Try another grade or subject.</p>';
    box.querySelector('.bkrail').innerHTML = shelves.length > 1 ? '<h3>Shelves</h3>' + shelves.map(([k, items]) => `<button type="button" data-go="${k}">${E(KIND[k])}<b>${items.length}</b></button>`).join('') : '';
    box.querySelector('.bklay').classList.toggle('one', shelves.length < 2);
    box.querySelectorAll('.bkrail button').forEach(b => b.onclick = () => { const t = box.querySelector('#shelf-' + b.dataset.go); if (t) t.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth', block: 'start' }); });
    const mine = u ? all.filter(b => shared(b) && b.added_by === u.id && b.status !== 'approved') : [], wait = u && u.role === 'admin' ? all.filter(b => b.status === 'pending' && b.added_by !== u.id) : [];
    box.querySelector('.bkpanels').innerHTML = (wait.length ? `<section class="bkpanel"><h3>Waiting for your review (${wait.length})</h3><ul class="bklist plain">${wait.map(card).join('')}</ul></section>` : '') +
      (mine.length ? `<section class="bkpanel"><h3>Your shared books</h3><ul class="bklist plain">${mine.map(card).join('')}</ul></section>` : '');
    wire(box); };
  f.onsubmit = e => e.preventDefault();
  f.oninput = () => { ['c', 'k', 's', 'g'].forEach(k => { st[k] = f.elements[k].value; }); st.q = f.elements.q.value.trim().toLowerCase(); draw(); };
  const open = el.querySelector('.bkopen');
  if (open) open.onclick = () => { const m = ui.modal(shareForm(ORDER)), sf = m.el.querySelector('form'), msg = sf.querySelector('.formmsg');
    sf.onsubmit = async e => { e.preventDefault(); msg.textContent = 'One moment…'; const fl = sf.elements.file.files[0] || null;
      try { await store().shareBook({ title: sf.elements.title.value, kind: sf.elements.kind.value, subject: sf.elements.subject.value, grade: sf.elements.grade.value, url: sf.elements.url.value, file: fl, note: sf.elements.note.value }, sf.elements.rights.checked);
        m.close(); ui.toast(u.role === 'admin' ? 'Published' : 'Thank you. The Askolar team will check it first.'); await load(); draw(); } catch (er) { msg.textContent = ui.err(er); } }; };
  draw(); } });
})();
