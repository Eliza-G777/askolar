/* Data layer. Two versions with the same functions:
   - LIVE: Supabase (when STEM.CONFIG.supabaseUrl is filled in)
   - DEMO: everything saved in this browser only, so the site can be tried before Supabase is set up.
   Pages only ever call STEM.store.<function>(), so they work the same with either. */
(() => {
const CFG = STEM.CONFIG;
const COMPLETE_SECONDS = 120, COMPLETE_INTERACTIONS = 10;
const uid = () => STEM.id();
const nowISO = () => new Date().toISOString();
const listeners = STEM.userListeners || (STEM.userListeners = []);   // kept when the demo's file runs this again: pages have added theirs
const emit = u => listeners.forEach(f => { try { f(u); } catch (e) { console.error(e); } });
const levelFor = s => { let l = 0; const need = s.labs_need == null ? s.labs_total : s.labs_need; if (need > 0 && s.labs_opened >= need) l = 1; if (l === 1 && s.labs_completed >= need && s.exams_passed >= 1) l = 2; if (l === 2 && s.exams_passed >= 2 && s.avg_best >= 85) l = 3; return l; };


/* Calls one of the site's server functions (/api/...). Always returns the JSON answer or throws a clear message. */
const callApi = STEM.callApi = async (url, body, token, what = 'The server') => {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers['X-Brana-Auth'] = token;   // not "Authorization", so Netlify site protection never mixes it up
  let r;
  try {
    const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), 45000);
    r = await fetch(url, { method: 'POST', headers, body: JSON.stringify(body || {}), signal: ctl.signal, cache: 'no-store' }); clearTimeout(t);
  } catch (e) { throw new Error(navigator.onLine === false ? 'You are offline. Connect to the internet and try again.' : `${what} could not be reached. Check your internet connection and try again.`); }
  const isJson = /json/.test(r.headers.get('content-type') || '');
  const out = isJson ? await r.json().catch(() => null) : null;
  if (out && !out.error && r.ok) return out;
  if (out && out.error) throw Object.assign(new Error(out.error), { off: !!out.off });
  // no JSON answer: explain the usual reasons
  if (r.status === 401 || r.status === 403) throw new Error('The site is locked by Netlify "Visitor access" (team login), so the server blocked the request. Admin: in Netlify open Project configuration → Access & security → Visitor access and set it to protect "Non-production deploys only" (or turn it off). Then reload this page.');
  if (r.status === 404) throw new Error(`${what} is not installed on this site (error 404). Check that the latest version was deployed on Netlify with the netlify/functions folder.`);
  if (r.status === 502 || r.status === 504) throw new Error(`${what} took too long to answer (error ${r.status}). Please try again.`);
  throw new Error(`${what} had a problem (error ${r.status}). Please try again, or open /#setup to check the settings.`);
};

