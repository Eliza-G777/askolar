/* The weekly goal (contract E): a ring of the seven days, one goal a person picks with one press, weeks in a row (one week off in four
   does not break it), and six fixed cheers from a parent or a class teacher. Counted from work that is already saved; nobody ticks boxes.
   Loaded by name from the student's home, the family page and the class pages. Words: lang/goal-words.js.
   LIVE: my_week, set_weekly_goal, send_cheer (20270215130000_supademy_weekly_goal.sql). Before that update the card does not show.
   DEMO: the same rules, counted in this browser from the sample work. */
(() => {
const ui = STEM.ui, { E } = ui, S = STEM.store;
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || e));
const CHEERS = ['Well done this week', 'I am proud of you', 'Keep going, you are doing well', 'Thank you for trying hard', 'That was a big step', 'See you at the next lab'];
const UNITS = { labs: ['lab', 'labs'], days: ['day', 'days'], minutes: ['minute', 'minutes'] };
const QUICK = [['labs', 3], ['days', 5], ['minutes', 60]];
const pl = (n, u) => n + ' ' + UNITS[u][n === 1 ? 0 : 1];

/* ---------- the data layer ---------- */
const live = () => { const { rpc } = S._space; return {
  myWeek: p => rpc('my_week', { p_person: p || null }),
  setWeeklyGoal: (unit, target) => rpc('set_weekly_goal', { p_unit: unit || '', p_target: target == null ? null : target }),
  sendCheer: (child, n) => rpc('send_cheer', { p_child: child, p_number: n }) }; };
/* @demo-only const demo = () => ({}); */
const demo = () => {
  const K = () => { const k = 'supademyGoal'; try { return JSON.parse(localStorage.getItem(k) || '{}'); } catch (e) { return {}; } }, W = o => { try { localStorage.setItem('supademyGoal', JSON.stringify(o)); } catch (e) { /* kept for this visit only */ } };
  const monday = (d = new Date()) => { const x = new Date(d); x.setHours(0, 0, 0, 0); x.setDate(x.getDate() - ((x.getDay() + 6) % 7)); return x; };
  const week = (act, m) => { const a = +m, b = a + 7 * 864e5, inw = act.filter(e => e.at >= a && e.at < b), labs = new Set(inw.filter(e => e.lab).map(e => e.lab));
    return { days: [...Array(7)].map((_, i) => inw.some(e => e.at >= a + i * 864e5 && e.at < a + (i + 1) * 864e5)), active: new Set(inw.map(e => Math.floor((e.at - a) / 864e5))).size, labs: labs.size, minutes: Math.round(inw.filter(e => e.lab).reduce((s, e) => s + (e.sec || 0), 0) / 60) }; };
  const done = (w, u) => u === 'labs' ? w.labs : u === 'minutes' ? w.minutes : w.active;
  const acts = async id => { const me = STEM.state.user, own = !id || id === me.id, t = v => +new Date(v || 0), out = [];
    const safe = async f => { try { return await f(); } catch (e) { return []; } };
    (await safe(() => own ? S.myProgress() : S.userProgress(id))).forEach(p => { if ((+p.seconds || 0) >= 60 || p.completed) out.push({ at: t(p.last_at), lab: p.lab_id, sec: +p.seconds || 0 }); });
    if (own) { (await safe(() => S.mySubmissions())).forEach(s => out.push({ at: t(s.submitted_at) })); (await safe(() => S.myAttempts())).forEach(s => out.push({ at: t(s.submitted_at || s.created_at) })); }
    return out.filter(e => e.at); };
  return {
    async myWeek(p) { const me = STEM.state.user, id = p || me.id, g = (K().goals || {})[id], a = await acts(id), m = monday(), cur = week(a, m);
      const back = i => week(a, new Date(+m - i * 7 * 864e5)), prev = [1, 2, 3, 4].map(back), ad = prev.reduce((s, w) => s + w.active, 0) / 4, al = prev.reduce((s, w) => s + w.labs, 0) / 4;
      const sug = al >= 2 ? { unit: 'labs', target: Math.min(30, Math.ceil(al)) } : { unit: 'days', target: Math.min(7, Math.max(2, Math.ceil(ad))) };
      const cheers = ((K().cheers || {})[id] || []).filter(c => c.at > +m - 7 * 864e5).sort((x, y) => y.at - x.at).map(c => ({ number: c.number, from: c.from, at: new Date(c.at).toISOString() }));
      const out = { person: id, goal: g || null, done: g ? done(cur, g.unit) : 0, unit: g ? g.unit : null, target: g ? g.target : null, days: cur.days, weeks_in_a_row: 0, minutes: cur.minutes, labs: cur.labs, suggest: sug, cheers, week_start: m.toISOString().slice(0, 10), mine: id === me.id };
      if (!g) return out;
      let s = done(cur, g.unit) >= g.target ? 1 : 0, gap = 99;
      for (let i = 1; i <= 52; i++) { if (done(back(i), g.unit) >= g.target) { s++; gap++; } else if (gap >= 3 && done(back(i + 1), g.unit) >= g.target) gap = 0; else break; }
      out.weeks_in_a_row = s; return out; },
    async setWeeklyGoal(unit, target) { const k = K(), id = STEM.state.user.id; k.goals = k.goals || {};
      if (!unit) delete k.goals[id]; else { const n = Math.round(+target), ok = unit === 'days' ? n >= 1 && n <= 7 : unit === 'labs' ? n >= 1 && n <= 30 : unit === 'minutes' && n >= 10 && n <= 2000; if (!ok) throw new Error('That goal is out of range'); k.goals[id] = { unit, target: n }; }
      W(k); return this.myWeek(); },
    async sendCheer(child, n) { const k = K(), u = STEM.state.user; if (!(n >= 1 && n <= 6)) throw new Error('Choose one of the six cheers');
      k.cheers = k.cheers || {}; const list = k.cheers[child] = k.cheers[child] || [];
      if (list.filter(c => c.by === u.id && c.at > Date.now() - 864e5).length >= 3) throw new Error('That is enough cheers for today');
      list.push({ number: n, from: u.role === 'parent' ? 'parent' : 'teacher', by: u.id, at: Date.now() }); W(k); } };
};
/* @end-demo-only */
let cache; const impl = () => cache || (cache = S.mode === 'live' ? live() : demo());

