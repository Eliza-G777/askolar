/* Askolar 2.0: a dropdown for each product in the top bar, like the Labs menu.
   Each shows what is inside the product, for this person (guest, student, teacher, parent, tutor), and one live card. */
(() => {
const { E } = STEM.ui, ico = n => STEM.ico ? STEM.ico(n) : '';
const me = () => STEM.state.user;
const row = ([href, icon, title, line]) => `<a class="pmrow" href="${href}"><span class="pmi">${ico(icon)}</span><span><b>${E(title)}</b><small>${E(line)}</small></span></a>`;
const MENUS = {
  academy: u => ({ color: '#4f46e5', title: 'Learn', line: 'Courses, classes, assignments, exams and the AI tutor.',
    items: !u ? [['#academy', 'academy', 'How Learn works', 'Classes, courses and exams in one place'], ['#signup', 'key', 'Join a class', 'Use the code from your teacher'], ['#learn', 'book', 'Courses', 'Lessons with labs and quizzes'], ['#exams', 'edit', 'Exams', 'Marked at once, with feedback']]
      : ['teacher', 'admin', 'educator'].includes(u.role) ? [['#classes', 'users', 'My classes', 'Students, codes and class posts'], ['#learn', 'book', 'Courses and lectures', 'Weeks of lectures, slides, recordings and Q&A'], ['#lectures', 'megaphone', 'Lectures this week', 'Your timetable of lectures and tutorials'], ['#exams', 'edit', 'Exams', 'Build, publish and read results'], ['#my/academy/gradebook', 'chart', 'Gradebook', 'Every mark in one table'], ['#my/academy/marking', 'check', 'Marking', 'Work waiting for you']]
      : [['#my/academy/assignments', 'file', 'Assignments', 'Everything your teachers set'], ['#classes', 'users', 'My classes', 'Join with a code'], ['#learn', 'book', 'Courses', 'Lectures, slides, labs and quizzes'], ['#lectures', 'megaphone', 'Lectures this week', 'What is on, day by day'], ['#exams', 'edit', 'Exams', 'Practise and get your marks'], ['#my/academy/grades', 'chart', 'Grades', 'Your marks and feedback']],
    feature: `<b>${ico('spark')} AI tutor in every lesson</b><p>Stuck? Ask for a hint. It guides you; it does not do the work for you.</p>` }),
  create: u => ({ color: '#ea580c', title: 'Studio', line: 'Build things: code, projects and your portfolio.',
    items: [['#code', 'code', 'Code playground', 'Python, JavaScript, web pages and SQL'], [u ? '#my/studio/studios' : '#studio', 'cube', 'Project studios', 'Circuits, models and maths you can save'], ['#ai', 'spark', 'AI studio', 'Ideas, practice and explanations'], [u ? '#my/studio/projects' : '#studio', 'folder', 'My projects', 'Drafts and published work'], [u ? '#profile' : '#studio', 'user', 'Portfolio', 'Show what you made']],
    feature: `<pre class="pmcode">for n in range(1, 6):\n    print(n, n * n)</pre><a class="pmgo" href="#code">Try it ${ico('arrow')}</a>` }),
  explore: u => ({ color: '#e11d48', title: 'Explore', line: 'Learning with other people.',
    items: [[u ? '#my/challenges/competitions' : '#competitions', 'trophy', 'Competitions', 'Quizzes and hackathons, for you or your school'], [u ? '#my/tutors' : '#tutors', 'search', u && u.role === 'tutor' ? 'My tutoring' : 'Tutors', 'Checked tutors, online or at home'], [u ? '#my/community/clubs' : '#community', 'users', 'Clubs', 'Science, coding, debate and more'], [u ? '#my/community' : '#community', 'list', 'Community', 'Stories and posts from learners'], ['#schools', 'school', 'Schools', 'Every school on Askolar']],
    feature: '<div class="pmlive" data-live="comp"><p class="note">Loading competitions…</p></div>' }),
  school: u => ({ color: '#0f766e', title: 'School', line: 'A school’s own space on Askolar.',
    items: (u && u.role === 'parent') ? [['#my/family', 'users', 'My children', 'Marks, attendance and report cards'], ['#my/family/link', 'link', 'Link a child', 'With the family code from the school'], ['#schools', 'school', 'Schools', 'Every school on Askolar']]
      : (u && STEM.state.mySchool) ? [['#my/school', 'school', STEM.state.mySchool.name, STEM.state.mySchool.admin ? 'Run your school' : 'Your school portal'], ['#my/school/calendar', 'calendar', 'Calendar', 'Terms, exams and events'], ['#my/school/notices', 'megaphone', 'Notices', 'News from the school'], ['#s/' + STEM.state.mySchool.slug, 'globe', 'The school’s website', 'What visitors see'], ['#schools', 'school', 'Other schools', 'Every school on Askolar']]
      : [['#schools', 'school', 'Find your school', 'Its website, notices and login'], ['#signup-school', 'plus', 'Bring your school', 'Attendance, grades, report cards, parents'], ['#login', 'key', 'School login', 'Students, teachers and admins']],
    feature: `<b>${ico('school')} Run the whole school</b><p>Terms, sections, attendance, gradebook, report cards and parents, with a website for every school.</p>` })
};
// parts of Explore that the Askolar team switched off are left out
const off = href => { const st = id => STEM.products.state(id) === 'off'; return (/tutor/.test(href) && st('tutors')) || (/compet|challenge/.test(href) && st('challenges')) || (/communit|club/.test(href) && st('community')); };
STEM.productMenu = (id, u = me()) => { const m = MENUS[id] && MENUS[id](u); if (!m) return ''; m.items = m.items.filter(([h]) => !off(h)); if (id === 'explore' && STEM.products.state('challenges') === 'off') m.feature = '';
  return `<div class="pmwrap" style="--pc:${m.color}"><div class="pmhead"><b>${E(m.title)}</b><small>${E(m.line)}</small></div><div class="pmgrid"><div class="pmlist">${m.items.map(row).join('')}</div><div class="pmfeat">${m.feature}</div></div></div>`; };
// live parts, filled the first time a menu opens
STEM.productMenuFill = async box => { const live = box.querySelector('.pmlive[data-live="comp"]'); if (!live || live.dataset.done) return; live.dataset.done = '1';
  let list = []; try { list = (await STEM.store.listCompetitions()).filter(c => STEM.competitionPhase && STEM.competitionPhase(c) === 'open'); } catch (e) {}
  live.innerHTML = list.length ? `<b>${ico('trophy')} Open now</b>${list.slice(0, 2).map(c => `<a class="pmcomp" href="#competition/${E(c.id)}" style="--cc:${E(c.color)}"><span>${E(c.subject || 'Any subject')}</span><b>${E(c.title)}</b><small>${c.entrants} joined</small></a>`).join('')}<a class="pmgo" href="#competitions">Every competition ${ico('arrow')}</a>`
    : `<b>${ico('trophy')} Competitions</b><p>New competitions are on the way. Schools can run their own.</p><a class="pmgo" href="#competitions">See them ${ico('arrow')}</a>`; };
})();
