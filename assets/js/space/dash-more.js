/* Dashboards, part 2: Askolar Tutors (preview), Askolar Projects, Askolar Challenges, Askolar Community and Administration. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages = STEM.appPages || {};
const add = (app, key, render) => { (P[app] = P[app] || {})[key] = render; };
const me = () => STEM.state.user, staff = () => ui.isStaff();
// links that open a class on a given tab: <a href="#class-…" data-classtab="challenges">
document.addEventListener('click', e => { const a = e.target.closest('a[data-classtab]'); if (a) try { sessionStorage.setItem('branaClassTab', a.dataset.classtab); } catch (er) {} });

/* ---------- Askolar Tutors: designed, not switched on ---------- */
const tutorCard = (n, s, a, r) => `<div class="tcard"><span class="avatar" aria-hidden="true">${n.split(' ').map(x => x[0]).join('')}</span><div><b>${n}</b><small>${s}</small><small>${a}</small></div><span class="tprice">${r}</span></div>`;
add('tutors', 'overview', async el => {
  el.innerHTML = D.head('Askolar Tutors', 'Home and online tutoring for kindergarten to grade 12, with guardians in charge and every tutor checked.', D.chip('Opens in Phase 3', 'amber')) +
    `<div class="dgrid">${D.panel('What you will be able to do', `<ol class="steps"><li>Search by subject, grade, language and area: region, city, sub-city or neighbourhood.</li><li>Compare checked qualifications, prices in Birr and reviews from real lessons.</li><li>Request a trial, one lesson or weekly lessons, at home or online.</li><li>A parent or guardian approves every booking for a child.</li><li>Pay with telebirr, CBE Birr or a card. A booking is confirmed only when the payment is checked.</li></ol>`)}
      ${D.panel('Safety comes first', `<ul class="checks"><li>Every tutor is approved after a Fayda ID check, documents and a reference check.</li><li>The guardian and the tutor accept a safety agreement before a home visit.</li><li>A home address is shared only after a booking is confirmed, with that tutor only.</li><li>Messages stay on Askolar; phone numbers stay hidden until then.</li><li>Anyone can report a problem, and an admin reviews it.</li></ul>`)}</div>
    <section class="panel preview"><header><h3>Design preview</h3>${D.chip('Example screen, not real tutors')}</header><div class="pbody"><div class="tgrid" aria-hidden="true">
      ${tutorCard('Hana T.', 'Mathematics · Grades 9–12', 'Bahir Dar · home or online', '350 Br / h')}${tutorCard('Dawit M.', 'Physics · Grades 11–12', 'Adama · online', '300 Br / h')}
      ${tutorCard('Selam A.', 'English · Grades 5–8', 'Addis Ababa, Bole · home', '400 Br / h')}${tutorCard('Yonas K.', 'Chemistry · Grades 9–10', 'Gondar · home or online', '320 Br / h')}</div></div></section>`;
});

/* ---------- Askolar Projects ---------- */
const KIND = { circuit: ['Circuit design', 'circuit-studio', 'Physics'], cad: ['3D part (CAD)', 'cad-studio', 'Physics'], molecule: ['Chemistry brainstorm', 'molecule-studio', 'Chemistry'], dissection: ['Dissection notes', 'dissection-lab', 'Biology'], math: ['Calculus work', 'math-studio', 'Mathematics'], other: ['Project', '', ''] };
const projRow = p => { const k = KIND[p.kind] || KIND.other; return D.row({ href: '#project-' + p.id, icon: 'folder', title: p.title || 'Untitled project', sub: `${k[0]} · updated ${D.ago(p.updated_at)}`, side: p.is_public ? D.chip('Published', 'green') : D.chip('Draft') }); };
const projects = () => safe(() => store().listProjects(), []);
const IDEAS = { 'circuit-studio': ['A traffic light with three bulbs and a switch', 'Batteries in series and in parallel: which is brighter?', 'A night light that turns on with a sensor'],
  'cad-studio': ['A phone stand for the classroom', 'A gear for a model car', 'A name tag with your initials cut out'],
  'molecule-studio': ['Build every alkane up to octane and name them', 'Compare an alcohol and its carboxylic acid', 'Balance the combustion of methane'],
  'dissection-lab': ['Label the parts of the heart and their jobs', 'Follow the path of food through the digestive system', 'Compare a frog and a human'],
  'math-studio': ['The volume of a vase by rotating a curve', 'Approximate sin x with a Taylor series', 'Model a falling object with a slope field'] };