/* =================================================================== DEMO */
/* @demo-only function demoStore() { return {}; } */
function demoStore() {
  const KEY = window.STEM_TRY ? 'tryDemoDB_v8' : 'dscDemoDB_v8', SKEY = window.STEM_TRY ? 'tryDemoSession' : 'dscDemoSession';
  let db;
  const save = () => { try { localStorage.setItem(KEY, JSON.stringify(db)); } catch (e) {} };
  const code = (sub, l) => 'SUP-' + (sub === 'all' ? 'STEM-S' : sub.slice(0, 4).toUpperCase() + '-' + l) + '-' + Math.random().toString(36).slice(2, 8).toUpperCase();

  const simRow = (x, at) => ({ id: x.id, subject_id: x.subject, kind: 'builtin', title: x.title, level: x.level, blurb: x.blurb, instructions: '', embed_url: '', position: x.position ?? at, published: true, branch: STEM.LAB_BRANCH[x.id] || '' });
  function seed() {
    const subjects = STEM.DEFAULT_SUBJECTS.map((s, i) => ({ ...s, position: i + 1, published: true }));
    const labs = STEM.SIMS.map((x, i) => simRow(x, i + 1));
    labs.push({ id: 'phet-circuit-kit', subject_id: 'physics', kind: 'embed', title: 'Circuit construction kit (PhET)', level: 'Grade 9–12', blurb: 'Build any circuit you like with wires, batteries, bulbs and switches. A free simulation from the University of Colorado.', instructions: 'Build a circuit with one battery and two bulbs in series. Then rebuild it in parallel. Which bulbs are brighter, and why?', embed_url: 'https://phet.colorado.edu/sims/html/circuit-construction-kit-dc/latest/circuit-construction-kit-dc_en.html', position: 30, published: true });
    subjects.push({ id: 'coding', name: 'Coding', am: 'ፕሮግራሚንግ', color: '#0e8a8a', description: 'Write real Python in your browser: solve science and maths problems with code, and get your work checked straight away.', position: 5, published: true, ai_enabled: true, ai_instructions: '' });
    STEM.SEED_CODE_LABS.forEach((l, i) => labs.push({ ...l, subject_id: 'coding', kind: 'code', embed_url: '', position: i + 1, published: true }));
    labs.push({ id: 'hands-on-fizz', subject_id: 'chemistry', kind: 'guide', title: 'Hands-on: vinegar and baking soda', level: 'Grade 9', blurb: 'A safe real experiment to do in class after the reaction mixer.', instructions: 'You need: vinegar, baking soda, a clear cup, a spoon, a balloon and a small bottle.\n1. Put two spoons of baking soda in the cup.\n2. Predict what will happen when you add vinegar. Write it down.\n3. Slowly pour in half a cup of vinegar and watch.\n4. Now put baking soda inside a balloon, vinegar in the bottle, and stretch the balloon over the bottle neck.\n5. Lift the balloon so the powder falls in. What fills the balloon?\nSafety: wear goggles and do not taste anything.', embed_url: '', position: 30, published: true });
    labs.forEach(l => { l.branch = l.branch || STEM.LAB_BRANCH[l.id] || ''; });
    const U = (username, password, full_name, role, grade) => ({ id: uid(), username, password, full_name, role, grade, created_at: nowISO() });
    const users = [U('elizabeth', 'admin123', 'Elizabeth Genetu', 'admin', ''), U('teacher', 'teacher123', 'Demo Teacher', 'teacher', ''),
      U('abebe', 'student123', 'Abebe Kebede', 'student', 'Grade 10'), U('hana', 'student123', 'Hana Mekonnen', 'student', 'Grade 9'),
      U('dawit', 'student123', 'Dawit Alemu', 'student', 'Grade 10'), U('meron', 'student123', 'Meron Tesfaye', 'student', 'Grade 11'), U('selam', 'teacher123', 'Selam Ayele', 'pending', 'Biology')];
    const teacher = users[1].id;
    const Q = (question, options, answer, points = 1) => ({ id: uid(), question, options, answer, points });
    const exams = [], questions = [];
    const addExam = (e, qs) => { const id = uid(); exams.push({ id, grade: '', description: '', time_limit: 15, pass_mark: 60, max_attempts: 2, published: true, created_by: teacher, created_at: nowISO(), updated_at: nowISO(), ...e }); qs.forEach((q, i) => questions.push({ ...q, exam_id: id, position: i })); return id; };
    const chem = addExam({ title: 'Chemistry basics', subject_id: 'chemistry', grade: 'Grade 9–10', description: 'Reactions, acids and the pH scale.' }, [
      Q('What gas is given off when an acid reacts with baking soda?', ['Oxygen', 'Hydrogen', 'Carbon dioxide', 'Nitrogen'], 2),
      Q('What is the pH of pure water?', ['0', '7', '10', '14'], 1),
      Q('Which of these is a sign that a chemical reaction has happened?', ['The liquid is poured', 'A precipitate forms', 'The beaker is moved', 'The lid is closed'], 1),
      Q('Iron displaces copper from copper(II) sulfate because…', ['iron is more reactive than copper', 'copper is more reactive than iron', 'the solution is blue', 'iron is heavier'], 0),
      Q('Lemon juice has a pH of about 2. It is…', ['strongly acidic', 'neutral', 'weakly alkaline', 'strongly alkaline'], 0, 2)]);
    const elec = addExam({ title: 'Circuits check', subject_id: 'physics', grade: 'Grade 9–10', description: 'Ohm’s law, series and parallel circuits.', time_limit: 10 }, [
      Q('A 12 V battery drives current through a 4 Ω resistor. What is the current?', ['48 A', '3 A', '0.33 A', '16 A'], 1),
      Q('In a series circuit, the current through each bulb is…', ['the same', 'different', 'zero', 'doubled'], 0),
      Q('Adding another bulb in parallel makes the total resistance…', ['bigger', 'smaller', 'stay the same'], 1)]);
    const bio = addExam({ title: 'Biology practice', subject_id: 'biology', description: 'Practice as many times as you like.', max_attempts: 0, time_limit: 0 }, [
      Q('Diffusion moves particles from…', ['low to high concentration', 'high to low concentration'], 1),
      Q('Raising the temperature makes diffusion…', ['slower', 'faster', 'stop'], 1)]);
    addExam({ title: 'Graphs and trigonometry (draft)', subject_id: 'math', published: false }, [Q('sin 90° = ?', ['0', '1', '−1'], 1)]);
    // some history so the teacher pages have something to show
    const progress = [], attempts = [];
    const P = (u, lab, sub, secs, inter, ago) => progress.push({ user_id: u.id, lab_id: lab, subject_id: sub, seconds: secs, interactions: inter, completed: secs >= COMPLETE_SECONDS && inter >= COMPLETE_INTERACTIONS, first_at: nowISO(), last_at: new Date(Date.now() - (ago == null ? Math.random() * 5 : ago) * 864e5).toISOString() });
    const [ , , abebe, hana, dawit, meron] = users;
    P(abebe, 'reaction-mixer', 'chemistry', 300, 40); P(abebe, 'ph-scale', 'chemistry', 200, 25, 16); P(abebe, 'hands-on-fizz', 'chemistry', 60, 0); P(abebe, 'circuit-builder', 'physics', 90, 12);
    P(hana, 'reaction-mixer', 'chemistry', 150, 15); P(hana, 'predator-prey', 'biology', 400, 30);
    P(dawit, 'circuit-builder', 'physics', 500, 60); P(dawit, 'ohms-law', 'physics', 260, 22); P(dawit, 'phet-circuit-kit', 'physics', 600, 0);
    P(meron, 'graph-transformer', 'math', 180, 40);
    const A = (u, exam, pct, ago) => { const qs = questions.filter(q => q.exam_id === exam); const max = qs.reduce((s, q) => s + q.points, 0); const score = Math.round(max * pct / 100); let left = score; const detail = qs.map(q => { const ok = left >= q.points; if (ok) left -= q.points; return { id: q.id, chosen: ok ? q.answer : (q.answer + 1) % q.options.length, correct: ok }; }); attempts.push({ id: uid(), exam_id: exam, user_id: u.id, answers: {}, detail, score, max_score: max, percent: Math.round(1000 * score / max) / 10, passed: 100 * score / max >= 60, started_at: nowISO(), submitted_at: new Date(Date.now() - (ago == null ? Math.random() * 4 : ago) * 864e5).toISOString() }); };
    A(abebe, bio, 50, 30); A(abebe, bio, 67, 21); A(abebe, elec, 60, 12); A(abebe, chem, 83); A(hana, chem, 50); A(dawit, elec, 100); A(meron, chem, 66);
    const c1 = uid(), c2 = uid(), L = (course_id, position, title, body, lab_id = '', minutes = 10, exam_id = null) => ({ id: uid(), course_id, position, title, body, video_url: '', resources: '', lab_id, exam_id, minutes });
    const courses = [
      { id: c1, title: 'Electricity basics', subject_id: 'physics', grade: 'Grade 9–10', description: 'Current, voltage and resistance in four short lessons, with simulations, a coding task, an assignment and an exam.', color: '#e9a400', published: true, position: 1, created_at: nowISO() },
      { id: c2, title: 'Start coding with Python', subject_id: 'coding', grade: 'Grade 9', description: 'Your first steps in Python: variables, functions and loops, all in the browser.', color: '#0e8a8a', published: true, position: 2, created_at: nowISO() }];
    const lessons = [
      L(c1, 1, 'What is electric current?', 'Electric current is a flow of electric charge. In metal wires, the charges that move are tiny particles called electrons.\nWe measure current in amperes (A) with an ammeter.\nKey ideas:\n- A circuit must be a complete loop for current to flow.\n- A switch opens or closes the loop.\n- More current through a bulb makes it brighter.\nOpen the circuit builder and open and close the switch. Watch the electrons stop and start.', 'circuit-builder'),
      L(c1, 2, 'Voltage and resistance: Ohm\'s law', 'Voltage (V, in volts) is the push that drives the current. Resistance (R, in ohms Ω) is how much a component resists the current.\nOhm\'s law links them: V = I × R, so I = V ÷ R.\nExample: a 12 V battery and a 4 Ω resistor give I = 12 ÷ 4 = 3 A.\nIn the Ohm\'s law lab, take at least three readings and find the mystery resistance from the graph.', 'ohms-law', 15),
      L(c1, 3, 'Series and parallel circuits', 'In a series circuit there is one path: the same current flows through every bulb, and resistances add up.\nIn a parallel circuit each bulb has its own path: each gets the full battery voltage, and if one bulb breaks the others stay on.\nThat is why the lights in a house are connected in parallel.', 'circuit-builder', 15, elec),
      L(c1, 4, 'Build it with code', 'Scientists and engineers use code to do calculations quickly.\nWrite a Python calculator for current and power in the coding exercise.', 'py-ohms-law', 15),
      L(c2, 1, 'Your first program', 'A program is a list of instructions for the computer.\n1. Open the Python playground.\n2. Run the "Hello and input" example.\n3. Change the message and run it again.\nprint() shows text on the screen. input() asks the user a question.', '', 10),
      L(c2, 2, 'Functions: the class average', 'A function is a named set of instructions that takes inputs and gives back a result.\nIn the exercise, finish the function average(marks). Use sum() and len().', 'py-average', 15),
      L(c2, 3, 'Loops and prime numbers', 'A for loop repeats instructions. Use one to test whether a number can be divided by smaller numbers.', 'py-primes', 20)];
    const assignments = [{ id: uid(), course_id: c1, position: 1, title: 'Electricity at home', instructions: 'Look at the electrical things in your home or school.\n1. Name three devices and say what they change electrical energy into.\n2. Are the lights in your home in series or in parallel? How do you know?\n3. Give one rule for using electricity safely.', due_date: null, points: 10, published: true, created_at: nowISO() }];
    const lesson_progress = [lessons[0], lessons[1]].map(l => ({ user_id: abebe.id, lesson_id: l.id, course_id: c1, completed_at: nowISO() }));
    const submissions = [{ id: uid(), assignment_id: assignments[0].id, user_id: hana.id, answer: '1. TV: light and sound. Iron: heat. Fan: movement.\n2. Parallel, because when one bulb breaks the others stay on.\n3. Never touch sockets with wet hands.', submitted_at: nowISO(), grade: null, feedback: '', graded_at: null }];
    const cls1 = { id: uid(), name: 'Grade 10 Science', subject_id: 'physics', grade: 'Grade 10', description: 'Our weekly STEM club group for grade 10.', color: '#1f3f99', code: 'TANA26', owner_id: teacher, archived: false, leaderboard: true, created_at: nowISO() };
    const classes = [cls1], class_members = [{ class_id: cls1.id, user_id: teacher, role: 'teacher', joined_at: nowISO() }, ...[abebe, dawit, hana].map(u => ({ class_id: cls1.id, user_id: u.id, role: 'student', joined_at: nowISO() }))];
    const ago = d => new Date(Date.now() - d * 864e5).toISOString(), soon = d => new Date(Date.now() + d * 864e5).toISOString().slice(0, 10);
    const class_posts = [
      { id: uid(), class_id: cls1.id, author_id: teacher, kind: 'announcement', title: '', body: 'Welcome to our class page! Check Classwork for this week’s tasks, and ask questions in the comments.', ref_id: '', link: '', due_date: null, created_at: ago(3) },
      { id: uid(), class_id: cls1.id, author_id: teacher, kind: 'course', title: 'Electricity basics', body: 'Work through all four lessons.', ref_id: c1, link: '', due_date: soon(7), created_at: ago(2) },
      { id: uid(), class_id: cls1.id, author_id: teacher, kind: 'lab', title: 'Projectile motion: launch and land', body: 'Find the angle that gives the longest throw. Write it in the comments!', ref_id: 'projectile-motion', link: '', due_date: soon(3), created_at: ago(1) },
      { id: uid(), class_id: cls1.id, author_id: teacher, kind: 'exam', title: 'Circuits check', body: 'Take this after lesson 3.', ref_id: elec, link: '', due_date: soon(10), created_at: ago(1) },
      { id: uid(), class_id: cls1.id, author_id: teacher, kind: 'assignment', title: 'Electricity at home', body: '', ref_id: assignments[0].id, link: '', due_date: soon(5), created_at: ago(0.5) }];
    const post_comments = [{ id: uid(), post_id: class_posts[2].id, author_id: dawit.id, body: '45 degrees went the furthest!', created_at: ago(0.3) }];
    const post_likes = [abebe, dawit, hana].map(u => ({ post_id: class_posts[0].id, user_id: u.id, created_at: ago(2) })).concat([{ post_id: class_posts[2].id, user_id: hana.id, created_at: ago(0.2) }]);
    const R = (target_type, target_id, u, stars, comment = '') => ({ id: uid(), target_type, target_id, user_id: u.id, stars, comment, created_at: ago(1), updated_at: ago(1) });
    const ratings = [R('class', cls1.id, abebe, 5, 'The labs make physics easy to understand.'), R('class', cls1.id, dawit, 4, 'More coding please!'),
      R('lab', 'projectile-motion', dawit, 5), R('lab', 'projectile-motion', abebe, 4), R('lab', 'reaction-mixer', hana, 5), R('lab', 'circuit-builder', abebe, 4), R('course', c1, abebe, 5, 'Clear lessons')];
    const T = (name, title, grp, grade, bio, position) => ({ id: uid(), name, title, grp, grade, bio, photo: '', position, published: true, created_at: nowISO() });
    const team = [T('Elizabeth Genetu', 'Founder and club president', 'leader', 'Grade 12', 'Started the Brana STEM Club to make science hands-on for every student.', 1),
      T('Abebe Kebede', 'Vice president', 'leader', 'Grade 10', '', 2), T('Hana Mekonnen', 'Secretary', 'leader', 'Grade 9', '', 3),
      T('Demo Teacher', 'Physics and maths advisor', 'advisor', '', 'Supports the club every Saturday.', 1),
      T('Dawit Alemu', 'Coding team', 'member', 'Grade 10', '', 1), T('Meron Tesfaye', 'Biology team', 'member', 'Grade 11', '', 2)];
    const cvs = [{ user_id: abebe.id, headline: 'Future electrical engineer', bio: 'I like building circuits and writing Python programs that solve physics problems.', photo: '', skills: ['Python', 'Circuits', 'Teamwork'], interests: 'Robotics, renewable energy', links: [], is_public: true, updated_at: nowISO() }];
    const projects = [{ id: uid(), user_id: abebe.id, kind: 'circuit', title: 'Two bulbs in parallel', notes: 'Both bulbs stay bright because each gets the full battery voltage.', data: {}, is_public: true, updated_at: ago(1), created_at: ago(1) }];
    return { team, cvs, projects, post_likes, ratings, classes, class_members, class_posts, post_comments, courses, lessons, lesson_progress, assignments, submissions, settings: { ai: { enabled: true, student_daily: 20, teacher_daily: 100 }, ai_models: STEM.DEFAULT_AI_MODELS, signup: { enabled: true }, teacher_code: { enabled: true, code: 'BRANA2026' }, about: { ...STEM.DEFAULT_ABOUT } }, aiUsage: [], subjects, labs, news: [
      { id: uid(), date: new Date().toISOString().slice(0, 10), tag: 'News', title: 'Student accounts are here', body: 'Log in to track your lab progress, take exams and earn certificates.', link: '#login', link_text: 'Log in' },
      { id: uid(), date: new Date(Date.now() + 864e5).toISOString().slice(0, 10), tag: 'Sample', title: 'Weekly club session (sample notice: edit this)', body: 'Replace this with your real meeting day, time and room.', link: '#chemistry', link_text: 'Open the chemistry lab' }],
      users, progress, exams, questions, attempts, certificates: [] };
  }

  try { db = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) { db = null; }
  if (!db || !db.users) { db = seed(); save(); }
  // a demo saved by an older version: labs added since are listed too, and a rewritten one gets its new words
  STEM.SIMS.forEach(x => { const l = db.labs.find(y => y.id === x.id); if (!l) db.labs.push(simRow(x, 99)); else if (/^Virtual dissection/.test(l.title)) Object.assign(l, { title: x.title, blurb: x.blurb, position: x.position }); });
  let me = null;
  try { const s = localStorage.getItem(SKEY); me = db.users.find(u => u.id === s) || null; } catch (e) {}
  const pub = u => u && ({ id: u.id, username: u.username, full_name: u.full_name, role: u.role, grade: u.grade, independent: !!u.independent, school_id: uSchool(u), created_at: u.created_at, via: u.via || '', interests: u.interests === undefined ? (STEM.defaultInterests ? STEM.defaultInterests(u.role) : null) : u.interests });
  // Schools (the same rules as the database): each person is in at most one school; staff see only their own school.
  // Older demo data has no school on its rows: those belong to school 1.
  const S1 = () => (STEM.DEMO_SCHOOL || {}).id || 'school-1';   // the demo's example school
  const schOf = x => !x ? null : x.school_id === undefined || x.school_id === 'school-1' ? S1() : x.school_id;
  const uSchool = u => !u || u.role === 'admin' ? null : u.school_id !== undefined ? u.school_id
    : (u.independent || !['student', 'teacher', 'admin', 'pending'].includes(u.role) || (u.role === 'pending' && (db.school_requests || []).some(r => r.user_id === u.id))) ? null : S1();
  const mySchool = () => uSchool(me);
  const staffIn = sid => isAdmin() || (isStaff() && !!sid && sid === mySchool());
  const schoolAdmin = () => isAdmin() || (!!me && !!mySchool() && me.role === 'teacher' && (db.memberships || []).some(m => m.user_id === me.id && m.role === 'school_admin' && m.school_id === mySchool()));
  const classSchool = id => schOf(db.classes.find(c => c.id === id));
  // a tutor's course (phase 13): run by the tutor while not paused, open to students with a place while the tutor is listed
  const tutorStatus = id => ((db.tutor_profiles || []).find(t => t.user_id === id) || {}).status;
  const owns = c => !!me && (c.tutor_id ? c.tutor_id === me.id && me.role === 'tutor' && tutorStatus(me.id) !== 'suspended' : c.created_by === me.id);
  // a tutor's fee (phase 14): a course with no fee, or a payment that is paid (or waived), is met
  const feeMet = (cid, uid) => !(db.course_prices || []).some(p => p.course_id === cid) || (db.payments || []).some(p => p.course_id === cid && p.user_id === uid && p.status === 'paid');
  const hasPlace = c => !!me && !!c.published && tutorStatus(c.tutor_id) === 'approved' && feeMet(c.id, me.id) && (db.course_members || []).some(m => m.course_id === c.id && m.user_id === me.id && m.status === 'active');
  // a course for some sections only is for the people in them, as course_visible() says in the database
  const inSection = c => { const s = (db.course_sections || []).filter(x => x.course_id === c.id).map(x => x.section_id); return !s.length || (!!me && (db.section_members || []).some(m => m.user_id === me.id && s.includes(m.section_id))); };
  const visibleTo = x => x.tutor_id ? isAdmin() || owns(x) || hasPlace(x) : staffIn(schOf(x)) || (!!me && x.created_by === me.id) || (x.published && (schOf(x) === null || schOf(x) === mySchool()) && inSection(x));
  // 'staff' = anyone who teaches: school teachers and admins see the whole school; an independent teacher ('educator')
  // sees only their own classes, courses and exams and the students in their classes (the database does the same).
  const need = r => { if (!me) throw new Error('Please log in'); if (r === 'course' && me.role === 'tutor') return; if ((r === 'staff' || r === 'course') && !['teacher', 'admin', 'educator'].includes(me.role)) throw new Error('Teachers only'); if (r === 'admin' && me.role !== 'admin') throw new Error('Admin only'); };
  const isStaff = () => me && ['teacher', 'admin'].includes(me.role);
  const isEdu = () => !!me && me.role === 'educator';
  const isTutor = () => !!me && me.role === 'tutor';
  const courseOf = aid => db.courses.find(c => c.id === (db.assignments.find(a => a.id === aid) || {}).course_id) || {};
  const ownsClass = id => !!me && db.classes.some(c => c.id === id && c.owner_id === me.id);
  const teaches = id => staffIn(classSchool(id)) || ownsClass(id);
  const myStudents = () => new Set(db.class_members.filter(m => m.role === 'student' && ownsClass(m.class_id)).map(m => m.user_id));
  // projects: the lab each was made in, who their school lets see them, and a child's name (as in 20270124120000_askolar_lab_projects.sql)
  const labOf = p => p.lab_id || { circuit: 'circuit-studio', cad: 'cad-studio', molecule: 'molecule-studio', dissection: 'dissection-lab', math: 'math-studio' }[p.kind] || null;
  const schoolSees = p => !!(p.listed && me && ['student', 'teacher', 'admin'].includes(me.role) && uSchool(me) && uSchool(db.users.find(u => u.id === p.user_id)) === uSchool(me));
  const projectOwner = u => { if (!['student', 'pending'].includes(u.role) || (me && (u.id === me.id || seesUser(u.id)))) return u.full_name; const [a, b] = String(u.full_name || '').trim().split(/\s+/); return a + (b ? ' ' + b[0] + '.' : ''); };
  const seesUser = uid => isAdmin() || (isStaff() && !!mySchool() && uSchool(db.users.find(x => x.id === uid)) === mySchool()) || ((isStaff() || isEdu()) && (uid === me.id || myStudents().has(uid)));
  const isAdmin = () => !!me && me.role === 'admin';
  const ok = v => Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v)));
  const run = f => { try { return ok(f()); } catch (e) { return Promise.reject(e); } };
  const status = userId => db.subjects.filter(s => s.published).sort((a, b) => a.position - b.position).map(s => {
    const labs = db.labs.filter(l => l.subject_id === s.id && l.published).map(l => l.id);
    const pr = db.progress.filter(p => p.user_id === userId && labs.includes(p.lab_id));
    const best = {};
    db.attempts.filter(a => a.user_id === userId && (db.exams.find(e => e.id === a.exam_id) || {}).subject_id === s.id).forEach(a => {
      const b = best[a.exam_id] || (best[a.exam_id] = { best: 0, passed: false }); b.best = Math.max(b.best, a.percent); b.passed = b.passed || a.passed; });
    const passedList = Object.values(best).filter(b => b.passed);
    const st = { subject_id: s.id, labs_total: labs.length, labs_need: Math.min(labs.length, 10), labs_saved: pr.length, labs_opened: pr.length, labs_completed: pr.filter(p => p.completed).length, exams_passed: passedList.length, avg_best: passedList.length ? Math.round(10 * passedList.reduce((t, b) => t + b.best, 0) / passedList.length) / 10 : 0 };
    st.level = levelFor(st); return st;
  });

  return {
    mode: 'demo',
    _space: { db: () => db, me: () => me, save, uid, nowISO, schoolOf: u => uSchool(u), staffIn: sid => staffIn(sid), teaches: id => teaches(id), seesUser: id => seesUser(id), classSchool: id => classSchool(id), ownsCourse: c => owns(c), courseVisible: c => visibleTo(c) },   // for assets/js/space/store-space.js (Supademy shared services)
    async init() { return pub(me); },
    async refreshMe() { if (me) me = db.users.find(u => u.id === me.id) || null; return pub(me); },
    user: () => pub(me),
    onChange: f => listeners.push(f),
    async signIn(username, password) {
      const name = String(username).trim().toLowerCase().split('@')[0];
      const u = db.users.find(x => x.username === name && x.password === password);
      if (!u) throw new Error('Wrong username or password. This site is still in DEMO mode, so only the demo accounts below work. To use your real account, put your Supabase keys in assets/js/config.js (see SETUP.md, step 3).');
      me = u; try { localStorage.setItem(SKEY, u.id); } catch (e) {} emit(pub(me)); return pub(me);
    },
    async signOut() { me = null; try { localStorage.removeItem(SKEY); } catch (e) {} emit(null); },
    async diag() { return { mode: 'demo', project: '(none: supabaseUrl / supabaseAnonKey in config.js are empty)', loginDomain: CFG.loginDomain, keyLooksRight: false, subjects: null, error: '' }; },
    resetDemo() { db = seed(); save(); me = null; try { localStorage.removeItem(SKEY); } catch (e) {} emit(null); },

    getSubjects: () => ok(db.subjects.filter(s => s.published || isStaff()).sort((a, b) => a.position - b.position)),
    saveSubject: s => run(() => { need('admin'); const i = db.subjects.findIndex(x => x.id === s.id); if (i >= 0) db.subjects[i] = { ...db.subjects[i], ...s }; else db.subjects.push({ published: true, position: db.subjects.length + 1, ...s }); save(); return s; }),
    deleteSubject: id => run(() => { need('admin'); db.subjects = db.subjects.filter(s => s.id !== id); db.labs = db.labs.filter(l => l.subject_id !== id); save(); }),
    getLabs: () => ok(db.labs.filter(l => l.published || isStaff()).sort((a, b) => a.position - b.position)),
    saveLab: l => run(() => { need('admin'); const i = db.labs.findIndex(x => x.id === l.id); if (i >= 0) db.labs[i] = { ...db.labs[i], ...l }; else db.labs.push({ kind: 'builtin', level: '', blurb: '', instructions: '', embed_url: '', published: true, position: 99, ...l }); save(); return l; }),
    deleteLab: id => run(() => { need('admin'); db.labs = db.labs.filter(l => l.id !== id); save(); }),
    // getNews(): notices from Supademy and every school, newest first; getNews(schoolId): one school's notices
    getNews: schoolId => ok(db.news.filter(n => schoolId ? schOf(n) === schoolId : true).sort((a, b) => String(b.date).localeCompare(String(a.date)))),
    saveNews: n => run(() => { need('staff'); if (n.id) { const i = db.news.findIndex(x => x.id === n.id); if (i < 0 || !staffIn(schOf(db.news[i]))) throw new Error('Not allowed'); db.news[i] = { ...db.news[i], ...n, school_id: db.news[i].school_id }; }
      else { const sid = n.school_id !== undefined ? n.school_id : mySchool(); if (!staffIn(sid)) throw new Error('Not allowed'); db.news.push({ date: nowISO().slice(0, 10), tag: '', body: '', link: '', link_text: '', ...n, school_id: sid, created_by: me.id, id: uid() }); } save(); }),
    deleteNews: id => run(() => { need('staff'); const x = db.news.find(n => n.id === id); if (x && !staffIn(schOf(x))) throw new Error('Not allowed'); db.news = db.news.filter(n => n.id !== id); save(); }),

    trackLab: (lab, subject, kind, secs, inter) => run(() => {
      need(); secs = Math.min(Math.max(secs | 0, 0), 60); inter = Math.min(Math.max(inter | 0, 0), 200);
      let p = db.progress.find(x => x.user_id === me.id && x.lab_id === lab);
      if (!p) { p = { user_id: me.id, lab_id: lab, subject_id: subject, seconds: 0, interactions: 0, completed: false, first_at: nowISO() }; db.progress.push(p); }
      p.seconds += secs; p.interactions += inter; p.last_at = nowISO();
      if (!p.completed && p.seconds >= COMPLETE_SECONDS && (p.interactions >= COMPLETE_INTERACTIONS || kind !== 'builtin')) p.completed = true;
      save(); return p;
    }),
    myProgress: () => run(() => { need(); return db.progress.filter(p => p.user_id === me.id); }),
    completeCodeLab: lab => run(() => {
      need(); const l = db.labs.find(x => x.id === lab && x.kind === 'code'); if (!l) throw new Error('Not a coding lab');
      let p = db.progress.find(x => x.user_id === me.id && x.lab_id === lab);
      if (!p) { p = { user_id: me.id, lab_id: lab, subject_id: l.subject_id, seconds: 0, interactions: 0, first_at: nowISO() }; db.progress.push(p); }
      p.completed = true; p.interactions++; p.last_at = nowISO(); save(); return p;
    }),
    getAbout: () => ok({ ...STEM.DEFAULT_ABOUT, ...((db.settings || {}).about || {}) }),
    getBrand: () => ok({ ...STEM.DEFAULT_BRAND, ...((db.settings || {}).brand || {}) }),
    listTeam: () => ok((db.team || []).filter(m => m.published || isAdmin()).sort((a, b) => a.position - b.position || a.name.localeCompare(b.name))),
    saveTeam: m => run(() => { need('admin'); db.team = db.team || []; const i = db.team.findIndex(x => x.id === m.id); const row = { published: true, position: 0, title: '', grade: '', bio: '', photo: '', grp: 'member', ...(i >= 0 ? db.team[i] : {}), ...m, id: m.id || uid() }; if (!String(row.name || '').trim()) throw new Error('Type a name'); if (i >= 0) db.team[i] = row; else db.team.push({ ...row, created_at: nowISO() }); save(); return row; }),
    deleteTeam: id => run(() => { need('admin'); db.team = (db.team || []).filter(x => x.id !== id); save(); }),
    listProjects: () => run(() => { need(); return (db.projects || []).filter(p => p.user_id === me.id).map(p => ({ ...p, lab_id: labOf(p) })).sort((a, b) => b.updated_at.localeCompare(a.updated_at)); }),
    getProject: id => run(() => { const x = (db.projects || []).find(p => p.id === id); if (!x || !(x.is_public || (me && (x.user_id === me.id || seesUser(x.user_id) || schoolSees(x))))) return null; const u = db.users.find(u => u.id === x.user_id) || {}; return { ...x, owner: projectOwner(u), username: u.username, mine: !!me && x.user_id === me.id, can_unlist: !!(x.listed && me && x.user_id !== me.id && seesUser(x.user_id)) }; }),
    labProjects: lab => run(() => { if (!me) return []; return (db.projects || []).filter(p => labOf(p) === lab && (p.user_id === me.id || seesUser(p.user_id) || schoolSees(p))).map(p => ({ id: p.id, title: p.title, mine: p.user_id === me.id, owner: p.user_id === me.id ? null : projectOwner(db.users.find(u => u.id === p.user_id) || {}), is_public: !!p.is_public, listed: !!p.listed, updated_at: p.updated_at })).sort((a, b) => b.mine - a.mine || b.updated_at.localeCompare(a.updated_at)).slice(0, 24); }),
    unlistProject: id => run(() => { need(); const p = (db.projects || []).find(x => x.id === id); if (!p || !(p.user_id === me.id || seesUser(p.user_id))) throw new Error('Only the owner or their teacher can do this'); p.listed = false; save(); }),
    saveProject: p => run(() => { need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval'); db.projects = db.projects || []; const i = db.projects.findIndex(x => x.id === p.id && x.user_id === me.id); const row = { notes: '', data: {}, is_public: false, ...(i >= 0 ? db.projects[i] : { id: uid(), user_id: me.id, created_at: nowISO() }), ...p, user_id: me.id, updated_at: nowISO() }; if (!row.id) row.id = uid(); if (i >= 0) db.projects[i] = row; else db.projects.push(row); save(); return row; }),
    deleteProject: id => run(() => { need(); db.projects = (db.projects || []).filter(x => !(x.id === id && x.user_id === me.id)); save(); }),
    // ---- Lab reports
    listReports: () => run(() => { need(); return (db.reports || []).filter(r => r.user_id === me.id).sort((a, b) => b.updated_at.localeCompare(a.updated_at)).map(({ results, ...r }) => ({ ...r, items: (results || []).length })); }),
    getReport: id => run(() => { const r = (db.reports || []).find(x => x.id === id); if (!r || !(r.shared || (me && (r.user_id === me.id || seesUser(r.user_id))))) throw new Error('Report not found'); const u = db.users.find(x => x.id === r.user_id) || {}; return { ...r, author_name: u.full_name, author_username: u.username }; }),
    saveReport: ({ id, ...r }) => run(() => { need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval'); db.reports = db.reports || []; const i = id ? db.reports.findIndex(x => x.id === id && x.user_id === me.id) : -1; const row = { lab_id: '', title: '', hypothesis: '', method: '', results: [], conclusion: '', shared: false, ...(i >= 0 ? db.reports[i] : { id: uid(), created_at: nowISO() }), ...r, user_id: me.id, updated_at: nowISO() }; if (i >= 0) db.reports[i] = row; else db.reports.push(row); save(); return row; }),
    deleteReport: id => run(() => { need(); db.reports = (db.reports || []).filter(x => !(x.id === id && x.user_id === me.id)); save(); }),
    // ---- Teacher challenges, auto-grading and badges
    listChallenges: classId => run(() => { need(); const mem = teaches(classId) || db.class_members.some(m => m.class_id === classId && m.user_id === me.id); if (!mem) return [];
      return (db.challenges || []).filter(c => c.class_id === classId).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(c => { const k = (db.challenge_keys || []).find(x => x.challenge_id === c.id) || {}; return teaches(classId) ? { ...c, key: k } : c; }); }),
    saveChallenge: c => run(() => { need('staff'); db.challenges = db.challenges || []; db.challenge_keys = db.challenge_keys || []; const { key = {}, ...f } = c; let row;
      const i = db.challenges.findIndex(x => x.id === f.id); if (i >= 0) { row = db.challenges[i] = { ...db.challenges[i], ...f }; } else { row = { kind: 'number', unit: '', points: 10, badge: '', target: '', due_date: null, instructions: '', lab_id: '', ...f, id: uid(), created_by: me.id, created_at: nowISO() }; db.challenges.push(row); }
      db.challenge_keys = db.challenge_keys.filter(k => k.challenge_id !== row.id).concat([{ challenge_id: row.id, answer: key.answer ?? null, tolerance: +key.tolerance || 0, mission: key.mission || '' }]); save(); return row; }),
    deleteChallenge: id => run(() => { need('staff'); db.challenges = (db.challenges || []).filter(c => c.id !== id); db.challenge_submissions = (db.challenge_submissions || []).filter(s => s.challenge_id !== id); save(); }),
    submitChallenge: (id, { value = '', report_id = null, mission = '' } = {}) => run(() => { need(); const ch = (db.challenges || []).find(c => c.id === id); if (!ch) throw new Error('Challenge not found');
      if (!teaches(ch.class_id) && !db.class_members.some(m => m.class_id === ch.class_id && m.user_id === me.id)) throw new Error('You are not in this class');
      const k = (db.challenge_keys || []).find(x => x.challenge_id === id) || {}; let passed = null, score = null;
      if (ch.kind === 'number') { const v = parseFloat(String(value).replace(',', '.')); if (!isFinite(v)) throw new Error('Type a number'); passed = k.answer != null && Math.abs(v - k.answer) <= Math.max(+k.tolerance || 0, 1e-9); score = passed ? ch.points : 0; }
      else if (ch.kind === 'mission') { const t = k.mission || ch.target; passed = !!t && mission === t; score = passed ? ch.points : 0; }
      else { if (!report_id || !(db.reports || []).some(r => r.id === report_id && r.user_id === me.id)) throw new Error('Attach one of your lab reports'); }
      db.challenge_submissions = db.challenge_submissions || []; db.challenge_submissions.push({ id: uid(), challenge_id: id, user_id: me.id, value: String(value || mission || '').slice(0, 200), report_id, passed, score, feedback: '', created_at: nowISO() });
      db.badges = db.badges || []; if (passed && ch.badge && !db.badges.some(b => b.user_id === me.id && b.challenge_id === id)) db.badges.push({ id: uid(), user_id: me.id, name: ch.badge, challenge_id: id, class_id: ch.class_id, awarded_at: nowISO() });
      save(); return { passed, score, badge: passed ? ch.badge : '' }; }),
    listChallengeSubmissions: classId => run(() => { need(); const ids = new Set((db.challenges || []).filter(c => c.class_id === classId).map(c => c.id)); return (db.challenge_submissions || []).filter(s => ids.has(s.challenge_id) && (teaches(classId) || s.user_id === me.id)); }),
    markSubmission: (id, score, passed, feedback = '') => run(() => { need('staff'); const s = (db.challenge_submissions || []).find(x => x.id === id); if (!s) throw new Error('Not found'); Object.assign(s, { score, passed, feedback });
      const ch = db.challenges.find(c => c.id === s.challenge_id); db.badges = db.badges || []; if (passed && ch && ch.badge && !db.badges.some(b => b.user_id === s.user_id && b.challenge_id === ch.id)) db.badges.push({ id: uid(), user_id: s.user_id, name: ch.badge, challenge_id: ch.id, class_id: ch.class_id, awarded_at: nowISO() }); save(); }),
    myBadges: () => run(() => { need(); return (db.badges || []).filter(b => b.user_id === me.id); }),
    // ---- Blog
    blogList: (username = null) => run(() => { const U = id => db.users.find(x => x.id === id) || {}; return (db.blog || []).filter(b => (b.published || (me && (b.user_id === me.id || seesUser(b.user_id)))) && (!username || U(b.user_id).username === String(username).toLowerCase())).sort((a, b) => b.created_at.localeCompare(a.created_at))
      .map(b => ({ id: b.id, title: b.title, excerpt: String(b.body).replace(/\s+/g, ' ').slice(0, 220), cover: b.cover, tags: b.tags, published: b.published, created_at: b.created_at, user_id: b.user_id, author_username: U(b.user_id).username, author_name: U(b.user_id).full_name, likes: (db.blog_likes || []).filter(l => l.post_id === b.id).length, comments: (db.blog_comments || []).filter(c => c.post_id === b.id).length })); }),
    blogGet: id => run(() => { const b = (db.blog || []).find(x => x.id === id); if (!b || !(b.published || (me && (b.user_id === me.id || seesUser(b.user_id))))) throw new Error('Post not found'); const U = i => db.users.find(x => x.id === i) || {}, cv = (db.cvs || []).find(c => c.user_id === b.user_id);
      return { ...b, author_username: U(b.user_id).username, author_name: U(b.user_id).full_name, author_photo: cv && cv.is_public ? cv.photo : '', likes: (db.blog_likes || []).filter(l => l.post_id === id).length, liked: !!me && (db.blog_likes || []).some(l => l.post_id === id && l.user_id === me.id),
        comments: (db.blog_comments || []).filter(c => c.post_id === id).sort((a, c) => a.created_at.localeCompare(c.created_at)).map(c => ({ ...c, author_name: U(c.user_id).full_name, author_username: U(c.user_id).username })) }; }),
    blogSave: b => run(() => { need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval'); db.blog = db.blog || []; const i = db.blog.findIndex(x => x.id === b.id); if (i >= 0 && db.blog[i].user_id !== me.id && !seesUser(db.blog[i].user_id)) throw new Error('Not your post');
      const row = { body: '', cover: '', tags: [], published: true, ...(i >= 0 ? db.blog[i] : { id: uid(), user_id: me.id, created_at: nowISO() }), ...b, updated_at: nowISO() }; if (!String(row.title || '').trim()) throw new Error('Give your post a title'); if (i >= 0) db.blog[i] = row; else db.blog.push(row); save(); return row; }),
    blogDelete: id => run(() => { need(); const b = (db.blog || []).find(x => x.id === id); if (!b || !(b.user_id === me.id || seesUser(b.user_id))) throw new Error('Not your post'); db.blog = db.blog.filter(x => x.id !== id); save(); }),
    blogLike: (id, on) => run(() => { need(); db.blog_likes = (db.blog_likes || []).filter(l => !(l.post_id === id && l.user_id === me.id)); if (on) db.blog_likes.push({ post_id: id, user_id: me.id }); save(); }),
    blogComment: (id, body) => run(() => { need(); const t = String(body || '').trim(); if (!t) throw new Error('Write a comment first'); db.blog_comments = db.blog_comments || []; const row = { id: uid(), post_id: id, user_id: me.id, body: t.slice(0, 1000), created_at: nowISO() }; db.blog_comments.push(row); save(); return row; }),
    blogDeleteComment: id => run(() => { need(); const c = (db.blog_comments || []).find(x => x.id === id); if (!c || !(c.user_id === me.id || seesUser(c.user_id))) throw new Error('Not allowed'); db.blog_comments = db.blog_comments.filter(x => x.id !== id); save(); }),
    finishSignup: code => run(() => { need(); if (me.role !== 'pending') return me.role; const c = db.classes.find(k => (k.code || '').toUpperCase() === String(code || '').trim().toUpperCase() && !k.archived);
      if (c) { me.role = 'student'; if (!db.class_members.some(m => m.class_id === c.id && m.user_id === me.id)) db.class_members.push({ class_id: c.id, user_id: me.id, role: 'student', joined_at: nowISO() }); save(); return 'student'; }
      const tc = (db.settings || {}).teacher_code; if (tc && tc.enabled !== false && String(code).trim().toUpperCase() === String(tc.code).toUpperCase()) { me.role = 'teacher'; save(); return 'teacher'; }
      throw new Error('That code is not right. Ask your teacher for your class code.'); }),
    authProviders: async () => ({}),
    accessToken: async () => '',
    googleSignIn: () => Promise.reject(new Error('Sign in with Google works on the live site, after the admin turns it on in Supabase (see SETUP.md).')),
    myCV: () => run(() => { need(); return (db.cvs || []).find(c => c.user_id === me.id) || null; }),
    saveCV: c => run(() => { need(); db.cvs = db.cvs || []; const i = db.cvs.findIndex(x => x.user_id === me.id); const row = { headline: '', bio: '', photo: '', skills: [], interests: '', links: [], is_public: false, ...(i >= 0 ? db.cvs[i] : {}), ...c, user_id: me.id, updated_at: nowISO() }; if (i >= 0) db.cvs[i] = row; else db.cvs.push(row); save(); return row; }),
    publicCV: username => run(() => {
      const u = db.users.find(x => x.username === String(username || '').toLowerCase().trim()); if (!u) return null; const cv = (db.cvs || []).find(c => c.user_id === u.id); if (!cv) return null;
      const mine = !!me && me.id === u.id; if (!cv.is_public && !mine && !seesUser(u.id)) return null;
      return { username: u.username, full_name: u.full_name, grade: u.grade, role: u.role, member_since: u.created_at, ...cv, labs_completed: db.progress.filter(p => p.user_id === u.id && p.completed).length,
        exams_passed: new Set(db.attempts.filter(a => a.user_id === u.id && a.passed).map(a => a.exam_id)).size,
        certificates: db.certificates.filter(c => c.user_id === u.id).map(c => ({ code: c.code, level: c.level, subject_id: c.subject_id, issued_at: c.issued_at })),
        projects: (db.projects || []).filter(x => x.user_id === u.id && (x.is_public || mine)).map(x => ({ id: x.id, kind: x.kind, title: x.title, notes: x.notes, updated_at: x.updated_at })),
        badges: (db.badges || []).filter(b => b.user_id === u.id).map(b => ({ name: b.name, awarded_at: b.awarded_at })),
        reports: (db.reports || []).filter(r => r.user_id === u.id && (r.shared || mine)).map(r => ({ id: r.id, title: r.title, lab_id: r.lab_id, updated_at: r.updated_at })),
        blog: (db.blog || []).filter(b => b.user_id === u.id && b.published).length };
    }),
    getSettings: () => run(() => { const st = { ...(db.settings || {}) }; if (!me || me.role !== 'admin') delete st.teacher_code; return st; }),
    saveSettings: (key, value) => run(() => { need('admin'); db.settings = { ...(db.settings || {}), [key]: value }; save(); }),
    aiUsage: () => run(() => { need('staff'); return []; }),
    ai: () => Promise.reject(new Error('The AI works on the live site once it is set up (see SETUP.md). In demo mode there is no AI connection.')),
    // ----- classes -----
    listClasses: () => run(() => { need(); return db.classes.filter(c => staffIn(schOf(c)) || (isEdu() && c.owner_id === me.id) || db.class_members.some(m => m.class_id === c.id && m.user_id === me.id)).map(c => ({ ...c, member_count: db.class_members.filter(m => m.class_id === c.id && m.role === 'student').length })).sort((a, b) => b.created_at.localeCompare(a.created_at)); }),
    getClass: id => run(() => {
      need(); const cls = db.classes.find(c => c.id === id); if (!cls || !(teaches(id) || db.class_members.some(m => m.class_id === id && m.user_id === me.id))) throw new Error('Class not found');
      const people = db.class_members.filter(m => m.class_id === id).map(m => { const u = db.users.find(x => x.id === m.user_id) || {}; return { user_id: m.user_id, full_name: u.full_name, username: teaches(id) ? u.username : '', grade: u.grade, role: m.role, joined_at: m.joined_at }; });
      const posts = db.class_posts.filter(p => p.class_id === id).sort((a, b) => b.created_at.localeCompare(a.created_at));
      const ids = new Set(posts.map(p => p.id)), mine = (db.person_blocks || []).filter(b => b.user_id === me.id).map(b => b.blocked_id), comments = db.post_comments.filter(c => ids.has(c.post_id) && (teaches(id) || !mine.includes(c.author_id))).sort((a, b) => a.created_at.localeCompare(b.created_at));
      return { cls, people, posts, comments, likes: (db.post_likes || []).filter(l => ids.has(l.post_id)), authors: Object.fromEntries(db.users.map(u => [u.id, u.full_name])) };
    }),
    likePost: (postId, on) => run(() => { need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval'); db.post_likes = (db.post_likes || []).filter(l => !(l.post_id === postId && l.user_id === me.id)); if (on) db.post_likes.push({ post_id: postId, user_id: me.id, created_at: nowISO() }); save(); }),
    rate: (type, id, stars, comment = '') => run(() => {
      need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval');
      stars = Math.round(+stars); if (!(stars >= 1 && stars <= 5)) throw new Error('Choose 1 to 5 stars');
      if (type === 'class' && !db.class_members.some(m => m.class_id === id && m.user_id === me.id && m.role === 'student')) throw new Error('Only students in this class can rate it');
      db.ratings = db.ratings || []; const r = db.ratings.find(x => x.target_type === type && x.target_id === id && x.user_id === me.id);
      if (r) Object.assign(r, { stars, comment: String(comment || '').trim().slice(0, 1000), updated_at: nowISO() });
      else db.ratings.push({ id: uid(), target_type: type, target_id: id, user_id: me.id, stars, comment: String(comment || '').trim().slice(0, 1000), created_at: nowISO(), updated_at: nowISO() });
      save(); return { stars };
    }),
    ratingSummary: (type, ids) => run(() => { need(); const out = {}; (db.ratings || []).filter(r => r.target_type === type && (!ids || ids.includes(r.target_id))).forEach(r => { const o = out[r.target_id] || (out[r.target_id] = { target_id: r.target_id, sum: 0, total: 0, mine: null }); o.sum += r.stars; o.total++; if (r.user_id === me.id) o.mine = r.stars; });
      return Object.values(out).map(o => ({ target_id: o.target_id, average: Math.round(10 * o.sum / o.total) / 10, total: o.total, mine: o.mine })); }),
    myRating: (type, id) => run(() => { need(); return (db.ratings || []).find(r => r.target_type === type && r.target_id === id && r.user_id === me.id) || null; }),
    ratingDetails: (type, id) => run(() => { need('staff'); return (db.ratings || []).filter(r => r.target_type === type && r.target_id === id).sort((a, b) => b.updated_at.localeCompare(a.updated_at)).map(r => { const u = db.users.find(x => x.id === r.user_id) || {}; return { full_name: u.full_name || '', grade: u.grade || '', stars: r.stars, comment: r.comment, updated_at: r.updated_at }; }); }),
    classLeaderboard: id => run(() => {
      need(); const c = db.classes.find(x => x.id === id); if (!c) return [];
      if (!teaches(id) && !(c.leaderboard !== false && db.class_members.some(m => m.class_id === id && m.user_id === me.id))) return [];
      return db.class_members.filter(m => m.class_id === id && m.role === 'student').map(m => {
        const u = db.users.find(x => x.id === m.user_id) || {}, labs = db.progress.filter(p => p.user_id === m.user_id && p.completed).length;
        const exams = new Set(db.attempts.filter(a => a.user_id === m.user_id && a.passed).map(a => a.exam_id)).size, certificates = db.certificates.filter(x => x.user_id === m.user_id).length, lessons = db.lesson_progress.filter(x => x.user_id === m.user_id).length;
        return { user_id: m.user_id, full_name: u.full_name || '', labs, exams, certificates, lessons, points: labs * 10 + exams * 20 + certificates * 30 + lessons * 5 };
      }).sort((a, b) => b.points - a.points || a.full_name.localeCompare(b.full_name));
    }),
    saveClass: c => run(() => { need('staff'); if (c.id && !teaches(c.id)) throw new Error('Not allowed'); if (c.id) { const i = db.classes.findIndex(x => x.id === c.id); db.classes[i] = { ...db.classes[i], ...c }; save(); return c.id; }
      const id = uid(), code = Array.from({ length: 6 }, () => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)]).join('');
      db.classes.push({ archived: false, ...c, id, code, owner_id: me.id, school_id: isEdu() ? null : mySchool(), created_at: nowISO() }); db.class_members.push({ class_id: id, user_id: me.id, role: 'teacher', joined_at: nowISO() }); save(); return id; }),
    deleteClass: id => run(() => { need('staff'); const pids = new Set(db.class_posts.filter(p => p.class_id === id).map(p => p.id)); db.classes = db.classes.filter(c => c.id !== id); db.class_members = db.class_members.filter(m => m.class_id !== id); db.class_posts = db.class_posts.filter(p => p.class_id !== id); db.post_comments = db.post_comments.filter(c => !pids.has(c.post_id)); db.post_likes = (db.post_likes || []).filter(l => !pids.has(l.post_id)); db.ratings = (db.ratings || []).filter(r => !(r.target_type === 'class' && r.target_id === id)); save(); }),
    resetClassCode: id => run(() => { need('staff'); const c = db.classes.find(x => x.id === id); c.code = Array.from({ length: 6 }, () => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)]).join(''); save(); return c.code; }),
    joinClass: code => run(() => { need(); if (me.role === 'pending') throw new Error('Your account is waiting for approval.'); const c = db.classes.find(x => x.code === String(code).trim().toUpperCase() && !x.archived); if (!c) throw new Error('No class has that code. Check it with your teacher.');
      const cs = schOf(c); if (cs && cs !== mySchool() && !isAdmin()) throw new Error('This class belongs to another school on Supademy. Ask your teacher.');
      if (!db.class_members.some(m => m.class_id === c.id && m.user_id === me.id)) db.class_members.push({ class_id: c.id, user_id: me.id, role: cs && staffIn(cs) ? 'teacher' : 'student', joined_at: nowISO() }); save(); return c; }),
    leaveClass: id => run(() => { need(); db.class_members = db.class_members.filter(m => !(m.class_id === id && m.user_id === me.id)); save(); }),
    addClassMembers: (id, userIds) => run(() => { need('staff'); userIds.forEach(u => { if (!db.class_members.some(m => m.class_id === id && m.user_id === u)) db.class_members.push({ class_id: id, user_id: u, role: 'student', joined_at: nowISO() }); }); save(); }),
    removeClassMember: (id, userId) => run(() => { need('staff'); db.class_members = db.class_members.filter(m => !(m.class_id === id && m.user_id === userId)); save(); }),
    savePost: p => run(() => { need('staff'); if (isEdu() && !ownsClass(p.class_id || (db.class_posts.find(x => x.id === p.id) || {}).class_id)) throw new Error('Not allowed'); if (p.id) { const i = db.class_posts.findIndex(x => x.id === p.id); db.class_posts[i] = { ...db.class_posts[i], ...p }; save(); return p.id; } const id = uid(); db.class_posts.push({ title: '', body: '', ref_id: '', link: '', due_date: null, ...p, id, author_id: me.id, created_at: nowISO() }); save(); return id; }),
    deletePost: id => run(() => { need('staff'); db.class_posts = db.class_posts.filter(p => p.id !== id); db.post_comments = db.post_comments.filter(c => c.post_id !== id); db.post_likes = (db.post_likes || []).filter(l => l.post_id !== id); save(); }),
    addComment: (postId, body) => run(() => { need(); db.post_comments.push({ id: uid(), post_id: postId, author_id: me.id, body: String(body).slice(0, 2000), created_at: nowISO() }); save(); }),
    deleteComment: id => run(() => { need(); const c = db.post_comments.find(x => x.id === id); if (c && (teaches((db.class_posts.find(p => p.id === c.post_id) || {}).class_id) || c.author_id === me.id)) db.post_comments = db.post_comments.filter(x => x.id !== id); save(); }),
    signup: d => run(() => {
      // the same rules as netlify/functions/signup.mjs
      const kind = ['student', 'teacher', 'educator', 'school', 'tutor', 'parent'].includes(d.as) ? d.as : 'student';
      const clean = x => String(x || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
      const username = String(d.username || '').toLowerCase().replace(/[^a-z0-9._-]+/g, '');
      const adult = kind !== 'student', full_name = String(d.full_name || '').trim();
      let role = 'student', independent = false, cls = null, request = null, school_id = null;
      if (kind === 'tutor' || kind === 'parent') { if ((db.settings[kind + '_signup'] || {}).enabled === false) throw new Error(kind === 'tutor' ? 'Sign-up for tutors is closed at the moment.' : 'Sign-up for parents is closed at the moment.'); role = kind; independent = true; }
      else if (kind === 'educator') { if ((db.settings.educator_signup || {}).enabled === false) throw new Error('Sign-up for independent teachers is closed at the moment.'); role = 'educator'; independent = true; }
      else if (kind === 'school') {
        if ((db.settings.school_signup || {}).enabled === false) throw new Error('School sign-up is closed at the moment. Please write to us instead.');
        const sc = d.school || {}; request = { school_name: String(sc.name || '').trim(), city: String(sc.city || '').trim(), region: String(sc.region || '').trim(), country: String(sc.country || '').trim(),
          students: parseInt(sc.students, 10) || null, contact_role: String(sc.role || '').trim(), phone: String(sc.phone || '').trim(), email: String(sc.email || '').trim(), message: String(sc.message || '').trim() };
        if (request.school_name.length < 2) throw new Error('Type the school\'s name.');
        if (!request.phone && !request.email) throw new Error('Give a phone number or an email address so we can reach you.');
        role = 'pending';
      } else if (kind === 'teacher') {
        const t = db.settings.teacher_code || {}; if (t.enabled === false) throw new Error('Teacher sign-up is closed. Ask your school admin to create your account.');
        const sc = (db.schools || []).find(x => x.slug === String(d.school || '').trim() && x.status === 'active') || null;
        if (!sc) throw new Error(d.school ? 'That school is not on Supademy.' : 'Choose your school.');
        const code = clean(d.code), sec = (db.school_secrets || {})[sc.id];
        const ok = !!code && !!sec && code === sec;
        if (code && !ok) throw new Error('That teacher code is not right. Check it with your school admin, or leave it empty to ask to join.');
        if (!ok && sc.teacher_requests === false) throw new Error(`${sc.name} adds teachers with its teacher code only. Ask your school admin for it.`);
        role = ok ? 'teacher' : 'pending'; school_id = sc.id;
      } else {
        if ((db.settings.signup || {}).enabled === false) throw new Error('Sign-up is closed. Ask your teacher to create your login.');
        if (clean(d.code)) { cls = db.classes.find(x => x.code === clean(d.code) && !x.archived); if (!cls) throw new Error('No class has that code. Check it with your teacher.'); independent = cls.school_id === null; school_id = schOf(cls); }
        else if (d.independent) independent = true;
        else throw new Error('Type the class code your teacher gave you, or choose to learn on your own.');
      }
      if (full_name.length < 2) throw new Error('Type your full name.');
      if (username.length < 3) throw new Error('Choose a username with at least 3 letters or numbers.');
      if (String(d.password || '').length < (adult ? 8 : 6)) throw new Error(`Choose a password with at least ${adult ? 8 : 6} characters.`);
      if (db.users.some(u => u.username === username)) throw new Error(`The username “${username}” is already taken.`);
      const u = { id: uid(), username, password: d.password, full_name, role, independent, school_id, grade: String(adult ? (d.subject || '') : (d.grade || '')).trim(), created_at: nowISO() };
      db.users.push(u);
      if (cls) db.class_members.push({ class_id: cls.id, user_id: u.id, role: 'student', joined_at: nowISO() });
      if (request) { db.school_requests = db.school_requests || []; db.school_requests.unshift({ id: uid(), user_id: u.id, contact_name: full_name, status: 'new', created_at: nowISO(), ...request }); }
      save(); return { ok: true, username, role, independent, class_name: cls ? cls.name : undefined, request: request ? true : undefined };
    }),
    aiModels: () => ok((db.settings.ai_models || STEM.DEFAULT_AI_MODELS).filter(m => m.enabled !== false && (!m.staff_only || isStaff()))),

    listCourses: () => run(() => { need(); return db.courses.filter(visibleTo).sort((a, b) => a.position - b.position); }),
    getCourse: id => run(() => { need(); const course = db.courses.find(c => c.id === id && visibleTo(c)); if (!course) throw new Error('Course not found');
      return { course, lessons: db.lessons.filter(l => l.course_id === id).sort((a, b) => a.position - b.position), assignments: db.assignments.filter(a => a.course_id === id && (a.published || staffIn(schOf(course)) || owns(course))).sort((a, b) => a.position - b.position) }; }),
    saveCourse: (course, lessons, assignments) => run(() => {
      need('course'); let id = course.id && db.courses.some(c => c.id === course.id) ? course.id : uid();
      if ((isEdu() || isTutor()) && db.courses.some(c => c.id === id && !owns(c))) throw new Error('You can only change your own courses');
      const fields = { title: course.title, subject_id: course.subject_id || '', grade: course.grade || '', description: course.description || '', color: course.color || '#1f3f99', published: !!course.published, position: course.position || 0, ...(course.logo !== undefined ? { logo: course.logo } : {}) };
      const i = db.courses.findIndex(c => c.id === id); if (i >= 0) db.courses[i] = { ...db.courses[i], ...fields }; else db.courses.push({ ...fields, id, created_by: me.id, school_id: isEdu() || isTutor() ? null : mySchool(), ...(isTutor() ? { tutor_id: me.id } : {}), created_at: nowISO() });
      const ls = lessons.map((l, k) => ({ id: l.id || uid(), course_id: id, position: k + 1, title: l.title, body: l.body || '', video_url: l.video_url || '', resources: l.resources || '', lab_id: l.lab_id || '', exam_id: l.exam_id || null, minutes: +l.minutes || 10 }));
      const keepL = new Set(ls.map(l => l.id));
      db.lesson_progress = db.lesson_progress.filter(p => p.course_id !== id || keepL.has(p.lesson_id));
      db.lessons = db.lessons.filter(l => l.course_id !== id).concat(ls);
      const as = assignments.map((a, k) => ({ id: a.id || uid(), course_id: id, position: k + 1, title: a.title, instructions: a.instructions || '', due_date: a.due_date || null, points: +a.points || 10, published: a.published !== false, created_at: a.created_at || nowISO() }));
      const keepA = new Set(as.map(a => a.id));
      db.submissions = db.submissions.filter(s => { const a = db.assignments.find(x => x.id === s.assignment_id); return !a || a.course_id !== id || keepA.has(s.assignment_id); });
      db.assignments = db.assignments.filter(a => a.course_id !== id).concat(as);
      save(); return id;
    }),
    deleteCourse: id => run(() => { need('course'); if (isTutor() && !db.courses.some(c => c.id === id && owns(c))) throw new Error('Not allowed'); const ls = new Set(db.lessons.filter(l => l.course_id === id).map(l => l.id)), as = new Set(db.assignments.filter(a => a.course_id === id).map(a => a.id));
      db.courses = db.courses.filter(c => c.id !== id); db.lessons = db.lessons.filter(l => !ls.has(l.id)); db.lesson_progress = db.lesson_progress.filter(p => !ls.has(p.lesson_id)); db.assignments = db.assignments.filter(a => !as.has(a.id)); db.submissions = db.submissions.filter(s => !as.has(s.assignment_id)); save(); }),
    myLessonProgress: () => run(() => { need(); return db.lesson_progress.filter(p => p.user_id === me.id); }),
    allLessonProgress: () => run(() => { need('course'); return db.lesson_progress.filter(l => db.courses.some(c => c.id === l.course_id && (staffIn(schOf(c)) || owns(c)))); }),
    completeLesson: (lessonId, courseId) => run(() => { need(); if (!db.lesson_progress.some(p => p.user_id === me.id && p.lesson_id === lessonId)) db.lesson_progress.push({ user_id: me.id, lesson_id: lessonId, course_id: courseId, completed_at: nowISO() }); save(); }),
    uncompleteLesson: lessonId => run(() => { need(); db.lesson_progress = db.lesson_progress.filter(p => !(p.user_id === me.id && p.lesson_id === lessonId)); save(); }),
    getAssignment: id => run(() => { need(); const assignment = db.assignments.find(a => { const c = db.courses.find(x => x.id === a.course_id); return a.id === id && !!c && (staffIn(schOf(c)) || owns(c) || (a.published && visibleTo(c))); }); if (!assignment) throw new Error('Assignment not found'); return { assignment, course: db.courses.find(c => c.id === assignment.course_id) }; }),
    mySubmissions: () => run(() => { need(); return db.submissions.filter(s => s.user_id === me.id); }),
    submissionsFor: aid => run(() => { need('course'); if (isTutor() && !owns(courseOf(aid))) return []; return db.submissions.filter(s => s.assignment_id === aid); }),
    allSubmissions: () => run(() => { need('course'); return db.submissions.filter(s => db.assignments.some(a => a.id === s.assignment_id && db.courses.some(c => c.id === a.course_id && (staffIn(schOf(c)) || owns(c))))); }),
    countUngraded: () => run(() => { need('course'); return db.submissions.filter(s => s.grade == null && db.assignments.some(a => a.id === s.assignment_id && db.courses.some(c => c.id === a.course_id && (staffIn(schOf(c)) || owns(c))))).length; }),
    // demo photos are kept as data addresses inside the hand-in itself
    handInUrl: async path => path,
    submitAssignment: (aid, answer, photos = {}) => run(() => { need(); const tc = courseOf(aid); if (tc.tutor_id && !visibleTo(tc)) throw new Error('You do not have a place in this course'); let s = db.submissions.find(x => x.assignment_id === aid && x.user_id === me.id);
      if (s && s.grade != null) throw new Error('This assignment is already marked, so the answer cannot be changed.');
      const files = [...(photos.keep || (s && s.files) || []), ...(photos.add || []).map(p => p.data)];
      if (files.length > 4) throw new Error('Four photos is the most.');
      if (s) Object.assign(s, { answer, files, submitted_at: nowISO() }); else db.submissions.push({ id: uid(), assignment_id: aid, user_id: me.id, answer, files, submitted_at: nowISO(), grade: null, feedback: '', graded_at: null }); save(); }),
    gradeSubmission: (id, grade, feedback) => run(() => { need('course'); const s = db.submissions.find(x => x.id === id); if (isTutor() && !owns(courseOf(s.assignment_id))) throw new Error('Not allowed'); s.grade = grade; s.feedback = feedback; s.graded_at = nowISO(); s.graded_by = me.id; save(); }),

    listExams: () => run(() => { need(); return db.exams.filter(visibleTo).map(e => ({ ...e, question_count: db.questions.filter(q => q.exam_id === e.id).length })).sort((a, b) => b.created_at.localeCompare(a.created_at)); }),
    getExamForEdit: id => run(() => { need('staff'); return { exam: db.exams.find(e => e.id === id), questions: db.questions.filter(q => q.exam_id === id).sort((a, b) => a.position - b.position) }; }),
    saveExam: (exam, qs) => run(() => {
      need('staff'); let id = exam.id;
      if (id && isEdu() && !db.exams.some(e => e.id === id && e.created_by === me.id)) throw new Error('You can only change your own exams');
      const fields = ['title', 'subject_id', 'grade', 'description', 'time_limit', 'pass_mark', 'max_attempts', 'published'];
      const clean = Object.fromEntries(fields.map(f => [f, exam[f]]));
      if (id) { const i = db.exams.findIndex(e => e.id === id); db.exams[i] = { ...db.exams[i], ...clean, updated_at: nowISO() }; }
      else { id = uid(); db.exams.push({ ...clean, id, created_by: me.id, school_id: isEdu() ? null : mySchool(), created_at: nowISO(), updated_at: nowISO() }); }
      const old = new Set(db.questions.filter(q => q.exam_id === id).map(q => q.id));   // a question keeps its id, so answers already given still count (as save_exam does)
      db.questions = db.questions.filter(q => q.exam_id !== id).concat(qs.map((q, i) => ({ id: old.delete(q.id) ? q.id : uid(), exam_id: id, position: i, question: q.question, options: q.options, answer: q.answer | 0, points: Math.max(0, q.points | 0) }))); save(); return id;
    }),
    deleteExam: id => run(() => { need('staff'); db.exams = db.exams.filter(e => e.id !== id); db.questions = db.questions.filter(q => q.exam_id !== id); db.attempts = db.attempts.filter(a => a.exam_id !== id); save(); }),
    getPaper: id => run(() => {
      need(); const e = db.exams.find(x => x.id === id); if (!e || !visibleTo(e)) throw new Error('This exam is not available');
      return { exam: e, attempts_used: db.attempts.filter(a => a.exam_id === id && a.user_id === me.id).length, questions: db.questions.filter(q => q.exam_id === id).sort((a, b) => a.position - b.position).map(q => ({ id: q.id, question: q.question, options: q.options, points: q.points })) };
    }),
    submitExam: (id, answers, started) => run(() => {
      need(); const e = db.exams.find(x => x.id === id); if (!e || !e.published) throw new Error('This exam is not available');
      const used = db.attempts.filter(a => a.exam_id === id && a.user_id === me.id).length;
      if (e.max_attempts > 0 && used >= e.max_attempts) throw new Error('You have no attempts left for this exam');
      const show = e.max_attempts === 0 || used + 1 >= e.max_attempts; let s = 0, m = 0; const detail = [], key = {};
      db.questions.filter(q => q.exam_id === id).sort((a, b) => a.position - b.position).forEach(q => {
        const a = answers[q.id] === undefined || answers[q.id] === '' ? null : +answers[q.id]; const c = a !== null && a === q.answer;
        m += q.points; if (c) s += q.points; detail.push({ id: q.id, chosen: a, correct: c }); if (show) key[q.id] = q.answer; });
      const pct = m ? Math.round(1000 * s / m) / 10 : 0;
      const at = { id: uid(), exam_id: id, user_id: me.id, answers, detail, score: s, max_score: m, percent: pct, passed: pct >= e.pass_mark, started_at: started, submitted_at: nowISO() };
      db.attempts.push(at); save(); return { ...at, answers_key: key };
    }),
    myAttempts: () => run(() => { need(); return db.attempts.filter(a => a.user_id === me.id); }),

    certStatus: userId => run(() => { need(); if (userId && userId !== me.id) need('staff'); return status(userId || me.id); }),
    claimCertificates: () => run(() => {
      need(); const st = status(me.id); let n = 0, all = true;
      const add = (sub, l) => { if (!db.certificates.find(c => c.user_id === me.id && c.subject_id === sub && c.level === l)) db.certificates.push({ id: uid(), user_id: me.id, subject_id: sub, level: l, code: code(sub, l), issued_at: nowISO() }); };
      st.forEach(s => { if (s.labs_total > 0) { n++; if (s.level < 2) all = false; for (let l = 1; l <= s.level; l++) add(s.subject_id, l); } });
      if (n && all) add('all', 1); save(); return db.certificates.filter(c => c.user_id === me.id);
    }),
    myCertificates: () => run(() => { need(); return db.certificates.filter(c => c.user_id === me.id); }),
    verifyCertificate: c => run(() => {
      const x = db.certificates.find(k => k.code.toUpperCase() === String(c).trim().toUpperCase()); if (!x) return { valid: false };
      const u = db.users.find(k => k.id === x.user_id) || {}; const s = db.subjects.find(k => k.id === x.subject_id);
      const first = u.age_band && u.age_band !== 'adult' ? String(u.full_name || '').trim().split(/\s+/)[0] : u.full_name, lab = db.labs.find(l => l.subject_id === x.subject_id && l.published);
      return { valid: true, full_name: first, kind: x.kind || (String(x.subject_id).startsWith('competition:') ? 'competition' : 'level'), signer: x.signer || '', lab_id: lab ? lab.id : null, sponsors: [], subject_id: x.subject_id, subject_name: s ? s.name : 'All subjects', level: x.level, issued_at: x.issued_at, code: x.code, ...(x.title ? { title: x.title, place: x.place, team: x.team } : {}) };
    }),

    listProfiles: () => run(() => { need('staff'); return db.users.filter(u => seesUser(u.id)).map(u => ({ ...pub(u), age_band: u.age_band || null })); }),
    allProgress: () => run(() => { need('staff'); return db.progress.filter(p => seesUser(p.user_id)); }),
    allAttempts: () => run(() => { need('staff'); return db.attempts.filter(a => db.exams.some(e => e.id === a.exam_id && (staffIn(schOf(e)) || e.created_by === me.id)) || seesUser(a.user_id)); }),
    allCertificates: () => run(() => { need('staff'); return db.certificates.filter(c => seesUser(c.user_id)); }),
    userProgress: id => run(() => { need('staff'); if (!seesUser(id)) return []; return db.progress.filter(p => p.user_id === id); }),
    userAttempts: id => run(() => { need('staff'); if (!seesUser(id)) return []; return db.attempts.filter(a => a.user_id === id); }),
    userCertificates: id => run(() => { need('staff'); if (!seesUser(id)) return []; return db.certificates.filter(c => c.user_id === id); }),

    manageUsers: body => run(() => {
      need('staff'); const admin = me.role === 'admin', sadmin = schoolAdmin();
      if (!admin && (isEdu() || !mySchool())) throw new Error('Only teachers of a school can manage accounts here.');
      const target = id => { const u = db.users.find(x => x.id === id); if (!u) throw new Error('User not found'); if (admin) return u;
        if (uSchool(u) !== mySchool()) throw new Error('You can only manage accounts of your own school'); if (u.role === 'admin') throw new Error('This account is managed by the Supademy team');
        if (u.role !== 'student' && !sadmin) throw new Error('Teachers can only manage student accounts'); return u; };
      const pw = () => ['lion', 'river', 'tana', 'atom', 'cell', 'volt', 'orbit', 'eagle'][Math.floor(Math.random() * 8)] + (1000 + Math.floor(Math.random() * 9000));
      const slug = s => String(s || '').toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '.').replace(/^\.+|\.+$/g, '').slice(0, 24) || 'student';
      if (body.action === 'create') {
        const created = [], failed = [];
        (body.users || []).forEach(u => {
          const full_name = String(u.full_name || '').trim(); if (!full_name) return failed.push({ full_name, error: 'Missing name' });
          let base = slug(u.username || full_name), name = base, i = 2;
          if (u.username && db.users.some(x => x.username === name)) return failed.push({ full_name, error: `Username ${name} is taken` });
          while (db.users.some(x => x.username === name)) name = base + i++;
          const password = u.password && u.password.length >= 6 ? u.password : pw();
          const role = admin && ['student', 'teacher', 'admin'].includes(u.role) ? u.role : sadmin && u.role === 'teacher' ? 'teacher' : 'student';
          const nu = { id: uid(), username: name, password, full_name, role, independent: false, school_id: admin && body.school_id ? body.school_id : mySchool(), grade: u.grade || '', created_at: nowISO() };
          db.users.push(nu); created.push({ id: nu.id, username: name, password, full_name, grade: nu.grade, role });
        });
        save(); return { created, failed };
      }
      if (body.action === 'reset') { const u = target(body.user_id); u.password = body.password && body.password.length >= 6 ? body.password : pw(); save(); return { username: u.username, password: u.password }; }
      if (body.action === 'update') { const u = target(body.user_id); if (typeof body.full_name === 'string') u.full_name = body.full_name.trim(); if (typeof body.grade === 'string') u.grade = body.grade.trim(); save(); return { ok: true }; }
      if (body.action === 'role') { need('admin'); if (body.user_id === me.id && body.role !== 'admin') throw new Error('You cannot remove your own admin role'); if (body.role === 'educator') target(body.user_id).independent = true; if (['teacher', 'admin'].includes(body.role)) target(body.user_id).independent = false; target(body.user_id).role = body.role; save(); return { ok: true }; }
      if (body.action === 'delete') { need('admin'); if (body.user_id === me.id) throw new Error('You cannot delete your own account'); db.users = db.users.filter(u => u.id !== body.user_id); ['progress', 'attempts', 'certificates', 'ratings', 'post_likes'].forEach(t => db[t] = (db[t] || []).filter(r => r.user_id !== body.user_id)); save(); return { ok: true }; }
      throw new Error('Unknown action');
    })
  };
}
/* @end-demo-only */

/* =================================================================== LIVE (Supabase) */
function liveStore() {
  let me = null;
  const loadLib = () => new Promise((res, rej) => {
    if (window.supabase) return res();
    const s = document.createElement('script'); s.src = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js';
    s.onload = res; s.onerror = () => { s.remove(); rej(new Error('The server cannot be reached. Check your internet, then try again.')); }; document.head.appendChild(s);
  });
  // That library comes from another server, and a screen can ask for something before it has arrived (a shared link to a public page, a slow
  // connection). Until the client exists, `sb` only notes what is asked of it, sb.from('news').select('*') say, and runs the note once it does,
  // so the screen waits and then shows the answer. If the library cannot be fetched, the next thing asked tries again.
  let connecting = null, restored = null, missed = false;
  const run = steps => connect().then(() => steps.reduce(([on, owner], x) => x.args ? [on.apply(owner, x.args)] : [on[x.key], on], [sb])[0]);
  const later = steps => new Proxy(function () {}, {
    get: (_, k) => k === 'then' || k === 'catch' || k === 'finally' ? (steps.some(x => x.args) ? (...a) => run(steps)[k](...a) : undefined)
      : typeof k === 'string' ? later([...steps, { key: k }]) : undefined,
    apply: (_, __, args) => later([...steps, { args }])
  });
  let sb = later([]);
  const connect = () => connecting || (connecting = loadLib().then(() => {
    // Two fixes for "the site gets stuck until I reload":
    //  - lock: supabase-js waits on a browser lock that can stay held after the tab sleeps; run the step directly instead.
    //  - fetch: every request gives up after 15 s instead of waiting forever on a bad connection.
    const timedFetch = (url, o = {}) => {
      const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), 15000);
      if (o.signal) { if (o.signal.aborted) ctl.abort(); else o.signal.addEventListener('abort', () => ctl.abort()); }
      return fetch(url, { ...o, signal: ctl.signal }).finally(() => clearTimeout(t));
    };
    sb = window.supabase.createClient(CFG.supabaseUrl, CFG.supabaseAnonKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, flowType: 'pkce', lock: async (name, wait, fn) => fn() },
      global: { fetch: timedFetch }
    });
    restored = (async () => {
      const { data } = await sb.auth.getSession(); await loadMe(data.session);
      sb.auth.onAuthStateChange(async (ev, session) => { if (ev === 'SIGNED_OUT' || ev === 'SIGNED_IN') { await loadMe(session); emit(me); } });
      if (missed && me) emit(me);   // start-up gave up without the library, so nothing else will pick the saved login up
    })();
    restored.catch(() => {});       // init() is told; a screen that asked first is not
  }, e => { connecting = null; missed = true; throw e; }));
  const q = async p => { const { data, error } = await p; if (error) throw new Error(error.message); return data; };
  const all = async build => { const out = []; for (let from = 0; ; from += 1000) { const rows = await q(build().range(from, from + 999)); out.push(...rows); if (rows.length < 1000) return out; } };
  const loadMe = async session => {
    if (!session) { me = null; return null; }
    const rows = await q(sb.from('profiles').select('*').eq('id', session.user.id));
    me = rows[0] || null; return me;
  };
  const rpc = (fn, args) => q(sb.rpc(fn, args));
  const oldProjects = e => /lab_id|listed|lab_projects|unlist_project|projects_kind_check/.test(String(e && e.message));
  let noSchoolWork = false;
  return {
    mode: 'live',
    _space: { sb: () => sb, me: () => me, q, rpc },              // for assets/js/space/store-space.js
    async init() { await connect(); await restored; return me; },
    async refreshMe() { const { data } = await sb.auth.getSession(); await loadMe(data.session); return me; },
    user: () => me,
    onChange: f => listeners.push(f),
    async signIn(username, password) {
      const raw = String(username).trim().toLowerCase(), email = raw.includes('@') ? raw : `${raw}@${CFG.loginDomain}`;
      STEM.lastLogin = { email, error: '' };
      const { data, error } = await sb.auth.signInWithPassword({ email, password });
      if (error) { STEM.lastLogin.error = error.message; throw new Error(/invalid/i.test(error.message) ? `Wrong username or password (tried ${email})` : error.message); }
      await loadMe(data.session);
      if (!me) { STEM.lastLogin.error = 'Logged in, but no profile row was found. Was the database set up BEFORE this user was created?'; await sb.auth.signOut(); throw new Error(STEM.lastLogin.error); }
      emit(me); return me;
    },
    // here: only this browser, for switching to another account; otherwise every device of the account
    async signOut(here) {
      let failed;
      try { ({ error: failed } = await sb.auth.signOut(here ? { scope: 'local' } : undefined)); } catch (e) { failed = e; }
      // With no network the library keeps the saved login, so the next reload would be signed in again: on a shared
      // computer, as the person who just left. Take it off this device all the same.
      const k = sb.auth.storageKey;
      if (failed && k) try { localStorage.removeItem(k); localStorage.removeItem(k + '-code-verifier'); } catch (e) {}
      me = null; emit(null);
    },
    async diag() {
      const out = { mode: 'live', project: '', loginDomain: CFG.loginDomain, keyLooksRight: /^eyJ/.test(CFG.supabaseAnonKey || '') || /^sb_publishable_/.test(CFG.supabaseAnonKey || ''), subjects: null, error: '' };
      try { out.project = new URL(CFG.supabaseUrl).host; } catch (e) { out.project = 'NOT A VALID URL: ' + CFG.supabaseUrl; }
      try { const { data, error } = await sb.from('subjects').select('id'); if (error) out.error = error.message; else out.subjects = data.length; } catch (e) { out.error = String(e.message || e); }
      return out;
    },

    getSubjects: () => q(sb.from('subjects').select('*').order('position')),
    saveSubject: s => q(sb.from('subjects').upsert(s)),
    deleteSubject: id => q(sb.from('subjects').delete().eq('id', id)),
    getLabs: () => q(sb.from('labs').select('*').order('position')),
    saveLab: l => q(sb.from('labs').upsert(l)),
    deleteLab: id => q(sb.from('labs').delete().eq('id', id)),
    getNews: schoolId => { let x = sb.from('news').select('*').order('date', { ascending: false }).limit(100); if (schoolId) x = x.eq('school_id', schoolId); return q(x); },   // no school: notices from Supademy and every school
    saveNews: n => { const { id, ...rest } = n; return id ? q(sb.from('news').update(rest).eq('id', id)) : q(sb.from('news').insert(rest)); },
    deleteNews: id => q(sb.from('news').delete().eq('id', id)),

    trackLab: (lab, subject, kind, secs, inter) => rpc('track_lab', { p_lab: lab, p_subject: subject, p_kind: kind, p_seconds: secs, p_interactions: inter }),
    myProgress: () => q(sb.from('lab_progress').select('*').eq('user_id', me.id)),
    completeCodeLab: lab => rpc('complete_code_lab', { p_lab: lab }),
    async getSettings() { const rows = await q(sb.from('app_settings').select('*')); return Object.fromEntries(rows.map(r => [r.key, r.value])); },
    async getBrand() { const rows = await q(sb.from('app_settings').select('value').eq('key', 'brand')); return { ...STEM.DEFAULT_BRAND, ...((rows[0] || {}).value || {}) }; },
    async getAbout() { try { const rows = await q(sb.from('app_settings').select('value').eq('key', 'about')); return { ...STEM.DEFAULT_ABOUT, ...((rows[0] || {}).value || {}) }; } catch (e) { return { ...STEM.DEFAULT_ABOUT }; } },
    async listTeam() { try { return await q(sb.from('team_members').select('*').order('position').order('name')); } catch (e) { return []; } },
    saveTeam: m => { const { id, created_at, ...f } = m; return id ? q(sb.from('team_members').update(f).eq('id', id).select().single()) : q(sb.from('team_members').insert(f).select().single()); },
    deleteTeam: id => q(sb.from('team_members').delete().eq('id', id)),
    // until 20270124120000 is applied the table has no lab_id and no listed: the studios go on saving without them
    listProjects: async () => { const ask = more => q(sb.from('projects').select('id,kind,title,notes,is_public,updated_at,created_at' + more).eq('user_id', me.id).order('updated_at', { ascending: false }));
      try { return await ask(',lab_id,listed'); } catch (e) { if (!oldProjects(e)) throw e; return ask(''); } },
    labProjects: async lab => { try { return await rpc('lab_projects', { p_lab: lab }); } catch (e) { if (!oldProjects(e)) throw e; return []; } },
    unlistProject: id => rpc('unlist_project', { p_id: id }),
    getProject: id => rpc('public_project', { p_id: id }),
    saveProject: async p => { const { id, owner, username, mine, created_at, user_id, can_unlist, ...f } = p; f.updated_at = new Date().toISOString();
      const put = row => id ? q(sb.from('projects').update(row).eq('id', id).select().single()) : q(sb.from('projects').insert(row).select().single());
      try { return await put(f); } catch (e) { if (!oldProjects(e)) throw e; if (f.kind === 'lab') throw new Error('Projects in this lab open after the next Supademy update'); const { lab_id, listed, ...old } = f; return put(old); } },
    deleteProject: id => q(sb.from('projects').delete().eq('id', id)),
    // ---- Lab reports
    listReports: () => q(sb.from('lab_reports').select('id,lab_id,title,shared,created_at,updated_at').eq('user_id', me.id).order('updated_at', { ascending: false })),
    getReport: id => rpc('public_report', { p_id: id }).then(r => { if (!r) throw new Error('Report not found'); return r; }),
    saveReport: r => { const { id, user_id, created_at, author_name, author_username, items, ...f } = r; f.updated_at = new Date().toISOString(); return id ? q(sb.from('lab_reports').update(f).eq('id', id).select().single()) : q(sb.from('lab_reports').insert(f).select().single()); },
    deleteReport: id => q(sb.from('lab_reports').delete().eq('id', id)),
    // ---- Teacher challenges, auto-grading and badges
    async listChallenges(classId) { const rows = await q(sb.from('challenges').select('*').eq('class_id', classId).order('created_at', { ascending: false }));
      if (me && ['teacher', 'admin'].includes(me.role) && rows.length) { const keys = await q(sb.from('challenge_keys').select('*').in('challenge_id', rows.map(r => r.id))); rows.forEach(r => { r.key = keys.find(k => k.challenge_id === r.id) || {}; }); } return rows; },
    async saveChallenge(c) { const { key = {}, id, created_at, created_by, ...f } = c; const row = id ? await q(sb.from('challenges').update(f).eq('id', id).select().single()) : await q(sb.from('challenges').insert(f).select().single());
      await q(sb.from('challenge_keys').upsert({ challenge_id: row.id, answer: key.answer ?? null, tolerance: +key.tolerance || 0, mission: key.mission || '' })); return row; },
    deleteChallenge: id => q(sb.from('challenges').delete().eq('id', id)),
    submitChallenge: (id, { value = '', report_id = null, mission = '' } = {}) => rpc('submit_challenge', { p_challenge: id, p_value: String(value || ''), p_report: report_id, p_mission: mission || '' }),
    async listChallengeSubmissions(classId) { const ch = await q(sb.from('challenges').select('id').eq('class_id', classId)); if (!ch.length) return []; return q(sb.from('challenge_submissions').select('*').in('challenge_id', ch.map(c => c.id)).order('created_at')); },
    markSubmission: (id, score, passed, feedback = '') => rpc('mark_submission', { p_id: id, p_score: score, p_passed: passed, p_feedback: feedback }),
    myBadges: () => q(sb.from('badges').select('*').eq('user_id', me.id)),
    // ---- Blog
    blogList: (username = null) => rpc('blog_list', { p_username: username }),
    blogGet: id => rpc('blog_get', { p_id: id }).then(r => { if (!r) throw new Error('Post not found'); return r; }),
    blogSave: b => { const { id, user_id, created_at, author_name, author_username, author_photo, likes, liked, comments, excerpt, ...f } = b; f.updated_at = new Date().toISOString(); return id ? q(sb.from('blog_posts').update(f).eq('id', id).select().single()) : q(sb.from('blog_posts').insert(f).select().single()); },
    blogDelete: id => q(sb.from('blog_posts').delete().eq('id', id)),
    blogLike: (id, on) => on ? q(sb.from('blog_likes').upsert({ post_id: id, user_id: me.id })) : q(sb.from('blog_likes').delete().eq('post_id', id).eq('user_id', me.id)),
    blogComment: (id, body) => q(sb.from('blog_comments').insert({ post_id: id, body: String(body).trim().slice(0, 1000) }).select().single()),
    blogDeleteComment: id => q(sb.from('blog_comments').delete().eq('id', id)),
    // Sign in with Google (Supabase OAuth). The admin turns Google on in Supabase → Authentication → Providers.
    finishSignup: code => rpc('finish_signup', { p_code: String(code || '').trim() }),
    // Which sign-in providers Supabase has switched on (public settings endpoint). Cached for the session.
    // The error {"code":400,"error_code":"validation_failed","msg":"Unsupported provider: provider is not enabled"}
    // comes from Supabase Auth when the site sends people to Google while Google is off in Supabase: we check first.
    async accessToken() { const { data } = await sb.auth.getSession(); return data.session ? data.session.access_token : ''; },
    async authProviders() {
      if (STEM._authProv) return STEM._authProv;
      const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), 6000);
      try { const r = await fetch(CFG.supabaseUrl + '/auth/v1/settings', { headers: { apikey: CFG.supabaseAnonKey }, signal: ctl.signal }); const j = r.ok ? await r.json() : {}; STEM._authProv = j.external || {}; }
      catch (e) { return {}; } finally { clearTimeout(t); }
      return STEM._authProv;
    },
    async googleSignIn() {
      const prov = await this.authProviders();
      if (!prov.google) throw new Error('Sign in with Google is not switched on for this site yet. Log in with your username and password, or ask the admin (SETUP.md, “Sign in with Google”).');
      try { sessionStorage.setItem('dscNext', 'welcome'); } catch (e) {}
      const { error } = await sb.auth.signInWithOAuth({ provider: 'google', options: { redirectTo: STEM.at.base(), queryParams: { prompt: 'select_account' } } });
      if (error) throw new Error(/not enabled|provider/i.test(error.message) ? 'Sign in with Google is not switched on for this site yet.' : error.message);
    },
    async myCV() { const rows = await q(sb.from('cv_profiles').select('*').eq('user_id', me.id)); return rows[0] || null; },
    saveCV: c => { const { user_id, ...f } = c; return q(sb.from('cv_profiles').upsert({ ...f, user_id: me.id, updated_at: new Date().toISOString() }).select().single()); },
    publicCV: username => rpc('public_cv', { p_username: username }),
    saveSettings: (key, value) => q(sb.from('app_settings').upsert({ key, value })),
    aiUsage: () => q(sb.from('ai_usage').select('*').eq('day', new Date().toISOString().slice(0, 10))),
    async aiModels() { try { return (await this.ai({ mode: 'models' })).models; } catch (e) { return STEM.DEFAULT_AI_MODELS.filter(m => !m.staff_only); } },
    async listClasses() {
      const cls = await q(sb.from('classes').select('*').order('created_at', { ascending: false }));
      const mem = cls.length ? await q(sb.from('class_members').select('class_id,role').in('class_id', cls.map(c => c.id))) : [];
      return cls.map(c => ({ ...c, member_count: mem.filter(m => m.class_id === c.id && m.role === 'student').length }));
    },
    async getClass(id) {
      const [cls] = await q(sb.from('classes').select('*').eq('id', id)); if (!cls) throw new Error('Class not found');
      const [people, posts] = await Promise.all([rpc('class_people', { p_class: id }), q(sb.from('class_posts').select('*').eq('class_id', id).order('created_at', { ascending: false }))]);
      const comments = posts.length ? await q(sb.from('post_comments').select('*').in('post_id', posts.map(p => p.id)).order('created_at')) : [];
      let likes = []; try { likes = posts.length ? await q(sb.from('post_likes').select('post_id,user_id').in('post_id', posts.map(p => p.id))) : []; } catch (e) { /* phase5.sql not run yet */ }
      return { cls, people, posts, comments, likes, authors: Object.fromEntries(people.map(p => [p.user_id, p.full_name])) };
    },
    likePost: (postId, on) => on ? q(sb.from('post_likes').upsert({ post_id: postId, user_id: me.id }, { onConflict: 'post_id,user_id', ignoreDuplicates: true })) : q(sb.from('post_likes').delete().eq('post_id', postId).eq('user_id', me.id)),
    rate: (type, id, stars, comment = '') => rpc('rate', { p_type: type, p_target: String(id), p_stars: Math.round(+stars), p_comment: comment || '' }),
    async ratingSummary(type, ids) { try { return (await rpc('rating_summary', { p_type: type, p_ids: ids ? ids.map(String) : null })).map(r => ({ ...r, average: +r.average })); } catch (e) { return []; } },
    async myRating(type, id) { const rows = await q(sb.from('ratings').select('*').eq('target_type', type).eq('target_id', String(id)).eq('user_id', me.id)); return rows[0] || null; },
    ratingDetails: (type, id) => rpc('rating_details', { p_type: type, p_target: String(id) }),
    async classLeaderboard(id) { try { return await rpc('class_leaderboard', { p_class: id }); } catch (e) { return []; } },
    async saveClass(c) { const { id, member_count, rating, ...f } = c; if (id) { await q(sb.from('classes').update(f).eq('id', id)); return id; } const rows = await q(sb.from('classes').insert(f).select('id')); return rows[0].id; },
    deleteClass: id => q(sb.from('classes').delete().eq('id', id)),
    resetClassCode: id => rpc('reset_class_code', { p_class: id }),
    joinClass: code => rpc('join_class', { p_code: code }),
    leaveClass: id => q(sb.from('class_members').delete().eq('class_id', id).eq('user_id', me.id)),
    addClassMembers: (id, userIds) => q(sb.from('class_members').upsert(userIds.map(u => ({ class_id: id, user_id: u, role: 'student' })), { onConflict: 'class_id,user_id', ignoreDuplicates: true })),
    removeClassMember: (id, userId) => q(sb.from('class_members').delete().eq('class_id', id).eq('user_id', userId)),
    async savePost(p) { const { id, ...f } = p; if (id) { await q(sb.from('class_posts').update(f).eq('id', id)); return id; } const rows = await q(sb.from('class_posts').insert(f).select('id')); return rows[0].id; },
    deletePost: id => q(sb.from('class_posts').delete().eq('id', id)),
    addComment: (postId, body) => q(sb.from('post_comments').insert({ post_id: postId, author_id: me.id, body: String(body).slice(0, 2000) })),
    deleteComment: id => q(sb.from('post_comments').delete().eq('id', id)),
    signup: d => callApi('/api/signup', d, '', 'The sign-up server'),
    listCourses: () => q(sb.from('courses').select('*').order('position')),
    // a student's classes, class posts, courses, assignments and lesson counts in one read; null when the database does not have it yet
    async mySchoolWork() {
      if (noSchoolWork) return null;
      try { return await rpc('my_school_work'); }
      catch (e) { if (!/PGRST202|does not exist|schema cache/i.test(String(e && e.message))) throw e; noSchoolWork = true; return null; }
    },
    async getCourse(id) {
      const [course] = await q(sb.from('courses').select('*').eq('id', id)); if (!course) throw new Error('Course not found');
      const [lessons, assignments] = await Promise.all([q(sb.from('lessons').select('*').eq('course_id', id).order('position')), q(sb.from('assignments').select('*').eq('course_id', id).order('position'))]);
      return { course, lessons, assignments };
    },
    async saveCourse(course, lessons, assignments) {
      const { logo, ...c } = course; const id = await rpc('save_course', { p_course: c, p_lessons: lessons, p_assignments: assignments });
      if (logo !== undefined) { try { await q(sb.from('courses').update({ logo }).eq('id', typeof id === 'string' ? id : (id && id.id) || course.id)); } catch (e) { /* phase6.sql not run yet */ } }
      return id;
    },
    deleteCourse: id => q(sb.from('courses').delete().eq('id', id)),
    myLessonProgress: () => q(sb.from('lesson_progress').select('*').eq('user_id', me.id)),
    allLessonProgress: () => all(() => sb.from('lesson_progress').select('*')),
    completeLesson: (lessonId, courseId) => q(sb.from('lesson_progress').upsert({ user_id: me.id, lesson_id: lessonId, course_id: courseId }, { onConflict: 'user_id,lesson_id', ignoreDuplicates: true })),
    uncompleteLesson: lessonId => q(sb.from('lesson_progress').delete().eq('user_id', me.id).eq('lesson_id', lessonId)),
    async getAssignment(id) {
      const [assignment] = await q(sb.from('assignments').select('*').eq('id', id)); if (!assignment) throw new Error('Assignment not found');
      const [course] = await q(sb.from('courses').select('*').eq('id', assignment.course_id)); return { assignment, course };
    },
    mySubmissions: () => q(sb.from('submissions').select('*').eq('user_id', me.id)),
    submissionsFor: aid => q(sb.from('submissions').select('*').eq('assignment_id', aid)),
    allSubmissions: () => all(() => sb.from('submissions').select('*')),
    async countUngraded() {   // counted from my own courses; a database without that update counts what I can see
      try { return Number(await rpc('my_ungraded_count')) || 0; } catch (e) { if (!/PGRST202|does not exist|schema cache/i.test(String(e && e.message))) throw e; }
      const { count, error } = await sb.from('submissions').select('id', { count: 'exact', head: true }).is('grade', null); if (error) throw new Error(error.message); return count || 0; },
    async handInUrl(path) { const r = await sb.storage.from('hand-ins').createSignedUrl(path, 900); if (r.error) throw r.error; return r.data.signedUrl; },
    // photos: { add: [{ blob }], keep: [paths already sent that stay], had: [paths sent before] }
    async submitAssignment(aid, answer, photos = {}) {
      const had = photos.had || [], files = [...(photos.keep || had)], add = photos.add || [];
      if (files.length + add.length > 4) throw new Error('Four photos is the most.');
      const bucket = () => sb.storage.from('hand-ins');
      for (const [i, p] of add.entries()) {
        const path = `${me.id}/${aid}/${Date.now()}-${i}.jpg`, up = await bucket().upload(path, p.blob, { contentType: 'image/jpeg' });
        // no bucket yet: the database update for photos has not been applied
        if (up.error) throw new Error(/not found/i.test(up.error.message) ? 'Photos are not switched on yet. Send your answer in words for now.' : up.error.message);
        files.push(path);
      }
      // the files column is only named when there is something to say about it, so typed answers work without the update
      const row = { assignment_id: aid, user_id: me.id, answer, ...(files.length || had.length ? { files } : {}) };
      const { error } = await sb.from('submissions').upsert(row, { onConflict: 'assignment_id,user_id' });
      if (error) throw new Error(/row-level|policy/i.test(error.message) ? 'This assignment is already marked, so the answer cannot be changed.' : error.message);
      const gone = had.filter(f => !files.includes(f));
      if (gone.length) { try { await bucket().remove(gone); } catch (e) { /* the row no longer points at them */ } }
    },
    gradeSubmission: (id, grade, feedback) => q(sb.from('submissions').update({ grade, feedback }).eq('id', id)),
    async ai(body) {
      const { data } = await sb.auth.getSession();
      return callApi(CFG.tutorApi, { lang: STEM.i18n ? STEM.i18n.lang : 'en', ...body }, data.session ? data.session.access_token : '', 'The AI tutor');
    },

    async listExams() {
      const exams = await q(sb.from('exams').select('*').order('created_at', { ascending: false }));
      if (me && ['teacher', 'admin'].includes(me.role)) {
        const qs = await all(() => sb.from('exam_questions').select('exam_id'));
        exams.forEach(e => e.question_count = qs.filter(x => x.exam_id === e.id).length);
      }
      return exams;
    },
    async getExamForEdit(id) {
      const [exam] = await q(sb.from('exams').select('*').eq('id', id));
      const questions = await q(sb.from('exam_questions').select('*').eq('exam_id', id).order('position'));
      return { exam, questions };
    },
    saveExam: (exam, qs) => rpc('save_exam', { p_exam: exam, p_questions: qs.map(x => ({ id: x.id, question: x.question, options: x.options, answer: x.answer, points: x.points })) }),
    deleteExam: id => q(sb.from('exams').delete().eq('id', id)),
    getPaper: id => rpc('get_exam_paper', { p_exam: id }),
    submitExam: (id, answers, started) => rpc('submit_exam', { p_exam: id, p_answers: answers, p_started: started }),
    myAttempts: () => q(sb.from('attempts').select('*').eq('user_id', me.id)),

    certStatus: userId => rpc('certificate_status', { p_user: userId || null }),
    claimCertificates: () => rpc('claim_certificates'),
    myCertificates: () => q(sb.from('certificates').select('*').eq('user_id', me.id)),
    verifyCertificate: c => rpc('verify_certificate', { p_code: c }),

    // age_band arrives with the Supademy foundation migration; older databases are read without it
    listProfiles: async () => { try { return await all(() => sb.from('profiles').select('id,username,full_name,role,grade,created_at,age_band,independent,school_id').order('full_name')); } catch (e) { if (!/age_band|independent|school_id/.test(e.message)) throw e; return all(() => sb.from('profiles').select('id,username,full_name,role,grade,created_at').order('full_name')); } },
    allProgress: () => all(() => sb.from('lab_progress').select('*')),
    allAttempts: () => all(() => sb.from('attempts').select('*')),
    allCertificates: () => all(() => sb.from('certificates').select('*')),
    userProgress: id => q(sb.from('lab_progress').select('*').eq('user_id', id)),
    userAttempts: id => q(sb.from('attempts').select('*').eq('user_id', id)),
    userCertificates: id => q(sb.from('certificates').select('*').eq('user_id', id)),

    async manageUsers(body) {
      const { data } = await sb.auth.getSession();
      return callApi(CFG.usersApi, body, data.session ? data.session.access_token : '', 'The account server');
    }  };
}

