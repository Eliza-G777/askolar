/* Physics → Mechanics: Mini CAD studio (a small taste of SolidWorks).
   Build a part from boxes, cylinders, spheres and extruded sketches; cut holes; turn it in 3D;
   choose a material and get volume and mass; see a 3-view engineering drawing; export STL for 3D printing. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const MATERIALS = { aluminium: ['Aluminium', 2.70], steel: ['Steel', 7.85], copper: ['Copper', 8.96], pla: ['PLA plastic (3D printing)', 1.24], wood: ['Pine wood', 0.50], concrete: ['Concrete', 2.40] };
const COLORS = ['#7c93b8', '#c9a227', '#6aa84f', '#c2410c', '#7a4fd6', '#0e8a8a'];
const DEFAULT = [
  { type: 'box', op: 'add', x: 0, y: 0, z: 0, w: 80, d: 40, h: 8, rot: 0, color: '#7c93b8', name: 'Base plate' },
  { type: 'box', op: 'add', x: -36, y: 0, z: 8, w: 8, d: 40, h: 50, rot: 0, color: '#7c93b8', name: 'Upright' }
];
// ---- geometry: every feature becomes polygons (lists of [x,y,z]) in world space (mm, z up)
const rotZ = (p, a, o) => { const c = Math.cos(a), s = Math.sin(a); return [o[0] + p[0] * c - p[1] * s, o[1] + p[0] * s + p[1] * c, o[2] + p[2]]; };
function mesh(f) {
  const a = (f.rot || 0) * Math.PI / 180, o = [f.x, f.y, f.z], P = p => rotZ(p, a, o), faces = [];
  if (f.type === 'box') { const x = f.w / 2, y = f.d / 2, h = f.h, v = [[-x, -y, 0], [x, -y, 0], [x, y, 0], [-x, y, 0], [-x, -y, h], [x, -y, h], [x, y, h], [-x, y, h]].map(P);
    [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]].forEach(q => faces.push(q.map(i => v[i]))); }
  else if (f.type === 'cyl') { const n = 32, top = [], bot = []; for (let i = 0; i < n; i++) { const t = i / n * Math.PI * 2; bot.push(P([f.r * Math.cos(t), f.r * Math.sin(t), 0])); top.push(P([f.r * Math.cos(t), f.r * Math.sin(t), f.h])); }
    faces.push([...bot].reverse(), top); for (let i = 0; i < n; i++) { const j = (i + 1) % n; faces.push([bot[i], bot[j], top[j], top[i]]); } }
  else if (f.type === 'sphere') { const la = 12, lo = 20, pt = (i, j) => { const th = i / la * Math.PI, ph = j / lo * Math.PI * 2; return P([f.r * Math.sin(th) * Math.cos(ph), f.r * Math.sin(th) * Math.sin(ph), f.r + f.r * Math.cos(th)]); };
    for (let i = 0; i < la; i++) for (let j = 0; j < lo; j++) faces.push([pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)]); }
  else if (f.type === 'extrude') { let pts = f.pts || []; if (area2(pts) < 0) pts = [...pts].reverse(); const bot = pts.map(p => P([p[0], p[1], 0])), top = pts.map(p => P([p[0], p[1], f.h]));
    faces.push([...bot].reverse(), top); pts.forEach((_, i) => { const j = (i + 1) % pts.length; faces.push([bot[i], bot[j], top[j], top[i]]); }); }
  return faces;
}
const area2 = pts => pts.reduce((s, p, i) => { const q = pts[(i + 1) % pts.length]; return s + p[0] * q[1] - q[0] * p[1]; }, 0) / 2;
const volume = f => f.type === 'box' ? f.w * f.d * f.h : f.type === 'cyl' ? Math.PI * f.r * f.r * f.h : f.type === 'sphere' ? 4 / 3 * Math.PI * f.r ** 3 : f.type === 'extrude' ? Math.abs(area2(f.pts || [])) * f.h : 0;
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const normal = poly => { let n = [0, 0, 0]; for (let i = 0; i < poly.length; i++) { const a = poly[i], b = poly[(i + 1) % poly.length]; n[0] += (a[1] - b[1]) * (a[2] + b[2]); n[1] += (a[2] - b[2]) * (a[0] + b[0]); n[2] += (a[0] - b[0]) * (a[1] + b[1]); } const l = Math.hypot(...n) || 1; return n.map(v => v / l); };
// triangles for STL (ear clipping, so L-shaped sketches export correctly)
function triangulate(poly) {
  if (poly.length === 3) return [poly]; if (poly.length === 4) return [[poly[0], poly[1], poly[2]], [poly[0], poly[2], poly[3]]];
  const n = normal(poly), idx = poly.map((_, i) => i), tris = []; let guard = 0;
  while (idx.length > 3 && guard++ < 500) { let cut = false;
    for (let k = 0; k < idx.length; k++) { const i0 = idx[(k + idx.length - 1) % idx.length], i1 = idx[k], i2 = idx[(k + 1) % idx.length], a = poly[i0], b = poly[i1], c = poly[i2];
      if (dot(cross(sub(b, a), sub(c, b)), n) <= 0) continue;
      const inside = idx.some(j => { if (j === i0 || j === i1 || j === i2) return false; const p = poly[j]; return [[a, b], [b, c], [c, a]].every(([u, v]) => dot(cross(sub(v, u), sub(p, u)), n) >= 0); });
      if (inside) continue; tris.push([a, b, c]); idx.splice(k, 1); cut = true; break; }
    if (!cut) break; }
  if (idx.length === 3) tris.push(idx.map(i => poly[i])); return tris;
}

// ---- Solid geometry for the STL file: joins the added parts and really subtracts the holes
// (a small BSP-tree method, after Evan Wallace's csg.js, MIT licence), so 3D-printed parts come out with real holes.
const CSG = (() => {
  const EPS = 1e-4;
  const plane = vs => { const n = normal(vs); return { n, w: dot(n, vs[0]) }; };
  const flipP = p => ({ n: p.n.map(v => -v), w: -p.w });
  const poly = (vs, pl) => ({ vs, pl: pl || plane(vs) });
  const lerp3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
  function split(pl, p, cf, cb, f, b) {
    let type = 0; const types = p.vs.map(v => { const t = dot(pl.n, v) - pl.w, ty = t < -EPS ? 2 : t > EPS ? 1 : 0; type |= ty; return ty; });
    if (type === 0) (dot(pl.n, p.pl.n) > 0 ? cf : cb).push(p);
    else if (type === 1) f.push(p); else if (type === 2) b.push(p);
    else { const F = [], B = [];
      for (let i = 0; i < p.vs.length; i++) { const j = (i + 1) % p.vs.length, ti = types[i], tj = types[j], vi = p.vs[i], vj = p.vs[j];
        if (ti !== 2) F.push(vi); if (ti !== 1) B.push(vi);
        if ((ti | tj) === 3) { const t = (pl.w - dot(pl.n, vi)) / dot(pl.n, sub(vj, vi)), v = lerp3(vi, vj, t); F.push(v); B.push(v); } }
      if (F.length >= 3) f.push(poly(F, p.pl)); if (B.length >= 3) b.push(poly(B, p.pl)); }
  }
  class Node {
    constructor(ps) { this.pl = null; this.f = null; this.b = null; this.ps = []; if (ps) this.build(ps); }
    invert() { this.ps = this.ps.map(p => poly([...p.vs].reverse(), flipP(p.pl))); if (this.pl) this.pl = flipP(this.pl); if (this.f) this.f.invert(); if (this.b) this.b.invert(); [this.f, this.b] = [this.b, this.f]; }
    clip(ps) { if (!this.pl) return ps.slice(); let f = [], b = []; ps.forEach(p => split(this.pl, p, f, b, f, b)); if (this.f) f = this.f.clip(f); b = this.b ? this.b.clip(b) : []; return f.concat(b); }
    clipTo(n) { this.ps = n.clip(this.ps); if (this.f) this.f.clipTo(n); if (this.b) this.b.clipTo(n); }
    all() { return this.ps.concat(this.f ? this.f.all() : [], this.b ? this.b.all() : []); }
    build(ps) { if (!ps.length) return; if (!this.pl) this.pl = ps[0].pl; const f = [], b = []; ps.forEach(p => split(this.pl, p, this.ps, this.ps, f, b));
      if (f.length) { if (!this.f) this.f = new Node(); this.f.build(f); } if (b.length) { if (!this.b) this.b = new Node(); this.b.build(b); } }
  }
  const clean = faces => faces.map(vs => vs.filter((v, i) => { const q = vs[(i + 1) % vs.length]; return Math.hypot(v[0] - q[0], v[1] - q[1], v[2] - q[2]) > 1e-6; })).filter(vs => vs.length >= 3 && Math.hypot(...cross(sub(vs[1], vs[0]), sub(vs[2], vs[0]))) > 1e-9).map(vs => poly(vs));
  const union = (A, B) => { const a = new Node(A), b = new Node(B); a.clipTo(b); b.clipTo(a); b.invert(); b.clipTo(a); b.invert(); a.build(b.all()); return a.all(); };
  const subtract = (A, B) => { const a = new Node(A), b = new Node(B); a.invert(); a.clipTo(b); b.clipTo(a); b.invert(); b.clipTo(a); b.invert(); a.build(b.all()); a.invert(); return a.all(); };
  return { clean, union, subtract };
})();
// The finished solid as polygons: all "add" features joined, then every "cut" removed.
function solidOf(feats) {
  let acc = null;
  feats.filter(f => f.op !== 'cut').forEach(f => { const m = CSG.clean(mesh(f)); acc = acc ? CSG.union(acc, m) : m; });
  if (!acc) return [];
  feats.filter(f => f.op === 'cut').forEach(f => { acc = CSG.subtract(acc, CSG.clean(mesh(f))); });
  return acc.map(p => p.vs);
}
STEM.cadSolid = solidOf; // used by the tests
SIMS.push({ id: 'cad-studio', subject: 'physics', position: 11, title: 'Mini CAD: design a 3D part', level: 'Grade 9–12',
  blurb: 'Build a part from boxes, cylinders and extruded sketches, turn it in 3D, choose a material and get its volume and mass. Save it as a project.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['3D model', 'Engineering drawing'], aria: '3D part: drag to turn it, scroll to zoom, click to select a feature', tall: true, panel: `
      <div><b class="flabel">Add a feature</b><div class="ktool adds"><button type="button" class="btn ghost" data-a="box">Box</button><button type="button" class="btn ghost" data-a="cyl">Cylinder</button><button type="button" class="btn ghost" data-a="sphere">Sphere</button><button type="button" class="btn ghost" data-a="extrude">Sketch + extrude</button><button type="button" class="btn ghost" data-a="hole">Hole (cut)</button></div></div>
      <div><b class="flabel">Feature tree</b><ul class="plist ftree"></ul></div>
      <div class="out fedit"></div>
      <div class="grid2"><label><b>Material</b><select class="mat">${Object.entries(MATERIALS).map(([k, [n, d]]) => `<option value="${k}">${n} (${d} g/cm³)</option>`).join('')}</select></label>
      <label><b>View</b><span class="ktool vbtn"><button type="button" class="btn ghost" data-v="iso">Iso</button><button type="button" class="btn ghost" data-v="front">Front</button><button type="button" class="btn ghost" data-v="top">Top</button><button type="button" class="btn ghost" data-v="right">Right</button></span></label></div>
      <div class="stats"><div class="stat"><small>Volume</small><b class="o-v">–</b></div><div class="stat"><small>Mass</small><b class="o-m">–</b></div><div class="stat"><small>Size (W × D × H)</small><b class="o-s">–</b></div><div class="stat"><small>Features</small><b class="o-n">–</b></div></div>
      <div class="row"><button type="button" class="btn ghost rec">Record mass</button><button type="button" class="btn ghost stl">Export STL (3D print)</button></div>` });
    let feats = [], sel = null, view = 0, cam = { yaw: -0.7, pitch: 0.55, zoom: 1 }, nid = 1, drag = null, faceCache = [];
    const load = list => { feats = (list || []).map(f => ({ ...f, id: nid++ })); sel = feats[0] || null; tree(); editor(); };
    kit.views(el, ['3D model', 'Engineering drawing'], v => view = v);
    el.querySelectorAll('.vbtn button').forEach(b => b.onclick = () => Object.assign(cam, { iso: { yaw: -0.7, pitch: 0.55 }, front: { yaw: 0, pitch: 0 }, top: { yaw: 0, pitch: Math.PI / 2 - 0.001 }, right: { yaw: -Math.PI / 2, pitch: 0 } }[b.dataset.v]));
    const mat = () => MATERIALS[$('.mat', el).value];
    const totals = () => { const V = feats.reduce((s, f) => s + (f.op === 'cut' ? -1 : 1) * volume(f), 0); const pts = feats.filter(f => f.op !== 'cut').flatMap(f => mesh(f).flat()); const bb = pts.length ? [0, 1, 2].map(k => Math.max(...pts.map(p => p[k])) - Math.min(...pts.map(p => p[k]))) : [0, 0, 0]; return { V, m: Math.max(0, V) / 1000 * mat()[1], bb }; };
    const log = kit.logger(el, ['Features', 'Material', 'Volume (cm³)', 'Mass (g)', 'Size (mm)'], { name: 'cad-parts' });
    $('.rec', el).onclick = () => { const t = totals(); log.add([feats.length, mat()[0], (t.V / 1000).toFixed(2), t.m.toFixed(1), t.bb.map(v => v.toFixed(0)).join(' × ')]); };
    const mis = kit.missions(el, [
      { id: 'three', title: 'Build a part with at least 3 features', hint: 'Combine boxes, cylinders and sketches.', check: () => feats.length >= 3 && feats.filter(f => f.op !== 'cut').length >= 2 },
      { id: 'hole', title: 'Cut a hole through your part', hint: 'Use “Hole (cut)” and place it inside a solid. Holes make parts lighter and let bolts through.', check: () => feats.some(f => f.op === 'cut') },
      { id: 'mass', title: 'Design an aluminium part of 100 g (±5 g)', hint: 'Mass = volume × density. 100 g of aluminium is about 37 cm³.', check: () => $('.mat', el).value === 'aluminium' && Math.abs(totals().m - 100) <= 5 }
    ], 'cad-studio');
    // ---- feature tree and editor
    const label = f => f.name || ({ box: 'Box', cyl: 'Cylinder', sphere: 'Sphere', extrude: 'Extrusion' })[f.type];
    const tree = () => { $('.ftree', el).innerHTML = feats.map(f => `<li class="${f === sel ? 'on' : ''}" data-id="${f.id}"><span class="sw" style="background:${f.op === 'cut' ? 'transparent' : f.color};border:2px ${f.op === 'cut' ? 'dashed' : 'solid'} ${f.color}"></span><span><b>${E(label(f))}</b> <small class="muted">${f.op === 'cut' ? 'cut' : 'add'} · ${(volume(f) / 1000).toFixed(1)} cm³</small></span></li>`).join('') || '<li class="empty">Empty: add a feature.</li>';
      el.querySelectorAll('.ftree li[data-id]').forEach(li => li.onclick = () => { sel = feats.find(f => f.id === +li.dataset.id); tree(); editor(); }); };
    const num = (k, lab, min, max, step = 1) => `<label><b>${lab}</b><input type="number" data-k="${k}" min="${min}" max="${max}" step="${step}" value="${+(+sel[k]).toFixed(2)}"></label>`;
    const editor = () => { const box = $('.fedit', el); if (!sel) { box.innerHTML = '<p class="note">Select a feature in the tree or click it in the 3D view. Drag the model to turn it; scroll to zoom.</p>'; return; }
      const dims = sel.type === 'box' ? num('w', 'Width (mm)', 1, 500) + num('d', 'Depth (mm)', 1, 500) + num('h', 'Height (mm)', 1, 500) : sel.type === 'cyl' ? num('r', 'Radius (mm)', 1, 250) + num('h', 'Height (mm)', 1, 500) : sel.type === 'sphere' ? num('r', 'Radius (mm)', 1, 250) : num('h', 'Extrude height (mm)', 1, 500);
      box.innerHTML = `<div class="row between"><input class="fname" maxlength="40" value="${E(label(sel))}" aria-label="Feature name"><span class="row tight">${sel.type === 'extrude' ? '<button type="button" class="btn ghost sm sk">Edit sketch</button>' : ''}<button type="button" class="btn ghost sm dup">Copy</button><button type="button" class="btn ghost sm del">Delete</button></span></div>
        <div class="grid3">${dims}${num('x', 'Move x (mm)', -500, 500)}${num('y', 'Move y (mm)', -500, 500)}${num('z', 'Move z (mm)', -500, 500)}${sel.type !== 'sphere' ? num('rot', 'Turn (°)', -360, 360, 5) : ''}
        <label><b>Operation</b><select data-k="op"><option value="add" ${sel.op !== 'cut' ? 'selected' : ''}>Add material</option><option value="cut" ${sel.op === 'cut' ? 'selected' : ''}>Cut (remove)</option></select></label>
        <label><b>Colour</b><input type="color" data-k="color" value="${sel.color}"></label></div>`;
      box.querySelectorAll('[data-k]').forEach(i => i.oninput = () => { const k = i.dataset.k; sel[k] = i.type === 'number' ? (isFinite(+i.value) ? +i.value : sel[k]) : i.value; if (k === 'op') sel.color = sel.op === 'cut' ? '#334155' : COLORS[0]; tree(); });
      $('.fname', box).oninput = e => { sel.name = e.target.value; tree(); };
      $('.del', box).onclick = () => { feats = feats.filter(f => f !== sel); sel = feats[0] || null; tree(); editor(); };
      $('.dup', box).onclick = () => { const c = { ...JSON.parse(JSON.stringify(sel)), id: nid++, x: sel.x + 10, name: label(sel) + ' copy' }; feats.push(c); sel = c; tree(); editor(); };
      const sk = $('.sk', box); if (sk) sk.onclick = () => sketch(sel);
    };
    load(DEFAULT); $('.mat', el).value = 'pla';
    kit.projects(el, { kind: 'cad', defaultTitle: 'My 3D part', getData: () => ({ material: $('.mat', el).value, feats: feats.map(({ id, ...f }) => f) }), setData: d => { if (d && d.material) $('.mat', el).value = d.material; load(d && d.feats ? d.feats : []); },
      describe: () => { const t = totals(); return `${feats.length} features, ${(t.V / 1000).toFixed(1)} cm³, ${t.m.toFixed(0)} g of ${mat()[0].toLowerCase()}.`; } });
    el.querySelectorAll('.adds button').forEach(b => b.onclick = () => {
      const t = b.dataset.a, col = COLORS[feats.length % COLORS.length];
      const f = t === 'box' ? { type: 'box', op: 'add', x: 0, y: 0, z: 0, w: 30, d: 30, h: 30, rot: 0, color: col } : t === 'cyl' ? { type: 'cyl', op: 'add', x: 0, y: 0, z: 0, r: 15, h: 30, rot: 0, color: col } : t === 'sphere' ? { type: 'sphere', op: 'add', x: 0, y: 0, z: 0, r: 15, color: col }
        : t === 'hole' ? { type: 'cyl', op: 'cut', x: 0, y: 0, z: -1, r: 5, h: 60, rot: 0, color: '#334155', name: 'Hole' } : { type: 'extrude', op: 'add', x: 0, y: 0, z: 0, h: 10, rot: 0, color: col, pts: [[-20, -10], [20, -10], [20, 0], [0, 0], [0, 20], [-20, 20]] };
      f.id = nid++; feats.push(f); sel = f; tree(); editor(); STEM.markTried('cad-studio'); if (t === 'extrude') sketch(f);
    });
    // ---- 2D sketch editor for extrusions
    function sketch(f) {
      const m = STEM.ui.modal(`<h3>Sketch the shape (top view)</h3><p class="note">Click to add corners (each square is 5 mm). Drag a corner to move it. Right-click or double-click a corner to remove it. The shape closes by itself.</p><canvas class="skc" style="width:100%;height:360px;border:1px solid var(--line);border-radius:8px;touch-action:none"></canvas><div class="row between"><span class="note ska"></span><span class="row"><button type="button" class="btn ghost clr">Clear</button><button type="button" class="btn y ok">Use this shape</button></span></div>`, { wide: true });
      const cv = $('.skc', m.el); let pts = (f.pts || []).map(p => [...p]), dragI = -1; const S = 6; // px per mm
      const toMM = e => { const r = cv.getBoundingClientRect(); return [Math.round(((e.clientX - r.left) - r.width / 2) / S / 5) * 5, Math.round(-((e.clientY - r.top) - r.height / 2) / S / 5) * 5]; };
      const near = p => pts.findIndex(q => Math.hypot(q[0] - p[0], q[1] - p[1]) < 4);
      const draw = () => { const { c, w, h } = fit(cv); c.fillStyle = T.bg; c.fillRect(0, 0, w, h); c.strokeStyle = T.mut; c.globalAlpha = .25; for (let x = w / 2 % (S * 5); x < w; x += S * 5) { c.beginPath(); c.moveTo(x, 0); c.lineTo(x, h); c.stroke(); } for (let y = h / 2 % (S * 5); y < h; y += S * 5) { c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke(); } c.globalAlpha = 1;
        c.strokeStyle = T.ink; c.beginPath(); c.moveTo(w / 2, 0); c.lineTo(w / 2, h); c.moveTo(0, h / 2); c.lineTo(w, h / 2); c.stroke();
        const P = p => [w / 2 + p[0] * S, h / 2 - p[1] * S];
        if (pts.length > 2) { c.fillStyle = 'rgba(61,111,230,.2)'; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...P(p)) : c.moveTo(...P(p))); c.closePath(); c.fill(); }
        c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...P(p)) : c.moveTo(...P(p))); if (pts.length > 2) c.closePath(); c.stroke();
        pts.forEach(p => { c.fillStyle = '#1b3a8c'; c.beginPath(); c.arc(...P(p), 5, 0, 7); c.fill(); });
        $('.ska', m.el).textContent = pts.length > 2 ? `Area ${Math.abs(area2(pts)).toFixed(0)} mm² · ${pts.length} corners` : 'Add at least 3 corners'; };
      cv.addEventListener('pointerdown', e => { const p = toMM(e), i = near(p); if (e.button === 2) { if (i >= 0) pts.splice(i, 1); draw(); return; } if (i >= 0) dragI = i; else { pts.push(p); dragI = pts.length - 1; } cv.setPointerCapture(e.pointerId); draw(); });
      cv.addEventListener('pointermove', e => { if (dragI >= 0) { pts[dragI] = toMM(e); draw(); } });
      cv.addEventListener('pointerup', () => { dragI = -1; });
      cv.addEventListener('dblclick', e => { const i = near(toMM(e)); if (i >= 0) { pts.splice(i, 1); draw(); } });
      cv.addEventListener('contextmenu', e => e.preventDefault());
      $('.clr', m.el).onclick = () => { pts = []; draw(); };
      $('.ok', m.el).onclick = () => { if (pts.length < 3) { STEM.ui.toast('Add at least 3 corners'); return; } f.pts = pts; m.close(); tree(); editor(); };
      requestAnimationFrame(draw);
    }
    // ---- STL export
    $('.stl', el).onclick = () => {
      const adds = feats.filter(f => f.op !== 'cut'); if (!adds.length) { STEM.ui.toast('Nothing to export yet'); return; }
      let solid; try { solid = solidOf(feats); } catch (e) { console.error(e); solid = adds.flatMap(f => mesh(f)); }
      let out = 'solid brana_part\n', nt = 0;
      solid.forEach(poly => triangulate(poly).forEach(t => { const n = normal(t); nt++; out += ` facet normal ${n.map(v => v.toFixed(5)).join(' ')}\n  outer loop\n${t.map(p => `   vertex ${p.map(v => v.toFixed(3)).join(' ')}`).join('\n')}\n  endloop\n endfacet\n`; }));
      out += 'endsolid brana_part\n'; STEM.ui.download('brana-part.stl', out, 'model/stl');
      STEM.ui.toast(`Exported ${nt} triangles${feats.some(f => f.op === 'cut') ? ', with the holes cut out' : ''}. Open the file in a slicer (Cura, PrusaSlicer) to print.`);
    };
    // ---- 3D view: orbit, zoom, pick
    const cv = $('.fig canvas', el);
    cv.addEventListener('pointerdown', e => { drag = { x: e.clientX, y: e.clientY, yaw: cam.yaw, pitch: cam.pitch, moved: false }; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { if (!drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 3) drag.moved = true; cam.yaw = drag.yaw + dx * 0.01; cam.pitch = clamp(drag.pitch + dy * 0.01, -1.55, 1.55); });
    cv.addEventListener('pointerup', e => { if (drag && !drag.moved && view === 0) { const r = cv.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top;
      for (let i = faceCache.length - 1; i >= 0; i--) { const fc = faceCache[i]; if (inPoly(px, py, fc.pts)) { sel = fc.f; tree(); editor(); break; } } } drag = null; });
    cv.addEventListener('wheel', e => { e.preventDefault(); cam.zoom = clamp(cam.zoom * (e.deltaY < 0 ? 1.1 : 1 / 1.1), 0.2, 6); }, { passive: false });
    const inPoly = (x, y, p) => { let ins = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > y) !== (p[j][1] > y) && x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) ins = !ins; return ins; };
    const shade = (hex, k) => { const n = parseInt(hex.slice(1), 16), r = n >> 16, g = (n >> 8) & 255, b = n & 255; return `rgb(${Math.round(r * k)},${Math.round(g * k)},${Math.round(b * k)})`; };
    return { frame() {
      const t = totals(); $('.o-v', el).textContent = (t.V / 1000).toFixed(2) + ' cm³'; $('.o-m', el).textContent = t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'; $('.o-s', el).textContent = t.bb.map(v => v.toFixed(0)).join(' × ') + ' mm'; $('.o-n', el).textContent = feats.length;
      const cuts = feats.filter(f => f.op === 'cut'); kit.warn(el, cuts.some(cf => !feats.some(f => f.op !== 'cut' && overlaps(f, cf))) ? '<b>Cut in empty space:</b> a hole only removes material where there is some. Move the cut so it goes through a solid feature.' : null);
      mis.check({});
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const all = feats.flatMap(f => mesh(f).map(poly => ({ f, poly }))); const pts = all.flatMap(a => a.poly);
      const ctr = pts.length ? [0, 1, 2].map(k => (Math.max(...pts.map(p => p[k])) + Math.min(...pts.map(p => p[k]))) / 2) : [0, 0, 0];
      const size = pts.length ? Math.max(...[0, 1, 2].map(k => Math.max(...pts.map(p => p[k])) - Math.min(...pts.map(p => p[k])))) : 50;
      if (view === 0) {
        const cy = Math.cos(cam.yaw), sy = Math.sin(cam.yaw), cp = Math.cos(cam.pitch), sp = Math.sin(cam.pitch), sc = Math.min(w, h) * 0.55 / (size || 1) * cam.zoom, D = size * 4;
        const view3 = p => { const x = p[0] - ctr[0], y = p[1] - ctr[1], z = p[2] - ctr[2]; const x1 = x * cy - y * sy, y1 = x * sy + y * cy; const y2 = y1 * cp - z * sp, z2 = y1 * sp + z * cp; return [x1, z2, y2]; }; // screen x, screen up, depth (toward viewer is negative)
        const proj = v => { const k = D / (D + v[2]); return [w / 2 + v[0] * sc * k, h / 2 - v[1] * sc * k]; };
        // floor grid
        c.strokeStyle = T.mut; c.globalAlpha = .18; c.lineWidth = 1; const gz = Math.min(...(pts.length ? pts.map(p => p[2]) : [0])), step = size > 150 ? 20 : 10, ext = Math.ceil(size / step) * step;
        for (let g = -ext; g <= ext; g += step) { const a = proj(view3([ctr[0] + g, ctr[1] - ext, gz])), b = proj(view3([ctr[0] + g, ctr[1] + ext, gz])), a2 = proj(view3([ctr[0] - ext, ctr[1] + g, gz])), b2 = proj(view3([ctr[0] + ext, ctr[1] + g, gz])); c.beginPath(); c.moveTo(...a); c.lineTo(...b); c.moveTo(...a2); c.lineTo(...b2); c.stroke(); } c.globalAlpha = 1;
        const light = [0.4, 0.7, -0.6];
        const list = all.map(a => { const vs = a.poly.map(view3); const n = normal(vs); const depth = vs.reduce((s, v) => s + v[2], 0) / vs.length; return { ...a, vs, n, depth }; })
          .filter(a => a.f.op === 'cut' || a.n[2] > -0.02).sort((A, B) => B.depth - A.depth);
        faceCache = [];
        list.forEach(a => { const P = a.vs.map(proj); const cut = a.f.op === 'cut'; const lam = clamp(dot(a.n, [-0.33, -0.78, 0.53]), 0, 1) * 0.55 + 0.45;
          c.beginPath(); P.forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.closePath();
          if (cut) { c.fillStyle = 'rgba(15,23,42,.10)'; c.fill(); if (a.poly.length !== 4 || a.f.type === 'box') { c.setLineDash([4, 3]); c.strokeStyle = a.f === sel ? '#3d6fe6' : 'rgba(15,23,42,.7)'; c.lineWidth = 1.4; c.stroke(); c.setLineDash([]); } }
          else { c.fillStyle = shade(a.f.color, lam); c.fill(); c.strokeStyle = a.f === sel ? '#3d6fe6' : 'rgba(0,0,0,.25)'; c.lineWidth = a.f === sel ? 1.6 : (a.poly.length > 4 ? 1 : .6); c.stroke(); }
          faceCache.push({ f: a.f, pts: P }); });
        // axis triad
        const o = [60, h - 50]; [[[30, 0, 0], '#d64535', 'x'], [[0, 30, 0], '#2c9a59', 'y'], [[0, 0, 30], '#3d6fe6', 'z']].forEach(([v, col, n]) => { const x = v[0] * cy - v[1] * sy, y1 = v[0] * sy + v[1] * cy, up = y1 * sp + v[2] * cp; c.strokeStyle = col; c.lineWidth = 2.5; c.beginPath(); c.moveTo(...o); c.lineTo(o[0] + x, o[1] - up); c.stroke(); c.fillStyle = col; c.font = 'bold 12px system-ui'; c.fillText(n, o[0] + x * 1.2, o[1] - up * 1.2); });
        c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('Drag to turn · scroll to zoom · click a face to select it', 12, 20);
      } else {
        // three-view engineering drawing (first-angle style labels), wireframe outlines
        const pad = 30, cw = (w - pad * 3) / 2, ch = (h - pad * 3) / 2, s = Math.min(cw, ch) * 0.8 / (size || 1);
        const views = [['Front (x–z)', p => [p[0], p[2]], pad, pad], ['Right (y–z)', p => [p[1], p[2]], pad * 2 + cw, pad], ['Top (x–y)', p => [p[0], p[1]], pad, pad * 2 + ch]];
        views.forEach(([name, pr, ox, oy]) => { c.strokeStyle = T.mut; c.globalAlpha = .4; c.strokeRect(ox, oy, cw, ch); c.globalAlpha = 1; c.fillStyle = T.ink; c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText(name, ox + 6, oy + 16);
          const P2 = pts.map(pr), mn = [Math.min(...P2.map(p => p[0])), Math.min(...P2.map(p => p[1]))], mx = [Math.max(...P2.map(p => p[0])), Math.max(...P2.map(p => p[1]))];
          const X = v => ox + cw / 2 + (v - (mn[0] + mx[0]) / 2) * s, Y = v => oy + ch / 2 - (v - (mn[1] + mx[1]) / 2) * s;
          all.forEach(a => { if ((a.f.type === 'cyl' || a.f.type === 'sphere') && a.poly.length === 4) return; const q = a.poly.map(pr); c.strokeStyle = a.f.op === 'cut' ? 'rgba(214,69,53,.8)' : T.ink; c.setLineDash(a.f.op === 'cut' ? [5, 3] : []); c.lineWidth = a.poly.length > 4 ? 1.2 : 0.7; c.beginPath(); q.forEach((p, i) => i ? c.lineTo(X(p[0]), Y(p[1])) : c.moveTo(X(p[0]), Y(p[1]))); c.closePath(); c.stroke(); c.setLineDash([]); });
          feats.filter(f => f.type === 'cyl' || f.type === 'sphere').forEach(f => { const q = mesh(f).flat().map(pr), a0 = Math.min(...q.map(p => p[0])), a1 = Math.max(...q.map(p => p[0])), b0 = Math.min(...q.map(p => p[1])), b1 = Math.max(...q.map(p => p[1])); c.strokeStyle = f.op === 'cut' ? 'rgba(214,69,53,.8)' : T.ink; c.setLineDash(f.op === 'cut' ? [5, 3] : []); c.lineWidth = 1.2; c.strokeRect(X(a0), Y(b1), (a1 - a0) * s, (b1 - b0) * s); c.setLineDash([]); });
          if (isFinite(mn[0])) { c.strokeStyle = '#3d6fe6'; c.fillStyle = '#3d6fe6'; c.lineWidth = 1; c.font = '11px system-ui'; c.textAlign = 'center'; const yb = Y(mn[1]) + 16; c.beginPath(); c.moveTo(X(mn[0]), yb); c.lineTo(X(mx[0]), yb); c.stroke(); c.fillText((mx[0] - mn[0]).toFixed(0) + ' mm', (X(mn[0]) + X(mx[0])) / 2, yb + 13);
            const xr = X(mx[0]) + 14; c.beginPath(); c.moveTo(xr, Y(mn[1])); c.lineTo(xr, Y(mx[1])); c.stroke(); c.save(); c.translate(xr + 12, (Y(mn[1]) + Y(mx[1])) / 2); c.rotate(-Math.PI / 2); c.fillText((mx[1] - mn[1]).toFixed(0) + ' mm', 0, 0); c.restore(); } });
        const ox = pad * 2 + cw, oy = pad * 2 + ch; c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left';
        [['Part', 'Brana Studio part'], ['Material', mat()[0]], ['Volume', (t.V / 1000).toFixed(2) + ' cm³'], ['Mass', t.m.toFixed(1) + ' g'], ['Units', 'mm'], ['Red dashes', 'cut features (holes)']].forEach(([k, v], i) => { c.fillStyle = T.mut; c.fillText(k, ox + 10, oy + 22 + i * 22); c.fillStyle = T.ink; c.fillText(v, ox + 100, oy + 22 + i * 22); });
        c.strokeStyle = T.mut; c.strokeRect(ox, oy, cw, ch);
      }
    } };
    function overlaps(a, b) { const bb = f => { const p = mesh(f).flat(); return [0, 1, 2].map(k => [Math.min(...p.map(q => q[k])), Math.max(...p.map(q => q[k]))]); }; const A = bb(a), B = bb(b); return A.every((r, k) => r[0] < B[k][1] && B[k][0] < r[1]); }
  } });
})();