add('studio', 'projects', async el => {
  const list = await projects(), cv = await safe(() => store().myCV(), null);
  el.innerHTML = D.head('My projects', 'Make things in the studios, keep them as projects, and choose what goes on your portfolio.', '<a class="btn y sm" href="#my/studio/create">' + ico('plus') + ' New project</a>') +
    D.stats([{ label: 'Projects', value: list.length, icon: 'folder', href: '#my/studio/allprojects' }, { label: 'Published', value: list.filter(p => p.is_public).length, icon: 'check', tone: '#16a34a', href: '#my/studio/published' },
      { label: 'Drafts', value: list.filter(p => !p.is_public).length, icon: 'pen', tone: '#d97706', href: '#my/studio/drafts' }, { label: 'Portfolio', value: cv && cv.is_public ? 'Shared' : 'Private', icon: 'user', tone: '#7c3aed', href: '#profile' }]) +
    `<div class="dgrid">${D.panel('Recent projects', list.length ? D.rows(list.slice(0, 6).map(projRow)) : D.empty('No projects yet. Open a studio, make something and press Save.', '<a class="btn sm" href="#my/studio/create">Start a project</a>'), '<a href="#my/studio/allprojects">All →</a>')}
      ${D.panel('Start from a studio', `<div class="minis">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); return l ? `<a class="mini" href="#${E(l.id)}">${ico('cube')}<span><b>${E(l.title)}</b><small>${E(s.tag)}</small></span></a>` : ''; }).join('')}</div>`)}</div>
    ${D.panel('Who can see your work', `<p>Projects are <b>drafts</b> until you publish them on your profile. Your portfolio (profile and CV) is ${cv && cv.is_public ? '<b>shared</b>: anyone with the link can see it' : '<b>private</b>: only you and your teachers can see it'}. Visitors see a student’s first name and initial only.</p><a class="btn ghost sm" href="#profile">Manage my portfolio</a>`)}`;
});
const projList = filter => async el => {
  const all = await projects(), list = all.filter(filter.f);
  el.innerHTML = D.head(filter.t, filter.s, '<a class="btn y sm" href="#my/studio/create">' + ico('plus') + ' New project</a>') + (list.length ? `<div class="panel"><div class="scroll">${ui.table([
    { h: 'Project', v: p => `<a href="#project-${E(p.id)}"><b>${E(p.title || 'Untitled project')}</b></a>${p.notes ? `<br><small class="muted">${E(String(p.notes).slice(0, 90))}</small>` : ''}` },
    { h: 'Kind', v: p => E((KIND[p.kind] || KIND.other)[0]) }, { h: 'Status', v: p => p.is_public ? D.chip('Published', 'green') : D.chip('Draft') }, { h: 'Updated', v: p => E(D.ago(p.updated_at)) },
    { h: '', v: p => (KIND[p.kind] || KIND.other)[1] ? `<a class="btn ghost sm" href="#${E((KIND[p.kind] || KIND.other)[1])}">Open the studio</a>` : '' }], list)}</div></div>`
    : D.empty(filter.e, '<a class="btn sm" href="#my/studio/create">Start a project</a>')) + (filter.k === 'mine' || filter.k === 'drafts' ? '<p class="note">To publish a project or delete it, use <a href="#profile">My profile</a>.</p>' : '');
};
add('studio', 'allprojects', projList({ k: 'mine', t: 'All my projects', s: 'Everything you saved from the studios.', f: () => true, e: 'No projects yet.' }));
add('studio', 'drafts', projList({ k: 'drafts', t: 'Drafts', s: 'Projects only you and your teachers can see.', f: p => !p.is_public, e: 'No drafts.' }));
add('studio', 'published', projList({ k: 'published', t: 'Published', s: 'Projects shown on your profile.', f: p => p.is_public, e: 'Nothing published yet. Publish a project from My profile.' }));
add('studio', 'create', async el => {
  el.innerHTML = D.head('Create a project', 'Choose what you want to make. The studio opens; press Save there and it becomes a project here.') + `<div class="subgrid">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); if (!l) return ''; const sb = subj(l.subject_id);
    return `<a class="subcard" href="#${E(l.id)}" style="--c:${E(sb.color)}"><span class="subtop">${ico('cube')}<b>${E(l.title)}</b></span><p>${E(l.blurb || '')}</p><span class="subfoot"><span>${E(s.tag)}</span><span>Start →</span></span></a>`; }).join('')}</div>`;
});
add('studio', 'templates', async el => {
  el.innerHTML = D.head('Project templates', 'Ideas to start from in each studio. Pick one, open the studio and make it your own.') + `<div class="dgrid3">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); if (!l) return '';
    return D.panel(E(l.title), `<ul class="ideas">${(IDEAS[s.id] || []).map(i => `<li>${ico('spark')}<span>${E(i)}</span></li>`).join('')}</ul><a class="btn ghost sm" href="#${E(l.id)}">Open ${E(l.title)}</a>`, D.chip(s.tag)); }).join('')}</div>`;
});

