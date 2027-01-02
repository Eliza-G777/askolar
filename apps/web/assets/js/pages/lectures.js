/* Lecture Hall: school courses that work like university courses.
   #course-<id>[/lectures|/assignments|/announcements|/syllabus]   course home with tabs
   #lesson-<course>-<lesson>                                       the lecture theatre: slides, recording, notes, transcript, Q&A
   #course-edit-<id|new>                                           the course editor: details, syllabus, weeks, lectures, assignments
   #lectures[/<yyyy-mm-dd>]                                        this week's lectures in every course (the timetable) */
(() => {
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store, ico = (n, c) => STEM.ico ? STEM.ico(n, c) : '';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const cc = c => c && c.subject_id && (subj(c.subject_id) || {}).color ? subj(c.subject_id).color : ((c && c.color) || '#1b3a8c');
const me = () => STEM.state.user || {};
const canEdit = c => c.tutor_id ? me().role === 'admin' || (me().role === 'tutor' && c.tutor_id === me().id) : ui.isStaff() && (me().role === 'admin' || c.created_by === me().id || (!!c.school_id && c.school_id === me().school_id) || (c.school_id === undefined && me().role === 'teacher'));
const KIND = Object.fromEntries(STEM.LECTURE_KINDS);
const KICO = { lecture: 'megaphone', lesson: 'book', tutorial: 'users', lab: 'flask', reading: 'file' };

// ---------- small text helpers ----------
const embedURL = u => { u = String(u || '').trim(); if (!/^https:\/\//i.test(u)) return '';
  const y = /(?:youtube\.com\/(?:watch\?v=|embed\/|shorts\/)|youtu\.be\/)([\w-]{6,})/i.exec(u); if (y) return `https://www.youtube-nocookie.com/embed/${y[1]}`;
  const g = /docs\.google\.com\/presentation\/d\/([\w-]+)/i.exec(u); if (g) return `https://docs.google.com/presentation/d/${g[1]}/embed`;
  return u; };
// a little Markdown: # headings, **bold**, _italic_, `code`, [links](https://…), lists and numbered steps
const inline = s => E(s).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>').replace(/(^|\W)_(.+?)_(?=\W|$)/g, '$1<i>$2</i>').replace(/`([^`]+)`/g, '<code>$1</code>')
  .replace(/\[([^\]]+)\]\((https:\/\/[^)\s]+)\)/g, (m, t, h) => `<a href="${h}" target="_blank" rel="noopener">${t} ↗</a>`);
const md = t => { let out = '', list = null; const close = () => { if (list) { out += `</${list}>`; list = null; } };
  String(t || '').split('\n').forEach(raw => { const l = raw.trim(); if (!l) { close(); return; }
    let m;
    if ((m = /^(#{1,3})\s+(.*)$/.exec(l))) { close(); const n = Math.min(4, m[1].length + 1); out += `<h${n}>${inline(m[2])}</h${n}>`; return; }
    if ((m = /^(\d+)[.)]\s+(.*)$/.exec(l)) || (m = /^[-•*]\s+(.*)$/.exec(l))) { const type = /^\d/.test(l) ? 'ol' : 'ul'; if (list !== type) { close(); out += `<${type}>`; list = type; } out += `<li>${inline(m[m.length - 1])}</li>`; return; }
    close(); out += `<p>${inline(l)}</p>`; });
  close(); return out; };
const resources = t => { const rows = String(t || '').split('\n').map(l => l.trim()).filter(Boolean).map(l => { const [a, b] = l.includes('|') ? l.split('|').map(x => x.trim()) : [l, l];
  return /^https:\/\//i.test(b) ? `<li><a href="${E(b)}" target="_blank" rel="noopener">${ico('link')}${E(a)}</a></li>` : `<li>${ico('file')}${E(a)}</li>`; });
  return rows.length ? `<section class="lhcard"><h3>${ico('bookmark')} Readings and resources</h3><ul class="lhres">${rows.join('')}</ul></section>` : ''; };
const when = v => { if (!v) return ''; return STEM.fmt.date(v, { weekday: 'short', day: 'numeric', month: 'short' }) + ', ' + STEM.fmt.time(v); };
const hm = v => STEM.fmt.time(v);
const ago = v => { const s = (Date.now() - new Date(v)) / 1000; return s < 90 ? 'just now' : s < 3600 ? Math.round(s / 60) + ' min ago' : s < 86400 ? Math.round(s / 3600) + ' h ago' : fmtDate(v); };
const local = v => { if (!v) return ''; const d = new Date(v); if (isNaN(d)) return ''; const p = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`; };
const splitSlides = t => String(t || '').split(/\n\s*---+\s*\n/).map(x => x.trim()).filter(Boolean);
const numberOf = (outline, id) => { const kind = (outline.find(o => o.id === id) || {}).kind; return outline.filter(o => o.kind === kind).findIndex(o => o.id === id) + 1; };
const label = (o, outline) => `${KIND[o.kind] || 'Lesson'} ${numberOf(outline, o.id)}`;
const groups = (units, outline) => { const g = units.map(u => ({ u, items: outline.filter(o => o.unit_id === u.id) })); const rest = outline.filter(o => !o.unit_id || !units.some(u => u.id === o.unit_id));
  return rest.length ? g.concat([{ u: { id: '', title: units.length ? 'More' : 'Lectures', summary: '' }, items: rest }]) : g; };

/* ================= Course home ================= */
const TABS = [['overview', 'Overview', 'grid'], ['lectures', 'Lectures', 'megaphone'], ['assignments', 'Assignments', 'file'], ['announcements', 'Announcements', 'bell'], ['syllabus', 'Syllabus', 'book']];
STEM.pages.push({
  name: 'course', roles: ['student', 'teacher', 'admin', 'educator', 'tutor'],
  match: r => { const m = /^course-([0-9a-f-]{36})(?:\/(\w+))?$/i.exec(r); return m && UUID.test(m[1]) ? { id: m[1], tab: TABS.some(t => t[0] === m[2]) ? m[2] : 'overview' } : null; },
  async render(el, { id, tab }) {
    let d; try { d = await store().getCourse(id); } catch (e) {
      // a tutor's course without a place: show what it is and how to ask for a place
      const tc = store().tutorCoursePage && await store().tutorCoursePage(id).catch(() => null); if (tc) { location.replace('#tutor-course/' + id); return; }
      el.innerHTML = ui.band('Course not found') + '<div class="band"><div class="wrap"><a href="#learn">All courses</a></div></div>'; return; }
    const { course: c, assignments, units, outline, teachers } = d, edit = canEdit(c), col = cc(c);
    const [prog, subs, news, terms] = await Promise.all([store().myLessonProgress(), store().mySubmissions().catch(() => []), store().courseAnnouncements(id), c.term_id && store().listTerms ? store().listTerms(c.school_id).catch(() => []) : []]);
    const done = new Set(prog.filter(p => p.course_id === id).map(p => p.lesson_id)), term = (terms || []).find(t => t.id === c.term_id);
    const now = Date.now(), next = outline.find(o => o.scheduled_at && new Date(o.scheduled_at).getTime() + (o.minutes || 45) * 6e4 > now);
    const resume = outline.find(o => o.open && !done.has(o.id)), openN = outline.filter(o => o.open).length;
    const thisUnit = units.filter(u => u.starts_on && u.starts_on <= new Date().toISOString().slice(0, 10)).pop() || units[0];
    const instructor = teachers[c.instructor_id], tutors = !c.tutor_id ? '#learn' : me().role === 'tutor' ? '#my/tutors/courses' : me().role === 'student' ? '#my/tutors/places' : '#learn';
    const sub = aid => subs.find(s => s.assignment_id === aid);
    const row = o => { const st = done.has(o.id) ? 'done' : o.open ? 'open' : 'locked';
      const inner = `<span class="lhk">${ico(st === 'done' ? 'check' : st === 'locked' ? 'key' : KICO[o.kind] || 'book')}</span><span class="lhrt"><b>${E(o.title)}</b><small>${E(label(o, outline))} · ${o.minutes || 45} min${o.scheduled_at ? ' · ' + E(when(o.scheduled_at)) : ''}${o.room ? ' · ' + E(o.room) : ''}${o.lecturer_id && o.lecturer_id !== c.instructor_id && teachers[o.lecturer_id] ? ' · ' + E(teachers[o.lecturer_id]) : ''}</small></span>
        <span class="lhst">${st === 'done' ? 'Attended' : st === 'open' ? (edit && o.release_at && new Date(o.release_at) > now ? 'Opens ' + E(when(o.release_at)) + ' for students' : 'Open') : 'Opens ' + E(when(o.release_at))}</span>`;
      return st === 'locked' ? `<li class="lhrow locked" aria-disabled="true">${inner}</li>` : `<li class="lhrow ${st}"><a href="#lesson-${E(id)}-${E(o.id)}">${inner}</a></li>`; };
    const weeks = () => groups(units, outline).map(({ u, items }) => `<section class="lhweek ${thisUnit && u.id === thisUnit.id ? 'now' : ''}"><header><div><h3>${E(u.title)}</h3>${u.summary ? `<p>${E(u.summary)}</p>` : ''}</div>${u.starts_on ? `<small>${thisUnit && u.id === thisUnit.id ? '<b>This week</b> · ' : ''}From ${E(fmtDate(u.starts_on))}</small>` : ''}</header>
      <ol class="lhlist">${items.map(row).join('') || '<li class="empty">Nothing here yet.</li>'}</ol></section>`).join('') || '<p class="empty">No lectures yet.</p>';
    const syl = c.syllabus || {}, sylHTML = full => STEM.SYLLABUS_FIELDS.filter(([k]) => syl[k]).slice(0, full ? 9 : 2).map(([k, t]) => `<section class="lhcard"><h3>${E(t)}</h3><div class="lhmd">${md(full ? syl[k] : String(syl[k]).split('\n').slice(0, 5).join('\n'))}</div></section>`).join('');
    const asgHTML = () => assignments.length ? `<div class="alist">${assignments.map(a => { const s = sub(a.id);
      return `<a class="acard" href="#assignment-${E(a.id)}"><b>${E(a.title)}</b><small>${a.points} points${a.due_date ? ' · Due ' + fmtDate(a.due_date) : ''}${a.published ? '' : ' · hidden'}</small>${edit ? '<span class="badge soft">Mark work →</span>' : s ? (s.grade != null ? `<span class="badge ok">Graded ${s.grade}/${a.points}</span>` : '<span class="badge">Submitted</span>') : '<span class="badge soft">Not submitted</span>'}</a>`; }).join('')}</div>` : '<p class="empty">No assignments in this course.</p>';
    const newsHTML = list => list.map(a => `<article class="lhnews ${a.pinned ? 'pin' : ''}"><header><b>${a.pinned ? ico('pin') : ''}${E(a.title)}</b><small>${E(ago(a.created_at))}</small></header><div class="lhmd">${md(a.body)}</div>${edit ? `<button class="btn ghost sm delnews" data-id="${E(a.id)}">Delete</button>` : ''}</article>`).join('');
    const panes = {
      overview: `<div class="lhgrid"><div class="lhcol">
          ${next ? `<a class="lhnext" href="${next.open ? `#lesson-${E(id)}-${E(next.id)}` : `#course-${E(id)}/lectures`}"><small>${new Date(next.scheduled_at) <= now ? 'Happening now' : 'Next class'}</small><b>${E(next.title)}</b><span>${ico('clock')} ${E(when(next.scheduled_at))}${next.room ? ' · ' + ico('pin') + ' ' + E(next.room) : ''}</span></a>` : ''}
          ${thisUnit ? `<section class="lhcard"><h3>${ico('calendar')} ${E(thisUnit.title)}</h3>${thisUnit.summary ? `<p class="muted">${E(thisUnit.summary)}</p>` : ''}<ol class="lhlist">${outline.filter(o => o.unit_id === thisUnit.id).map(row).join('')}</ol><a class="more" href="#course-${E(id)}/lectures">All weeks ${ico('arrow')}</a></section>` : ''}
          ${news.length ? `<section class="lhcard"><h3>${ico('megaphone')} Latest announcement</h3>${newsHTML(news.slice(0, 1))}<a class="more" href="#course-${E(id)}/announcements">All announcements ${ico('arrow')}</a></section>` : ''}
          ${c.description ? `<section class="lhcard"><h3>About this course</h3><div class="lhmd">${md(c.description)}</div></section>` : ''}
          ${(c.syllabus || {}).ai ? `<p class="note aiby">Drafted with AI, checked by <b data-noi18n>${E(c.syllabus.ai.by)}</b></p>` : ''}
        </div><aside class="lhcol">
          <section class="lhcard lhinfo"><h3>Course information</h3><dl>${c.code ? `<dt>Code</dt><dd>${E(c.code)}</dd>` : ''}${instructor ? `<dt>Instructor</dt><dd>${E(instructor)}</dd>` : ''}${term ? `<dt>Term</dt><dd>${E(term.name)}</dd>` : ''}${c.meets ? `<dt>Meets</dt><dd>${E(c.meets)}</dd>` : ''}${c.grade ? `<dt>For</dt><dd>${E(c.grade)}</dd>` : ''}<dt>Lectures</dt><dd>${outline.length} in ${units.length || 1} ${units.length === 1 ? 'unit' : 'units'}</dd></dl></section>
          ${sylHTML(false) ? `${sylHTML(false)}<a class="more lhmore" href="#course-${E(id)}/syllabus">Full syllabus: textbook, office hours, rules ${ico('arrow')}</a>` : ''}
        </aside></div>`,
      lectures: weeks(),
      assignments: asgHTML(),
      announcements: `${edit ? `<form class="card lhpost"><h3>Post an announcement</h3><label>Title<input name="title" maxlength="120" required></label><label>Message<textarea name="body" rows="3" maxlength="5000"></textarea></label><div class="row between"><label class="check"><input type="checkbox" name="pinned"> Pin to the top</label><button class="btn y">Post to the class</button></div><p class="note">Every student of the course gets a notification.</p></form>` : ''}${newsHTML(news) || '<p class="empty">No announcements yet.</p>'}`,
      syllabus: sylHTML(true) || `<p class="empty">The syllabus has not been written yet.${edit ? ` <a href="#course-edit-${E(id)}">Write it</a>` : ''}</p>`
    };
    el.innerHTML = `<div class="lhhero" style="--c:${E(col)}"><div class="wrap">
        <a class="lhback" href="${tutors}">${ico('arrow', 'flip')} ${c.tutor_id ? 'Tutor courses' : 'All courses'}</a>
        <div class="lhhead"><div>${STEM.logos ? STEM.logos.html(c.logo, col, c.subject_id, 'logo') : ''}<p class="lhkick">${[c.code, subj(c.subject_id).name, term && term.name].filter(Boolean).map(E).join(' · ')}${c.tutor_id ? ' · Tutor course' : ''}${c.published ? '' : ' · <b>Draft</b>'}</p>
          <h1>${E(c.title)}</h1><p class="lhmeta">${instructor ? `${ico('user')} ${E(instructor)}` : ''}${c.meets ? ` <span>${ico('clock')} ${E(c.meets)}</span>` : ''}</p></div>
          <div class="lhprog"><div class="ring" style="--p:${outline.length ? Math.round(100 * done.size / outline.length) : 0}"><b>${done.size}</b><small>of ${outline.length}</small></div><span>${openN < outline.length ? `${openN} open · ${outline.length - openN} coming` : 'lectures attended'}</span>
            ${resume ? `<a class="btn y" href="#lesson-${E(id)}-${E(resume.id)}">${done.size ? 'Continue' : 'Start'}: ${E(resume.title)}</a>` : ''}</div></div>
        ${edit ? `<div class="row lhstaff"><a class="btn sm" href="#course-edit-${E(id)}">${ico('edit')} Edit course</a>${c.tutor_id && me().role === 'tutor' ? `<a class="btn ghost sm" href="#my/tutors/courses/${E(id)}">${ico('users')} Students</a>` : ''}<a class="btn ghost sm" href="#course-report-${E(id)}">${ico('chart')} Progress report</a><button class="btn ghost sm del">${ico('trash')} Delete</button></div>` : ''}
        <nav class="lhtabs" role="tablist">${TABS.map(([k, t, i]) => `<a role="tab" aria-selected="${k === tab}" class="${k === tab ? 'on' : ''}" href="#course-${E(id)}${k === 'overview' ? '' : '/' + k}">${ico(i)} ${t}${k === 'announcements' && news.length ? ` <span class="ct">${news.length}</span>` : k === 'assignments' && assignments.length ? ` <span class="ct">${assignments.length}</span>` : ''}</a>`).join('')}</nav>
      </div></div>
      <div class="band lhbody" style="--c:${E(col)}"><div class="wrap">${panes[tab]}</div></div>`;
    const del = el.querySelector('.del');
    if (del) del.onclick = async () => { if (!await ui.confirm('Delete this course with all its lectures, assignments, questions and student work?', 'Delete', true)) return; try { await store().deleteCourse(id); ui.toast('Course deleted'); STEM.at.hash = tutors.slice(1); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    const post = el.querySelector('.lhpost');
    if (post) post.onsubmit = async e => { e.preventDefault(); try { await store().postAnnouncement(id, { title: post.title.value, body: post.body.value, pinned: post.pinned.checked }); ui.toast('Posted. Students have been told.'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
    el.querySelectorAll('.delnews').forEach(b => b.onclick = async () => { if (!await ui.confirm('Delete this announcement?', 'Delete', true)) return; try { await store().deleteAnnouncement(b.dataset.id); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  }
});

/* ================= The lecture theatre ================= */
STEM.pages.push({
  name: 'lesson', roles: ['student', 'teacher', 'admin', 'educator', 'tutor'],
  match: r => { if (!r.startsWith('lesson-')) return null; const rest = r.slice(7); return UUID.test(rest.slice(0, 36)) && rest[36] === '-' ? { cid: rest.slice(0, 36), lid: rest.slice(37) } : null; },
  async render(el, { cid, lid }) {
    let d; try { d = await store().getCourse(cid); } catch (e) { el.innerHTML = ui.band('Lecture not found'); return; }
    const { course: c, lessons, units, outline, teachers } = d, edit = canEdit(c), col = cc(c);
    const o = outline.find(x => x.id === lid), l = lessons.find(x => x.id === lid);
    if (!o) { el.innerHTML = ui.band('Lecture not found') + `<div class="band"><div class="wrap"><a href="#course-${E(cid)}">Back to the course</a></div></div>`; return; }
    const unit = units.find(u => u.id === o.unit_id), i = outline.indexOf(o), prev = outline.slice(0, i).reverse().find(x => x.open), next = outline.slice(i + 1).find(x => x.open);
    const crumbs = `<nav class="lhcrumb"><a href="#course-${E(cid)}">${E(c.code || c.title)}</a>${unit ? ` › <a href="#course-${E(cid)}/lectures">${E(unit.title.split(':')[0])}</a>` : ''} › <span>${E(label(o, outline))}</span></nav>`;
    if (!l) {   // not released yet: the database did not send its content
      el.innerHTML = `<div class="band lhlocked" style="--c:${E(col)}"><div class="wrap">${crumbs}<div class="clsbox"></div><div class="lhlock">${ico('key')}<h2>${E(o.title)}</h2><p>This ${E((KIND[o.kind] || 'lecture').toLowerCase())} opens on <b>${E(when(o.release_at))}</b>.</p>${o.scheduled_at ? `<p class="muted">${ico('clock')} ${E(when(o.scheduled_at))}${o.room ? ' · ' + E(o.room) : ''}</p>` : ''}<a class="btn" href="#course-${E(cid)}/lectures">See all lectures</a></div></div></div>`;
      if (STEM.classroom) STEM.classroom.mount(el.querySelector('.clsbox'), { lid, title: o.title });
      return;
    }
    const [prog, note, lexams] = await Promise.all([store().myLessonProgress(), store().lectureNote(lid).catch(() => null), l.exam_id ? store().listExams().catch(() => []) : []]);
    const done = new Set(prog.map(p => p.lesson_id)), lab = l.lab_id && STEM.state.labs.find(x => x.id === l.lab_id), exam = (lexams || []).find(e => e.id === l.exam_id && (e.published || edit));
    const slides = splitSlides(l.slides), vid = embedURL(l.video_url), deck = embedURL(l.slides_url);
    const stages = [slides.length && ['slides', 'Slides', 'layers'], vid && ['video', 'Recording', 'eye'], deck && ['deck', 'Slide deck', 'image'], ['notes', 'Lecture notes', 'book'], l.transcript && ['transcript', 'Transcript', 'list']].filter(Boolean);
    const lecturer = teachers[l.lecturer_id] || teachers[c.instructor_id];
    el.innerHTML = `<div class="lhtheatre" style="--c:${E(col)}"><div class="wrap">
      ${crumbs}<div class="clsbox"></div><div class="stdbox"></div>
      <header class="lhth"><div><p class="lhkick">${E(label(o, outline))}${unit ? ' · ' + E(unit.title) : ''}</p><h1>${E(l.title)}</h1>
        <p class="lhmeta">${lecturer ? `${ico('user')} ${E(lecturer)}` : ''}${l.scheduled_at ? ` <span>${ico('calendar')} ${E(when(l.scheduled_at))}</span>` : ''}${l.room ? ` <span>${ico('pin')} ${E(l.room)}</span>` : ''} <span>${ico('clock')} ${l.minutes} min</span></p></div>
        <div class="row tight"><button type="button" class="btn ghost lhfocusb" aria-pressed="false">${ico('eye')} Focus</button><button class="btn ${done.has(lid) ? 'ghost' : 'y'} mk">${done.has(lid) ? ico('check') + ' Attended' : 'Mark as attended'}</button></div></header>
      <div class="lhstagegrid"><div class="lhmain">
        <div class="lhstage"><div class="lhstabs" role="tablist">${stages.map(([k, t, ic], n) => `<button role="tab" data-k="${k}" aria-selected="${n === 0}" class="${n === 0 ? 'on' : ''}">${ico(ic)} ${t}</button>`).join('')}</div>
          ${slides.length ? `<div class="lhpane" data-k="slides"><div class="lhdeck" tabindex="0" aria-label="Slides: use the arrow keys">${slides.map((s, n) => `<section class="lhslide ${n ? '' : 'on'}" aria-hidden="${!!n}"><div class="lhmd">${md(s)}</div></section>`).join('')}</div>
            <div class="lhdeckbar"><button class="btn ghost sm sprev" aria-label="Previous slide">←</button><span class="sno">1 / ${slides.length}</span><button class="btn ghost sm snext" aria-label="Next slide">→</button><button class="btn ghost sm sfull">${ico('image')} Full screen</button></div></div>` : ''}
          ${vid ? `<div class="lhpane" data-k="video" hidden><div class="embed video">${STEM.lowData.hold(`<iframe src="${E(vid)}" title="${E(l.title)}" loading="lazy" allowfullscreen allow="encrypted-media; picture-in-picture" referrerpolicy="strict-origin-when-cross-origin"></iframe>`, vid, 'Play video')}</div></div>` : ''}
          ${deck ? `<div class="lhpane" data-k="deck" hidden><div class="embed video">${STEM.lowData.hold(`<iframe src="${E(deck)}" title="Slides: ${E(l.title)}" loading="lazy" allowfullscreen referrerpolicy="strict-origin-when-cross-origin"></iframe>`, deck, 'Show slides')}</div><p class="note"><a href="${E(l.slides_url)}" target="_blank" rel="noopener">Open the slides in a new tab ↗</a></p></div>` : ''}
          <div class="lhpane lhmd lhnotes" data-k="notes" ${stages[0][0] === 'notes' ? '' : 'hidden'}>${md(l.body) || '<p class="muted">No written notes for this lecture.</p>'}</div>
          ${l.transcript ? `<div class="lhpane lhtrans" data-k="transcript" hidden>${md(l.transcript)}</div>` : ''}
        </div>
        ${l.takeaways ? `<section class="lhcard lhkey"><h3>${ico('star')} Key points</h3><div class="lhmd">${md(l.takeaways)}</div></section>` : ''}
        ${lab || exam ? `<div class="lhlinks">${lab ? `<a class="linkcard lablink" href="#${E(lab.id)}" style="--c:${E(subj(lab.subject_id).color)}"><small>Lab for this lecture</small><b>${E(lab.title)}</b><span>Open the lab →</span></a>` : ''}${exam ? `<a class="linkcard" href="#exam-${E(exam.id)}" style="--c:#5a3fa8"><small>Check your understanding</small><b>${E(exam.title)}</b><span>Take the quiz →</span></a>` : ''}</div>` : ''}
        ${lab && STEM.state.user ? '<div class="labres"></div>' : ''}
        <section class="lqbox" hidden></section>
        ${resources(l.resources)}
        <section class="lhcard lhqa"><div class="row between"><h3>${ico('message')} Questions and answers</h3><button class="btn ghost sm qarefresh">Refresh</button></div>
          <form class="lhask"><textarea name="q" rows="2" maxlength="2000" placeholder="${edit ? 'Post a question for the class, or answer below' : 'Ask about this lecture. Your classmates can see it; your teacher answers.'}" aria-label="Your question"></textarea><button class="btn y sm">Ask</button></form>
          <div class="lhqlist"><p class="note">Loading questions…</p></div></section>
        <div class="row between lnav"><div>${prev ? `<a class="btn ghost" href="#lesson-${E(cid)}-${E(prev.id)}">← ${E(prev.title)}</a>` : ''}</div>
          <div class="row"><button class="btn ghost askl">${ico('spark')} Ask the AI tutor</button>${next ? `<a class="btn" href="#lesson-${E(cid)}-${E(next.id)}">${E(next.title)} →</a>` : `<a class="btn" href="#course-${E(cid)}">Back to the course</a>`}</div></div>
      </div>
      <aside class="lhside">
        <section class="lhcard lhmynotes"><h3>${ico('pen')} My notes</h3><textarea rows="8" maxlength="20000" placeholder="Only you can see these. They save as you type." aria-label="My notes on this lecture">${E((note || {}).body || '')}</textarea><small class="muted nst">${note && note.updated_at ? 'Saved ' + E(ago(note.updated_at)) : 'Private to you'}</small></section>
        <section class="lhcard lhout"><h3><a href="#course-${E(cid)}/lectures">${E(c.code || c.title)} lectures</a></h3>
          ${groups(units, outline).map(({ u, items }) => `<div class="lhog"><small>${E(u.title)}</small><ol>${items.map(x => `<li class="${x.id === lid ? 'cur' : ''} ${done.has(x.id) ? 'done' : ''} ${x.open ? '' : 'locked'}">${x.open ? `<a href="#lesson-${E(cid)}-${E(x.id)}">` : '<span>'}<i>${done.has(x.id) ? '✓' : x.open ? '' : '🔒'}</i>${E(x.title)}${x.open ? '</a>' : '</span>'}</li>`).join('')}</ol></div>`).join('')}</section>
      </aside></div></div></div>`;

    if (STEM.classroom) STEM.classroom.mount(el.querySelector('.clsbox'), { lid, slides: l.slides, title: l.title });
    // the lab: remember the lecture it was opened from, so what the student finds can be saved to it
    const labLink = el.querySelector('.lablink'); if (labLink) labLink.addEventListener('click', () => { try { sessionStorage.setItem('askolarLabFor', JSON.stringify({ lab: l.lab_id, lesson: lid, course: cid, title: l.title })); } catch (e) {} });
    const labBox = el.querySelector('.labres'); if (labBox) STEM.loadScript('assets/js/space/lab-results.js').then(() => STEM.labResults.lesson(labBox, { lessonId: lid, title: l.title, staff: edit })).catch(() => {});
    // questions of every kind inside the lesson (space/lesson-questions.js)
    const lq = el.querySelector('.lqbox'); if (STEM.state.user) STEM.teach('questions', 'store-questions', 'lesson-questions').then(() => { if (!lq.isConnected) return; lq.hidden = false; return STEM.questionSet(lq, { lesson: lid, edit, about: () => ({ subject_id: c.subject_id, grade: c.grade, topic: l.title }) }); }).catch(() => { lq.hidden = true; });
    if (STEM.studio) STEM.studio.lessonExtras(el.querySelector('.stdbox'), { lid, cid, edit, title: l.title });
    // Focus: only the lecture; notes and questions stay under it. Remembered in this browser; Esc leaves it.
    const fb = el.querySelector('.lhfocusb'), fset = on => { document.body.classList.toggle('lhfocus', on); fb.setAttribute('aria-pressed', on); fb.lastChild.textContent = on ? ' Leave focus' : ' Focus'; try { sessionStorage.setItem('askolarFocus', on ? '1' : ''); } catch (e) {} };
    fb.onclick = () => fset(!document.body.classList.contains('lhfocus')); try { if (sessionStorage.getItem('askolarFocus')) fset(true); } catch (e) {}
    STEM.leaveFocus = () => document.body.classList.remove('lhfocus');
    document.addEventListener('keydown', function esc(e) { if (!document.body.contains(fb)) { document.removeEventListener('keydown', esc); document.body.classList.remove('lhfocus'); return; } if (e.key === 'Escape' && document.body.classList.contains('lhfocus') && !document.fullscreenElement) fset(false); });
    if (STEM.readHelp) STEM.readHelp(el.querySelector('.lhmain'), el.querySelectorAll('.lhnotes,.lhtrans,.lhkey .lhmd'), l.title).catch(() => {});   // tap a sentence for help
    // stage tabs
    const show = k => { el.querySelectorAll('.lhstabs button').forEach(b => { const on = b.dataset.k === k; b.classList.toggle('on', on); b.setAttribute('aria-selected', on); }); el.querySelectorAll('.lhpane').forEach(p => p.hidden = p.dataset.k !== k); };
    el.querySelectorAll('.lhstabs button').forEach(b => b.onclick = () => show(b.dataset.k)); show(stages[0][0]);
    // slides: buttons, arrow keys, swipe and full screen
    const deckEl = el.querySelector('.lhdeck');
    if (deckEl) { let at = 0; const all = [...deckEl.querySelectorAll('.lhslide')], go = n => { at = Math.max(0, Math.min(all.length - 1, n)); all.forEach((s, k) => { s.classList.toggle('on', k === at); s.setAttribute('aria-hidden', k !== at); }); el.querySelector('.sno').textContent = `${at + 1} / ${all.length}`; };
      el.querySelector('.sprev').onclick = () => go(at - 1); el.querySelector('.snext').onclick = () => go(at + 1);
      deckEl.onclick = e => { if (!e.target.closest('a')) go(e.offsetX < deckEl.clientWidth / 3 ? at - 1 : at + 1); };
      deckEl.onkeydown = e => { if (['ArrowRight', 'PageDown', ' '].includes(e.key)) { e.preventDefault(); go(at + 1); } if (['ArrowLeft', 'PageUp'].includes(e.key)) { e.preventDefault(); go(at - 1); } };
      let x0 = null; deckEl.addEventListener('touchstart', e => { x0 = e.touches[0].clientX; }, { passive: true }); deckEl.addEventListener('touchend', e => { if (x0 == null) return; const dx = e.changedTouches[0].clientX - x0; if (Math.abs(dx) > 40) go(at + (dx < 0 ? 1 : -1)); x0 = null; });
      el.querySelector('.sfull').onclick = () => { const p = el.querySelector('.lhpane[data-k="slides"]'); if (document.fullscreenElement) document.exitFullscreen(); else if (p.requestFullscreen) p.requestFullscreen().then(() => deckEl.focus()).catch(() => {}); }; }
    // attended
    el.querySelector('.mk').onclick = async () => { try { if (done.has(lid)) await store().uncompleteLesson(lid); else { await store().completeLesson(lid, cid); ui.toast(next ? 'Marked as attended. On to the next one.' : 'All open lectures attended. Well done!'); } STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    el.querySelector('.askl').onclick = () => STEM.tutor && STEM.tutor.open({ subjectId: c.subject_id || null, labId: l.lab_id || null, context: `${c.code ? c.code + ' ' : ''}${c.title}, ${l.title}\n${l.takeaways || ''}\n${l.body || ''}` });
    // private notes, saved as you type
    const ta = el.querySelector('.lhmynotes textarea'), nst = el.querySelector('.nst'); let t = null;
    ta.oninput = () => { nst.textContent = 'Saving…'; clearTimeout(t); t = setTimeout(async () => { try { await store().saveLectureNote(lid, ta.value); nst.textContent = 'Saved just now'; } catch (e) { nst.textContent = ui.err(e); } }, 700); };
    // questions and answers
    const qbox = el.querySelector('.lhqlist');
    const drawQA = async () => { const list = await store().lectureQA(lid);
      qbox.innerHTML = list.length ? list.map(q => `<article class="lhq ${q.pinned ? 'pin' : ''} ${q.hidden ? 'hid' : ''}" data-id="${E(q.id)}"><header><b>${E(q.author_name)}</b><small>${E(ago(q.created_at))}${q.pinned ? ' · pinned' : ''}${q.hidden ? ' · hidden from students' : ''}</small></header><p>${E(q.body)}</p>
        ${q.answer ? `<div class="lha"><small>${ico('check')} Answer${q.answerer_name ? ' from ' + E(q.answerer_name) : ''}</small><div class="lhmd">${md(q.answer)}</div></div>` : ''}
        <footer><button class="btn ghost sm vote ${q.voted ? 'on' : ''}" ${q.mine ? 'disabled title="Your own question"' : ''}>${ico('up')} ${q.voted ? 'You too' : 'I have this question too'}${q.votes ? ` · ${q.votes}` : ''}</button>
          ${edit ? `<button class="btn ghost sm ans">${q.answer ? 'Edit answer' : 'Answer'}</button><button class="btn ghost sm pin">${q.pinned ? 'Unpin' : 'Pin'}</button><button class="btn ghost sm hide">${q.hidden ? 'Show' : 'Hide'}</button>` : ''}${q.mine || edit ? '<button class="btn ghost sm qdel">Delete</button>' : ''}</footer></article>`).join('')
        : '<p class="empty">No questions yet. Ask the first one: if you are wondering, others are too.</p>';
      qbox.querySelectorAll('.lhq').forEach(a => { const id = a.dataset.id, q = list.find(x => x.id === id), act = f => async () => { try { await f(); await drawQA(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
        const v = a.querySelector('.vote'); if (v) v.onclick = act(() => store().voteLecture(id, !q.voted));
        const p = a.querySelector('.pin'); if (p) p.onclick = act(() => store().pinLecture(id, !q.pinned));
        const h = a.querySelector('.hide'); if (h) h.onclick = act(() => store().hideLecture(id, !q.hidden));
        const x = a.querySelector('.qdel'); if (x) x.onclick = async () => { if (await ui.confirm('Delete this question?', 'Delete', true)) act(() => store().deleteLectureQ(id))(); };
        const an = a.querySelector('.ans'); if (an) an.onclick = () => { if (a.querySelector('.ansform')) return; const f = document.createElement('form'); f.className = 'ansform';
          f.innerHTML = `<textarea rows="3" maxlength="4000" aria-label="Your answer">${E(q.answer || '')}</textarea><div class="row end"><button type="button" class="btn ghost sm cx">Cancel</button><button class="btn y sm">Save answer</button></div>`;
          a.querySelector('footer').before(f); f.querySelector('textarea').focus(); f.querySelector('.cx').onclick = () => f.remove();
          f.onsubmit = e => { e.preventDefault(); act(() => store().answerLecture(id, f.querySelector('textarea').value))(); }; }; }); };
    el.querySelector('.qarefresh').onclick = drawQA;
    const ask = el.querySelector('.lhask'); ask.onsubmit = async e => { e.preventDefault(); try { await store().askLecture(lid, cid, ask.q.value); ask.q.value = ''; ui.toast('Question posted'); await drawQA(); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
    drawQA().catch(() => { qbox.innerHTML = '<p class="note">Questions are not available right now.</p>'; });
  }
});

/* ================= The course editor ================= */
const blankLesson = unit => ({ title: '', kind: 'lecture', unit_id: unit || null, minutes: 45, body: '', video_url: '', slides_url: '', slides: '', transcript: '', takeaways: '', resources: '', lab_id: '', exam_id: null, room: '', lecturer_id: null, scheduled_at: null, release_at: null, release_mode: 'now', _open: true });
STEM.pages.push({
  name: 'course-edit', match: r => r.startsWith('course-edit-') ? { id: r.slice(12) } : null, roles: ['teacher', 'admin', 'educator', 'tutor'],
  async render(el, { id }) {
    let c = { title: '', code: '', subject_id: STEM.state.subjects[0] ? STEM.state.subjects[0].id : '', grade: '', description: '', color: '#1f3f99', published: false, position: 0, meets: '', syllabus: {}, instructor_id: me().id, term_id: null, school_id: me().role === 'educator' || me().role === 'tutor' ? null : me().school_id, tutor_id: me().role === 'tutor' ? me().id : null };
    let units = [], lessons = [], asg = [], sections = [];
    if (id !== 'new') { try { const d = await store().getCourse(id); c = d.course; units = d.units.map(u => ({ ...u })); sections = d.sections.slice(); asg = d.assignments.map(x => ({ ...x }));
      lessons = d.lessons.map(x => ({ ...x, release_mode: !x.release_at ? 'now' : x.release_at === x.scheduled_at ? 'given' : 'at' })); } catch (e) { el.innerHTML = ui.band('Course not found'); return; }
      if (!canEdit(c)) { el.innerHTML = ui.band('Only the course\'s teachers can edit it') + `<div class="band"><div class="wrap"><a href="#course-${E(id)}">Back to the course</a></div></div>`; return; } }
    if (!units.length && id === 'new') units.push({ id: STEM.newId(), title: 'Week 1', summary: '', starts_on: null });
    if (!lessons.length) lessons.push(blankLesson(units[0] && units[0].id));
    const own = !!c.tutor_id, school = own ? null : c.school_id || (me().role === 'educator' ? null : me().school_id);   // own: a tutor's course, online and taught by the tutor alone
    const [exams, people, terms, secs] = await Promise.all([own ? [] : store().listExams().catch(() => []), own ? [] : store().listProfiles ? store().listProfiles().catch(() => []) : [],
      school && store().listTerms ? store().listTerms(school).catch(() => []) : [], school && store().listSections ? store().listSections(school).catch(() => []) : []]);
    const teachersList = people.filter(p => ['teacher', 'admin', 'educator'].includes(p.role) && (p.role === 'educator' ? p.id === me().id : !school || p.school_id === school || p.school_id === undefined));
    if (!teachersList.some(p => p.id === me().id) && STEM.state.user) teachersList.unshift(STEM.state.user);
    const tOpts = sel => `<option value="">—</option>${teachersList.map(p => `<option value="${E(p.id)}" ${p.id === sel ? 'selected' : ''}>${E(p.full_name || p.username)}</option>`).join('')}`;
    el.innerHTML = ui.band(id === 'new' ? 'New course' : 'Edit course', 'Organise the course in weeks. Each lecture can have slides, a recording, notes, a transcript, a lab and a quiz, and opens to students when you choose.') + `<div class="band"><div class="wrap lhedit">
      <form class="card editor cform"><h3 class="sec">Course</h3><div class="grid2">
        <label>Title<input name="title" required maxlength="160" placeholder="e.g. Mechanics"></label>
        <label>Course code<input name="code" maxlength="20" placeholder="e.g. PHYS 101"></label>
        <label>Subject<select name="subject_id"><option value="">General</option>${STEM.state.subjects.map(s => `<option value="${E(s.id)}">${E(s.name)}</option>`).join('')}</select></label>
        <label>For grade<input name="grade" maxlength="30" placeholder="e.g. Grade 11"></label>
        ${own ? '' : `<label>Instructor<select name="instructor_id">${tOpts(c.instructor_id)}</select></label>`}
        ${terms.length ? `<label>Term<select name="term_id"><option value="">—</option>${terms.map(t => `<option value="${E(t.id)}" ${t.id === c.term_id ? 'selected' : ''}>${E(t.name)}${t.is_current ? ' (current)' : ''}</option>`).join('')}</select></label>` : '<span></span>'}
        ${own ? `<label class="span2">When you teach<input name="meets" maxlength="160" placeholder="e.g. Saturdays, 10:00, online"></label>` : `<label class="span2">When and where it meets<input name="meets" maxlength="160" placeholder="e.g. Mon and Wed, 10:00–11:30 · Physics hall"></label>`}</div>
        ${own ? `<p class="note">${ico('shield')} Tutor courses are online. Everyone can read the title, the text about the course, the syllabus and the titles of your lectures; only students you give a place can open the lectures.</p>` : ''}
        ${secs.length ? `<fieldset class="lhsecs"><legend>Sections that take this course <small class="muted">(none ticked: the whole school)</small></legend>${secs.map(s => `<label class="check"><input type="checkbox" name="sec" value="${E(s.id)}" ${sections.includes(s.id) ? 'checked' : ''}> ${E(s.name)}${s.grade ? ' · ' + E(s.grade) : ''}</label>`).join('')}</fieldset>` : ''}
        <input name="color" type="hidden">
        <div class="field"><span class="flabel">Course logo</span><div class="logobox"></div></div>
        <label>About the course<textarea name="description" rows="3" maxlength="2000"></textarea></label>
        <label class="check"><input type="checkbox" name="published"> ${own ? 'Published (families can find it and ask for a place)' : 'Published (students can see it)'}</label></form>
      <details class="card lhsyl" ${Object.keys(c.syllabus || {}).length ? '' : 'open'}><summary><b>Syllabus</b> <small class="muted">What students read before the first lecture</small></summary>
        ${STEM.SYLLABUS_FIELDS.map(([k, t]) => `<label>${E(t)}<textarea data-syl="${k}" rows="3" maxlength="4000" placeholder="${k === 'grading' ? '- Problem sets: 20%\n- Final exam: 40%' : ''}">${E((c.syllabus || {})[k] || '')}</textarea></label>`).join('')}</details>
      <div class="row between"><h3 class="sec">Weeks and units</h3><button class="btn ghost addu">+ Add a week</button></div><ol class="qedit uni"></ol>
      <div class="row between"><h3 class="sec">Lectures and lessons</h3><button class="btn ghost addl">+ Add a lecture</button></div><ol class="qedit les"></ol>
      <div class="row between"><h3 class="sec">Assignments</h3><button class="btn ghost adda">+ Add assignment</button></div><ol class="qedit asg"></ol>
      <div class="row end lhsave"><a class="btn ghost" href="${id !== 'new' ? '#course-' + E(id) : own ? '#my/tutors/courses' : '#learn'}">Cancel</a><button class="btn y save">Save course</button></div>
    </div></div>`;
    const f = el.querySelector('.cform');
    ['title', 'code', 'subject_id', 'grade', 'description', 'color', 'meets'].forEach(k => f[k].value = c[k] || ''); f.published.checked = !!c.published;
    const lp = STEM.logos.picker(el.querySelector('.logobox'), { logo: c.logo || '', color: cc(c), subjectId: c.subject_id, withColor: false });
    f.subject_id.addEventListener('change', () => lp.setSubject(f.subject_id.value, cc({ subject_id: f.subject_id.value, color: c.color })));
    const labOpts = sel => `<option value="">None</option>${STEM.state.subjects.map(s => `<optgroup label="${E(s.name)}">${ui.labsOf(s.id, true).map(x => `<option value="${E(x.id)}" ${x.id === STEM.labNow(sel) ? 'selected' : ''}>${E(x.title)}</option>`).join('')}</optgroup>`).join('')}`;
    const examOpts = sel => `<option value="">None</option>${exams.map(e => `<option value="${E(e.id)}" ${e.id === sel ? 'selected' : ''}>${E(e.title)}${e.published ? '' : ' (draft)'}</option>`).join('')}`;
    const move = (arr, i, dlt, draw) => { const j = i + dlt; if (j < 0 || j >= arr.length) return; [arr[i], arr[j]] = [arr[j], arr[i]]; draw(); };
    const tools = (i, n) => `<div class="row tight"><button type="button" class="btn ghost sm up" ${i ? '' : 'disabled'} aria-label="Move up">↑</button><button type="button" class="btn ghost sm dn" ${i < n - 1 ? '' : 'disabled'} aria-label="Move down">↓</button><button type="button" class="btn ghost sm rm">Remove</button></div>`;
    const drawU = () => { const box = el.querySelector('.uni');
      box.innerHTML = units.map((u, i) => `<li class="card qitem" data-i="${i}"><div class="row between"><b>${E(u.title || 'Week ' + (i + 1))}</b>${tools(i, units.length)}</div>
        <div class="grid2"><label>Title<input class="ut" value="${E(u.title)}" maxlength="120" placeholder="Week ${i + 1}: …"></label><label>Starts on<input class="ud" type="date" value="${E(u.starts_on || '')}"></label></div>
        <label>Summary<input class="us" value="${E(u.summary || '')}" maxlength="1000"></label></li>`).join('') || '<p class="empty">No weeks. Lectures will be listed together.</p>';
      box.querySelectorAll('.qitem').forEach(li => { const i = +li.dataset.i, u = units[i];
        li.querySelector('.ut').oninput = e => { u.title = e.target.value; li.querySelector('b').textContent = u.title || 'Week ' + (i + 1); };
        li.querySelector('.ud').onchange = e => u.starts_on = e.target.value || null; li.querySelector('.us').oninput = e => u.summary = e.target.value;
        li.querySelector('.up').onclick = () => { move(units, i, -1, drawU); drawL(); }; li.querySelector('.dn').onclick = () => { move(units, i, 1, drawU); drawL(); };
        li.querySelector('.rm').onclick = () => { units.splice(i, 1); lessons.forEach(l => { if (l.unit_id === u.id) l.unit_id = null; }); drawU(); drawL(); }; });
      el.querySelector('.uni').dataset.n = units.length; };
    const drawL = () => { const box = el.querySelector('.les');
      box.innerHTML = lessons.map((l, i) => `<li class="card qitem lhlec" data-i="${i}"><div class="row between"><button type="button" class="lhtog" aria-expanded="${!!l._open}"><b>${E(l.title || 'New lecture')}</b> <small class="muted">${E(KIND[l.kind] || '')}${l.scheduled_at ? ' · ' + E(when(l.scheduled_at)) : ''}</small></button>${tools(i, lessons.length)}</div>
        <div class="lhlecbody" ${l._open ? '' : 'hidden'}>
        <div class="grid3"><label>Title<input class="lt" value="${E(l.title)}" maxlength="160"></label><label>Kind<select class="lk2">${STEM.LECTURE_KINDS.map(([k, t]) => `<option value="${k}" ${k === (l.kind || 'lesson') ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
          <label>Week<select class="lu"><option value="">—</option>${units.map((u, k) => `<option value="${E(u.id)}" ${u.id === l.unit_id ? 'selected' : ''}>${E(u.title || 'Week ' + (k + 1))}</option>`).join('')}</select></label>
          <label>Given on<input class="lsch" type="datetime-local" value="${E(local(l.scheduled_at))}"></label><label>Minutes<input class="lm" type="number" min="1" max="600" value="${l.minutes || 45}"></label>${own ? '' : `<label>Room<input class="lroom" value="${E(l.room || '')}" maxlength="60" placeholder="e.g. Physics hall"></label>
          <label>Lecturer<select class="llec">${tOpts(l.lecturer_id)}</select></label>`}
          <label>Students can open it<select class="lrel"><option value="now" ${l.release_mode === 'now' ? 'selected' : ''}>Now</option><option value="given" ${l.release_mode === 'given' ? 'selected' : ''}>When it is given</option><option value="at" ${l.release_mode === 'at' ? 'selected' : ''}>From a time I choose</option></select></label>
          <label class="lrelat" ${l.release_mode === 'at' ? '' : 'hidden'}>Opens at<input class="lra" type="datetime-local" value="${E(local(l.release_at))}"></label></div>
        <label>Slides <small class="muted">(one slide per block; put a line with --- between slides; # for a title, - for bullets, **bold**)</small><textarea class="lsl mono" rows="6" placeholder="# Title of the lecture&#10;---&#10;## First idea&#10;- a point&#10;- another point">${E(l.slides || '')}</textarea></label>
        <div class="grid2"><label>Recording (YouTube or https link)<input class="lv" value="${E(l.video_url || '')}" placeholder="https://www.youtube.com/watch?v=…"></label><label>Or slides elsewhere (Google Slides, PDF: https link)<input class="lsu" value="${E(l.slides_url || '')}" placeholder="https://docs.google.com/presentation/…"></label></div>
        <label>Lecture notes<textarea class="lb" rows="5">${E(l.body || '')}</textarea></label>
        <div class="grid2"><label>Key points<textarea class="lkp" rows="3" placeholder="- one line per point">${E(l.takeaways || '')}</textarea></label><label>Readings and resources <small class="muted">(Title | https://link)</small><textarea class="lr" rows="3">${E(l.resources || '')}</textarea></label></div>
        <div class="stdtools"></div>
        <details><summary>${own ? 'Transcript and lab' : 'Transcript, lab and quiz'}</summary><label>Transcript<textarea class="ltr" rows="4">${E(l.transcript || '')}</textarea></label>
          <div class="grid2"><label>Lab<select class="ll">${labOpts(l.lab_id)}</select></label>${own ? '' : `<label>Quiz (an exam)<select class="le">${examOpts(l.exam_id)}</select></label>`}</div></details></div></li>`).join('');
      box.querySelectorAll('.qitem').forEach(li => { const i = +li.dataset.i, l = lessons[i], on = (s, ev, fn) => { const x = li.querySelector(s); if (x) x[ev] = e => fn(e.target.value, e.target); };
        li.querySelector('.lhtog').onclick = () => { l._open = !l._open; li.querySelector('.lhlecbody').hidden = !l._open; li.querySelector('.lhtog').setAttribute('aria-expanded', l._open); };
        on('.lt', 'oninput', v => { l.title = v; li.querySelector('.lhtog b').textContent = v || 'New lecture'; }); on('.lk2', 'onchange', v => l.kind = v); on('.lu', 'onchange', v => l.unit_id = v || null);
        on('.lsch', 'onchange', v => l.scheduled_at = v ? new Date(v).toISOString() : null); on('.lm', 'oninput', v => l.minutes = +v || 45); on('.lroom', 'oninput', v => l.room = v);
        on('.llec', 'onchange', v => l.lecturer_id = v || null); on('.lrel', 'onchange', v => { l.release_mode = v; li.querySelector('.lrelat').hidden = v !== 'at'; }); on('.lra', 'onchange', v => l.release_at = v ? new Date(v).toISOString() : null);
        on('.lsl', 'oninput', v => l.slides = v); on('.lv', 'oninput', v => l.video_url = v.trim()); on('.lsu', 'oninput', v => l.slides_url = v.trim()); on('.lb', 'oninput', v => l.body = v);
        on('.lkp', 'oninput', v => l.takeaways = v); on('.lr', 'oninput', v => l.resources = v); on('.ltr', 'oninput', v => l.transcript = v); on('.ll', 'onchange', v => l.lab_id = v); on('.le', 'onchange', v => l.exam_id = v || null);
        if (STEM.studio) STEM.studio.editorTools(li.querySelector('.stdtools'), l, id);
        li.querySelector('.up').onclick = () => move(lessons, i, -1, drawL); li.querySelector('.dn').onclick = () => move(lessons, i, 1, drawL);
        li.querySelector('.rm').onclick = async () => { if (l.id && !await ui.confirm('Remove this lecture? Its questions, notes and attendance go too when you save.', 'Remove', true)) return; lessons.splice(i, 1); drawL(); }; }); };
    const drawA = () => { const box = el.querySelector('.asg');
      box.innerHTML = asg.map((a, i) => `<li class="card qitem" data-i="${i}"><div class="row between"><b>Assignment ${i + 1}</b>${tools(i, asg.length)}</div>
        <label>Title<input class="at" value="${E(a.title)}"></label><label>Instructions<textarea class="ai" rows="4">${E(a.instructions || '')}</textarea></label>
        <div class="grid2"><label>Due date (optional)<input class="ad" type="date" value="${E(a.due_date || '')}"></label><label>Points<input class="ap" type="number" min="1" max="100" value="${a.points || 10}"></label></div>
        <label class="check"><input type="checkbox" class="apub" ${a.published !== false ? 'checked' : ''}> Visible to students</label></li>`).join('') || '<p class="empty">No assignments. They are optional.</p>';
      box.querySelectorAll('.qitem').forEach(li => { const i = +li.dataset.i, a = asg[i];
        li.querySelector('.at').oninput = e => a.title = e.target.value; li.querySelector('.ai').oninput = e => a.instructions = e.target.value;
        li.querySelector('.ad').onchange = e => a.due_date = e.target.value || null; li.querySelector('.ap').oninput = e => a.points = +e.target.value || 10; li.querySelector('.apub').onchange = e => a.published = e.target.checked;
        li.querySelector('.up').onclick = () => move(asg, i, -1, drawA); li.querySelector('.dn').onclick = () => move(asg, i, 1, drawA);
        li.querySelector('.rm').onclick = async () => { if (a.id && !await ui.confirm('Remove this assignment and all student answers to it when you save?', 'Remove', true)) return; asg.splice(i, 1); drawA(); }; }); };
    drawU(); drawL(); drawA();
    const FIELDS = ['title', 'code', 'subject_id', 'grade', 'description', 'color', 'meets', 'instructor_id', 'term_id'].filter(k => f[k]), syl = [...el.querySelectorAll('[data-syl]')], ticks = [...el.querySelectorAll('[name=sec]')];
    const work = STEM.keepEditor(el, 'course:' + id, { fresh: id === 'new', take: () => ({ f: FIELDS.map(k => f[k].value), pub: f.published.checked, syl: syl.map(t => t.value), sec: ticks.filter(t => t.checked).map(t => t.value), units, lessons: lessons.map(({ _open, ...l }) => l), asg }),
      put: d => { FIELDS.forEach((k, i) => { f[k].value = d.f[i] || ''; }); f.published.checked = d.pub; syl.forEach((t, i) => { t.value = d.syl[i] || ''; }); ticks.forEach(t => { t.checked = d.sec.includes(t.value); });
        units.splice(0, units.length, ...d.units); lessons.splice(0, lessons.length, ...d.lessons); asg.splice(0, asg.length, ...d.asg); drawU(); drawL(); drawA(); } });
    el.querySelector('.addu').onclick = () => { units.push({ id: STEM.newId(), title: 'Week ' + (units.length + 1), summary: '', starts_on: null }); drawU(); drawL(); el.querySelector('.uni').lastElementChild.querySelector('.ut').select(); };
    el.querySelector('.addl').onclick = () => { lessons.forEach(x => x._open = false); lessons.push(blankLesson(units.length ? units[units.length - 1].id : null)); drawL(); el.querySelector('.les').lastElementChild.querySelector('.lt').focus(); };
    el.querySelector('.adda').onclick = () => { asg.push({ title: '', instructions: '', due_date: null, points: 10, published: true }); drawA(); el.querySelector('.asg').lastElementChild.querySelector('.at').focus(); };
    el.querySelector('.save').onclick = async () => {
      const syllabus = {}; el.querySelectorAll('[data-syl]').forEach(t => { if (t.value.trim()) syllabus[t.dataset.syl] = t.value.trim(); }); if ((c.syllabus || {}).ai) syllabus.ai = c.syllabus.ai;
      const data = { id: id === 'new' ? null : id, title: f.title.value.trim(), code: f.code.value, subject_id: f.subject_id.value, grade: f.grade.value.trim(), description: f.description.value.trim(), color: cc({ subject_id: f.subject_id.value, color: c.color }),
        logo: lp.get().logo, published: f.published.checked, position: c.position || 0, meets: f.meets.value, syllabus, instructor_id: f.instructor_id ? f.instructor_id.value || null : c.tutor_id, term_id: f.term_id ? f.term_id.value || null : c.term_id || null };
      if (!data.title) { ui.toast('Give the course a title', 'bad'); f.title.focus(); return; }
      const ls = lessons.filter(l => (l.title || '').trim()).map(({ _open, ...l }) => l), as = asg.filter(a => (a.title || '').trim());
      if (!ls.length) { ui.toast('Add at least one lecture with a title', 'bad'); return; }
      const bad = ls.find(l => l.video_url && !/^https:\/\//i.test(l.video_url)); if (bad) { ui.toast(`The recording link in "${bad.title}" must start with https://`, 'bad'); return; }
      const early = ls.find(l => l.release_mode === 'given' && !l.scheduled_at); if (early) { ui.toast(`"${early.title}" opens when it is given: choose when it is given`, 'bad'); return; }
      const secIds = secs.length ? [...el.querySelectorAll('[name=sec]:checked')].map(x => x.value) : null;
      try { const nid = await store().saveCourseFull(data, units, ls, as, secIds); work.saved(); ui.toast(data.published ? 'Course saved and published' : 'Course saved as draft'); STEM.at.hash = 'course-' + nid; }
      catch (e) { ui.toast(ui.err(e), 'bad'); }
    };
  }
});

/* ================= Timetable: this week's lectures ================= */
const monday = d => { const x = new Date(d); x.setHours(0, 0, 0, 0); x.setDate(x.getDate() - ((x.getDay() + 6) % 7)); return x; };
const ymd = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
STEM.pages.push({
  name: 'lectures', roles: ['student', 'teacher', 'admin', 'educator', 'tutor'],
  match: r => { const m = /^lectures(?:\/(\d{4}-\d{2}-\d{2}))?$/.exec(r); return m ? { from: m[1] || '' } : null; },
  async render(el, { from }) {
    const start = monday(from ? from + 'T12:00:00' : new Date()), end = new Date(start); end.setDate(end.getDate() + 7);
    const prevW = new Date(start); prevW.setDate(prevW.getDate() - 7);
    const list = await store().lectureTimetable(start, end), today = ymd(new Date()), now = Date.now();
    const days = [...Array(7)].map((_, k) => { const d = new Date(start); d.setDate(d.getDate() + k); return d; });
    const item = x => { const s = new Date(x.scheduled_at), e = new Date(s.getTime() + (x.minutes || 45) * 6e4), live = s <= now && e > now, col = x.subject_id && subj(x.subject_id).color ? subj(x.subject_id).color : x.color;
      const inner = `<small>${hm(s)}–${hm(e)}${live ? ' · <b>now</b>' : ''}</small><b>${E(x.title)}</b><span>${E(x.course_code || x.course_title)}${x.room ? ' · ' + E(x.room) : ''}</span>${x.open ? '' : `<em>${ico('key')} opens at the lecture</em>`}`;
      return x.open ? `<a class="tt ${live ? 'live' : ''} k-${E(x.kind)}" style="--c:${E(col)}" href="#lesson-${E(x.course_id)}-${E(x.lesson_id)}">${inner}</a>` : `<a class="tt locked k-${E(x.kind)}" style="--c:${E(col)}" href="#course-${E(x.course_id)}/lectures">${inner}</a>`; };
    // a tutor's Schedule: their tutoring sessions first, then the lectures they give
    const tutor = me().role === 'tutor';
    el.innerHTML = ui.band(tutor ? 'Schedule' : 'Lectures this week', tutor ? 'Your tutoring sessions and the lectures you give.' : 'Every lecture, tutorial and lab session in your courses, by day.', '#4f46e5') + `<div class="band"><div class="wrap">
      ${tutor ? '<div class="sessbox"></div><h3 class="sesslecs">Lectures this week</h3>' : ''}
      <div class="row between ttbar"><a class="btn ghost sm" href="#lectures/${ymd(prevW)}">← Previous week</a><b>${E(fmtDate(ymd(start)))} – ${E(fmtDate(ymd(new Date(end.getTime() - 864e5))))}</b><div class="row"><a class="btn ghost sm" href="#lectures">This week</a><a class="btn ghost sm" href="#lectures/${ymd(end)}">Next week →</a></div></div>
      ${list.length ? '' : `<p class="empty">No lectures scheduled this week.${ui.isStaff() || me().role === 'tutor' ? ' Give your lectures a time in the course editor and they appear here.' : ''}</p>`}
      <div class="ttgrid">${days.map(d => { const k = ymd(d), items = list.filter(x => ymd(new Date(x.scheduled_at)) === k);
        return `<section class="ttday ${k === today ? 'today' : ''} ${items.length ? '' : 'empty'}"><h3>${STEM.fmt.date(d, { weekday: 'short' })} <small>${d.getDate()}</small></h3>${items.map(item).join('')}</section>`; }).join('')}</div>
    </div></div>`;
    if (tutor && STEM.sessions) await STEM.sessions.mount(el.querySelector('.sessbox'), { tutor: true });
  }
});
})();
