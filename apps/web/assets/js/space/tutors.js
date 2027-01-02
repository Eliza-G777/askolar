/* Tutors: tutors offer lessons, families find a checked tutor and ask for sessions.
   Public:  #tutors (find a tutor), #tutor/<username> (a tutor's page)
   Tutors:  #my/tutors (overview), /profile, /requests, /reviews, /page
   Families (students and parents): #my/tutors (find), /mine (my requests and messages), /safety
   Supademy team: #my/admin/tutors (check the ID and a reference, then list; the agreement texts)
   Safety (also in the database): students ask for online sessions, parents for in-person ones; only an area, never an address. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages, add = (k, f) => { (P.tutors = P.tutors || {})[k] = f; };
const me = () => STEM.state.user, role = () => (me() || {}).role;
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#059669';

// What tutors can teach: the Supademy subjects plus common school subjects
const EXTRA = [['english', 'English'], ['amharic', 'Amharic'], ['oromo', 'Afaan Oromoo'], ['general-science', 'General science'], ['geography', 'Geography'], ['history', 'History'],
  ['civics', 'Civics'], ['economics', 'Economics'], ['ict', 'ICT'], ['exam-prep', 'National exam preparation'], ['reading', 'Reading and writing (early grades)']];
const SUBJECTS = () => [...STEM.state.subjects.filter(s => s.published !== false).map(s => [s.id, s.name]), ...EXTRA];
const subjName = id => (SUBJECTS().find(([k]) => k === id) || [id, id])[1];
const GRADES = ['KG', 'Grade 1-4', 'Grade 5-8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University'];
STEM.tutorLists = { subjects: SUBJECTS, name: subjName, grades: GRADES, photo: (t, cls) => photo(t, cls), card: (t, link) => card(t, link) };
const now = t => !!STEM.match && STEM.match.now(t);
const LANGS = ['Amharic', 'English', 'Afaan Oromoo', 'Kiswahili', 'Tigrinya', 'Somali'];
const DAYS = [['mon', 'Mon'], ['tue', 'Tue'], ['wed', 'Wed'], ['thu', 'Thu'], ['fri', 'Fri'], ['sat', 'Sat'], ['sun', 'Sun']];
const LONG = [['mon', 'Monday'], ['tue', 'Tuesday'], ['wed', 'Wednesday'], ['thu', 'Thursday'], ['fri', 'Friday'], ['sat', 'Saturday'], ['sun', 'Sunday']];
const SLOTS = [['morning', 'Morning'], ['afternoon', 'Afternoon'], ['evening', 'Evening']];
const STATUS = { waiting_parent: ['Waiting for a parent', 'amber'], parent_declined: ['Your parent said no', 'red'], requested: ['Waiting for the tutor', 'amber'], accepted: ['Accepted', 'green'], declined: ['Declined', 'red'], cancelled: ['Cancelled', ''], completed: ['Finished', ''] };
const PSTATUS = { draft: ['Draft', ''], submitted: ['Being checked', 'amber'], approved: ['Listed', 'green'], rejected: ['Needs changes', 'red'], suspended: ['Paused', 'red'] };
const stars = n => n == null ? '' : `<span class="stars" aria-label="${n} of 5 stars">${'★'.repeat(Math.round(n))}${'☆'.repeat(5 - Math.round(n))}</span>`;
const initials = n => String(n || '?').trim().split(/\s+/).slice(0, 2).map(x => x[0]).join('').toUpperCase();
const photo = (t, cls = 'tphoto') => t.photo && !STEM.lowData.skip(t.photo) ? `<img class="${cls}" src="${E(t.photo)}" alt="">` : `<span class="${cls} none" style="--tc:${hex(t.color)}">${E(initials(t.full_name))}</span>`;
const modes = t => [t.online ? 'Online' : '', t.in_person ? 'In person' + (t.areas ? ' · ' + t.areas : '') : ''].filter(Boolean).join(' · ');
const modesHTML = t => [t.online ? 'Online' : '', t.in_person ? 'In person' : '', t.in_person ? t.areas : ''].filter(Boolean).map(x => `<span>${E(x)}</span>`).join(', ');
const rules = async () => (await safe(() => store().tutorRules(), STEM.TUTOR_RULES_DEFAULT)) || STEM.TUTOR_RULES_DEFAULT;
const readImage = (file, max = 400) => new Promise((res, rej) => {
  if (!file || !/^image\/(png|jpeg|webp)$/.test(file.type)) { rej(new Error('Choose a PNG, JPEG or WebP photo.')); return; }
  const fr = new FileReader(); fr.onerror = () => rej(new Error('That photo could not be read.'));
  fr.onload = () => { const img = new Image(); img.onerror = () => rej(new Error('That photo could not be opened.'));
    img.onload = () => { const side = Math.min(img.width, img.height), c = document.createElement('canvas'), n = Math.min(max, side); c.width = c.height = n;
      c.getContext('2d').drawImage(img, (img.width - side) / 2, (img.height - side) / 2, side, side, 0, 0, n, n);
      let d = c.toDataURL('image/webp', 0.85); if (!d.startsWith('data:image/webp')) d = c.toDataURL('image/jpeg', 0.85); res(d); };
    img.src = fr.result; };
  fr.readAsDataURL(file);
});

/* ---------- A tutor's card (the list, the preview in the editor) ---------- */
// a marketplace card: who, what they teach, how they are checked and rated, and the price per hour
const price = t => +t.hour_rate === 0 && t.hour_rate != null ? '<span class="tprice note2">Free</span>' : t.hour_rate != null ? `<span class="tprice"><b>${Number(t.hour_rate).toLocaleString()}</b> birr<small>/hour</small></span>` : t.rate_note ? `<span class="tprice note2">${E(t.rate_note)}</span>` : '<span class="tprice note2">Ask for the price</span>';
const top = t => (+t.stars || 0) >= 4.5 && (+t.reviews || 0) >= 3;
const card = (t, link = true, fav, why = []) => `<${link ? `a href="#tutor/${E(t.username)}"` : 'div'} class="tcard tcard2${top(t) ? ' dark' : ''}" style="--tc:${hex(t.color)}">
  ${link && fav !== undefined ? `<button type="button" class="tfav${fav ? ' on' : ''}" data-u="${E(t.username)}" aria-pressed="${!!fav}" title="${fav ? 'Remove from favourites' : 'Add to favourites'}">${ico('heart')}</button>` : ''}
  <div class="tbadges">${now(t) ? '<span class="tb top">Available now</span>' : ''}${t.verified ? `<span class="tb ok" title="The Supademy team checked this tutor's ID and a reference">${ico('check')} Checked</span>` : ''}${top(t) ? '<span class="tb top">★ Top tutor</span>' : !t.reviews ? '<span class="tb new">New tutor</span>' : ''}${t.reviews ? `<span class="tb star">★ ${t.stars}</span>` : ''}</div>
  <div class="ttop">${photo(t)}<div class="tname"><b>${E(t.full_name || 'Your name')}</b><small>${E((t.subjects || []).slice(0, 2).map(subjName).join(' and ') || 'Tutor')}</small></div></div>
  <p class="thead">${E(t.headline || 'Your headline')}</p>
  <div class="tstats">${+t.sessions ? `<span>${ico('users')} ${+t.sessions} session${+t.sessions === 1 ? '' : 's'}</span>` : ''}${+t.reviews ? `<span>${ico('star')} ${+t.reviews} review${+t.reviews === 1 ? '' : 's'}</span>` : ''}<span>${ico('globe')} ${E(modes(t) || 'Online')}</span></div>
  ${DAYS.some(([d]) => ((t.availability || {})[d] || []).length) ? `<div class="tdays"><span class="sr">Usually free</span>${DAYS.map(([d, l]) => (t.availability[d] || []).length ? `<span class="on">${l}</span>` : `<span aria-hidden="true">${l}</span>`).join('')}</div>` : ''}
  ${t.trial_offer ? `<p class="ttrial">${ico('spark')} ${E(t.trial_offer)}</p>` : ''}
  ${why.length ? `<div class="twhy"><b>Why this tutor</b><ul>${why.map(w => `<li>${E(w[1])}</li>`).join('')}</ul></div>` : ''}
  <div class="tfoot">${price(t)}<span class="btn sm tview">View more</span></div>
</${link ? 'a' : 'div'}>`;

