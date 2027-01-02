/* #competitions, the front door of the arena, the same for visitors and for people with an account:
   Play now (today's problem and three quick questions), My entries (unfinished first), Competitions (what closes first comes first), Winners.
   Loaded by name from arena.js. The list itself is in compete.js, today's problem in arena-code.js. Words: lang/arena-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user, store = () => STEM.store, phase = STEM.competitionPhase;
const css = document.createElement('style');
css.textContent = `
#dyn .ahome{padding-block:clamp(22px,3.4vw,44px) 56px}.ahome h1{margin:0;font-size:clamp(2rem,5vw,3.2rem);line-height:1.05;letter-spacing:-.02em}.ahome .ahlead{margin:10px 0 0;max-width:58ch;font-size:1.08rem;line-height:1.55;color:var(--mut)}
.ahnav{display:flex;flex-wrap:wrap;gap:2px 22px;margin:16px 0 0;padding-bottom:6px;border-bottom:1px solid var(--line2)}.ahnav a{display:inline-flex;align-items:center;min-height:44px;color:var(--link,var(--brand));font-weight:600;text-decoration:none}.ahnav a:hover{text-decoration:underline;text-underline-offset:4px}
.ahsec{margin-top:clamp(34px,5vw,60px);scroll-margin-top:84px}.ahsec>h2,.ahplay h2{margin:0 0 14px;font-size:clamp(1.35rem,2.6vw,1.75rem);line-height:1.15}.ahsec .lvseason{margin-top:30px}.ahsec .lvseason h3{margin:0 0 4px}
.ahplay{display:grid;gap:30px 48px;margin-top:28px;scroll-margin-top:84px;grid-template-columns:minmax(0,1fr)}@media(min-width:960px){.ahplay{grid-template-columns:minmax(0,1.08fr) minmax(0,1fr)}}
.ahday small{display:block;color:var(--mut);margin-bottom:6px}.ahday p{max-width:58ch;line-height:1.6;margin:0 0 16px}.ahio{display:grid;grid-template-columns:1fr 1fr;border:1px solid var(--line);border-radius:12px;background:var(--panel);overflow:hidden;max-width:560px}.ahio>div{padding:10px 14px;min-width:0}.ahio>div+div{border-inline-start:1px solid var(--line2)}.ahio small{margin:0 0 4px}.ahio pre{margin:0;padding:0;background:none;border-radius:0;font:var(--text)/1.5 ui-monospace,Menlo,Consolas,monospace;white-space:pre-wrap;overflow-wrap:anywhere;color:var(--ink)}
.ahgo{display:flex;flex-wrap:wrap;align-items:center;gap:10px 20px;margin-top:18px}.ahgo a:not(.btn){display:inline-flex;align-items:center;min-height:44px;color:var(--link,var(--brand));font-weight:600}
.ahplay .frquiz.flat{margin:0}.ahplay .frquiz .btn{min-height:44px}.ahsec .doorlinks{display:flex;flex-wrap:wrap;gap:4px 22px;margin-top:14px}.ahsec .doorlinks>*{display:inline-flex;align-items:center;gap:6px;min-height:44px}.ahrows{list-style:none;margin:0;padding:0;border:1px solid var(--line);border-radius:14px;background:var(--panel);overflow:hidden}.ahrows li+li{border-top:1px solid var(--line2)}.ahrows a,.ahrows li>div{display:flex;align-items:center;gap:8px 16px;flex-wrap:wrap;min-height:60px;padding:10px 16px;color:var(--ink);text-decoration:none}.ahrows a:hover{background:var(--soft)}.ahrows .t{flex:1 1 220px;min-width:0}.ahrows b{display:block}.ahrows small{color:var(--mut)}.ahrows .s{font-size:var(--text);font-weight:600}.ahrows .s.now{color:var(--link,var(--brand))}
.ahwin{display:flex;flex-wrap:wrap;gap:2px 18px;margin:2px 0 0;padding:0;list-style:none;font-size:var(--text)}.ahrows .ahwin li{border:0}.ahwin span{color:var(--mut);margin-inline-end:5px}`;
document.head.appendChild(css);
const t = x => new Date(x).getTime();

const mineHTML = list => { const P = { open: 0, soon: 1, past: 2 }, todo = c => c.mine === 'joined' && phase(c) === 'open', rank = c => todo(c) ? 0 : phase(c) === 'open' ? 1 : 2 + P[phase(c)], L = list.filter(c => c.mine).sort((a, b) => rank(a) - rank(b) || (phase(a) === 'past' ? t(b.ends_at) - t(a.ends_at) : t(a.ends_at) - t(b.ends_at))); if (!L.length) return '';
  const say = c => todo(c) ? 'Not finished' : c.results_at ? 'The results are out' : phase(c) === 'soon' ? 'You are in' : c.mine === 'joined' ? 'Not handed in' : STEM.competitionState[c.mine][0];
  return `<section class="ahsec" id="ah-mine"><h2>My entries</h2><ul class="ahrows">${L.slice(0, 6).map(c => `<li><a ${STEM.at.link('competition/' + c.id)}><span class="t"><b>${E(c.title)}</b><small>${E(STEM.competitionWhen(c))}</small></span><span class="s${todo(c) ? ' now' : ''}">${say(c)}</span></a></li>`).join('')}</ul>${L.length > 6 ? '<p><a href="#my/challenges/entries">All my entries</a></p>' : ''}</section>`; };
const winHTML = w => w.length ? `<section class="ahsec" id="ah-win"><h2>Winners</h2><ul class="ahrows">${w.map(x => `<li><a ${STEM.at.link('competition/' + x.id)}><span class="t"><b>${E(x.title)}</b><small>${E(x.subject || 'Any subject')}${x.results_at ? ' · ' + E(ui.fmtDate(x.results_at)) : ''}</small></span><ol class="ahwin">${(x.winners || []).slice(0, 3).map(p => `<li><span>${+p.place}</span>${E(p.name)}</li>`).join('')}</ol></a></li>`).join('')}</ul></section>` : '';

STEM.arenaHome = async (host, p = {}) => {
  const el = document.createElement('div');      // drawn out of sight and put in when the lists are there, so the page shows its loading sign until then
  const u = me(), s = STEM.arenaCodeStore(), day = STEM.arenaCode.today(), ex = day.ex[0];
  el.innerHTML = `<div class="band ahome"><div class="wrap"><h1>Compete</h1><p class="ahlead">A new problem every day, and competitions in any subject. Enter on your own, in a team or for your school.</p>
    <nav class="ahnav" aria-label="On this page"><a href="#" data-to="ah-play">Play now</a><a href="#" data-to="ah-list">Competitions</a>${u ? '<a href="#" data-to="ah-mine" hidden>My entries</a>' : ''}<a href="#" data-to="ah-win" hidden>Winners</a><a href="#competitions/code">Code problems</a><a href="#games">Mind games</a><a href="#rank">Your rank</a><a href="#build">Build for Supademy</a></nav>
    <section class="ahplay" id="ah-play"><div class="ahday"><small>Today’s problem · <span>${STEM.arenaCode.LEVEL[day.level]}</span></small><h2 data-noi18n>${E(day.title)}</h2><p data-noi18n>${E(day.story.split('\n')[0])}</p><div class="ahio"><div><small>In</small><pre data-noi18n>${E(ex[0])}</pre></div><div><small>Out</small><pre data-noi18n>${E(ex[1])}</pre></div></div>
      <div class="ahgo"><a class="btn y" href="#competitions/code/${E(day.id)}">Solve it</a><a href="#competitions/code">All ${STEM.ARENA_PROBLEMS.length} problems</a><span class="ahdone note"></span></div></div><div class="frquiz flat"></div></section>
    <div class="ahmine"></div>
    <section class="ahsec" id="ah-list"><h2>Competitions</h2><div class="clist"></div><div class="lvseason"></div></section><div class="ahwins"></div>
    <section class="ahsec"><h2>Run one yourself</h2><ul class="ahrows"><li><a href="${u && (u.role === 'admin' || (STEM.state.mySchool && u.role === 'teacher')) ? '#my/challenges/organize/start' : '#signup-school'}"><span class="t"><b>For your school, or for every school</b><small>Teachers can host one for their own school. School admins can host public ones.</small></span>${ico('arrow')}</a></li><li><a href="#sponsor"><span class="t"><b>Sponsor a competition</b><small>Pay for prizes, and see what the money was used for.</small></span>${ico('arrow')}</a></li></ul><p class="doorlinks"><button type="button" class="linkbtn" data-share="challenges">${ico('link')} Share this page</button><a href="#poster/challenges">${ico('file')} Print a poster</a></p></section></div></div>`;
  const $ = q => el.querySelector(q), link = id => { const a = $(`.ahnav [data-to="${id}"]`); if (a) a.hidden = false; };
  el.querySelectorAll('.ahnav [data-to]').forEach(a => a.onclick = e => { e.preventDefault(); const x = el.querySelector('#' + a.dataset.to); if (x) { x.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth' }); x.tabIndex = -1; x.focus({ preventScroll: true }); } });
  STEM.front('compete', $('.frquiz'), []);
  const [all, w, done] = await Promise.all([STEM.competitionList($('.clist'), { tab: p.tab }), safe(() => s.pastWinners ? s.pastWinners(6) : [], []), u ? safe(() => s.myArena(), {}) : {}]);
  if (!host.isConnected) return;
  if ((done[day.id] || {}).solved) { $('.ahdone').textContent = 'You solved it.'; $('.ahgo .btn').textContent = 'Open it'; }
  if (u) { const m = mineHTML(all.all || all); $('.ahmine').innerHTML = m; if (m) link('ah-mine'); }
  $('.ahwins').innerHTML = winHTML(w); if (w.length) link('ah-win');
  if (!p.tab) STEM.front('season', $('.lvseason'), all.all || all);
  host.replaceChildren(...el.childNodes);
  if (p.tab) requestAnimationFrame(() => { const x = host.querySelector('#ah-list'); if (x) x.scrollIntoView({ block: 'start' }); });
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};
})();
