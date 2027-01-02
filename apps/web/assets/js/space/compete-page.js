/* One competition, everything its visitors see. Fetched when a competition opens (arena.js names the pages and has what other pages share).
   Left: the title, the rounds and four tabs (Overview, Prizes, Rules, Leaderboard). Right, or under the title on a phone: the entry pass, which
   holds the countdown and the one thing to do next. The same page serves a public competition, one for a single school, and a draft.
   Marks, ranks and who may enter are decided by the database. The words are in lang/compete-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user;
const A = STEM.arenaTools, { phase, now, dt, hex, okImg, okLink, rel, KIND, winnersHTML } = A;
const t = iso => new Date(iso).getTime();

const css = document.createElement('style');
css.textContent = `
#dyn .cpband{padding-block:22px 40px}.cpgw{container-type:inline-size;padding-block:0}
.cpg{display:grid;gap:22px;grid-template:"top" "pass" "rest" / minmax(0,1fr)}
.cptop{grid-area:top;display:grid;gap:12px;align-content:start}.cprest{grid-area:rest;min-width:0}.cpass{grid-area:pass;min-width:0}
.cptop .ckick{margin:0;color:var(--mut)}.cptop .ckick a{display:inline-flex;align-items:center;gap:7px;min-height:32px;color:inherit;text-decoration:none}.cptop .ckick a:hover{color:var(--ink);text-decoration:underline;text-underline-offset:3px}.cptop h1{margin:0;font-size:clamp(1.8rem,5.4cqi,3.1rem);line-height:1.08;letter-spacing:-.02em;max-width:20ch;text-wrap:balance}
.cptop .asum{margin:0;font-size:1.08rem;line-height:1.55;max-width:58ch;color:var(--mut)}.cptop .cmeta{margin:2px 0 0;font-size:.95rem}.cptop .cmeta .ico{color:var(--mut)}
@container (min-width:800px){.cpg{gap:26px 36px;grid-template:"top pass" auto "rest pass" 1fr / minmax(0,1fr) minmax(320px,370px)}}
.cpass{filter:drop-shadow(0 1px 1px rgb(12 20 50/.10)) drop-shadow(0 10px 22px rgb(12 20 50/.10));align-self:start}
@media (min-width:800px) and (min-height:760px){.cpass.fits{position:sticky;top:78px}}
.cpstub{color:#fff;background:var(--navy2);border-radius:18px 18px 0 0;overflow:hidden;-webkit-mask:radial-gradient(circle 10px at 0 100%,#0000 97%,#000) left/51% 100% no-repeat,radial-gradient(circle 10px at 100% 100%,#0000 97%,#000) right/51% 100% no-repeat;mask:radial-gradient(circle 10px at 0 100%,#0000 97%,#000) left/51% 100% no-repeat,radial-gradient(circle 10px at 100% 100%,#0000 97%,#000) right/51% 100% no-repeat}
.cpstub .abanner{display:block;width:100%;height:112px;object-fit:cover}
.cpcount{padding:16px 20px 20px}.acount{display:grid;grid-template-columns:repeat(4,1fr);gap:4px}.acount .alabel{grid-column:1/-1;font-weight:600;margin-bottom:4px}
.abox{display:grid;gap:3px}.abox b{font-size:2rem;line-height:1;font-weight:700;font-variant-numeric:tabular-nums;letter-spacing:-.02em}.abox small{font-size:.8rem;color:#d5dff2}
.acount.over{display:flex;gap:8px;align-items:center;margin:0;font-weight:600}.acount.over .ico{width:20px;height:20px;flex:none}
.cpbody{background:light-dark(var(--panel),color-mix(in srgb,var(--panel) 88%,var(--brand)));border-radius:0 0 18px 18px;padding:0 20px 16px;-webkit-mask:radial-gradient(circle 10px at 0 0,#0000 97%,#000) left/51% 100% no-repeat,radial-gradient(circle 10px at 100% 0,#0000 97%,#000) right/51% 100% no-repeat;mask:radial-gradient(circle 10px at 0 0,#0000 97%,#000) left/51% 100% no-repeat,radial-gradient(circle 10px at 100% 0,#0000 97%,#000) right/51% 100% no-repeat}
.cpbody::before{content:'';display:block;margin:0 -4px 16px;border-top:2px dashed var(--line2)}
.cpbody .cact{border:0;outline-offset:6px}.cpbody .cact h2{font-size:1.2rem;margin:0 0 8px}.cpbody .cact p{margin:0 0 10px}.cpbody .note{font-size:.9rem}.cpbody .cact .formmsg:empty{margin:0;min-height:0}
.cpbody .btn{min-height:44px}.cpbody .cact .btn.y,.cpbody .aguest .btn{width:100%;justify-content:center}.cpbody .aguest{display:grid;gap:8px;margin:12px 0 0}
.cpbody .asides{display:grid;gap:6px;padding:0;border:0;margin:0 0 12px}.cpbody .asides legend{font-weight:600;padding:0;margin-bottom:6px}.cpbody .asides .opt{margin:0}.asides .opt.off{opacity:.75}
.cpbody .cteam2{grid-template-columns:1fr;gap:16px}.cpbody .cteam2 .ctjoin{border-top:1px solid var(--line);padding-top:14px}.cpbody .cteam{border-top:1px solid var(--line);padding-top:12px;margin-top:12px}
.cpin{display:flex;gap:10px;align-items:center;margin:0 0 12px;font-weight:600}.cpin .ico{width:22px;height:22px;color:var(--ok);flex:none}
.cpplace{display:flex;justify-content:space-between;align-items:baseline;gap:12px;padding:10px 0;border-block:1px solid var(--line);margin:0 0 12px}.cpplace b{font-size:1.3rem;font-variant-numeric:tabular-nums}
.ahold{display:flex;gap:8px;align-items:center}.ahold .ico{width:18px;height:18px;flex:none}
.cpfoot{display:flex;flex-wrap:wrap;gap:0 18px;border-top:1px solid var(--line);margin-top:14px;padding-top:4px}
.cpfoot>button,.cpfoot summary{display:inline-flex;align-items:center;gap:7px;min-height:44px;padding:0;border:0;background:none;color:var(--link,var(--brand));font:inherit;font-weight:600;font-size:.94rem;cursor:pointer;list-style:none}.cpfoot summary::-webkit-details-marker{display:none}
.cpfoot :is(button,summary):hover{text-decoration:underline;text-underline-offset:3px}.cpfoot .ico{width:18px;height:18px}
.cpfoot details[open]{flex-basis:100%;order:3}.cpfoot details>div{display:grid;padding-bottom:6px}.cpfoot details>div>*{display:flex;align-items:center;gap:10px;min-height:44px;padding:0 10px;border:0;border-radius:10px;background:none;color:var(--ink);font:inherit;text-decoration:none;cursor:pointer;text-align:start}.cpfoot details>div>*:hover{background:var(--soft)}
.cptabs{display:flex;gap:4px 22px;border-bottom:1px solid var(--line2);margin:0 0 20px;overflow-x:auto;scrollbar-width:none}.cptabs button{flex:none;min-height:46px;padding:0 1px;border:0;border-bottom:3px solid transparent;margin-bottom:-1px;background:none;color:var(--mut);font:inherit;font-weight:600;cursor:pointer}
.cptabs button:hover{color:var(--ink)}.cptabs button[aria-selected=true]{color:var(--ink);border-color:var(--brand)}@container (max-width:420px){.cptabs{gap:4px 15px}.cptabs button{font-size:.93rem}}
.cppane{display:grid;gap:30px}.cppane[hidden]{display:none}.cppane h2{font-size:1.25rem;margin:0 0 12px}.cppane h3{font-size:1rem;margin:18px 0 8px}.cppane>*{min-width:0}
.cprest .crounds{margin:0 0 12px;flex-wrap:nowrap;gap:0;overflow-x:auto;border:1px solid var(--line2);border-radius:14px;background:var(--panel)}.cprest .crounds li{flex:1 0 104px;border:0;border-radius:0;background:none;box-shadow:none}.cprest .crounds li+li{border-inline-start:1px solid var(--line)}
.cprest .crounds li.on{background:var(--soft);box-shadow:inset 0 -3px 0 var(--brand)}
.cpline{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(3,1fr);position:relative}.cpline::before,.cpline::after{content:'';position:absolute;top:8px;height:4px;border-radius:4px;left:0;width:83.4%;background:var(--line2)}.cpline::after{width:calc(var(--p)*83.4%);background:var(--brand)}
[dir=rtl] .cpline::before{left:auto;right:0}.cpline li{display:grid;gap:2px;padding:28px 10px 0 0;position:relative;font-size:.95rem;align-content:start}.cpline li::before{content:'';position:absolute;z-index:1;top:0;inset-inline-start:0;box-sizing:border-box;width:20px;height:20px;border-radius:50%;background:var(--panel);border:4px solid var(--line2)}
.cpline li.done::before{background:var(--brand);border-color:var(--brand)}.cpline small{color:var(--mut);font-size:.87rem}.cpline::before{width:66.7%}.cpline::after{width:calc(var(--p)*66.7%)}
.cprest .afacts{grid-template-columns:repeat(auto-fit,minmax(min(250px,100%),1fr));gap:18px 26px}.cprest .afacts .ico{color:var(--brand)}.cprest .afacts b{margin-bottom:1px}.cprest .afacts li>span{color:var(--mut)}.cprest .afacts b{color:var(--ink)}
.cppod+.note{margin-top:14px}.cppod{align-items:end;gap:10px;grid-template-columns:1fr}.cppod li{border:1px solid var(--line2);background:var(--panel)}
.cppod .pmedal{display:grid;place-items:center;width:42px;height:42px;min-width:42px;border-radius:50%;font-size:1.15rem;background:var(--soft);color:var(--ink)}.cppod .p1 .pmedal{background:#f0c75a;color:#3a2a00}.cppod .p2 .pmedal{background:#cdd4e0;color:#1e2738}.cppod .p3 .pmedal{background:#dba980;color:#3a1d06}
@container (min-width:560px){.cppod.three{grid-template-columns:1fr 1.12fr 1fr}.cppod.three :is(.p1,.p2,.p3){flex-direction:column;align-items:center;text-align:center;justify-content:flex-start;padding:18px 14px;grid-row:1}.cppod.three .p1{order:2;grid-column:2;padding-block:24px 40px}.cppod.three .p2{grid-column:1;padding-bottom:26px}.cppod.three .p3{grid-column:3;padding-bottom:16px}.cppod.three :is(.p1,.p2,.p3) div{flex:none}.cppod.three .p1 b{font-size:1.1rem}.cppod.three li:not(.p1,.p2,.p3){grid-column:1/-1}}
.cprest .arubric{gap:14px}.cprest .arubric li{background:none;padding:0;gap:4px 12px}.cprest .arubric i{grid-column:1/-1;height:8px;border-radius:8px;background:linear-gradient(var(--brand),var(--brand)) 0/calc(var(--w)*100%) 100% no-repeat var(--line)}
.cprest .kboard{gap:0}.cprest .kboard li{background:linear-gradient(var(--brand),var(--brand)) 0 100%/calc(var(--w,0)*100%) 3px no-repeat,linear-gradient(var(--line),var(--line)) 0 100%/100% 3px no-repeat;border-radius:0;min-height:54px}.cprest .kboard li.me{outline:0;background-color:color-mix(in srgb,var(--brand) 10%,transparent);border-radius:8px 8px 0 0}
.cplive{display:flex;align-items:center;gap:7px;margin:0 0 10px;font-size:.92rem;color:var(--mut)}.cplive::before{content:'';width:9px;height:9px;border-radius:50%;background:var(--ok)}
.cpwarm{border-radius:16px;background:var(--panel);border:1px solid var(--line2);padding:20px}.cpwarm h2{margin-bottom:4px}.cpwarm>p{margin:0 0 14px;color:var(--mut);max-width:60ch}.cpwarm h3{margin:0 0 12px;font-size:1.08rem;line-height:1.4;outline:0}
@media (prefers-reduced-motion:no-preference){.cppane:not([hidden]){animation:cpin .22s ease-out}@keyframes cpin{from{opacity:0;transform:translateY(4px)}}}
.cpseg{display:flex;flex-wrap:wrap;gap:4px;padding:4px;border-radius:14px;background:var(--surface);width:fit-content;max-width:100%}.cpseg button{min-height:44px;padding:0 clamp(8px,2.6cqi,16px);border:0;border-radius:11px;background:none;color:var(--mut);font:inherit;font-weight:600;cursor:pointer}.cpseg button:hover{color:var(--ink)}@media(max-width:480px){.cpseg{width:100%}.cpseg button{flex:1;padding:4px 6px;font-size:.88rem;line-height:1.2}}.cpseg button[aria-selected=true]{background:var(--panel);color:var(--ink);box-shadow:0 1px 3px rgb(12 20 50/.16)}
.cpways ol{list-style:none;counter-reset:w;margin:16px 0;padding:0;display:grid;gap:14px}.cpways ol[hidden]{display:none}.cpways ol li{counter-increment:w;display:grid;grid-template-columns:32px minmax(0,1fr);gap:12px;align-items:center}.cpways ol li::before{content:counter(w);display:grid;place-items:center;width:32px;height:32px;border-radius:50%;background:color-mix(in srgb,var(--tint) 13%,var(--panel));color:var(--brand-ink);font-weight:700}
.cpbt{display:flex;flex-wrap:wrap;gap:10px;justify-content:space-between;align-items:center;margin-bottom:8px}.cpbt .fsearch{flex:0 1 240px}.cpchase{display:flex;gap:10px;align-items:center;margin:0 0 14px;padding:12px 16px;border-radius:12px;background:color-mix(in srgb,var(--tint) 10%,var(--panel))}.cpchase .ico{width:20px;height:20px;color:var(--brand)}.cprest .kboard li[hidden]{display:none}
.cpbody .cact{border-radius:10px}@media (prefers-reduced-motion:no-preference){.cact.look{animation:cplook 1.1s ease-out}@keyframes cplook{30%{box-shadow:0 0 0 6px color-mix(in srgb,var(--tint) 26%,transparent)}}.cpways ol:not([hidden]){animation:cpin .22s ease-out}}
@media print{.cpass{filter:none}}`;
document.head.appendChild(css);
// somebody who changes the language while a competition is open gets its words too
new MutationObserver(async () => { const l = STEM.i18n.lang; if (l === 'en') return; await STEM.i18n.load(l); await STEM.loadScript('assets/js/lang/compete-words.js').catch(() => {}); if (STEM.i18n.lang === l) STEM.i18n.refresh(); }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

/* ---------- One shape for every competition ---------- */
// a competition for one school, or a draft, is not public: its members read it with the older calls
const read = async id => { const s = store(), c = s.competitionPublic ? await safe(() => s.competitionPublic(id), null) : null; if (c) return c;
  const f = await safe(() => s.getCompetition(id), null); if (!f) return null;
  const [people, schools, rounds] = await Promise.all([safe(() => s.competitionBoard(id), []), safe(() => s.competitionSchoolBoard(id), []), safe(() => s.competitionRounds(id), [])]);
  return { ...f, id, old: true, now: new Date().toISOString(), rules: '', host: { name: f.school_name || 'Supademy', slug: f.school_slug }, entrants: f.entrants || 0, schools: 0, clubs: 0, rounds: rounds || [], prizes: [], sponsors: [], rubric: [], winners: [],
    boards: { people, teams: [], clubs: [], schools: (schools || []).map(r => ({ ...r, name: r.school })) }, lab: f.kind === 'lab' ? { lab_id: f.lab_id, goal: f.lab_goal, unit: f.lab_unit, tries: f.lab_tries } : null }; };