/* ---------- Find a tutor (public page and the families' dashboard) ---------- */
const finder = async (box, { inApp = false } = {}) => {
  box.innerHTML = ui.loading;
  const list = await safe(() => store().tutorDirectory(), []);
  if (!list.length) { box.innerHTML = `<div class="frnone"><p><b>No tutors are listed yet.</b></p><p>Tutors appear here after the Supademy team checks them.</p>${inApp ? '' : `<p><a class="btn ghost" ${STEM.at.link('learn')}>See the free courses</a></p>`}</div>`; return list; }
  // favourites: only signed-in families get the heart, and only once the database has the feature (a null means not yet)
  const favs = me() && ['student', 'parent'].includes(role()) ? await safe(() => store().myFavouriteTutors(), null) : null;
  const favSet = favs ? new Set(favs) : null;
  const subs = [...new Set(list.flatMap(t => t.subjects || []))];
  box.innerHTML = `<div class="fbar tfilters"><label class="fcell find"><span>Search</span><input type="search" class="tq" placeholder="Name, subject or town" aria-label="Search tutors"></label>
      ${STEM.fcell('Subject', 'class="ts"', [['', 'Any subject'], ...subs.map(s => [s, subjName(s)])])}${STEM.fcell('Grade', 'class="tg"', [['', 'Any grade'], ...GRADES.map(g => [g, g])])}${STEM.fcell('How', 'class="tm"', [['', 'Online or in person'], ['online', 'Online'], ['in_person', 'In person']])}
      ${list.some(t => DAYS.some(([d]) => ((t.availability || {})[d] || []).length)) ? STEM.fcell('Day', 'class="td"', [['', 'Any day'], ...LONG]) : ''}${STEM.fcell('Sort', 'class="to"', [['', 'Best for you'], ['stars', 'Best rated'], ['cheap', 'Lowest price'], ['sessions', 'Most sessions']])}</div>
    <div class="tgrid"></div>`;
  const grid = box.querySelector('.tgrid'), v = c => (box.querySelector(c) || {}).value || '';
  let L = null;
  const why = t => STEM.match.why(t, L, v('.td')), fits = t => why(t).reduce((n, w) => n + w[0], 0);
  const draw = () => { const q = v('.tq').toLowerCase().trim();
    const m = list.filter(t => (!v('.ts') || (t.subjects || []).includes(v('.ts'))) && (!v('.tg') || (t.grades || []).includes(v('.tg'))) && (!v('.tm') || t[v('.tm')]) && (!v('.td') || ((t.availability || {})[v('.td')] || []).length)
      && (!q || [t.full_name, t.headline, t.areas, ...(t.subjects || []).map(subjName)].join(' ').toLowerCase().includes(q)));
    const o = v('.to'), r = x => x.hour_rate == null ? 1e9 : +x.hour_rate;
    m.sort((a, b) => (favSet ? (favSet.has(b.user_id) ? 1 : 0) - (favSet.has(a.user_id) ? 1 : 0) : 0)
      || (o === 'stars' ? (+b.stars || 0) - (+a.stars || 0) : o === 'cheap' ? r(a) - r(b) : o === 'sessions' ? (+b.sessions || 0) - (+a.sessions || 0) : (fits(b) - fits(a)) || (now(b) - now(a)) || (top(b) - top(a)) || (!!b.verified - !!a.verified)));
    const fav = t => favSet ? favSet.has(t.user_id) : undefined;
    grid.innerHTML = m.length ? m.map(t => list.length > 1 && !inApp ? `<div class="tcwrap">${card(t, true, fav(t), why(t))}<button type="button" class="tcmp" data-u="${E(t.username)}" aria-pressed="false">${ico('layers')}<span>Compare</span></button></div>` : card(t, true, fav(t), why(t))).join('') : D.empty(list.length ? 'No tutor matches. Try another subject or way of learning.' : 'No tutors are listed yet. Tutors appear here after the Supademy team checks them.'); };
  box.querySelectorAll('input,select').forEach(x => x.oninput = draw);
  if (favSet) grid.onclick = async e => { const b = e.target.closest('.tfav'); if (!b) return; e.preventDefault(); e.stopPropagation();
    const t = list.find(x => x.username === b.dataset.u); if (!t) return;
    const on = !b.classList.contains('on');
    b.classList.toggle('on', on); b.setAttribute('aria-pressed', String(on)); b.title = on ? 'Remove from favourites' : 'Add to favourites';
    try { await store().setFavouriteTutor(t.user_id, on); on ? favSet.add(t.user_id) : favSet.delete(t.user_id); }
    catch (e2) { b.classList.toggle('on', !on); b.setAttribute('aria-pressed', String(!on)); ui.toast(e2.message || 'Could not save', 'bad'); } };
  draw();
  safe(() => STEM.match.learner(), null).then(x => { if (x && grid.isConnected) { L = x; draw(); } });
  if (list.length > 1 && !inApp) STEM.front('compare', box, list);
  return list;
};
const overrideLanding = () => {
  const i = STEM.pages.findIndex(x => x.name === 'product-tutors'); if (i >= 0) STEM.pages.splice(i, 1);
  STEM.pages.push({ name: 'product-tutors', match: r => r === 'tutors' ? {} : null, title: () => 'Tutors', async render(el) {
    const p = STEM.products.get('tutors'), u = me(), L = STEM.lp;
    if (STEM.products.state('tutors') === 'off') { el.innerHTML = ui.band('Tutors', 'This part of Supademy is switched off at the moment.'); return; }
    const [list] = await Promise.all([safe(() => store().tutorDirectory(), []), STEM.match && STEM.match.words()]);
    const ctas = !u ? '<a class="btn y" href="#signup-parent">I am a parent</a><a class="btn ghost" href="#tutors/teach">I want to tutor</a>'
      : role() === 'tutor' ? `<a class="btn y" href="#my/tutors">Open my tutoring ${ico('arrow')}</a>` : `<a class="btn y" href="#my/tutors">Find a tutor ${ico('arrow')}</a>${['student', 'parent'].includes(role()) ? '<a class="btn ghost" href="#my/tutors/mine">My requests</a>' : ''}`;
    const visual = '<div class="slhost" style="min-height:440px"></div>';
    el.innerHTML = L.hero({ p, title: 'A checked tutor, online or at home.', lead: 'Find a tutor by subject, grade and how you want to learn. The Supademy team checks every tutor\'s official ID in person and one reference before families can see them.', ctas,
        visual }) +
      L.sec('Find a tutor', list.length ? `${list.length} checked tutor${list.length === 1 ? '' : 's'}` : '', '<div class="tfind"></div>') +
      '<div class="tcland"></div>' +
      (u ? '' : L.sec('', '', `<div class="lcta"><div><h2>Teach and earn on Supademy.</h2><p>Choose your price and your hours. See what your lessons could come to, and how to start.</p></div><div class="lctas"><a class="btn y" href="#tutors/teach">See how teaching works</a></div></div>`)) +
      L.sec('How it works', '', L.steps([['Find', 'Choose a tutor by subject, grade and how you want to learn, or ask all tutors at once.'], ['Ask', 'Send a request with good times. Students ask for online sessions; parents can also ask for in-person ones.'],
        ['Agree', 'When the tutor accepts, you write to each other in Supademy and agree on the details and the price.'], ['Review', 'After the sessions, leave a short review for other families.']])) +
      L.sec('Safety comes first', 'Lessons can happen in a family\'s home, so these rules are built in.', L.feats([['shield', 'Checked tutors only', 'The Supademy team sees each tutor\'s official ID in person and calls a reference. ID numbers are never stored.'],
        ['users', 'Parents decide in person', 'Only a parent account can ask for an in-person session. Students ask for online ones.'], ['key', 'No home addresses', 'A request names only an area. Parents arrange in-person details by phone.'],
        ['message', 'Messages on Supademy', 'You write only after the tutor accepts. The Supademy team can read messages to keep children safe.'], ['file', 'A tutor agreement', 'Every tutor accepts the safety rules before they can be listed.'],
        ['flag', 'Report and pause', 'Report a profile at any time; the Supademy team can pause a tutor at once.']])) +
      L.sec('Questions', '', L.faq([['Does Supademy take payments?', 'You pay the tutor directly, for sessions and for courses. The tutor confirms it on Supademy, and a paid course then opens for you.'], ['How do I become a tutor?', 'Create a tutor account, write your profile and accept the tutor agreement. The Supademy team then meets you to check your ID and calls a reference.'],
        ['Can my child ask for a tutor?', 'Yes, for online sessions. For in-person sessions, a parent makes a Supademy account and asks.']])) + L.others('tutors');
    finder(el.querySelector('.tfind')); STEM.front('s-tutors', el, list);
    if (STEM.tutorCourses) STEM.tutorCourses.list(el.querySelector('.tcland'), { wrap: h => L.sec('Online courses by tutors', 'Weekly lectures you follow in your own time. Read what a course covers, then ask for a place.', h) });
  } });
};
overrideLanding();

/* ---------- YouTube on a tutor's page: nothing is fetched from YouTube but the pictures until a video is pressed ---------- */
const tube = t => { const vs = t.videos || [], ch = STEM.youtube.channel(t.channel_url); if (!vs.length && !ch) return '';
  return `<section class="ytshelf"><h3>${ico('video')} Watch me teach</h3>${vs.length ? `<div class="tubes">${vs.map((v, i) => `<button type="button" class="tubev" data-v="${E(v.id)}"><span class="tubep">${STEM.lowData.on() ? '' : `<img src="https://i.ytimg.com/vi/${E(v.id)}/mqdefault.jpg" alt="" loading="lazy" width="320" height="180">`}<i aria-hidden="true">▶</i></span><b>${E(v.title || 'Video ' + (i + 1))}</b></button>`).join('')}</div>` : ''}${ch ? `<p><a href="${E(ch)}" target="_blank" rel="noopener">My YouTube channel ↗</a></p>` : ''}</section>`; };
const tubeWire = el => el.querySelectorAll('.tubev').forEach(b => b.onclick = () => { const d = document.createElement('div'); d.className = 'tubev on'; d.innerHTML = `<div class="embed video"><iframe src="https://www.youtube-nocookie.com/embed/${E(b.dataset.v)}?autoplay=1" title="${E(b.querySelector('b').textContent)}" allowfullscreen allow="autoplay; encrypted-media; picture-in-picture" referrerpolicy="strict-origin-when-cross-origin"></iframe></div><b>${E(b.querySelector('b').textContent)}</b>`; b.replaceWith(d); });

