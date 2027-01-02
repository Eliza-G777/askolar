/* More parts of the public pages that answer to a press. Loaded by name (STEM.front in doors.js); the words are in lang/fronts-words.js.
   plan:    a tutor's page: press the times that suit you, see what a week comes to, and take that into the request form.
   compare: the list of tutors: up to three side by side.
   season:  Compete: every competition that is open or coming, and its rounds, on one line of time.
   views:   Learn and Schools: answer one example question, then see what the teacher, a parent and the school see of it.
   Tutors and competitions are read as any visitor may read them. Only the example class in "views" is made up, and it says so. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, me = () => STEM.state.user;
const css = document.createElement('style');
css.textContent = `
.lvplan{border:1px solid var(--line2);border-radius:20px;background:var(--panel);padding:clamp(16px,2.4vw,24px);margin:22px 0;container-type:inline-size}
.lvplan h3{margin:0 0 4px;font-size:1.25rem}.lvplan>p{margin:0 0 14px;color:var(--mut)}
.lvweek{display:grid;gap:6px}.lvday{display:grid;grid-template-columns:44px repeat(3,minmax(0,1fr));gap:6px;align-items:center}.lvday>b{font-size:.92rem;font-weight:600}.lvday.none{display:none}
.lvweek button,.lvweek i{min-height:44px;border-radius:10px;font:inherit;font-size:.9rem;padding:0 4px}.lvweek i{display:grid;place-items:center;background:var(--surface);opacity:.55}
.lvweek button{border:1px solid color-mix(in srgb,var(--tint) 45%,var(--line2));background:color-mix(in srgb,var(--tint) 7%,var(--panel));color:var(--ink);cursor:pointer;transition:background .15s,transform .1s}.lvweek button:hover{border-color:var(--brand)}.lvweek button:active{transform:scale(.97)}
.lvweek button[aria-pressed=true]{background:var(--solid);border-color:var(--solid);color:#fff;font-weight:600}
@container (min-width:620px){.lvweek{grid-template-columns:repeat(7,minmax(0,1fr))}.lvday,.lvday.none{display:grid;grid-template-columns:none;grid-auto-rows:auto;gap:6px}.lvday>b{text-align:center}}
.lvopts{display:flex;flex-wrap:wrap;gap:16px 28px;margin:20px 0 0}.lvopts fieldset{border:0;margin:0;padding:0}.lvopts legend{padding:0;margin:0 0 8px;font-weight:600}
.lvsum{display:flex;flex-wrap:wrap;gap:14px 24px;align-items:center;justify-content:space-between;border-top:1px solid var(--line2);margin-top:20px;padding-top:16px}.lvsum p{margin:0;color:var(--mut)}.lvsum p b{display:block;color:var(--ink);font-size:1.3rem;line-height:1.25;font-variant-numeric:tabular-nums}.lvsum .btn{min-height:46px}
.lvtimes{display:flex;flex-wrap:wrap;gap:2px 14px}
.lvdays{display:flex;gap:3px}.lvdays span{display:grid;place-items:center;flex:1;max-width:36px;min-height:26px;border-radius:7px;font-size:var(--small);background:var(--surface);color:var(--mut)}.lvdays .on{background:color-mix(in srgb,var(--fresh) 16%,var(--panel));color:var(--ink);font-weight:700}
.lvcmp{border:1px solid var(--line2);border-radius:20px;background:var(--panel);padding:18px 20px;margin:0 0 18px;overflow-x:auto}.lvcmp h3{margin:0 0 4px;font-size:1.2rem;outline:0}.lvcmp>p{margin:0;color:var(--mut)}
.lvcmp table{width:100%;border-collapse:collapse;margin-top:10px}.lvcmp :is(th,td){text-align:start;vertical-align:top;padding:11px 14px 11px 0;border-top:1px solid var(--line);min-width:150px;font-weight:400}.lvcmp tr>:first-child{min-width:84px;width:110px;color:var(--mut);font-size:.92rem}.lvcmp tbody tr:last-child :is(th,td){border-bottom:0}.lvcmp thead :is(th,td){border:0}.lvcmp :is(th,td){background:none!important;color:inherit}.lvcmp tbody th{color:var(--mut)}.lvcmp thead b{display:block;font-size:1.05rem}.lvcmp .best{font-weight:700}.lvcmp .lvdays span{min-width:26px}
.lvcmp button.linkbtn{min-height:44px;padding:0}
.lvcmp table{table-layout:fixed}@media(max-width:640px){.lvcmp{padding:16px 14px}.lvcmp :is(th,td){min-width:0;padding-inline-end:10px;overflow-wrap:anywhere}.lvcmp tr>:first-child{min-width:0;width:80px;font-size:var(--text);overflow-wrap:normal}.lvcmp .lvdays{flex-wrap:wrap}.lvcmp .lvdays span:not(.on){display:none}.lvcmp .lvdays span{flex:none;max-width:none;padding:0 6px;white-space:nowrap}.lvcmp td .btn{padding-inline:10px;white-space:normal}.lvcmp[data-n='3'] table{min-width:480px}}
.tcwrap{display:grid;grid-template-rows:1fr auto}.tcmp{display:inline-flex;align-items:center;gap:8px;justify-self:start;min-height:44px;padding:0 12px;border:0;background:none;color:var(--mut);font:inherit;font-weight:600;cursor:pointer}.tcmp:is(:hover,[aria-pressed=true]){color:var(--brand-ink)}.tcmp:disabled{opacity:.5}.tcmp .ico{width:18px;height:18px}
.lvseason{margin:0 0 34px}.lvseason h3{margin:0 0 4px;font-size:1.25rem}.lvseason>p{margin:0 0 14px;color:var(--mut)}
.lvtl{position:relative;border:1px solid var(--line2);border-radius:18px;background:var(--panel);overflow:hidden;--l:clamp(0px,30%,300px)}
.lvaxis{position:relative;height:36px;margin-inline:var(--l) 14px;border-bottom:1px solid var(--line)}.lvaxis span{position:absolute;top:9px;font-size:var(--text);color:var(--mut);white-space:nowrap;padding-inline-start:6px;border-inline-start:1px solid var(--line2)}
.lvrow{position:relative;border-top:1px solid var(--line)}.lvaxis+.lvrow{border-top:0}
.lvrow>button{display:grid;grid-template-columns:var(--l) minmax(0,1fr);align-items:center;width:100%;min-height:64px;padding:0;border:0;background:none;color:var(--ink);font:inherit;text-align:start;cursor:pointer}.lvrow>button:hover{background:color-mix(in srgb,var(--brand) 4%,transparent)}.lvrow>button[aria-expanded=true]{background:color-mix(in srgb,var(--tint) 8%,transparent)}
.lvname{padding:8px 14px 8px 18px}.lvname b{display:block;line-height:1.3}.lvname small{color:var(--mut);font-size:.88rem}
.lvbars{position:relative;height:26px;margin-inline-end:14px}.lvbars i{position:absolute;top:4px;height:18px;min-width:10px;border-radius:6px;background:color-mix(in srgb,var(--fresh) 32%,var(--panel))}.lvbars i.now{background:var(--fresh)}.lvbars i.was{background:var(--line2)}
.lvtoday{position:absolute;top:0;bottom:0;width:2px;background:var(--gold);pointer-events:none;z-index:1}
.lvin{padding:4px 18px 18px;display:grid;gap:12px;animation:lvin .2s ease-out}.lvin p{margin:0;max-width:64ch}.lvin ol{list-style:none;margin:0;padding:0}.lvin li{display:flex;flex-wrap:wrap;gap:2px 16px;justify-content:space-between;padding:9px 0;border-top:1px solid var(--line)}.lvin li small{color:var(--mut);font-size:.92rem}
@media(max-width:700px){.lvtl{--l:0px}.lvaxis{margin-inline:18px}.lvrow>button{grid-template-columns:minmax(0,1fr);padding:4px 0 10px}.lvbars{margin-inline:18px}.lvname{padding-bottom:2px}.lvaxis span:nth-child(even){display:none}}
.lvviews{display:grid;grid-template-columns:minmax(210px,270px) minmax(0,1fr);border:1px solid var(--line2);border-radius:22px;background:var(--panel);overflow:hidden}
.lvwho{display:grid;align-content:start;gap:4px;padding:14px;background:var(--surface)}.lvwho button{display:flex;align-items:center;gap:12px;min-height:54px;padding:8px 14px;border:0;border-radius:12px;background:none;color:var(--ink);font:inherit;font-weight:600;text-align:start;cursor:pointer}.lvwho button:hover{background:color-mix(in srgb,var(--brand) 7%,transparent)}.lvwho button[aria-selected=true]{background:var(--panel);box-shadow:0 1px 3px rgb(12 20 50/.14)}.lvwho .ico{width:22px;height:22px;color:var(--brand)}
.lvwho i{margin-inline-start:auto;width:9px;height:9px;border-radius:50%;background:var(--ok)}.lvwho i[hidden]{display:none}
.lvscr{padding:clamp(18px,2.6vw,30px);display:grid;gap:18px;align-content:start;min-height:390px}.lvscr h3{margin:0;font-size:1.22rem;line-height:1.35;outline:0}.lvscr p{margin:0}.lvscr .btn{min-height:44px;justify-self:start}.lvscr>div{animation:lvin .22s ease-out}
.lvans{display:grid;gap:8px;max-width:460px}.lvans button{display:flex;justify-content:space-between;align-items:center;min-height:48px;padding:10px 16px;border:1px solid var(--line2);border-radius:12px;background:var(--panel);color:var(--ink);font:inherit;text-align:start;cursor:pointer}.lvans button:hover:not(:disabled){border-color:var(--brand)}.lvans button:disabled{opacity:1;color:var(--ink);cursor:default}.lvans .right{border-color:var(--ok);box-shadow:inset 0 0 0 1px var(--ok)}.lvans .wrong{border-color:var(--bad);box-shadow:inset 0 0 0 1px var(--bad)}
.lvlist{list-style:none;margin:0;padding:0;max-width:560px}.lvlist li{display:grid;grid-template-columns:minmax(0,1fr) auto 112px;gap:12px;align-items:center;min-height:56px;border-top:1px solid var(--line)}.lvlist li:last-child{border-bottom:1px solid var(--line)}.lvlist.two li{grid-template-columns:minmax(0,1fr) auto}.lvlist button{min-height:44px;border:1px solid var(--line2);border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;cursor:pointer}.lvlist button[aria-pressed=true]{background:color-mix(in srgb,var(--ok) 13%,var(--panel));border-color:color-mix(in srgb,var(--ok) 50%,transparent)}
.lvbar{height:10px;border-radius:9px;background:var(--line);overflow:hidden;max-width:560px}.lvbar i{display:block;height:100%;width:calc(var(--w)*100%);background:var(--fresh);transition:width .35s}
.lvscr ul.checks{border-top:1px solid var(--line);padding-top:14px}
@media(max-width:760px){.lvviews{grid-template-columns:minmax(0,1fr)}.lvwho{grid-template-columns:repeat(4,minmax(0,1fr));padding:8px}.lvwho button{position:relative;flex-direction:column;justify-content:center;gap:4px;padding:8px 2px;font-size:var(--text);text-align:center}.lvwho i{position:absolute;top:8px;inset-inline-end:12px}.lvlist li{grid-template-columns:minmax(0,1fr) auto 96px}}
@keyframes lvin{from{opacity:0;transform:translateY(4px)}}
@media(prefers-reduced-motion:reduce){.lvin,.lvscr>div{animation:none}.lvbar i,.lvweek button{transition:none}}`;
document.head.appendChild(css);
const DAYS = [['mon', 'Mon', 'Monday'], ['tue', 'Tue', 'Tuesday'], ['wed', 'Wed', 'Wednesday'], ['thu', 'Thu', 'Thursday'], ['fri', 'Fri', 'Friday'], ['sat', 'Sat', 'Saturday'], ['sun', 'Sun', 'Sunday']], SLOTS = [['morning', 'Morning'], ['afternoon', 'Afternoon'], ['evening', 'Evening']];
const birr = x => `${Math.round(x).toLocaleString('en-US')} birr`;
const chips = (k, title, opts, on) => opts.length > 1 ? `<fieldset><legend>${title}</legend><div class="frchips">${opts.map(([v, l]) => `<button type="button" data-k="${k}" data-v="${E(v)}" aria-pressed="${String(v === on)}">${E(l)}</button>`).join('')}</div></fieldset>` : '';

/* ---------- A tutor's page: plan your sessions ---------- */
const KEY = 'askolarPlan';       // kept while somebody logs in, then taken up again on the same tutor's page
const plan = (box, t, ask) => {
  const u = me(), av = t.availability || {}, free = DAYS.some(([d]) => (av[d] || []).length), first = String(t.full_name || '').split(' ')[0], rate = t.hour_rate == null ? null : +t.hour_rate;
  const ways = [['online', 'Online'], ['in_person', 'In person']].filter(([k]) => t[k] && !(k === 'in_person' && u && u.role !== 'parent')), subs = (t.subjects || []).map(s => [s, STEM.tutorLists.name(s)]);
  let p = { u: t.username, times: [], subject: (subs[0] || [''])[0], mode: (ways[0] || [''])[0], long: '1' };
  try { const o = JSON.parse(sessionStorage.getItem(KEY) || 'null'); if (o && o.u === t.username) p = { ...p, ...o }; } catch (e) {}
  if (free) p.times = p.times.filter(x => { const [d, s] = x.split(' '); return (av[d] || []).includes(s); });
  box.className = 'lvplan';
  box.innerHTML = `<h3>Plan your sessions</h3><p>${free ? 'Press the times that suit you every week.' : 'Press the times that suit you. The tutor tells you which ones work.'}</p>
    <div class="lvweek">${DAYS.map(([d, l, long]) => { const s = free ? av[d] || [] : SLOTS.map(x => x[0]); return `<div class="lvday${s.length ? '' : ' none'}" role="group" aria-label="${long}"><b>${l}</b>${SLOTS.map(([k, n]) => s.includes(k) ? `<button type="button" data-t="${d} ${k}">${n}</button>` : '<i aria-hidden="true"></i>').join('')}</div>`; }).join('')}</div>
    <div class="lvopts">${chips('subject', 'Subject', subs, p.subject)}${chips('mode', 'How', ways, p.mode)}${chips('long', 'Each session', [['1', '1 hour'], ['2', '2 hours']], p.long)}</div><div class="lvsum"><p aria-live="polite"></p></div>`;
  const out = box.querySelector('.lvsum p'), names = () => DAYS.flatMap(([d, , long]) => SLOTS.filter(([s]) => p.times.includes(d + ' ' + s)).map(([s]) => [long, s]));
  const draw = () => { box.querySelectorAll('[data-t]').forEach(b => b.setAttribute('aria-pressed', String(p.times.includes(b.dataset.t)))); box.querySelectorAll('[data-k]').forEach(b => b.setAttribute('aria-pressed', String(p[b.dataset.k] === b.dataset.v)));
    const h = p.times.length * +p.long;
    out.innerHTML = !h ? '<b>No time chosen yet</b><span>You can also ask without choosing.</span>' : `<b>${rate ? `${birr(rate * h)}` : rate === 0 ? 'Free' : h === 1 ? '1 hour' : h + ' hours'}</b><span>${rate == null ? 'a week. Agree on the price with the tutor.' : `a week, for ${h === 1 ? '1 hour' : h + ' hours'}`}</span><span class="lvtimes">${names().map(([d, s]) => `<span>${d} ${s}</span>`).join('')}</span>`; };
  box.querySelectorAll('[data-t]').forEach(b => b.onclick = () => { const x = b.dataset.t; p.times = p.times.includes(x) ? p.times.filter(y => y !== x) : [...p.times, x]; draw(); });
  box.querySelectorAll('[data-k]').forEach(b => b.onclick = () => { p[b.dataset.k] = b.dataset.v; draw(); });
  const go = document.createElement(u ? 'button' : 'a'); go.className = 'btn y lvgo'; go.textContent = u ? 'Ask for these times' : 'Log in and ask'; if (u) go.type = 'button'; else go.href = STEM.at.url('login');
  go.onclick = () => { if (u) { try { sessionStorage.removeItem(KEY); } catch (e) {} ask({ subject: p.subject, mode: p.mode, times: names().map(x => x.join(' ')).join(', ') + (p.times.length ? `, ${p.long === '1' ? '1 hour' : '2 hours'} each` : '') }); return; }
    try { sessionStorage.setItem(KEY, JSON.stringify(p)); sessionStorage.setItem('dscNext', 'tutor/' + t.username); } catch (e) {} };
  box.querySelector('.lvsum').appendChild(go); draw();
};