// Settings come from config.js, or (preferred) from Netlify via /api/config, so config.js can stay empty.
STEM.resolveConfig = async () => {
  if (window.STEM_TRY) return 'none';   // /try: the sample school, never the live settings
  if (CFG.supabaseUrl && CFG.supabaseAnonKey) return 'file';
  if (location.protocol === 'file:' || /claudeusercontent|claude\.ai/.test(location.host)) return 'none';
  // Fast start: settings saved on the last visit are used at once; Netlify is asked again in the background for next time.
  try {
    const c = JSON.parse(localStorage.getItem('dscCfg') || 'null');
    if (c && c.supabaseUrl && c.supabaseAnonKey) {
      CFG.supabaseUrl = c.supabaseUrl; CFG.supabaseAnonKey = c.supabaseAnonKey; if (c.loginDomain) CFG.loginDomain = c.loginDomain; if (c.schoolDomain) CFG.schoolDomain = c.schoolDomain;
      setTimeout(() => fetch('/api/config', { cache: 'no-store' }).then(r => r.ok && /json/.test(r.headers.get('content-type') || '') ? r.json() : null).then(n => {
        if (!n) return;
        if (STEM.errors) STEM.errors.set(n.errorReporting);
        if (n.supabaseUrl && n.supabaseAnonKey) localStorage.setItem('dscCfg', JSON.stringify({ supabaseUrl: n.supabaseUrl, supabaseAnonKey: n.supabaseAnonKey, loginDomain: n.loginDomain || '', schoolDomain: n.schoolDomain || '' }));
        else localStorage.removeItem('dscCfg');
      }).catch(() => {}), 3000);
      STEM.served = true;   // the settings came from the site's own server, so its preview-card addresses exist
      return 'cached';
    }
  } catch (e) {}
  try {
    const ctl = new AbortController(); const t = setTimeout(() => ctl.abort(), 3500);
    const r = await fetch('/api/config', { signal: ctl.signal, cache: 'no-store' }); clearTimeout(t);
    if (r.ok && /json/.test(r.headers.get('content-type') || '')) {
      const c = await r.json();
      if (STEM.errors) STEM.errors.set(c.errorReporting);
      if (c.supabaseUrl && c.supabaseAnonKey) {
        CFG.supabaseUrl = c.supabaseUrl; CFG.supabaseAnonKey = c.supabaseAnonKey; if (c.loginDomain) CFG.loginDomain = c.loginDomain; if (c.schoolDomain) CFG.schoolDomain = c.schoolDomain;
        try { localStorage.setItem('dscCfg', JSON.stringify({ supabaseUrl: c.supabaseUrl, supabaseAnonKey: c.supabaseAnonKey, loginDomain: c.loginDomain || '', schoolDomain: c.schoolDomain || '' })); } catch (e) {}
        STEM.served = true;
        return 'netlify';
      }
      try { localStorage.removeItem('dscCfg'); } catch (e) {}
      return 'none';
    }
  } catch (e) {}
  // Offline (installed app with no internet): use the settings saved on the last good visit, so the app does not fall back to demo mode.
  try {
    const c = JSON.parse(localStorage.getItem('dscCfg') || 'null');
    if (c && c.supabaseUrl && c.supabaseAnonKey) { CFG.supabaseUrl = c.supabaseUrl; CFG.supabaseAnonKey = c.supabaseAnonKey; if (c.loginDomain) CFG.loginDomain = c.loginDomain; return 'cached'; }
  } catch (e) {}
  return 'none';
};
// Demo mode is for development only: localhost, a file opened from disk, or the Claude preview.
STEM.demoAllowed = () => !!window.STEM_TRY || location.protocol === 'file:' || (CFG.demoHosts || []).includes(location.hostname) || /claudeusercontent|claude\.ai/.test(location.host);
// On the real site with no server settings (Netlify function down, or no internet on the first visit):
// the labs work, but no account, demo or real, can be used. Nothing pretends to work.
const unavailableStore = () => {
  const base = typeof demoStore === 'function' ? (demoStore() || {}) : {}, msg = 'The Supademy server cannot be reached right now, so logging in and saving are paused. The labs still work. Please try again later.';
  const ok = new Set(['getSubjects', 'getLabs', 'getBrand', 'getAbout', 'authProviders', 'accessToken', 'onChange', 'listTeam', 'refreshMe']);
  const keep = { mode: 'unavailable', init: async () => null, signOut: async () => {}, listTeam: async () => [], refreshMe: async () => null, getAbout: async () => ({ ...STEM.DEFAULT_ABOUT }), getBrand: async () => (STEM.brand ? STEM.brand.get() : {}), authProviders: async () => ({}), accessToken: async () => '', onChange: () => () => {}, getSubjects: async () => [], getLabs: async () => [] };
  return new Proxy(base, { get(t, k) { if (k in keep) return keep[k]; if (ok.has(k) || typeof t[k] !== 'function') return t[k]; return () => Promise.reject(new Error(msg)); } });
};
STEM.makeStore = () => (!window.STEM_TRY && CFG.supabaseUrl && CFG.supabaseAnonKey ? liveStore() : STEM.demoAllowed() ? demoStore() : unavailableStore());
/* ---------- The same read, asked once ---------- */
// A screen is made of parts that each want the classes, the work and the progress. Those reads are shared: the database is asked once and each
// part gets its own copy. They are forgotten after ten seconds, when the next screen is drawn, when a live update arrives, on signing in or out,
// and as soon as anything that is not a read is called.
const SHARED_READS = ['listClasses', 'getClass', 'listCourses', 'getCourse', 'listExams', 'listProjects', 'listCompetitions', 'mySchoolWork', 'nextUp', 'myLiveClasses',
  'mySubmissions', 'myAttempts', 'myProgress', 'myLessonProgress', 'myCertificates', 'myFamily', 'familySchool'];
