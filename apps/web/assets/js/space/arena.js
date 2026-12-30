/* Supademy 3.2, stage 2: the Competition Arena, the pages everyone sees.
   #competition/<id>           the public page: banner, countdown, prizes, sponsors, rules, rounds, live boards, winners, share and poster
   #competition/<id>/enter     the same page, at the entry form (where "Continue with Google" and "Create an account" bring people back to)
   #competition/<id>/lab       the lab challenge: open the lab, type the number you got
   #poster/competition/<id>    a printable poster with a QR code
   The data comes from store.competitionPublic (public fields only). Marks, ranks and who may enter are decided by the database. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user;
const t = iso => new Date(iso).getTime();
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#4338ca';
const okImg = u => /^https:\/\/[^\s"'<>]+$/i.test(u || '') || /^\/assets\/[A-Za-z0-9_\-./]+$/.test(u || '');
const okLink = u => /^https:\/\/[^\s"'<>]+$/i.test(u || '');
const rel = u => u && u.startsWith('/') ? u.slice(1) : u;       // "/assets/…" works on a site that lives in a folder too
let skew = 0;                                                    // the database clock minus this phone's clock
const now = () => Date.now() + skew;
const dt = iso => iso ? STEM.fmt.dateTime(iso) : '';
const KIND = { quiz: ['Quiz', 'edit'], lab: ['Lab challenge', 'flask'], project: ['Project or hackathon', 'cube'] };
const MEDAL = ['🥇', '🥈', '🥉'];
const phase = STEM.competitionPhase;
const base = () => location.href.split('#')[0].split('?')[0].replace(/[^/]*$/, '');
STEM.competitionUrl = id => `${base()}#competition/${id}`;

/* ---------- Coming back after sign-up: the entry form ---------- */
const ENTER = 'askolarEnter';
STEM.enterAfter = {
  set(id) { try { sessionStorage.setItem(ENTER, JSON.stringify({ id, at: Date.now() })); } catch (e) {} },
  get() { try { const o = JSON.parse(sessionStorage.getItem(ENTER) || 'null'); return o && /^[0-9a-z-]{8,40}$/.test(o.id) && Date.now() - o.at < 2 * 36e5 ? o.id : null; } catch (e) { return null; } },
  clear() { try { sessionStorage.removeItem(ENTER); } catch (e) {} }
};
// used by the sign-in and sign-up steps: where to go instead of the home page. Nothing for an account that is still being set up.
STEM.enterNow = u => { const id = STEM.enterAfter.get(); if (!id || !u || !u.role || u.role === 'pending' || u.request) return ''; STEM.enterAfter.clear(); return 'competition/' + id + '/enter'; };

/* ---------- Small pieces ---------- */
const countdown = (c, p) => {
  if (p === 'past') return `<p class="acount over">${ico('flag')} ${c.results_at ? 'Finished. The results are out.' : 'Finished ' + E(dt(c.ends_at))}</p>`;
  const to = p === 'soon' ? c.starts_at : c.ends_at;
  return `<div class="acount" data-to="${E(to)}" role="timer" aria-label="${p === 'soon' ? 'Time until it starts' : 'Time left'}"><span class="alabel">${p === 'soon' ? 'Starts in' : 'Ends in'}</span>${['d', 'h', 'm', 's'].map(k => `<span class="abox"><b data-k="${k}">0</b><small>${{ d: 'days', h: 'hours', m: 'min', s: 'sec' }[k]}</small></span>`).join('')}</div>`;
};
const tickCounts = (el, onZero) => {
  const draw = () => el.querySelectorAll('.acount[data-to]').forEach(b => { let ms = Math.max(0, t(b.dataset.to) - now());
    const v = { d: Math.floor(ms / 864e5), h: Math.floor(ms / 36e5) % 24, m: Math.floor(ms / 6e4) % 60, s: Math.floor(ms / 1e3) % 60 };
    Object.entries(v).forEach(([k, n]) => { const x = b.querySelector(`[data-k=${k}]`); if (x) x.textContent = String(n); });
    if (ms === 0 && !b.dataset.done) { b.dataset.done = '1'; onZero(); } });
  draw(); const h = setInterval(draw, 1000); STEM.onLeave.push(() => clearInterval(h));
};
const nameLine = r => `<span class="bname"><b>${E(r.name)}${r.is_me ? ' (you)' : ''}</b>${[r.school, r.club].filter(Boolean).map(E).join(' · ') ? `<small>${[r.school, r.club].filter(Boolean).map(E).join(' · ')}</small>` : r.entrants != null ? `<small>${r.entrants} competing</small>` : ''}</span>`;
const rankCell = n => `<span class="brank">${n <= 3 ? MEDAL[n - 1] : n}</span>`;
const board = (rows, kind) => rows && rows.length ? `<ol class="kboard">${rows.map(r => `<li class="${r.is_me ? 'me' : ''}">${rankCell(r.rank)}${kind === 'club' || kind === 'school' ? `<span class="bname"><b>${r.slug ? `<a href="#${kind === 'school' ? 's' : 'community'}/${E(r.slug)}">${E(r.name)}</a>` : E(r.name)}</b><small>${r.entrants} competing</small></span><span class="bscore">${+r.points}</span>` : `${nameLine(r)}<span class="bscore">${+r.score}${r.max_score ? `<small>/${+r.max_score}</small>` : ''}</span>`}</li>`).join('')}</ol>` : `<p class="empty">${kind === 'person' ? 'No scores yet. Be the first!' : kind === 'team' ? 'No team has scored yet.' : kind === 'club' ? 'No club has scored yet. Compete for yours!' : 'No school has scored yet. Compete for yours!'}</p>`;
const BOARDS = [['people', 'People', 'person'], ['teams', 'Teams', 'team'], ['clubs', 'Clubs', 'club'], ['schools', 'Schools', 'school']];
const boardsHTML = (b, teamsToo) => { const tabs = BOARDS.filter(([k]) => k !== 'teams' || teamsToo || (b.teams || []).length);
  return `<div class="cboards"><div class="ctabs small" role="tablist" aria-label="Leaderboards">${tabs.map(([k, n], i) => `<button type="button" role="tab" data-b="${k}" aria-selected="${i === 0}">${n}</button>`).join('')}</div>
    ${tabs.map(([k, , kind], i) => `<div class="cb" data-b="${k}" ${i ? 'hidden' : ''}>${board(b[k], kind)}</div>`).join('')}
    <p class="note">${tabs.some(x => x[0] === 'schools') ? 'A school or club earns the points of its five best entries.' : ''} Names are first name and initial.</p></div>`; };
