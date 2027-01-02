/* Today (contract J): at most four steps and about twenty minutes, and a clear end: "Done for today".
   A card for the student's home (STEM.today.card) and a page, #today, where practice and the puzzle are done in place.
   LIVE: my_today and mark_today (20270225120000_supademy_today.sql); before that update the card does not show.
   DEMO: the same four steps made in this browser from the sample work. Words: lang/today-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, S = () => STEM.store;
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || e));
const today = () => new Date().toISOString().slice(0, 10);

/* ---------- the data layer ---------- */
/* @demo-only const demoToday = () => {}; */
const kept = () => { try { return JSON.parse(localStorage.getItem('supademyToday') || '{}'); } catch (e) { return {}; } };
const demoToday = async () => {
  const st = S(), d = today(), k = kept(), done = (k.day === d ? k.done : []) || [], prog = await st.myProgress().catch(() => []), att = await st.myAttempts().catch(() => []), exams = await st.listExams().catch(() => []);
  const steps = [], nu = st.nextUp ? await st.nextUp(4).catch(() => []) : [], due = nu.find(x => ['handin', 'lecture'].includes(x.kind));
  if (due) steps.push({ kind: 'due', title: due.title, minutes: due.kind === 'lecture' ? 40 : 20, link: due.link, done: false });
  const worst = att.slice().sort((a, b) => a.percent - b.percent).map(a => (exams.find(e => e.id === a.exam_id) || {}).subject_id).find(Boolean), last = prog.slice().sort((a, b) => String(b.last_at).localeCompare(String(a.last_at)))[0];
  const sub = worst || (last && (STEM.state.labs.find(l => l.id === last.lab_id) || {}).subject_id) || 'all';
  steps.push({ kind: 'practice', title: 'Three questions to practise', subject: sub, minutes: 5, link: '#today/practice/' + sub, done: done.includes('practice') });
  const t0 = new Date(); t0.setHours(0, 0, 0, 0); const touched = prog.find(p => +new Date(p.last_at) >= +t0 && (p.completed || p.seconds >= 60)), open = prog.filter(p => !p.completed).sort((a, b) => String(b.last_at).localeCompare(String(a.last_at)))[0];
  const lab = touched ? STEM.state.labs.find(l => l.id === touched.lab_id) : open ? STEM.state.labs.find(l => l.id === open.lab_id) : STEM.state.labs.find(l => l.published !== false && (sub === 'all' || l.subject_id === sub) && !prog.some(p => p.lab_id === l.id));
  if (lab) steps.push({ kind: 'lab', title: lab.title, minutes: 15, link: '#' + lab.id, done: !!touched });
  steps.push({ kind: 'puzzle', title: 'Today\'s puzzle', minutes: 3, link: '#today/puzzle', done: done.includes('puzzle') });
  return { day: d, steps, finished: steps.every(s => s.done), minutes: steps.filter(s => !s.done).reduce((t, s) => t + s.minutes, 0) };
};
const demoMark = async kind => { const k = kept(), d = today(); const done = k.day === d ? k.done || [] : []; if (!done.includes(kind)) done.push(kind); localStorage.setItem('supademyToday', JSON.stringify({ day: d, done })); };
/* @end-demo-only */
const api = () => { const st = S(); return { get: () => st.mode === 'live' ? st._space.rpc('my_today') : demoToday(), mark: k => st.mode === 'live' ? st._space.rpc('mark_today', { p_kind: k }) : demoMark(k) }; };

const STYLE = `.td{padding:16px;border:1px solid var(--line);border-radius:var(--r,12px);background:var(--card,#fff);margin-bottom:14px}.td h3{margin:0 0 4px;font-size:var(--read,16px)}.td .tds{margin:0 0 10px;font-size:var(--small,13px);color:var(--muted)}
.tdl{list-style:none;margin:0;padding:0;display:grid;gap:0}.tdl li{display:flex;align-items:center;gap:12px;padding:10px 0;border-top:1px solid var(--line2)}.tdl li:first-child{border-top:0}
.tdl .tk{flex:none;width:26px;height:26px;border-radius:50%;border:2px solid var(--line);display:grid;place-items:center}.tdl li.on .tk{background:var(--fresh,var(--accent));border-color:var(--fresh,var(--accent));color:#fff}.tdl .tk svg{width:15px;height:15px}
.tdl a{flex:1;text-decoration:none;color:inherit;display:grid;gap:1px}.tdl b{font-size:var(--text,14px)}.tdl small{font-size:var(--small,13px);color:var(--muted)}.tdl li.on b{text-decoration:line-through;text-decoration-thickness:1px}
.tdend{margin:10px 0 0;padding:12px;border-radius:10px;background:var(--tint);font-size:var(--text,14px)}.tdp{max-width:640px;margin:0 auto}.tdp .warea{margin-top:10px}
.tdq{font-size:var(--read,16px);margin:8px 0}.tdo{display:grid;gap:8px;margin:10px 0}.tdo button{text-align:start;min-height:44px}`;
const style = () => { if (!document.getElementById('tdcss')) { const s = document.createElement('style'); s.id = 'tdcss'; s.textContent = STYLE; document.head.appendChild(s); } };
const ICON = { due: 'file', practice: 'edit', lab: 'flask', puzzle: 'spark' };

