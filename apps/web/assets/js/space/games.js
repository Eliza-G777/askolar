/* Mind games: the harness. A game is a small file in assets/js/games/ that says how to make a round and how to check it
   (contract I). STEM.games.open(id, { seed, day, box, count, onEnd }) plays rounds of one game; STEM.games.daily(box, { day }) plays the daily five.
   A round is { draw(el, submit), check(answer) -> true/false, answer: 'text', explain: 'text' }. The harness does the rest:
   progress, the answer and why, sound, buzz and a short celebration (each with a switch, and "less motion" is respected), the level that follows the person.
   Every round of a game is made from a seed, so the same day gives everybody the same five. Nothing here says a game makes anybody smarter. */
(() => {
const ui = STEM.ui, { E } = ui;
const G = STEM.games = STEM.games || {};
const LIST = [
  { id: 'reach', title: 'Reach the number', skill: 'Adding, subtracting and multiplying in your head' },
  { id: 'balance', title: 'Balance', skill: 'Solving equations by keeping both sides equal' },
  { id: 'estimate', title: 'How many, how big', skill: 'Estimating: a good guess quickly' },
  { id: 'graphs', title: 'Which graph is lying', skill: 'Reading data and spotting a misleading chart' },
  { id: 'prints', title: 'What does it print', skill: 'Following a short program in your head' },
  { id: 'grid', title: 'Logic grid', skill: 'Reasoning from clues, one step at a time' }];
G.list = LIST;
const reg = {};
G.define = (id, g) => { reg[id] = g; };
G.load = async id => { if (!reg[id]) await STEM.loadScript('assets/js/games/' + id + '.js'); if (!reg[id]) throw new Error('This game did not load'); return reg[id]; };

// numbers from a seed: the same seed gives the same rounds on every device
const hash = s => { let h = 2166136261; for (const c of String(s)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };
G.rng = seed => { let a = hash(seed) || 1; const r = () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  r.int = (lo, hi) => lo + Math.floor(r() * (hi - lo + 1)); r.pick = l => l[Math.floor(r() * l.length)]; r.shuffle = l => { const a2 = l.slice(); for (let i = a2.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a2[i], a2[j]] = [a2[j], a2[i]]; } return a2; }; return r; };
// the puzzle that follows a lab: a game for the subject of the lab (for the last step of Today)
G.puzzleFor = labId => { const x = (STEM.SIMS || []).find(y => y.id === labId), k = String((x && (x.subject || x.subject_id)) || '').toLowerCase(); return { physics: 'balance', chemistry: 'estimate', biology: 'graphs', math: 'reach', mathematics: 'reach', cs: 'prints', computing: 'prints', engineering: 'balance' }[k] || 'grid'; };
G.puzzleLink = labId => '#games/' + G.puzzleFor(labId);
G.today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };

// small things kept on this device
const get = (k, d) => { try { const v = localStorage.getItem('supademy.games.' + k); return v === null ? d : JSON.parse(v); } catch (e) { return d; } };
const put = (k, v) => { try { localStorage.setItem('supademy.games.' + k, JSON.stringify(v)); } catch (e) {} };
G.level = id => Math.min(3, Math.max(1, +get('lv.' + id, 1) || 1));
G.learn = (id, ok) => { const s = get('st.' + id, 0); let lv = G.level(id), n = ok ? (s > 0 ? s + 1 : 1) : (s < 0 ? s - 1 : -1);   // two right in a row: harder; two wrong: easier
  if (n >= 2 && lv < 3) { lv++; n = 0; } else if (n <= -2 && lv > 1) { lv--; n = 0; } put('lv.' + id, lv); put('st.' + id, n); };
G.fx = { get sound() { return !!(STEM.sound && STEM.sound.on); }, set sound(v) { if (STEM.sound) STEM.sound.set(!!v); put('buzz', !!v); }, get buzz() { return get('buzz', false); }, get cele() { return get('cele', true); }, set cele(v) { put('cele', !!v); } };
const still = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
const fx = kind => { try { if (STEM.sound && STEM.sound.on) STEM.sound.play(kind === 'ok' ? 'ding' : kind === 'bad' ? 'thud' : 'pop', 200); if (G.fx.buzz && navigator.vibrate) navigator.vibrate(kind === 'bad' ? [20, 40, 20] : 30); } catch (e) {} };
const sparkle = box => { if (!G.fx.cele || still()) return; const s = document.createElement('div'); s.className = 'gsparks'; s.setAttribute('aria-hidden', 'true'); s.innerHTML = Array.from({ length: 14 }, (_, i) => `<i style="--a:${i * 26}deg;--d:${40 + (i % 4) * 14}px;--c:${['var(--brand)', 'var(--gold,#f59e0b)', 'var(--fresh,#10b981)'][i % 3]}"></i>`).join(''); box.appendChild(s); setTimeout(() => s.remove(), 1100); };

const css = document.createElement('style');
css.textContent = `.gm{max-width:720px;margin:0 auto;display:grid;gap:14px;position:relative}.gm h2{margin:0}.gm .note{font-size:.9rem;margin:0;color:var(--mut)}.gm .gbar{height:8px;border-radius:999px;background:var(--line2);overflow:hidden}.gm .gbar i{display:block;height:100%;background:var(--brand)}
.gm .gcard{border:1px solid var(--line2);border-radius:16px;background:var(--panel);padding:16px;display:grid;gap:12px}.gm .grow{display:flex;flex-wrap:wrap;gap:10px;align-items:center}.gm button.gk{min-height:48px;min-width:48px;font:inherit;font-weight:600;border:1px solid var(--field);border-radius:12px;background:var(--panel);color:var(--ink);padding:8px 14px;cursor:pointer}
.gm button.gk[aria-pressed=true],.gm button.gk.on{background:var(--brand);color:var(--brand-ink,#fff);border-color:var(--brand)}.gm button.gk:disabled{opacity:.55;cursor:default}.gm input.gi{font:inherit;font-size:1.1rem;border:1px solid var(--field);border-radius:12px;background:var(--panel);color:var(--ink);padding:10px 12px;min-height:48px;width:9em}
.gm .gbig{font-size:1.6rem;font-weight:700;letter-spacing:.02em}.gm .gfb{border-radius:12px;padding:12px 14px;border:1px solid var(--line2);display:grid;gap:6px}.gm .gfb.ok{border-color:var(--fresh,#10b981)}.gm .gfb.bad{border-color:var(--red,#dc2626)}.gm pre{margin:0;font:15px/1.5 ui-monospace,Menlo,Consolas,monospace;white-space:pre-wrap;border:1px solid var(--line2);border-radius:10px;padding:10px 12px;background:var(--soft,var(--panel))}
.gm .glist{display:grid;gap:10px;grid-template-columns:repeat(auto-fill,minmax(min(100%,300px),1fr));list-style:none;margin:0;padding:0}.gm .glist a.gcard{color:inherit;text-decoration:none}.gm .gsw{display:flex;gap:8px;align-items:center;min-height:44px}
.gsparks{position:absolute;left:50%;top:40%;width:0;height:0;pointer-events:none}.gsparks i{position:absolute;width:9px;height:9px;border-radius:50%;background:var(--c);animation:gspark .9s ease-out forwards}@keyframes gspark{from{transform:rotate(var(--a)) translateY(0);opacity:1}to{transform:rotate(var(--a)) translateY(calc(var(--d) * -2));opacity:0}}`;
document.head.appendChild(css);

// play some rounds: specs = [{ id, level, seed }]; the harness shows one at a time
G.play = async (box, specs, o = {}) => {
  const games = await Promise.all(specs.map(s => G.load(s.id))); let i = 0, score = 0, stopped = false; const missed = [];
  const root = document.createElement('div'); root.className = 'gm'; box.replaceChildren(root);
  const next = () => {
    if (stopped) return; if (i >= specs.length) return end();
    const s = specs[i], g = games[i], meta = LIST.find(x => x.id === s.id) || {}, round = g.make(G.rng(s.seed), s.level);
    root.innerHTML = `<div><h2 data-noi18n>${E(STEM.i18n.t(o.title || meta.title || ''))}</h2><p class="note">${E(o.lead || 'It trains: ')}<span data-noi18n>${E(STEM.i18n.t(meta.skill || ''))}</span></p></div>
      <div class="gbar" role="progressbar" aria-valuemin="0" aria-valuemax="${specs.length}" aria-valuenow="${i}" aria-label="Rounds done"><i style="width:${100 * i / specs.length}%"></i></div><p class="note">Round ${i + 1} of ${specs.length}${o.daily ? ' · ' + E(meta.title) : ''}</p>
      <div class="gcard gplay"></div><div class="gout" aria-live="polite"></div>`;
    const play = root.querySelector('.gplay'), out = root.querySelector('.gout'); let done = false;
    round.draw(play, answer => {
      if (done) return; done = true; const ok = !!round.check(answer); if (ok) score++; else missed.push(s.id); G.learn(s.id, ok); fx(ok ? 'ok' : 'bad'); if (ok) sparkle(root);
      play.querySelectorAll('button,input').forEach(b => { b.disabled = true; });
      out.innerHTML = `<div class="gfb ${ok ? 'ok' : 'bad'}"><b>${ok ? 'Yes!' : 'Not this time.'}</b>${ok ? '' : `<span>The answer is <span data-noi18n>${E(round.answer)}</span>.</span>`}<span data-noi18n>${E(round.explain || '')}</span></div><div class="grow"><button type="button" class="btn y gnext">${i + 1 >= specs.length ? 'See how it went' : 'Next'}</button></div>`;
      const b = out.querySelector('.gnext'); b.focus(); b.onclick = () => { i++; next(); };
    });
    const first = play.querySelector('input,button:not(:disabled)'); if (first && o.focus !== false) try { first.focus({ preventScroll: true }); } catch (e) {}
  };
  const end = () => {
    const uniq = [...new Set(missed)].map(id => (LIST.find(x => x.id === id) || {}).skill).filter(Boolean);
    root.innerHTML = `<div class="gcard"><h2>${o.daily ? 'That is all for today' : 'Done'}</h2><p class="gbig">${score} of ${specs.length}</p><p>${missed.length ? 'To practise: ' + uniq.map(t => `<span data-noi18n>${E(t.toLowerCase())}</span>`).join('; ') + '.' : 'Every round was right.'}</p>
      <p class="note">This is practice for one skill, not a measure of how clever anybody is.${o.daily ? ' A new daily five comes tomorrow.' : ''}</p><div class="grow"><a class="btn ghost" href="#games">All games</a>${o.again ? '<button type="button" class="btn y gagain">Play again</button>' : ''}</div></div>`;
    sparkle(root); fx('done'); const a = root.querySelector('.gagain'); if (a) a.onclick = o.again; if (o.onEnd) o.onEnd({ score, total: specs.length, missed });
  };
  next(); return { el: root, stop() { stopped = true; } };
};
// open one game for five rounds (contract I)
G.open = async (id, o = {}) => {
  const seed = o.seed || (o.day || G.today()) + ':' + id, n = o.count || 5, lv = o.level || G.level(id), box = o.box || document.createElement('div');
  const specs = Array.from({ length: n }, (_, k) => ({ id, level: o.level || G.level(id), seed: seed + ':' + k }));
  return Object.assign(await G.play(box, specs, { title: (LIST.find(x => x.id === id) || {}).title, onEnd: o.onEnd, again: () => G.open(id, { ...o, seed: (o.day || G.today()) + ':' + id + ':' + Math.random().toString(36).slice(2, 6), box }) }), { box });
};
// the daily five: the same for everybody that day
G.dailySpecs = (day, level = G.level) => { const d0 = Math.floor(Date.UTC(+day.slice(0, 4), +day.slice(5, 7) - 1, +day.slice(8, 10)) / 864e5), ids = Array.from({ length: 5 }, (_, k) => LIST[(d0 + k) % LIST.length].id); return ids.map((id, k) => ({ id, level: level(id), seed: day + ':daily:' + k })); };
G.daily = (box, o = {}) => { const day = o.day || G.today(); return G.play(box, G.dailySpecs(day), { daily: true, onEnd: r => { put('day.' + day, r); if (G.report) G.report(day, r); if (o.onEnd) o.onEnd(r); } }); };
G.doneOn = day => get('day.' + day, null);
// a result that could not be sent (no internet, or not logged in) waits on this device and goes later
G.report = (day, r) => { const q = get('pending', []); if (!q.some(x => x.day === day)) q.push({ day, score: r.score }); put('pending', q); G.flush(); };
G.flush = async () => { const q = get('pending', []); if (!q.length || !STEM.state.user || (navigator.onLine === false)) return; let s; try { await STEM.arenaKit(); s = STEM.arenaCodeStore(); } catch (e) { return; }
  const rest = []; for (const x of q) { try { await s.saveGameDay(x.day, x.score); } catch (e) { if (!/too far|five rounds/i.test(String(e && e.message))) rest.push(x); } } put('pending', rest); };
window.addEventListener('online', () => { G.flush(); });

// the page: all the games, and the daily five
G.page = async (el, route) => {
  if (/^games\/(class|join|cup)$/.test(route || '')) return G[route.slice(6) + 'Page'](el);
  const m = /^games\/([a-z]+)$/.exec(route || '');
  el.innerHTML = ui.band('Mind games', 'Short games for one school skill each. They are practice, and you can stop any time.') + '<div class="band"><div class="wrap"><div class="gm gpage"></div></div></div>';
  const host = el.querySelector('.gpage');
  if (m) { if (!LIST.some(x => x.id === m[1])) { host.innerHTML = '<p>This game does not exist.</p><a class="btn" href="#games">All games</a>'; return; } try { await G.open(m[1], { box: host }); } catch (e) { host.innerHTML = `<p>${E(ui.err(e))}</p><a class="btn" href="#games">All games</a>`; } return; }
  const day = G.today(), done = G.doneOn(day);
  host.innerHTML = `<div class="gcard"><h2>Today’s five</h2><p>Five short rounds, the same for everybody today. About five minutes.</p>${done ? `<p class="gbig">${+done.score} of ${+done.total}</p><p class="note">That is all for today. A new five comes tomorrow.</p>` : '<div class="grow"><button type="button" class="btn y gdaily">Start today’s five</button></div>'}</div>
    <ul class="glist">${LIST.map(x => `<li><a class="gcard" href="#games/${x.id}"><b data-noi18n>${E(STEM.i18n.t(x.title))}</b><span class="note" data-noi18n>${E(STEM.i18n.t(x.skill))}</span><span class="note">Level ${G.level(x.id)} of 3 for you</span></a></li>`).join('')}</ul>
    <div class="gcard"><h3 style="margin:0">Sound and celebration</h3><label class="gsw"><input type="checkbox" class="gsnd"${G.fx.sound ? ' checked' : ''}> Sound and a small buzz on a phone</label><label class="gsw"><input type="checkbox" class="gcel"${G.fx.cele ? ' checked' : ''}> A short celebration after a right answer${still() ? ' (your device asks for less motion, so it stays off)' : ''}</label></div>
    <p class="grow"><a class="btn ghost" href="#games/join">Join my class’s round</a><a class="btn ghost" href="#games/class">Start a round for my class</a><a class="btn ghost" href="#games/cup">Cups</a></p>
    <p class="note">Games can help you practise one skill. Research does not show that they make you smarter in general, so we do not say so.</p>`;
  host.querySelector('.gsnd').onchange = e => { G.fx.sound = e.target.checked; }; host.querySelector('.gcel').onchange = e => { G.fx.cele = e.target.checked; };
  G.flush();
  const b = host.querySelector('.gdaily'); if (b) b.onclick = () => G.daily(host, { onEnd: () => {} });
};

// class against class: the teacher starts a round and shows the code; pupils type it and play five rounds; the board shows only the class total
const shell = (el, title, lead) => { el.innerHTML = ui.band(title, lead) + '<div class="band"><div class="wrap"><div class="gm gpage"></div></div></div>'; return el.querySelector('.gpage'); };
G.classPage = async el => {
  const host = shell(el, 'Class against class', 'Five minutes at the start of a lesson. The screen shows the total of the class, and never any one pupil.'), u = STEM.state.user;
  if (!u) { host.innerHTML = '<p>Log in as a teacher to start a round.</p><a class="btn y" href="#login">Log in</a>'; return; }
  await STEM.arenaKit(); const s = STEM.arenaCodeStore(); let classes = []; try { classes = (await STEM.store.listClasses()) || []; } catch (e) {}
  host.innerHTML = classes.length ? `<form class="gcard gcls"><label>Class<select name="c" class="gi" style="width:auto">${classes.map(c => `<option value="${E(c.id)}">${E(c.name)}</option>`).join('')}</select></label><div class="grow"><button class="btn y">Start a round</button></div><p class="note gmsg" aria-live="polite"></p></form><div class="gboard"></div>` : '<p>You have no class yet.</p>';
  const f = host.querySelector('form'); if (!f) return; let timer = null;
  f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.gmsg'); m.textContent = ''; try { const r = await s.startClassRound(f.c.value); board(r.code); } catch (x) { m.textContent = ui.err(x); } };
  const board = code => { clearInterval(timer); const box = host.querySelector('.gboard'); const draw = async () => { if (!box.isConnected) { clearInterval(timer); return; } const b = await ui_safe(() => s.classRoundBoard(code)); if (!b) return;
      const left = Math.max(0, Math.round((new Date(b.ends_at) - Date.now()) / 1000)); box.innerHTML = `<div class="gcard" style="text-align:center"><p class="note">Pupils go to Supademy, Mind games, Join my class’s round, and type</p><p class="gbig" style="font-size:3rem;letter-spacing:.15em" data-noi18n>${E(code)}</p><p class="gbig">${+b.total} points</p><p>${+b.players} ${b.players === 1 ? 'pupil has' : 'pupils have'} played · ${b.open ? `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')} left to join` : 'The round is over'}</p></div>`; if (!b.open) clearInterval(timer); };
    draw(); timer = setInterval(draw, 4000); STEM.onLeave && STEM.onLeave.push(() => clearInterval(timer)); };
};
const ui_safe = async f => { try { return await f(); } catch (e) { return null; } };
G.joinPage = async el => {
  const host = shell(el, 'Join my class’s round', 'Your teacher shows a code on the board. Type it here, and play five rounds.'), u = STEM.state.user;
  if (!u) { host.innerHTML = '<p>Log in first.</p><a class="btn y" href="#login">Log in</a>'; return; }
  await STEM.arenaKit(); const s = STEM.arenaCodeStore();
  host.innerHTML = '<form class="gcard"><label>Code<input class="gi" name="code" maxlength="6" autocapitalize="characters" autocomplete="off" spellcheck="false" style="text-transform:uppercase"></label><div class="grow"><button class="btn y">Play</button></div><p class="note gmsg" aria-live="polite"></p></form>';
  host.querySelector('form').onsubmit = async e => { e.preventDefault(); const code = e.target.code.value.trim().toUpperCase(), m = host.querySelector('.gmsg'); m.textContent = '';
    const b = await ui_safe(() => s.classRoundBoard(code)); if (!b) { m.textContent = 'This code is not a round of your class.'; return; } if (!b.open) { m.textContent = 'This round is over.'; return; }
    G.play(host, G.dailySpecs(b.seed_day).map((x, k) => ({ ...x, seed: code + ':' + k })), { title: b.class_name, lead: 'Your class’s round. It trains: ', onEnd: async r => { try { await s.sendClassScore(code, r.score * 20); } catch (x) { ui.toast(ui.err(x), 'bad'); } } }); };
};
G.cupPage = async el => {
  const host = shell(el, 'Cups', 'Classes are compared by the average of the pupils who played, so a small class has the same chance as a big one.'), u = STEM.state.user;
  await STEM.arenaKit(); const s = STEM.arenaCodeStore(); const [cl, sc] = await Promise.all([u ? ui_safe(() => s.classCup(0)) : [], ui_safe(() => s.schoolCup())]);
  host.innerHTML = `<div class="gcard"><h2>This week, in your school</h2>${(cl || []).length ? `<ul class="glist">${cl.map(x => `<li class="gcard"><b>${+x.place}. <span data-noi18n>${E(x.class_name)}</span></b><span class="note">Average ${+x.average} points · ${+x.rounds} round${x.rounds === 1 ? '' : 's'}</span></li>`).join('')}</ul>` : '<p class="note">No class has played five or more pupils in a round this week yet.</p>'}</div>
    <div class="gcard"><h2>Schools this season</h2>${(sc || []).length ? `<ul class="glist">${sc.map(x => `<li class="gcard"><b>${+x.place}. <span data-noi18n>${E(x.school_name)}</span></b><span class="note">Average ${+x.average} points · ${+x.classes} classes</span></li>`).join('')}</ul>` : '<p class="note">A school needs two classes with rounds to be on this list.</p>'}</div>`;
};
})();