const wireBoards = el => el.querySelectorAll('button[data-b]').forEach(b => b.onclick = () => { el.querySelectorAll('button[data-b]').forEach(x => x.setAttribute('aria-selected', String(x === b))); el.querySelectorAll('.cb').forEach(x => { x.hidden = x.dataset.b !== b.dataset.b; }); });
const prizesHTML = c => c.prizes && c.prizes.length ? `<ol class="aprizes">${c.prizes.map(p => `<li><span class="pmedal" aria-hidden="true">${p.place <= 3 ? MEDAL[p.place - 1] : p.place}</span><div><b>${E(p.title)}</b>${p.details ? `<small>${E(p.details)}</small>` : ''}<span class="vh">Place ${+p.place}</span></div></li>`).join('')}</ol>` : c.prize ? `<p>${ico('award')} ${E(c.prize)}</p>` : '<p class="note">No prizes yet. Certificates are given to everyone who takes part.</p>';
const sponsorsHTML = c => c.sponsors && c.sponsors.length ? `<ul class="asponsors" aria-label="Sponsors">${c.sponsors.map(s => { const inner = `${okImg(s.logo_url) && !STEM.lowData.skip(s.logo_url) ? `<img src="${E(rel(s.logo_url))}" alt="" loading="lazy" width="40" height="40">` : ico('star')}<span>${E(s.name)}</span>`; return `<li>${okLink(s.url) ? `<a href="${E(s.url)}" target="_blank" rel="noopener noreferrer">${inner}</a>` : `<span class="sp">${inner}</span>`}</li>`; }).join('')}</ul>` : '';
const rulesHTML = txt => txt ? (STEM.schoolText ? STEM.schoolText(txt) : `<p>${E(txt).replace(/\n/g, '<br>')}</p>`) : '';
const winnersHTML = ws => ws && ws.length ? `<ol class="awin">${ws.map(w => `<li><span class="pmedal" aria-hidden="true">${MEDAL[w.place - 1] || w.place}</span><div><b>${E(w.name)}</b><small>${w.kind === 'team' ? 'Team' : 'Person'}${w.school ? ' · ' + E(w.school) : ''}${w.club ? ' · ' + E(w.club) : ''}${w.score != null ? ' · ' + +w.score + (w.max_score ? '/' + +w.max_score : '') : ''}</small><span class="vh">Place ${+w.place}</span></div></li>`).join('')}</ol>` : '';

