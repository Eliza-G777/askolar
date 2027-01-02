/* The library desk (#books/desk) and the two forms of the library page. Loaded by name from books.js, only for the people who use them.
   share(): a teacher or tutor offers a link or a PDF for review.
   pdf(): a Supademy admin gives one listed book its PDF, a link or a file, so it opens in the reader.
   open(): the desk. Which textbooks are ready, many links or files added at once, and a test of every link. English only: it is for the Supademy team.
   match() and lines() are pure, and tested by tests/tools/library_desk_test.mjs. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, kit = () => STEM.booksKit;
const WHOLE = 50 * 1024 * 1024, GRADES = ['7', '8', '9', '10', '11', '12'], LIB = 'assets/vendor/pdfjs-4.10.38/';
const mb = n => n < 1048576 ? Math.max(1, Math.round(n / 1024)) + ' KB' : (n / 1048576).toFixed(n < 10485760 ? 1 : 0) + ' MB';

/* ---------- Which book is it? Read from a label, a file name or the address ---------- */
const SUBJECTS = [['technical-drawing', /\btechnical ?drawing\b/], ['general-science', /\b(general|environmental|integrated) ?science\b/], ['ict', /\bict\b|\binfo(rmation)? ?(and )?(communications? ?)?tech(nology)?\b/],
  ['mathematics', /\bmath(s|ematics)?\b/], ['physics', /\bphy(s|sics)?\b/], ['chemistry', /\bchem(istry)?\b/], ['biology', /\bbio(logy)?\b/], ['english', /\benglish\b/]];   // English last: "Physics, English version" is a physics book
const MONTH = '(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*';
const clean = s => String(s || '').replace(/([a-z])([A-Z])/g, '$1 $2').replace(/[_+]/g, ' ').replace(/\bIT\b/, 'ICT').toLowerCase().replace(/([a-z])(\d)/g, '$1 $2').replace(/(\d)([a-z]{3,})/g, '$1 $2').replace(/\s+/g, ' ').trim();
const facts = raw => {
  const s = clean(raw).replace(/^\d{1,3}(\.\d+)*\s*[.)-]\s*(?=\D)/, ''), out = {}, sub = SUBJECTS.find(([, re]) => re.test(s)); if (sub) out.subject = sub[0];
  const range = /\bgrades?\W*(\d{1,2})\s*(?:-|–|to)\s*(\d{1,2})\b/.exec(s), one = /\b(\d{1,2})\s*th grade\b/.exec(s) || /\b(?:grade|gr|g|class)[ .:-]{0,3}(\d{1,2})\b/.exec(s) || /\b(\d{1,2})\s*th\b/.exec(s);
  if (range && +range[1] < +range[2] && +range[2] <= 12) out.grade = +range[1] + '-' + +range[2];
  else if (one && +one[1] >= 1 && +one[1] <= 12) out.grade = String(+one[1]);
  else {   // a number alone counts only when nothing else explains it, and there is just one
    const rest = s.replace(new RegExp(`\\b${MONTH}\\s*\\d{1,2}\\b`, 'g'), ' ').replace(new RegExp(`\\b\\d{1,2}\\s*${MONTH}\\b`, 'g'), ' ').replace(/\b(19|20)\d\d([ .\/-]\d{1,2}){0,2}\b/g, ' ').replace(/\b(unit|chapter|part|vol(ume)?|v|version|edition|copy)\W{0,2}\d+/g, ' ').replace(/\(\d+\)/g, ' ');
    const n = [...new Set((rest.match(/\b\d{1,2}\b/g) || []).map(Number).filter(x => x >= 7 && x <= 12))]; if (n.length === 1) out.grade = String(n[0]);
  }
  if (/\bteacher|\btg\b/.test(s)) out.kind = 'teacher_guide'; else if (/\b(exam|entrance|matric)/.test(s)) out.kind = 'exam'; else if (/\b(student|text ?book|\bst\b)/.test(s)) out.kind = 'textbook';
  if (/\b(unit|chapter)\W{0,2}\d+/.test(s)) out.part = true;
  return out;
};
// the words of an address: never its website ("learn-english.moe.gov.et" says nothing about the book), and never the codes of a file service
const words = url => { try {
  const u = new URL(url); if (/(^|\.)google(usercontent)?\.com$/.test(u.hostname)) return [];
  let p = u.pathname; try { p = decodeURIComponent(p); } catch (e) {}
  const l = p.split('/').filter(x => x && !/^(?=.*\d)[\w-]{20,}(\.pdf)?$/i.test(x) || /grade/i.test(x)).map(x => x.replace(/\.pdf$/i, '').replace(/-/g, ' ')); return l.length ? [l[l.length - 1], l.join(' ')] : [];
} catch (e) { return []; } };
/* { label, url, name } and the library's books → { id, why, part }. id is '' when it is not sure; why says what is missing. */
const match = ({ label = '', url = '', name = '' }, books) => {
  const f = {}; for (const t of [label, name.replace(/\.pdf$/i, ''), ...(url ? words(url) : [])]) { const g = facts(t); for (const k in g) if (f[k] === undefined) f[k] = g[k]; }
  const no = why => ({ id: '', why, part: !!f.part }), K = kit(); if (!f.subject) return no('No subject in the name.'); if (f.kind === 'exam') return no('It looks like an exam.');
  const kind = f.kind || 'textbook', listed = books.filter(b => !b.added_by && b.kind === kind && b.subject === f.subject), what = K.SUBJECT[f.subject];
  if (!f.grade && !(kind === 'teacher_guide' && listed.length === 1)) return no('No grade in the name.');
  const hit = f.grade ? listed.find(b => String(b.grade) === f.grade) : listed[0]; if (hit) return { id: hit.id, why: '', part: !!f.part };
  return no(kind === 'teacher_guide' && listed.length ? `The library has one place for the ${what} teacher guides, and it holds one PDF.` : `The library has no ${what} ${kind === 'textbook' ? 'textbook' : 'teacher guide'} for ${K.gradeName(f.grade)}.`);
};
/* Pasted text → [{ label, url }]. One link a line, with or without the name of the book; a row copied from a spreadsheet works too. The Ministry's
   addresses have spaces in them, so an address runs to its last ".pdf". */
