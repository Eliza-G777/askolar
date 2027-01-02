/* Lab quests. Everybody works in the same lab, but with numbers of their own, so a friend's answer does not help.
   The organizer's browser makes many versions from the rules below (the rules are public; the random numbers are not kept anywhere but in the database,
   where only the organizers can read them). Each version locks some settings, gives a goal, and leaves one slider that moves in steps, so the answer
   lies between two steps and has to be worked out from readings. Loaded by name (arena.js, arena-edit.js). Words: lang/arena-words.js.
     STEM.arenaQuests.LIST          [{ id, name }]
     STEM.arenaQuests.make(lab, n)  -> { given, answer, tolerance }
     STEM.arenaQuests.page(el, id)  the quest page of a round        STEM.arenaQuests.panel(host, c)  the organizer's panel */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, store = () => STEM.arenaCodeStore();
const css = document.createElement('style');
css.textContent = `
.aq{display:grid;gap:22px;grid-template-columns:minmax(0,1fr)}@media(min-width:1000px){.aq{grid-template-columns:minmax(0,1.5fr) minmax(0,1fr);align-items:start}}
.aq h1{margin:0 0 6px;font-size:clamp(1.6rem,3.6vw,2.3rem);line-height:1.1}.aqgoal{font-size:1.1rem;line-height:1.55;max-width:60ch;margin:10px 0 0}
.aqfix{list-style:none;margin:10px 0 0;padding:0;display:flex;flex-wrap:wrap;gap:4px 18px;color:var(--mut)}
.aqlab{border:1px solid var(--line);border-radius:14px;background:var(--panel);padding:10px;min-width:0;overflow:hidden}
.aqside{display:grid;gap:18px;min-width:0}.aqside h2{margin:0 0 8px;font-size:1.2rem}
.aqread table{width:100%;border-collapse:collapse;font-size:var(--text)}.aqread th,.aqread td{text-align:start;padding:8px 6px;border-top:1px solid var(--line2)}.aqread th{color:var(--mut);font-weight:600;border-top:0}
.aqread .row,.aqsend .row{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px;align-items:center}
.aqsend label{display:grid;gap:6px;margin-bottom:12px}.aqsend input,.aqsend textarea{width:100%;font:inherit;font-size:16px;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:10px 12px}
.aqres{margin-top:14px}.aqres b{display:block;font-size:1.1rem}
`;
document.head.appendChild(css);

const G = [9.8, 1.6, 3.7, 24.8], PLANET = ['Earth', 'the Moon', 'Mars', 'Jupiter'], MU = [.03, .3, .6], SURFACE = ['ice', 'a wooden floor', 'a rough road'];
const pick = (r, a) => a[Math.floor(r() * a.length)], between = (r, a, b, d = 0) => +(a + r() * (b - a)).toFixed(d), offStep = (x, step) => Math.abs(x / step - Math.round(x / step)) >= .2;
const num = s => { const m = /-?\d+(?:[.,]\d+)?/.exec(String(s || '').replace(',', '.')); return m ? parseFloat(m[0]) : NaN; };

