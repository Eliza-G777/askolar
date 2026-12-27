// The book reader without a browser: how a page becomes a story (reader-core.js), and what the book relay will and will not fetch
// (netlify/functions/book.mjs, netlify/lib/pdf-source.mjs), and who may test a link (book-check.mjs).   node tests/tools/book_reader_test.mjs
import dns from 'node:dns/promises';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };

/* ---------- The page ---------- */
globalThis.window = globalThis;
await import('../../apps/web/assets/js/space/reader-core.js');
const core = globalThis.STEM.readerCore;
const line = (str, x, base, { size = 12, font = 'body', w = str.length * size * .45 } = {}) => ({ str, x, base, w, h: size, font });
const lines = (list, x, base, o = {}) => list.map((t, i) => line(t, x, base + i * 15, o));
const page = (items, images = []) => core.analyse({ w: 595, h: 842, items, images });

let a = page([
  line('2.2 Friction', 72, 100, { size: 16, font: 'bold' }),
  ...lines(['When two surfaces rub together, a force called friction acts between', 'them. The soles of shoes, shown in Fig. 2.2, are cut with deep pat-', 'terns that grip the ground.'], 72, 125),
  ...lines(['Oil makes the friction between moving parts smaller. Therefore a', 'mechanic puts oil on the chain of a bicycle.'], 72, 185),
  line('Figure 2.2: The sole of a shoe.', 200, 420, { font: 'italic' }), line('17', 300, 815)
], [{ x: 180, y: 240, w: 230, h: 160 }, { x: 0, y: 0, w: 595, h: 842 }]);
check(a.steps.length === 2 && a.steps[0].head === '2.2 Friction', 'a heading belongs to the paragraph under it, and paragraphs are told apart');
check(a.steps[0].text.includes('deep patterns that grip'), 'a word broken across two lines is whole again');
check(!a.steps.some(s => s.text.includes('17')) && !a.steps.some(s => s.text.startsWith('Figure')), 'page numbers and captions are not read as part of the story');
check(a.figures.length === 1 && a.figures[0].key === 'figure 2.2' && a.figures[0].area.w === 230, 'the caption is tied to its picture, and the page background is not a picture');
check(a.steps[0].refs[0] === 'figure 2.2' && !a.steps[1].refs.length, 'the paragraph that says "Fig. 2.2" is tied to Figure 2.2');

a = page([...lines(['Left one is here and it is quite long', 'Left two is here and it is quite long', 'Left three is here and it is long too.'], 60, 200), ...lines(['Right one is here and it is quite long', 'Right two is here and it is quite long', 'Right three is here and it is long.'], 320, 200),
  line('A heading over both of the columns of this page', 60, 160, { size: 20, font: 'bold', w: 480 })]);
check(a.steps.length === 2 && a.steps[0].text.startsWith('Left one') && a.steps[0].text.includes('Left three') && a.steps[1].text.startsWith('Right one'), 'two columns are read one after the other, not across');

a = page([...lines(['The last paragraph of this page goes on for a while, and it', 'ends here.'], 72, 700), line('Grade 9 English Textbook', 72, 770, { font: 'bold' }), line('17', 480, 775, { size: 24 })]);
check(a.steps.length === 1 && a.steps[0].text.endsWith('ends here.'), 'the name of the book beside the page number is not read');

a = page([...['u', 'n', 'i', 't'].map((c, i) => line(c, 15, 60 + i * 12)), ...lines(['A paragraph beside a sideways tab, long enough to count as text.', 'It goes on for a second line.'], 72, 200)]);
check(a.steps.length === 1 && a.steps[0].text.startsWith('A paragraph'), 'a sideways tab ("u n i t") is left out');

a = page([...lines(['A picture that nobody mentions stands below this paragraph, which is', 'the one just before it on the page.'], 72, 120)], [{ x: 100, y: 170, w: 300, h: 180 }]);
check(a.steps[0].near && a.steps[0].near[0] === 0, 'a picture nobody names goes with the paragraph just before it');

a = page([line('F = m × a = 5 × 2 = 10 N', 200, 120), ...lines(['In this example the mass is five kilograms and the force is ten', 'newtons.'], 72, 142)]);
check(a.steps.length === 2 && a.steps[0].text.startsWith('F = m'), 'a formula and the sentence after it stay apart');

