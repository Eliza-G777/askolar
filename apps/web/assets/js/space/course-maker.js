/* Make a course from videos: #my/tutors/make, or #my/tutors/make/<course> to add lessons to one. Loaded when it is opened (tutor-courses.js).
   A tutor pastes YouTube links (or one playlist), or chooses video and PDF files, puts the lessons in order, and saves. It becomes an ordinary
   tutor course: the same table, rules and editor (pages/lectures.js) as one written by hand. */
(() => {
const style = document.createElement('style'); style.textContent = `
.cmaker{display:grid;gap:16px}.dash :is(.cmaker .panel,.cmdone){display:grid;gap:12px;padding:20px}.cmaker .cmfile{display:inline-flex;align-items:center;gap:8px;flex-direction:row}.cmaker .row{align-items:center}.cmaker .panel h3{margin:0}.cmaker label:not(.btn,.check,.cmmin,.cmper){display:grid;gap:4px}.cmaker label:is(.cmmin,.cmper){display:flex;flex-direction:row;align-items:center;white-space:nowrap}.cmfile{cursor:pointer}.cmfile:focus-within{outline:3px solid var(--brand);outline-offset:2px}
.cmaker .formmsg:empty{display:none}.cmaker .cmsg.bad,.cmwhy{color:var(--bad,#b3261e)}.cmbar{flex-wrap:wrap;gap:8px}.cmper{gap:8px;font-size:14px}.cmper input{width:64px}
.cmweek{border-top:1px solid var(--line);padding-top:10px;margin-top:10px}.cmwt{font-weight:650;border-color:transparent;background:none;max-width:420px}.cmwt:hover,.cmwt:focus{border-color:var(--line2);background:var(--panel)}.cmweek ol{list-style:none;margin:6px 0 0;padding:0;display:grid;gap:8px}
.cmweek li{display:grid;grid-template-columns:96px minmax(0,1fr) auto auto;gap:6px 12px;align-items:center}.cmweek li>img,.cmpic{width:96px;height:54px;border-radius:8px;object-fit:cover;background:color-mix(in srgb,var(--brand) 9%,var(--panel));display:grid;place-items:center;color:var(--mut)}.cmmain{display:grid;gap:2px;min-width:0}.cmmain input{width:100%}
.cmmin{gap:6px;font-size:14px;color:var(--mut)}.cmmin input{width:66px}.cmbtn{display:flex;gap:2px}.cmbtn button{width:44px;height:44px;border:0;border-radius:9px;background:none;color:var(--ink);font-size:18px;cursor:pointer}.cmbtn button:hover{background:color-mix(in srgb,var(--brand) 9%,transparent)}.cmbtn button:disabled{opacity:.3;cursor:default}
@media(max-width:700px){.cmweek li{grid-template-columns:72px minmax(0,1fr) auto;border-bottom:1px solid var(--line);padding-bottom:8px}.cmweek li>img,.cmpic{width:72px;height:41px}.cmmain{grid-column:2/-1}.cmmin{grid-column:1/3}}
`; document.head.appendChild(style);
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, yt = STEM.youtube;
const KEY = 'askolarCourseDraft', MOST = 60;
const mins = s => Math.max(1, Math.round(s / 60));
const fileTitle = n => n.replace(/\.[a-z0-9]{2,5}$/i, '').replace(/[_-]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 160);
// how long a video file is, without uploading it
const length = file => new Promise(done => { if (!/^video\//.test(file.type)) return done(null); const v = document.createElement('video'), u = URL.createObjectURL(file), end = s => { URL.revokeObjectURL(u); done(s); };
  v.preload = 'metadata'; v.onloadedmetadata = () => end(isFinite(v.duration) ? Math.round(v.duration) : null); v.onerror = () => end(null); v.src = u; setTimeout(() => end(null), 6000); });

/* what was pasted: links become lessons, "Title | link" names one, and a line without a link starts a week */
const read = text => { const rows = [], bad = [];
  String(text || '').split('\n').map(s => s.trim()).filter(Boolean).forEach(line => { const m = /https?:\/\/\S+/i.exec(line);
    if (!m) { rows.push({ week: line.replace(/^#+\s*/, '').slice(0, 120) }); return; }
    const url = m[0].replace(/[),.;]+$/, ''), title = (line.slice(0, m.index) || line.slice(m.index + m[0].length)).replace(/^\s*\d+[.)]\s*/, '').replace(/^[\s|:–-]+|[\s|:–-]+$/g, '').slice(0, 160), id = yt.video(url), list = yt.list(url);
    if (id) rows.push({ id, list, title }); else if (list) rows.push({ list, title });
    else if (/^https:\/\/docs\.google\.com\/presentation\//i.test(url) || /^https:\/\/\S+\.pdf(\?|$)/i.test(url)) rows.push({ slides: url, title });
    else bad.push(url); });
  return { rows, bad }; };

STEM.courseMaker = async (el, id) => {
  const u = STEM.state.user, t = await D.safe(() => store().myTutorProfile(), null), st = t ? t.status : 'draft';
  if (st === 'suspended') { location.replace('#my/tutors/courses'); return; }
  let old = null; if (id) { try { old = await store().getCourse(id); } catch (e) {} if (!old || old.course.tutor_id !== u.id) { el.innerHTML = D.head('Course not found') + D.empty('', '<a class="btn" href="#my/tutors/courses">My courses</a>'); return; } }
  const newWeek = title => ({ id: STEM.newId(), title, summary: '', starts_on: null });
  let units = [newWeek(`Week ${old ? old.units.length + 1 : 1}`)], lessons = [], busy = false;
  const blank = o => ({ id: STEM.newId(), title: '', kind: 'lesson', unit_id: units[units.length - 1].id, minutes: 15, body: '', video_url: '', slides_url: '', slides: '', transcript: '', takeaways: '', resources: '', lab_id: '', exam_id: null, room: '', lecturer_id: null, scheduled_at: null, release_at: null, release_mode: 'now', ...o });
  el.innerHTML = D.head(old ? 'Add lessons' : 'Make a course from videos', old ? E(old.course.title) : 'Paste your links or choose files, name the lessons, save. You can add notes, labs and questions later.', `<a class="btn ghost sm" href="${old ? '#course-edit-' + E(id) : '#course-edit-new'}">Use the full editor</a>`) +
    `<form class="cmaker">${old ? '' : `<section class="panel"><h3>1. The course</h3><div class="grid2"><label>Name of the course<input name="title" required maxlength="160" placeholder="e.g. Algebra for the grade 10 exam"></label>
        <label>Subject<select name="subject_id"><option value="">General</option>${STEM.state.subjects.map(s => `<option value="${E(s.id)}" ${t && (t.subjects || [])[0] === s.id ? 'selected' : ''}>${E(s.name)}</option>`).join('')}</select></label>
        <label>For grade<input name="grade" maxlength="30" placeholder="e.g. Grade 10"></label><span></span></div>
        <label>What will a student be able to do at the end?<textarea name="description" rows="2" maxlength="2000" placeholder="One or two sentences. Families read this first."></textarea></label></section>`}
      <section class="panel"><h3>${old ? '1' : '2'}. The lessons</h3>
        <label>YouTube links, one on each line, or one playlist link<textarea class="cmlinks" rows="4" placeholder="https://www.youtube.com/watch?v=…&#10;My own title | https://youtu.be/…"></textarea></label>
        <div class="row"><button type="button" class="btn y sm cmadd">${ico('plus')} Add these</button><label class="btn ghost sm cmfile">${ico('video')} Choose video or PDF files<input type="file" multiple accept="video/mp4,video/webm,application/pdf" hidden></label></div>
        <p class="note">Set a video to <b>Unlisted</b> on YouTube and it does not show in search, but anyone who gets its link can still watch it. For lessons only your students may open, choose the file here instead.</p>
        <p class="formmsg cmsg" aria-live="polite"></p><div class="cmlist"></div></section>
      <section class="panel"><h3>${old ? '2' : '3'}. Open it to students</h3>
        ${old ? '' : `<label class="check"><input type="checkbox" name="free"> Let anyone watch the first lesson, as a taste <small class="muted">(on your public page)</small></label>`}
        ${old ? '<p class="muted">The new lessons open to your students as soon as you save.</p>' : st === 'approved' ? '<label class="check"><input type="checkbox" name="published"> Publish now: families can find it</label><div class="grid2"><label>Price in birr <small class="muted">(empty means free)</small><input name="price" type="number" min="0" max="1000000" inputmode="decimal"></label><label class="cmhow">How families pay you<input name="how" maxlength="500" placeholder="For example: Telebirr, and your number"></label></div><label class="check cminst" hidden><input type="checkbox" name="instant" checked> Students join at any time, without waiting for your yes</label>' : `<p class="note">${ico('clock')} It is saved as a draft. You can publish it once the Supademy team lists your profile. <a href="#my/tutors">See the steps</a></p>`}
        <div class="row end"><a class="btn ghost" href="#my/tutors/courses">Cancel</a><button class="btn y cmsave">${old ? 'Add the lessons' : 'Save the course'}</button></div><p class="formmsg cmsaved" aria-live="polite"></p></section></form>`;
  const f = el.querySelector('.cmaker'), box = el.querySelector('.cmlist'), say = (m, bad) => { const p = el.querySelector('.cmsg'); p.replaceChildren(...[].concat(m).filter(Boolean).flatMap(x => { const s = document.createElement('span'); s.textContent = x; return [s, ' ']; })); p.classList.toggle('bad', !!bad); };

  // ways saved once (Telebirr, a bank) count for every course: then nothing has to be written here
  let ways = []; const how = el.querySelector('.cmhow'); if (how && store().myPayWays) store().myPayWays().then(l => { ways = l || []; how.hidden = !!ways.length; }, () => {});
  const inst = el.querySelector('.cminst'); if (inst && STEM.match) STEM.match.open().then(x => { inst.hidden = !x; });
  // what is typed stays if the page is closed by accident; files have to be chosen again
  const keep = () => { if (old) return; try { const d = { u: u.id, title: f.title.value, subject_id: f.subject_id.value, grade: f.grade.value, description: f.description.value, units, lessons: lessons.filter(l => !l._file) }; if (d.title || d.lessons.length) localStorage.setItem(KEY, JSON.stringify(d)); else localStorage.removeItem(KEY); } catch (e) {} };
  const forget = () => { try { localStorage.removeItem(KEY); } catch (e) {} };
  const thumb = l => { const v = yt.video(l.video_url); return v && !STEM.lowData.on() ? `<img src="https://i.ytimg.com/vi/${v}/mqdefault.jpg" alt="" loading="lazy" width="96" height="54">` : `<span class="cmpic">${ico(l._file && l._file.type === 'application/pdf' || l.slides_url ? 'file' : 'video')}</span>`; };
  const draw = () => { keep(); let n = 0;
    box.innerHTML = lessons.length ? `<div class="row between cmbar"><b>${lessons.length} lesson${lessons.length === 1 ? '' : 's'}</b><span class="row tight"><label class="cmper">Lessons in a week <input type="number" min="1" max="30" value="3"></label><button type="button" class="btn ghost sm cmsplit">Split into weeks</button></span></div>` +
      units.map((w, wi) => { const own = lessons.filter(l => l.unit_id === w.id); return `<section class="cmweek" data-w="${E(w.id)}"><input class="cmwt" value="${E(w.title)}" maxlength="120" aria-label="Name of week ${wi + 1}"><ol>${own.map(l => { n++; const i = lessons.indexOf(l); return `<li data-i="${i}">${thumb(l)}<span class="cmmain"><input class="cmt" value="${E(l.title)}" maxlength="160" placeholder="Lesson ${n}: what is it about?" aria-label="Title of lesson ${n}">${l._why ? `<small class="cmwhy">${E(l._why)}</small>` : l._file ? `<small class="muted">${E(l._file.name)} · ${(l._file.size / 1048576).toFixed(1)} MB</small>` : ''}</span>
        <label class="cmmin"><input type="number" min="1" max="600" value="${l.minutes}" aria-label="Minutes of lesson ${n}"> min</label><span class="cmbtn"><button type="button" class="up" aria-label="Move lesson ${n} up" ${n === 1 ? 'disabled' : ''}>↑</button><button type="button" class="dn" aria-label="Move lesson ${n} down" ${n === lessons.length ? 'disabled' : ''}>↓</button><button type="button" class="rm" aria-label="Remove lesson ${n}">×</button></span></li>`; }).join('')}</ol></section>`; }).join('') : '';
    if (!lessons.length) return;
    box.querySelector('.cmsplit').onclick = () => { const k = Math.max(1, Math.min(30, +box.querySelector('.cmper input').value || 3)), from = old ? old.units.length : 0; units = []; lessons.forEach((l, i) => { if (i % k === 0) units.push(newWeek('Week ' + (from + units.length + 1))); l.unit_id = units[units.length - 1].id; }); draw(); };
    box.querySelectorAll('.cmweek').forEach(s => { const w = units.find(x => x.id === s.dataset.w); s.querySelector('.cmwt').oninput = e => { w.title = e.target.value; keep(); }; });
    box.querySelectorAll('li').forEach(li => { const i = +li.dataset.i, l = lessons[i], q = s => li.querySelector(s);
      q('.cmt').oninput = e => { l.title = e.target.value; keep(); }; q('.cmmin input').oninput = e => { l.minutes = Math.max(1, Math.min(600, +e.target.value || 15)); keep(); };
      // past the edge of a week the lesson moves into the next one
      const go = d => { const o = lessons[i + d]; if (!o) return; if (o.unit_id !== l.unit_id) l.unit_id = o.unit_id; else [lessons[i], lessons[i + d]] = [o, l]; tidy(); draw(); const at = lessons.indexOf(l), b = box.querySelector(`li[data-i="${at}"] .${d < 0 ? 'up' : 'dn'}`); if (b) b.focus(); };
      q('.up').onclick = () => go(-1); q('.dn').onclick = () => go(1); q('.rm').onclick = () => { lessons.splice(i, 1); tidy(); draw(); }; }); };
  // weeks without lessons go, and the lessons follow the order of the weeks
  const tidy = () => { const used = units.filter(w => lessons.some(l => l.unit_id === w.id)); units = used.length ? used : units.slice(0, 1); lessons = units.flatMap(w => lessons.filter(l => l.unit_id === w.id)); };

  el.querySelector('.cmadd').onclick = async e => { const area = el.querySelector('.cmlinks'), btn = e.currentTarget, { rows, bad } = read(area.value); if (!rows.length && !bad.length) { say('Paste at least one link', true); area.focus(); return; }
    const links = rows.filter(r => !r.week), single = links.length === 1 && links[0].list ? links[0].list : null, lists = links.filter(r => r.list && !r.id).length; btn.disabled = true; say('Reading the titles…');
    let info = { videos: [], list: null }, note = '';
    try { info = await store().videoInfo(links.filter(r => r.id && !single).map(r => r.id), single); } catch (er) { note = ui.err(er); }
    btn.disabled = false; if (!el.isConnected) return;
    const names = new Map(info.videos.map(v => [v.id, v])), have = new Set(lessons.map(l => yt.video(l.video_url)).filter(Boolean)); let added = 0, twice = 0;
    const add = (v, title) => { if (lessons.length >= MOST) return; if (v && have.has(v)) { twice++; return; } if (v) have.add(v); const x = names.get(v) || {}; lessons.push(blank({ title: title || x.title || '', video_url: 'https://www.youtube.com/watch?v=' + v, ...(x.ok === false ? { _why: x.why } : {}) })); added++; };
    if (single && info.videos.length) { if (info.list && info.list.title && !old && !f.title.value) f.title.value = info.list.title; info.videos.forEach(v => add(v.id)); }
    else rows.forEach(r => { if (r.week) { if (lessons.some(l => l.unit_id === units[units.length - 1].id)) units.push(newWeek(r.week)); else units[units.length - 1].title = r.week; } else if (r.id) add(r.id, r.title); else if (r.slides && lessons.length < MOST) { lessons.push(blank({ title: r.title, slides_url: r.slides, kind: 'reading' })); added++; } });
    if (added) area.value = bad.join('\n'); tidy(); draw();
    say([added ? `${added} added to your lessons.` : '', twice ? `${twice} already in the list.` : '', info.list && info.list.more ? 'YouTube gives the first 15 videos of a playlist; paste the links of the others.' : '', !single && lists ? 'Paste a playlist link on its own.' : '', bad.length ? 'What is left in the box is not a link to YouTube, Google Slides or a PDF.' : '', note], !added); };
  el.querySelector('.cmfile input').onchange = async e => { const files = [...e.target.files]; e.target.value = ''; let no = 0;
    for (const file of files) { if (!/^(video\/(mp4|webm)|application\/pdf)$/.test(file.type) || file.size > 300 * 1048576 || lessons.length >= MOST) { no++; continue; } const s = await length(file); lessons.push(blank({ title: fileTitle(file.name), minutes: s ? mins(s) : 15, kind: file.type === 'application/pdf' ? 'reading' : 'lesson', _file: file, _sec: s })); }
    tidy(); draw(); say(no ? `${no} could not be added: choose mp4, webm or PDF files, at most 300 MB each.` : files.length ? 'The files go up when you save.' : '', !!no); };
  if (!old) { let d = null; try { d = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) {}
    if (d && d.u === u.id && Array.isArray(d.lessons) && Array.isArray(d.units) && d.units.length) { ['title', 'subject_id', 'grade', 'description'].forEach(k => { if (d[k]) f[k].value = d[k]; }); units = d.units; lessons = d.lessons; tidy(); say('Your unfinished course is back. Files have to be chosen again.'); } draw(); f.addEventListener('input', keep); }

  f.onsubmit = async e => { e.preventDefault(); if (busy) return; const m = el.querySelector('.cmsaved'), tell = x => { m.textContent = x; };
    if (!lessons.length) { say('Add at least one lesson', true); el.querySelector('.cmlinks').focus(); return; }
    const no = lessons.findIndex(l => !l.title.trim()); if (no >= 0) { tell('Give every lesson a title'); box.querySelector(`li[data-i="${no}"] .cmt`).focus(); return; }
    const birr = f.price ? Math.round((parseFloat(f.price.value) || 0) * 100) : 0; if (birr && !ways.length && !f.how.value.trim()) { tell('Write how families pay you'); f.how.focus(); return; }
    if (birr && !f.published.checked) { tell('Publish the course to set a price'); f.published.focus(); return; }
    busy = true; el.querySelector('.cmsave').disabled = true; tell('Saving…');
    try {
      const own = lessons.map(({ _file, _sec, _why, ...l }) => l), c = old ? old.course : null, sid = old ? c.subject_id : f.subject_id.value;
      const data = c ? { id, title: c.title, code: c.code, subject_id: c.subject_id, grade: c.grade, description: c.description, color: c.color, logo: c.logo, published: c.published, position: c.position || 0, meets: c.meets, syllabus: c.syllabus || {}, instructor_id: c.tutor_id, term_id: null }
        : { id: null, title: f.title.value.trim(), code: '', subject_id: sid, grade: f.grade.value.trim(), description: f.description.value.trim(), color: (sid && (ui.subj(sid) || {}).color) || '#1f3f99', published: !!(f.published && f.published.checked), position: 0, meets: '', syllabus: {}, instructor_id: u.id, term_id: null };
      const was = old ? old.lessons.map(x => ({ ...x, release_mode: !x.release_at ? 'now' : x.release_at === x.scheduled_at ? 'given' : 'at' })) : [];
      const cid = await store().saveCourseFull(data, [...(old ? old.units : []), ...units], [...was, ...own], old ? old.assignments : [], null);
      forget(); const failed = [], up = lessons.filter(l => l._file);
      for (let i = 0; i < up.length; i++) { const l = up[i]; tell(`Sending file ${i + 1} of ${up.length}: ${l.title}`);
        try { const fid = await store().uploadFile({ kind: l._file.type === 'application/pdf' ? 'pdf' : 'video', blob: l._file, title: l.title.slice(0, 120), seconds: l._sec, lessonId: l.id }); await store().setFilePublished(fid && fid.id ? fid.id : fid, true); } catch (er) { failed.push([l, ui.err(er)]); } }
      let free = ''; if (f.free && f.free.checked) { try { await store().setFreePreview(lessons[0].id, true); } catch (er) { free = ui.err(er); } }
      // the price comes first, so nobody joins at once before it is set
      try { if (birr) await store().setCoursePrice(cid, birr, f.how.value.trim()); if (data.published && inst && !inst.hidden && f.instant.checked) await store().setCourseInstant(cid, true); } catch (er) { free = [free, ui.err(er)].filter(Boolean).join(' '); }
      if (!el.isConnected) return;
      const open = data.published;
      el.innerHTML = D.head(old ? 'Lessons added' : open ? 'Your course is open' : 'Your course is saved', E(data.title)) + `<section class="panel cmdone">
        <p>${lessons.length} lesson${lessons.length === 1 ? '' : 's'} in ${units.length} week${units.length === 1 ? '' : 's'}.${old ? '' : open ? ' Families can find it on your page and in Find a tutor.' : ' It is a draft: only you can see it.'}</p>
        ${failed.length ? `<div class="badbox"><b>These files did not go up:</b><ul>${failed.map(([l, w]) => `<li>${E(l.title)}: ${E(w)}</li>`).join('')}</ul><p>The lessons are saved. Add the files again in the full editor.</p></div>` : ''}${free ? `<p class="badbox">${E(free)}</p>` : ''}
        <div class="row"><a class="btn y" href="#course-${E(cid)}">Open the course</a><a class="btn ghost" href="#my/tutors/courses/${E(cid)}">Students and fee</a>${open ? '<button type="button" class="btn ghost cmshare">Share it</button>' : ''}<a class="btn ghost" href="#course-edit-${E(cid)}">Add notes and labs</a></div></section>`;
      const s = el.querySelector('.cmshare'); if (s) s.onclick = () => ui.share('tutor-course/' + cid, data.title, u.full_name);
    } catch (er) { busy = false; const b = el.querySelector('.cmsave'); if (b) b.disabled = false; tell(ui.err(er)); } };
};
})();
