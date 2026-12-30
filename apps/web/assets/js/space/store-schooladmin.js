/* School administration in the data layer (terms, sections, attendance, gradebook, report cards, families,
   the school calendar, the Supademy team's numbers), for LIVE (Supabase checks every rule) and DEMO (this browser
   copies the rules). See backend/supabase/migrations/*_askolar_school_admin.sql. */
(() => {
const STATUSES = ['present', 'absent', 'late', 'excused'];
const KINDS = ['test', 'quiz', 'assignment', 'exam', 'project', 'lab', 'other'];
const EVENT_KINDS = ['holiday', 'exam', 'event', 'meeting', 'term'];
const iso = d => new Date(d).toISOString().slice(0, 10);
const termOk = t => { if (!String(t.name || '').trim()) throw new Error('Give the term a name'); if (!t.starts_on || !t.ends_on) throw new Error('Choose the first and last day'); if (t.ends_on < t.starts_on) throw new Error('The last day is before the first day'); return { name: String(t.name).trim().slice(0, 60), starts_on: t.starts_on, ends_on: t.ends_on, is_current: !!t.is_current }; };
const sectionOk = s => { if (!String(s.name || '').trim()) throw new Error('Give the section a name, for example 9A'); return { name: String(s.name).trim().slice(0, 30), grade: String(s.grade || '').slice(0, 20), homeroom_teacher: s.homeroom_teacher || null, archived: !!s.archived }; };
const assessOk = a => { if (!String(a.title || '').trim()) throw new Error('Give it a title'); const mx = +a.max_points, w = +a.weight; if (!(mx > 0 && mx <= 1000)) throw new Error('Points must be between 1 and 1000'); if (!(w >= 0 && w <= 100)) throw new Error('The weight must be between 0 and 100');
  return { title: String(a.title).trim().slice(0, 120), kind: KINDS.includes(a.kind) ? a.kind : 'test', max_points: mx, weight: w, term_id: a.term_id || null, due_on: a.due_on || null, published: a.published !== false }; };
const eventOk = e => { if (!String(e.title || '').trim()) throw new Error('Give the event a title'); if (!e.starts_on) throw new Error('Choose the day'); if (e.ends_on && e.ends_on < e.starts_on) throw new Error('The last day is before the first day');
  return { title: String(e.title).trim().slice(0, 120), kind: EVENT_KINDS.includes(e.kind) ? e.kind : 'event', starts_on: e.starts_on, ends_on: e.ends_on || null, details: String(e.details || '').slice(0, 500), public: e.public !== false }; };
STEM.SCHOOL_ADMIN = { STATUSES, KINDS, EVENT_KINDS };

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  return {
    async listTerms(schoolId) { return q(sb().from('school_terms').select('*').eq('school_id', schoolId).order('starts_on', { ascending: false })); },
    async saveTerm(t) { const f = termOk(t); if (t.id) await q(sb().from('school_terms').update(f).eq('id', t.id)); else await q(sb().from('school_terms').insert({ ...f, school_id: t.school_id })); },
    async deleteTerm(id) { await q(sb().from('school_terms').delete().eq('id', id)); },
    async listSections(schoolId) {
      const secs = await q(sb().from('school_sections').select('*').eq('school_id', schoolId).order('grade').order('name'));
      const mem = [], ids = secs.map(x => x.id);   // only this school's sections; the server gives at most 1,000 rows at a time
      for (let from = 0; ids.length; from += 1000) {
        const rows = await q(sb().from('section_members').select('section_id,user_id').in('section_id', ids).order('section_id').order('user_id').range(from, from + 999));
        mem.push(...rows);
        if (rows.length < 1000) break;
      }
      return secs.map(x => ({ ...x, members: mem.filter(m => m.section_id === x.id).map(m => m.user_id) })); },
    async saveSection(x) { const f = sectionOk(x); if (x.id) { await q(sb().from('school_sections').update(f).eq('id', x.id)); return x.id; } const r = await q(sb().from('school_sections').insert({ ...f, school_id: x.school_id }).select('id')); return r[0].id; },
    async deleteSection(id) { await q(sb().from('school_sections').delete().eq('id', id)); },
    async setSectionMembers(sectionId, ids) { const cur = (await q(sb().from('section_members').select('user_id').eq('section_id', sectionId))).map(m => m.user_id);
      const out = cur.filter(x => !ids.includes(x)), inn = ids.filter(x => !cur.includes(x));
      if (out.length) await q(sb().from('section_members').delete().eq('section_id', sectionId).in('user_id', out));
      if (inn.length) { await q(sb().from('section_members').delete().in('user_id', inn)); await q(sb().from('section_members').insert(inn.map(user_id => ({ section_id: sectionId, user_id })))); } },
    async attendanceFor(sectionId, day) { return q(sb().from('attendance').select('*').eq('section_id', sectionId).eq('day', day)); },
    async attendanceRange(sectionId, from, to) { return q(sb().from('attendance').select('*').eq('section_id', sectionId).gte('day', from).lte('day', to)); },
    async saveAttendance(sectionId, day, rows) { return rpc('save_attendance', { p_section: sectionId, p_day: day, p_rows: rows }); },
    async earlyWarnings(schoolId) { return rpc('early_warnings', { p_school: schoolId || null }); },   // who needs attention (early-warnings.js)
    async myAttendance() { return q(sb().from('attendance').select('*').eq('user_id', me().id).order('day', { ascending: false }).limit(200)); },
    async listAssessments(classId) { return q(sb().from('assessments').select('*').eq('class_id', classId).order('due_on', { ascending: true, nullsFirst: false }).order('created_at')); },
    async saveAssessment(a) { const f = assessOk(a); if (a.id) await q(sb().from('assessments').update(f).eq('id', a.id)); else await q(sb().from('assessments').insert({ ...f, class_id: a.class_id })); },
    async deleteAssessment(id) { await q(sb().from('assessments').delete().eq('id', id)); },
    async classScores(classId) { const as = await this.listAssessments(classId); if (!as.length) return []; return q(sb().from('assessment_scores').select('*').in('assessment_id', as.map(a => a.id))); },
    async saveScores(rows) { const ok = rows.filter(r => r.score !== '' && r.score != null).map(r => ({ assessment_id: r.assessment_id, user_id: r.user_id, score: +r.score, comment: String(r.comment || '').slice(0, 300) }));
      const clear = rows.filter(r => r.score === '' || r.score == null);
      if (ok.length) await q(sb().from('assessment_scores').upsert(ok, { onConflict: 'assessment_id,user_id' }));
      for (const r of clear) await q(sb().from('assessment_scores').delete().eq('assessment_id', r.assessment_id).eq('user_id', r.user_id)); },
    async myScores() { const sc = await q(sb().from('assessment_scores').select('*').eq('user_id', me().id)); if (!sc.length) return [];
      const as = await q(sb().from('assessments').select('*').in('id', sc.map(x => x.assessment_id))); return sc.map(x => ({ ...x, assessment: as.find(a => a.id === x.assessment_id) })).filter(x => x.assessment); },
    async reportCard(userId, termId) { return rpc('report_card', { p_user: userId, p_term: termId }); },
    async reportCardsFor(termId, sectionId) {   // a whole section in one call; null when the database is not updated yet
      try { return await rpc('report_cards_for', { p_term: termId, p_section: sectionId }); } catch (e) { if (/PGRST202|does not exist|schema cache/i.test(String(e && e.message))) return null; throw e; } },
    async listReportCards(termId) { return q(sb().from('report_cards').select('*').eq('term_id', termId)); },
    async saveReportComment(schoolId, termId, userId, f) { const row = { school_id: schoolId, term_id: termId, user_id: userId }; if (f.homeroom_comment !== undefined) row.homeroom_comment = String(f.homeroom_comment).slice(0, 1000); if (f.principal_comment !== undefined) row.principal_comment = String(f.principal_comment).slice(0, 1000);
      await q(sb().from('report_cards').upsert(row, { onConflict: 'term_id,user_id' })); },
    async publishReportCards(termId, sectionId, publish = true) { return rpc('publish_report_cards', { p_term: termId, p_section: sectionId || null, p_publish: publish }); },
    async myReportCards() { const u = me(); const rc = await q(sb().from('report_cards').select('term_id,published_at').eq('user_id', u.id).eq('published', true)); if (!rc.length) return [];
      const ts = await q(sb().from('school_terms').select('id,name,starts_on').in('id', rc.map(r => r.term_id))); return rc.map(r => ({ ...r, term: ts.find(t => t.id === r.term_id) })).sort((a, b) => String((b.term || {}).starts_on).localeCompare(String((a.term || {}).starts_on))); },
    async makeFamilyCode(studentId) { return rpc('make_family_code', { p_student: studentId || null }); },
    async useFamilyCode(code) { return rpc('use_family_code', { p_code: String(code || '').trim() }); },
    async unlinkFamily(guardianId, studentId) { await rpc('unlink_family', { p_guardian: guardianId, p_student: studentId }); },
    async myFamily() { return rpc('my_family'); },
    async childOverview(id) { return rpc('child_overview', { p_student: id }); },
    // a parent's School screen (notices and coming public events); null while the database does not have the function yet
    async familySchool() { try { return await rpc('family_school', { p_limit: 10 }); } catch (e) { if (/PGRST202|does not exist|schema cache/i.test(String(e && e.message))) return null; throw e; } },
    // read marks and the staff's counts; before the database has them, nothing is marked and no number is shown
    async markNoticesRead(ids) { if (ids.length) try { await rpc('mark_notices_read', { p_ids: ids.slice(0, 50) }); } catch (e) {} },
    async noticeReadCounts(schoolId) { try { return await rpc('notice_read_counts', { p_school: schoolId }); } catch (e) { return []; } },
    async listEvents(schoolId, from) { let x = sb().from('school_events').select('*').eq('school_id', schoolId).order('starts_on'); if (from) x = x.or(`starts_on.gte.${from},ends_on.gte.${from}`); return q(x); },
    async saveEvent(e) { const f = eventOk(e); if (e.id) await q(sb().from('school_events').update(f).eq('id', e.id)); else await q(sb().from('school_events').insert({ ...f, school_id: e.school_id })); },
    async deleteEvent(id) { await q(sb().from('school_events').delete().eq('id', id)); },
    async platformStats() { return rpc('platform_stats'); }
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, { db, save, uid, nowISO, schoolOf, staffIn, teaches } = S, me = () => S.me();
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const T = () => { const d = db(); ['school_terms', 'school_sections', 'section_members', 'attendance', 'assessments', 'assessment_scores', 'report_cards', 'family_codes', 'guardianships', 'school_events'].forEach(k => { d[k] = d[k] || []; }); d.memberships = d.memberships || []; return d; };
  const U = id => db().users.find(u => u.id === id) || {};
  const need = () => { const u = me(); if (!u) throw new Error('Please log in'); return u; };
  const isPA = () => !!me() && me().role === 'admin';
  const newsSchool = n => n.school_id === undefined || n.school_id === 'school-1' ? (STEM.DEMO_SCHOOL || {}).id || 'school-1' : n.school_id;
  const SA = sid => isPA() || (!!me() && !!sid && schoolOf(me()) === sid && me().role === 'teacher' && T().memberships.some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const mySchool = () => schoolOf(me());
  const secSchool = id => (T().school_sections.find(x => x.id === id) || {}).school_id;
  const cls = id => (db().classes || []).find(c => c.id === id);
  const isStudentIn = (classId, userId) => db().class_members.some(m => m.class_id === classId && m.user_id === userId && m.role === 'student');
  const guardianOf = sid => !!me() && T().guardianships.some(g => g.guardian_id === me().id && g.student_id === sid && g.status === 'active');
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const audit = (...a) => STEM.demoAudit && STEM.demoAudit(...a);
  const short = u => { const p = String(u.full_name || '').split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
  const percent = (classId, userId, termId) => { const as = T().assessments.filter(a => a.class_id === classId && a.published && (!termId || a.term_id === termId)); let w = 0, sum = 0;
    as.forEach(a => { const sc = T().assessment_scores.find(x => x.assessment_id === a.id && x.user_id === userId && x.score != null); if (sc) { w += +a.weight; sum += +a.weight * sc.score / a.max_points; } });
    return w > 0 ? Math.round(1000 * sum / w) / 10 : null; };
  const counts = rows => ({ present: rows.filter(r => r.status === 'present').length, late: rows.filter(r => r.status === 'late').length, absent: rows.filter(r => r.status === 'absent').length, excused: rows.filter(r => r.status === 'excused').length });
  const card = (userId, termId) => { const t = T().school_terms.find(x => x.id === termId), st = U(userId); if (!t || !st.id || schoolOf(st) !== t.school_id) return null;
    const rc = T().report_cards.find(r => r.term_id === termId && r.user_id === userId);
    if (!(staffIn(t.school_id) || (rc && rc.published && (userId === (me() || {}).id || guardianOf(userId))))) return null;
    const sm = T().section_members.find(m => m.user_id === userId), sec = sm && T().school_sections.find(x => x.id === sm.section_id);
    const sc = (db().schools || []).find(x => x.id === t.school_id) || STEM.DEMO_SCHOOL;
    const classes = (db().classes || []).filter(c => S.classSchool(c.id) === t.school_id && isStudentIn(c.id, userId));
    return { student: { id: st.id, full_name: st.full_name, grade: st.grade, section: sec ? sec.name : null }, school: { name: sc.name, logo: sc.logo, color: sc.color, city: sc.city }, term: { id: t.id, name: t.name, starts_on: t.starts_on, ends_on: t.ends_on },
      subjects: classes.sort((a, b) => a.name.localeCompare(b.name)).map(c => { const as = T().assessments.filter(a => a.class_id === c.id && a.term_id === termId && a.published);
        return { class: c.name, subject_id: c.subject_id, teacher: U(c.owner_id).full_name, percent: percent(c.id, userId, termId), marked: as.filter(a => T().assessment_scores.some(x => x.assessment_id === a.id && x.user_id === userId && x.score != null)).length, total: as.length }; }),
      attendance: counts(T().attendance.filter(a => a.user_id === userId && a.day >= t.starts_on && a.day <= t.ends_on)),
      homeroom_comment: rc ? rc.homeroom_comment : '', principal_comment: rc ? rc.principal_comment : '', published: !!(rc && rc.published), published_at: rc ? rc.published_at : null }; };
  const upsertCard = (schoolId, termId, userId) => { let rc = T().report_cards.find(r => r.term_id === termId && r.user_id === userId);
    if (!rc) { rc = { id: uid(), school_id: schoolId, term_id: termId, user_id: userId, homeroom_comment: '', principal_comment: '', published: false, published_at: null }; T().report_cards.push(rc); } return rc; };
  return {
    listTerms: schoolId => run(() => { need(); if (mySchool() !== schoolId && !isPA()) return []; return T().school_terms.filter(t => t.school_id === schoolId).sort((a, b) => b.starts_on.localeCompare(a.starts_on)); }),
    saveTerm: t => run(() => { const sid = t.id ? (T().school_terms.find(x => x.id === t.id) || {}).school_id : t.school_id; if (!SA(sid)) throw new Error('Only the school\'s admins can change terms'); const f = termOk(t);
      if (T().school_terms.some(x => x.school_id === sid && x.name === f.name && x.id !== t.id)) throw new Error('Another term has that name');
      if (f.is_current) T().school_terms.forEach(x => { if (x.school_id === sid) x.is_current = false; });
      if (t.id) Object.assign(T().school_terms.find(x => x.id === t.id), f); else T().school_terms.push({ ...f, id: uid(), school_id: sid, created_at: nowISO() }); }),
    deleteTerm: id => run(() => { const t = T().school_terms.find(x => x.id === id); if (!t || !SA(t.school_id)) throw new Error('Not allowed'); T().school_terms = T().school_terms.filter(x => x.id !== id); T().report_cards = T().report_cards.filter(r => r.term_id !== id); T().assessments.forEach(a => { if (a.term_id === id) a.term_id = null; }); }),
    listSections: schoolId => run(() => { need(); if (mySchool() !== schoolId && !isPA()) return []; return T().school_sections.filter(x => x.school_id === schoolId).sort((a, b) => (a.grade + a.name).localeCompare(b.grade + b.name)).map(x => ({ ...x, members: T().section_members.filter(m => m.section_id === x.id).map(m => m.user_id) })); }),
    saveSection: x => run(() => { const sid = x.id ? secSchool(x.id) : x.school_id; if (!SA(sid)) throw new Error('Only the school\'s admins can change sections'); const f = sectionOk(x);
      if (f.homeroom_teacher && !(schoolOf(U(f.homeroom_teacher)) === sid && ['teacher', 'admin'].includes(U(f.homeroom_teacher).role))) throw new Error('The homeroom teacher must be a teacher of this school');
      if (T().school_sections.some(y => y.school_id === sid && y.name === f.name && y.id !== x.id)) throw new Error('Another section has that name');
      if (x.id) { Object.assign(T().school_sections.find(y => y.id === x.id), f); return x.id; } const id = uid(); T().school_sections.push({ ...f, id, school_id: sid, created_at: nowISO() }); return id; }),
    deleteSection: id => run(() => { if (!SA(secSchool(id))) throw new Error('Not allowed'); T().school_sections = T().school_sections.filter(x => x.id !== id); T().section_members = T().section_members.filter(m => m.section_id !== id); T().attendance = T().attendance.filter(a => a.section_id !== id); }),
    setSectionMembers: (sectionId, ids) => run(() => { const sid = secSchool(sectionId); if (!SA(sid)) throw new Error('Not allowed');
      ids.forEach(i => { const u = U(i); if (!(u.role === 'student' && schoolOf(u) === sid)) throw new Error('Only students of this school can be in its sections'); });
      T().section_members = T().section_members.filter(m => m.section_id !== sectionId && !ids.includes(m.user_id)).concat(ids.map(user_id => ({ section_id: sectionId, user_id, added_at: nowISO() }))); }),
    attendanceFor: (sectionId, day) => run(() => { need(); if (!staffIn(secSchool(sectionId))) return []; return T().attendance.filter(a => a.section_id === sectionId && a.day === day); }),
    attendanceRange: (sectionId, from, to) => run(() => { need(); if (!staffIn(secSchool(sectionId))) return []; return T().attendance.filter(a => a.section_id === sectionId && a.day >= from && a.day <= to); }),
    // early warnings: the same people, rules and numbers as early_warnings() in the database
    earlyWarnings: schoolId => run(() => {
      const u = need(), d = T(), all = k => db()[k] || [], teach = ['teacher', 'admin', 'educator'].includes(u.role);
      if (!schoolId && !teach) throw new Error('Only teachers can see this');
      if (schoolId && !(teach && SA(schoolId))) throw new Error('Only the school\'s admins can see this');
      const mine = schoolId || (['teacher', 'admin'].includes(u.role) ? schoolOf(u) : null), S1 = (STEM.DEMO_SCHOOL || {}).id;
      const courseSchool = c => c.school_id === undefined || c.school_id === 'school-1' ? S1 : c.school_id;
      const myRooms = d.school_sections.filter(x => !!mine && x.school_id === mine);
      const students = all('users').filter(x => x.role === 'student' && (schoolId ? schoolOf(x) === schoolId
        : all('classes').some(c => c.owner_id === u.id && !c.archived && isStudentIn(c.id, x.id))
          || (schoolOf(x) === mine && d.section_members.some(m => m.user_id === x.id && myRooms.some(r => r.id === m.section_id && r.homeroom_teacher === u.id && !r.archived)))));
      const today = iso(Date.now()), month = iso(Date.now() - 30 * 864e5), since = iso(Date.now() - 120 * 864e5);
      const inScope = c => schoolId ? courseSchool(c) === schoolId : u.role === 'admin' || (!!mine && courseSchool(c) === mine) || (c.created_by === u.id && !c.tutor_id) || c.tutor_id === u.id;
      const courses = all('courses').filter(inScope), sectionsOf = id => (d.course_sections || []).filter(x => x.course_id === id).map(x => x.section_id);
      const takes = (c, x) => { const sc = courseSchool(c), secs = sectionsOf(c.id); if (!c.published) return false;
        if (c.tutor_id) return all('course_members').some(m => m.course_id === c.id && m.user_id === x.id && m.status === 'active');
        if (!sc) return all('lesson_progress').some(p => p.course_id === c.id && p.user_id === x.id);
        return schoolOf(x) === sc && (!secs.length || d.section_members.some(m => m.user_id === x.id && secs.includes(m.section_id))); };
      const due = all('assignments').filter(a => a.published !== false && a.due_date && a.due_date < today && a.due_date >= since);
      const owed = x => due.filter(a => { const c = courses.find(k => k.id === a.course_id);
        return c && takes(c, x) && a.due_date >= String(x.created_at || '').slice(0, 10) && !all('submissions').some(h => h.assignment_id === a.id && h.user_id === x.id); })
        .sort((a, b) => b.due_date.localeCompare(a.due_date) || a.title.localeCompare(b.title));
      const marks = x => {
        const best = {}; all('attempts').filter(a => a.user_id === x.id).forEach(a => { const b = best[a.exam_id]; if (!b || a.percent > b.percent || (a.percent === b.percent && a.submitted_at < b.submitted_at)) best[a.exam_id] = a; });
        return [
          ...d.assessment_scores.filter(v => v.user_id === x.id && v.score != null).map(v => { const a = d.assessments.find(k => k.id === v.assessment_id), c = a && cls(a.class_id);
            return c && a.published !== false && ((!!mine && S.classSchool(c.id) === mine) || (!schoolId && c.owner_id === u.id)) ? { pct: 100 * v.score / a.max_points, day: a.due_on || String(v.updated_at || '').slice(0, 10), at: v.updated_at || '' } : null; }),
          ...all('submissions').filter(h => h.user_id === x.id && h.grade != null).map(h => { const a = all('assignments').find(k => k.id === h.assignment_id), c = a && courses.find(k => k.id === a.course_id), when = h.graded_at || h.submitted_at || '';
            return c && a.points > 0 ? { pct: 100 * h.grade / a.points, day: when.slice(0, 10), at: when } : null; }),
          ...Object.values(best).map(a => ({ pct: a.percent, day: String(a.submitted_at).slice(0, 10), at: a.submitted_at }))
        ].filter(m => m && m.day > since).sort((a, b) => b.day.localeCompare(a.day) || String(b.at).localeCompare(String(a.at)));
      };
      const avg = l => Math.round(l.reduce((t, m) => t + m.pct, 0) / l.length);
      const found = students.map(x => {
        const rows = d.attendance.filter(a => a.user_id === x.id && a.day > month && a.day <= today && myRooms.some(r => r.id === a.section_id)), c = counts(rows), pct = STEM.attendancePercent(c);
        const work = owed(x), m = marks(x), drop = m.length >= 5 && avg(m.slice(3, 6)) - avg(m.slice(0, 3)) >= 15;
        const room = myRooms.find(r => !r.archived && d.section_members.some(s => s.user_id === x.id && s.section_id === r.id));
        return { user_id: x.id, full_name: x.full_name, grade: x.grade || '', section: room ? room.name : null,
          attendance: rows.length >= 5 && pct < 80 ? { percent: pct, there: c.present + c.late, marked: rows.length } : null,
          missing: work.length >= 2 ? { count: work.length, titles: work.slice(0, 3).map(a => a.title) } : null,
          marks: drop ? { recent: avg(m.slice(0, 3)), before: avg(m.slice(3, 6)) } : null };
      }).filter(r => r.attendance || r.missing || r.marks);
      const signals = r => !!r.attendance + !!r.missing + !!r.marks;
      return { checked: students.length, students: found.sort((a, b) => signals(b) - signals(a) || String(a.full_name).localeCompare(String(b.full_name))) };
    }),
    saveAttendance: (sectionId, day, rows) => run(() => { const u = need(); if (!staffIn(secSchool(sectionId))) throw new Error('Only teachers of this school can take attendance');
      const today = iso(Date.now()); if (day > today) throw new Error('You cannot take attendance for a day in the future'); if (day < iso(Date.now() - 60 * 864e5)) throw new Error('That day is too long ago to change');
      let n = 0; rows.forEach(r => { if (!T().section_members.some(m => m.section_id === sectionId && m.user_id === r.user_id)) return; if (!STATUSES.includes(r.status)) throw new Error('Unknown status');
        const ex = T().attendance.find(a => a.section_id === sectionId && a.user_id === r.user_id && a.day === day), row = { section_id: sectionId, user_id: r.user_id, day, status: r.status, note: String(r.note || '').slice(0, 200), taken_by: u.id, taken_at: nowISO() };
        if (ex) Object.assign(ex, row); else T().attendance.push(row); n++; }); return n; }),
    myAttendance: () => run(() => { const u = need(); return T().attendance.filter(a => a.user_id === u.id).sort((a, b) => b.day.localeCompare(a.day)); }),
    listAssessments: classId => run(() => { const u = need(); const mem = db().class_members.some(m => m.class_id === classId && m.user_id === u.id); if (!teaches(classId) && !mem) return [];
      return T().assessments.filter(a => a.class_id === classId && (teaches(classId) || a.published)).sort((a, b) => String(a.due_on || '9').localeCompare(String(b.due_on || '9')) || a.created_at.localeCompare(b.created_at)); }),
    saveAssessment: a => run(() => { const classId = a.id ? (T().assessments.find(x => x.id === a.id) || {}).class_id : a.class_id; if (!teaches(classId)) throw new Error('Only the class\'s teachers can do this'); const f = assessOk(a);
      if (f.term_id) { const t = T().school_terms.find(x => x.id === f.term_id); if (!t || t.school_id !== S.classSchool(classId)) throw new Error('That term belongs to another school'); }
      if (a.id) Object.assign(T().assessments.find(x => x.id === a.id), f); else T().assessments.push({ ...f, id: uid(), class_id: classId, created_by: me().id, created_at: nowISO() }); }),
    deleteAssessment: id => run(() => { const a = T().assessments.find(x => x.id === id); if (!a || !teaches(a.class_id)) throw new Error('Not allowed'); T().assessments = T().assessments.filter(x => x.id !== id); T().assessment_scores = T().assessment_scores.filter(x => x.assessment_id !== id); }),
    classScores: classId => run(() => { if (!teaches(classId)) return []; const ids = new Set(T().assessments.filter(a => a.class_id === classId).map(a => a.id)); return T().assessment_scores.filter(x => ids.has(x.assessment_id)); }),
    saveScores: rows => run(() => { rows.forEach(r => { const a = T().assessments.find(x => x.id === r.assessment_id); if (!a || !teaches(a.class_id)) throw new Error('Only the class\'s teachers can enter scores');
      const i = T().assessment_scores.findIndex(x => x.assessment_id === r.assessment_id && x.user_id === r.user_id);
      if (r.score === '' || r.score == null) { if (i >= 0) T().assessment_scores.splice(i, 1); return; }
      const sc = +r.score; if (!(sc >= 0)) throw new Error('A score must be a number'); if (sc > a.max_points) throw new Error(`A score cannot be more than ${a.max_points}`); if (!isStudentIn(a.class_id, r.user_id)) throw new Error('That student is not in this class');
      const row = { assessment_id: r.assessment_id, user_id: r.user_id, score: sc, comment: String(r.comment || '').slice(0, 300), updated_by: me().id, updated_at: nowISO() };
      if (i >= 0) T().assessment_scores[i] = row; else T().assessment_scores.push(row); }); }),
    myScores: () => run(() => { const u = need(); return T().assessment_scores.filter(x => x.user_id === u.id).map(x => ({ ...x, assessment: T().assessments.find(a => a.id === x.assessment_id) })).filter(x => x.assessment && x.assessment.published); }),
    reportCard: (userId, termId) => run(() => card(userId, termId)),
    reportCardsFor: (termId, sectionId) => run(() => { const s = T().school_sections.find(x => x.id === sectionId), t = T().school_terms.find(x => x.id === termId); if (!s || !t || t.school_id !== s.school_id || !staffIn(s.school_id)) return {};
      return Object.fromEntries(T().section_members.filter(m => m.section_id === sectionId).map(m => [m.user_id, card(m.user_id, termId)]).filter(x => x[1])); }),
    listReportCards: termId => run(() => { const t = T().school_terms.find(x => x.id === termId); if (!t || !staffIn(t.school_id)) return []; return T().report_cards.filter(r => r.term_id === termId); }),
    saveReportComment: (schoolId, termId, userId, f) => run(() => { if (!staffIn(schoolId)) throw new Error('Not allowed'); if (f.principal_comment !== undefined && !SA(schoolId)) throw new Error('Only the school\'s admins write the principal\'s comment');
      const rc = upsertCard(schoolId, termId, userId); if (f.homeroom_comment !== undefined) rc.homeroom_comment = String(f.homeroom_comment).slice(0, 1000); if (f.principal_comment !== undefined) rc.principal_comment = String(f.principal_comment).slice(0, 1000); }),
    publishReportCards: (termId, sectionId, publish = true) => run(() => { const t = T().school_terms.find(x => x.id === termId); if (!t || !SA(t.school_id)) throw new Error('Only the school\'s admins publish report cards');
      const kids = db().users.filter(u => u.role === 'student' && schoolOf(u) === t.school_id && (!sectionId || T().section_members.some(m => m.section_id === sectionId && m.user_id === u.id)));
      kids.forEach(k => { const rc = upsertCard(t.school_id, termId, k.id), was = rc.published; rc.published = publish; if (publish && !was) { rc.published_at = nowISO(); notify(k.id, 'report.published', 'Your report card is ready', t.name, '#my/academy/reportcards');
        T().guardianships.filter(g => g.student_id === k.id && g.status === 'active').forEach(g => notify(g.guardian_id, 'report.published', 'A report card is ready', short(k) + ' · ' + t.name, '#my/family')); } });
      audit(publish ? 'report_cards.publish' : 'report_cards.unpublish', 'term', termId, { count: kids.length, name: t.name }, t.school_id); return kids.length; }),
    myReportCards: () => run(() => { const u = need(); return T().report_cards.filter(r => r.user_id === u.id && r.published).map(r => ({ term_id: r.term_id, published_at: r.published_at, term: T().school_terms.find(t => t.id === r.term_id) })).filter(r => r.term); }),
    makeFamilyCode: studentId => run(() => { const u = need(), sid = studentId || u.id, st = U(sid);
      if (!((sid === u.id && u.role === 'student') || (sid !== u.id && st.role === 'student' && S.seesUser(sid) && ['teacher', 'admin', 'educator'].includes(u.role)))) throw new Error('Only a student, or their teacher, can make a family code');
      T().family_codes = T().family_codes.filter(c => !(c.student_id === sid && !c.used_at)); const code = Array.from({ length: 8 }, () => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)]).join('');
      T().family_codes.push({ code, student_id: sid, created_by: u.id, created_at: nowISO(), expires_at: new Date(Date.now() + 14 * 864e5).toISOString(), used_by: null, used_at: null }); return code; }),
    useFamilyCode: code => run(() => { const u = need(); if (u.role !== 'parent') throw new Error('Only parent accounts can link to a child');
      const fc = T().family_codes.find(c => c.code === String(code || '').trim().toUpperCase()); if (!fc || fc.used_at || fc.expires_at < nowISO()) throw new Error('That family code is not right, or it was already used. Ask for a new one.');
      if (T().guardianships.filter(g => g.guardian_id === u.id && g.status === 'active').length >= 10) throw new Error('You can link at most 10 children');
      const g = T().guardianships.find(x => x.guardian_id === u.id && x.student_id === fc.student_id); if (g) g.status = 'active'; else T().guardianships.push({ id: uid(), guardian_id: u.id, student_id: fc.student_id, relation: 'parent', status: 'active', approved_by: fc.created_by, created_at: nowISO() });
      fc.used_by = u.id; fc.used_at = nowISO(); notify(fc.student_id, 'family.linked', 'A parent is linked to your account', u.full_name + ' can now see your report cards and attendance.', '#my/home/family');
      return { student_id: fc.student_id, full_name: U(fc.student_id).full_name }; }),
    unlinkFamily: (guardianId, studentId) => run(() => { const u = need(); if (![guardianId, studentId].includes(u.id) && !isPA()) throw new Error('Not allowed'); T().guardianships.forEach(g => { if (g.guardian_id === guardianId && g.student_id === studentId) g.status = 'revoked'; }); }),
    myFamily: () => run(() => { const u = need(); const sec = id => { const m = T().section_members.find(x => x.user_id === id); return m ? (T().school_sections.find(x => x.id === m.section_id) || {}).name : null; };
      const sname = id => ((db().schools || []).find(x => x.id === schoolOf(U(id))) || (schoolOf(U(id)) ? STEM.DEMO_SCHOOL : {})).name || null;
      return { children: T().guardianships.filter(g => g.guardian_id === u.id && g.status === 'active').map(g => U(g.student_id)).filter(x => x.id).map(c => ({ id: c.id, full_name: c.full_name, grade: c.grade, school: sname(c.id), section: sec(c.id) })),
        parents: T().guardianships.filter(g => g.student_id === u.id && g.status === 'active').map(g => U(g.guardian_id)).filter(x => x.id).map(p => ({ id: p.id, full_name: p.full_name })) }; }),
    familySchool: () => run(() => { const u = need(), by = new Map(), day = iso(Date.now());
      T().guardianships.filter(g => g.guardian_id === u.id && g.status === 'active').map(g => U(g.student_id)).forEach(k => { const sid = k.id && schoolOf(k); if (sid) by.set(sid, [...(by.get(sid) || []), String(k.full_name || '').split(' ')[0]]); });
      const sids = [...by.keys()], school = id => (db().schools || []).find(x => x.id === id) || STEM.DEMO_SCHOOL || {};
      return { schools: sids.map(id => ({ id, name: school(id).name || '', slug: school(id).slug || '', children: by.get(id).sort().join(', ') })).sort((a, b) => a.name.localeCompare(b.name)),
        notices: (db().news || []).filter(n => sids.includes(newsSchool(n))).sort((a, b) => String(b.date).localeCompare(String(a.date))).slice(0, 10),
        events: T().school_events.filter(e => sids.includes(e.school_id) && e.public && (e.ends_on || e.starts_on) >= day).sort((a, b) => a.starts_on.localeCompare(b.starts_on)).slice(0, 20) }; }),
    markNoticesRead: ids => run(() => { const u = me(); if (!u) return; const d = db(), reads = d.notice_reads = d.notice_reads || [];
      const schools = [...(u.role === 'student' ? [schoolOf(u)] : []), ...T().guardianships.filter(g => g.guardian_id === u.id && g.status === 'active').map(g => schoolOf(U(g.student_id)))].filter(Boolean);
      (d.news || []).filter(n => ids.includes(n.id) && schools.includes(newsSchool(n)) && !reads.some(r => r.news_id === n.id && r.user_id === u.id)).forEach(n => reads.push({ news_id: n.id, user_id: u.id, read_at: nowISO() })); }),
    noticeReadCounts: sid => run(() => { if (!staffIn(sid)) return []; const d = db(), pupils = d.users.filter(x => x.role === 'student' && schoolOf(x) === sid).map(x => x.id);
      const fam = T().guardianships.filter(g => g.status === 'active' && pupils.includes(g.student_id)), kids = list => new Set(list.map(g => g.student_id)).size;
      return (d.news || []).filter(n => newsSchool(n) === sid).map(n => { const who = new Set((d.notice_reads || []).filter(r => r.news_id === n.id).map(r => r.user_id));
        return { id: n.id, students: pupils.length, students_read: pupils.filter(i => who.has(i)).length, families: kids(fam), families_read: kids(fam.filter(g => who.has(g.guardian_id))) }; }); }),
    childOverview: id => run(() => { if (!guardianOf(id)) throw new Error('Not linked to this child'); const st = U(id), since = iso(Date.now() - 30 * 864e5);
      const exams = (db().attempts || []).filter(a => a.user_id === id).sort((a, b) => String(b.submitted_at).localeCompare(String(a.submitted_at))).slice(0, 5).map(a => ({ title: ((db().exams || []).find(e => e.id === a.exam_id) || {}).title || 'Exam', percent: a.percent, passed: a.passed, at: a.submitted_at }));
      return { student: { id, full_name: st.full_name, grade: st.grade, school: (schoolOf(st) ? (((db().schools || []).find(x => x.id === schoolOf(st))) || STEM.DEMO_SCHOOL).name : null) },
        attendance: counts(T().attendance.filter(a => a.user_id === id && a.day > since)), absences: T().attendance.filter(a => a.user_id === id && a.status !== 'present').sort((a, b) => b.day.localeCompare(a.day)).slice(0, 10).map(a => ({ day: a.day, status: a.status, note: a.note })),
        report_cards: T().report_cards.filter(r => r.user_id === id && r.published).map(r => ({ term_id: r.term_id, term: (T().school_terms.find(t => t.id === r.term_id) || {}).name, published_at: r.published_at })),
        classes: (db().classes || []).filter(c => !c.archived && isStudentIn(c.id, id)).map(c => ({ name: c.name, subject_id: c.subject_id, percent: percent(c.id, id, null) })),
        labs_completed: (db().progress || []).filter(p => p.user_id === id && p.completed).length, certificates: (db().certificates || []).filter(c => c.user_id === id).length, exams }; }),
    listEvents: (schoolId, from) => run(() => T().school_events.filter(e => e.school_id === schoolId && (e.public || mySchool() === schoolId || isPA()) && (!from || (e.ends_on || e.starts_on) >= from)).sort((a, b) => a.starts_on.localeCompare(b.starts_on))),
    saveEvent: e => run(() => { const sid = e.id ? (T().school_events.find(x => x.id === e.id) || {}).school_id : e.school_id; if (!SA(sid)) throw new Error('Only the school\'s admins can change the calendar'); const f = eventOk(e);
      if (e.id) Object.assign(T().school_events.find(x => x.id === e.id), f); else T().school_events.push({ ...f, id: uid(), school_id: sid, created_by: me().id, created_at: nowISO() }); }),
    deleteEvent: id => run(() => { const e = T().school_events.find(x => x.id === id); if (!e || !SA(e.school_id)) throw new Error('Not allowed'); T().school_events = T().school_events.filter(x => x.id !== id); }),
    platformStats: () => run(() => { if (!isPA()) throw new Error('Admins only'); const d = db(), users = {}, demo = new Set(d.users.filter(u => u.is_demo).map(u => u.id)), demoSchools = new Set((d.schools || []).filter(x => x.is_demo).map(x => x.id)); d.users.filter(u => !u.is_demo).forEach(u => { users[u.role] = (users[u.role] || 0) + 1; }); const week = Date.now() - 7 * 864e5;
      const prog = (d.progress || []).filter(p => !demo.has(p.user_id));
      return { users, schools: (d.schools || [STEM.DEMO_SCHOOL]).filter(x => x.status === 'active' && !x.is_demo).length, demo_schools: demoSchools.size, school_requests: (d.school_requests || []).filter(r => r.status === 'new').length,
        tutors_listed: (d.tutor_profiles || []).filter(t => t.status === 'approved').length, tutors_waiting: (d.tutor_profiles || []).filter(t => t.status === 'submitted').length,
        reports_open: (d.reports || []).filter(r => r.status === 'open').length, pending: d.users.filter(u => u.role === 'pending').length,
        active_week: new Set(prog.filter(p => new Date(p.last_at).getTime() > week).map(p => p.user_id)).size, labs_completed: prog.filter(p => p.completed).length,
        classes: (d.classes || []).filter(c => !c.archived && !demoSchools.has(c.school_id)).length, tutor_requests: (d.tutor_requests || []).length }; })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
