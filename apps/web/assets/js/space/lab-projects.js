/* Projects in any lab: an idea to start from, "Save project" for what is on the screen now, the projects this person made in this lab,
   and those their school has listed on it. Fetched when a lab page has started its first lab (pages/labs.js).
   The studios save their own data (labkit.js, K.projects); every other lab saves its settings, its readings and a picture. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const IDEAS = {
  'pendulum-energy': ['Build a clock that ticks once a second: find the string length, then make it from string and a stone and time 60 swings.', 'Would the same clock keep time on the Moon? Show how you would correct it.'],
  'projectile-motion': ['Design a goal kick that clears a 2 m wall and lands inside the box. Record the angles that work.', 'Find the best throwing angle with and without air resistance, and explain the difference.'],
  'forces-motion': ['Plan how to move a heavy crate across three floors. Which needs the least push, and why?', 'Design a safer school corridor floor from your friction readings.'],
  'ohms-law': ['Identify a mystery resistor from its graph and write how sure you are.', 'Choose the resistor that keeps an LED safe on a 9 V battery.'],
  'circuit-builder': ['Wire a room with two lamps so that one stays on when the other fails.', 'Compare series and parallel wiring for a string of holiday lights.'],
  'optics-bench': ['Design a simple magnifier for reading small print.', 'Find a lens that puts a sharp picture on a wall 2 m away.'],
  'electricity-maker': ['Plan a small power station for a village with a stream: how much water, how many turns, how many lamps?', 'Explain to a neighbour why power lines carry such a dangerous voltage.'],
  'machines-lab': ['Find five levers at home or at school, measure their arms and work out what each one gains.', 'Design a way to lift a 100 kg sack into a loft that one person can use, and give its numbers.'],
  'geometry-hands': ['Measure the height of a tree or a building with an angle and a rope, then check it a second way.', 'Lay out a perfect right-angled corner on the ground with a knotted rope, and show why it works.'],
  'ph-scale': ['Make a pH chart of ten things from your kitchen, with a guess first and a reason after.', 'Which soil is right for coffee? Find its pH and plan how to correct a field that is too acid.'],
  'titration-lab': ['Find how much acid is in vinegar and compare it with the label.', 'Write a method another class could follow to get your answer within 0.1 mL.'],
  'collision-theory': ['Explain with your own readings why food keeps longer in a fridge.', 'Find two ways to double the speed of a reaction and say which is cheaper.'],
  'reaction-mixer': ['Make a guide for telling four unlabelled solutions apart.', 'Record a reaction story: what you saw, the equation, and where it is used.'],
  'balance-equations': ['Write a one-page guide that teaches a younger student to balance equations.', 'Balance the reaction that burns charcoal in a stove, and work out the air it needs.'],
  'breathing-lab': ['Compare breathing at sea level, in Addis Ababa and on Ras Dashen, and advise a visiting runner.', 'Make a poster on what smoking does to one air sac, using your readings.'],
  'heart-detail': ['Explain one heartbeat in six labelled pictures.', 'Compare your own pulse at rest and after climbing stairs with what the lab shows.'],
  'nerve-muscle': ['Measure your class’s reaction time with a falling ruler and compare it with the reflex here.', 'Write safety advice for farm sprayers and explain what the poison does in the gap.'],
  'enzyme-lab': ['Find the best temperature and pH for one enzyme and explain what happens on each side.', 'Why does injera batter need a warm place? Use your graph to answer.'],
  'genetics-lab': ['Follow one trait through three generations of a family tree.', 'Test how close real numbers come to 3 to 1 with 10, 100 and 1,000 offspring.'],
  'cell-explorer': ['Build a model of a cell from things at home and explain each choice.', 'Compare a plant cell with a small farm: which part does which job?'],
  'membrane-diffusion': ['Explain why salted meat keeps, using your readings.', 'Plan an experiment with a potato and salt water, and predict its result here first.'],
  'predator-prey': ['Advise a park: how many hyenas can the antelope there support?', 'Show what one dry year does to both animals.'],
  'calculus-steps': ['Make a study sheet of five functions, each taken apart rule by rule.', 'Find two different ways to reach the same derivative.'],
  'calculus-motion': ['Describe a minibus trip with three graphs: distance, speed and acceleration.', 'Find the moment a moving object changes direction, and prove it.'],
  'advanced-calculus': ['Explain one limit to a friend with a picture and two sentences.', 'Show how many terms of a series are enough for three correct digits.'],
  'applied-math': ['Use mathematics to plan something real: a budget, a water tank or a field.', 'Compare two plans with one graph and recommend one.'],
  'graph-transformer': ['Draw a face or a logo from transformed graphs and list the equations.', 'Match a graph to a real curve: a bridge, an arch or a road.'],
  'unit-circle': ['Find the height of a flagpole or a tree with angles, and check it with a shadow.', 'Turn a wheel into a sine wave and explain the link.'],
  'dice-probability': ['Invent a dice game that is fair, and prove it with 1,000 rolls.', 'Test whether a “lucky” number comes up more often, and report what you find.']
};

/* ---------- What is on the screen, and putting it back ---------- */
const inputs = box => [...box.querySelectorAll('input, select, textarea')].filter(c => !/^(file|password|hidden|submit|button)$/.test(c.type) && !c.closest('.klog, .kproj'));
const key = (c, all) => { const n = c.name || (c.className || c.tagName).split(' ')[0]; return n + '#' + all.filter(x => (x.name || (x.className || x.tagName).split(' ')[0]) === n).indexOf(c); };
const groups = box => [...box.querySelectorAll('.kviews, .chips')];
const read = box => {
  const all = inputs(box), set = {}; all.forEach(c => { if (c.type === 'radio' ? c.checked : true) set[key(c, all)] = c.type === 'checkbox' || c.type === 'radio' ? c.checked : String(c.value).slice(0, 500); });
  const seen = [...box.querySelectorAll('.stat')].map(s => [s.querySelector('small'), s.querySelector('b')]).filter(([a, b]) => a && b && b.textContent.trim() && !/^–$|(…|\.\.\.)$/.test(b.textContent.trim())).slice(0, 8).map(([a, b]) => [a.textContent.trim().slice(0, 60), b.textContent.trim().slice(0, 60)]);
  return { set, picked: groups(box).map(g => [...g.querySelectorAll('button')].map((b, i) => b.classList.contains('on') || b.getAttribute('aria-pressed') === 'true' ? i : -1).filter(i => i >= 0)), read: seen };
};
const write = (box, d) => {
  if (!d) return;
  const isOn = b => b.classList.contains('on') || b.getAttribute('aria-pressed') === 'true';
  (Array.isArray(d.picked) ? d.picked : []).forEach((want, n) => { const g = groups(box)[n]; if (!g || !Array.isArray(want)) return; const bs = [...g.querySelectorAll('button')];
    want.forEach(i => { if (bs[i] && !isOn(bs[i])) bs[i].click(); });
    if (want.length) bs.forEach((b, i) => { if (b.isConnected && isOn(b) && !want.includes(i)) b.click(); }); });   // buttons that switch on and off by themselves
  for (const last of [false, true]) { const all = inputs(box); all.forEach(c => { const v = (d.set || {})[key(c, all)]; if (v === undefined) return;
    if (c.type === 'checkbox' || c.type === 'radio') { if (c.checked === !!v) return; c.checked = !!v; } else { if (c.value === v) return; c.value = v; }
    c.dispatchEvent(new Event('input', { bubbles: true })); c.dispatchEvent(new Event('change', { bubbles: true })); }); }   // twice: one choice can bring in another field
};