/* ---------- Small pieces ---------- */
const countdown = (c, p) => {
  if (p === 'past') return `<p class="acount over">${ico('flag')} <span>${c.results_at ? 'Finished. The results are out.' : 'Finished ' + E(dt(c.ends_at))}</span></p>`;
  return `<div class="acount" data-to="${E(p === 'soon' ? c.starts_at : c.ends_at)}" role="timer" aria-label="${p === 'soon' ? 'Time until it starts' : 'Time left'}"><span class="alabel">${p === 'soon' ? 'Starts in' : 'Ends in'}</span>${['d', 'h', 'm', 's'].map(k => `<span class="abox"><b data-k="${k}">0</b><small>${{ d: 'days', h: 'hours', m: 'min', s: 'sec' }[k]}</small></span>`).join('')}</div>`; };
const tick = (el, onZero) => {
  const draw = () => el.querySelectorAll('.acount[data-to]').forEach(b => { const ms = Math.max(0, t(b.dataset.to) - now());
    Object.entries({ d: Math.floor(ms / 864e5), h: Math.floor(ms / 36e5) % 24, m: Math.floor(ms / 6e4) % 60, s: Math.floor(ms / 1e3) % 60 }).forEach(([k, n]) => { b.querySelector(`[data-k=${k}]`).textContent = String(n); });
    if (ms === 0 && !b.dataset.done) { b.dataset.done = '1'; onZero(); } });
  draw(); const h = setInterval(draw, 1000); STEM.onLeave.push(() => clearInterval(h)); };
