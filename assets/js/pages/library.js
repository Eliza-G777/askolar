/* Simulation library: well-known free simulations from other websites (PhET from the University of Colorado,
   Falstad's circuit simulator), all in one place. They need the internet. Our own labs work offline.
   The admin can add any of them to a subject with one click (it becomes an "outside simulation" lab). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const phet = (slug, title, subject, branch, blurb) => ({ id: 'phet-' + slug, url: `https://phet.colorado.edu/sims/html/${slug}/latest/${slug}_all.html`, title, subject, branch, blurb, source: 'PhET, University of Colorado Boulder' });
const LIB = [
  phet('circuit-construction-kit-dc', 'Circuit Construction Kit: DC', 'physics', 'Electricity', 'Build circuits with batteries, wires, bulbs, resistors and switches. Measure with a voltmeter and ammeter.'),
  phet('circuit-construction-kit-ac', 'Circuit Construction Kit: AC', 'physics', 'Electricity', 'Add capacitors, inductors and an AC source; watch current change direction.'),
  phet('ohms-law', 'Ohm’s Law', 'physics', 'Electricity', 'See how voltage and resistance change the current: V = IR.'),
  phet('faradays-law', 'Faraday’s Law', 'physics', 'Electricity', 'Move a magnet through a coil and light a bulb: electromagnetic induction.'),
  phet('coulombs-law', 'Coulomb’s Law', 'physics', 'Electricity', 'Change the charges and the distance and measure the electric force.'),
  phet('projectile-motion', 'Projectile Motion', 'physics', 'Mechanics', 'Fire objects from a cannon; change angle, speed, mass and air resistance.'),
  phet('forces-and-motion-basics', 'Forces and Motion: Basics', 'physics', 'Mechanics', 'Tug of war, friction and acceleration.'),
  phet('energy-skate-park-basics', 'Energy Skate Park: Basics', 'physics', 'Mechanics', 'Kinetic and potential energy on a skate ramp.'),
  phet('pendulum-lab', 'Pendulum Lab', 'physics', 'Mechanics', 'What changes the period of a pendulum? Length, mass, gravity.'),
  phet('masses-and-springs', 'Masses and Springs', 'physics', 'Mechanics', 'Hang masses on springs: Hooke’s law and oscillation.'),
  phet('gravity-and-orbits', 'Gravity and Orbits', 'physics', 'Mechanics', 'Move the Sun, Earth, Moon and a satellite and watch their orbits.'),
  phet('bending-light', 'Bending Light', 'physics', 'Waves and optics', 'Refraction, reflection and prisms with lasers.'),
  phet('geometric-optics', 'Geometric Optics', 'physics', 'Waves and optics', 'Lenses and mirrors: where does the image form?'),
  phet('wave-interference', 'Wave Interference', 'physics', 'Waves and optics', 'Water, sound and light waves meeting and interfering.'),
  { id: 'falstad-circuit', url: 'https://www.falstad.com/circuit/circuitjs.html', title: 'Falstad Circuit Simulator', subject: 'physics', branch: 'Electricity', blurb: 'An advanced circuit simulator like a real lab: transistors, logic gates, op-amps and an oscilloscope.', source: 'Paul Falstad' },
  phet('ph-scale', 'pH Scale', 'chemistry', 'Acids and bases', 'Test the pH of everyday liquids; add water and watch it change.'),
  phet('acid-base-solutions', 'Acid-Base Solutions', 'chemistry', 'Acids and bases', 'Strong and weak acids and bases, molecule by molecule.'),
  phet('balancing-chemical-equations', 'Balancing Chemical Equations', 'chemistry', 'Reactions', 'Balance equations by changing the coefficients.'),
  phet('reactants-products-and-leftovers', 'Reactants, Products and Leftovers', 'chemistry', 'Reactions', 'Limiting reactants with sandwiches and molecules.'),
  phet('build-a-molecule', 'Build a Molecule', 'chemistry', 'Organic chemistry', 'Join atoms into molecules and see them in 3D.'),
  phet('molecule-shapes', 'Molecule Shapes', 'chemistry', 'Organic chemistry', 'VSEPR: how bonds and lone pairs shape a molecule.'),
  phet('build-an-atom', 'Build an Atom', 'chemistry', 'Atoms', 'Protons, neutrons and electrons: make elements and ions.'),
  phet('concentration', 'Concentration', 'chemistry', 'Solutions', 'Dissolve solutes and change the concentration.'),
  phet('states-of-matter', 'States of Matter', 'chemistry', 'Particles', 'Heat and cool atoms; watch solids melt and liquids boil.'),
  phet('gas-properties', 'Gas Properties', 'chemistry', 'Particles', 'Pressure, volume and temperature of a gas.'),
  phet('natural-selection', 'Natural Selection', 'biology', 'Ecology', 'Bunnies, wolves and mutations: evolution in action.'),
  phet('gene-expression-essentials', 'Gene Expression Essentials', 'biology', 'Genetics', 'Make proteins from genes: transcription and translation.'),
  phet('neuron', 'Neuron', 'biology', 'Human body', 'Stimulate a neuron and watch the action potential travel.'),
  phet('graphing-quadratics', 'Graphing Quadratics', 'math', 'Functions', 'Explore y = ax² + bx + c, vertex and roots.'),
  phet('graphing-lines', 'Graphing Lines', 'math', 'Functions', 'Slope and intercept: y = mx + b.'),
  phet('function-builder', 'Function Builder', 'math', 'Functions', 'Put numbers through function machines and find the rule.'),
  phet('trig-tour', 'Trig Tour', 'math', 'Trigonometry', 'Sine, cosine and tangent on the unit circle.'),
  phet('vector-addition', 'Vector Addition', 'math', 'Modelling', 'Add vectors by components and by drawing.'),
  phet('calculus-grapher', 'Calculus Grapher', 'math', 'Calculus', 'Draw a curve and see its derivative and integral.'),
  phet('plinko-probability', 'Plinko Probability', 'math', 'Probability', 'Drop balls through pegs: the binomial distribution.'),
  phet('least-squares-regression', 'Least-Squares Regression', 'math', 'Modelling', 'Fit a line to data and see the correlation.'),
  phet('area-model-algebra', 'Area Model Algebra', 'math', 'Algebra', 'Multiply and factorise with area models.')
];
STEM.LIBRARY = LIB;
STEM.pages.push({
  name: 'library', match: r => r === 'library' ? {} : null,
  async render(el) {
    const admin = ui.isAdmin ? ui.isAdmin() : (STEM.state.user || {}).role === 'admin';
    const subs = STEM.state.subjects.filter(s => LIB.some(x => x.subject === s.id));
    el.innerHTML = ui.band('Simulation library', 'More free simulations from other websites, all in one place. They need the internet; our own labs also work offline.') + `<div class="band"><div class="wrap">
      <div class="row between"><div class="row tight"><input type="search" class="lq" placeholder="Search, e.g. circuit, acid, waves" aria-label="Search the library"><div class="chips lsub"><button class="on" data-s="">All</button>${subs.map(s => `<button data-s="${E(s.id)}" style="--c:${E(s.color)}">${E(s.name)}</button>`).join('')}</div></div>
      <span class="note">${navigator.onLine === false ? '⚠ You are offline: these need the internet.' : `${LIB.length} simulations`}</span></div>
      <div class="libgrid"></div><p class="note">PhET simulations are made by the University of Colorado Boulder and are free to use (CC-BY 4.0).</p></div></div>`;
    let sub = '';
    const have = id => STEM.state.labs.some(l => l.id === id);
    const draw = () => { const q = el.querySelector('.lq').value.toLowerCase().trim(), m = LIB.filter(x => (!sub || x.subject === sub) && (!q || (x.title + ' ' + x.blurb + ' ' + x.branch).toLowerCase().includes(q)));
      el.querySelector('.libgrid').innerHTML = m.map(x => { const s = ui.subj(x.subject); return `<article class="libcard" style="--c:${E(s.color)}"><small><i style="background:${E(s.color)}"></i>${E(s.name)} · ${E(x.branch)}</small><b>${E(x.title)}</b><p>${E(x.blurb)}</p><small class="muted">${E(x.source)}</small>
        <div class="row tight"><button class="btn y sm lopen" data-id="${E(x.id)}">Open here</button><a class="btn ghost sm" href="${E(x.url)}" target="_blank" rel="noopener">New tab ↗</a>${admin ? (have(x.id) ? '<span class="badge ok">In the labs</span>' : `<button class="btn ghost sm ladd" data-id="${E(x.id)}">Add to ${E(s.name)}</button>`) : ''}</div></article>`; }).join('') || '<p class="empty">Nothing matches.</p>';
      el.querySelectorAll('.lopen').forEach(b => b.onclick = () => { const x = LIB.find(y => y.id === b.dataset.id); const m = ui.modal(`<div class="row between"><h3>${E(x.title)}</h3><button class="btn ghost sm c">Close</button></div><div class="embed big"><iframe src="${E(x.url)}" title="${E(x.title)}" allowfullscreen sandbox="allow-scripts allow-same-origin allow-popups allow-forms"></iframe></div><p class="note">${E(x.source)}. <a href="${E(x.url)}" target="_blank" rel="noopener">Open in a new tab</a> if it does not load.</p>`, { wide: true }); m.el.classList.add('libmodal'); m.el.querySelector('.c').onclick = m.close; });
      el.querySelectorAll('.ladd').forEach(b => b.onclick = async () => { const x = LIB.find(y => y.id === b.dataset.id); try { await store().saveLab({ id: x.id, subject_id: x.subject, kind: 'embed', title: x.title, level: 'Grade 9–12', blurb: x.blurb, instructions: '', embed_url: x.url, position: 50, published: true, branch: x.branch }); await ui.loadSiteData(); STEM.renderNav(); ui.toast(`Added to ${ui.subj(x.subject).name}`); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } }); };
    el.querySelector('.lq').oninput = draw;
    el.querySelectorAll('.lsub button').forEach(b => b.onclick = () => { sub = b.dataset.s; el.querySelectorAll('.lsub button').forEach(x => x.classList.toggle('on', x === b)); draw(); });
    draw();
  }
});
})();
