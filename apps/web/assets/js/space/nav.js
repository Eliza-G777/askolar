/* Supademy 3.2: one naming scheme for the menus of every product.
   The top bar dropdown (navmenus.js) and the side menu of the product (shell.js) are both made from the table below,
   so they show the same groups in the same order:
     1. what anyone can do here (no heading)     2. "My ...": the person's own things     3. the role's tools (Teach, Tutor, Organize, Run the school)
   Items marked side:true are only in the side menu (the dropdown shows at most eight links).
   Hiding a link is only for convenience: every page and the database still check who may open it. */
(() => {
const A = STEM.APPS, P = STEM.appPages = STEM.appPages || {};
const ALL = ['student', 'teacher', 'admin', 'pending', 'educator'], LEARN = ['student', 'teacher', 'admin', 'educator'], STAFF = ['teacher', 'admin', 'educator'], SCHOOL = ['teacher', 'admin'],
  STUDENT = ['student'], LEARNER = ['student', 'pending'], EVERY = [...ALL, 'tutor', 'parent'], TUTOR = ['tutor'], FAMILY = ['student', 'parent'], VIEWER = ['teacher', 'admin', 'educator', 'pending'], PARENT = ['parent'];
const role = () => (STEM.state.user || {}).role;
const inSchool = () => !!STEM.state.mySchool, isSA = () => !!STEM.state.mySchool && !!STEM.state.mySchool.admin, notSA = () => !isSA();
const inSchool2 = () => !!STEM.state.mySchool || !!(STEM.state.user && STEM.state.user.school_id);
const isSubject = r => STEM.state.subjects.some(s => s.id === r), isLab = r => STEM.state.labs.some(l => l.id === r), isStudio = r => STEM.STUDIOS.some(x => x.id === r);
const canOrganize = () => role() === 'admin' || inSchool();
const i = (key, label, icon, href, roles, x = {}) => ({ key, label, icon, href, roles, ...x });
const g = (title, items, x = {}) => ({ title: title || undefined, items, ...x });
const any = (label, icon, pub) => i('login', label, icon, pub, [], { pub, visitor: true, line: 'Log in to your school portal' });

const NAV = STEM.NAV = {
  // ---------- Labs ----------
  studio: { app: 'studio', head: ['Labs', 'Experiments, simulations, code and projects in every science.'], signup: ['Create an account', '#signup'], groups: [
    g('', [i('labs', 'All labs', 'compass', '#my/labs/labs', EVERY, { pub: '#labs', line: 'Every simulation and experiment', match: r => isLab(r) && !isStudio(r) }),
      i('subjects', 'By subject', 'layers', '#my/labs/subjects', EVERY, { pub: '#labs/subjects', line: 'Physics, chemistry, biology and maths', match: r => isSubject(r) || r === 'labs/subjects' }),
      i('grade', 'By grade', 'list', '#labs/grade', EVERY, { pub: '#labs/grade', line: 'Labs that fit your grade' }),
      i('code', 'Code playground', 'code', '#code', EVERY, { pub: '#code', line: 'Python, JavaScript, web pages and SQL', match: r => r === 'code' || r.startsWith('code/') }),
      i('studios', 'Project studios', 'cube', '#my/labs/studios', EVERY, { line: 'Circuits, models and maths you can save', match: r => isStudio(r) }),
      i('ai', 'AI studio', 'spark', '#ai', LEARN, { line: 'Ideas, practice and explanations' }),
      i('overview', 'Overview', 'grid', '#my/labs', EVERY, { side: true }), i('library', 'Simulation library', 'book', '#library', EVERY, { side: true })]),
    g('My labs', [i('mylabs', 'My progress', 'chart', '#my/labs/mylabs', [...LEARNER, 'tutor', 'parent'], { line: 'Labs you started and finished' }), i('reports', 'My lab reports', 'file', '#reports', LEARNER, { line: 'Write up what you found', match: r => r.startsWith('report-') })], { roles: [...LEARNER, 'tutor', 'parent'] }),
    g('My projects', [i('portfolio', 'My portfolio', 'user', '#profile', LEARN, { side: true, match: r => r === 'profile' }),
      i('projects', 'My projects', 'folder', '#my/labs/projects', EVERY, { side: true, match: r => r.startsWith('project-') || r === 'my/labs/allprojects' }), i('create', 'Start a project', 'plus', '#my/labs/create', EVERY, { side: true }),
      i('templates', 'Templates', 'bookmark', '#my/labs/templates', EVERY, { side: true }), i('drafts', 'Drafts', 'pen', '#my/labs/drafts', EVERY, { side: true }), i('published', 'Published', 'check', '#my/labs/published', EVERY, { side: true })], { roles: EVERY }),
    g('Teach', [i('teach', 'Assign a lab', 'users', '#my/labs/teach', STAFF, { line: 'Give a lab to a class' }), i('results', 'Class results', 'chart', '#my/labs/results', STAFF, { line: 'Who finished what', layout: 'wide' }),
      ], { roles: STAFF })] },
  // ---------- Learn ----------
  academy: { app: 'academy', head: ['Learn', 'Courses, lectures, assignments and exams.'], signup: ['Join a class', '#signup-student'], groups: [
    g('', [i('courses', 'Courses', 'book', '#learn', LEARN, { pub: '#learn', line: 'Lessons with labs and quizzes', match: r => /^(course|lesson|assignment)-/.test(r) }),
      i('lectures', 'Lectures this week', 'megaphone', '#lectures', LEARN, { line: 'What is on, day by day', match: r => r.startsWith('lectures') }),
      i('exams', 'Exams', 'edit', '#exams', LEARN, { line: 'Practise and get your marks', match: r => /^(exam|results|edit)-/.test(r) }),
      i('books', 'Books and exams', 'bookmark', '#books', LEARN, { pub: '#books', line: 'Textbooks, national exam information, free guides', match: r => r.startsWith('books') }),
      i('overview', 'Overview', 'grid', '#my/academy', LEARN, { side: true })]),
    g('My work', [i('assignments', 'Assignments', 'file', '#my/academy/assignments', STUDENT, { line: 'Everything your teachers set', match: r => r.startsWith('assignment-') }),
      i('grades', 'Marks', 'chart', '#my/academy/grades', STUDENT, { line: 'Your marks and feedback' }), i('certificates', 'Certificates', 'award', '#certificates', STUDENT, { line: 'What you have earned' }),
      i('classes', 'My classes', 'users', '#classes', STUDENT, { line: 'Join with a code', match: r => r.startsWith('class-') }),
      i('calendar', 'Calendar', 'calendar', '#my/academy/calendar', STUDENT, { side: true }), i('feedback', 'Feedback', 'message', '#my/academy/feedback', STUDENT, { side: true })], { roles: STUDENT }),
    g('Teach', [i('classes', 'My classes', 'users', '#classes', STAFF, { line: 'Students, codes and class posts', match: r => r.startsWith('class-') }), i('newcourse', 'New course', 'plus', '#course-edit-new', STAFF, { line: 'Weeks of lectures, slides and quizzes', match: r => r.startsWith('course-edit') }),
      i('marking', 'Marking', 'check', '#my/academy/marking', STAFF, { line: 'Work waiting for you', layout: 'wide' }), i('gradebook', 'Gradebook', 'chart', '#my/academy/gradebook', STAFF, { line: 'Every mark in one table', layout: 'wide' }),
      i('students', 'Students', 'user', '#students', STAFF, { side: true, match: r => r.startsWith('student-') }), i('calendar', 'Calendar', 'calendar', '#my/academy/calendar', STAFF, { side: true }),
      i('questions', 'Question bank', 'list', '#my/academy/questions', STAFF, { side: true }), i('reports', 'Reports', 'layers', '#my/academy/reports', STAFF, { side: true, layout: 'wide' })], { roles: STAFF })] },
  // ---------- Tutors ----------
  tutors: { app: 'tutors', head: ['Tutors', 'Checked tutors and tutor courses.'], signup: ['Teach here', '#tutors/teach'], groups: [
    g('', [i('overview', 'Find a tutor', 'tutors', '#my/tutors', [...FAMILY, ...VIEWER], { pub: '#tutors', line: 'Checked tutors, online or at home', match: r => r.startsWith('tutor/') }),
      i('find', 'Find a tutor', 'tutors', '#tutors', TUTOR, { line: 'See the tutors families see', match: r => r.startsWith('tutor/') }),
      i('courses2', 'Tutor courses', 'layers', '#tutors/courses', EVERY, { pub: '#tutors/courses', line: 'Weekly lectures with a tutor', match: r => r === 'tutors/courses' || r.startsWith('tutor-course/') }),
      i('how', 'How it works', 'compass', '#tutors/how', EVERY, { pub: '#tutors/how', line: 'Find, ask, agree, review', match: r => r === 'tutors/how' }),
      i('safety', 'Safety', 'shield', '#my/tutors/safety', [...FAMILY, ...VIEWER, ...TUTOR], { side: true })]),
    g('My tutoring', [i('mine', 'Requests', 'inbox', '#my/tutors/mine', FAMILY, { line: 'Sessions you asked for, and messages' }), i('places', 'My courses', 'book', '#my/tutors/places', FAMILY, { line: 'Your places in tutor courses', match: r => /^(course|lesson|assignment)-/.test(r) }),
      i('payments', 'Payments', 'wallet', '#my/tutors/payments', FAMILY, { line: 'What you paid, and receipts' })], { roles: FAMILY }),
    g('Tutor', [i('profile', 'My profile', 'user', '#my/tutors/profile', TUTOR, { line: 'What families see' }), i('courses', 'My courses', 'book', '#my/tutors/courses', TUTOR, { line: 'Build and run your courses', match: r => /^(course|lesson|assignment)-/.test(r) || r.startsWith('my/tutors/make') }),
      i('lectures', 'Live classes', 'live', '#lectures', TUTOR, { line: 'Your timetable and live rooms', match: r => r.startsWith('lectures') }), i('requests', 'Students', 'users', '#my/tutors/requests', TUTOR, { line: 'Requests and the people you teach' }), i('messages', 'Messages', 'message', '#my/tutors/messages', TUTOR, { line: 'Write to the families you teach' }),
      i('payments', 'Earnings', 'wallet', '#my/tutors/payments', TUTOR, { line: 'Payments to confirm and received' }),
      i('overview', 'Overview', 'grid', '#my/tutors', TUTOR, { side: true }), i('reviews', 'Reviews', 'star', '#my/tutors/reviews', TUTOR, { side: true }),
      i('studio', 'My studio', 'video', '#my/tutors/studio', TUTOR, { side: true, line: 'Record lessons, add videos and files' }),
      i('page', 'My public page', 'globe', '#my/tutors/page', TUTOR, { side: true, match: r => !!STEM.state.user && r === 'tutor/' + STEM.state.user.username })], { roles: TUTOR })] },
  // ---------- Compete ----------
  challenges: { app: 'challenges', head: ['Compete', 'Quizzes and hackathons in any subject.'], signup: ['Join a competition', '#signup'], groups: [
    g('', [i('competitions', 'Open now', 'trophy', '#competitions', EVERY, { pub: '#competitions', line: 'Join one today', match: r => r === 'competitions' || /^competition\//.test(r) }),
      i('code', 'Code problems', 'pen', '#competitions/code', EVERY, { pub: '#competitions/code', line: 'Practise in Python or JavaScript', match: r => r.startsWith('competitions/code') }),
      i('soon', 'Coming soon', 'calendar', '#competitions/soon', EVERY, { pub: '#competitions/soon', line: 'Get ready', match: r => r === 'competitions/soon' }),
      i('winners', 'Results and winners', 'star', '#competitions/past', EVERY, { pub: '#competitions/past', line: 'Who won, and how', match: r => r === 'competitions/past' }),
      i('sponsor', 'Sponsor one', 'wallet', '#my/challenges/sponsor', ['teacher', 'admin', 'educator', 'parent', 'tutor'], { pub: '#sponsor', line: 'Pay for prizes, see what they did', match: r => r === 'sponsor' || r === 'my/challenges/sponsor' }),
      i('overview', 'Class challenges', 'compass', '#my/challenges', LEARN, { side: true })]),
    g('My entries', [i('entries', 'My competitions', 'inbox', '#my/challenges/entries', EVERY, { line: 'The ones you joined' }), i('team', 'My team', 'users', '#my/challenges/entries/team', ['student', 'pending', 'parent', 'tutor'], { line: 'Your team and its members' }),
      i('certificates', 'Certificates', 'award', '#certificates', ['teacher', 'admin', 'educator', 'parent', 'tutor', 'pending'], { line: 'What you have earned' }),
      i('available', 'Available', 'compass', '#my/challenges/available', STUDENT, { side: true }), i('active', 'In progress', 'clock', '#my/challenges/active', STUDENT, { side: true }),
      i('submissions', 'My submissions', 'check', '#my/challenges/submissions', STUDENT, { side: true }), i('results', 'Results', 'chart', '#my/challenges/results', STUDENT, { side: true }),
      i('leaderboards', 'Leaderboards', 'list', '#my/challenges/leaderboards', STUDENT, { side: true }), i('achievements', 'Badges', 'award', '#my/challenges/achievements', STUDENT, { side: true })]),
    g('Organize', [i('organize-new', 'Start a competition', 'plus', '#my/challenges/organize/start', [...SCHOOL, 'educator'], { when: canOrganize, line: 'From a template: quiz, lab or hackathon', match: r => r === 'my/challenges/organize/start' || r === 'my/challenges/organize/new' }),
      i('organize', 'Judging', 'check', '#my/challenges/organize/judging', [...SCHOOL, 'educator'], { when: canOrganize, line: 'Open the entries and mark them', match: r => r.startsWith('my/challenges/organize') && r !== 'my/challenges/organize/new' && r !== 'my/challenges/organize/start' && r !== 'my/challenges/organize/results' }),
      i('organize-results', 'Publish results', 'flag', '#my/challenges/organize/results', [...SCHOOL, 'educator'], { when: canOrganize, line: 'Close a competition and show the winners', match: r => r === 'my/challenges/organize/results' }),
      i('create', 'Set a challenge', 'plus', '#my/challenges/create', STAFF, { side: true }), i('review', 'Review submissions', 'check', '#my/challenges/review', STAFF, { side: true }), i('leaderboards', 'Leaderboards', 'list', '#my/challenges/leaderboards', STAFF, { side: true })], { roles: STAFF })] },
  // ---------- Schools ----------
  school: { app: 'school', head: ['Schools', 'A school’s own space on Supademy.'], signup: ['Bring your school', '#signup-school'], groups: [
    g('', [i('find', 'Find your school', 'pin', '#schools', EVERY, { pub: '#schools', sideWhen: () => !inSchool2(), line: 'Its website, notices and login', match: r => r === 'schools' || r.startsWith('s/') }), any('School login', 'key', '#login')]),
    g('My school', [i('overview', 'Portal', 'school', '#my/school', [...SCHOOL, 'student'], { line: 'Your school at a glance' }), i('calendar', 'Calendar', 'calendar', '#my/school/calendar', [...SCHOOL, 'student'], { line: 'Terms, exams and events' }),
      i('timetable', 'Timetable', 'clock', '#my/school/timetable', [...SCHOOL, 'student'], { when: () => role() === 'student' || !isSA(), line: 'Lessons, teachers and rooms', match: r => r.startsWith('my/school/timetable/'), layout: 'wide' }), i('timetable', 'Timetable', 'clock', '#my/school/timetable', SCHOOL, { when: isSA, side: true, match: r => r.startsWith('my/school/timetable/'), layout: 'wide' }),
      i('notices', 'Notices', 'megaphone', '#my/school/notices', [...SCHOOL, 'student'], { line: 'News from the school' }),
      i('attendance', 'Attendance', 'check', '#my/academy/attendance', [...SCHOOL, 'student'], { when: () => !isSA(), line: 'Who was there' }), i('attendance', 'Attendance', 'check', '#my/academy/attendance', SCHOOL, { when: isSA, side: true }),
      i('reportcards', 'Report cards', 'award', '#my/academy/reportcards', STUDENT, { line: 'Printed marks, each term' }), i('reportcards', 'Report cards', 'award', '#my/school/reportcards', SCHOOL, { when: () => !isSA(), line: 'Printed marks, each term', layout: 'wide' }),
      i('reportcards', 'Report cards', 'award', '#my/school/reportcards', SCHOOL, { when: isSA, side: true, layout: 'wide' }),
      i('reports', 'Marks and reports', 'inbox', '#my/school/reports', SCHOOL, { when: () => !isSA(), match: r => r.startsWith('my/school/reports/'), line: 'Hand in marks and check them', layout: 'wide' }),
      i('section', 'Section portal', 'grid', '#my/school/section', SCHOOL, { when: () => !isSA(), match: r => r.startsWith('my/school/section/'), line: 'Results of one section', layout: 'wide' }), i('section', 'Section portal', 'grid', '#my/school/section', SCHOOL, { when: isSA, side: true, match: r => r.startsWith('my/school/section/'), layout: 'wide' }), i('section', 'My section', 'layers', '#my/school/section', STUDENT, { side: true }),
      i('staff', 'Staff and offices', 'award', '#my/school/staff', SCHOOL, { when: () => !isSA(), side: true }), i('people', 'People', 'users', '#my/school/people', SCHOOL, { when: () => !isSA(), side: true }), i('classes', 'Classes', 'school', '#my/school/classes', SCHOOL, { when: () => !isSA(), side: true }),
      i('families', 'Families', 'user', '#my/school/families', SCHOOL, { when: () => !isSA(), side: true }),
      i('site', 'The school’s site', 'globe', '#my/school/public', STUDENT, { side: true })], { roles: [...SCHOOL, 'student'], when: inSchool2 }),
    g('Run the school', [i('office', 'Whole school', 'chart', '#my/school/office', SCHOOL, { when: isSA, match: r => r.startsWith('my/school/office/'), line: 'Attendance, marks and teachers', layout: 'wide' }), i('reports', 'Marks and reports', 'inbox', '#my/school/reports', SCHOOL, { when: isSA, match: r => r.startsWith('my/school/reports/'), line: 'What teachers handed in', layout: 'wide' }), i('staff', 'Staff and offices', 'award', '#my/school/staff', SCHOOL, { when: isSA, side: true }),
      i('people', 'People', 'users', '#my/school/people', SCHOOL, { when: isSA, line: 'Teachers, students and families' }), i('sections', 'Sections and terms', 'layers', '#my/school/sections', SCHOOL, { when: isSA, line: 'Classes by grade and term' }),
      i('site', 'School site', 'pen', '#my/school/site', SCHOOL, { when: isSA, line: 'Colours, logo and pages' }), i('settings', 'Settings', 'gear', '#my/school/settings', SCHOOL, { when: isSA, line: 'Name, address and rules' }),
      i('year', 'Academic year', 'calendar', '#my/school/year', SCHOOL, { when: isSA, side: true }), i('classes', 'Classes', 'school', '#my/school/classes', SCHOOL, { when: isSA, side: true }),
      i('families', 'Families', 'user', '#my/school/families', SCHOOL, { when: isSA, side: true }), i('join', 'How people join', 'key', '#my/school/join', SCHOOL, { when: isSA, side: true }),
      i('pages', 'Pages', 'file', '#my/school/pages', SCHOOL, { when: isSA, side: true }),
      i('public', 'Open the site', 'globe', '#my/school/public', SCHOOL, { side: true, match: r => !!STEM.state.mySchool && (r === 's/' + STEM.state.mySchool.slug || r.startsWith('s/' + STEM.state.mySchool.slug + '/')) }),
      i('activity', 'Activity log', 'list', '#my/school/activity', SCHOOL, { when: isSA, side: true })], { roles: SCHOOL, when: inSchool })] },
  // ---------- Schools, for a parent ----------
  family: { app: 'family', head: ['Schools', 'Your children at school.'], signup: ['Bring your school', '#signup-school'], groups: [
    g('', [i('find', 'Find your school', 'pin', '#schools', PARENT, { pub: '#schools', line: 'Its website, notices and login' })]),
    g('My children', [i('overview', 'My children', 'users', '#my/family', PARENT, { line: 'Marks and attendance', match: r => r.startsWith('my/family/child') }), i('link', 'Link a child', 'link', '#my/family/link', PARENT, { line: 'With the family code from the school' }),
      i('reportcards', 'Report cards', 'award', '#my/family/reportcards', PARENT, { line: 'Each term, for each child' })], { roles: PARENT })] }
};

/* ---------- the side menus are made from the same table ---------- */
const toApp = (items) => items.map(x => ({ key: x.key, label: x.label, icon: x.icon, href: x.href, roles: x.visitor ? [] : x.roles, ...(x.match ? { match: x.match } : {}), ...(x.sideWhen || x.when ? { when: x.sideWhen || x.when } : {}), ...(x.layout ? { layout: x.layout } : {}) }));
Object.values(NAV).forEach(p => { const app = A[p.app]; if (!app) return;
  app.groups = p.groups.map(gr => ({ ...(gr.title ? { title: gr.title } : {}), ...(gr.roles ? { roles: gr.roles } : {}), ...(gr.when ? { when: gr.when } : {}), items: toApp(gr.items) })); });
// Explore is now only the community: clubs, feed, events and stories
{ const c = A.community.groups; A.explore.groups = [{ items: [i('overview', 'Overview', 'compass', '#my/explore', EVERY)] }, ...c.map(gr => ({ ...gr, title: gr.title || undefined }))]; }
// Learn's pages for the school group live under #my/academy
A.academy.extra = [...new Set([...(A.academy.extra || []), 'attendance', 'reportcards', 'settings', 'school', 'teachers'])];
A.studio.extra = [...(A.studio.extra || []), 'results', 'allprojects'];
A.challenges.extra = [...new Set([...(A.challenges.extra || []), 'play', 'create', 'review', 'leaderboards', 'judge'])];
A.home.extra = [...(A.home.extra || []), 'products'];
A.family.extra = [...new Set([...(A.family.extra || []), 'child', 'reportcards'])];

/* ---------- the side menu shows a few links, the rest wait under "More" ----------
   For each product and role: the pages used every day, in the order they are used. A page not named here is one tap further. */
const MAIN = {
  studio: { student: ['overview', 'labs', 'studios', 'projects', 'mylabs', 'code'], staff: ['overview', 'labs', 'teach', 'results', 'studios', 'code'], other: ['overview', 'labs', 'studios', 'projects', 'mylabs', 'code'] },
  academy: { student: ['overview', 'classes', 'courses', 'assignments', 'exams', 'grades', 'books'], staff: ['overview', 'classes', 'courses', 'marking', 'gradebook', 'exams', 'students'] },
  tutors: { student: ['overview', 'courses2', 'mine', 'places', 'payments'], parent: ['overview', 'courses2', 'mine', 'places', 'payments'], tutor: ['overview', 'requests', 'lectures', 'messages', 'courses', 'payments', 'profile'] },
  challenges: { student: ['competitions', 'entries', 'overview', 'team', 'leaderboards', 'achievements'], staff: ['competitions', 'overview', 'organize-new', 'organize', 'create', 'review'], other: ['competitions', 'entries', 'team', 'winners'] },
  school: { student: ['overview', 'timetable', 'notices', 'calendar', 'attendance', 'reportcards'], staff: ['overview', 'reports', 'section', 'attendance', 'timetable', 'notices', 'reportcards'], lead: ['overview', 'office', 'reports', 'staff', 'people', 'sections', 'notices'] }
};
STEM.navMain = (app, r = role()) => { const m = MAIN[app]; if (!m) return null;
  return app === 'school' && isSA() && r !== 'student' ? m.lead : m[r] || (STAFF.includes(r) ? m.staff : r === 'pending' ? m.student : m.other) || null; };

/* ---------- the dropdown of the top bar ---------- */
const okFor = (x, r) => (!x.roles || x.roles.includes(r)) && (!x.when || x.when());
// groups for one product: for a visitor only what has a public address; for a person only what their role may open
STEM.nav = {
  spec: NAV,
  keyOf: id => ({ studio: 'studio', academy: 'academy', tutors: 'tutors', challenges: 'challenges', school: 'school', create: 'studio', explore: null }[id]),
  groups(id, u = STEM.state.user) {
    const key = id === 'school' && u && u.role === 'parent' ? 'family' : this.keyOf(id), p = NAV[key]; if (!p) return [];
    if (!u) return [{ title: '', items: p.groups[0].items.filter(x => x.pub && !x.side).map(x => ({ ...x, href: x.pub })) }].filter(gr => gr.items.length);
    return p.groups.filter(gr => okFor(gr, u.role)).map(gr => ({ title: gr.title || '', items: gr.items.filter(x => !x.side && !x.visitor && okFor(x, u.role)) })).filter(gr => gr.items.length);
  },
  signup: id => (NAV[STEM.nav.keyOf(id)] || {}).signup || null,
  head: id => (NAV[STEM.nav.keyOf(id)] || {}).head || null
};

/* ---------- pages behind the new labels that had no page of their own ---------- */
// Class results (Labs, for teachers): the class reports
P.studio = P.studio || {}; P.studio.results = (el, u, rest) => P.academy.reports(el, u, rest);
// Report cards (parents): one line per child, each opens the child's page where the cards are
P.family = P.family || {};
P.family.reportcards = async (el, u) => { const { D, ui } = { D: STEM.ds, ui: STEM.ui }, E = ui.E, ico = STEM.ico;
  el.innerHTML = D.head('Report cards', 'Choose a child to see their report cards.') + ui.skeleton('Loading…', 2);
  const fam = await D.safe(() => STEM.store.myFamily(), { children: [] });
  el.innerHTML = D.head('Report cards', 'Choose a child to see their report cards.') + (fam.children.length ? D.rows(fam.children.map(c => D.row({ href: '#my/family/child/' + c.id, icon: 'award', title: c.full_name || 'Child', sub: 'Open their report cards' })))
    : D.empty('No child is linked yet. Ask your child, or their school, for a family code.', `<a class="btn y sm" href="#my/family/link">${ico('link')} Link a child</a>`)); };
})();
