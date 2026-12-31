/* The school office in the data layer: offices and departments, a pause, the picture of the whole school, sections and results by code.
   Loaded with the pages that use it (staff-pages.js), so a first visit does not carry it. LIVE: Supabase checks every rule.
   DEMO: this browser copies the rules. See backend/supabase/migrations/*_supademy_school_office.sql. */
(() => {
const OFFICES = STEM.OFFICES = { director: 'Director', principal: 'Principal', vice_principal: 'Vice principal', registrar: 'Registrar', teacher: 'Teacher', other: 'Other staff' };
const LEADERS = ['director', 'principal', 'vice_principal'];
const NOT_READY = 'This part of the school needs an update of the database first. The Supademy team has to finish it.';

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space;
  // the database without the new functions says so in many ways; people read one plain sentence
  const ready = async f => { try { return await f(); } catch (e) { if (/PGRST20[25]|42P01|does not exist|schema cache|could not find/i.test(String(e && (e.code || '')) + ' ' + String(e && e.message))) throw new Error(NOT_READY); throw e; } };
  const call = (name, args) => ready(() => rpc(name, args));
  return {
    async schoolStaff(schoolId) { const [staff, departments] = await ready(() => Promise.all([q(sb().from('school_staff').select('user_id,office,title,department_id,status').eq('school_id', schoolId)), q(sb().from('school_departments').select('id,name,head_id').eq('school_id', schoolId).order('name'))])); return { staff, departments }; },
    saveDepartment: d => call('save_department', { p_school: d.school_id, p_id: d.id || null, p_name: d.name, p_head: d.head_id || null }),
    deleteDepartment: id => call('delete_department', { p_id: id }),
    saveSchoolStaff: x => call('save_school_staff', { p_user: x.user_id, p_office: x.office, p_title: x.title || '', p_department: x.department_id || null, p_on_leave: !!x.on_leave }),
    pauseSchoolStaff: (id, pause) => call('pause_school_staff', { p_user: id, p_pause: !!pause }),
    schoolOffice: (schoolId, departmentId) => call('school_office', { p_school: schoolId, p_department: departmentId || null }),
    mySection: () => call('my_section'),
    makeResultCodes: (termId, sectionId, studentId) => call('make_result_codes', { p_term: termId, p_section: sectionId, p_student: studentId || null }),
    cancelResultCodes: (termId, sectionId) => call('cancel_result_codes', { p_term: termId, p_section: sectionId }),
    resultCodeState: (termId, sectionId) => call('result_code_state', { p_term: termId, p_section: sectionId }),
    checkResult: code => call('check_result', { p_code: String(code || '') }),
    // marks on their way up the school (20270209120000)
    schoolReports: (schoolId, termId, departmentId) => call('school_reports', { p_school: schoolId, p_term: termId || null, p_department: departmentId || null }),
    handInMarks: (classId, termId, note) => call('hand_in_marks', { p_class: classId, p_term: termId, p_note: note || '' }),
    reviewMarks: (classId, termId, ok, note) => call('review_marks', { p_class: classId, p_term: termId, p_ok: !!ok, p_note: note || '' }),
    remindMarks: (classId, termId) => call('remind_marks', { p_class: classId, p_term: termId }),
    sendDepartmentReport: (id, termId, note) => call('send_department_report', { p_department: id, p_term: termId, p_note: note || '' }),
    readDepartmentReport: (id, termId) => call('read_department_report', { p_department: id, p_term: termId })
  };
};

/* ---------- DEMO ---------- */
const demo = s => {
  const { db, save, uid, nowISO, schoolOf, staffIn, classSchool } = s._space, me = () => s._space.me() || {};
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v))); } catch (e) { return Promise.reject(e); } };
  const U = id => db().users.find(u => u.id === id) || {};
  const T = () => { const d = db();
    ['school_terms', 'school_sections', 'section_members', 'attendance', 'assessments', 'assessment_scores', 'report_cards', 'memberships', 'result_codes', 'mark_reports', 'department_reports'].forEach(k => { d[k] = d[k] || []; });
    if (!d.school_staff) { d.school_staff = []; d.school_departments = [];   // the demo schools start with a principal and one department
      (d.schools || []).filter(x => x.is_demo).forEach(x => { const staff = d.users.filter(u => u.role === 'teacher' && schoolOf(u) === x.id), admin = staff.find(u => d.memberships.some(m => m.user_id === u.id && m.school_id === x.id && m.role === 'school_admin')), t = staff.find(u => u !== admin);
        if (admin) d.school_staff.push({ school_id: x.id, user_id: admin.id, office: 'principal', title: '', department_id: null, status: 'active' });
        if (t) { const id = uid(); d.school_departments.push({ id, school_id: x.id, name: 'Science', head_id: t.id }); d.school_staff.push({ school_id: x.id, user_id: t.id, office: 'teacher', title: '', department_id: id, status: 'active' }); }
        // and some marks and attendance, so the pages have something to show
        const t0 = d.school_terms.find(y => y.school_id === x.id && y.is_current), on = new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10); if (!t0) return;
        (d.classes || []).filter(c => c.school_id === x.id && !d.assessments.some(a => a.class_id === c.id)).forEach(c => [['First test', 'test', 20, 30], ['Lab report', 'lab', 10, 20]].forEach(([title, kind, max_points, weight], n) => { const id = uid();
          d.assessments.push({ id, class_id: c.id, term_id: t0.id, title, kind, max_points, weight, due_on: null, published: true, created_at: nowISO() });
          d.class_members.filter(m => m.class_id === c.id && m.role === 'student').slice(0, n ? 2 : 99).forEach((m, k) => d.assessment_scores.push({ assessment_id: id, user_id: m.user_id, score: Math.round(max_points * [0.85, 0.7, 0.95][k % 3]), comment: '', updated_at: nowISO() })); }));
        d.school_sections.filter(y => y.school_id === x.id && !d.attendance.some(a => a.section_id === y.id)).slice(1).forEach(y => d.section_members.filter(m => m.section_id === y.id).forEach((m, k) => d.attendance.push({ id: uid(), section_id: y.id, user_id: m.user_id, day: on, status: k % 4 === 1 ? 'late' : 'present', note: '' }))); }); }
    // who left a school left their office there too
    d.school_staff = d.school_staff.filter(x => schoolOf(U(x.user_id)) === x.school_id); d.school_departments.forEach(x => { if (x.head_id && schoolOf(U(x.head_id)) !== x.school_id) x.head_id = null; });
    d.school_staff.forEach(x => { if (x.status === 'paused' && U(x.user_id).role === 'teacher') x.status = 'active'; });
    return d; };
  const audit = (...a) => STEM.demoAudit && STEM.demoAudit(...a);
  const isStaff = u => ['teacher', 'admin'].includes(u.role);
  const SA = sid => me().role === 'admin' || (!!sid && me().role === 'teacher' && schoolOf(me()) === sid && T().memberships.some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const row = (sid, id) => T().school_staff.find(x => x.school_id === sid && x.user_id === id);
  const leads = sid => SA(sid) || (isStaff(me()) && schoolOf(me()) === sid && LEADERS.includes((row(sid, me().id) || {}).office) && row(sid, me().id).status !== 'paused');
  const put = (sid, id, f) => { let r = row(sid, id); if (!r) T().school_staff.push(r = { school_id: sid, user_id: id, office: 'teacher', title: '', department_id: null, status: 'active' }); Object.assign(r, f); };
  const day = () => new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
  const termOf = sid => { const t = T().school_terms.filter(x => x.school_id === sid).sort((a, b) => b.starts_on.localeCompare(a.starts_on)), n = day(); return t.find(x => x.is_current) || t.find(x => x.starts_on <= n && x.ends_on >= n) || t[0] || null; };
  const pupils = c => db().class_members.filter(m => m.class_id === c && m.role === 'student').map(m => m.user_id);
  const tasks = (c, t) => T().assessments.filter(a => a.class_id === c && a.published && (!t || a.term_id === t.id));
  const marks = (c, t, who) => tasks(c, t).flatMap(a => T().assessment_scores.filter(x => x.assessment_id === a.id && x.score != null && (!who || x.user_id === who)).map(x => ({ w: +a.weight, p: x.score / a.max_points, at: x.updated_at })));
  const pct = list => { const w = list.reduce((n, x) => n + x.w, 0); return w > 0 ? Math.round(1000 * list.reduce((n, x) => n + x.w * x.p, 0) / w) / 10 : null; };
  const classesOf = sid => (db().classes || []).filter(c => !c.archived && classSchool(c.id) === sid);
  const members = id => T().section_members.filter(m => m.section_id === id).map(m => m.user_id);
  const gives = id => { const x = T().school_sections.find(y => y.id === id); return !!x && (SA(x.school_id) || (x.homeroom_teacher === me().id && staffIn(x.school_id))); };
  const needGive = id => { if (!gives(id)) throw new Error('Only the school\'s admins and the homeroom teacher give result codes'); };
  const clean = c => String(c || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
  // ---- marks on their way up: the same rules as the database ----
  const C = id => (db().classes || []).find(c => c.id === id) || {}, tell = (...a) => STEM.demoNotify && STEM.demoNotify(...a), LINK = '#my/school/reports';
  const depOf = c => { const r = row(classSchool(c.id), c.owner_id), x = r && T().school_departments.find(y => y.id === r.department_id); return x && x.head_id ? x : null; };
  const heads = x => !!x && x.head_id === me().id && isStaff(me()), rep = (c, t) => T().mark_reports.find(r => r.class_id === c && r.term_id === t);
  const reviews = c => !!c.id && (leads(classSchool(c.id)) || (c.owner_id !== me().id && heads(depOf(c))));
  const secsOf = (sid, c) => T().school_sections.filter(x => x.school_id === sid && !x.archived && members(x.id).some(id => pupils(c).includes(id)));
  const tellLeaders = (sid, ...a) => { const l = T().school_staff.filter(x => x.school_id === sid && LEADERS.includes(x.office) && x.status !== 'paused').map(x => x.user_id);
    (l.length ? l : T().memberships.filter(m => m.school_id === sid && m.role === 'school_admin').map(m => m.user_id)).filter(id => id !== me().id).forEach(id => tell(id, ...a)); };
  const termIn = (id, sid) => { if (!T().school_terms.some(t => t.id === id && t.school_id === sid)) throw new Error('That term belongs to another school'); };
  const DAY = 20 * 36e5, byName = (a, b) => String(a.name).localeCompare(String(b.name));
  const rowsOf = (list, t) => list.map(c => { const r = rep(c.id, t.id) || {}, ks = tasks(c.id, t), m = marks(c.id, t), st = pupils(c.id).length, kinds = {}, last = m.map(x => x.at || '').sort().pop() || '', status = r.status || 'open';
    ks.forEach(a => { const k = kinds[a.kind] = kinds[a.kind] || { tasks: 0, entered: 0 }; k.tasks++; k.entered += T().assessment_scores.filter(x => x.assessment_id === a.id && x.score != null).length; });
    return { id: c.id, name: c.name, teacher_id: c.owner_id, teacher: U(c.owner_id).full_name, students: st, kinds, tasks: ks.length, entered: m.length, expected: ks.length * st, average: pct(m), status, note: r.note || '', review_note: r.review_note || '',
      submitted_at: r.submitted_at || null, reviewed_at: r.reviewed_at || null, changed: ['submitted', 'approved'].includes(status) && last > (r.submitted_at || ''), reminded: !!r.reminded_at && Date.now() - new Date(r.reminded_at) < DAY }; }).sort(byName);
  const depReport = (id, t) => { const r = T().department_reports.find(x => x.department_id === id && x.term_id === t.id); return r ? { note: r.note, sent_at: r.sent_at, by: U(r.sent_by).full_name, read_at: r.read_at || null } : null; };
  const onlyAdmins = sid => { if (!SA(sid)) throw new Error('Only the school\'s admins can do this'); };
  return {
    schoolStaff: sid => run(() => { const d = T(); if (!staffIn(sid)) return { staff: [], departments: [] }; return { staff: d.school_staff.filter(x => x.school_id === sid), departments: d.school_departments.filter(x => x.school_id === sid).sort((a, b) => a.name.localeCompare(b.name)) }; }),
    saveDepartment: d => run(() => { const n = String(d.name || '').trim(), all = T().school_departments; if (!SA(d.school_id)) throw new Error('Only the school\'s admins can change departments'); if (n.length < 2 || n.length > 60) throw new Error('Give the department a name');
      if (d.head_id && !(isStaff(U(d.head_id)) && schoolOf(U(d.head_id)) === d.school_id)) throw new Error('The head must be a teacher of this school');
      if (all.some(x => x.school_id === d.school_id && x.name.toLowerCase() === n.toLowerCase() && x.id !== d.id)) throw new Error('Another department has that name');
      const x = d.id ? all.find(y => y.id === d.id) : { id: uid(), school_id: d.school_id }; if (!x) throw new Error('Department not found'); Object.assign(x, { name: n, head_id: d.head_id || null }); if (!d.id) all.push(x);
      audit('department.save', 'department', x.id, { name: n }, d.school_id); return x.id; }),
    deleteDepartment: id => run(() => { const d = T(), x = d.school_departments.find(y => y.id === id); if (!x || !SA(x.school_id)) throw new Error('Only the school\'s admins can change departments');
      d.school_departments = d.school_departments.filter(y => y !== x); d.school_staff.forEach(y => { if (y.department_id === id) y.department_id = null; }); audit('department.delete', 'department', id, { name: x.name }, x.school_id); }),
    saveSchoolStaff: x => run(() => { const u = U(x.user_id), sid = schoolOf(u); onlyAdmins(sid); if (!isStaff(u)) throw new Error('Only staff of the school can hold an office'); if (!OFFICES[x.office]) throw new Error('Choose an office from the list');
      put(sid, u.id, { office: x.office, title: String(x.title || '').trim().slice(0, 80), department_id: x.department_id || null, status: x.on_leave ? 'leave' : 'active' }); audit('staff.office', 'user', u.id, { office: x.office, name: u.full_name }, sid); }),
    pauseSchoolStaff: (id, pause) => run(() => { const u = U(id), sid = schoolOf(u); onlyAdmins(sid); if (u.role === 'admin') throw new Error('This account is managed by the Supademy team'); if (id === me().id) throw new Error('You cannot pause your own account');
      if (pause) { if (u.role !== 'teacher') throw new Error('Only a teacher of the school can be paused'); if (T().memberships.some(m => m.user_id === id && m.school_id === sid && m.role === 'school_admin')) throw new Error('Stop their admin rights first, then pause the account');
        put(sid, id, { status: 'paused' }); u.role = 'pending'; }
      else { if (u.role !== 'pending' || (row(sid, id) || {}).status !== 'paused') throw new Error('This account is not paused'); u.role = 'teacher'; row(sid, id).status = 'active'; }
      audit(pause ? 'staff.pause' : 'staff.resume', 'user', id, { name: u.full_name }, sid); }),
    schoolOffice: (sid, dep) => run(() => { const d = T(), leader = leads(sid), D0 = dep && d.school_departments.find(x => x.id === dep && x.school_id === sid);
      if (!dep && !leader) throw new Error('Only the school\'s leaders can see this');
      if (dep && !(D0 && (leader || (D0.head_id === me().id && isStaff(me()))))) throw new Error('Only the head of the department and the school\'s leaders can see this');
      const t = termOf(sid), n = day(), of = id => row(sid, id) || { office: 'teacher', title: '', department_id: null, status: 'active' };
      const people = d.users.filter(u => isStaff(u) && schoolOf(u) === sid && (!dep || of(u.id).department_id === dep)).sort((a, b) => a.full_name.localeCompare(b.full_name));
      const cls = classesOf(sid).filter(c => !dep || people.some(p => p.id === c.owner_id)).map(c => { const m = marks(c.id, t), k = tasks(c.id, t).length, st = pupils(c.id).length; return { id: c.id, name: c.name, teacher_id: c.owner_id, students: st, tasks: k, entered: m.length, expected: k * st, average: pct(m), last: m.map(x => x.at || '').sort().pop() || null }; }).sort((a, b) => a.name.localeCompare(b.name));
      const sum = (l, k) => l.reduce((x, y) => x + y[k], 0);
      const r = { term: t && { id: t.id, name: t.name, ends_on: t.ends_on }, classes: cls,
        staff: people.map(p => { const mine = cls.filter(c => c.teacher_id === p.id), o = of(p.id); return { id: p.id, full_name: p.full_name, office: o.office, title: o.title, department_id: o.department_id, status: o.status, classes: mine.length, tasks: sum(mine, 'tasks'), entered: sum(mine, 'entered'), expected: sum(mine, 'expected'), last_mark: mine.map(c => c.last || '').sort().pop() || null }; }),
        departments: d.school_departments.filter(x => x.school_id === sid && (!dep || x.id === dep)).map(x => ({ id: x.id, name: x.name, head_id: x.head_id, staff: d.school_staff.filter(y => y.department_id === x.id).length })).sort((a, b) => a.name.localeCompare(b.name)) };
      if (dep) return r;
      return { ...r, students: d.users.filter(u => u.role === 'student' && schoolOf(u) === sid).length, waiting: d.users.filter(u => u.role === 'pending' && schoolOf(u) === sid && of(u.id).status !== 'paused').length,
        sections: d.school_sections.filter(x => x.school_id === sid && !x.archived).map(x => { const a = d.attendance.filter(y => y.section_id === x.id && y.day === n), m = members(x.id);
          return { id: x.id, name: x.name, grade: x.grade, homeroom: U(x.homeroom_teacher).full_name || null, students: m.length, marked: a.length, here: a.filter(y => ['present', 'late'].includes(y.status)).length, absent: a.filter(y => y.status === 'absent').length, published: d.report_cards.filter(c => t && c.term_id === t.id && c.published && m.includes(c.user_id)).length }; }).sort((a, b) => String(a.grade).localeCompare(String(b.grade), undefined, { numeric: true }) || a.name.localeCompare(b.name)) }; }),
    mySection: () => run(() => { const d = T(), m = d.section_members.find(x => x.user_id === me().id), x = m && d.school_sections.find(y => y.id === m.section_id); if (!x) return null; const t = termOf(x.school_id), a = d.attendance.find(y => y.section_id === x.id && y.user_id === me().id && y.day === day());
      return { id: x.id, name: x.name, grade: x.grade, homeroom: U(x.homeroom_teacher).full_name || null, students: members(x.id).length, today: a ? a.status : null, term: t && t.name,
        classes: classesOf(x.school_id).filter(c => pupils(c.id).includes(me().id)).map(c => { const k = marks(c.id, t, me().id); return { id: c.id, name: c.name, teacher: U(c.owner_id).full_name, percent: pct(k), marked: k.length, total: tasks(c.id, t).length }; }).sort((p, z) => p.name.localeCompare(z.name)) }; }),
    makeResultCodes: (termId, sectionId, studentId) => run(() => { needGive(sectionId); const d = T(), x = d.school_sections.find(y => y.id === sectionId); if (!d.school_terms.some(t => t.id === termId && t.school_id === x.school_id)) throw new Error('That term belongs to another school');
      const out = members(sectionId).filter(id => !studentId || id === studentId).map(U).filter(u => u.role === 'student').sort((a, b) => a.full_name.localeCompare(b.full_name)).map(u => { const r = crypto.getRandomValues(new Uint8Array(12)), code = [...r].map(v => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[v % 31]).join('').replace(/(.{4})(.{4})(.{4})/, '$1-$2-$3');
        d.result_codes = d.result_codes.filter(c => !(c.term_id === termId && c.user_id === u.id)); d.result_codes.push({ code: clean(code), school_id: x.school_id, term_id: termId, user_id: u.id, created_at: nowISO(), expires_at: new Date(Date.now() + 120 * 864e5).toISOString(), opened_at: null }); return { user_id: u.id, full_name: u.full_name, code }; });
      audit('result_codes.make', 'section', sectionId, { count: out.length, name: x.name }, x.school_id); return out; }),
    cancelResultCodes: (termId, sectionId) => run(() => { needGive(sectionId); const d = T(), m = members(sectionId), n = d.result_codes.length; d.result_codes = d.result_codes.filter(c => !(c.term_id === termId && m.includes(c.user_id))); return n - d.result_codes.length; }),
    resultCodeState: (termId, sectionId) => run(() => gives(sectionId) ? Object.fromEntries(T().result_codes.filter(c => c.term_id === termId && members(sectionId).includes(c.user_id)).map(c => [c.user_id, { made: c.created_at, opened: c.opened_at, expires: c.expires_at }])) : null),
    schoolReports: (sid, termId, dep) => run(() => { if (!staffIn(sid)) throw new Error('Only the staff of the school can see this');
      const d = T(), leader = leads(sid), t = termId ? d.school_terms.find(x => x.id === termId && x.school_id === sid) : termOf(sid), all = classesOf(sid), inDep = id => all.filter(c => (row(sid, c.owner_id) || {}).department_id === id);
      if (termId && !t) throw new Error('That term belongs to another school');
      const D0 = dep && d.school_departments.find(x => x.id === dep && x.school_id === sid); if (dep && !(D0 && (leader || heads(D0)))) throw new Error('Only the head of the department and the school\'s leaders can see this');
      if (!t) return { term: null, leader };
      const r = { term: { id: t.id, name: t.name, ends_on: t.ends_on }, leader }, deps = d.school_departments.filter(x => x.school_id === sid).sort(byName), full = x => ({ id: x.id, name: x.name, head_id: x.head_id, report: depReport(x.id, t), classes: rowsOf(inDep(x.id), t) });
      if (dep) return { ...r, department: full(D0) };
      const secs = d.school_sections.filter(x => x.school_id === sid && !x.archived), of = id => all.filter(c => pupils(c.id).some(u => members(id).includes(u))), st = c => (rep(c.id, t.id) || {}).status, n = (l, ...k) => l.filter(c => k.includes(st(c))).length;
      Object.assign(r, { mine: rowsOf(all.filter(c => c.owner_id === me().id), t), homeroom: secs.filter(x => x.homeroom_teacher === me().id).sort(byName).map(x => ({ id: x.id, name: x.name, classes: rowsOf(of(x.id), t).map(({ note, review_note, ...c }) => c) })), heads: deps.filter(heads).map(full) });
      if (!leader) return r;
      return { ...r, total: all.length, handed: n(all, 'submitted', 'approved'), approved: n(all, 'approved'),
        departments: deps.filter(x => x.head_id).map(x => { const l = inDep(x.id); return { id: x.id, name: x.name, head: U(x.head_id).full_name, report: depReport(x.id, t), total: l.length, handed: n(l, 'submitted', 'approved'), approved: n(l, 'approved') }; }),
        sections: secs.sort((a, b) => String(a.grade).localeCompare(String(b.grade), undefined, { numeric: true }) || byName(a, b)).map(x => { const l = of(x.id); return { id: x.id, name: x.name, homeroom: U(x.homeroom_teacher).full_name || null, total: l.length, handed: n(l, 'submitted', 'approved') }; }),
        others: rowsOf(all.filter(c => { const x = depOf(c); return !x || x.head_id === c.owner_id; }), t) }; }),
    handInMarks: (cid, tid, note) => run(() => { const c = C(cid), sid = c.id && classSchool(cid); if (!sid || c.owner_id !== me().id || !staffIn(sid)) throw new Error('Only the teacher of the class can hand in its marks'); termIn(tid, sid);
      if (!tasks(cid, { id: tid }).length) throw new Error('Add at least one test or task for this term first');
      let r = rep(cid, tid); if (!r) T().mark_reports.push(r = { class_id: cid, term_id: tid }); Object.assign(r, { status: 'submitted', note: String(note || '').trim().slice(0, 500), submitted_by: me().id, submitted_at: nowISO(), review_note: '', reviewed_by: null, reviewed_at: null });
      const x = depOf(c), body = c.name + ', ' + me().full_name; if (x && x.head_id !== me().id) tell(x.head_id, 'marks.handed_in', 'Marks to check', body, LINK); else tellLeaders(sid, 'marks.handed_in', 'Marks to check', body, LINK);
      [...new Set(secsOf(sid, cid).map(s => s.homeroom_teacher))].filter(id => id && id !== me().id).forEach(id => tell(id, 'marks.handed_in', 'Marks handed in for your section', body, LINK)); audit('marks.hand_in', 'class', cid, { name: c.name }, sid); }),
    reviewMarks: (cid, tid, ok, note) => run(() => { const c = C(cid), r = rep(cid, tid), n = String(note || '').trim().slice(0, 500); if (!reviews(c)) throw new Error('Only the head of the department and the school\'s leaders can check these marks');
      if (!r || r.status !== 'submitted') throw new Error('These marks are not handed in'); if (!ok && !n) throw new Error('Write what needs to change');
      Object.assign(r, { status: ok ? 'approved' : 'returned', review_note: n, reviewed_by: me().id, reviewed_at: nowISO() }); if (r.submitted_by !== me().id) tell(r.submitted_by, 'marks.reviewed', ok ? 'Your marks are approved' : 'Your marks came back', c.name + (n ? ': ' + n : ''), LINK);
      audit(ok ? 'marks.approve' : 'marks.return', 'class', cid, { name: c.name }, classSchool(cid)); }),
    remindMarks: (cid, tid) => run(() => { const c = C(cid), sid = c.id && classSchool(cid); if (!(reviews(c) || (sid && staffIn(sid) && secsOf(sid, cid).some(s => s.homeroom_teacher === me().id)))) throw new Error('Only the homeroom teacher, the head of the department and the school\'s leaders can remind a teacher'); termIn(tid, sid);
      let r = rep(cid, tid); if (r && ['submitted', 'approved'].includes(r.status)) throw new Error('These marks are already handed in'); if (r && r.reminded_at && Date.now() - new Date(r.reminded_at) < DAY) throw new Error('This teacher was already reminded today');
      if (!r) T().mark_reports.push(r = { class_id: cid, term_id: tid, status: 'open' }); r.reminded_at = nowISO(); tell(c.owner_id, 'marks.reminder', 'Please hand in the marks', c.name, LINK); }),
    sendDepartmentReport: (id, tid, note) => run(() => { const d = T(), x = d.school_departments.find(y => y.id === id); if (!heads(x)) throw new Error('Only the head of the department can send its report'); termIn(tid, x.school_id);
      d.department_reports = d.department_reports.filter(r => !(r.department_id === id && r.term_id === tid)); d.department_reports.push({ department_id: id, term_id: tid, note: String(note || '').trim().slice(0, 1000), sent_by: me().id, sent_at: nowISO(), read_at: null });
      tellLeaders(x.school_id, 'report.department', 'A department sent its report', x.name, LINK); audit('department.report', 'department', id, { name: x.name }, x.school_id); }),
    readDepartmentReport: (id, tid) => run(() => { const d = T(), x = d.school_departments.find(y => y.id === id); if (!x || !leads(x.school_id)) throw new Error('Only the school\'s leaders can see this'); const r = d.department_reports.find(y => y.department_id === id && y.term_id === tid);
      if (r && !r.read_at) { r.read_at = nowISO(); if (r.sent_by !== me().id) tell(r.sent_by, 'report.department', 'Your department\'s report was read', x.name, LINK); } }),
    checkResult: code => run(() => { const d = T(), k = d.result_codes.find(c => c.code === clean(code) && new Date(c.expires_at) > new Date()), p = k && U(k.user_id);
      if (!k || p.role !== 'student' || schoolOf(p) !== k.school_id) throw new Error('That code is not right, or it is no longer valid. Ask your school for a new one.');
      if (!d.report_cards.some(r => r.term_id === k.term_id && r.user_id === k.user_id && r.published)) throw new Error('The results are not published yet. Try again after your school publishes them.');
      k.opened_at = nowISO(); const t = d.school_terms.find(x => x.id === k.term_id), sc = (d.schools || []).find(x => x.id === k.school_id) || STEM.DEMO_SCHOOL, n = p.full_name.trim().split(/\s+/), sm = d.section_members.find(m => m.user_id === p.id), at = d.attendance.filter(a => a.user_id === p.id && a.day >= t.starts_on && a.day <= t.ends_on), c = v => at.filter(a => a.status === v).length;
      return { student: { name: n[0] + (n[1] ? ' ' + n[1][0] + '.' : ''), grade: p.grade, section: sm ? (d.school_sections.find(x => x.id === sm.section_id) || {}).name : null }, school: { name: sc.name, logo: sc.logo, color: sc.color, city: sc.city }, term: { name: t.name, starts_on: t.starts_on, ends_on: t.ends_on },
        subjects: classesOf(k.school_id).filter(x => pupils(x.id).includes(p.id)).map(x => ({ class: x.name, percent: pct(marks(x.id, t, p.id)) })).sort((a, b) => a.class.localeCompare(b.class)), attendance: { present: c('present'), late: c('late'), absent: c('absent'), excused: c('excused') } }; })
  };
};

// the store may be made again (the demo opens when the server cannot be reached): add these to whichever one is in use
STEM.officeStore = () => { const s = STEM.store; if (!s.schoolOffice) Object.assign(s, (s.mode === 'live' ? live : demo)(s)); return s; };
})();
