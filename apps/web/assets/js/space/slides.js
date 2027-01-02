/* The sliding panel beside the title of the Learn, Tutors, Compete and Schools pages. Loaded by name (STEM.front in doors.js); the words are in lang/fronts-words.js.
   Each slide has a name that can be pressed. The panel turns by itself slowly, until somebody touches it, points at it or uses the keyboard; never with
   "less motion", with "save data", in a hidden tab or off the screen. All slides share one height, so the page never jumps.
   Tutors, courses and competitions are read as any visitor may read them. What is made up says "Example". */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, me = () => STEM.state.user, F = () => STEM.fronts;
const css = document.createElement('style');
css.textContent = `
.sls{background:var(--panel);color:var(--ink);border:1px solid var(--line2);border-radius:20px;box-shadow:0 1px 1px rgb(12 20 50/.06),0 14px 34px rgb(12 20 50/.09);text-align:start;overflow:hidden;min-width:0}
.slst{display:flex;border-bottom:1px solid var(--line2);background:var(--surface)}.slst button{position:relative;flex:1 1 0;min-width:0;min-height:50px;padding:6px 8px;border:0;background:none;color:var(--mut);font:inherit;font-size:.94rem;font-weight:600;line-height:1.2;cursor:pointer}
.slst button:hover{color:var(--ink)}.slst button[aria-selected=true]{color:var(--ink);background:var(--panel)}.slst button::after{content:"";position:absolute;inset:auto 0 -1px;height:3px;background:var(--fresh);transform:scaleX(var(--p,0));transform-origin:0 50%}[dir=rtl] .slst button::after{transform-origin:100% 50%}.slst button[aria-selected=true]::after{transform:scaleX(var(--p,1))}
.slst .slstop{flex:0 0 48px;color:var(--mut);display:grid;place-items:center}.slst .slstop::after{display:none}.slstop i{display:block;width:12px;height:13px;border:solid currentColor;border-width:0 4px}.slstop[aria-pressed=true] i{width:0;height:0;border-width:7px 0 7px 12px;border-color:transparent transparent transparent currentColor}
.slsb{display:grid}.slsb>div{grid-area:1/1;min-width:0;padding:clamp(18px,2.4vw,26px);opacity:0;visibility:hidden;transform:translateX(18px)}.slsb>div.on{opacity:1;visibility:visible;transform:none}
.sls h2{margin:0 0 4px;font-size:1.28rem;line-height:1.25;letter-spacing:-.01em}.sls .slp{margin:0 0 14px;color:var(--mut)}.sls .frpanel{border:0;padding:0;box-shadow:none;border-radius:0;background:none}.sls .btn{min-height:44px}
.slrow{display:flex;flex-wrap:wrap;gap:10px;align-items:center;margin:16px 0 0}.slex{display:inline-block;margin:0 0 10px;padding:3px 10px;border-radius:7px;background:var(--warnb);color:var(--warn);font-size:var(--text);font-weight:600}
.slcard .tcard{width:100%;max-width:none;margin:0;box-shadow:none}.slok{list-style:none;margin:14px 0 0;padding:0;display:flex;flex-wrap:wrap;gap:6px 18px;font-size:.94rem}.slok.col{display:grid;margin-top:18px;gap:10px}.slok li{display:flex;gap:8px;align-items:center}.slok .ico{width:17px;height:17px;flex:none;color:var(--fresh)}
.sllist{list-style:none;margin:0;padding:0}.sllist li{border-top:1px solid var(--line)}.sllist li:first-child{border-top:0}.sllist :is(a,button,.slr){display:grid;grid-template-columns:auto minmax(0,1fr) auto;gap:14px;align-items:center;width:100%;min-height:62px;padding:9px 0;border:0;background:none;color:inherit;font:inherit;text-align:start;text-decoration:none}.sllist button{cursor:pointer}
.sllist b{display:block;line-height:1.3}.sllist small{color:var(--mut);font-size:.92rem;line-height:1.4}.sllist a:hover b{text-decoration:underline;text-underline-offset:3px}.sllist .tile{width:44px;height:44px}.sllist .tile svg{width:24px;height:24px}
.sldays{display:grid;justify-items:center;width:52px;padding:7px 0 6px;border-radius:12px;background:color-mix(in srgb,var(--fresh) 13%,var(--panel));line-height:1.1}.sldays b{font-size:1.25rem}.sldays small{font-size:var(--small);color:var(--ink)}
.slask{border:1px solid var(--line2);border-radius:14px;padding:14px 16px}.slask p{margin:0}.slask+.slask{margin-top:12px}.slask small{color:var(--mut)}.slask.seen{border-color:var(--fresh);box-shadow:inset 0 0 0 1px var(--fresh)}
.sllab{display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,1fr);gap:16px;align-items:start}.sllab img{display:block;width:100%;height:auto;aspect-ratio:3/2;object-fit:cover;border:1px solid var(--line2);border-radius:14px;background:var(--surface)}.sllab p{margin:8px 0 0;color:var(--mut);font-size:.94rem}
.sllab ol{list-style:none;margin:0;padding:0;counter-reset:s}.sllab li button{display:grid;grid-template-columns:26px minmax(0,1fr);gap:10px;align-items:center;width:100%;min-height:48px;padding:6px 8px;border:0;border-radius:10px;background:none;color:inherit;font:inherit;font-size:.95rem;line-height:1.3;text-align:start;cursor:pointer}.sllab li button::before{counter-increment:s;content:counter(s);display:grid;place-items:center;width:26px;height:26px;border-radius:50%;background:color-mix(in srgb,var(--fresh) 13%,var(--panel));color:var(--ink);font-size:.84rem;font-weight:700}
.sllab li button:hover{background:color-mix(in srgb,var(--fresh) 7%,transparent)}.sllab li button[aria-pressed=true]{background:color-mix(in srgb,var(--fresh) 12%,var(--panel));font-weight:600}
.slcode{display:flex;gap:10px;margin:0}.slcode input{flex:1 1 0;min-width:0;min-height:50px;margin:0;padding:0 16px;border:1.5px solid var(--field);border-radius:12px;background:var(--panel);color:var(--ink);font-size:1.15rem;font-weight:600;letter-spacing:.08em;text-transform:uppercase}.slcode .btn{min-height:50px}.slmsg{margin:8px 0 0;color:var(--bad);min-height:1.4em}
.slweek{width:100%;border-collapse:separate;border-spacing:4px;table-layout:fixed;margin:0 -4px}.slweek :is(th,td){padding:0;background:none;border:0;text-align:center;font-weight:500;font-size:var(--text)}.slweek th{color:var(--mut)}.slweek tr>:first-child{width:52px}.slweek button{width:100%;min-height:46px;padding:4px 2px;border:0;border-radius:9px;background:var(--surface);color:var(--ink);font:inherit;line-height:1.15;cursor:pointer;overflow-wrap:anywhere}.slweek button:hover{background:color-mix(in srgb,var(--fresh) 10%,var(--panel))}.slweek button.on{background:color-mix(in srgb,var(--fresh) 24%,var(--panel));font-weight:600}
@media(max-width:560px){.slst button{font-size:var(--text);padding:6px 4px}.sllab{grid-template-columns:minmax(0,1fr)}.sllab img{aspect-ratio:2/1}.slst .slstop{flex-basis:44px}.slweek{border-spacing:3px}.slweek :is(th,td){font-size:var(--small)}.slweek button{padding:4px 0}.slweek tr>:first-child{width:40px}.slweek tr>:last-child{display:none}.sllab p{display:none}}
.sls .fbar.tall .fcell{flex-basis:45%}
@media (prefers-reduced-motion:no-preference){.slsb>div{transition:opacity .28s,transform .28s,visibility 0s .28s}.slsb>div.on{transition:opacity .28s,transform .28s}}`;
document.head.appendChild(css);

