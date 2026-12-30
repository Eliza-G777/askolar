/* Lecture Hall in the data layer, for LIVE (Supabase checks every rule; see backend/supabase/migrations/*_askolar_lecture_hall.sql)
   and DEMO (this browser copies the rules).
   - getCourse(id) also returns the course's units, the sections it is for, its outline (every lecture's title and time,
     with "open" saying whether it can be read yet) and the names of its teachers.
   - saveCourseFull(course, units, lessons, assignments, sections): saves everything in one step.
   - Lectures: private notes, questions and answers, announcements, and the week's timetable. */
(() => {
const KINDS = STEM.LECTURE_KINDS = [['lecture', 'Lecture'], ['lesson', 'Lesson'], ['tutorial', 'Tutorial'], ['lab', 'Lab session'], ['reading', 'Reading']];
const SYLLABUS = STEM.SYLLABUS_FIELDS = [['objectives', 'What students will learn'], ['grading', 'How the course is graded'], ['textbook', 'Textbook and readings'], ['office_hours', 'Office hours'], ['policies', 'Course rules']];
const newId = () => STEM.id();
STEM.newId = STEM.newId || newId;
const iso = v => { if (!v) return null; const d = new Date(v); return isNaN(d) ? null : d.toISOString(); };
const clean = (v, n) => String(v == null ? '' : v).slice(0, n);
// The readings of a lab result: short "what: value" pairs, at most 20 (the database keeps the same limits)
STEM.cleanReadings = list => (Array.isArray(list) ? list : []).map(x => ({ label: clean((x || {}).label, 80).trim(), value: clean((x || {}).value, 80).trim() }))
  .filter(x => x.label && x.value).slice(0, 20);

// What every course save sends, checked the same way in both back ends
const courseFields = c => {
  const syl = {}; SYLLABUS.forEach(([k]) => { const v = clean((c.syllabus || {})[k], 4000).trim(); if (v) syl[k] = v; });
  return { code: clean(c.code, 20).trim().toUpperCase(), instructor_id: c.instructor_id || null, term_id: c.term_id || null, meets: clean(c.meets, 160).trim(), syllabus: syl };
};
const unitsOk = units => (units || []).filter(u => String(u.title || '').trim()).map(u => ({ id: u.id || newId(), title: clean(u.title, 120).trim(), summary: clean(u.summary, 1000), starts_on: u.starts_on || null }));
const lessonOk = (l, unitIds) => {
  const slides_url = String(l.slides_url || '').trim();
  if (slides_url && !/^https:\/\//i.test(slides_url)) throw new Error(`The slides link in "${l.title}" must start with https://`);
  const scheduled_at = iso(l.scheduled_at), release_at = l.release_mode === 'given' ? scheduled_at : l.release_mode === 'now' ? null : iso(l.release_at);
  return { ...l, id: l.id || newId(), kind: KINDS.some(k => k[0] === l.kind) ? l.kind : 'lesson', unit_id: l.unit_id && unitIds.has(l.unit_id) ? l.unit_id : null,
    slides_url, slides: clean(l.slides, 60000), transcript: clean(l.transcript, 100000), takeaways: clean(l.takeaways, 4000), room: clean(l.room, 60).trim(),
    scheduled_at, release_at, lecturer_id: l.lecturer_id || null };
};
STEM.LECTURE = { courseFields, unitsOk, lessonOk };

// The course plus everything the lecture pages need, the same shape from both back ends
const finish = (d, units, sections, outline, names) => {
  const open = new Map(d.lessons.map(l => [l.id, l]));
  const rows = outline ? outline.map(o => ({ ...o, position: o.position ?? o.pos })) : d.lessons.map(l => ({ id: l.id, unit_id: l.unit_id || null, position: l.position, title: l.title, kind: l.kind || 'lesson', minutes: l.minutes, scheduled_at: l.scheduled_at || null, release_at: l.release_at || null, room: l.room || '', lecturer_id: l.lecturer_id || null, open: true }));
  rows.forEach(r => { r.open = !!r.open && open.has(r.id); });
  return { ...d, course: { code: '', meets: '', syllabus: {}, instructor_id: null, term_id: null, ...d.course }, units: units || [], sections: sections || [],
    outline: rows.sort((a, b) => a.position - b.position), teachers: Object.fromEntries((names || []).map(n => [n.id, n.full_name])) };
};

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const base = { getCourse: s.getCourse.bind(s), saveCourse: s.saveCourse.bind(s) };
  const soft = async (p, d) => { try { return await p; } catch (e) { return d; } };
  const missing = e => /save_course_v2|PGRST202|does not exist|schema cache/i.test((e && (e.message || e.code)) || '');
  return {
    async getCourse(id) {
      const d = await base.getCourse(id);
      const [units, secs, outline, names] = await Promise.all([
        soft(q(sb().from('course_units').select('*').eq('course_id', id).order('position')), []),
        soft(q(sb().from('course_sections').select('section_id').eq('course_id', id)), []),
        soft(rpc('course_outline', { p_course: id }), null),
        soft(rpc('course_teacher_names', { p_course: id }), [])]);
      return finish(d, units, secs.map(x => x.section_id), outline, names);
    },
    async saveCourseFull(course, units, lessons, assignments, sections = null) {
      const us = unitsOk(units), ids = new Set(us.map(u => u.id)), ls = lessons.map(l => lessonOk(l, ids));
      const { logo, ...c } = { ...course, ...courseFields(course) };
      let id;
      try { id = await rpc('save_course_v2', { p_course: c, p_units: us, p_lessons: ls, p_assignments: assignments, p_sections: sections }); }
      catch (e) { if (!missing(e)) throw e; return base.saveCourse(course, ls, assignments); }   // database update not applied yet
      id = typeof id === 'string' ? id : (id && id.id) || course.id;
      if (logo !== undefined) { try { await q(sb().from('courses').update({ logo }).eq('id', id)); } catch (e) { /* no logo column */ } }
      return id;
    },
    lectureTimetable: (from, to) => soft(rpc('lecture_timetable', { p_from: iso(from), p_to: iso(to) }), []),
    lectureQA: lessonId => soft(rpc('lecture_qa', { p_lesson: lessonId }), []),
    async askLecture(lessonId, courseId, body) { const b = String(body || '').trim(); if (!b) throw new Error('Type your question'); await q(sb().from('lecture_questions').insert({ lesson_id: lessonId, course_id: courseId, body: b.slice(0, 2000) })); },
    answerLecture: (id, answer) => q(sb().from('lecture_questions').update({ answer: String(answer || '').trim().slice(0, 4000) }).eq('id', id)),
    pinLecture: (id, pinned) => q(sb().from('lecture_questions').update({ pinned: !!pinned }).eq('id', id)),
    hideLecture: (id, hidden) => q(sb().from('lecture_questions').update({ hidden: !!hidden }).eq('id', id)),
    deleteLectureQ: id => q(sb().from('lecture_questions').delete().eq('id', id)),
    async voteLecture(id, on) { if (on) await q(sb().from('lecture_question_votes').upsert({ question_id: id, user_id: me().id }, { onConflict: 'question_id,user_id', ignoreDuplicates: true })); else await q(sb().from('lecture_question_votes').delete().eq('question_id', id).eq('user_id', me().id)); },
    // a student's saved result for a lecture's lab, and the whole class's for its teachers
    async myLabResult(lessonId) { const r = await soft(q(sb().from('lab_results').select('note,readings,saved_at').eq('lesson_id', lessonId).eq('user_id', me().id)), []); return r[0] || null; },
    async saveLabResult(lessonId, note, readings) {
      try { await rpc('save_lab_result', { p_lesson: lessonId, p_note: String(note || ''), p_readings: STEM.cleanReadings(readings) }); }
      catch (e) { if (missing(e)) throw new Error('Saving lab results needs a database update from your school.'); throw e; }
    },
    lessonLabResults: lessonId => soft(rpc('lesson_lab_results', { p_lesson: lessonId }), []),
    async lectureNote(lessonId) { const r = await soft(q(sb().from('lecture_notes').select('body,updated_at').eq('lesson_id', lessonId).eq('user_id', me().id)), []); return r[0] || null; },
    saveLectureNote: (lessonId, body) => q(sb().from('lecture_notes').upsert({ user_id: me().id, lesson_id: lessonId, body: String(body || '').slice(0, 20000), updated_at: new Date().toISOString() }, { onConflict: 'user_id,lesson_id' })),
    courseAnnouncements: courseId => soft(q(sb().from('course_announcements').select('*').eq('course_id', courseId).order('pinned', { ascending: false }).order('created_at', { ascending: false })), []),
    async postAnnouncement(courseId, a) { const title = String(a.title || '').trim(); if (!title) throw new Error('Give the announcement a title');
      await q(sb().from('course_announcements').insert({ course_id: courseId, title: title.slice(0, 120), body: String(a.body || '').slice(0, 5000), pinned: !!a.pinned })); },
    deleteAnnouncement: id => q(sb().from('course_announcements').delete().eq('id', id))
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, db = () => S.db(), me = () => S.me(), { uid, nowISO } = S;
  const base = { getCourse: s.getCourse.bind(s), listCourses: s.listCourses.bind(s), saveCourse: s.saveCourse.bind(s), deleteCourse: s.deleteCourse.bind(s), completeLesson: s.completeLesson.bind(s) };
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); S.save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const TABLES = ['course_units', 'course_sections', 'lecture_notes', 'lecture_questions', 'lecture_question_votes', 'course_announcements', 'lab_results'];
  const T = () => { const d = db(); TABLES.forEach(k => { d[k] = d[k] || []; }); seed(d); return d; };
  const S1 = () => (STEM.DEMO_SCHOOL || {}).id;
  const cSchool = c => !c ? null : c.school_id === undefined || c.school_id === 'school-1' ? S1() : c.school_id;
  const U = id => (db().users || []).find(u => u.id === id) || {};
  const isTeach = () => !!me() && ['teacher', 'admin', 'educator'].includes(me().role);
  const staffOf = c => !!c && !!c.tutor_id ? S.ownsCourse(c) || (!!me() && me().role === 'admin') : !!c && isTeach() && (S.staffIn(cSchool(c)) || c.created_by === me().id);
  const sectionOk = c => { const secs = T().course_sections.filter(x => x.course_id === c.id).map(x => x.section_id);
    return !secs.length || staffOf(c) || S.staffIn(cSchool(c)) || (db().section_members || []).some(m => m.user_id === (me() || {}).id && secs.includes(m.section_id)); };
  const course = id => (db().courses || []).find(c => c.id === id);
  // a tutor's course is online, and is published only once the Supademy team lists the tutor
  const checkTutorCourse = (c, old, ls) => { const t = (db().tutor_profiles || []).find(x => x.user_id === (old ? old.tutor_id : me().id)) || {};
    if (me().role === 'tutor' && t.status === 'suspended') throw new Error('Your tutor profile is paused');
    if (ls.some(l => l.room)) throw new Error('Tutor courses are online. In-person sessions are asked for by a parent in My requests.');
    if (c.published && !(old && old.published) && t.status !== 'approved') throw new Error('You can publish a course once the Supademy team lists your tutor profile. Save it as a draft until then.'); };
  const visible = c => !!c && !!me() && (c.tutor_id ? S.courseVisible(c) : staffOf(c) || (c.published && (cSchool(c) === null || cSchool(c) === S.schoolOf(me())) && sectionOk(c)));
  const lesson = id => (db().lessons || []).find(l => l.id === id);
  const isOpen = l => !!l && (staffOf(course(l.course_id)) || ((!l.release_at || new Date(l.release_at) <= Date.now()) && visible(course(l.course_id))));
  const short = u => { const p = String(u.full_name || u.username || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };

  const seed = d => {
    if (d.lecture_seeded || !d.courses || !d.users) return; d.lecture_seeded = true;
    const teacher = d.users.find(u => u.username === 'teacher'), abebe = d.users.find(u => u.username === 'abebe');
    if (!teacher) return;
    const day = 864e5, at = (days, h, m = 0) => { const x = new Date(Date.now() + days * day); x.setHours(h, m, 0, 0); return x.toISOString(); };
    const dateOf = days => new Date(Date.now() + days * day).toISOString().slice(0, 10);
    const cid = uid(), w = [uid(), uid(), uid()];
    d.courses.push({ id: cid, title: 'Mechanics', code: 'PHYS 101', subject_id: 'physics', grade: 'Grade 11', color: '#e9a400', published: true, position: 0, created_by: teacher.id, school_id: S1(), created_at: nowISO(),
      description: 'How things move and why: motion in one and two dimensions, forces and Newton\'s laws, work and energy. Two lectures a week, a tutorial, and labs in the Supademy simulations.',
      instructor_id: teacher.id, term_id: null, meets: 'Mon and Wed, 10:00–11:30 · Physics hall', syllabus: {
        objectives: '- Describe motion with distance, displacement, speed, velocity and acceleration\n- Use Newton\'s three laws to explain and predict motion\n- Solve problems with work, energy and power\n- Plan a simple experiment and report it clearly',
        grading: '- Problem sets: 20%\n- Lab reports: 20%\n- Mid-term exam: 25%\n- Final exam: 35%',
        textbook: 'Grade 11 Physics student textbook (Ministry of Education), units 1–3. Extra reading is linked in each lecture.',
        office_hours: 'Tuesday and Thursday, 14:00–15:00, Physics lab, or ask under any lecture.',
        policies: 'Watch each lecture before the tutorial. Hand work in on time; late work loses 10% a day. Work together, but write your own answers.' } });
    d.course_units.push({ id: w[0], course_id: cid, position: 1, title: 'Week 1: Describing motion', summary: 'The words physicists use for motion, and how to measure it.', starts_on: dateOf(-7) },
      { id: w[1], course_id: cid, position: 2, title: 'Week 2: Forces and Newton\'s laws', summary: 'Why things start, stop and turn.', starts_on: dateOf(0) },
      { id: w[2], course_id: cid, position: 3, title: 'Week 3: Work and energy', summary: 'A second way to solve motion problems.', starts_on: dateOf(7) });
    const L = (o) => ({ id: uid(), course_id: cid, video_url: '', resources: '', lab_id: '', exam_id: null, minutes: 45, slides_url: '', slides: '', transcript: '', takeaways: '', room: 'Physics hall', lecturer_id: teacher.id, kind: 'lecture', body: '', ...o });
    const lec = [
      L({ position: 1, unit_id: w[0], title: 'Distance, displacement and speed', scheduled_at: at(-6, 10), release_at: at(-6, 10),
        slides: '# Distance, displacement and speed\nPHYS 101 · Lecture 1\n---\n## Two ways to say "how far"\n- **Distance**: the length of the path (a scalar)\n- **Displacement**: from start to finish, with a direction (a vector)\n---\n## Speed\nAverage speed = distance ÷ time\n\nA bus goes 60 km in 1.5 h: its average speed is **40 km/h**.\n---\n## Check yourself\nYou walk 3 m east, then 4 m north.\n1. What distance did you walk?\n2. What is your displacement?',
        body: 'Motion is described with a few precise words. In this lecture we separate **distance** (how much ground you covered) from **displacement** (how far you are from where you started, and in which direction).\n\n- A scalar has only a size: distance, speed, time.\n- A vector has a size and a direction: displacement, velocity.\n\nAverage speed is the distance divided by the time taken.',
        takeaways: '- Distance is a scalar; displacement is a vector\n- Average speed = distance ÷ time\n- Always give units: m, s, m/s', transcript: 'Good morning everyone. Today we start with the language of motion. When you walk to school, how far did you go? There are two honest answers…' }),
      L({ position: 2, unit_id: w[0], title: 'Velocity and acceleration', scheduled_at: at(-4, 10), release_at: at(-4, 10), lab_id: 'projectile-motion',
        slides: '# Velocity and acceleration\nPHYS 101 · Lecture 2\n---\n## Velocity\nVelocity = displacement ÷ time, with a direction\n---\n## Acceleration\na = (v − u) ÷ t\n\nA car goes from 0 to 20 m/s in 5 s: a = **4 m/s²**\n---\n## In the lab\nOpen the projectile lab and change the angle. What stays the same?',
        body: '**Velocity** is speed with a direction. **Acceleration** tells how quickly velocity changes.\n\n1. Write down what you know (u, v, t).\n2. Use a = (v − u) ÷ t.\n3. Check the units: m/s².',
        takeaways: '- Velocity is a vector\n- a = (v − u) ÷ t, in m/s²\n- Slowing down is acceleration too (negative)' }),
      L({ position: 3, unit_id: w[1], title: 'Newton\'s first law and inertia', scheduled_at: at(1, 10), release_at: at(1, 10), body: 'Why does a ball keep rolling? Why do passengers lurch forward when a bus brakes?' }),
      L({ position: 4, unit_id: w[1], kind: 'tutorial', title: 'Tutorial: motion problems', minutes: 60, room: 'Room 12', scheduled_at: at(2, 14), release_at: null, body: 'Bring your answers to problem set 1. We work through the hardest questions together.' }),
      L({ position: 5, unit_id: w[1], title: 'Newton\'s second law: F = ma', scheduled_at: at(3, 10), release_at: at(3, 10) }),
      L({ position: 6, unit_id: w[2], title: 'Work and kinetic energy', scheduled_at: at(8, 10), release_at: at(8, 10) })];
    d.lessons.push(...lec);
    d.lab_results = d.lab_results || [];
    if (abebe) d.lab_results.push({ user_id: abebe.id, lesson_id: lec[1].id, course_id: cid, lab_id: 'projectile-motion', note: 'At 45° the ball went the farthest. 30° and 60° landed in the same place.', readings: [{ label: 'Launch speed', value: '20 m/s' }, { label: 'Range at 45°', value: '40.8 m' }], saved_at: at(-3, 16) });
    d.assignments = d.assignments || [];
    d.assignments.push({ id: uid(), course_id: cid, position: 1, title: 'Problem set 1: describing motion', instructions: '1. A runner covers 400 m in 80 s. What is her average speed?\n2. You walk 6 m north and 8 m south. Give your distance and displacement.\n3. A bike speeds up from 2 m/s to 8 m/s in 3 s. Find its acceleration.', due_date: dateOf(5), points: 20, published: true, created_at: nowISO() });
    d.course_announcements.push({ id: uid(), course_id: cid, author_id: teacher.id, title: 'Welcome to PHYS 101', body: 'Watch lecture 1 before Wednesday and try the questions at the end of the slides. Ask anything under the lecture: if you are wondering, others are too.', pinned: true, created_at: new Date(Date.now() - 7 * day).toISOString() });
    if (abebe) {
      const qid = uid();
      d.lecture_questions.push({ id: qid, lesson_id: lec[0].id, course_id: cid, author_id: abebe.id, body: 'If I walk around the whole running track and stop where I started, is my displacement zero?', answer: 'Yes. You covered 400 m of distance, but you ended where you began, so your displacement is zero. Your average velocity is zero too, even though your average speed is not.', answered_by: teacher.id, answered_at: new Date(Date.now() - 5 * day).toISOString(), pinned: true, hidden: false, created_at: new Date(Date.now() - 5.5 * day).toISOString() });
      d.lesson_progress = d.lesson_progress || []; d.lesson_progress.push({ user_id: abebe.id, lesson_id: lec[0].id, course_id: cid, completed_at: new Date(Date.now() - 5 * day).toISOString() });
    }
  };

  const shape = (c, d) => {
    const all = (db().lessons || []).filter(l => l.course_id === c.id).sort((a, b) => a.position - b.position), staff = staffOf(c);
    const openIds = new Set(all.filter(l => staff || !l.release_at || new Date(l.release_at) <= Date.now()).map(l => l.id));
    const outline = all.map(l => ({ id: l.id, unit_id: l.unit_id || null, position: l.position, title: l.title, kind: l.kind || 'lesson', minutes: l.minutes, scheduled_at: l.scheduled_at || null, release_at: l.release_at || null, room: l.room || '', lecturer_id: l.lecturer_id || null, open: openIds.has(l.id) }));
    const lessons = all.filter(l => openIds.has(l.id));
    const tIds = [c.instructor_id, ...all.map(l => l.lecturer_id)].filter(Boolean);
    return finish({ ...d, course: { ...c }, lessons }, T().course_units.filter(u => u.course_id === c.id).sort((a, b) => a.position - b.position),
      T().course_sections.filter(x => x.course_id === c.id).map(x => x.section_id), outline, [...new Set(tIds)].map(id => ({ id, full_name: U(id).full_name || U(id).username })));
  };
  return {
    async listCourses() { const list = await base.listCourses(); T(); return list.filter(c => { const full = course(c.id); return !full || staffOf(full) || sectionOk(full); }); },
    async getCourse(id) { T(); const c = course(id); if (!visible(c)) throw new Error('Course not found'); const d = await base.getCourse(id); return copy(shape(c, d)); },
    async saveCourseFull(courseIn, units, lessons, assignments, sections = null) {
      T(); const old = courseIn.id && course(courseIn.id);
      if (old && !staffOf(old)) throw new Error('You can only change your own school\'s courses');
      const us = unitsOk(units), ids = new Set(us.map(u => u.id)), ls = lessons.map(l => lessonOk(l, ids)), f = courseFields(courseIn);
      if ((me() || {}).role === 'tutor' || (old && old.tutor_id)) { f.instructor_id = old ? old.tutor_id : me().id; f.term_id = null; sections = null; checkTutorCourse(courseIn, old, ls); }
      else if (f.instructor_id && !(U(f.instructor_id).role && ['teacher', 'admin', 'educator'].includes(U(f.instructor_id).role))) throw new Error('The instructor must be a teacher of this school');
      if (us.some(u => T().course_units.some(x => x.id === u.id && x.course_id !== courseIn.id))) throw new Error('That unit belongs to another course');
      if (ls.some(l => (db().lessons || []).some(x => x.id === l.id && x.course_id !== courseIn.id))) throw new Error('That lesson belongs to another course');
      const id = await base.saveCourse(courseIn, ls, assignments);
      return run(() => {
        Object.assign(course(id), f);
        T().course_units = T().course_units.filter(u => u.course_id !== id).concat(us.map((u, k) => ({ ...u, course_id: id, position: k + 1 })));
        ls.forEach(l => { const row = lesson(l.id); if (row) Object.assign(row, { unit_id: l.unit_id, kind: l.kind, slides_url: l.slides_url, slides: l.slides, transcript: l.transcript, takeaways: l.takeaways, room: l.room, scheduled_at: l.scheduled_at, release_at: l.release_at, lecturer_id: l.lecturer_id }); });
        if (sections) { const mine = new Set((db().school_sections || []).filter(x => x.school_id === cSchool(course(id))).map(x => x.id));
          if (sections.some(x => !mine.has(x))) throw new Error('The section must be one of the course\'s school');
          T().course_sections = T().course_sections.filter(x => x.course_id !== id).concat(sections.map(section_id => ({ course_id: id, section_id }))); }
        return id; });
    },
    async deleteCourse(id) { await base.deleteCourse(id); return run(() => { TABLES.forEach(k => { T()[k] = T()[k].filter(x => x.course_id !== id); }); }); },
    async completeLesson(lessonId, courseId) { if (!isOpen(lesson(lessonId))) throw new Error('This lecture is not open yet'); return base.completeLesson(lessonId, courseId); },
    lectureTimetable: (from, to) => run(() => { T(); if (!me()) return []; const a = new Date(from), b = new Date(to);
      return (db().lessons || []).filter(l => l.scheduled_at && new Date(l.scheduled_at) >= a && new Date(l.scheduled_at) < b).map(l => [l, course(l.course_id)]).filter(([, c]) => visible(c))
        .map(([l, c]) => ({ course_id: c.id, course_title: c.title, course_code: c.code || '', color: c.color, subject_id: c.subject_id, lesson_id: l.id, title: l.title, kind: l.kind || 'lesson', minutes: l.minutes, scheduled_at: l.scheduled_at, room: l.room || '', open: isOpen(l) }))
        .sort((x, y) => x.scheduled_at.localeCompare(y.scheduled_at)); }),
    myLabResult: lessonId => run(() => (me() && T().lab_results.find(r => r.lesson_id === lessonId && r.user_id === me().id)) || null),
    saveLabResult: (lessonId, note, readings) => run(() => {
      T(); const l = lesson(lessonId); if (!me() || !isOpen(l)) throw new Error('This lecture is not open to you');
      if (!l.lab_id) throw new Error('This lecture has no lab');
      if (staffOf(course(l.course_id))) throw new Error('Lab results are saved by students');
      const n = String(note || '').trim(), r = STEM.cleanReadings(readings);
      if (n.length > 2000) throw new Error('Keep the note under 2000 letters');
      if (!n && !r.length) throw new Error('Write what you found, or add a reading');
      const all = T().lab_results, i = all.findIndex(x => x.lesson_id === lessonId && x.user_id === me().id);
      const row = { user_id: me().id, lesson_id: lessonId, course_id: l.course_id, lab_id: l.lab_id, note: n, readings: r, saved_at: nowISO() };
      if (i >= 0) all[i] = row; else all.push(row);
    }),
    lessonLabResults: lessonId => run(() => { T(); const l = lesson(lessonId), c = l && course(l.course_id); if (!c || !staffOf(c)) return [];
      return T().lab_results.filter(r => r.lesson_id === lessonId).sort((a, b) => String(b.saved_at).localeCompare(String(a.saved_at)))
        .map(r => ({ user_id: r.user_id, name: c.tutor_id ? short(U(r.user_id)) : U(r.user_id).full_name || U(r.user_id).username, note: r.note, readings: r.readings, saved_at: r.saved_at })); }),
    lectureQA: lessonId => run(() => { const l = lesson(lessonId); if (!l || !me()) return []; const c = course(l.course_id), staff = staffOf(c); if (!staff && !isOpen(l)) return [];
      return T().lecture_questions.filter(x => x.lesson_id === lessonId && (staff || !x.hidden || x.author_id === me().id)).map(x => { const votes = T().lecture_question_votes.filter(v => v.question_id === x.id);
        return { id: x.id, body: x.body, answer: x.answer, pinned: x.pinned, hidden: x.hidden, created_at: x.created_at, answered_at: x.answered_at, mine: x.author_id === me().id,
          author_name: x.author_id === me().id ? 'You' : staff ? (U(x.author_id).full_name || U(x.author_id).username) : short(U(x.author_id)), answerer_name: x.answered_by ? (U(x.answered_by).full_name || '') : null,
          votes: votes.length, voted: votes.some(v => v.user_id === me().id) }; })
        .sort((a, b) => (b.pinned - a.pinned) || (b.votes - a.votes) || String(a.created_at).localeCompare(String(b.created_at))); }),
    askLecture: (lessonId, courseId, body) => run(() => { const l = lesson(lessonId); if (!me() || !isOpen(l)) throw new Error('This lecture is not open'); const b = String(body || '').trim(); if (!b) throw new Error('Type your question');
      const staff = staffOf(course(l.course_id)); T().lecture_questions.push({ id: uid(), lesson_id: lessonId, course_id: l.course_id, author_id: me().id, body: b.slice(0, 2000), answer: '', answered_by: null, answered_at: null, pinned: false, hidden: false, created_at: nowISO() }); void staff; }),
    answerLecture: (id, answer) => run(() => { const x = T().lecture_questions.find(y => y.id === id); if (!x || !staffOf(course(x.course_id))) throw new Error('Only the course\'s teachers can answer');
      const a = String(answer || '').trim().slice(0, 4000); x.answer = a; x.answered_by = a ? me().id : null; x.answered_at = a ? nowISO() : null;
      if (a && x.author_id !== me().id) (db().notifications = db().notifications || []).unshift({ id: uid(), user_id: x.author_id, kind: 'lecture.answer', title: 'Your question was answered', body: (lesson(x.lesson_id) || {}).title || '', link: '#lesson-' + x.course_id + '-' + x.lesson_id, read_at: null, created_at: nowISO() }); }),
    pinLecture: (id, pinned) => run(() => { const x = T().lecture_questions.find(y => y.id === id); if (!x || !staffOf(course(x.course_id))) throw new Error('Only the course\'s teachers can pin'); x.pinned = !!pinned; }),
    hideLecture: (id, hidden) => run(() => { const x = T().lecture_questions.find(y => y.id === id); if (!x || !staffOf(course(x.course_id))) throw new Error('Only the course\'s teachers can hide questions'); x.hidden = !!hidden; }),
    deleteLectureQ: id => run(() => { const x = T().lecture_questions.find(y => y.id === id); if (!x || !(x.author_id === (me() || {}).id || staffOf(course(x.course_id)))) throw new Error('Not allowed');
      T().lecture_questions = T().lecture_questions.filter(y => y.id !== id); T().lecture_question_votes = T().lecture_question_votes.filter(v => v.question_id !== id); }),
    voteLecture: (id, on) => run(() => { const x = T().lecture_questions.find(y => y.id === id); if (!x || !me() || !isOpen(lesson(x.lesson_id)) || x.hidden) throw new Error('Not allowed');
      T().lecture_question_votes = T().lecture_question_votes.filter(v => !(v.question_id === id && v.user_id === me().id)); if (on) T().lecture_question_votes.push({ question_id: id, user_id: me().id }); }),
    lectureNote: lessonId => run(() => (me() && T().lecture_notes.find(n => n.lesson_id === lessonId && n.user_id === me().id)) || null),
    saveLectureNote: (lessonId, body) => run(() => { const l = lesson(lessonId); if (!me() || !isOpen(l)) throw new Error('This lecture is not open');
      let n = T().lecture_notes.find(x => x.lesson_id === lessonId && x.user_id === me().id); if (!n) { n = { user_id: me().id, lesson_id: lessonId, course_id: l.course_id, body: '' }; T().lecture_notes.push(n); }
      n.body = String(body || '').slice(0, 20000); n.updated_at = nowISO(); }),
    courseAnnouncements: courseId => run(() => { const c = course(courseId); if (!visible(c)) return []; return T().course_announcements.filter(a => a.course_id === courseId).sort((a, b) => (b.pinned - a.pinned) || String(b.created_at).localeCompare(String(a.created_at))); }),
    postAnnouncement: (courseId, a) => run(() => { const c = course(courseId); if (!staffOf(c)) throw new Error('Only the course\'s teachers can post announcements'); const title = String(a.title || '').trim(); if (!title) throw new Error('Give the announcement a title');
      T().course_announcements.push({ id: uid(), course_id: courseId, author_id: me().id, title: title.slice(0, 120), body: String(a.body || '').slice(0, 5000), pinned: !!a.pinned, created_at: nowISO() });
      if (c.tutor_id) { if (c.published) (db().course_members || []).filter(m => m.course_id === c.id && m.status === 'active').forEach(m => STEM.demoNotify(m.user_id, 'course.announcement', title, String(a.body || '').slice(0, 1000), '#course-' + courseId)); return; }
      const sc = cSchool(c), secs = T().course_sections.filter(x => x.course_id === courseId).map(x => x.section_id);
      (db().users || []).filter(u => u.role === 'student' && u.id !== me().id && (sc ? S.schoolOf(u) === sc : (db().lesson_progress || []).some(p => p.user_id === u.id && p.course_id === courseId))
        && (!secs.length || (db().section_members || []).some(m => m.user_id === u.id && secs.includes(m.section_id))))
        .forEach(u => (db().notifications = db().notifications || []).unshift({ id: uid(), user_id: u.id, kind: 'course.announcement', title: ((c.code ? c.code + ': ' : '') + title).slice(0, 200), body: String(a.body || '').slice(0, 1000), link: '#course-' + courseId, read_at: null, created_at: nowISO() })); }),
    deleteAnnouncement: id => run(() => { const a = T().course_announcements.find(x => x.id === id); if (!a || !staffOf(course(a.course_id))) throw new Error('Not allowed'); T().course_announcements = T().course_announcements.filter(x => x.id !== id); })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