const seen = new Set(), top = t => core.analyse({ w: 595, h: 842, images: [], items: [line('u', 560, 52), line(t, 72, 60, { font: 'bold' }), ...lines(['A big city has a lot to offer, and people work hard to live', 'in it. They move there from everywhere.'], 72, 130)] }, seen);
top('1.2 Reading Skills'); a = top('Reading Skills');
check(a.steps.filter(s => s.words > 1).length === 1 && !a.steps.some(s => s.head) && top('1.3 Vocabulary').steps[0].head === '1.3 Vocabulary', 'the running title at the top of the next page does not cut the story');

a = page(['1.1 Listening Skills ................ 2', '1.2 Reading Skills .................. 4', '1.3 Vocabulary ....................... 8', '1.4 Grammar ......................... 12', '1.5 Speaking ........................ 15'].map((t, i) => line(t, 72, 120 + i * 18)));
check(a.contents === true, 'a contents page is known for what it is');
check(page([], [{ x: 0, y: 0, w: 595, h: 842 }]).scanned === true, 'a page that is only a photo is known for what it is');

const w = 200, h = 300, grey = new Uint8Array(w * h).fill(255), ink = (y0, y1, x1) => { for (let y = y0; y < y1; y += 8) for (let r = y; r < y + 4; r++) for (let x = 20; x < x1; x++) grey[r * w + x] = 20; };
ink(30, 78, 180); ink(110, 150, 120);
const b = core.bands(grey, w, h);
check(b.length === 2 && b[0].y < .11 && b[1].w < b[0].w && b[1].y > .33, 'on a photographed page the white gaps separate the paragraphs');

/* ---------- The main point, and telling it back ---------- */
const friction = ['When two surfaces rub together, a force called friction acts between them. Friction is the force that opposes the motion of one surface over another. Without friction we could not walk.', 'Rough surfaces produce more friction than smooth surfaces.', 'Oil makes the friction between moving parts smaller.'];
const keys = core.keyWords(friction);
check(keys[0].word === 'friction', 'the word a topic keeps using is its first key word');
const m = core.mainPoint(friction[0], keys);
check(m && /^(When two surfaces|Friction is the force)/.test(m.text), 'the sentence that defines the idea is the main point');
check(core.mainPoint('Then we went home. It was late. We ate dinner together at the table in the kitchen.', keys) === null, 'a paragraph with no main point gets no mark');
check(core.mainPoint('Discuss in groups what friction is called in your language and write the surfaces down.', keys) === null, 'an instruction is never a main point');
const g = core.blank('Friction is the force that opposes the motion of one surface over another.', keys);
check(g && g.before + g.word + g.after === 'Friction is the force that opposes the motion of one surface over another.' && g.before.length > 2, 'one key word is hidden, and the sentence is still whole');
check(core.isTask('Activity 2.1 Discuss in groups') && core.isTask('3. Write a short paragraph') && !core.isTask('Work is done when a force moves a body.') && !core.isTask('A force is a push or a pull.'), 'activities are set apart; "Work is done …" is not one');
check(!core.isTask('Look closely at Figure 2.1. The rope applies a force to the cart, and the cart moves.') && core.isTask('Look at Figure 2.1. Write what you see.') && core.isTask('Look at Figure 2.1 and discuss it with your partner.'), 'pointing at a picture is part of the story; asking for work is not');
check(['Examples', 'Example 2.1', 'Note', 'Column A', 'Examples · Positive'].every(core.minor) && !['Example of a letter', 'Notes from a small island', '1.4 Grammar'].some(core.minor), '"Examples" or "Note" does not start a new topic');
check(core.unreadable('F = m × a = 5 × 2') && !core.unreadable('The force on a body depends on its mass and its acceleration.'), 'a formula is shown as it is printed, a sentence is not');
check(core.sentences('Water boils at 99.5 degrees. Look at Fig. 2.1 again. Why?').length === 3, 'a decimal or "Fig." does not end a sentence');
const sims = [{ id: 'forces-motion', subject: 'physics', title: 'Forces and motion', blurb: 'Push a crate with friction' }, { id: 'heart', subject: 'biology', title: 'Inside the heart', blurb: 'Valves' }];
check((core.labFor(sims, 'physics', ['The force on a body and its motion.', 'A force changes motion. Friction is a force.']) || {}).id === 'forces-motion' && core.labFor(sims, 'physics', ['Light travels in straight lines.']) === null, 'a lab is offered only when the topic is about it');

