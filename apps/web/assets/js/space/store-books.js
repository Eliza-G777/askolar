/* The book library in the data layer. The list lives in the library_books table; teachers and tutors can share a link or a PDF, which a Supademy
   admin approves before anyone else sees it (migration 20261231130000). The same rules run in demo mode, so the two behave alike.
   LIVE: reads the table; if the table is not there yet or the network fails, it uses the list built into the site (library-data.js).
   DEMO: the built-in list plus what was shared in this browser (PDFs are kept in this browser's IndexedDB). */
(() => {
const builtin = () => (STEM.BOOKS || []).map(b => ({ ...b, status: 'approved' }));
const SHARE_ROLES = ['teacher', 'educator', 'tutor', 'admin'], KINDS = ['textbook', 'teacher_guide', 'exam', 'guide'], MAX = 20 * 1024 * 1024, WHOLE = 50 * 1024 * 1024;
// the PDF a Supademy admin gives a listed book, a link or a file, so it opens in the reader (migration 20270123120000)
const bookPdf = ({ url, file, upload }, rights) => { file = file || asFile(upload); const v = String(url || '').trim(); if ((v || file) && rights !== true) throw new Error('Confirm that Supademy may show this PDF'); if (v && file) throw new Error('Give either a link or a PDF file, not both');
  if (v && (!/^https:\/\/\S+$/.test(v) || v.length > 500)) throw new Error('The link must start with https://'); if (file && !/\.pdf$/i.test(file.name || '')) throw new Error('The file must be a PDF'); if (file && file.size > WHOLE) throw new Error('The PDF must be 50 MB or smaller'); return v; };
const need = e => { const m = String((e && e.message) || e); return /library_set_pdf|library_submit|library_review|library_unshare|schema cache|PGRST202|library-files|Bucket not found/i.test(m) ? new Error('This part of the library needs the latest database update. Ask the site admin to run the newest migrations.') : e; };
// A PDF goes up by itself (STEM.uploads). f.upload: one that is on its way already, since the moment it was chosen; f.file: one that starts now.
// What follows once it is there is done by these two jobs, also after a reload. Each may be asked twice, if its answer got lost.
const asFile = it => it && { type: it.mime, name: it.path, size: it.size };
const put = (f, job) => { const it = f.upload || STEM.uploads.add(f.file, { bucket: 'library-files', kind: 'pdf', label: job.title || f.file.name }); return STEM.uploads.after(it.id, job); };
STEM.uploads.when('book-share', (it, a) => STEM.store._bookShared(it.path, a));
STEM.uploads.when('book-pdf', (it, a) => STEM.store._bookPdf(a.id, '', it.path, true));
// checks shared by both modes (the database repeats them)
const check = (f, role, rights) => {
  if (!SHARE_ROLES.includes(role)) throw new Error('Only teachers and tutors can share a book');
  if (rights !== true) throw new Error('Confirm that you may share this book');
  const title = String(f.title || '').trim(); if (title.length < 3 || title.length > 200) throw new Error('Give the book a title (3 to 200 letters)');
  if (!KINDS.includes(f.kind)) throw new Error('Choose what kind of book it is');
  if (!/^[a-z-]{2,30}$/.test(f.subject || '')) throw new Error('Choose a subject');
  const grade = String(f.grade || '').trim(); if (!grade || grade.length > 12) throw new Error('Choose a grade');
  const url = String(f.url || '').trim(), file = f.file || asFile(f.upload);
  if (!!url === !!file) throw new Error('Give either a link or a PDF file, not both');
  if (url && (!/^https:\/\/\S+$/.test(url) || url.length > 500)) throw new Error('The link must start with https://');
  if (file && (file.type !== 'application/pdf' || !/\.pdf$/i.test(file.name || ''))) throw new Error('The file must be a PDF');
  if (file && file.size > MAX) throw new Error('The PDF must be 20 MB or smaller');
  return { title, grade, url, file, note: String(f.note || '').trim().slice(0, 300) };
};
// demo: PDFs live in IndexedDB, where space/uploads.js puts them, under the path the book keeps
const idb = () => new Promise((res, rej) => { const r = indexedDB.open('askolarStudio', 1); r.onupgradeneeded = () => r.result.createObjectStore('blobs'); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
const idbDo = async (mode, f) => { const d = await idb(); return new Promise((res, rej) => { const t = d.transaction('blobs', mode), st = t.objectStore('blobs'), q = f(st); t.oncomplete = () => res(q && q.result); t.onerror = () => rej(t.error); }); };

const live = s => ({
  async listBooks() { try { const { sb, q } = s._space; const rows = await q(sb().from('library_books').select('*').order('position')); return rows && rows.length ? rows : builtin(); } catch (e) { return builtin(); } },
  canShare: () => SHARE_ROLES.includes((s._space.me() || {}).role),
  async shareBook(f, rights) {
    const u = s._space.me(), v = check(f, u && u.role, rights), job = { title: v.title, kind: f.kind, subject: f.subject, grade: v.grade, url: v.url, note: v.note };
    try { return await (v.file ? put(f, { do: 'book-share', ...job }) : this._bookShared('', job)); } catch (e) { throw need(e); } },
  async _bookShared(path, a) { const { sb, rpc, q, me } = s._space;
    if (path) { const had = await q(sb().from('library_books').select('id').eq('added_by', me().id).eq('file_path', path).limit(1)); if (had && had[0]) return had[0].id; }
    return rpc('library_submit', { p_title: a.title, p_kind: a.kind, p_subject: a.subject, p_grade: a.grade, p_url: a.url || null, p_file_path: path, p_note: a.note, p_rights: true }); },
  async reviewBook(id, approve, note = '') { try { await s._space.rpc('library_review', { p_id: id, p_approve: !!approve, p_note: note }); } catch (e) { throw need(e); } },
  async unshareBook(id) { try { await s._space.rpc('library_unshare', { p_id: id }); } catch (e) { throw need(e); } },
  async setBookPdf(id, pdf, rights) { const v = bookPdf(pdf, rights); try { await (pdf.file || pdf.upload ? put(pdf, { do: 'book-pdf', id }) : this._bookPdf(id, v, '', rights === true)); } catch (e) { throw need(e); } },
  async _bookPdf(id, url, path, rights) { const old = await s._space.rpc('library_set_pdf', { p_id: id, p_url: url, p_file_path: path, p_rights: rights }); if (old && old !== path) await s._space.sb().storage.from('library-files').remove([old]).catch(() => {}); },
  // from the site's own server, so a link that passes also opens in the reader
  async testBookLink(url) { const { data } = await s._space.sb().auth.getSession(), r = await fetch('/api/book-check', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-brana-auth': 'Bearer ' + ((data.session || {}).access_token || '') }, body: JSON.stringify({ url }) }).catch(() => null), j = r && await r.json().catch(() => null);
    if (!j || !r.ok) throw new Error((j && j.error) || 'The link could not be tested. Try again in a minute.'); return j; },
  async bookFileUrl(b) { const r = await s._space.sb().storage.from('library-files').createSignedUrl(b.file_path, 3600); if (r.error) throw r.error; return r.data.signedUrl; }
});
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const { db, me, save, uid, nowISO } = s._space, shared = () => (db().library_shared = db().library_shared || []);
  return {
    async listBooks() { const u = me(); return [...builtin(), ...shared().filter(b => (b.published && b.status === 'approved') || (u && (b.added_by === u.id || u.role === 'admin')))].map(b => ({ ...b, read_url: '', ...((db().library_pdfs || {})[b.id] || {}) })); },
    async setBookPdf(id, pdf, rights) { const u = me(); if (!u || u.role !== 'admin') throw new Error('Only the Supademy team can set the PDF of a book'); const v = bookPdf(pdf, rights); if (!builtin().some(b => b.id === id)) throw new Error('That book is not in the library');
      return pdf.file || pdf.upload ? put(pdf, { do: 'book-pdf', id }) : this._bookPdf(id, v, ''); },
    async _bookPdf(id, url, path) { const all = db().library_pdfs = db().library_pdfs || {}, old = (all[id] || {}).file_path; if (old && old !== path) { try { await idbDo('readwrite', st => st.delete(old)); } catch (e) {} } all[id] = { read_url: url, file_path: path }; save(); },
    testBookLink: async () => ({ ok: true, untested: true }),   // no server here to ask with
    canShare: () => SHARE_ROLES.includes((me() || {}).role),
    async shareBook(f, rights) {
      const u = me(); const v = check(f, u && u.role, rights);
      if (shared().filter(b => b.added_by === u.id && b.created_day === nowISO().slice(0, 10)).length >= 10) throw new Error('You can share up to 10 books a day. Try again tomorrow');
      const job = { title: v.title, kind: f.kind, subject: f.subject, grade: v.grade, url: v.url, note: v.note }; return v.file ? put(f, { do: 'book-share', ...job }) : this._bookShared('', job); },
    async _bookShared(path, v) { const u = me(), had = path && shared().find(b => b.file_path === path); if (had) return had.id;
      const id = 'u-' + uid().replace(/-/g, ''), admin = u.role === 'admin';
      shared().push({ id, country: 'ET', kind: v.kind, subject: v.subject, grade: v.grade, title: v.title, lang: 'en', source: 'Shared by ' + String(u.full_name || u.username).split(' ')[0].slice(0, 40), url: v.url || null, how: path ? 'file' : 'portal',
        checked: '', note: v.note, position: 1000, published: admin, added_by: u.id, status: admin ? 'approved' : 'pending', file_path: path, review_note: '', created_day: nowISO().slice(0, 10) });
      save(); return id; },
    async reviewBook(id, approve, note = '') { const u = me(); if (!u || u.role !== 'admin') throw new Error('Only the Supademy team can review shared books'); const b = shared().find(x => x.id === id); if (!b) throw new Error('That shared book does not exist');
      b.published = !!approve; b.status = approve ? 'approved' : 'rejected'; b.review_note = String(note || '').slice(0, 300); save(); },
    async unshareBook(id) { const u = me(), l = shared(), i = l.findIndex(x => x.id === id && u && x.added_by === u.id); if (i < 0) throw new Error('That is not your book'); const b = l[i]; l.splice(i, 1); save(); if (b.file_path) { try { await idbDo('readwrite', st => st.delete(b.file_path)); } catch (e) {} } },
    async bookFileUrl(b) { const f = await idbDo('readonly', st => st.get(b.file_path)); if (!f) throw new Error('This PDF is no longer stored in this browser'); return URL.createObjectURL(f); }
  };
};
/* @end-demo-only */
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
