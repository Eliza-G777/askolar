/* Tutor Studio screens (Supademy 3.2, stage 3):
   #my/tutors/studio             my recordings and files, record a lesson, add a PDF or a video, my introduction video
   the lecture editor            "Studio" box on each saved lecture: record, add from the library, free preview, share the course for reuse
   the lecture page              recordings and files, what the lecture holds, the whiteboard of the last class
   #tutor/<name>                 the tutor's front door: introduction video, free preview, share link and poster
   #poster/tutor/<name>          printable poster with a QR code
   The database decides who may open a file and what may be reused (backend/supabase/migrations/*_askolar_studio.sql). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const clock = s => { s = Math.max(0, Math.round(s || 0)); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); };
const KIND = { class: ['Class recording', 'amber'], solo: ['Lesson recorded alone', 'green'], intro: ['Introduction video', 'green'], video: ['Video', ''], pdf: ['PDF', ''] };
const left = f => { if (!f.expires_at) return ''; const d = Math.ceil((Date.parse(f.expires_at) - Date.now()) / 864e5); return d > 0 ? `deleted in ${d} day${d === 1 ? '' : 's'}` : 'being deleted'; };
const act = async (f, msg, again) => { try { await f(); if (msg) ui.toast(msg); if (again) again(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };

/* ---------- A player that honours the start and end marks ---------- */
const play = async (box, f) => {
  box.innerHTML = '<p class="muted">Opening…</p>';
  let url; try { url = await store().fileUrl(f.path); } catch (e) { box.innerHTML = `<p class="note">${E(ui.err(e))}</p>`; return; }
  if (/pdf/i.test(f.mime || '') || /\.pdf$/i.test(f.path)) { box.innerHTML = `<a class="btn ghost sm" target="_blank" rel="noopener" href="${E(url)}">${ico('file')} Open the PDF</a>`; return; }
  box.innerHTML = `<video controls playsinline preload="${STEM.lowData.on() ? 'none' : 'metadata'}" src="${E(url)}" class="studvid" aria-label="${E(f.title || 'Recording')}"></video>`;
  const v = box.querySelector('video'), a = +f.trim_start || 0, z = f.trim_end == null ? null : +f.trim_end;
  v.addEventListener('loadedmetadata', () => { if (!isFinite(v.duration)) { v.currentTime = 1e6; v.addEventListener('timeupdate', function t() { v.removeEventListener('timeupdate', t); v.currentTime = a; }); } else if (a) v.currentTime = a; });
  v.addEventListener('timeupdate', () => { if (a && v.currentTime < a - 0.3) v.currentTime = a; if (z != null && v.currentTime >= z) { v.pause(); v.currentTime = Math.max(a, z - 0.05); } });
};
const fileRow = (f, extra = '') => `<li class="stfile" data-id="${E(f.id)}"><div class="row between"><span><b>${E(f.title || 'Untitled')}</b> ${D.chip(KIND[f.kind][0], KIND[f.kind][1])}${f.published ? ' ' + D.chip('Published', 'green') : ''}
    <small class="muted">${f.seconds ? clock(f.seconds) + ' · ' : ''}${Math.max(1, Math.round((f.size_bytes || 0) / 1e5) / 10)} MB${f.expires_at ? ' · ' + E(left(f)) : ''}${f.lesson ? ' · ' + E(f.lesson) : ''}</small></span>
    <span class="row tight"><button type="button" class="btn ghost sm stplay">${ico('eye')} Watch</button>${extra}</span></div><div class="stplayer"></div></li>`;
const wirePlay = (root, files) => root.querySelectorAll('.stfile').forEach(li => { const f = files.find(x => x.id === li.dataset.id), b = li.querySelector('.stplay'); if (b && f) b.onclick = () => play(li.querySelector('.stplayer'), f); });