// Each quest: the lab, its free slider, what the lab shows, and how to make one version. The answer is in the units of the free slider.
const QUESTS = {
  'pendulum-energy': { name: 'Pendulum: find the string length', free: { sel: '.len', min: .2, max: 3, step: .1, name: 'String length', unit: 'm' }, read: { sel: '.pm', name: 'Period', unit: 's' },
    make(r) { for (;;) { const i = Math.floor(r() * 4), g = G[i], amp = pick(r, [10, 15, 20]), T = between(r, 1.2, 3.4, 2), th = amp * Math.PI / 180, L = Math.pow(T / (2 * Math.PI * (1 + th * th / 16)), 2) * g;
        if (L >= .4 && L <= 2.8 && offStep(L, .1)) return { locked: [['.amp', amp], ['.pl', g]], goal: `On ${PLANET[i]} a pendulum released from ${amp}° should take ${T.toFixed(2)} s for one swing. Find the string length that does it.`, answer: +L.toFixed(3), tolerance: +(L * .06).toFixed(3), fixed: [`Planet: ${PLANET[i]}`, `Release angle: ${amp}°`] }; } } },
  'ohms-law': { name: 'Ohm’s law: find the voltage', free: { sel: '.v', min: 0, max: 12, step: .5, name: 'Voltage', unit: 'V' }, read: { sel: '.i', name: 'Current', unit: 'A' },
    make(r) { for (;;) { const R = between(r, 4, 30), V = between(r, 1.5, 11, 2), I = V / R; if (offStep(V, .5) && I >= .05) return { locked: [['.r', R]], goal: `The resistor is ${R} Ω. Find the voltage at which the ammeter shows ${I.toFixed(3)} A.`, answer: +V.toFixed(3), tolerance: .15, fixed: [`Resistor: ${R} Ω`] }; } } },
  'forces-motion': { name: 'Forces: find the push', free: { sel: '.f', min: 0, max: 200, step: 5, name: 'Your push', unit: 'N' }, read: { sel: '.ac', name: 'Acceleration', unit: 'm/s²' },
    make(r) { for (;;) { const m = between(r, 5, 30), i = Math.floor(r() * 3), a = between(r, .5, 3, 1), F = m * (a + MU[i] * 9.8); if (F <= 190 && offStep(F, 5)) return { locked: [['.m', m], ['.sf', i]], goal: `A box of ${m} kg stands on ${SURFACE[i]}. Find the push that makes it speed up by ${a.toFixed(1)} m/s² each second.`, answer: +F.toFixed(2), tolerance: Math.max(2, +(F * .04).toFixed(2)), fixed: [`Mass: ${m} kg`, `Surface: ${SURFACE[i]}`] }; } } },
  'optics-bench': { name: 'Lens: find the object distance', free: { sel: '.uu', min: 2, max: 60, step: .5, name: 'Object distance', unit: 'cm' }, read: { sel: '.o1', name: 'Image distance', unit: 'cm' },
    make(r) { for (;;) { const f = between(r, 6, 20, 1), u = between(r, 1.4 * f, 58, 2), v = f * u / (u - f); if (u <= 58 && offStep(u, .5) && Math.abs(Math.round(v * 2) / 2 - v) > 0 && v >= 5 && v <= 90) return { locked: [['.oe', 'convex'], ['.ff', f]], goal: `A convex lens has a focal length of ${f} cm. Find the object distance that puts the sharp image ${v.toFixed(1)} cm behind the lens.`, answer: +u.toFixed(3), tolerance: Math.max(1, +(u * .05).toFixed(2)), fixed: [`Lens: convex, f = ${f} cm`] }; } } },
};
const LIST = Object.entries(QUESTS).map(([id, q]) => ({ id, name: q.name }));
const rng = () => { const a = new Uint32Array(1); crypto.getRandomValues(a); return a[0] / 4294967296; };
const make = (lab, n) => { const q = QUESTS[lab]; if (!q) throw new Error('This lab has no quest yet'); const v = q.make(rng); return { n, answer: v.answer, tolerance: v.tolerance, given: { lab, locked: v.locked, free: q.free, read: q.read, goal: v.goal, fixed: v.fixed } }; };

/* ---------- the organizer's panel ---------- */
const panel = async (host, c) => {
  const s = store(), box = document.createElement('div'); box.className = 'aebox'; host.append(box);
  const q = QUESTS[c.lab_id], count = await safe(() => s.questCount(c.id), 0);
  box.innerHTML = D.panel('Lab quest', `${q ? `<p><b>${E(q.name)}</b></p>` : `<p class="note">Choose one of these labs on the Details page: ${LIST.map(x => E(x.name)).join('; ')}.</p>`}
    <p class="note">Every person gets numbers of their own, taken from versions you make here. ${count ? `<b>${count}</b> versions are ready.` : 'No versions yet.'} After someone has started, the versions can no longer change.</p>
    <div class="row"><label>How many <input class="aqn" type="number" min="10" max="200" value="60" style="width:6em"></label><button type="button" class="btn y sm aqmake"${q ? '' : ' disabled'}>Make the versions</button></div><p class="formmsg" aria-live="polite"></p>`, '', 'span2');
  const m = box.querySelector('.formmsg'); box.querySelector('.aqmake').onclick = async () => { const n = Math.max(10, Math.min(200, +box.querySelector('.aqn').value || 60)); m.textContent = 'Making…';
    try { await s.questVersionsSave(c.id, Array.from({ length: n }, (_, i) => make(c.lab_id, i + 1))); m.textContent = n + ' versions are saved.'; ui.toast('Saved'); } catch (e) { m.textContent = ui.err(e); } };
};