/* ---------- styles, once ---------- */
const STYLE = `.wg{padding:16px;border:1px solid var(--line);border-radius:var(--r,12px);background:var(--card,#fff);margin-bottom:14px}
.wg h3{margin:0 0 10px;font-size:var(--read,16px)}.wg small,.wg .wgs{font-size:var(--small,13px);color:var(--muted)}
.wgr{display:flex;gap:14px;align-items:center}.wgr svg{flex:none}.wgr .seg{stroke:var(--line2);fill:none}.wgr .seg.on{stroke:var(--fresh,var(--accent))}.wgr .seg.now{stroke-width:9}
.wgr b{font-size:var(--read,16px);display:block}.wgm{font-size:var(--text,14px);fill:var(--text-c,currentColor);font-weight:700}
.wgp{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0 0}.wgp button{flex:1 1 auto}.wgown{display:flex;gap:8px;flex-wrap:wrap;margin-top:10px;align-items:center}.wgown input,.wgown select{min-height:40px;font-size:var(--text,14px)}
.wgc{list-style:none;margin:12px 0 0;padding:0;display:grid;gap:6px}.wgc li{padding:8px 10px;border-left:3px solid var(--fresh,var(--accent));background:var(--tint);font-size:var(--text,14px)}
.wgc li small{display:block}.wgk{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}.wgk button{font-size:var(--small,13px)}.wg .wgmsg{margin:8px 0 0;min-height:1em}`;
const style = () => { if (!document.getElementById('wgcss')) { const s = document.createElement('style'); s.id = 'wgcss'; s.textContent = STYLE; document.head.appendChild(s); } };

const arc = (i, r = 40, c = 50) => { const a0 = (i / 7) * 2 * Math.PI - Math.PI / 2 + 0.09, a1 = ((i + 1) / 7) * 2 * Math.PI - Math.PI / 2 - 0.09, p = a => [c + r * Math.cos(a), c + r * Math.sin(a)].map(n => n.toFixed(1)).join(' ');
  return `M${p(a0)}A${r} ${r} 0 0 1 ${p(a1)}`; };
const ring = w => { const today = (new Date().getDay() + 6) % 7;
  return `<svg width="104" height="104" viewBox="0 0 100 100" role="img" aria-label="${E(w.days.filter(Boolean).length + ' of 7 days with work')}">${w.days.map((d, i) => `<path class="seg${d ? ' on' : ''}${i === today ? ' now' : ''}" stroke-width="7" stroke-linecap="round" d="${arc(i)}"/>`).join('')}
    <text x="50" y="${w.unit ? 52 : 56}" text-anchor="middle" class="wgm" data-noi18n>${w.unit ? E(w.done + '/' + w.target) : E(w.days.filter(Boolean).length + '/7')}</text>${w.unit ? `<text x="50" y="66" text-anchor="middle" font-size="11" fill="currentColor" opacity=".7">${E(UNITS[w.unit][1])}</text>` : ''}</svg>`; };