const BOARDS = [['people', 'People', 'No scores yet. Be the first!'], ['teams', 'Teams', 'No team has scored yet.'], ['clubs', 'Clubs', 'No club has scored yet. Compete for yours!'], ['schools', 'Schools', 'No school has scored yet. Compete for yours!']];
const board = (rows, k, none) => { if (!rows || !rows.length) return `<p class="empty">${none}</p>`;
  const group = k === 'clubs' || k === 'schools', pts = r => +(group ? r.points : r.score) || 0, top = Math.max(1, ...rows.map(r => (!group && +r.max_score) || pts(r)));
  return `<ol class="kboard">${rows.map(r => { const sub = group ? `${+r.entrants || 0} competing` : [r.school, r.club].filter(Boolean).map(E).join(', ') || (r.entrants != null ? `${+r.entrants} competing` : ''), name = E(r.name || '');
    return `<li class="${r.is_me ? 'me' : ''}" style="--w:${Math.min(1, pts(r) / top).toFixed(3)}"><span class="brank">${+r.rank}</span><span class="bname"><b>${group && r.slug ? `<a href="#${k === 'schools' ? 's' : 'community'}/${E(r.slug)}">${name}</a>` : name}${r.is_me ? ' (you)' : ''}</b>${sub ? `<small>${sub}</small>` : ''}</span><span class="bscore">${pts(r)}${!group && r.max_score ? `<small>/${+r.max_score}</small>` : ''}</span></li>`; }).join('')}</ol>`; };
const chase = b => { for (const k of ['people', 'teams']) { const l = b[k] || [], i = l.findIndex(r => r.is_me); if (i > 0) { const up = [...l.slice(0, i)].reverse().find(r => +r.score > +l[i].score); if (up) return `<p class="cpchase">${ico('trophy')}<span><b>${+up.score - +l[i].score}</b> <span>more points to reach</span> <b>${E(up.name || '')}</b></span></p>`; } } return ''; };
const boardsHTML = (c, b, tab = 'people') => { const tabs = BOARDS.filter(([k]) => (k !== 'teams' || c.team_max > 1 || (b.teams || []).length) && !(c.old && k === 'clubs'));
  return `${chase(b)}<div class="cpbt"><div class="ctabs small" role="tablist" aria-label="Leaderboards">${tabs.map(([k, n]) => `<button type="button" role="tab" data-b="${k}" aria-selected="${k === tab}">${n}</button>`).join('')}</div>${Math.max(...tabs.map(([k]) => (b[k] || []).length)) > 5 ? `<label class="fsearch">${ico('search')}<input type="search" placeholder="Find a name" aria-label="Find a name"></label>` : ''}</div>
    ${tabs.map(([k, , none]) => `<div class="cb" data-b="${k}" ${k === tab ? '' : 'hidden'}>${board(b[k], k, none)}</div>`).join('')}<p class="note">${c.old ? "A school's points: the five best scores of its students." : 'A school or club earns the points of its five best entries.'} Names are first name and initial.</p>`; };
const wireBoards = (el, find = '') => { const q = el.querySelector('.cpbt input'); if (q) { const go = () => { const x = q.value.trim().toLowerCase(); el.querySelectorAll('.kboard li').forEach(li => { li.hidden = !!x && !li.textContent.toLowerCase().includes(x); }); }; q.value = find; q.oninput = go; go(); }
  el.querySelectorAll('button[data-b]').forEach(b => b.onclick = () => { el.querySelectorAll('button[data-b]').forEach(x => x.setAttribute('aria-selected', String(x === b))); el.querySelectorAll('.cb').forEach(x => { x.hidden = x.dataset.b !== b.dataset.b; }); }); };
const prizesHTML = c => { const p = c.prizes || [], three = [1, 2, 3].every(n => p.filter(x => +x.place === n).length === 1);
  return p.length ? `<ol class="aprizes cppod${three ? ' three' : ''}">${p.map(x => `<li class="p${+x.place}"><span class="pmedal" aria-hidden="true">${+x.place}</span><div><span class="vh">Place ${+x.place}</span><b>${E(x.title)}</b>${x.details ? `<small>${E(x.details)}</small>` : ''}</div></li>`).join('')}</ol>`
    : c.prize ? `<ol class="aprizes cppod"><li class="p1"><span class="pmedal">${ico('award')}</span><div><b>${E(c.prize)}</b></div></li></ol>` : '<p class="note">No prizes yet. Certificates are given to everyone who takes part.</p>'; };