const list = t => `<ul class="tdl">${t.steps.slice(0, 4).map(s => `<li class="${s.done ? 'on' : ''}"><span class="tk" aria-hidden="true">${s.done ? ico('check') : ''}</span><a href="${E(s.link)}"><b data-noi18n>${E(s.title)}</b><small>${E(({ due: 'Due soon', practice: 'Practice', lab: 'A lab', puzzle: 'A puzzle' })[s.kind] || '')} · <span data-noi18n>${s.minutes} min</span>${s.done ? ' · Done' : ''}</small></a></li>`).join('')}</ul>`;
const end = t => t.finished ? '<p class="tdend" role="status">Done for today. See you tomorrow.</p>' : '';

async function card(host) {
  let t; try { t = await api().get(); } catch (e) { if (!missing(e)) host.innerHTML = ''; return null; }
  if (!t || !t.steps || !t.steps.length) return null;
  style(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/today-words.js').catch(() => {});
  host.innerHTML = `<section class="td" aria-label="Today"><h3>Today</h3><p class="tds">${t.finished ? 'All done.' : `About <span data-noi18n>${t.minutes}</span> minutes. Four small steps.`}</p>${list(t)}${end(t)}</section>`;
  return t;
}

/* ---------- the puzzle of the day: a number pattern, the same for everybody on one day ---------- */
const seeded = n => () => (n = (n * 1664525 + 1013904223) % 4294967296) / 4294967296;
const puzzle = day => { const r = seeded(+day.replace(/-/g, '') % 1000003), pick = n => Math.floor(r() * n), type = pick(4);
  let seq, ans, why;
  if (type === 0) { const a = 2 + pick(8), d = 2 + pick(7); seq = [0, 1, 2, 3, 4].map(i => a + d * i); ans = a + d * 5; why = `Each number is ${d} more than the one before.`; }
  else if (type === 1) { const a = 1 + pick(3), m = 2 + pick(2); seq = [0, 1, 2, 3].map(i => a * m ** i); ans = a * m ** 4; why = `Each number is ${m} times the one before.`; }
  else if (type === 2) { const a = 1 + pick(4); seq = [0, 1, 2, 3, 4].map(i => (a + i) ** 2); ans = (a + 5) ** 2; why = 'These are square numbers: a number times itself.'; }
  else { const a = 1 + pick(3), b = 2 + pick(4); seq = [a, b]; for (let i = 2; i < 6; i++) seq.push(seq[i - 1] + seq[i - 2]); ans = seq[5] + seq[4]; seq = seq.slice(0, 6); why = 'Each number is the sum of the two before it.'; }
  const opts = new Set([ans]); while (opts.size < 4) { const o = ans + (pick(9) - 4) * (1 + pick(3)); if (o > 0 && o !== ans) opts.add(o); }
  const all = [...opts].sort((x, y) => ((x * 7919) % 13) - ((y * 7919) % 13)); return { seq, ans, why, opts: all }; };

async function view(el, { rest } = {}) {
  style(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/today-words.js').catch(() => {});
  const [kind, arg] = String(rest || '').split('/');
  el.innerHTML = ui.band('Today', 'A few small steps. When they are done, you are done.') + `<div class="band"><div class="wrap tdp">${ui.loading}</div></div>`;
  const box = el.querySelector('.tdp'), refresh = async () => { let t; try { t = await api().get(); } catch (e) { box.innerHTML = `<p class="empty">${E(missing(e) ? 'Today needs the latest database update. Ask the person who runs Supademy.' : ui.err(e))}</p>`; return null; } return t; };
  const t = await refresh(); if (!t) return;
  const back = `<p><a class="btn ghost sm" href="#today">Back to Today</a></p>`;
  if (kind === 'practice') {
    box.innerHTML = `${back}<div class="panel"><div class="pbody"><h3>Three questions to practise</h3><div class="wbox"><div class="warea"><button type="button" class="btn y">Start</button></div></div></div></div>`;
    await STEM.loadScript('assets/js/space/practice.js'); const wb = box.querySelector('.wbox'); wb.ondone = () => api().mark('practice').catch(() => {});
    const key = (STEM.practice.key && STEM.practice.key(arg)) || arg || 'all'; STEM.practice(wb, key === 'math' || ['physics', 'chemistry', 'biology'].includes(key) ? key : 'all'); return;
  }
  if (kind === 'puzzle') { const p = puzzle(today());
    box.innerHTML = `${back}<div class="panel"><div class="pbody"><h3>Today's puzzle</h3><p class="tdq">What number comes next?</p><p class="tdq" data-noi18n><b>${p.seq.join(', ')}, ?</b></p><div class="tdo">${p.opts.map(o => `<button type="button" class="btn ghost" data-o="${o}" data-noi18n>${o}</button>`).join('')}</div><p class="tdw" role="status" aria-live="polite"></p></div></div>`;
    box.querySelectorAll('[data-o]').forEach(b => b.onclick = () => { const ok = +b.dataset.o === p.ans; box.querySelectorAll('[data-o]').forEach(x => { x.disabled = true; if (+x.dataset.o === p.ans) x.classList.add('right'); });
      box.querySelector('.tdw').innerHTML = `<b>${ok ? 'Right!' : 'Not this time.'}</b> The next number is <span data-noi18n>${p.ans}</span>. ${E(p.why)}`; api().mark('puzzle').catch(() => {}); }); return; }
  box.innerHTML = `<section class="td" style="border:0;padding:0">${list(t)}${end(t)}</section>`;
}
STEM.today = { card, view, puzzle };
STEM.todayPage = view;
})();