const calm = () => matchMedia('(prefers-reduced-motion:reduce)').matches || document.documentElement.hasAttribute('data-calm') || STEM.lowData.on();
const kept = {};      // which slide, and whether somebody has taken over: kept when a live update draws the page again
// list: [{ key, name, draw(box) }]. A slide whose draw() returns false is left out.
const slides = async (host, id, label, list) => {
  const st = kept[id] = kept[id] || { key: '', held: false }; host.removeAttribute('style');
  list = list.filter(Boolean); const box = document.createElement('section'); box.className = 'sls'; box.setAttribute('aria-roledescription', 'carousel'); box.setAttribute('aria-label', label);
  box.innerHTML = '<div class="slst" role="tablist"></div><div class="slsb"></div>'; host.replaceChildren(box); const bar = box.firstChild, body = box.lastChild, S = [], want = st.key, TURN = 8000; let i = 0, spent = 0;
  for (const x of list) { const d = document.createElement('div'); d.id = `sl-${id}-${x.key}`; d.setAttribute('role', 'tabpanel'); d.setAttribute('aria-label', x.name); d.inert = true; body.appendChild(d);
    let ok; try { ok = await x.draw(d); } catch (e) { console.warn('slide', x.key, e); ok = false; } if (ok === false) { d.remove(); continue; }
    const b = document.createElement('button'); b.type = 'button'; b.setAttribute('role', 'tab'); b.dataset.sl = x.key; b.textContent = x.name; b.setAttribute('aria-controls', d.id); bar.appendChild(b); S.push({ b, d, key: x.key }); if (S.length === 1) go(0); }
  if (!S.length) { host.hidden = true; return; } if (S.length < 2) { bar.remove(); return; }
  function go(k) { i = k; spent = 0; st.key = S[k].key; S.forEach((s, n) => { const on = n === k; s.d.classList.toggle('on', on); s.d.inert = !on; s.b.setAttribute('aria-selected', String(on)); s.b.tabIndex = on ? 0 : -1; s.b.style.removeProperty('--p'); }); }
  const back = S.findIndex(s => s.key === want); go(back > 0 ? back : 0);
  const stop = document.createElement('button'); stop.type = 'button'; stop.className = 'slstop'; stop.innerHTML = '<i aria-hidden="true"></i>'; const auto = !calm(); if (auto) bar.appendChild(stop);
  const hold = v => { const news = v !== st.held; st.held = v; stop.setAttribute('aria-pressed', String(v)); stop.setAttribute('aria-label', v ? 'Turn the slides by themselves' : 'Stop the slides'); S[i].b.style.removeProperty('--p'); if (news && STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }; hold(st.held); stop.onclick = e => { e.stopPropagation(); hold(!st.held); };
  S.forEach((s, k) => { s.b.onclick = () => { hold(true); go(k); }; s.b.onkeydown = e => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (!d) return; e.preventDefault(); hold(true); go((k + d + S.length) % S.length); S[i].b.focus(); }; });
  body.addEventListener('pointerdown', () => hold(true)); body.addEventListener('focusin', () => hold(true));
  // a swipe on a phone
  let x0 = null, y0 = 0; body.addEventListener('touchstart', e => { x0 = e.target.closest('input,.gplot') ? null : e.touches[0].clientX; y0 = e.touches[0].clientY; }, { passive: true });
  body.addEventListener('touchend', e => { if (x0 == null) return; const t = e.changedTouches[0], dx = t.clientX - x0; if (Math.abs(dx) > 50 && Math.abs(dx) > 2 * Math.abs(t.clientY - y0)) go(Math.max(0, Math.min(S.length - 1, i + (dx < 0 ? 1 : -1)))); x0 = null; }, { passive: true });
  if (!auto) return; let over = false, seen = false; box.addEventListener('pointerenter', e => { over = e.pointerType === 'mouse'; }); box.addEventListener('pointerleave', () => { over = false; });
  const io = new IntersectionObserver(es => { seen = es[es.length - 1].intersectionRatio > .5; }, { threshold: [0, .5, .51, 1] }); io.observe(box);
  const t = setInterval(() => { if (!box.isConnected) { clearInterval(t); io.disconnect(); return; } if (st.held || over || !seen || document.hidden || calm()) return;
    spent += 200; if (spent >= TURN) go((i + 1) % S.length); S[i].b.style.setProperty('--p', Math.min(1, spent / TURN).toFixed(3)); }, 200);
};

