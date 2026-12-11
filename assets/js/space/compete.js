/* Competitions: any subject, open to everyone with an account, alone or for their school.
   Public pages (#competitions, #competition/<id>) invite guests in; #competition/<id>/play is the quiz;
   Challenges → Competitions / My entries / Organize live in the dashboard. Marks come from the database. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const P = STEM.appPages = STEM.appPages || {}, add = (k, f) => { (P.challenges = P.challenges || {})[k] = f; };
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#e11d48';
const now = () => Date.now(), t = iso => new Date(iso).getTime();
const phase = c => c.status === 'closed' || t(c.ends_at) <= now() ? 'past' : t(c.starts_at) > now() ? 'soon' : 'open';
const left = ms => { const m = Math.max(0, Math.round(ms / 60e3)); if (m < 60) return m + ' min'; const h = Math.round(m / 60); if (h < 48) return h + ' h'; return Math.round(h / 24) + ' days'; };
const when = c => ({ open: `Ends in ${left(t(c.ends_at) - now())}`, soon: `Starts in ${left(t(c.starts_at) - now())}`, past: `Finished ${ui.fmtDate(c.ends_at)}` }[phase(c)]);
const host = c => c.school_name ? `<a href="#s/${E(c.school_slug)}">${E(c.school_name)}</a>` : 'Askolar';
const KIND = { quiz: ['Quiz', 'edit'], project: ['Project', 'cube'] };
const STATE = { joined: ['Joined', 'amber'], submitted: ['Handed in', 'green'], judged: ['Judged', 'green'] };

const card = c => `<a class="kcard ${phase(c)}" href="#competition/${E(c.id)}" style="--cc:${hex(c.color)}">
  <span class="cctop"><span class="ccsub">${E(c.subject || 'Any subject')}</span><span class="cckind">${ico(KIND[c.kind][1])}${KIND[c.kind][0]}</span></span>
  <b class="cctitle">${E(c.title)}</b><span class="ccsum">${E(c.summary || '')}</span>
  <span class="ccfoot"><span class="ccwhen">${ico('clock')}${E(when(c))}</span><span>${ico('users')}${c.entrants} joined</span>${c.mine ? D.chip(STATE[c.mine][0], STATE[c.mine][1]) : ''}${c.status === 'draft' ? D.chip('Draft', 'amber') : ''}</span></a>`;

// the list, with subject chips and Open / Coming / Finished tabs (used on the public page and in the dashboard)
const listInto = async (box, { only } = {}) => {
  box.innerHTML = ui.loading;
  let all = await safe(() => store().listCompetitions(), []);
  if (only) all = all.filter(only);
  const subs = [...new Set(all.map(c => c.subject).filter(Boolean))].sort();
  let tab = all.some(c => phase(c) === 'open') ? 'open' : all.some(c => phase(c) === 'soon') ? 'soon' : 'past', sub = '';
  const draw = () => {
    const list = all.filter(c => phase(c) === tab && (!sub || c.subject === sub));
    box.innerHTML = `<div class="ctabs" role="tablist">${[['open', 'Open now'], ['soon', 'Coming'], ['past', 'Finished']].map(([k, n]) => `<button type="button" role="tab" data-t="${k}" aria-selected="${k === tab}">${n}<small>${all.filter(c => phase(c) === k).length}</small></button>`).join('')}</div>
      ${subs.length > 1 ? `<div class="cchips">${['', ...subs].map(x => `<button type="button" data-s="${E(x)}" aria-pressed="${x === sub}">${E(x || 'All subjects')}</button>`).join('')}</div>` : ''}
      <div class="kgrid">${list.map(card).join('') || `<p class="empty">${tab === 'open' ? 'No competition is open right now. Look at what is coming.' : 'Nothing here yet.'}</p>`}</div>`;
    box.querySelectorAll('[data-t]').forEach(b => b.onclick = () => { tab = b.dataset.t; draw(); });
    box.querySelectorAll('[data-s]').forEach(b => b.onclick = () => { sub = b.dataset.s; draw(); });
  };
  draw(); return all;
};

/* ---------- The public page: an invitation ---------- */
STEM.pages.push({ name: 'competitions', match: r => r === 'competitions' ? {} : null, title: () => 'Competitions', async render(el) {
  const u = me();
  el.innerHTML = `<section class="chero"><div class="wrap"><p class="ckick">${ico('trophy')} Askolar competitions</p><h2>Compete. Learn. Represent your school.</h2>
    <p>Quizzes and hackathons in every subject, from maths and coding to history and art. Anyone with a free account can join, alone or for their school.</p>
    <div class="row">${u ? '<a class="btn y" href="#my/challenges/entries">My entries</a>' : '<a class="btn y" href="#signup">Create a free account</a><a class="btn ghost" href="#login">Log in</a>'}</div>
    <div class="cstats"></div></div></section>
    <div class="band"><div class="wrap"><div class="clist"></div>
    <div class="chow"><div>${ico('user')}<b>1. Join</b><p>Log in and press Join. Students of a school can compete for it.</p></div><div>${ico('edit')}<b>2. Take part</b><p>Answer the quiz before the time runs out, or hand in your project.</p></div><div>${ico('trophy')}<b>3. Rise</b><p>Climb the board for yourself and for your school.</p></div></div>
    <div class="chost">${ico('school')}<div><b>Run a competition for your school, or for every school</b><p>School admins and the Askolar team can host public competitions; teachers can host one for their own school.</p></div>${u && (u.role === 'admin' || (STEM.state.mySchool && ['teacher'].includes(u.role))) ? '<a class="btn sm" href="#my/challenges/organize">Organize</a>' : '<a class="btn ghost sm" href="#signup-school">Bring your school</a>'}</div></div></div>`;
  const all = await listInto(el.querySelector('.clist'));
  const open = all.filter(c => phase(c) === 'open');
  el.querySelector('.cstats').innerHTML = `<span><b>${open.length}</b> open now</span><span><b>${all.reduce((n, c) => n + (c.entrants || 0), 0)}</b> entries</span><span><b>${new Set(all.map(c => c.subject).filter(Boolean)).size}</b> subjects</span>`;
} });

