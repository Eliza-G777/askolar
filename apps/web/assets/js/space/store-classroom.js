/* Live classroom in the data layer (phase 15, v3.1). LIVE: the database keeps the room name secret and gives it only while a
   class is live and only to people who may be in it; the Netlify function /api/classroom turns it into the video address
   (and a signed token when the Supademy team runs its own Jitsi server). See backend/supabase/migrations/*_askolar_classroom.sql.
   DEMO: this browser copies the same rules. Nobody else is in a demo room, and the page says so. */
(() => {
const DEMO_DOMAIN = 'meet.jit.si';

/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space;
  const missing = e => /PGRST202|does not exist|schema cache/i.test((e && (e.message || e.code)) || '');
  const list = async (p, empty = []) => { try { return (await p) || empty; } catch (e) { if (missing(e)) return empty; throw e; } };
  const api = async (action, lesson) => STEM.callApi('/api/classroom', { action, lesson_id: lesson }, await s.accessToken(), 'The classroom');
  return {
    async classroomState(lesson) { try { return await rpc('classroom_state', { p_lesson: lesson }); } catch (e) { if (missing(e)) return null; throw e; } },
    myLiveClasses: () => list(rpc('my_live_classes')),
    classroomPeople: lesson => list(rpc('classroom_people', { p_lesson: lesson }), null),
    startClassroom: lesson => api('start', lesson),
    joinClassroom: lesson => api('join', lesson),
    endClassroom: lesson => rpc('end_classroom', { p_lesson: lesson })
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, db = () => S.db(), me = () => S.me(), { save, uid, nowISO } = S;
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const T = () => { const d = db(); d.lesson_rooms = d.lesson_rooms || []; d.classroom_visits = d.classroom_visits || []; return d; };
  const run = f => { try { const v = f(T()); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const audit = (action, id, details) => STEM.demoAudit && STEM.demoAudit(action, 'lesson', id, details, null);
  const U = id => (db().users || []).find(u => u.id === id) || {};
  const lesson = id => (db().lessons || []).find(l => l.id === id);
  const course = id => (db().courses || []).find(c => c.id === id);
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); };
  const guards = sid => (db().guardianships || []).some(g => g.student_id === sid && g.guardian_id === (me() || {}).id && g.status === 'active');
  const profile = id => (db().tutor_profiles || []).find(t => t.user_id === id) || {};
  const isOpen = c => !!c.tutor_id && c.published && profile(c.tutor_id).status === 'approved';
  const feeMet = (cid, uid2) => !(db().course_prices || []).some(p => p.course_id === cid) || (db().payments || []).some(p => p.course_id === cid && p.user_id === uid2 && p.status === 'paid');
  const is4h = r => !r.ended_at && Date.parse(r.started_at) > Date.now() - 4 * 36e5;
  // host (teacher, tutor, school staff), student (may open the course) or observer (a linked parent of a student with a place whose fee is met)
  const roleIn = c => { if (!me() || !c) return null;
    if (S.ownsCourse(c) || me().role === 'admin' || (!c.tutor_id && ['teacher', 'educator'].includes(me().role) && S.courseVisible(c))) return 'host';
    if (S.courseVisible(c)) return 'student';
    if (c.tutor_id && c.published && isOpen(c) && (db().course_members || []).some(m => m.course_id === c.id && m.status === 'active' && guards(m.user_id) && feeMet(c.id, m.user_id))) return 'observer'; return null; };
  const label = u => ['teacher', 'admin', 'educator', 'tutor'].includes(u.role) ? u.full_name || u.username : (() => { const p = String(u.full_name || u.username || '').trim().split(/\s+/); return p[0] ? p[0] + (p[1] ? ' ' + p[1][0] + '.' : '') : 'Student'; })();
  const room = r => ({ room: r.room, started_at: r.started_at, name: label(me()), demo: true });
  const visit = (d, l, r, role) => { if (!d.classroom_visits.some(v => v.lesson_id === l.id && v.user_id === me().id && v.session === r.started_at)) d.classroom_visits.push({ lesson_id: l.id, user_id: me().id, session: r.started_at, role, joined_at: nowISO() }); };
  return {
    classroomState: id => run(d => { const l = lesson(id), role = l && roleIn(course(l.course_id)); if (!role) return null; const r = d.lesson_rooms.find(x => x.lesson_id === id), on = !!r && is4h(r);
      return { role, live: on, started_at: on ? r.started_at : null, here: on ? d.classroom_visits.filter(v => v.lesson_id === id && v.session === r.started_at).length : 0 }; }),
    myLiveClasses: () => run(d => { need(); return d.lesson_rooms.filter(is4h).map(r => { const l = lesson(r.lesson_id), c = l && course(l.course_id), role = roleIn(c); return role && { lesson_id: l.id, course_id: c.id, title: l.title, course: c.title, started_at: r.started_at, role }; }).filter(Boolean); }),
    classroomPeople: id => run(d => { const l = lesson(id); if (!l || roleIn(course(l.course_id)) !== 'host') return null;
      return d.classroom_visits.filter(v => v.lesson_id === id).sort((a, b) => b.session.localeCompare(a.session) || a.joined_at.localeCompare(b.joined_at)).map(v => ({ user_id: v.user_id, name: label(U(v.user_id)), role: v.role, joined_at: v.joined_at, session: v.session })); }),
    startClassroom: id => run(d => { const l = lesson(id), c = l && course(l.course_id); if (!l || roleIn(c) !== 'host') throw new Error('Lecture not found');
      if (!c.published) throw new Error('Publish the course first'); if (c.tutor_id && !isOpen(c)) throw new Error('You can teach live once the Supademy team lists your tutor profile');
      let r = d.lesson_rooms.find(x => x.lesson_id === id); if (r && is4h(r)) return { ...room(r), role: 'host', url: 'https://' + DEMO_DOMAIN + '/' + r.room, own_window: true };
      const fresh = { lesson_id: id, course_id: c.id, room: 'askolar-' + uid().replace(/-/g, '') + uid().replace(/-/g, '').slice(0, 8), started_at: nowISO(), started_by: me().id, ended_at: null };
      if (r) Object.assign(r, fresh); else { r = fresh; d.lesson_rooms.push(r); }
      visit(d, l, r, 'host');
      const students = c.tutor_id ? (d.course_members || []).filter(m => m.course_id === c.id && m.status === 'active').map(m => m.user_id) : (d.users || []).filter(u => u.role === 'student' && S.schoolOf(u) === (c.school_id === undefined ? S.schoolOf(me()) : c.school_id)).map(u => u.id);
      students.filter(u => u !== me().id && feeMet(c.id, u)).forEach(u => notify(u, 'classroom.started', 'Class is live', l.title, '#lesson-' + c.id + '-' + l.id));
      audit('classroom.start', id, { course: c.id }); return { ...room(r), role: 'host', url: 'https://' + DEMO_DOMAIN + '/' + r.room, own_window: true }; }),
    joinClassroom: id => run(d => { const l = lesson(id), role = l && roleIn(course(l.course_id)); if (!role) throw new Error('Lecture not found');
      const r = d.lesson_rooms.find(x => x.lesson_id === id); if (!r || !is4h(r)) throw new Error('This class is not live. The teacher starts it when it begins.');
      visit(d, l, r, role); return { ...room(r), role, url: 'https://' + DEMO_DOMAIN + '/' + r.room, own_window: true }; }),
    endClassroom: id => run(d => { const l = lesson(id); if (!l || roleIn(course(l.course_id)) !== 'host') throw new Error('Lecture not found');
      const r = d.lesson_rooms.find(x => x.lesson_id === id && !x.ended_at); if (r) r.ended_at = nowISO(); audit('classroom.end', id, { course: l.course_id }); })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