/* ---------- The relay ---------- */
const { default: relay } = await import('../../netlify/functions/book.mjs'), { direct, tag, PART } = await import('../../netlify/lib/pdf-source.mjs');
check(direct('https://drive.google.com/file/d/1AbCdEfGhIjKlMn/view?usp=sharing') === 'https://drive.usercontent.google.com/download?id=1AbCdEfGhIjKlMn&export=download&confirm=t', 'a Google Drive share link becomes the address of the file');
check(direct('https://www.dropbox.com/s/abc/book.pdf?dl=0').endsWith('dl=1'), 'so does a Dropbox link');
process.env.SUPABASE_URL = 'https://abc.supabase.co'; process.env.SUPABASE_ANON_KEY = 'public-key';
let ip = '93.184.216.34'; dns.lookup = async () => [{ address: ip, family: 4 }];
const pdf = Buffer.alloc(PART * 2 + 1000, 7); pdf.write('%PDF-1.7', 0);
let row = { url: 'https://portal.example/', read_url: 'https://books.example/p9.pdf' }, asked = [], publisher;
const ranged = (u, i) => { const [, s, e] = /bytes=(\d+)-(\d+)/.exec(i.headers.Range), end = Math.min(+e, pdf.length - 1); return +s >= pdf.length ? new Response('', { status: 416 }) : new Response(pdf.subarray(+s, end + 1), { status: 206, headers: { 'content-range': `bytes ${s}-${end}/${pdf.length}` } }); };
globalThis.fetch = async (u, i = {}) => { asked.push(String(u)); return String(u).startsWith('https://abc.supabase.co') ? new Response(JSON.stringify(row ? [row] : [])) : publisher(String(u), i); };
const get = async (q, method = 'GET') => { asked = []; const r = await relay(new Request('https://askolar.example/api/book?' + q, { method })); return { status: r.status, h: r.headers, body: Buffer.from(await r.arrayBuffer()) }; };
const why = r => JSON.parse(r.body.toString()).error;

publisher = ranged;
let r = await get('id=p9&part=0&v=' + tag(row.read_url));
check(r.status === 200 && r.body.length === PART && r.h.get('x-book-size') === String(pdf.length), 'the first part comes with the whole size');
check(asked[0].includes('published=is.true') && asked[0].includes('id=eq.p9') && asked[1] === row.read_url, 'the address comes from the library, never from the request');
check(/max-age/.test(r.h.get('netlify-cdn-cache-control') || ''), 'a part may be kept by the network for a day');
const mine = { url: 'https://portal.example/', read_url: null, file_path: 'u1/a b.pdf' }, was = row; let sent = []; row = mine; publisher = (u, i) => { sent.push([u, i.headers]); return ranged(u, i); };
globalThis.fetch = async (u, i = {}) => { asked.push(String(u)); return String(u).includes('/rest/v1/') ? new Response(JSON.stringify(row ? [row] : [])) : publisher(String(u), i); };
r = await get('id=p9&part=1&v=' + tag(mine.file_path)); check(r.status === 200 && r.body.length === PART && sent[0][0] === 'https://abc.supabase.co/storage/v1/object/authenticated/library-files/u1/a%20b.pdf' && sent[0][1].Authorization === 'Bearer public-key' && /max-age/.test(r.h.get('netlify-cdn-cache-control') || ''), 'an uploaded book comes in parts too, read with the public key, so the row rules still decide');
sent = []; publisher = (u, i) => { sent.push([u, i.headers]); return u.includes('supabase') ? new Response('', { status: 302, headers: { location: 'https://cdn.example/x.pdf' } }) : ranged(u, i); }; await get('id=p9&part=0');
check(sent.length === 2 && sent[0][1].apikey && !sent[1][1].apikey && !sent[1][1].Authorization, 'the key never goes to another website');
row = was; sent = []; publisher = (u, i) => { sent.push([u, i.headers]); return ranged(u, i); }; await get('id=p9&part=0'); check(sent.length === 1 && !sent[0][1].apikey, 'a publisher never sees the key');
r = await get('id=p9&part=2&v=old'); check(r.status === 200 && r.body.length === 1000 && r.h.get('cache-control') === 'no-store', 'the last part is short, and an old tag is never kept');
check((await get('id=p9&part=9')).status === 416, 'there is no part after the last');
publisher = () => new Response(pdf, { headers: { 'content-length': String(pdf.length) } });
r = await get('id=p9&part=1'); check(r.status === 200 && r.body.length === PART && r.body.equals(pdf.subarray(PART, 2 * PART)), 'a publisher that only sends whole files still works');
publisher = () => new Response('<html>', { headers: { 'content-type': 'text/html' } });
r = await get('id=p9&part=0'); check(r.status === 415 && why(r).includes('not a PDF'), 'a link to a web page says so');
publisher = u => u.includes('p9') ? new Response('', { status: 302, headers: { location: 'https://cdn.example/real.pdf' } }) : ranged(u, { headers: { Range: `bytes=0-${PART - 1}` } });
r = await get('id=p9&part=0'); check(r.status === 200 && asked.at(-1) === 'https://cdn.example/real.pdf', 'a moved file is followed');
publisher = () => new Response('', { status: 302, headers: { location: 'http://169.254.169.254/latest' } });
r = await get('id=p9&part=0'); check(r.status === 422 && asked.length === 2, 'but never to an address inside a network');
publisher = ranged; ip = '10.0.0.5'; r = await get('id=p9&part=0'); check(r.status === 422 && asked.length === 1, 'nor to a name that points inside one'); ip = '93.184.216.34';
for (const bad of ['https://127.0.0.1/a.pdf', 'https://[::1]/a.pdf', 'https://localhost/a.pdf', 'https://books.example:8443/a.pdf', 'https://u:p@books.example/a.pdf']) { row = { read_url: bad }; r = await get('id=p9&part=0'); check(r.status === 422 && asked.length === 1, 'refused: ' + bad); }
row = { url: 'https://portal.example/', read_url: '' }; check((await get('id=p9&part=0')).status === 409, 'a book with no PDF says so');
row = { url: 'https://books.example/English%209.pdf' }; check((await get('id=p9&part=0')).status === 200, 'a library link straight to a PDF needs nothing more');
row = null; check((await get('id=p9&part=0')).status === 404, 'a book that is not published is not found');
for (const q of ['id=../x&part=0', 'id=p9&part=-1', 'id=p9&part=1e9', 'part=0']) { const x = await get(q); check(x.status === 400 && !asked.length, 'bad request, nothing asked: ' + q); }
check((await get('id=p9&part=0', 'POST')).status === 405, 'reading only');

