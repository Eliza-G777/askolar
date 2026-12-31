/* Login, student dashboard, certificates and certificate checking. */
(() => {
const ui = STEM.ui, { E, subj, fmtDate, fmtDur, bar } = ui, store = () => STEM.store;

/* ---------- Log in ---------- */
STEM.GOOGLE_G = '<svg viewBox="0 0 48 48" width="18" height="18" aria-hidden="true"><path fill="#FFC107" d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.4-.4-3.5z"/><path fill="#FF3D00" d="m6.3 14.7 6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z"/><path fill="#4CAF50" d="M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-7.9l-6.5 5C9.5 39.6 16.2 44 24 44z"/><path fill="#1976D2" d="M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.4-.4-3.5z"/></svg>';
// Where each person starts after logging in: their own home
// every demo person with the shared demo password, grouped by school (browser demo mode only; the people come from tools/pilot/pilot.json)
const demoList = () => { const roles = { teacher: 'Teacher', student: 'Student', parent: 'Parent', tutor: 'Tutor', admin: 'Supademy team' };
  const groups = [...(STEM.PILOT || []).map(s => [s.name, s.people || []]), ['No school', ((STEM.PILOT_ONLY || {}).people || [])]].filter(g => g[1].length);
  if (!groups.length) return '';
  return `<details class="demolist"><summary>All demo logins (password for each: <b>demo1234</b>)</summary>${groups.map(([n, list]) => `<h4>${E(n)}</h4><ul class="plain">${list.map(p => `<li><button type="button" class="linkbtn quick" data-u="${E(p.username)}" data-p="demo1234"><b>${E(p.username)}</b></button> ${E(p.name)} · ${E(p.admin ? 'School admin and teacher' : roles[p.role] || p.role)}</li>`).join('')}</ul>`).join('')}</details>`; };
STEM.homeFor = async u => {
  if (!u) return 'home';
  if (u.role === 'tutor') return 'my/tutors';
  if (u.role === 'parent') return 'my/family';
  if (u.role === 'teacher' || u.role === 'educator') { let sc = STEM.state.mySchool; if (!sc && u.school_id && STEM.store.mySchool) { try { sc = await STEM.store.mySchool(); } catch (e) {} } return sc && sc.admin ? 'my/school' : 'dashboard'; }
  if (u.role === 'admin') return 'my/admin';   // the Supademy team starts with what needs them
  // a student of a school goes straight into the school's portal
  // students start on their own home: where to pick up, what is due, their school's news in Learn and School
  return 'dashboard';
};
/* Several accounts of one person. "Switch account" keeps the name of the account being left on this device and opens the login page, where a
   press fills it in. Only a username, a name and a role are kept, never a password or a login; logging out keeps nothing, because school
   computers are shared. The phone app does the same. */
const HERE = 'askolarAccounts';
const here = () => { try { const v = JSON.parse(localStorage.getItem(HERE)); return Array.isArray(v) ? v.filter(a => a && typeof a.u === 'string' && a.u).slice(0, 5) : []; } catch (e) { return []; } };
const keepHere = list => { try { if (list.length) localStorage.setItem(HERE, JSON.stringify(list.slice(0, 5))); else localStorage.removeItem(HERE); } catch (e) {} };
STEM.switchAccount = async () => {
  const u = STEM.state.user; if (u) keepHere([{ u: u.username, n: u.full_name || u.username, r: u.role }, ...here().filter(a => a.u !== u.username)]);
  await store().signOut(true); STEM.at.hash = 'login';
};
const drawHere = (box, f) => {
  const list = here(); box.hidden = !list.length; if (!list.length) { box.innerHTML = ''; return; }
  box.innerHTML = `<h3>Accounts on this device</h3>${list.map((a, i) => `<div class="row between"><button type="button" class="btn ghost pick" data-i="${i}"><span id="hn${i}" class="notr" translate="no">${E(a.n || a.u)}</span> <small class="muted">${E({ student: 'Student', teacher: 'Teacher', admin: 'Supademy team', educator: 'Independent teacher', parent: 'Parent', tutor: 'Tutor' }[a.r] || '')}</small></button>
    <button type="button" class="btn ghost sm drop" id="hd${i}" data-i="${i}" aria-labelledby="hd${i} hn${i}">Remove</button></div>`).join('')}<p class="note">Press one, then type its password. Only the name is kept here, never a password.</p>`;
  box.querySelectorAll('.pick').forEach(b => b.onclick = () => { f.u.value = list[+b.dataset.i].u; f.p.value = ''; f.p.focus(); });
  box.querySelectorAll('.drop').forEach(b => b.onclick = () => { keepHere(list.filter((_, i) => i !== +b.dataset.i)); drawHere(box, f); (box.querySelector('.pick') || f.u).focus(); });
};
// The side of the log-in and sign-up pages: a title, notes that slide past (what is inside Supademy, one at a time) and the logo, faint in the corner.
// The notes wait while the mouse or the keyboard is on them, and do not move by themselves for a person who asked for less movement.
STEM.authSide = title => { const L = STEM.PRODUCTS.filter(p => p.bar && STEM.products.state(p.id) === 'on');
  return `<aside class="auside signhead">${title}<div class="aunotes" role="group" aria-label="Supademy">${L.map((p, i) => `<div class="aunote${i ? '' : ' on'}"${i ? ' aria-hidden="true"' : ''}>${STEM.ico(p.id)}<b>${E(p.name)}</b><p>${E(p.line)}</p></div>`).join('')}<div class="audots">${L.map((p, i) => `<button type="button" aria-label="${E(p.name)}" aria-pressed="${!i}"></button>`).join('')}</div></div><svg class="aumark" viewBox="0 0 40 40" aria-hidden="true"><use href="#logoMark"/></svg></aside>`; };
STEM.authNotes = el => { const box = el.querySelector('.aunotes'), N = [...box.querySelectorAll('.aunote')], B = [...box.querySelectorAll('button')]; let at = 0;
  const show = i => { at = i; N.forEach((n, k) => { n.classList.toggle('on', k === i); n.classList.toggle('past', k < i); n.setAttribute('aria-hidden', String(k !== i)); B[k].setAttribute('aria-pressed', String(k === i)); }); };
  B.forEach((b, i) => b.onclick = () => show(i));
  if (N.length < 2 || matchMedia('(prefers-reduced-motion:reduce)').matches || document.documentElement.dataset.calm) return;
  const t = setInterval(() => { if (!box.isConnected) clearInterval(t); else if (!document.hidden && !box.matches(':hover,:focus-within')) show((at + 1) % N.length); }, 5000); };
STEM.pages.push({
  name: 'login', match: r => r === 'login' ? {} : null,
  render(el) {
    if (STEM.state.user) { STEM.homeFor(STEM.state.user).then(h => { STEM.at.hash = h; }); return; }
    const demo = store().mode === 'demo';
    // Supademy 2.0: one login for everyone. Being a student, teacher, parent, tutor or school matters only when creating an account.
    const KINDS = [['student', 'user', 'Student'], ['teacher', 'users', 'Teacher'], ['parent', 'home', 'Parent'], ['tutor', 'star', 'Tutor'], ['school', 'school', 'School']];
    const ic = n => STEM.ico ? STEM.ico(n) : '';
    el.innerHTML = `<div class="band auband"><div class="wrap"><div class="auth">
      ${STEM.authSide('<h2>Welcome back.</h2><p>One account opens everything: labs, classes, your school, competitions and tutors.</p>')}
      <div class="aumain"><section class="card herebox" hidden></section><form class="card login" autocomplete="on" novalidate>
        <h2>Log in</h2><p class="note">With your username and password, or with Google.</p>
        <button type="button" class="btn ghost gbtn"${demo ? ' hidden' : ''}>${STEM.GOOGLE_G} Continue with Google</button>
        <p class="note gstate" hidden></p>
        <div class="ordiv gwrap"${demo ? ' hidden' : ''}><span>or</span></div>
        <label class="lfield">Username <small class="muted">(or your full login email)</small><span class="lin">${ic('user')}<input name="u" required autocomplete="username" autocapitalize="none" spellcheck="false" placeholder="e.g. abebe.k"></span></label>
        <label class="lfield">Password<span class="lin">${ic('key')}<input name="p" type="password" required autocomplete="current-password" placeholder="Your password"><button type="button" class="lpeek" aria-label="Show the password" aria-pressed="false">${ic('eye')}</button></span></label>
        <p class="note lcaps" hidden>Caps Lock is on.</p>
        <button class="btn y lsubmit" type="submit">Log in</button><p class="formmsg" aria-live="polite"></p>
        <details class="forgotd"><summary>Forgot your password?</summary><p class="note">Students: ask your teacher to reset it. Teachers and parents: ask your school's admin. Tutors and school admins: write to the Supademy team. If you use Google, just press “Continue with Google”.</p></details>
        <details class="diag"><summary>Login help (for the admin)</summary><div class="diagout note">Checking…</div><p class="note">More in the <a href="#setup">setup check</a>.</p></details>
      </form>
      <section class="lnew"><h3>New to Supademy?</h3><div class="lkinds">${KINDS.map(([k, i, t]) => `<a class="lkind" href="#signup-${k}">${ic(i)}<b>${t}</b></a>`).join('')}</div>
        <p class="note">Looking for your school? <a href="#schools">Find its page and login</a>.</p><p class="note"><a href="#results">Check results with a code</a></p></section>
      </div></div>
      ${demo ? `<div class="card demohelp"><h3>Demo accounts</h3><p class="note">This site is in demo mode, so data is saved only in this browser. Try each role:</p>
        <div class="row">${[['elizabeth', 'admin123', 'Admin'], ['teacher', 'teacher123', 'Teacher'], ['abebe', 'student123', 'Student'], ['mekdes', 'tutor123', 'Tutor']].map(([u, p, r]) => `<button class="btn ghost quick" data-u="${u}" data-p="${p}">${r}: ${u}</button>`).join('')}</div>${demoList()}</div>` : ''}
      </div></div>`;
    STEM.authNotes(el); const f = el.querySelector('form'), msg = f.querySelector('.formmsg');
    const pw = f.querySelector('[name=p]'), peek = f.querySelector('.lpeek');
    drawHere(el.querySelector('.herebox'), f);
    peek.onclick = () => { const show = pw.type === 'password'; pw.type = show ? 'text' : 'password'; peek.setAttribute('aria-pressed', String(show)); peek.setAttribute('aria-label', show ? 'Hide the password' : 'Show the password'); pw.focus(); };
    pw.onkeyup = e => { f.querySelector('.lcaps').hidden = !(e.getModifierState && e.getModifierState('CapsLock')); };
    const go = async (u, p) => {
      msg.textContent = 'Logging in…';
      let next = null; try { next = sessionStorage.getItem('dscNext'); sessionStorage.removeItem('dscNext'); } catch (e) {}
      try { const me = await store().signIn(u, p); const dest = STEM.afterLogin ? await STEM.afterLogin(me, next) : next && next !== 'login' ? next : await STEM.homeFor(me);
        // show which school the account belongs to
        let sc = STEM.state.mySchool; if (!sc && me.school_id && store().mySchool) { try { sc = await store().mySchool(); } catch (e) {} }
        ui.toast(sc ? `Welcome, ${me.full_name || me.username} · ${sc.name}` : `Welcome, ${me.full_name || me.username}`); STEM.at.hash = dest; }
      catch (e) { msg.textContent = ui.err(e); f.classList.remove('shake'); void f.offsetWidth; f.classList.add('shake'); if (el.querySelector('.diag').open) showDiag(); }
    };
    f.onsubmit = e => { e.preventDefault(); if (!f.u.value.trim() || !f.p.value) { msg.textContent = 'Type your username and password.'; f.classList.remove('shake'); void f.offsetWidth; f.classList.add('shake'); return; } go(f.u.value, f.p.value); };
    // "Continue with Google" is always offered on the live site; if Google is not switched on yet, the page says so plainly
    if (!demo) store().authProviders().then(p => { const st = f.querySelector('.gstate'); if (p && p.google) return;
      f.querySelector('.gbtn').classList.add('off'); st.hidden = false; st.textContent = 'Google sign-in is not switched on for this site yet. Use your username and password for now.'; }).catch(() => {});
    f.querySelector('.gbtn').onclick = async () => { msg.textContent = 'Opening Google…'; try { await store().googleSignIn(); } catch (e) { msg.textContent = ui.err(e); } };
    const showDiag = async () => {
      const box = el.querySelector('.diagout'); if (!box) return;
      let d; try { d = await store().diag(); } catch (e) { d = { error: ui.err(e) }; }
      const typed = (f.u.value || 'elizabeth').trim().toLowerCase();
      const L = STEM.lastLogin || {};
      box.innerHTML = `<table class="diagt"><tbody>
        <tr><td>Mode</td><td><b>${E(d.mode || '?')}</b>${d.mode === 'demo' ? ' ← the keys in config.js are empty, so real accounts cannot work' : ''}</td></tr>
        <tr><td>Supabase project</td><td>${E(d.project || '')}</td></tr>
        <tr><td>anon key format</td><td>${d.mode === 'live' ? (d.keyLooksRight ? 'looks right' : '<b>looks wrong</b>: copy the anon public key again') : '—'}</td></tr>
        <tr><td>Database tables</td><td>${d.mode !== 'live' ? '—' : d.error ? '<b>Problem:</b> ' + E(d.error) + (/subjects/.test(d.error) ? ' ← run backend/supabase/ALL_IN_ONE.sql' : '') : d.subjects ? `OK (${d.subjects} subjects found)` : '<b>No subjects found</b> ← run backend/supabase/ALL_IN_ONE.sql'}</td></tr>
        <tr><td>loginDomain</td><td>${E(d.loginDomain || '')}</td></tr>
        <tr><td>Email the site will try</td><td><code>${E(typed.includes('@') ? typed : typed + '@' + (d.loginDomain || ''))}</code> ← must match the user's email in Supabase exactly</td></tr>
        ${L.email ? `<tr><td>Last attempt</td><td><code>${E(L.email)}</code>: ${E(L.error || 'no error')}</td></tr>` : ''}
      </tbody></table>`;
    };
    el.querySelector('.diag').addEventListener('toggle', e => { if (e.target.open) showDiag(); });
    f.u.addEventListener('input', () => { if (el.querySelector('.diag').open) showDiag(); });
    el.querySelectorAll('.quick').forEach(b => b.onclick = () => go(b.dataset.u, b.dataset.p));
  }
});

/* ---------- Progress report (used by the student dashboard and by teachers) ---------- */
STEM.progressReport = ({ status, progress, attempts, certs, exams, self }) => {
  const subjects = STEM.state.subjects.filter(s => s.published !== false);
  const labsTotal = subjects.reduce((t, s) => t + ui.labsOf(s.id).length, 0);
  const done = progress.filter(p => p.completed && STEM.state.labs.some(l => l.id === p.lab_id && l.published)).length;
  const time = progress.reduce((t, p) => t + p.seconds, 0);
  const best = {}; attempts.forEach(a => { if (!best[a.exam_id] || a.percent > best[a.exam_id].percent) best[a.exam_id] = a; });
  const bests = Object.values(best), passed = bests.filter(a => attempts.some(x => x.exam_id === a.exam_id && x.passed)).length;
  const avg = bests.length ? Math.round(bests.reduce((t, a) => t + +a.percent, 0) / bests.length) : 0;
  const examName = id => (exams.find(e => e.id === id) || {}).title || 'Exam';
  const step = (ok, text, cur) => `<li class="${ok ? 'ok' : ''}">${ok ? '✓' : '○'} ${text}${cur ? ` <small>(${cur})</small>` : ''}</li>`;
  const subjCards = status.filter(s => s.labs_total > 0).map(s => {
    const S = subj(s.subject_id), next = s.level + 1;
    const steps = [
      step(s.labs_opened >= s.labs_total, 'Open every lab', `${s.labs_opened}/${s.labs_total}`),
      step(s.labs_completed >= s.labs_total, 'Complete every lab', `${s.labs_completed}/${s.labs_total}`),
      step(s.exams_passed >= 1, 'Pass 1 exam', `${Math.min(s.exams_passed, 1)}/1`),
      step(s.exams_passed >= 2 && s.avg_best >= 85, 'Pass 2 exams, average 85%+', `${s.exams_passed} passed, ${s.avg_best}%`)];
    return `<div class="scard" style="--c:${S.color}">
      <div class="shead"><b>${E(S.name)}</b>${s.level ? `<span class="lvlchip" style="--lc:${ui.levelColor(s.subject_id, s.level)}">${ui.levelName(s.subject_id, s.level)}</span>` : '<span class="lvlchip none">No level yet</span>'}</div>
      ${bar(s.labs_completed, s.labs_total, S.color)}<small>${s.labs_completed} of ${s.labs_total} labs completed</small>
      <ul class="steps">${steps.join('')}</ul>
      ${next <= 3 ? `<p class="note">Next: <b>${STEM.LEVELS[next].name}</b>. ${STEM.LEVELS[next].rule}.</p>` : '<p class="note">Top level reached.</p>'}
      ${self ? `<a href="#${E(s.subject_id)}">Go to ${E(S.name)} labs →</a>` : ''}</div>`;
  }).join('');
  const recent = [...attempts].sort((a, b) => String(b.submitted_at).localeCompare(String(a.submitted_at))).slice(0, 8);
  return `
    <div class="stats four">
      <div class="stat"><small>Labs completed</small><b>${done} / ${labsTotal}</b></div>
      <div class="stat"><small>Time in labs</small><b>${fmtDur(time)}</b></div>
      <div class="stat"><small>Exams passed</small><b>${passed}</b></div>
      <div class="stat"><small>Average best score</small><b>${bests.length ? avg + '%' : '—'}</b></div>
    </div>
    <h3 class="sec">Progress by subject</h3><div class="sgrid">${subjCards || '<p class="empty">No labs yet.</p>'}</div>
    <h3 class="sec">Exam results</h3>
    ${ui.table([{ h: 'Exam', v: a => E(examName(a.exam_id)) }, { h: 'Score', v: a => `${a.score} / ${a.max_score}`, cls: 'num' }, { h: '%', v: a => a.percent + '%', cls: 'num' },
      { h: 'Result', v: a => a.passed ? '<span class="badge ok">Passed</span>' : '<span class="badge bad">Not passed</span>' }, { h: 'Date', v: a => fmtDate(a.submitted_at) }], recent, 'No exams taken yet.')}
    <h3 class="sec">Certificates</h3>
    ${certs.length ? `<div class="certs">${certs.map(c => `<a class="certchip" href="#cert-${E(c.id)}" style="--lc:${ui.levelColor(c.subject_id, c.level)}"><b>${ui.levelName(c.subject_id, c.level)}</b><small>${E(c.title || subj(c.subject_id).name)} · ${fmtDate(c.issued_at)}</small></a>`).join('')}</div>` : '<p class="empty">No certificates yet.</p>'}`;
};

/* ---------- Dashboard ---------- */
STEM.pages.push({
  name: 'dashboard', match: r => r === 'dashboard' ? {} : null, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'],
  async render(el) {
    const me = STEM.state.user;
    if (me.role === 'tutor') { location.replace('#my/tutors'); return; }   // their home is Tutors
    if (me.role === 'parent') { location.replace('#my/family'); return; }  // their home is their children
    if (me.role === 'pending' && me.via) { // signed up by themselves (e.g. with Google): finish with a class code
      el.innerHTML = ui.band(`Welcome, ${E(me.full_name || me.username)}`, 'One last step to finish signing up.', '#0e6b5c') + `<div class="band"><div class="wrap narrow"><form class="card stackform finish">
        <p class="lead">Type the <b>class code</b> your teacher gave you. You will join that class as a student.</p>
        <label>Class code<input name="code" required maxlength="20" autocapitalize="characters" spellcheck="false" placeholder="e.g. AB12CD" style="text-transform:uppercase;letter-spacing:2px"></label>
        <p class="note">Teachers: type the school teacher code instead. No code? Ask your school admin to approve you (your username is <b>${E(me.username)}</b>).</p>
        <div class="row"><button class="btn y">Finish</button><a class="btn ghost" href="#physics">Try the labs first</a></div><p class="formmsg" aria-live="polite"></p></form></div></div>`;
      const f = el.querySelector('.finish'); f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Checking…';
        try { const role = await store().finishSignup(f.code.value); const u = await store().refreshMe(); STEM.state.user = u; STEM.renderNav(); ui.toast(role === 'teacher' ? 'Welcome, teacher!' : 'Welcome! You joined the class.'); STEM.at.hash = role === 'teacher' ? 'classes' : 'dashboard'; STEM.route(); } catch (er) { msg.textContent = ui.err(er); } };
      return;
    }
    const req = me.role === 'pending' && store().mySchoolRequest ? await store().mySchoolRequest().catch(() => null) : null;
    if (req) {  // signed up as "We are a school"
      const st = { new: 'We have your request and will contact you soon.', contacted: 'We are in touch with you about your school.', approved: 'Your school is approved. We are setting up your school space with you.', declined: 'We could not take your school on at the moment. Please write to us if anything has changed.' }[req.status] || '';
      el.innerHTML = ui.band(`Welcome, ${E(me.full_name || me.username)}`, `Your request for ${E(req.school_name)}`, '#e11d48') + `<div class="band"><div class="wrap narrow"><div class="card pendingcard">
        <p class="lead">${STEM.ico ? STEM.ico('school') : ''} ${E(st)}</p>
        <p>When your school is ready, it gets its own space at <b>supademy.com/your-school</b>, with an admin dashboard for its teachers, students, classes and pages. This account becomes the school's first admin.</p>
        <p>Meanwhile, you can try every lab, project studio and the Python playground.</p>
        <div class="row"><a class="btn y" href="#labs">Explore the labs</a><a class="btn ghost" href="#schools">Schools on Supademy</a></div></div></div></div>`;
      return;
    }
    if (me.role === 'pending') {
      el.innerHTML = ui.band(`Welcome, ${E(me.full_name || me.username)}`, 'Your teacher account is waiting for approval.', '#0e6b5c') + `<div class="band"><div class="wrap narrow"><div class="card pendingcard">
        <p class="lead">${STEM.ico ? STEM.ico('calendar') : ''} Your school admin needs to approve your teacher account before you can create classes and see student work.</p>
        <p>This usually takes a day. Tell your school admin your username: <b>${E(me.username)}</b>. If the admin gives you the school teacher code, they can approve you at once.</p>
        <p>While you wait, you can try every lab and the Python playground.</p>
        <div class="row"><a class="btn y" href="#physics">Open the labs</a><a class="btn ghost" href="#code">Python playground</a><button class="btn ghost chk">Check again</button></div></div></div></div>`;
      el.querySelector('.chk').onclick = async () => { try { const u = await store().refreshMe(); STEM.state.user = u; STEM.renderNav(); if (u && u.role !== 'pending') { ui.toast('Approved! Welcome.'); STEM.at.hash = 'classes'; } else { ui.toast('Not approved yet'); } } catch (e) { ui.toast(ui.err(e), 'bad'); } };
      return;
    }
    if (ui.isStaff()) return STEM.renderStaffHome(el);
    // students: a school's students have their school portal; students on their own get the same friendly home here
    if (me.role === 'student' && STEM.state.mySchool) { location.replace('#my/school'); return; }
    if (me.role === 'student' && STEM.studentHome) return STEM.studentHome(el, null);
    el.innerHTML = ui.band(`Hello, ${E(me.full_name || me.username)}`, `${E(me.grade || '')}${me.grade ? ' · ' : ''}Your labs, exams and certificates in one place.`) + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const [status, progress, attempts, certs, exams] = await Promise.all([store().certStatus(), store().myProgress(), store().myAttempts(), store().myCertificates(), store().listExams()]);
    const doneIds = new Set(progress.filter(p => p.completed).map(p => p.lab_id));
    const next = STEM.state.labs.filter(l => l.published && !doneIds.has(l.id) && STEM.state.subjects.some(s => s.id === l.subject_id))[0];
    const usedBy = id => attempts.filter(a => a.exam_id === id).length;
    const open = exams.filter(e => e.published && (e.max_attempts === 0 || usedBy(e.id) < e.max_attempts) && !attempts.some(a => a.exam_id === e.id && a.passed)).slice(0, 4);
    const earnable = status.some(s => s.level > 0 && !certs.some(c => c.subject_id === s.subject_id && c.level === s.level));
    el.querySelector('.band:last-child .wrap').innerHTML = `
      <div class="todo">
        ${next ? `<a class="todocard" href="#${E(next.id)}" style="--c:${subj(next.subject_id).color}"><small>Continue learning</small><b>${E(next.title)}</b><span>${E(subj(next.subject_id).name)}</span></a>` : `<div class="todocard"><small>Labs</small><b>All labs completed!</b></div>`}
        ${open.map(e => `<a class="todocard" href="#exam-${E(e.id)}" style="--c:${subj(e.subject_id).color}"><small>Exam waiting</small><b>${E(e.title)}</b><span>${E(subj(e.subject_id).name)}${e.time_limit ? ' · ' + e.time_limit + ' min' : ''}</span></a>`).join('')}
        ${earnable ? `<button class="todocard claim" style="--c:#5a3fa8"><small>New certificate ready</small><b>Collect your certificate</b><span>You reached a new level</span></button>` : ''}
      </div>
      <div class="mytodo"></div><div class="mycourses"></div>
      ${STEM.progressReport({ status, progress, attempts, certs, exams, self: true })}`;
    if (STEM.classTodo) STEM.classTodo().then(h => { const b = el.querySelector('.mytodo'); if (b) b.innerHTML = h; });
    if (STEM.coursesSummary) STEM.coursesSummary().then(h => { const b = el.querySelector('.mycourses'); if (b) b.innerHTML = h; });
    const cl = el.querySelector('.claim');
    if (cl) cl.onclick = async () => { try { await store().claimCertificates(); ui.toast('Certificate added!'); STEM.at.hash = 'certificates'; } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  }
});

/* ---------- Certificates list ---------- */
STEM.pages.push({
  name: 'certificates', match: r => r === 'certificates' ? {} : null, roles: ['tutor', 'parent', 'pending', 'student', 'teacher', 'admin', 'educator'],
  async render(el) {
    el.innerHTML = ui.band('My certificates', 'Earn certificates by completing labs and passing exams.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    let certs = [], status = [];
    try { certs = await store().claimCertificates(); status = await store().certStatus(); } catch (e) { el.querySelector('.band:last-child .wrap').innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
    const L = STEM.LEVELS;
    el.querySelector('.band:last-child .wrap').innerHTML = `
      <div class="levels">${[1, 2, 3, 'scholar'].map(k => `<div class="levelcard" style="--lc:${L[k].color}"><div class="seal">${k === 'scholar' ? '★' : k}</div><b>${L[k].name}</b><p>${L[k].rule}.</p></div>`).join('')}</div>
      <h3 class="sec">Earned</h3>
      ${certs.length ? `<div class="certs big">${certs.map(c => `<a class="certchip" href="#cert-${E(c.id)}" style="--lc:${ui.levelColor(c.subject_id, c.level)}"><b>${ui.levelName(c.subject_id, c.level)}</b><small>${E(c.title || subj(c.subject_id).name)}</small><small>${fmtDate(c.issued_at)} · ${E(c.code)}</small><span>View and print →</span></a>`).join('')}</div>`
        : `<p class="empty">No certificates yet. Open every lab in a subject to become an Explorer.</p>`}
      <h3 class="sec">Next levels</h3>
      <div class="sgrid">${status.filter(s => s.labs_total).map(s => `<div class="scard" style="--c:${subj(s.subject_id).color}"><div class="shead"><b>${E(subj(s.subject_id).name)}</b><span class="lvlchip ${s.level ? '' : 'none'}" style="--lc:${ui.levelColor(s.subject_id, s.level)}">${s.level ? ui.levelName(s.subject_id, s.level) : 'No level yet'}</span></div>${s.level < 3 ? `<p class="note">Next: <b>${L[s.level + 1].name}</b>. ${L[s.level + 1].rule}.</p>` : '<p class="note">Top level reached.</p>'}</div>`).join('')}</div>`;
  }
});

/* ---------- One certificate (printable) ---------- */
const certHTML = (c, name) => {
  const color = ui.levelColor(c.subject_id, c.level), lvl = ui.levelName(c.subject_id, c.level), S = subj(c.subject_id);
  const comp = String(c.subject_id).startsWith('competition:'), NTH = { 1: 'First place', 2: 'Second place', 3: 'Third place' };
  const rule = comp ? '' : c.subject_id === 'all' ? STEM.LEVELS.scholar.rule : STEM.LEVELS[c.level].rule;
  return `<div class="certificate" style="--lc:${color}">
    <div class="cinner">
      <div class="ctop"><svg viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="4" fill="var(--lc)"/><ellipse cx="20" cy="20" rx="16" ry="6" fill="none" stroke="currentColor" stroke-width="1.6"/><ellipse cx="20" cy="20" rx="16" ry="6" fill="none" stroke="currentColor" stroke-width="1.6" transform="rotate(60 20 20)"/><ellipse cx="20" cy="20" rx="16" ry="6" fill="none" stroke="currentColor" stroke-width="1.6" transform="rotate(120 20 20)"/></svg><span>${E(STEM.brand ? STEM.brand.issuer() : STEM.CONFIG.clubName)}</span></div>
      <p class="ckind">Certificate of achievement</p>
      <p class="clevel">${E(lvl)}${comp ? ` <span>in ${E(c.title)}</span>` : c.subject_id === 'all' ? '' : ` <span>in ${E(S.name)}</span>`}</p>
      <p class="cto">awarded to</p><p class="cname">${E(name)}</p>
      <p class="crule">${comp ? `${E(NTH[c.place] || (c.level === 2 ? 'for reaching the last round' : 'for taking part'))}${c.team ? `, with the team ${E(c.team)}` : ''}.` : `for meeting the Supademy standard: ${E(rule.charAt(0).toLowerCase() + rule.slice(1))}.`}</p>
      <div class="cfoot"><div><b>${fmtDate(c.issued_at)}</b><small>Date issued</small></div>
        <div class="cseal"><svg viewBox="0 0 120 120"><defs><path id="ring" d="M60 60 m-44 0 a44 44 0 1 1 88 0 a44 44 0 1 1 -88 0"/></defs><circle cx="60" cy="60" r="56" fill="var(--lc)"/><circle cx="60" cy="60" r="48" fill="none" stroke="#fff" stroke-width="1.5" stroke-dasharray="2 3"/><text font-size="9.5" fill="#fff" letter-spacing="2"><textPath href="#ring">${E((STEM.CONFIG.clubName || 'Supademy').toUpperCase())} · ${E(lvl.toUpperCase())} ·</textPath></text><text x="60" y="68" text-anchor="middle" font-size="26" font-weight="700" fill="#fff">${comp ? c.place || '★' : c.subject_id === 'all' ? '★' : c.level}</text></svg></div>
        <div><b>${E(c.code)}</b><small>Check at ${E((location.host || 'supademy.com') + STEM.at.path('verify'))}</small></div></div>
    </div></div>`;
};
STEM.certHTML = certHTML;
STEM.pages.push({
  name: 'cert', match: r => r.startsWith('cert-') ? { id: r.slice(5) } : null, roles: ['tutor', 'parent', 'pending', 'student', 'teacher', 'admin', 'educator'],
  async render(el, { id }) {
    const certs = ui.isStaff() ? await store().allCertificates() : await store().myCertificates();
    const c = certs.find(x => x.id === id);
    if (!c) { el.innerHTML = ui.band('Certificate not found') + '<div class="band"><div class="wrap"><a href="#certificates">Back to certificates</a></div></div>'; return; }
    let name = STEM.state.user.full_name;
    if (c.user_id !== STEM.state.user.id) { const p = (await store().listProfiles()).find(x => x.id === c.user_id); name = p ? p.full_name : ''; }
    el.innerHTML = `<div class="band certband"><div class="wrap"><div class="row noprint"><a class="btn ghost" href="#certificates">← Back</a><button class="btn y pr">Print or save as PDF</button><button class="btn ghost cp">Copy certificate code</button></div>${certHTML(c, name)}</div></div>`;
    el.querySelector('.pr').onclick = () => { try { window.print(); } catch (e) { ui.toast('Printing is not available here. Open the live site to print.'); } };
    el.querySelector('.cp').onclick = () => ui.copy(c.code);
  }
});

/* ---------- Verify a certificate (public) ---------- */
STEM.pages.push({
  name: 'verify', match: r => r === 'verify' ? {} : r.startsWith('verify-') ? { code: decodeURIComponent(r.slice(7)) } : null,
  render(el, { code } = {}) {
    el.innerHTML = ui.band('Check a certificate', 'Every Supademy certificate has a code. Enter it to confirm it is real.') + `<div class="band"><div class="wrap narrow">
      <form class="card"><label>Certificate code<input name="c" required placeholder="BRS-CHEM-2-AB12CD" autocapitalize="characters" spellcheck="false"></label><button class="btn y" type="submit">Check</button></form><div class="vres"></div></div></div>`;
    const f = el.querySelector('form');
    if (code) { f.c.value = code; setTimeout(() => f.requestSubmit(), 0); }
    f.onsubmit = async e => {
      e.preventDefault(); const out = el.querySelector('.vres'); out.innerHTML = ui.loading;
      try {
        const r = await store().verifyCertificate(f.c.value);
        out.innerHTML = r.valid ? `<div class="out okbox"><p class="eq">✓ Valid certificate</p><p><b>${E(r.full_name)}</b> earned <b>${E(ui.levelName(r.subject_id, r.level))}</b>${r.title ? ` in ${E(r.title)}${r.place ? ` (place ${+r.place})` : ''}${r.team ? `, with the team ${E(r.team)}` : ''}` : r.subject_id === 'all' ? '' : ' in ' + E(r.subject_name)} on ${fmtDate(r.issued_at)}.</p><p class="note">Code ${E(r.code)}</p></div>`
          : '<div class="out badbox"><p class="eq">No certificate found</p><p>Check the code and try again. Codes look like BRS-CHEM-2-AB12CD.</p></div>';
      } catch (err) { out.innerHTML = `<p class="empty">${E(ui.err(err))}</p>`; }
    };
  }
});
})();