/* ---------- One competition ---------- */
const boardHTML = (rows, schools) => `<div class="cboards"><div class="ctabs small" role="tablist"><button type="button" role="tab" data-b="p" aria-selected="true">People</button><button type="button" role="tab" data-b="s" aria-selected="false">Schools</button></div>
  <div class="cb" data-b="p">${rows.length ? `<ol class="kboard">${rows.map(r => `<li class="${r.is_me ? 'me' : ''}"><span class="brank">${r.rank <= 3 ? ['🥇', '🥈', '🥉'][r.rank - 1] : r.rank}</span><span class="bname"><b>${E(r.name)}${r.is_me ? ' (you)' : ''}</b>${r.school ? `<small>${E(r.school)}</small>` : ''}</span><span class="bscore">${+r.score}${r.max_score ? `<small>/${+r.max_score}</small>` : ''}</span></li>`).join('')}</ol>` : '<p class="empty">No scores yet. Be the first!</p>'}</div>
  <div class="cb" data-b="s" hidden>${schools.length ? `<ol class="kboard">${schools.map(r => `<li><span class="brank">${r.rank <= 3 ? ['🥇', '🥈', '🥉'][r.rank - 1] : r.rank}</span><span class="bname"><b>${r.slug ? `<a href="#s/${E(r.slug)}">${E(r.school)}</a>` : E(r.school)}</b><small>${r.entrants} competing</small></span><span class="bscore">${+r.points}</span></li>`).join('')}</ol><p class="note">A school's points: the five best scores of its students.</p>` : '<p class="empty">No school has scored yet. Compete for yours!</p>'}</div></div>`;
const wireBoards = el => el.querySelectorAll('[data-b]').forEach(b => { if (b.tagName === 'BUTTON') b.onclick = () => { el.querySelectorAll('button[data-b]').forEach(x => x.setAttribute('aria-selected', String(x === b))); el.querySelectorAll('.cb').forEach(x => { x.hidden = x.dataset.b !== b.dataset.b; }); }; });

