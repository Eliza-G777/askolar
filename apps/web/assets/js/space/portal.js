/* Schools and the student home.
   - #schools: every school on Askolar, for everyone (visitors too), each with its own page at #s/<school>.
   - The student home: a friendly page with what to do next. A student of a school lands on it at #my/school,
     dressed in the school's logo and colours (their school portal); a student on their own sees it at #dashboard. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages = STEM.appPages || {};
const me = () => STEM.state.user;
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#4f46e5';
const today = () => new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
const place = s => [s.city, s.region].filter(Boolean).join(', ');
const logo = (s, cls = 'slg') => s.logo && !STEM.lowData.skip(s.logo) ? `<img class="${cls}" src="${E(s.logo)}" alt="">` : `<span class="${cls} none" style="--sc:${hex(s.color)};--son:${ui.onColor(hex(s.color))}">${E((s.name || '?').trim().charAt(0))}</span>`;

/* =================================================================== #schools */
STEM.pages.push({
  name: 'schools', match: r => r === 'schools' ? {} : null, title: () => 'Schools',
  async render(el) {
    el.innerHTML = ui.band('Schools on Askolar', 'Every school has its own page: notices, calendar, clubs and how to join.', '#4f46e5') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const list = await safe(() => store().listSchools(), []), mine = (STEM.state.mySchool || {}).id;
    const regions = [...new Set(list.map(s => s.region).filter(Boolean))].sort();
    const card = s => `<a class="schcard${s.id === mine ? ' mine' : ''}" href="#s/${E(s.slug)}" style="--sc:${hex(s.color)}" data-q="${E([s.name, s.name_am, s.city, s.region, s.tagline].join(' ').toLowerCase())}" data-r="${E(s.region || '')}">
      <span class="schtop"></span>${logo(s)}<span class="schtext"><b>${E(s.name)}</b>${STEM.demoTag(s)}${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}${place(s) ? `<small>${ico('pin')}${E(place(s))}</small>` : ''}${s.tagline ? `<span>${E(s.tagline)}</span>` : ''}</span>${s.id === mine ? '<span class="chip2 green">Your school</span>' : ''}</a>`;
    el.querySelector('.band:last-child .wrap').innerHTML = `
      <div class="filters schfind"><div class="fsearch">${ico('search')}<input type="search" class="sq" placeholder="Search by school name or town" aria-label="Search schools"></div>
        ${regions.length > 1 ? `<div class="chips2 sreg" role="group" aria-label="Region"><button type="button" class="on" data-r="">All regions</button>${regions.map(r => `<button type="button" data-r="${E(r)}">${E(r)}</button>`).join('')}</div>` : ''}</div>
      <p class="muted scount">${list.length} school${list.length === 1 ? '' : 's'}</p>
      <div class="schgrid">${list.map(card).join('') || '<p class="empty">No schools are listed yet.</p>'}</div>
      <p class="empty snone" hidden>No school matches. Try another name or town.</p>
      <div class="ptiles schcta"><a class="ptile" href="#signup-school"><b>Bring your school</b><span>Your own school space with its own site, teachers, students, report cards and parent access.</span></a>
        <a class="ptile" href="#signup-teacher"><b>I teach at a school on Askolar</b><span>Join your school with its teacher code.</span></a><a class="ptile" href="#labs"><b>No school? No problem</b><span>Every lab is free for everyone, no account needed.</span></a></div>`;
    let reg = '';
    const filter = () => { const v = el.querySelector('.sq').value.toLowerCase().trim(); let n = 0;
      el.querySelectorAll('.schcard').forEach(c => { const ok = (!v || c.dataset.q.includes(v)) && (!reg || c.dataset.r === reg); c.hidden = !ok; n += ok; });
      el.querySelector('.scount').textContent = `${n} school${n === 1 ? '' : 's'}`; el.querySelector('.snone').hidden = n > 0 || !list.length; };
    el.querySelector('.sq').oninput = filter;
    el.querySelectorAll('.sreg button').forEach(b => b.onclick = () => { reg = b.dataset.r; el.querySelectorAll('.sreg button').forEach(x => x.classList.toggle('on', x === b)); filter(); });
  }
});