/* a choice of goal: one press for three of the usual ones, or a number of one's own */
const chooser = (box, w, save) => {
  const sg = w.suggest, isq = QUICK.some(([u, n]) => sg && u === sg.unit && n === sg.target);
  const opts = (sg && !isq ? [[sg.unit, sg.target, true]] : []).concat(QUICK.map(([u, n]) => [u, n, false]));
  box.innerHTML = `<p class="wgs">${sg ? 'Pick a goal for the week. We suggest ' + E(pl(sg.target, sg.unit)) + ', from your last four weeks.' : 'Pick a goal for the week.'}</p>
    <div class="wgp">${opts.map(([u, n, s]) => `<button type="button" class="btn ${s || (sg && sg.unit === u && sg.target === n) ? '' : 'ghost'} sm" data-u="${u}" data-n="${n}">${E(pl(n, u))}</button>`).join('')}<button type="button" class="btn ghost sm" data-own>My own</button></div>
    <form class="wgown" hidden><label class="wgs" for="wgn">Number</label><input id="wgn" type="number" min="1" max="2000" value="3" style="width:90px"><select aria-label="Unit"><option value="labs">labs</option><option value="days">days</option><option value="minutes">minutes</option></select><button class="btn sm" type="submit">Save</button></form>
    <p class="wgmsg wgs" role="status" aria-live="polite"></p>`;
  const msg = box.querySelector('.wgmsg'), go = async (u, n) => { msg.textContent = ''; try { await save(u, n); } catch (x) { msg.textContent = ui.err(x); } };
  box.querySelectorAll('[data-u]').forEach(b => b.onclick = () => go(b.dataset.u, +b.dataset.n));
  const f = box.querySelector('form'); box.querySelector('[data-own]').onclick = () => { f.hidden = !f.hidden; if (!f.hidden) box.querySelector('#wgn').focus(); };
  f.onsubmit = e => { e.preventDefault(); go(f.querySelector('select').value, +f.querySelector('input').value); };
};

/* the card. options: { person, name } (a child, for a parent or a teacher), the element to put it in */
async function card(host, o = {}) {
  let w; try { w = await impl().myWeek(o.person || null); } catch (e) { if (!missing(e)) host.innerHTML = ''; return null; }
  if (!w) return null;
  style(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/goal-words.js').catch(() => {});
  const mine = w.mine !== false && !o.person, who = o.name ? E(o.name) : '';
  const draw = () => {
    const see = w.unit ? `<div class="wgr">${ring(w)}<div><b data-noi18n>${E(pl(w.target, w.unit))} a week</b><span class="wgs">${w.done >= w.target ? 'Goal reached this week' : w.done ? 'Going well' : 'A new week. Start with anything you like.'}</span>
        <span class="wgs" style="display:block;margin-top:4px">${w.weeks_in_a_row ? E(w.weeks_in_a_row + (w.weeks_in_a_row === 1 ? ' week in a row' : ' weeks in a row')) : 'Weeks in a row start here'}</span>${mine ? '<button type="button" class="btn ghost sm" data-change style="margin-top:8px">Change goal</button>' : ''}</div></div>`
      : `<div class="wgr">${ring(w)}<div>${mine ? '<span class="wgs">The ring fills as you work.</span>' : '<span class="wgs">No goal yet.</span>'}</div></div>`;
    host.innerHTML = `<section class="wg" aria-label="${mine ? 'Your week' : who ? who + '’s week' : 'Week'}"><h3>${mine ? 'Your week' : who ? who + '’s week' : 'Their week'}</h3>${see}<div class="wgch"></div>
      ${(w.cheers || []).length ? `<ul class="wgc">${w.cheers.slice(0, 3).map(c => `<li>${E(CHEERS[c.number - 1] || '')}<small>From a ${c.from === 'parent' ? 'parent' : 'teacher'}</small></li>`).join('')}</ul>` : ''}
      ${o.cheer ? `<div class="wgk" role="group" aria-label="Send a cheer">${CHEERS.map((t, i) => `<button type="button" class="btn ghost sm" data-ch="${i + 1}">${E(t)}</button>`).join('')}</div><p class="wgmsg wgs" role="status" aria-live="polite"></p>` : ''}</section>`;
    const ch = host.querySelector('.wgch'), pick = () => chooser(ch, w, async (u, n) => { w = await impl().setWeeklyGoal(u, n); ui.toast('Saved'); draw(); });
    if (mine && !w.unit) pick();
    const c = host.querySelector('[data-change]'); if (c) c.onclick = () => { if (ch.firstElementChild) { ch.innerHTML = ''; } else pick(); };
    host.querySelectorAll('[data-ch]').forEach(b => b.onclick = async () => { const m = host.querySelector('.wgmsg'); try { await impl().sendCheer(o.person, +b.dataset.ch); m.textContent = 'Sent'; w = await impl().myWeek(o.person); } catch (x) { m.textContent = ui.err(x); } });
    if (STEM.i18n.lang !== 'en' && STEM.i18n.refresh) STEM.i18n.refresh();
  };
  draw(); return w;
}
STEM.weekGoal = { card, CHEERS, api: impl };
})();
