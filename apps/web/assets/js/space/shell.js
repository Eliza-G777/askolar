/* Supademy app shell: one layout for the six product dashboards (and "My Supademy" and Administration).
   - Logged-in pages show inside the shell: top bar with the product switcher, search, bell and account,
     a sidebar with the product's sections for this person's role, and breadcrumbs.
   - Public pages (home, product landing pages, a visitor's view of labs) keep the website layout.
   - Every existing route still works; it is simply shown inside the right product.
   The sidebar only decides what is easy to reach. Each page and the database still check the role themselves. */
(() => {
const ui = STEM.ui, { E } = ui;

/* ---------- Icons (24×24 strokes) ---------- */
const I = STEM.UI_ICONS = {
  home: 'M3 11l9-7 9 7M5 10v10h5v-6h4v6h5V10', grid: 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z',
  bell: 'M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0', user: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21a8 8 0 0 1 16 0',
  gear: 'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 0 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 0 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 0 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 0 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z',
  compass: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM15.5 8.5l-2 5-5 2 2-5z', layers: 'M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5',
  flask: 'M9 3h6M10 3v6L4.5 18.5A1.6 1.6 0 0 0 6 21h12a1.6 1.6 0 0 0 1.5-2.5L14 9V3M7.5 15h9', file: 'M14 3H6v18h12V7zM14 3v4h4M9 12h6M9 16h6',
  cube: 'M12 3l8 4.5v9L12 21l-8-4.5v-9zM12 12l8-4.5M12 12v9M12 12L4 7.5', award: 'M12 15a6 6 0 1 0 0-12 6 6 0 0 0 0 12zM8.5 14L7 21l5-3 5 3-1.5-7',
  code: 'M8 8l-4 4 4 4M16 8l4 4-4 4M14 5l-4 14', book: 'M4 5a2 2 0 0 1 2-2h13v15H6a2 2 0 0 0-2 2zM4 20a2 2 0 0 0 2 2h13v-4',
  spark: 'M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5L18 18M6 18l2.5-2.5M15.5 8.5L18 6', search: 'M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4',
  users: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM17 11a2.5 2.5 0 1 0 0-5M3 20a6 6 0 0 1 12 0M15.5 14.2A5 5 0 0 1 21 19', calendar: 'M4 6h16v15H4zM4 10h16M8 3v4M16 3v4',
  message: 'M4 5h16v11H8l-4 4z', clock: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2', check: 'M5 12l5 5L20 7',
  edit: 'M4 20h4L19 9l-4-4L4 16zM14 6l4 4', chart: 'M4 20V10M10 20V4M16 20v-7M22 20H2', folder: 'M3 6h6l2 2h10v11H3z',
  plus: 'M12 5v14M5 12h14', trophy: 'M8 4h8v5a4 4 0 0 1-8 0V4zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8 21h8M9.5 17h5',
  list: 'M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01', flag: 'M5 21V4h11l-1 4 1 4H5', shield: 'M12 3l8 3v6c0 4.5-3.4 8.5-8 9-4.6-.5-8-4.5-8-9V6z',
  video: 'M3 7h11a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H3zM16 11l5-3v8l-5-3', upload: 'M12 16V4M7 9l5-5 5 5M4 18v2h16v-2', minus: 'M5 12h14',
  school: 'M3 9l9-5 9 5-9 5-9-5zM7 11v5c0 1.5 2.2 3 5 3s5-1.5 5-3v-5', bookmark: 'M6 3h12v18l-6-4-6 4z', megaphone: 'M3 11v2l13 5V6zM16 9a3 3 0 0 1 0 6M6 14l1 5h3l-1-4',
  inbox: 'M3 13l3-8h12l3 8v6H3zM3 13h5l1 3h6l1-3h5', star: 'M12 3l2.8 5.8 6.2.9-4.5 4.4 1 6.2-5.5-2.9-5.5 2.9 1-6.2L3 9.7l6.2-.9z',
  pen: 'M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z', key: 'M15 7a4 4 0 1 1-3.9 5H8v3H5v-3H3V9h8.1A4 4 0 0 1 15 7z', out: 'M10 17l5-5-5-5M15 12H3M14 4h6v16h-6',
  heart: 'M12 20.5S3.5 15.3 3.5 9.3A4.6 4.6 0 0 1 12 6.8a4.6 4.6 0 0 1 8.5 2.5c0 6-8.5 11.2-8.5 11.2z', sound: 'M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11', mute: 'M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM16 9.5l5 5M21 9.5l-5 5', warn: 'M12 4L2.8 19.5h18.4zM12 10v4.5M12 17v.1', full: 'M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5',
  menu: 'M4 7h16M4 12h16M4 17h16', sidebar: 'M4 4h16v16H4zM9.5 4v16M6 8h1.5M6 11h1.5', chev: 'M9 6l6 6-6 6', switch: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z', arrow: 'M5 12h14M13 6l6 6-6 6', dot: 'M12 12h.01',
  globe: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3 12h18M12 3c2.5 2.7 3.8 5.7 3.8 9s-1.3 6.3-3.8 9c-2.5-2.7-3.8-5.7-3.8-9S9.5 5.7 12 3z', eye: 'M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z', trash: 'M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3', up: 'M12 19V5M5 12l7-7 7 7', down: 'M12 5v14M5 12l7 7 7-7', link: 'M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1', image: 'M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4M15 9.5a1.5 1.5 0 1 0 0-.01', copy: 'M8 8h12v12H8zM4 16V4h12', mail: 'M3 6h18v12H3zM3 6l9 7 9-7', phone: 'M5 4h4l2 5-3 2a11 11 0 0 0 5 5l2-3 5 2v4a2 2 0 0 1-2 2A17 17 0 0 1 3 6a2 2 0 0 1 2-2', pin: 'M12 21s-7-6.2-7-11a7 7 0 1 1 14 0c0 4.8-7 11-7 11zM12 12.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z'
};
Object.assign(I, STEM.PRODUCT_ICONS || {});
I.create = I.create || I.cube; I.explore = I.explore || I.compass; I.school = I.school || I.academy; I.learn = I.learn || I.academy;
const ico = STEM.ico = (n, cls = '') => `<svg class="ico i-${n} ${cls}" viewBox="0 0 24 24" aria-hidden="true"><path d="${I[n] || (STEM.logos && STEM.logos.ICONS[n]) || I.dot}"/></svg>`;

/* ---------- Which sections each dashboard has, by role ---------- */
// educator = an independent teacher: teaches like school staff, but only their own classes (the database enforces it)
const ALL = ['student', 'teacher', 'admin', 'pending', 'educator'], LEARN = ['student', 'teacher', 'admin', 'educator'], STAFF = ['teacher', 'admin', 'educator'],
  SCHOOL = ['teacher', 'admin'], STUDENT = ['student'], LEARNER = ['student', 'pending'], ADMIN = ['admin'],
  // tutors and parents use My Supademy, Labs and Tutors
  EVERY = [...ALL, 'tutor', 'parent'], TUTOR = ['tutor'], FAMILY = ['student', 'parent'], VIEWER = ['teacher', 'admin', 'educator', 'pending'], PARENT = ['parent'];
const it = (key, label, icon, href, roles = LEARN, x = {}) => ({ key, label, icon, href, roles, ...x });
const soon = (key, label, icon, phase, roles = ALL) => ({ key, label, icon, roles, soon: phase });
const isStudio = r => STEM.STUDIOS.some(x => x.id === r);
// "when" limits an app, group or item further than its roles: in a school, a school admin
const inSchool = () => !!STEM.state.mySchool, isSA = () => !!STEM.state.mySchool && !!STEM.state.mySchool.admin;
// students of a school (their account names a school), even before "My school" has loaded
const inSchool2 = () => !!STEM.state.mySchool || !!(STEM.state.user && STEM.state.user.school_id);
const isSubject = r => STEM.state.subjects.some(s => s.id === r), isLab = r => STEM.state.labs.some(l => l.id === r);
const APPS = STEM.APPS = {
  home: { name: 'Home', color: 'var(--brand)', icon: 'user', roles: EVERY, extra: ['space'], groups: [
    { items: [it('overview', 'Home', 'home', '#dashboard', EVERY), it('notifications', 'Notifications', 'bell', '#my/home/notifications', EVERY),
      it('profile', 'Portfolio', 'user', '#profile', LEARN, { match: r => r === 'profile' || (r.startsWith('u-') && !!STEM.state.user && r === 'u-' + STEM.state.user.username) }), it('achievements', 'Certificates', 'award', '#certificates', LEARNER), it('family', 'My family', 'users', '#my/home/family', STUDENT), it('settings', 'Account settings', 'gear', '#my/home/settings', EVERY)] }] },
  // Parents: their children's report cards, attendance and classes (linked with a family code), and tutoring
  family: { name: 'My family', color: 'var(--brand)', icon: 'users', roles: PARENT, extra: ['child', 'school'], groups: [
    { items: [it('overview', 'My children', 'users', '#my/family', PARENT, { match: r => r.startsWith('my/family/child') }), it('link', 'Link a child', 'link', '#my/family/link', PARENT)] },
    { title: 'More', items: [it('tutors', 'Find a tutor', 'tutors', '#my/tutors', PARENT), it('notifications', 'Notifications', 'bell', '#my/home/notifications', PARENT)] }] },
  // Labs: simulations, experiments, code and project studios (Studio was merged in; the menu comes from nav.js)
  studio: { roles: EVERY, extra: ['allprojects'], groups: [
    { items: [it('overview', 'Overview', 'grid', '#my/labs', EVERY)] },
    { title: 'Labs', items: [it('labs', 'Explore labs', 'compass', '#my/labs/labs', EVERY, { match: r => isLab(r) && !isStudio(r) }),
      it('subjects', 'Subjects', 'layers', '#my/labs/subjects', EVERY, { match: r => isSubject(r) }), it('mylabs', 'My labs', 'flask', '#my/labs/mylabs', [...LEARNER, 'tutor', 'parent']), it('reports', 'Lab reports', 'file', '#reports', LEARNER, { match: r => r.startsWith('report-') }),
      it('library', 'Simulation library', 'book', '#library', EVERY)] },
    { title: 'Teaching with labs', roles: STAFF, items: [it('teach', 'Assign a lab to a class', 'users', '#my/labs/teach', STAFF), it('challenge', 'Set a challenge', 'target', '#my/challenges/create', STAFF)] }] },
  // Tutors: tutors run their profile and requests; students and parents find a tutor; teachers can look
  tutors: { roles: EVERY, extra: ['make', 'recruit'], groups: [
    { title: 'My tutoring', roles: TUTOR, items: [it('overview', 'Overview', 'grid', '#my/tutors', TUTOR), it('profile', 'My tutor profile', 'user', '#my/tutors/profile', TUTOR),
      it('requests', 'Requests', 'inbox', '#my/tutors/requests', TUTOR), it('messages', 'Messages', 'message', '#my/tutors/messages', TUTOR), it('courses', 'My courses', 'book', '#my/tutors/courses', TUTOR, { match: r => /^(course|lesson|assignment)-/.test(r) || r.startsWith('my/tutors/make') }), it('lectures', 'My timetable', 'calendar', '#lectures', TUTOR, { match: r => r.startsWith('lectures') }), it('reviews', 'Reviews', 'star', '#my/tutors/reviews', TUTOR),
      it('page', 'My public page', 'globe', '#my/tutors/page', TUTOR, { match: r => !!STEM.state.user && r === 'tutor/' + STEM.state.user.username })] },
    { roles: FAMILY, items: [it('overview', 'Find a tutor', 'tutors', '#my/tutors', FAMILY, { match: r => r.startsWith('tutor/') }), it('places', 'Tutor courses', 'book', '#my/tutors/places', FAMILY, { match: r => r.startsWith('tutor-course/') }), it('mine', 'My requests', 'inbox', '#my/tutors/mine', FAMILY), it('payments', 'Payments', 'wallet', '#my/tutors/payments', FAMILY),
      it('safety', 'Safety', 'shield', '#my/tutors/safety', FAMILY)] },
    { roles: VIEWER, items: [it('overview', 'Find a tutor', 'tutors', '#my/tutors', VIEWER, { match: r => r.startsWith('tutor/') }), it('safety', 'Safety', 'shield', '#my/tutors/safety', VIEWER)] }] },
  academy: { roles: LEARN, extra: ['settings', 'school', 'teachers'], groups: [
    { title: 'My learning', roles: STUDENT, items: [it('overview', 'Overview', 'grid', '#my/academy', STUDENT), it('classes', 'Classes', 'users', '#classes', STUDENT, { match: r => r.startsWith('class-') }),
      it('courses', 'Courses', 'book', '#learn', STUDENT, { match: r => /^(course|lesson)-/.test(r) }), it('lectures', 'Lectures this week', 'megaphone', '#lectures', STUDENT, { match: r => r.startsWith('lectures') }), it('assignments', 'Assignments', 'file', '#my/academy/assignments', STUDENT, { match: r => r.startsWith('assignment-') }),
      it('exams', 'Exams', 'edit', '#exams', STUDENT, { match: r => /^(exam|results)-/.test(r) }), it('calendar', 'Calendar', 'calendar', '#my/academy/calendar', STUDENT)] },
    { title: 'My results', roles: STUDENT, items: [it('grades', 'Grades', 'chart', '#my/academy/grades', STUDENT), it('reportcards', 'Report cards', 'award', '#my/academy/reportcards', STUDENT, { when: inSchool2 }),
      it('attendance', 'Attendance', 'check', '#my/academy/attendance', STUDENT, { when: inSchool2 }), it('feedback', 'Feedback', 'message', '#my/academy/feedback', STUDENT)] },
    { title: 'Teaching', roles: STAFF, items: [it('overview', 'Overview', 'grid', '#my/academy', STAFF), it('classes', 'Classes', 'users', '#classes', STAFF, { match: r => r.startsWith('class-') }),
      it('students', 'Students', 'user', '#students', STAFF, { match: r => r.startsWith('student-') }), it('lectures', 'Lectures this week', 'megaphone', '#lectures', STAFF, { match: r => r.startsWith('lectures') }), it('calendar', 'Calendar', 'calendar', '#my/academy/calendar', STAFF)] },
    { title: 'Content', roles: STAFF, items: [it('courses', 'Courses and assignments', 'book', '#learn', STAFF, { match: r => /^(course|lesson|assignment)-/.test(r) }),
      it('exams', 'Exams', 'edit', '#exams', STAFF, { match: r => /^(exam|results|edit)-/.test(r) }), it('questions', 'Question bank', 'list', '#my/academy/questions', STAFF)] },
    { title: 'Marks and records', roles: STAFF, items: [it('marking', 'Marking', 'check', '#my/academy/marking', STAFF, { layout: 'wide' }), it('gradebook', 'Gradebook', 'chart', '#my/academy/gradebook', STAFF, { layout: 'wide' }),
      it('attendance', 'Attendance', 'clock', '#my/academy/attendance', SCHOOL, { when: inSchool, layout: 'wide' }), it('reports', 'Reports', 'layers', '#my/academy/reports', STAFF, { layout: 'wide' })] },
    { title: 'School', roles: SCHOOL, when: inSchool, items: [it('school', 'My school', 'school', '#my/school', SCHOOL), it('reportcards', 'Report cards', 'award', '#my/school/reportcards', SCHOOL),
      it('teachers', 'Teachers and students', 'users', '#my/school/people', SCHOOL)] }] },
  // A school's own space: its public site, pages, notices and people (school admins manage it; teachers see it)
  school: { name: 'My school', color: 'var(--brand)', icon: 'school', roles: [...SCHOOL, 'student'], when: inSchool, extra: ['news', 'clubs', 'public', 'office'], groups: [
    { items: [it('overview', 'Overview', 'grid', '#my/school', SCHOOL), it('overview', 'Home', 'home', '#my/school', STUDENT)] },
    { title: 'My school', roles: STUDENT, items: [it('timetable', 'Timetable', 'clock', '#my/school/timetable', STUDENT), it('calendar', 'School calendar', 'calendar', '#my/school/calendar', STUDENT), it('notices', 'Notices', 'megaphone', '#my/school/notices', STUDENT),
      it('site', 'The school\'s site', 'globe', '#my/school/public', STUDENT)] },
    { title: 'My school work', roles: STUDENT, items: [it('lectures', 'Lectures this week', 'megaphone', '#lectures', STUDENT), it('classes', 'Classes', 'users', '#classes', STUDENT), it('grades', 'Grades', 'chart', '#my/academy/grades', STUDENT),
      it('reportcards', 'Report cards', 'award', '#my/academy/reportcards', STUDENT), it('attendance', 'Attendance', 'check', '#my/academy/attendance', STUDENT), it('section', 'My section', 'layers', '#my/school/section', STUDENT)] },
    { title: 'Academics', roles: SCHOOL, items: [it('year', 'Academic year', 'calendar', '#my/school/year', SCHOOL), it('office', 'Whole school', 'chart', '#my/school/office', SCHOOL, { when: isSA, layout: 'wide', match: r => r.startsWith('my/school/office/') }), it('reports', 'Marks and reports', 'inbox', '#my/school/reports', SCHOOL, { layout: 'wide', match: r => r.startsWith('my/school/reports/') }), it('section', 'Section portal', 'grid', '#my/school/section', SCHOOL, { layout: 'wide', match: r => r.startsWith('my/school/section/') }), it('sections', 'Sections', 'layers', '#my/school/sections', SCHOOL),
      it('classes', 'Classes', 'school', '#my/school/classes', SCHOOL), it('timetable', 'Timetable', 'clock', '#my/school/timetable', SCHOOL, { layout: 'wide', match: r => r.startsWith('my/school/timetable/') }), it('calendar', 'School calendar', 'flag', '#my/school/calendar', SCHOOL), it('reportcards', 'Report cards', 'award', '#my/school/reportcards', SCHOOL, { layout: 'wide' })] },
    { title: 'People', roles: SCHOOL, items: [it('staff', 'Staff and offices', 'award', '#my/school/staff', SCHOOL), it('people', 'Teachers and students', 'users', '#my/school/people', SCHOOL), it('families', 'Families', 'user', '#my/school/families', SCHOOL),
      it('join', 'How people join', 'key', '#my/school/join', SCHOOL, { when: isSA })] },
    { title: 'School site', roles: SCHOOL, items: [it('site', 'Customize the site', 'pen', '#my/school/site', SCHOOL, { when: isSA }), it('pages', 'Pages', 'file', '#my/school/pages', SCHOOL, { when: isSA }),
      it('notices', 'Notices', 'megaphone', '#my/school/notices', SCHOOL), it('public', 'Open the site', 'globe', '#my/school/public', SCHOOL, { match: r => !!STEM.state.mySchool && (r === 's/' + STEM.state.mySchool.slug || r.startsWith('s/' + STEM.state.mySchool.slug + '/')) })] },
    { title: 'Settings', roles: SCHOOL, when: isSA, items: [it('settings', 'School settings', 'gear', '#my/school/settings', SCHOOL), it('activity', 'Activity log', 'list', '#my/school/activity', SCHOOL)] }] },
  // Challenges: class challenges (students and teachers) and competitions (anyone with an account, any subject)
  challenges: { roles: EVERY, extra: ['play'], groups: [
    { items: [it('overview', 'Overview', 'grid', '#my/challenges', LEARN)] },
    { title: 'Competitions', items: [it('competitions', 'All competitions', 'trophy', '#my/challenges/competitions', EVERY, { match: r => /^competition\//.test(r) || r === 'competitions' }),
      it('entries', 'My entries', 'inbox', '#my/challenges/entries', EVERY), it('organize', 'Organize', 'flag', '#my/challenges/organize', [...SCHOOL, 'educator'], { when: () => role() === 'admin' || inSchool() }),
      it('sponsor', 'Sponsor one', 'wallet', '#my/challenges/sponsor', ['teacher', 'admin', 'educator', 'parent', 'tutor'], { match: r => r === 'sponsor' })] },
    { title: 'Class challenges', roles: STUDENT, items: [it('available', 'Available', 'compass', '#my/challenges/available', STUDENT), it('active', 'In progress', 'clock', '#my/challenges/active', STUDENT),
      it('submissions', 'My submissions', 'check', '#my/challenges/submissions', STUDENT), it('results', 'Results', 'chart', '#my/challenges/results', STUDENT), it('leaderboards', 'Leaderboards', 'list', '#my/challenges/leaderboards', STUDENT),
      it('achievements', 'Badges', 'award', '#my/challenges/achievements', STUDENT)] },
    { title: 'Class challenges', roles: STAFF, items: [it('create', 'Set a challenge', 'plus', '#my/challenges/create', STAFF), it('review', 'Review submissions', 'check', '#my/challenges/review', STAFF), it('leaderboards', 'Leaderboards', 'list', '#my/challenges/leaderboards', STAFF)] }] },
  community: { roles: ALL, groups: [
    { items: [it('feed', 'Feed', 'list', '#my/community', ALL), it('clubs', 'Clubs', 'users', '#my/community/clubs', ALL), it('events', 'Events', 'calendar', '#my/community/events', ALL),
      it('stories', 'Stories (blog)', 'book', '#blog', ALL, { match: r => /^(post|blog)-/.test(r) }),
      it('mine', 'My posts', 'pen', '#my/community/mine', ALL, { match: r => r === 'write' || r.startsWith('write-') }), it('notifications', 'Notifications', 'bell', '#my/community/notifications', ALL)] },
    { title: 'Moderation', roles: SCHOOL, items: [it('moderation', 'Reports to review', 'shield', '#my/community/moderation', SCHOOL), it('notices', 'Notices', 'megaphone', '#my/community/notices', SCHOOL)] }] },
  explore: { roles: EVERY, groups: [] },
  admin: { name: 'Administration', color: 'var(--brand)', icon: 'shield', roles: ADMIN, groups: [
    { items: [it('overview', 'Overview', 'grid', '#my/admin', ADMIN)] },
    { title: 'People', items: [it('users', 'Users', 'users', '#my/admin/users', ADMIN, { layout: 'wide' }), it('schools', 'Schools', 'school', '#my/admin/schools', ADMIN), it('tutors', 'Tutors', 'tutors', '#my/admin/tutors', ADMIN)] },
    { title: 'Learning content', items: [it('courses', 'Courses', 'book', '#learn', ADMIN, { match: r => /^(course|lesson|assignment)-/.test(r) }), it('competitions', 'Competitions', 'trophy', '#my/challenges/competitions', ADMIN, { match: r => /^competition\//.test(r) || r === 'competitions' }), it('classes', 'Classes', 'users', '#classes', ADMIN, { match: r => r.startsWith('class-') }),
      it('labs', 'Labs', 'flask', '#my/admin/labs', ADMIN), it('subjects', 'Subjects', 'layers', '#my/admin/subjects', ADMIN), it('ai', 'AI tutor', 'spark', '#my/admin/ai', ADMIN)] },
    { title: 'Communication', items: [it('news', 'Notices', 'megaphone', '#my/admin/news', ADMIN), it('about', 'About Supademy and team', 'users', '#my/admin/about', ADMIN)] },
    { title: 'Safety', items: [it('moderation', 'Moderation', 'shield', '#my/admin/reports', ADMIN), it('audit', 'Audit log', 'list', '#my/admin/audit', ADMIN, { layout: 'wide' })] },
    { title: 'Settings', items: [it('products', 'Products', 'switch', '#my/admin/products', ADMIN), it('payments', 'Payments', 'wallet', '#my/admin/payments', ADMIN), it('brand', 'Site and branding', 'gear', '#my/admin/brand', ADMIN), it('setup', 'Setup check', 'check', '#setup', ADMIN)] }] }
};
// Explore = four parts with their own short menus: Competitions, Tutors, Clubs and Community
APPS.explore.groups = [
  { items: [it('overview', 'Overview', 'compass', '#my/explore', EVERY)] },
  ...APPS.challenges.groups.filter(g => g.title).map(g => ({ ...g, title: g.title === 'Competitions' ? 'Competitions' : g.title })),
  ...APPS.tutors.groups.map(g => ({ ...g, title: 'Tutors', items: g.items.map(i => i.key === 'overview' ? { ...i, label: i.label === 'Overview' ? 'My tutoring' : i.label } : i) })),
  ...APPS.community.groups.map(g => ({ ...g, title: g.title || 'Clubs and community' }))
];
APPS.challenges.groups[0].items[0].label = 'Class challenges';
Object.entries(APPS).forEach(([id, a]) => { const p = (STEM.PRODUCTS || []).find(x => x.id === id); a.id = id; if (p) { a.name = a.name || p.name; a.color = a.color || p.color; a.icon = a.icon || ({ create: 'cube', explore: 'compass', school: 'school' }[id] || id); } });

const role = () => (STEM.state.user || {}).role;
const allowed = (x, r = role()) => (!x.roles || x.roles.includes(r)) && (!x.when || x.when());
const groupsFor = (app, r = role()) => app.groups.filter(g => allowed(g, r)).map(g => ({ ...g, items: g.items.filter(i => allowed(i, r)) })).filter(g => g.items.length);
STEM.shell = { APPS, groupsFor, allowed };
// "My school" takes the school's name and colour
STEM.shell.applySchool = () => { const sc = STEM.state.mySchool; if (STEM.look) STEM.look.apply(); APPS.school.name = sc ? sc.name : 'My school'; APPS.school.color = sc && /^#[0-9a-f]{6}$/i.test(sc.color || '') ? sc.color : '#3f51a0'; };
// The products this person can open in the switcher (switched-off products are left out; preview ones show "soon")
// The phone tab bar: the product itself, two of its main sections, Search and Menu (the same layout in every product)
const TABS = { home: ['overview', 'notifications', 'settings'], studio: ['labs', 'projects', 'teach', 'mylabs'], tutors: ['requests', 'courses', 'mine', 'places'],
  academy: ['classes', 'marking', 'exams', 'assignments'], challenges: ['competitions', 'available', 'entries', 'create'], community: ['clubs', 'events', 'mine'],
  school: ['people', 'calendar', 'news'], admin: ['users', 'schools', 'moderation'], family: ['link', 'tutors'] };
const SHORT = { overview: 'Home', notifications: 'Alerts', settings: 'Settings', labs: 'Explore', projects: 'Projects', teach: 'Teach', mylabs: 'My labs', requests: 'Requests', courses: 'Courses', places: 'Courses', profile: 'Profile',
  mine: 'Requests', safety: 'Safety', classes: 'Classes', marking: 'Marking', exams: 'Exams', assignments: 'Work', available: 'Open', create: 'Set one', competitions: 'Compete', entries: 'Entries', organize: 'Organize', review: 'Review', leaderboards: 'Ranks',
  clubs: 'Clubs', stories: 'Stories', people: 'People', news: 'Notices', users: 'Users', schools: 'Schools', tutors: 'Tutors', feed: 'Feed', calendar: 'Calendar', link: 'Link', moderation: 'Safety', gradebook: 'Grades', attendance: 'Attend.' };
STEM.shell.tabsFor = app => {
  const items = groupsFor(app).flatMap(g => g.items).filter(i => !i.soon && i.href);
  const first = items[0] && { ...items[0], short: app.id === 'home' ? 'Home' : (STEM.PRODUCTS.find(p => p.id === app.id) || {}).short || ({ school: 'School', family: 'Family', admin: 'Admin' }[app.id] || app.name), icon: app.id === 'home' ? 'home' : app.icon };
  const rest = items.slice(1), pick = [];
  (TABS[app.id] || []).forEach(k => { const i = rest.find(x => x.key === k); if (i && pick.length < 2 && !pick.includes(i)) pick.push(i); });
  rest.forEach(i => { if (pick.length < 2 && !pick.includes(i)) pick.push(i); });
  return [first, ...pick].filter(Boolean).map(i => ({ ...i, short: i.short || SHORT[i.key] || i.label }));
};
// The products this person can open; "mine" are the ones they chose (Account settings → My products), the rest are "more"
const ORDER = ['studio', 'academy', 'tutors', 'challenges', 'school', 'explore'];
// "School" is the school's own space for its people, and the family space for parents
const appOf = (id, r = role()) => id === 'school' ? (r === 'parent' ? APPS.family : APPS.school) : APPS[id];
const appsFor = (r = role()) => ORDER.filter(id => STEM.products.state(id) !== 'off').map(id => appOf(id, r)).filter(a => a && allowed(a, r));
const chosen = () => STEM.interestsOf ? STEM.interestsOf() : ORDER;
const pid = a => a.id === 'family' ? 'school' : a.id;
const myApps = () => appsFor().filter(a => chosen().includes(pid(a)));
const moreApps = () => appsFor().filter(a => !chosen().includes(pid(a)));
STEM.shell.appOf = appOf;
// the Supademy team's administration lives in the switcher, not the top bar
const adminApps = () => { const u = STEM.state.user, out = []; if (!u) return out;
  if (u.role === 'admin') out.push({ id: 'admin', href: '#my/admin', icon: 'shield', name: 'Supademy administration', line: 'Every school, user and product', color: APPS.admin.color });
  return out; };
STEM.shell.myApps = myApps; STEM.shell.moreApps = moreApps; STEM.shell.adminApps = adminApps;

/* ---------- Which product and section a route belongs to ---------- */
const OWNER = [
  ['tutors', r => role() === 'tutor' && /^(lectures|course-|lesson-|assignment-)/.test(r)],   // a tutor teaches from Tutors, not from Learn
  ['home', r => r === 'dashboard' || r.startsWith('my/home')],
  ['explore', r => r.startsWith('my/explore')],
  ['admin', r => r === 'admin' || r === 'setup' || r.startsWith('my/admin')],
  ['school', r => r.startsWith('my/school')],
  ['family', r => r.startsWith('my/family')],
  ['studio', r => r.startsWith('my/studio') || r.startsWith('my/projects') || r.startsWith('project-') || r === 'code' || r.startsWith('code/') || r === 'ai' || isStudio(r)],
  ['home', r => r === 'profile' || r === 'certificates' || (r.startsWith('u-') && !!STEM.state.user && r === 'u-' + STEM.state.user.username)],
  ['studio', r => r.startsWith('my/labs') || r === 'library' || r.startsWith('labs/') || r === 'reports' || r.startsWith('report-') || isSubject(r) || isLab(r)],
  // attendance and report cards are listed in Schools, so they open there
  ['school', r => /^my\/academy\/(attendance|reportcards)$/.test(r) && !!STEM.state.mySchool && ['student', 'teacher', 'admin'].includes(role())],
  ['academy', r => r.startsWith('books') || r.startsWith('my/academy') || r === 'classes' || r === 'learn' || r.startsWith('lectures') || r === 'exams' || r === 'students' || /^(class|course|lesson|assignment|exam|results|edit|student)-/.test(r)],
  ['challenges', r => r.startsWith('my/challenges') || r === 'sponsor' || r === 'competitions' || r.startsWith('competitions/') || r.startsWith('competition/')],
  ['explore', r => r.startsWith('my/community') || r === 'blog' || r === 'write' || /^(post|blog|write)-/.test(r)],
  ['tutors', r => r.startsWith('my/tutors') || r.startsWith('tutor/') || r.startsWith('tutor-course/') || r.startsWith('tutors/')]
];
STEM.shell.context = (r, u = STEM.state.user) => {
  if (!u) return null;
  const hit = OWNER.find(([, f]) => { try { return f(r); } catch (e) { return false; } });
  if (!hit) return null;
  const app = APPS[hit[0]]; if (!allowed(app, u.role) && hit[0] !== 'home') return null;
  const items = groupsFor(app, u.role).flatMap(g => g.items);
  const sec = items.find(i => i.href === '#' + r) || items.find(i => i.match && i.match(r)) || (r.startsWith('my/') ? items.find(i => i.href && r.startsWith(i.href.slice(1) + '/')) : null);
  return { app, section: sec || null, route: r };
};

/* ---------- Layout pieces ---------- */
let current = null, lastApp = null;
try { lastApp = localStorage.getItem('branaLastApp'); } catch (e) {}
const side = () => document.getElementById('appSide');
const sideHTML = ctx => {
  const { app } = ctx, groups = groupsFor(app);
  const link = i => i.soon
    ? `<span class="sitem soon" aria-disabled="true" title="Arrives in Phase ${i.soon}">${ico(i.icon)}<span>${E(i.label)}</span><small>Soon</small></span>`
    : `<a class="sitem${ctx.section && ctx.section.key === i.key ? ' on' : ''}" href="${E(i.href)}" ${ctx.section && ctx.section.key === i.key ? 'aria-current="page"' : ''}>${ico(i.icon)}<span>${E(i.label)}</span></a>`;
  // the everyday pages first; every other page of the product is under "More" (nav.js, STEM.navMain)
  const keys = STEM.navMain ? STEM.navMain(app.id) : null, flat = groups.flatMap(g => g.items), pick = keys ? keys.map(k => flat.find(i => i.key === k)).filter(Boolean) : [], rest = flat.filter(i => !pick.includes(i));
  const shown = pick.length ? [{ items: rest.length > 2 ? pick : [...pick, ...rest] }, ...(rest.length > 2 ? [{ title: 'More', items: rest }] : [])] : groups;
  const go = appsFor().filter(a => a.id !== app.id).concat(role() === 'admin' && app.id !== 'admin' ? [APPS.admin] : []);
  return `<div class="sidehead" style="--pc:${app.color}"><span class="sidelogo">${ico(app.icon)}</span><div><b>${E(app.name)}</b><small>${E(STEM.products.state(app.id) === 'preview' ? 'Coming soon' : roleName())}</small></div></div>
    <nav class="sidenav" aria-label="${E(app.name)}">${shown.map(g => { if (!g.title) return g.items.map(link).join('');
      // each category opens and closes; the one with the page you are on is always open
      const here = !!ctx.section && g.items.some(i => i.key === ctx.section.key && i.href === ctx.section.href), open = here || sideOpen(app.id, g.title, g.title !== 'More' && shown.filter(x => x.title).length <= 2);
      return `<div class="sgrp${open ? ' open' : ''}" data-g="${E(g.title)}"><button type="button" class="sgroup" aria-expanded="${open}">${E(g.title)}${ico('chev', 'schev')}</button><div class="sgitems"${open ? '' : ' hidden'}>${g.items.map(link).join('')}</div></div>`; }).join('')}</nav>
    <div class="sidego"><p class="ptitle">My products</p>${go.map(a => `<a class="sitem" href="#my/${STEM.productPath(a.id)}">${ico(a.icon)}<span>${E(a.name)}</span></a>`).join('')}</div>
    <div class="sidefoot">${app.id === 'home' ? '' : `<a class="sitem" href="#dashboard">${ico('home')}<span>Home</span></a>`}<a class="sitem" href="#home">${ico('arrow')}<span>Supademy website</span></a></div>`;
};
// which categories of the side menu are open (remembered in this browser)
const SIDEKEY = 'askolarSideOpen';
const sideState = () => { try { return JSON.parse(localStorage.getItem(SIDEKEY) || '{}'); } catch (e) { return {}; } };
const sideOpen = (app, title, dflt) => { const v = (sideState()[app] || {})[title]; return v === undefined ? dflt : !!v; };
const setSideOpen = (app, title, v) => { const st = sideState(); (st[app] = st[app] || {})[title] = v; try { localStorage.setItem(SIDEKEY, JSON.stringify(st)); } catch (e) {} };
document.addEventListener('click', e => { const b = e.target.closest('#appSide .sgroup'); if (!b || !current) return;
  const g = b.closest('.sgrp'), open = b.getAttribute('aria-expanded') !== 'true';
  b.setAttribute('aria-expanded', String(open)); g.classList.toggle('open', open); g.querySelector('.sgitems').hidden = !open; setSideOpen(current.app.id, g.dataset.g, open); });
const roleName = () => ({ student: 'Student', teacher: 'Teacher', admin: 'Admin', pending: 'Waiting for approval', parent: 'Parent', tutor: 'Tutor', educator: 'Independent teacher' }[role()] || '');
const switcherHTML = ctx => `<button class="pswitch" type="button" aria-haspopup="true" aria-expanded="false" style="--pc:${ctx.app.color}">${ico(ctx.app.icon)}<span>${E(ctx.app.name)}</span>${ico('chev', 'down')}</button>`;
const switcherPanel = () => {
  const card = a => `<a role="menuitem" href="#my/${STEM.productPath(a.id)}" style="--pc:${a.color}" class="${current && current.app.id === a.id ? 'on' : ''}">${ico(a.icon)}<span><b>${E(a.name)}</b><small>${E(STEM.products.state(a.id) === 'preview' ? 'Coming soon' : (STEM.PRODUCTS.find(p => p.id === a.id) || {}).line || '')}</small></span></a>`;
  const mine = myApps(), more = moreApps(), adm = adminApps();
  return `<div class="ppanel" role="menu"><p class="ptitle">My products</p><div class="pgrid2">${mine.map(card).join('') || '<p class="note">No products chosen yet.</p>'}</div>
    ${adm.length ? `<p class="ptitle">Administration</p><div class="pgrid2 padm">${adm.map(a => `<a role="menuitem" href="${a.href}" style="--pc:${a.color}" class="${current && current.app.id === a.id ? 'on' : ''}">${ico(a.icon)}<span><b>${E(a.name)}</b><small>${E(a.line)}</small></span></a>`).join('')}</div>` : ''}
    ${more.length ? `<p class="ptitle">More products</p><div class="pmore">${more.map(a => `<a role="menuitem" href="#my/${STEM.productPath(a.id)}" style="--pc:${a.color}">${ico(a.icon)}${E(a.name)}</a>`).join('')}</div>` : ''}
    <div class="plinks"><a role="menuitem" href="#dashboard">${ico('home')}Home</a><a role="menuitem" href="#home">${ico('arrow')}Supademy website</a></div></div>`;
};
const crumbsHTML = (ctx, title) => {
  const parts = [`<a href="#dashboard">Home</a>`];
  if (ctx.app.id !== 'home') parts.push(`<a href="#my/${['admin', 'school', 'family'].includes(ctx.app.id) ? ctx.app.id : STEM.productPath(ctx.app.id)}">${E(ctx.app.name)}</a>`);
  if (ctx.section && ctx.section.key !== 'overview') parts.push(`<a href="${E(ctx.section.href)}">${E(ctx.section.label)}</a>`);
  const last = parts[parts.length - 1].replace(/<[^>]+>/g, '');
  if (title && !last.toLowerCase().includes(title.toLowerCase()) && title !== ctx.app.name) parts.push(`<span aria-current="page">${E(title)}</span>`);
  return parts.join('<span class="sep" aria-hidden="true">/</span>');
};

/* ---------- Search (pages, labs, subjects, products) ---------- */
const searchIndex = () => {
  const out = [];
  // the product pages, for everyone
  (STEM.PRODUCTS || []).filter(x => STEM.products.state(x.id) !== 'off').forEach(x => out.push({ t: x.name, s: x.line, h: '#' + x.id, i: x.id }));
  if (!STEM.state.user) [['Log in', '#login', 'key'], ['Create an account', '#signup', 'user'], ['Check a certificate', '#verify', 'award'], ['Check results', '#results', 'chart'], ['Blog', '#blog', 'book'], ['Notices', '#club', 'megaphone'], ['Get the app', '#app', 'arrow']].forEach(([t, h, i]) => out.push({ t, s: 'Supademy', h, i }));
  if (STEM.state.user) appsFor().concat(role() === 'admin' ? [APPS.admin] : [], allowed(APPS.school) ? [APPS.school] : [], [APPS.home]).forEach(a => groupsFor(a).forEach(g => g.items.filter(i => !i.soon).forEach(i => out.push({ t: i.label, s: a.name, h: i.href, i: i.icon }))));
  STEM.state.subjects.forEach(s => out.push({ t: s.name, s: 'Subject', h: '#' + s.id, i: 'layers' }));
  STEM.state.labs.filter(l => l.published !== false).forEach(l => out.push({ t: l.title, s: 'Lab · ' + ((STEM.state.subjects.find(s => s.id === l.subject_id) || {}).name || ''), h: '#' + l.id, i: 'flask' }));
  (STEM.BOOKS || []).forEach(b => out.push({ t: b.title, s: 'Book · ' + b.subject + (/^\d/.test(b.grade) ? ' · Grade ' + b.grade : ''), h: '#books', i: 'book', b: b.title, ref: b.id }));
  return out;
};
const searchHTML = `<div class="gsearch" role="search">${ico('search')}<input type="search" id="gq" placeholder="Search labs, books, tutors and schools" aria-label="Search Supademy" autocomplete="off"><kbd>/</kbd><div class="gres" hidden role="listbox"></div></div>`;
const wireSearch = box => {
  const q = box.querySelector('#gq'), res = box.querySelector('.gres'); let items = [], pos = 0;
  const close = () => { q.value = ''; res.hidden = true; };
  const show = () => { res.innerHTML = items.length ? rows(items, pos) : '<p class="empty">Nothing found.</p>'; res.hidden = false; };
  const draw = () => {
    const v = q.value.trim(); items = findIn(v, 8); pos = 0; if (!v) { res.hidden = true; return; }
    show(); more(v, items, () => q.value.trim() === v && document.activeElement === q, l => { items = l; show(); });
  };
  res.onclick = e => { if (e.target.closest('a')) close(); };
  q.oninput = draw;
  q.onkeydown = e => {
    if (e.key === 'Escape') { close(); q.blur(); }
    if (!items.length) return;
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); pos = (pos + (e.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length; res.querySelectorAll('a').forEach((a, i) => a.classList.toggle('on', i === pos)); }
    if (e.key === 'Enter') { e.preventDefault(); const a = res.querySelectorAll('a')[pos]; if (a) a.click(); q.blur(); }
  };
  q.onblur = () => setTimeout(() => { res.hidden = true; }, 150);
};
// The search sheet: the header search button, the phone tab bar, Ctrl K, and "/" outside the app shell
const findIn = (v, n = 12) => { const words = v.toLowerCase().split(/\s+/).filter(Boolean); if (!words.length) return [];
  return searchIndex().map(x => ({ x, score: words.every(w => (x.t + ' ' + x.s).toLowerCase().includes(w)) ? (!x.b && x.t.toLowerCase().startsWith(words[0]) ? 2 : 1) : 0 })).filter(y => y.score).sort((a, b) => b.score - a.score).slice(0, n).map(y => y.x); };
const rows = (items, on) => items.map((x, i) => `<a href="${E(x.h)}" role="option"${x.b ? ` data-book="${E(x.b)}"` : ''} class="${i === on ? 'on' : ''}">${ico(x.i)}<span><b>${E(x.t)}</b><small>${E(x.s)}</small></span></a>`).join('');
// after a short pause in the typing: tutors, courses, competitions, schools and clubs (store-search.js), under what this page already found
const FOUND = { tutor: ['Tutor', 'tutors'], tutor_course: ['Tutor course', 'book'], competition: ['Competition', 'trophy'], book: ['Book', 'book'], school: ['School', 'school'], club: ['Club', 'users'] };
let asking = 0; const asked = new Map();
const more = (v, items, still, show) => { clearTimeout(asking); if (v.length < 2 || v.length > 60 || !STEM.store.searchAll) return;
  asking = setTimeout(async () => { const k = v.toLowerCase(); let l = asked.get(k);
    if (!l) { try { l = (await STEM.store.searchAll(v)) || []; asked.set(k, l); if (asked.size > 40) asked.delete(asked.keys().next().value); } catch (e) { return; } }
    if (!still()) return;
    const add = l.filter(h => FOUND[h.kind] && STEM.APP_LINK.test(h.link || '') && !items.some(x => (h.kind === 'book' && x.ref === h.ref) || x.h === h.link && h.kind !== 'book'))
      .map(h => ({ t: h.title, s: FOUND[h.kind][0] + (h.detail ? ' · ' + h.detail : ''), h: h.kind === 'book' ? '#books' : h.link, i: FOUND[h.kind][1], b: h.kind === 'book' ? h.title : '' }));
    if (add.length) show(items.concat(add)); }, 250); };
// a book found by search: the Books page opens with its title already in the search box
document.addEventListener('click', e => { const a = e.target.closest('a[data-book]'); if (a) try { sessionStorage.setItem('askolarFindBook', a.dataset.book); } catch (er) {} }, true);
STEM.search = {
  open() {
    if (document.querySelector('.ssheet')) return;
    const from = document.activeElement, back = document.createElement('div'); back.className = 'ssheet';
    back.innerHTML = `<div class="sbox" role="dialog" aria-modal="true" aria-label="Search"><div class="sbar">${ico('search')}<input type="search" placeholder="Search labs, books, tutors and schools" aria-label="Search Supademy" autocomplete="off" enterkeyhint="go"><button type="button" class="sclose">Close</button></div>
      <div class="slist" role="listbox"></div></div>`;
    document.body.appendChild(back); document.body.classList.add('searching');
    const q = back.querySelector('input'), list = back.querySelector('.slist'); let items = [], pos = 0;
    const subs = () => STEM.state.subjects.filter(x => x.published !== false);
    const start = () => `<p class="shint">Jump to</p><div class="squick">${(STEM.PRODUCTS || []).filter(x => STEM.products.state(x.id) !== 'off').map(x => `<a href="#${STEM.state.user ? 'my/' : ''}${x.id}" style="--pc:${x.color}">${ico(x.id)}<span>${E(x.short)}</span></a>`).join('')}</div>
      <p class="shint">Subjects</p><div class="ssubs">${subs().map(x => `<a href="#${E(x.id)}" style="--c:${E(x.color)}"><i></i>${E(x.name)}</a>`).join('')}</div>`;
    const show = v => { list.innerHTML = !v ? start() : items.length ? rows(items, pos) : '<p class="empty">Nothing found. Try another word.</p>'; };
    const draw = () => { const v = q.value.trim(); items = findIn(v); pos = 0; show(v); more(v, items, () => back.isConnected && q.value.trim() === v, l => { items = l; show(v); }); };
    // Escape closes it wherever the focus is, and so does going to another page (the back button too)
    const esc = e => { if (e.key === 'Escape') { close(); if (from && from.isConnected) from.focus(); } };
    const close = () => { back.remove(); document.body.classList.remove('searching'); document.removeEventListener('keydown', esc); removeEventListener('hashchange', close); };
    STEM.search.close = close; document.addEventListener('keydown', esc); addEventListener('hashchange', close);
    q.oninput = draw; draw();
    q.onkeydown = e => {
      if (!items.length) return;
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); pos = (pos + (e.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length; list.querySelectorAll('a').forEach((a, i) => a.classList.toggle('on', i === pos)); }
      if (e.key === 'Enter') { e.preventDefault(); const a = list.querySelectorAll('a')[pos]; if (a) a.click(); }
    };
    back.onclick = e => { if (e.target === back || e.target.closest('.sclose') || e.target.closest('a[href]')) close(); };
    q.focus();   // at once: a phone opens its keyboard only for a focus inside the tap
  },
  close() {}, find: v => findIn(v)
};
document.addEventListener('click', e => { if (e.target.closest('.searchbtn')) { e.preventDefault(); STEM.search.open(); } });
document.addEventListener('keydown', e => {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); STEM.search.open(); return; }
  if (e.key !== '/' || e.target.closest('input,textarea,select,[contenteditable]')) return;
  const q = document.getElementById('gq');
  e.preventDefault();
  if (q && document.body.classList.contains('appmode') && q.offsetParent) q.focus(); else STEM.search.open();
});

/* ---------- Enter and leave the shell (called by the router) ---------- */
// the sidebar starts under the top bar, whose height changes with the screen width
const setHH = () => { const h = document.querySelector('header.top'); if (h) document.documentElement.style.setProperty('--hh', h.offsetHeight + 'px'); };
addEventListener('resize', () => requestAnimationFrame(setHH));
try { if (localStorage.getItem('askolarSideMini')) document.body.classList.add('sidemini'); } catch (e) {}
const closeSide = () => { document.body.classList.remove('sideopen'); document.querySelectorAll('.sidebtn,.pswitch').forEach(b => b.setAttribute('aria-expanded', 'false')); };
STEM.shell.apply = r => {
  const ctx = STEM.shell.context(r);
  current = ctx;
  setHH();
  document.body.classList.toggle('appmode', !!ctx);
  if (ctx) document.body.dataset.app = ctx.app.id; else delete document.body.dataset.app;
  closeSide();
  const tools = document.getElementById('appTools');
  if (!ctx) { if (tools) tools.innerHTML = ''; document.body.dataset.layout = ''; const mb = document.getElementById('manageBar'); if (mb) mb.hidden = true; return null; }
  if (!['home', 'admin', 'family', 'school'].includes(ctx.app.id)) { lastApp = ctx.app.id; try { localStorage.setItem('branaLastApp', lastApp); } catch (e) {} }
  side().innerHTML = sideHTML(ctx);
  // page style: work tools (gradebook, registers, long tables) use the full width
  document.body.dataset.layout = (ctx.section && ctx.section.layout) || '';
  side().style.setProperty('--pc', ctx.app.color);
  document.body.style.setProperty('--pc', ctx.app.color);
  if (tools) {
    if (!tools.querySelector('.gsearch')) { tools.innerHTML = `<button class="iconbtn sidebtn" type="button" aria-label="Open the product menu" aria-expanded="false" aria-controls="appSide">${ico('sidebar')}</button><div class="pswrap"></div>${searchHTML}`; wireSearch(tools); tools.querySelector('.sidebtn').onclick = () => {
      // phones and tablets: slide the menu in; large screens: make it narrow (icons only) or wide again
      if (innerWidth >= 1024) { const m = document.body.classList.toggle('sidemini'); try { localStorage.setItem('askolarSideMini', m ? '1' : ''); } catch (e) {} tools.querySelector('.sidebtn').setAttribute('aria-expanded', String(!m)); return; }
      const o = document.body.classList.toggle('sideopen'); tools.querySelector('.sidebtn').setAttribute('aria-expanded', String(o)); }; }
    const pw = tools.querySelector('.pswrap'); pw.innerHTML = switcherHTML(ctx);
    const b = pw.querySelector('.pswitch');
    // a phone or tablet has one menu: this product's pages, then the other products. A large screen opens the products here, beside the side menu.
    b.onclick = e => { e.stopPropagation(); if (innerWidth < 1024) { tools.querySelector('.sidebtn').click(); b.setAttribute('aria-expanded', String(document.body.classList.contains('sideopen'))); return; } const open = pw.querySelector('.ppanel'); if (open) { open.remove(); b.setAttribute('aria-expanded', 'false'); return; } pw.insertAdjacentHTML('beforeend', switcherPanel()); b.setAttribute('aria-expanded', 'true'); pw.querySelectorAll('.ppanel a').forEach(a => a.onclick = () => { pw.querySelector('.ppanel').remove(); }); };
  }
  document.getElementById('crumbs').innerHTML = crumbsHTML(ctx, '');
  // the Supademy team managing a school sees whose dashboard this is
  let mb = document.getElementById('manageBar'); const sc = STEM.state.mySchool;
  if (ctx.app.id === 'school' && sc && sc.managing) {
    if (!mb) { mb = document.createElement('div'); mb.id = 'manageBar'; mb.className = 'managebar'; document.getElementById('crumbs').after(mb); }
    mb.innerHTML = `${ico('shield')}<span>You are managing <b>${E(sc.name)}</b> as the Supademy team.</span><a href="#my/admin/schools">Another school</a><button type="button" class="linkbtn mstop">Stop managing</button>`;
    mb.querySelector('.mstop').onclick = () => STEM.manageSchool(null); mb.hidden = false;
  } else if (mb) mb.hidden = true;
  setHH();
  return ctx;
};
STEM.shell.title = title => { if (/^(Good (morning|afternoon|evening)|Welcome|Hello),/.test(title)) title = '';   // a greeting is not the name of a page
  if (current) document.getElementById('crumbs').innerHTML = crumbsHTML(current, title); };
STEM.shell.lastApp = () => lastApp;
document.addEventListener('click', e => {
  if (!e.target.closest('.pswrap')) { const p = document.querySelector('.ppanel'); if (p) { p.remove(); const b = document.querySelector('.pswitch'); if (b) b.setAttribute('aria-expanded', 'false'); } }
}, true);   // before the other menus' own clicks
document.addEventListener('click', e => {
  if (document.body.classList.contains('sideopen') && !e.target.closest('#appSide,.sidebtn,.pswitch')) closeSide();
});
document.addEventListener('keydown', e => { if (e.key === 'Escape') { closeSide(); const p = document.querySelector('.ppanel'); if (p) p.remove(); } });

/* ---------- Building blocks for dashboard pages ---------- */
const D = STEM.ds = {
  head: (title, sub = '', actions = '') => `<div class="phead"><div><h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}</div>${actions ? `<div class="pacts">${actions}</div>` : ''}</div>`,
  stats: list => `<div class="stats">${list.map(s => `<${s.href ? `a href="${E(s.href)}"` : 'div'} class="stat" style="--tone:${s.tone || 'var(--pc,#1d4ed8)'}"><span class="sicon">${ico(s.icon || 'grid')}</span><span class="sval"${/^[A-Za-z]{4,}/.test(s.value) ? ' style="font-size:20px"' : ''}>${E(String(s.value))}</span><span class="slabel">${E(s.label)}</span>${s.sub ? `<span class="ssub">${E(s.sub)}</span>` : ''}</${s.href ? 'a' : 'div'}>`).join('')}</div>`,
  panel: (title, body, action = '', cls = '') => `<section class="panel ${cls}"><header><h3>${title}</h3>${action}</header><div class="pbody">${body}</div></section>`,
  empty: (text, action = '') => `<div class="dempty"><p>${text}</p>${action}</div>`,
  bar: (pct, label = '') => `<span class="pbar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${Math.round(pct)}" ${label ? `aria-label="${E(label)}"` : ''}><i style="width:${Math.max(0, Math.min(100, pct))}%"></i></span>`,
  chip: (text, tone = '') => `<span class="chip2 ${tone}">${E(text)}</span>`,
  rows: list => list.length ? `<ul class="drows">${list.join('')}</ul>` : '',
  row: ({ href, icon, title, sub, side, tone }) => `<li>${href ? `<a href="${E(href)}">` : '<div>'}<span class="ricon" style="${tone ? `--tone:${tone}` : ''}">${ico(icon || 'dot')}</span><span class="rtext"><b>${E(title)}</b>${sub ? `<small>${E(sub)}</small>` : ''}</span>${side ? `<span class="rside">${side}</span>` : ''}${href ? '</a>' : '</div>'}</li>`,
  soon: (what, phase, points = []) => `<section class="panel soonpanel"><header><h3>${what}</h3>${D.chip('Phase ' + phase, 'amber')}</header><div class="pbody"><p>This part is designed but not switched on yet, so nothing here pretends to work.</p>${points.length ? `<ul class="checks">${points.map(p => `<li>${p}</li>`).join('')}</ul>` : ''}</div></section>`,
  date: iso => iso ? ui.fmtDate(iso) : '',
  ago: iso => { if (!iso) return ''; const s = (Date.now() - Date.parse(iso)) / 1000; if (s < 60) return 'just now'; if (s < 3600) return Math.floor(s / 60) + ' min ago'; if (s < 86400) return Math.floor(s / 3600) + ' h ago'; if (s < 86400 * 7) return Math.floor(s / 86400) + ' d ago'; return ui.fmtDate(iso); },
  safe: async (f, d) => { try { return await f(); } catch (e) { return d; } }
};
})();