const sponsorsHTML = c => (c.sponsors || []).length ? `<ul class="asponsors" aria-label="Sponsors">${c.sponsors.map(s => { const inner = `${okImg(s.logo_url) && !STEM.lowData.skip(s.logo_url) ? `<img src="${E(rel(s.logo_url))}" alt="" loading="lazy" width="40" height="40">` : ico('star')}<span>${E(s.name)}</span>`; return `<li>${okLink(s.url) ? `<a href="${E(s.url)}" target="_blank" rel="noopener noreferrer">${inner}</a>` : `<span class="sp">${inner}</span>`}</li>`; }).join('')}</ul>` : '';
const textHTML = x => x ? (STEM.schoolText ? STEM.schoolText(x) : `<p>${E(x).replace(/\n/g, '<br>')}</p>`) : '';
// "Schools Cup 2026 · Final" is "Final" in the list of its own rounds
const short = x => String(x || '').split(' · ').pop();
const teamSize = c => +c.team_min === +c.team_max ? +c.team_max : `${+c.team_min || 1} to ${+c.team_max}`;
const facts = (c, rule) => `<ul class="afacts"><li>${ico('users')}<span><b>Who can enter</b><span>${c.visibility === 'school' ? `Only for ${E(c.host.name)}` : c.eligibility ? E(c.eligibility) : 'Everyone with a Supademy account'}</span></span></li>
  <li>${ico('flag')}<span><b>How</b><span>${c.team_max > 1 ? (+c.team_min > 1 ? `In teams of ${teamSize(c)}, with a teacher as coach` : `On your own or in a team of up to ${+c.team_max}`) : 'On your own'}${c.for_schools ? ', for yourself, your club or your school' : ''}</span></span></li>
  <li>${ico(KIND[c.kind][1])}<span><b>What</b><span>${E(KIND[c.kind][0])}${c.kind === 'lab' && c.lab && c.lab.goal ? ': ' + E(c.lab.goal) : ''}</span></span></li>
  ${c.minutes ? `<li>${ico('clock')}<span><b>Time</b><span>${+c.minutes} minutes once you start</span></span></li>` : ''}
  ${rule ? `<li>${ico('key')}<span><b>AI</b><span>${rule[0]}. ${rule[1]}</span></span></li>` : ''}</ul>`;
// how to take part, one way at a time
const ways = c => { const teams = c.team_max > 1, own = !(teams && +c.team_min > 1), l = [];
  if (own) l.push(['self', 'On my own', ['Join with a free account.', teams ? 'Make a team, and do not share its code.' : 'Press Join and choose For myself.', 'The score and the place are yours alone.']]);
  if (teams) l.push(['team', 'With a team', ['One person makes the team and gets a code.', 'The others join with that code.', +c.team_min > 1 ? 'A teacher is the coach. The captain hands in.' : 'The captain starts, and hands in for the team.']]);
  if (c.for_schools && !c.old) l.push(['school', 'For my school', ['Your school is on Supademy and lets students enter for it.', teams ? 'Make the team and choose For my school.' : 'Press Join and choose For my school.', 'The school earns the points of its five best entries.']], ['club', 'For my club', ['Join a club in Community first.', teams ? 'Make the team and choose For my club.' : 'Press Join and choose For my club.', 'The club earns the points of its five best entries.']]);
  return l; };
const waysHTML = (c, ph) => { const l = ways(c); return ph === 'past' || c.status === 'draft' || c.previous_id || l.length < 2 ? '' : `<section class="cpways"><h2>How do you want to take part?</h2><div class="cpseg" role="tablist" aria-label="How do you want to take part?">${l.map(([k, n], i) => `<button type="button" role="tab" data-way="${k}" aria-selected="${!i}">${n}</button>`).join('')}</div>${l.map(([k, , s], i) => `<ol data-of="${k}"${i ? ' hidden' : ''}>${s.map(x => `<li><span>${x}</span></li>`).join('')}</ol>`).join('')}<button type="button" class="btn ghost cpgo">Go to the entry form</button></section>`; };
// opens, closes, results: how far it is today
const timeline = (c, ph) => { const a = t(c.starts_at), b = t(c.ends_at), p = c.results_at ? 1 : ph === 'past' ? .5 : ph === 'soon' ? 0 : Math.min(.5, .5 * (now() - a) / Math.max(1, b - a));
  return `<ol class="cpline" style="--p:${p.toFixed(3)}"><li class="${ph === 'soon' ? '' : 'done'}"><b>${ph === 'soon' ? 'Opens' : 'Opened'}</b><small>${E(dt(c.starts_at))}</small></li><li class="${ph === 'past' ? 'done' : ''}"><b>${ph === 'past' ? 'Closed' : 'Closes'}</b><small>${E(dt(c.ends_at))}</small></li>
    <li class="${c.results_at ? 'done' : ''}"><b>Results</b><small>${c.results_at ? E(dt(c.results_at)) : c.kind === 'project' ? 'After the judges finish' : 'After it closes'}</small></li></ol>`; };
const teamCard = (team, c, entry, ph) => `<div class="cteam"><h3>${E(team.name)}</h3>${team.school || team.club ? `<p class="note">Competes for ${E(team.school || team.club)}${team.needs_confirming ? (team.confirmed ? ' · ' + 'confirmed ✓' : ' · waiting for confirmation') : ''}</p>` : ''}
  ${team.coach ? `<p class="note">Coach: ${E(team.coach)}</p>` : ''}<ul class="plain">${(team.members || []).map(m => `<li>${ico('user')} ${E(m.name)}${m.captain ? ' ' + D.chip('Captain') : ''}${m.me ? ' ' + D.chip('You', 'green') : ''}</li>`).join('')}</ul>
  ${entry.status === 'joined' && ph !== 'past' && !c.previous_id ? `<p>Team code: <b class="tcode">${E(team.code)}</b> <button type="button" class="btn ghost sm tcopy">Copy</button></p><p class="note">Give it only to people you want in the team (up to ${+c.team_max}).</p>` : ''}</div>`;

/* ---------- Add to calendar: a file every phone and computer opens ---------- */
const calendar = c => { const z = iso => new Date(iso).toISOString().replace(/[-:]|\.\d{3}/g, ''), x = s => String(s || '').replace(/([\\,;])/g, '\\$1').replace(/\r?\n/g, '\\n');
  const txt = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Supademy//Competitions//EN', 'BEGIN:VEVENT', `UID:${c.id}@supademy.com`, `DTSTAMP:${z(new Date())}`, `DTSTART:${z(c.starts_at)}`, `DTEND:${z(c.ends_at)}`, `SUMMARY:${x(c.title)}`, `DESCRIPTION:${x(c.summary)}`, `URL:${STEM.competitionUrl(c.id)}`, 'END:VEVENT', 'END:VCALENDAR'].join('\r\n');
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([txt], { type: 'text/calendar' })); a.download = 'supademy-competition.ics'; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); ui.toast('Open the file to add it to your calendar'); };
const canSave = () => !window.Capacitor && !/; wv\)/.test(navigator.userAgent);   // the phone apps cannot save a file from a page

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
  const first = (c.prizes || [])[0]; if (first) { g.fillStyle = '#fde68a'; g.font = '700 30px system-ui, sans-serif'; g.fillText(first.title.slice(0, 48), 64, H - 120); }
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

