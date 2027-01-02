// The library desk without a browser: which book a pasted link or a file name is for (assets/js/space/library-desk.js).
// node tests/tools/library_desk_test.mjs
import { readFileSync } from 'node:fs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
globalThis.window = globalThis;
globalThis.STEM = { ui: { E: String }, ico: () => '', booksKit: { SUBJECT: { mathematics: 'Mathematics', physics: 'Physics', chemistry: 'Chemistry', biology: 'Biology', ict: 'Information technology', 'technical-drawing': 'Technical drawing', 'general-science': 'General science', english: 'English' }, gradeName: g => 'Grade ' + g } };
await import('../../apps/web/assets/js/space/library-desk.js');
const { match, lines } = globalThis.STEM.libraryDesk, books = JSON.parse(readFileSync(new URL('../../tools/library/books.json', import.meta.url), 'utf8')), list = Array.isArray(books) ? books : books.books;
const file = name => match({ name }, list), link = (url, label = '') => match({ url, label }, list);

/* ---------- Names of files ---------- */
for (const [name, id] of [
  ['Physics Grade 9.pdf', 'et-physics-g9-student'], ['physics_g10_student_textbook.pdf', 'et-physics-g10-student'], ['Grade9Chemistry.pdf', 'et-chemistry-g9-student'], ['BIOLOGY-12.pdf', 'et-biology-g12-student'],
  ['Maths G 11 ST.pdf', 'et-mathematics-g11-student'], ['27.1. Mathematics Grade 10 Final_June 30.pdf', 'et-mathematics-g10-student'], ['12. Physics Grade 9.pdf', 'et-physics-g9-student'], ['IT grade 11.pdf', 'et-ict-g11-student'],
  ['Information and Communication Technology Gr.12.pdf', 'et-ict-g12-student'], ['Technical Drawing grade 9.pdf', 'et-technical-drawing-g9-student'], ['General Science 7.pdf', 'et-general-science-g7-student'], ['Physics 11th grade (1).pdf', 'et-physics-g11-student'],
  ['Physics Grade 9 English version.pdf', 'et-physics-g9-student'], ['chemistry 10 2023-09-12.pdf', 'et-chemistry-g10-student'], ['Biology 9 June 10.pdf', 'et-biology-g9-student']
]) { const m = file(name); check(m.id === id, `${name} → ${m.id || m.why}`); }
check(file('Physics Grade 9.pdf').id.startsWith('et-physics'), 'the Ministry’s book is chosen before another website’s copy of it');

/* ---------- Not sure is said, not guessed ---------- */
for (const [name, why] of [['Physics.pdf', 'No grade'], ['Grade 9.pdf', 'No subject'], ['scan0012.pdf', 'No subject'], ['Civics Grade 10.pdf', 'No subject'], ['Physics grade 7.pdf', 'no Physics textbook'], ['Physics entrance exam 2015 grade 12.pdf', 'exam'],
  ['Physics 9 and 10.pdf', 'No grade'], ['Physics Teacher Guide Grade 9.pdf', 'one place'], ['Physics unit 9.pdf', 'No grade']]) { const m = file(name); check(!m.id && m.why.includes(why), `${name} → no guess: ${m.id || m.why}`); }
check(file('Physics teacher guides grades 9 to 12.pdf').id === 'et-physics-teacher', 'one PDF of all the teacher guides goes to their one place');
const part = file('Physics Grade 9 Unit 3.pdf'); check(part.id === 'et-physics-g9-student' && part.part, 'one unit of a book is found, and said to be a part');

/* ---------- Links ---------- */
check(link('https://learn-english.moe.gov.et/storage/x/Physics%20Grade%2010.pdf').id === 'et-physics-g10-student', 'the name of the website is not read as the subject');
check(link('https://learn-english.moe.gov.et/storage/English%20Textbook/15.%20English%20Grade%209%20TextbookFinal_June%2030.pdf').id === 'et-english-g9-student', 'the Ministry’s own address is understood');
check(link('https://books.example/grade-12/chemistry/book.pdf').id === 'et-chemistry-g12-student', 'the folders of an address are read too');
check(!link('https://drive.google.com/file/d/1Physics9aBcDeFgHiJkLmN0pQ/view').id, 'the code in a Google Drive link is never read as a name');
check(link('https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUv/view', 'Biology grade 11').id === 'et-biology-g11-student', 'with a name beside it, it is found');
check(link('https://books.example/Physics%20Grade%209.pdf', 'Chemistry grade 10').id === 'et-chemistry-g10-student', 'the name typed beside a link counts more than its address');