/* ---------- A tutor's public page ---------- */
STEM.pages.push({
  name: 'tutor', match: r => { const m = /^tutor\/([a-z0-9._-]{2,40})$/.exec(r); return m ? { username: m[1] } : null; },
  title: () => (STEM.state.tutorPage || {}).full_name || 'Tutor',
  async render(el, { username }) {
    el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const t = await safe(() => store().tutorPage(username), null);
    if (!t) { el.innerHTML = ui.band('Tutor not found', 'This tutor is not listed on Supademy.') + '<div class="band"><div class="wrap"><a class="btn" href="#tutors">Find a tutor</a></div></div>'; return; }
    STEM.state.tutorPage = t;
    const u = me(), own = u && u.id === t.user_id, canAsk = u && ['student', 'parent'].includes(u.role);
    const av = t.availability || {}, hasAv = DAYS.some(([d]) => (av[d] || []).length);
    const favs = canAsk ? await safe(() => store().myFavouriteTutors(), null) : null;
    const isFav = favs && favs.includes(t.user_id);
    el.innerHTML = `<div class="tpage" style="--tc:${hex(t.color)}"><div class="tbanner"><div class="wrap">
        <div class="tid">${photo(t, 'tphoto big')}<div><h2>${E(t.full_name)}</h2><p class="thead">${E(t.headline)}</p>
          <p class="tbadges">${t.verified ? `<span class="tver">${ico('check')} ID and reference checked by Supademy</span>` : ''}${t.reviews ? `<span>${stars(t.stars)} ${t.stars} · ${t.reviews} review${t.reviews === 1 ? '' : 's'}</span>` : '<span>New on Supademy</span>'}${t.sessions ? `<span>${t.sessions} famil${t.sessions === 1 ? 'y' : 'ies'} helped</span>` : ''}</p>${t.verified ? '<p class="note tchk">Checked means: the Supademy team saw this tutor’s official ID in person and called one reference.</p>' : ''}</div></div>
        <div class="tact">${own ? '<a class="btn ghost" href="#my/tutors/profile">Edit my profile</a>' : canAsk ? '<button class="btn y ask">Ask for a session</button>' : !u ? `<a class="btn y" href="#login" data-next="tutor/${E(t.username)}">Log in to ask for a session</a><a class="btn ghost" href="#signup-parent">I am a parent: create an account</a>` : `<p class="note">Students and parents can ask for sessions.</p>`}<button class="btn ghost sharepage" type="button">Share</button>${favs ? `<button type="button" class="btn ghost favbtn${isFav ? ' on' : ''}" aria-pressed="${!!isFav}">${ico('heart')} ${isFav ? 'Favourited' : 'Favourite'}</button>` : ''}</div>
        ${own && t.status !== 'approved' ? `<p class="note warnline">${ico('clock')} Only you can see this page until the Supademy team lists your profile.</p>` : ''}</div></div>
      <div class="band"><div class="wrap tcols">
        <section><div class="tabout"><h3>About</h3>${ui.richText(t.bio || '')}</div>
          <div class="tplan"></div>
          <div class="tfront"></div>
          ${tube(t)}
          <div class="tcbox"></div>
          ${t.review_list && t.review_list.length ? `<h3>Reviews</h3><div class="treviews">${t.review_list.map(r => `<article>${stars(r.stars)}<p>${E(r.comment || '')}</p><small>${E(r.author)} · ${E(ui.fmtDate(r.created_at))}</small></article>`).join('')}</div>` : ''}</section>
        <aside class="tfacts">
          <div><span>Teaches</span><p class="tchips">${(t.subjects || []).map(s => `<span>${E(subjName(s))}</span>`).join('')}</p></div>
          ${(t.grades || []).length ? `<div><span>Grades</span><p>${E(t.grades.join(', '))}</p></div>` : ''}
          <div><span>How</span><p>${modesHTML(t)}</p></div>
          ${(t.languages || []).length ? `<div><span>Languages</span><p>${E(t.languages.join(', '))}</p></div>` : ''}
          ${t.hour_rate != null || t.rate_note ? `<div><span>Price</span><p>${t.hour_rate == null ? '' : +t.hour_rate === 0 ? '<b>Free</b><br>' : `<b>${Number(t.hour_rate).toLocaleString()} birr per hour</b><br>`}${E(t.rate_note || '')}<br><small class="muted">Agreed with the tutor. Supademy takes no payments.</small></p></div>` : ''}
          ${t.trial_offer ? `<div><span>First lesson</span><p>${ico('spark')} ${E(t.trial_offer)}</p></div>` : ''}
          ${hasAv ? `<div class="tusual"><span>Usually free</span><table class="tav"><tr><th></th>${SLOTS.map(([, l]) => `<th>${l}</th>`).join('')}</tr>${DAYS.filter(([d]) => (av[d] || []).length).map(([d, l]) => `<tr><th>${l}</th>${SLOTS.map(([s]) => `<td>${(av[d] || []).includes(s) ? '●' : ''}</td>`).join('')}</tr>`).join('')}</table></div>` : ''}
          <p class="muted small"><button class="linkbtn rep">Report this profile</button></p>
        </aside></div></div></div>`;
    tubeWire(el);
    const ask = el.querySelector('.ask'); if (ask) ask.onclick = () => requestDialog(t);
    el.querySelector('.sharepage').onclick = () => ui.share('tutor/' + t.username, t.full_name, t.headline);
    const favb = el.querySelector('.favbtn'); if (favb) favb.onclick = async () => { const on = !favb.classList.contains('on');
      favb.classList.toggle('on', on); favb.setAttribute('aria-pressed', String(on)); favb.lastChild.textContent = ' ' + (on ? 'Favourited' : 'Favourite');
      try { await store().setFavouriteTutor(t.user_id, on); } catch (er) { favb.classList.toggle('on', !on); favb.setAttribute('aria-pressed', String(!on)); favb.lastChild.textContent = ' ' + (!on ? 'Favourited' : 'Favourite'); ui.toast(ui.err(er), 'bad'); } };
    // planning the week is for the people who may ask: visitors, students and parents
    const pl = el.querySelector('.tplan'); if (!own && (!u || canAsk)) STEM.front('plan', pl, t, plan => requestDialog(t, plan)).then(() => { const x = el.querySelector('.tusual'); if (x && pl.firstChild) x.remove(); });
    if (STEM.studio) STEM.studio.front(el.querySelector('.tfront'), t);
    if (STEM.tutorCourses) STEM.tutorCourses.list(el.querySelector('.tcbox'), { username, title: '<h3>Courses</h3>' });
    el.querySelectorAll('[data-next]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('dscNext', a.dataset.next); } catch (e) {} });
    el.querySelector('.rep').onclick = () => STEM.reportDialog ? STEM.reportDialog({ target_type: 'tutor_profile', target_id: t.user_id, target_label: t.full_name, target_link: '#tutor/' + t.username }) : ui.toast('Write to the Supademy team about this profile.');
  }
});

/* ---------- Asking for a session ---------- */
const requestDialog = async (t, plan = {}) => {
  const u = me(), parent = u.role === 'parent', R = await rules();
  const canIn = t.in_person && parent, first = String(u.full_name || '').split(' ')[0];
  const m = ui.modal(`<h3>Ask ${E(t.full_name)} for sessions</h3><form class="stackform reqf">
    <label>Subject<select name="subject" required>${(t.subjects || []).map(s => `<option value="${E(subjName(s))}"${s === plan.subject ? ' selected' : ''}>${E(subjName(s))}</option>`).join('')}</select></label>
    <fieldset class="choice"><legend>How</legend>${t.online ? '<label class="opt"><input type="radio" name="mode" value="online" checked><span><b>Online</b><small>Video call</small></span></label>' : ''}
      ${t.in_person ? `<label class="opt${canIn ? '' : ' off'}"><input type="radio" name="mode" value="in_person" ${canIn ? (t.online ? '' : 'checked') : 'disabled'}><span><b>In person</b><small>${canIn ? E(t.areas || 'Agree on the place') : 'A parent asks for in-person sessions'}</small></span></label>` : ''}</fieldset>
    <label class="areaf" hidden>Your area <small class="muted">(town or sub-city only, never your home address)</small><input name="area" maxlength="120" placeholder="e.g. Bahir Dar, Kebele 4"></label>
    <div class="row2"><label>${parent ? 'Your child\'s first name' : 'Your first name'}<input name="learner_name" maxlength="40" value="${parent ? '' : E(first)}" ${parent ? 'required' : ''}></label>
      <label>Grade<select name="learner_grade"><option value="">Choose…</option>${ui.grades.concat(['Grade 1-4', 'Grade 5-8', 'KG', 'University']).map(g => `<option ${!parent && u.grade === g ? 'selected' : ''}>${g}</option>`).join('')}</select></label></div>
    <label>Good times <small class="muted">(e.g. Saturday mornings)</small><input name="times" maxlength="300" value="${E(plan.times || '')}"></label>
    <label>What do you need help with?<textarea name="message" rows="3" maxlength="1000"></textarea></label>
    <details class="trules" open><summary>${ico('shield')} Safety rules</summary><div>${ui.richText(R.family_rules)}</div></details>
    <label class="check"><input type="checkbox" name="agree" required> I have read the safety rules</label>
    ${!t.online && !canIn ? `<p class="badbox">This tutor only teaches in person, which a parent asks for. Ask a parent to make a Supademy account.</p>` : ''}
    ${u.role === 'student' && u.age_band !== 'adult' ? `<p class="note">${ico('shield')} <span>If you are under 18, your parent says yes before the tutor sees your request.</span></p>` : ''}
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y" ${!t.online && !canIn ? 'disabled' : ''}>Send the request</button></div><p class="formmsg" aria-live="polite"></p></form>`, { wide: true });
  const f = m.el.querySelector('.reqf'); m.el.querySelector('.c').onclick = () => m.close();
  const sync = () => { const r = f.querySelector('input[name=mode]:checked'); f.querySelector('.areaf').hidden = !(r && r.value === 'in_person'); };
  if (plan.mode) { const x = f.querySelector(`input[name=mode][value=${plan.mode}]`); if (x && !x.disabled) x.checked = true; }
  f.querySelectorAll('input[name=mode]').forEach(x => x.onchange = sync); sync();
  f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'), mode = (f.querySelector('input[name=mode]:checked') || {}).value;
    if (!mode) { msg.textContent = 'Choose how you want to learn.'; return; }
    msg.textContent = 'Sending…';
    try { const id = await store().requestTutor({ tutor_id: t.user_id, subject: f.subject.value, mode, area: f.area.value, learner_name: f.learner_name.value, learner_grade: f.learner_grade.value, times: f.times.value, message: f.message.value, agree: f.agree.checked });
      // a child's request goes to a linked parent first: say so, rather than "sent to the tutor"
      const sent = (await safe(() => store().myTutorRequests(), [])).find(x => x.id === id);
      m.close(); ui.toast(sent && sent.status === 'waiting_parent' ? 'Sent to your parent. The tutor sees it after they say yes.' : 'Request sent. You will get a notification when the tutor answers.'); STEM.at.hash = 'my/tutors/mine'; }
    catch (er) { msg.textContent = ui.err(er); } };
};

/* ---------- Conversations (after the tutor accepts) ---------- */
const bubbles = (msgs, mine) => msgs.length ? msgs.map(x => `<div class="tmsg ${x.sender_id === mine ? 'mine' : ''}"><p>${E(x.body)}</p><small>${E(D.ago(x.created_at))}</small></div>`).join('')
  : '<p class="muted">No messages yet. Say hello and agree on the first session.</p>';