STEM.pages.push({ name: 'competition', match: r => { const m = /^competition\/([0-9a-z-]{8,40})$/.exec(r); return m ? { id: m[1] } : null; }, title: () => (STEM.state.comp || {}).title || 'Competition', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const c = await safe(() => store().getCompetition(id), null);
  if (!c) { el.innerHTML = ui.band('Competition not found', 'It may have been removed, or it is only for one school.') + '<div class="band"><div class="wrap"><a class="btn" href="#competitions">All competitions</a></div></div>'; return; }
  STEM.state.comp = c; if (STEM.shell && STEM.shell.title) STEM.shell.title(c.title);
  const u = me(), [entry, rows, schools] = await Promise.all([u ? safe(() => store().myCompetitionEntry(id), null) : null, safe(() => store().competitionBoard(id), []), safe(() => store().competitionSchoolBoard(id), [])]);
  const ph = phase(c), sc = STEM.state.mySchool;
  const action = () => {
    if (c.status === 'draft') return '<p class="note">This is a draft: only the organizers see it. Publish it in Organize.</p>';
    if (!u) return ph === 'past' ? '' : `<p><b>Log in or create a free account to join.</b></p><div class="row"><a class="btn y" href="#signup" data-next>Create a free account</a><a class="btn ghost" href="#login" data-next>Log in</a></div>`;
    if (!entry) return ph === 'past' ? '<p class="note">This competition has finished.</p>' : `${c.for_schools && sc && u.role !== 'admin' ? `<label class="chk"><input type="checkbox" class="forschool" checked> Compete for <b>${E(sc.name)}</b></label>` : ''}<button class="btn y cjoin">${ico('plus')} Join the competition</button>`;
    if (entry.status !== 'joined') return `<div class="cdone">${ico('check')}<div><b>${entry.status === 'judged' || c.kind === 'quiz' ? `Your score: ${+entry.score} / ${+entry.max_score}` : 'Handed in. The organizers will judge it.'}</b>${entry.feedback ? `<p>${E(entry.feedback)}</p>` : ''}${entry.link ? `<p><a href="${E(entry.link)}" target="_blank" rel="noopener">Your project</a></p>` : ''}</div></div>`;
    if (ph === 'soon') return `<p class="note">You are in! It starts ${ui.fmtDate(c.starts_at)}. Come back then.</p>`;
    if (ph === 'past') return '<p class="note">This competition has finished.</p>';
    return c.kind === 'quiz' ? `<a class="btn y" href="#competition/${E(c.id)}/play">${ico('arrow')} Start the quiz</a><p class="note">${c.questions} questions${c.minutes ? ` · ${c.minutes} minutes once you start` : ''}. You can hand in once.</p>`
      : `<form class="stackform cproj"><label>Link to your project <small class="muted">(video, photos, document or code; starts with https://)</small><input name="link" type="url" required placeholder="https://"></label><label>Tell the judges about it<textarea name="note" rows="3" maxlength="2000"></textarea></label><button class="btn y">Hand in</button><p class="formmsg" aria-live="polite"></p></form>`;
  };
  el.innerHTML = `<section class="chero one" style="--cc:${hex(c.color)}"><div class="wrap"><p class="ckick"><a href="#competitions">${ico('trophy')} Competitions</a> · ${E(c.subject || 'Any subject')} · ${KIND[c.kind][0]}</p>
    <h2>${E(c.title)}</h2>${c.summary ? `<p>${E(c.summary)}</p>` : ''}<div class="cmeta"><span>${ico('clock')}${E(when(c))}</span><span>${ico('users')}${c.entrants} joined</span><span>${ico('flag')}Hosted by ${host(c)}</span>${c.prize ? `<span>${ico('award')}${E(c.prize)}</span>` : ''}</div>
    ${c.organizer ? `<a class="btn ghost sm" href="#my/challenges/organize/${E(c.id)}">${ico('gear')} Manage</a>` : ''}</div></section>
    <div class="band"><div class="wrap cone"><div class="cmain"><div class="card cact">${action()}</div>
      ${c.details ? `<section class="card"><h3>How it works</h3>${STEM.schoolText ? STEM.schoolText(c.details) : `<p>${E(c.details)}</p>`}</section>` : ''}
      <p class="note">${ui.fmtDate(c.starts_at)} to ${ui.fmtDate(c.ends_at)}${c.visibility === 'school' ? ` · only for ${E(c.school_name || 'one school')}` : ' · open to everyone with an account'}</p></div>
      <aside class="card cside"><h3>Leaderboard</h3>${boardHTML(rows, schools)}</aside></div></div>`;
  wireBoards(el);
  el.querySelectorAll('[data-next]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('dscNext', 'competition/' + c.id); } catch (e) {} });
  const j = el.querySelector('.cjoin'); if (j) j.onclick = async () => { j.disabled = true; try { const fs = el.querySelector('.forschool'); await store().joinCompetition(c.id, !!(fs && fs.checked)); ui.toast('You joined. Good luck!'); STEM.route(); } catch (e) { ui.toast(ui.err(e)); j.disabled = false; } };
  const f = el.querySelector('.cproj'); if (f) f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Handing in…';
    try { await store().submitCompetition(c.id, {}, f.link.value, f.note.value); ui.toast('Handed in. Well done!'); STEM.route(); } catch (er) { m.textContent = ui.err(er); } };
} });