/* ---------- Pasted text ---------- */
let l = lines('Physics grade 9: https://a.example/p9.pdf\n\nhttps://b.example/storage/15. English Grade 9 TextbookFinal_June 30.pdf\r\n  Chemistry 10 - http://c.example/c10.pdf  \nhttps://a.example/p9.pdf\njust words');
check(l.length === 3, `one row a link; empty lines, words and the same link again are left out (${l.length})`);
check(l[0].label === 'Physics grade 9' && l[0].url === 'https://a.example/p9.pdf', 'the name before a link is kept without its colon');
check(l[1].url === 'https://b.example/storage/15.%20English%20Grade%209%20TextbookFinal_June%2030.pdf', 'an address with spaces in it stays whole');
check(l[2].url === 'https://c.example/c10.pdf' && l[2].label === 'Chemistry 10', 'http becomes https, which the reader needs');
l = lines('Physics\t9\thttps://a.example/x.pdf\nhttps://a.example/y.pdf\tBiology\tGrade 10\nhttps://a.example/1.pdf https://a.example/2.pdf\nhttps://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUv/view?usp=sharing Maths grade 12');
check(l.length === 5 && match(l[0], list).id === 'et-physics-g9-student' && match(l[1], list).id === 'et-biology-g10-student', 'rows copied from a spreadsheet work, whichever column holds the link');
check(l[2].url.endsWith('1.pdf') && l[3].url.endsWith('2.pdf'), 'two links on one line are two rows');
check(l[4].url.endsWith('usp=sharing') && match(l[4], list).id === 'et-mathematics-g12-student', 'a name after a link works too');
check(lines('https://a.example/Framework (KG – Grade 12).pdf')[0].url === 'https://a.example/Framework%20(KG%20%E2%80%93%20Grade%2012).pdf', 'brackets and long dashes in an address are kept');
check(lines('(https://a.example/book)')[0].url === 'https://a.example/book', 'a bracket around a link is not part of it');

/* ---------- Saving on the live site (assets/js/space/store-books.js), with a pretend database ---------- */
const did = []; let fail = null, before = '';
const box = { upload: async p => { did.push('upload ' + p); return {}; }, remove: async l => { did.push('remove ' + l[0]); return {}; } };
Object.assign(STEM, { BOOKS: [], id: () => 'new', makeStore: () => ({ mode: 'live', _space: { me: () => ({ id: 'u1', role: 'admin' }), rpc: async (n, a) => { did.push([n, a.p_id, a.p_url, a.p_file_path, a.p_rights].join('|')); if (fail) throw fail; return before; }, sb: () => ({ storage: { from: () => box }, auth: { getSession: async () => ({ data: { session: { access_token: 'tok' } } }) } }) } }) });
// a stand-in for space/uploads.js, which has its own test: the file goes up, then the job that was named for it is done
const jobs = {}; STEM.uploads = { when: (n, f) => { jobs[n] = f; }, add: f => ({ id: 'up', path: 'u1/new.pdf', mime: 'application/pdf', size: f.size }), after: async (id, job) => { await box.upload('u1/new.pdf'); return jobs[job.do]({ path: 'u1/new.pdf' }, job); } };
await import('../../apps/web/assets/js/space/store-books.js');
const store = STEM.store = STEM.makeStore(), pdf = { name: 'a.pdf', size: 5 }, why = p => p.then(() => 'allowed', e => e.message), run = async (...a) => { did.length = 0; const r = await why(store.setBookPdf(...a)); return [r, ...did]; };
check(String(await run('b1', { url: ' https://a.example/x.pdf ' }, true)) === 'allowed,library_set_pdf|b1|https://a.example/x.pdf||true', 'a link is saved, and nothing is uploaded');
before = 'u2/old.pdf'; check(String(await run('b1', { file: pdf }, true)) === 'allowed,upload u1/new.pdf,library_set_pdf|b1||u1/new.pdf|true,remove u2/old.pdf', 'a file is uploaded first, then saved, and the file it replaces is removed');
fail = new Error('That book is not in the library'); check(String(await run('b1', { file: pdf }, true)) === 'That book is not in the library,upload u1/new.pdf,library_set_pdf|b1||u1/new.pdf|true', 'when saving fails the old file is kept; the new one waits in the tray for "Try again", and goes when it is cancelled');
fail = new Error('Could not find the function public.library_set_pdf in the schema cache'); check((await run('b1', { url: 'https://a.example/x.pdf' }, true))[0].includes('newest migrations'), 'a database without the newest migration says so');
fail = null; for (const [p, r, w] of [[{ url: 'https://a.example/x.pdf' }, false, 'Confirm'], [{ url: 'http://a.example/x.pdf' }, true, 'https'], [{ url: 'https://a.example/x.pdf', file: pdf }, true, 'not both'], [{ file: { name: 'a.docx', size: 5 } }, true, 'must be a PDF'], [{ file: { name: 'a.pdf', size: 51 * 1024 * 1024 } }, true, '50 MB']]) { const x = await run('b1', p, r); check(x.length === 1 && x[0].includes(w), 'refused before anything is sent: ' + x[0]); }
let asked; globalThis.fetch = async (u, i) => { asked = [u, i.headers['x-brana-auth'], i.body]; return new Response(JSON.stringify({ ok: true, size: 9 })); };
check((await store.testBookLink('https://a.example/x.pdf')).size === 9 && String(asked) === '/api/book-check,Bearer tok,{"url":"https://a.example/x.pdf"}', 'a link is tested by the site, with the admin’s login');
globalThis.fetch = async () => new Response('<html>', { status: 404 }); check((await why(store.testBookLink('https://a.example/x.pdf'))).includes('could not be tested'), 'when the test itself is down, the link is not called good or bad');

console.log(failed ? `${failed} FAILED` : 'All library desk checks passed'); process.exit(failed ? 1 : 0);