/* ---------- The page ---------- */
const TABS = [['overview', 'Overview'], ['prizes', 'Prizes'], ['rules', 'Rules'], ['board', 'Leaderboard']];
const show = async (el, { id, enter }) => {
  const s = store(), c = await read(id);
  if (!c) { el.innerHTML = ui.band('Competition not found', 'It may have been removed, or it is only for one school.') + '<div class="band"><div class="wrap"><a class="btn" href="#competitions">All competitions</a></div></div>'; return; }
  A.sync(c.now); STEM.state.comp = c; if (STEM.shell && STEM.shell.title) STEM.shell.title(c.title);
  const u = me(), ph = phase(c), sc = STEM.state.mySchool, teams = c.team_max > 1, url = '#competition/' + E(id);
  const [extra, full, entry, clubs, schoolOk, prov] = await Promise.all([s.competitionExtra ? safe(() => s.competitionExtra(id), null) : null,u ? (c.old ? c : safe(() => s.getCompetition(id), null)) : null, u ? safe(() => s.myCompetitionEntry(id), null) : null,
    u && c.for_schools && !c.old && s.myClubs ? safe(() => s.myClubs(), []) : [], u && sc && c.for_schools && s.schoolCompeting ? safe(() => s.schoolCompeting(sc.id), true) : true, !u && s.authProviders ? safe(() => s.authProviders(), {}) : {}]);
  const team = u && entry && teams ? await safe(() => s.myTeam(id), null) : null, organizer = !!(full && full.organizer), began = !!(entry && (entry._started || (entry.answers || {})._started));
  const demo = s.mode === 'demo', rounds = c.rounds || [], last = rounds.length ? rounds[rounds.length - 1].id === c.id : true, b0 = c.boards || {};
  const mine = [...(b0.people || []), ...(b0.teams || [])].find(r => r.is_me), draft = c.status === 'draft';

  const sides = () => { if (c.old) return c.for_schools && sc && u.role !== 'admin' ? `<label class="chk"><input type="checkbox" class="forschool" checked> Compete for <b>${E(sc.name)}</b></label>` : '';
    if (!c.for_schools) return '';
    const okClub = clubs.some(x => x.allowed), opts = [['self', 'For myself', 'Your own score and place.', true],
      ['club', 'For my club', clubs.length ? (okClub ? 'The club earns your points too.' : 'Your clubs\' schools have not allowed competitions yet.') : 'Join a club first (Community). Then you can compete for it.', okClub],
      ['school', 'For my school', sc ? (schoolOk ? 'The school earns your points too.' : 'Your school has not allowed students to enter for it yet. Ask a school admin.') : 'You are not in a school on Supademy.', !!sc && schoolOk]];
    return `<fieldset class="choice asides"><legend>Who do you compete for?</legend>${opts.map(([k, n, x, ok], i) => `<label class="opt${ok ? '' : ' off'}"><input type="radio" name="side" value="${k}" ${i === 0 ? 'checked' : ''} ${ok ? '' : 'disabled'}><span><b>${n}</b><small>${E(x)}</small></span></label>`).join('')}</fieldset>
      ${okClub ? `<label class="aclub" hidden>Which club<select name="club">${clubs.filter(x => x.allowed).map(x => `<option value="${E(x.id)}">${E(x.name)}${x.school_name ? ' · ' + E(x.school_name) : ''}</option>`).join('')}</select></label>` : ''}`; };
  const guest = () => `<p><b>Join in one step.</b> Make a free account or log in, and you come straight back to the entry form.</p>
    <div class="aguest"><button type="button" class="btn y agoogle"${prov && prov.google === false ? ' hidden' : ''}>${STEM.GOOGLE_G || ''} Continue with Google</button><a class="btn" href="#signup" data-enter data-from="challenges">Create an account</a><a class="btn ghost" href="#login" data-enter data-from="challenges">Log in</a></div><p class="formmsg" aria-live="polite"></p>`;
  const x = extra || {}, rule = (STEM.AI_RULE || {})[x.ai_rule], judges = organizer || !!x.judge;
  const action = () => {
    if (judges && c.kind === 'code' && ph === 'past' && !c.results_at) return `<p>Run every program once more. Then the results can be published.</p><a class="btn y" href="${url}/final">Final check</a>`;
    if (draft) return '<p class="note">This is a draft: only the organizers see it. Publish it in Organize.</p>';
    if (ph === 'past' && !entry) return '<p class="note">This competition has finished. See the results on the board.</p>';
    if (!u) return guest();
    if (organizer) return '<p class="note">You run this competition, so you cannot compete in it. You can judge or manage it.</p>';
    if (!entry && c.previous_id) return '<p class="note">People reach this round from the round before.</p>';
    if (!entry) return teams
      ? `<div class="cteam2"><form class="stackform ctnew"><h3>Make a team</h3><label>Team name<input name="name" required minlength="2" maxlength="40"></label>${sides()}<button class="btn y">Make the team</button><p class="formmsg" aria-live="polite"></p></form>
         <form class="stackform ctjoin"><h3>Join a team</h3><label>Team code<input name="code" required maxlength="12" autocapitalize="characters" autocomplete="off" spellcheck="false"></label><button class="btn ghost">Join the team</button><p class="formmsg" aria-live="polite"></p></form></div>
         <p class="note">${c.old ? `Teams have up to ${+c.team_max} people. You can also take part on your own: make a team and do not share the code.` : `Teams have ${teamSize(c)} people and a teacher as coach. A team that competes for a school or club starts after its teacher or club leader confirms it.`}</p>`
      : `<form class="stackform centry">${sides()}<button class="btn y cjoin">${ico('plus')} Join the competition</button><p class="formmsg" aria-live="polite"></p></form>`;
    if (entry.status !== 'joined') return `${c.kind === 'code' && ph === 'open' ? `<a class="btn y" href="${url}/code">${ico('arrow')} Go on with the problems</a>` : ''}<div class="cdone">${ico('check')}<div><b>${entry.status === 'judged' || c.kind !== 'project' ? `${c.kind === 'code' && !c.results_at ? 'Your score for now' : 'Your score'}: ${+entry.score} / ${+entry.max_score}` : 'Handed in. The judges will mark it.'}</b>${entry.feedback ? `<p>${E(entry.feedback)}</p>` : ''}${okLink(entry.link) ? `<p><a href="${E(entry.link)}" target="_blank" rel="noopener noreferrer">Your project</a></p>` : ''}${c.kind === 'lab' && ph !== 'past' ? `<p><a class="btn ghost sm" href="${url}/lab">Try again</a></p>` : ''}${c.kind === 'code' && !c.results_at ? '<p class="note">The judges run your best programs once more after the end.</p>' : ''}</div></div>`;
    if (ph === 'soon') return `<p class="cpin">${ico('check')} You are in!</p><p class="note">It starts ${E(dt(c.starts_at))}. Come back then.</p>`;
    if (ph === 'past') return '<p class="note">This competition has finished.</p>';
    const hold = team && ((team.needs_confirming && !team.confirmed) || (team.members || []).length < (team.min || 1)) ? (team.needs_confirming && !team.confirmed ? `Waiting for a teacher of ${E(team.school || team.club || 'your school')} to confirm your team.` : `Your team needs at least ${+team.min} people.`) : '';
    if (hold) return `<p class="note ahold">${ico('clock')} <span>${hold}</span></p>`;
    if (team && !team.captain && c.kind !== 'project') return `<p class="note">Your captain starts and hands in for the team.</p>${c.kind === 'quiz' && began ? `<a class="btn y" href="${url}/play">See the questions</a>` : ''}`;
    if (c.kind === 'code') return `<p class="cpin">${ico('check')} You are in!</p><a class="btn y" href="${url}/code">${ico('arrow')} ${began ? 'Go on with the problems' : 'Open the problems'}</a><p class="note">${x.problems ? (x.problems === 1 ? '1 problem' : x.problems + ' problems') : 'Code problems'}${c.minutes ? ` · ${+c.minutes} minutes once you start` : ''}. Send as often as you like: your best program counts for each problem.</p>`;
    if (c.kind === 'quiz') { const n = (full || {}).questions || 0; return `<p class="cpin">${ico('check')} You are in!</p><a class="btn y" href="${url}/play">${ico('arrow')} ${began ? 'Go on with the quiz' : 'Start the quiz'}</a><p class="note">${n ? n + ' questions' : 'Multiple choice'}${c.minutes ? ` · ${+c.minutes} minutes once you start` : ''}. Your questions come in your own order. You can hand in once.</p>`; }
    if (c.kind === 'data') return `<p class="cpin">${ico('check')} You are in!</p><a class="btn y" href="${url}/data">${ico('chart')} Open the data challenge</a><p class="note">You can send your answers up to five times a day. The first half of the questions is scored at once, the other half is counted after the end.</p>`;
    if (c.kind === 'quest') return `<p class="cpin">${ico('check')} You are in!</p><a class="btn y" href="${url}/quest">${ico('flask')} Open the lab quest</a><p class="note">You get a few tries, and your best one counts. Your numbers are different from everybody else's.</p>`;
    if (c.kind === 'lab') return `<p class="cpin">${ico('check')} You are in!</p><a class="btn y" href="${url}/lab">${ico('flask')} Open the lab challenge</a><p class="note">You get ${+(c.lab || {}).tries || 3} tries. Your best one counts.</p>`;
    return `<a class="btn y" href="${url}/work">${ico('arrow')} Make the page of your work</a><p class="note">Pictures, words and a link. Or hand in only a link here:</p><p><a href="${url}/works">What people made</a></p><form class="stackform cproj"><label>Link to your project <small class="muted">(video, photos, document or code; starts with https://)</small><input name="link" type="url" required placeholder="https://"></label><label>Tell the judges about it<textarea name="note" rows="3" maxlength="2000"></textarea></label><button class="btn y">Hand in</button><p class="formmsg" aria-live="polite"></p></form>`;
  };
  const kept = STEM.state.compTab && STEM.state.compTab.id === id ? STEM.state.compTab.tab : null;
  let tab = kept || (ph === 'past' && !(c.winners || []).length && (b0.people || []).length ? 'board' : 'overview');
  const key = ph === 'past' ? '' : STEM.practice.key(c.subject), points = (c.rubric || []).reduce((n, k) => n + (+k.points || 0), 0) || 1;
  const sec = (title, html) => html ? `<section><h2>${title}</h2>${html}</section>` : '';
  const panes = {
    overview: `${c.results_at ? `<div class="cfinal">${ico('award')}<div><b>The results are out</b><p>${last ? (c.certs_at ? 'Certificates are with everyone who took part.' : 'These results are final.') : 'The best go on to the next round.'}${c.certs_at && entry ? ' <a href="#certificates">My certificates</a>' : ''}</p></div></div>` : ''}
      ${sec('Winners', winnersHTML(c.winners))}${waysHTML(c, ph)}${sec('Dates', timeline(c, ph))}${sec('Who can enter, and how', facts(c, rule))}${sec('How it works', textHTML(c.old ? c.details : ''))}
      ${sec('How the judges mark it', (c.rubric || []).length ? `<ul class="arubric">${c.rubric.map(k => `<li><b>${E(k.name)}</b><span>${+k.points} points</span><i aria-hidden="true" style="--w:${((+k.points || 0) / points).toFixed(3)}"></i>${k.details ? `<small>${E(k.details)}</small>` : ''}</li>`).join('')}</ul>` : '')}
      ${key ? '<section class="cpwarm"><h2>Warm up first</h2><p>Three quick questions from our labs, with the reason for each answer. They are practice only: none of them is in the competition.</p>' + (STEM.i18n.lang === 'en' ? '' : '<p>The questions are in English.</p>') + '<div class="warea"><button type="button" class="btn">Try three questions</button></div></section>' : ''}`,
    prizes: `<section>${prizesHTML(c)}<p class="note">${u && ['student', 'pending'].includes(u.role) ? 'If you are under 18, a prize goes through your school, or to a parent linked to your account.' : 'If a winner is under 18, the prize goes through their school, or to a linked parent.'}</p></section>${sec('With thanks to', sponsorsHTML(c))}<div class="cfslot"></div>`,
    rules: `<section>${textHTML(c.rules)}<ul class="plain arules"><li>One entry per person.</li>${c.kind === 'quiz' ? '<li>Quiz questions come in a different order for each entrant.</li>' : c.kind === 'code' ? '<li>Your score during the round is a first result. After the end a judge runs every best program again, with more tests, and that decides.</li><li>The judges see how long you worked, how often you ran your program and how much was pasted. You see the same.</li>' : ''}${rule ? `<li>${rule[0]}. ${rule[1]}</li>` : ''}<li>Nobody judges their own school or club.</li></ul></section>`,
    board: `<section>${ph === 'past' ? '' : '<p class="cplive">New scores appear here by themselves.</p>'}<div class="aboards cboards" aria-live="polite">${boardsHTML(c, b0)}</div></section>` };
  el.innerHTML = `<div class="band cpband"><div class="wrap cpgw"><article class="cpg"><header class="cptop"><p class="ckick"><a href="#competitions">${ico('trophy')} Competitions</a></p>
      <h1>${E(c.title)}</h1>${c.summary ? `<p class="asum">${E(c.summary)}</p>` : ''}
      <div class="cmeta">${c.subject ? `<span>${ico('book')}${E(c.subject)}</span>` : ''}<span>${ico(KIND[c.kind][1])}${E(KIND[c.kind][0])}</span>${+c.entrants ? `<span>${ico('users')}${+c.entrants} entered</span>` : ''}${+c.schools ? `<span>${ico('school')}${+c.schools} schools</span>` : ''}${+c.clubs ? `<span>${ico('flag')}${+c.clubs} clubs</span>` : ''}<span>${ico('flag')}Hosted by ${c.host && c.host.slug ? `<a href="#s/${E(c.host.slug)}">${E(c.host.name)}</a>` : E((c.host || {}).name || 'Supademy')}</span></div>
      ${organizer ? `<p><a class="btn ghost sm" href="#my/challenges/organize/${E(id)}${c.old ? '' : '/entries'}">${ico('gear')} Manage</a></p>` : ''}</header>
    <aside class="cpass" aria-label="Your entry pass"><div class="cpstub">${okImg(c.banner_url) && !STEM.lowData.skip(c.banner_url) ? `<img class="abanner" src="${E(rel(c.banner_url))}" alt="" width="1200" height="400">` : ''}<div class="cpcount">${countdown(c, ph)}</div></div>
      <div class="cpbody"><section class="cact" id="entry" tabindex="-1"><h2>${entry ? 'Your entry' : ph === 'past' ? 'Finished' : 'Enter'}</h2>${mine ? `<p class="cpplace"><span>Your place</span><b>${+mine.rank} / ${Math.max(+c.entrants || 0, +mine.rank)}</b></p>` : ''}${action()}${team ? teamCard(team, c, entry, ph) : ''}${entry && entry.status === 'joined' && !began && ph !== 'past' ? '<p><button type="button" class="linkbtn cleave">Leave the competition</button></p>' : ''}</section>
      <div class="cpfoot">${ph !== 'past' && !draft && canSave() ? `<button type="button" class="cpcal">${ico('calendar')} Add to calendar</button>` : ''}${c.old ? '' : `<details class="cpshare"><summary>${ico('link')} Share</summary><div><button type="button" class="ashare">${ico('link')} Share the link</button><button type="button" class="apic">${ico('image')} Share picture</button><a href="#poster/competition/${E(id)}">${ico('file')} Poster with QR code</a></div></details>`}</div></div></aside>
    <div class="cprest cmain">${rounds.length > 1 ? `<ol class="crounds" aria-label="Rounds">${rounds.map(r => { const over = r.results_at || t(r.ends_at) <= now(), soon = t(r.starts_at) > now(); return `<li class="${r.id === c.id ? 'on' : ''}"><a href="#competition/${E(r.id)}"${r.id === c.id ? ' aria-current="step"' : ''}><small>Round ${+r.round}</small><b>${E(short(r.title))}</b><small>${r.results_at ? 'Results are out' : (soon ? 'Starts ' : over ? 'Finished ' : 'Ends ') + E(dt(soon ? r.starts_at : r.ends_at))}</small></a></li>`; }).join('')}</ol>` : ''}
      <div class="cptabs" role="tablist" aria-label="About this competition">${TABS.map(([k, n]) => `<button type="button" role="tab" id="cpt-${k}" aria-controls="cpp-${k}" data-p="${k}">${n}</button>`).join('')}</div>
      ${TABS.map(([k]) => `<div class="cppane" role="tabpanel" id="cpp-${k}" aria-labelledby="cpt-${k}" hidden>${panes[k]}</div>`).join('')}</div></article></div></div>`;

  if (u && !draft && (entry || judges)) STEM.loadScript('assets/js/space/arena-talks.js').then(() => { const a = el.querySelector('.cact'); if (a && a.parentNode) { const h = document.createElement('div'); a.after(h); STEM.arenaTalks.show(h, c, { organizer, judge: !!x.judge, entered: !!entry }); } }).catch(() => {});

  if (c.results_at) STEM.loadScript('assets/js/space/arena-prizes.js').then(() => { const a = el.querySelector('.cpbody'); if (a) { const h = document.createElement('div'); a.append(h); STEM.arenaPrizes.shown(h, c); } }).catch(() => {});

  /* the tabs: a click, or the arrow keys */
  const tabs = [...el.querySelectorAll('.cptabs button')], pick = k => { tab = k; STEM.state.compTab = { id, tab };
    tabs.forEach(b => { const on = b.dataset.p === k; b.setAttribute('aria-selected', String(on)); b.tabIndex = on ? 0 : -1; el.querySelector('#cpp-' + b.dataset.p).hidden = !on; }); };
  tabs.forEach((b, i) => { b.onclick = () => pick(b.dataset.p); b.onkeydown = e => { const n = { ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[e.key]; if (n === undefined) return; e.preventDefault(); const x = tabs[(n + tabs.length) % tabs.length]; pick(x.dataset.p); x.focus(); }; });
  pick(tab);
  // the pass stays in view while reading only when all of it fits on the screen
  const pass = el.querySelector('.cpass'), fit = () => pass.classList.toggle('fits', pass.offsetHeight < innerHeight - 100);
  if (window.ResizeObserver) { const ro = new ResizeObserver(fit); ro.observe(pass); addEventListener('resize', fit); STEM.onLeave.push(() => { ro.disconnect(); removeEventListener('resize', fit); }); }
  wireBoards(el); tick(el, () => STEM.route({ keepScroll: true }));
  const wb = el.querySelector('.cpwarm'); if (wb) { const go = quiet => { if (io) io.disconnect(); if (!wb.dataset.on) { wb.dataset.on = '1'; STEM.practice(wb, key, { quiet }); } };
    // the first question is there when somebody scrolls to it, unless data is to be saved
    const io = window.IntersectionObserver && !STEM.lowData.on() ? new IntersectionObserver(x => { if (x.some(y => y.isIntersecting)) go(true); }, { rootMargin: '200px' }) : null;
    wb.querySelector('button').onclick = () => go(false); if (io) { io.observe(wb); STEM.onLeave.push(() => io.disconnect()); } }
  el.querySelectorAll('[data-way]').forEach(b => b.onclick = () => { el.querySelectorAll('[data-way]').forEach(x => x.setAttribute('aria-selected', String(x === b))); el.querySelectorAll('[data-of]').forEach(x => { x.hidden = x.dataset.of !== b.dataset.way; }); });
  const cg = el.querySelector('.cpgo'); if (cg) cg.onclick = () => { const w = (el.querySelector('[data-way][aria-selected=true]') || {}).dataset.way, box = el.querySelector('#entry'), r = box.querySelector(`input[name=side][value=${w === 'school' || w === 'club' ? w : 'self'}]:not(:disabled)`); if (r) { r.checked = true; if (r.onchange) r.onchange(); }
    box.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth', block: 'center' }); (box.querySelector('input:checked:not(:disabled),input:not([type=radio]):not(:disabled),button.btn:not([hidden]),a.btn') || box).focus({ preventScroll: true }); box.classList.remove('look'); void box.offsetWidth; box.classList.add('look'); };
  if (!c.old) STEM.fundKit().then(k => k.box(el.querySelector('.cfslot'), { ...c, id, organizer })).catch(() => {});
  // live board: ask the database again while the page is open
  if (ph !== 'past' && !c.old) { const h = setInterval(async () => { const box = el.querySelector('.aboards'); if (!box || document.hidden || !STEM.lowData.due('boards')) return; const b = await safe(() => s.competitionBoards(id), null); if (!b || !box.isConnected) return;
    const on = box.querySelector('button[data-b][aria-selected=true]'), q = box.querySelector('.cpbt input'); if (q && q === document.activeElement) return;      // somebody is typing a name
    const find = q ? q.value : ''; box.innerHTML = boardsHTML(c, b, on ? on.dataset.b : 'people'); wireBoards(box, find); }, 30000); STEM.onLeave.push(() => clearInterval(h)); }
  const on = (sel, f) => { const x = el.querySelector(sel); if (x) x.onclick = () => f(x); };
  on('.cpcal', () => calendar({ ...c, id })); on('.ashare', () => shareLink({ ...c, id })); on('.apic', () => shareImage({ ...c, id })); on('.tcopy', () => ui.copy(team.code));
  // guests: remember the competition, then sign up or log in; they come back to the entry form
  el.querySelectorAll('[data-enter]').forEach(a => a.onclick = () => { STEM.enterAfter.set(id); try { sessionStorage.setItem('dscNext', 'competition/' + id + '/enter'); } catch (e) {} });
  on('.agoogle', async gb => { const m = gb.closest('.cact').querySelector('.formmsg');
    if (demo) { m.textContent = 'Google sign-in works on the live site. In this demo, create an account or log in.'; return; }
    STEM.enterAfter.set(id); m.textContent = 'Opening Google…'; try { await s.googleSignIn(); } catch (e) { m.textContent = ui.err(e); } });
  // the side choice: show the club list only for "my club"
  el.querySelectorAll('.centry, .ctnew').forEach(f => { const draw = () => { const v = (f.querySelector('input[name=side]:checked') || {}).value, sel = f.querySelector('.aclub'); if (sel) sel.hidden = v !== 'club'; }; f.querySelectorAll('input[name=side]').forEach(r => r.onchange = draw); draw(); });
  const sideOf = f => { const box = f.querySelector('.forschool'); if (c.old) return [!!(box && box.checked), null]; const v = (f.querySelector('input[name=side]:checked') || {}).value || 'self', sel = f.querySelector('select[name=club]'); return [v, v === 'club' && sel ? sel.value : null]; };
  const form = (sel, go) => { const x = el.querySelector(sel); if (x) x.onsubmit = async e => { e.preventDefault(); const b = x.querySelector('.btn'), m = x.querySelector('.formmsg'); b.disabled = true; try { await go(x, m); STEM.route({ keepScroll: true }); } catch (er) { m.textContent = ui.err(er); b.disabled = false; } }; };
  form('.centry', async f => { const [how, club] = sideOf(f); if (how === 'club' && !club) throw new Error('Choose a club'); await (c.old ? s.joinCompetition(id, how) : s.enterCompetition(id, how, club)); ui.toast('You are in. Good luck!'); });
  form('.ctnew', async f => { const [how, club] = sideOf(f); await s.createTeam(id, f.elements.name.value, how, club); ui.toast('Your team is ready. Share its code.'); });
  form('.ctjoin', async f => { const to = await s.joinTeam(f.code.value); ui.toast('You are in the team!'); if (to !== id) STEM.at.hash = 'competition/' + to; });
  form('.cproj', async (f, m) => { m.textContent = 'Handing in…'; await s.submitCompetition(id, {}, f.link.value, f.note.value); ui.toast('Handed in. Well done!'); });
  on('.cleave', async () => { if (!await ui.confirm('Leave this competition?', 'Leave', true)) return; try { await s.leaveCompetition(id); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  if (enter) { const box = el.querySelector('#entry'); (innerWidth < 800 ? box : el).scrollIntoView({ block: 'start' }); (box.querySelector('input:not([disabled]),button.btn:not([hidden]),a.btn') || box).focus({ preventScroll: true }); }
};

STEM.competePage = {
competition: show,
async 'competition-lab'(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const back = `<a class="btn" href="#competition/${E(id)}">Back to the competition</a>`, s = store();
  const c = await read(id), entry = c && await safe(() => s.myCompetitionEntry(id), null);
  if (!c || c.kind !== 'lab' || !entry) { el.innerHTML = ui.band('Join first', 'Join the competition, then open the lab challenge.') + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  A.sync(c.now);
  try { await s.startCompetition(id); } catch (e) { el.innerHTML = ui.band(E(c.title), E(ui.err(e))) + `<div class="band"><div class="wrap">${back}</div></div>`; return; }
  const lab = c.lab || {}, tries = +lab.tries || 3; let used = +((entry.answers || {}).tries || 0), best = entry.score;
  const labUrl = E(STEM.at.url(lab.lab_id));
  const draw = () => { el.innerHTML = `<section class="chero"><div class="wrap"><p class="ckick"><a href="#competition/${E(id)}">${ico('trophy')} ${E(c.title)}</a></p><h2>Lab challenge</h2></div></section>
    <div class="band"><div class="wrap narrow"><div class="card alab"><ol class="csteps"><li><span class="snum">1</span><div><b>Open the lab</b><p>${E(lab.goal || 'Reach the target result in the lab.')}</p><a class="btn ghost sm" href="${labUrl}" target="_blank" rel="noopener">${ico('flask')} Open the lab in a new tab</a></div></li>
      <li><span class="snum">2</span><div><b>Type the number you got</b><form class="stackform labform"><label>Your result${lab.unit ? ` <small class="muted">(in ${E(lab.unit)})</small>` : ''}<input name="v" type="number" step="any" required inputmode="decimal" ${used >= tries ? 'disabled' : ''}></label><label>What did you change? <small class="muted">(optional)</small><input name="note" maxlength="300"></label>
      <button class="btn y" ${used >= tries ? 'disabled' : ''}>Check my number</button><p class="formmsg" aria-live="polite"></p></form></div></li></ol>
      <p class="note">Tries left: <b class="ltries">${Math.max(0, tries - used)}</b> of ${tries}. Your best one counts.${best != null ? ` Best so far: <b>${+best} / 100</b>.` : ''} Supademy keeps the target number secret, and checks it.</p><div class="lresult" aria-live="polite"></div><div class="row">${back}</div></div></div></div>`;
    const f = el.querySelector('.labform'); f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Checking…';
      try { const r = await s.submitLab(id, f.v.value, f.note.value); used = tries - r.tries_left; best = r.best; draw();
        el.querySelector('.lresult').innerHTML = `<div class="${r.hit ? 'cdone' : 'cdone near'}">${ico(r.hit ? 'check' : 'flask')}<div><b>${r.hit ? 'You hit the target!' : 'Not quite.'} This try: ${+r.score} / 100</b><p>${r.hit ? 'Your result is in.' : r.tries_left > 0 ? 'Change something in the lab and try again.' : 'That was your last try.'}</p></div></div>`; }
      catch (er) { m.textContent = ui.err(er); } }; };
  draw();
},
async 'poster-competition'(el, { id }) {
  el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  const c = await safe(() => store().competitionPublic(id), null);
  if (!c) { el.innerHTML = ui.band('Poster', 'This competition is not public yet.') + '<div class="band"><div class="wrap"><a class="btn" href="#competitions">All competitions</a></div></div>'; return; }
  const url = STEM.competitionUrl(id); let qr = ''; try { qr = STEM.qr.svg(url, { label: 'QR code that opens ' + c.title + ' on Supademy' }); } catch (e) { qr = ''; }
  el.innerHTML = `<div class="band noprint"><div class="wrap"><a class="backlink" href="#competition/${E(id)}">${ico('arrow', 'flip')} Back to the competition</a><h2>Poster: ${E(c.title)}</h2><p class="muted">Print this page (A4, portrait) and put it on a notice board. Anyone who scans the code opens the competition on Supademy.</p>
    <div class="row"><button type="button" class="btn y" id="posterPrint">${ico('file')} Print the poster</button><button type="button" class="btn ghost apic">${ico('image')} Share picture</button><button type="button" class="btn ghost ashare">${ico('link')} Share the link</button></div></div></div>
    <article class="poster" style="--pc:${hex(c.color)}"><p class="pkick">Supademy competition · ${E(c.subject || 'Any subject')}</p><h1>${E(c.title)}</h1>${c.summary ? `<p class="psum">${E(c.summary)}</p>` : ''}
      <ul>${c.eligibility ? `<li>${E(c.eligibility)}</li>` : ''}<li>${E(dt(c.starts_at))} to ${E(dt(c.ends_at))}</li>${(c.prizes || []).slice(0, 3).map(p => `<li>${+p.place}. ${E(p.title)}</li>`).join('')}</ul>
      <div class="pscan"><div class="pqr">${qr}</div><div><b>Scan to join</b><p>Free. Works on a phone, even with slow internet. For yourself, your club or your school.</p><p class="purl">${E(url.replace(/^https?:\/\//, ''))}</p></div></div><p class="pfoot">English · አማርኛ · Afaan Oromoo</p></article>`;
  el.querySelector('#posterPrint').onclick = () => window.print(); el.querySelector('.apic').onclick = () => shareImage({ ...c, id }); el.querySelector('.ashare').onclick = () => shareLink({ ...c, id });
}
};
})();