/* ---------- The quiz ---------- */
STEM.pages.push({ name: 'competition-play', match: r => { const m = /^competition\/([0-9a-z-]{8,40})\/play$/.exec(r); return m ? { id: m[1] } : null; }, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'], title: () => 'Quiz', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const back = `<a class="btn" href="#competition/${E(id)}">Back to the competition</a>`;
  const c = await safe(() => store().getCompetition(id), null), entry = c && await safe(() => store().myCompetitionEntry(id), null);
  if (!c || !entry || c.kind !== 'quiz') { el.innerHTML = ui.band('Join first', 'Join the competition, then start the quiz.') + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  if (entry.status !== 'joined') { location.replace('#competition/' + id); return; }
  let started; try { started = await store().startCompetition(id); } catch (e) { el.innerHTML = ui.band(E(c.title), E(ui.err(e))) + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const qs = await safe(() => store().competitionQuestions(id), []);
  if (!qs.length) { el.innerHTML = ui.band(E(c.title), 'The questions are not ready yet.') + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const KEY = 'askolarQuiz:' + id; let ans = {}; try { ans = JSON.parse(sessionStorage.getItem(KEY) || '{}'); } catch (e) {}
  const end = c.minutes ? t(started) + c.minutes * 60e3 : null; let i = 0, timer = null, done = false;
  el.innerHTML = `<div class="band qband" style="--cc:${hex(c.color)}"><div class="wrap narrow"><div class="qtop"><b>${E(c.title)}</b><span class="qtime" aria-live="off"></span></div><div class="qprog"><i></i></div><div class="card qcard"></div><div class="qdots"></div></div></div>`;
  const card = el.querySelector('.qcard'), dots = el.querySelector('.qdots');
  const save = () => { try { sessionStorage.setItem(KEY, JSON.stringify(ans)); } catch (e) {} };
  const finish = async (auto = false) => {
    if (done) return;
    done = true; clearInterval(timer); card.innerHTML = `<p>${ui.loading}</p>`;
    try { const r = await store().submitCompetition(id, ans); try { sessionStorage.removeItem(KEY); } catch (e) {}
      const pct = r.max_score ? Math.round(100 * r.score / r.max_score) : 0;
      card.innerHTML = `<div class="qresult"><span class="qring" style="--p:${pct}"><b>${pct}%</b></span><h2>${pct >= 80 ? 'Brilliant!' : pct >= 50 ? 'Well done!' : 'Good try!'}</h2>
        <p class="lead">You scored <b>${+r.score} of ${+r.max_score}</b>${r.rank ? ` and you are <b>number ${r.rank}</b> on the board right now` : ''}.</p><div class="row">${back.replace('class="btn"', 'class="btn y"').replace('Back to the competition', 'See the leaderboard')}<a class="btn ghost" href="#competitions">More competitions</a></div></div>`;
      el.querySelector('.qdots').innerHTML = ''; el.querySelector('.qtime').textContent = '';
    } catch (e) { done = false; card.insertAdjacentHTML('beforeend', `<p class="formmsg">${E(ui.err(e))}</p>`); draw(); }
  };
  const draw = () => {
    const q = qs[i];
    el.querySelector('.qprog i').style.width = (100 * Object.keys(ans).filter(k => qs.some(x => x.id === k)).length / qs.length) + '%';
    card.innerHTML = `<p class="qnum">Question ${i + 1} of ${qs.length}${q.points > 1 ? ` · ${q.points} points` : ''}</p><h3 class="qprompt">${E(q.prompt)}</h3>
      <div class="qopts" role="radiogroup">${q.options.map((o, k) => `<button type="button" role="radio" class="qopt${String(ans[q.id]) === String(k) ? ' on' : ''}" aria-checked="${String(ans[q.id]) === String(k)}" data-k="${k}"><span>${'ABCDEF'[k]}</span>${E(o)}</button>`).join('')}</div>
      <div class="row qnav"><button type="button" class="btn ghost qprev" ${i ? '' : 'disabled'}>Back</button>${i < qs.length - 1 ? '<button type="button" class="btn y qnext">Next</button>' : '<button type="button" class="btn y qsend">Hand in</button>'}</div>
      ${i === qs.length - 1 && qs.some(x => ans[x.id] === undefined) ? `<p class="note">${qs.filter(x => ans[x.id] === undefined).length} question(s) still without an answer. You can go back, or hand in anyway.</p>` : ''}`;
    dots.innerHTML = qs.map((x, k) => `<button type="button" class="${k === i ? 'on' : ''}${ans[x.id] !== undefined ? ' ok' : ''}" data-i="${k}" aria-label="Question ${k + 1}">${k + 1}</button>`).join('');
    card.querySelectorAll('.qopt').forEach(b => b.onclick = () => { ans[q.id] = String(b.dataset.k); save(); if (i < qs.length - 1) { i++; } draw(); });
    const p = card.querySelector('.qprev'); if (p) p.onclick = () => { i--; draw(); };
    const n = card.querySelector('.qnext'); if (n) n.onclick = () => { i++; draw(); };
    const s = card.querySelector('.qsend'); if (s) s.onclick = () => finish();
    dots.querySelectorAll('button').forEach(b => b.onclick = () => { i = +b.dataset.i; draw(); });
  };
  const tick = () => { if (!end || done) return; const ms = end - now(), box = el.querySelector('.qtime');
    if (!box) { clearInterval(timer); return; }
    if (ms <= 0) { box.textContent = 'Time is up'; finish(true); return; }
    const m = Math.floor(ms / 60e3), sec = Math.floor(ms / 1e3) % 60; box.textContent = `${m}:${String(sec).padStart(2, '0')} left`; box.classList.toggle('low', ms < 60e3); };
  draw(); if (end) { tick(); timer = setInterval(tick, 1000); STEM.onLeave.push(() => clearInterval(timer)); }
} });

/* ---------- Dashboard: Challenges → Competitions, My entries, Organize ---------- */
add('competitions', async el => { el.innerHTML = D.head('Competitions', 'Quizzes and projects in every subject. Join alone or for your school.', '<a class="btn ghost sm" href="#competitions">Public page</a>') + '<div class="clist"></div>'; await listInto(el.querySelector('.clist')); });
add('entries', async el => {
  el.innerHTML = D.head('My entries', 'The competitions you joined.') + `<div class="ebox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.mine);
  el.querySelector('.ebox').innerHTML = list.length ? D.rows(list.map(c => D.row({ href: '#competition/' + c.id, icon: 'trophy', tone: hex(c.color), title: c.title, sub: `${c.subject || 'Any subject'} · ${when(c)}`, side: D.chip(STATE[c.mine][0], STATE[c.mine][1]) })))
    : D.empty('You have not joined a competition yet.', '<a class="btn" href="#my/challenges/competitions">Find one</a>');
});
// students and teachers keep the class challenges overview; everyone else starts with the competitions
const wrapOverview = () => { const base = P.challenges && P.challenges.overview; if (!base || base._c) return;
  const f = async (el, u, rest) => { if (!['student', 'teacher', 'admin', 'educator'].includes(u.role) || (u.role === 'admin' && !STEM.state.mySchool)) return P.challenges.competitions(el, u, rest);
    await base(el, u, rest); el.insertAdjacentHTML('afterbegin', `<a class="cbanner" href="#my/challenges/competitions">${ico('trophy')}<span><b>Competitions are open</b><small>Any subject, for yourself or your school</small></span>${ico('arrow')}</a>`); };
  f._c = true; P.challenges.overview = f; };
wrapOverview(); setTimeout(wrapOverview, 0);

const localDT = iso => { const d = iso ? new Date(iso) : new Date(); const p = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`; };
add('organize', async (el, u, rest = []) => {
  const sc = STEM.state.mySchool, canPublic = u.role === 'admin' || !!(sc && sc.admin);
  if (rest[0] && rest[1] === 'entries') return entriesPage(el, rest[0]);
  if (rest[0]) return editor(el, u, rest[0] === 'new' ? null : rest[0], canPublic);
  el.innerHTML = D.head('Organize', canPublic ? 'Host quizzes and projects for every school, or for your own.' : `Host competitions for ${E(sc ? sc.name : 'your school')}.`, '<a class="btn sm" href="#my/challenges/organize/new">' + ico('plus') + ' New competition</a>') + `<div class="obox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.organizer);
  el.querySelector('.obox').innerHTML = list.length ? D.rows(list.map(c => D.row({ href: '#my/challenges/organize/' + c.id, icon: KIND[c.kind][1], tone: hex(c.color), title: c.title,
    sub: `${c.status === 'draft' ? 'Draft' : when(c)} · ${c.entrants} joined · ${c.visibility === 'public' ? 'Everyone' : 'Only ' + (c.school_name || 'the school')}`, side: `<span class="row"><a class="btn ghost sm" href="#my/challenges/organize/${E(c.id)}/entries">Entries</a></span>` })))
    : D.empty('No competitions yet. Make the first one: a quiz takes five minutes.', '<a class="btn" href="#my/challenges/organize/new">New competition</a>');
});

const editor = async (el, u, id, canPublic) => {
  const sc = STEM.state.mySchool, C = STEM.COMPETE;
  let c = id ? await safe(() => store().getCompetition(id), null) : null;
  if (id && (!c || !c.organizer)) { el.innerHTML = D.head('Not found') + D.empty('This competition does not exist, or you do not organize it.', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  let qs = id ? await safe(() => store().competitionQuestions(id, true), []) : [];
  c = c || { title: '', subject: '', kind: 'quiz', summary: '', details: '', prize: '', color: '#e11d48', starts_at: new Date().toISOString(), ends_at: new Date(now() + 14 * 864e5).toISOString(), minutes: 20, visibility: canPublic ? 'public' : 'school', school_id: sc ? sc.id : null, for_schools: true, status: 'draft' };
  if (!qs.length) qs = [{ prompt: '', options: ['', ''], correct: 0, points: 1 }];
  const locked = id && c.entrants > 0;
  el.innerHTML = D.head(id ? 'Edit competition' : 'New competition', id ? `${c.entrants} joined so far` : 'Any subject, for everyone or for your school.', id ? `<a class="btn ghost sm" href="#competition/${E(id)}">Open its page</a><a class="btn ghost sm" href="#my/challenges/organize/${E(id)}/entries">Entries</a>` : '') + `
    <form class="panel stackform cedit"><div class="pbody">
      <div class="grid2"><label>Title<input name="title" required maxlength="120" value="${E(c.title)}" placeholder="e.g. Grade 10 maths cup"></label>
      <label>Subject<input name="subject" list="csubs" maxlength="60" value="${E(c.subject)}" placeholder="Any subject"><datalist id="csubs">${C.SUBJECTS.map(s => `<option value="${E(s)}">`).join('')}</datalist></label></div>
      <fieldset class="choice inline"><legend>Kind</legend>${[['quiz', 'Quiz', 'Multiple-choice questions, marked at once'], ['project', 'Project or hackathon', 'Entrants share a link; you judge']].map(([k, t2, s]) => `<label class="opt"><input type="radio" name="kind" value="${k}" ${c.kind === k ? 'checked' : ''} ${locked ? 'disabled' : ''}><span><b>${t2}</b><small>${s}</small></span></label>`).join('')}</fieldset>
      <label>Short description <small class="muted">(on the card)</small><input name="summary" maxlength="300" value="${E(c.summary)}"></label>
      <label>Rules and details<textarea name="details" rows="4" maxlength="5000">${E(c.details || '')}</textarea></label>
      <div class="grid2"><label>Starts<input name="starts_at" type="datetime-local" required value="${localDT(c.starts_at)}"></label><label>Ends<input name="ends_at" type="datetime-local" required value="${localDT(c.ends_at)}"></label>
      <label class="qonly">Time limit, minutes <small class="muted">(empty: none)</small><input name="minutes" type="number" min="1" max="600" value="${c.minutes || ''}"></label><label>Prize <small class="muted">(optional)</small><input name="prize" maxlength="200" value="${E(c.prize || '')}"></label>
      <label>Colour<input name="color" type="color" value="${hex(c.color)}"></label>
      <label>Who can take part<select name="visibility">${canPublic ? `<option value="public" ${c.visibility === 'public' ? 'selected' : ''}>Everyone with an account</option>` : ''}${sc ? `<option value="school" ${c.visibility === 'school' ? 'selected' : ''}>Only ${E(sc.name)}</option>` : ''}</select></label></div>
      <label class="chk"><input type="checkbox" name="for_schools" ${c.for_schools ? 'checked' : ''}> Students may compete for their school (school leaderboard)</label>
      <label>Status<select name="status">${[['draft', 'Draft: only organizers see it'], ['published', 'Published: open to join'], ['closed', 'Closed']].map(([k, t2]) => `<option value="${k}" ${c.status === k ? 'selected' : ''}>${t2}</option>`).join('')}</select></label>
      <section class="qedit qonly"><h3>Questions</h3>${locked ? '<p class="note">People have joined, so the questions can no longer change.</p>' : ''}<div class="qlist"></div>${locked ? '' : '<button type="button" class="btn ghost sm qadd">' + ico('plus') + ' Add a question</button>'}</section>
      <div class="row"><button class="btn y">Save</button>${id ? '<button type="button" class="btn ghost cdel">Delete</button>' : ''}</div><p class="formmsg" aria-live="polite"></p></div></form>`;
  const f = el.querySelector('.cedit'), list = f.querySelector('.qlist'), msg = f.querySelector('.formmsg');
  const read = () => [...list.querySelectorAll('.qblock')].map(b => ({ prompt: b.querySelector('.qp').value, points: b.querySelector('.qpt').value, options: [...b.querySelectorAll('.qo')].map(x => x.value), correct: +((b.querySelector('.qc:checked') || {}).value || 0) }));
  const drawQs = () => { list.innerHTML = qs.map((q, n) => `<div class="qblock"><div class="qbhead"><b>${n + 1}</b><input class="qp" maxlength="1000" placeholder="The question" value="${E(q.prompt)}" ${locked ? 'disabled' : ''}><label class="qptl">Points<input class="qpt" type="number" min="1" max="100" value="${q.points || 1}" ${locked ? 'disabled' : ''}></label>${locked ? '' : `<button type="button" class="iconbtn qdel" data-n="${n}" aria-label="Remove question ${n + 1}">${ico('trash')}</button>`}</div>
      ${q.options.map((o, k) => `<label class="qorow"><input type="radio" class="qc" name="qc${n}" value="${k}" ${q.correct === k ? 'checked' : ''} ${locked ? 'disabled' : ''} aria-label="Right answer"><input class="qo" maxlength="200" placeholder="Answer ${'ABCDEF'[k]}" value="${E(o)}" ${locked ? 'disabled' : ''}></label>`).join('')}
      ${!locked && q.options.length < 6 ? `<button type="button" class="linkbtn qoadd" data-n="${n}">+ Another answer</button>` : ''}<p class="note">Tick the right answer.</p></div>`).join('');
    list.querySelectorAll('.qdel').forEach(b => b.onclick = () => { qs = read(); qs.splice(+b.dataset.n, 1); if (!qs.length) qs.push({ prompt: '', options: ['', ''], correct: 0, points: 1 }); drawQs(); });
    list.querySelectorAll('.qoadd').forEach(b => b.onclick = () => { qs = read(); qs[+b.dataset.n].options.push(''); drawQs(); }); };
  drawQs();
  const qa = f.querySelector('.qadd'); if (qa) qa.onclick = () => { qs = read(); qs.push({ prompt: '', options: ['', '', '', ''], correct: 0, points: 1 }); drawQs(); list.lastElementChild.querySelector('.qp').focus(); };
  const kindNow = () => (f.querySelector('input[name=kind]:checked') || {}).value || c.kind;
  const sync = () => f.querySelectorAll('.qonly').forEach(x => { x.hidden = kindNow() !== 'quiz'; });
  f.querySelectorAll('input[name=kind]').forEach(r => r.onchange = sync); sync();
  f.onsubmit = async e => { e.preventDefault(); msg.textContent = 'Saving…';
    const v = n => f.elements[n].value, vis = v('visibility');
    const data = { id, title: v('title'), subject: v('subject'), kind: kindNow(), summary: v('summary'), details: v('details'), prize: v('prize'), color: v('color'), starts_at: new Date(v('starts_at')).toISOString(), ends_at: new Date(v('ends_at')).toISOString(),
      minutes: kindNow() === 'quiz' ? v('minutes') : null, visibility: vis, school_id: vis === 'school' ? (sc && sc.id) : (c.school_id || (u.role === 'admin' ? null : sc && sc.id)), for_schools: f.for_schools.checked, status: v('status') };
    try { if (data.kind === 'quiz' && !locked) C.questionsOk(read()); const nid = await store().saveCompetition(data, data.kind === 'quiz' && !locked ? read() : null); ui.toast('Saved'); location.hash = 'my/challenges/organize/' + nid; if (nid === id) STEM.route(); }
    catch (er) { msg.textContent = ui.err(er); } };
  const del = f.querySelector('.cdel'); if (del) del.onclick = async () => { if (!confirm('Delete this competition and every entry?')) return; try { await store().deleteCompetition(id); ui.toast('Deleted'); location.hash = 'my/challenges/organize'; } catch (er) { msg.textContent = ui.err(er); } };
};

const entriesPage = async (el, id) => {
  const c = await safe(() => store().getCompetition(id), null);
  if (!c || !c.organizer) { el.innerHTML = D.head('Not found') + D.empty('', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  el.innerHTML = D.head('Entries: ' + E(c.title), `${c.entrants} joined`, `<a class="btn ghost sm" href="#my/challenges/organize/${E(id)}">Edit</a><button class="btn ghost sm ecsv">Download CSV</button>`) + `<div class="ebox">${ui.loading}</div>`;
  const list = await safe(() => store().competitionEntries(id), []);
  el.querySelector('.ebox').innerHTML = list.length ? `<div class="panel"><div class="pbody"><table class="tbl"><thead><tr><th>Name</th><th>School</th><th>Status</th><th class="num">Score</th><th>${c.kind === 'project' ? 'Project and judging' : 'Handed in'}</th></tr></thead><tbody>${list.map(e => `<tr><td><b>${E(e.full_name || e.username)}</b><br><small class="muted">${E(e.username)}</small></td><td>${E(e.school_name || '—')}</td><td>${D.chip(STATE[e.status][0], STATE[e.status][1])}</td><td class="num">${e.score == null ? '—' : +e.score + (e.max_score ? ' / ' + +e.max_score : '')}</td>
    <td>${c.kind === 'project' && e.status !== 'joined' ? `${e.link ? `<a href="${E(e.link)}" target="_blank" rel="noopener">Open the project</a>` : ''}${e.note ? `<p class="small">${E(e.note)}</p>` : ''}<form class="jform" data-e="${E(e.id)}"><input name="score" type="number" min="0" max="100" required value="${e.score == null ? '' : +e.score}" placeholder="0–100" aria-label="Marks"><input name="fb" maxlength="1000" placeholder="Feedback" value="${E(e.feedback || '')}" aria-label="Feedback"><button class="btn sm">Save</button></form>` : e.submitted_at ? ui.fmtDate(e.submitted_at) : '—'}</td></tr>`).join('')}</tbody></table></div></div>` : D.empty('Nobody has joined yet. Share the competition\'s page.');
  el.querySelectorAll('.jform').forEach(f => f.onsubmit = async ev => { ev.preventDefault(); try { await store().judgeEntry(f.dataset.e, f.score.value, f.fb.value); ui.toast('Saved'); } catch (er) { ui.toast(ui.err(er)); } });
  el.querySelector('.ecsv').onclick = () => { const rows = [['Name', 'Username', 'School', 'Status', 'Score', 'Out of', 'Link', 'Handed in'], ...list.map(e => [e.full_name, e.username, e.school_name || '', e.status, e.score ?? '', e.max_score ?? '', e.link || '', e.submitted_at || ''])];
    const csv = rows.map(r => r.map(x => `"${String(x ?? '').replace(/"/g, '""')}"`).join(',')).join('\n'), a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([csv], { type: 'text/csv' })); a.download = 'competition-entries.csv'; a.click(); };
};
STEM.competitionCard = card; STEM.competitionPhase = phase;
})();