/* ---------- Upload a video or PDF ---------- */
// it goes up by itself, with its progress in the tray; the person goes on working, here or on another page
const pick = (o, done) => { const i = document.createElement('input'); i.type = 'file'; i.multiple = true; i.accept = 'video/webm,video/mp4,application/pdf'; i.onchange = () => { for (const file of i.files)
    store().uploadFile({ kind: STEM.uploads.typeOf(file) === 'application/pdf' ? 'pdf' : 'video', blob: file, title: file.name.replace(/\.[a-z0-9]+$/i, ''), lessonId: o.lessonId || null }).then(id => { ui.toast('Added'); if (done) done(id); }, e => ui.toast(ui.err(e), 'bad')); }; i.click(); };
const limit = () => `<p class="muted stlimit">${E(`Files up to ${Math.round(STEM.studioMax / 1048576)} MB. For a longer video, paste a YouTube link in the lecture.`)}</p>`;

/* ---------- The library: find and add things to a lecture ---------- */
const libraryDialog = (lid, done) => {
  const m = ui.modal(`<h3>${ico('layers')} Add from the library</h3><p class="muted">Labs, simulations, your quizzes, your files and recordings, and courses and lectures: your own, or ones their owner shared for reuse.</p>
    <label>Search<input class="lbq" type="search" placeholder="Search everything" aria-label="Search the library"></label><div class="lbres" aria-live="polite"></div><div class="row end"><button type="button" class="btn ghost c">Close</button></div>`, { wide: true });
  const res = m.el.querySelector('.lbres'), qi = m.el.querySelector('.lbq'); m.el.querySelector('.c').onclick = () => m.close();
  let n = 0;
  const draw = async () => { const my = ++n, t = qi.value.trim().toLowerCase(), r = await safe(() => store().librarySearch(t), { courses: [], lectures: [], exams: [], files: [] }); if (my !== n) return;
    const labs = (STEM.state.labs || []).filter(l => !t || l.title.toLowerCase().includes(t)).slice(0, 30).map(l => ({ kind: 'lab', ref: l.id, title: l.title, tag: 'Lab or simulation' }));
    const rows = [...labs, ...r.exams.map(e => ({ kind: 'exam', ref: e.id, title: e.title, tag: 'My quiz' })), ...r.files.map(f => ({ kind: 'file', ref: f.id, title: f.title || 'Untitled', tag: KIND[f.kind][0] })),
      ...r.courses.map(c => ({ kind: 'course', ref: c.id, title: c.title, tag: c.mine ? 'My course' : 'Shared by ' + (c.owner || 'its owner') })), ...r.lectures.map(l => ({ kind: 'lecture', ref: l.id, title: l.title + ' (' + l.course + ')', tag: l.mine ? 'My lecture' : 'Shared lecture' }))];
    res.innerHTML = rows.length ? `<ul class="stlist">${rows.map((x, i) => `<li><span><b>${E(x.title)}</b> <small class="muted">${E(x.tag)}</small></span><button type="button" class="btn ghost sm" data-i="${i}">Add</button></li>`).join('')}</ul>` : '<p class="muted">Nothing found.</p>';
    res.querySelectorAll('button[data-i]').forEach(b => b.onclick = () => { const x = rows[+b.dataset.i]; act(async () => { await store().addLessonItem(lid, { kind: x.kind, ref: x.ref, title: x.title }); b.textContent = 'Added'; b.disabled = true; done && done(); }, 'Added to the lecture'); }); };
  qi.oninput = () => { clearTimeout(draw.t); draw.t = setTimeout(draw, 200); }; draw();
};

/* ---------- What a lecture holds ---------- */
const itemLink = async (it, cid) => { if (it.kind === 'lab') return '#' + it.ref; if (it.kind === 'exam') return '#exam-' + it.ref; if (it.kind === 'course') return '#course-' + it.ref;
  if (it.kind === 'lecture') { const c = await safe(() => store().lessonCourseId(it.ref), null); return c ? `#lesson-${c}-${it.ref}` : ''; } return ''; };

