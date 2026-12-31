/* Supademy schools: each school's own public site and the "My school" dashboard.
   Public site:  #s/<school> (also supademy.com/<school>), with #s/<school>/<page>, #s/<school>/news and #s/<school>/join
   My school:    #my/school/... overview, customize the site, pages, notices, people, how people join, classes, settings, activity
   The database decides what each person may see and change (a school's admins manage only their own school). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages, add = (k, f) => { (P.school = P.school || {})[k] = f; };
const me = () => STEM.state.user;
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#4f46e5';
const SITE = () => location.origin && location.origin !== 'null' ? location.origin.replace(/^https?:\/\//, '') : 'supademy.com';
const siteUrl = sc => `${location.origin && location.origin !== 'null' ? location.origin : 'https://supademy.com'}/${sc.slug}`;
const refreshSchool = async () => { await STEM.reloadMySchool(); STEM.renderNav(); };

/* ---------- Simple, safe formatting for school pages ----------
   ## Heading   ### Smaller heading   - list item   1. numbered item   **bold**   [link text](https://…)   blank line = new paragraph */
const inline = s => E(s).replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>')
  .replace(/\[([^\]]{1,120})\]\((https:\/\/[^\s)]{1,300}|#[A-Za-z0-9/_.-]{1,120})\)/g, (m, t, u) => `<a href="${u}"${u.startsWith('http') ? ' target="_blank" rel="noopener"' : ''}>${t}</a>`);
const pageText = STEM.schoolText = t => {
  let out = '', list = null;
  const close = () => { if (list) { out += `</${list}>`; list = null; } };
  String(t || '').split(/\n/).forEach(raw => {
    const l = raw.trim(); if (!l) { close(); return; }
    let m;
    if ((m = /^###\s+(.*)$/.exec(l))) { close(); out += `<h4>${inline(m[1])}</h4>`; }
    else if ((m = /^##\s+(.*)$/.exec(l))) { close(); out += `<h3>${inline(m[1])}</h3>`; }
    else if ((m = /^(\d+)[.)]\s+(.*)$/.exec(l) || /^[-•*]\s+(.*)$/.exec(l))) { const type = /^\d/.test(l) ? 'ol' : 'ul'; if (list !== type) { close(); out += `<${type}>`; list = type; } out += `<li>${inline(m[m.length - 1])}</li>`; }
    else { close(); out += `<p>${inline(l)}</p>`; }
  });
  close(); return out;
};
const FORMAT_HELP = '<details class="fhelp"><summary>How to format</summary><ul><li><code>## Heading</code> and <code>### Smaller heading</code></li><li><code>- item</code> for a list, <code>1. item</code> for a numbered list</li><li><code>**bold words**</code></li><li><code>[link text](https://example.org)</code></li><li>An empty line starts a new paragraph.</li></ul></details>';

/* ---------- Pictures: made small in the browser before saving ---------- */
const readImage = (file, maxW, maxH, quality = 0.85) => new Promise((res, rej) => {
  if (!file || !/^image\/(png|jpeg|webp|gif)$/.test(file.type)) { rej(new Error('Choose a PNG, JPEG or WebP picture.')); return; }
  const fr = new FileReader();
  fr.onerror = () => rej(new Error('That picture could not be read.'));
  fr.onload = () => { const img = new Image();
    img.onerror = () => rej(new Error('That picture could not be opened.'));
    img.onload = () => { const k = Math.min(1, maxW / img.width, maxH / img.height), c = document.createElement('canvas');
      c.width = Math.max(1, Math.round(img.width * k)); c.height = Math.max(1, Math.round(img.height * k)); c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
      let d = c.toDataURL('image/webp', quality); if (!d.startsWith('data:image/webp')) d = c.toDataURL('image/jpeg', quality); res(d); };
    img.src = fr.result; };
  fr.readAsDataURL(file);
});

/* =================================================================== The public school site */
const notFound = (el, slug) => { el.innerHTML = ui.band('School not found', `No school on Supademy uses the address “${E(slug)}”.`) + '<div class="band"><div class="wrap"><a class="btn" href="#academy">See all schools</a></div></div>'; };
STEM.pages.push({
  name: 'schoolsite', match: r => { const m = /^s\/([a-z0-9][a-z0-9-]{1,48}[a-z0-9])(?:\/([a-z0-9][a-z0-9-]{0,38}[a-z0-9]))?$/.exec(r); return m ? { slug: m[1], sub: m[2] || '' } : null; },
  title: p => (STEM.state.schoolSite && STEM.state.schoolSite.slug === p.slug ? STEM.state.schoolSite.name : 'School'),
  async render(el, { slug, sub }) {
    el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    let sc = null; try { sc = await store().getSchool(slug); } catch (e) {}
    if (!sc) { notFound(el, slug); return; }
    STEM.state.schoolSite = sc;
    if (sc.status !== 'active') { el.innerHTML = ui.band(E(sc.name), 'This school\'s site is not open at the moment.'); return; }
    const [pages, stats] = await Promise.all([safe(() => store().listSchoolPages(sc.id), []), sc.home && sc.home.stats === false ? null : safe(() => store().schoolStats(sc.id), null)]);
    const u = me(), mine = !!u && !!STEM.state.mySchool && STEM.state.mySchool.id === sc.id;
    const home = { stats: true, news: true, clubs: true, join: true, ...(sc.home || {}) };
    const nav = [['', 'Home'], ...pages.filter(p => p.in_nav).map(p => [p.slug, p.title]), ['news', 'Notices'], ['calendar', 'Calendar'], ...(home.clubs ? [['clubs', 'Clubs']] : []), ['compete', 'Competitions'], ...(home.join && !mine ? [['join', 'Join']] : []), ...(u ? [] : [['login', 'Log in']])];
    const SUBS = ['news', 'join', 'login', 'calendar', 'clubs', 'compete'];
    const page = sub && !SUBS.includes(sub) ? pages.find(p => p.slug === sub) : null;
    const place = [sc.city, sc.region, sc.country].filter(Boolean).join(', ');
    el.innerHTML = `<div class="ssite" style="--sc:${hex(sc.color)};--sa:${hex(sc.accent || '#f59e0b')};--son:${ui.onColor(hex(sc.color))}">
      <header class="shero2${sc.cover ? ' hascover' : ''}"${sc.cover ? ` style="--cover:url('${E(sc.cover)}')"` : ''}><div class="wrap">
        <div class="sid">${sc.logo && !STEM.lowData.skip(sc.logo) ? `<img class="slogo2" src="${E(sc.logo)}" alt="">` : `<span class="slogo2 none">${E((sc.name || '?').trim().charAt(0))}</span>`}
          <div><h2>${E(sc.name)}${STEM.demoTag(sc)}</h2>${sc.name_am ? `<p class="am" lang="am">${E(sc.name_am)}</p>` : ''}${sc.tagline ? `<p class="stag">${E(sc.tagline)}</p>` : ''}${place ? `<p class="splace">${ico('pin')}${E(place)}</p>` : ''}</div></div>
        <div class="sctas">${mine ? `<a class="btn y sm smanage" href="#my/school">${ico(u.role === 'student' ? 'home' : 'gear')} ${u.role === 'student' ? 'Open my portal' : STEM.state.mySchool.admin ? 'Manage the school' : 'My school'}</a>` : u ? '' : `<a class="btn y sm" href="#s/${E(sc.slug)}/login">${ico('key')} Students and teachers: log in</a>${home.join ? `<a class="btn ghost sm" href="#s/${E(sc.slug)}/join">Join</a>` : ''}<a class="btn ghost sm" href="#results">Check results</a>`}<button class="btn ghost sm sharepage" type="button">Share</button></div>
      </div></header>
      <nav class="snav" aria-label="${E(sc.name)}"><div class="wrap">${nav.map(([k, t]) => `<a href="#s/${E(sc.slug)}${k ? '/' + E(k) : ''}" ${k === sub ? 'aria-current="page"' : ''}>${E(t)}</a>`).join('')}</div></nav>
      <main class="sbody"><div class="wrap">${STEM.demoNote(sc)}${u || !sc.is_demo ? '' : STEM.demoLogins(sc)}${!sub ? memberHTML(sc, mine) + homeHTML(sc, pages, stats, home) : sub === 'news' ? `<section><h3>Notices</h3><div class="snews">${ui.loading}</div></section>`
        : sub === 'calendar' ? `<section class="ssect"><h3>School calendar</h3><ul class="drows evlist scal">${ui.loading}</ul></section>`
        : sub === 'clubs' ? `<section class="ssect"><h3>Clubs</h3><div class="sclubs">${ui.loading}</div></section>`
        : sub === 'compete' ? competeHTML(sc, mine)
        : sub === 'join' ? joinHTML(sc, mine) : sub === 'login' ? loginHTML(sc) : page ? `<article class="spage"><h2>${E(page.title)}</h2>${pageText(page.body)}</article>` : `<p class="empty">That page does not exist. <a href="#s/${E(sc.slug)}">Back to ${E(sc.name)}</a></p>`}</div></main>
      <footer class="sfoot2"><div class="wrap"><div><b>${E(sc.name)}</b>${sc.address ? `<p>${ico('pin')}${E(sc.address)}</p>` : ''}${sc.phone ? `<p>${ico('phone')}<a href="tel:${E(sc.phone.replace(/\s/g, ''))}">${E(sc.phone)}</a></p>` : ''}${sc.email ? `<p>${ico('mail')}<a href="mailto:${E(sc.email)}">${E(sc.email)}</a></p>` : ''}${sc.website ? `<p>${ico('globe')}<a href="${E(sc.website)}" target="_blank" rel="noopener">${E(sc.website.replace(/^https:\/\//, ''))}</a></p>` : ''}</div>
        <p class="spow">A school on <a href="#academy">Supademy</a></p></div></footer></div>`;
    const nb = el.querySelector('.snews');
    if (nb) { const n = await safe(() => store().getNews(sc.id), []); nb.innerHTML = n.length ? n.slice(0, sub === 'news' ? 50 : 3).map(STEM.noticeHTML).join('') + (sub === 'news' || n.length <= 3 ? '' : `<p><a href="#s/${E(sc.slug)}/news">All notices →</a></p>`) : '<p class="empty">No notices yet.</p>'; }
    const ev = el.querySelector('.sevents');
    if (ev && store().listEvents) { const t = new Date().toISOString().slice(0, 10), list = (await safe(() => store().listEvents(sc.id, t), [])).filter(e => e.public);
      if (list.length && STEM.eventRow) { ev.innerHTML = list.slice(0, 5).map(e => STEM.eventRow(e, false)).join(''); ev.closest('.sevwrap').hidden = false; } }
    const cb = el.querySelector('.sclubs');
    if (cb) { const list = await safe(() => store().listCommunities(sc.id), []); cb.innerHTML = list.length ? `<ul class="plain">${list.map(c => `<li><a href="#community/${E(c.slug)}"><b>${E(c.name)}</b></a><br><small class="muted">${E(c.description || '')}</small></li>`).join('')}</ul>` : '<p class="empty">No clubs yet.</p>'; }
    const cal = el.querySelector('.scal');
    if (cal) { const list = (await safe(() => store().listEvents(sc.id, new Date().toISOString().slice(0, 10)), [])).filter(e => e.public || mine); cal.innerHTML = list.length && STEM.eventRow ? list.map(e => STEM.eventRow(e, false)).join('') : '<li class="empty">Nothing on the calendar yet.</li>'; }
    const cp = el.querySelector('.scomp');
    if (cp && store().listCompetitions) { const all = await safe(() => store().listCompetitions(), []), ph = STEM.competitionPhase;
      const hosted = all.filter(c => c.school_id === sc.id), open = all.filter(c => c.visibility === 'public' && c.school_id !== sc.id && ph(c) !== 'past').slice(0, 6);
      cp.innerHTML = `${hosted.length ? `<h4>Hosted by ${E(sc.name)}</h4><div class="kgrid">${hosted.map(STEM.competitionCard).join('')}</div>` : ''}<h4>${hosted.length ? 'More to join' : 'Open competitions'}</h4><div class="kgrid">${open.map(STEM.competitionCard).join('') || '<p class="empty">No open competition right now.</p>'}</div>`; }
    const mh = el.querySelector('.smhome');
    if (mh && store().listCompetitions) { const open = (await safe(() => store().listCompetitions(), [])).filter(c => STEM.competitionPhase(c) === 'open' && (c.school_id === sc.id || c.visibility === 'public'));
      if (open.length) { mh.hidden = false; mh.querySelector('.kgrid').innerHTML = open.slice(0, 3).map(STEM.competitionCard).join(''); } }
    el.querySelector('.sctas .sharepage').onclick = () => ui.share('s/' + sc.slug, sc.name, sc.tagline);
    el.querySelectorAll('[data-jointeach]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('branaSignupSchool', sc.slug); } catch (e) {} });
    if (sub === 'login') wireLogin(el, sc);
  }
});
/* ---------- For the school's own people: what to open next ---------- */
const memberHTML = (sc, mine) => { const u = me(); if (!u) return '';
  if (!mine) return `<div class="smember visit">${ico('globe')}<span>You are visiting <b>${E(sc.name)}</b>.</span><a href="#competitions">Competitions</a><a href="${u.role === 'student' && STEM.state.mySchool ? '#my/school' : '#dashboard'}">My Supademy</a></div>`;
  const tiles = u.role === 'student' ? [['#my/school', 'home', 'My portal'], ['#classes', 'users', 'My classes'], ['#my/academy/grades', 'chart', 'My marks'], ['#my/challenges/competitions', 'trophy', 'Compete']]
    : [['#my/school', 'gear', STEM.state.mySchool && STEM.state.mySchool.admin ? 'Run the school' : 'My school'], ['#classes', 'users', 'My classes'], ['#my/academy/gradebook', 'chart', 'Gradebook'], ['#my/academy/attendance', 'check', 'Attendance']];
  return `<section class="smember"><div><b>Welcome back, ${E((u.full_name || u.username).split(' ')[0])}</b><small>${E(sc.name)} · ${E({ student: 'Student', teacher: 'Teacher', admin: 'Supademy team' }[u.role] || u.role)}</small></div>
    <nav>${tiles.map(([h, i, t]) => `<a href="${h}">${ico(i)}<span>${E(t)}</span></a>`).join('')}</nav></section>`; };
const competeHTML = (sc, mine) => `<section class="ssect"><div class="scompete">${ico('trophy')}<div><h3>Compete for ${E(sc.name)}</h3><p>Students who join a competition can compete for the school. The five best scores count on the school board.</p></div>${mine ? '<a class="btn sm" href="#my/challenges/competitions">Find a competition</a>' : '<a class="btn ghost sm" href="#competitions">All competitions</a>'}</div><div class="scomp">${ui.loading}</div></section>`;
/* ---------- The school's own login: students and teachers of the school ---------- */
const loginHTML = sc => me() ? `<section class="spage"><h2>You are logged in</h2>${STEM.state.mySchool && STEM.state.mySchool.id === sc.id ? `<a class="btn y" href="#my/school">${me().role === 'student' ? 'Open my portal' : 'Open my school'}</a>` : '<a class="btn y" href="#dashboard">Open my Supademy</a>'}</section>` : `
  <section class="slogin"><form class="card login slf">
    <div class="slhead">${sc.logo && !STEM.lowData.skip(sc.logo) ? `<img src="${E(sc.logo)}" alt="">` : `<span class="slogo2 none">${E((sc.name || '?').charAt(0))}</span>`}<div><h2>Log in</h2><p class="muted">${E(sc.name)}</p></div></div>
    <div class="whoami" role="radiogroup" aria-label="I am"><button type="button" role="radio" data-w="student" aria-checked="true" class="on">Student</button><button type="button" role="radio" data-w="teacher" aria-checked="false">Teacher</button></div>
    <label>Username<input name="u" required autocomplete="username" autocapitalize="none" spellcheck="false"></label>
    <label>Password<input name="p" type="password" required autocomplete="current-password"></label>
    <button class="btn y" type="submit">Log in</button><p class="formmsg" aria-live="polite"></p>
    <p class="note slhint">Your teacher gave you your username, or you made it with your class code. Forgot your password? Ask your teacher.</p>
    <p class="note">New to ${E(sc.name)}? <a href="#s/${E(sc.slug)}/join">How to join</a></p></form></section>`;
const wireLogin = (el, sc) => {
  const f = el.querySelector('.slf'); if (!f) return;
  const HINTS = { student: 'Your teacher gave you your username, or you made it with your class code. Forgot your password? Ask your teacher.', teacher: `Use your own username and password. Forgot it? Ask an admin of ${sc.name}.` };
  f.querySelectorAll('.whoami button').forEach(b => b.onclick = () => { f.querySelectorAll('.whoami button').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-checked', String(x === b)); }); f.querySelector('.slhint').textContent = HINTS[b.dataset.w]; });
  f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Logging in…';
    try { try { sessionStorage.removeItem('dscNext'); } catch (er) {} const u = await store().signIn(f.u.value, f.p.value);
      if (u.school_id !== sc.id && u.role !== 'admin') ui.toast(`Welcome, ${u.full_name || u.username}. Your account is not part of ${sc.name}.`); else ui.toast(`Welcome, ${u.full_name || u.username}`);
      STEM.at.hash = STEM.afterLogin ? await STEM.afterLogin(u, null) : await STEM.homeFor(u); } catch (er) { m.textContent = ui.err(er); } };
};
const homeHTML = (sc, pages, stats, home) => `
  <div class="shome">
    <section class="sabout"><h3>About the school</h3>${sc.about ? pageText(sc.about) : '<p class="muted">The school has not written about itself yet.</p>'}
      ${pages.length ? `<div class="spages">${pages.map(p => `<a class="spcard" href="#s/${E(sc.slug)}/${E(p.slug)}">${ico('file')}<b>${E(p.title)}</b>${ico('arrow')}</a>`).join('')}</div>` : ''}</section>
    <aside class="sside">
      ${stats && home.stats ? `<div class="sstats">${[['students', 'Students'], ['teachers', 'Teachers'], ['classes', 'Classes'], ['courses', 'Courses']].map(([k, t]) => `<div><b>${+stats[k] || 0}</b><span>${t}</span></div>`).join('')}</div>` : ''}
      ${home.join ? `<div class="sjoinbox"><b>Part of ${E(sc.name)}?</b><p>Students join with a class code from their teacher. Teachers ask to join the school.</p><a class="btn sm" href="#s/${E(sc.slug)}/join">How to join</a></div>` : ''}
    </aside>
  </div>
  <section class="ssect sevwrap" hidden><h3>Coming up</h3><ul class="drows evlist sevents"></ul></section>
  <section class="ssect smhome" hidden><h3>Competitions open now</h3><div class="kgrid"></div><p><a href="#s/${E(sc.slug)}/compete">Competitions →</a></p></section>
  ${home.news ? `<section class="ssect"><h3>Latest notices</h3><div class="snews">${ui.loading}</div></section>` : ''}
  ${home.clubs ? `<section class="ssect"><h3>Clubs</h3><div class="sclubs">${ui.loading}</div></section>` : ''}`;
const joinHTML = (sc, mine) => mine ? `<section class="spage"><h2>You are part of ${E(sc.name)}</h2><p>Your classes, courses and exams are in your Supademy.</p><a class="btn y" href="#dashboard">Open my Supademy</a></section>` : `
  <section class="spage"><h2>Join ${E(sc.name)} on Supademy</h2>
    <div class="sjoin">
      <div class="card">${ico('user')}<h3>Students</h3><p>Your teacher gives you a <b>class code</b>. Create your account with it, and you join the class and the school.</p><a class="btn y" href="#signup-student">I have a class code</a></div>
      <div class="card">${ico('users')}<h3>Teachers</h3><p>Use the school's <b>teacher code</b> from your school admin${sc.teacher_requests === false ? '' : ', or ask to join and an admin approves you'}.</p><a class="btn y" href="#signup-teacher" data-jointeach>Join as a teacher</a></div>
    </div>
    <p class="note">Already have an account? <a href="#login">Log in</a>.</p></section>`;

// Old addresses (#academy/<school>) open the school's site
STEM.pages.unshift({ name: 'oldschool', match: r => /^academy\/[a-z0-9-]{3,50}$/.test(r) ? { slug: r.slice(8) } : null, async render(el, { slug }) { location.replace('#s/' + slug); } });

/* =================================================================== My school */
const need = (el, admin = false) => {
  const sc = STEM.state.mySchool;
  if (!sc) { el.innerHTML = D.head('My school') + D.empty('Your account is not part of a school.', '<a class="btn" href="#dashboard">Go home</a>'); return null; }
  if (admin && !sc.admin) { el.innerHTML = D.head('Not available', 'Only the school\'s admins can open this page.') + D.empty('', '<a class="btn" href="#my/school">Back to my school</a>'); return null; }
  return sc;
};
const ROLE = { student: 'Student', teacher: 'Teacher', admin: 'Supademy admin', pending: 'Waiting for approval' };

add('overview', async el => {
  const sc = need(el); if (!sc) return;
  el.innerHTML = D.head(E(sc.name), 'Your school on Supademy.') + ui.loading;
  const [stats, people, news, pages] = await Promise.all([safe(() => store().schoolStats(sc.id), {}), safe(() => store().schoolPeople(sc.id), []), safe(() => store().getNews(sc.id), []), sc.admin ? safe(() => store().listSchoolPages(sc.id, true), []) : []]);
  const waiting = people.filter(p => p.role === 'pending');
  const steps = [[!!sc.logo, 'Add the school\'s logo', '#my/school/site'], [!!sc.tagline && !!sc.about, 'Write a short line and an About text', '#my/school/site'],
    [pages.some(p => p.published), 'Publish a page (for example Admissions)', '#my/school/pages'], [news.length > 0, 'Post the first notice', '#my/school/notices'],
    [people.some(p => p.role === 'teacher' && !p.school_admin), 'Bring in your teachers with the teacher code', '#my/school/join']];
  el.innerHTML = D.head(E(sc.name), E([sc.city, sc.region].filter(Boolean).join(', ') || 'Your school on Supademy.'), `<a class="btn ghost sm" href="#s/${E(sc.slug)}">${ico('globe')} Open the site</a>${sc.admin ? `<a class="btn y sm" href="#my/school/site">${ico('pen')} Customize</a>` : ''}`) +
    D.stats([{ label: 'Students', value: (stats || {}).students || 0, icon: 'user', href: '#my/school/people' }, { label: 'Teachers', value: (stats || {}).teachers || 0, icon: 'users', tone: 'var(--brand)', href: '#my/school/people' },
      { label: 'Classes', value: (stats || {}).classes || 0, icon: 'school', tone: 'var(--brand)', href: '#my/school/classes' }, { label: 'Waiting for approval', value: waiting.length, icon: 'clock', tone: waiting.length ? 'var(--warn)' : 'var(--ok)', href: '#my/school/people' }]) +
    `<div class="dgrid">${sc.admin && waiting.length ? D.panel('Teachers waiting for approval', D.rows(waiting.map(p => D.row({ href: '#my/school/people', icon: 'user', tone: 'var(--warn)', title: p.full_name, sub: `${p.username}${p.grade ? ' · ' + p.grade : ''} · asked ${D.ago(p.created_at)}`, side: D.chip('Approve or decline', 'amber') })))) : ''}
      ${sc.admin ? D.panel('Set up your school', `<ul class="setup">${steps.map(([done, t, h]) => `<li class="${done ? 'done' : ''}">${ico(done ? 'check' : 'dot')}<a href="${h}">${E(t)}</a></li>`).join('')}</ul>`) : ''}
      ${D.panel('Your school\'s address', `<p class="saddr"><a href="#s/${E(sc.slug)}"><b>${E(SITE())}/${E(sc.slug)}</b></a></p><p class="muted">Share it with families and visitors: it shows your school\'s site, pages and notices.</p><button class="btn ghost sm cpaddr">${ico('copy')} Copy the address</button>`)}
      ${D.panel('Latest notices', news.length ? D.rows(news.slice(0, 4).map(n => D.row({ href: '#my/school/notices', icon: 'megaphone', title: n.title, sub: ui.fmtDate(n.date) }))) : D.empty('No notices yet.', '<a class="btn sm" href="#my/school/news">Post a notice</a>'), '<a href="#my/school/news">All →</a>')}</div>`;
  el.querySelector('.cpaddr').onclick = () => ui.copy(siteUrl(sc));
});

/* ---------- Customize the site ---------- */
add('site', async el => {
  const sc0 = need(el, true); if (!sc0) return;
  const sc = await safe(() => store().getSchoolById(sc0.id), sc0) || sc0, home = { stats: true, news: true, clubs: true, join: true, ...(sc.home || {}) };
  let logo = sc.logo || '', cover = sc.cover || '';
  el.innerHTML = D.head('Customize the site', `How ${E(sc.name)} looks at ${E(SITE())}/${E(sc.slug)}. Changes show as soon as you save.`, `<a class="btn ghost sm" href="#s/${E(sc.slug)}">${ico('eye')} See the site</a>`) +
    `<form class="sform2"><div class="scols">
      <div class="scol">
        ${D.panel('Name and words', `<label>School name<input name="name" required maxlength="120" value="${E(sc.name)}"></label>
          <label>Name in Amharic <small class="muted">(optional)</small><input name="name_am" maxlength="120" lang="am" value="${E(sc.name_am || '')}"></label>
          <label>Short line under the name<input name="tagline" maxlength="160" placeholder="e.g. Learning by doing since 1974" value="${E(sc.tagline || '')}"></label>
          <label>About the school<textarea name="about" rows="7" maxlength="4000">${E(sc.about || '')}</textarea></label>${FORMAT_HELP}`)}
        ${D.panel('Contact and place', `<div class="row2"><label>City or town<input name="city" maxlength="80" value="${E(sc.city || '')}"></label><label>Region<input name="region" maxlength="80" value="${E(sc.region || '')}"></label></div>
          <div class="row2"><label>Country<input name="country" maxlength="60" value="${E(sc.country || '')}"></label><label>Street address<input name="address" maxlength="200" value="${E(sc.address || '')}"></label></div>
          <div class="row2"><label>Phone<input name="phone" type="tel" maxlength="40" value="${E(sc.phone || '')}"></label><label>Email<input name="email" type="email" maxlength="120" value="${E(sc.email || '')}"></label></div>
          <label>Website <small class="muted">(optional, https://)</small><input name="website" type="url" maxlength="200" placeholder="https://" value="${E(sc.website || '')}"></label>
          <p class="note">This is public. Never put a student's address or phone number here.</p>`)}
      </div>
      <div class="scol">
        ${D.panel('Look', `<div class="row2"><label>Main colour<input name="color" type="color" value="${E(hex(sc.color))}"></label><label>Second colour<input name="accent" type="color" value="${E(hex(sc.accent || '#f59e0b'))}"></label></div>
          <div class="imgpick"><span class="lbl">Logo <small class="muted">(square works best)</small></span><div class="row"><span class="lprev"></span><label class="btn ghost sm upl">${ico('image')} Choose a picture<input type="file" accept="image/png,image/jpeg,image/webp" class="flogo" hidden></label><button type="button" class="btn ghost sm rmlogo">Remove</button></div></div>
          <div class="imgpick"><span class="lbl">Cover picture <small class="muted">(wide, behind the name)</small></span><div class="row"><span class="cprev"></span><label class="btn ghost sm upl">${ico('image')} Choose a picture<input type="file" accept="image/png,image/jpeg,image/webp" class="fcover" hidden></label><button type="button" class="btn ghost sm rmcover">Remove</button></div></div>`)}
        ${D.panel('Home page sections', `${[['stats', 'Numbers (students, teachers, classes, courses)'], ['news', 'Latest notices'], ['clubs', 'Clubs'], ['join', 'How to join']].map(([k, t]) => `<label class="check"><input type="checkbox" name="h_${k}" ${home[k] !== false ? 'checked' : ''}> ${t}</label>`).join('')}`)}
        ${D.panel('Look and services for our people', `<div class="sclook">${ui.loading}</div>`)}
        ${D.panel('Preview', '<div class="spreview"></div>')}
      </div></div>
      <div class="row end sticky-save"><p class="formmsg" aria-live="polite"></p><button class="btn y">Save changes</button></div></form>`;
  const f = el.querySelector('.sform2'), v = k => f.elements[k].value;
  const preview = () => {
    el.querySelector('.lprev').innerHTML = logo ? `<img src="${E(logo)}" alt="Logo">` : '<em class="muted">No logo</em>';
    el.querySelector('.cprev').innerHTML = cover ? `<img src="${E(cover)}" alt="Cover">` : '<em class="muted">No cover</em>';
    el.querySelector('.spreview').innerHTML = `<div class="ssite mini" style="--sc:${E(v('color'))};--sa:${E(v('accent'))};--son:${ui.onColor(v('color'))}"><div class="shero2${cover ? ' hascover' : ''}"${cover ? ` style="--cover:url('${E(cover)}')"` : ''}><div class="sid">${logo ? `<img class="slogo2" src="${E(logo)}" alt="">` : `<span class="slogo2 none">${E((v('name') || '?').charAt(0))}</span>`}<div><h2>${E(v('name'))}</h2>${v('tagline') ? `<p class="stag">${E(v('tagline'))}</p>` : ''}</div></div></div><div class="snav"><a>Home</a><a>Notices</a><a>Join</a></div></div>`;
  };
  f.oninput = preview; preview();
  let lookNow = () => home.look; STEM.loadScript('assets/js/space/look-panel.js').then(() => { const b = el.querySelector('.sclook'); if (b) lookNow = STEM.schoolLook(b, sc); });
  const pick = (inp, max, q, set) => inp.onchange = async () => { const m = f.querySelector('.formmsg'); m.textContent = 'Preparing the picture…';
    try { set(await readImage(inp.files[0], ...max, q)); m.textContent = ''; preview(); } catch (e) { m.textContent = ui.err(e); } inp.value = ''; };
  pick(f.querySelector('.flogo'), [320, 320], 0.9, d => { logo = d; });
  pick(f.querySelector('.fcover'), [1600, 600], 0.8, d => { cover = d; });
  f.querySelector('.rmlogo').onclick = () => { logo = ''; preview(); };
  f.querySelector('.rmcover').onclick = () => { cover = ''; preview(); };
  f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Saving…';
    const fields = Object.fromEntries(['name', 'name_am', 'tagline', 'about', 'city', 'region', 'country', 'address', 'phone', 'email', 'website', 'color', 'accent'].map(k => [k, v(k)]));
    fields.home = Object.fromEntries(['stats', 'news', 'clubs', 'join'].map(k => [k, f.elements['h_' + k].checked])); if (lookNow()) fields.home.look = lookNow();
    try { await store().saveSchool(sc.id, { ...fields, logo, cover }); m.textContent = ''; ui.toast('Saved. Your school\'s site is updated.'); await refreshSchool(); }
    catch (er) { m.textContent = ui.err(er); } };
});

/* ---------- Pages ---------- */
const STARTERS = [
  { slug: 'admissions', title: 'Admissions', body: '## Who can join\nWrite which grades the school takes and who can apply.\n\n## How to apply\n1. Write the first step.\n2. Write the next step.\n\n## Dates\n- When applications open and close' },
  { slug: 'about-us', title: 'About us', body: '## Our story\nWrite when the school started and what it is proud of.\n\n## What we teach\n- Grades and streams\n- Clubs and activities' },
  { slug: 'contact', title: 'Contact', body: '## Visit us\nWrite how to find the school and when the office is open.\n\n## Write or call\nGive the school office\'s phone and email (never a student\'s).' }
];
add('pages', async el => {
  const sc = need(el, true); if (!sc) return;
  el.innerHTML = D.head('Pages', 'Pages of your school\'s site, such as Admissions or About us. Draft pages are only visible to the school\'s admins.', `<button class="btn y sm newp">${ico('plus')} New page</button>`) + `<div class="plist">${ui.loading}</div><div class="peditor"></div>`;
  const box = el.querySelector('.plist'), ed = el.querySelector('.peditor');
  let pages = [];
  const draw = async () => {
    pages = await safe(() => store().listSchoolPages(sc.id, true), []);
    box.innerHTML = pages.length ? D.panel(`${pages.length} page${pages.length === 1 ? '' : 's'}`, `<ul class="drows prows">${pages.map((p, i) => `<li><div><span class="ricon">${ico('file')}</span><span class="rtext"><b>${E(p.title)}</b><small>${E(SITE())}/${E(sc.slug)}/${E(p.slug)}${p.in_nav ? ' · in the menu' : ''}</small></span>
        <span class="rside">${p.published ? D.chip('Published', 'green') : D.chip('Draft')}
          <button class="sib mv" data-i="${i}" data-d="-1" aria-label="Move ${E(p.title)} up" ${i ? '' : 'disabled'}>${ico('up')}</button><button class="sib mv" data-i="${i}" data-d="1" aria-label="Move ${E(p.title)} down" ${i < pages.length - 1 ? '' : 'disabled'}>${ico('down')}</button>
          <a class="btn ghost sm" href="#s/${E(sc.slug)}/${E(p.slug)}">View</a><button class="btn ghost sm edp" data-id="${E(p.id)}">Edit</button><button class="sib delp" data-id="${E(p.id)}" aria-label="Delete ${E(p.title)}">${ico('trash')}</button></span></div></li>`).join('')}</ul>`)
      : D.panel('No pages yet', `<p>Start from one of these, then change the words:</p><div class="row">${STARTERS.map((t, i) => `<button class="btn ghost sm starter" data-i="${i}">${ico('plus')} ${E(t.title)}</button>`).join('')}</div>`);
    box.querySelectorAll('.edp').forEach(b => b.onclick = () => edit(pages.find(p => p.id === b.dataset.id)));
    box.querySelectorAll('.starter').forEach(b => b.onclick = () => edit({ ...STARTERS[+b.dataset.i], published: false, in_nav: true }));
    box.querySelectorAll('.delp').forEach(b => b.onclick = async () => { const p = pages.find(x => x.id === b.dataset.id); if (!await ui.confirm(`Delete the page “${p.title}”?`, 'Delete', true)) return;
      try { await store().deleteSchoolPage(p.id); ui.toast('Deleted'); ed.innerHTML = ''; draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
    box.querySelectorAll('.mv').forEach(b => b.onclick = async () => { const i = +b.dataset.i, j = i + +b.dataset.d; const list = pages.slice(); [list[i], list[j]] = [list[j], list[i]];
      try { for (let k = 0; k < list.length; k++) if (list[k].position !== k) await store().saveSchoolPage({ ...list[k], position: k }); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  };
  const edit = p => {
    const isNew = !p.id;
    ed.innerHTML = D.panel(isNew ? 'New page' : 'Edit: ' + E(p.title), `<form class="stackform pform2">
      <div class="row2"><label>Title<input name="title" required maxlength="80" value="${E(p.title || '')}"></label>
        <label>Address<span class="slugf"><small>${E(SITE())}/${E(sc.slug)}/</small><input name="slug" required maxlength="40" pattern="[a-z0-9][a-z0-9-]*[a-z0-9]" value="${E(p.slug || '')}"></span></label></div>
      <label>Text<textarea name="body" rows="14" maxlength="20000">${E(p.body || '')}</textarea></label>${FORMAT_HELP}
      <label class="check"><input type="checkbox" name="published" ${p.published ? 'checked' : ''}> Published (anyone can see it)</label>
      <label class="check"><input type="checkbox" name="in_nav" ${p.in_nav !== false ? 'checked' : ''}> Show in the site's menu</label>
      <div class="row end"><button type="button" class="btn ghost cx">Cancel</button><button type="button" class="btn ghost pv">${ico('eye')} Preview</button><button class="btn y">${isNew ? 'Create the page' : 'Save'}</button></div><p class="formmsg" aria-live="polite"></p>
      <div class="ppv spage" hidden></div></form>`);
    const f = ed.querySelector('form');
    f.title.oninput = () => { if (isNew && !f.dataset.touched) f.slug.value = STEM.schoolSlug(f.title.value).slice(0, 40); };
    f.slug.oninput = () => { f.dataset.touched = '1'; f.slug.value = f.slug.value.toLowerCase().replace(/[^a-z0-9-]/g, ''); };
    f.querySelector('.cx').onclick = () => { ed.innerHTML = ''; };
    f.querySelector('.pv').onclick = () => { const b = f.querySelector('.ppv'); b.hidden = !b.hidden; b.innerHTML = `<h2>${E(f.title.value)}</h2>${pageText(f.body.value)}`; };
    f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Saving…';
      try { await store().saveSchoolPage({ id: p.id, school_id: sc.id, title: f.title.value, slug: f.slug.value, body: f.body.value, published: f.published.checked, in_nav: f.in_nav.checked, position: isNew ? pages.length : p.position });
        ui.toast(isNew ? 'Page created' : 'Saved'); ed.innerHTML = ''; draw(); } catch (er) { m.textContent = ui.err(er); } };
    ed.scrollIntoView({ behavior: 'smooth', block: 'start' }); f.title.focus();
  };
  el.querySelector('.newp').onclick = () => edit({ published: false, in_nav: true });
  draw();
});

/* ---------- Notices ---------- */
add('news', async el => {
  const sc = need(el); if (!sc) return;
  el.innerHTML = D.head('Notices', `Notices on ${E(sc.name)}'s site. All the school's teachers can post them.`, `<button class="btn y sm addn">${ico('plus')} New notice</button>`) + `<div class="nform"></div><div class="nlist">${ui.loading}</div>`;
  const list = el.querySelector('.nlist'), form = el.querySelector('.nform');
  // how many have opened the notices screen since each was posted: numbers only, never who
  const readBy = c => !c || !c.students ? '' : `<small>Read by ${c.students_read} of ${c.students} students</small>${c.families ? `<small>Read by ${c.families_read} of ${c.families} families</small>` : ''}`;
  const draw = async () => { const n = await safe(() => store().getNews(sc.id), []), reads = new Map((await safe(async () => store().noticeReadCounts ? store().noticeReadCounts(sc.id) : [], [])).map(c => [c.id, c]));
    list.innerHTML = n.length ? D.panel(`${n.length} notice${n.length === 1 ? '' : 's'}`, D.rows(n.map(x => `<li><div><span class="ricon">${ico('megaphone')}</span><span class="rtext"><b>${E(x.title)}</b><small>${E(ui.fmtDate(x.date))}${x.tag ? ' · ' + E(x.tag) : ''}</small>${readBy(reads.get(x.id))}</span><span class="rside"><button class="sib deln" data-id="${E(x.id)}" aria-label="Delete ${E(x.title)}">${ico('trash')}</button></span></div></li>`)))
      : D.empty('No notices yet. Post the first one.');
    list.querySelectorAll('.deln').forEach(b => b.onclick = async () => { if (!await ui.confirm('Delete this notice?', 'Delete', true)) return; try { await store().deleteNews(b.dataset.id); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } }); };
  el.querySelector('.addn').onclick = () => {
    form.innerHTML = D.panel('New notice', `<form class="stackform"><div class="row2"><label>Title<input name="title" required maxlength="120"></label><label>Label <small class="muted">(optional, e.g. Exams)</small><input name="tag" maxlength="30"></label></div>
      <div class="row2"><label>Date<input name="date" type="date" required value="${new Date().toISOString().slice(0, 10)}"></label><label>Link <small class="muted">(optional, https://)</small><input name="link" type="url" maxlength="300"></label></div>
      <label>Text<textarea name="body" rows="4" maxlength="2000"></textarea></label><div class="row end"><button type="button" class="btn ghost cx">Cancel</button><button class="btn y">Post</button></div><p class="formmsg"></p></form>`);
    const f = form.querySelector('form'); f.querySelector('.cx').onclick = () => { form.innerHTML = ''; }; f.title.focus();
    f.onsubmit = async e => { e.preventDefault(); if (f.link.value && !/^https:\/\//.test(f.link.value)) { f.querySelector('.formmsg').textContent = 'The link must start with https://'; return; }
      try { await store().saveNews({ school_id: sc.id, title: f.title.value.trim(), tag: f.tag.value.trim(), date: f.date.value, body: f.body.value.trim(), link: f.link.value.trim(), link_text: f.link.value ? 'Read more' : '' }); form.innerHTML = ''; ui.toast('Posted'); draw(); }
      catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); } };
  };
  draw();
});
add('public', async el => { const sc = need(el); if (sc) location.replace('#s/' + sc.slug); });

/* ---------- People ---------- */
let ptab = 'teachers';
add('people', async el => {
  const sc = need(el); if (!sc) return;
  el.innerHTML = D.head('Teachers and students', `Everyone in ${E(sc.name)}.`) + ui.loading;
  const people = await safe(() => store().schoolPeople(sc.id), []);
  const groups = { waiting: people.filter(p => p.role === 'pending'), teachers: people.filter(p => ['teacher', 'admin'].includes(p.role)), students: people.filter(p => p.role === 'student') };
  if (!groups[ptab] || (ptab === 'waiting' && !sc.admin)) ptab = 'teachers';
  if (sc.admin && groups.waiting.length && !el.dataset.seen) { ptab = 'waiting'; el.dataset.seen = '1'; }
  const acts = p => !sc.admin || p.id === me().id || p.role === 'admin' ? '' : p.role === 'pending'
    ? `<button class="btn y sm act" data-a="approve" data-id="${E(p.id)}">Approve</button><button class="btn ghost sm act" data-a="decline" data-id="${E(p.id)}">Decline</button>`
    : `${p.role === 'teacher' ? (p.school_admin ? `<button class="btn ghost sm act" data-a="unadmin" data-id="${E(p.id)}">Stop being admin</button>` : `<button class="btn ghost sm act" data-a="admin" data-id="${E(p.id)}">Make admin</button>`) : ''}<button class="btn ghost sm act" data-a="remove" data-id="${E(p.id)}">Remove from school</button>`;
  el.innerHTML = D.head('Teachers and students', `Everyone in ${E(sc.name)}.`, `${sc.admin ? `<button class="btn ghost sm addt">${ico('plus')} Add teachers</button>` : ''}<button class="btn y sm adds">${ico('plus')} Add students</button>`) +
    `<div class="tabs" role="tablist">${[['teachers', 'Teachers'], ['students', 'Students'], ...(sc.admin ? [['waiting', 'Waiting']] : [])].map(([k, t]) => `<button role="tab" data-t="${k}" class="${k === ptab ? 'on' : ''}" aria-selected="${k === ptab}">${t} <span class="badge">${groups[k].length}</span></button>`).join('')}</div>
    <div class="row"><input type="search" class="pq" placeholder="Search names" aria-label="Search names"></div><div class="ptbl"></div>`;
  const draw = () => { const q = el.querySelector('.pq').value.toLowerCase();
    const rows = groups[ptab].filter(p => !q || (p.full_name + ' ' + p.username).toLowerCase().includes(q));
    el.querySelector('.ptbl').innerHTML = `<div class="scroll">${ui.table([
      { h: 'Name', v: p => `${ptab === 'students' ? `<a href="#student-${E(p.id)}"><b>${E(p.full_name)}</b></a>` : `<b>${E(p.full_name)}</b>`}${p.school_admin ? ' ' + D.chip('School admin', 'green') : ''}<br><small class="muted">${E(p.username)}</small>` },
      { h: ptab === 'students' ? 'Grade' : 'Teaches', v: p => E(p.grade || '') }, { h: 'Role', v: p => D.chip(ROLE[p.role] || p.role, p.role === 'pending' ? 'amber' : '') },
      { h: 'Joined', v: p => E(ui.fmtDate(p.created_at)) }, ...(sc.admin ? [{ h: '', v: acts }] : [])], rows, ptab === 'waiting' ? 'Nobody is waiting.' : 'Nobody here yet.')}</div>`;
    el.querySelectorAll('.act').forEach(b => b.onclick = async () => { const p = people.find(x => x.id === b.dataset.id), a = b.dataset.a;
      const ask = { remove: `Remove ${p.full_name} from ${sc.name}? ${p.role === 'student' ? 'They leave the school\'s classes and keep their account as an independent student.' : 'Their classes pass to you, and their account waits until a school approves it again.'}`, decline: `Decline ${p.full_name}'s request to join?` }[a];
      if (ask && !await ui.confirm(ask, a === 'remove' ? 'Remove' : 'Decline', true)) return;
      try { await store().setSchoolMember(p.id, a); ui.toast({ approve: 'Approved: they can now create classes', decline: 'Declined', admin: 'Now a school admin', unadmin: 'No longer a school admin', remove: 'Removed from the school' }[a]); STEM.route({ keepScroll: true }); }
      catch (e) { ui.toast(ui.err(e), 'bad'); } }); };
  el.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { ptab = b.dataset.t; el.querySelectorAll('.tabs button').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-selected', String(x === b)); }); draw(); });
  el.querySelector('.pq').oninput = draw;
  el.querySelector('.adds').onclick = () => STEM.addUsersDialog('student');
  const at = el.querySelector('.addt'); if (at) at.onclick = () => STEM.addUsersDialog('teacher');
  draw();
});

/* ---------- How people join ---------- */
add('join', async el => {
  const sc0 = need(el, true); if (!sc0) return;
  let [sc, code, classes] = await Promise.all([safe(() => store().getSchoolById(sc0.id), sc0), safe(() => store().teacherCode(sc0.id), null), safe(() => store().listClasses(), [])]);
  const mine = classes.filter(c => c.school_id === sc.id && !c.archived);
  el.innerHTML = D.head('How people join', `Codes and links for ${E(sc.name)}. Students and teachers make their own accounts with them.`) +
    `<div class="dgrid2">${D.panel('Teachers', `<p>Give new teachers the <b>teacher code</b>. With it they become teachers of ${E(sc.name)} at once.</p>
        <div class="bigcode"></div>
        <p class="muted">Make a new code if the old one was shared too widely. The old code stops working.</p>
        <label class="check"><input type="checkbox" class="treq" ${sc.teacher_requests !== false ? 'checked' : ''}> Teachers without the code may ask to join (you approve them in Teachers and students)</label>
        <p>Sign-up link for teachers: <a href="#signup-teacher" data-jointeach>${E(SITE() + STEM.at.path('signup-teacher'))}</a></p>`)}
      ${D.panel('Students', `<p>Each class has its own <b>class code</b>. A student who signs up with it joins the class and ${E(sc.name)}.</p>
        ${mine.length ? `<div class="scroll">${ui.table([{ h: 'Class', v: c => `<a href="#class-${E(c.id)}"><b>${E(c.name)}</b></a>` }, { h: 'Students', v: c => String(+c.member_count || 0) }, { h: 'Code', v: c => `<code>${E(c.code || '')}</code>` }], mine)}</div>` : D.empty('No classes yet. Teachers create them in Academy.', '<a class="btn sm" href="#classes">Create a class</a>')}
        <p class="muted">You can also make student logins yourself in Teachers and students → Add students, and print login slips.</p>`)}
      ${D.panel('Your school\'s address', `<p class="saddr"><a href="#s/${E(sc.slug)}"><b>${E(SITE())}/${E(sc.slug)}</b></a></p><p class="muted">The site has a Join page that explains all of this to visitors.</p><button class="btn ghost sm cpaddr">${ico('copy')} Copy the address</button>`)}</div>`;
  el.querySelector('.cpaddr').onclick = () => ui.copy(siteUrl(sc));
  el.querySelector('[data-jointeach]').onclick = () => { try { sessionStorage.setItem('branaSignupSchool', sc.slug); } catch (e) {} };
  const show = () => { const box = el.querySelector('.bigcode');   // a school with no code yet is offered one; Copy always takes the code on the screen
    box.innerHTML = code ? `<code class="tcode">${E(code)}</code><button class="btn ghost sm cpc">${ico('copy')} Copy</button><button class="btn ghost sm newc">New code</button>` : '<button class="btn y newc">Make a code</button>';
    if (code) box.querySelector('.cpc').onclick = () => ui.copy(code);
    box.querySelector('.newc').onclick = async () => { if (code && !await ui.confirm('Make a new teacher code? The old one stops working.', 'Make a new code')) return;
      try { code = await store().resetTeacherCode(sc.id); show(); ui.toast('New teacher code made'); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; };
  show();
  el.querySelector('.treq').onchange = async e => { try { await store().saveSchool(sc.id, { teacher_requests: e.target.checked }); ui.toast('Saved'); } catch (er) { e.target.checked = !e.target.checked; ui.toast(ui.err(er), 'bad'); } };
});

/* ---------- Classes ---------- */
add('classes', async el => {
  const sc = need(el); if (!sc) return;
  el.innerHTML = D.head('Classes', `All classes of ${E(sc.name)}.`) + ui.loading;
  const [classes, people] = await Promise.all([safe(() => store().listClasses(), []), safe(() => store().schoolPeople(sc.id), [])]);
  const mine = classes.filter(c => c.school_id === sc.id), who = Object.fromEntries(people.map(p => [p.id, p.full_name]));
  el.innerHTML = D.head('Classes', `All classes of ${E(sc.name)}.`, `<a class="btn y sm" href="#classes">${ico('plus')} Create a class</a>`) +
    (mine.length ? D.panel(`${mine.length} class${mine.length === 1 ? '' : 'es'}`, `<div class="scroll">${ui.table([{ h: 'Class', v: c => `<a href="#class-${E(c.id)}"><b>${E(c.name)}</b></a>${c.archived ? ' ' + D.chip('Archived') : ''}<br><small class="muted">${E([c.grade, (STEM.state.subjects.find(s => s.id === c.subject_id) || {}).name].filter(Boolean).join(' · '))}</small>` },
      { h: 'Teacher', v: c => E(who[c.owner_id] || '') }, { h: 'Students', v: c => String(+c.member_count || 0) }, { h: 'Code', v: c => `<code>${E(c.code || '')}</code>` }], mine)}</div>`) : D.empty('No classes yet.', '<a class="btn sm" href="#classes">Create a class</a>'));
});

/* ---------- Settings and activity ---------- */
add('settings', async el => {
  const sc0 = need(el, true); if (!sc0) return;
  const sc = await safe(() => store().getSchoolById(sc0.id), sc0) || sc0;
  el.innerHTML = D.head('School settings', `Who can find and join ${E(sc.name)}.`) + `<form class="stackform setf">
    ${D.panel('Visibility', `<label class="check"><input type="checkbox" name="listed" ${sc.listed !== false ? 'checked' : ''}> List the school on Supademy, so people can find it (the site at ${E(SITE())}/${E(sc.slug)} works either way)</label>`)}
    ${D.panel('Teachers', `<label class="check"><input type="checkbox" name="teacher_requests" ${sc.teacher_requests !== false ? 'checked' : ''}> Teachers without the teacher code may ask to join</label>`)}
    ${D.panel('Address and status', `<dl class="kv"><dt>Address</dt><dd><code>${E(SITE())}/${E(sc.slug)}</code></dd><dt>Status</dt><dd>${E(sc.status === 'active' ? 'Open' : sc.status)}</dd></dl><p class="muted">To change the address, write to the Supademy team.</p>`)}
    <div class="row end"><p class="formmsg" aria-live="polite"></p><button class="btn y">Save</button></div></form>`;
  const f = el.querySelector('.setf');
  f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Saving…';
    try { await store().saveSchool(sc.id, { listed: f.listed.checked, teacher_requests: f.teacher_requests.checked }); m.textContent = ''; ui.toast('Saved'); await refreshSchool(); } catch (er) { m.textContent = ui.err(er); } };
});
const ACTION = { 'school.create': 'School created', 'schools.update': 'School site changed', 'school.teacher_code': 'New teacher code', 'school.member.approve': 'Teacher approved', 'school.member.decline': 'Request declined',
  'school.member.admin': 'Made a school admin', 'school.member.unadmin': 'No longer a school admin', 'school.member.remove': 'Removed from the school', 'user.role': 'Role changed', 'user.create': 'Accounts created', 'user.reset': 'Password reset', 'user.update': 'Account changed', 'content.removed': 'Content removed' };
add('activity', async el => {
  const sc = need(el, true); if (!sc) return;
  el.innerHTML = D.head('Activity log', `What changed in ${E(sc.name)}, and who did it. Nobody can change this log.`) + ui.loading;
  const rows = await safe(() => store().schoolAudit(sc.id), []);
  el.innerHTML = D.head('Activity log', `What changed in ${E(sc.name)}, and who did it. Nobody can change this log.`) + (rows.length ? `<div class="scroll">${ui.table([{ h: 'When', v: a => E(ui.fmtDate(a.at)) + `<br><small class="muted">${E(D.ago(a.at))}</small>` },
    { h: 'Who', v: a => E(a.actor_name || '—') }, { h: 'What', v: a => E(ACTION[a.action] || a.action) }, { h: 'Details', v: a => E(Object.entries(a.details || {}).filter(([k]) => ['username', 'name', 'slug', 'from', 'to', 'count'].includes(k)).map(([k, x]) => `${k}: ${x}`).join(', ')) }], rows)}</div>` : D.empty('Nothing yet.'));
});

/* ---------- Older addresses in Academy now open My school ---------- */
P.academy = P.academy || {};
P.academy.school = async () => location.replace('#my/school');
P.academy.teachers = async () => location.replace('#my/school/people');
P.academy.settings = async () => location.replace('#my/school/settings');
document.addEventListener('click', e => { const a = e.target.closest('[data-jointeach]'); if (a && STEM.state.schoolSite) try { sessionStorage.setItem('branaSignupSchool', STEM.state.schoolSite.slug); } catch (er) {} });

/* =================================================================== Admin → Schools (the Supademy team) */
const RSTATUS = { new: ['New', 'amber'], contacted: ['Contacted', ''], approved: ['School created', 'green'], declined: ['Declined', 'red'] };
const tabs = STEM.adminTabs = STEM.adminTabs || [];
const i = tabs.findIndex(t => t.key === 'schools');
const schoolsTab = { key: 'schools', name: 'Schools', async render(el) {
  el.innerHTML = ui.loading;
  const [list, reqs] = await Promise.all([safe(() => store().listSchools(true), []), safe(() => store().listSchoolRequests(), [])]);
  const chip = st => D.chip((RSTATUS[st] || [st])[0], (RSTATUS[st] || [])[1] || '');
  const open = reqs.filter(r => !r.school_id && r.status !== 'declined');
  el.innerHTML = `<h3>Schools that asked to join <span class="badge">${reqs.filter(r => r.status === 'new').length} new</span></h3>
    <p class="note">From the “We are a school” sign-up. Contact the school, then create it: it gets its own site at ${E(SITE())}/&lt;address&gt; and the person who asked becomes its school admin.</p>
    ${reqs.length ? `<div class="scroll">${ui.table([
      { h: 'School', v: r => `<b>${E(r.school_name)}</b><br><small class="muted">${E([r.city, r.region, r.country].filter(Boolean).join(', '))}${r.students ? ' · ' + r.students + ' students' : ''}</small>${r.message ? `<br><small>${E(r.message)}</small>` : ''}` },
      { h: 'Contact', v: r => `${E(r.contact_name)}${r.contact_role ? ` <small class="muted">(${E(r.contact_role)})</small>` : ''}<br>${r.phone ? `<a href="tel:${E(r.phone.replace(/\s/g, ''))}">${E(r.phone)}</a> ` : ''}${r.email ? `<a href="mailto:${E(r.email)}">${E(r.email)}</a>` : ''}${r.account ? `<br><small class="muted">account: ${E(r.account.username)}</small>` : ''}` },
      { h: 'Sent', v: r => E(ui.fmtDate(r.created_at)) },
      { h: 'Status', v: r => r.school_id ? `${chip('approved')}<br><a href="#s/${E((list.find(s => s.id === r.school_id) || {}).slug || '')}">Open the school</a>`
        : `${chip(r.status)}<br><select class="rqs" data-id="${E(r.id)}" aria-label="Status of ${E(r.school_name)}">${['new', 'contacted', 'declined'].map(k => `<option value="${k}" ${k === r.status ? 'selected' : ''}>${RSTATUS[k][0]}</option>`).join('')}</select>` },
      { h: '', v: r => r.school_id || r.status === 'declined' ? '' : `<button class="btn y sm mk" data-id="${E(r.id)}">Create the school</button>` }], reqs)}</div>` : '<p class="empty">No school has asked to join yet.</p>'}
    <div class="row between" style="margin-top:28px"><h3 style="margin:0">Schools on Supademy <span class="badge">${list.length}</span></h3></div>
    <div class="scroll">${ui.table([{ h: 'School', v: s => `<a href="#s/${E(s.slug)}"><b>${E(s.name)}</b></a>${STEM.demoTag(s)}${s.name_am ? `<br><small lang="am">${E(s.name_am)}</small>` : ''}` },
      { h: 'Address', v: s => `<code>/${E(s.slug)}</code>` }, { h: 'Where', v: s => E([s.city, s.region].filter(Boolean).join(', ')) },
      { h: 'Listed', v: s => s.listed === false ? 'Hidden' : 'Yes' },
      { h: 'Status', v: s => `<select class="sst" data-id="${E(s.id)}" aria-label="Status of ${E(s.name)}">${[['active', 'Open'], ['suspended', 'Suspended']].map(([k, t]) => `<option value="${k}" ${k === s.status ? 'selected' : ''}>${t}</option>`).join('')}</select>` },
      { h: '', v: s => `<button class="btn sm ghost mng" data-id="${E(s.id)}">${ico('gear')} Manage</button>` }], list)}</div>
    <p class="note">The Supademy team belongs to no school. <b>Manage</b> opens a school's own dashboard (terms, sections, people, report cards, site) for you, until you stop.</p>`;
  el.querySelectorAll('.mng').forEach(b => b.onclick = () => STEM.manageSchool(b.dataset.id));
  el.querySelectorAll('.rqs').forEach(sel => sel.onchange = async () => { try { await store().setSchoolRequestStatus(sel.dataset.id, sel.value); ui.toast('Saved'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  el.querySelectorAll('.sst').forEach(sel => sel.onchange = async () => { const s = list.find(x => x.id === sel.dataset.id);
    if (sel.value === 'suspended' && !await ui.confirm(`Suspend ${s.name}? Its site closes and only its admins can see it until it is opened again.`, 'Suspend', true)) { sel.value = s.status; return; }
    try { await store().setSchoolStatus(s.id, sel.value); ui.toast('Saved'); } catch (e) { ui.toast(ui.err(e), 'bad'); sel.value = s.status; } });
  el.querySelectorAll('.mk').forEach(b => b.onclick = () => { const r = reqs.find(x => x.id === b.dataset.id);
    const m = ui.modal(`<h3>Create ${E(r.school_name)}</h3><form class="stackform mkf">
      <label>School name<input name="name" required maxlength="120" value="${E(r.school_name)}"></label>
      <label>Address<span class="slugf"><small>${E(SITE())}/</small><input name="slug" required maxlength="50" value="${E(STEM.schoolSlug(r.school_name))}"></span><small class="muted">Small letters, numbers and dashes. Only the Supademy team can change it later.</small></label>
      <p class="note">${r.account ? `<b>${E(r.account.full_name || r.account.username)}</b> (${E(r.account.username)}) becomes the school's first admin.` : 'The account that asked no longer exists: make a school admin afterwards in Users.'}</p>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Create the school</button></div><p class="formmsg" aria-live="polite"></p></form>`);
    const f = m.el.querySelector('.mkf'); m.el.querySelector('.c').onclick = () => m.close();
    f.slug.oninput = () => { f.slug.value = f.slug.value.toLowerCase().replace(/[^a-z0-9-]/g, ''); };
    f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Creating…';
      try { await store().approveSchoolRequest(r.id, f.slug.value, f.elements.name.value); m.close(); ui.toast('School created. Its admin can now set it up.'); STEM.route({ keepScroll: true }); }
      catch (er) { msg.textContent = ui.err(er); } };
  });
} };
if (i >= 0) tabs[i] = schoolsTab; else tabs.push(schoolsTab);
})();
