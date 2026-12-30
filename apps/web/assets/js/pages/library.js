/* Simulation library: well-known free simulations from other websites (PhET from the University of Colorado,
   Falstad's circuit simulator), all in one place. They need the internet. Our own labs work offline.
   The admin can add any of them to a subject with one click (it becomes an "outside simulation" lab). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const phet = (slug, title, subject, branch, blurb) => ({ id: 'phet-' + slug, url: `https://phet.colorado.edu/sims/html/${slug}/latest/${slug}_all.html`, title, subject, branch, blurb, source: 'PhET Interactive Simulations, University of Colorado Boulder', license: 'CC BY 4.0' });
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
  phet('area-model-algebra', 'Area Model Algebra', 'math', 'Algebra', 'Multiply and factorise with area models.'),
  // Supademy 2.0: more open-source labs, every one checked against PhET's list of HTML5 simulations
  phet('capacitor-lab-basics', 'Capacitor Lab: Basics', 'physics', 'Electricity', 'Charge a capacitor and change the plates: capacitance and stored energy.'),
  phet('charges-and-fields', 'Charges and Fields', 'physics', 'Electricity', 'Place charges and map the electric field and the voltage around them.'),
  phet('balloons-and-static-electricity', 'Balloons and Static Electricity', 'physics', 'Electricity', 'Rub a balloon on a sweater and see the charges move.'),
  phet('resistance-in-a-wire', 'Resistance in a Wire', 'physics', 'Electricity', 'Length, area and material: what sets a wire’s resistance?'),
  phet('magnets-and-electromagnets', 'Magnets and Electromagnets', 'physics', 'Electricity', 'Build an electromagnet and compare it with a bar magnet.'),
  phet('generator', 'Generator', 'physics', 'Electricity', 'Spin a turbine to make electricity, like a hydro power station.'),
  phet('energy-forms-and-changes', 'Energy Forms and Changes', 'physics', 'Energy', 'Follow energy as it changes form: heat, light, motion, electricity.'),
  phet('energy-skate-park', 'Energy Skate Park', 'physics', 'Energy', 'Build tracks, add friction and graph kinetic, potential and thermal energy.'),
  phet('friction', 'Friction', 'physics', 'Mechanics', 'Rub two surfaces and watch the atoms heat up.'),
  phet('hookes-law', 'Hooke’s Law', 'physics', 'Mechanics', 'Stretch springs and find the spring constant.'),
  phet('collision-lab', 'Collision Lab', 'physics', 'Mechanics', 'Crash balls together: momentum and elastic or inelastic collisions.'),
  phet('gravity-force-lab', 'Gravity Force Lab', 'physics', 'Mechanics', 'Change the masses and the distance and measure the force of gravity.'),
  phet('keplers-laws', 'Kepler’s Laws', 'physics', 'Space', 'Draw orbits and test Kepler’s three laws.'),
  phet('my-solar-system', 'My Solar System', 'physics', 'Space', 'Design your own system of planets and moons.'),
  phet('greenhouse-effect', 'The Greenhouse Effect', 'physics', 'Space', 'How greenhouse gases and clouds change Earth’s temperature.'),
  phet('under-pressure', 'Under Pressure', 'physics', 'Fluids', 'Pressure in air and water, with different liquids and shapes.'),
  phet('density', 'Density', 'physics', 'Fluids', 'Why do some blocks float and others sink?'),
  phet('buoyancy', 'Buoyancy', 'physics', 'Fluids', 'Measure the buoyant force on objects in liquids: Archimedes’ principle.'),
  phet('wave-on-a-string', 'Wave on a String', 'physics', 'Waves and optics', 'Wiggle a string: amplitude, frequency, damping and tension.'),
  phet('waves-intro', 'Waves Intro', 'physics', 'Waves and optics', 'Water, sound and light waves for beginners.'),
  phet('sound-waves', 'Sound Waves', 'physics', 'Waves and optics', 'See and hear sound: pitch, loudness and how it travels.'),
  phet('color-vision', 'Color Vision', 'physics', 'Waves and optics', 'Mix red, green and blue light and see what the eye sees.'),
  phet('fourier-making-waves', 'Fourier: Making Waves', 'physics', 'Waves and optics', 'Build any wave from sine waves.'),
  phet('blackbody-spectrum', 'Blackbody Spectrum', 'physics', 'Modern physics', 'The colour of hot objects, from a lamp to the Sun.'),
  phet('models-of-the-hydrogen-atom', 'Models of the Hydrogen Atom', 'physics', 'Modern physics', 'From Bohr to Schrödinger: test each model against experiment.'),
  phet('rutherford-scattering', 'Rutherford Scattering', 'physics', 'Modern physics', 'Fire alpha particles at gold atoms and discover the nucleus.'),
  phet('isotopes-and-atomic-mass', 'Isotopes and Atomic Mass', 'chemistry', 'Atoms', 'Add neutrons to make isotopes and find the average atomic mass.'),
  phet('build-a-nucleus', 'Build a Nucleus', 'chemistry', 'Atoms', 'Build nuclei and watch the unstable ones decay.'),
  phet('molarity', 'Molarity', 'chemistry', 'Solutions', 'Change the solute and the water: moles per litre.'),
  phet('beers-law-lab', 'Beer’s Law Lab', 'chemistry', 'Solutions', 'Shine light through solutions and measure what is absorbed.'),
  phet('molecule-polarity', 'Molecule Polarity', 'chemistry', 'Bonding', 'Electronegativity, bond dipoles and polar molecules.'),
  phet('molecules-and-light', 'Molecules and Light', 'chemistry', 'Bonding', 'Shine microwaves, infrared and UV on molecules and see them respond.'),
  phet('atomic-interactions', 'Atomic Interactions', 'chemistry', 'Particles', 'The forces between two atoms as they come close.'),
  phet('diffusion', 'Diffusion', 'chemistry', 'Particles', 'Particles spreading out: temperature, mass and size.'),
  phet('gases-intro', 'Gases Intro', 'chemistry', 'Particles', 'Pump gas into a box and explore pressure, volume and temperature.'),
  phet('ph-scale-basics', 'pH Scale: Basics', 'chemistry', 'Acids and bases', 'Is it an acid or a base? Test drinks, soap and more.'),
  phet('fractions-intro', 'Fractions: Intro', 'math', 'Number', 'See fractions as parts of shapes and on a number line.'),
  phet('fractions-equality', 'Fractions: Equality', 'math', 'Number', 'Find fractions that are equal.'),
  phet('number-line-integers', 'Number Line: Integers', 'math', 'Number', 'Negative numbers on a number line, with temperatures and money.'),
  phet('ratio-and-proportion', 'Ratio and Proportion', 'math', 'Number', 'Move two hands to keep a ratio, and hear when you are right.'),
  phet('unit-rates', 'Unit Rates', 'math', 'Number', 'Shopping, racing and the price of one.'),
  phet('equality-explorer', 'Equality Explorer', 'math', 'Algebra', 'Balance a scale to solve equations.'),
  phet('expression-exchange', 'Expression Exchange', 'math', 'Algebra', 'Collect like terms with coins and variables.'),
  phet('graphing-slope-intercept', 'Graphing Slope-Intercept', 'math', 'Functions', 'Slope and y-intercept, step by step.'),
  phet('curve-fitting', 'Curve Fitting', 'math', 'Modelling', 'Fit lines and curves to data points.'),
  phet('center-and-variability', 'Center and Variability', 'math', 'Probability', 'Mean, median and spread with kicked balls.'),
  phet('projectile-data-lab', 'Projectile Data Lab', 'math', 'Probability', 'Launch many projectiles and study the data.'),
  phet('area-builder', 'Area Builder', 'math', 'Geometry', 'Build shapes and find their area and perimeter.'),
  phet('quadrilateral', 'Quadrilateral', 'math', 'Geometry', 'Move the corners and discover the properties of quadrilaterals.')
];
STEM.LIBRARY = LIB;
// Supademy 2.0: every library simulation also appears in its subject, under its topic, as an open-source lab
// (an admin can still hide or change one in Admin → Labs; one already added by hand is not added twice)
const slug = u => (/\/sims\/html\/([^/]+)\//.exec(u || '') || [])[1] || u;
// grade levels for the open-source labs (most fit grades 9 to 12)
const HIGH = ['calculus-grapher', 'curve-fitting', 'least-squares-regression', 'models-of-the-hydrogen-atom', 'blackbody-spectrum', 'rutherford-scattering', 'fourier-making-waves', 'beers-law-lab', 'molecule-polarity', 'gene-expression-essentials', 'circuit-construction-kit-ac', 'build-a-nucleus'];
const LOW = ['fractions-intro', 'fractions-equality', 'number-line-integers', 'area-builder', 'unit-rates', 'ratio-and-proportion', 'balloons-and-static-electricity', 'waves-intro', 'gases-intro', 'ph-scale-basics', 'density', 'forces-and-motion-basics', 'energy-skate-park-basics', 'color-vision'];
const LEVEL = sl => HIGH.includes(sl) ? 'Grade 11–12' : LOW.includes(sl) ? 'Grade 7–9' : 'Grade 9–12';
STEM.openLabs = (labs, subjects) => {
  const urls = new Set(labs.filter(l => l.kind === 'embed').map(l => slug(l.embed_url)));
  return LIB.filter(x => subjects.some(s => s.id === x.subject) && !labs.some(l => l.id === x.id) && !urls.has(slug(x.url)))
    .map((x, i) => ({ id: x.id, subject_id: x.subject, kind: 'embed', embed_url: x.url, title: x.title, level: x.level || LEVEL(slug(x.url)), blurb: x.blurb, branch: x.branch, source: x.source, license: x.license || '', position: 500 + i, published: true, open: true }));
};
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