// a new message while the chat is open: only the messages are drawn again, so what is being typed stays
const freshMessages = async (box, r) => {
  const t = box.querySelector('.tthread'); if (!t || !box.isConnected) return;
  const msgs = await safe(() => store().tutorMessages(r.id), null); if (!msgs) return;
  const atEnd = t.scrollHeight - t.scrollTop - t.clientHeight < 40;
  t.innerHTML = bubbles(msgs, me().id);
  if (atEnd) t.scrollTop = t.scrollHeight;
};
const thread = async (box, r) => {
  const u = me(), open = ['accepted', 'completed'].includes(r.status);
  box.innerHTML = ui.loading;
  if (open && STEM.live) STEM.live.room('chat:' + r.id, [{ table: 'tutor_messages', filter: 'request_id=eq.' + r.id }], () => freshMessages(box, r));
  const msgs = open ? await safe(() => store().tutorMessages(r.id), []) : [];
  box.innerHTML = `<div class="tthread">${open ? bubbles(msgs, u.id) : '<p class="muted">You can write to each other once the tutor accepts.</p>'}</div>
    ${open ? `<form class="tsend"><textarea name="body" rows="2" maxlength="2000" placeholder="Write a message" aria-label="Message"></textarea><button class="btn y sm">Send</button></form>
      <p class="tsafe">${ico('shield')} Never write a home address here. The Supademy team can read messages to keep children safe.</p>` : ''}`;
  const f = box.querySelector('.tsend');
  if (f) { const t = box.querySelector('.tthread'); t.scrollTop = t.scrollHeight;
    f.onsubmit = async e => { e.preventDefault(); try { await store().sendTutorMessage(r.id, f.body.value); thread(box, r); } catch (er) { ui.toast(ui.err(er), 'bad'); } }; }
};
// side: 'tutor' (a request to me), 'family' (mine), 'parent' (my child's, which needed my yes)
const reqCard = (r, side) => { const who = side === 'tutor' ? r.requester : r.tutor, [st, tone] = side === 'parent' && r.status === 'parent_declined' ? ['You said no', 'red'] : STATUS[r.status] || [r.status, ''];
  return `<article class="treq" data-id="${E(r.id)}"><header><div><b>${E(r.subject)}</b> ${D.chip(r.mode === 'online' ? 'Online' : 'In person', '')} ${D.chip(st, tone)}</div><small>${E(D.ago(r.created_at))}</small></header>
    <dl class="kv">${side === 'tutor' ? `<dt>From</dt><dd>${E((who || {}).name || '')} <small class="muted">(${E((who || {}).role === 'parent' ? 'parent' : 'student')})</small></dd>` : `<dt>Tutor</dt><dd><a href="#tutor/${E(r.tutor_username || '')}">${E((who || {}).name || '')}</a></dd>`}
      ${side === 'parent' ? `<dt>Child</dt><dd>${E(r.child || r.learner_name || '')}${r.learner_grade ? ' · ' + E(r.learner_grade) : ''}</dd>` : r.learner_name ? `<dt>Learner</dt><dd>${E(r.learner_name)}${r.learner_grade ? ' · ' + E(r.learner_grade) : ''}</dd>` : ''}${r.area ? `<dt>Area</dt><dd>${E(r.area)}</dd>` : ''}${r.times ? `<dt>Times</dt><dd>${E(r.times)}</dd>` : ''}</dl>
    ${r.message ? `<blockquote>${E(r.message)}</blockquote>` : ''}${r.tutor_note ? `<p class="note">${side === 'tutor' ? 'Your note' : 'The tutor wrote'}: ${E(r.tutor_note)}</p>` : ''}
    <div class="row tacts"></div><div class="tconv"></div></article>`; };
// the brief before a lesson: off by default, the family turns it on for one tutor relationship
const shareToggle = (r, acts) => { acts.insertAdjacentHTML('beforeend', `<label class="check sharecheck"><input type="checkbox" class="sharebox" ${r.share_progress ? 'checked' : ''}> Let ${E((r.tutor || {}).name || 'the tutor')} see what ${r.child ? E(r.child) + ' ' : ''}found hard before each lesson</label>`);
  acts.querySelector('.sharebox').onchange = async e => { const on = e.target.checked; e.target.disabled = true;
    try { await store().setTutorRequestProgress(r.id, on); r.share_progress = on; ui.toast(on ? 'The tutor can now see a short brief before each lesson' : 'Turned off'); }
    catch (er) { e.target.checked = !on; ui.toast(ui.err(er), 'bad'); } finally { e.target.disabled = false; } }; };

/* =================================================================== Dashboards */
// Tutoring sessions (assets/js/space/sessions-ui.js): null where the database has none yet, and the pages leave them out
const sessionList = () => STEM.sessions ? safe(() => STEM.sessions.load(), null) : null;
// Tutors: overview with the steps to be listed
const recruitDone = t => !!t && !!(t.subject_check && t.subject_check.passed) && !!t.safety_answer && (t.sample_kind === 'none' || t.sample_kind === '' || !!t.sample_path || !!t.sample_recorded_at);
// what was typed but not saved yet, kept in this browser for this person until it is saved
const draftKey = k => `supademy.tutor-${k}.${(me() || {}).id}`;
STEM.tutorDraft = { get: k => { try { return JSON.parse(localStorage.getItem(draftKey(k)) || 'null'); } catch (e) { return null; } }, set: (k, v) => { try { localStorage.setItem(draftKey(k), JSON.stringify(v)); } catch (e) {} }, clear: k => { try { localStorage.removeItem(draftKey(k)); } catch (e) {} } };
// the one next step of an application that is not finished: { title, text, href }, or null once the tutor is listed or paused
STEM.tutorNext = async t => { const s = t ? t.status : 'draft'; if (['approved', 'suspended'].includes(s)) return null;
  if (t && t.recruit_decision === 'refused') return { title: 'Read the answer of the Supademy team', text: 'You can write a short reply if you think it was a mistake.', href: '#my/tutors/recruit' };
  if (s === 'submitted') return { title: 'The Supademy team will contact you', text: 'Nothing to do now. Have your official ID and the phone number of one reference ready.', href: '#my/tutors/profile', wait: true };
  const n = steps(t, await rules()).find(x => !x[0]); return n && { title: n[1], text: n[2], href: n[3] || '#my/tutors/profile' }; };
const steps = (t, R) => { const s = t ? t.status : 'draft';
  return [[!!t && t.headline && (t.subjects || []).length && (t.bio || '').length >= 40, 'Write your profile', 'A headline, your subjects, how you teach and a few sentences about you.', '#my/tutors/profile'],
    [!!t && !!t.agreed_at && (t.agreement_version || 1) >= (R.version || 1), 'Accept the tutor agreement', 'The safety rules every tutor on Supademy follows.', '#my/tutors/profile#agree'],
    [['submitted', 'approved'].includes(s) || recruitDone(t), 'Show how you teach', 'A quick subject check, a short sample and one safety question.', '#my/tutors/recruit'],
    [['submitted', 'approved'].includes(s), 'Send it for checking', 'One button at the end of your profile.', '#my/tutors/profile'],
    [s === 'approved', 'Meet the Supademy team', 'They check your official ID in person and call one reference. Your ID number is never stored.', ''],
    [s === 'approved' && t.listed, 'Families can find you', 'You get a notification for every request.', '#my/tutors/page']]; };
const tutorOverview = async el => {
  el.innerHTML = D.head('My tutoring') + ui.loading;
  const [t, reqs, R, sessions, calls] = await Promise.all([safe(() => store().myTutorProfile(), null), safe(() => store().incomingTutorRequests(), []), rules(), sessionList(), STEM.match.open(), STEM.match.words()]);
  const S = steps(t, R), s = t ? t.status : 'draft', next = S.find(x => !x[0]);
  const waiting = reqs.filter(r => r.status === 'requested'), active = reqs.filter(r => r.status === 'accepted');
  el.innerHTML = D.head(`Hello, ${E((me().full_name || '').split(' ')[0])}`, 'Your tutoring on Supademy.', `${t && s === 'approved' ? `<a class="btn ghost sm" href="#tutor/${E(me().username)}">${ico('globe')} My public page</a>` : ''}<a class="btn y sm" href="#my/tutors/profile">${ico('pen')} Edit my profile</a>`) +
    (t && t.review_note && ['rejected', 'suspended'].includes(s) ? `<div class="badbox">${ico('message')} <b>From the Supademy team:</b> ${E(t.review_note)}</div>` : '') +
    (calls && s === 'approved' && t.listed ? STEM.match.switch(t) + '<div class="tlist2 tcalls"></div>' : '') +
    D.stats([{ label: 'Profile', value: (PSTATUS[s] || [s])[0], icon: 'user', tone: s === 'approved' ? 'var(--ok)' : 'var(--warn)', href: '#my/tutors/profile' }, { label: 'New requests', value: waiting.length + (calls || []).length, icon: 'inbox', tone: waiting.length + (calls || []).length ? 'var(--warn)' : '#64748b', href: '#my/tutors/requests' },
      { label: 'Active', value: active.length, icon: 'users', tone: 'var(--brand)', href: '#my/tutors/requests' }, { label: 'Finished', value: reqs.filter(r => r.status === 'completed').length, icon: 'check', tone: 'var(--brand)', href: '#my/tutors/requests' }]) +
    (sessions ? STEM.sessions.nextRow(sessions, true) : '') +
    `<div class="dgrid">${!next ? '' : D.panel('Getting listed', `<ol class="tstepper">${S.map(([done, title, sub, href], i) => `<li class="${done ? 'done' : next && next[1] === title ? 'now' : ''}"><span>${done ? ico('check') : i + 1}</span><div>${href && !done ? `<a href="${href}"><b>${E(title)}</b></a>` : `<b>${E(title)}</b>`}<small>${E(sub)}</small></div></li>`).join('')}</ol>`)}
      ${calls && calls.length && !waiting.length ? '' : D.panel('New requests', waiting.length ? D.rows(waiting.slice(0, 5).map(r => D.row({ href: '#my/tutors/requests', icon: 'inbox', tone: 'var(--warn)', title: `${r.subject} · ${r.mode === 'online' ? 'online' : 'in person'}`, sub: `${(r.requester || {}).name || ''} · ${D.ago(r.created_at)}` }))) : D.empty(s === 'approved' ? 'No new requests. Families see your profile in Find a tutor.' : 'Requests arrive here once you are listed.'), '<a href="#my/tutors/requests">All →</a>')}</div>`;
  const cb = el.querySelector('.tcalls'); if (cb) { STEM.match.calls(cb, calls.slice(0, 3)); STEM.match.wire(el, t); }
  if (STEM.nextAction) await STEM.nextAction(el, me()); if (STEM.homeShortcuts) STEM.homeShortcuts(el);
  if (STEM.classroom) await STEM.classroom.strip(el);
};

