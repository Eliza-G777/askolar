/* Demo (pilot) schools in the data layer.
   - LIVE: they are ordinary schools marked is_demo, loaded by hand (backend/supabase/demo/). Only the database sets the mark.
   - DEMO (this browser): the same schools, from pilot-data.js, which only demo mode downloads.
   Both: real schools come first in every list, and a demo school's notices stay out of the public notice board. */
(() => {
const E = s => STEM.ui.E(s);
STEM.demoTag = x => x && x.is_demo ? ' <span class="chip2 demotag">Demo</span>' : '';
STEM.demoNote = sc => sc && sc.is_demo ? `<div class="demonote" role="note"><b>Demo school.</b> <span>Its people and results are invented. Look around freely.</span></div>` : '';
// The schools a real person can join
STEM.joinable = list => (list || []).filter(s => !s.is_demo);
const ordered = list => (list || []).slice().sort((a, b) => !!a.is_demo - !!b.is_demo);

const PASS = 'demo1234';
STEM.demoLogins = sc => STEM.store.mode === 'demo' && sc && sc.is_demo && STEM.PILOT
  ? `<p class="demologins"><span>Open it as:</span>${((STEM.PILOT.find(s => s.id === sc.id) || {}).people || []).map(p => `<button type="button" class="btn ghost sm" data-demo-login="${E(p.username)}">${E(p.name.split(' ')[0])} <small>${E(p.role === 'teacher' ? p.admin ? 'School admin' : 'Teacher' : p.section || 'Student')}</small></button>`).join('')}</p>` : '';
if (!STEM.demoClicks) document.addEventListener('click', STEM.demoClicks = async e => {
  const b = e.target.closest && e.target.closest('[data-demo-login]'); if (!b || STEM.store.mode !== 'demo') return;
  try { await STEM.store.signIn(b.dataset.demoLogin, PASS); location.hash = 'dashboard'; } catch (er) { STEM.ui.toast(STEM.ui.err(er), 'bad'); }
});

/* @demo-only const seed = () => {}; STEM.demoSampleCounts = () => ({}); */
// Puts the pilot schools into this browser's demo data, once. Rows have the same ids as in the live loader.
// Loads the sample data. Safe to run again: every row is saved under its fixed id (the same ids as the live loader), so a second run
// replaces the same rows and adds none. `again` loads it even though it was loaded before (Administration → Demo sample data).
const KEYS = { memberships: r => r.user_id + '/' + r.school_id + '/' + r.role, section_members: r => r.user_id, community_members: r => r.community_id + '/' + r.user_id,
  course_sections: r => r.course_id + '/' + r.section_id, class_members: r => r.class_id + '/' + r.user_id, guardianships: r => r.guardian_id + '/' + r.student_id, tutor_profiles: r => r.user_id };
// Sample tutoring sessions (this browser only), around today: one coming, one the family says they paid for, one paid.
const sampleSessions = (put, list, tutor, family, nowISO) => {
  const tag = tutor.id.slice(0, 8), rid = 'demo-accepted-' + tag, when = (days, hour) => { const x = new Date(); x.setDate(x.getDate() + days); x.setHours(hour, 0, 0, 0); return x.toISOString(); };
  list('tutor_requests'); list('tutor_sessions'); list('payments');
  put('tutor_requests', { id: rid, tutor_id: tutor.id, requester_id: family.id, learner_name: 'Bethel', learner_grade: 'Grade 10', subject: 'Physics', mode: 'online', area: '', times: 'Weekday evenings', message: 'Demo request: help with motion and forces, please.',
    status: 'accepted', tutor_note: 'Happy to help.', agreed_at: nowISO(), responded_at: nowISO(), created_at: nowISO(), updated_at: nowISO() });
  [[1, 2, 'scheduled', 'Bring your exercise book.'], [2, -5, 'done', ''], [3, -12, 'done', '']].forEach(([k, days, status, note]) =>
    put('tutor_sessions', { id: `demo-session-${k}-${tag}`, request_id: rid, starts_at: when(days, 16), minutes: 60, fee_minor: 20000, status, note, created_at: nowISO(), updated_at: nowISO() }));
  [[2, -5, 'pending'], [3, -12, 'paid']].forEach(([k, days, status]) =>
    put('payments', { id: `demo-fee-${k}-${tag}`, session_id: `demo-session-${k}-${tag}`, course_id: null, course_title: 'Tutoring: Physics · ' + new Date(when(days, 16)).toLocaleDateString('en-GB', { day: '2-digit', month: 'short' }),
      tutor_id: tutor.id, user_id: family.id, payer_id: family.id, amount_minor: 20000, currency: 'ETB', provider: 'manual', status, tx_ref: `demo-fee-${k}-${tag}`,
      claimed_at: when(days, 18), paid_at: status === 'paid' ? when(days, 19) : null, created_at: when(days, 18), updated_at: when(days, 19) }));
};
const seed = (s, again) => {
  const { db, save, nowISO } = s._space, d = db();
  if ((d.pilot_seeded && !again) || !STEM.PILOT || !d.users || !d.courses) return;
  const list = k => (d[k] = d[k] || []),
    put = (k, row) => { const l = list(k), key = KEYS[k] || (r => r.id), i = l.findIndex(x => key(x) === key(row)); if (i >= 0) l[i] = { ...l[i], ...row }; else l.push(row); }, now = new Date(), monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - (now.getDay() + 6) % 7);
  const at = (day, h = 0) => { const x = new Date(monday); x.setDate(x.getDate() + day); x.setHours(h); return x.toISOString(); };
  const date = day => { const x = new Date(monday); x.setDate(x.getDate() + day); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, '0')}-${String(x.getDate()).padStart(2, '0')}`; };
  STEM.PILOT.forEach(sc => {
    const who = Object.fromEntries(sc.people.map(p => [p.key, p.id])), made = { school_id: sc.id, created_at: nowISO() };
    put('schools', { ...JSON.parse(JSON.stringify(STEM.DEMO_SCHOOL)), ...Object.fromEntries(['id', 'slug', 'name', 'name_am', 'city', 'region', 'about', 'tagline', 'color', 'accent'].map(k => [k, sc[k]])), teacher_requests: false, home: { stats: true, news: true, clubs: true, join: false }, is_demo: true, created_at: nowISO() });
    sc.people.forEach(p => { put('users', { id: p.id, username: p.username, password: PASS, full_name: p.name, role: p.role, grade: p.grade || '', school_id: p.role === 'parent' ? null : sc.id, independent: false, is_demo: true, created_at: nowISO() });
      if (p.parent_of) put('guardianships', { id: p.id, guardian_id: p.id, student_id: who[p.parent_of], relation: 'parent', status: 'active', approved_by: null, created_at: nowISO() });
      if (p.admin) put('memberships', { user_id: p.id, school_id: sc.id, role: 'school_admin' });
      if (p.section) put('section_members', { section_id: sc.sections.find(x => x.name === p.section).id, user_id: p.id, added_at: nowISO() }); });
    sc.terms.forEach(t => put('school_terms', { ...made, id: t.id, name: t.name, starts_on: date(t.from), ends_on: date(t.to), is_current: !!t.current }));
    sc.sections.forEach(x => put('school_sections', { ...made, id: x.id, grade: x.grade, name: x.name, homeroom_teacher: who[x.homeroom], archived: false }));
    sc.events.forEach(x => put('school_events', { ...made, id: x.id, title: x.title, kind: x.kind, starts_on: date(x.from), ends_on: x.to == null ? null : date(x.to), details: x.details, public: x.public }));
    sc.news.forEach(x => put('news', { id: x.id, date: nowISO().slice(0, 10), tag: x.tag, title: x.title, body: x.body, link: '', link_text: '', school_id: sc.id }));
    sc.clubs.forEach(c => {
      put('communities', { ...made, id: c.id, slug: c.slug, name: c.name, name_am: c.name_am, kind: 'club', description: c.description, visibility: 'public', status: 'active', join_rule: c.join });
      [c.leader, ...c.members].forEach(k => put('community_members', { community_id: c.id, user_id: who[k], role: k === c.leader ? 'leader' : 'member', joined_at: at(-20, 8) }));
      c.posts.forEach(o => { put('community_posts', { id: o.id, community_id: c.id, author_id: who[o.by], kind: o.kind, title: o.title, body: o.body, starts_at: o.starts == null ? null : at(o.starts, o.hour), ends_at: o.starts == null ? null : at(o.starts, o.hour + o.hours), place: o.place || '',
        is_public: !!o.public, pinned: !!o.pinned, locked: false, hidden: false, created_at: at(o.day, 16), edited_at: null });
        (o.replies || []).forEach(r => put('community_comments', { id: r.id, post_id: o.id, author_id: who[r.by], body: r.body, hidden: false, created_at: at(r.day, 18) })); });
    });
    sc.courses.forEach((c, i) => {
      const teacher = who[c.teacher];
      put('courses', { ...made, id: c.id, title: c.title, code: c.code, subject_id: c.subject, grade: c.grade, color: c.color, description: c.description, published: true, position: i + 1, created_by: teacher, instructor_id: teacher, term_id: c.term_id, meets: c.meets, syllabus: { ...c.syllabus } });
      c.section_ids.forEach(section_id => put('course_sections', { course_id: c.id, section_id }));
      c.units.forEach((u, n) => put('course_units', { id: u.id, course_id: c.id, position: n + 1, title: u.title, summary: u.summary, starts_on: date(u.day) }));
      c.lessons.forEach((l, n) => put('lessons', { id: l.id, course_id: c.id, position: n + 1, title: l.title, body: l.body, video_url: '', resources: l.resources || '', lab_id: l.lab || '', exam_id: null, minutes: l.minutes, unit_id: l.unit_id, kind: l.kind,
        slides_url: '', slides: l.slides || '', transcript: '', takeaways: l.takeaways || '', room: l.room, lecturer_id: teacher, scheduled_at: at(l.day, l.hour), release_at: l.open ? null : at(l.day, l.hour) }));
      c.assignments.forEach((a, n) => put('assignments', { id: a.id, course_id: c.id, position: n + 1, title: a.title, instructions: a.instructions, due_date: date(a.day), points: a.points, published: true, created_at: nowISO() }));
      // one hand-in waiting to be marked, so a teacher's Marking tab shows a number in demo mode (not by demo.liya: her to-do list stays as it was)
      const first = c.assignments[0], stu = first && sc.people.find(p => p.role === 'student' && p.username !== 'demo.liya' && p.section && c.section_ids.includes((sc.sections.find(x => x.name === p.section) || {}).id));
      if (stu) put('submissions', { id: 'demo-sub-' + first.id, assignment_id: first.id, user_id: stu.id, answer: 'Demo answer: my working is in my notebook.', submitted_at: nowISO(), grade: null, feedback: '', graded_at: null });
      c.announcements.forEach(a => put('course_announcements', { id: a.id, course_id: c.id, author_id: teacher, title: a.title, body: a.body, pinned: !!a.pinned, created_at: at(a.day, 8) }));
    });
    // classes (with a join code that starts with DM)
    (sc.classes || []).forEach(c => { put('classes', { id: c.id, name: c.name, subject_id: c.subject, grade: c.grade, description: c.description, color: c.color, code: c.code, owner_id: who[c.teacher], archived: false, school_id: sc.id, created_at: nowISO() });
      [['teacher', c.teacher], ...c.members.map(k => ['student', k])].forEach(([role, k]) => put('class_members', { class_id: c.id, user_id: who[k], role, joined_at: nowISO() })); });
    // competitions: for this demo school only (visibility 'school'), so only its own people see them
    ['competitions', 'competition_questions', 'competition_keys', 'competition_entries', 'competition_teams'].forEach(list);
    const organizer = (sc.people.find(p => p.admin) || {}).id || null;
    (sc.competitions || []).forEach(c => {
      put('competitions', { id: c.id, title: c.title, subject: c.subject, kind: c.kind, summary: c.summary, details: c.details, prize: c.prize || '', color: c.color, starts_at: at(c.from, 0), ends_at: at(c.to, 23), minutes: c.minutes || null,
        visibility: 'school', school_id: sc.id, for_schools: true, status: 'published', created_by: organizer, created_at: nowISO(), team_max: c.team_max || 1, previous_id: c.previous_id || null, results_at: null, certs_at: null });
      c.questions.forEach((q, n) => { put('competition_questions', { id: q.id, competition_id: c.id, position: n + 1, prompt: q.prompt, options: q.options, points: q.points || 1 }); put('competition_keys', { id: q.id, question_id: q.id, correct: q.correct }); });
      c.teams.forEach(t => put('competition_teams', { id: t.id, competition_id: c.id, name: t.name, code: t.code, captain_id: who[t.captain], school_id: sc.id, created_at: nowISO() }));
      c.entries.forEach(e => put('competition_entries', { id: e.id, competition_id: c.id, user_id: who[e.by], school_id: sc.id, team_id: e.team_id || null, answers: e.answers || (e.status === 'joined' ? {} : {}), link: e.link || '', note: e.note || '', score: e.score ?? null, max_score: e.max_score ?? (e.status === 'judged' ? 100 : null),
        status: e.status, feedback: e.feedback || '', _started: e.status !== 'joined', started_at: e.day == null ? at(c.from, 0) : at(e.day, e.hour - 1), submitted_at: e.status === 'joined' ? null : at(e.day, e.hour) }));
    });
  });
  // Only in this browser: an Askolar-team account and a checked tutor. Neither is ever sent to a live database (see tools/pilot/pilot.json, "demo_only").
  (((STEM.PILOT_ONLY || {}).people) || []).forEach(p => { put('users', { id: p.id, username: p.username, password: PASS, full_name: p.name, role: p.role, grade: '', school_id: null, independent: p.role === 'tutor', is_demo: true, created_at: nowISO() });
    if (p.tutor) { list('tutor_profiles'); put('tutor_profiles', { user_id: p.id, ...p.tutor, photo: '', languages: ['Amharic', 'English'], availability: { sat: ['morning'] }, color: '#059669', listed: true, status: 'approved', id_checked: true, reference_checked: true, review_note: '', agreed_at: nowISO(), agreement_version: 1, created_at: nowISO(), updated_at: nowISO(), reviewed_at: nowISO(), hour_rate: 0 });
      const parents = (STEM.PILOT || []).flatMap(x => x.people).filter(x => x.role === 'parent'), parent = parents[0];
      if (p.username === 'demo.tutor' && parents[1]) sampleSessions(put, list, p, parents[1], nowISO);
      if (parent) { list('tutor_requests'); put('tutor_requests', { id: 'demo-request-' + p.id.slice(0, 8), tutor_id: p.id, requester_id: parent.id, learner_name: 'Yared', learner_grade: 'Grade 9', subject: 'Mathematics', mode: 'online', area: '', times: 'Saturday morning', message: 'Demo request: help with factorising, please.', status: 'requested', tutor_note: '', agreed_at: nowISO(), responded_at: null, created_at: nowISO(), updated_at: nowISO() }); } } });
  d.pilot_seeded = true; save();
};
// How much sample data is in this browser, for Administration → Demo sample data
STEM.demoSampleCounts = s => { const d = s._space.db(), mine = r => r && r.is_demo, n = k => (d[k] || []).length;
  const ids = new Set((STEM.PILOT || []).map(x => x.id)), inDemo = k => (d[k] || []).filter(r => ids.has(r.school_id)).length;
  return { loaded: !!d.pilot_seeded, schools: ids.size && (d.schools || []).filter(x => ids.has(x.id)).length, people: (d.users || []).filter(mine).length, courses: inDemo('courses'), classes: inDemo('classes'), competitions: inDemo('competitions'), teams: n('competition_teams') && (d.competition_teams || []).filter(t => ids.has(t.school_id)).length }; };
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make(); if (s.mode !== 'live' && s.mode !== 'demo') return s;
  const base = { listSchools: s.listSchools.bind(s), getNews: s.getNews.bind(s), init: s.init.bind(s) };
  s.listSchools = async all => ordered(await base.listSchools(all));
  s.getNews = async id => {
    const rows = await base.getNews(id); if (id || !rows.some(n => n.school_id)) return rows;
    const demos = new Set((await s.listSchools().catch(() => [])).filter(x => x.is_demo && x.id !== (STEM.state.mySchool || {}).id).map(x => x.id));
    return rows.filter(n => !demos.has(n.school_id));
  };
  if (s.mode === 'demo') {
    const reset = s.resetDemo.bind(s);   // listSchools() first: it puts the example school in place
    s.init = async () => { try { await STEM.loadScript('assets/js/space/pilot-data.js'); await s.listSchools(); seed(s); } catch (e) { console.warn('The demo schools could not be loaded', e); } return base.init(); };
    s.resetDemo = () => { reset(); s.listSchools().then(() => seed(s)); };
    s.reloadSamples = async () => { await STEM.loadScript('assets/js/space/pilot-data.js'); await s.listSchools(); seed(s, true); return STEM.demoSampleCounts(s); };   // put every sample row back, without adding a second copy
  }
  return s;
};
})();