const CHANGES_NOTHING = /^(get|list|all|next|unread|search|incoming|my|count|can)[A-Z]|^(familySchool|markNoticesRead|noticeReadCounts|setMyLanguage|accessToken|authProviders|refreshMe|onChange)$/;
STEM.shareReads = (s, keep = 10000) => {
  const held = new Map(), forget = () => held.clear();
  const copy = v => v === null || typeof v !== 'object' ? v : typeof structuredClone === 'function' ? structuredClone(v) : JSON.parse(JSON.stringify(v));
  Object.keys(s).forEach(name => {
    const f = s[name];
    if (typeof f !== 'function' || name[0] === '_') return;
    if (SHARED_READS.includes(name)) s[name] = (...a) => {
      const key = name + JSON.stringify(a);
      let e = held.get(key);
      if (!e || Date.now() > e.until) {
        e = { until: Infinity }; held.set(key, e);
        e.p = new Promise(done => done(f.apply(s, a))).then(v => { e.until = Date.now() + keep; return v; }, err => { if (held.get(key) === e) held.delete(key); throw err; });
      }
      return e.p.then(copy);
    };
    else if (!CHANGES_NOTHING.test(name)) s[name] = (...a) => { forget(); const r = f.apply(s, a); if (r && typeof r.then === 'function') r.then(forget, forget); return r; };
  });
  if (s.onChange) s.onChange(forget);
  STEM.forgetReads = forget;
  return s;
};
STEM.levelFor = levelFor;
STEM.COMPLETE = { seconds: COMPLETE_SECONDS, interactions: COMPLETE_INTERACTIONS };
})();
