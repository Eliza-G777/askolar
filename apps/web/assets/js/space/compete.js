/* Competitions: any subject, open to everyone with an account, alone or for their school.
   Public pages (#competitions, #competition/<id>) invite guests in; #competition/<id>/play is the quiz;
   Challenges → Competitions / My entries / Organize live in the dashboard. Marks come from the database. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const P = STEM.appPages = STEM.appPages || {}, add = (k, f) => { (P.challenges = P.challenges || {})[k] = f; };
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#e11d48';
const now = () => Date.now(), t = iso => new Date(iso).getTime();
// One rule for the website and the phone app (packages/contracts/rules.json). Publishing results also closes a competition.
STEM.competitionPhase = c => c.results_at || c.status === 'closed' || t(c.ends_at) <= now() ? 'past' : t(c.starts_at) > now() ? 'soon' : 'open';
const phase = STEM.competitionPhase;
const left = ms => { const m = Math.max(0, Math.round(ms / 60e3)); if (m < 60) return m + ' min'; const h = Math.round(m / 60); if (h < 48) return h + ' h'; return Math.round(h / 24) + ' days'; };
const when = c => ({ open: `Ends in ${left(t(c.ends_at) - now())}`, soon: `Starts in ${left(t(c.starts_at) - now())}`, past: `Finished ${ui.fmtDate(c.ends_at)}` }[phase(c)]);
const host = c => c.school_name ? `<a href="#s/${E(c.school_slug)}">${E(c.school_name)}</a>` : 'Supademy';
const KIND = { quiz: ['Quiz', 'edit'], lab: ['Lab', 'flask'], project: ['Project', 'cube'] };
const STATE = { joined: ['Joined', 'amber'], submitted: ['Handed in', 'green'], judged: ['Judged', 'green'] };

const card = c => `<a class="kcard ${phase(c)}" ${STEM.at.link('competition/' + c.id)} style="--cc:${hex(c.color)}">
  <span class="cctop"><span class="ccsub">${E(c.subject || 'Any subject')}</span><span class="cckind">${ico(KIND[c.kind][1])}${KIND[c.kind][0]}${c.team_max > 1 ? ' · Teams' : ''}</span></span>
  <b class="cctitle">${E(c.title)}</b><span class="ccsum">${E(c.summary || '')}</span>
  <span class="ccfoot"><span class="ccwhen">${ico('clock')}${E(when(c))}</span><span>${ico('users')}${c.entrants} joined</span>${c.mine ? D.chip(STATE[c.mine][0], STATE[c.mine][1]) : ''}${c.status === 'draft' ? D.chip('Draft', 'amber') : ''}</span></a>`;

// the list, with subject chips and Open / Coming / Finished tabs (used on the public page and in the dashboard)
const listInto = async (box, { only, tab: first } = {}) => {
  box.innerHTML = ui.loading;
  let all = await safe(() => store().listCompetitions(), []);
  all = all.filter(c => !c.previous_id || c.mine || c.organizer);   // later rounds are reached from the first one
  if (only) all = all.filter(only);
  const subs = [...new Set(all.map(c => c.subject).filter(Boolean))].sort();
  let tab = first || all.some(c => phase(c) === 'open') ? 'open' : all.some(c => phase(c) === 'soon') ? 'soon' : 'past', sub = '';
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
STEM.pages.push({ name: 'competitions', match: r => r === 'competitions' ? {} : r === 'competitions/soon' ? { tab: 'soon' } : r === 'competitions/past' ? { tab: 'past' } : null, title: () => 'Competitions', async render(el, p = {}) {
  const u = me();
  el.innerHTML = `<section class="chero"><div class="wrap"><p class="ckick">${ico('trophy')} Supademy competitions</p><h2>Compete. Learn. Represent your school.</h2>
    <p>Quizzes and hackathons in every subject, from maths and coding to history and art. Anyone with a free account can join, alone or for their school.</p>
    ${u ? '<div class="row"><a class="btn y" href="#my/challenges/entries">My entries</a></div>' : STEM.doorCtas('challenges') + STEM.doorCan('challenges')}
    <div class="cstats"></div></div></section>
    <div class="band"><div class="wrap"><div class="clist"></div>
    <div class="chow"><div>${ico('user')}<b>1. Join</b><p>Log in and press Join. Students of a school can compete for it.</p></div><div>${ico('edit')}<b>2. Take part</b><p>Answer the quiz before the time runs out, or hand in your project.</p></div><div>${ico('trophy')}<b>3. Rise</b><p>Climb the board for yourself and for your school.</p></div></div>
    <div class="chost">${ico('school')}<div><b>Run a competition for your school, or for every school</b><p>School admins and the Supademy team can host public competitions; teachers can host one for their own school.</p></div>${u && (u.role === 'admin' || (STEM.state.mySchool && ['teacher'].includes(u.role))) ? '<a class="btn sm" href="#my/challenges/organize/start">Start a competition</a>' : '<a class="btn ghost sm" href="#signup-school">Bring your school</a>'}</div>
    <div class="chost">${ico('wallet')}<div><b>Sponsor a competition</b><p>Shops, companies and parents pay for the prizes, and see what each birr was used for.</p></div><a class="btn ghost sm" href="#sponsor">Find one to support</a></div></div></div>`;
  const all = await listInto(el.querySelector('.clist'), { tab: p.tab });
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
  const ph = phase(c), sc = STEM.state.mySchool, teams = c.team_max > 1, [rounds, team] = await Promise.all([safe(() => store().competitionRounds(id), []), u && entry && teams ? safe(() => store().myTeam(id), null) : null]);
  const captain = !team || team.captain, school = c.for_schools && sc && u && u.role !== 'admin' ? `<label class="chk"><input type="checkbox" class="forschool" checked> Compete for <b>${E(sc.name)}</b></label>` : '';
  const action = () => {
    if (c.status === 'draft') return '<p class="note">This is a draft: only the organizers see it. Publish it in Organize.</p>';
    if (!u) return ph === 'past' ? '' : `<p><b>Log in or create a free account to join.</b></p><div class="row"><a class="btn y" href="#signup" data-next>Create a free account</a><a class="btn ghost" href="#login" data-next>Log in</a></div>`;
    if (!entry && ph !== 'past' && c.organizer) return '<p class="note">You run this competition, so you cannot compete in it.</p>';
    if (!entry && ph !== 'past' && c.previous_id) return '<p class="note">People reach this round from the round before.</p>';
    if (!entry && ph !== 'past' && teams) return `<div class="cteam2"><form class="stackform ctnew"><h3>Make a team</h3><label>Team name<input name="name" required minlength="2" maxlength="40"></label>${school}<button class="btn y">Make the team</button><p class="formmsg" aria-live="polite"></p></form>
      <form class="stackform ctjoin"><h3>Join a team</h3><label>Team code<input name="code" required maxlength="12" autocapitalize="characters" autocomplete="off" spellcheck="false"></label><button class="btn ghost">Join the team</button><p class="formmsg" aria-live="polite"></p></form></div><p class="note">Teams have up to ${+c.team_max} people. You can also take part on your own: make a team and do not share the code.</p>`;
    if (!entry) return ph === 'past' ? '<p class="note">This competition has finished.</p>' : `${school}<button class="btn y cjoin">${ico('plus')} Join the competition</button>`;
    if (entry.status !== 'joined') return `<div class="cdone">${ico('check')}<div><b>${entry.status === 'judged' || c.kind === 'quiz' ? `Your score: ${+entry.score} / ${+entry.max_score}` : 'Handed in. The organizers will judge it.'}</b>${entry.feedback ? `<p>${E(entry.feedback)}</p>` : ''}${entry.link ? `<p><a href="${E(entry.link)}" target="_blank" rel="noopener">Your project</a></p>` : ''}</div></div>`;
    if (ph === 'soon') return `<p class="note">You are in! It starts ${ui.fmtDate(c.starts_at)}. Come back then.</p>`;
    if (ph === 'past') return '<p class="note">This competition has finished.</p>';
    if (!captain && !(c.kind === 'quiz' && (entry.answers || {})._started || entry._started)) return '<p class="note">Your captain opens the questions and hands in for the team.</p>';
    if (!captain) return c.kind === 'quiz' ? `<a class="btn y" href="#competition/${E(c.id)}/play">See the questions</a><p class="note">Your captain hands in for the team.</p>` : '';
    return c.kind === 'quiz' ? `<a class="btn y" href="#competition/${E(c.id)}/play">${ico('arrow')} Start the quiz</a><p class="note">${c.questions} questions${c.minutes ? ` · ${c.minutes} minutes once you start` : ''}. ${team ? 'You hand in once, for the whole team. Nobody can join the team after you start.' : 'You can hand in once.'}</p>`
      : `<form class="stackform cproj"><label>Link to your project <small class="muted">(video, photos, document or code; starts with https://)</small><input name="link" type="url" required placeholder="https://"></label><label>Tell the judges about it<textarea name="note" rows="3" maxlength="2000"></textarea></label><button class="btn y">Hand in</button><p class="formmsg" aria-live="polite"></p></form>`;
  };
  el.innerHTML = `<section class="chero one" style="--cc:${hex(c.color)}"><div class="wrap"><p class="ckick"><a href="#competitions">${ico('trophy')} Competitions</a> · ${E(c.subject || 'Any subject')} · ${KIND[c.kind][0]}</p>
    <h2>${E(c.title)}</h2>${c.summary ? `<p>${E(c.summary)}</p>` : ''}<div class="cmeta"><span>${ico('clock')}${E(when(c))}</span><span>${ico('users')}${c.entrants} joined</span><span>${ico('flag')}Hosted by ${host(c)}</span>${c.prize ? `<span>${ico('award')}${E(c.prize)}</span>` : ''}</div>
    ${c.organizer ? `<a class="btn ghost sm" href="#my/challenges/organize/${E(c.id)}">${ico('gear')} Manage</a>` : ''}</div></section>
    <div class="band"><div class="wrap cone"><div class="cmain">${rounds.length > 1 ? `<ol class="crounds" aria-label="Rounds">${rounds.map(r => `<li class="${r.id === c.id ? 'on' : ''}"><a href="#competition/${E(r.id)}"${r.id === c.id ? ' aria-current="step"' : ''}><small>Round ${r.round}${r.round === rounds.length ? ' · last' : ''}</small><b>${E(r.title)}</b><small>${r.results_at ? 'Results are out' : when(r)}${r.mine ? ' · you are in' : ''}</small></a></li>`).join('')}</ol>` : ''}
      ${c.results_at ? `<div class="card cfinal">${ico('award')}<div><b>The results are out</b><p>${c.certs_at ? 'Certificates are with everyone who took part.' : rounds.length && rounds[rounds.length - 1].id !== c.id ? 'The best go on to the next round.' : 'These results are final.'}${c.certs_at && entry && entry.score != null ? ' <a href="#certificates">My certificates</a>' : ''}</p></div></div>` : ''}
      <div class="card cact">${action()}</div>
      ${team ? `<section class="card cteam"><h3>${E(team.name)}</h3>${team.school ? `<p class="note">Competes for ${E(team.school)}</p>` : ''}<ul class="plain">${team.members.map(m => `<li>${ico('user')} ${E(m.name)}${m.captain ? ' ' + D.chip('Captain') : ''}${m.me ? ' ' + D.chip('You', 'green') : ''}</li>`).join('')}</ul>${entry.status === 'joined' && ph !== 'past' && !c.previous_id ? `<p>Team code: <b class="tcode">${E(team.code)}</b> <button type="button" class="btn ghost sm tcopy">Copy</button></p><p class="note">Give it only to people you want in the team (up to ${+c.team_max}).</p>` : ''}</section>` : ''}
      ${entry && entry.status === 'joined' && !entry._started && !(entry.answers || {})._started && ph !== 'past' ? '<p><button type="button" class="linkbtn cleave">Leave the competition</button></p>' : ''}
      ${c.details ? `<section class="card"><h3>How it works</h3>${STEM.schoolText ? STEM.schoolText(c.details) : `<p>${E(c.details)}</p>`}</section>` : ''}
      <p class="note">${ui.fmtDate(c.starts_at)} to ${ui.fmtDate(c.ends_at)}${c.visibility === 'school' ? ` · only for ${E(c.school_name || 'one school')}` : ' · open to everyone with an account'}</p></div>
      <aside class="card cside"><h3>Leaderboard</h3>${boardHTML(rows, schools)}</aside></div></div>`;
  wireBoards(el);
  el.querySelectorAll('[data-next]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('dscNext', 'competition/' + c.id); } catch (e) {} });
  const j = el.querySelector('.cjoin'); if (j) j.onclick = async () => { j.disabled = true; try { const fs = el.querySelector('.forschool'); await store().joinCompetition(c.id, !!(fs && fs.checked)); ui.toast('You joined. Good luck!'); STEM.route(); } catch (e) { ui.toast(ui.err(e)); j.disabled = false; } };
  const form = (sel, go) => { const x = el.querySelector(sel); if (x) x.onsubmit = async e => { e.preventDefault(); const b = x.querySelector('.btn'); b.disabled = true; try { await go(x); STEM.route(); } catch (er) { x.querySelector('.formmsg').textContent = ui.err(er); b.disabled = false; } }; };
  form('.ctnew', async x => { const fs = x.querySelector('.forschool'); await store().createTeam(c.id, x.elements.name.value, !!(fs && fs.checked)); ui.toast('Your team is ready. Share its code.'); });
  form('.ctjoin', async x => { const to = await store().joinTeam(x.code.value); ui.toast('You are in the team!'); if (to !== c.id) STEM.at.hash = 'competition/' + to; });
  const cp = el.querySelector('.tcopy'); if (cp) cp.onclick = () => ui.copy(team.code);
  const lv = el.querySelector('.cleave'); if (lv) lv.onclick = async () => { if (!await ui.confirm('Leave this competition?', 'Leave', true)) return; try { await store().leaveCompetition(c.id); STEM.route(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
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
  const team = c.team_max > 1 ? await safe(() => store().myTeam(id), null) : null, captain = !team || team.captain;
  let started; try { started = await store().startCompetition(id); } catch (e) { el.innerHTML = ui.band(E(c.title), E(ui.err(e))) + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const qs = await safe(() => store().myQuestions ? store().myQuestions(id) : store().competitionQuestions(id), []);   // each entrant gets their own order
  if (!qs.length) { el.innerHTML = ui.band(E(c.title), 'The questions are not ready yet.') + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const kept = STEM.kept('quiz:' + id), ans = kept.get() || {};
  const end = c.minutes ? t(started) + c.minutes * 60e3 : null; let i = 0, timer = null, done = false;
  el.innerHTML = `<div class="band qband" style="--cc:${hex(c.color)}"><div class="wrap narrow"><div class="qtop"><b>${E(c.title)}</b><span class="qtime" aria-live="off"></span></div><div class="qprog"><i></i></div><div class="card qcard"></div><div class="qdots"></div></div></div>`;
  const card = el.querySelector('.qcard'), dots = el.querySelector('.qdots');
  const save = () => kept.set(ans);
  const finish = async (auto = false) => {
    if (done) return;
    if (!captain) { done = true; clearInterval(timer); card.innerHTML = `<p class="lead">Time is up. Your captain hands in for the team.</p>${back}`; return; }
    done = true; clearInterval(timer); card.innerHTML = `<p>${ui.loading}</p>`;
    try { const r = await store().submitCompetition(id, ans); kept.clear();
      const pct = r.max_score ? Math.round(100 * r.score / r.max_score) : 0;
      card.innerHTML = `<div class="qresult"><span class="qring" style="--p:${pct}"><b>${pct}%</b></span><h2>${pct >= 80 ? 'Brilliant!' : pct >= 50 ? 'Well done!' : 'Good try!'}</h2>
        <p class="lead">You scored <b>${+r.score} of ${+r.max_score}</b>${r.rank ? ` and you are <b>number ${r.rank}</b> on the board right now` : ''}.</p><div class="row">${back.replace('class="btn"', 'class="btn y"').replace('Back to the competition', 'See the leaderboard')}<a class="btn ghost" href="#competitions">More competitions</a></div></div>`;
      el.querySelector('.qdots').innerHTML = ''; el.querySelector('.qtime').textContent = '';
    } catch (e) { done = false; draw(); card.insertAdjacentHTML('beforeend', `<p class="formmsg" role="alert">${E(ui.err(e))}</p><p class="note">Your answers are kept on this device. Try again.</p>`); if (end && now() < end) timer = setInterval(tick, 500); }
  };
  const draw = () => {
    const q = qs[i];
    el.querySelector('.qprog i').style.width = (100 * Object.keys(ans).filter(k => qs.some(x => x.id === k)).length / qs.length) + '%';
    card.innerHTML = `<p class="qnum">Question ${i + 1} of ${qs.length}${q.points > 1 ? ` · ${q.points} points` : ''}</p><h3 class="qprompt">${E(q.prompt)}</h3>
      <div class="qopts" role="radiogroup">${q.options.map((o, k) => `<button type="button" role="radio" class="qopt${String(ans[q.id]) === String(k) ? ' on' : ''}" aria-checked="${String(ans[q.id]) === String(k)}" data-k="${k}"><span>${'ABCDEF'[k]}</span>${E(o)}</button>`).join('')}</div>
      <div class="row qnav"><button type="button" class="btn ghost qprev" ${i ? '' : 'disabled'}>Back</button>${i < qs.length - 1 ? '<button type="button" class="btn y qnext">Next</button>' : captain ? `<button type="button" class="btn y qsend">${team ? 'Hand in for the team' : 'Hand in'}</button>` : ''}</div>${captain ? '' : '<p class="note">Only your captain’s answers count. Use this page to work them out together.</p>'}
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
add('entries', async (el, u, rest = []) => {
  if (rest[0] === 'team') return teamPage(el);
  el.innerHTML = D.head('My entries', 'The competitions you joined.') + `<div class="ebox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.mine);
  el.querySelector('.ebox').innerHTML = list.length ? D.rows(list.map(c => D.row({ href: '#competition/' + c.id, icon: 'trophy', tone: hex(c.color), title: c.title, sub: `${c.subject || 'Any subject'} · ${when(c)}`, side: D.chip(STATE[c.mine][0], STATE[c.mine][1]) })))
    : D.empty('You have not joined a competition yet.', '<a class="btn" href="#my/challenges/competitions">Find one</a>');
});
// My team: the teams in the competitions you joined
const teamPage = async el => {
  el.innerHTML = D.head('My team', 'Your team in each competition that is played in teams.') + `<div class="ebox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.mine && c.team_max > 1);
  const teams = await Promise.all(list.map(async c => [c, await safe(() => store().myTeam(c.id), null)]));
  const have = teams.filter(([, t]) => t);
  el.querySelector('.ebox').innerHTML = have.length ? D.rows(have.map(([c, t]) => D.row({ href: '#competition/' + c.id, icon: 'users', tone: hex(c.color), title: t.name || 'Your team', sub: `${c.title}${t.members ? ' · ' + t.members.length + ' in the team' : ''}`, side: t.captain ? D.chip('Captain') : '' })))
    : D.empty('You are not in a team yet. Open a competition played in teams to make or join one.', '<a class="btn" href="#competitions">Open now</a>');
};
// students and teachers keep the class challenges overview; everyone else starts with the competitions
const wrapOverview = () => { const base = P.challenges && P.challenges.overview; if (!base || base._c) return;
  const f = async (el, u, rest) => { if (!['student', 'teacher', 'admin', 'educator'].includes(u.role) || (u.role === 'admin' && !STEM.state.mySchool)) return P.challenges.competitions(el, u, rest);
    await base(el, u, rest); el.insertAdjacentHTML('afterbegin', `<a class="cbanner" href="#my/challenges/competitions">${ico('trophy')}<span><b>Competitions are open</b><small>Any subject, for yourself or your school</small></span>${ico('arrow')}</a>`); };
  f._c = true; P.challenges.overview = f; };
wrapOverview(); setTimeout(wrapOverview, 0);

const localDT = iso => { const d = iso ? new Date(iso) : new Date(); const p = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`; };
// Judging: entries waiting for marks. Publish results: rounds that are over.
const judgePage = async (el, mode) => {
  const judging = mode === 'judging';
  el.innerHTML = D.head(judging ? 'Judging' : 'Publish results', judging ? 'Open the entries and mark them.' : 'Close a round, tell everyone and show the winners.') + `<div class="obox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.organizer && !c.results_at && c.status !== 'draft' && (judging ? c.entrants > 0 : phase(c) === 'past'));
  el.querySelector('.obox').innerHTML = list.length ? D.rows(list.map(c => D.row({ href: '#my/challenges/organize/' + c.id + '/entries', icon: KIND[c.kind][1], tone: hex(c.color), title: c.title, sub: `${when(c)} · ${c.entrants} joined`, side: D.chip(judging ? 'Mark entries' : 'Publish', 'amber') })))
    : D.empty(judging ? 'No entries are waiting for you.' : 'No round is waiting for its results.', '<a class="btn ghost" href="#my/challenges/organize">All my competitions</a>');
};
add('organize', async (el, u, rest = []) => {
  const sc = STEM.state.mySchool, canPublic = u.role === 'admin' || !!(sc && sc.admin);
  if (rest[0] && rest[1] === 'entries') return entriesPage(el, rest[0]);
  if (rest[0] === 'judging' || rest[0] === 'results') return judgePage(el, rest[0]);
  if (rest[0] === 'new' && rest[1]) return editor(el, u, null, canPublic, rest[1]);   // the next round of that competition
  if (rest[0]) return editor(el, u, rest[0] === 'new' ? null : rest[0], canPublic);
  el.innerHTML = D.head('Organize', canPublic ? 'Host quizzes and projects for every school, or for your own.' : `Host competitions for ${E(sc ? sc.name : 'your school')}.`, '<a class="btn sm" href="#my/challenges/organize/start">' + ico('plus') + ' Start a competition</a>') + `<div class="obox">${ui.loading}</div>`;
  const list = (await safe(() => store().listCompetitions(), [])).filter(c => c.organizer);
  el.querySelector('.obox').innerHTML = list.length ? D.rows(list.map(c => D.row({ href: '#my/challenges/organize/' + c.id, icon: KIND[c.kind][1], tone: hex(c.color), title: c.title,
    sub: `${c.status === 'draft' ? 'Draft' : when(c)} · ${c.entrants} joined · ${c.visibility === 'public' ? 'Everyone' : 'Only ' + (c.school_name || 'the school')}${c.previous_id ? ' · later round' : ''}${c.results_at ? ' · results are out' : ''}`, side: `<span class="row"><a class="btn ghost sm" href="#my/challenges/organize/${E(c.id)}/entries">Entries</a></span>` })))
    : D.empty('No competitions yet. Make the first one: a quiz takes five minutes.', '<a class="btn" href="#my/challenges/organize/start">Start a competition</a> <a class="btn ghost" href="#my/challenges/organize/new">Blank page</a>');
});

const editor = async (el, u, id, canPublic, prevId = null) => {
  const sc = STEM.state.mySchool, C = STEM.COMPETE;
  let c = id ? await safe(() => store().getCompetition(id), null) : null;
  if (id && (!c || !c.organizer)) { el.innerHTML = D.head('Not found') + D.empty('This competition does not exist, or you do not organize it.', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  const prev = prevId || (c && c.previous_id) ? await safe(() => store().getCompetition(prevId || c.previous_id), null) : null;
  if (prevId && (!prev || !prev.organizer)) return editor(el, u, prevId, canPublic);
  if (prevId) { const a = Math.max(now(), prev.results_at ? 0 : t(prev.ends_at)); c = { ...prev, id: null, title: (prev.title + ': next round').slice(0, 120), previous_id: prev.id, starts_at: new Date(a + 864e5).toISOString(), ends_at: new Date(a + 8 * 864e5).toISOString(), status: 'draft', results_at: null, certs_at: null, entrants: 0 }; }
  let qs = id ? await safe(() => store().competitionQuestions(id, true), []) : [];
  const labKey = id && store().getLabKey ? await safe(() => store().getLabKey(id), null) : null;
  c = c || { title: '', subject: '', kind: 'quiz', summary: '', details: '', prize: '', color: '#e11d48', starts_at: new Date().toISOString(), ends_at: new Date(now() + 14 * 864e5).toISOString(), minutes: 20, visibility: canPublic ? 'public' : 'school', school_id: sc ? sc.id : null, for_schools: true, team_max: 1, status: 'draft' };
  if (!qs.length) qs = [{ prompt: '', options: ['', ''], correct: 0, points: 1 }];
  const locked = id && c.entrants > 0;
  el.innerHTML = D.head(id ? 'Edit competition' : prev ? 'Next round' : 'New competition', prev ? `After “${E(prev.title)}”. The same people and teams; points start again.` : id ? `${c.entrants} joined so far` : 'Any subject, for everyone or for your school.', id ? `<a class="btn ghost sm" href="#competition/${E(id)}">Public page</a>` : '') + `
    <form class="panel stackform cedit"><div class="pbody">
      <div class="grid2"><label>Title<input name="title" required maxlength="120" value="${E(c.title)}" placeholder="e.g. Grade 10 maths cup"></label>
      <label>Subject<input name="subject" list="csubs" maxlength="60" value="${E(c.subject)}" placeholder="Any subject"><datalist id="csubs">${C.SUBJECTS.map(s => `<option value="${E(s)}">`).join('')}</datalist></label></div>
      <fieldset class="choice inline"><legend>Kind</legend>${[['quiz', 'Quiz', 'Multiple-choice questions, marked at once'], ['lab', 'Lab challenge', 'Entrants reach a target result in a Supademy lab'], ['project', 'Project or hackathon', 'Entrants share a link; judges mark it with a rubric']].map(([k, t2, s]) => `<label class="opt"><input type="radio" name="kind" value="${k}" ${c.kind === k ? 'checked' : ''} ${locked ? 'disabled' : ''}><span><b>${t2}</b><small>${s}</small></span></label>`).join('')}</fieldset>
      <label>Short description <small class="muted">(on the card)</small><input name="summary" maxlength="300" value="${E(c.summary)}"></label>
      <label>Rules and details<textarea name="details" rows="4" maxlength="5000">${E(c.details || '')}</textarea></label>
      <div class="grid2"><label>Starts<input name="starts_at" type="datetime-local" required value="${localDT(c.starts_at)}"></label><label>Ends<input name="ends_at" type="datetime-local" required value="${localDT(c.ends_at)}"></label>
      <label class="tonly">Time limit, minutes <small class="muted">(empty: none)</small><input name="minutes" type="number" min="1" max="600" value="${c.minutes || ''}"></label><label>Prize <small class="muted">(optional)</small><input name="prize" maxlength="200" value="${E(c.prize || '')}"></label>
      <label>Colour<input name="color" type="color" value="${hex(c.color)}"></label>
      <label>People in a team <small class="muted">(1: everyone competes alone)</small><input name="team_max" type="number" min="1" max="10" value="${+c.team_max || 1}" ${locked || prev ? 'disabled' : ''}></label>
      <label>Who can take part<select name="visibility" ${prev ? 'disabled' : ''}>${canPublic ? `<option value="public" ${c.visibility === 'public' ? 'selected' : ''}>Everyone with an account</option>` : ''}${sc ? `<option value="school" ${c.visibility === 'school' ? 'selected' : ''}>Only ${E(sc.name)}</option>` : ''}</select></label></div>
      <div class="grid2"><label>Banner picture <small class="muted">(a link starting with https://, optional)</small><input name="banner_url" maxlength="300" value="${E(c.banner_url || '')}" placeholder="https://"></label>
      <label>Who can enter <small class="muted">(in words, shown on the page)</small><input name="eligibility" maxlength="200" value="${E(c.eligibility || '')}" placeholder="e.g. Grade 9 to 12, in any school"></label>
      <label>Smallest team <small class="muted">(teams only)</small><input name="team_min" type="number" min="1" max="10" value="${+c.team_min || 1}" ${locked || prev ? 'disabled' : ''}></label></div>
      <section class="lonly alabset"><h3>Lab challenge</h3><div class="grid2"><label>The lab<select name="lab_id"><option value="">Choose a lab…</option>${(STEM.state.labs || []).filter(l => l.published !== false).map(l => `<option value="${E(l.id)}" ${l.id === STEM.labNow(c.lab_id) ? 'selected' : ''}>${E(l.title || l.id)}</option>`).join('')}</select></label>
        <label>Number of tries<input name="lab_tries" type="number" min="1" max="10" value="${+c.lab_tries || 3}"></label>
        <label>Unit <small class="muted">(e.g. s, m, N)</small><input name="lab_unit" maxlength="20" value="${E(c.lab_unit || '')}"></label>
        <label>Target number<input name="lab_target" type="number" step="any" value="${labKey ? +labKey.target : ''}"></label>
        <label>Tolerance, plus or minus<input name="lab_tol" type="number" step="any" min="0" value="${labKey ? +labKey.tolerance : ''}"></label></div>
        <label>What entrants must do<textarea name="lab_goal" rows="2" maxlength="600">${E(c.lab_goal || '')}</textarea></label><p class="note">Only the organizers see the target. Supademy checks each number; the score is 100 inside the tolerance and falls to 0 four tolerances away.</p></section>
      <label class="chk"><input type="checkbox" name="for_schools" ${c.for_schools ? 'checked' : ''}> Students may compete for their school or club (their leaderboards)</label>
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
  const sync = () => { f.querySelectorAll('.qonly').forEach(x => { x.hidden = kindNow() !== 'quiz'; }); f.querySelectorAll('.lonly').forEach(x => { x.hidden = kindNow() !== 'lab'; }); f.querySelectorAll('.tonly').forEach(x => { x.hidden = kindNow() === 'project'; }); };
  f.querySelectorAll('input[name=kind]').forEach(r => r.onchange = sync); sync();
  f.onsubmit = async e => { e.preventDefault(); msg.textContent = 'Saving…';
    const v = n => f.elements[n].value, vis = v('visibility');
    const data = { id, title: v('title'), subject: v('subject'), kind: kindNow(), summary: v('summary'), details: v('details'), prize: v('prize'), color: v('color'), starts_at: new Date(v('starts_at')).toISOString(), ends_at: new Date(v('ends_at')).toISOString(),
      minutes: kindNow() !== 'project' ? v('minutes') : null, banner_url: v('banner_url'), eligibility: v('eligibility'), team_min: v('team_min'), lab_id: kindNow() === 'lab' ? v('lab_id') : '', lab_goal: kindNow() === 'lab' ? v('lab_goal') : '', lab_unit: v('lab_unit'), lab_tries: v('lab_tries'), visibility: vis, school_id: vis === 'school' ? (sc && sc.id) : (c.school_id || (u.role === 'admin' ? null : sc && sc.id)), for_schools: f.for_schools.checked, team_max: v('team_max'), previous_id: c.previous_id || null, status: v('status') };
    if (prev) Object.assign(data, { visibility: prev.visibility, school_id: prev.school_id });
    try { if (data.kind === 'quiz' && !locked) C.questionsOk(read());
      if (data.kind === 'lab') { if (!data.lab_id) throw new Error('Choose the lab'); if (v('lab_target') === '' || !(+v('lab_tol') > 0)) throw new Error('Type the target number and a tolerance above zero'); }
      if (store().arenaReady) await store().arenaReady();
      const nid = await store().saveCompetition(data, data.kind === 'quiz' && !locked ? read() : null);
      if (data.kind === 'lab') await store().saveLabKey(nid, v('lab_target'), v('lab_tol'));
      ui.toast('Saved'); STEM.at.hash = 'my/challenges/organize/' + nid; if (nid === id) STEM.route(); }
    catch (er) { msg.textContent = ui.err(er); } };
  const del = f.querySelector('.cdel'); if (del) del.onclick = async () => { if (!await ui.confirm('Delete this competition, its later rounds and every entry? Certificates already given stay valid.', 'Delete', true)) return; try { await store().deleteCompetition(id); ui.toast('Deleted'); STEM.at.hash = 'my/challenges/organize'; } catch (er) { msg.textContent = ui.err(er); } };
};

const entriesPage = async (el, id) => {
  const c = await safe(() => store().getCompetition(id), null);
  if (!c || !c.organizer) { el.innerHTML = D.head('Not found') + D.empty('', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  el.innerHTML = D.head('Entries: ' + E(c.title), `${c.entrants} joined`, `<button class="btn ghost sm ecsv">Download CSV</button>`) + `<div class="ebox">${ui.loading}</div>`;
  const all = await safe(() => store().competitionEntries(id), []), rounds = await safe(() => store().competitionRounds(id), []);
  // a team is one row: its members share one result
  const list = []; all.forEach(e => { const t0 = e.team_id && list.find(x => x.team_id === e.team_id); if (t0) t0.people.push(e.full_name || e.username); else list.push({ ...e, people: [e.full_name || e.username] }); });
  const at = rounds.findIndex(r => r.id === c.id), next = rounds[at + 1], waiting = list.filter(e => e.status === 'submitted' && e.score == null).length, scored = list.filter(e => e.score != null).length;
  const crit = c.kind === 'project' && store().listCriteria ? await safe(() => store().listCriteria(id), []) : [], rubric = crit.length > 0;
  const step = (n, title, text, act, done) => `<li class="${done ? 'done' : ''}"><span class="snum" aria-hidden="true">${done ? '✓' : n}</span><div><b>${title}</b><p>${text}</p>${act}</div></li>`;
  const ph = phase(c), over = ph === 'past', isLast = !next, many = c.team_max > 1 ? 'teams' : 'people';
  const open = c.status === 'published' && ph !== 'past';
  const ROUTE = { self: 'to the winner', school: 'through the school', parent: 'to a linked parent', hold: 'held: no school or parent is linked yet' };
  const awards = c.certs_at && store().awardsFor ? await safe(() => store().awardsFor(id), []) : [];
  el.querySelector('.ebox').insertAdjacentHTML('beforebegin', D.panel('Run the round', `<ol class="csteps">
    ${step(1, c.status === 'draft' ? 'Open the round' : over ? 'The round has ended' : 'The round is open', c.status === 'draft' ? 'It is a draft: only organizers see it. Opening it shows it on the public page.' : ph === 'soon' ? `It opens on ${ui.fmtDate(c.starts_at)}.` : open ? `People can take part until ${ui.fmtDate(c.ends_at)}.` : 'It has ended.', c.status === 'draft' && store().openRound ? '<button type="button" class="btn y sm copen">Open the round</button>' : open && store().closeRound ? '<button type="button" class="btn ghost sm cclose">Close it now</button>' : '', c.status !== 'draft')}
    ${step(2, 'Collect and judge', c.kind === 'project' ? (waiting ? `${waiting} still to judge.` : scored ? 'Everything handed in is judged.' : 'Projects to judge appear below.') : 'Marks come from the database as people hand in.', c.kind === 'project' && rubric ? `<a class="btn ghost sm" href="#my/challenges/organize/${E(id)}/judge">Judge with the rubric</a>` : '', over && !waiting && c.kind !== 'project' || (c.kind === 'project' && over && !waiting))}
    ${step(3, isLast ? 'Publish results and certificates' : 'Publish the results', c.results_at ? `Published ${ui.fmtDate(c.results_at)}. The marks can no longer change.${c.certs_at ? ' Certificates and prizes were given ' + ui.fmtDate(c.certs_at) + '.' : ''}` : over ? (isLast ? 'One step: it closes the round, freezes the marks, tells everyone, gives every entrant a certificate with a public check code, and lists the prizes.' : 'It closes the round, freezes the marks and tells everyone.') : 'You can do this when the round has ended. Use “Close it now” to end it early.', !c.results_at && over ? `<button type="button" class="btn y sm cpublish" ${waiting ? 'disabled' : ''}>${isLast ? 'Publish results and certificates' : 'Publish the results'}</button>` : '', !!c.results_at)}
    ${next ? step(4, 'Send the best to the next round', `Next: ${E(next.title)}. By rank, or tick the ones you choose in the table.`, c.results_at && !next.results_at ? `<form class="row cadv"><label>The best <input name="top" type="number" min="1" max="500" value="${Math.max(1, Math.ceil(scored / 2))}" required> ${many}</label><button class="btn y sm">Send them on</button></form><p class="note">Equal scores at the edge all go on. Or tick ${many} below and <button type="button" class="linkbtn cpick">send the ticked ones</button>. You can do it again to send more.</p>` : '', !!next.results_at)
      : step(4, c.certs_at ? 'Certificates and prizes' : 'Add a round', c.certs_at ? `Given ${ui.fmtDate(c.certs_at)}. Each certificate has a code anyone can check.` : 'You can add another round after this one until certificates are given.', !c.certs_at ? `<div class="row">${c.results_at ? '<button type="button" class="btn ghost sm ccert">Give the certificates only</button>' : ''}<a class="btn ghost sm" href="#my/challenges/organize/new/${E(id)}">Add a round</a></div>` : '', !!c.certs_at)}</ol>`) +
    (awards.length ? D.panel('Prizes', `<ul class="aaward">${awards.map(a => `<li><span class="pmedal" aria-hidden="true">${a.place <= 3 ? ['🥇', '🥈', '🥉'][a.place - 1] : a.place}</span><div><b>${E(a.prize)}</b><small>${E(a.team ? a.team + ' · ' : '')}${E(a.winner)}${a.school_name ? ' · ' + E(a.school_name) : ''} · ${E(ROUTE[a.route] || a.route)}</small></div>${a.status === 'handed_over' ? D.chip('Handed over', 'green') : `<button type="button" class="btn ghost sm chand" data-a="${E(a.id)}">Mark as handed over</button>`}</li>`).join('')}</ul><p class="note">Students under 18 get their prize through their school or a linked parent, never directly.</p>`) : ''));
  const unit = e => e.team_id || e.id;
  el.querySelector('.ebox').innerHTML = list.length ? `<div class="panel"><div class="pbody"><table class="tbl"><thead><tr><th><span class="vh">Send on</span></th><th>Name</th><th>School or club</th><th>Status</th><th class="num">Score</th><th>${c.kind === 'project' ? 'Project and judging' : 'Handed in'}</th></tr></thead><tbody>${list.map(e => `<tr><td><input type="checkbox" class="cpk" value="${E(unit(e))}" aria-label="Send ${E(e.team_id ? e.team : e.full_name || e.username)} to the next round" ${next && c.results_at && !next.results_at ? '' : 'disabled'}></td><td><b>${E(e.team_id ? e.team : e.full_name || e.username)}</b><br><small class="muted">${E(e.team_id ? e.people.join(', ') : e.username)}</small></td><td>${E([e.school_name, e.club_name].filter(Boolean).join(' · ') || '—')}</td><td>${D.chip(STATE[e.status][0], STATE[e.status][1])}</td><td class="num">${e.score == null ? '—' : +e.score + (e.max_score ? ' / ' + +e.max_score : '')}</td>
    <td>${c.kind === 'project' && e.status !== 'joined' ? `${e.link ? `<a href="${E(e.link)}" target="_blank" rel="noopener noreferrer">Open the project</a>` : ''}${e.note ? `<p class="small">${E(e.note)}</p>` : ''}${c.results_at ? e.feedback ? `<p class="small">“${E(e.feedback)}”</p>` : '' : rubric ? '<p class="small">Judged with the rubric</p>' : `<form class="jform" data-e="${E(e.id)}"><input name="score" type="number" min="0" max="100" required value="${e.score == null ? '' : +e.score}" placeholder="0–100" aria-label="Marks"><input name="fb" maxlength="1000" placeholder="Feedback" value="${E(e.feedback || '')}" aria-label="Feedback"><button class="btn sm">Save</button></form>`}` : e.submitted_at ? ui.fmtDate(e.submitted_at) : '—'}</td></tr>`).join('')}</tbody></table></div></div>` : D.empty('Nobody has joined yet. Share the competition\'s page.');
  el.querySelectorAll('.jform').forEach(f => f.onsubmit = async ev => { ev.preventDefault(); try { await store().judgeEntry(f.dataset.e, f.score.value, f.fb.value); ui.toast('Saved'); f.closest('tr').querySelector('.num').textContent = +f.score.value + ' / 100'; } catch (er) { ui.toast(ui.err(er)); } });
  const act = (sel, ask, yes, go) => { const b = el.querySelector(sel); if (b) b.onclick = async () => { if (!await ui.confirm(ask, yes)) return; b.disabled = true; try { ui.toast(await go()); entriesPage(el, id); } catch (er) { ui.toast(ui.err(er), 'bad'); b.disabled = false; } }; };
  act('.copen', 'Open this round? It will show on the public page.', 'Open it', async () => { await store().openRound(id); return 'The round is open'; });
  act('.cclose', 'Close the round now? Nobody can take part after this.', 'Close it', async () => { await store().closeRound(id); return 'The round is closed'; });
  act('.cpublish', isLast ? 'Publish the results and give the certificates? The marks can no longer change after this.' : 'Publish the results? The marks can no longer change after this.', 'Publish', async () => { const r = store().publishCompetition ? await store().publishCompetition(id) : (await store().finishCompetition(id), {}); return r && r.last_round ? `The results are out. ${+r.certificates} certificates given.` : 'The results are out'; });
  act('.ccert', 'Give the certificates? After this, no round can be added.', 'Give them', async () => `${await store().issueCompetitionCertificates(id)} certificates given`);
  el.querySelectorAll('.chand').forEach(b => b.onclick = async () => { b.disabled = true; try { await store().markAward(b.dataset.a, true); ui.toast('Marked as handed over'); entriesPage(el, id); } catch (er) { ui.toast(ui.err(er), 'bad'); b.disabled = false; } });
  const av = el.querySelector('.cadv'); if (av) av.onsubmit = async e => { e.preventDefault(); try { ui.toast(`${await store().advanceCompetition(id, av.top.value)} sent to the next round`); entriesPage(el, id); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  const pk = el.querySelector('.cpick'); if (pk) pk.onclick = async () => { const ids = [...el.querySelectorAll('.cpk:checked')].map(x => x.value); if (!ids.length) { ui.toast('Tick who goes on first', 'bad'); return; }
    try { ui.toast(`${await store().advancePick(id, ids)} sent to the next round`); entriesPage(el, id); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  el.querySelector('.ecsv').onclick = async () => { const res = c.results_at && store().resultsFor ? await safe(() => store().resultsFor(id), null) : null;
    const rows = res ? [['Place', 'Name', 'Username', 'Team', 'School', 'Club', 'Status', 'Score', 'Out of', 'Prize', 'Prize goes', 'Prize status'], ...res.map(e => [e.place ?? '', e.full_name, e.username, e.team || '', e.school_name || '', e.club_name || '', e.status, e.score ?? '', e.max_score ?? '', e.prize || '', e.prize_route || '', e.prize_status || ''])]
      : [['Name', 'Username', 'Team', 'School', 'Status', 'Score', 'Out of', 'Link', 'Handed in'], ...all.map(e => [e.full_name, e.username, e.team || '', e.school_name || '', e.status, e.score ?? '', e.max_score ?? '', e.link || '', e.submitted_at || ''])];
    // a cell that starts with = + - @ would be run as a formula by a spreadsheet: a quote in front stops that
    const cell = x => { let v = String(x ?? ''); if (/^[=+\-@\t\r]/.test(v)) v = "'" + v; return `"${v.replace(/"/g, '""')}"`; };
    const csv = rows.map(r => r.map(cell).join(',')).join('\n'), a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([csv], { type: 'text/csv' })); a.download = 'competition-results.csv'; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); };
};
STEM.competitionCard = card; STEM.competitionPhase = phase; STEM.competitionWhen = when;
})();