const daysTo = d => Math.max(0, Math.ceil((new Date(d) - Date.now()) / 864e5));
const head = (h, p) => `<h2>${h}</h2><p class="slp">${p}</p>`;
const ticks = (a, c = '') => `<ul class="slok${c}">${a.map(x => `<li>${ico('check')}<span>${x}</span></li>`).join('')}</ul>`;
const part = (d, cls) => { d.innerHTML = `<div class="${cls}"></div>`; return d.firstChild; };

/* ---------- Tutors: for parents and students ---------- */
const EXAMPLE = { username: '', full_name: 'Your tutor', headline: 'What this tutor teaches, in their own words', subjects: ['math', 'physics'], grades: [], online: true, in_person: true, areas: '', hour_rate: null, verified: true, reviews: 0, sessions: 0, availability: { mon: ['evening'], wed: ['evening'], sat: ['morning'] } };
const tutors = async (el, list) => { const T = STEM.tutorLists, host = el.querySelector('.slhost'); if (!host) return; let at = 0, said = '';
  const best = [...list].sort((a, b) => (!!b.verified - !!a.verified) || (+b.stars || 0) - (+a.stars || 0));
  await slides(host, 'tutors', 'Tutors', [
    { key: 'meet', name: 'Meet a tutor', draw(d) { const draw = () => { d.innerHTML = head('A checked tutor', 'This is what you see before you ask.') + (best.length ? `<div class="slcard">${T.card(best[at])}</div>` : `<span class="slex">Example</span><div class="slcard" inert>${T.card(EXAMPLE, false)}</div>`) +
        `${ticks(['ID seen in person', 'A reference was called', 'A parent says yes first'])}${best.length > 1 ? '<div class="slrow"><button type="button" class="btn ghost" data-nt>Show another tutor</button></div>' : best.length ? '' : '<p class="slp">Tutors appear here after the Supademy team checks them.</p>'}`;
        const b = d.querySelector('[data-nt]'); if (b) b.onclick = () => { at = (at + 1) % best.length; draw(); d.querySelector('[data-nt]').focus({ preventScroll: true }); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }; }; draw(); } },
    list.length > 1 && { key: 'match', name: 'Who can help', draw: d => { part(d, 'frmatch'); F().tutors(el, list); } },
    { key: 'parent', name: 'Parents decide', draw(d) { const draw = focus => { d.innerHTML = head('Nothing reaches a tutor before you say yes', 'Try it: a child asks for help, and you decide.') + `<span class="slex">Example</span>
        <div class="slask"><p><b>Your child asks</b></p><p>Maths, Grade 8, online, Saturday morning</p>${said ? '' : '<div class="slrow"><button type="button" class="btn y" data-y>Say yes</button><button type="button" class="btn ghost" data-n>Say no</button></div>'}</div>
        <div class="slask${said === 'yes' ? ' seen' : ''}" aria-live="polite"><p><b>The tutor sees</b></p><p>${said === 'yes' ? 'Maths, Grade 8, online, Saturday morning' : said ? 'Nothing. The request is closed.' : 'Nothing yet'}</p></div>${said ? '<div class="slrow"><button type="button" class="btn ghost" data-a>Try again</button></div>' : ''}`;
        const on = (q, v) => { const b = d.querySelector(q); if (b) b.onclick = () => { said = v; draw(true); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }; }; on('[data-y]', 'yes'); on('[data-n]', 'no'); on('[data-a]', ''); if (focus) d.querySelector('button').focus({ preventScroll: true }); }; draw(); } }
  ].filter(Boolean)); };

