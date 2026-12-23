/* #books: textbooks, national exam information and free guides. Links to official sources; Askolar does not host the books. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store;
const COUNTRY = { ET: 'Ethiopia', ALL: 'Free, for any country' };
const KIND = { textbook: 'Textbooks', teacher_guide: 'Teacher guides', exam: 'National exam', framework: 'Curriculum', guide: 'Guides' };
const SUBJECT = { mathematics: 'Mathematics', physics: 'Physics', chemistry: 'Chemistry', biology: 'Biology', ict: 'Information technology', 'technical-drawing': 'Technical drawing', 'general-science': 'General science', english: 'English', all: 'Every subject' };
const ORDER = Object.keys(SUBJECT), gradeNo = g => parseInt(String(g), 10) || 99;
const card = b => `<li class="bkrow"><div class="bkmain"><b>${E(b.title)}</b><small>${E(b.source || '')}${b.note ? ' · ' + E(b.note) : ''}</small>
  <span class="bkchips"><em>${E(KIND[b.kind] || b.kind)}</em><em>${b.grade === 'all' ? 'All grades' : 'Grade ' + E(b.grade)}</em><em>${E(SUBJECT[b.subject] || b.subject)}</em><em>${E(COUNTRY[b.country] || b.country)}</em></span></div>
  <a class="btn y sm" href="${E(b.url)}" target="_blank" rel="noopener noreferrer">${E(b.how === 'file' ? 'Open the PDF' : 'Open the site')} ${ico('arrow')}</a></li>`;
STEM.pages.push({ name: 'books', match: r => r === 'books' ? {} : null, title: () => 'Books and exams', async render(el) {
  el.innerHTML = ui.band('Books and exams', 'Textbooks, national exam information and free guides, with STEM first. Askolar links to the official copies. It does not host the books, which belong to their publishers.', '#4f46e5') + `<div class="band"><div class="wrap"><div class="bkbox">${ui.loading}</div></div></div>`;
  let all = []; try { all = await store().listBooks(); } catch (e) { all = STEM.BOOKS || []; }
  const box = el.querySelector('.bkbox'), st = { c: 'ET', k: '', s: '', g: '', q: '' };
  const countries = [...new Set(all.map(b => b.country))].filter(c => c !== 'ALL'), subs = ORDER.filter(s => all.some(b => b.subject === s)), grades = [...new Set(all.map(b => b.grade))].filter(g => /^\d+$/.test(g)).sort((a, b) => a - b);
  const fits = b => (b.country === st.c || b.country === 'ALL' || !st.c) && (!st.k || b.kind === st.k) && (!st.s || b.subject === st.s || b.subject === 'all') &&
    (!st.g || b.grade === st.g || b.grade === 'all' || (/^\d+-\d+$/.test(b.grade) && +b.grade.split('-')[0] <= +st.g && +st.g <= +b.grade.split('-')[1])) && (!st.q || (b.title + ' ' + (b.note || '')).toLowerCase().includes(st.q));
  box.innerHTML = `<form class="bkfilter" role="search" aria-label="Find a book"><label>Country<select name="c">${countries.map(c => `<option value="${c}">${E(COUNTRY[c] || c)}</option>`).join('')}<option value="">Every country</option></select></label>
    <label>Kind<select name="k"><option value="">All kinds</option>${Object.entries(KIND).map(([k, v]) => `<option value="${k}">${E(v)}</option>`).join('')}</select></label>
    <label>Subject<select name="s"><option value="">All subjects</option>${subs.filter(s => s !== 'all').map(s => `<option value="${s}">${E(SUBJECT[s])}</option>`).join('')}</select></label>
    <label>Grade<select name="g"><option value="">All grades</option>${grades.map(g => `<option value="${g}">Grade ${g}</option>`).join('')}</select></label>
    <label class="bkq">Search<input name="q" type="search" placeholder="Title or word" autocomplete="off"></label></form><p class="bkcount" aria-live="polite"></p><ul class="bklist plain"></ul>
    <p class="note">${ico('shield')} Links go to the Ministry of Education and other publishers. If a link does not open, search the title on the publisher's site.</p>`;
  const f = box.querySelector('form'); f.elements.c.value = countries.includes('ET') ? 'ET' : countries[0] || ''; st.c = f.elements.c.value;
  const draw = () => { const list = all.filter(fits).sort((a, b) => ORDER.indexOf(a.subject) - ORDER.indexOf(b.subject) || gradeNo(a.grade) - gradeNo(b.grade) || (a.position || 0) - (b.position || 0));
    box.querySelector('.bkcount').textContent = `${list.length} book${list.length === 1 ? '' : 's'} and guide${list.length === 1 ? '' : 's'}`;
    box.querySelector('.bklist').innerHTML = list.map(card).join('') || '<li class="empty">Nothing matches. Try another grade or subject.</li>'; };
  f.onsubmit = e => e.preventDefault();
  f.oninput = () => { ['c', 'k', 's', 'g'].forEach(k => { st[k] = f.elements[k].value; }); st.q = f.elements.q.value.trim().toLowerCase(); draw(); };
  draw(); } });
})();
