/* Administration → Overview: Supademy at a glance for the Supademy team.
   Numbers come from platform_stats() (admins only, checked in the database), the queue links to the page that handles each item. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages = STEM.appPages || {};
const ROLES = [['student', 'Students', '#2563eb'], ['teacher', 'Teachers', '#4f46e5'], ['educator', 'Independent teachers', '#0891b2'], ['tutor', 'Tutors', '#059669'], ['parent', 'Parents', '#0f766e'], ['admin', 'Admins', '#475569'], ['pending', 'Waiting for approval', '#d97706']];
const ACT = { 'user.create': 'Created an account', 'user.role': 'Changed a role', 'user.delete': 'Deleted an account', 'user.reset': 'Reset a password', 'settings.update': 'Changed a setting', 'schools.update': 'Edited a school',
  'report.resolved': 'Resolved a report', 'report.dismissed': 'Closed a report', 'school.create': 'Created a school', 'report_cards.publish': 'Published report cards', 'tutor.approved': 'Listed a tutor', 'tutor.rejected': 'Sent a tutor profile back' };
(P.admin = P.admin || {}).overview = async (el, u) => {
  if (!ui.isAdmin()) { el.innerHTML = D.head('Not available', 'This page is for the Supademy team.'); return; }
  const head = D.head('Supademy at a glance', 'Everything that needs the team, and how Supademy is used.', `<a class="btn ghost sm" href="#my/admin/users">${ico('users')} Users</a><a class="btn ghost sm" href="#setup">${ico('check')} Setup check</a>`);
  el.innerHTML = head + ui.loading;
  let st = null; try { st = await store().platformStats(); } catch (e) { el.innerHTML = head + D.empty(E(ui.err(e))); return; }
  const audit = await safe(() => store().listAudit(8), []);
  const schools = await safe(() => store().listSchools(true), []);
  const comps = await safe(async () => (await store().listCompetitions()).filter(c => STEM.competitionPhase && STEM.competitionPhase(c) === 'open').length, null);
  const hubHTML_ = () => hubHTML(st, schools, comps);
  const users = st.users || {}, total = Object.values(users).reduce((a, b) => a + +b, 0);
  const queue = [[+st.school_requests || 0, 'School asked to join', 'Schools that asked to join', 'school', '#my/admin/schools'], [+st.tutors_waiting || 0, 'Tutor profile to check', 'Tutor profiles to check', 'user', '#my/admin/tutors'],
    [+st.pending || 0, 'Account waiting for approval', 'Accounts waiting for approval', 'clock', '#my/admin/users'], [+st.reports_open || 0, 'Open report', 'Open reports (safety)', 'shield', '#my/admin/reports']];
  const waiting = queue.filter(q => q[0] > 0);
  el.innerHTML = head + hubHTML_() + sampleHTML() + D.stats([{ label: 'People', value: total, icon: 'users', href: '#my/admin/users' }, { label: 'Schools', value: +st.schools || 0, icon: 'school', tone: 'var(--brand)', sub: +st.demo_schools ? `${+st.demo_schools} demo school${+st.demo_schools === 1 ? '' : 's'} not counted` : '', href: '#my/admin/schools' },
      { label: 'Active learners this week', value: +st.active_week || 0, icon: 'flask', tone: 'var(--brand)', sub: `${+st.labs_completed || 0} labs completed in all` }, { label: 'Listed tutors', value: +st.tutors_listed || 0, icon: 'star', tone: 'var(--brand)', sub: `${+st.tutor_requests || 0} requests in 30 days`, href: '#my/admin/tutors' }]) +
    `<div class="dgrid">${D.panel('Needs attention', waiting.length ? D.rows(waiting.map(([n, one, many, icon, href]) => D.row({ href, icon, tone: 'var(--warn)', title: n === 1 ? one : many, side: D.chip(String(n), 'amber') }))) : D.empty('Nothing is waiting. Well done!'))}
      ${D.panel('People by account', `<ul class="rolebars">${ROLES.filter(([k]) => +users[k]).map(([k, t, c]) => `<li style="--c:${c}"><span>${E(t)}</span><b>${+users[k]}</b>${D.bar(total ? 100 * users[k] / total : 0, t)}</li>`).join('') || '<li class="empty">No accounts yet.</li>'}</ul>`)}</div>
    <div class="dgrid">${D.panel('Recent changes', audit.length ? D.rows(audit.map(a => D.row({ icon: 'list', title: ACT[a.action] || a.action, sub: `${a.actor_name || 'server'} · ${D.ago(a.at)}` }))) : D.empty('No changes recorded yet.'), '<a href="#my/admin/audit">Audit log →</a>')}
      ${D.panel('Classes and learning', `<dl class="kv"><dt>Classes</dt><dd>${+st.classes || 0}</dd><dt>Labs completed</dt><dd>${+st.labs_completed || 0}</dd><dt>Tutor requests (30 days)</dt><dd>${+st.tutor_requests || 0}</dd></dl>`)}</div>
    `;
  wireHub(el, schools);
};

/* ---- The Site Admin hub: the places the Supademy team works in, with a school context bar.
   "Whole site" is the default. Choosing a school opens that school's own pages (people, classes, notices, site) through the same
   "manage a school" switch as Administration → Schools. This only moves you around: the database still decides what any account may read or change. */