/* ---------- Learn ---------- */
const picOf = id => `assets/img/labs/${E(id)}-${document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light'}.webp`;
const learn = async el => { const host = el.querySelector('.slhost');
  if (!host) return F().learn(el);
  await slides(host, 'learn', 'Learn', [
    { key: 'choose', name: 'Subjects', draw: async d => { part(d, 'frpick'); await F().learn(el); return !d.firstChild.hidden; } },
    { key: 'inside', name: 'Inside a course', draw(d) { const c = F().courses().find(x => x.labs.length > 2); if (!c) return false; let at = 0; const labs = c.labs.slice(0, 5);
      d.innerHTML = head(E(c.title), E(c.goal)) + `<div class="sllab"><div class="slpic"></div><ol>${labs.map((l, i) => `<li><button type="button" data-i="${i}">${E(l.title)}</button></li>`).join('')}</ol></div><div class="slrow"><a class="btn y">Open this lab</a></div>`;
      const show = () => { const l = labs[at]; d.querySelector('.slpic').innerHTML = `${STEM.lowData.on() ? '' : `<img src="${picOf(l.id)}" alt="" width="480" height="320" loading="lazy" onerror="this.remove()">`}<p>${E(l.blurb || '')}</p>`; d.querySelectorAll('[data-i]').forEach((b, i) => b.setAttribute('aria-pressed', String(i === at))); d.querySelector('a.btn').outerHTML = `<a class="btn y" ${STEM.at.link(l.id)}>Open this lab</a>`; };
      d.querySelectorAll('[data-i]').forEach(b => b.onclick = () => { at = +b.dataset.i; show(); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); }); show(); } },
    { key: 'class', name: 'Your class', draw(d) { d.innerHTML = head('Have a code from your teacher?', 'Write it here to see the class before you join.') + `<form class="slcode"><input name="code" maxlength="8" autocomplete="off" autocapitalize="characters" spellcheck="false" aria-label="Class code"><button class="btn y">See the class</button></form><p class="slmsg" role="alert"></p>
        ${ticks(['Lessons, homework and exams in one place', 'Your marks, as soon as they are ready', 'Works on a phone'], ' col')}`;
      d.querySelector('form').onsubmit = e => { e.preventDefault(); const v = e.target.code.value.trim(); if (/^[A-Za-z0-9]{4,8}$/.test(v)) STEM.at.hash = 'join-' + v.toUpperCase(); else { d.querySelector('.slmsg').textContent = 'A class code has 4 to 8 letters and numbers.'; e.target.code.focus(); if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); } }; } }
  ]); };