const lessonExtras = async (box, o) => {
  if (!box || !store().lessonFiles) return;
  const [files, items, board] = await Promise.all([safe(() => store().lessonFiles(o.lid), []), safe(() => store().lessonItems(o.lid), []), safe(() => store().lessonBoard(o.lid), null)]);
  if (!files.length && !items.length && !(board && board.length) && !o.edit) { box.innerHTML = ''; return; }
  const links = await Promise.all(items.map(i => itemLink(i, o.cid)));
  box.innerHTML = `<section class="lhcard stdcard" aria-label="Recordings and files"><h3>${ico('video')} Recordings and files</h3>
    ${files.length ? `<ul class="stfiles">${files.map(f => fileRow(f)).join('')}</ul>` : '<p class="muted">No recordings or files yet.</p>'}
    ${items.length ? `<h4>In this lecture</h4><ul class="stlist">${items.map((i, k) => `<li>${links[k] ? `<a href="${E(links[k])}">${E(i.title || i.ref)}</a>` : E(i.title || i.ref)} <small class="muted">${E(({ lab: 'Lab', exam: 'Quiz', course: 'Course', lecture: 'Lecture', file: 'File' })[i.kind])}</small>${o.edit ? ` <button type="button" class="btn ghost sm stdrm" data-id="${E(i.id)}">Remove</button>` : ''}</li>`).join('')}</ul>` : ''}
    ${board && board.length ? `<details class="stdboard"><summary>The whiteboard from the last class</summary><canvas width="800" height="450" aria-label="Whiteboard from the last class"></canvas></details>` : ''}</section>`;
  wirePlay(box, files);
  box.querySelectorAll('.stdrm').forEach(b => b.onclick = () => act(() => store().removeLessonItem(b.dataset.id), 'Removed', () => lessonExtras(box, o)));
  const d = box.querySelector('.stdboard'); if (d) d.ontoggle = () => { if (d.open && STEM.studioRoom) STEM.studioRoom.paint(d.querySelector('canvas'), board); };
};

/* ---------- The Studio box in the lecture editor ---------- */
const editorTools = async (box, l, cid) => {
  if (!box) return;
  if (!l.id || !(await safe(() => store().studioRole && store().studioRole(), false))) { box.innerHTML = l.id ? '' : `<p class="note">${ico('video')} Save the course once to record, upload and add things from the library to this lecture.</p>`; return; }
  const shared = await safe(() => store().courseShared(cid), false);
  box.innerHTML = `<fieldset class="stdset"><legend>${ico('video')} Studio</legend><div class="row tight">
      <button type="button" class="btn ghost sm strecord">${ico('video')} Record this lecture</button><button type="button" class="btn ghost sm stupload">${ico('upload')} Add a video or PDF</button><button type="button" class="btn ghost sm stlib">${ico('layers')} Add from the library</button></div>${limit()}
    <label class="check"><input type="checkbox" class="stprev" ${l.free_preview ? 'checked' : ''}> Free preview lesson <small class="muted">(anyone can watch it on your public page; one per course)</small></label>
    ${cid !== 'new' ? `<label class="check"><input type="checkbox" class="stshare" ${shared ? 'checked' : ''}> Let other tutors and teachers reuse this course <small class="muted">(they can add it to their lectures; they cannot change it)</small></label>` : ''}
    <div class="stdinfo"></div></fieldset>`;
  const info = box.querySelector('.stdinfo'), refresh = () => lessonExtras(info, { lid: l.id, cid, edit: true, title: l.title });
  box.querySelector('.strecord').onclick = () => STEM.record({ lessonId: l.id, title: l.title, onsaved: refresh });
  box.querySelector('.stupload').onclick = () => pick({ lessonId: l.id }, refresh); box.querySelector('.stlib').onclick = () => libraryDialog(l.id, refresh);
  box.querySelector('.stprev').onchange = e => act(async () => { await store().setFreePreview(l.id, e.target.checked); l.free_preview = e.target.checked; }, e.target.checked ? 'This lecture is the free preview' : 'The free preview is off');
  const sh = box.querySelector('.stshare'); if (sh) sh.onchange = e => act(() => store().setCourseShared(cid, e.target.checked), e.target.checked ? 'Others can reuse this course' : 'Others can no longer add this course');
  refresh();
};

