/* Physics → Mechanics: the engineering design studio (a small taste of SolidWorks).
   Build a part from boxes, cylinders, spheres, extruded sketches and revolved profiles; cut holes; repeat a feature
   in a line or a ring; mirror it; give each feature its own material; turn the part in 3D; get volume, mass, centre of
   mass and a bill of materials; check whether it is strong enough as a beam; read a 3-view drawing with a title block;
   export STL for 3D printing and the parts list as CSV. Made for a student's own project, so everything is saved with it. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
// name, density g/cm3, Young's modulus GPa, yield strength MPa, rough price in birr per kg. Textbook numbers for a common grade of each.
const MATERIALS = { aluminium: ['Aluminium', 2.70, 69, 95, 450], steel: ['Steel', 7.85, 200, 250, 140], copper: ['Copper', 8.96, 117, 70, 1100],
  pla: ['PLA plastic (3D printing)', 1.24, 3.5, 50, 1800], wood: ['Pine wood', 0.50, 9, 40, 90], concrete: ['Concrete', 2.40, 30, 3, 20] };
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
  else if (f.type === 'revolve') {   // the profile (distance from the axis, height) is turned a full circle about the part's own z axis
    const prof = (f.pts || []).map(p => [Math.max(0, p[0]), p[1]]), n = 28; if (prof.length < 3) return [];
    const ring = j => { const t = j / n * Math.PI * 2; return prof.map(p => P([p[0] * Math.cos(t), p[0] * Math.sin(t), p[1]])); };
    for (let j = 0; j < n; j++) { const a = ring(j), b = ring((j + 1) % n);
      for (let i = 0; i < prof.length; i++) { const k = (i + 1) % prof.length; if (prof[i][0] < 1e-6 && prof[k][0] < 1e-6) continue; faces.push([a[i], a[k], b[k], b[i]]); } }
    return outward(faces);
  }
  else if (f.type === 'extrude') { let pts = f.pts || []; if (area2(pts) < 0) pts = [...pts].reverse(); const bot = pts.map(p => P([p[0], p[1], 0])), top = pts.map(p => P([p[0], p[1], f.h]));
    faces.push([...bot].reverse(), top); pts.forEach((_, i) => { const j = (i + 1) % pts.length; faces.push([bot[i], bot[j], top[j], top[i]]); }); }
  return outward(faces);
}
// Every face must look outwards, or joining and cutting solids goes wrong. A mirrored or revolved feature comes out inside
// out, so the mesh is measured (six times its signed volume) and turned the right way round when that comes out negative.
function outward(faces) {
  let v = 0;
  faces.forEach(f => { for (let i = 1; i < f.length - 1; i++) v += dot(f[0], cross(sub(f[i], f[0]), sub(f[i + 1], f[0]))); });
  return v < 0 ? faces.map(f => [...f].reverse()) : faces;
}
// A feature can be repeated in a line or round a circle, and mirrored. Here it becomes the plain features that are really there.
function place(f) {
  const r = f.rep && f.rep.n > 1 ? f.rep : null, out = [];
  const n = r ? Math.min(24, Math.max(2, Math.round(r.n))) : 1;
  for (let i = 0; i < n; i++) {
    if (!r || i === 0) out.push({ ...f, rep: null });
    else if (r.type === 'ring') {
      const a = (r.ang || 360) / n * i * Math.PI / 180, cx = r.cx || 0, cy = r.cy || 0, dx = f.x - cx, dy = f.y - cy;
      out.push({ ...f, rep: null, x: cx + dx * Math.cos(a) - dy * Math.sin(a), y: cy + dx * Math.sin(a) + dy * Math.cos(a), rot: (f.rot || 0) + a * 180 / Math.PI });
    } else out.push({ ...f, rep: null, x: f.x + (r.dx || 0) * i, y: f.y + (r.dy || 0) * i, z: f.z + (r.dz || 0) * i });
  }
  if (f.mirror === 'x' || f.mirror === 'y') {
    const k = f.mirror === 'y' ? 1 : 0;
    out.slice().forEach(g => { const m = { ...g, rot: -(g.rot || 0) + (k ? 180 : 0) };
      m[k ? 'y' : 'x'] = -g[k ? 'y' : 'x'];
      if (g.type === 'extrude' && g.pts) m.pts = g.pts.map(p => (k ? [p[0], -p[1]] : [-p[0], p[1]]));
      out.push(m); });
  }
  return out;
}
const meshes = f => place(f).flatMap(g => mesh(g));
const area2 = pts => pts.reduce((s, p, i) => { const q = pts[(i + 1) % pts.length]; return s + p[0] * q[1] - q[0] * p[1]; }, 0) / 2;
// how far the middle of a turned profile is from the axis
const centroidR = pts => { let a = 0, cx = 0; for (let i = 0; i < pts.length; i++) { const p = pts[i], q = pts[(i + 1) % pts.length], k = p[0] * q[1] - q[0] * p[1]; a += k; cx += (p[0] + q[0]) * k; } return a ? cx / (3 * a) : 0; };
const one = f => f.type === 'box' ? f.w * f.d * f.h : f.type === 'cyl' ? Math.PI * f.r * f.r * f.h : f.type === 'sphere' ? 4 / 3 * Math.PI * f.r ** 3
  : f.type === 'extrude' ? Math.abs(area2(f.pts || [])) * f.h
  : f.type === 'revolve' ? Math.abs(2 * Math.PI * centroidR(f.pts || []) * area2(f.pts || [])) : 0;   // Pappus: the profile's area times the circle its middle travels
const volume = f => place(f).reduce((s, g) => s + one(g), 0);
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
  feats.filter(f => f.op !== 'cut').flatMap(place).forEach(f => { const m = CSG.clean(mesh(f)); acc = acc ? CSG.union(acc, m) : m; });
  if (!acc) return [];
  feats.filter(f => f.op === 'cut').flatMap(place).forEach(f => { acc = CSG.subtract(acc, CSG.clean(mesh(f))); });
  return acc.map(p => p.vs);
}
STEM.cadSolid = solidOf; // used by the tests
// Volume and centre of a closed surface (the divergence theorem): a pyramid from the origin to every triangle
function bulk(faces) {
  let V = 0; const m = [0, 0, 0];
  faces.forEach(f => { for (let i = 1; i < f.length - 1; i++) { const a = f[0], b = f[i], c = f[i + 1], v = dot(a, cross(b, c)) / 6; V += v; [0, 1, 2].forEach(k => m[k] += v * (a[k] + b[k] + c[k]) / 4); } });
  return { V, com: Math.abs(V) > 1e-9 ? m.map(x => x / V) : [0, 0, 0] };
}
SIMS.push({ id: 'cad-studio', subject: 'physics', position: 11, title: 'Engineering design studio: design a part in 3D', level: 'Grade 9–12',
  blurb: 'Design a real part: boxes, cylinders, sketches you extrude and profiles you turn on a wheel; cut holes; repeat a feature in a line or round a circle; mirror it. Get its mass, centre of mass, a bill of materials and a strength check, then an engineering drawing and an STL file to print.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['3D model', 'Engineering drawing'], aria: '3D part: drag to turn it, scroll to zoom, click to select a feature', tall: true, panel: `
      <div><b class="flabel">Add a feature</b><div class="ktool adds"><button type="button" class="btn ghost" data-a="box">Box</button><button type="button" class="btn ghost" data-a="cyl">Cylinder</button><button type="button" class="btn ghost" data-a="sphere">Sphere</button><button type="button" class="btn ghost" data-a="extrude">Sketch + extrude</button><button type="button" class="btn ghost" data-a="revolve">Turn a profile</button><button type="button" class="btn ghost" data-a="hole">Hole (cut)</button></div></div>
      <div><b class="flabel">Feature tree</b><ul class="plist ftree"></ul></div>
      <div class="out fedit"></div>
      <div class="grid2"><label><b>Material of the part</b><select class="mat">${Object.entries(MATERIALS).map(([k, [n, d]]) => `<option value="${k}">${n} (${d} g/cm³)</option>`).join('')}</select></label>
      <label><b>View</b><span class="ktool vbtn"><button type="button" class="btn ghost" data-v="iso">Iso</button><button type="button" class="btn ghost" data-v="front">Front</button><button type="button" class="btn ghost" data-v="top">Top</button><button type="button" class="btn ghost" data-v="right">Right</button></span></label></div>
      <div class="stats"><div class="stat"><small>Volume</small><b class="o-v">–</b></div><div class="stat"><small>Mass</small><b class="o-m">–</b></div><div class="stat"><small>Size (W × D × H)</small><b class="o-s">–</b></div><div class="stat"><small>Centre of mass</small><b class="o-c">–</b></div></div>
      <details class="out bomwrap"><summary><b>Bill of materials</b><small>What it is made of, and a rough price</small></summary><div class="bom"></div></details>
      <details class="out strength"><summary><b>Strength check</b><small>Is the part stiff and strong enough?</small></summary>
        <p class="note">A first check, the way an engineer starts: the part is treated as one solid beam of its own outside size, held at one end, with the load at the other. Real parts with holes and thin walls need a proper stress analysis.</p>
        <div class="grid3"><label><b>Load at the end (N)</b><input type="number" class="load" min="0" max="100000" step="1" value="50"></label>
        <label><b>Held</b><select class="hold"><option value="cant">At one end (cantilever)</option><option value="simple">At both ends, load in the middle</option></select></label>
        <label><b>Along</b><select class="axis"><option value="0">Width (x)</option><option value="1">Depth (y)</option><option value="2">Height (z)</option></select></label></div>
        <div class="sout"></div></details>
      <div class="row"><button type="button" class="btn ghost rec">Record mass</button><button type="button" class="btn ghost stl">Export STL (3D print)</button><button type="button" class="btn ghost bomcsv">Parts list (CSV)</button></div>` });
    let feats = [], sel = null, view = 0, cam = { yaw: -0.7, pitch: 0.55, zoom: 1 }, nid = 1, drag = null, faceCache = [], bomSig = '';
    const load = list => { feats = (list || []).map(f => ({ ...f, id: nid++ })); sel = feats[0] || null; tree(); editor(); };
    kit.views(el, ['3D model', 'Engineering drawing'], v => view = v);
    el.querySelectorAll('.vbtn button').forEach(b => b.onclick = () => Object.assign(cam, { iso: { yaw: -0.7, pitch: 0.55 }, front: { yaw: 0, pitch: 0 }, top: { yaw: 0, pitch: Math.PI / 2 - 0.001 }, right: { yaw: -Math.PI / 2, pitch: 0 } }[b.dataset.v]));
    const mat = (f) => MATERIALS[(f && f.mat) || $('.mat', el).value] || MATERIALS[$('.mat', el).value];
    const matKey = f => (f && f.mat) || $('.mat', el).value;
    // Volume, mass and centre of mass per material. A cut takes away where it really is, so a hole in a steel boss removes steel.
    // Where features overlap, or a hole sticks out of the part, adding and taking away whole volumes is wrong.
    // The real solid is worked out once after each change, and the difference is what "over" puts right.
    let over = { sig: '[]', fix: 0, com: null }, overT = 0, overSig = '[]';
    const real = () => { const sig = JSON.stringify(feats.map(({ id, color, name, mat, ...f }) => f)); if (sig === overSig) return over.sig === sig ? over : null; overSig = sig; clearTimeout(overT);
      overT = setTimeout(() => { const n = feats.reduce((k, f) => k + place(f).length, 0); over = { sig, fix: 0, com: null }; if (n < 2 || n > 60) return;
        const solid = bulk(solidOf(feats)), sum = feats.reduce((s, f) => s + (f.op === 'cut' ? -1 : 1) * place(f).reduce((q, g) => q + bulk(mesh(g)).V, 0), 0); over = { sig, fix: solid.V - sum, com: solid.com }; }, 180);
      return null; };
    const totals = () => {
      const by = {}, add = (k, v, c) => { const b = by[k] = by[k] || { V: 0, mx: [0, 0, 0] }; b.V += v; [0, 1, 2].forEach(i => b.mx[i] += v * c[i]); };
      const mid = f => { const p = mesh(f).flat(); return p.length ? [0, 1, 2].map(i => (Math.max(...p.map(q => q[i])) + Math.min(...p.map(q => q[i]))) / 2) : [0, 0, 0]; };
      feats.forEach(f => place(f).forEach(g => { const v = one(g) * (f.op === 'cut' ? -1 : 1);
        if (f.op === 'cut') { const host = feats.filter(x => x.op !== 'cut').reverse().find(x => place(x).some(y => overlaps(y, g))); add(matKey(host || null), v, mid(g)); }
        else add(matKey(f), v, mid(g)); }));
      const o = real(), main = Object.values(by).sort((a, b) => b.V - a.V)[0]; if (o && main) main.V += o.fix;
      const pts = feats.filter(f => f.op !== 'cut').flatMap(f => meshes(f).flat());
      const bb = pts.length ? [0, 1, 2].map(k => Math.max(...pts.map(p => p[k])) - Math.min(...pts.map(p => p[k]))) : [0, 0, 0];
      let V = 0, m = 0, mom = [0, 0, 0];
      const rows = Object.entries(by).filter(([, b]) => Math.abs(b.V) > 1e-6).map(([k, b]) => { const kg = Math.max(0, b.V) / 1e6 * MATERIALS[k][1];   // mm³ → cm³ → g, then kg
        V += b.V; m += Math.max(0, b.V) / 1000 * MATERIALS[k][1]; [0, 1, 2].forEach(i => mom[i] += b.mx[i]);
        return { k, name: MATERIALS[k][0], V: b.V, g: Math.max(0, b.V) / 1000 * MATERIALS[k][1], birr: kg * MATERIALS[k][4] }; }).sort((a, b) => b.g - a.g);
      return { V, m, bb, rows, com: V <= 1e-6 ? [0, 0, 0] : o && o.com && rows.length === 1 ? o.com : mom.map(x => x / V) };
    };
    const log = kit.logger(el, ['Features', 'Material', 'Volume (cm³)', 'Mass (g)', 'Size (mm)'], { name: 'cad-parts' });
    $('.rec', el).onclick = () => { const t = totals(); log.add([feats.length, t.rows.map(r => r.name).join(' + ') || mat()[0], (t.V / 1000).toFixed(2), t.m.toFixed(1), t.bb.map(v => v.toFixed(0)).join(' × ')]); };
    const bomRows = () => { const t = totals(); return t.rows.map(r => [r.name, (r.V / 1000).toFixed(2), r.g >= 1000 ? (r.g / 1000).toFixed(2) + ' kg' : r.g.toFixed(1) + ' g', Math.round(r.birr) + ' birr']); };
    $('.bomcsv', el).onclick = () => { const t = totals();
      STEM.ui.download('parts-list.csv', [['Material', 'Volume (cm3)', 'Mass', 'Rough price'], ...bomRows(), ['Total', (t.V / 1000).toFixed(2), t.m.toFixed(1) + ' g', Math.round(t.rows.reduce((x, r) => x + r.birr, 0)) + ' birr']]
        .map(r => r.join(',')).join('\n'), 'text/csv'); };
    // Beam check: I = b·h³/12, the bending moment at the held end, the stress at the surface and how far the end bends.
    const beam = () => {
      const t = totals(), F = Math.max(0, +$('.load', el).value || 0), ax = +$('.axis', el).value, simple = $('.hold', el).value === 'simple';
      const L = t.bb[ax], others = [0, 1, 2].filter(i => i !== ax), b = t.bb[others[0]], h = t.bb[others[1]];
      if (!(L > 0 && b > 0 && h > 0)) return null;
      const I = b * h ** 3 / 12, M = simple ? F * L / 4 : F * L, sig = M * (h / 2) / I;   // N·mm, mm⁴ → MPa
      const m = t.rows.length ? MATERIALS[t.rows[0].k] : mat(), Em = m[2] * 1000, def = simple ? F * L ** 3 / (48 * Em * I) : F * L ** 3 / (3 * Em * I);
      return { F, L, b, h, I, sig, def, yield: m[3], name: m[0], sf: sig > 1e-9 ? m[3] / sig : Infinity, own: t.m / 1000 * 9.81 };
    };
    const strength = () => {
      const r = beam(), box = $('.sout', el); if (!box) return;
      if (!r) { box.innerHTML = '<p class="note">Add some material first.</p>'; return; }
      const ok = r.sf >= 2, close = r.sf >= 1;
      box.innerHTML = `<div class="stats"><div class="stat"><small>Bending stress</small><b>${r.sig < 0.01 ? r.sig.toExponential(1) : r.sig.toFixed(2)} MPa</b></div>
        <div class="stat"><small>${r.name} gives way at</small><b>${r.yield} MPa</b></div>
        <div class="stat"><small>How many times over it holds</small><b style="color:light-dark(${ok ? '#15803d,#4ade80' : close ? '#b45309,#fbbf24' : '#b91c1c,#fca5a5'})">${r.sf === Infinity ? '–' : r.sf.toFixed(1)}×</b></div>
        <div class="stat"><small>The end moves</small><b>${r.def < 0.01 ? '< 0.01' : r.def.toFixed(2)} mm</b></div></div>
        <p class="note">${ok ? 'Strong enough: engineers usually want it to hold at least twice the load before giving way.'
          : close ? 'It holds, but with little to spare. Make it deeper in the direction of the load (depth counts three times over), or choose a stronger material.'
          : '<b>Too weak:</b> it would bend for good under this load. Doubling the depth makes it eight times stiffer; doubling the width only twice.'}
        Its own weight is about ${r.own.toFixed(1)} N, ${r.own > r.F && r.F > 0 ? 'more than the load you gave, so count it in' : 'and that is not counted here'}.</p>`;
    };
    ['.load', '.hold', '.axis'].forEach(k => { const i = $(k, el); if (i) i.oninput = strength; });
    const mis = kit.missions(el, [
      { id: 'three', title: 'Build a part with at least 3 features', hint: 'Combine boxes, cylinders and sketches.', check: () => feats.length >= 3 && feats.filter(f => f.op !== 'cut').length >= 2 },
      { id: 'hole', title: 'Cut a hole through your part', hint: 'Use “Hole (cut)” and place it inside a solid. Holes make parts lighter and let bolts through.', check: () => feats.some(f => f.op === 'cut') },
      { id: 'mass', title: 'Design an aluminium part of 100 g (±5 g)', hint: 'Mass = volume × density. 100 g of aluminium is about 37 cm³.', check: () => $('.mat', el).value === 'aluminium' && Math.abs(totals().m - 100) <= 5 },
      { id: 'rep', title: 'Repeat one feature four times or more', hint: 'Select a feature, then Repeat: in a line (bolt holes along an edge) or round a circle (holes round a wheel). One change then changes them all.', check: () => feats.some(f => place(f).length >= 4) },
      { id: 'beam', title: 'Hold 500 N twice over with a part of 100 g or less, at least 80 mm long', hint: 'Open the strength check and set the load to 500 N. Depth in the direction of the load helps far more than width, so take material from the sides, not from the depth.', check: () => { const r = beam(); return !!r && r.F >= 500 && r.L >= 80 && r.sf >= 2 && totals().m <= 100; } }
    ], 'cad-studio');
    // ---- feature tree and editor
    const label = f => f.name || ({ box: 'Box', cyl: 'Cylinder', sphere: 'Sphere', extrude: 'Extrusion', revolve: 'Turned profile' })[f.type];
    const copies = f => place(f).length;
    const tree = () => { $('.ftree', el).innerHTML = feats.map(f => `<li class="${f === sel ? 'on' : ''}" data-id="${f.id}"><span class="sw" style="background:${f.op === 'cut' ? 'transparent' : f.color};border:2px ${f.op === 'cut' ? 'dashed' : 'solid'} ${f.color}"></span><span><b>${E(label(f))}</b>${copies(f) > 1 ? ` <span class="badge soft">×${copies(f)}</span>` : ''} <small class="muted">${f.op === 'cut' ? 'cut' : 'add'} · ${(volume(f) / 1000).toFixed(1)} cm³${f.mat ? ' · ' + E(MATERIALS[f.mat][0].split(' ')[0].toLowerCase()) : ''}</small></span></li>`).join('') || '<li class="empty">Empty: add a feature.</li>';
      el.querySelectorAll('.ftree li[data-id]').forEach(li => li.onclick = () => { sel = feats.find(f => f.id === +li.dataset.id); tree(); editor(); }); };
    const num = (k, lab, min, max, step = 1) => `<label><b>${lab}</b><input type="number" data-k="${k}" min="${min}" max="${max}" step="${step}" value="${+(+sel[k]).toFixed(2)}"></label>`;
    const editor = () => { const box = $('.fedit', el); if (!sel) { box.innerHTML = '<p class="note">Select a feature in the tree or click it in the 3D view. Drag the model to turn it; scroll to zoom.</p>'; return; }
      const dims = sel.type === 'box' ? num('w', 'Width (mm)', 1, 500) + num('d', 'Depth (mm)', 1, 500) + num('h', 'Height (mm)', 1, 500) : sel.type === 'cyl' ? num('r', 'Radius (mm)', 1, 250) + num('h', 'Height (mm)', 1, 500) : sel.type === 'sphere' ? num('r', 'Radius (mm)', 1, 250) : sel.type === 'revolve' ? '' : num('h', 'Extrude height (mm)', 1, 500);
      const rp = sel.rep || { type: 'none', n: 3, dx: 20, dy: 0, dz: 0, cx: 0, cy: 0, ang: 360 };
      box.innerHTML = `<div class="row between"><input class="fname" maxlength="40" value="${E(label(sel))}" aria-label="Feature name"><span class="row tight">${sel.type === 'extrude' || sel.type === 'revolve' ? `<button type="button" class="btn ghost sm sk">Edit ${sel.type === 'revolve' ? 'profile' : 'sketch'}</button>` : ''}<button type="button" class="btn ghost sm dup">Copy</button><button type="button" class="btn ghost sm del">Delete</button></span></div>
        <div class="grid3">${dims}${num('x', 'Move x (mm)', -500, 500)}${num('y', 'Move y (mm)', -500, 500)}${num('z', 'Move z (mm)', -500, 500)}${sel.type !== 'sphere' ? num('rot', 'Turn (°)', -360, 360, 5) : ''}
        <label><b>Operation</b><select data-k="op"><option value="add" ${sel.op !== 'cut' ? 'selected' : ''}>Add material</option><option value="cut" ${sel.op === 'cut' ? 'selected' : ''}>Cut (remove)</option></select></label>
        <label><b>Colour</b><input type="color" data-k="color" value="${sel.color}"></label>
        <label><b>Material</b><select class="fmat"><option value="">Same as the part</option>${Object.entries(MATERIALS).map(([k, [n]]) => `<option value="${k}" ${sel.mat === k ? 'selected' : ''}>${n}</option>`).join('')}</select></label></div>
        <div class="grid3 repbox"><label><b>Repeat</b><select class="rtype"><option value="none" ${rp.type === 'none' ? 'selected' : ''}>Just the one</option><option value="line" ${rp.type === 'line' ? 'selected' : ''}>In a line</option><option value="ring" ${rp.type === 'ring' ? 'selected' : ''}>Round a circle</option></select></label>
        ${rp.type === 'none' ? '' : `<label><b>How many</b><input type="number" class="rn" min="2" max="24" step="1" value="${rp.n}"></label>`}
        ${rp.type === 'line' ? `<label><b>Step x (mm)</b><input type="number" class="rdx" min="-200" max="200" step="1" value="${rp.dx}"></label><label><b>Step y (mm)</b><input type="number" class="rdy" min="-200" max="200" step="1" value="${rp.dy}"></label><label><b>Step z (mm)</b><input type="number" class="rdz" min="-200" max="200" step="1" value="${rp.dz}"></label>` : ''}
        ${rp.type === 'ring' ? `<label><b>Centre x (mm)</b><input type="number" class="rcx" min="-250" max="250" step="1" value="${rp.cx}"></label><label><b>Centre y (mm)</b><input type="number" class="rcy" min="-250" max="250" step="1" value="${rp.cy}"></label><label><b>Round (°)</b><input type="number" class="rang" min="10" max="360" step="5" value="${rp.ang}"></label>` : ''}
        <label><b>Mirror</b><select class="fmir"><option value="">No</option><option value="x" ${sel.mirror === 'x' ? 'selected' : ''}>Across the y–z plane (left and right)</option><option value="y" ${sel.mirror === 'y' ? 'selected' : ''}>Across the x–z plane (front and back)</option></select></label></div>`;
      box.querySelectorAll('[data-k]').forEach(i => i.oninput = () => { const k = i.dataset.k; sel[k] = i.type === 'number' ? (isFinite(+i.value) ? +i.value : sel[k]) : i.value; if (k === 'op') sel.color = sel.op === 'cut' ? '#334155' : COLORS[0]; tree(); });
      $('.fname', box).oninput = e => { sel.name = e.target.value; tree(); };
      $('.fmat', box).onchange = e => { sel.mat = e.target.value || null; tree(); };
      $('.fmir', box).onchange = e => { sel.mirror = e.target.value || null; tree(); };
      const rt = $('.rtype', box); rt.onchange = () => { sel.rep = rt.value === 'none' ? null : { ...rp, type: rt.value }; tree(); editor(); };
      [['rn', 'n'], ['rdx', 'dx'], ['rdy', 'dy'], ['rdz', 'dz'], ['rcx', 'cx'], ['rcy', 'cy'], ['rang', 'ang']].forEach(([cls, k]) => { const i = $('.' + cls, box); if (i) i.oninput = () => { sel.rep = { ...rp, ...sel.rep, [k]: +i.value || 0 }; tree(); }; });
      $('.del', box).onclick = () => { feats = feats.filter(f => f !== sel); sel = feats[0] || null; tree(); editor(); };
      $('.dup', box).onclick = () => { const c = { ...JSON.parse(JSON.stringify(sel)), id: nid++, x: sel.x + 10, name: label(sel) + ' copy' }; feats.push(c); sel = c; tree(); editor(); };
      const sk = $('.sk', box); if (sk) sk.onclick = () => sketch(sel);
      strength();
    };
    load(DEFAULT); $('.mat', el).value = 'pla';
    kit.projects(el, { kind: 'cad', defaultTitle: 'My 3D part',
      getData: () => ({ material: $('.mat', el).value, feats: feats.map(({ id, ...f }) => f), load: +$('.load', el).value || 0, hold: $('.hold', el).value, axis: $('.axis', el).value }),
      setData: d => { if (d && d.material) $('.mat', el).value = d.material;
        if (d && d.load != null) { $('.load', el).value = d.load; if (d.hold) $('.hold', el).value = d.hold; if (d.axis) $('.axis', el).value = d.axis; }
        load(d && d.feats ? d.feats : []); strength(); },
      describe: () => { const t = totals(), r = beam(); return `${feats.length} features, ${(t.V / 1000).toFixed(1)} cm³, ${t.m.toFixed(0)} g of ${(t.rows[0] ? t.rows[0].name : mat()[0]).toLowerCase()}${r && r.F ? `; holds ${r.sf.toFixed(1)}× its ${r.F} N load` : ''}.`; } });
    el.querySelectorAll('.adds button').forEach(b => b.onclick = () => {
      const t = b.dataset.a, col = COLORS[feats.length % COLORS.length];
      const f = t === 'box' ? { type: 'box', op: 'add', x: 0, y: 0, z: 0, w: 30, d: 30, h: 30, rot: 0, color: col } : t === 'cyl' ? { type: 'cyl', op: 'add', x: 0, y: 0, z: 0, r: 15, h: 30, rot: 0, color: col } : t === 'sphere' ? { type: 'sphere', op: 'add', x: 0, y: 0, z: 0, r: 15, color: col }
        : t === 'hole' ? { type: 'cyl', op: 'cut', x: 0, y: 0, z: -1, r: 5, h: 60, rot: 0, color: '#334155', name: 'Hole' }
        : t === 'revolve' ? { type: 'revolve', op: 'add', x: 0, y: 0, z: 0, rot: 0, color: col, pts: [[5, 0], [20, 0], [20, 10], [10, 14], [10, 34], [5, 34]] }
        : { type: 'extrude', op: 'add', x: 0, y: 0, z: 0, h: 10, rot: 0, color: col, pts: [[-20, -10], [20, -10], [20, 0], [0, 0], [0, 20], [-20, 20]] };
      f.id = nid++; feats.push(f); sel = f; tree(); editor(); STEM.markTried('cad-studio'); if (t === 'extrude' || t === 'revolve') sketch(f);
    });
    // ---- 2D sketch editor for extrusions
    function sketch(f) {
      const turn = f.type === 'revolve';
      const m = STEM.ui.modal(`<h3>${turn ? 'The profile to turn (side view)' : 'Sketch the shape (top view)'}</h3><p class="note">${turn ? 'The red line is the axis the shape spins round, like clay on a potter\'s wheel. Everything you draw to the right of it becomes the part. ' : ''}Click to add corners (each square is 5 mm). Drag a corner to move it. Right-click or double-click a corner to remove it. The shape closes by itself.</p><canvas class="skc" style="width:100%;height:360px;border:1px solid var(--line);border-radius:8px;touch-action:none"></canvas><div class="row between"><span class="note ska"></span><span class="row"><button type="button" class="btn ghost clr">Clear</button><button type="button" class="btn y ok">Use this shape</button></span></div>`, { wide: true });
      const cv = $('.skc', m.el); let pts = (f.pts || []).map(p => [...p]), dragI = -1; const S = 6; // px per mm
      const toMM = e => { const r = cv.getBoundingClientRect(); const x = Math.round(((e.clientX - r.left) - r.width / 2) / S / 5) * 5; return [turn ? Math.max(0, x) : x, Math.round(-((e.clientY - r.top) - r.height / 2) / S / 5) * 5]; };
      const near = p => pts.findIndex(q => Math.hypot(q[0] - p[0], q[1] - p[1]) < 4);
      const draw = () => { const { c, w, h } = fit(cv); c.fillStyle = T.bg; c.fillRect(0, 0, w, h); c.strokeStyle = T.mut; c.globalAlpha = .25; for (let x = w / 2 % (S * 5); x < w; x += S * 5) { c.beginPath(); c.moveTo(x, 0); c.lineTo(x, h); c.stroke(); } for (let y = h / 2 % (S * 5); y < h; y += S * 5) { c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke(); } c.globalAlpha = 1;
        c.strokeStyle = T.ink; c.beginPath(); c.moveTo(w / 2, 0); c.lineTo(w / 2, h); c.moveTo(0, h / 2); c.lineTo(w, h / 2); c.stroke();
        if (turn) { c.save(); c.strokeStyle = '#d64535'; c.lineWidth = 2.5; c.setLineDash([7, 5]); c.beginPath(); c.moveTo(w / 2, 0); c.lineTo(w / 2, h); c.stroke(); c.setLineDash([]); c.fillStyle = '#d64535'; c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText('axis', w / 2 + 6, 16); c.restore(); }
        const P = p => [w / 2 + p[0] * S, h / 2 - p[1] * S];
        if (pts.length > 2) { c.fillStyle = 'rgba(61,111,230,.2)'; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...P(p)) : c.moveTo(...P(p))); c.closePath(); c.fill(); }
        c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...P(p)) : c.moveTo(...P(p))); if (pts.length > 2) c.closePath(); c.stroke();
        pts.forEach(p => { c.fillStyle = '#1b3a8c'; c.beginPath(); c.arc(...P(p), 5, 0, 7); c.fill(); });
        $('.ska', m.el).textContent = pts.length > 2 ? (turn ? `Turns into ${(Math.abs(2 * Math.PI * centroidR(pts) * area2(pts)) / 1000).toFixed(2)} cm³ · ${pts.length} corners` : `Area ${Math.abs(area2(pts)).toFixed(0)} mm² · ${pts.length} corners`) : 'Add at least 3 corners'; };
      cv.addEventListener('pointerdown', e => { const p = toMM(e), i = near(p); if (e.button === 2) { if (i >= 0) pts.splice(i, 1); draw(); return; } if (i >= 0) dragI = i; else { pts.push(p); dragI = pts.length - 1; } cv.setPointerCapture(e.pointerId); draw(); });
      cv.addEventListener('pointermove', e => { if (dragI >= 0) { pts[dragI] = toMM(e); draw(); } });
      cv.addEventListener('pointerup', () => { dragI = -1; });
      cv.addEventListener('dblclick', e => { const i = near(toMM(e)); if (i >= 0) { pts.splice(i, 1); draw(); } });
      cv.addEventListener('contextmenu', e => e.preventDefault());
      $('.clr', m.el).onclick = () => { pts = []; draw(); };
      $('.ok', m.el).onclick = () => { if (pts.length < 3) { STEM.ui.toast('Add at least 3 corners'); return; } if (turn && !pts.some(p => p[0] > 0)) { STEM.ui.toast('Draw to the right of the red axis'); return; } f.pts = pts; m.close(); tree(); editor(); };
      requestAnimationFrame(draw);
    }
    // ---- STL export
    $('.stl', el).onclick = () => {
      const adds = feats.filter(f => f.op !== 'cut'); if (!adds.length) { STEM.ui.toast('Nothing to export yet'); return; }
      let solid; try { solid = solidOf(feats); } catch (e) { console.error(e); solid = adds.flatMap(f => meshes(f)); }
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
      const t = totals(); $('.o-v', el).textContent = (t.V / 1000).toFixed(2) + ' cm³'; $('.o-m', el).textContent = t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'; $('.o-s', el).textContent = t.bb.map(v => v.toFixed(0)).join(' × ') + ' mm';
      $('.o-c', el).textContent = t.V > 1e-6 ? t.com.map(v => Math.round(v) || 0).join(', ') + ' mm' : '–';
      if (bomSig !== (bomSig = JSON.stringify(t.rows))) {   // only when it has really changed, so the panel is not rewritten 60 times a second
        $('.bom', el).innerHTML = t.rows.length ? `<table class="ktable"><thead><tr><th>Material</th><th>Volume</th><th>Mass</th><th>Rough price</th></tr></thead><tbody>${bomRows().map(r => `<tr>${r.map(v => `<td>${E(v)}</td>`).join('')}</tr>`).join('')}
          <tr><td><b>Total</b></td><td><b>${(t.V / 1000).toFixed(2)}</b></td><td><b>${t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'}</b></td><td><b>${Math.round(t.rows.reduce((x, r) => x + r.birr, 0))} birr</b></td></tr></tbody></table>
          <p class="note">Prices are rough, for comparing one design with another, not for buying.</p>` : '<p class="note">Nothing to list yet.</p>';
        strength();
      }
      const cuts = feats.filter(f => f.op === 'cut'); kit.warn(el, cuts.some(cf => !feats.some(f => f.op !== 'cut' && overlaps(f, cf))) ? '<b>Cut in empty space:</b> a hole only removes material where there is some. Move the cut so it goes through a solid feature.' : null);
      mis.check({});
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const all = feats.flatMap(f => meshes(f).map(poly => ({ f, poly }))); const pts = all.flatMap(a => a.poly);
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
          feats.filter(f => f.type === 'cyl' || f.type === 'sphere').forEach(f => { const q = meshes(f).flat().map(pr), a0 = Math.min(...q.map(p => p[0])), a1 = Math.max(...q.map(p => p[0])), b0 = Math.min(...q.map(p => p[1])), b1 = Math.max(...q.map(p => p[1])); c.strokeStyle = f.op === 'cut' ? 'rgba(214,69,53,.8)' : T.ink; c.setLineDash(f.op === 'cut' ? [5, 3] : []); c.lineWidth = 1.2; c.strokeRect(X(a0), Y(b1), (a1 - a0) * s, (b1 - b0) * s); c.setLineDash([]); });
          if (isFinite(mn[0])) { c.strokeStyle = '#3d6fe6'; c.fillStyle = '#3d6fe6'; c.lineWidth = 1; c.font = '11px system-ui'; c.textAlign = 'center'; const yb = Y(mn[1]) + 16; c.beginPath(); c.moveTo(X(mn[0]), yb); c.lineTo(X(mx[0]), yb); c.stroke(); c.fillText((mx[0] - mn[0]).toFixed(0) + ' mm', (X(mn[0]) + X(mx[0])) / 2, yb + 13);
            const xr = X(mx[0]) + 14; c.beginPath(); c.moveTo(xr, Y(mn[1])); c.lineTo(xr, Y(mx[1])); c.stroke(); c.save(); c.translate(xr + 12, (Y(mn[1]) + Y(mx[1])) / 2); c.rotate(-Math.PI / 2); c.fillText((mx[1] - mn[1]).toFixed(0) + ' mm', 0, 0); c.restore(); } });
        const ox = pad * 2 + cw, oy = pad * 2 + ch; c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left';
        const bm = beam();
        [['Part', (($('.kproj .kpinfo b', el) || {}).textContent || '').replace(/^New project$/, '') || 'Askolar studio part'], ['Material', t.rows.map(r => r.name).join(' + ') || mat()[0]],
         ['Volume', (t.V / 1000).toFixed(2) + ' cm³'], ['Mass', t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'],
         ['Centre of mass', t.V > 1e-6 ? t.com.map(v => Math.round(v) || 0).join(', ') + ' mm' : '–'],
         ['Features', `${feats.length} (${feats.reduce((n, f) => n + place(f).length, 0)} in all)`],
         ['Holds', bm && bm.F ? `${bm.sf === Infinity ? '–' : bm.sf.toFixed(1)}× a ${bm.F} N load` : 'not checked'],
         ['Units', 'mm · red dashes are cuts']].forEach(([k, v], i) => { c.fillStyle = T.mut; c.fillText(k, ox + 10, oy + 20 + i * 19); c.fillStyle = T.ink; c.fillText(v, ox + 108, oy + 20 + i * 19); });
        c.strokeStyle = T.mut; c.strokeRect(ox, oy, cw, ch);
      }
    } };
    function overlaps(a, b) { const bb = f => { const p = meshes(f).flat(); return [0, 1, 2].map(k => [Math.min(...p.map(q => q[k])), Math.max(...p.map(q => q[k]))]); }; const A = bb(a), B = bb(b); return A.every((r, k) => r[0] < B[k][1] && B[k][0] < r[1]); }
  } });
})();
