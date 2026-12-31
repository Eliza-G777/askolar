/* The doors to pages that most visits never open: running a school, the family pages, and Administration.
   Their code (school-admin.js, pages/admin.js) is loaded when one of them is opened, so the first visit of a student is smaller.
   Also here: the calendar row, which the school's public page shows too. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, P = STEM.appPages = STEM.appPages || {};
const today = () => new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
const put = (app, key, f) => { (P[app] = P[app] || {})[key] = f; };
const SP = STEM.schoolPages = { before: {} };
const LATE = { school: 'year sections calendar reportcards families overview', academy: 'gradebook attendance reportcards grades calendar', home: 'family', family: 'overview link child' };
const wait = el => { if (!el.firstChild) el.innerHTML = ui.loading; };
Object.entries(LATE).forEach(([app, keys]) => keys.split(' ').forEach(key => {
  const id = app + '/' + key; SP.before[id] = (P[app] || {})[key];
  put(app, key, async (el, u, rest) => { if (!SP[id]) { wait(el); await STEM.loadScript('assets/js/space/school-admin.js'); } return SP[id](el, u, rest); });
}));
// The school office (offices, the whole school, sections, results by code): its pages and its part of the data layer are one more visit away
const officeCode = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/school-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/store-school-office.js'); await STEM.loadScript('assets/js/space/school-office.js'); };
const reportCode = STEM.schoolReportCode = async () => { await Promise.all([officeCode(), STEM.loadScript('assets/js/space/school-admin.js')]); await STEM.loadScript('assets/js/space/school-reports.js'); };
put('school', 'reports', async (el, u, rest) => { wait(el); await reportCode(); return SP['school/reports'](el, u, rest); });
// the week of the school, and its lessons of today on the home pages
const words = f => STEM.i18n.lang === 'en' ? Promise.resolve() : STEM.loadScript(f).catch(() => {});
const weekCode = async () => { await words('assets/js/lang/timetable-words.js'); await STEM.loadScript('assets/js/space/timetable.js'); };
put('school', 'timetable', async (el, u, rest) => { wait(el); await Promise.all([weekCode(), STEM.loadScript('assets/js/space/school-admin.js')]); return SP['school/timetable'](el, u, rest); });
STEM.schoolWeek = { today: box => weekCode().then(() => STEM.lessonsToday(box)).catch(() => {}), child: (box, id) => weekCode().then(() => STEM.childWeek(box, id)).catch(() => {}) };   // a database without this part shows nothing
['staff', 'office', 'section'].forEach(key => put('school', key, async (el, u, rest) => { wait(el); await Promise.all([officeCode(), STEM.loadScript('assets/js/space/school-admin.js')]); return SP['school/' + key](el, u, rest); }));
STEM.pages.push({ name: 'results', match: r => r === 'results' ? {} : null, async render(el) { wait(el); await officeCode(); STEM.resultsPage(el); } });
STEM.pages.push({ name: 'admin', match: r => r === 'admin' ? {} : null, roles: ['teacher', 'admin'], async render(el) { if (!STEM.adminPage) { wait(el); await STEM.loadScript('assets/js/pages/admin.js'); } await STEM.adminPage(el); } });

const EVK = STEM.EVENT_KINDS = { holiday: ['Holiday', 'green'], exam: ['Exams', 'red'], event: ['Event', ''], meeting: ['Meeting', 'amber'], term: ['Term', ''] };
const eventRow = (e, admin) => { const k = EVK[e.kind] || EVK.event, d = new Date(e.starts_on + 'T12:00:00');
  return `<li class="evrow${(e.ends_on || e.starts_on) < today() ? ' past' : ''}"><div><span class="evdate"><b>${d.getDate()}</b><small>${d.toLocaleDateString(STEM.fmt.loc(), { month: 'short' })}</small></span><span class="rtext"><b>${E(e.title)}</b><small>${E(ui.fmtDate(e.starts_on))}${e.ends_on && e.ends_on !== e.starts_on ? ' – ' + E(ui.fmtDate(e.ends_on)) : ''}${e.details ? ' · ' + E(e.details) : ''}</small></span>
    <span class="rside">${D.chip(k[0], k[1])}${e.public ? '' : D.chip('Staff and students only')}${admin ? `<button class="btn ghost sm ed" data-id="${E(e.id)}">Edit</button>` : ''}</span></div></li>`; };
STEM.eventRow = eventRow;
// the old address of the school settings
put('academy', 'settings', async () => { location.replace('#my/school/settings'); });
put('academy', 'school', async () => { location.replace('#my/school'); });
put('academy', 'teachers', async () => { location.replace('#my/school/people'); });
put('family', 'tutors', async () => { location.replace('#my/tutors'); });
// where a school notice points a parent: the phone app opens its School screen there, the website its Family page
put('family', 'school', async () => { location.replace('#my/family'); });
put('family', 'notifications', async () => { location.replace('#my/home/notifications'); });
})();