/* ---------- My studio ---------- */
STEM.appPages.tutors = STEM.appPages.tutors || {};
STEM.appPages.tutors.studio = async el => {
  el.innerHTML = D.head('My studio') + ui.loading;
  const ok = await safe(() => store().studioRole(), false);
  if (!ok) { el.innerHTML = D.head('My studio', 'Record lessons and add videos once the Supademy team lists your tutor profile.') + D.empty('The studio opens when your tutor profile is listed.', '<a class="btn" href="#my/tutors/profile">My profile</a>'); return; }
  const draw = async () => { const files = await safe(() => store().myFiles(), []);
    el.innerHTML = D.head('My studio', 'Record a lesson with your screen and voice, add videos and PDFs, and use them in your courses.', `<button type="button" class="btn y sm strecord">${ico('video')} Record a lesson</button><button type="button" class="btn ghost sm stupload">${ico('upload')} Add a video or PDF</button>`) +
      `<p class="note">${ico('shield')} Class recordings are only for that course's students and their parents, and are deleted after 30 days. To keep a lesson, record it alone, add it to a lecture and publish it.</p>${limit()}
      ${files.length ? `<ul class="stfiles">${files.map(f => fileRow(f, `${f.kind === 'class' ? '' : `<button type="button" class="btn ghost sm stpub">${f.published ? 'Unpublish' : 'Publish'}</button>`}${f.kind === 'intro' ? '<button type="button" class="btn ghost sm stintro">Use as my introduction</button>' : ''}<button type="button" class="btn ghost sm stdel">Delete</button>`)).join('')}</ul>` : D.empty('No recordings or files yet. Record your first lesson, or add a video or PDF.')}`;
    wirePlay(el, files);
    el.querySelector('.strecord').onclick = () => STEM.record({ onsaved: draw }); el.querySelector('.stupload').onclick = () => pick({}, draw);
    el.querySelectorAll('.stfile').forEach(li => { const f = files.find(x => x.id === li.dataset.id), b = s => li.querySelector(s);
      if (b('.stpub')) b('.stpub').onclick = () => act(() => store().setFilePublished(f.id, !f.published), f.published ? 'Unpublished' : 'Published', draw);
      if (b('.stintro')) b('.stintro').onclick = () => act(() => store().setTutorIntro(f.id), 'This is your introduction video now', draw);
      b('.stdel').onclick = async () => { if (await ui.confirm('Delete this file? Lectures that use it lose it.', 'Delete', true)) act(() => store().deleteFile(f.id), 'Deleted', draw); }; }); };
  draw();
};

