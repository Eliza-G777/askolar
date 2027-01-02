/* Tutor Studio in the data layer (Supademy 3.2, stage 3): recordings and files, the library of things a lecture can hold, the whiteboard,
   the tutor's front door, and the private channel of a live class.
   LIVE: files go to the private Storage bucket "studio-files"; the database says who may open them (backend/supabase/migrations/*_askolar_studio.sql).
   DEMO: this browser copies the same rules; files live in this browser (IndexedDB) and the class channel is a BroadcastChannel between tabs. */
(() => {
const BUCKET = 'studio-files', FILES = 'Only video (webm or mp4) and PDF files can be added';
const missing = e => /PGRST202|does not exist|schema cache|Bucket not found/i.test((e && (e.message || e.code)) || '');
const EXT = { 'video/webm': 'webm', 'video/mp4': 'mp4', 'application/pdf': 'pdf' };
const cleanMime = m => String(m || '').split(';')[0].trim().toLowerCase();

// the file goes up by itself (STEM.uploads); this is what happens once it is there, also after a reload
const send = (o, onstart) => { const it = STEM.uploads.add(o.blob, { bucket: BUCKET, kind: o.kind, label: o.title || o.blob.name, types: Object.keys(EXT), wrong: FILES, after: { do: 'studio-file', kind: o.kind, title: o.title || '', seconds: o.seconds ?? null, lessonId: o.lessonId || null, trimStart: o.trimStart || 0, trimEnd: o.trimEnd ?? null, publish: !!o.publish, intro: !!o.intro } });
  if (onstart) onstart(it); return STEM.uploads.finish(it.id); };
STEM.uploads.when('studio-file', async (it, a) => { const s = STEM.store, id = await s.registerFile({ ...a, path: it.path, mime: it.mime, size: it.size }); if (a.publish) await s.setFilePublished(id, true); if (a.intro) await s.setTutorIntro(id); return id; });
const fits = blob => { const mime = cleanMime(blob.type) || 'video/webm', most = STEM.uploads.max(BUCKET); if (!EXT[mime]) throw new Error(FILES); if (blob.size > most) throw new Error(`That file is over ${Math.round(most / 1048576)} MB. Record a shorter lesson, or put it on YouTube and paste its link.`); return mime; };

/* ---------- LIVE ---------- */
const live = s => {
  const { rpc, sb, me, q } = s._space;
  const list = async (p, empty = []) => { try { return (await p) || empty; } catch (e) { if (missing(e)) return empty; throw e; } };
  const urls = new Map();
  return {
    studioRole: async () => { try { return !!(await rpc('studio_role')); } catch (e) { if (missing(e)) return false; throw e; } },
    async uploadFile(o, onstart) { fits(o.blob); if (!me()) throw new Error('Please log in'); return send(o, onstart); },
    // a file that is there already; asked twice (its answer got lost), it gives the same one
    async registerFile({ kind, path, mime, size, title = '', seconds = null, lessonId = null, trimStart = 0, trimEnd = null }) {
      try { return await rpc('register_file', { p_kind: kind, p_path: path, p_mime: mime, p_size: size, p_seconds: seconds, p_title: title, p_lesson: lessonId, p_trim_start: trimStart || 0, p_trim_end: trimEnd }); }
      catch (e) { if (/duplicate key|already exists/i.test(e.message || '')) { const f = (await list(rpc('my_files'))).find(x => x.path === path); if (f) return f.id; } throw e; }
    },
    // files that no row uses: one that was cancelled, and those the weekly clean-up finds (space/uploads.js)
    async dropFiles(bucket, paths) { const r = await sb().storage.from(bucket).remove(paths); if (r && r.error) throw r.error; },
    unusedUploads: () => list(rpc('unused_uploads')),
    myFiles: () => list(rpc('my_files')),
    lessonFiles: lesson => list(rpc('lesson_files', { p_lesson: lesson })),
    setFilePublished: (id, on) => rpc('set_file_published', { p_id: id, p_published: !!on }),
    attachFile: (id, lesson) => rpc('attach_file_to_lesson', { p_id: id, p_lesson: lesson }),
    deleteFile: async id => { const f = (await list(rpc('my_files'))).find(x => x.id === id); await rpc('delete_file', { p_id: id }); if (f) await sb().storage.from(BUCKET).remove([f.path]).catch(() => {}); },
    setTutorIntro: id => rpc('set_tutor_intro', { p_id: id }),
    setFreePreview: (lesson, on) => rpc('set_free_preview', { p_lesson: lesson, p_on: !!on }),
    async fileUrl(path) { const k = urls.get(path); if (k && k.t > Date.now()) return k.u;
      const r = await sb().storage.from(BUCKET).createSignedUrl(path, 3600); if (r.error) throw new Error('This file is not open to you'); urls.set(path, { u: r.data.signedUrl, t: Date.now() + 3000 * 1000 }); return r.data.signedUrl; },
    saveBoard: (lesson, data) => rpc('save_board', { p_lesson: lesson, p_data: data }),
    lessonBoard: lesson => list(rpc('lesson_board', { p_lesson: lesson }), null),
    lessonItems: async lesson => list(q(sb().from('lesson_items').select('*').eq('lesson_id', lesson).order('position'))),
    async addLessonItem(lesson, it) { const n = (await this.lessonItems(lesson)).length; return q(sb().from('lesson_items').insert({ lesson_id: lesson, kind: it.kind, ref: String(it.ref), title: String(it.title || '').slice(0, 160), position: n }).select()); },
    removeLessonItem: id => q(sb().from('lesson_items').delete().eq('id', id)),
    async librarySearch(text) { const r = (await list(rpc('library_search', { p_q: text || '' }), null)) || {}; const files = (await list(rpc('my_files'))).filter(f => !text || (f.title || '').toLowerCase().includes(String(text).toLowerCase()));
      return { courses: r.courses || [], lectures: r.lectures || [], exams: r.exams || [], files }; },
    setCourseShared: (id, on) => q(sb().from('courses').update({ shared_for_reuse: !!on }).eq('id', id)),
    async courseShared(id) { const r = await list(q(sb().from('courses').select('shared_for_reuse').eq('id', id))); return !!(r[0] && r[0].shared_for_reuse); },
    lessonCourseId: async id => { const r = await list(q(sb().from('lessons').select('course_id').eq('id', id))); return r[0] ? r[0].course_id : null; },
    tutorFront: async username => { try { return await rpc('tutor_front', { p_username: username }); } catch (e) { if (missing(e)) return null; throw e; } },
    // the private channel of one class: only people who may be in that class can join, and only the teacher can send
    classChannel(lesson, host, onmsg) {
      const ch = sb().channel('class:' + lesson, { config: { private: true, broadcast: { self: false } } });
      ch.on('broadcast', { event: 'm' }, ({ payload }) => { try { onmsg(payload); } catch (e) {} });
      let ready = false; const queue = [];
      ch.subscribe(st => { if (st === 'SUBSCRIBED') { ready = true; queue.splice(0).forEach(m => ch.send({ type: 'broadcast', event: 'm', payload: m })); } });
      return { send: m => { if (!host) return; if (ready) ch.send({ type: 'broadcast', event: 'm', payload: m }); else queue.push(m); }, close: () => { try { sb().removeChannel(ch); } catch (e) {} } };
    }
  };
};

/* ---------- DEMO ---------- (the files are put there by space/uploads.js) */
const idb = () => new Promise((res, rej) => { const r = indexedDB.open('askolarStudio', 1); r.onupgradeneeded = () => r.result.createObjectStore('blobs'); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
const blobGet = async k => { const d = await idb(); return new Promise((res, rej) => { const r = d.transaction('blobs').objectStore('blobs').get(k); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); }); };
const blobDel = async k => { const d = await idb(); return new Promise(res => { const t = d.transaction('blobs', 'readwrite'); t.objectStore('blobs').delete(k); t.oncomplete = () => res(); t.onerror = () => res(); }); };

/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, db = () => S.db(), me = () => S.me(), { save, uid, nowISO } = S;
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const T = () => { const d = db(); ['studio_files', 'lesson_items', 'lesson_boards'].forEach(k => { d[k] = d[k] || []; }); return d; };
  const run = f => { try { const v = f(T()); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); };
  const lesson = id => (db().lessons || []).find(l => l.id === id);
  const course = id => (db().courses || []).find(c => c.id === id);
  const profile = id => (db().tutor_profiles || []).find(t => t.user_id === id) || {};
  const open = c => !!c && !!c.tutor_id && c.published && profile(c.tutor_id).status === 'approved';
  const tutorOpen = id => profile(id).status === 'approved';
  const staffOf = c => !!c && !!me() && (S.ownsCourse(c) || me().role === 'admin');
  const studioRole = () => !!me() && (['teacher', 'educator', 'admin'].includes(me().role) || (me().role === 'tutor' && tutorOpen(me().id)));
  const expired = f => f.expires_at && Date.parse(f.expires_at) < Date.now();
  const sameFolder = p => String(p).split('/')[0] === (me() || {}).id;
  const guards = sid => (db().guardianships || []).some(g => g.student_id === sid && g.guardian_id === (me() || {}).id && g.status === 'active');
  const inClass = c => !!c && (staffOf(c) || S.courseVisible(c) || (c.tutor_id && open(c) && (db().course_members || []).some(m => m.course_id === c.id && m.status === 'active' && guards(m.user_id))));
  const canView = f => { if (me() && (f.owner_id === me().id || me().role === 'admin')) return true;
    const l = f.lesson_id && lesson(f.lesson_id), c = l && course(l.course_id);
    if (f.kind === 'intro') return f.published && tutorOpen(f.owner_id);
    if (f.kind === 'class') return !expired(f) && inClass(c);
    return !!f.published && !!c && ((open(c) && l.free_preview) || (!!me() && S.courseVisible(c))); };
  const row = f => ({ id: f.id, kind: f.kind, title: f.title, path: f.path, mime: f.mime, seconds: f.seconds, trim_start: f.trim_start, trim_end: f.trim_end, size_bytes: f.size_bytes, published: f.published, expires_at: f.expires_at });
  const own = id => { const f = T().studio_files.find(x => x.id === id); if (!f || f.owner_id !== need().id) throw new Error('File not found'); return f; };
  const mayAdd = ({ kind, mime, lessonId }) => { if (!['class', 'solo', 'intro', 'video', 'pdf'].includes(kind)) throw new Error('Unknown kind of file');
    const l = lessonId && lesson(lessonId); if (lessonId && !(l && staffOf(course(l.course_id)))) throw new Error('You can only add files to your own lectures');
    if (kind === 'class' && !lessonId) throw new Error('A class recording belongs to a lecture');
    if (kind === 'intro' && (me().role !== 'tutor' || lessonId)) throw new Error('Only tutors have an introduction video');
    if (kind === 'pdf' && mime !== 'application/pdf') throw new Error('That is not a PDF'); if (kind !== 'pdf' && mime === 'application/pdf') throw new Error('That is a PDF, not a video'); };
  return {
    studioRole: () => Promise.resolve(studioRole()),
    async uploadFile(o, onstart) { need(); if (!studioRole()) throw new Error('Only tutors and teachers can use the studio'); const mime = fits(o.blob); mayAdd({ ...o, mime }); return send(o, onstart); },
    registerFile: ({ kind, path, mime, size, title = '', seconds = null, lessonId = null, trimStart = 0, trimEnd = null }) => run(d => { need(); if (!studioRole()) throw new Error('Only tutors and teachers can use the studio'); mayAdd({ kind, mime, lessonId });
      const old = d.studio_files.find(f => f.path === path); if (old) return old.id; if (!sameFolder(path)) throw new Error('Files are kept in your own folder');
      const id = uid(); d.studio_files.push({ id, owner_id: me().id, kind, lesson_id: lessonId || null, title: String(title).slice(0, 120), path, mime, size_bytes: size, seconds, trim_start: Math.max(0, trimStart || 0), trim_end: trimEnd,
        published: false, expires_at: kind === 'class' ? new Date(Date.now() + 30 * 864e5).toISOString() : null, created_at: nowISO() }); return id; }),
    dropFiles: async (bucket, paths) => { for (const p of paths) await blobDel(p); },
    unusedUploads: async () => [],
    myFiles: () => run(d => { need(); return d.studio_files.filter(f => f.owner_id === me().id).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(f => ({ ...row(f), lesson_id: f.lesson_id, lesson: (lesson(f.lesson_id) || {}).title || null, created_at: f.created_at })); }),
    lessonFiles: id => run(d => { const l = lesson(id); if (!l) return []; return d.studio_files.filter(f => f.lesson_id === id && f.kind !== 'intro' && canView(f)).map(f => ({ ...row(f), mine: !!me() && f.owner_id === me().id })); }),
    setFilePublished: (id, on) => run(() => { const f = own(id); if (f.kind === 'class') throw new Error('A class recording stays with the class and is deleted after 30 days. Record the lesson alone to publish it.');
      if (on && f.kind !== 'intro' && !f.lesson_id) throw new Error('Add the file to a lecture before you publish it'); f.published = !!on; }),
    attachFile: (id, lessonId) => run(() => { const f = own(id), l = lesson(lessonId); if (!(l && staffOf(course(l.course_id)))) throw new Error('You can only add files to your own lectures'); if (f.kind === 'intro') throw new Error('An introduction video is not part of a lecture'); f.lesson_id = lessonId; }),
    deleteFile: id => run(d => { const f = own(id); d.studio_files = d.studio_files.filter(x => x.id !== id); const t = (d.tutor_profiles || []).find(x => x.intro_file === id); if (t) t.intro_file = null; blobDel(f.path); }),
    setTutorIntro: id => run(d => { const f = own(id); if (f.kind !== 'intro') throw new Error('Choose an introduction video'); const t = (d.tutor_profiles || []).find(x => x.user_id === me().id); if (!t) throw new Error('Make your tutor profile first'); t.intro_file = id; f.published = true; }),
    setFreePreview: (lessonId, on) => run(d => { const l = lesson(lessonId), c = l && course(l.course_id); if (!staffOf(c)) throw new Error('Lecture not found');
      if (on) d.lessons.filter(x => x.course_id === l.course_id).forEach(x => { x.free_preview = false; }); l.free_preview = !!on; }),
    async fileUrl(path) { const b = await blobGet(path); if (!b) throw new Error('This file is not on this device (demo files stay in the browser that made them)'); return URL.createObjectURL(b); },
    saveBoard: (lessonId, data) => run(d => { const l = lesson(lessonId); if (!(l && staffOf(course(l.course_id)))) throw new Error('Only the teacher can save the whiteboard'); if (!Array.isArray(data) || JSON.stringify(data).length > 400000) throw new Error('The whiteboard is too big to save');
      const r = (d.lesson_rooms || []).find(x => x.lesson_id === lessonId); const sess = r ? r.started_at : nowISO(); d.lesson_boards = d.lesson_boards.filter(b => !(b.lesson_id === lessonId && b.session === sess)); d.lesson_boards.push({ lesson_id: lessonId, session: sess, data, saved_at: nowISO() }); }),
    lessonBoard: lessonId => run(d => { const l = lesson(lessonId); if (!(l && inClass(course(l.course_id)))) return null; const b = d.lesson_boards.filter(x => x.lesson_id === lessonId).sort((a, c) => c.session.localeCompare(a.session))[0]; return b ? b.data : null; }),
    lessonItems: lessonId => run(d => { const l = lesson(lessonId); if (!l) return []; const c = course(l.course_id); if (!(staffOf(c) || S.courseVisible(c) || (c.tutor_id && open(c) && l.free_preview))) return [];
      return d.lesson_items.filter(i => i.lesson_id === lessonId).sort((a, b) => a.position - b.position); }),
    addLessonItem: (lessonId, it) => run(d => { const l = lesson(lessonId); if (!(l && staffOf(course(l.course_id)))) throw new Error('Lecture not found'); const ref = String(it.ref);
      let ok = false; if (it.kind === 'lab') ok = /^[a-z0-9][a-z0-9-]{1,60}$/.test(ref);
      else if (it.kind === 'file') ok = d.studio_files.some(f => f.id === ref && f.owner_id === me().id);
      else if (it.kind === 'exam') ok = (d.exams || []).some(e => e.id === ref && (e.created_by === me().id || me().role === 'admin'));
      else if (it.kind === 'course' || it.kind === 'lecture') { const c = it.kind === 'course' ? course(ref) : course((lesson(ref) || {}).course_id); ok = !!c && (staffOf(c) || (c.published && !!c.shared_for_reuse)); }
      if (!ok) throw new Error('You can only add your own things, or things whose owner shared them');
      if (d.lesson_items.some(i => i.lesson_id === lessonId && i.kind === it.kind && i.ref === ref)) throw new Error('Already added');
      const item = { id: uid(), lesson_id: lessonId, kind: it.kind, ref, title: String(it.title || '').slice(0, 160), position: d.lesson_items.filter(i => i.lesson_id === lessonId).length, created_at: nowISO() }; d.lesson_items.push(item); return [item]; }),
    removeLessonItem: id => run(d => { const i = d.lesson_items.find(x => x.id === id), l = i && lesson(i.lesson_id); if (l && staffOf(course(l.course_id))) d.lesson_items = d.lesson_items.filter(x => x.id !== id); }),
    librarySearch: text => run(d => { need(); if (!studioRole()) return { courses: [], lectures: [], exams: [], files: [] }; const t = String(text || '').trim().toLowerCase(), has = x => !t || String(x || '').toLowerCase().includes(t);
      const ok = c => staffOf(c) || (c.published && c.shared_for_reuse), name = id => ((d.users || []).find(u => u.id === id) || {}).full_name || '';
      return { courses: (d.courses || []).filter(c => ok(c) && has(c.title)).map(c => ({ id: c.id, title: c.title, mine: staffOf(c), owner: name(c.tutor_id || c.created_by) })),
        lectures: (d.lessons || []).filter(l => has(l.title) && ok(course(l.course_id) || {})).slice(0, 40).map(l => ({ id: l.id, title: l.title, course: course(l.course_id).title, mine: staffOf(course(l.course_id)) })),
        exams: (d.exams || []).filter(e => (e.created_by === me().id || me().role === 'admin') && has(e.title)).map(e => ({ id: e.id, title: e.title })),
        files: d.studio_files.filter(f => f.owner_id === me().id && has(f.title)).map(row) }; }),
    setCourseShared: (id, on) => run(() => { const c = course(id); if (!staffOf(c)) throw new Error('Course not found'); c.shared_for_reuse = !!on; }),
    courseShared: id => run(() => !!(course(id) || {}).shared_for_reuse),
    lessonCourseId: id => run(() => (lesson(id) || {}).course_id || null),
    tutorFront: username => run(d => { const u = (d.users || []).find(x => String(x.username).toLowerCase() === String(username || '').toLowerCase()); if (!u || !tutorOpen(u.id)) return null;
      const t = profile(u.id), f = d.studio_files.find(x => x.id === t.intro_file && x.published);
      return { username: u.username, intro: f ? f.path : null, intro_seconds: f ? f.seconds : null,
        preview: (d.lessons || []).filter(l => l.free_preview && (course(l.course_id) || {}).tutor_id === u.id && course(l.course_id).published).map(l => ({ course_id: l.course_id, course: course(l.course_id).title, lesson_id: l.id, title: l.title, takeaways: l.takeaways || '',
          files: d.studio_files.filter(x => x.lesson_id === l.id && x.published && ['solo', 'video', 'pdf'].includes(x.kind)).map(x => ({ title: x.title, path: x.path, seconds: x.seconds, trim_start: x.trim_start, trim_end: x.trim_end })) })) }; }),
    // demo: the class channel is a BroadcastChannel, so a second window of this browser takes part (nobody else can)
    classChannel(lessonId, host, onmsg) {
      const bc = new BroadcastChannel('askolar-class-' + lessonId); bc.onmessage = e => { try { onmsg(e.data); } catch (er) {} };
      return { send: m => { if (host) bc.postMessage(m); }, close: () => bc.close() };
    }
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
Object.defineProperty(STEM, 'studioMax', { configurable: true, get: () => STEM.uploads.max(BUCKET) });
})();