/* ---------- the quest page ---------- */
const page = async (el, id) => {
  const s = store(), back = `<a class="btn" href="#competition/${E(id)}">Back to the competition</a>`, no = (t, x) => { el.innerHTML = ui.band(E(t), E(x)) + `<div class="band"><div class="wrap">${back}</div></div>`; };
  const c = await safe(() => s.getCompetition(id), null), entry = c && await safe(() => s.myCompetitionEntry(id), null);
  if (!c || c.kind !== 'quest') return no('Not found', 'This is not a lab quest.'); if (!entry) return no(c.title, 'Join the competition first.');
  try { await s.startCompetition(id); } catch (e) { return no(c.title, ui.err(e)); }
  let my; try { my = await s.questMine(id); } catch (e) { return no(c.title, ui.err(e)); }
  const v = my.given, t0 = Date.now(); let readings = (my.last && my.last.readings) || [], pastes = 0, used = my.used, best = my.best;
  el.innerHTML = `<div class="band"><div class="wrap"><a class="acback" href="#competition/${E(id)}">${ico('arrow')} <span>${E(c.title)}</span></a><h1 data-noi18n>${E((QUESTS[v.lab] || {}).name || c.title)}</h1><p class="aqgoal" data-noi18n>${E(v.goal)}</p>
    <ul class="aqfix">${(v.fixed || []).map(x => `<li data-noi18n>${E(x)}</li>`).join('')}</ul></div></div>
    <div class="band"><div class="wrap aq"><div class="aqlab"><p class="empty">Loading the lab…</p></div><div class="aqside">
      <section class="aqread"><h2>Readings</h2><p class="note">Move <b data-noi18n>${E(v.free.name.toLowerCase())}</b> and take a reading each time. The answer lies between two steps of the slider, so you need at least three readings.</p><div class="aqtab"></div><div class="row"><button type="button" class="btn ghost aqtake">Take a reading</button><button type="button" class="btn ghost sm aqclear">Clear</button></div><p class="formmsg aqmsg" aria-live="polite"></p></section>
      <section class="aqsend"><h2>Your answer</h2><form><label><span data-noi18n>${E(v.free.name)} (${E(v.free.unit)})</span><input name="v" type="number" step="any" required inputmode="decimal"${used >= my.tries ? ' disabled' : ''}></label>
        <label>How did you find it? <small class="muted">Two sentences.</small><textarea name="note" rows="3" maxlength="600" required${used >= my.tries ? ' disabled' : ''}></textarea></label>
        <div class="row"><button class="btn y"${used >= my.tries ? ' disabled' : ''}>Send my answer</button><span class="note aqtries"></span></div></form><p class="aqbest note"></p><div class="aqres" aria-live="polite"></div></section></div></div></div>`;
  const $ = q => el.querySelector(q), lab = $('.aqlab');
  const sim = await STEM.loadSim(v.lab).catch(() => null); if (!el.isConnected) return; if (!sim || sim.lazy) { lab.innerHTML = '<p class="empty">The lab could not be loaded. Check the internet connection.</p>'; return; }
  lab.innerHTML = '<div class="simbody"></div>'; const b = lab.firstChild;
  try { const api = sim.mount(b) || {}; api.__el = b; STEM.activeSims = [api]; STEM.watchSims(STEM.activeSims); } catch (e) { console.error(e); lab.innerHTML = '<p class="empty">This lab could not start.</p>'; return; }
  const fire = (x, t) => x.dispatchEvent(new Event(t, { bubbles: true }));
  (v.locked || []).forEach(([sel, val]) => { const x = b.querySelector(sel); if (!x) return; x.value = String(val); fire(x, 'input'); fire(x, 'change'); x.disabled = true; });
  const fr = b.querySelector(v.free.sel); if (fr) { fr.min = v.free.min; fr.max = v.free.max; fr.step = v.free.step; if (+fr.value < v.free.min || +fr.value > v.free.max) fr.value = v.free.min; fire(fr, 'input'); }
  const tab = () => { $('.aqtab').innerHTML = readings.length ? `<table><thead><tr><th data-noi18n>${E(v.free.name)}</th><th data-noi18n>${E(v.read.name)}</th></tr></thead><tbody>${readings.map(r => `<tr><td data-noi18n>${r[0]} ${E(v.free.unit)}</td><td data-noi18n>${r[1]} ${E(v.read.unit)}</td></tr>`).join('')}</tbody></table>` : ''; };
  const tries = () => { $('.aqtries').textContent = used >= my.tries ? 'You have used all your tries.' : `${my.tries - used} of ${my.tries} tries left`; $('.aqbest').innerHTML = best != null ? `Best so far: <b>${+best} / 100</b>` : ''; };
  tab(); tries();
  $('.aqtake').onclick = () => { const x = fr && +fr.value, y = num((b.querySelector(v.read.sel) || {}).textContent); if (!(fr && isFinite(y))) { $('.aqmsg').textContent = 'The lab does not show a number yet. Wait a moment, and try again.'; return; }
    $('.aqmsg').textContent = ''; readings.push([x, y]); tab(); };
  $('.aqclear').onclick = () => { readings = []; tab(); };
  $('.aqsend textarea').addEventListener('paste', () => { pastes++; });
  $('.aqsend form').onsubmit = async e => { e.preventDefault(); const f = e.target, btn = f.querySelector('button'), res = $('.aqres'); btn.disabled = true; res.textContent = 'Checking…';
    try { const r = await s.questSend(id, { value: +f.v.value, readings, note: f.note.value, facts: { seconds: Math.round((Date.now() - t0) / 1000), runs: readings.length, pasted: pastes } });
      used = my.tries - r.tries_left; best = r.best; res.innerHTML = `<b>${r.hit ? 'Right, within the tolerance.' : 'Not close enough yet.'} This try: ${+r.score} / 100</b><p>${r.tries_left > 0 ? 'Take more readings near your answer, and try again.' : 'That was your last try.'}</p>`; tries(); btn.disabled = r.tries_left <= 0; if (r.tries_left <= 0) { f.v.disabled = f.note.disabled = true; } }
    catch (er) { res.textContent = ui.err(er); btn.disabled = false; } };
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};
STEM.arenaQuests = { LIST, QUESTS, make, page, panel };
})();