// Tutors: the profile editor with a live preview
add('profile', async el => {
  if (role() !== 'tutor') { location.replace('#my/tutors'); return; }
  el.innerHTML = D.head('My tutor profile') + ui.loading;
  const [t0, R] = await Promise.all([safe(() => store().myTutorProfile(), null), rules()]);
  const kept = STEM.tutorDraft.get('profile'), draft = kept && kept.fields && kept.base === ((t0 || {}).updated_at || '') ? kept : null;
  const t = { headline: '', bio: '', photo: '', subjects: [], grades: [], languages: [], online: true, in_person: false, areas: '', rate_note: '', trial_offer: '', availability: {}, color: '#059669', listed: true, status: 'draft', ...(t0 || {}), ...(draft ? draft.fields : {}) };
  let pic = t.photo || '';
  const agreed = !!t.agreed_at && (t.agreement_version || 1) >= (R.version || 1), s = t.status;
  const recruitReady = recruitDone(t);
  const chip = (name, val, on) => `<label class="tchip"><input type="checkbox" name="${name}" value="${E(val)}" ${on ? 'checked' : ''}><span>${E(name === 'subjects' ? subjName(val) : val)}</span></label>`;
  el.innerHTML = D.head('My tutor profile', 'What families see. Changes save when you press Save.', `${D.chip((PSTATUS[s] || [s])[0], (PSTATUS[s] || [])[1] || '')}`) +
    `<form class="tform"><div class="scols"><div class="scol">
      ${D.panel('About you', `<div class="row tphotorow"><span class="tpp"></span><label class="btn ghost sm upl">${ico('image')} Choose a photo<input type="file" accept="image/png,image/jpeg,image/webp" class="fphoto" hidden></label><button type="button" class="btn ghost sm rmp">Remove</button></div>
        <label>Headline<input name="headline" maxlength="120" placeholder="e.g. Maths and physics for grades 9 to 12" value="${E(t.headline)}"></label>
        <label>About you <small class="muted">(your studies, experience and how you teach; at least 40 letters)</small><textarea name="bio" rows="6" maxlength="4000">${E(t.bio)}</textarea></label>
        <input name="color" type="hidden" value="${E(hex(t.color))}">`)}
      ${D.panel('My YouTube', `<label>Your channel <small class="muted">(optional)</small><input name="channel" maxlength="160" inputmode="url" placeholder="youtube.com/@yourname" value="${E(t.channel_url || '')}"></label>
        <label>Up to 6 videos for your page <small class="muted">(one link on each line; write a title first if you like: My title | link)</small><textarea name="tube" rows="4" placeholder="https://www.youtube.com/watch?v=…">${E((t.videos || []).map(v => `${v.title ? v.title + ' | ' : ''}https://www.youtube.com/watch?v=${v.id}`).join('\n'))}</textarea></label>
        <p class="note">Families see them on your page. To teach with your videos, <a href="#my/tutors/make">make a course from them</a>.</p>`)}
      ${D.panel('What you teach', `<p class="lbl">Subjects</p><div class="tchoose">${SUBJECTS().map(([k]) => chip('subjects', k, t.subjects.includes(k))).join('')}</div>
        <p class="lbl">Grades</p><div class="tchoose">${GRADES.map(g => chip('grades', g, t.grades.includes(g))).join('')}</div>
        <p class="lbl">Languages</p><div class="tchoose">${LANGS.map(g => chip('languages', g, t.languages.includes(g))).join('')}</div>`)}
      ${D.panel('How and when', `<label class="check"><input type="checkbox" name="online" ${t.online ? 'checked' : ''}> Online sessions</label>
        <label class="check"><input type="checkbox" name="in_person" ${t.in_person ? 'checked' : ''}> In-person sessions <small class="muted">(asked for by parents)</small></label>
        <label class="areasf">Where you go <small class="muted">(towns or sub-cities only)</small><input name="areas" maxlength="200" placeholder="e.g. Bahir Dar, Dangila" value="${E(t.areas)}"></label>
        <div class="grid2"><label>Price per hour, in birr <small class="muted">(optional)</small><input name="hour_rate" type="number" min="0" max="100000" step="10" inputmode="numeric" value="${t.hour_rate == null ? '' : E(t.hour_rate)}"></label>
        <label>Price note <small class="muted">(optional, e.g. "groups of 3: 150 each")</small><input name="rate_note" maxlength="80" value="${E(t.rate_note)}"></label></div><p class="note">Information only: families and you agree the price. Supademy takes no payments yet.</p>
        <label>First lesson <small class="muted">(optional, e.g. "First 20 minutes free" or "Half price the first time")</small><input name="trial_offer" maxlength="160" placeholder="What you offer a family trying you for the first time" value="${E(t.trial_offer || '')}"></label>
        <p class="lbl">When you are usually free</p><table class="tav edit"><tr><th></th>${SLOTS.map(([, l]) => `<th>${l}</th>`).join('')}</tr>${DAYS.map(([d, l]) => `<tr><th>${l}</th>${SLOTS.map(([sl]) => `<td><input type="checkbox" name="av" value="${d}:${sl}" aria-label="${l} ${sl}" ${((t.availability || {})[d] || []).includes(sl) ? 'checked' : ''}></td>`).join('')}</tr>`).join('')}</table>
        <label class="check"><input type="checkbox" name="listed" ${t.listed !== false ? 'checked' : ''}> Show my profile in Find a tutor (once checked)</label>`)}
    </div><div class="scol">
      ${D.panel('Preview', '<div class="tprev"></div><p class="muted small">This is how families see you in Find a tutor.</p>')}
      ${D.panel('Tutor agreement', `<div id="agree" class="trules"><div>${ui.richText(R.tutor_agreement)}</div></div>${agreed ? `<p class="okline">${ico('check')} You accepted it on ${E(ui.fmtDate(t.agreed_at))}.</p>` : '<button type="button" class="btn y sm agreeb">I accept the tutor agreement</button>'}`)}
      ${D.panel('Checking', s === 'approved' ? `<p class="okline">${ico('check')} Listed. The Supademy team checked your ID and a reference.</p>` : s === 'submitted' ? '<p>The Supademy team will contact you to see your official ID in person and call one reference. Your ID number is never stored.</p><button type="button" class="btn ghost sm wd">Take it back to change it</button>'
        : `${t.review_note && s === 'rejected' ? `<p class="badbox">${E(t.review_note)}</p>` : ''}<p>First, a quick subject check, a short sample and a safety question: <a href="#my/tutors/recruit">${recruitReady ? 'See your answers' : 'Start now'}</a>${recruitReady ? ` <span class="okline">${ico('check')} Done</span>` : ''}</p>
        <p>When your profile is ready and you accepted the agreement, send it to the Supademy team. They check your official ID in person and one reference before families can see you.</p><button type="button" class="btn y sm subm" ${agreed && recruitReady ? '' : 'disabled'}>Send for checking</button>${!agreed ? '<p class="muted small">Accept the agreement first.</p>' : !recruitReady ? '<p class="muted small">Finish the subject check and sample first.</p>' : ''}`)}
    </div></div><div class="row end sticky-save"><p class="formmsg" aria-live="polite"></p><button class="btn y">Save</button></div></form>`;
  const f = el.querySelector('.tform'), all = n => [...f.querySelectorAll(`input[name=${n}]:checked`)].map(x => x.value);
  const fields = () => { const av = {}; all('av').forEach(x => { const [d, sl] = x.split(':'); (av[d] = av[d] || []).push(sl); });
    return { headline: f.headline.value, bio: f.bio.value, color: f.color.value, subjects: all('subjects'), grades: all('grades'), languages: all('languages'), online: f.online.checked, in_person: f.in_person.checked,
      areas: f.in_person.checked ? f.areas.value : '', rate_note: f.rate_note.value, trial_offer: f.trial_offer.value, hour_rate: f.hour_rate.value, availability: av, listed: f.listed.checked, photo: pic, channel_url: f.channel.value }; };
  // the links on the page, with YouTube's own titles for those without one
  const videos = async () => { const rows = f.tube.value.split('\n').map(s => s.trim()).filter(Boolean).map(s => { const m = /https?:\/\/\S+/.exec(s), id = m && STEM.youtube.video(m[0]); if (!id) throw new Error('This is not a YouTube video link: ' + s.slice(0, 80)); return { id, title: s.slice(0, m.index).replace(/[\s|:–-]+$/, '') }; }).filter((v, i, a) => a.findIndex(x => x.id === v.id) === i);
    if (rows.length > 6) throw new Error('Choose at most 6 videos for your page'); const no = rows.filter(v => !v.title); if (no.length) { const got = await safe(() => store().videoInfo(no.map(v => v.id)), { videos: [] }); no.forEach(v => { v.title = (got.videos.find(x => x.id === v.id) || {}).title || ''; }); } return rows; };
  const preview = () => { el.querySelector('.tpp').innerHTML = photo({ photo: pic, color: f.color.value, full_name: me().full_name }); f.querySelector('.areasf').hidden = !f.in_person.checked; f.querySelector('.rmp').hidden = !pic;
    el.querySelector('.tprev').innerHTML = card({ ...fields(), full_name: me().full_name, verified: s === 'approved' }, false); };
  if (draft) { f.tube.value = draft.tube || ''; f.channel.value = draft.fields.channel_url || '';
    f.insertAdjacentHTML('afterbegin', '<p class="note dkept">We kept what you typed last time. Press Save to keep it, or <button type="button" class="linkbtn ddrop">go back to the saved profile</button>.</p>');
    f.querySelector('.ddrop').onclick = () => { STEM.tutorDraft.clear('profile'); STEM.route({ keepScroll: true }); }; }
  f.oninput = () => { preview(); const { photo: _, ...kept } = fields(); STEM.tutorDraft.set('profile', { base: (t0 || {}).updated_at || '', fields: kept, tube: f.tube.value }); }; preview();
  f.querySelector('.fphoto').onchange = async e => { try { pic = await readImage(e.target.files[0]); preview(); } catch (er) { ui.toast(ui.err(er), 'bad'); } e.target.value = ''; };
  f.querySelector('.rmp').onclick = () => { pic = ''; preview(); };
  const save = async (quiet) => { const m = f.querySelector('.formmsg'); m.textContent = 'Saving…'; try { await store().saveTutorProfile({ ...fields(), videos: await videos() }); STEM.tutorDraft.clear('profile'); const dk = f.querySelector('.dkept'); if (dk) dk.remove(); m.textContent = ''; if (!quiet) ui.toast('Saved'); return true; } catch (er) { m.textContent = ui.err(er); return false; } };
  f.onsubmit = async e => { e.preventDefault(); await save(); };
  const ag = f.querySelector('.agreeb'); if (ag) ag.onclick = async () => { if (!await save(true)) return; try { await store().acceptTutorAgreement(); ui.toast('Thank you. You accepted the tutor agreement.'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  const sb = f.querySelector('.subm'); if (sb) sb.onclick = async () => { if (!await save(true)) return; try { await store().submitTutorProfile(); ui.toast('Sent. The Supademy team will contact you.'); STEM.route({ keepScroll: true }); } catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); } };
  const wd = f.querySelector('.wd'); if (wd) wd.onclick = async () => { try { await store().withdrawTutorProfile(); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  if (STEM.at.hash.endsWith('#agree')) setTimeout(() => { const a = el.querySelector('#agree'); if (a) a.scrollIntoView({ block: 'center' }); }, 50);
});

// Tutors: incoming requests
// A tutor's conversations: one for each accepted or finished request (the phone app has the same place)
add('recruit', async el => {
  if (role() !== 'tutor') { location.replace('#my/tutors'); return; }
  if (!STEM.recruitPage) { el.innerHTML = ui.loading; await STEM.teach('recruit', 'store-recruit'); } STEM.teachStore(); await STEM.recruitPage(el);
});
add('messages', async el => {
  if (role() !== 'tutor') { location.replace('#my/tutors/mine'); return; }
  el.innerHTML = D.head('Messages') + ui.loading;
  const list = (await safe(() => store().incomingTutorRequests(), [])).filter(r => ['accepted', 'completed'].includes(r.status));
  el.innerHTML = D.head('Messages', 'Your conversations with the families you teach.') + (!list.length ? D.empty('A conversation opens here when you accept a request.', '<a class="btn y" href="#my/tutors/requests">Requests</a>')
    : `<div class="tchats"><nav class="minis one" aria-label="Messages">${list.map(r => `<button type="button" class="mini" data-id="${E(r.id)}" aria-pressed="false">${ico('message')}<span><b>${E((r.requester || {}).name || '')}</b><small>${E([r.subject, r.learner_name].filter(Boolean).join(' · '))}</small></span></button>`).join('')}</nav><section class="panel tconv" aria-live="polite" hidden></section></div>`);
  const box = el.querySelector('.tconv'), open = async (b, go) => { el.querySelectorAll('.mini').forEach(x => x.setAttribute('aria-pressed', String(x === b))); box.hidden = false;
    await thread(box, list.find(r => r.id === b.dataset.id)); if (go && box.isConnected) box.scrollIntoView({ block: 'nearest' }); };
  el.querySelectorAll('.mini').forEach(b => b.onclick = () => open(b, true));
  if (list.length === 1 || (list.length && innerWidth > 900)) await open(el.querySelector('.mini'));
});
let rtab = 'new';
add('requests', async el => {
  if (role() !== 'tutor') { location.replace('#my/tutors'); return; }
  el.innerHTML = D.head('Requests', 'Families who asked you for sessions.') + ui.loading;
  const [reqs, sessions, calls] = await Promise.all([safe(() => store().incomingTutorRequests(), []), sessionList(), STEM.match.open(), STEM.match.words()]), open = calls || [];
  const G = { new: reqs.filter(r => r.status === 'requested'), active: reqs.filter(r => r.status === 'accepted'), past: reqs.filter(r => ['declined', 'cancelled', 'completed'].includes(r.status)) };
  const many = k => G[k].length + (k === 'new' ? open.length : 0); if (!many(rtab)) rtab = Object.keys(G).find(many) || 'new';
  el.innerHTML = D.head('Requests', 'Families who asked you for sessions. Accept to start writing to each other.') +
    `<div class="tabs" role="tablist">${[['new', 'New'], ['active', 'Active'], ['past', 'Past']].map(([k, l]) => `<button role="tab" data-t="${k}" class="${k === rtab ? 'on' : ''}" aria-selected="${k === rtab}">${l} <span class="badge">${many(k)}</span></button>`).join('')}</div><div class="tlist2 tcalls"></div><div class="tlist2 treqs"></div>`;
  const box = el.querySelector('.treqs');
  const draw = () => { const list = G[rtab]; STEM.match.calls(el.querySelector('.tcalls'), rtab === 'new' ? open : []);
    box.innerHTML = !list.length && rtab === 'new' && open.length ? '' : list.length ? list.map(r => reqCard(r, 'tutor')).join('') : D.empty({ new: 'No new requests.', active: 'No active families yet.', past: 'Nothing here yet.' }[rtab]);
    box.querySelectorAll('.treq').forEach(a => { const r = reqs.find(x => x.id === a.dataset.id), acts = a.querySelector('.tacts');
      const act = async (st, note) => { try { await store().setTutorRequest(r.id, st, note); if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); ui.toast({ accepted: 'Accepted. You can now write to each other.', declined: 'Declined', completed: 'Marked as finished', cancelled: 'Cancelled' }[st]); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
      if (r.status === 'requested') { acts.innerHTML = '<input class="tnote" maxlength="500" placeholder="A short note (optional)" aria-label="Note"><button class="btn y sm ac">Accept</button><button class="btn ghost sm dc">Decline</button>';
        acts.querySelector('.ac').onclick = () => act('accepted', acts.querySelector('.tnote').value); acts.querySelector('.dc').onclick = () => act('declined', acts.querySelector('.tnote').value); }
      if (r.status === 'accepted') { acts.innerHTML = `${sessions ? '<button class="btn y sm ss">Set a session</button>' : ''}<button class="btn ghost sm cv">Messages</button>${r.share_progress ? '<button class="btn ghost sm bf">Brief</button>' : ''}<button class="btn ghost sm wr">Report</button><a class="btn ghost sm" href="#my/tutors/courses">Invite to a course</a><button class="btn ghost sm fin">Mark as finished</button><button class="btn ghost sm cn">Cancel</button>`;
        const next = sessions && sessions.find(x => x.as_tutor && x.request_id === r.id && x.coming);
        if (next) acts.insertAdjacentHTML('beforebegin', `<p class="note"><b>Next session</b> · ${STEM.sessions.when(next)}</p>`);
        if (sessions) acts.querySelector('.ss').onclick = () => STEM.sessions.form(G.active, r.id, sessions.filter(x => x.as_tutor));
        acts.querySelector('.cv').onclick = () => thread(a.querySelector('.tconv'), r); acts.querySelector('.fin').onclick = () => act('completed'); acts.querySelector('.cn').onclick = async () => { if (await ui.confirm('Cancel these sessions?', 'Cancel sessions', true)) act('cancelled'); };
        acts.querySelector('.wr').onclick = () => reportDialog(r);
        if (r.share_progress) acts.querySelector('.bf').onclick = () => briefDialog(r); }
      if (r.status === 'completed') { acts.innerHTML = `<button class="btn ghost sm cv">Messages</button>${r.share_progress ? '<button class="btn ghost sm bf">Brief</button>' : ''}<button class="btn ghost sm wr">Report</button>`; acts.querySelector('.cv').onclick = () => thread(a.querySelector('.tconv'), r); acts.querySelector('.wr').onclick = () => reportDialog(r); if (r.share_progress) acts.querySelector('.bf').onclick = () => briefDialog(r); } }); };
  el.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { rtab = b.dataset.t; el.querySelectorAll('.tabs button').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-selected', String(x === b)); }); draw(); });
  draw();
});
add('reviews', async el => {
  if (role() !== 'tutor') { location.replace('#my/tutors'); return; }
  const t = await safe(() => store().tutorPage(me().username), null), list = (t && t.review_list) || [];
  el.innerHTML = D.head('Reviews', 'What families wrote after finished sessions.') + (list.length ? `<div class="treviews">${list.map(r => `<article>${stars(r.stars)}<p>${E(r.comment || '')}</p><small>${E(r.author)} · ${E(ui.fmtDate(r.created_at))}</small></article>`).join('')}</div>` : D.empty('No reviews yet. Families can review after you mark sessions as finished.'));
});
add('page', async () => { location.replace('#tutor/' + me().username); });

// Families: find a tutor, my requests, safety
const familyOverview = async el => {
  el.innerHTML = D.head('Find a tutor', role() === 'student' ? 'Ask a checked tutor for online sessions. For in-person sessions, a parent asks.' : role() === 'parent' ? 'Ask a checked tutor for sessions online or at home.' : 'Tutors checked by the Supademy team.', ['student', 'parent'].includes(role()) ? `<a class="btn ghost sm" href="#my/tutors/mine">${ico('inbox')} My requests</a>` : '') + '<div class="tnext"></div><div class="tall"></div><div class="tfind"></div>';
  finder(el.querySelector('.tfind'), { inApp: true }); if (['student', 'parent'].includes(role())) STEM.match.ask(el.querySelector('.tall'));
  const list = ['student', 'parent'].includes(role()) ? await sessionList() : null, box = el.querySelector('.tnext');
  if (list && box) box.innerHTML = STEM.sessions.nextRow(list, false);
};
add('overview', async el => role() === 'tutor' ? tutorOverview(el) : familyOverview(el));
add('mine', async el => {
  el.innerHTML = D.head('My requests') + ui.loading;
  const [reqs, revs, dir, kids, sessions, calls] = await Promise.all([safe(() => store().myTutorRequests(), []), safe(() => store().myTutorReviews(), []), safe(() => store().tutorDirectory(), []),
    role() === 'parent' ? safe(() => store().childTutorRequests(), []) : [], sessionList(), safe(() => store().myTutorCalls(), null), STEM.match.words()]);
  const uname = Object.fromEntries(dir.map(t => [t.user_id, t.username])); reqs.concat(kids).forEach(r => { r.tutor_username = uname[r.tutor_id] || ''; });
  const done = new Set(revs.map(r => r.request_id));
  // a child waiting for a yes, with no parent linked yet, is shown how to link one
  const fam = reqs.some(r => r.status === 'waiting_parent') ? await safe(() => store().myFamily(), null) : null, noParent = !!fam && !(fam.parents || []).length;
  const asked = kids.slice().sort((a, b) => (b.status === 'waiting_parent') - (a.status === 'waiting_parent'));
  // sessions come first, unless a child is waiting for a yes: that is asked above everything
  const sessbox = sessions ? '<div class="sessbox"></div>' : '', waitingKid = kids.some(r => r.status === 'waiting_parent');
  el.innerHTML = D.head('My requests', 'Your requests to tutors. When a tutor accepts, you can write to each other here.', `<a class="btn y sm" href="#my/tutors">${ico('search')} Find a tutor</a>`) + '<div class="tlist2 callbox"></div>' +
    (waitingKid ? '' : sessbox) +
    (asked.length ? `<section class="kidreqs"><h3>Your children’s requests</h3><div class="tlist2">${asked.map(r => reqCard(r, 'parent')).join('')}</div></section>` : '') +
    (waitingKid ? sessbox : '') +
    (reqs.length ? `<div class="tlist2">${reqs.map(r => reqCard(r, 'family')).join('')}</div>` : asked.length || (calls || []).length ? '' : D.empty('You have not asked a tutor yet.', '<a class="btn sm" href="#my/tutors">Find a tutor</a>'));
  STEM.match.family(el.querySelector('.callbox'), calls);
  el.querySelectorAll('.kidreqs .treq').forEach(a => { const r = asked.find(x => x.id === a.dataset.id), acts = a.querySelector('.tacts');
    if (r.status !== 'waiting_parent') { if (['accepted', 'completed'].includes(r.status)) { shareToggle(r, acts); acts.insertAdjacentHTML('beforeend', '<button class="btn ghost sm rpts">Reports</button>' + continueBox(r)); acts.querySelector('.rpts').onclick = () => reportsDialog(r); wireContinue(acts, r); } return; }
    acts.insertAdjacentHTML('beforebegin', '<p class="note">The tutor sees nothing until you say yes.</p>');
    acts.insertAdjacentHTML('beforeend', '<label class="check sharecheck"><input type="checkbox" class="sharebox"> Also let the tutor see what they found hard before each lesson</label><button class="btn y sm ok">Yes, send it</button> <button class="btn ghost sm no">Say no</button>');
    const answer = async ok => { acts.querySelectorAll('button').forEach(b => { b.disabled = true; });
      try { await store().answerChildRequest(r.id, ok, acts.querySelector('.sharebox').checked); ui.toast(ok ? 'Sent to the tutor' : 'The request was not sent'); if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); STEM.route({ keepScroll: true }); }
      catch (e) { ui.toast(ui.err(e), 'bad'); acts.querySelectorAll('button').forEach(b => { b.disabled = false; }); } };
    acts.querySelector('.ok').onclick = () => answer(true); acts.querySelector('.no').onclick = () => answer(false); });
  el.querySelectorAll('.treq').forEach(a => { if (a.closest('.kidreqs,.callbox')) return; const r = reqs.find(x => x.id === a.dataset.id), acts = a.querySelector('.tacts');
    if (r.status === 'waiting_parent') { acts.insertAdjacentHTML('beforebegin', '<p class="note">Your parent needs to say yes first. The tutor sees nothing until then.</p>');
      if (noParent) acts.insertAdjacentHTML('beforeend', '<a class="btn y sm" href="#my/home/family">Link a parent</a>'); }
    if (['accepted', 'completed'].includes(r.status)) { acts.insertAdjacentHTML('beforeend', '<button class="btn ghost sm cv">Messages</button><button class="btn ghost sm rpts">Reports</button>' + continueBox(r)); acts.querySelector('.cv').onclick = () => thread(a.querySelector('.tconv'), r); acts.querySelector('.rpts').onclick = () => reportsDialog(r); wireContinue(acts, r); }
    if (['waiting_parent', 'requested', 'accepted'].includes(r.status)) { acts.insertAdjacentHTML('beforeend', '<button class="btn ghost sm cn">Cancel</button>');
      acts.querySelector('.cn').onclick = async () => { if (!await ui.confirm('Cancel this request?', 'Cancel request', true)) return; try { await store().setTutorRequest(r.id, 'cancelled'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; }
    if (r.status === 'completed' && !done.has(r.id)) { acts.insertAdjacentHTML('beforeend', '<button class="btn y sm rv">Write a review</button>'); acts.querySelector('.rv').onclick = () => reviewDialog(r); }
    if (done.has(r.id)) acts.insertAdjacentHTML('beforeend', `<span class="okline">${ico('check')} Reviewed</span>`);
    if (r.status === 'accepted') thread(a.querySelector('.tconv'), r);
    if (['accepted', 'completed'].includes(r.status)) shareToggle(r, acts); });
  if (sessions) STEM.sessions.section(el.querySelector('.sessbox'), sessions, {});
});
// first lesson: once it is done, ask once whether the family wants to go on with this tutor
const continueBox = r => !r.first_lesson || r.status !== 'completed' ? '' : r.continue_choice == null
  ? '<p class="note contq">Go on with this tutor?</p><button class="btn y sm cy">Yes</button> <button class="btn ghost sm cno">No</button>'
  : `<p class="note">${r.continue_choice === 'yes' ? 'You chose to go on with this tutor.' : 'You chose not to go on with this tutor.'}</p>`;
const wireContinue = (acts, r) => { if (!r.first_lesson || r.status !== 'completed' || r.continue_choice != null) return;
  const answer = async choice => { acts.querySelectorAll('button').forEach(b => { b.disabled = true; });
    try { await store().setContinueChoice(r.id, choice); ui.toast('Thank you, saved'); STEM.route({ keepScroll: true }); }
    catch (e) { ui.toast(ui.err(e), 'bad'); acts.querySelectorAll('button').forEach(b => { b.disabled = false; }); } };
  acts.querySelector('.cy').onclick = () => answer('yes'); acts.querySelector('.cno').onclick = () => answer('no'); };
const briefDialog = async r => {
  const m = ui.modal(`<h3>Before the lesson</h3>${ui.loading}`);
  const b = await safe(() => store().tutorLessonBrief(r.id), null);
  m.el.innerHTML = `<button class="x" aria-label="Close">×</button><h3>Before the lesson</h3>` + (!b ? '<p class="muted">Nothing to show yet.</p>'
    : `${(b.weak_subjects || []).length ? `<p class="lbl">Found hard lately</p><ul class="bfsubs">${b.weak_subjects.map(w => `<li>${E(subjName(w.subject))}: averaged ${w.percent}% over ${w.marks} mark${w.marks === 1 ? '' : 's'}</li>`).join('')}</ul>` : ''}
       ${(b.labs_to_finish || []).length ? `<p class="lbl">Started but not finished</p><ul class="bfsubs">${b.labs_to_finish.map(l => `<li>${E(l.title)} (${E(subjName(l.subject))})</li>`).join('')}</ul>` : ''}
       ${!((b.weak_subjects || []).length) && !((b.labs_to_finish || []).length) ? '<p class="muted">Nothing stood out in the last three weeks. Ask what they want to go over.</p>' : ''}
       <p class="note">From the last three weeks, shared by the family for this tutoring.</p><div class="row end"><button type="button" class="btn y c">Close</button></div>`);
  m.el.querySelector('.x').onclick = () => m.close(); m.el.querySelector('.c').onclick = () => m.close();
};
// after the lesson, a report in two minutes: four short notes, a draft in the family's language, then the tutor sends it
const REPORT_FIELDS = [['did', 'What we did'], ['went', 'How it went'], ['practice', 'What to practise'], ['next', 'What comes next']];
const REPORT_LANGS = [['en', 'English'], ['am', 'አማርኛ'], ['om', 'Afaan Oromoo'], ['sw', 'Kiswahili']];
const reportDialog = r => {
  const m = ui.modal(`<button class="x" aria-label="Close">×</button><h3>A report for ${E((r.requester || {}).name || 'the family')}</h3>
    <form class="stackform repf">${REPORT_FIELDS.map(([k, l]) => `<label>${l}<textarea name="${k}" rows="2" maxlength="1000"></textarea></label>`).join('')}
    <label>Draft in <select name="lang">${REPORT_LANGS.map(([c, l]) => `<option value="${c}">${l}</option>`).join('')}</select><button type="button" class="btn ghost sm draft">Draft with AI</button></label>
    <p class="note">AI only rewrites your own notes; nothing is sent until you choose Send.</p>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Send</button></div><p class="formmsg"></p></form>`, { wide: true });
  const f = m.el.querySelector('.repf'); m.el.querySelector('.x').onclick = m.el.querySelector('.c').onclick = () => m.close();
  m.el.querySelector('.draft').onclick = async e => { const b = e.target; b.disabled = true; b.textContent = 'Drafting…';
    try { const fields = Object.fromEntries(REPORT_FIELDS.map(([k]) => [k, f[k].value]));
      const d = await store().draftLessonReport(fields, f.lang.value);
      REPORT_FIELDS.forEach(([k]) => { if (d[k]) f[k].value = d[k]; });
      ui.toast('Read over the draft before sending');
    } catch (er) { ui.toast(ui.err(er), 'bad'); } finally { b.disabled = false; b.textContent = 'Draft with AI'; } };
  f.onsubmit = async e => { e.preventDefault(); const fields = Object.fromEntries(REPORT_FIELDS.map(([k]) => [k, f[k].value]));
    try { await store().writeLessonReport(r.id, fields); m.close(); ui.toast('Sent to the family'); }
    catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); } };
};
// the family's own read-only view of the reports they were sent
const reportsDialog = async r => {
  const m = ui.modal(`<h3>Lesson reports</h3>${ui.loading}`);
  const rows = await safe(() => store().lessonReports(r.id), []);
  m.el.innerHTML = `<button class="x" aria-label="Close">×</button><h3>Lesson reports</h3>` + (!rows.length ? '<p class="muted">No reports yet.</p>'
    : rows.map(rep => `<div class="panel"><p class="note">${E(new Date(rep.created_at).toLocaleDateString())}</p>${REPORT_FIELDS.filter(([k]) => rep[k]).map(([k, l]) => `<p><b>${l}:</b> ${E(rep[k])}</p>`).join('')}</div>`).join(''))
    + '<div class="row end"><button type="button" class="btn y c">Close</button></div>';
  m.el.querySelector('.x').onclick = () => m.close(); m.el.querySelector('.c').onclick = () => m.close();
};
const reviewDialog = r => {
  const m = ui.modal(`<h3>Review ${E((r.tutor || {}).name || 'the tutor')}</h3><form class="stackform rvf"><fieldset class="starpick" aria-label="Stars">${[1, 2, 3, 4, 5].map(n => `<label><input type="radio" name="stars" value="${n}" ${n === 5 ? 'checked' : ''}><span>${'★'.repeat(n)}</span></label>`).join('')}</fieldset>
    <label>A few words for other families <small class="muted">(optional)</small><textarea name="comment" rows="3" maxlength="1000"></textarea></label><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Post the review</button></div><p class="formmsg"></p></form>`);
  const f = m.el.querySelector('.rvf'); m.el.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); try { await store().reviewTutor(r.id, r.tutor_id, +f.querySelector('input[name=stars]:checked').value, f.comment.value); m.close(); ui.toast('Thank you for your review'); STEM.route({ keepScroll: true }); } catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); } };
};
add('safety', async el => {
  const R = await rules();
  el.innerHTML = D.head('Safety', 'The rules every family and tutor on Supademy follows.') + `<div class="dgrid2">${D.panel('For families', `<div class="trules">${ui.richText(R.family_rules)}</div>`)}${D.panel('What every tutor agrees to', `<div class="trules">${ui.richText(R.tutor_agreement)}</div>`)}</div>
    <p class="note">${ico('shield')} Something worrying? Use <b>Report</b> on the tutor's page, or tell a teacher or the Supademy team at once.</p>`;
});

/* =================================================================== Admin → Tutors (the Supademy team) */
let afilter = 'submitted';
const adminTutors = async el => {
  if (!ui.isAdmin()) { el.innerHTML = D.head('Not available'); return; }
  el.innerHTML = D.head('Tutors', 'Check each tutor before families can see them: their official ID in person and one reference. Never write an ID number here.') + ui.loading;
  const [list, R] = await Promise.all([safe(() => store().listTutorProfiles(), []), rules()]);
  const F = [['submitted', 'Waiting'], ['approved', 'Listed'], ['rejected', 'Needs changes'], ['suspended', 'Paused'], ['draft', 'Drafts']];
  el.innerHTML = D.head('Tutors', 'Check each tutor before families can see them: their official ID in person and one reference. Never write an ID number here.') +
    `<div class="tabs" role="tablist">${F.map(([k, l]) => `<button role="tab" data-f="${k}" class="${k === afilter ? 'on' : ''}">${l} <span class="badge">${list.filter(t => t.status === k).length}</span></button>`).join('')}</div>
    <div class="alist">${list.filter(t => t.status === afilter).map(t => `<article class="treq" data-id="${E(t.user_id)}"><header><div class="row">${photo(t, 'tphoto sm')}<div><b>${E(t.full_name)}</b> <small class="muted">${E(t.username)}</small><br><small>${E(t.headline)}</small></div></div>${D.chip((PSTATUS[t.status] || [t.status])[0], (PSTATUS[t.status] || [])[1] || '')}</header>
      <p class="tchips">${(t.subjects || []).map(s => `<span>${E(subjName(s))}</span>`).join('')}</p><p class="muted small">${modesHTML(t)}${t.submitted_at ? ' · sent ' + E(D.ago(t.submitted_at)) : ''}${t.agreed_at ? ' · agreement accepted' : ' · agreement not accepted'}</p>
      ${t.channel_url || (t.videos || []).length ? `<p class="small">${ico('video')} YouTube: ${[t.channel_url && `<a href="${E(STEM.youtube.channel(t.channel_url))}" target="_blank" rel="noopener">channel ↗</a>`, ...(t.videos || []).map((v, i) => `<a href="https://www.youtube.com/watch?v=${E(v.id)}" target="_blank" rel="noopener">${E(v.title || 'video ' + (i + 1))} ↗</a>`)].filter(Boolean).join(', ')}</p>` : ''}
      <div class="acheck"><label class="check"><input type="checkbox" class="idc" ${t.id_checked ? 'checked' : ''}> I saw their official ID in person, and it matches the name</label>
        <label class="check"><input type="checkbox" class="rfc" ${t.reference_checked ? 'checked' : ''}> I called a reference (a school, an employer or a family they taught)</label>
        <label>Note to the tutor <small class="muted">(they see it)</small><input class="rnote" maxlength="1000" value="${E(t.review_note || '')}"></label></div>
      <div class="row"><a class="btn ghost sm" href="#tutor/${E(t.username)}">See the profile</a>${t.status !== 'approved' ? '<button class="btn y sm ap">List the tutor</button>' : ''}${['submitted', 'approved'].includes(t.status) ? '<button class="btn ghost sm rj">Needs changes</button>' : ''}${t.status === 'approved' ? '<button class="btn ghost sm sp">Pause</button>' : ''}<button class="btn ghost sm sv">Save the checks</button>${t.subject_check || t.sample_kind || t.safety_answer ? '<button type="button" class="btn ghost sm recb">Recruiting</button>' : ''}</div>
      <div class="recruitpanel" hidden></div></article>`).join('') || D.empty('Nobody here.')}</div>
    ${D.panel('Agreement and safety texts', `${R.starter ? `<div class="starterbox" role="note"><b>${ico('clock')} These are starter texts, not yours yet</b>
        <ul><li><b>What:</b> example wording, so the page is not empty.</li><li><b>Do:</b> read both texts below and change them to match your rules, before you open Tutors to families.</li><li><b>Then:</b> save once. This notice goes away.</li></ul></div>` : ''}
      <form class="stackform agf" novalidate><label><span class="lbl">Tutor agreement ${R.starter ? '<span class="chip amber tstate">Starter text</span>' : '<span class="chip green tstate">Saved by you</span>'}</span><small class="muted">Tutors accept it before they can be listed.</small><textarea name="tutor_agreement" rows="8">${E(R.tutor_agreement)}</textarea></label>
      <label><span class="lbl">Safety rules for families ${R.starter ? '<span class="chip amber tstate">Starter text</span>' : '<span class="chip green tstate">Saved by you</span>'}</span><small class="muted">Shown when a family asks for a session.</small><textarea name="family_rules" rows="6">${E(R.family_rules)}</textarea></label>
      <p class="muted small">Changing the tutor agreement asks every tutor to accept it again.</p>
      <div class="row end savebar"><span class="formmsg" role="status" aria-live="polite"></span><button type="button" class="btn ghost sm undo" disabled>Undo changes</button><button class="btn y sv2" disabled>Save the texts</button></div></form>`)}`;
  el.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { afilter = b.dataset.f; STEM.route({ keepScroll: true }); });
  el.querySelectorAll('.alist .treq').forEach(a => { const id = a.dataset.id, val = () => ({ id_checked: a.querySelector('.idc').checked, reference_checked: a.querySelector('.rfc').checked, review_note: a.querySelector('.rnote').value.trim() });
    const go = async (f, msg) => { try { await store().adminSetTutor(id, { ...val(), ...f }); ui.toast(msg); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    const b = s => a.querySelector(s);
    if (b('.ap')) b('.ap').onclick = () => go({ status: 'approved' }, 'Listed: families can now find this tutor');
    if (b('.rj')) b('.rj').onclick = () => { if (!val().review_note) { ui.toast('Write a note so the tutor knows what to change', 'bad'); return; } go({ status: 'rejected' }, 'Sent back with your note'); };
    if (b('.sp')) b('.sp').onclick = async () => { if (await ui.confirm('Pause this tutor? Families no longer see the profile.', 'Pause', true)) go({ status: 'suspended' }, 'Paused'); };
    b('.sv').onclick = () => go({}, 'Saved');
    if (b('.recb')) b('.recb').onclick = async () => { const p = b('.recruitpanel'); if (!p.hidden) { p.hidden = true; return; }
      p.hidden = false; p.innerHTML = ui.loading; await STEM.teach('recruit', 'store-recruit'); STEM.teachStore();
      const t = list.find(x => x.user_id === id); await STEM.recruitAdminPanel(p, t); }; });
  // The two texts: Save is only possible when something changed, a save keeps you where you are, and the result is said next to the button.
  const f = el.querySelector('.agf'), msg = f.querySelector('.formmsg'), saveBtn = f.querySelector('.sv2'), undo = f.querySelector('.undo');
  let base = { tutor_agreement: f.tutor_agreement.value, family_rules: f.family_rules.value };
  const dirty = () => f.tutor_agreement.value !== base.tutor_agreement || f.family_rules.value !== base.family_rules;
  const sync = () => { const d = dirty(); saveBtn.disabled = !d && !R.starter; undo.disabled = !d; if (d) { msg.className = 'formmsg'; msg.textContent = 'Unsaved changes'; } else if (msg.textContent === 'Unsaved changes') msg.textContent = ''; };
  f.addEventListener('input', sync); sync();
  undo.onclick = () => { f.tutor_agreement.value = base.tutor_agreement; f.family_rules.value = base.family_rules; sync(); };
  f.onsubmit = async e => { e.preventDefault(); if (saveBtn.disabled) return;
    const next = { tutor_agreement: f.tutor_agreement.value.trim(), family_rules: f.family_rules.value.trim() };
    if (!next.tutor_agreement || !next.family_rules) { msg.className = 'formmsg bad'; msg.textContent = 'Both texts need some words.'; return; }
    if (!R.starter && next.tutor_agreement !== base.tutor_agreement.trim() && !await ui.confirm('Changing the tutor agreement asks every tutor to accept it again. Save it?', 'Save', false)) return;
    saveBtn.disabled = true; undo.disabled = true; msg.className = 'formmsg'; msg.textContent = 'Saving…';
    try { await store().saveTutorRules(next); f.tutor_agreement.value = next.tutor_agreement; f.family_rules.value = next.family_rules; base = { ...next }; R.starter = false;
      el.querySelectorAll('.starterbox').forEach(x => x.remove()); f.querySelectorAll('.tstate').forEach(c => { c.className = 'chip green tstate'; c.textContent = 'Saved by you'; });
      msg.className = 'formmsg ok'; msg.textContent = 'Saved just now'; saveBtn.disabled = true; ui.toast('Saved'); }
    catch (er) { msg.className = 'formmsg bad'; msg.textContent = ui.err(er); saveBtn.disabled = false; undo.disabled = false; } };
};
(P.admin = P.admin || {}).tutors = adminTutors;
})();