/* ---------- Askolar Challenges ---------- */
const rows = () => STEM.challengeRows();
const KINDS = { value: 'Find a value', mission: 'Lab mission', report: 'Lab report' };
const chRow = (x, side) => D.row({ href: '#class-' + x.c.id, icon: 'trophy', tone: '#e11d48', title: x.ch.title, sub: `${x.c.name} · ${(STEM.state.labs.find(l => l.id === x.ch.lab_id) || {}).title || ''}${x.ch.due_date ? ' · due ' + D.date(x.ch.due_date) : ''}`, side });
const linkTab = html => html.replace(/<a href="#class-/g, '<a data-classtab="challenges" href="#class-');
const chTable = list => `<div class="panel"><div class="scroll">${linkTab(ui.table([{ h: 'Challenge', v: x => `<a href="#class-${E(x.c.id)}"><b>${E(x.ch.title)}</b></a>` }, { h: 'Class', v: x => E(x.c.name) },
  { h: 'Kind', v: x => D.chip(KINDS[x.ch.kind] || x.ch.kind) }, { h: 'Points', v: x => `<b>${+x.ch.points || 0}</b>` }, { h: 'Due', v: x => x.ch.due_date ? E(D.date(x.ch.due_date)) : '—' },
  { h: 'Status', v: x => x.passed ? D.chip('Passed', 'green') : x.waiting ? D.chip('Waiting for marking', 'amber') : x.mine.length ? D.chip('Try again', 'red') : D.chip('Not tried') }], list))}</div></div>`;
add('challenges', 'overview', async (el, u) => {
  if (staff()) return teacherChallenges(el);
  el.innerHTML = D.head('Challenges', 'Problems your teachers set inside the labs. Pass them to earn points and badges.') + ui.loading;
  const [list, badges, classes] = await Promise.all([rows(), safe(() => store().myBadges(), []), safe(() => store().listClasses(), [])]);
  const passed = list.filter(x => x.passed), open = list.filter(x => !x.passed && !x.waiting);
  const board = classes.length ? await safe(() => store().classLeaderboard(classes[0].id), []) : [];
  el.innerHTML = D.head('Challenges', 'Problems your teachers set inside the labs. Pass them to earn points and badges.') +
    `<div class="chero"><div><h3>Ready for the next one?</h3><p>${open.length ? `${open.length} challenge${open.length === 1 ? ' is' : 's are'} waiting in your classes.` : 'You have tried every challenge in your classes.'}</p>${open.length ? `<a class="btn y" data-classtab="challenges" href="#class-${E(open[0].c.id)}">Start “${E(open[0].ch.title)}” ${ico('arrow')}</a>` : '<a class="btn ghost" href="#my/studio/labs">Practise in the labs</a>'}</div>
      <div class="cstats"><div><b>${passed.reduce((a, x) => a + (+x.ch.points || 0), 0)}</b><span>points earned</span></div><div><b>${passed.length}</b><span>challenges passed</span></div><div><b>${badges.length}</b><span>badges</span></div></div></div>
    <div class="dgrid wide">${D.panel('Open challenges', open.length ? linkTab(D.rows(open.slice(0, 7).map(x => chRow(x, `<b class="pts">${+x.ch.points || 0} pts</b>`)))) : D.empty('Nothing open right now.'), '<a href="#my/challenges/available">All →</a>')}
      ${D.panel(`Leaderboard${classes.length ? ' · ' + E(classes[0].name) : ''}`, board.length ? `<ol class="board">${board.slice().sort((a, b) => b.points - a.points).slice(0, 8).map((b, i) => `<li class="${b.user_id === u.id ? 'me' : ''}"><span class="rank r${i + 1}">${i + 1}</span><span class="avatar sm" aria-hidden="true">${E((b.full_name || '?').split(' ').map(x => x[0]).join('').slice(0, 2))}</span><span class="bname">${E(b.full_name || 'Student')}</span><b>${b.points}</b></li>`).join('')}</ol>` : D.empty('Join a class to see its leaderboard.'), '<a href="#my/challenges/leaderboards">All →</a>')}</div>`;
});
const teacherChallenges = async el => {
  el.innerHTML = D.head('Challenges', 'Set challenges in any lab and review what students send.') + ui.loading;
  const list = await rows(), toReview = list.flatMap(x => x.all.filter(s => s.passed == null).map(s => ({ ...x, s })));
  el.innerHTML = D.head('Challenges', 'Set challenges in any lab and review what students send.', '<a class="btn y sm" href="#my/challenges/create">' + ico('plus') + ' Set a challenge</a>') +
    D.stats([{ label: 'Challenges set', value: list.length, icon: 'trophy', tone: '#e11d48' }, { label: 'Submissions', value: list.reduce((a, x) => a + x.all.length, 0), icon: 'inbox' },
      { label: 'Waiting for review', value: toReview.length, icon: 'check', tone: toReview.length ? '#dc2626' : '#16a34a', href: '#my/challenges/review' }, { label: 'Passed', value: list.reduce((a, x) => a + x.all.filter(s => s.passed).length, 0), icon: 'award', tone: '#16a34a' }]) +
    (list.length ? chTable(list) : D.empty('No challenges yet.', '<a class="btn sm" href="#my/challenges/create">Set a challenge</a>'));
};
const filtered = (t, s, f, e) => async el => { el.innerHTML = D.head(t, s) + ui.loading; const l = (await rows()).filter(f); el.innerHTML = D.head(t, s) + (l.length ? chTable(l) : D.empty(e, '<a class="btn ghost sm" href="#classes">My classes</a>')); };
add('challenges', 'available', filtered('Available challenges', 'Challenges you have not tried yet.', x => !x.mine.length, 'Nothing new. Your teachers add challenges inside your classes.'));
add('challenges', 'active', filtered('In progress', 'Challenges you tried but have not passed yet, and reports waiting for marking.', x => x.mine.length && !x.passed, 'Nothing in progress.'));
add('challenges', 'submissions', async el => {
  el.innerHTML = D.head('My submissions', 'Every answer and report you sent.') + ui.loading;
  const l = (await rows()).flatMap(x => x.mine.map(s => ({ ...x, s }))).sort((a, b) => String(b.s.created_at).localeCompare(String(a.s.created_at)));
  el.innerHTML = D.head('My submissions', 'Every answer and report you sent.') + (l.length ? `<div class="panel"><div class="scroll">${linkTab(ui.table([{ h: 'Challenge', v: x => `<a href="#class-${E(x.c.id)}"><b>${E(x.ch.title)}</b></a>` }, { h: 'Answer', v: x => x.s.report_id ? `<a href="#report-${E(x.s.report_id)}">Lab report</a>` : E(String(x.s.value ?? '')) + (x.ch.unit ? ' ' + E(x.ch.unit) : '') },
    { h: 'Result', v: x => x.s.passed == null ? D.chip('Waiting for marking', 'amber') : x.s.passed ? D.chip('Passed', 'green') : D.chip('Not passed', 'red') }, { h: 'Score', v: x => x.s.score != null ? String(x.s.score) : '—' }, { h: 'Sent', v: x => E(D.ago(x.s.created_at)) }], l))}</div></div>` : D.empty('You have not sent anything yet.', '<a class="btn sm" href="#my/challenges/available">See challenges</a>'));
});
add('challenges', 'results', async el => {
  el.innerHTML = D.head('Results', 'Marked challenges and what your teacher said.') + ui.loading;
  const l = (await rows()).flatMap(x => x.mine.filter(s => s.passed != null).map(s => ({ ...x, s })));
  el.innerHTML = D.head('Results', 'Marked challenges and what your teacher said.') + (l.length ? linkTab(D.panel(`${l.filter(x => x.s.passed).length} passed of ${l.length}`, D.rows(l.map(x => chRow(x, (x.s.passed ? D.chip('Passed', 'green') : D.chip('Not passed', 'red')) + (x.s.feedback ? `<small class="muted"> “${E(String(x.s.feedback).slice(0, 60))}”</small>` : '')))))) : D.empty('No results yet.'));
});
add('challenges', 'leaderboards', async (el, u) => {
  el.innerHTML = D.head('Leaderboards', 'Points from labs, lessons, exams and certificates, by class.') + ui.loading;
  const classes = await safe(() => store().listClasses(), []), boards = [];
  for (const c of classes) boards.push({ c, b: (await safe(() => store().classLeaderboard(c.id), [])).slice().sort((x, y) => y.points - x.points) });
  el.innerHTML = D.head('Leaderboards', 'Points from labs, lessons, exams and certificates, by class.') + (boards.length ? `<div class="dgrid">${boards.map(({ c, b }) => D.panel(E(c.name), b.length ? `<ol class="board">${b.map((x, i) => `<li class="${x.user_id === u.id ? 'me' : ''}"><span class="rank r${i + 1}">${i + 1}</span><span class="avatar sm" aria-hidden="true">${E((x.full_name || '?').split(' ').map(y => y[0]).join('').slice(0, 2))}</span><span class="bname">${E(x.full_name || 'Student')}</span><b>${x.points}</b></li>`).join('')}</ol>` : D.empty('This class has its leaderboard switched off, or no students yet.'))).join('')}</div>` : D.empty('Join a class to see its leaderboard.', '<a class="btn sm" href="#classes">My classes</a>')) + '<p class="note">Points: 10 a completed lab, 5 a lesson, 20 a passed exam, 30 a certificate.</p>';
});
add('challenges', 'achievements', async el => {
  const b = await safe(() => store().myBadges(), []);
  el.innerHTML = D.head('Badges', 'Badges you earned by passing challenges.') + (b.length ? `<div class="badges2">${b.sort((x, y) => String(y.awarded_at).localeCompare(String(x.awarded_at))).map(x => `<div class="badge2">${ico('award')}<b>${E(x.name)}</b><small>${E(D.date(x.awarded_at))}</small></div>`).join('')}</div>` : D.empty('No badges yet. Pass a challenge that gives a badge to earn your first.', '<a class="btn sm" href="#my/challenges/available">See challenges</a>')) +
    `<p class="note">Certificates for whole subjects are in <a href="#certificates">Askolar Studio → Achievements</a>.</p>`;
});
add('challenges', 'create', async el => {
  const classes = await safe(() => store().listClasses(), []);
  el.innerHTML = D.head('Set a challenge', 'Challenges live in a class: choose the class, then press “New challenge” on its Challenges tab.') + (classes.length ? `<div class="minis">${classes.map(c => `<a class="mini" data-classtab="challenges" href="#class-${E(c.id)}">${ico('users')}<span><b>${E(c.name)}</b><small>${+c.member_count || 0} students</small></span></a>`).join('')}</div>` : D.empty('Create a class first.', '<a class="btn sm" href="#classes">Create a class</a>')) +
    D.panel('Three kinds of challenge', `<ul class="checks"><li><b>Find a value</b>: students measure a number in a lab; the answer key stays on the server and marking is instant.</li><li><b>Lab mission</b>: students finish one of the lab’s built-in missions.</li><li><b>Lab report</b>: students write up the experiment and you mark it.</li></ul>`);
});
add('challenges', 'review', async el => {
  el.innerHTML = D.head('Review submissions', 'Lab reports and answers waiting for your decision.') + ui.loading;
  const l = (await rows()).flatMap(x => x.all.filter(s => s.passed == null).map(s => ({ ...x, s })));
  el.innerHTML = D.head('Review submissions', 'Lab reports and answers waiting for your decision.') + (l.length ? linkTab(D.panel(`${l.length} waiting`, D.rows(l.map(x => chRow(x, D.chip('Review', 'amber')))))) + '<p class="note">Open the class, then its Challenges tab, to mark each one.</p>' : D.empty('Nothing waiting for review.'));
});

/* ---------- Askolar Community ---------- */
add('community', 'feed', async el => {
  el.innerHTML = D.head('Community', 'Stories from students and teachers, and notices from the school and clubs.', '<a class="btn y sm" href="#write">' + ico('pen') + ' Write a story</a>') + ui.loading;
  const [posts, news] = await Promise.all([safe(() => store().blogList(null), []), safe(() => store().getNews(), [])]);
  const items = posts.filter(p => p.published).map(p => ({ at: p.created_at, html: `<article class="fitem"><span class="avatar" aria-hidden="true">${E((p.author_name || '?').split(' ').map(x => x[0]).join('').slice(0, 2))}</span><div><p class="fmeta"><b>${E(p.author_name || '')}</b> wrote a story · ${E(D.ago(p.created_at))}</p><h3><a href="#post-${E(p.id)}">${E(p.title)}</a></h3><p>${E(p.excerpt || '')}</p><p class="fmeta">${ico('star')} ${+p.likes || 0} likes · ${ico('message')} ${+p.comments || 0} comments</p></div></article>` }))
    .concat(news.map(n => ({ at: n.created_at || n.date, html: `<article class="fitem notice"><span class="avatar note" aria-hidden="true">${ico('megaphone')}</span><div><p class="fmeta"><b>Notice</b> · ${E(D.ago(n.created_at || n.date))}</p><h3>${E(n.title)}</h3><p>${E(String(n.body || '').slice(0, 220))}</p></div></article>` })))
    .sort((a, b) => String(b.at || '').localeCompare(String(a.at || ''))).slice(0, 20);
  el.innerHTML = D.head('Community', 'Stories from students and teachers, and notices from the school and clubs.', '<a class="btn y sm" href="#write">' + ico('pen') + ' Write a story</a>') +
    `<div class="fgrid"><div class="feed">${items.length ? items.map(i => i.html).join('') : D.empty('Nothing posted yet. Be the first to write a story.')}</div>
     <aside>${D.panel('Clubs', `<div class="minis one"><a class="mini" href="#community/${E(STEM.DEFAULT_CLUB.slug)}">${ico('users')}<span><b>${E(STEM.DEFAULT_CLUB.name)}</b><small>School club</small></span></a></div>`, '<a href="#my/community/clubs">All →</a>')}
       ${D.panel('Be kind and safe', '<ul class="checks"><li>Teachers check students’ posts.</li><li>Use the Report link if something is not right.</li><li>Never share a phone number or home address.</li></ul>')}</aside></div>`;
});
P.community.overview = P.community.feed;
add('community', 'clubs', async el => {
  const list = await safe(() => store().listCommunities(), [STEM.DEFAULT_CLUB]);
  el.innerHTML = D.head('Clubs', 'Clubs and groups on Askolar.') + `<div class="subgrid">${list.map(c => `<a class="subcard" href="#community/${E(c.slug)}" style="--c:#0891b2"><span class="subtop">${ico('users')}<b>${E(c.name)}</b>${c.name_am ? `<small lang="am">${E(c.name_am)}</small>` : ''}</span><p>${E(c.description)}</p><span class="subfoot"><span>${E(c.kind === 'club' ? 'School club' : 'Group')}</span><span>Open →</span></span></a>`).join('')}</div>` + '<p class="note">Joining clubs, discussions and events arrive in Phase 6. Until then, use the <a href="#club">join form on the notices page</a>.</p>';
});
add('community', 'mine', async (el, u) => {
  const list = await safe(() => store().blogList(u.username), []);
  el.innerHTML = D.head('My posts', 'Your stories, published and drafts.', '<a class="btn y sm" href="#write">' + ico('pen') + ' Write a story</a>') + (list.length ? `<div class="panel"><div class="scroll">${ui.table([{ h: 'Story', v: p => `<a href="#post-${E(p.id)}"><b>${E(p.title)}</b></a>` }, { h: 'Status', v: p => p.published ? D.chip('Published', 'green') : D.chip('Draft') },
    { h: 'Likes', v: p => String(+p.likes || 0) }, { h: 'Comments', v: p => String(+p.comments || 0) }, { h: 'Written', v: p => E(D.date(p.created_at)) }, { h: '', v: p => `<a class="btn ghost sm" href="#write-${E(p.id)}">Edit</a>` }], list)}</div></div>` : D.empty('You have not written anything yet.', '<a class="btn sm" href="#write">Write your first story</a>'));
});
const adminTab = (tab, title, sub) => async el => {
  const t = (STEM.adminTabs || []).find(x => x.key === tab);
  if (t && (ui.isAdmin() || t.staff)) { el.innerHTML = D.head(title || E(t.name), sub) + '<div class="atab"></div>'; return t.render(el.querySelector('.atab')); }
  try { sessionStorage.setItem('dscAdminTab', tab); } catch (e) {}
  const page = STEM.pages.find(p => p.name === 'admin'); await page.render(el);
  // the sidebar already lists every section, so the page's own tab bar goes
  const tb = el.querySelector('.tabs[role=tablist]'); if (tb) tb.remove();
};
add('community', 'moderation', adminTab('reports', 'Reports to review', 'Things students and teachers reported. Look at each one, act if needed, then close it.'));
add('community', 'notices', adminTab('news', 'Notices', ''));

P.home = P.home || {}; if (!P.home.overview) P.home.overview = async () => { location.replace('#dashboard'); };

/* ---------- Administration (the existing Admin page, one section at a time) ---------- */
['users', 'schools', 'products', 'reports', 'audit', 'brand', 'labs', 'subjects', 'news', 'about', 'ai'].forEach(k => add('admin', k, adminTab(k, '', '')));
P.admin.overview = adminTab('users', '', '');
})();