/* ---------- The share picture and the poster ---------- */
const sharePicture = async (c, url) => {
  const W = 1200, H = 630, cv = document.createElement('canvas'); cv.width = W; cv.height = H; const g = cv.getContext('2d'), col = hex(c.color);
  const grd = g.createLinearGradient(0, 0, W, H); grd.addColorStop(0, col); grd.addColorStop(1, '#0f172a'); g.fillStyle = grd; g.fillRect(0, 0, W, H);
  g.fillStyle = 'rgba(255,255,255,.08)'; g.beginPath(); g.arc(W - 120, 120, 260, 0, 7); g.fill();
  const wrap = (txt, x, y, max, lh, lines) => { const words = String(txt).split(/\s+/); let line = '', n = 0; for (const w of words) { const test = line ? line + ' ' + w : w;
    if (g.measureText(test).width > max && line) { g.fillText(line, x, y); y += lh; line = w; if (++n >= lines - 1) { /* last line below */ } } else line = test; if (n >= lines) break; }
    if (n < lines) g.fillText(line, x, y); return y + lh; };
  g.fillStyle = '#fff'; g.font = '600 30px system-ui, sans-serif'; g.fillText('Supademy competition · ' + (c.subject || 'Any subject'), 64, 86);
  g.font = '800 68px system-ui, sans-serif'; let y = wrap(c.title, 64, 190, 700, 78, 3);
  g.font = '500 30px system-ui, sans-serif'; g.fillStyle = 'rgba(255,255,255,.92)'; y = wrap(c.summary || c.eligibility || 'Quizzes, labs and projects. Compete for yourself, your club or your school.', 64, y + 8, 700, 40, 3);
  const first = (c.prizes || [])[0]; if (first) { g.fillStyle = '#fde68a'; g.font = '700 30px system-ui, sans-serif'; g.fillText('🏆 ' + first.title.slice(0, 48), 64, H - 120); }
  g.fillStyle = '#fff'; g.font = '600 28px system-ui, sans-serif'; g.fillText((phase(c) === 'soon' ? 'Starts ' : 'Ends ') + dt(phase(c) === 'soon' ? c.starts_at : c.ends_at), 64, H - 64);
  try { const m = STEM.qr.matrix(url), n = m.length, sz = 280, cell = Math.floor(sz / (n + 4)), pad = cell * 2, x0 = W - 64 - cell * n - pad * 2, y0 = H - 64 - cell * n - pad * 2;
    g.fillStyle = '#fff'; g.fillRect(x0, y0, cell * n + pad * 2, cell * n + pad * 2); g.fillStyle = '#0f172a';
    m.forEach((row, j) => row.forEach((d, i) => { if (d) g.fillRect(x0 + pad + i * cell, y0 + pad + j * cell, cell, cell); }));
    g.fillStyle = '#fff'; g.font = '600 22px system-ui, sans-serif'; g.textAlign = 'right'; g.fillText('Scan to join', W - 64, y0 - 14); g.textAlign = 'left'; } catch (e) { /* a picture without the code is still fine */ }
  return new Promise(res => cv.toBlob(res, 'image/png'));
};
const shareLink = c => ui.share('competition/' + c.id, c.title, c.summary || 'Join this Supademy competition');
const shareImage = async c => { const url = STEM.competitionUrl(c.id), blob = await sharePicture(c, url); if (!blob) { ui.toast('Could not make the picture on this phone', 'bad'); return; }
  const file = new File([blob], 'supademy-competition.png', { type: 'image/png' });
  try { if (navigator.canShare && navigator.canShare({ files: [file] })) { await navigator.share({ files: [file], title: c.title, text: url }); return; } } catch (e) { if (e && e.name === 'AbortError') return; }
  const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = 'supademy-competition.png'; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); ui.toast('Picture saved'); };