/* ---------- Compete ---------- */
const compete = async (el, all) => { const host = el.querySelector('.slhost'), ph = STEM.competitionPhase, open = all.filter(c => ph(c) === 'open').sort((a, b) => new Date(a.ends_at) - new Date(b.ends_at)), soon = all.filter(c => ph(c) === 'soon').sort((a, b) => new Date(a.starts_at) - new Date(b.starts_at)), next = [...open, ...soon].slice(0, 4);
  await slides(host, 'compete', 'Compete', [
    { key: 'try', name: 'Try a question', draw: d => F().compete(part(d, 'frquiz'), []) },
    next.length && { key: 'next', name: open.length ? 'Open now' : 'Coming', draw(d) { d.innerHTML = head(open.length ? 'Enter before it closes' : 'Get ready for the next one', open.length ? 'The first to close is at the top.' : 'The first to open is at the top.') + `<ul class="sllist">${next.map(c => { const on = ph(c) === 'open', n = daysTo(on ? c.ends_at : c.starts_at);
      return `<li><a ${STEM.at.link('competition/' + c.id)}><span class="sldays"><b>${n}</b><small>${n === 1 ? 'day' : 'days'}</small></span><span><b>${E(c.title)}</b><small>${on ? 'to enter' : 'until it opens'}</small></span>${ico('arrow')}</a></li>`; }).join('')}</ul>`; } },
    { key: 'school', name: 'For your school', draw(d) { d.innerHTML = head('Every entry counts for your school', 'Students enter for their school, and the board adds it up.') + `<ul class="sllist">${[['users', 'Students', 'Enter alone or in a team'], ['edit', 'Teachers', 'Make a quiz for your own classes'], ['trophy', 'Schools', 'Host a competition for everybody']].map(([i, t, s]) => `<li><div class="slr"><span class="tile">${ico(i)}</span><span><b>${t}</b><small>${s}</small></span></div></li>`).join('')}</ul>
      <div class="slrow"><a class="btn y" ${STEM.at.link('schools')}>Find your school</a>${me() ? '' : `<a class="btn ghost" ${STEM.at.link('signup-teacher')} data-from="challenges">I am a teacher</a>`}</div>`; } }
  ].filter(Boolean)); };