/* ---------- The part under each lab ---------- */
const row = p => `<li><span><a href="#project-${E(p.id)}"><b>${E(p.title)}</b></a> <small class="muted">${p.mine ? '' : `${E(p.owner)} · `}${ui.fmtDate(p.updated_at)}</small></span><span class="row tight">${p.listed ? '<span class="chip2">My school</span>' : ''}${p.is_public ? '<span class="chip2">Shared by link</span>' : ''}${!p.listed && !p.is_public ? '<span class="chip2">Draft</span>' : ''}</span></li>`;
const attach = (art, lab) => {
  const box = art.querySelector('.simbody'); if (!box || art.querySelector('.labproj')) return;
  const studio = !!box.querySelector('.kproj'), ideas = [...(IDEAS[lab.id] || []), ...((STEM.projectIdeas || {})[lab.id] || [])];
  const d = document.createElement('details'); d.className = 'labproj'; d.id = 'projects-' + lab.id;
  d.innerHTML = `<summary><span>Projects</span><small>Make something with this lab, keep it and share it</small></summary><div class="lpbody">
    ${ideas.length ? `<div><h4>Ideas to start from</h4><ul class="lpideas">${ideas.map(i => `<li>${E(i)}</li>`).join('')}</ul></div>` : ''}
    ${studio ? '<p class="note">Use <b>Save project</b> at the top of the lab. It keeps everything you built.</p>' : '<div class="kproj"></div><p class="note">A project keeps the settings of the lab, its readings, a picture and your notes.</p>'}
    <div class="lplists"></div></div>`;
  art.append(d);
  if (!studio) { const fresh = read(box); STEM.kit.projects(d, { kind: 'lab', lab: lab.id, defaultTitle: 'My project: ' + lab.title.slice(0, 80), getData: () => read(box), setData: v => write(box, v || fresh) }); }
  const lists = d.querySelector('.lplists');
  const draw = async () => {
    if (!STEM.state.user) { lists.innerHTML = ''; return; }
    let all; try { all = await store().labProjects(lab.id); } catch (e) { lists.innerHTML = `<p class="note">${E(ui.err(e))}</p>`; return; }
    const mine = all.filter(p => p.mine), others = all.filter(p => !p.mine), staff = ui.isStaff();
    lists.innerHTML = `<h4>My projects in this lab</h4>${mine.length ? `<ul class="plist">${mine.map(row).join('')}</ul>` : '<p class="note">None yet.</p>'}` +
      (others.length ? `<h4>${staff ? 'Projects of my students' : 'From my school'}</h4><ul class="plist">${others.map(row).join('')}</ul>` : '');
  };
  d.addEventListener('toggle', () => { if (d.open) draw(); });
  document.addEventListener('askolar:project', function again(e) { if (!d.isConnected) return document.removeEventListener('askolar:project', again); if (e.detail === lab.id && d.open) draw(); });
  let want = null; try { want = JSON.parse(sessionStorage.getItem('branaOpenProject') || 'null'); } catch (e) {}
  if (want && want.kind === 'lab' && want.lab_id === lab.id) d.open = true;
};
STEM.labProjects = { attach, read, write };
})();