/* ---------- The public page ---------- */
// sponsors and funders (fund.js), only when a page needs them
STEM.fundKit = async () => { await STEM.loadScript('assets/js/space/fund.js'); return STEM.fund; };
STEM.pages.unshift({ name: 'sponsor', match: r => r === 'sponsor' ? {} : null, title: () => 'Sponsor a competition', render: async el => (await STEM.fundKit()).publicPage(el) });
const orig = STEM.pages.find(p => p.name === 'competition');
const lines = (c, team) => {
  const who = c.eligibility ? E(c.eligibility) : 'Everyone with a Supademy account';
  return `<ul class="afacts"><li>${ico('users')}<span><b>Who can enter</b>${who}</span></li>
    <li>${ico('flag')}<span><b>How</b>${c.team_max > 1 ? `In teams of ${+c.team_min === +c.team_max ? c.team_max : c.team_min + ' to ' + c.team_max}, with a teacher as coach` : 'On your own'}${c.for_schools ? ', for yourself, your club or your school' : ''}</span></li>
    <li>${ico('clock')}<span><b>When</b>${E(dt(c.starts_at))} to ${E(dt(c.ends_at))}${c.minutes ? ` · ${+c.minutes} minutes once you start` : ''}</span></li>
    <li>${ico(KIND[c.kind][1])}<span><b>What</b>${E(KIND[c.kind][0])}${c.kind === 'lab' && c.lab && c.lab.goal ? ': ' + E(c.lab.goal) : ''}</span></li></ul>`;
};
STEM.pages.unshift({ name: 'competition', match: r => { const m = /^competition\/([0-9a-z-]{8,40})(\/enter)?$/.exec(r); return m ? { id: m[1], enter: !!m[2] } : null; },
  title: () => (STEM.state.comp || {}).title || 'Competition', async render(el, { id, enter }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const store0 = store(); if (!store0.competitionPublic) return orig.render(el, { id });
  const c = await safe(() => store0.competitionPublic(id), null);
  if (!c) return orig.render(el, { id });                          // a competition for one school, or a draft: the older page
  skew = t(c.now) - Date.now(); STEM.state.comp = c; if (STEM.shell && STEM.shell.title) STEM.shell.title(c.title);
  const u = me(), ph = phase(c), sc = STEM.state.mySchool, teams = c.team_max > 1;
  const [full, entry, clubs, schoolOk, prov] = await Promise.all([u ? safe(() => store0.getCompetition(id), null) : null, u ? safe(() => store0.myCompetitionEntry(id), null) : null,
    u && c.for_schools ? safe(() => store0.myClubs(), []) : [], u && sc && c.for_schools ? safe(() => store0.schoolCompeting(sc.id), true) : true, !u && store0.authProviders ? safe(() => store0.authProviders(), {}) : {}]);
  const team = u && entry && teams ? await safe(() => store0.myTeam(id), null) : null, organizer = !!(full && full.organizer);
  const demo = store0.mode === 'demo', last = (c.rounds || []).length ? c.rounds[c.rounds.length - 1].id === c.id : true;
  const youMinor = u && ['student', 'pending'].includes(u.role);
  const sides = () => { const opts = [['self', 'For myself', 'Your own score and place.', true, '']];
    if (c.for_schools) {
      opts.push(['club', 'For my club', clubs.length ? 'The club earns your points too.' : 'Join a club first (Community). Then you can compete for it.', clubs.some(x => x.allowed), clubs.length && !clubs.some(x => x.allowed) ? 'Your clubs\' schools have not allowed competitions yet.' : '']);
      opts.push(['school', 'For my school', sc ? (schoolOk ? 'The school earns your points too.' : 'Your school has not allowed students to enter for it yet. Ask a school admin.') : 'You are not in a school on Supademy.', !!sc && schoolOk, '']); }
    return `<fieldset class="choice asides"><legend>Who do you compete for?</legend>${opts.map(([k, n, s, ok], i) => `<label class="opt${ok ? '' : ' off'}"><input type="radio" name="side" value="${k}" ${i === 0 ? 'checked' : ''} ${ok ? '' : 'disabled'}><span><b>${n}</b><small>${E(s)}</small></span></label>`).join('')}</fieldset>
      ${c.for_schools && clubs.some(x => x.allowed) ? `<label class="aclub" hidden>Which club<select name="club">${clubs.filter(x => x.allowed).map(x => `<option value="${E(x.id)}">${E(x.name)}${x.school_name ? ' · ' + E(x.school_name) : ''}</option>`).join('')}</select></label>` : ''}`; };
  const money = youMinor ? '<p class="note">If you are under 18, a prize goes through your school, or to a parent linked to your account.</p>' : '<p class="note">If a winner is under 18, the prize goes through their school, or to a linked parent.</p>';
  const guest = () => `<p><b>Join in one step.</b> Make a free account or log in, and you come straight back to the entry form.</p>
    <div class="row aguest"><button type="button" class="btn y agoogle"${prov && prov.google === false ? ' hidden' : ''}>${STEM.GOOGLE_G || ''} Continue with Google</button><a class="btn" href="#signup" data-enter data-from="challenges">Create an account</a><a class="btn ghost" href="#login" data-enter data-from="challenges">Log in</a></div><p class="formmsg" aria-live="polite"></p>`;
  const action = () => {
    if (ph === 'past' && !entry) return '<p class="note">This competition has finished. See the results on the board.</p>';
    if (!u) return guest();
    if (organizer) return '<p class="note">You run this competition, so you cannot compete in it. You can judge or manage it.</p>';
    if (!entry && c.previous_id) return '<p class="note">People reach this round from the round before.</p>';
    if (!entry) return teams
      ? `<div class="cteam2"><form class="stackform ctnew"><h3>Make a team</h3><label>Team name<input name="name" required minlength="2" maxlength="40"></label>${sides()}<button class="btn y">Make the team</button><p class="formmsg" aria-live="polite"></p></form>
         <form class="stackform ctjoin"><h3>Join a team</h3><label>Team code<input name="code" required maxlength="12" autocapitalize="characters" autocomplete="off" spellcheck="false"></label><button class="btn ghost">Join the team</button><p class="formmsg" aria-live="polite"></p></form></div>
         <p class="note">Teams have ${+c.team_min === +c.team_max ? c.team_max : c.team_min + ' to ' + c.team_max} people and a teacher as coach. A team that competes for a school or club starts after its teacher or club leader confirms it.</p>`
      : `<form class="stackform centry">${sides()}<button class="btn y cjoin">${ico('plus')} Join the competition</button><p class="formmsg" aria-live="polite"></p></form>`;
    if (entry.status !== 'joined') return `<div class="cdone">${ico('check')}<div><b>${entry.status === 'judged' || c.kind !== 'project' ? `Your score: ${+entry.score} / ${+entry.max_score}` : 'Handed in. The judges will mark it.'}</b>${entry.feedback ? `<p>${E(entry.feedback)}</p>` : ''}${entry.link ? `<p><a href="${E(entry.link)}" target="_blank" rel="noopener noreferrer">Your project</a></p>` : ''}${c.kind === 'lab' && ph !== 'past' ? `<p><a class="btn ghost sm" href="#competition/${E(id)}/lab">Try again</a></p>` : ''}</div></div>`;
    if (ph === 'soon') return `<p class="note">You are in! It starts ${E(dt(c.starts_at))}. Come back then.</p>`;
    if (ph === 'past') return '<p class="note">This competition has finished.</p>';
    const hold = team && ((team.needs_confirming && !team.confirmed) || (team.members || []).length < (team.min || 1)) ? (team.needs_confirming && !team.confirmed ? `Waiting for a teacher of ${E(team.school || team.club || 'your school')} to confirm your team.` : `Your team needs at least ${+team.min} people.`) : '';
    if (hold) return `<p class="note ahold">${ico('clock')} ${hold}</p>`;
    if (team && !team.captain && c.kind !== 'project') return `<p class="note">Your captain starts and hands in for the team.</p>`;
    if (c.kind === 'quiz') return `<a class="btn y" href="#competition/${E(id)}/play">${ico('arrow')} Start the quiz</a><p class="note">${(c.questions || 0) ? c.questions + ' questions' : 'Multiple choice'}${c.minutes ? ` · ${+c.minutes} minutes once you start` : ''}. Your questions come in your own order. You can hand in once.</p>`;
    if (c.kind === 'lab') return `<a class="btn y" href="#competition/${E(id)}/lab">${ico('flask')} Open the lab challenge</a><p class="note">You get ${+(c.lab || {}).tries || 3} tries. Your best one counts.</p>`;
    return `<form class="stackform cproj"><label>Link to your project <small class="muted">(video, photos, document or code; starts with https://)</small><input name="link" type="url" required placeholder="https://"></label><label>Tell the judges about it<textarea name="note" rows="3" maxlength="2000"></textarea></label><button class="btn y">Hand in</button><p class="formmsg" aria-live="polite"></p></form>`;
  };
  const banner = okImg(c.banner_url) && !STEM.lowData.skip(c.banner_url) ? `<img class="abanner" src="${E(rel(c.banner_url))}" alt="" width="1200" height="400">` : '';
  const rounds = c.rounds || [];
  const url = STEM.competitionUrl(c.id);
  el.innerHTML = `<section class="ahero" style="--cc:${hex(c.color)}">${banner}<div class="ashade"></div><div class="wrap"><p class="ckick"><a href="#competitions">${ico('trophy')} Competitions</a> · ${E(c.subject || 'Any subject')} · ${E(KIND[c.kind][0])}</p>
    <h1>${E(c.title)}</h1>${c.summary ? `<p class="asum">${E(c.summary)}</p>` : ''}
    ${countdown(c, ph)}
    <div class="cmeta"><span>${ico('users')}${+c.entrants} entered</span>${+c.schools ? `<span>${ico('school')}${+c.schools} schools</span>` : ''}${+c.clubs ? `<span>${ico('flag')}${+c.clubs} clubs</span>` : ''}<span>${ico('flag')}Hosted by ${c.host && c.host.slug ? `<a href="#s/${E(c.host.slug)}">${E(c.host.name)}</a>` : E((c.host || {}).name || 'Supademy')}</span></div>
    <div class="row">${entry ? `<a class="btn y" href="#competition/${E(id)}/enter">Go to my entry</a>` : ph === 'past' ? '' : '<a class="btn y" href="#competition/' + E(id) + '/enter">' + (u ? 'Enter the competition' : 'Join now') + '</a>'}<button type="button" class="btn ghost ashare">${ico('link')} Share</button>${organizer ? `<a class="btn ghost sm" href="#my/challenges/organize/${E(id)}/entries">${ico('gear')} Manage</a>` : ''}</div></div></section>
    <div class="band"><div class="wrap cone"><div class="cmain">
      ${rounds.length > 1 ? `<ol class="crounds" aria-label="Rounds">${rounds.map(r => `<li class="${r.id === c.id ? 'on' : ''}"><a href="#competition/${E(r.id)}"${r.id === c.id ? ' aria-current="step"' : ''}><small>Round ${r.round}${r.round === rounds.length ? ' · last' : ''} · ${E(KIND[r.kind][0])}</small><b>${E(r.title)}</b><small>${r.results_at ? 'Results are out' : (t(r.starts_at) > now() ? 'Starts ' : 'Ends ') + E(dt(t(r.starts_at) > now() ? r.starts_at : r.ends_at))}</small></a></li>`).join('')}</ol>` : ''}
      ${c.results_at ? `<div class="card cfinal">${ico('award')}<div><b>The results are out</b><p>${last ? (c.certs_at ? 'Certificates are with everyone who took part.' : 'These results are final.') : 'The best go on to the next round.'}${c.certs_at && entry ? ' <a href="#certificates">My certificates</a>' : ''}</p></div></div>` : ''}
      ${(c.winners || []).length ? `<section class="card"><h2 class="ah">Winners</h2>${winnersHTML(c.winners)}</section>` : ''}
      <section class="card"><h2 class="ah">${ico('award')} Prizes</h2>${prizesHTML(c)}${sponsorsHTML(c) ? `<h3 class="ah2">With thanks to</h3>${sponsorsHTML(c)}` : ''}${money}</section>
      <div class="cfslot"></div>
      <section class="card cact" id="entry" tabindex="-1"><h2 class="ah">${entry ? 'Your entry' : 'Enter'}</h2>${action()}${team ? teamCard(team, c, entry, ph) : ''}${entry && entry.status === 'joined' && !entry._started && !(entry.answers || {})._started && ph !== 'past' ? '<p><button type="button" class="linkbtn cleave">Leave the competition</button></p>' : ''}</section>
      <section class="card"><h2 class="ah">Who can enter, and how</h2>${lines(c, team)}</section>
      ${c.rules ? `<section class="card"><h2 class="ah">Rules</h2>${rulesHTML(c.rules)}<ul class="plain arules"><li>One entry per person.</li><li>Quiz questions come in a different order for each entrant.</li><li>Nobody judges their own school or club.</li></ul></section>` : ''}
      ${(c.rubric || []).length ? `<section class="card"><h2 class="ah">How the judges mark it</h2><ul class="arubric">${c.rubric.map(k => `<li><b>${E(k.name)}</b><span>${+k.points} points</span>${k.details ? `<small>${E(k.details)}</small>` : ''}</li>`).join('')}</ul></section>` : ''}
    </div>
    <aside class="cside"><section class="card"><h2 class="ah">Leaderboard <span class="alive" title="It updates by itself">${ico('clock')} live</span></h2><div class="aboards" aria-live="polite">${boardsHTML(c.boards || {}, teams)}</div></section>
      <section class="card ashareb"><h2 class="ah">Share it</h2><div class="row"><button type="button" class="btn ghost sm ashare">${ico('link')} Share the link</button><button type="button" class="btn ghost sm apic">${ico('image')} Share picture</button><a class="btn ghost sm" href="#poster/competition/${E(id)}">${ico('file')} Poster with QR code</a></div></section>
      <p class="note"><a href="#competitions">All competitions and past winners</a></p></aside></div></div>`;
  wireBoards(el); tickCounts(el, () => STEM.route({ keepScroll: true }));
  STEM.fundKit().then(k => k.box(el.querySelector('.cfslot'), { ...c, id, organizer })).catch(() => {});
  // live board: ask the database again while the page is open
  if (ph !== 'past') { const h = setInterval(async () => { const box = el.querySelector('.aboards'); if (!box || document.hidden || !STEM.lowData.due('boards')) return; const b = await safe(() => store0.competitionBoards(id), null); if (!b) return;
    const tab = (el.querySelector('button[data-b][aria-selected=true]') || {}).dataset; box.innerHTML = boardsHTML(b, teams); wireBoards(el); if (tab && tab.b) { const x = el.querySelector(`button[data-b="${tab.b}"]`); if (x) x.click(); } }, 30000); STEM.onLeave.push(() => clearInterval(h)); }
  el.querySelectorAll('.ashare').forEach(b => b.onclick = () => shareLink({ ...c, id }));
  const pic = el.querySelector('.apic'); if (pic) pic.onclick = () => shareImage({ ...c, id });
  // guests: remember the competition, then sign up or log in; they come back to the entry form
  el.querySelectorAll('[data-enter]').forEach(a => a.onclick = () => { STEM.enterAfter.set(id); try { sessionStorage.setItem('dscNext', 'competition/' + id + '/enter'); } catch (e) {} });
  const gb = el.querySelector('.agoogle'); if (gb) gb.onclick = async () => { const m = gb.closest('.cact').querySelector('.formmsg');
    if (demo) { m.textContent = 'Google sign-in works on the live site. In this demo, create an account or log in.'; return; }
    STEM.enterAfter.set(id); m.textContent = 'Opening Google…'; try { await store0.googleSignIn(); } catch (e) { m.textContent = ui.err(e); } };
  // the side choice: show the club list only for "my club"
  const sideForms = el.querySelectorAll('.centry, .ctnew'); sideForms.forEach(f => { const show = () => { const v = (f.querySelector('input[name=side]:checked') || {}).value, sel = f.querySelector('.aclub'); if (sel) sel.hidden = v !== 'club'; }; f.querySelectorAll('input[name=side]').forEach(r => r.onchange = show); show(); });
  const sideOf = f => { const v = (f.querySelector('input[name=side]:checked') || {}).value || 'self', sel = f.querySelector('select[name=club]'); return [v, v === 'club' && sel ? sel.value : null]; };
  const form = (sel, go) => { const x = el.querySelector(sel); if (x) x.onsubmit = async e => { e.preventDefault(); const b = x.querySelector('.btn'), m = x.querySelector('.formmsg'); b.disabled = true; try { await go(x); STEM.route(); } catch (er) { m.textContent = ui.err(er); b.disabled = false; } }; };
  form('.centry', async f => { const [how, club] = sideOf(f); if (how === 'club' && !club) throw new Error('Choose a club'); await store0.enterCompetition(id, how, club); ui.toast('You are in. Good luck!'); });
  form('.ctnew', async f => { const [how, club] = sideOf(f); await store0.createTeam(id, f.elements.name.value, how, club); ui.toast('Your team is ready. Share its code.'); });
  form('.ctjoin', async f => { const to = await store0.joinTeam(f.code.value); ui.toast('You are in the team!'); if (to !== id) location.hash = 'competition/' + to; });
  const cp = el.querySelector('.tcopy'); if (cp) cp.onclick = () => ui.copy(team.code);
  const lv = el.querySelector('.cleave'); if (lv) lv.onclick = async () => { if (!await ui.confirm('Leave this competition?', 'Leave', true)) return; try { await store0.leaveCompetition(id); STEM.route(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  const pf = el.querySelector('.cproj'); if (pf) pf.onsubmit = async e => { e.preventDefault(); const m = pf.querySelector('.formmsg'); m.textContent = 'Handing in…'; try { await store0.submitCompetition(id, {}, pf.link.value, pf.note.value); ui.toast('Handed in. Well done!'); STEM.route(); } catch (er) { m.textContent = ui.err(er); } };
  if (enter) { const box = el.querySelector('#entry'); if (box) { box.scrollIntoView({ block: 'start' }); const first = box.querySelector('input:not([disabled]),button.btn,a.btn'); (first || box).focus({ preventScroll: true }); } }
} });
const teamCard = (team, c, entry, ph) => `<div class="cteam"><h3>${E(team.name)}</h3>${team.school || team.club ? `<p class="note">Competes for ${E(team.school || team.club)}${team.needs_confirming ? (team.confirmed ? ' · ' + 'confirmed ✓' : ' · waiting for confirmation') : ''}</p>` : ''}
  ${team.coach ? `<p class="note">Coach: ${E(team.coach)}</p>` : ''}<ul class="plain">${(team.members || []).map(m => `<li>${ico('user')} ${E(m.name)}${m.captain ? ' ' + D.chip('Captain') : ''}${m.me ? ' ' + D.chip('You', 'green') : ''}</li>`).join('')}</ul>
  ${entry.status === 'joined' && ph !== 'past' && !c.previous_id ? `<p>Team code: <b class="tcode">${E(team.code)}</b> <button type="button" class="btn ghost sm tcopy">Copy</button></p><p class="note">Give it only to people you want in the team (up to ${+c.team_max}).</p>` : ''}</div>`;

/* ---------- The lab challenge ---------- */
STEM.pages.push({ name: 'competition-lab', match: r => { const m = /^competition\/([0-9a-z-]{8,40})\/lab$/.exec(r); return m ? { id: m[1] } : null; }, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'], title: () => 'Lab challenge', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const back = `<a class="btn" href="#competition/${E(id)}">Back to the competition</a>`, s = store();
  const c = await safe(() => s.competitionPublic(id), null), entry = c && await safe(() => s.myCompetitionEntry(id), null);
  if (!c || c.kind !== 'lab' || !entry) { el.innerHTML = ui.band('Join first', 'Join the competition, then open the lab challenge.') + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  skew = t(c.now) - Date.now();
  try { await s.startCompetition(id); } catch (e) { el.innerHTML = ui.band(E(c.title), E(ui.err(e))) + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const lab = c.lab || {}, tries = +lab.tries || 3; let used = +((entry.answers || {}).tries || 0), best = entry.score;
  const labUrl = `${base()}#${E(lab.lab_id)}`;
  const draw = () => { el.innerHTML = `<section class="ahero small" style="--cc:${hex(c.color)}"><div class="ashade"></div><div class="wrap"><p class="ckick"><a href="#competition/${E(id)}">${ico('trophy')} ${E(c.title)}</a></p><h1>Lab challenge</h1></div></section>
    <div class="band"><div class="wrap narrow"><div class="card alab"><ol class="csteps"><li><span class="snum">1</span><div><b>Open the lab</b><p>${E(lab.goal || 'Reach the target result in the lab.')}</p><a class="btn ghost sm" href="${labUrl}" target="_blank" rel="noopener">${ico('flask')} Open the lab in a new tab</a></div></li>
      <li><span class="snum">2</span><div><b>Type the number you got</b><form class="stackform labform"><label>Your result${lab.unit ? ` <small class="muted">(in ${E(lab.unit)})</small>` : ''}<input name="v" type="number" step="any" required inputmode="decimal" ${used >= tries ? 'disabled' : ''}></label><label>What did you change? <small class="muted">(optional)</small><input name="note" maxlength="300"></label>
      <button class="btn y" ${used >= tries ? 'disabled' : ''}>Check my number</button><p class="formmsg" aria-live="polite"></p></form></div></li></ol>
      <p class="note">Tries left: <b class="ltries">${Math.max(0, tries - used)}</b> of ${tries}. Your best one counts.${best != null ? ` Best so far: <b>${+best} / 100</b>.` : ''} Supademy keeps the target number secret, and checks it.</p><div class="lresult" aria-live="polite"></div><div class="row">${back}</div></div></div></div>`;
    const f = el.querySelector('.labform'); f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Checking…';
      try { const r = await s.submitLab(id, f.v.value, f.note.value); used = tries - r.tries_left; best = r.best; draw();
        el.querySelector('.lresult').innerHTML = `<div class="${r.hit ? 'cdone' : 'cdone near'}">${ico(r.hit ? 'check' : 'flask')}<div><b>${r.hit ? 'You hit the target!' : 'Not quite.'} This try: ${+r.score} / 100</b><p>${r.hit ? 'Your result is in.' : r.tries_left > 0 ? 'Change something in the lab and try again.' : 'That was your last try.'}</p></div></div>`; }
      catch (er) { m.textContent = ui.err(er); } }; };
  draw();
} });

/* ---------- The poster ---------- */
STEM.pages.unshift({ name: 'poster-competition', match: r => { const m = /^poster\/competition\/([0-9a-z-]{8,40})$/.exec(r); return m ? { id: m[1] } : null; }, title: () => 'Poster', async render(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const c = await safe(() => store().competitionPublic(id), null);
  if (!c) { el.innerHTML = ui.band('Poster', 'This competition is not public yet.') + '<div class="band"><div class="wrap"><a class="btn" href="#competitions">All competitions</a></div></div>'; return; }
  const url = STEM.competitionUrl(id); let qr = ''; try { qr = STEM.qr.svg(url, { label: 'QR code that opens ' + c.title + ' on Supademy' }); } catch (e) { qr = ''; }
  el.innerHTML = `<div class="band noprint"><div class="wrap"><a class="backlink" href="#competition/${E(id)}">${ico('arrow', 'flip')} Back to the competition</a><h2>Poster: ${E(c.title)}</h2><p class="muted">Print this page (A4, portrait) and put it on a notice board. Anyone who scans the code opens the competition on Supademy.</p>
    <div class="row"><button type="button" class="btn y" id="posterPrint">${ico('file')} Print the poster</button><button type="button" class="btn ghost apic">${ico('image')} Share picture</button><button type="button" class="btn ghost ashare">${ico('link')} Share the link</button></div></div></div>
    <article class="poster" style="--pc:${hex(c.color)}"><p class="pkick">Supademy competition · ${E(c.subject || 'Any subject')}</p><h1>${E(c.title)}</h1>${c.summary ? `<p class="psum">${E(c.summary)}</p>` : ''}
      <ul>${c.eligibility ? `<li>${E(c.eligibility)}</li>` : ''}<li>${E(dt(c.starts_at))} to ${E(dt(c.ends_at))}</li>${(c.prizes || []).slice(0, 3).map(p => `<li>${p.place <= 3 ? MEDAL[p.place - 1] : p.place} ${E(p.title)}</li>`).join('')}</ul>
      <div class="pscan"><div class="pqr">${qr}</div><div><b>Scan to join</b><p>Free. Works on a phone, even with slow internet. For yourself, your club or your school.</p><p class="purl">${E(url.replace(/^https?:\/\//, ''))}</p></div></div><p class="pfoot">English · አማርኛ · Afaan Oromoo</p></article>`;
  el.querySelector('#posterPrint').onclick = () => window.print(); el.querySelector('.apic').onclick = () => shareImage({ ...c, id }); el.querySelector('.ashare').onclick = () => shareLink({ ...c, id });
} });

/* ---------- The list of competitions: past winners ---------- */
const list = STEM.pages.find(p => p.name === 'competitions');
if (list && !list._arena) { const r0 = list.render; list._arena = true; list.render = async function (el, p) { await r0.call(this, el, p);
  const w = await safe(() => store().pastWinners ? store().pastWinners(6) : [], []);
  const host = el.querySelector('.band .wrap'); if (!host || !w.length) return;
  host.insertAdjacentHTML('beforeend', `<section class="apast"><h2 class="ah">${ico('trophy')} Past winners</h2><div class="kgrid">${w.map(x => `<a class="kcard past apastc" href="#competition/${E(x.id)}"><b class="cctitle">${E(x.title)}</b><span class="ccsub">${E(x.subject || 'Any subject')}${x.results_at ? ' · ' + E(ui.fmtDate(x.results_at)) : ''}</span>${winnersHTML((x.winners || []).slice(0, 3))}</a>`).join('')}</div></section>`); }; }

/* ---------- "Our wins" for school and club pages ---------- */
STEM.ourWins = async (el, o) => { const w = await safe(() => store().competitionWins ? store().competitionWins(o) : [], []); if (!w.length || !el || !el.isConnected) return;
  el.insertAdjacentHTML('beforeend', `<div class="band owinsband"><div class="wrap"><section class="card owins" aria-label="Our wins"><h2 class="ah">${ico('trophy')} Our wins</h2><ul class="awins">${w.map(x => `<li><span class="pmedal" aria-hidden="true">${MEDAL[x.place - 1] || x.place}</span><div><b>${E(x.title)}</b><small>${x.as === 'school' || x.as === 'club' ? 'Best ' + x.as + ' · place ' + +x.place : (x.as === 'team' ? 'Team ' : '') + E(x.who) + ' · place ' + +x.place}${x.date ? ' · ' + E(ui.fmtDate(x.date)) : ''}</small></div></li>`).join('')}</ul></section></div></div>`); };
// the school page and the club page show them after they are drawn
const wins = (name, find) => { const pg = STEM.pages.find(p => p.name === name); if (!pg || pg._wins) return; pg._wins = true; const r0 = pg.render;
  pg.render = async function (el, p) { await r0.call(this, el, p); try { const o = await find(p); if (o) STEM.ourWins(el, o); } catch (e) { /* the page is fine without it */ } }; };
wins('schoolsite', async p => { if (p.sub) return null; const sc = (await safe(() => store().listSchools(), [])).find(x => x.slug === p.slug); return sc ? { school: sc.id } : null; });
wins('community-page', async p => { if (p.post) return null; const c = await safe(() => store().getCommunity(p.slug), null); return c ? { community: c.id } : null; });
STEM.arenaTools = { phase, now, dt, hex, okImg, okLink, KIND, MEDAL, winnersHTML };
})();
