/* The book library in the data layer. The list lives in the library_books table; teachers and tutors can share a link or a PDF, which an Askolar
   admin approves before anyone else sees it (migration 20261231130000). The same rules run in demo mode, so the two behave alike.
   LIVE: reads the table; if the table is not there yet or the network fails, it uses the list built into the site (library-data.js).
   DEMO: the built-in list plus what was shared in this browser (PDFs are kept in this browser's IndexedDB). */
(() => {
const builtin = () => (STEM.BOOKS || []).map(b => ({ ...b, status: 'approved' }));
const SHARE_ROLES = ['teacher', 'educator', 'tutor', 'admin'], KINDS = ['textbook', 'teacher_guide', 'exam', 'guide'], MAX = 20 * 1024 * 1024;
// the PDF address an Askolar admin gives a book, so it opens in the reader (migration 20270121120000)
const readerLink = (url, rights) => { const v = String(url || '').trim(); if (v && rights !== true) throw new Error('Confirm that Askolar may show this PDF'); if (v && (!/^https:\/\/\S+$/.test(v) || v.length > 500)) throw new Error('The link must start with https://'); return v; };
const need = e => { const m = String((e && e.message) || e); return /library_set_reader|library_submit|library_review|library_unshare|schema cache|PGRST202|library-files|Bucket not found/i.test(m) ? new Error('This part of the library needs the latest database update. Ask the site admin to run the newest migrations.') : e; };
// checks shared by both modes (the database repeats them)
const check = (f, role, rights) => {
  if (!SHARE_ROLES.includes(role)) throw new Error('Only teachers and tutors can share a book');
  if (rights !== true) throw new Error('Confirm that you may share this book');
  const title = String(f.title || '').trim(); if (title.length < 3 || title.length > 200) throw new Error('Give the book a title (3 to 200 letters)');
  if (!KINDS.includes(f.kind)) throw new Error('Choose what kind of book it is');
  if (!/^[a-z-]{2,30}$/.test(f.subject || '')) throw new Error('Choose a subject');
  const grade = String(f.grade || '').trim(); if (!grade || grade.length > 12) throw new Error('Choose a grade');
  const url = String(f.url || '').trim(), file = f.file || null;
  if (!!url === !!file) throw new Error('Give either a link or a PDF file, not both');
  if (url && (!/^https:\/\/\S+$/.test(url) || url.length > 500)) throw new Error('The link must start with https://');
  if (file && (file.type !== 'application/pdf' || !/\.pdf$/i.test(file.name || ''))) throw new Error('The file must be a PDF');
  if (file && file.size > MAX) throw new Error('The PDF must be 20 MB or smaller');
  return { title, grade, url, file, note: String(f.note || '').trim().slice(0, 300) };
};
// demo: PDFs live in IndexedDB
const idb = () => new Promise((res, rej) => { const r = indexedDB.open('askolarLibrary', 1); r.onupgradeneeded = () => r.result.createObjectStore('files'); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
const idbDo = async (mode, f) => { const d = await idb(); return new Promise((res, rej) => { const t = d.transaction('files', mode), st = t.objectStore('files'), q = f(st); t.oncomplete = () => res(q && q.result); t.onerror = () => rej(t.error); }); };

const live = s => ({
  async listBooks() { try { const { sb, q } = s._space; const rows = await q(sb().from('library_books').select('*').order('position')); return rows && rows.length ? rows : builtin(); } catch (e) { return builtin(); } },
  canShare: () => SHARE_ROLES.includes((s._space.me() || {}).role),
  async shareBook(f, rights) {
    const u = s._space.me(); const v = check(f, u && u.role, rights); const { sb, rpc } = s._space; let path = '';
    try {
      if (v.file) { path = `${u.id}/${STEM.id()}.pdf`; const up = await sb().storage.from('library-files').upload(path, v.file, { contentType: 'application/pdf' }); if (up.error) throw up.error; }
      return await rpc('library_submit', { p_title: v.title, p_kind: f.kind, p_subject: f.subject, p_grade: v.grade, p_url: v.url || null, p_file_path: path, p_note: v.note, p_rights: true });
    } catch (e) { if (path) { try { await sb().storage.from('library-files').remove([path]); } catch (x) {} } throw need(e); }
  },
  async reviewBook(id, approve, note = '') { try { await s._space.rpc('library_review', { p_id: id, p_approve: !!approve, p_note: note }); } catch (e) { throw need(e); } },
  async unshareBook(id) { try { await s._space.rpc('library_unshare', { p_id: id }); } catch (e) { throw need(e); } },
  async setBookReader(id, url, rights) { const v = readerLink(url, rights); try { await s._space.rpc('library_set_reader', { p_id: id, p_url: v, p_rights: rights === true }); } catch (e) { throw need(e); } },
  async bookFileUrl(b) { const r = await s._space.sb().storage.from('library-files').createSignedUrl(b.file_path, 3600); if (r.error) throw r.error; return r.data.signedUrl; }
});
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const { db, me, save, uid, nowISO } = s._space, shared = () => (db().library_shared = db().library_shared || []);
  return {
    async listBooks() { const u = me(); return [...builtin(), ...shared().filter(b => (b.published && b.status === 'approved') || (u && (b.added_by === u.id || u.role === 'admin')))].map(b => ({ ...b, read_url: (db().library_links || {})[b.id] || b.read_url || '' })); },
    async setBookReader(id, url, rights) { const u = me(); if (!u || u.role !== 'admin') throw new Error('Only the Askolar team can set the PDF of a book'); const v = readerLink(url, rights); (db().library_links = db().library_links || {})[id] = v; save(); },
    canShare: () => SHARE_ROLES.includes((me() || {}).role),
    async shareBook(f, rights) {
      const u = me(); const v = check(f, u && u.role, rights);
      if (shared().filter(b => b.added_by === u.id && b.created_day === nowISO().slice(0, 10)).length >= 10) throw new Error('You can share up to 10 books a day. Try again tomorrow');
      const id = 'u-' + uid().replace(/-/g, ''), admin = u.role === 'admin';
      if (v.file) await idbDo('readwrite', st => st.put(v.file, id));
      shared().push({ id, country: 'ET', kind: f.kind, subject: f.subject, grade: v.grade, title: v.title, lang: 'en', source: 'Shared by ' + String(u.full_name || u.username).split(' ')[0].slice(0, 40), url: v.url || null, how: v.file ? 'file' : 'portal',
        checked: '', note: v.note, position: 1000, published: admin, added_by: u.id, status: admin ? 'approved' : 'pending', file_path: v.file ? 'demo/' + id + '.pdf' : '', review_note: '', created_day: nowISO().slice(0, 10) });
      save(); return id; },
    async reviewBook(id, approve, note = '') { const u = me(); if (!u || u.role !== 'admin') throw new Error('Only the Askolar team can review shared books'); const b = shared().find(x => x.id === id); if (!b) throw new Error('That shared book does not exist');
      b.published = !!approve; b.status = approve ? 'approved' : 'rejected'; b.review_note = String(note || '').slice(0, 300); save(); },
    async unshareBook(id) { const u = me(), l = shared(), i = l.findIndex(x => x.id === id && u && x.added_by === u.id); if (i < 0) throw new Error('That is not your book'); const b = l[i]; l.splice(i, 1); save(); if (b.file_path) { try { await idbDo('readwrite', st => st.delete(id)); } catch (e) {} } },
    async bookFileUrl(b) { const f = await idbDo('readonly', st => st.get(b.id)); if (!f) throw new Error('This PDF is no longer stored in this browser'); return URL.createObjectURL(f); }
  };
};
/* @end-demo-only */
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