/* ---------- The library desk's link test ---------- */
const { default: tester } = await import('../../netlify/functions/book-check.mjs'); process.env.SUPABASE_SERVICE_ROLE_KEY = 'secret-key';
let person = 'admin'; const plain = globalThis.fetch;
globalThis.fetch = async (u, i = {}) => { u = String(u); if (u.includes('/auth/v1/user')) return new Response(JSON.stringify({ id: 'u1' }), { status: person ? 200 : 401 }); if (u.includes('/profiles')) return new Response(JSON.stringify([{ role: person }])); return plain(u, i); };
const test = async (url, token = 'x') => { asked = []; const r = await tester(new Request('https://askolar.example/api/book-check', { method: 'POST', headers: token ? { 'x-brana-auth': 'Bearer ' + token } : {}, body: JSON.stringify({ url }) })); return { status: r.status, ...await r.json() }; };
const good = 'https://books.example/p9.pdf'; publisher = ranged;
r = await test(good); check(r.ok === true && r.size === pdf.length && r.whole === false, 'a good link passes, with its size');
publisher = () => new Response(pdf, { headers: { 'content-length': String(pdf.length) } }); check((await test(good)).whole === true, 'a website that only sends whole files is pointed out');
publisher = () => new Response('<html>', { headers: { 'content-type': 'text/html' } }); r = await test(good); check(r.status === 200 && r.ok === false && r.error.includes('not a PDF'), 'a web page does not pass, and says why');
publisher = () => { throw new Error('timeout'); }; r = await test(good); check(r.ok === false && r.error.includes('did not answer'), 'a website that does not answer is said to be so');
publisher = ranged; ip = '192.168.1.1'; r = await test(good); check(r.ok === false && !asked.length, 'an address inside a network is never asked'); ip = '93.184.216.34';
for (const bad of ['http://books.example/a.pdf', 'file:///etc/passwd', '', 'https://']) { r = await test(bad); check(r.ok === false && !asked.length, 'refused: ' + (bad || 'an empty link')); }
for (const [who, token, label] of [['teacher', 'x', 'a teacher'], ['student', 'x', 'a student'], ['', 'x', 'an ended login'], ['admin', '', 'a visitor']]) { person = who; r = await test(good, token); check(r.status === 403 && !asked.length, label + ' cannot test links'); }

console.log(failed ? `${failed} FAILED` : 'All book reader checks passed'); process.exit(failed ? 1 : 0);