/* ---------- The list of tutors: side by side ---------- */
const week = av => `<span class="lvdays">${DAYS.map(([d, l]) => `<span class="${(av[d] || []).length ? 'on' : ''}">${l}</span>`).join('')}</span>`;
let picked = [];
const compare = (box, list) => {
  const grid = box.querySelector('.tgrid'), out = document.createElement('section'); out.className = 'lvcmp'; out.hidden = true; grid.before(out);
  picked = picked.filter(u => list.some(t => t.username === u));
  const draw = focus => { grid.querySelectorAll('.tcmp').forEach(b => { const on = picked.includes(b.dataset.u); b.setAttribute('aria-pressed', String(on)); b.disabled = !on && picked.length > 2; b.lastChild.textContent = on ? 'Chosen to compare' : 'Compare'; });
    const ts = picked.map(u => list.find(t => t.username === u)); out.hidden = !ts.length; out.dataset.n = ts.length; if (!ts.length) return;
    const rates = ts.map(t => t.hour_rate).filter(x => x != null).map(Number), low = rates.length > 1 && new Set(rates).size > 1 ? Math.min(...rates) : -1, row = (n, f) => `<tr><th scope="row">${n}</th>${ts.map(t => `<td>${f(t)}</td>`).join('')}</tr>`;
    out.innerHTML = `<h3 tabindex="-1">Compare tutors</h3>${ts.length < 2 ? '<p>Choose one more tutor to see them side by side.</p>' : ''}<table><thead><tr><td></td>${ts.map(t => `<th scope="col"><b>${E(t.full_name)}</b><button type="button" class="linkbtn" data-x="${E(t.username)}">Remove</button></th>`).join('')}</tr></thead><tbody>
      ${row('Price', t => t.hour_rate == null ? 'Ask the tutor' : +t.hour_rate === 0 ? '<span class="best">Free</span>' : `<span class="${+t.hour_rate === low ? 'best' : ''}">${birr(t.hour_rate)}</span> <small>an hour</small>`)}${row('Subjects', t => (t.subjects || []).map(s => `<span>${E(STEM.tutorLists.name(s))}</span>`).join(', '))}
      ${row('Grades', t => (t.grades || []).map(g => `<span>${E(g)}</span>`).join(', ') || '–')}${row('How', t => [t.online ? '<span>Online</span>' : '', t.in_person ? '<span>In person</span>' : ''].filter(Boolean).join(', '))}${row('Reviews', t => +t.reviews ? `★ ${t.stars} <small>(${+t.reviews})</small>` : 'New on Supademy')}${row('Free days', t => week(t.availability || {}))}
      ${row('', t => `<a class="btn sm" ${STEM.at.link('tutor/' + t.username)}>See the profile</a>`)}</tbody></table>`;
    out.querySelectorAll('[data-x]').forEach(b => b.onclick = () => { picked = picked.filter(u => u !== b.dataset.x); draw(true); });
    if (focus && ts.length > 1) out.querySelector('h3').focus({ preventScroll: true }); };
  grid.addEventListener('click', e => { const b = e.target.closest('.tcmp'); if (!b) return; const u = b.dataset.u; picked = picked.includes(u) ? picked.filter(x => x !== u) : [...picked, u].slice(0, 3); draw();
    if (picked.length === 2 && picked.includes(u)) out.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth', block: 'center' }); });
  new MutationObserver(() => draw()).observe(grid, { childList: true }); draw();
};

/* ---------- Compete: what is on, on one line of time ---------- */
const season = (box, all) => {
  const at = x => new Date(x).getTime(), now = Date.now(), day = 864e5, ph = STEM.competitionPhase;
  const kids = c => { const r = [c]; for (let n; (n = all.find(x => x.previous_id === r[r.length - 1].id)) && r.length < 9;) r.push(n); return r; };
  const rows = all.filter(c => !c.previous_id && c.status !== 'draft').map(c => ({ c, rounds: kids(c) })).filter(x => x.rounds.some(r => ph(r) !== 'past')).sort((a, b) => at(a.c.starts_at) - at(b.c.starts_at)).slice(0, 8);
  if (rows.length < 2) { box.remove(); return; }
  const ends = rows.flatMap(x => x.rounds.map(r => at(r.ends_at))), from = now - 5 * day, to = Math.min(now + 90 * day, Math.max(now + 21 * day, ...ends) + 2 * day), pc = x => Math.min(100, Math.max(0, (x - from) / (to - from) * 100));
  const step = Math.max(7, Math.ceil((to - from) / day / 6 / 7) * 7), ticks = []; for (let x = now + step * day; x < to - 3 * day; x += step * day) ticks.push(x);
  const date = x => STEM.fmt.date(new Date(x).toISOString(), { day: 'numeric', month: 'short' }), short = s => String(s || '').split(' · ').pop();
  box.innerHTML = `<h3>What is on, and when</h3><p>Press a competition to see its dates.</p><div class="lvtl"><div class="lvaxis" aria-hidden="true"><span style="inset-inline-start:${pc(now)}%;border:0">Today</span>${ticks.map(x => `<span style="inset-inline-start:${pc(x)}%">${E(date(x))}</span>`).join('')}</div>
    ${rows.map(({ c, rounds }, i) => `<div class="lvrow"><button type="button" aria-expanded="false" data-i="${i}"><span class="lvname"><b>${E(rounds.length > 1 ? String(c.title).split(' · ')[0] : c.title)}</b><small>${E(STEM.competitionWhen(rounds.find(r => ph(r) !== 'past')))}</small></span><span class="lvbars" aria-hidden="true">${rounds.map(r => { const a = pc(at(r.starts_at)), b = pc(at(r.ends_at)); return `<i class="${{ open: 'now', past: 'was' }[ph(r)] || ''}" style="inset-inline-start:${a}%;width:${Math.max(0, b - a)}%"></i>`; }).join('')}<span class="lvtoday" style="inset-inline-start:${pc(now)}%"></span></span></button></div>`).join('')}</div>`;
  box.querySelectorAll('.lvrow>button').forEach(b => b.onclick = () => { const was = b.getAttribute('aria-expanded') === 'true'; box.querySelectorAll('.lvin').forEach(x => x.remove()); box.querySelectorAll('.lvrow>button').forEach(x => x.setAttribute('aria-expanded', 'false')); if (was) return;
    const { c, rounds } = rows[+b.dataset.i], cur = rounds.find(r => ph(r) === 'open') || rounds.find(r => ph(r) === 'soon') || c; b.setAttribute('aria-expanded', 'true');
    b.insertAdjacentHTML('afterend', `<div class="lvin">${c.summary ? `<p>${E(c.summary)}</p>` : ''}<ol>${rounds.map(r => `<li><b>${E(rounds.length > 1 ? short(r.title) : r.subject || 'Any subject')}</b><small><span>${E(date(r.starts_at))}</span> – <span>${E(date(r.ends_at))}</span></small></li>`).join('')}</ol><p><a class="btn y" ${STEM.at.link('competition/' + cur.id)}>See the competition</a></p></div>`); });
};

/* ---------- One answer, seen by four people ---------- */
const WHO = [['student', 'Student', 'academy'], ['teacher', 'Teacher', 'user'], ['parent', 'Parent', 'users'], ['leader', 'School', 'school']];
const CAN = { student: ['Classes, courses and assignments', 'Timed exams marked straight away', 'Grades, feedback and a calendar'], teacher: ['Classes with codes students join', 'A question bank and exam builder', 'Marking, reports and CSV export'],
  parent: ['A family code links a parent to their child', 'Marks, attendance and report cards', 'A yes or no before a tutor is asked'], leader: ['Teachers, students and classes', 'Reports across the school', 'The school page and settings'] };
const views = box => {
  let who = 'student', ans = '', here = { you: true, hana: true, yusuf: false }; const seen = new Set(['student']), OPTS = ['Selam', 'reads', 'evening'], RIGHT = 'reads';
  box.className = 'lvviews'; box.innerHTML = `<div class="lvwho" role="tablist" aria-label="Whose screen">${WHO.map(([k, n, i]) => `<button type="button" role="tab" data-w="${k}">${ico(i)}<span>${n}</span><i hidden></i></button>`).join('')}</div><div class="lvscr" role="tabpanel" aria-live="polite"></div>`;
  const scr = box.querySelector('.lvscr'), mark = a => a ? (a === RIGHT ? 'Right' : 'Not right') : 'Not answered yet';
  const draw = focus => { const list = [['you', 'Your answer', mark(ans)], ['hana', 'Hana T.', 'Right'], ['yusuf', 'Yusuf K.', 'Not right']], n = Object.values(here).filter(Boolean).length, done = list.filter(x => x[2] !== 'Not answered yet').length, ok = list.filter(x => x[2] === 'Right').length;
    box.querySelectorAll('[data-w]').forEach(b => { const on = b.dataset.w === who; b.setAttribute('aria-selected', String(on)); b.tabIndex = on ? 0 : -1; b.querySelector('i').hidden = !ans || seen.has(b.dataset.w); });
    scr.innerHTML = `<div class="lvscr" style="padding:0;min-height:0">${{
      student: `<h3 tabindex="-1">Which word is the verb? “Selam reads every evening.”</h3><div class="lvans">${OPTS.map(o => `<button type="button" data-a="${o}"${ans ? ' disabled' : ''} class="${ans && o === RIGHT ? 'right' : ans === o ? 'wrong' : ''}"><span>${o}</span></button>`).join('')}</div>${ans ? `<p><b>${ans === RIGHT ? 'Right, and marked at once.' : 'Not this time. A verb says what somebody does.'}</b></p><div class="row"><button type="button" class="btn y" data-go="teacher">See what the teacher sees</button><button type="button" class="btn ghost" data-again>Answer again</button></div>` : '<p>Press an answer, then look at the other screens.</p>'}`,
      teacher: `<h3 tabindex="-1">Your class today</h3><p>The marks are in already. Press to change who is here.</p><ul class="lvlist">${list.map(([k, name, m]) => `<li><b>${name}</b><span>${m}</span><button type="button" data-h="${k}" aria-pressed="${here[k]}">${here[k] ? 'Here' : 'Away'}</button></li>`).join('')}</ul>`,
      parent: `<h3 tabindex="-1">Your child today</h3><ul class="lvlist two"><li><b>At school</b><span>${here.you ? 'Here' : 'Away'}</span></li><li><b>English quiz</b><span>${mark(ans)}</span></li></ul><p>A parent sees their own child, and nobody else’s.</p>`,
      leader: `<h3 tabindex="-1">The school today</h3><p><b>${n} of 3 students are here</b></p><div class="lvbar" style="--w:${n / 3}"><i></i></div><p><b>${ok} of ${done} answers are right</b></p><div class="lvbar" style="--w:${ok / done}"><i></i></div><p>The same numbers for every class, without asking anyone for a report.</p>` }[who]}</div>
      <ul class="checks">${CAN[who].map(x => `<li>${x}</li>`).join('')}</ul><p><small>An example class. Nothing is saved.</small></p>`;
    scr.querySelectorAll('[data-a]').forEach(b => b.onclick = () => { ans = b.dataset.a; seen.clear(); seen.add('student'); draw(true); });
    scr.querySelectorAll('[data-h]').forEach(b => b.onclick = () => { const k = b.dataset.h; here[k] = !here[k]; draw(); scr.querySelector(`[data-h=${k}]`).focus({ preventScroll: true }); });
    const go = scr.querySelector('[data-go]'), again = scr.querySelector('[data-again]'); if (go) go.onclick = () => pick(go.dataset.go, true); if (again) again.onclick = () => { ans = ''; draw(true); };
    if (focus) scr.querySelector('h3').focus({ preventScroll: true }); };
  const pick = (k, focus) => { who = k; seen.add(k); draw(focus); }, tabs = [...box.querySelectorAll('[data-w]')];
  tabs.forEach((b, i) => { b.onclick = () => pick(b.dataset.w); b.onkeydown = e => { const d = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key]; if (!d) return; e.preventDefault(); const x = tabs[(i + d + tabs.length) % tabs.length]; pick(x.dataset.w); x.focus(); }; });
  draw();
};
STEM.lively = { plan, compare, season, views, week };
})();
