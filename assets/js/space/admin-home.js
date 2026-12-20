/* Administration → Overview: Askolar at a glance for the Askolar team.
   Numbers come from platform_stats() (admins only, checked in the database), the queue links to the page that handles each item. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages = STEM.appPages || {};
const ROLES = [['student', 'Students', '#2563eb'], ['teacher', 'Teachers', '#7c3aed'], ['educator', 'Independent teachers', '#0891b2'], ['tutor', 'Tutors', '#059669'], ['parent', 'Parents', '#0f766e'], ['admin', 'Admins', '#475569'], ['pending', 'Waiting for approval', '#d97706']];
const ACT = { 'user.create': 'Created an account', 'user.role': 'Changed a role', 'user.delete': 'Deleted an account', 'user.reset': 'Reset a password', 'settings.update': 'Changed a setting', 'schools.update': 'Edited a school',
  'report.resolved': 'Resolved a report', 'report.dismissed': 'Closed a report', 'school.create': 'Created a school', 'report_cards.publish': 'Published report cards', 'tutor.approved': 'Listed a tutor', 'tutor.rejected': 'Sent a tutor profile back' };
(P.admin = P.admin || {}).overview = async (el, u) => {
  const head = D.head('Askolar at a glance', 'Everything that needs the team, and how Askolar is used.', `<a class="btn ghost sm" href="#my/admin/users">${ico('users')} Users</a><a class="btn ghost sm" href="#setup">${ico('check')} Setup check</a>`);
  el.innerHTML = head + ui.loading;
  let st = null; try { st = await store().platformStats(); } catch (e) { el.innerHTML = head + D.empty(E(ui.err(e))); return; }
  const audit = await safe(() => store().listAudit(8), []);
  const users = st.users || {}, total = Object.values(users).reduce((a, b) => a + +b, 0);
  const queue = [[+st.school_requests || 0, 'School asked to join', 'Schools that asked to join', 'school', '#my/admin/schools'], [+st.tutors_waiting || 0, 'Tutor profile to check', 'Tutor profiles to check', 'user', '#my/admin/tutors'],
    [+st.pending || 0, 'Account waiting for approval', 'Accounts waiting for approval', 'clock', '#my/admin/users'], [+st.reports_open || 0, 'Open report', 'Open reports (safety)', 'shield', '#my/admin/reports']];
  const waiting = queue.filter(q => q[0] > 0);
  el.innerHTML = head + D.stats([{ label: 'People', value: total, icon: 'users', href: '#my/admin/users' }, { label: 'Schools', value: +st.schools || 0, icon: 'school', tone: '#7c3aed', sub: +st.demo_schools ? `${+st.demo_schools} demo school${+st.demo_schools === 1 ? '' : 's'} not counted` : '', href: '#my/admin/schools' },
      { label: 'Active learners this week', value: +st.active_week || 0, icon: 'flask', tone: '#0891b2', sub: `${+st.labs_completed || 0} labs completed in all` }, { label: 'Listed tutors', value: +st.tutors_listed || 0, icon: 'star', tone: '#059669', sub: `${+st.tutor_requests || 0} requests in 30 days`, href: '#my/admin/tutors' }]) +
    `<div class="dgrid">${D.panel('Needs attention', waiting.length ? D.rows(waiting.map(([n, one, many, icon, href]) => D.row({ href, icon, tone: '#d97706', title: n === 1 ? one : many, side: D.chip(String(n), 'amber') }))) : D.empty('Nothing is waiting. Well done!'))}
      ${D.panel('People by account', `<ul class="rolebars">${ROLES.filter(([k]) => +users[k]).map(([k, t, c]) => `<li style="--c:${c}"><span>${E(t)}</span><b>${+users[k]}</b>${D.bar(total ? 100 * users[k] / total : 0, t)}</li>`).join('') || '<li class="empty">No accounts yet.</li>'}</ul>`)}</div>
    <div class="dgrid">${D.panel('Recent changes', audit.length ? D.rows(audit.map(a => D.row({ icon: 'list', title: ACT[a.action] || a.action, sub: `${a.actor_name || 'server'} · ${D.ago(a.at)}` }))) : D.empty('No changes recorded yet.'), '<a href="#my/admin/audit">Audit log →</a>')}
      ${D.panel('Classes and learning', `<dl class="kv"><dt>Classes</dt><dd>${+st.classes || 0}</dd><dt>Labs completed</dt><dd>${+st.labs_completed || 0}</dd><dt>Tutor requests (30 days)</dt><dd>${+st.tutor_requests || 0}</dd></dl>`)}</div>
    ${D.panel('Everything in Administration', `<div class="admcats">${STEM.shell.groupsFor(STEM.APPS.admin).filter(g => g.title).map(g => `<div><p class="sgroup">${E(g.title)}</p>${g.items.map(i => `<a href="${E(i.href)}">${ico(i.icon)}<span>${E(i.label)}</span></a>`).join('')}</div>`).join('')}</div>`)}`;
};
})();