const lines = text => {
  const out = [], seen = new Set();
  for (const line of String(text || '').split(/\r?\n/)) {
    const bits = line.trim().split(/(?:^|[\s,;|(<]+)(?=https?:\/\/)/i).filter(Boolean); let label = '';
    for (const bit of bits) {
      if (!/^https?:\/\//i.test(bit)) { label = bit; continue; }
      const cell = bit.split('\t'), m = /^(.*\.pdf(?:[?#]\S*)?)(.*)$/i.exec(cell[0]) || /^(\S+)(.*)$/.exec(cell[0]); let url = m[1].replace(/^http:/i, 'https:').replace(/[)>\],;]+$/, x => /\(.*\)$/.test(m[1]) ? x : '');
      try { url = new URL(url).href; } catch (e) {}
      const name = [label, m[2], ...cell.slice(1)].join(' ').replace(/\s+/g, ' ').replace(/^[\s:|,;)>–-]+|[\s:|,;(<–-]+$/g, ''); if (!seen.has(url)) { seen.add(url); out.push({ label: name, url }); } label = '';
    }
  }
  return out;
};

/* ---------- Checks before anything is saved ---------- */
let pdfjs; const lib = () => pdfjs = pdfjs || import(new URL(LIB + 'pdf.min.js', document.baseURI).href).then(L => { L.GlobalWorkerOptions.workerSrc = new URL(LIB + 'pdf.worker.min.js', document.baseURI).href; return L; }).catch(e => { pdfjs = null; throw e; });
// opens the PDF the way the reader will → { ok, note, warn } ; throws in plain words
async function checkFile(file) {
  if (file.size > WHOLE) throw new Error(`This PDF is ${mb(file.size)}. The largest is 50 MB. Make it smaller, or put it on a website and use its link.`);
  if (!/%PDF-/.test(await file.slice(0, 1024).text())) throw new Error('This file is not a PDF.');
  const L = await lib(); let doc;
  try { doc = await L.getDocument({ data: await file.arrayBuffer(), isEvalSupported: false, enableXfa: false, verbosity: 0 }).promise; }
  catch (e) { throw new Error(e && e.name === 'PasswordException' ? 'This PDF asks for a password. Save a copy without one.' : 'This PDF is damaged and does not open.'); }
  try {
    const n = doc.numPages, look = [...new Set([.2, .35, .5, .65, .8].map(x => Math.min(n, Math.max(1, Math.round(n * x)))))]; let read = 0;
    for (const p of look) { const t = await (await doc.getPage(p)).getTextContent(); if (t.items.reduce((a, i) => a + (i.str || '').trim().length, 0) > 60) read++; }
    const scan = !read && n > 1; return { note: `${n} page${n === 1 ? '' : 's'}, ${mb(file.size)}`, warn: scan ? 'It looks scanned: the pages are pictures, so the reader shows them as they are printed.' : '' };
  } finally { doc.destroy(); }
}
async function checkLink(url) {
  if (!/^https:\/\/\S+$/.test(url)) throw new Error('The link must start with https://'); if (url.length > 500) throw new Error('This link is too long (more than 500 letters).');
  const r = await store().testBookLink(url); if (!r.ok) throw new Error(r.error || 'The link does not open.');
  return r.untested ? { note: '', warn: 'Not tested: links can be tested only on the live site.' } : { note: `Opens, ${mb(r.size)}`, warn: r.whole ? 'This website sends only the whole file, so each part of the book is slow.' : '' };
}
const pool = async (list, n, f) => { const q = [...list]; await Promise.all(Array.from({ length: Math.min(n, q.length) }, async () => { while (q.length) await f(q.shift()); })); };

/* ---------- The two forms of the library page ---------- */
const shareForm = K => `<h3>Share a book</h3><p class="note">Share a link to a book, or a PDF you have the right to share. The Supademy team checks it before others can see it.</p>
  <form class="stackform bkshare"><label>Title<input name="title" required minlength="3" maxlength="200"></label>
  <div class="grid2"><label>Kind<select name="kind"><option value="textbook">Textbook</option><option value="teacher_guide">Teacher guide</option><option value="exam">National exam</option><option value="guide" selected>Guide or notes</option></select></label>
  <label>Subject<select name="subject">${K.ORDER.filter(s => s !== 'all').map(s => `<option value="${s}">${E(K.SUBJECT[s])}</option>`).join('')}</select></label>
  <label>Grade<select name="grade">${[7, 8, 9, 10, 11, 12].map(g => `<option>${g}</option>`).join('')}<option value="all">All grades</option></select></label></div>
  <label>Link <small class="muted">(starts with https://)</small><input name="url" type="url" maxlength="500" placeholder="https://"></label>
  <label>or a PDF file <small class="muted">(up to 20 MB)</small><input name="file" type="file" accept="application/pdf,.pdf"></label>
  <label>A short note <small class="muted">(optional)</small><input name="note" maxlength="300"></label>
  <label class="check"><input type="checkbox" name="rights"> I made this, or I am allowed to share it. It has no student names, marks or private information.</label>
  <div class="row"><button class="btn y">Send for review</button></div><p class="formmsg" aria-live="polite"></p></form>`;
// A PDF starts to go up as soon as it is chosen. Another choice, or closing the dialog without saving, takes it away again.
const upload = (input, msg, near, max) => { const o = { it: null }; input.addEventListener('change', () => { const f = input.files[0]; if (o.it) STEM.uploads.cancel(o.it.id); o.it = null; msg.textContent = '';
  if (!f || !/\.pdf$/i.test(f.name) || STEM.uploads.typeOf(f) !== 'application/pdf') return; if (f.size > max) { msg.textContent = `This file is ${mb(f.size)}. The largest is ${Math.round(max / 1048576)} MB.`; input.value = ''; return; }
  o.it = STEM.uploads.add(f, { bucket: 'library-files', kind: 'pdf', near }); }); return o; };
const share = done => {
  const K = kit(), m = ui.modal(shareForm(K)), sf = m.el.querySelector('form'), msg = sf.querySelector('.formmsg');
  const up = upload(sf.elements.file, msg, sf, 20 * 1048576);
  sf.onsubmit = async e => { e.preventDefault(); msg.textContent = 'One moment…'; const v = n => sf.elements[n].value;
    try { const sent = store().shareBook({ title: v('title'), kind: v('kind'), subject: v('subject'), grade: v('grade'), url: v('url'), file: up.it ? null : sf.elements.file.files[0] || null, upload: up.it, note: v('note') }, sf.elements.rights.checked);
      if (up.it) await Promise.race([sent, new Promise(r => setTimeout(r, 600))]); else await sent;
      m.close(); ui.toast(STEM.state.user.role === 'admin' ? 'Published' : 'Thank you. The Supademy team will check it first.'); await sent; await done(); } catch (er) { if (sf.isConnected) msg.textContent = ui.err(er); else ui.toast(ui.err(er), 'bad'); } };
};
const pdfForm = b => `<h3>The PDF of this book</h3><p class="lead" data-noi18n>${E(b.title)}</p><p class="note">Paste the address of the PDF itself, not of a page about it. Google Drive and Dropbox links work if anyone with the link can open the file. Supademy keeps only the address; the PDF stays where it is.</p>
  <form class="stackform bkpdf"><label>Link to the PDF <small class="muted">(starts with https://)</small><input name="url" type="url" maxlength="500" placeholder="https://" value="${E(b.read_url || '')}"></label>
  <label>or a PDF file <small class="muted">(up to 50 MB)</small><input name="file" type="file" accept="application/pdf,.pdf"></label>${b.file_path ? '<p class="note">This book has a PDF file now. A new link or file takes its place.</p>' : ''}
  <label class="check"><input type="checkbox" name="rights"> The publisher allows Supademy to show this book to students.</label>
  <div class="row"><button class="btn y">Save and open it</button>${b.read_url || b.file_path ? '<button type="button" class="btn ghost off">Take the PDF away</button>' : ''}</div><p class="formmsg" aria-live="polite"></p></form>`;
const pdf = (bk, changed, stay) => {
  const m = ui.modal(pdfForm(bk)), f = m.el.querySelector('form'), msg = f.querySelector('.formmsg'), off = f.querySelector('.off'), go = f.querySelector('.y'), had = bk.read_url || ''; if (stay) go.textContent = 'Save';
  // choosing a file means the file: the old link goes away with it
  f.elements.file.onchange = () => { if (f.elements.file.files[0] && f.elements.url.value.trim() === had) f.elements.url.value = ''; };
  f.onsubmit = async e => {
    e.preventDefault(); const url = f.elements.url.value.trim(), file = f.elements.file.files[0] || null;
    if (!url && !file) { msg.textContent = 'Paste the link or choose a PDF file first.'; return; } if (url && file) { msg.textContent = 'Give either a link or a PDF file, not both'; return; }
    if (!f.elements.rights.checked) { msg.textContent = 'Confirm that Supademy may show this PDF'; return; }
    go.disabled = true; msg.textContent = file ? 'Checking the PDF…' : 'Testing the link…';
    try { await (file ? checkFile(file) : checkLink(url)); msg.textContent = file ? 'Uploading…' : 'Saving…'; const sent = store().setBookPdf(bk.id, { url, file }, true); if (file) { msg.textContent = 'You can go on working. The PDF is saved by itself when it has arrived.'; } await sent; if (!f.isConnected) { ui.toast('Saved'); return; } m.close(); if (stay) { ui.toast('Saved'); await changed(); } else STEM.at.hash = 'read/' + bk.id; }
    catch (er) { msg.textContent = ui.err(er); } go.disabled = false;
  };
  if (off) off.onclick = async () => { off.disabled = true; try { await store().setBookPdf(bk.id, {}, false); m.close(); ui.toast('PDF taken away'); await changed(); } catch (er) { msg.textContent = ui.err(er); off.disabled = false; } };
};

/* ---------- The desk ---------- */
const CSS = `
.ld{display:grid;gap:44px}.ld h3{margin:0 0 4px;font-size:21px}.ld .ldsay{margin:0 0 16px;color:var(--mut);max-width:64ch}
.ldtop{display:flex;flex-wrap:wrap;align-items:end;justify-content:space-between;gap:6px 24px}.ldn{font-size:15px;color:var(--mut)}.ldn b{font-size:34px;line-height:1;color:var(--ink);font-variant-numeric:tabular-nums}
.ldgrid{width:calc(100% + 12px);border-collapse:separate;border-spacing:6px;margin:0 -6px}.ldgrid :is(th,td,tr){background:none;border:0}.ldgrid th{font-weight:600;color:var(--ink);text-align:start;font-size:15px;padding:0 8px 0 0}.ldgrid thead th{text-align:center;font-size:13.5px;color:var(--mut);padding:0 0 2px}.ldgrid td{padding:0;width:13%}
.ldc{display:flex;align-items:center;justify-content:center;gap:6px;width:100%;min-height:46px;padding:4px;border-radius:7px;font:inherit;font-size:14px;font-weight:600;cursor:pointer;color:var(--ink);background:none;border:1.5px dashed color-mix(in srgb,var(--sp) 55%,var(--line))}
.ldc .ico{width:18px;height:18px}.ldc:hover{background:color-mix(in srgb,var(--sp) 14%,transparent)}.ldc.on{border:0;color:#fff;background:color-mix(in srgb,var(--sp) 74%,#000)}.ldc.on:hover{background:color-mix(in srgb,var(--sp) 62%,#000)}.ldno{display:block;text-align:center;color:var(--mut)}
.ldadd{display:grid;grid-template-columns:minmax(0,3fr) minmax(0,2fr);gap:14px}.ldadd textarea{width:100%;min-height:148px;resize:vertical;padding:12px 14px;border:1px solid var(--line);border-radius:var(--r,12px);background:var(--panel);color:var(--ink);font:14px/1.7 ui-monospace,Consolas,monospace;white-space:pre;overflow:auto}
.lddrop{display:grid;place-content:center;justify-items:center;gap:6px;min-height:148px;padding:16px;text-align:center;border:1.5px dashed var(--line);border-radius:var(--r,12px);cursor:pointer;color:var(--mut)}.lddrop b{color:var(--ink)}.lddrop .ico{width:26px;height:26px;color:var(--ac)}.lddrop.over,.lddrop:hover,.lddrop:focus-within{border-color:var(--ac);background:color-mix(in srgb,var(--tint) 8%,transparent)}.lddrop input{position:absolute;opacity:0;width:1px;height:1px}
.ldrows,.ldlist{list-style:none;margin:16px 0 0;padding:0;border-top:1px solid var(--line)}.ldrow{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,300px) minmax(0,230px) 40px;gap:4px 16px;align-items:center;padding:12px 0;border-bottom:1px solid var(--line)}
.ldrow b,.ldrow small{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.ldrow small,.ldlist small{color:var(--mut);font-size:13px}.ldrow select{width:100%;min-width:0}.ldrow p{margin:4px 0 0;font-size:13px;color:var(--mut);line-height:1.4}
.ldst{font-size:14px;line-height:1.4}.ldst.ok{color:light-dark(#046a49,#6fd6a8)}.ldst.warn{color:light-dark(#8a5200,#f2c14e)}.ldst.bad{color:light-dark(#b42318,#ff9d92)}
.ldx{display:grid;place-items:center;width:40px;height:40px;border:0;border-radius:9px;background:none;color:var(--mut);font-size:22px;cursor:pointer}.ldx:hover{background:var(--soft);color:var(--ink)}
.ldsave{display:grid;gap:12px;margin-top:18px}.ldsave .row{align-items:center}
.ldbar{display:flex;flex-wrap:wrap;gap:12px;align-items:end;margin-top:12px}.ldbar label{display:grid;gap:4px;font-size:14px}.ldbar input,.ldbar select{min-height:42px}
.ldlist li{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,260px) auto;gap:4px 16px;align-items:center;padding:11px 0 11px 14px;border-bottom:1px solid var(--line);box-shadow:inset 4px 0 0 var(--sp)}.ldlist b{display:block;font-weight:600}.ldlist .row{gap:8px;flex-wrap:nowrap}
.ldwarn{padding:14px 16px;border:1px solid var(--line);border-inline-start:4px solid #d08a1b;border-radius:8px;margin:0}
@media(max-width:820px){.ldadd{grid-template-columns:minmax(0,1fr)}.ldrow{grid-template-columns:minmax(0,1fr) 40px}.ldrow>*:nth-child(2),.ldrow>*:nth-child(3){grid-column:1/-1}.ldrow>.ldx{grid-column:2;grid-row:1}.ldlist li{grid-template-columns:minmax(0,1fr)}
  .ldgrid,.ldgrid tbody{display:block;margin:0;width:100%}.ldgrid thead{display:none}.ldgrid tr{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:6px;margin-bottom:14px}.ldgrid tbody th{grid-column:1/-1}.ldgrid td{width:auto}.ldc,.ldno{flex-direction:column;gap:0;font-size:12.5px;min-height:52px}.ldc::before,.ldno::before{content:attr(data-g);display:block;font-weight:500;font-size:12.5px}.ldc .ico{width:16px;height:16px}}
`;
const HEAD = 'Give a book its PDF here, and it opens in the reader. A link is best: the PDF stays with its publisher.';
async function open(el) {
  const u = STEM.state.user, K = kit();
  if (!u || u.role !== 'admin') { el.innerHTML = ui.band('Library desk', 'This page is for the Supademy team.') + `<div class="band"><div class="wrap"><a class="btn" href="${u ? '#books' : '#login'}">${u ? 'Books and exams' : 'Log in'}</a></div></div>`; return; }
  if (!document.getElementById('ldCss')) { const s = document.createElement('style'); s.id = 'ldCss'; s.textContent = CSS; document.head.appendChild(s); }
  el.innerHTML = ui.band('Library desk', HEAD, 'var(--ac)', '<a class="btn ghost" href="#books">Books and exams</a>') + `<div class="band"><div class="wrap ld">${ui.loading}</div></div>`;
  const box = el.querySelector('.ld'), $ = s => box.querySelector(s), tests = new Map(); let all = [], rows = [], saving = false;
  const load = async () => { all = (await store().listBooks()).filter(b => !b.added_by); }; await load(); if (!box.isConnected) return;
  const hasPdf = K.inReader, byId = id => all.find(b => b.id === id), first = b => all.find(x => x.kind === b.kind && x.subject === b.subject && x.grade === b.grade) === b;
  const state = b => b.file_path ? 'PDF file on Supademy' : b.read_url ? 'Link: ' + host(b.read_url) : hasPdf(b) ? 'Link: ' + host(b.url) : 'No PDF yet';
  const host = x => { try { return new URL(x).hostname; } catch (e) { return x; } };
  const options = '<option value="">Choose the book…</option>' + Object.entries(K.KIND).map(([k, v]) => { const l = all.filter(b => b.kind === k); return l.length ? `<optgroup label="${E(v)}">${l.map(b => `<option value="${E(b.id)}">${E(b.title.replace(/: student textbook/, ''))}</option>`).join('')}</optgroup>` : ''; }).join('');
  box.innerHTML = `${all.length && all[0].read_url === undefined ? '<p class="ldwarn">The library in the database cannot keep PDFs yet, or it could not be read just now. Apply the newest database migrations, then open this page again.</p>' : ''}
    <section aria-labelledby="ldA"><div class="ldtop"><div><h3 id="ldA">Textbooks</h3><p class="ldsay">A filled book opens in the reader. Press an empty one to add its PDF.</p></div><p class="ldn" aria-live="polite"></p></div><div class="ldt"></div></section>
    <section aria-labelledby="ldB"><h3 id="ldB">Add many at once</h3><p class="ldsay">Paste links, one on each line, or choose PDF files. The desk finds the book from the name; you can change it before you save.</p>
      <div class="ldadd"><div><textarea aria-label="Links, one on each line" spellcheck="false" placeholder="Physics grade 9  https://…/physics-9.pdf&#10;https://…/Chemistry Grade 10.pdf"></textarea></div>
      <label class="lddrop"><input type="file" multiple accept="application/pdf,.pdf">${ico('upload')}<b>Choose PDF files</b><span>or drop them here, up to 50 MB each</span></label></div>
      <div class="row" style="margin-top:12px"><button type="button" class="btn ldfind">Find the books</button></div><ul class="ldrows" hidden></ul>
      <div class="ldsave" hidden><label class="check"><input type="checkbox"> The publishers allow Supademy to show these books to students.</label><div class="row"><button type="button" class="btn y"></button><button type="button" class="btn ghost ldclear">Clear the list</button></div><p class="formmsg" aria-live="polite"></p></div></section>
    <section aria-labelledby="ldC"><h3 id="ldC">Every book</h3><p class="ldsay">A publisher can move or remove a file. Test the links from time to time.</p>
      <div class="ldbar"><label>Show<select><option value="on">Books with a PDF</option><option value="off">Books without a PDF</option><option value="">The whole library</option></select></label><label>Search<input type="search" placeholder="Title" autocomplete="off"></label><button type="button" class="btn ldtest">Test every link</button><span class="ldst ldsum" aria-live="polite"></span></div><ul class="ldlist"></ul></section>`;

  /* the table of textbooks */
  const drawTable = () => {
    const books = all.filter(b => b.kind === 'textbook' && GRADES.includes(String(b.grade)) && b.subject !== 'all'), at = (s, g) => { const l = books.filter(b => b.subject === s && String(b.grade) === g); return l.find(hasPdf) || l[0]; };
    const subs = K.ORDER.filter(s => books.some(b => b.subject === s)), cells = subs.flatMap(s => GRADES.map(g => at(s, g))).filter(Boolean);
    $('.ldn').innerHTML = `<b>${cells.filter(hasPdf).length}</b> of ${cells.length} ready`;
    $('.ldt').innerHTML = `<table class="ldgrid"><thead><tr><th><span class="sr">Subject</span></th>${GRADES.map(g => `<th scope="col">Grade ${g}</th>`).join('')}</tr></thead><tbody>${subs.map(s => `<tr style="--sp:${K.SPINE[s]}"><th scope="row">${E(K.SUBJECT[s])}</th>${GRADES.map(g => { const b = at(s, g), on = b && hasPdf(b);
      return `<td>${b ? `<button type="button" class="ldc${on ? ' on' : ''}" data-id="${E(b.id)}" data-g="${g}" aria-label="${E(`${K.SUBJECT[s]}, Grade ${g}: ${on ? 'ready. Change the PDF' : 'add the PDF'}`)}">${on ? ico('check') : 'Add'}</button>` : `<span class="ldno" data-g="${g}" title="Not in the library">–</span>`}</td>`; }).join('')}</tr>`).join('')}</tbody></table>`;
    box.querySelectorAll('.ldc').forEach(c => { c.onclick = () => pdf(byId(c.dataset.id), again, true); });
  };

  /* many at once */
  const twice = r => r.id && rows.some(x => x !== r && !x.saved && x.id === r.id), fit = r => r.id && r.ok && !r.saved && !twice(r);
  const drawRow = r => {
    const st = r.el.querySelector('.ldst'), p = r.el.querySelector('p'), b = byId(r.id);
    st.className = 'ldst ' + (r.bad ? 'bad' : r.saved || (r.ok && !r.ok.warn) ? 'ok' : r.ok ? 'warn' : ''); st.textContent = r.bad || (r.saved ? 'Saved' : r.busy || (r.ok ? [r.ok.note, r.ok.warn].filter(Boolean).join('. ') : 'Waiting…'));
    p.textContent = r.saved ? '' : !r.id ? r.why : twice(r) ? 'Two rows are for this book. Change one or remove it.' : [r.part ? 'The name says it is one unit or chapter, not the whole book.' : '', b && hasPdf(b) ? 'Takes the place of the PDF this book has now.' : ''].filter(Boolean).join(' ');
    r.el.querySelector('select').disabled = !!r.saved || saving; r.el.querySelector('.ldx').disabled = saving;
  };
  const drawRows = () => {
    rows.forEach(drawRow); $('.ldrows').hidden = $('.ldsave').hidden = !rows.length; const n = rows.filter(fit).length, y = $('.ldsave .y');
    if (!saving) { y.textContent = n ? `Save ${n} book${n === 1 ? '' : 's'}` : rows.every(r => r.saved) ? 'All saved' : 'Nothing to save yet'; y.disabled = !n; }
  };
  const test = async r => {
    r.bad = ''; r.ok = null; r.busy = r.file ? 'Checking the PDF…' : 'Testing the link…'; drawRows();
    try { r.ok = await (r.file ? checkFile(r.file) : checkLink(r.url)); } catch (e) { r.bad = ui.err(e); } r.busy = ''; drawRows();
    if (r.ok && r.file && !r.gone) r.up = STEM.uploads.add(r.file, { bucket: 'library-files', kind: 'pdf', near: el });   // it goes up while the next ones are checked
  };
  const add = list => {
    const fresh = list.filter(x => !rows.some(r => !r.saved && (x.url ? r.url === x.url : r.file && r.file.name === x.file.name && r.file.size === x.file.size))).map(x => { const m = match({ label: x.label, url: x.url, name: x.file ? x.file.name : '' }, all); return { ...x, id: m.id, why: m.id ? '' : m.why + ' Choose the book.', part: m.part }; });
    for (const r of fresh) {
      r.el = document.createElement('li'); r.el.className = 'ldrow'; const name = r.file ? r.file.name : r.label || (words(r.url)[0] || host(r.url));
      r.el.innerHTML = `<div><b title="${E(name)}">${E(name)}</b><small title="${E(r.url || '')}">${r.file ? 'PDF file' : E(r.url.replace(/^https:\/\//, ''))}</small></div><div><select aria-label="${E('The book for ' + name)}">${options}</select><p></p></div><span class="ldst" role="status"></span><button type="button" class="ldx" aria-label="${E('Remove ' + name)}">×</button>`;
      const s = r.el.querySelector('select'); s.value = r.id; s.onchange = () => { r.id = s.value; r.why = r.id ? '' : 'Choose the book.'; drawRows(); }; r.el.querySelector('.ldx').onclick = () => { r.gone = true; if (r.up && !r.saved) STEM.uploads.cancel(r.up.id); rows = rows.filter(x => x !== r); r.el.remove(); drawRows(); };
      rows.push(r); $('.ldrows').appendChild(r.el);
    }
    drawRows(); pool(fresh.filter(r => r.url), 4, test); pool(fresh.filter(r => r.file), 1, test); return fresh.length;   // files one at a time: a whole book is held in memory
  };
  const area = $('textarea'), drop = $('.lddrop'), pick = drop.querySelector('input'), say = $('.ldsave .formmsg');
  $('.ldfind').onclick = () => { const l = lines(area.value); if (!l.length) { ui.toast(area.value.trim() ? 'No links in the text. A link starts with https://' : 'Paste one or more links first', 'bad'); area.focus(); return; } say.textContent = ''; add(l); area.value = ''; };
  const take = l => { const f = [...l]; if (f.length) { say.textContent = ''; add(f.map(file => ({ file, label: '' }))); } };
  pick.onchange = () => { take(pick.files); pick.value = ''; };
  drop.ondragover = e => { e.preventDefault(); drop.classList.add('over'); }; drop.ondragleave = () => drop.classList.remove('over'); drop.ondrop = e => { e.preventDefault(); drop.classList.remove('over'); take(e.dataTransfer.files); };
  $('.ldclear').onclick = () => { if (saving) return; rows.forEach(r => { r.gone = true; if (r.up && !r.saved) STEM.uploads.cancel(r.up.id); }); rows = []; $('.ldrows').textContent = ''; say.textContent = ''; drawRows(); };
  const stayHere = e => { e.preventDefault(); };
  $('.ldsave .y').onclick = async () => {
    if (saving) return; if (!$('.ldsave input').checked) { say.textContent = 'Confirm that Supademy may show these books'; $('.ldsave input').focus(); return; }
    const list = rows.filter(fit), y = $('.ldsave .y'); let done = 0, lost = 0; saving = true; y.disabled = true; say.textContent = ''; addEventListener('beforeunload', stayHere);
    for (const r of list) {
      y.textContent = `Saving ${done + lost + 1} of ${list.length}…`; r.busy = r.file ? 'Uploading…' : 'Saving…'; const ok = r.ok; r.ok = null; drawRow(r);
      try { await store().setBookPdf(r.id, { url: r.url || '', file: r.up ? null : r.file || null, upload: r.up }, true); r.ok = ok; r.saved = true; r.file = r.file && { name: r.file.name, size: r.file.size }; done++; } catch (e) { r.bad = ui.err(e); lost++; }
      r.busy = ''; drawRow(r);
    }
    removeEventListener('beforeunload', stayHere); saving = false; $('.ldsave input').checked = false; await again(); say.textContent = `${done} saved${lost ? `, ${lost} not saved. The reason is beside each one.` : '. They open in the reader now.'}`;
  };

  /* every book, and the test of the links */
  const bar = $('.ldbar'), show = bar.querySelector('select'), find = bar.querySelector('input'), sum = $('.ldsum'), linkOf = b => b.file_path ? '' : b.read_url || (hasPdf(b) ? b.url : '');
  const drawList = () => {
    const q = find.value.trim().toLowerCase(), l = all.filter(b => (!show.value || (show.value === 'on' ? hasPdf(b) : !hasPdf(b) && ['textbook', 'teacher_guide'].includes(b.kind) && b.subject !== 'all' && first(b))) && (!q || b.title.toLowerCase().includes(q)));
    $('.ldlist').innerHTML = l.map(b => { const t = tests.get(b.id); return `<li data-id="${E(b.id)}" style="--sp:${K.SPINE[b.subject] || K.SPINE.all}"><div><b>${E(b.title)}</b><small>${E(state(b))}</small></div><span class="ldst ${t ? t.c : ''}">${t ? E(t.t) : ''}</span><div class="row">${hasPdf(b) ? `<a class="btn sm" href="#read/${E(b.id)}">Read here</a>` : ''}<button type="button" class="btn ghost sm ldset">${hasPdf(b) ? 'Change' : 'Add the PDF'}</button></div></li>`; }).join('') || '<li><p class="empty">Nothing here.</p></li>';
    box.querySelectorAll('.ldset').forEach(x => { x.onclick = () => { const id = x.closest('li').dataset.id; pdf(byId(id), () => { tests.delete(id); return again(); }, true); }; });
  };
  show.onchange = drawList; find.oninput = drawList;
  $('.ldtest').onclick = async e => {
    const btn = e.currentTarget, l = all.filter(linkOf); let bad = 0, untested = 0, n = 0; btn.disabled = true; show.value = 'on'; find.value = '';
    await pool(l, 4, async b => { tests.set(b.id, { c: '', t: 'Testing…' }); drawList(); try { const r = await checkLink(linkOf(b)); if (!r.note) untested++; tests.set(b.id, { c: r.warn ? 'warn' : 'ok', t: [r.note, r.warn].filter(Boolean).join('. ') }); } catch (x) { bad++; tests.set(b.id, { c: 'bad', t: ui.err(x) }); } n++; sum.className = 'ldst ldsum'; sum.textContent = `${n} of ${l.length} tested`; drawList(); });
    sum.className = 'ldst ldsum ' + (bad ? 'bad' : untested ? 'warn' : 'ok'); sum.textContent = untested ? 'Links can be tested only on the live site.' : bad ? `${bad} of ${l.length} did not open` : `All ${l.length} open`; btn.disabled = false;
  };
  const again = async () => { await load(); if (!box.isConnected) return; drawTable(); drawRows(); drawList(); };
  drawTable(); drawList();
}
STEM.libraryDesk = { open, pdf, share, match, lines };
})();
