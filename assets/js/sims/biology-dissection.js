/* Biology: virtual dissection, from organ to molecule.
   Peel back the skin, muscles and ribs, choose an organ, then zoom in: organ → tissue → cell → molecule.
   Every level explains what the part is and how it works (physiology). */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const LEVELS = ['Organ', 'Tissue', 'Cell', 'Molecule'];
// organ positions on the body picture (0..1 of the torso box)
const ORGANS = {
  brain: { name: 'Brain', col: '#e7a3b4', x: .5, y: .07, r: .07, sys: 'Nervous system',
    L: [['The brain', 'About 1.4 kg and 86 billion neurons. The cerebrum thinks and moves muscles, the cerebellum keeps balance, and the brain stem controls breathing and heartbeat.', 'Uses about 20% of the body’s energy, but is only 2% of its mass.'],
        ['Nervous tissue', 'Neurons are linked in huge networks. Glial cells support and feed them. Grey matter holds cell bodies; white matter holds axons wrapped in fatty myelin.', 'One neuron can connect to 10 000 others.'],
        ['A neuron', 'Dendrites collect signals, the cell body adds them up, and an electrical impulse (action potential) races down the axon to the next cell.', 'Impulses travel up to 120 m/s in myelinated axons.'],
        ['The synapse', 'At the end of the axon, the impulse releases neurotransmitter molecules (like acetylcholine). They cross the tiny gap and fit receptors on the next cell, like keys in locks.', 'Many drugs work by blocking or copying neurotransmitters.']] },
  lungs: { name: 'Lungs', col: '#f1a7a0', x: .5, y: .34, r: .17, sys: 'Respiratory system',
    L: [['The lungs', 'Air goes down the trachea into two bronchi and then thousands of bronchioles. The diaphragm moves down to breathe in.', 'Spread flat, the inside of your lungs is about the size of a tennis court.'],
        ['Alveoli', 'Bronchioles end in tiny air sacs called alveoli, wrapped in capillaries. Oxygen diffuses into the blood and carbon dioxide diffuses out.', 'About 480 million alveoli; each wall is only one cell thick.'],
        ['Alveolar wall cell and red blood cell', 'A very thin, flat cell lines the alveolus. Red blood cells squeeze through the capillary next to it, so oxygen has less than 1 µm to travel.', 'Short distance + big area + steep concentration difference = fast diffusion.'],
        ['Haemoglobin', 'Each red blood cell holds about 270 million haemoglobin molecules. Each haemoglobin has four iron (haem) groups, and each carries one O₂ molecule.', 'Carbon monoxide binds to haemoglobin 200 times more strongly than oxygen: that is why it is poisonous.']] },
  heart: { name: 'Heart', col: '#c8323a', x: .54, y: .4, r: .07, sys: 'Circulatory system',
    L: [['The heart', 'Four chambers: two atria on top, two ventricles below. The right side pumps blood to the lungs, the left side pumps it to the whole body. Valves stop blood flowing backwards.', 'It beats about 100 000 times a day.'],
        ['Cardiac muscle', 'Branching, striped (striated) muscle fibres joined by intercalated discs, so the electrical signal spreads and the whole chamber squeezes together.', 'Cardiac muscle never gets tired like skeletal muscle.'],
        ['A heart muscle cell', 'Packed with mitochondria (about 35% of the cell) to make ATP non-stop, and with sarcomeres: the repeating units that shorten to contract.', 'Each cell has one or two nuclei in the middle.'],
        ['Actin and myosin', 'Myosin heads grab the thin actin filaments, pull, let go and grab again, using one ATP each time. Millions of these tiny pulls make the cell shorter.', 'This is called the sliding filament model.']] },
  liver: { name: 'Liver', col: '#8b3a2e', x: .38, y: .56, r: .1, sys: 'Digestive system',
    L: [['The liver', 'The largest internal organ (about 1.5 kg). It stores glucose as glycogen, makes bile to digest fats, removes toxins like alcohol, and makes urea from extra amino acids.', 'It can grow back after up to 70% is removed.'],
        ['Liver lobules', 'Tiny six-sided units. Blood from the gut flows from the corners towards a central vein, past rows of liver cells that clean it and take out nutrients.', 'About 1 litre of blood passes through every minute.'],
        ['A liver cell (hepatocyte)', 'A busy chemical factory: lots of mitochondria, smooth and rough ER to make proteins and break down toxins, and granules of stored glycogen.', 'One cell does hundreds of different reactions.'],
        ['Glycogen and glucose', 'After a meal, insulin tells liver cells to join glucose molecules into long branched glycogen chains. Between meals, glucagon tells them to break it back into glucose.', 'This keeps your blood sugar steady.']] },
  stomach: { name: 'Stomach', col: '#d98c6a', x: .6, y: .58, r: .08, sys: 'Digestive system',
    L: [['The stomach', 'A muscular bag that churns food for hours and mixes it with gastric juice. Rings of muscle (sphincters) keep the food in until it is ready.', 'It can stretch to hold over 1 litre.'],
        ['Stomach lining', 'The lining is folded into millions of gastric pits leading to glands. Mucus cells protect the wall; other cells make acid and enzymes.', 'The lining renews itself every few days.'],
        ['Parietal cell', 'This cell pumps hydrogen ions (H⁺) into the stomach, making hydrochloric acid at pH 1–2. The acid kills microbes and switches on pepsin.', 'Its membrane is deeply folded to fit in more pumps.'],
        ['Pepsin cutting a protein', 'Pepsin is an enzyme that works best in acid. Its active site fits a protein chain and breaks the peptide bonds, cutting it into shorter pieces.', 'Most enzymes would denature in such strong acid: pepsin is built for it.']] },
  intestine: { name: 'Small intestine', col: '#e6a77d', x: .5, y: .74, r: .13, sys: 'Digestive system',
    L: [['The small intestine', 'About 6 m long. Digestion finishes here, and almost all nutrients are absorbed into the blood.', 'Folds, villi and microvilli give it the surface area of a small flat.'],
        ['Villi', 'The lining is covered in finger-like villi. Each has a network of capillaries to take up sugars and amino acids, and a lacteal for fats.', 'There are about 10 villi on every square millimetre.'],
        ['Lining cell (enterocyte)', 'The top of the cell has a brush border of tiny microvilli. Proteins in this membrane absorb nutrients, using active transport when needed.', 'These cells only live for 3–5 days.'],
        ['Glucose absorption', 'Enzymes split starch and sugars into glucose. Carrier proteins move glucose into the cell, together with sodium ions, and then on into the blood.', 'This is why oral rehydration drinks contain both salt and sugar.']] },
  kidney: { name: 'Kidneys', col: '#9a3b4e', x: .5, y: .62, r: .06, sys: 'Excretory system', twin: .14,
    L: [['The kidneys', 'Two bean-shaped organs that filter all your blood about 40 times a day, keep water and salt balanced, and make urine to remove urea.', 'You can live a healthy life with just one kidney.'],
        ['Nephrons', 'Each kidney has about a million nephrons. The glomerulus filters the blood; the tubule takes back what the body needs (glucose, water, salts).', 'About 180 litres are filtered each day, but only 1.5 litres leave as urine.'],
        ['Tubule cell', 'These cells are covered in microvilli and full of mitochondria, because taking substances back needs active transport and lots of ATP.', 'ADH hormone controls how much water they take back.'],
        ['Aquaporin water channels', 'Aquaporins are protein tunnels in the cell membrane that let water molecules through one at a time, very fast. ADH puts more of them into the membrane.', 'Peter Agre won the 2003 Nobel Prize for discovering them.']] }
};
const KEYS = Object.keys(ORGANS);
SIMS.push({ id: 'dissection-lab', subject: 'biology', position: 10, title: 'Virtual dissection: organ to molecule', level: 'Grade 9–12',
  blurb: 'Peel back skin and muscle, pick an organ, and zoom in level by level: organ, tissue, cell and molecule, with what each part does.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ aria: 'Body: peel the layers, then click an organ', tall: true, panel: `
      <div><b class="flabel">Layers</b><div class="chips layers"><button type="button" data-l="skin" class="on">Skin</button><button type="button" data-l="muscle" class="on">Muscles</button><button type="button" data-l="bone" class="on">Ribs</button></div>
        <div class="row" style="margin-top:6px"><button type="button" class="btn y peel">Peel the next layer</button><button type="button" class="btn ghost reset">Close up</button></div></div>
      <nav class="crumbs" aria-label="Zoom level"></nav>
      <div class="row"><button type="button" class="btn ghost out">− Zoom out</button><button type="button" class="btn y in">+ Zoom in</button></div>
      <div class="out kinfo"></div>
      <label><b>My notes on this organ</b><textarea class="notes" rows="3" maxlength="600" placeholder="What surprised you? How does the structure fit the job?"></textarea></label>
      <div class="row"><button type="button" class="btn ghost rec">Record this level</button></div>` });
    let layers = { skin: true, muscle: true, bone: true }, organ = null, level = -1, anim = 1, t = 0, notes = {}, visited = {}, hoverO = null;
    const cv = $('.fig canvas', el);
    const log = kit.logger(el, ['Organ', 'Level', 'Part', 'Job'], { name: 'dissection-notes' });
    $('.rec', el).onclick = () => { if (!organ) { STEM.ui.toast('Choose an organ first'); return; } const L = ORGANS[organ].L[level]; log.add([ORGANS[organ].name, LEVELS[level], L[0], L[1].split('. ')[0]]); };
    const mis = kit.missions(el, [
      { id: 'deep', title: 'Go all the way down one organ', hint: 'Organ → tissue → cell → molecule.', check: () => Object.values(visited).some(v => v.size === 4) },
      { id: 'four', title: 'Explore four different organs', hint: 'Different organs, different jobs: compare their cells.', check: () => Object.keys(visited).length >= 4 },
      { id: 'o2', title: 'Find where oxygen joins the blood', hint: 'Which molecule carries oxygen, and in which organ does it pick it up?', check: () => visited.lungs && visited.lungs.has(3) }
    ], 'dissection-lab');
    kit.projects(el, { kind: 'dissection', defaultTitle: 'My dissection notes', getData: () => ({ notes }), setData: d => { notes = (d && d.notes) || {}; show(); }, describe: () => `Notes on ${Object.keys(notes).filter(k => notes[k]).map(k => ORGANS[k].name).join(', ') || 'no organs yet'}.` });
    const setLayers = () => el.querySelectorAll('.layers button').forEach(b => b.classList.toggle('on', layers[b.dataset.l]));
    el.querySelectorAll('.layers button').forEach(b => b.onclick = () => { layers[b.dataset.l] = !layers[b.dataset.l]; setLayers(); });
    $('.peel', el).onclick = () => { const k = ['skin', 'muscle', 'bone'].find(k => layers[k]); if (k) { layers[k] = false; setLayers(); } else STEM.ui.toast('All layers are open: click an organ.'); STEM.markTried('dissection-lab'); };
    $('.reset', el).onclick = () => { layers = { skin: true, muscle: true, bone: true }; setLayers(); organ = null; level = -1; show(); };
    const go = (o, l) => { organ = o; level = l; anim = 0; if (o) (visited[o] = visited[o] || new Set()).add(l); show(); };
    $('.in', el).onclick = () => { if (!organ) { STEM.ui.toast(layers.skin || layers.muscle || layers.bone ? 'Peel the layers, then click an organ' : 'Click an organ'); return; } if (level < 3) go(organ, level + 1); };
    $('.out', el).onclick = () => { if (level > 0) go(organ, level - 1); else go(null, -1); };
    $('.notes', el).oninput = e => { if (organ) notes[organ] = e.target.value; };
    function show() {
      $('.crumbs', el).innerHTML = `<button type="button" data-l="-1">Body</button>${organ ? LEVELS.map((n, i) => i <= level ? `<span>›</span><button type="button" data-l="${i}" class="${i === level ? 'on' : ''}">${i === 0 ? ORGANS[organ].name : n}</button>` : '').join('') : ''}`;
      el.querySelectorAll('.crumbs button').forEach(b => b.onclick = () => +b.dataset.l < 0 ? go(null, -1) : go(organ, +b.dataset.l));
      const box = $('.kinfo', el);
      if (!organ) box.innerHTML = `<h4>The human torso</h4><p>${layers.skin || layers.muscle || layers.bone ? 'Peel back the skin, the muscles and the rib cage to see the organs.' : 'Click an organ to study it. Hover to see its name.'}</p>`;
      else { const O = ORGANS[organ], L = O.L[level]; box.innerHTML = `<p class="note">${E(O.sys)} · level ${level + 1} of 4: ${LEVELS[level].toLowerCase()}</p><h4>${E(L[0])}</h4><p>${E(L[1])}</p><p class="note">💡 ${E(L[2])}</p>${level < 3 ? '<p class="note">Click the glowing ring, or press “Zoom in”, to go deeper.</p>' : ''}`; }
      $('.notes', el).value = organ ? notes[organ] || '' : ''; $('.notes', el).disabled = !organ;
      $('.in', el).disabled = !!organ && level >= 3;
    }
    show();
    const HIT_ORDER = ['heart', 'kidney', 'stomach', 'brain', 'liver', 'lungs', 'intestine'];
    const organHit = (px, py, B) => HIT_ORDER.find(k => { const o = ORGANS[k], cx = B.x + o.x * B.w, cy = B.y + o.y * B.h, r = o.r * B.w * (k === 'lungs' ? 1.1 : 1); if (o.twin) return [-1, 1].some(s => Math.hypot(px - (cx + s * o.twin * B.w), py - cy) < r); return Math.hypot(px - cx, py - cy) < r; });
    let B = { x: 0, y: 0, w: 1, h: 1 }, ring = null;
    cv.addEventListener('pointermove', e => { const r = cv.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top; hoverO = !organ && !layers.skin && !layers.muscle && !layers.bone ? organHit(px, py, B) : null; cv.style.cursor = hoverO || (ring && Math.hypot(px - ring.x, py - ring.y) < ring.r) ? 'pointer' : 'default'; });
    cv.addEventListener('click', e => { const r = cv.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top;
      if (!organ) { if (layers.skin || layers.muscle || layers.bone) { STEM.ui.toast('Peel the layers first'); return; } const o = organHit(px, py, B); if (o) go(o, 0); return; }
      if (ring && level < 3 && Math.hypot(px - ring.x, py - ring.y) < ring.r) go(organ, level + 1); });
    // ---------- drawing helpers
    const blob = (c, x, y, rx, ry, col, wob = .06, seed = 0) => { c.beginPath(); for (let k = 0; k <= 48; k++) { const a = k / 48 * Math.PI * 2, f = 1 + wob * Math.sin(a * 3 + seed) + wob * .6 * Math.sin(a * 5 + seed * 2); c.lineTo(x + Math.cos(a) * rx * f, y + Math.sin(a) * ry * f); } c.closePath(); c.fillStyle = col; c.fill(); };
    const label = (c, x, y, txt, tx, ty) => { const W = c.canvas.width / (devicePixelRatio || 1), H = c.canvas.height / (devicePixelRatio || 1); c.font = '12px system-ui'; const tw = c.measureText(txt).width; tx = clamp(tx, 8, W - 8); ty = clamp(ty, 34, H - 10);
      let right = tx < x; if (right && tx - tw < 6) right = false; if (!right && tx + tw > W - 6) right = true;
      c.strokeStyle = T.ink; c.globalAlpha = .6; c.lineWidth = 1; c.beginPath(); c.moveTo(x, y); c.lineTo(tx, ty); c.stroke(); c.globalAlpha = 1;
      c.fillStyle = T.card; c.fillRect(right ? tx - tw - 7 : tx + 1, ty - 9, tw + 6, 16); c.fillStyle = T.ink; c.textAlign = right ? 'right' : 'left'; c.fillText(txt, tx + (right ? -4 : 4), ty + 4); };
    const glowRing = (c, x, y, r) => { ring = { x, y, r }; c.strokeStyle = '#f2b705'; c.lineWidth = 3; c.setLineDash([6, 5]); c.lineDashOffset = -t * 20; c.beginPath(); c.arc(x, y, r, 0, 7); c.stroke(); c.setLineDash([]); };
    function body(c, w, h) {
      const bw = Math.min(w * .62, h * .6), bh = bw * 1.55; B = { x: (w - bw) / 2, y: (h - bh) / 2 + 10, w: bw, h: bh };
      const X = v => B.x + v * B.w, Y = v => B.y + v * B.h;
      const skinCol = '#c8916b';
      // silhouette (head, neck, torso)
      c.fillStyle = '#f3d6c4'; c.beginPath(); c.ellipse(X(.5), Y(.08), B.w * .13, B.h * .085, 0, 0, 7); c.fill(); c.fillRect(X(.44), Y(.15), B.w * .12, B.h * .05);
      c.beginPath(); c.moveTo(X(.15), Y(.2)); c.quadraticCurveTo(X(.5), Y(.17), X(.85), Y(.2)); c.lineTo(X(.82), Y(.62)); c.quadraticCurveTo(X(.86), Y(.86), X(.75), Y(.98)); c.lineTo(X(.25), Y(.98)); c.quadraticCurveTo(X(.14), Y(.86), X(.18), Y(.62)); c.closePath(); c.fillStyle = '#f1cdb8'; c.fill();
      const torso = () => { c.beginPath(); c.moveTo(X(.15), Y(.2)); c.quadraticCurveTo(X(.5), Y(.17), X(.85), Y(.2)); c.lineTo(X(.82), Y(.62)); c.quadraticCurveTo(X(.86), Y(.86), X(.75), Y(.98)); c.lineTo(X(.25), Y(.98)); c.quadraticCurveTo(X(.14), Y(.86), X(.18), Y(.62)); c.closePath(); };
      // organs
      const beat = 1 + .04 * Math.max(0, Math.sin(t * 7.5)), breath = 1 + .04 * Math.sin(t * 1.6);
      KEYS.forEach(k => { const o = ORGANS[k], cx = X(o.x), cy = Y(o.y), r = o.r * B.w, hl = hoverO === k;
        if (k === 'brain') { blob(c, cx, cy, r * 1.35, r, o.col, .08, 1); c.strokeStyle = 'rgba(120,40,60,.5)'; c.lineWidth = 1.2; for (let i = 0; i < 5; i++) { c.beginPath(); c.arc(cx - r + i * r * .5, cy, r * .4, 0, 3); c.stroke(); } }
        else if (k === 'lungs') { [-1, 1].forEach(s => blob(c, cx + s * r * .55, cy, r * .48 * breath, r * .95 * breath, o.col, .05, s)); c.strokeStyle = '#d9d9d9'; c.lineWidth = 5; c.beginPath(); c.moveTo(cx, Y(.13)); c.lineTo(cx, cy - r * .6); c.moveTo(cx, cy - r * .6); c.lineTo(cx - r * .35, cy - r * .2); c.moveTo(cx, cy - r * .6); c.lineTo(cx + r * .35, cy - r * .2); c.stroke(); }
        else if (k === 'heart') { c.save(); c.translate(cx, cy); c.scale(beat, beat); c.rotate(-.35); blob(c, 0, 0, r * .9, r * 1.1, o.col, .05, 2); c.restore(); }
        else if (k === 'liver') blob(c, cx, cy, r * 1.5, r * .8, o.col, .07, 3);
        else if (k === 'stomach') { c.save(); c.translate(cx, cy); c.rotate(.5); blob(c, 0, 0, r * 1.2, r * .75, o.col, .1, 4); c.restore(); }
        else if (k === 'intestine') { c.strokeStyle = '#c98a5e'; c.lineWidth = r * .22; c.lineJoin = 'round'; c.beginPath(); c.moveTo(cx - r * 1.05, cy + r * .75); c.lineTo(cx - r * 1.05, cy - r * .6); c.lineTo(cx + r * 1.05, cy - r * .6); c.lineTo(cx + r * 1.05, cy + r * .75); c.stroke();
          coil(c, cx, cy + r * .1, r * .8, r * .55, o.col, r * .13); }
        else if (k === 'kidney') [-1, 1].forEach(s => { blob(c, cx + s * o.twin * B.w, cy, r * .55, r * .9, o.col, .08, s * 3); });
        if (hl) { c.strokeStyle = '#f2b705'; c.lineWidth = 3; c.beginPath(); c.arc(cx, cy, r * (k === 'lungs' ? 1.15 : k === 'kidney' ? 2.6 : 1.3), 0, 7); c.stroke(); c.fillStyle = T.ink; c.font = 'bold 14px system-ui'; c.textAlign = 'center'; c.fillText(o.name, cx, cy - r * 1.4); } });
      // rib cage
      if (layers.bone) { c.strokeStyle = '#efe9dc'; c.lineWidth = 6; for (let i = 0; i < 7; i++) { const y = Y(.22 + i * .052); [-1, 1].forEach(s => { c.beginPath(); c.moveTo(X(.5), y); c.quadraticCurveTo(X(.5 + s * .38), y + B.h * .02, X(.5 + s * .3), y + B.h * .07); c.stroke(); }); } c.fillStyle = '#efe9dc'; c.fillRect(X(.485), Y(.21), B.w * .03, B.h * .33); }
      if (layers.muscle) { c.save(); torso(); c.clip(); c.fillStyle = 'rgba(178,58,58,.93)'; c.fillRect(B.x, Y(.16), B.w, B.h); c.strokeStyle = 'rgba(255,255,255,.25)'; c.lineWidth = 1.4; for (let i = 0; i < 40; i++) { c.beginPath(); c.moveTo(X(.1 + i * .02), Y(.2)); c.lineTo(X(.3 + i * .015), Y(.98)); c.stroke(); } c.strokeStyle = 'rgba(80,20,20,.5)'; c.lineWidth = 2; c.beginPath(); c.moveTo(X(.5), Y(.2)); c.lineTo(X(.5), Y(.98)); for (let i = 0; i < 4; i++) { c.moveTo(X(.36), Y(.56 + i * .1)); c.lineTo(X(.64), Y(.56 + i * .1)); } c.stroke(); c.restore(); }
      if (layers.skin) { c.save(); torso(); c.fillStyle = '#f1cdb8'; c.fill(); c.restore(); c.fillStyle = skinCol; c.globalAlpha = .25; c.beginPath(); c.arc(X(.4), Y(.36), 3, 0, 7); c.arc(X(.6), Y(.36), 3, 0, 7); c.arc(X(.5), Y(.7), 4, 0, 7); c.fill(); c.globalAlpha = 1; }
      c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left';
      c.fillText(layers.skin ? 'Layer: skin' : layers.muscle ? 'Layer: muscles' : layers.bone ? 'Layer: rib cage' : 'All organs visible: click one', 12, 20);
    }
    // ---------- organ / tissue / cell / molecule pictures
    function zoomed(c, w, h) {
      const cx = w / 2, cy = h / 2, R = Math.min(w, h) * .36, O = ORGANS[organ];
      ring = null;
      const D = DRAW[organ][level]; D(c, cx, cy, R, w, h);
      c.fillStyle = T.ink; c.font = 'bold 15px system-ui'; c.textAlign = 'left'; c.fillText(`${O.name} · ${LEVELS[level]}: ${O.L[level][0]}`, 12, 22);
    }
    // tidy coiled small intestine: back-and-forth loops
    function coil(c, cx, cy, rx, ry, col, lw) { const rows = 5, ph = Math.sin(t * 1.2) * .04; c.strokeStyle = col; c.lineWidth = lw; c.lineCap = 'round'; c.lineJoin = 'round'; c.beginPath();
      for (let i = 0; i < rows; i++) { const y = cy - ry + i * (2 * ry / (rows - 1)), dir = i % 2 ? -1 : 1; for (let k = 0; k <= 24; k++) { const f = k / 24, x = cx + dir * (-rx + 2 * rx * f), yy = y + Math.sin(f * Math.PI * 4 + i + ph * 10) * ry * .12; (i === 0 && k === 0) ? c.moveTo(x, yy) : c.lineTo(x, yy); } }
      c.stroke(); c.strokeStyle = 'rgba(255,255,255,.25)'; c.lineWidth = lw * .3; c.stroke(); c.lineCap = 'butt'; }
    const cellBody = (c, x, y, rx, ry, col, nuc = true) => { blob(c, x, y, rx, ry, col, .04, 1); c.strokeStyle = 'rgba(0,0,0,.25)'; c.lineWidth = 2; c.stroke(); if (nuc) { blob(c, x, y, rx * .28, ry * .3, '#6b4c9a', .05, 2); c.fillStyle = '#3c2a5a'; c.beginPath(); c.arc(x + rx * .05, y, rx * .08, 0, 7); c.fill(); } };
    const mito = (c, x, y, s, a) => { c.save(); c.translate(x, y); c.rotate(a); c.fillStyle = '#e8873a'; c.beginPath(); c.ellipse(0, 0, s, s * .45, 0, 0, 7); c.fill(); c.strokeStyle = '#8c3f0d'; c.lineWidth = 1; c.beginPath(); for (let k = -3; k <= 3; k++) { c.moveTo(k * s * .25, -s * .35); c.lineTo(k * s * .25 + s * .1, s * .35); } c.stroke(); c.restore(); };
    const DRAW = {
      heart: [
        (c, x, y, R) => { const b = 1 + .05 * Math.max(0, Math.sin(t * 7.5)); c.save(); c.translate(x, y); c.scale(b, b);
          blob(c, 0, R * .1, R * .8, R * .9, '#c8323a', .06, 2); c.fillStyle = '#8f1d24'; c.fillRect(-R * .12, -R * 1.05, R * .25, R * .5); c.fillStyle = '#3d6fe6'; c.fillRect(-R * .45, -R * .95, R * .18, R * .45);
          c.strokeStyle = '#fff'; c.lineWidth = 3; c.beginPath(); c.moveTo(0, -R * .3); c.lineTo(0, R * .8); c.moveTo(-R * .7, -R * .05); c.lineTo(R * .7, -R * .05); c.stroke(); c.restore();
          label(c, x - R * .35, y - R * .3, 'right atrium', x - R * 1.2, y - R * .6); label(c, x + R * .35, y - R * .3, 'left atrium', x + R * 1.2, y - R * .6); label(c, x - R * .35, y + R * .4, 'right ventricle', x - R * 1.2, y + R * .6); label(c, x + R * .35, y + R * .4, 'left ventricle (thickest wall)', x + R * 1.05, y + R * .7); label(c, x, y - R * .95, 'aorta', x + R * .6, y - R * 1.15);
          glowRing(c, x + R * .4, y + R * .45, R * .2); },
        (c, x, y, R, w, h) => { const sq = .04 * Math.max(0, Math.sin(t * 7.5)); for (let i = 0; i < 7; i++) { const yy = h * .14 + i * h * .12; c.fillStyle = i % 2 ? '#c94d55' : '#b83a44'; c.beginPath(); c.moveTo(w * .05, yy); for (let xx = w * .05; xx <= w * .95; xx += 20) c.lineTo(xx, yy + Math.sin(xx / 60 + i) * 8 * (1 - sq)); c.lineTo(w * .95, yy + h * .09); for (let xx = w * .95; xx >= w * .05; xx -= 20) c.lineTo(xx, yy + h * .09 + Math.sin(xx / 60 + i + 1) * 8); c.fill();
            c.strokeStyle = 'rgba(255,255,255,.35)'; c.lineWidth = 1; for (let xx = w * .06; xx < w * .95; xx += 7) { c.beginPath(); c.moveTo(xx, yy + 5); c.lineTo(xx, yy + h * .08); c.stroke(); } c.fillStyle = '#4a2a6a'; c.beginPath(); c.ellipse(w * (.2 + (i % 3) * .28), yy + h * .045, 10, 6, 0, 0, 7); c.fill(); c.fillStyle = '#2a1430'; c.fillRect(w * (.35 + (i % 2) * .3), yy, 4, h * .09); }
          label(c, w * .36, h * .2, 'intercalated disc', w * .55, h * .06); label(c, w * .2, h * .185, 'nucleus', w * .08, h * .06); glowRing(c, w * .6, h * .55, Math.min(w, h) * .09); },
        (c, x, y, R) => { c.save(); c.translate(x, y); const L = R * 1.6, H = R * .8; c.fillStyle = '#e8b4b8'; c.beginPath(); c.roundRect(-L, -H, L * 2, H * 2, 30); c.fill(); c.strokeStyle = '#a0505a'; c.lineWidth = 2; c.stroke();
          const sq = 1 - .08 * Math.max(0, Math.sin(t * 7.5)); for (let r = -2; r <= 2; r++) for (let k = -6; k <= 6; k++) { const xx = k * L / 7 * sq, yy = r * H / 3; c.fillStyle = '#a63c48'; c.fillRect(xx - 3, yy - H / 8, 6, H / 4); c.strokeStyle = '#d07080'; c.beginPath(); c.moveTo(xx - L / 14 * sq, yy); c.lineTo(xx + L / 14 * sq, yy); c.stroke(); }
          for (let k = 0; k < 14; k++) mito(c, -L * .9 + (k % 7) * L * .28, (k < 7 ? -1 : 1) * H * .82, 10, .2); blob(c, 0, 0, R * .3, R * .18, '#6b4c9a', .03, 1); c.restore();
          label(c, x + R * .2, y - R * .55, 'sarcomeres (repeat units)', x + R * 1.1, y - R * 1.05); label(c, x - R * 1.3, y - R * .66, 'mitochondria', x - R * 1.5, y - R * 1.05); label(c, x, y, 'nucleus', x - R * .7, y + R * 1.05); glowRing(c, x + R * .55, y + R * .3, R * .22); },
        (c, x, y, R, w) => { const ph = (t * 1.2) % 1; c.fillStyle = '#d23f6f'; c.fillRect(x - R * 1.6, y - R * .55, R * 3.2, 14); c.fillRect(x - R * 1.6, y + R * .45, R * 3.2, 14);
          for (let k = 0; k < 22; k++) { c.fillStyle = '#ef7da3'; c.beginPath(); c.arc(x - R * 1.6 + k * R * .15 + (ph < .5 ? ph : 1 - ph) * 20, y - R * .48, 7, 0, 7); c.arc(x - R * 1.6 + k * R * .15 - (ph < .5 ? ph : 1 - ph) * 20, y + R * .52, 7, 0, 7); c.fill(); }
          c.fillStyle = '#3d6fe6'; c.fillRect(x - R * 1.1, y - 10, R * 2.2, 20); for (let k = 0; k < 8; k++) { const hx = x - R + k * R * .28, bend = ph < .5 ? ph * 1.4 : (1 - ph) * 1.4, s = k % 2 ? -1 : 1; c.strokeStyle = '#2c55c7'; c.lineWidth = 6; c.beginPath(); c.moveTo(hx, y + s * 10); c.lineTo(hx + 18 * bend, y + s * R * .4); c.stroke(); c.fillStyle = '#5b84f0'; c.beginPath(); c.arc(hx + 18 * bend, y + s * R * .42, 9, 0, 7); c.fill(); }
          if (ph > .45 && ph < .55) { c.fillStyle = '#f2b705'; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText('ATP → ADP + energy', x, y + R * .95); }
          label(c, x - R * 1.4, y - R * .5, 'actin (thin filament)', x - R * 1.4, y - R * .9); label(c, x + R * .9, y, 'myosin (thick filament)', x + R * 1.2, y + R * .9); label(c, x - R * .7, y - R * .35, 'myosin head pulls', x - R * .2, y - R * .85); }
      ],
      lungs: [
        (c, x, y, R) => { const br = 1 + .05 * Math.sin(t * 1.6); [-1, 1].forEach(s => blob(c, x + s * R * .55, y + R * .1, R * .5 * br, R * .9 * br, '#f1a7a0', .05, s)); c.strokeStyle = '#d4d4d4'; c.lineWidth = 9; c.beginPath(); c.moveTo(x, y - R * 1.1); c.lineTo(x, y - R * .5); c.stroke(); c.lineWidth = 3;
          const tree = (x0, y0, a, len, d) => { if (d > 5) return; const x1 = x0 + Math.cos(a) * len, y1 = y0 + Math.sin(a) * len; c.strokeStyle = '#e7e2e2'; c.lineWidth = 6 - d; c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke(); tree(x1, y1, a - .45, len * .72, d + 1); tree(x1, y1, a + .45, len * .72, d + 1); };
          tree(x, y - R * .5, Math.PI * .75, R * .35, 0); tree(x, y - R * .5, Math.PI * .25, R * .35, 0);
          c.fillStyle = '#c98b6b'; c.beginPath(); c.ellipse(x, y + R * 1.05, R * 1.2 * (2 - br), R * .12, 0, 0, 7); c.fill();
          label(c, x, y - R * .9, 'trachea', x + R * .5, y - R * 1.15); label(c, x - R * .3, y - R * .35, 'bronchus', x - R * 1.3, y - R * .95); label(c, x, y + R * 1.05, 'diaphragm', x + R * 1.1, y + R * 1.2); glowRing(c, x + R * .75, y + R * .5, R * .2); },
        (c, x, y, R, w, h) => { const br = 1 + .06 * Math.sin(t * 1.6); for (let i = 0; i < 9; i++) { const ax = w * (.18 + (i % 3) * .32), ay = h * (.22 + Math.floor(i / 3) * .28); c.strokeStyle = '#c43a3a'; c.lineWidth = 3; c.beginPath(); c.arc(ax, ay, R * .3 * br + 6, 0, 7); c.stroke(); blob(c, ax, ay, R * .3 * br, R * .3 * br, '#fbe3df', .03, i); c.strokeStyle = '#e8b5ae'; c.lineWidth = 1; c.stroke();
            for (let k = 0; k < 3; k++) { const a = t * .8 + k * 2 + i; c.fillStyle = '#3d6fe6'; c.font = 'bold 10px system-ui'; c.fillText('O₂', ax + Math.cos(a) * R * .15, ay + Math.sin(a) * R * .15); } }
          label(c, w * .18 + R * .3, h * .22, 'alveolus (air sac)', w * .02 + 10, h * .06); label(c, w * .5 + R * .33, h * .5, 'capillary', w * .7, h * .42); glowRing(c, w * .5, h * .5, R * .38); },
        (c, x, y, R) => { c.fillStyle = '#fbe3df'; c.fillRect(x - R * 1.6, y - R * 1.1, R * 3.2, R * .9); c.fillStyle = '#f0c2bc'; c.fillRect(x - R * 1.6, y - R * .2, R * 3.2, R * .1); c.fillStyle = '#ffd9d3'; c.fillRect(x - R * 1.6, y - R * .1, R * 3.2, R * 1.1);
          const off = (t * 40) % (R * 1.2); for (let k = -2; k < 4; k++) { const cx2 = x - R * 1.4 + k * R * .6 + off, oxy = clamp((cx2 - (x - R * 1.6)) / (R * 3.2), 0, 1); c.fillStyle = `rgb(${Math.round(150 + 80 * oxy)},${Math.round(20 + 20 * oxy)},${Math.round(40)})`; c.beginPath(); c.ellipse(cx2, y + R * .4, R * .22, R * .15, 0, 0, 7); c.fill(); c.fillStyle = 'rgba(0,0,0,.15)'; c.beginPath(); c.ellipse(cx2, y + R * .4, R * .1, R * .06, 0, 0, 7); c.fill(); }
          for (let k = 0; k < 8; k++) { const p = (t * .5 + k / 8) % 1, ox = x - R * 1.4 + k * R * .38; c.fillStyle = '#3d6fe6'; c.font = 'bold 11px system-ui'; c.textAlign = 'center'; c.fillText('O₂', ox, y - R * .8 + p * R * 1.1); c.fillStyle = '#7a7f8a'; c.fillText('CO₂', ox + R * .18, y + R * .2 - p * R * 1.1); }
          label(c, x - R * 1.5, y - R * .7, 'air in the alveolus', x - R * 1.5, y - R * 1.3); label(c, x + R * 1.2, y - R * .15, 'wall: one thin cell', x + R * 1.1, y - R * 1.3); label(c, x + R * .9, y + R * .4, 'red blood cell', x + R * 1.1, y + R * 1.25); glowRing(c, x + R * .2, y + R * .4, R * .3); },
        (c, x, y, R) => { [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([sx, sy], i) => { blob(c, x + sx * R * .45, y + sy * R * .4, R * .45, R * .4, i % 2 ? '#d84b5a' : '#c43a48', .08, i); c.fillStyle = '#7a1a22'; c.beginPath(); c.arc(x + sx * R * .45, y + sy * R * .4, R * .12, 0, 7); c.fill(); c.fillStyle = '#c99400'; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText('Fe', x + sx * R * .45, y + sy * R * .4 + 4);
          const bound = (Math.sin(t * 1.3 - i * .8) + 1) / 2 > .4, ox = x + sx * R * (bound ? .45 : 1.05), oy = y + sy * R * (bound ? .14 : .2) - (bound ? 0 : 20); c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(ox - 6, oy - 14, 7, 0, 7); c.arc(ox + 6, oy - 14, 7, 0, 7); c.fill(); c.fillStyle = '#fff'; c.font = 'bold 8px system-ui'; c.fillText('O', ox - 6, oy - 11); c.fillText('O', ox + 6, oy - 11); });
          label(c, x - R * .45, y - R * .4, 'haem group with iron', x - R * 1.4, y - R * 1.1); label(c, x + R * .9, y - R * .5, 'O₂ binds to the iron', x + R * 1.1, y - R * 1.1); label(c, x, y + R * .8, '4 protein chains', x + R * .9, y + R * 1.1); }
      ],
      brain: [
        (c, x, y, R) => { blob(c, x, y, R * 1.3, R * .95, '#e7a3b4', .05, 1); const lobes = [['frontal: thinking, planning', '#f0b7c4', -.6, -.2], ['parietal: touch', '#e595a8', .2, -.45], ['occipital: seeing', '#d98399', .95, .05], ['temporal: hearing, memory', '#ec9fb2', -.05, .4]];
          lobes.forEach(([n, col, dx, dy]) => { blob(c, x + dx * R, y + dy * R, R * .45, R * .35, col, .06, dx * 3); label(c, x + dx * R, y + dy * R, n, x + dx * R * 1.5 + (dx < 0 ? -R * .3 : R * .3), y + dy * R * 1.7 - R * .2); });
          blob(c, x + R * .75, y + R * .7, R * .35, R * .22, '#c97a8f', .1, 5); label(c, x + R * .75, y + R * .7, 'cerebellum: balance', x + R * 1.3, y + R * 1.1); c.fillStyle = '#b86a7e'; c.fillRect(x + R * .3, y + R * .7, R * .2, R * .5); label(c, x + R * .4, y + R * 1.1, 'brain stem: breathing, heartbeat', x - R * .4, y + R * 1.3); glowRing(c, x - R * .6, y - R * .2, R * .3); },
        (c, x, y, R, w, h) => { const pts = Array.from({ length: 14 }, (_, i) => [w * (.1 + ((i * 37) % 80) / 100), h * (.15 + ((i * 53) % 70) / 100)]);
          pts.forEach((p, i) => pts.forEach((q, j) => { if (j > i && Math.hypot(p[0] - q[0], p[1] - q[1]) < w * .3) { c.strokeStyle = 'rgba(120,80,160,.45)'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(...p); c.quadraticCurveTo((p[0] + q[0]) / 2 + 20, (p[1] + q[1]) / 2 - 20, ...q); c.stroke(); const f = (t * .6 + i * .13) % 1; c.fillStyle = '#f2b705'; c.beginPath(); c.arc(p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f, 2.5, 0, 7); c.fill(); } }));
          pts.forEach(p => { blob(c, p[0], p[1], 12, 10, '#9a6cc9', .15, p[0]); });
          label(c, pts[0][0], pts[0][1], 'neuron cell body', pts[0][0] - 20, pts[0][1] - 30); c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('● signals travelling between neurons', 12, h - 14); glowRing(c, pts[5][0], pts[5][1], 30); },
        (c, x, y, R) => { blob(c, x - R * .9, y, R * .38, R * .32, '#9a6cc9', .08, 1); blob(c, x - R * .9, y, R * .1, R * .09, '#4b2a7a', .05, 2);
          for (let k = 0; k < 7; k++) { const a = Math.PI * (.55 + k * .14); c.strokeStyle = '#9a6cc9'; c.lineWidth = 4; c.beginPath(); c.moveTo(x - R * .9, y); c.quadraticCurveTo(x - R * .9 + Math.cos(a) * R * .5, y + Math.sin(a) * R * .3, x - R * .9 + Math.cos(a) * R * .7, y + Math.sin(a) * R * .6); c.stroke(); }
          c.strokeStyle = '#9a6cc9'; c.lineWidth = 5; c.beginPath(); c.moveTo(x - R * .55, y); c.lineTo(x + R * 1.3, y); c.stroke(); for (let k = 0; k < 6; k++) { c.fillStyle = '#f4e6c8'; c.beginPath(); c.roundRect(x - R * .45 + k * R * .29, y - 9, R * .24, 18, 9); c.fill(); }
          for (let k = -1; k <= 1; k++) { c.beginPath(); c.moveTo(x + R * 1.3, y); c.lineTo(x + R * 1.55, y + k * R * .3); c.stroke(); c.fillStyle = '#7a4fd6'; c.beginPath(); c.arc(x + R * 1.58, y + k * R * .3, 7, 0, 7); c.fill(); }
          const ap = ((t * .7) % 1) * R * 1.8; c.fillStyle = '#f2b705'; c.shadowColor = '#f2b705'; c.shadowBlur = 14; c.beginPath(); c.arc(x - R * .5 + ap, y, 7, 0, 7); c.fill(); c.shadowBlur = 0;
          label(c, x - R * 1.2, y - R * .4, 'dendrites', x - R * 1.5, y - R * .8); label(c, x - R * .9, y, 'cell body + nucleus', x - R * 1.2, y + R * .9); label(c, x + R * .4, y - 9, 'axon with myelin sheath', x + R * .3, y - R * .7); label(c, x - R * .5 + ap, y, 'impulse', x - R * .1 + ap * .3, y + R * .6); glowRing(c, x + R * 1.55, y, R * .3); },
        (c, x, y, R) => { c.fillStyle = '#c9a5e8'; c.beginPath(); c.roundRect(x - R * 1.1, y - R * 1.2, R * 2.2, R * .9, 40); c.fill(); c.fillStyle = '#b28ad8'; c.fillRect(x - R * 1.3, y + R * .35, R * 2.6, R * .7);
          for (let k = 0; k < 5; k++) { blob(c, x - R * .7 + k * R * .35, y - R * .7, R * .13, R * .13, '#f4e6c8', .05, k); }
          for (let k = 0; k < 6; k++) { c.fillStyle = '#3d6fe6'; c.fillRect(x - R * 1 + k * R * .38, y + R * .3, 14, 10); c.fillRect(x - R * 1 + k * R * .38 + 4, y + R * .2, 6, 10); }
          for (let k = 0; k < 14; k++) { const p = (t * .5 + k / 14) % 1, xx = x - R * .9 + (k * 37 % 100) / 100 * R * 1.8; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(xx, y - R * .3 + p * R * .6, 4.5, 0, 7); c.fill(); }
          label(c, x - R * .7, y - R * .7, 'vesicles full of neurotransmitter', x - R * 1.5, y - R * 1.4); label(c, x + R * .9, y, 'synaptic gap (20 nm)', x + R * 1.3, y - R * .2); label(c, x - R * 1, y + R * .3, 'receptors', x - R * 1.4, y + R * 1.2); label(c, x, y, 'neurotransmitter', x + R * .4, y + R * 1.3); }
      ],
      liver: [
        (c, x, y, R) => { blob(c, x - R * .3, y, R * 1.1, R * .7, '#8b3a2e', .06, 3); blob(c, x + R * .7, y - R * .05, R * .55, R * .45, '#9c4636', .08, 1); blob(c, x + R * .2, y + R * .55, R * .25, R * .18, '#3f8f3f', .1, 2);
          label(c, x - R * .6, y, 'right lobe', x - R * 1.6, y - R * .8); label(c, x + R * .8, y, 'left lobe', x + R * 1.3, y - R * .8); label(c, x + R * .2, y + R * .55, 'gall bladder (stores bile)', x + R * .9, y + R * 1.1); glowRing(c, x - R * .4, y - R * .1, R * .25); },
        (c, x, y, R, w, h) => { const hex = (cx, cy, r) => { c.beginPath(); for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3; c.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); } c.closePath(); };
          const r = Math.min(w, h) * .17; [[0, 0], [1.5, .87], [1.5, -.87], [-1.5, .87], [-1.5, -.87], [0, 1.73], [0, -1.73]].forEach(([a, b], i) => { const cx = x + a * r, cy = y + b * r; hex(cx, cy, r * .98); c.fillStyle = i ? '#a85a48' : '#b8604c'; c.fill(); c.strokeStyle = '#6e2c22'; c.lineWidth = 2; c.stroke();
            for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3 + Math.PI / 6; c.strokeStyle = 'rgba(255,220,200,.5)'; c.lineWidth = 3; c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.cos(a) * r * .85, cy + Math.sin(a) * r * .85); c.stroke(); const f = 1 - (t * .4 + k / 6) % 1; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(cx + Math.cos(a) * r * .85 * f, cy + Math.sin(a) * r * .85 * f, 2.5, 0, 7); c.fill(); }
            c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(cx, cy, r * .14, 0, 7); c.fill(); });
          label(c, x, y, 'central vein', x + r * .6, y - r * .15); label(c, x + r * .75, y + r * .45, 'rows of liver cells; blood flows inwards', x + r * 1.2, y + r * 2.3); glowRing(c, x - r * .5, y + r * .3, r * .3); },
        (c, x, y, R) => { cellBody(c, x, y, R * 1.2, R * .95, '#e7b39f'); for (let k = 0; k < 8; k++) mito(c, x + Math.cos(k) * R * .75, y + Math.sin(k * 1.3) * R * .6, 13, k); for (let k = 0; k < 30; k++) { c.fillStyle = 'rgba(80,40,140,.6)'; c.beginPath(); c.arc(x - R * .9 + (k * 41 % 100) / 100 * R * 1.6, y + R * .2 + (k * 23 % 60) / 100 * R * .6, 3.5, 0, 7); c.fill(); }
          c.strokeStyle = '#3f8f8f'; c.lineWidth = 2; for (let k = 0; k < 4; k++) { c.beginPath(); c.arc(x + R * .1, y - R * .1, R * (.38 + k * .06), 3.5, 5.5); c.stroke(); }
          label(c, x, y, 'nucleus', x - R * 1.2, y - R * 1.05); label(c, x + R * .75, y + R * .2, 'mitochondria', x + R * 1.3, y + R * .9); label(c, x - R * .5, y + R * .5, 'glycogen granules', x - R * 1.4, y + R * 1.1); label(c, x + R * .4, y - R * .4, 'endoplasmic reticulum', x + R * 1.1, y - R * 1.05); glowRing(c, x - R * .4, y + R * .5, R * .25); },
        (c, x, y, R) => { const n = 26, store = (Math.sin(t * .6) + 1) / 2; const node = (cx, cy, depth, a) => { if (depth > 3) return; for (let k = 0; k < 4; k++) { const px = cx + Math.cos(a) * k * 22, py = cy + Math.sin(a) * k * 22; hexa(px, py, depth); } node(cx + Math.cos(a) * 66, cy + Math.sin(a) * 66, depth + 1, a - .6); node(cx + Math.cos(a) * 44, cy + Math.sin(a) * 44, depth + 1, a + .7); };
          const hexa = (px, py, d) => { if (d > store * 4) return; c.beginPath(); for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3; c.lineTo(px + Math.cos(a) * 8, py + Math.sin(a) * 8); } c.closePath(); c.fillStyle = '#f2b705'; c.fill(); c.strokeStyle = '#8a6400'; c.lineWidth = 1; c.stroke(); };
          node(x - R * .8, y, 0, 0);
          for (let k = 0; k < 10; k++) { const a = t * .3 + k * .63, rr = R * (1.1 + .1 * Math.sin(k)); c.beginPath(); for (let q = 0; q < 6; q++) { const b = q * Math.PI / 3; c.lineTo(x + Math.cos(a) * rr + Math.cos(b) * 8, y + Math.sin(a) * rr * .7 + Math.sin(b) * 8); } c.closePath(); c.fillStyle = '#ffd86b'; c.globalAlpha = 1 - store; c.fill(); c.globalAlpha = 1; }
          c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText(store > .5 ? 'Insulin: glucose → glycogen (storing)' : 'Glucagon: glycogen → glucose (releasing)', x, y + R * 1.15);
          label(c, x - R * .8, y, 'branched glycogen chain', x - R * 1.4, y - R * 1.05); label(c, x + R * 1.1, y - R * .3, 'free glucose', x + R * 1.3, y - R * 1.05); }
      ],
      stomach: [
        (c, x, y, R) => { const ch = Math.sin(t * 2) * .04; c.save(); c.translate(x, y); c.rotate(.5); blob(c, 0, 0, R * 1.2 * (1 + ch), R * .75 * (1 - ch), '#d98c6a', .1, 4); c.restore(); c.fillStyle = '#c47b5a'; c.fillRect(x - R * .7, y - R * 1.2, R * .2, R * .6);
          c.strokeStyle = 'rgba(140,60,40,.5)'; c.lineWidth = 3; for (let k = 0; k < 5; k++) { c.beginPath(); c.arc(x + R * .1, y + R * .1, R * (.3 + k * .1), 2, 4.2); c.stroke(); }
          label(c, x - R * .6, y - R * 1, 'oesophagus', x - R * 1.4, y - R * 1.2); label(c, x + R * .9, y + R * .6, 'pyloric sphincter', x + R * 1.2, y + R * 1.1); label(c, x + R * .1, y + R * .2, 'muscle layers churn the food', x - R * 1.6, y + R * 1.2); glowRing(c, x + R * .2, y - R * .2, R * .25); },
        (c, x, y, R, w, h) => { c.fillStyle = '#e9a08a'; c.fillRect(0, h * .2, w, h * .7); for (let k = 0; k < 8; k++) { const px = w * (.08 + k * .12); c.fillStyle = '#c2675a'; c.beginPath(); c.moveTo(px - 14, h * .2); c.lineTo(px - 8, h * .75); c.lineTo(px + 8, h * .75); c.lineTo(px + 14, h * .2); c.fill();
            for (let q = 0; q < 4; q++) { c.fillStyle = q < 2 ? '#f4e6c8' : '#8fb3f0'; c.beginPath(); c.arc(px + (q % 2 ? 10 : -10), h * (.35 + q * .1), 6, 0, 7); c.fill(); } const f = (t * .5 + k * .2) % 1; c.fillStyle = '#e5483a'; c.font = 'bold 10px system-ui'; c.fillText('H⁺', px - 4, h * .7 - f * h * .55); }
          c.fillStyle = 'rgba(200,220,255,.35)'; c.fillRect(0, h * .12, w, h * .08); label(c, w * .2, h * .16, 'mucus protects the wall', w * .3, h * .07); label(c, w * .2 - 10, h * .35, 'mucus cells', w * .02 + 10, h * .45); label(c, w * .32 + 10, h * .55, 'parietal (acid) cells', w * .5, h * .9); glowRing(c, w * .44 + 10, h * .55, 24); },
        (c, x, y, R) => { cellBody(c, x, y, R * 1.1, R * .9, '#f0b8a8'); c.strokeStyle = '#9a4a3a'; c.lineWidth = 2; c.beginPath(); for (let k = 0; k <= 40; k++) { const a = Math.PI * 1.15 + k / 40 * Math.PI * .7; c.lineTo(x + Math.cos(a) * R * (.62 + .08 * Math.sin(k * 1.6)), y + Math.sin(a) * R * (.5 + .08 * Math.sin(k * 1.6))); } c.stroke();
          for (let k = 0; k < 6; k++) mito(c, x + R * (.6 - k * .22), y + R * .55, 12, .4 * k); for (let k = 0; k < 8; k++) { const p = (t * .6 + k / 8) % 1; c.fillStyle = '#e5483a'; c.font = 'bold 12px system-ui'; c.textAlign = 'center'; c.fillText('H⁺', x - R * .4 + k * R * .12, y - R * .4 - p * R * .7); c.fillStyle = '#2c9a59'; c.fillText('Cl⁻', x + R * .5 + (k % 3) * 12, y - R * .45 - p * R * .7); }
          label(c, x - R * .1, y - R * .5, 'folded membrane with proton pumps', x - R * 1.4, y - R * 1.2); label(c, x + R * .5, y + R * .55, 'mitochondria (energy for pumping)', x + R * .9, y + R * 1.15); c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText('Into the stomach: H⁺ + Cl⁻ → hydrochloric acid', x, y - R * 1.1); glowRing(c, x, y - R * .55, R * .22); },
        (c, x, y, R) => { const cut = (t * .4) % 1; const beads = 16; for (let k = 0; k < beads; k++) { const gap = cut > .5 && k >= beads / 2 ? R * .35 * (cut - .5) * 2 : 0, px = x - R * 1.5 + k * R * .2 + gap, py = y + Math.sin(k * .8) * R * .15; c.fillStyle = ['#e5483a', '#3d6fe6', '#2c9a59', '#e9a400'][k % 4]; c.beginPath(); c.arc(px, py, 10, 0, 7); c.fill(); if (k) { c.strokeStyle = T.mut; c.lineWidth = 2; } }
          c.save(); c.translate(x, y - R * .45 + (cut < .5 ? cut * 2 : 1) * R * .25); blob(c, 0, 0, R * .6, R * .38, '#7a4fd6', .08, 2); c.fillStyle = T.card; c.beginPath(); c.arc(0, R * .36, R * .14, 3.14, 0); c.fill(); c.restore();
          label(c, x, y - R * .5, 'pepsin (enzyme)', x + R * .9, y - R * 1.1); label(c, x - R * 1.3, y, 'protein chain of amino acids', x - R * 1.5, y + R * .9); c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText(cut > .5 ? 'Peptide bond broken: shorter pieces' : 'Active site fits the chain…', x, y + R * 1.2); }
      ],
      intestine: [
        (c, x, y, R) => { c.strokeStyle = '#c48a5e'; c.lineWidth = R * .26; c.lineJoin = 'round'; c.beginPath(); c.moveTo(x - R * 1.2, y + R * .95); c.lineTo(x - R * 1.2, y - R * .9); c.lineTo(x + R * 1.2, y - R * .9); c.lineTo(x + R * 1.2, y + R * .95); c.stroke();
          coil(c, x, y + R * .05, R * .95, R * .65, '#e6a77d', R * .14);
          label(c, x, y, 'small intestine (6 m, coiled)', x + R * .4, y + R * 1.25); label(c, x - R * 1.2, y - R * .5, 'large intestine', x - R * 1.65, y - R * 1.2); glowRing(c, x + R * .3, y - R * .1, R * .25); },
        (c, x, y, R, w, h) => { c.fillStyle = '#f0c3a5'; c.fillRect(0, h * .75, w, h * .25); for (let k = 0; k < 9; k++) { const px = w * (.07 + k * .11), sw = Math.sin(t * 1.5 + k) * 6; c.fillStyle = '#f4b38a'; c.beginPath(); c.moveTo(px - 18, h * .76); c.quadraticCurveTo(px - 22 + sw, h * .25, px + sw, h * .2); c.quadraticCurveTo(px + 22 + sw, h * .25, px + 18, h * .76); c.fill();
            c.strokeStyle = '#d6453a'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(px - 10, h * .76); c.quadraticCurveTo(px - 12 + sw, h * .35, px + sw, h * .3); c.quadraticCurveTo(px + 12 + sw, h * .35, px + 10, h * .76); c.stroke(); c.strokeStyle = '#f2e4a0'; c.lineWidth = 3; c.beginPath(); c.moveTo(px + sw * .5, h * .74); c.lineTo(px + sw, h * .32); c.stroke(); }
          label(c, w * .18, h * .3, 'villus', w * .25, h * .1); label(c, w * .29, h * .5, 'capillaries (sugars, amino acids)', w * .45, h * .1); label(c, w * .4, h * .6, 'lacteal (fats)', w * .55, h * .92); glowRing(c, w * .51, h * .24, 26); },
        (c, x, y, R) => { c.fillStyle = '#f6c9a8'; c.beginPath(); c.roundRect(x - R * .7, y - R * .8, R * 1.4, R * 1.8, 18); c.fill(); c.strokeStyle = '#a0603a'; c.lineWidth = 2; c.stroke(); for (let k = 0; k < 18; k++) { c.fillStyle = '#f6c9a8'; c.beginPath(); c.roundRect(x - R * .68 + k * R * .077, y - R * 1.05, R * .05, R * .28, 4); c.fill(); c.stroke(); }
          blob(c, x, y + R * .35, R * .25, R * .2, '#6b4c9a', .05, 1); for (let k = 0; k < 5; k++) mito(c, x - R * .4 + k * R * .2, y - R * .2, 10, k); for (let k = 0; k < 6; k++) { const p = (t * .5 + k / 6) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(x - R * .5 + k * R * .2, y - R * 1.3 + p * R * 2.6, 5, 0, 7); c.fill(); }
          label(c, x, y - R * .95, 'microvilli (brush border)', x + R * .9, y - R * 1.3); label(c, x, y + R * .35, 'nucleus', x - R * 1.3, y + R * .6); label(c, x + R * .4, y - R * .2, 'mitochondria for active transport', x + R * .9, y + R * .3); c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('● glucose: gut → cell → blood', x - R * 1.6, y + R * 1.25); glowRing(c, x - R * .3, y - R * .9, R * .2); },
        (c, x, y, R) => { c.fillStyle = '#f2d0a8'; c.fillRect(x - R * 1.6, y - 16, R * 3.2, 32); c.fillStyle = '#e9b98a'; for (let k = 0; k < 24; k++) { c.beginPath(); c.arc(x - R * 1.6 + k * R * .14, y - 16, 6, 0, 7); c.arc(x - R * 1.6 + k * R * .14, y + 16, 6, 0, 7); c.fill(); }
          [x - R * .6, x + R * .5].forEach((px, i) => { c.fillStyle = '#7a4fd6'; c.beginPath(); c.roundRect(px - 20, y - 30, 40, 60, 10); c.fill(); c.fillStyle = T.card; c.fillRect(px - 5, y - 30, 10, 60); const p = (t * .7 + i * .5) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(px, y - R * .9 + p * R * 1.8, 7, 0, 7); c.fill(); c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(px + 12, y - R * .9 + p * R * 1.8, 4, 0, 7); c.fill(); });
          const chain = (t * .3) % 1; for (let k = 0; k < 8; k++) { const sep = chain > .5 ? (k % 2) * 10 * (chain - .5) * 2 : 0; c.fillStyle = '#ffd86b'; c.beginPath(); c.arc(x - R * 1.4 + k * 18 + sep, y - R * 1.05, 7, 0, 7); c.fill(); }
          label(c, x - R * 1.3, y - R * 1.05, 'starch → glucose (amylase, maltase)', x - R * 1.5, y - R * 1.4); label(c, x - R * .6, y, 'carrier protein (glucose + Na⁺ together)', x - R * 1.5, y + R * 1.2); label(c, x + R * 1.5, y, 'cell membrane', x + R * 1.1, y + R * .7); }
      ],
      kidney: [
        (c, x, y, R) => { blob(c, x, y, R * .8, R * 1.15, '#9a3b4e', .06, 3); blob(c, x + R * .1, y, R * .55, R * .9, '#b8566a', .06, 3); for (let k = 0; k < 7; k++) { const a = -1.2 + k * .4; c.fillStyle = '#7a2a3a'; c.beginPath(); c.moveTo(x + R * .25, y); c.lineTo(x - R * .45 + Math.cos(a) * R * .1, y + Math.sin(a) * R * .8); c.lineTo(x - R * .35 + Math.cos(a) * R * .1, y + Math.sin(a) * R * .8 + 18); c.fill(); }
          c.fillStyle = '#f2e4a0'; c.fillRect(x + R * .55, y - 6, R * .8, 12); c.fillStyle = '#e5483a'; c.fillRect(x + R * .55, y - R * .3, R * .8, 9); c.fillStyle = '#3d6fe6'; c.fillRect(x + R * .55, y + R * .25, R * .8, 9);
          label(c, x - R * .7, y - R * .7, 'cortex', x - R * 1.4, y - R * 1.1); label(c, x - R * .3, y + R * .2, 'medulla', x - R * 1.5, y + R * .8); label(c, x + R * 1.2, y, 'ureter (to bladder)', x + R * 1.3, y + R * .7); label(c, x + R * 1.1, y - R * .27, 'renal artery', x + R * 1.3, y - R * .8); glowRing(c, x - R * .5, y - R * .4, R * .25); },
        (c, x, y, R) => { c.strokeStyle = '#e5483a'; c.lineWidth = 4; c.beginPath(); for (let k = 0; k < 30; k++) { const a = k * .7; c.lineTo(x - R * .9 + Math.cos(a) * R * .2, y - R * .7 + Math.sin(a) * R * .2); } c.stroke(); c.strokeStyle = '#d9c06a'; c.lineWidth = 3; c.beginPath(); c.arc(x - R * .9, y - R * .7, R * .3, 0, 7); c.stroke();
          c.strokeStyle = '#d9c06a'; c.lineWidth = 9; c.beginPath(); c.moveTo(x - R * .6, y - R * .7); c.bezierCurveTo(x - R * .1, y - R * 1.1, x + R * .2, y - R * .4, x - R * .1, y - R * .3); c.lineTo(x - R * .1, y + R * .9); c.quadraticCurveTo(x + R * .2, y + R * 1.2, x + R * .45, y + R * .9); c.lineTo(x + R * .45, y - R * .4); c.bezierCurveTo(x + R * .7, y - R * .8, x + R * 1.1, y - R * .4, x + R * 1.1, y + R * 1.2); c.stroke();
          const p = (t * .25) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(x - R * .1, y - R * .3 + p * R * 1.2, 5, 0, 7); c.fill(); c.fillStyle = '#3d6fe6'; c.font = 'bold 10px system-ui'; c.fillText('H₂O', x + R * .5, y + p * R * .8);
          label(c, x - R * .9, y - R * .7, 'glomerulus: filters blood', x - R * 1.6, y - R * 1.2); label(c, x - R * .1, y + R * .3, 'loop of Henle', x - R * 1.2, y + R * .9); label(c, x + R * 1.1, y + R * .8, 'collecting duct', x + R * 1.3, y + R * 1.2); glowRing(c, x + R * .45, y + R * .2, R * .2); },
        (c, x, y, R) => { cellBody(c, x, y, R * .9, R * 1, '#e6b0b8'); for (let k = 0; k < 16; k++) { c.fillStyle = '#e6b0b8'; c.beginPath(); c.roundRect(x - R * .7 + k * R * .09, y - R * 1.25, R * .06, R * .3, 4); c.fill(); }
          for (let k = 0; k < 10; k++) mito(c, x - R * .7 + (k % 5) * R * .35, y + R * (k < 5 ? .55 : .75), 11, 1.2); for (let k = 0; k < 6; k++) { c.fillStyle = '#7a4fd6'; c.fillRect(x - R * .85 + k * R * .3, y + R * .95, 10, 12); }
          label(c, x, y - R * 1.1, 'microvilli: bigger surface', x + R * .9, y - R * 1.3); label(c, x + R * .3, y + R * .6, 'many mitochondria (ATP)', x + R * 1, y + R * .5); label(c, x - R * .5, y + R * 1, 'pumps and channels', x - R * 1.5, y + R * 1.2); glowRing(c, x + R * .1, y - R * .3, R * .2); },
        (c, x, y, R) => { c.fillStyle = '#f2d0a8'; c.fillRect(x - R * 1.6, y - R * .35, R * 3.2, R * .7); c.fillStyle = '#e9b98a'; for (let k = 0; k < 24; k++) { c.beginPath(); c.arc(x - R * 1.6 + k * R * .14, y - R * .35, 7, 0, 7); c.arc(x - R * 1.6 + k * R * .14, y + R * .35, 7, 0, 7); c.fill(); }
          [-R * .7, R * .1, R * .9].forEach((dx, i) => { c.fillStyle = '#3d9ad6'; c.beginPath(); c.roundRect(x + dx - 22, y - R * .45, 44, R * .9, 12); c.fill(); c.fillStyle = T.card; c.beginPath(); c.roundRect(x + dx - 5, y - R * .45, 10, R * .9, 5); c.fill();
            for (let k = 0; k < 4; k++) { const p = (t * .8 + k / 4 + i * .3) % 1, wy = y - R * .8 + p * R * 1.6; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(x + dx, wy, 5, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(x + dx - 5, wy + 3, 3, 0, 7); c.arc(x + dx + 5, wy + 3, 3, 0, 7); c.fill(); } });
          label(c, x - R * .7, y, 'aquaporin channel', x - R * 1.5, y - R * 1); label(c, x + R * .9, y - R * .6, 'water molecules in single file', x + R * .6, y - R * 1.1); label(c, x + R * 1.5, y + R * .35, 'cell membrane', x + R * 1, y + R * .9); }
      ]
    };
    return { frame(dt) {
      t += dt; anim = Math.min(1, anim + dt * 3); mis.check({});
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      c.save(); if (anim < 1) { const k = .6 + .4 * anim; c.globalAlpha = anim; c.translate(w / 2, h / 2); c.scale(k, k); c.translate(-w / 2, -h / 2); }
      if (!organ) { ring = null; body(c, w, h); } else zoomed(c, w, h);
      c.restore();
    } };
  } });
})();