/* =================================================================== The student home */
const greet = () => { const h = new Date().getHours(); return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening'; };
const ring = (pct, color, label) => { const r = 22, c = 2 * Math.PI * r, v = Math.max(0, Math.min(100, pct));
  return `<svg class="ring" viewBox="0 0 54 54" role="img" aria-label="${E(label)}"><circle cx="27" cy="27" r="${r}" fill="none" stroke="var(--line2)" stroke-width="6"/><circle cx="27" cy="27" r="${r}" fill="none" stroke="${E(color)}" stroke-width="6" stroke-linecap="round" stroke-dasharray="${(c * v / 100).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 27 27)"/><text x="27" y="31" text-anchor="middle">${Math.round(v)}%</text></svg>`; };
const KIND = { assignment: 'Assignment', lab: 'Lab', exam: 'Exam', quiz: 'Quiz', material: 'Reading', announcement: 'Notice', challenge: 'Challenge' };
const studentHome = STEM.studentHome = async (el, sc) => {
  const u = me(), first = (u.full_name || u.username).split(' ')[0];
  const color = sc ? hex(sc.color) : '#1d4ed8';
  el.innerHTML = `<div class="sthome" style="--sc:${color};--son:${ui.onColor(color)}">${ui.loading}</div>`;
  const [progress, status, attempts, certs, exams, work, news, events, terms, secs, scores, cards, att] = await Promise.all([
    safe(() => store().myProgress(), []), safe(() => store().certStatus(), []), safe(() => store().myAttempts(), []), safe(() => store().myCertificates(), []), safe(() => store().listExams(), []),
    safe(() => STEM.classWork ? STEM.classWork() : [], []), sc ? safe(() => store().getNews(sc.id), []) : [], sc && store().listEvents ? safe(() => store().listEvents(sc.id, today()), []) : [],
    sc ? safe(() => store().listTerms(sc.id), []) : [], sc ? safe(() => store().listSections(sc.id), []) : [], safe(() => store().myScores ? store().myScores() : [], []),
    safe(() => store().myReportCards ? store().myReportCards() : [], []), sc ? safe(() => store().myAttendance(), []) : []]);
  if (!el.isConnected) return;
  const labs = STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
  const doneIds = new Set(progress.filter(p => p.completed).map(p => p.lab_id));
  const last = progress.filter(p => !p.completed).sort((a, b) => String(b.last_at).localeCompare(String(a.last_at))).map(p => labs.find(l => l.id === p.lab_id)).find(Boolean);
  const next = last || labs.find(l => !doneIds.has(l.id));
  const usedBy = id => attempts.filter(a => a.exam_id === id).length;
  const openExams = exams.filter(e => e.published && (e.max_attempts === 0 || usedBy(e.id) < e.max_attempts) && !attempts.some(a => a.exam_id === e.id && a.passed)).slice(0, 2);
  const earnable = status.some(s => s.level > 0 && !certs.some(c => c.subject_id === s.subject_id && c.level === s.level));
  const due = work.filter(x => !x.s.done).sort((a, b) => String(a.p.due_date || '9999').localeCompare(String(b.p.due_date || '9999'))).slice(0, 5);
  const term = terms.find(t => t.is_current) || terms.find(t => t.starts_on <= today() && t.ends_on >= today());
  const sec = secs.find(s => (s.members || []).includes(u.id));
  const newCard = cards.find(c => c.published_at && Date.now() - Date.parse(c.published_at) < 14 * 864e5);
  const since = new Date(Date.now() - 30 * 864e5).toISOString().slice(0, 10), att30 = att.filter(a => a.day >= since);
  const attRate = STEM.attendancePercent(STEM.attendanceCounts(att30));
  const subj = id => ui.subj(id);
  const subjects = STEM.state.subjects.filter(s => s.published !== false).map(s => { const ls = labs.filter(l => l.subject_id === s.id); return { s, n: ls.length, d: ls.filter(l => doneIds.has(l.id)).length }; }).filter(x => x.n);
  const totalDone = subjects.reduce((a, x) => a + x.d, 0), total = subjects.reduce((a, x) => a + x.n, 0);
  const todo = [
    next && `<a class="todocard big" href="#${E(next.id)}" style="--c:${subj(next.subject_id).color}"><small>${last ? 'Continue where you left off' : 'Start your next lab'}</small><b>${E(next.title)}</b><span>${E(subj(next.subject_id).name)}</span></a>`,
    newCard && `<a class="todocard" href="#my/academy/reportcards" style="--c:#4f46e5"><small>New</small><b>Your report card is ready</b><span>${E((newCard.term || {}).name || '')}</span></a>`,
    ...openExams.map(e => `<a class="todocard" href="#exam-${E(e.id)}" style="--c:${subj(e.subject_id).color}"><small>Exam waiting</small><b>${E(e.title)}</b><span>${E(subj(e.subject_id).name)}${e.time_limit ? ' · ' + e.time_limit + ' min' : ''}</span></a>`),
    earnable && `<a class="todocard" href="#certificates" style="--c:#5a3fa8"><small>New certificate ready</small><b>Collect your certificate</b><span>You reached a new level</span></a>`].filter(Boolean);
  const tiles = [['#classes', 'users', 'Classes'], ['#my/academy/assignments', 'file', 'Assignments'], ['#exams', 'edit', 'Exams'], ['#my/academy/grades', 'chart', 'Grades'],
    ...(sc ? [['#my/academy/reportcards', 'award', 'Report cards'], ['#my/academy/attendance', 'check', 'Attendance']] : []), ['#my/labs', 'flask', 'Labs'], ['#my/challenges', 'trophy', 'Challenges'], ['#certificates', 'star', 'Certificates'], ['#my/home/family', 'user', 'My family']];
  const hero = sc ? `<section class="shhero school${sc.cover ? ' hascover' : ''}"${sc.cover ? ` style="--cover:url('${E(sc.cover)}')"` : ''}>
      <div class="shid">${logo(sc, 'shlogo')}<div><p class="shschool">${E(sc.name)}${STEM.demoTag(sc)}</p><h2>${greet()}, ${E(first)}</h2>
        <p class="shmeta">${[u.grade, sec && 'Section ' + sec.name, term && term.name].filter(Boolean).map(x => `<span>${E(x)}</span>`).join('')}</p></div></div>
      <div class="shacts"><a class="btn sm shbtn" href="#s/${E(sc.slug)}">${ico('globe')} School site</a><a class="btn sm shbtn" href="#my/school/calendar">${ico('calendar')} Calendar</a></div></section>`
    : `<section class="shhero"><div class="shid"><span class="shlogo none">${E(first.charAt(0))}</span><div><p class="shschool">My Askolar</p><h2>${greet()}, ${E(first)}</h2><p class="shmeta">${u.grade ? `<span>${E(u.grade)}</span>` : ''}<span>${totalDone} of ${total} labs done</span></p></div></div>
      <div class="shacts"><a class="btn sm shbtn" href="#classes">${ico('plus')} Join a class</a><a class="btn sm shbtn" href="#schools">${ico('school')} Schools</a></div></section>`;
  el.querySelector(".sthome").innerHTML = hero +
    (todo.length ? `<div class="todo shnext">${todo.join('')}</div>` : '') +
    `<div class="shgrid"><div>
      ${D.panel('Due soon', due.length ? D.rows(due.map(({ p, c, link }) => D.row({ href: link || '#class-' + c.id, icon: p.kind === 'exam' ? 'edit' : p.kind === 'lab' ? 'flask' : 'file', tone: p.due_date && p.due_date < today() ? '#dc2626' : '#2563eb', title: p.title, sub: `${KIND[p.kind] || 'Classwork'} · ${c.name}`, side: p.due_date ? D.chip((p.due_date < today() ? 'Late · ' : 'Due ') + ui.fmtDate(p.due_date), p.due_date < today() ? 'red' : '') : '' }))) : D.empty('Nothing due. Nice work!'), '<a href="#my/academy/assignments">All →</a>')}
      ${sc ? D.panel('Notices', news.length ? news.slice(0, 3).map(STEM.noticeHTML).join('') : D.empty('No notices from your school yet.'), `<a href="#s/${E(sc.slug)}/news">All →</a>`) : ''}
      ${scores.length ? D.panel('Latest marks', D.rows(scores.filter(x => x.assessment).sort((a, b) => String(b.updated_at || '').localeCompare(String(a.updated_at || ''))).slice(0, 4).map(x => D.row({ href: '#my/academy/grades', icon: 'chart', tone: '#16a34a', title: x.assessment.title, side: `<b>${+x.score}</b>/${+x.assessment.max_points}` }))), '<a href="#my/academy/grades">Grades →</a>') : ''}
    </div><div>
      ${D.panel('My labs', subjects.length ? `<div class="rings">${subjects.map(x => `<a href="#${E(x.s.id)}" class="ringcard">${ring(x.n ? 100 * x.d / x.n : 0, x.s.color, `${x.s.name}: ${x.d} of ${x.n} labs done`)}<span><b>${E(x.s.name)}</b><small>${x.d} of ${x.n}</small></span></a>`).join('')}</div>` : D.empty('No labs yet.'), '<a href="#my/labs/mylabs">My labs →</a>')}
      ${sc ? D.panel('Coming up', events.length ? `<ul class="drows evlist">${events.slice(0, 4).map(e => STEM.eventRow ? STEM.eventRow(e, false) : '').join('')}</ul>` : D.empty('Nothing on the school calendar.'), '<a href="#my/school/calendar">Calendar →</a>') : ''}
      ${sc && att.length ? D.panel('Attendance', `<div class="attbig"><b>${attRate == null ? '—' : attRate + '%'}</b><span>attended in the last 30 days${att30.some(a => a.status === 'absent') ? ` · ${att30.filter(a => a.status === 'absent').length} absent` : ''}</span></div>`, '<a href="#my/academy/attendance">Details →</a>') : ''}
    </div></div>
    <nav class="shtiles" aria-label="Everything">${tiles.map(([h, i, t]) => `<a href="${h}">${ico(i)}<span>${E(t)}</span></a>`).join('')}</nav>
    <details class="panel shall"><summary>All my progress and certificates</summary><div class="pbody">${STEM.progressReport ? STEM.progressReport({ status, progress, attempts, certs, exams, self: true }) : ''}</div></details>`;
};

/* ---------- A school's notices and clubs, for its students ---------- */
P.school = P.school || {};
P.school.notices = async el => {
  const sc = STEM.state.mySchool; if (!sc) { location.replace('#dashboard'); return; }
  el.innerHTML = D.head('Notices', `From ${E(sc.name)}.`) + ui.loading;
  const list = await safe(() => store().getNews(sc.id), []);
  el.innerHTML = D.head('Notices', `From ${E(sc.name)}.`) + (list.length ? `<div class="notices">${list.slice(0, 50).map(STEM.noticeHTML).join('')}</div>` : D.empty('No notices yet.'));
  if (list.length && store().markNoticesRead) store().markNoticesRead(list.slice(0, 50).map(n => n.id)).catch(() => {});
};
P.school.clubs = async el => { // (3.3: replaced by the Clubs page of Community, kept below only as the old address)

  const sc = STEM.state.mySchool; if (!sc) { location.replace('#dashboard'); return; }
  el.innerHTML = D.head('Clubs', `Clubs at ${E(sc.name)}.`) + ui.loading;
  const list = await safe(() => store().listCommunities(sc.id), []);
  el.innerHTML = D.head('Clubs', `Clubs at ${E(sc.name)}. Open one to join it and take part.`) + (list.length ? D.rows(list.map(c => D.row({ href: '#community/' + c.slug, icon: 'users', tone: '#0891b2', title: c.name, sub: c.description || '' }))) : D.empty('Your school has no clubs on Askolar yet.'));
};

/* ---------- Students of a school: My school is their portal ---------- */
const schoolOverview = P.school && P.school.overview;
(P.school = P.school || {}).overview = async (el, u, rest) => {
  if (u && u.role === 'student') { if (!STEM.state.mySchool) { location.replace('#dashboard'); return; } return studentHome(el, STEM.state.mySchool); }
  if (schoolOverview) return schoolOverview(el, u, rest);
};

/* ---------- Askolar 3.3: one Notices page, one Clubs page ---------- */
// Teachers and school admins get the notice editor (school.js) at #my/school/notices; students get the list. The old staff address and the school's own Clubs page redirect.
const noticeList = P.school.notices, noticeEditor = P.school.news;
P.school.notices = async (el, u, rest) => (u && ['teacher', 'admin'].includes(u.role) && noticeEditor) ? noticeEditor(el, u, rest) : noticeList(el, u, rest);
P.school.news = async () => { location.replace('#my/school/notices'); };
P.school.clubs = async () => { location.replace('#my/community/clubs'); };
})();
