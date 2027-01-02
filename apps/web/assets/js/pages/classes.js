/* Classroom: classes with a join code, stream, classwork, people and grades. Also student sign-up. */
(() => {
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store;
const KINDS = { announcement: ['📣', 'Announcement'], material: ['📄', 'Material'], course: ['📚', 'Course'], exam: ['📝', 'Exam'], assignment: ['✍️', 'Assignment'], lab: ['🔬', 'Lab'] };
let tabByClass = {};
const linkFor = p => p.kind === 'course' ? '#course-' + p.ref_id : p.kind === 'exam' ? '#exam-' + p.ref_id : p.kind === 'assignment' ? '#assignment-' + p.ref_id : p.kind === 'lab' ? '#' + p.ref_id : (/^https:\/\//i.test(p.link) ? p.link : '');

/* status of one classwork item for the logged-in student */
async function myStatus(posts, lessons) {
  const work = posts.filter(p => p.kind !== 'announcement' && p.kind !== 'material');
  if (!work.length || ui.isStaff()) return {};
  const [att, subs, lp, prog] = await Promise.all([store().myAttempts(), store().mySubmissions(), store().myLessonProgress(), store().myProgress()]);
  const st = {};
  for (const p of work) {
    if (p.kind === 'exam') { const a = att.filter(x => x.exam_id === p.ref_id); st[p.id] = a.length ? { done: a.some(x => x.passed), text: `Best ${Math.max(...a.map(x => +x.percent))}%${a.some(x => x.passed) ? ' · passed' : ''}` } : { done: false, text: 'Not taken' }; }
    if (p.kind === 'assignment') { const s = subs.find(x => x.assignment_id === p.ref_id); st[p.id] = s ? { done: true, text: s.grade != null ? `Graded ${s.grade}` : 'Submitted' } : { done: false, text: 'Not submitted' }; }
    if (p.kind === 'lab') { const x = prog.find(y => y.lab_id === p.ref_id); st[p.id] = x ? { done: x.completed, text: x.completed ? 'Completed' : 'Started' } : { done: false, text: 'Not started' }; }
    if (p.kind === 'course') { let n = lessons ? +lessons[p.ref_id] || 0 : 0; if (!lessons) try { n = (await store().getCourse(p.ref_id)).lessons.length; } catch (e) {} const d = lp.filter(x => x.course_id === p.ref_id).length; st[p.id] = { done: n > 0 && d >= n, text: `${d} of ${n} lessons` }; }
  }
  return st;
}

/* dashboard: upcoming classwork */
// All classwork for the logged-in student, with its status (also used by the Academy dashboard)
// A student's school work in one read. Null in demo mode, or when the database cannot give it: the callers then ask one thing at a time.
STEM.schoolWork = async () => {
  try { return (!ui.isStaff() && store().mySchoolWork && await store().mySchoolWork()) || null; } catch (e) { return null; }
};
STEM.classWork = async () => {
  if (ui.isStaff()) return [];   // status is only worked out for students
  const w = await STEM.schoolWork(), classes = w ? w.classes : await store().listClasses(), all = [];
  for (const c of classes) {
    const posts = w ? w.posts.filter(p => p.class_id === c.id) : (await store().getClass(c.id)).posts, st = await myStatus(posts, w && w.lessons);
    posts.filter(p => st[p.id]).forEach(p => all.push({ p, c, s: st[p.id], link: linkFor(p) || '#class-' + c.id }));
  }
  return all;
};
STEM.classTodo = async () => {
  try {
    const all = (await STEM.classWork()).filter(x => !x.s.done); if (!all.length && !((await STEM.schoolWork()) || { classes: await store().listClasses() }).classes.length) return '';
    all.sort((a, b) => String(a.p.due_date || '9999').localeCompare(String(b.p.due_date || '9999')));
    return `<h3 class="sec">To do from my classes</h3>${all.length ? `<div class="alist">${all.slice(0, 6).map(({ p, c, s }) => `<a class="acard" href="${E(linkFor(p) || '#class-' + c.id)}"><span>${KINDS[p.kind][0]}</span><b>${E(p.title)}</b><small>${E(c.name)}${p.due_date ? ' · Due ' + fmtDate(p.due_date) : ''}</small><span class="badge soft">${E(s.text)}</span></a>`).join('')}</div>` : '<p class="empty">All caught up!</p>'}`;
  } catch (e) { return ''; }
};

/* ---------- My classes ---------- */
STEM.pages.push({
  name: 'classes', match: r => r === 'classes' ? {} : null, roles: ['student', 'teacher', 'admin', 'educator'],
  async render(el) {
    const staff = ui.isStaff();
    el.innerHTML = ui.band('Classes', staff ? 'Create a class, share its code with students, and post work and announcements.' : 'Your classes. Join a new one with the code from your teacher.', '#0e6b5c') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.band:last-child .wrap');
    const classes = await store().listClasses();
    const joinf = '<form class="row joinf"><input type="search" class="jc" style="flex:0 1 180px" placeholder="Class code" maxlength="8" autocapitalize="characters" aria-label="Class code" spellcheck="false"><button class="btn">Join class</button></form>', first = staff && !classes.length;
    wrap.innerHTML = first ? `<div class="card firstclass"><h3>Create your first class</h3><p>It takes a minute. Your students join with its code.</p><button class="btn y newc">+ New class</button></div><p class="note">Or join a colleague's class with its code.</p>${joinf}` : `<div class="row between">${staff ? '<button class="btn y newc">+ New class</button>' : ''}${joinf}</div>
      ${classes.length ? `<div class="classgrid">${classes.map(c => `<a class="classcard" href="#class-${E(c.id)}" style="--c:${E(c.color)}"><div class="cbanner">${STEM.logos.html(c.logo, c.color, c.subject_id, 'logo')}<div><b>${E(c.name)}</b><small>${c.subject_id ? `<i style="background:var(--brand)"></i>${E(subj(c.subject_id).name)}` : 'General'}${c.grade ? ' · ' + E(c.grade) : ''}</small></div></div><div class="cbody"><span>${c.member_count} student${c.member_count === 1 ? '' : 's'}</span><span class="rsum" data-rsum="class:${E(c.id)}" data-title="${E(c.name)}"></span>${staff ? `<span class="code">Code <b>${E(c.code)}</b></span>` : ''}${c.archived ? '<span class="badge soft">Archived</span>' : ''}</div></a>`).join('')}</div>`
        : '<p class="empty">You are not in a class yet. Ask your teacher for the class code and type it above.</p>'}`;
    wrap.querySelector('.joinf').onsubmit = async e => { e.preventDefault(); const v = wrap.querySelector('.jc').value.trim(); if (!v) return;
      try { const c = await store().joinClass(v); ui.toast(`You joined ${c.name}`); STEM.at.hash = 'class-' + c.id; } catch (er) { ui.toast(ui.err(er), 'bad'); } };
    const nb = wrap.querySelector('.newc'); if (nb) nb.onclick = () => classDialog();
    STEM.stars.fill(wrap);
  }
});

/* ---------- A class shared by its teacher: #join-CODE, from a chat or a poster ---------- */
STEM.pages.push({
  name: 'join', match: r => { const m = /^join-([A-Za-z0-9]{4,8})$/.exec(r); return m ? { code: m[1].toUpperCase() } : null; }, title: () => 'Join a class',
  render(el, { code }) {
    const u = STEM.state.user, may = u && ['student', 'teacher', 'admin', 'educator'].includes(u.role);
    el.innerHTML = ui.band('Join a class', 'A teacher shared this class with you.', '#0e6b5c') + `<div class="band"><div class="wrap narrow"><div class="card joincard"><p class="note">Class code</p><b class="joincode" data-noi18n>${E(code)}</b>
      ${may ? '<div class="row"><button class="btn y jn">Join class</button></div>' : u ? '<p>Class codes are for students and teachers. Log out, then open this link again with that account.</p>'
        : '<div class="row"><a class="btn y su" href="#signup-student">Create a student account</a><a class="btn ghost li" href="#login">Log in</a></div><p class="note">The code is filled in for you.</p>'}<p class="formmsg" aria-live="polite"></p></div></div></div>`;
    const on = (s, f) => { const b = el.querySelector(s); if (b) b.onclick = f; }, keep = (k, v) => { try { sessionStorage.setItem(k, v); } catch (e) {} };
    on('.su', () => keep('askolarJoin', code)); on('.li', () => keep('dscNext', 'join-' + code));
    on('.jn', async e => { e.target.disabled = true; try { const c = await store().joinClass(code); ui.toast(`You joined ${c.name}`); STEM.at.hash = 'class-' + c.id; } catch (er) { e.target.disabled = false; el.querySelector('.formmsg').textContent = ui.err(er); } });
  }
});

// the subject a name or a profile speaks of: "Grade 11 Physics" is a physics class
// (a teacher's "What you teach" is kept in the grade field of the profile)
const subjectIn = t => { t = String(t || '').toLowerCase(); return STEM.state.subjects.find(s => t.includes(s.name.toLowerCase()) || (s.am && t.includes(s.am)) || (s.id === 'math' && /\bmaths?\b/.test(t))); };
function classDialog(c) {
  const isNew = !c; const s0 = subjectIn((STEM.state.user || {}).grade); c = c || { name: '', subject_id: s0 ? s0.id : '', grade: '', description: '', color: s0 ? s0.color : '#1b3a8c', logo: '' };
  const m = ui.modal(`<h3>${isNew ? 'New class' : 'Edit class'}</h3><form class="stackform">
    <label>Class name<input name="name" required maxlength="80" placeholder="e.g. Grade 10 Physics, Section B" value="${E(c.name)}"></label>
    <div class="grid2"><label>Subject<select name="subject_id"><option value="">General</option>${STEM.state.subjects.map(s => `<option value="${E(s.id)}" ${s.id === c.subject_id ? 'selected' : ''}>${E(s.name)}</option>`).join('')}</select></label>
    <label>Grade<select name="grade"><option value="">Any</option>${ui.grades.map(g => `<option ${g === c.grade ? 'selected' : ''}>${g}</option>`).join('')}</select></label></div>
    <label>Description (optional)<textarea name="description" rows="2" maxlength="400">${E(c.description)}</textarea></label>
    <div class="field"><span class="flabel">Logo and colour</span><div class="logobox"></div></div>
    ${isNew ? '' : `<label class="check"><input type="checkbox" name="leaderboard" ${c.leaderboard !== false ? 'checked' : ''}> Show the class leaderboard to students</label>
    <label class="check"><input type="checkbox" name="archived" ${c.archived ? 'checked' : ''}> Archived (hidden from joining; students can still see it)</label>`}
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${isNew ? 'Create class' : 'Save'}</button></div></form>`);
  const f = m.el.querySelector('form'); m.el.querySelector('.c').onclick = m.close;
  const lp = STEM.logos.picker(m.el.querySelector('.logobox'), { logo: c.logo || '', color: c.color || (subj(c.subject_id).color) || '#1b3a8c', subjectId: c.subject_id });
  const paint = () => lp.setSubject(f.subject_id.value, isNew ? (subj(f.subject_id.value).color || '#1b3a8c') : null);
  let chosen = false, graded = false; f.subject_id.onchange = () => { chosen = true; paint(); }; f.grade.onchange = () => { graded = true; };
  // a new class takes its subject and grade from its name, until the teacher picks them
  if (isNew) f.name.oninput = () => { const s = subjectIn(f.name.value), g = /\b(9|1[0-2])\b/.exec(f.name.value); if (s && !chosen && f.subject_id.value !== s.id) { f.subject_id.value = s.id; paint(); } if (g && !graded && ui.grades.includes('Grade ' + g[1])) f.grade.value = 'Grade ' + g[1]; };
  f.onsubmit = async e => { e.preventDefault(); const L = lp.get();
    const d = { ...(isNew ? {} : { id: c.id }), name: f.name.value.trim(), subject_id: f.subject_id.value, grade: f.grade.value, description: f.description.value.trim(), color: L.color, ...(L.logo !== (c.logo || '') ? { logo: L.logo } : {}), ...(isNew ? {} : { archived: f.archived.checked }), ...(!isNew && f.leaderboard.checked !== (c.leaderboard !== false) ? { leaderboard: f.leaderboard.checked } : {}) };
    try { const id = await store().saveClass(d); m.close(); ui.toast(isNew ? 'Class created. Share the code with your students.' : 'Saved'); STEM.at.hash = 'class-' + id; if (!isNew) STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
}

/* ---------- One class ---------- */
STEM.pages.push({
  name: 'class', match: r => r.startsWith('class-') ? { id: r.slice(6) } : null, roles: ['student', 'teacher', 'admin', 'educator'],
  async render(el, { id }) {
    const staff = ui.isStaff(), me = STEM.state.user;
    let d; try { d = await store().getClass(id); } catch (e) { el.innerHTML = ui.band('Class not found') + '<div class="band"><div class="wrap"><a href="#classes">All classes</a></div></div>'; return; }
    const { cls: c, people, posts, comments, authors } = d, likes = d.likes || [];
    // the class's own posts and comments show as they arrive (only while this page is open)
    if (STEM.live) STEM.live.room('class:' + id + ':' + posts.length, [{ table: 'class_posts', filter: 'class_id=eq.' + id }]
      .concat(posts.length ? [{ table: 'post_comments', filter: 'post_id=in.(' + posts.slice(0, 100).map(p => p.id).join(',') + ')' }] : []));
    const tabs = [['stream', 'Stream'], ['work', 'Classwork'], ['challenges', 'Challenges'], ['people', 'People']].concat(staff || c.leaderboard !== false ? [['leaders', 'Leaderboard']] : []).concat(staff ? [['grades', 'Grades'], ['feedback', 'Feedback']] : []);
    // a link can ask for a tab, e.g. the Challenges dashboard opens a class on its Challenges tab
    try { const want = sessionStorage.getItem('branaClassTab'); if (want) { tabByClass[id] = want; sessionStorage.removeItem('branaClassTab'); } } catch (e) {}
    const tab = tabs.some(t => t[0] === tabByClass[id]) ? tabByClass[id] : 'stream';
    const amStudent = people.some(p => p.user_id === me.id && p.role === 'student');
    const author = uid => (authors && authors[uid]) || (people.find(p => p.user_id === uid) || {}).full_name || 'Teacher';
    el.innerHTML = `<div class="band classhead" style="--c:${E(c.color)};--on:${ui.onColor(c.color)}"><div class="wrap"><a href="#classes" class="back">← Classes</a><div class="chtitle">${STEM.logos.html(c.logo, c.color, c.subject_id, 'logo big')}<h2>${E(c.name)}</h2></div><p>${E(subj(c.subject_id).name)}${c.grade ? ' · ' + E(c.grade) : ''}${c.description ? ' · ' + E(c.description) : ''}</p>
      <div class="row crate"><span class="rsum" data-rsum="class:${E(c.id)}" data-title="${E(c.name)}"></span>${amStudent ? STEM.stars.button('class', c.id, c.name) : ''}</div>
      ${staff ? `<div class="codebox2"><span>Class code</span><b class="ccode">${E(c.code)}</b><button class="btn sm y shr">Share</button><button class="btn sm ghostw cpc">Copy</button><button class="btn sm ghostw rsc">New code</button><button class="btn sm ghostw edc">Edit class</button></div>` : ''}</div></div>
      <div class="band"><div class="wrap"><div class="tabs" role="tablist">${tabs.map(([k, n]) => `<button role="tab" class="${k === tab ? 'on' : ''}" data-t="${k}" aria-selected="${k === tab}">${n}</button>`).join('')}</div><div class="tabbody">${ui.loading}</div></div></div>`;
    el.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { tabByClass[id] = b.dataset.t; STEM.route({ keepScroll: true }); });
    if (staff) {
      const code = () => el.querySelector('.ccode').textContent;
      el.querySelector('.cpc').onclick = () => ui.copy(code());
      el.querySelector('.shr').onclick = () => ui.share('join-' + code(), c.name, `Join ${c.name} on Supademy. Class code: ${code()}`);
      el.querySelector('.rsc').onclick = async () => { if (!await ui.confirm('Make a new class code? The old code will stop working for new students (current students stay in the class).', 'New code')) return; try { const code = await store().resetClassCode(id); el.querySelector('.ccode').textContent = code; ui.toast('New code: ' + code); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
      el.querySelector('.edc').onclick = () => classDialog(c);
    }
    const body = el.querySelector('.tabbody');
    STEM.stars.fill(el.querySelector('.classhead'));
    const st = await myStatus(posts);
    const likeHTML = p => { const ls = likes.filter(l => l.post_id === p.id), mine = ls.some(l => l.user_id === me.id), n = ls.length, who = ls.map(l => author(l.user_id)).join(', ');
      const nc = comments.filter(x => x.post_id === p.id).length;
      return `<div class="pacts"><button class="likebtn ${mine ? 'on' : ''}" aria-pressed="${mine}" title="${E(who)}"><span aria-hidden="true">${mine ? '♥' : '♡'}</span> <b>${n || ''}</b> <span class="lt">${mine ? 'Liked' : 'Like'}</span></button><span class="muted">💬 ${nc} comment${nc === 1 ? '' : 's'}</span></div>`; };

    const postHTML = (p, withComments) => {
      const k = KINDS[p.kind] || KINDS.announcement, link = linkFor(p), cs = comments.filter(x => x.post_id === p.id), s = st[p.id];
      return `<article class="post k-${p.kind}" data-id="${E(p.id)}"><div class="phead"><span class="pic" aria-hidden="true">${k[0]}</span><div><b>${p.kind === 'announcement' ? E(author(p.author_id)) : E(p.title)}</b><small>${p.kind === 'announcement' ? fmtDate(p.created_at) : `${k[1]} · posted ${fmtDate(p.created_at)}${p.due_date ? ' · <b>Due ' + fmtDate(p.due_date) + '</b>' : ''}`}</small></div>
        ${s ? `<span class="badge ${s.done ? 'ok' : 'soft'}">${E(s.text)}</span>` : ''}${staff ? '<button class="linkbtn delp" aria-label="Delete post">Delete</button>' : ''}</div>
        ${p.body ? `<div class="pbody">${ui.richText(p.body)}</div>` : ''}
        ${link ? `<a class="btn sm ${p.kind === 'material' ? 'ghost' : 'y'}" href="${E(link)}" ${link.startsWith('http') ? 'target="_blank" rel="noopener"' : ''}>${p.kind === 'course' ? 'Open course' : p.kind === 'exam' ? 'Open exam' : p.kind === 'assignment' ? 'Open assignment' : p.kind === 'lab' ? 'Open lab' : 'Open link ↗'}</a>` : ''}
        ${likeHTML(p)}
        ${withComments ? `<div class="comments">${cs.map(x => `<div class="cmt"><b>${E(author(x.author_id))}</b> <small class="muted">${fmtDate(x.created_at)}</small>${staff || x.author_id === me.id ? `<button class="linkbtn delc" data-c="${E(x.id)}" aria-label="Delete comment">×</button>` : ''}${x.author_id !== me.id && STEM.report ? ' ' + STEM.report.button({ type: 'post_comment', id: x.id, label: x.body, link: '#class-' + c.id, block: !staff }) : ''}<p>${E(x.body)}</p></div>`).join('')}
          <form class="cform2"><input placeholder="Add a class comment…" maxlength="2000" aria-label="Comment"><button class="btn sm">Post</button></form></div>` : ''}</article>`;
    };
    const wirePosts = () => {
      if (STEM.report) STEM.report.wire(body);
      body.querySelectorAll('.post').forEach(a => {
        const pid = a.dataset.id, f = a.querySelector('.cform2');
        if (f) f.onsubmit = async e => { e.preventDefault(); const v = f.querySelector('input').value.trim(); if (!v) return; try { await store().addComment(pid, v); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
        a.querySelectorAll('.delc').forEach(b => b.onclick = async () => { try { await store().deleteComment(b.dataset.c); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } });
        const lb = a.querySelector('.likebtn'); if (lb) lb.onclick = async () => {
          const on = !lb.classList.contains('on'); lb.disabled = true;
          try { await store().likePost(pid, on);
            const i = likes.findIndex(l => l.post_id === pid && l.user_id === me.id); if (on && i < 0) likes.push({ post_id: pid, user_id: me.id }); if (!on && i >= 0) likes.splice(i, 1);
            const p = posts.find(x => x.id === pid); lb.parentElement.outerHTML = likeHTML(p); wirePosts();
          } catch (er) { ui.toast(ui.err(er), 'bad'); lb.disabled = false; } };
        const dp = a.querySelector('.delp'); if (dp) dp.onclick = async () => { if (!await ui.confirm('Delete this post and its comments?', 'Delete', true)) return; try { await store().deletePost(pid); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
      });
    };

    if (tab === 'stream') {
      const due = posts.filter(p => p.due_date && p.due_date >= new Date().toISOString().slice(0, 10) && !(st[p.id] && st[p.id].done)).sort((a, b) => a.due_date.localeCompare(b.due_date)).slice(0, 4);
      body.innerHTML = `<div class="streamgrid"><aside class="upcoming card"><b>Upcoming</b>${due.length ? due.map(p => `<a href="${E(linkFor(p) || '#')}"><small>Due ${fmtDate(p.due_date)}</small>${E(p.title)}</a>`).join('') : '<p class="note">Nothing due soon.</p>'}</aside>
        <div>${staff ? `<form class="card announce"><textarea rows="3" placeholder="Announce something to your class…" maxlength="4000" aria-label="Announcement"></textarea><div class="row end"><button class="btn y">Post</button></div></form>` : ''}
        ${posts.map(p => postHTML(p, true)).join('') || '<p class="empty">Nothing posted yet.</p>'}</div></div>`;
      const af = body.querySelector('.announce');
      if (af) af.onsubmit = async e => { e.preventDefault(); const v = af.querySelector('textarea').value.trim(); if (!v) return; try { await store().savePost({ class_id: id, kind: 'announcement', body: v }); ui.toast('Posted'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
      wirePosts();
    }

    if (tab === 'work') {
      const work = posts.filter(p => p.kind !== 'announcement');
      body.innerHTML = `${staff ? '<div class="row"><button class="btn y addw">+ Create classwork</button></div>' : ''}
        ${work.length ? ['course', 'lab', 'exam', 'assignment', 'material'].map(k => { const list = work.filter(p => p.kind === k); return list.length ? `<h3 class="sec">${KINDS[k][0]} ${KINDS[k][1]}s</h3>${list.map(p => postHTML(p, true)).join('')}` : ''; }).join('') : `<p class="empty">No classwork yet.${staff ? ' Add a course, lab, exam, assignment or material.' : ''}</p>`}`;
      wirePosts();
      const aw = body.querySelector('.addw'); if (aw) aw.onclick = () => workDialog(id);
    }

    if (tab === 'challenges') { try { await STEM.challenges.tab(body, { c, id, staff, people }); } catch (e) { body.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; } }
    if (tab === 'people') {
      const teachers = people.filter(p => p.role === 'teacher'), students = people.filter(p => p.role === 'student');
      body.innerHTML = `<h3 class="sec">Teachers</h3><ul class="plist">${teachers.map(p => `<li><span class="av">${E((p.full_name || '?')[0])}</span>${E(p.full_name || p.username)}</li>`).join('') || '<li class="empty">None</li>'}</ul>
        <div class="row between"><h3 class="sec">Students <small class="muted">${students.length}</small></h3>${staff ? '<button class="btn ghost adds">+ Add students</button>' : ''}</div>
        <ul class="plist">${students.map(p => `<li><span class="av">${E((p.full_name || '?')[0])}</span><span>${E(p.full_name)}${staff ? ` <small class="muted">${E(p.username)} · ${E(p.grade || '')}</small>` : ''}</span>${staff ? `<a class="linkbtn" href="#student-${E(p.user_id)}">Report</a><button class="linkbtn rmst" data-u="${E(p.user_id)}">Remove</button>` : ''}</li>`).join('') || `<li class="empty">No students yet.${staff ? ` Share the class code <b>${E(c.code)}</b>: students type it on the Classes page, or when they sign up.` : ''}</li>`}</ul>
        ${!staff ? '<p><button class="btn ghost leave">Leave this class</button></p>' : ''}`;
      body.querySelectorAll('.rmst').forEach(b => b.onclick = async () => { if (!await ui.confirm('Remove this student from the class? Their work is kept.', 'Remove')) return; try { await store().removeClassMember(id, b.dataset.u); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
      const lv = body.querySelector('.leave'); if (lv) lv.onclick = async () => { if (!await ui.confirm('Leave this class?', 'Leave')) return; try { await store().leaveClass(id); STEM.at.hash = 'classes'; } catch (e) { ui.toast(ui.err(e), 'bad'); } };
      const ad = body.querySelector('.adds'); if (ad) ad.onclick = async () => {
        const all = (await store().listProfiles()).filter(p => p.role === 'student' && !people.some(x => x.user_id === p.id)).sort((a, b) => a.full_name.localeCompare(b.full_name));
        const m = ui.modal(`<h3>Add students</h3><p class="note">Tick students who already have an account. New students can also join with the code <b>${E(c.code)}</b>.</p>
          <input type="search" class="fs2" placeholder="Search" aria-label="Search students"><div class="picklist">${all.map(p => `<label class="check"><input type="checkbox" value="${E(p.id)}"> ${E(p.full_name)} <small class="muted">${E(p.grade || '')}</small></label>`).join('') || '<p class="empty">Every student is already in this class.</p>'}</div>
          <div class="row end"><button class="btn ghost c">Cancel</button><button class="btn y a">Add</button></div>`, { wide: true });
        m.el.querySelector('.fs2').oninput = e => { const q = e.target.value.toLowerCase(); m.el.querySelectorAll('.picklist label').forEach(l => l.hidden = !l.textContent.toLowerCase().includes(q)); };
        m.el.querySelector('.c').onclick = m.close;
        m.el.querySelector('.a').onclick = async () => { const ids = [...m.el.querySelectorAll('.picklist input:checked')].map(i => i.value); if (!ids.length) return m.close(); try { await store().addClassMembers(id, ids); m.close(); ui.toast(`${ids.length} added`); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
      };
    }

    if (tab === 'leaders') {
      const rows = await store().classLeaderboard(id);
      const medal = i => ['🥇', '🥈', '🥉'][i] || String(i + 1);
      body.innerHTML = `${staff ? `<div class="row between"><p class="note">${c.leaderboard !== false ? 'Students can see this leaderboard.' : 'Hidden from students. Only teachers see it.'}</p><button class="btn ghost sm lbt">${c.leaderboard !== false ? 'Hide from students' : 'Show to students'}</button></div>` : ''}
        ${rows.length ? `<ol class="leader">${rows.map((r, i) => `<li class="${r.user_id === me.id ? 'me' : ''} ${i < 3 && r.points > 0 ? 'top' : ''}"><span class="rk">${r.points > 0 ? medal(i) : i + 1}</span><span class="av">${E((r.full_name || '?')[0])}</span><b>${E(r.full_name)}${r.user_id === me.id ? ' <small>(you)</small>' : ''}</b>
          <span class="lstats"><span title="Labs completed">🔬 ${r.labs}</span><span title="Exams passed">📝 ${r.exams}</span><span title="Certificates">🏅 ${r.certificates}</span><span title="Lessons finished">📚 ${r.lessons}</span></span><span class="pts">${r.points}<small> pts</small></span></li>`).join('')}</ol>`
          : '<p class="empty">The leaderboard fills up when students in this class complete labs, lessons and exams.</p>'}
        <p class="note">Points: each lab completed 10 · each exam passed 20 · each certificate 30 · each lesson finished 5. Points count all your work on Supademy, not only this class.</p>`;
      const lbt = body.querySelector('.lbt'); if (lbt) lbt.onclick = async () => { try { await store().saveClass({ id, leaderboard: c.leaderboard === false }); ui.toast(c.leaderboard === false ? 'Leaderboard shown to students' : 'Leaderboard hidden from students'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    }

    if (tab === 'feedback' && staff) {
      let rows = []; try { rows = await store().ratingDetails('class', id); } catch (e) {}
      const avg = rows.length ? rows.reduce((s, r) => s + r.stars, 0) / rows.length : 0;
      body.innerHTML = `<div class="card fbsum"><div>${STEM.stars.html(avg, rows.length)}<p class="note">Students in this class can rate it from 1 to 5 stars and leave a comment. Only teachers see the comments.</p></div>
        <div class="rdist">${[5, 4, 3, 2, 1].map(k => { const n = rows.filter(r => r.stars === k).length; return `<span>${k}★</span>${ui.bar(n, rows.length || 1, '#e9a400')}<small>${n}</small>`; }).join('')}</div></div>
        <ul class="rlist">${rows.map(r => `<li><div><b>${E(r.full_name || 'Student')}</b> <small class="muted">${E(r.grade || '')} · ${fmtDate(r.updated_at)}</small></div><span class="st sm" style="--p:${r.stars * 20}%" aria-label="${r.stars} stars"></span>${r.comment ? `<p>${E(r.comment)}</p>` : ''}</li>`).join('') || '<li class="empty">No ratings yet. Remind students they can tap “Rate this” at the top of the class page.</li>'}</ul>`;
    }

    if (tab === 'grades' && staff) {
      const work = posts.filter(p => ['exam', 'assignment', 'course', 'lab'].includes(p.kind)).reverse(), students = people.filter(p => p.role === 'student');
      const [att, subs, lp, prog] = await Promise.all([store().allAttempts(), store().allSubmissions(), store().allLessonProgress(), store().allProgress()]);
      const lessonsN = {}; for (const p of work.filter(x => x.kind === 'course')) { try { lessonsN[p.ref_id] = (await store().getCourse(p.ref_id)).lessons.length; } catch (e) { lessonsN[p.ref_id] = 0; } }
      const cell = (p, u) => {
        if (p.kind === 'exam') { const a = att.filter(x => x.exam_id === p.ref_id && x.user_id === u); return a.length ? `<span class="${a.some(x => x.passed) ? 'gok' : 'gbad'}">${Math.max(...a.map(x => +x.percent))}%</span>` : '<span class="muted">–</span>'; }
        if (p.kind === 'assignment') { const s = subs.find(x => x.assignment_id === p.ref_id && x.user_id === u); return s ? (s.grade != null ? `<b>${s.grade}</b>` : `<a href="#assignment-${E(p.ref_id)}">to mark</a>`) : '<span class="muted">–</span>'; }
        if (p.kind === 'course') { const n = lessonsN[p.ref_id] || 0, dn = lp.filter(x => x.course_id === p.ref_id && x.user_id === u).length; return n ? `${Math.round(100 * dn / n)}%` : '–'; }
        if (p.kind === 'lab') { const x = prog.find(y => y.lab_id === p.ref_id && y.user_id === u); return x ? (x.completed ? '<span class="gok">✓</span>' : '<span class="muted">started</span>') : '<span class="muted">–</span>'; }
      };
      body.innerHTML = work.length && students.length ? `<div class="row end"><button class="btn ghost csv">Download CSV</button></div><div class="tablewrap gradebook"><table><thead><tr><th>Student</th>${work.map(p => `<th title="${E(p.title)}">${KINDS[p.kind][0]} ${E(p.title.length > 18 ? p.title.slice(0, 17) + '…' : p.title)}</th>`).join('')}</tr></thead><tbody>${students.map(s => `<tr><td><a href="#student-${E(s.user_id)}">${E(s.full_name)}</a></td>${work.map(p => `<td class="num">${cell(p, s.user_id)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>
        <p class="note">Exams: best score (green = passed). Assignments: grade. Courses: share of lessons done. Labs: ✓ when completed.</p>` : '<p class="empty">Grades appear here once the class has students and classwork.</p>';
      const cb = body.querySelector('.csv'); if (cb) cb.onclick = () => { const strip = h => h.replace(/<[^>]+>/g, '').replace('–', ''); ui.download(`${c.name.replace(/\W+/g, '-')}-grades.csv`, ui.csv([['Student', ...work.map(p => `${KINDS[p.kind][1]}: ${p.title}`)], ...students.map(s => [s.full_name, ...work.map(p => strip(cell(p, s.user_id)))])])); };
    }
  }
});

async function workDialog(classId) {
  const [courses, exams] = await Promise.all([store().listCourses(), store().listExams()]);
  const asg = []; for (const c of courses) { try { (await store().getCourse(c.id)).assignments.forEach(a => asg.push({ ...a, course: c.title })); } catch (e) {} }
  const labs = STEM.state.labs.filter(l => l.published);
  const opts = { course: courses.map(c => [c.id, c.title]), exam: exams.map(e => [e.id, e.title + (e.published ? '' : ' (draft)')]), assignment: asg.map(a => [a.id, `${a.title} (${a.course})`]), lab: labs.map(l => [l.id, `${l.title} (${subj(l.subject_id).name})`]) };
  const m = ui.modal(`<h3>Create classwork</h3><form class="stackform">
    <label>Type<select name="kind"><option value="course">📚 Course</option><option value="lab">🔬 Lab</option><option value="exam">📝 Exam</option><option value="assignment">✍️ Assignment (from a course)</option><option value="material">📄 Material (notes or a link)</option></select></label>
    <label class="pick">Choose<select name="ref"></select></label>
    <label class="mat">Title<input name="title" maxlength="120"></label>
    <label>Instructions for students (optional)<textarea name="body" rows="3" maxlength="4000"></textarea></label>
    <label class="mat">Link (optional, https)<input name="link" placeholder="https://…"></label>
    <label>Due date (optional)<input name="due" type="date"></label>
    <p class="note">Exams and assignments must be published to be visible. Make new ones in the Exam builder or in a course.</p>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Post to class</button></div></form>`, { wide: true });
  const f = m.el.querySelector('form'); m.el.querySelector('.c').onclick = m.close;
  const sync = () => { const k = f.kind.value, mat = k === 'material'; m.el.querySelector('.pick').hidden = mat; m.el.querySelectorAll('.mat').forEach(x => x.hidden = !mat);
    if (!mat) f.ref.innerHTML = (opts[k] || []).map(([v, t]) => `<option value="${E(v)}">${E(t)}</option>`).join('') || '<option value="">Nothing to choose yet</option>'; };
  f.kind.onchange = sync; sync();
  f.onsubmit = async e => { e.preventDefault(); const k = f.kind.value;
    if (k !== 'material' && !f.ref.value) { ui.toast('Nothing to choose: create it first', 'bad'); return; }
    if (k === 'material' && !f.title.value.trim()) { ui.toast('Give the material a title', 'bad'); return; }
    if (f.link.value && !/^https:\/\//i.test(f.link.value.trim())) { ui.toast('The link must start with https://', 'bad'); return; }
    const title = k === 'material' ? f.title.value.trim() : (opts[k].find(o => o[0] === f.ref.value) || [, ''])[1].replace(/ \((draft|.*)\)$/, '');
    try { await store().savePost({ class_id: classId, kind: k, title, body: f.body.value.trim(), ref_id: k === 'material' ? '' : f.ref.value, link: k === 'material' ? f.link.value.trim() : '', due_date: f.due.value || null }); m.close(); ui.toast('Posted to the class'); tabByClass[classId] = 'work'; STEM.route({ keepScroll: true }); }
    catch (er) { ui.toast(ui.err(er), 'bad'); } };
}

/* ---------- Sign-up: "Who are you?", then the form for that kind of account ----------
   #signup            the four choices
   #signup-student    a student: with a class code (school or independent teacher), or learning on their own
   #signup-educator   an independent teacher: own classes, courses and exams; sees only their own students
   #signup-teacher    a teacher at a school on Supademy: the school teacher code, or wait for approval
   #signup-school     a school that wants Supademy: a request that the Supademy team follows up
   The server (netlify/functions/signup.mjs) and the database check every rule again. */
const ACCOUNT_KINDS = {
  student:  { icon: 'user', title: 'I am a student', line: 'Join your class with a code, or learn on your own with the labs, projects and challenges.', tone: 'var(--brand)' },
  educator: { icon: 'pen', title: 'I teach on my own', line: 'An independent teacher or tutor: make your own classes, courses and exams, and invite your students.', tone: 'var(--brand)' },
  teacher:  { icon: 'school', title: 'I teach at a school on Supademy', line: 'Your school already uses Supademy. Use the school teacher code, or wait for approval.', tone: 'var(--brand)' },
  school:   { icon: 'users', title: 'We are a school', line: 'Bring Supademy to your whole school. Tell us about your school and we will set it up with you.', tone: 'var(--brand)' },
  tutor:    { icon: 'star', title: 'I tutor', line: 'Offer lessons online or at home. The Supademy team checks your ID and a reference, then families can find you.', tone: 'var(--brand)' },
  parent:   { icon: 'home', title: 'I am a parent', line: 'Find a checked tutor for your child, and follow their learning.', tone: 'var(--warn)' }
};
const eye = () => `<button type="button" class="lpeek" aria-label="Show the password" aria-pressed="false">${STEM.ico ? STEM.ico('eye') : ''}</button>`;
const pwField = n => `<div class="row2 pw2"><label>Choose a password<span class="lin"><input name="password" type="password" required minlength="${n}" autocomplete="new-password">${eye()}</span><small class="note">At least ${n} characters.</small></label>
  <label>Type the password again<input name="password2" type="password" required minlength="${n}" autocomplete="new-password"></label></div>`;
const userField = ph => `<label>Choose a username<input name="username" required minlength="3" maxlength="24" autocapitalize="none" spellcheck="false" autocomplete="username" placeholder="letters and numbers, e.g. ${ph}"></label>`;
STEM.pages.push({
  name: 'signup', match: r => r === 'signup' ? { kind: null } : /^signup-(student|educator|teacher|school|tutor|parent)$/.test(r) ? { kind: r.slice(7) } : null,
  title: () => 'Create an account',
  render(el, { kind }) {
    if (STEM.state.user) { STEM.at.hash = 'dashboard'; return; }
    const ico = STEM.ico || (() => '');
    if (!kind) {
      el.innerHTML = `<div class="band auband"><div class="wrap"><div class="auth">${STEM.authSide('<h2>Create your Supademy account</h2><p>Who are you? Each kind of account gets its own dashboard.</p>')}<div class="aumain">
        ${[['To learn', ['student', 'parent']], ['To teach', ['teacher', 'educator', 'tutor']], ['For a whole school', ['school']]].map(([h, ks]) => `<p class="kindh">${h}</p>
        <div class="kindgrid">${ks.map(k => [k, ACCOUNT_KINDS[k]]).map(([k, x]) => `<a class="kindcard" href="#signup-${k}" style="--c:${x.tone}"><span class="kico">${ico(x.icon)}</span><b>${x.title}</b><span>${x.line}</span></a>`).join('')}</div>`).join('')}
        <div class="gsign" hidden><div class="ordiv"><span>or</span></div><button type="button" class="btn ghost gbtn2">${STEM.GOOGLE_G || ''} Sign up with Google</button><p class="note center">Then you choose student, teacher, parent, tutor or school.</p></div>
        <p class="note center">Already have an account? <a href="#login">Log in</a></p></div></div></div></div>`;
      STEM.authNotes(el); store().authProviders().then(p => { if (p && p.google) el.querySelector('.gsign').hidden = false; }).catch(() => {});
      el.querySelector('.gbtn2').onclick = async () => { try { await store().googleSignIn(); } catch (er) { ui.toast(ui.err(er)); } };
      return;
    }
    const K = ACCOUNT_KINDS[kind], adult = kind !== 'student', n = adult ? 8 : 6;
    const back = `<a class="backlink" href="#signup">${ico('arrow', 'flip')} All account types</a>`;
    const fields = {
      student: `<fieldset class="choice"><legend>How will you learn?</legend>
          <label class="opt"><input type="radio" name="how" value="class" checked><span><b>With my class</b><small>My teacher gave me a class code</small></span></label>
          <label class="opt"><input type="radio" name="how" value="own"><span><b>On my own</b><small>Labs, projects, challenges and community. You can join a class later.</small></span></label></fieldset>
        <label class="codef">Class code<input name="code" maxlength="8" autocapitalize="characters" spellcheck="false" placeholder="e.g. TANA26"></label>
        <label>Full name<input name="full_name" required maxlength="80" autocomplete="name"></label>
        <label>Grade<select name="grade"><option value="">Choose…</option>${ui.grades.map(g => `<option>${g}</option>`).join('')}<option>Other</option></select></label>
        ${userField('abebe.k')}${pwField(n)}`,
      educator: `<label>Full name<input name="full_name" required maxlength="80" autocomplete="name" placeholder="e.g. Meron Tesfaye"></label>
        <label>What you teach<input name="subject" maxlength="40" placeholder="e.g. Physics and Maths, grades 9–12"></label>
        ${userField('meron.t')}${pwField(n)}
        <p class="note">You will see only the students who join one of your classes with its code. School data stays with each school.</p>`,
      teacher: `<label>Your school<select name="school" required><option value="">Loading the schools…</option></select></label>
        <label>School teacher code <small class="muted">(from your school's admin)</small><input name="code" maxlength="20" autocapitalize="characters" spellcheck="false"><small class="note">Leave empty to ask the school to approve you</small></label>
        <label>Full name<input name="full_name" required maxlength="80" autocomplete="name" placeholder="e.g. Ato Tesfaye Alemu"></label>
        <label>Subject(s) you teach<input name="subject" maxlength="40" placeholder="e.g. Physics, Maths"></label>
        ${userField('tesfaye.a')}${pwField(n)}`,
      tutor: `<label>Full name <small class="muted">(as on your official ID: the Supademy team checks it)</small><input name="full_name" required maxlength="80" autocomplete="name"></label>
        <label>What you teach<input name="subject" maxlength="40" placeholder="e.g. Maths and physics, grades 9–12"></label>
        ${userField('mekdes.a')}${pwField(n)}
        <p class="note">Next you write your tutor profile. Families see it only after the Supademy team checks your ID in person and one reference.</p>`,
      parent: `<label>Full name<input name="full_name" required maxlength="80" autocomplete="name"></label>
        ${userField('tsehay.w')}${pwField(n)}
        <p class="note">Parents can ask tutors for sessions online or at home. Your children keep their own student accounts.</p>`,
      school: `<h3 class="fsub">The school</h3>
        <label>School name<input name="sname" required maxlength="120" placeholder="e.g. Bahir Dar Academy"></label>
        <div class="row2"><label>City or town<input name="city" maxlength="80"></label><label>Region<input name="region" maxlength="80"></label></div>
        <div class="row2"><label>Country<input name="country" maxlength="60" value="Ethiopia"></label><label>Number of students<input name="students" type="number" min="0" max="100000" inputmode="numeric"></label></div>
        <h3 class="fsub">You</h3>
        <label>Your full name<input name="full_name" required maxlength="80" autocomplete="name"></label>
        <label>Your role at the school<input name="role" maxlength="80" placeholder="e.g. Director, ICT head"></label>
        <div class="row2"><label>Phone<input name="phone" type="tel" maxlength="40" autocomplete="tel"></label><label>Email<input name="email" type="email" maxlength="120" autocomplete="email"></label></div>
        <label>Anything we should know? <small class="muted">(optional)</small><textarea name="message" rows="3" maxlength="2000"></textarea></label>
        ${userField('director.bda')}${pwField(n)}
        <p class="note">Your account waits while the Supademy team contacts you. Your school then gets its own space, address and admin dashboard.</p>`
    }[kind];
    el.innerHTML = `<div class="band auband"><div class="wrap"><div class="auth">${STEM.authSide(`<h2>${K.title}</h2><p>${K.line}</p>`)}<div class="aumain">${back}<form class="card login stackform signform" aria-label="${K.title}">
      ${fields}
      <button class="btn y lsubmit">${kind === 'school' ? 'Send our request' : 'Create my account'}</button><p class="formmsg" aria-live="polite"></p>
      <p class="note">Already have an account? <a href="#login">Log in</a></p><p class="note"><a href="#privacy">What we keep about you</a></p></form></div></div></div></div>`;
    STEM.authNotes(el); const f = el.querySelector('form'), msg = f.querySelector('.formmsg'), v = k => f.elements[k] ? f.elements[k].value : '';
    const peek = f.querySelector('.lpeek');
    peek.onclick = () => { const show = f.password.type === 'password'; f.password.type = f.password2.type = show ? 'text' : 'password'; peek.setAttribute('aria-pressed', String(show)); peek.setAttribute('aria-label', show ? 'Hide the password' : 'Show the password'); f.password.focus(); };
    f.username.oninput = () => { f.username.value = f.username.value.toLowerCase().replace(/[^a-z0-9._-]/g, ''); };
    if (kind === 'student') {
      const sync = () => { const own = f.querySelector('input[name=how]:checked').value === 'own'; f.querySelector('.codef').hidden = own; f.code.required = !own; };
      f.querySelectorAll('input[name=how]').forEach(r => r.onchange = sync); sync();
      try { f.code.value = sessionStorage.getItem('askolarJoin') || ''; } catch (e) {}   // they came from a class their teacher shared
    }
    if (kind === 'teacher') {
      let want = ''; try { want = sessionStorage.getItem('branaSignupSchool') || ''; } catch (e) {}
      store().listSchools().then(STEM.joinable).then(list => { f.school.innerHTML = list.length ? '<option value="">Choose your school…</option>' + list.map(x => `<option value="${E(x.slug)}" ${x.slug === want ? 'selected' : ''}>${E(x.name)}${x.city ? ' · ' + E(x.city) : ''}</option>`).join('') : '<option value="">No school is on Supademy yet</option>'; })
        .catch(() => { f.school.innerHTML = '<option value="">The schools could not be loaded</option>'; });
    }
    f.onsubmit = async e => { e.preventDefault();
      if (f.password.value !== f.password2.value) { msg.textContent = 'The two passwords are different.'; return; }
      msg.textContent = kind === 'school' ? 'Sending your request…' : 'Creating your account…';
      const base = { as: kind, full_name: v('full_name'), username: v('username'), password: v('password') };
      const data = kind === 'student' ? { ...base, independent: f.querySelector('input[name=how]:checked').value === 'own', code: f.querySelector('input[name=how]:checked').value === 'own' ? '' : v('code'), grade: v('grade') }
        : kind === 'school' ? { ...base, school: { name: v('sname'), city: v('city'), region: v('region'), country: v('country'), students: v('students'), role: v('role'), phone: v('phone'), email: v('email'), message: v('message') } }
        : { ...base, code: v('code'), subject: v('subject'), ...(kind === 'teacher' ? { school: v('school') } : {}) };
      try { const r = await store().signup(data);
        try { sessionStorage.removeItem('askolarJoin'); } catch (er) {}
        msg.textContent = 'Account created. Logging in…'; await store().signIn(r.username, f.password.value);
        const door = STEM.signupFrom ? await STEM.signupFrom(r) : '', go = h => { STEM.at.hash = door || h; };
        if (r.request) { ui.toast('Thank you! The Supademy team will contact you about your school.'); go('dashboard'); }
        else if (r.role === 'tutor') { ui.toast('Welcome! Write your tutor profile next.'); go('my/tutors/profile'); }
        else if (r.role === 'parent') { ui.toast('Welcome! Link your child with a family code, or find a tutor.'); go('my/family'); }
        else if (r.role === 'educator') { ui.toast('Welcome! Create your first class and share its code with your students.'); go('my/academy'); }
        else if (r.role === 'teacher') { ui.toast('Welcome! Your teacher account is ready. Create your first class.'); go('my/academy'); }
        else if (r.role === 'pending') { try { sessionStorage.removeItem('branaSignupSchool'); } catch (er) {} ui.toast('Account created. The school\'s admin will approve it soon.'); go('dashboard'); }
        else if (r.class_name) { ui.toast(`Welcome! You joined ${r.class_name}.`); go('my/academy'); }
        else { ui.toast('Welcome to Supademy! Start with a lab.'); go('my/labs'); }
      } catch (er) { msg.textContent = ui.err(er); } };
  }
});
})();