const here = () => STEM.state.mySchool && STEM.state.mySchool.managing ? STEM.state.mySchool : null;
// each card: key, title, icon, what it is for, the site-wide page, the page when a school is chosen (null: site-wide only), a number to show
const HUB = (st, comps) => [
  ['users', 'Users', 'users', 'Accounts, roles and approvals.', '#my/admin/users', '#my/school/people', st && Object.values(st.users || {}).reduce((a, b) => a + +b, 0) + ' accounts'],
  ['schools', 'Schools', 'school', 'Requests to join, status and the Manage switch.', '#my/admin/schools', '#my/school', st && (+st.schools || 0) + ' on Supademy'],
  ['tutors', 'Tutors', 'tutors', 'Check official ID and a reference before families see a tutor.', '#my/admin/tutors', null, st && (+st.tutors_waiting || 0) + ' waiting'],
  ['courses', 'Courses', 'book', 'Courses, lessons and assignments.', '#learn', '#learn', ''],
  ['competitions', 'Competitions', 'trophy', 'Quizzes and hackathons: teams, rounds, entries.', '#my/challenges/competitions', '#my/challenges/organize', comps == null ? '' : comps + ' open now'],
  ['classes', 'Classes', 'layers', 'Classes and sections, with their codes.', '#classes', '#my/school/classes', st && (+st.classes || 0) + (+st.classes === 1 ? ' class' : ' classes')],
  ['notices', 'Notices', 'megaphone', 'News on the Supademy site and noticeboards.', '#my/admin/news', '#my/school/notices', ''],
  ['products', 'Products', 'switch', 'Switch Learn, Labs, Studio, Explore and School on or off.', '#my/admin/products', null, ''],
  ['brand', 'Site and branding', 'gear', 'Name, colours, logo and the public pages.', '#my/admin/brand', '#my/school/site', ''],
  ['setup', 'Setup check', 'check', 'Is login, storage and email set up? No secrets are shown.', '#setup', null, '']
];
const hubHTML = (st, schools, comps) => {
  const cur = here();
  return D.panel('Site Admin hub', `<div class="ctxbar" role="group" aria-label="School context"><label for="hubSchool"><b>Working on</b></label>
      <select id="hubSchool"><option value="">Whole site (all schools)</option>${schools.map(s => `<option value="${E(s.id)}" ${cur && cur.id === s.id ? 'selected' : ''}>${E(s.name)}${s.is_demo ? ' (demo)' : ''}</option>`).join('')}</select>
      ${cur ? `<span class="chip amber">Managing ${E(cur.name)}</span><a class="btn ghost sm" href="#my/school">Open its dashboard</a>` : '<span class="chip">Site-wide</span>'}</div>
    <p class="note">${cur ? `Cards open <b>${E(cur.name)}</b>'s own pages. Cards marked <i>site-wide</i> need "Whole site".` : 'Pick a school to work inside it. Only the Supademy team sees this bar, and the database checks every action on its own.'}</p>
    <div class="hub">${HUB(st, comps).map(([k, title, icon, line, site, school, num]) => { const off = cur && !school, href = cur && school ? school : site;
      return `<a class="hubcard${off ? ' off' : ''}" data-hub="${k}" href="${off ? '#my/admin' : E(href)}" ${off ? 'aria-disabled="true" tabindex="-1"' : ''}><span class="hubic">${ico(icon)}</span><span class="hubt"><b>${E(title)}</b><small>${E(line)}</small><em>${off ? 'Site-wide: choose "Whole site"' : E(num || '')}</em></span></a>`; }).join('')}</div>`);
};
// Demo mode only: the sample schools, people, courses, classes and competitions that this browser starts with. They are marked Demo and live in this browser only.
const sampleHTML = () => { if (store().mode !== 'demo' || !store().reloadSamples) return ''; const c = STEM.demoSampleCounts(store());
  return D.panel('Demo sample data <span class="chip2 demotag">Demo</span>', `<p class="note">Invented schools, people, courses, classes and competitions, saved in this browser only. They never reach a live database.</p>
    <dl class="kv"><dt>Demo schools</dt><dd>${c.schools}</dd><dt>Demo people</dt><dd>${c.people}</dd><dt>Courses</dt><dd>${c.courses}</dd><dt>Classes</dt><dd>${c.classes}</dd><dt>Competitions</dt><dd>${c.competitions}</dd><dt>Teams</dt><dd>${c.teams}</dd></dl>
    <div class="row"><button type="button" class="btn ghost sm reloadsamples">Reload the sample data</button><span class="note">Puts every sample row back to how it started and moves the dates to this week. It adds no second copy. "Reset demo data" at the top clears everything else too.</span></div>`); };
const wireHub = (el, schools) => {
  const rs = el.querySelector('.reloadsamples'); if (rs) rs.onclick = async () => { rs.disabled = true; try { await store().reloadSamples(); ui.toast('Sample data reloaded'); } catch (e) { ui.toast(ui.err(e), 'bad'); } STEM.route({ keepScroll: true }); };
  const sel = el.querySelector('#hubSchool'); if (!sel) return;
  sel.onchange = async () => { sel.disabled = true; try { await STEM.manageSchool(sel.value || null, true); ui.toast(sel.value ? 'Working inside ' + ((schools.find(s => s.id === sel.value) || {}).name || 'the school') : 'Back to the whole site'); } catch (e) { ui.toast(ui.err(e), 'bad'); } STEM.route({ keepScroll: true }); };
  el.querySelectorAll('.hubcard.off').forEach(a => a.onclick = e => { e.preventDefault(); ui.toast('This is site-wide. Choose "Whole site" first.'); });
};
})();