/* ---------- Schools ---------- */
const WEEK = [['Maths', 'Biology', 'English', 'Physics', 'Maths'], ['English', 'Maths', 'History', 'Chemistry', 'Biology'], ['Physics', 'English', 'Maths', 'Sport', 'English'], ['History', 'Art', 'Chemistry', 'Maths', 'Physics']];
const schools = async (el) => { const host = el.querySelector('.slhost'); let pick = 'Maths';
  await slides(host, 'schools', 'Schools', [
    { key: 'page', name: 'School page', draw(d) { d.innerHTML = head('One page for the whole school', 'What everybody can find, without an account.') + `<ul class="sllist">${[['megaphone', 'Notices', 'News from the school'], ['calendar', 'Calendar', 'Terms, exams and events'], ['award', 'Check results', 'With the code from the school'], ['key', 'School login', 'For students, teachers and parents']].map(([i, t, s]) => `<li><div class="slr"><span class="tile">${ico(i)}</span><span><b>${t}</b><small>${s}</small></span></div></li>`).join('')}</ul>`; } },
    { key: 'week', name: 'Timetable', draw(d) { const draw = () => { d.innerHTML = head('The week, for every class', 'Press a lesson to see when it comes back.') + `<span class="slex">Example</span><table class="slweek"><thead><tr><td></td>${['Mon', 'Tue', 'Wed', 'Thu', 'Fri'].map(x => `<th scope="col">${x}</th>`).join('')}</tr></thead><tbody>${WEEK.map((r, i) => `<tr><th scope="row">${8 + i}:30</th>${r.map(x => `<td><button type="button" data-l="${x}" aria-pressed="${x === pick}" class="${x === pick ? 'on' : ''}">${x}</button></td>`).join('')}</tr>`).join('')}</tbody></table>`; };
        draw(); d.addEventListener('click', e => { const b = e.target.closest('[data-l]'); if (!b) return; pick = b.dataset.l; d.querySelectorAll('[data-l]').forEach(x => { x.classList.toggle('on', x.dataset.l === pick); x.setAttribute('aria-pressed', String(x.dataset.l === pick)); }); }); } },
    { key: 'marks', name: 'Marks', draw(d) { d.innerHTML = head('Parents see how it is going', 'Marks appear as soon as the teacher publishes them.') + '<span class="slex">Example</span><div class="slgraph"></div>'; const at = n => new Date(Date.now() - n * 864e5).toISOString();
      STEM.graph.line(d.lastChild, { title: 'Marks this term', label: 'Example of marks over a term', cls: 'bare', points: [[70, 58, 'First quiz'], [56, 64, 'Assignment'], [42, 61, 'Test'], [28, 72, 'Lab report'], [14, 78, 'Second quiz'], [3, 84, 'Exam']].map(([n, v, name]) => ({ at: at(n), value: v, name })) }); } }
  ]); };

/* ---------- The page for people who teach: what lessons could come to ---------- */
const teach = async (el) => { const box = el.querySelector('.frearn'); if (!box) return; const list = await Promise.resolve(store().tutorDirectory()).catch(() => []), rates = (list || []).map(t => +t.hour_rate).filter(x => x > 0).sort((a, b) => a - b);
  F().earn(box, rates.length ? Math.min(1000, Math.round(rates[rates.length >> 1] / 10) * 10) : 200); };
STEM.slides = { make: slides, tutors, learn, compete, schools, teach };
})();
