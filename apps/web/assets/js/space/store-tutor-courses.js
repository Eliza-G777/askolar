/* Tutor courses in the data layer (phase 13): who has a place in a tutor's course. The course itself is saved and read
   with the same functions as every course (store-lectures.js). LIVE: the database checks every rule, see
   backend/supabase/migrations/*_askolar_tutor_courses.sql. DEMO: this browser copies the same rules. */
(() => {
/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space;
  const missing = e => /PGRST202|does not exist|schema cache/i.test((e && (e.message || e.code)) || '');
  // before the database update these lists are empty, so the pages still open
  const list = async p => { try { return (await p) || []; } catch (e) { if (missing(e)) return []; throw e; } };
  return {
    tutorCourses: username => list(rpc('tutor_courses', { p_username: username || null })),
    async tutorCoursePage(id) { try { return await rpc('tutor_course_page', { p_course: id }); } catch (e) { if (missing(e)) return null; throw e; } },
    myTutorCourses: () => list(rpc('my_tutor_courses')),
    tutorCoursePeople: id => list(rpc('tutor_course_people', { p_course: id })),
    myCoursePlaces: () => list(rpc('my_course_places')),
    askTutorCourse: (id, { agree = false, note = '', student = null } = {}) => rpc('ask_tutor_course', { p_course: id, p_agree: !!agree, p_note: note, p_student: student }),
    inviteTutorCourse: (id, requestId) => rpc('invite_tutor_course', { p_course: id, p_request: requestId }),
    setCoursePlace: (id, userId, status) => rpc('set_course_place', { p_course: id, p_user: userId, p_status: status })
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, db = () => S.db(), me = () => S.me(), { save, uid, nowISO } = S;
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const T = () => { const d = db(); d.course_members = d.course_members || []; seed(d); return d; };
  const run = f => { try { const v = f(T()); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const audit = (action, c, details) => STEM.demoAudit && STEM.demoAudit(action, 'course', c.id, details, null);
  const U = id => (db().users || []).find(u => u.id === id) || {};
  const profile = id => (db().tutor_profiles || []).find(t => t.user_id === id) || {};
  const course = id => (db().courses || []).find(c => c.id === id && c.tutor_id);
  const isOpen = c => !!c && c.published && profile(c.tutor_id).status === 'approved' && U(c.tutor_id).role === 'tutor';
  const guards = (sid, gid = (me() || {}).id) => (db().guardianships || []).some(g => g.student_id === sid && g.guardian_id === gid && g.status === 'active');
  const runs = c => !!c && (S.ownsCourse(c) || (!!me() && me().role === 'admin'));
  const short = u => { const p = String(u.full_name || u.username || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
  const nameOf = u => me() && (u.id === me().id || me().role === 'admin' || guards(u.id) || u.age_band === 'adult') ? u.full_name || u.username : short(u);
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); };
  const tell = (sid, title, body) => (db().guardianships || []).filter(g => g.student_id === sid && g.status === 'active' && g.guardian_id !== (me() || {}).id).forEach(g => notify(g.guardian_id, 'tutor.course.guardian', title, body, '#my/tutors/places'));
  const count = (k, id, f = () => true) => (db()[k] || []).filter(x => x.course_id === id && f(x)).length;
  const card = c => ({ id: c.id, title: c.title, subject_id: c.subject_id, grade: c.grade, description: c.description, color: c.color, logo: c.logo, meets: c.meets || '', published: !!c.published, tutor_id: c.tutor_id,
    tutor_username: U(c.tutor_id).username, tutor_name: U(c.tutor_id).full_name, open: isOpen(c), weeks: count('course_units', c.id), lectures: count('lessons', c.id), students: count('course_members', c.id, m => m.status === 'active') });
  const place = (id, user) => db().course_members.find(m => m.course_id === id && m.user_id === user);
  const put = (c, user, status, note, agreed) => { let m = place(c.id, user); if (!m) { m = { course_id: c.id, user_id: user, created_at: nowISO() }; db().course_members.push(m); }
    Object.assign(m, { status, note: String(note || '').trim().slice(0, 500), agreed_at: agreed ? nowISO() : null, changed_by: me().id, updated_at: nowISO() }); };
  const done = (c, user) => (db().lesson_progress || []).filter(p => p.course_id === c.id && p.user_id === user).length;

  // one example course, so the demo has something to open
  const seed = d => {
    if (d.tutor_seeded_course || !d.courses || !d.users) return;
    const t = d.users.find(u => u.username === 'mekdes' && u.role === 'tutor'); if (!t) return; d.tutor_seeded_course = true;
    const cid = uid(), w = [uid(), uid()], day = 864e5, at = (n, h) => { const x = new Date(Date.now() + n * day); x.setHours(h, 0, 0, 0); return x.toISOString(); };
    d.courses.push({ id: cid, tutor_id: t.id, created_by: t.id, instructor_id: t.id, school_id: null, term_id: null, title: 'Exam physics: motion in four weeks', code: '', subject_id: 'physics', grade: 'Grade 12', color: '#e9a400', published: true, position: 0, created_at: nowISO(),
      description: 'A short online course for grade 12 students who want to feel sure about motion questions in the national exam. One lecture a week, practice after each one, and your questions answered.', meets: 'Saturdays, 10:00, online',
      syllabus: { objectives: '- Read and draw motion graphs\n- Choose the right equation of motion\n- Solve exam questions in under two minutes', policies: '- Ask under the lecture, so everyone learns from the answer\n- A parent is welcome to join any lecture' } });
    d.course_units = d.course_units || []; d.lessons = d.lessons || []; d.assignments = d.assignments || [];
    d.course_units.push({ id: w[0], course_id: cid, position: 1, title: 'Week 1: Motion graphs', summary: 'What the slope and the area tell you.', starts_on: null }, { id: w[1], course_id: cid, position: 2, title: 'Week 2: Equations of motion', summary: 'Three equations and when to use each.', starts_on: null });
    const L = (position, unit_id, title, o) => d.lessons.push({ id: uid(), course_id: cid, position, unit_id, title, kind: 'lecture', minutes: 45, body: '', video_url: '', resources: '', lab_id: '', exam_id: null, slides_url: '', slides: '', transcript: '', takeaways: '', room: '', lecturer_id: t.id, scheduled_at: null, release_at: null, ...o });
    L(1, w[0], 'Reading a distance–time graph', { scheduled_at: at(-2, 10), slides: '# Distance–time graphs\n- The slope is the speed\n- A flat line means the object stands still\n---\n## Try it\nA bus covers 300 m in 20 s. What is its speed?', body: 'The **slope** of a distance–time graph is the speed: change in distance divided by change in time.\n\n- Steep line: fast\n- Flat line: not moving\n- Curve: the speed is changing', takeaways: '- Slope of distance–time = speed\n- A flat line means rest' });
    L(2, w[0], 'Reading a velocity–time graph', { scheduled_at: at(5, 10), release_at: at(5, 10), body: 'The slope is the acceleration and the area under the line is the displacement.' });
    L(3, w[1], 'Choosing the right equation', { scheduled_at: at(12, 10), release_at: at(12, 10), body: 'List what you know, list what you need, and pick the equation with only those letters.' });
    d.assignments.push({ id: uid(), course_id: cid, position: 1, title: 'Five graph questions', instructions: 'Draw the distance–time graph of your walk to school. Mark where you stood still and work out your fastest speed.', due_date: null, points: 10, published: true, created_at: nowISO() });
  };
  try { T(); save(); } catch (e) { /* the demo opens without the example */ }

  const base = { deleteCourse: s.deleteCourse.bind(s), saveCourseFull: s.saveCourseFull.bind(s) };
  return {
    tutorCourses: username => run(d => d.courses.filter(c => c.tutor_id && isOpen(c) && profile(c.tutor_id).listed && (!username || U(c.tutor_id).username === String(username).toLowerCase())).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).map(card)),
    tutorCoursePage: id => run(d => { const c = course(id); if (!c) return null;
      const my = d.course_members.filter(m => me() && m.course_id === id && (m.user_id === me().id || guards(m.user_id)));
      if (!(isOpen(c) && profile(c.tutor_id).listed) && !runs(c) && !(c.published && my.some(m => ['requested', 'invited', 'active'].includes(m.status)))) return null;
      const order = (a, b) => a.position - b.position;
      return { ...card(c), syllabus: c.syllabus || {}, mine: runs(c), units: (d.course_units || []).filter(u => u.course_id === id).sort(order).map(({ id: uId, title, summary, starts_on }) => ({ id: uId, title, summary, starts_on })),
        lessons: d.lessons.filter(l => l.course_id === id).sort(order).map(({ unit_id, title, kind, minutes }) => ({ unit_id, title, kind, minutes })), places: my.map(m => ({ user_id: m.user_id, status: m.status })) }; }),
    myTutorCourses: () => run(d => { need(); return d.courses.filter(c => c.tutor_id === me().id && S.ownsCourse(c)).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).map(c => ({ ...card(c), waiting: count('course_members', c.id, m => m.status === 'requested') })); }),
    tutorCoursePeople: id => run(d => { const c = course(id); if (!runs(c)) return []; return d.course_members.filter(m => m.course_id === id).sort((a, b) => b.updated_at.localeCompare(a.updated_at))
      .map(m => ({ user_id: m.user_id, name: nameOf(U(m.user_id)), grade: U(m.user_id).grade || '', status: m.status, note: m.note, updated_at: m.updated_at, done: done(c, m.user_id) })); }),
    myCoursePlaces: () => run(d => { need(); return d.course_members.filter(m => m.user_id === me().id || guards(m.user_id)).sort((a, b) => b.updated_at.localeCompare(a.updated_at)).map(m => { const c = course(m.course_id);
      return c && { ...card(c), user_id: m.user_id, student: nameOf(U(m.user_id)), status: m.status, updated_at: m.updated_at, done: done(c, m.user_id) }; }).filter(Boolean); }),
    askTutorCourse: (id, { agree = false, note = '', student = null } = {}) => run(d => { const u = need(), sid = student || u.id, byParent = sid !== u.id, c = course(id);
      if (byParent && !guards(sid)) throw new Error('You can ask only for yourself or a child linked to your account');
      if (U(sid).role !== 'student') throw new Error('Courses are for students. A parent asks for a linked child.');
      if (!agree) throw new Error('Read and accept the safety rules first');
      const m = place(id, sid) || {};
      if (!isOpen(c) || (m.status !== 'invited' && !profile(c.tutor_id).listed)) throw new Error('This course is not open');
      if (m.status === 'active') throw new Error('This student already has a place');
      if (m.status === 'requested') throw new Error('You already asked. Wait for the tutor to answer.');
      if (m.status === 'removed') throw new Error('The tutor ended this place. Ask the tutor to invite you again.');
      if (m.status === 'stopped' && !byParent) throw new Error('A parent ended this place, so a parent has to ask again');
      if (m.status !== 'invited' && d.course_members.filter(x => x.user_id === sid && x.status === 'requested').length >= 5) throw new Error('You have 5 requests waiting for an answer. Wait for a tutor to reply first.');
      const st = m.status === 'invited' ? 'active' : 'requested'; put(c, sid, st, note, true);
      notify(c.tutor_id, st === 'active' ? 'tutor.course.joined' : 'tutor.course.request', st === 'active' ? 'A student accepted your invitation' : 'A student asks for a place in your course', c.title, '#my/tutors/courses/' + c.id);
      tell(sid, st === 'active' ? 'Your child joined a tutor course' : 'Your child asked for a place in a tutor course', c.title);
      if (byParent) notify(sid, 'tutor.course.asked', 'A parent asked for a place for you', c.title, '#my/tutors/places');
      return st; }),
    inviteTutorCourse: (id, requestId) => run(d => { const u = need(), c = course(id); if (!c || !S.ownsCourse(c)) throw new Error('Course not found');
      if (!c.published) throw new Error('Publish the course first'); if (!isOpen(c)) throw new Error('This course is not open');
      const r = (d.tutor_requests || []).find(x => x.id === requestId && x.tutor_id === u.id && ['accepted', 'completed'].includes(x.status)); if (!r) throw new Error('You can invite only people whose request for sessions you accepted');
      const link = '#tutor-course/' + c.id, week = Date.now() - 7 * 864e5;
      if (U(r.requester_id).role !== 'student') {
        if ((d.notifications || []).some(n => n.user_id === r.requester_id && n.kind === 'tutor.course.invited' && n.link === link && Date.parse(n.created_at) > week)) throw new Error('You told this family about the course in the last 7 days');
        notify(r.requester_id, 'tutor.course.invited', 'A tutor invites your child to a course', c.title, link); return 'told'; }
      const m = place(id, r.requester_id) || {};
      const no = { active: 'This student already has a place', invited: 'You already invited this student', requested: 'This student already asked: accept the request', stopped: 'A parent ended this place, so a parent has to ask again' }[m.status]; if (no) throw new Error(no);
      if (m.status === 'declined' && m.changed_by === m.user_id && Date.parse(m.updated_at) > week) throw new Error('This student said no. You can invite again after 7 days.');
      put(c, r.requester_id, 'invited', '', false); notify(r.requester_id, 'tutor.course.invited', 'A tutor invites you to a course', c.title, link); tell(r.requester_id, 'A tutor invited your child to a course', c.title);
      return 'invited'; }),
    setCoursePlace: (id, userId, status) => run(() => { const u = need(), c = course(id), m = place(id, userId);
      const side = !m ? null : userId === u.id ? 'student' : S.ownsCourse(c) ? 'tutor' : guards(userId) ? 'parent' : u.role === 'admin' ? 'tutor' : null; if (!side) throw new Error('Place not found');
      const was = m.status, ok = side === 'tutor' ? (was === 'requested' && ['active', 'declined'].includes(status)) || (was === 'invited' && status === 'declined') || (was === 'active' && status === 'removed')
        : side === 'student' ? (was === 'invited' && status === 'declined') || (['active', 'requested'].includes(was) && status === 'left') : ['active', 'requested', 'invited'].includes(was) && status === 'stopped';
      if (!ok) throw new Error('That change is not possible now'); if (status === 'active' && !isOpen(c)) throw new Error('This course is not open');
      Object.assign(m, { status, changed_by: u.id, updated_at: nowISO() });
      if (side === 'tutor') {
        notify(userId, 'tutor.course.' + ({ active: 'accepted', declined: 'declined' }[status] || 'ended'), status === 'active' ? 'You have a place in a tutor course' : was === 'invited' ? 'A tutor took back an invitation' : status === 'declined' ? 'The tutor could not give you a place' : 'Your place in a tutor course ended', c.title, status === 'active' ? '#course-' + c.id : '#my/tutors/places');
        if (was !== 'invited') tell(userId, { active: 'Your child has a place in a tutor course', declined: 'The tutor could not give your child a place' }[status] || 'Your child\'s place in a tutor course ended', c.title);
      } else { notify(c.tutor_id, 'tutor.course.ended', status === 'declined' ? 'A student said no to your invitation' : was === 'requested' ? 'A student took back a request' : 'A student left your course', c.title, '#my/tutors/courses/' + c.id);
        if (side === 'parent') notify(userId, 'tutor.course.ended', 'A parent ended your place in a tutor course', c.title, '#my/tutors/places'); }
      if (['removed', 'stopped'].includes(status)) audit('tutor.course.' + status, c, { user: userId, was }); }),
    async saveCourseFull(c, ...rest) { const before = c.id && course(c.id), was = !!(before && before.published), id = await base.saveCourseFull(c, ...rest), now = course(id);
      if (now && !!now.published !== was) { audit(now.published ? 'tutor.course.publish' : 'tutor.course.unpublish', now, { title: now.title }); save(); } return id; },
    async deleteCourse(id) { const c = copy(course(id)), who = c ? T().course_members.filter(m => m.course_id === id && ['active', 'requested', 'invited'].includes(m.status)).map(m => m.user_id) : [];
      await base.deleteCourse(id);
      return run(d => { d.course_members = d.course_members.filter(m => m.course_id !== id); if (c) { who.forEach(u => notify(u, 'tutor.course.closed', 'A tutor course was closed', c.title, '#my/tutors/places')); audit('tutor.course.delete', c, { title: c.title }); } }); }
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