/* ---------- The tutor's front door ---------- */
const tutorUrl = u => STEM.at.url('tutor/' + u);
const front = async (box, t) => {
  if (!box || !store().tutorFront) return;
  const f = await safe(() => store().tutorFront(t.username), null), own = me() && me().id === t.user_id;
  if (!f && !t.verified) { box.innerHTML = ''; }
  const pv = (f && f.preview) || [];
  box.innerHTML = `${f && f.intro ? `<section class="tfintro"><h3>${ico('video')} Meet ${E((t.full_name || '').split(' ')[0])}</h3><div class="stplayer"></div></section>` : ''}
    ${pv.length ? `<section class="tfprev"><h3>${ico('eye')} Free preview lesson</h3>${pv.map((p, i) => `<article class="lhcard"><b>${E(p.title)}</b> <small class="muted">from ${E(p.course)}</small>${p.takeaways ? `<div class="lhmd">${ui.richText(p.takeaways)}</div>` : ''}${p.files.length ? `<div class="stplayer" data-i="${i}"></div>` : '<p class="muted">The video is not added yet.</p>'}<a class="btn y sm" href="#tutor-course/${E(p.course_id)}">See the course ${ico('arrow')}</a></article>`).join('')}</section>` : ''}
    ${!own ? '' : `<section class="tfshare"><h3>${ico('link')} Share this page</h3><div class="row tight"><button type="button" class="btn ghost sm tfcopy">${ico('link')} Copy the link</button><a class="btn ghost sm" href="#poster/tutor/${E(t.username)}">${ico('file')} QR poster</a></div><p class="muted small">${E(tutorUrl(t.username).replace(/^https?:\/\//, ''))}</p></section>`}`;
  if (f && f.intro) play(box.querySelector('.tfintro .stplayer'), { path: f.intro, mime: 'video/webm', title: 'Introduction', trim_start: 0 });
  box.querySelectorAll('.tfprev .stplayer').forEach(b => { const p = pv[+b.dataset.i], x = p.files[0]; play(b, { ...x, mime: /\.pdf$/i.test(x.path) ? 'application/pdf' : 'video/webm' }); });
  if (own) box.querySelector('.tfcopy').onclick = async () => { const u = tutorUrl(t.username); try { await navigator.clipboard.writeText(u); ui.toast('Link copied'); } catch (e) { window.prompt('Copy this link', u); } };
};
STEM.pages.unshift({ name: 'poster-tutor', match: r => { const m = /^poster\/tutor\/([a-z0-9._-]{2,40})$/.exec(r); return m ? { username: m[1] } : null; }, title: () => 'Poster',
  async render(el, { username }) {
    const t = await safe(() => store().tutorPage(username), null);
    if (!t) { el.innerHTML = ui.band('Poster', 'This tutor is not listed on Supademy.') + '<div class="band"><div class="wrap"><a class="btn" href="#tutors">Find a tutor</a></div></div>'; return; }
    const url = tutorUrl(username); let qr = ''; try { qr = STEM.qr.svg(url, { label: 'QR code that opens the page of ' + t.full_name + ' on Supademy' }); } catch (e) { qr = ''; }
    el.innerHTML = `<div class="band noprint"><div class="wrap"><a class="backlink" href="#tutor/${E(username)}">${ico('arrow', 'flip')} Back to the page</a><h2>Poster: ${E(t.full_name)}</h2><p class="muted">Print this page (A4, portrait). Anyone who scans the code opens your page on Supademy.</p>
      <div class="row"><button type="button" class="btn y" id="posterPrint">${ico('file')} Print the poster</button></div></div></div>
      <article class="poster" style="--pc:#059669"><p class="pkick">Supademy tutor${t.verified ? ' · checked' : ''}</p><h1>${E(t.full_name)}</h1>${t.headline ? `<p class="psum">${E(t.headline)}</p>` : ''}
        <ul>${(t.subjects || []).length ? `<li>${E((t.subjects || []).slice(0, 4).map(s => (STEM.ui.subj(s) || {}).name || s).join(', '))}</li>` : ''}${t.reviews ? `<li>${E(t.stars)} stars · ${+t.reviews} reviews</li>` : ''}<li>Free preview lesson on my page</li></ul>
        <div class="pscan"><div class="pqr">${qr}</div><div><b>Scan to meet me</b><p>See my introduction, a free lesson and my courses. Works on a phone, even with slow internet.</p><p class="purl">${E(url.replace(/^https?:\/\//, ''))}</p></div></div><p class="pfoot">English · አማርኛ · Afaan Oromoo</p></article>`;
    el.querySelector('#posterPrint').onclick = () => window.print();
  } });

// the recorder (recorder.js) is fetched when someone presses Record
STEM.record = o => STEM.loadScript('assets/js/space/recorder.js').then(() => STEM.recorder.start(o)).catch(() => ui.toast('The recorder could not load. Check the internet and try again.', 'bad'));
STEM.studio = { lessonExtras, editorTools, front, library: libraryDialog, play };
})();
