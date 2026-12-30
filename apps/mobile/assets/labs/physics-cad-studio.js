/* Physics → Mechanics: the engineering design studio (a small taste of SolidWorks).
   Build a part from boxes, cylinders, spheres, extruded sketches and revolved profiles; cut holes; repeat a feature
   in a line or a ring; mirror it; give each feature its own material; turn the part in 3D; get volume, mass, centre of
   mass and a bill of materials; check whether it is strong enough as a beam; read a 3-view drawing with a title block;
   export STL for 3D printing and the parts list as CSV. Made for a student's own project, so everything is saved with it. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const [ZOOM, PICK] = matchMedia('(pointer:coarse)').matches ? ['pinch to zoom', 'tap'] : ['scroll to zoom', 'click'];   // a phone has no wheel and no mouse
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
  // laid along x or y, the feature's own upright becomes that direction; a mirrored copy is flipped at the very end
  const a = (f.rot || 0) * Math.PI / 180, o = [f.x, f.y, f.z], lie = p => f.lay === 'x' ? [p[2], p[0], p[1]] : f.lay === 'y' ? [p[1], p[2], p[0]] : p, flip = f.flip === 'x' ? 0 : f.flip === 'y' ? 1 : -1;
  const P = p => { const q = rotZ(lie(p), a, o); if (flip >= 0) q[flip] = -q[flip]; return q; }, faces = [];
  if (f.type === 'gear') { const teeth = gearRing(f), hub = teeth.flatMap(q => [q[0], q[3]]), lift = z => q => P([q[0], q[1], z]);   // the round middle and every tooth on its own: all convex, so holes cut cleanly
    [hub, ...teeth].forEach(q => { faces.push([...q].reverse().map(lift(0)), q.map(lift(f.h))); }); const rim = teeth.flat(); rim.forEach((q, i) => { const k = rim[(i + 1) % rim.length]; faces.push([lift(0)(q), lift(0)(k), lift(f.h)(k), lift(f.h)(q)]); }); return outward(faces); }
  if (f.type === 'box' && f.round > 0) { const q = roundBox(f), b = q.map(k => P([k[0], k[1], 0])), u = q.map(k => P([k[0], k[1], f.h])); faces.push([...b].reverse(), u); q.forEach((_, i) => { const j = (i + 1) % q.length; faces.push([b[i], b[j], u[j], u[i]]); }); return outward(faces); }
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
    out.slice().forEach(g => out.push({ ...g, mirror: null, flip: f.mirror }));
  }
  return out;
}
const meshes = f => place(f).flatMap(g => mesh(g));
const area2 = pts => pts.reduce((s, p, i) => { const q = pts[(i + 1) % pts.length]; return s + p[0] * q[1] - q[0] * p[1]; }, 0) / 2;
// how far the middle of a turned profile is from the axis
const centroidR = pts => { let a = 0, cx = 0; for (let i = 0; i < pts.length; i++) { const p = pts[i], q = pts[(i + 1) % pts.length], k = p[0] * q[1] - q[0] * p[1]; a += k; cx += (p[0] + q[0]) * k; } return a ? cx / (3 * a) : 0; };
const one = f => outline(f) ? Math.abs(area2(outline(f))) * f.h : f.type === 'box' ? f.w * f.d * f.h : f.type === 'cyl' ? Math.PI * f.r * f.r * f.h : f.type === 'sphere' ? 4 / 3 * Math.PI * f.r ** 3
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
function solidOf(all) {
  const ids = [...new Set(all.map(f => f.part || 0))]; if (ids.length > 1) return ids.flatMap(k => solidOf(all.filter(f => (f.part || 0) === k)));   // a hole cuts only its own part of a machine
  const feats = all;
  let acc = null;
  feats.filter(f => f.op !== 'cut').flatMap(place).forEach(f => { const m = CSG.clean(mesh(f)); acc = acc ? CSG.union(acc, m) : m; });
  if (!acc) return [];
  feats.filter(f => f.op === 'cut').flatMap(place).forEach(f => { acc = CSG.subtract(acc, CSG.clean(mesh(f))); });
  return acc.map(p => p.vs);
}
// ---- what the 3D view draws: every added feature with its holes really cut out of it, as flat convex faces
const convex = vs => { if (vs.length < 5) return true; const n = normal(vs); return vs.every((p, i) => { const a = vs[(i + 1) % vs.length], b = vs[(i + 2) % vs.length]; return dot(cross(sub(a, p), sub(b, a)), n) >= -1e-7; }); };
const flat = faces => faces.flatMap(vs => convex(vs) ? [vs] : triangulate(vs));
const boxOf = pts => [0, 1, 2].map(k => pts.reduce((m, p) => [Math.min(m[0], p[k]), Math.max(m[1], p[k])], [Infinity, -Infinity]));
const cutCache = new Map();
function looks(feats) {
  const out = [], cuts = feats.filter(f => f.op === 'cut').flatMap(f => place(f)).slice(0, 60);
  feats.filter(f => f.op !== 'cut').forEach(f => place(f).forEach(g => {
    const m = mesh(g), A = boxOf(m.flat()), hit = cuts.filter(c => (c.part || 0) === (f.part || 0) && boxOf(mesh(c).flat()).every((r, k) => r[0] < A[k][1] && A[k][0] < r[1]));
    const key = JSON.stringify([g, hit], (k, v) => k === 'color' || k === 'name' || k === 'mat' || k === 'id' ? undefined : v); let faces = cutCache.get(key);
    if (!faces) { faces = flat(m); if (hit.length) try { let acc = CSG.clean(faces); hit.forEach(c => { acc = CSG.subtract(acc, CSG.clean(flat(mesh(c)))); }); faces = acc.map(q => q.vs); } catch (e) { console.error(e); }
      if (cutCache.size > 300) cutCache.clear(); cutCache.set(key, faces); }
    faces.forEach(vs => out.push({ f, vs }));
  }));
  return out;
}
// A small depth-buffer painter: for every dot of the picture it keeps the nearest face, so parts that stand in front,
// behind or through one another always look right. Lines are drawn only where the surface really bends or ends.
function painter() {
  let W = 0, H = 0, Q, I, img, L, R; const cv = document.createElement('canvas'), c = cv.getContext('2d');
  return { cv, at: (x, y, k) => { const X = Math.round(x * k), Y = Math.round(y * k); return X >= 0 && Y >= 0 && X < W && Y < H ? I[Y * W + X] : 0; },
    draw(w, h, faces, chosen) {   // faces: { P: [[x, y, 1/distance]…] in dots, n, rgb: [r, g, b], f }
      if (w !== W || h !== H) { W = cv.width = w; H = cv.height = h; Q = new Float32Array(w * h); I = new Uint16Array(w * h); img = c.createImageData(w, h); L = new Float32Array(h); R = new Float32Array(h); }
      Q.fill(0); I.fill(0); const px = new Uint32Array(img.data.buffer); px.fill(0);
      faces.length = Math.min(faces.length, 65000);
      faces.forEach((a, id) => { const P = a.P; let y0 = Infinity, y1 = -Infinity; P.forEach(p => { y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); });
        const Y0 = Math.max(0, Math.ceil(y0 - .8)), Y1 = Math.min(H - 1, Math.floor(y1 - .2)); a.pl = null; if (!(Y0 <= Y1)) return;
        // 1/distance changes evenly over a flat face, so one plane gives it at every dot
        let best = 0, A = 0, B = 0; const o = P[0]; for (let i = 1; i < P.length - 1; i++) { const u = P[i], v = P[i + 1], ux = u[0] - o[0], uy = u[1] - o[1], vx = v[0] - o[0], vy = v[1] - o[1], d = ux * vy - uy * vx; if (Math.abs(d) > Math.abs(best)) { best = d; A = ((u[2] - o[2]) * vy - (v[2] - o[2]) * uy) / d; B = ((v[2] - o[2]) * ux - (u[2] - o[2]) * vx) / d; } }
        if (Math.abs(best) < .05) return; const C = o[2] - A * o[0] - B * o[1]; a.pl = [A, B, C];
        let lo = Infinity, hi = 0; P.forEach(p => { lo = Math.min(lo, p[2]); hi = Math.max(hi, p[2]); });
        for (let y = Y0; y <= Y1; y++) { L[y] = Infinity; R[y] = -Infinity; }
        for (let i = 0; i < P.length; i++) { const p = P[i], q = P[(i + 1) % P.length], a0 = p[1] < q[1] ? p : q, a1 = p[1] < q[1] ? q : p, dy = a1[1] - a0[1], k = dy > 1e-6 ? (a1[0] - a0[0]) / dy : 0;
          for (let y = Math.max(Y0, Math.ceil(a0[1] - .8)), e = Math.min(Y1, Math.floor(a1[1] - .2)); y <= e; y++) { const x = a0[0] + Math.max(0, Math.min(dy, y + .5 - a0[1])) * k; if (x < L[y]) L[y] = x; if (x > R[y]) R[y] = x; } }
        const col = (255 << 24 | a.rgb[2] << 16 | a.rgb[1] << 8 | a.rgb[0]) >>> 0;
        for (let y = Y0; y <= Y1; y++) { const x0 = Math.max(0, Math.ceil(L[y] - .7)), x1 = Math.min(W - 1, Math.floor(R[y] - .3)); let i = y * W + x0, q = A * (x0 + .5) + B * (y + .5) + C;
          for (let x = x0; x <= x1; x++, i++, q += A) { const z = q < lo ? lo : q > hi ? hi : q; if (z > Q[i] * 1.00005) { Q[i] = z; I[i] = id + 1; px[i] = col; } } } });
      const dark = v => (255 << 24 | ((v >> 16 & 255) * .42) << 16 | ((v >> 8 & 255) * .42) << 8 | (v & 255) * .42) >>> 0, blue = 0xffe66f3d;
      const edge = (i, j, x, y) => { const p = I[i], q = I[j]; if (p === q) return; const a = faces[p - 1], b = faces[q - 1]; let on = !a || !b || a.f !== b.f || a.n[0] * b.n[0] + a.n[1] * b.n[1] + a.n[2] * b.n[2] < .88;
        if (!on && a.pl) { const z = a.pl[0] * (x + .5) + a.pl[1] * (y + .5) + a.pl[2]; on = Math.abs(z - Q[j]) > Q[j] * .003; }
        if (on) { const s = chosen && ((a && a.f === chosen) || (b && b.f === chosen)); const near = !b || (a && Q[i] >= Q[j]) ? i : j; E2[near] = s ? 2 : Math.max(1, E2[near]); } };
      const E2 = new Uint8Array(W * H); for (let y = 0; y < H - 1; y++) for (let x = 0, i = y * W; x < W - 1; x++, i++) { if (I[i] !== I[i + 1]) edge(i, i + 1, x + 1, y); if (I[i] !== I[i + W]) edge(i, i + W, x, y + 1); }
      for (let i = 0; i < E2.length; i++) if (E2[i]) px[i] = E2[i] === 2 ? blue : dark(px[i]);
      c.putImageData(img, 0, 0); } };
}
STEM.cadSolid = solidOf; // used by the tests
// Volume and centre of a closed surface (the divergence theorem): a pyramid from the origin to every triangle
function bulk(faces) {
  let V = 0; const m = [0, 0, 0];
  faces.forEach(f => { for (let i = 1; i < f.length - 1; i++) { const a = f[0], b = f[i], c = f[i + 1], v = dot(a, cross(b, c)) / 6; V += v; [0, 1, 2].forEach(k => m[k] += v * (a[k] + b[k] + c[k]) / 4); } });
  return { V, com: Math.abs(V) > 1e-9 ? m.map(x => x / V) : [0, 0, 0] };
}
// ---- machines: features belong to parts, and a part can turn, swing, slide, or be driven by another part.
// AX gives, for a turning axis, the two directions of the plane it turns in: from the first towards the second.
const AX = { x: [1, 2], y: [2, 0], z: [0, 1] }, HOW = { fixed: 'Stays still', spin: 'Turns all the way (motor)', swing: 'Swings to and fro (hinge)', slide: 'Slides to and fro', gear: 'Turned by another gear', piston: 'Pushed by a crank (piston)', rod: 'Joins a crank to a piston (rod)' };
const turnP = (p, o, ax, a) => { const [u, v] = AX[ax], c = Math.cos(a), s = Math.sin(a), du = p[u] - o[u], dv = p[v] - o[v], q = [p[0], p[1], p[2]]; q[u] = o[u] + du * c - dv * s; q[v] = o[v] + du * s + dv * c; return q; };
const teethOf = (feats, id) => { const g = feats.find(f => f.type === 'gear' && (f.part || 0) === id && f.op !== 'cut'); return g ? Math.max(6, Math.round(g.n)) : 0; };
// how far a turning part has turned at time t, and how fast it turns (turns a minute, with its direction)
function rpmOf(m, by, feats, depth = 0) { if (!m || depth > 8) return 0; if (m.how === 'spin') return m.rpm; if (m.how !== 'gear') return 0; const f = by[m.from], a = teethOf(feats, m.from), b = teethOf(feats, m.id); return f ? -rpmOf(f, by, feats, depth + 1) * (a && b ? a / b : 1 / (m.ratio || 1)) : 0; }
function angleOf(m, by, feats, t, depth = 0) {
  if (!m || depth > 8) return 0; if (m.how === 'spin') return m.rpm / 60 * 2 * Math.PI * t;
  if (m.how === 'swing') return ((m.lo + m.hi) / 2 + (m.hi - m.lo) / 2 * Math.sin(2 * Math.PI * t / m.per)) * Math.PI / 180;
  if (m.how !== 'gear' || !by[m.from]) return 0;
  const f = by[m.from], a = teethOf(feats, f.id), b = teethOf(feats, m.id), th = angleOf(f, by, feats, t, depth + 1); if (!a || !b) return -th / (m.ratio || 1);
  const [u, v] = AX[m.axis], d = Math.atan2(m.p[v] - f.p[v], m.p[u] - f.p[u]);               // the direction from one gear to the other: a tooth there meets a gap
  return -(th - d) * a / b + d + Math.PI + Math.PI / b;
}
// where a point of a part is at time t
function carry(id, p, by, feats, t, depth = 0) {
  const m = by[id]; if (!m || depth > 8) return p; let q = p;
  if (m.how === 'spin' || m.how === 'swing' || m.how === 'gear') q = turnP(p, m.p, m.axis, angleOf(m, by, feats, t));
  else if (m.how === 'slide') { const k = 'xyz'.indexOf(m.axis); q = [p[0], p[1], p[2]]; q[k] += m.lo + (m.hi - m.lo) * (.5 - .5 * Math.cos(2 * Math.PI * t / m.per)); }
  else if ((m.how === 'piston' || m.how === 'rod') && by[m.from] && by[m.from].axis !== m.axis) {
    const c = by[m.from], [u, v] = AX[c.axis], s = 'xyz'.indexOf(m.axis), a0 = s === u ? 0 : Math.PI / 2, th = angleOf(c, by, feats, t), L = Math.max(m.L, m.r * 1.05);
    const pin = [m.r * Math.cos(a0 + th), m.r * Math.sin(a0 + th)], side = s === u ? pin[1] : pin[0], along = s === u ? pin[0] : pin[1], end = along + Math.sqrt(L * L - side * side);
    if (m.how === 'piston') { q = [p[0], p[1], p[2]]; q[s] += end - (m.r + L); }
    else { const at0 = [...c.p], du = s === u ? end - pin[0] : -pin[0], dv = s === u ? -pin[1] : end - pin[1]; at0[s] += m.r; q = turnP(p, at0, c.axis, Math.atan2(dv, du) - a0); q[u] += c.p[u] + pin[0] - at0[u]; q[v] += c.p[v] + pin[1] - at0[v]; }
  }
  return m.on && m.on !== id ? carry(m.on, q, by, feats, t, depth + 1) : q;
}
STEM.cadMove = { carry, angleOf, rpmOf, teethOf };   // used by the tests
// the outline of a gear with n teeth of module m, and of a box with round corners
const gearRing = f => { const n = Math.max(6, Math.min(80, Math.round(f.n))), r = f.m * n / 2, lo = r - 1.25 * f.m, hi = r + f.m, st = Math.PI * 2 / n; return Array.from({ length: n }, (_, i) => { const a = i * st, P = (R, d) => [R * Math.cos(a + d * st), R * Math.sin(a + d * st)]; return [P(lo, -.29), P(hi, -.13), P(hi, .13), P(lo, .29)]; }); };
const roundBox = f => { const r = Math.min(f.round, f.w / 2 - .01, f.d / 2 - .01), out = []; [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]].forEach(([sx, sy, k]) => { for (let i = 0; i <= 5; i++) { const a = (k + i / 5) * Math.PI / 2; out.push([sx * (f.w / 2 - r) + r * Math.cos(a), sy * (f.d / 2 - r) + r * Math.sin(a)]); } }); return out; };
const outline = f => f.type === 'gear' ? gearRing(f).flat() : f.type === 'box' && f.round > 0 ? roundBox(f) : null;
const blades = (n, R, w) => Array.from({ length: n }, (_, i) => { const a = i / n * Math.PI * 2, P = (r, s) => [+(r * Math.cos(a) - s * Math.sin(a)).toFixed(2), +(r * Math.sin(a) + s * Math.cos(a)).toFixed(2)]; return [P(w * .7, -w / 2), P(R, -w / 5), P(R, w / 3), P(w * .7, w / 2)]; }).flat();
const PLA = 'pla', F = (type, name, part, x, y, z, more, color = '#7c93b8', op = 'add') => ({ type, op, x, y, z, rot: 0, color, name, part, ...more });
const MACHINES = {
  gears: { material: PLA, parts: [{ id: 1, name: 'Small gear (motor)', how: 'spin', axis: 'z', p: [-60, 0, 0], rpm: 30 }, { id: 2, name: 'Big gear', how: 'gear', axis: 'z', p: [12, 0, 0], from: 1 }],
    feats: [F('box', 'Base plate', 0, -18, 0, 0, { w: 180, d: 90, h: 6, round: 10 }), F('cyl', 'Motor axle', 0, -60, 0, 6, { r: 4, h: 18 }, '#8b93a4'), F('cyl', 'Big axle', 0, 12, 0, 6, { r: 4, h: 18 }, '#8b93a4'),
      F('gear', 'Small gear', 1, -60, 0, 9, { n: 12, m: 3, h: 9 }, '#d97706'), F('cyl', 'Small gear hole', 1, -60, 0, 8, { r: 4.3, h: 12 }, '#334155', 'cut'), F('gear', 'Big gear', 2, 12, 0, 9, { n: 36, m: 3, h: 9 }, '#2563eb'), F('cyl', 'Big gear hole', 2, 12, 0, 8, { r: 4.3, h: 12 }, '#334155', 'cut'), F('cyl', 'Marker', 2, 48, 0, 18, { r: 4, h: 3 }, '#f2b705')] },
  turbine: { material: PLA, parts: [{ id: 1, name: 'Rotor', how: 'spin', axis: 'x', p: [22, 0, 128], rpm: 40 }],
    feats: [F('box', 'Foot', 0, 0, 0, 0, { w: 80, d: 80, h: 8, round: 14 }, '#64748b'), F('cyl', 'Tower', 0, 0, 0, 8, { r: 6, h: 112 }, '#e2e8f0'), F('box', 'Generator', 0, 2, 0, 118, { w: 40, d: 18, h: 20, round: 5 }, '#94a3b8'), F('extrude', 'Blades', 1, 26, 0, 128, { h: 3, lay: 'x', pts: blades(3, 62, 13) }, '#f1f5f9'), F('cyl', 'Hub', 1, 22, 0, 128, { r: 9, h: 12, lay: 'x' }, '#dc2626')] },
  engine: { material: 'aluminium', parts: [{ id: 1, name: 'Crank', how: 'spin', axis: 'y', p: [0, 0, 40], rpm: 45 }, { id: 2, name: 'Rod', how: 'rod', axis: 'z', p: [0, 0, 0], from: 1, r: 14, L: 50 }, { id: 3, name: 'Piston', how: 'piston', axis: 'z', p: [0, 0, 0], from: 1, r: 14, L: 50 }],
    feats: [F('box', 'Base', 0, 0, 6, 0, { w: 90, d: 60, h: 8, round: 6 }, '#64748b'), F('box', 'Bearing post', 0, 0, 22, 8, { w: 24, d: 10, h: 44, round: 3 }, '#94a3b8'), F('box', 'Left wall', 0, -21, 0, 84, { w: 5, d: 26, h: 56 }, '#94a3b8'), F('box', 'Right wall', 0, 21, 0, 84, { w: 5, d: 26, h: 56 }, '#94a3b8'), F('box', 'Back wall', 0, 0, 16, 52, { w: 47, d: 5, h: 88 }, '#cbd5e1'),
      F('cyl', 'Crank disc', 1, 0, 2, 40, { r: 21, h: 8, lay: 'y' }, '#d97706'), F('cyl', 'Crank pin', 1, 0, -9, 54, { r: 3.5, h: 11, lay: 'y' }, '#334155'), F('box', 'Rod', 2, 0, -6, 54, { w: 7, d: 5, h: 50 }, '#2563eb'), F('cyl', 'Piston', 3, 0, -2, 100, { r: 17, h: 24 }, '#dc2626')] },
  arm: { material: PLA, parts: [{ id: 1, name: 'Turntable', how: 'swing', axis: 'z', p: [0, 0, 0], lo: -60, hi: 60, per: 8 }, { id: 2, name: 'Upper arm', how: 'swing', axis: 'y', p: [0, 0, 74], lo: -50, hi: 10, per: 5, on: 1 }, { id: 3, name: 'Forearm', how: 'swing', axis: 'y', p: [70, 0, 74], lo: -10, hi: 75, per: 4, on: 2 }],
    feats: [F('cyl', 'Base', 0, 0, 0, 0, { r: 34, h: 12 }, '#475569'), F('cyl', 'Turntable', 1, 0, 0, 12, { r: 24, h: 8 }, '#94a3b8'), F('box', 'Post', 1, 0, 0, 20, { w: 18, d: 18, h: 50, round: 4 }, '#d97706'), F('box', 'Upper arm', 2, 35, 0, 68, { w: 84, d: 12, h: 12, round: 5 }, '#2563eb'), F('cyl', 'Elbow', 2, 70, -9, 74, { r: 9, h: 18, lay: 'y' }, '#475569'), F('box', 'Forearm', 3, 98, 0, 69, { w: 56, d: 10, h: 10, round: 4 }, '#0e8a8a'), F('box', 'Gripper', 3, 134, -7, 71, { w: 20, d: 3, h: 6 }, '#dc2626'), F('box', 'Gripper 2', 3, 134, 7, 71, { w: 20, d: 3, h: 6 }, '#dc2626')] },
  car: { material: PLA, parts: [{ id: 1, name: 'Front wheels', how: 'spin', axis: 'y', p: [32, 0, 12], rpm: 60 }, { id: 2, name: 'Back wheels', how: 'spin', axis: 'y', p: [-32, 0, 12], rpm: 60 }],
    feats: [F('box', 'Body', 0, 0, 0, 14, { w: 110, d: 44, h: 16, round: 9 }, '#dc2626'), F('box', 'Cabin', 0, -8, 0, 30, { w: 52, d: 38, h: 18, round: 8 }, '#60a5fa'),
      ...[[1, 32, 'Front'], [2, -32, 'Back']].flatMap(([k, x, n]) => [F('cyl', n + ' axle', k, x, -30, 12, { r: 2.5, h: 60, lay: 'y' }, '#94a3b8'), F('cyl', n + ' wheels', k, x, -31, 12, { r: 12, h: 8, lay: 'y', mirror: 'y' }, '#1f2937'), F('box', n + ' spokes', k, x, -31.6, 9, { w: 20, d: 1, h: 6, mirror: 'y' }, '#e2e8f0')])] }
};
SIMS.push({ id: 'cad-studio', subject: 'physics', position: 11, title: 'Engineering design studio: design a part in 3D', level: 'Grade 9–12',
  blurb: 'Design a real part: boxes, cylinders, sketches you extrude and profiles you turn on a wheel; cut holes; repeat a feature in a line or round a circle; mirror it. Get its mass, centre of mass, a bill of materials and a strength check, then an engineering drawing and an STL file to print.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['3D model', 'Engineering drawing'], aria: '3D part: drag to turn it, ' + ZOOM + ', ' + PICK + ' to select a feature', tall: true, panel: `
      <div><b class="flabel">Add a feature</b><div class="ktool adds"><button type="button" class="btn ghost" data-a="box">Box</button><button type="button" class="btn ghost" data-a="cyl">Cylinder</button><button type="button" class="btn ghost" data-a="sphere">Sphere</button><button type="button" class="btn ghost" data-a="extrude">Sketch + extrude</button><button type="button" class="btn ghost" data-a="revolve">Turn a profile</button><button type="button" class="btn ghost" data-a="gear">Gear</button><button type="button" class="btn ghost" data-a="hole">Hole (cut)</button></div></div>
      <div><b class="flabel">Start from a machine</b><div class="ktool machines"><button type="button" class="btn ghost" data-m="car">Little car</button><button type="button" class="btn ghost" data-m="turbine">Wind turbine</button><button type="button" class="btn ghost" data-m="gears">Gear train</button><button type="button" class="btn ghost" data-m="engine">Piston engine</button><button type="button" class="btn ghost" data-m="arm">Robot arm</button></div></div>
      <div class="row"><button type="button" class="btn runm" hidden>▶ Run the machine</button></div>
      <div><b class="flabel">Feature tree</b><ul class="plist ftree"></ul></div>
      <div class="out fedit"></div>
      <details class="out movers"><summary><b>Moving parts</b> <small>Wheels, hinges, sliders and gears</small></summary><div class="mvbox"></div></details>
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
      <div class="row"><button type="button" class="btn ghost rec">Record mass</button><label class="stlwrap" hidden><b>Part to export</b><select class="stlpart"></select></label><button type="button" class="btn ghost stl">Export STL (3D print)</button><button type="button" class="btn ghost bomcsv">Parts list (CSV)</button></div>` });
    let feats = [], sel = null, view = 0, cam = { yaw: -0.7, pitch: 0.55, zoom: 1 }, nid = 1, drag = null, bomSig = '', movers = [], run = false, clock = 0, ran = false, start = '', was = null;
    const state = () => JSON.stringify({ feats: feats.map(({ id, ...f }) => f), parts: movers }), byId = () => Object.fromEntries(movers.map(m => [m.id, m]));
    // a saved or shared project may hold anything: keep only what the studio knows
    const n0 = (v, d, lo, hi) => clamp(isFinite(+v) && v != null ? +v : d, lo, hi), id0 = v => Math.round(n0(v, 0, 0, 99));
    const goodPart = m => ({ id: id0(m.id), name: String(m.name || 'Part').slice(0, 40), how: Object.prototype.hasOwnProperty.call(HOW, m.how) ? m.how : 'fixed', axis: ['x', 'y', 'z'].includes(m.axis) ? m.axis : 'z', p: [0, 1, 2].map(k => n0((m.p || [])[k], 0, -500, 500)), rpm: n0(m.rpm, 30, -600, 600), lo: n0(m.lo, -30, -360, 360), hi: n0(m.hi, 30, -360, 360), per: n0(m.per, 4, .2, 60), on: id0(m.on), from: id0(m.from), ratio: n0(m.ratio, 1, .01, 100), r: n0(m.r, 14, 1, 200), L: n0(m.L, 50, 2, 500) });
    const goodFeat = f => ({ ...f, ...(f.type === 'gear' ? { n: Math.round(n0(f.n, 20, 6, 80)), m: n0(f.m, 2, .5, 10), h: n0(f.h, 8, 1, 500) } : {}), ...(f.round != null ? { round: n0(f.round, 0, 0, 250) } : {}), ...(f.lay ? { lay: ['x', 'y'].includes(f.lay) ? f.lay : null } : {}), part: id0(f.part), name: f.name == null ? undefined : String(f.name).slice(0, 40), color: /^#[0-9a-f]{6}$/i.test(f.color) ? f.color : COLORS[0], mat: Object.prototype.hasOwnProperty.call(MATERIALS, f.mat) ? f.mat : null });
    const load = (list, parts) => { movers = (Array.isArray(parts) ? parts : []).slice(0, 20).map(goodPart).filter(m => m.id > 0); feats = (Array.isArray(list) ? list : []).filter(f => f && ['box', 'cyl', 'sphere', 'extrude', 'revolve', 'gear'].includes(f.type)).map(f => ({ ...goodFeat(f), id: nid++ })); sel = feats[0] || null; run = false; clock = 0; tree(); editor(); moving(); start = was = state(); };
    el.querySelectorAll('.machines button').forEach(b => b.onclick = () => { const m = MACHINES[b.dataset.m]; $('.mat', el).value = m.material; load(JSON.parse(JSON.stringify(m.feats)), m.parts); run = true; ran = false; runBtn(); STEM.markTried('cad-studio'); });
    const runBtn = () => { const b = $('.runm', el), any = movers.some(m => m.how !== 'fixed'); b.hidden = !any; if (!any) run = false; b.textContent = run ? '❚❚ Stop the machine' : '▶ Run the machine'; const w = $('.stlwrap', el); w.hidden = !movers.length; const s = $('.stlpart', el), v = s.value; s.innerHTML = '<option value="">All together</option><option value="0">Base</option>' + movers.map(m => `<option value="${m.id}">${E(m.name)}</option>`).join(''); s.value = [...s.options].some(o => o.value === v) ? v : ''; };
    $('.runm', el).onclick = () => { run = !run; runBtn(); };
    // the moving parts: what each one does, and round which line
    const moving = () => { const box = $('.mvbox', el), by = byId();
      box.innerHTML = `<p class="note">A machine is made of parts. Add a part, say how it moves, then choose “Belongs to” for each feature that is in it. Everything else is the base, which stays still.</p>${movers.map(m => { const o = (k, l, v, st = 1) => `<label><b>${l}</b><input type="number" data-m="${m.id}" data-k="${k}" value="${v}" step="${st}"></label>`, sl = (k, l, list, v) => `<label><b>${l}</b><select data-m="${m.id}" data-k="${k}">${list.map(([a, b]) => `<option value="${a}" ${String(a) === String(v) ? 'selected' : ''}>${E(b)}</option>`).join('')}</select></label>`, others = movers.filter(x => x !== m), a = teethOf(feats, m.from), b = teethOf(feats, m.id), sp = Math.abs(rpmOf(m, by, feats)), drv = Math.abs(rpmOf(by[m.from], by, feats));
        return `<div style="border-top:1px solid var(--line);padding:10px 0"><div class="row between"><input data-m="${m.id}" data-k="name" maxlength="40" value="${E(m.name)}" aria-label="Part name"><button type="button" class="btn ghost sm" data-rm="${m.id}">Delete</button></div><div class="grid3">${sl('how', 'Movement', Object.entries(HOW), m.how)}
          ${m.how === 'fixed' ? '' : sl('axis', m.how === 'slide' || m.how === 'piston' || m.how === 'rod' ? 'Along' : 'Round a line along', [['x', 'x (left–right)'], ['y', 'y (front–back)'], ['z', 'z (up)']], m.axis)}
          ${['spin', 'swing', 'gear'].includes(m.how) ? ['x', 'y', 'z'].map((k, i) => i === 'xyz'.indexOf(m.axis) ? '' : o('p' + i, `Axle ${k} (mm)`, m.p[i])).join('') : ''}${m.how === 'spin' ? o('rpm', 'Turns a minute', m.rpm) : ''}${m.how === 'swing' || m.how === 'slide' ? o('lo', m.how === 'swing' ? 'From (°)' : 'From (mm)', m.lo) + o('hi', m.how === 'swing' ? 'To (°)' : 'To (mm)', m.hi) + o('per', 'Seconds there and back', m.per, .1) : ''}
          ${['gear', 'piston', 'rod'].includes(m.how) ? sl('from', m.how === 'gear' ? 'Turned by' : 'Crank', [[0, 'Choose a part'], ...others.filter(x => x.how === 'spin' || x.how === 'gear').map(x => [x.id, x.name])], m.from) : ''}${m.how === 'piston' || m.how === 'rod' ? o('r', 'Crank radius (mm)', m.r) + o('L', 'Rod length (mm)', m.L) : ''}${m.how === 'gear' && !(a && b) ? o('ratio', 'Times slower', m.ratio, .1) : ''}
          ${m.how !== 'fixed' ? sl('on', 'Rides on', [[0, 'the base'], ...others.map(x => [x.id, x.name])], m.on) : ''}</div>${m.how === 'gear' && by[m.from] ? `<p class="note">${a && b ? `${a} teeth drive ${b} teeth. ` : ''}It turns ${sp.toFixed(1)} times a minute${sp && drv ? sp < drv ? `: ${+(drv / sp).toFixed(2)}× slower and ${+(drv / sp).toFixed(2)}× stronger than what drives it` : sp > drv ? `: ${+(sp / drv).toFixed(2)}× faster, and weaker by the same amount` : '' : ''}, the other way round.${a && b ? ` The two axles should be ${gap(m, by[m.from])} mm apart; they are ${dist(m, by[m.from])} mm.` : ''}</p>` : ''}</div>`; }).join('')}<button type="button" class="btn ghost addm">+ Add a moving part</button>`;
      box.querySelectorAll('[data-k]').forEach(i => i.onchange = () => { const m = movers.find(x => x.id === +i.dataset.m), k = i.dataset.k; if (/^p\d$/.test(k)) m.p[+k[1]] = +i.value || 0; else m[k] = ['name', 'how', 'axis'].includes(k) ? i.value : +i.value || 0; Object.assign(m, goodPart(m)); moving(); editor(); });
      box.querySelectorAll('[data-rm]').forEach(b => b.onclick = () => { const id = +b.dataset.rm; movers = movers.filter(m => m.id !== id); movers.forEach(m => { if (m.on === id) m.on = 0; if (m.from === id) m.from = 0; }); feats.forEach(f => { if (f.part === id) f.part = 0; }); moving(); tree(); editor(); });
      $('.addm', box).onclick = () => { const id = Math.max(0, ...movers.map(m => m.id)) + 1; if (movers.length >= 20) return; const s = sel && !sel.part ? sel : null; movers.push(goodPart({ id, name: 'Part ' + id, how: 'spin', axis: s && s.lay ? s.lay : 'z', p: s ? [s.x, s.y, s.z] : [0, 0, 0] })); if (s) s.part = id; moving(); tree(); editor(); };
      runBtn(); };
    const gearOf = id => feats.find(f => f.type === 'gear' && (f.part || 0) === id), gap = (a, b) => { const g = gearOf(a.id), k = gearOf(b.id); return +((g.n * g.m + k.n * k.m) / 2).toFixed(1); }, dist = (a, b) => { const [u, v] = AX[a.axis]; return +Math.hypot(a.p[u] - b.p[u], a.p[v] - b.p[v]).toFixed(1); };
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
    let tKey = '', tVal = null;
    const totals = () => { const o = real(), key = overSig + feats.map(f => f.mat || '').join() + $('.mat', el).value + (o ? 1 : 0); if (key !== tKey || !tVal) { tKey = key; tVal = count(); } return tVal; };
    const count = () => {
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
      { id: 'moves', title: 'Make a machine of your own that moves', hint: 'Start from a machine and change it, or build one: add a moving part, put features in it and press Run.', check: () => ran && state() !== start && movers.some(m => m.how !== 'fixed' && feats.some(f => f.part === m.id)) },
      { id: 'down', title: 'Gear a motor down to a third of its speed or less', hint: 'A small gear drives a big one. Three times the teeth means a third of the speed and three times the turning force. The axles must be the right distance apart.', check: () => { const by = byId(); return ran && state() !== start && movers.some(m => m.how === 'gear' && by[m.from] && gearOf(m.id) && gearOf(m.from) && Math.abs(gap(m, by[m.from]) - dist(m, by[m.from])) < 1 && Math.abs(rpmOf(m, by, feats)) > 0 && Math.abs(rpmOf(m, by, feats)) <= Math.abs(rpmOf(by[m.from], by, feats)) / 2.99); } },
      { id: 'beam', title: 'Hold 500 N twice over with a part of 100 g or less, at least 80 mm long', hint: 'Open the strength check and set the load to 500 N. Depth in the direction of the load helps far more than width, so take material from the sides, not from the depth.', check: () => { const r = beam(); return !!r && r.F >= 500 && r.L >= 80 && r.sf >= 2 && totals().m <= 100; } }
    ], 'cad-studio');
    // ---- feature tree and editor
    const label = f => f.name || ({ box: 'Box', cyl: 'Cylinder', sphere: 'Sphere', extrude: 'Extrusion', revolve: 'Turned profile', gear: 'Gear' })[f.type];
    const copies = f => place(f).length;
    const tree = () => { $('.ftree', el).innerHTML = feats.map(f => `<li class="${f === sel ? 'on' : ''}" data-id="${f.id}"><span class="sw" style="background:${f.op === 'cut' ? 'transparent' : f.color};border:2px ${f.op === 'cut' ? 'dashed' : 'solid'} ${f.color}"></span><span><b>${E(label(f))}</b>${copies(f) > 1 ? ` <span class="badge soft">×${copies(f)}</span>` : ''} <small class="muted">${f.op === 'cut' ? 'cut' : 'add'} · ${(volume(f) / 1000).toFixed(1)} cm³${f.mat ? ' · ' + E(MATERIALS[f.mat][0].split(' ')[0].toLowerCase()) : ''}${f.part && movers.some(m => m.id === f.part) ? ' · in ' + E(movers.find(m => m.id === f.part).name) : ''}</small></span></li>`).join('') || '<li class="empty">Empty: add a feature.</li>';
      el.querySelectorAll('.ftree li[data-id]').forEach(li => li.onclick = () => { sel = feats.find(f => f.id === +li.dataset.id); tree(); editor(); }); };
    const num = (k, lab, min, max, step = 1) => `<label><b>${lab}</b><input type="number" data-k="${k}" min="${min}" max="${max}" step="${step}" value="${+(+sel[k] || 0).toFixed(2)}"></label>`;
    const editor = () => { const box = $('.fedit', el); if (!sel) { box.innerHTML = '<p class="note">Select a feature in the tree or ' + PICK + ' it in the 3D view. Drag the model to turn it; ' + ZOOM + '.</p>'; return; }
      const dims = sel.type === 'box' ? num('w', 'Width (mm)', 1, 500) + num('d', 'Depth (mm)', 1, 500) + num('h', 'Height (mm)', 1, 500) + num('round', 'Round corners (mm)', 0, 250) : sel.type === 'gear' ? num('n', 'Teeth', 6, 80) + num('m', 'Tooth size (module, mm)', .5, 10, .5) + num('h', 'Thickness (mm)', 1, 500) : sel.type === 'cyl' ? num('r', 'Radius (mm)', 1, 250) + num('h', 'Height (mm)', 1, 500) : sel.type === 'sphere' ? num('r', 'Radius (mm)', 1, 250) : sel.type === 'revolve' ? '' : num('h', 'Extrude height (mm)', 1, 500);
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
        ${['cyl', 'extrude', 'revolve', 'gear'].includes(sel.type) ? `<label><b>Stands along</b><select class="flay"><option value="">z (up)</option><option value="x" ${sel.lay === 'x' ? 'selected' : ''}>x (on its side)</option><option value="y" ${sel.lay === 'y' ? 'selected' : ''}>y (like a wheel)</option></select></label>` : ''}
        ${movers.length ? `<label><b>Belongs to</b><select class="fpart"><option value="0">Base (still)</option>${movers.map(m => `<option value="${m.id}" ${sel.part === m.id ? 'selected' : ''}>${E(m.name)}</option>`).join('')}</select></label>` : ''}
        <label><b>Mirror</b><select class="fmir"><option value="">No</option><option value="x" ${sel.mirror === 'x' ? 'selected' : ''}>Across the y–z plane (left and right)</option><option value="y" ${sel.mirror === 'y' ? 'selected' : ''}>Across the x–z plane (front and back)</option></select></label></div>`;
      box.querySelectorAll('[data-k]').forEach(i => i.oninput = () => { const k = i.dataset.k; sel[k] = i.type === 'number' ? (isFinite(+i.value) ? +i.value : sel[k]) : i.value; if (k === 'op') sel.color = sel.op === 'cut' ? '#334155' : COLORS[0]; tree(); });
      $('.fname', box).oninput = e => { sel.name = e.target.value; tree(); };
      $('.fmat', box).onchange = e => { sel.mat = e.target.value || null; tree(); };
      $('.fmir', box).onchange = e => { sel.mirror = e.target.value || null; tree(); };
      const fl = $('.flay', box); if (fl) fl.onchange = () => { sel.lay = fl.value || null; tree(); }; const fp = $('.fpart', box); if (fp) fp.onchange = () => { sel.part = +fp.value; tree(); moving(); };
      const rt = $('.rtype', box); rt.onchange = () => { sel.rep = rt.value === 'none' ? null : { ...rp, type: rt.value }; tree(); editor(); };
      [['rn', 'n'], ['rdx', 'dx'], ['rdy', 'dy'], ['rdz', 'dz'], ['rcx', 'cx'], ['rcy', 'cy'], ['rang', 'ang']].forEach(([cls, k]) => { const i = $('.' + cls, box); if (i) i.oninput = () => { sel.rep = { ...rp, ...sel.rep, [k]: +i.value || 0 }; tree(); }; });
      $('.del', box).onclick = () => { feats = feats.filter(f => f !== sel); sel = feats[0] || null; tree(); editor(); };
      $('.dup', box).onclick = () => { const c = { ...JSON.parse(JSON.stringify(sel)), id: nid++, x: sel.x + 10, name: label(sel) + ' copy' }; feats.push(c); sel = c; tree(); editor(); };
      const sk = $('.sk', box); if (sk) sk.onclick = () => sketch(sel);
      strength();
    };
    load(DEFAULT); $('.mat', el).value = 'pla';
    kit.projects(el, { kind: 'cad', defaultTitle: 'My 3D part',
      getData: () => ({ material: $('.mat', el).value, feats: feats.map(({ id, ...f }) => f), ...(movers.length ? { parts: movers.map(m => ({ ...m, p: [...m.p] })) } : {}), load: +$('.load', el).value || 0, hold: $('.hold', el).value, axis: $('.axis', el).value }),
      setData: d => { if (d && typeof d.start === 'string' && Object.hasOwn(MACHINES, d.start)) d = JSON.parse(JSON.stringify(MACHINES[d.start])); if (d && d.material && Object.hasOwn(MATERIALS, d.material)) $('.mat', el).value = d.material;
        if (d && d.load != null) { $('.load', el).value = d.load; if (d.hold) $('.hold', el).value = d.hold; if (d.axis) $('.axis', el).value = d.axis; }
        load(d && d.feats ? d.feats : [], d && d.parts); if (movers.length) { run = true; runBtn(); } strength(); },
      describe: () => { const t = totals(), r = beam(); return `${feats.length} features, ${(t.V / 1000).toFixed(1)} cm³, ${t.m.toFixed(0)} g of ${(t.rows[0] ? t.rows[0].name : mat()[0]).toLowerCase()}${r && r.F ? `; holds ${r.sf.toFixed(1)}× its ${r.F} N load` : ''}.`; } });
    el.querySelectorAll('.adds button').forEach(b => b.onclick = () => {
      const t = b.dataset.a, col = COLORS[feats.length % COLORS.length];
      const f = t === 'box' ? { type: 'box', op: 'add', x: 0, y: 0, z: 0, w: 30, d: 30, h: 30, rot: 0, color: col } : t === 'cyl' ? { type: 'cyl', op: 'add', x: 0, y: 0, z: 0, r: 15, h: 30, rot: 0, color: col } : t === 'sphere' ? { type: 'sphere', op: 'add', x: 0, y: 0, z: 0, r: 15, color: col }
        : t === 'hole' ? { type: 'cyl', op: 'cut', x: 0, y: 0, z: -1, r: 5, h: 60, rot: 0, color: '#334155', name: 'Hole' }
        : t === 'gear' ? { type: 'gear', op: 'add', x: 0, y: 0, z: 0, n: 20, m: 2, h: 8, rot: 0, color: col }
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
      const only = $('.stlpart', el).value, pick = movers.length && only !== '' ? feats.filter(f => (f.part || 0) === +only) : feats, adds = pick.filter(f => f.op !== 'cut'); if (!adds.length) { STEM.ui.toast('Nothing to export yet'); return; }
      let solid; try { solid = solidOf(pick); } catch (e) { console.error(e); solid = adds.flatMap(f => meshes(f)); }
      let out = 'solid brana_part\n', nt = 0;
      solid.forEach(poly => triangulate(poly).forEach(t => { const n = normal(t); nt++; out += ` facet normal ${n.map(v => v.toFixed(5)).join(' ')}\n  outer loop\n${t.map(p => `   vertex ${p.map(v => v.toFixed(3)).join(' ')}`).join('\n')}\n  endloop\n endfacet\n`; }));
      out += 'endsolid brana_part\n'; STEM.ui.download('brana-part.stl', out, 'model/stl');
      STEM.ui.toast(`Exported ${nt} triangles${feats.some(f => f.op === 'cut') ? ', with the holes cut out' : ''}. Open the file in a slicer (Cura, PrusaSlicer) to print.`);
    };
    // ---- 3D view: orbit, zoom, pick
    const cv = $('.fig canvas', el);
    // one finger (or the mouse) turns the part; two fingers bring it nearer or further, and never turn it or select a face
    const fingers = new Map(), apart = () => { const [a, b] = [...fingers.values()]; return Math.hypot(a.x - b.x, a.y - b.y) || 1; };
    let pinch = null;
    const grab = (x, y, moved) => { drag = { x, y, yaw: cam.yaw, pitch: cam.pitch, moved }; };
    const lift = e => { fingers.delete(e.pointerId); if (!pinch) return false; if (fingers.size < 2) { pinch = null; const [f] = fingers.values(); if (f) grab(f.x, f.y, true); else drag = null; } return true; };
    cv.addEventListener('pointerdown', e => { fingers.set(e.pointerId, { x: e.clientX, y: e.clientY }); cv.setPointerCapture(e.pointerId); if (fingers.size === 2) { pinch = { d: apart(), zoom: cam.zoom }; drag = null; } else if (!pinch) grab(e.clientX, e.clientY, false); });
    cv.addEventListener('pointercancel', e => { if (!lift(e)) drag = null; });
    cv.addEventListener('pointermove', e => { if (fingers.has(e.pointerId)) fingers.set(e.pointerId, { x: e.clientX, y: e.clientY }); if (pinch) { cam.zoom = clamp(pinch.zoom * apart() / pinch.d, 0.2, 6); return; } if (!drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 3) drag.moved = true; cam.yaw = drag.yaw + dx * 0.01; cam.pitch = clamp(drag.pitch + dy * 0.01, -1.55, 1.55); });
    cv.addEventListener('pointerup', e => { if (lift(e)) return; if (drag && !drag.moved && view === 0) { const r = cv.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top;
      const f = pic.at(px, py, picK) && faces3[pic.at(px, py, picK) - 1].f; if (f) { sel = f; tree(); editor(); } } drag = null; });
    cv.addEventListener('wheel', e => { e.preventDefault(); cam.zoom = clamp(cam.zoom * (e.deltaY < 0 ? 1.1 : 1 / 1.1), 0.2, 6); }, { passive: false });
    const pic = painter(); let faces3 = [], picKey = '', picK = 1; let geo = { key: '' }, looseKey = '', loose = false;
    // the workbench
    { const q = c => $(c, el), add = k => q(`.adds [data-a=${k}]`), adds = q('.adds').parentNode, mach = q('.machines'), machBox = mach.parentNode, vbtn = q('.vbtn'), vLab = vbtn.closest('label'), out = q('.stl').parentNode, runRow = q('.runm').parentNode, stats = q('.o-v').closest('.stats');
      const s3 = (a, b = '') => `<svg viewBox="0 0 32 32" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="${a}" fill="currentColor" fill-opacity=".16"/><path d="${b}" fill="none"/></svg>`;
      kit.bench(el, { shelf: [
          ['Solids', [[add('box'), s3('M5 10l11-5 11 5v12l-11 5-11-5z', 'M5 10l11 5 11-5M16 15v12')], [add('cyl'), s3('M6 9c0-5.3 20-5.3 20 0v14c0 5.3-20 5.3-20 0z', 'M6 9c0 5.3 20 5.3 20 0')], [add('sphere'), s3('M16 4a12 12 0 1 0 0 24 12 12 0 0 0 0-24z', 'M4 16c0 5 24 5 24 0')]]],
          ['From a drawing', [[add('extrude'), s3('M5 20l8-4 4 2 8-3v6l-9 6-11-4z', 'M5 12l8-4 4 2 8-3M16 5V2m0 0l-2 2m2-2l2 2M5 12v8M25 7v8')], [add('revolve'), s3('M10 6h12c0 5-4 6-4 10s6 5 6 10H8c0-5 6-6 6-10s-4-5-4-10z', 'M16 2v28')]]],
          ['Machine parts', [[add('gear'), s3('M14 3h4l.8 3.6 3 1.3 3.2-1.9 2.8 2.8-1.9 3.2 1.3 3 3.6.8v4l-3.6.8-1.3 3 1.9 3.2-2.8 2.8-3.2-1.9-3 1.3-.8 3.600h-4l-.8-3.6-3-1.300L7 26.6 4.2 23.800l1.9-3.2-1.3-3L1.2 17v-4l3.6-.8 1.3-3L4.2 6 7 3.200l3.2 1.9 3-1.300z', 'M16 11a4.5 4.5 0 1 0 0 9 4.5 4.5 0 0 0 0-9z')], [add('hole'), s3('M4 11l12-5 12 5v9l-12 6-12-6z', 'M4 11l12 6 12-6M11 11c0-2.5 10-2.5 10 0s-10 2.5-10 0')]]]
        ], start: { label: 'Start from…', groups: [['Machines that move', mach]] }, run: [q('.runm')], float: [vbtn],
        more: [q('.rec'), q('.bomcsv'), q('.stlwrap'), q('.stl')],
        set: (d, put) => { const i = feats.indexOf(sel), st = start, on = run, k = clock; put(d); start = st; run = on && movers.length > 0; clock = k; sel = feats[i] || feats[feats.length - 1] || null; tree(); editor(); runBtn(); } });
      [adds, machBox, out, runRow].forEach(x => x.remove()); const g = vLab.parentNode; vLab.remove(); g.classList.remove('grid2');
      const T0 = q('.ftree').parentNode; T0.before(q('.fedit')); g.before(T0); T0.querySelector('b').textContent = 'What it is made of'; q('.movers').after(g); }
    return { frame(dt) {
      { was = state(); if (run) { clock += Math.min(dt || 0, .05); if (clock > 1) ran = true; } }
      const t = totals(); $('.o-v', el).textContent = (t.V / 1000).toFixed(2) + ' cm³'; $('.o-m', el).textContent = t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'; $('.o-s', el).textContent = t.bb.map(v => v.toFixed(0)).join(' × ') + ' mm';
      $('.o-c', el).textContent = t.V > 1e-6 ? t.com.map(v => Math.round(v) || 0).join(', ') + ' mm' : '–';
      if (bomSig !== (bomSig = JSON.stringify(t.rows))) {   // only when it has really changed, so the panel is not rewritten 60 times a second
        $('.bom', el).innerHTML = t.rows.length ? `<table class="ktable"><thead><tr><th>Material</th><th>Volume</th><th>Mass</th><th>Rough price</th></tr></thead><tbody>${bomRows().map(r => `<tr>${r.map(v => `<td>${E(v)}</td>`).join('')}</tr>`).join('')}
          <tr><td><b>Total</b></td><td><b>${(t.V / 1000).toFixed(2)}</b></td><td><b>${t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'}</b></td><td><b>${Math.round(t.rows.reduce((x, r) => x + r.birr, 0))} birr</b></td></tr></tbody></table>
          <p class="note">Prices are rough, for comparing one design with another, not for buying.</p>` : '<p class="note">Nothing to list yet.</p>';
        strength();
      }
      kit.warn(el, geoLoose() ? '<b>Cut in empty space:</b> a hole only removes material where there is some. Move the cut so it goes through a solid feature.' : null);
      mis.check({});
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      if (geo.key !== was) { const all = feats.flatMap(f => meshes(f).map(poly => ({ f, poly }))), pts = all.flatMap(a => a.poly), lo = [0, 1, 2].map(k => pts.reduce((m, p) => Math.min(m, p[k]), Infinity)), hi = [0, 1, 2].map(k => pts.reduce((m, p) => Math.max(m, p[k]), -Infinity));
        geo = { key: was, all, looks: looks(feats), pts, ctr: pts.length ? lo.map((v, k) => (v + hi[k]) / 2) : [0, 0, 0], size: pts.length ? Math.max(...lo.map((v, k) => hi[k] - v)) : 50 }; }
      const by = byId(), still = view === 1 || !movers.length, all = still ? geo.all : geo.all.map(a => by[a.f.part] ? { f: a.f, poly: a.poly.map(p => carry(a.f.part, p, by, feats, clock)) } : a), { pts, ctr, size } = geo;
      if (view === 0) {
        const cy = Math.cos(cam.yaw), sy = Math.sin(cam.yaw), cp = Math.cos(cam.pitch), sp = Math.sin(cam.pitch), sc = Math.min(w, h) * 0.55 / (size || 1) * cam.zoom, D = size * 4;
        const view3 = p => { const x = p[0] - ctr[0], y = p[1] - ctr[1], z = p[2] - ctr[2]; const x1 = x * cy - y * sy, y1 = x * sy + y * cy; const y2 = y1 * cp - z * sp, z2 = y1 * sp + z * cp; return [x1, z2, y2]; }; // screen x, screen up, depth (toward viewer is negative)
        const proj = v => { const k = D / (D + v[2]); return [w / 2 + v[0] * sc * k, h / 2 - v[1] * sc * k]; };
        // floor grid
        c.strokeStyle = T.mut; c.globalAlpha = .18; c.lineWidth = 1; const gz = pts.reduce((m, p) => Math.min(m, p[2]), pts.length ? Infinity : 0), step = size > 150 ? 20 : 10, ext = Math.ceil(size / step) * step;
        for (let g = -ext; g <= ext; g += step) { const a = proj(view3([ctr[0] + g, ctr[1] - ext, gz])), b = proj(view3([ctr[0] + g, ctr[1] + ext, gz])), a2 = proj(view3([ctr[0] - ext, ctr[1] + g, gz])), b2 = proj(view3([ctr[0] + ext, ctr[1] + g, gz])); c.beginPath(); c.moveTo(...a); c.lineTo(...b); c.moveTo(...a2); c.lineTo(...b2); c.stroke(); } c.globalAlpha = 1;
        const moved = view3Of => { const M = {}; return id => M[id] || (M[id] = (() => { const o = view3Of(id, [0, 0, 0]), e = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map(u => sub(view3Of(id, u), o)); return p => [0, 1, 2].map(k => o[k] + p[0] * e[0][k] + p[1] * e[1][k] + p[2] * e[2][k]); })()); };
        const dpr = window.devicePixelRatio || 1, K = Math.min(dpr * 2, Math.max(1, Math.sqrt((run ? 520000 : 1100000) / (w * h)))), key = [was, T.bg, w, h, K, cam.yaw, cam.pitch, cam.zoom, sel && sel.id, movers.length ? clock : 0].join('|');
        if (key !== picKey) { picKey = key; picK = K; const go = moved((id, p) => view3(by[id] ? carry(id, p, by, feats, clock) : p));
          faces3 = geo.looks.map(a => { const vs = a.vs.map(go(a.f.part || 0)), n = normal(vs), lam = clamp(dot(n, [-0.33, -0.78, 0.53]), 0, 1) * 0.55 + 0.45, q = parseInt(a.f.color.slice(1), 16);
            return { f: a.f, n, P: vs.map(v => { const z = proj(v); return [z[0] * K, z[1] * K, 1 / (D + v[2])]; }), rgb: [(q >> 16) * lam, (q >> 8 & 255) * lam, (q & 255) * lam].map(Math.round) }; });
          pic.draw(Math.round(w * K), Math.round(h * K), faces3, sel); }
        c.imageSmoothingQuality = 'high'; c.drawImage(pic.cv, 0, 0, w, h);
        // the chosen cut is shown as a dashed shape, so it can be found and moved
        if (sel && sel.op === 'cut' && !run) { c.setLineDash([4, 3]); c.strokeStyle = '#3d6fe6'; c.lineWidth = 1.4; meshes(sel).filter(q => q.length !== 4 || sel.type === 'box').forEach(q => { c.beginPath(); q.map(view3).map(proj).forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.closePath(); c.stroke(); }); c.setLineDash([]); }
        // axis triad
        const o = [60, h - 50]; [[[30, 0, 0], '#d64535', 'x'], [[0, 30, 0], '#2c9a59', 'y'], [[0, 0, 30], '#3d6fe6', 'z']].forEach(([v, col, n]) => { const x = v[0] * cy - v[1] * sy, y1 = v[0] * sy + v[1] * cy, up = y1 * sp + v[2] * cp; c.strokeStyle = col; c.lineWidth = 2.5; c.beginPath(); c.moveTo(...o); c.lineTo(o[0] + x, o[1] - up); c.stroke(); c.fillStyle = col; c.font = 'bold 12px system-ui'; c.fillText(n, o[0] + x * 1.2, o[1] - up * 1.2); });
        c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('Drag to turn · ' + ZOOM + ' · ' + PICK + ' a face to select it' + (run ? ' · running' : ''), 12, 20);
      } else {
        // three-view engineering drawing (first-angle style labels), wireframe outlines
        const pad = 30, cw = (w - pad * 3) / 2, ch = (h - pad * 3) / 2, s = Math.min(cw, ch) * 0.8 / (size || 1);
        const views = [['Front (x–z)', p => [p[0], p[2]], pad, pad], ['Right (y–z)', p => [p[1], p[2]], pad * 2 + cw, pad], ['Top (x–y)', p => [p[0], p[1]], pad, pad * 2 + ch]];
        views.forEach(([name, pr, ox, oy]) => { c.strokeStyle = T.mut; c.globalAlpha = .4; c.strokeRect(ox, oy, cw, ch); c.globalAlpha = 1; c.fillStyle = T.ink; c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText(name, ox + 6, oy + 16);
          const P2 = pts.map(pr), mn = [Math.min(...P2.map(p => p[0])), Math.min(...P2.map(p => p[1]))], mx = [Math.max(...P2.map(p => p[0])), Math.max(...P2.map(p => p[1]))];
          const X = v => ox + cw / 2 + (v - (mn[0] + mx[0]) / 2) * s, Y = v => oy + ch / 2 - (v - (mn[1] + mx[1]) / 2) * s;
          all.forEach(a => { if ((a.f.type === 'cyl' || a.f.type === 'sphere' || a.f.type === 'gear') && a.poly.length === 4) return; const q = a.poly.map(pr); c.strokeStyle = a.f.op === 'cut' ? 'rgba(214,69,53,.8)' : T.ink; c.setLineDash(a.f.op === 'cut' ? [5, 3] : []); c.lineWidth = a.poly.length > 4 ? 1.2 : 0.7; c.beginPath(); q.forEach((p, i) => i ? c.lineTo(X(p[0]), Y(p[1])) : c.moveTo(X(p[0]), Y(p[1]))); c.closePath(); c.stroke(); c.setLineDash([]); });
          feats.filter(f => f.type === 'cyl' || f.type === 'sphere').forEach(f => { const q = meshes(f).flat().map(pr), a0 = Math.min(...q.map(p => p[0])), a1 = Math.max(...q.map(p => p[0])), b0 = Math.min(...q.map(p => p[1])), b1 = Math.max(...q.map(p => p[1])); c.strokeStyle = f.op === 'cut' ? 'rgba(214,69,53,.8)' : T.ink; c.setLineDash(f.op === 'cut' ? [5, 3] : []); c.lineWidth = 1.2; c.strokeRect(X(a0), Y(b1), (a1 - a0) * s, (b1 - b0) * s); c.setLineDash([]); });
          if (isFinite(mn[0])) { c.strokeStyle = '#3d6fe6'; c.fillStyle = '#3d6fe6'; c.lineWidth = 1; c.font = '11px system-ui'; c.textAlign = 'center'; const yb = Y(mn[1]) + 16; c.beginPath(); c.moveTo(X(mn[0]), yb); c.lineTo(X(mx[0]), yb); c.stroke(); c.fillText((mx[0] - mn[0]).toFixed(0) + ' mm', (X(mn[0]) + X(mx[0])) / 2, yb + 13);
            const xr = X(mx[0]) + 14; c.beginPath(); c.moveTo(xr, Y(mn[1])); c.lineTo(xr, Y(mx[1])); c.stroke(); c.save(); c.translate(xr + 12, (Y(mn[1]) + Y(mx[1])) / 2); c.rotate(-Math.PI / 2); c.fillText((mx[1] - mn[1]).toFixed(0) + ' mm', 0, 0); c.restore(); } });
        const ox = pad * 2 + cw, oy = pad * 2 + ch; c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left';
        const bm = beam();
        [['Part', (($('.kproj .kpinfo b', el) || {}).textContent || '').replace(/^New project$/, '') || 'Supademy studio part'], ['Material', t.rows.map(r => r.name).join(' + ') || mat()[0]],
         ['Volume', (t.V / 1000).toFixed(2) + ' cm³'], ['Mass', t.m >= 1000 ? (t.m / 1000).toFixed(2) + ' kg' : t.m.toFixed(1) + ' g'],
         ['Centre of mass', t.V > 1e-6 ? t.com.map(v => Math.round(v) || 0).join(', ') + ' mm' : '–'],
         ['Features', `${feats.length} (${feats.reduce((n, f) => n + place(f).length, 0)} in all)`],
         ['Holds', bm && bm.F ? `${bm.sf === Infinity ? '–' : bm.sf.toFixed(1)}× a ${bm.F} N load` : 'not checked'],
         ['Units', 'mm · red dashes are cuts']].forEach(([k, v], i) => { c.fillStyle = T.mut; c.fillText(k, ox + 10, oy + 20 + i * 19); c.fillStyle = T.ink; c.fillText(v, ox + 108, oy + 20 + i * 19); });
        c.strokeStyle = T.mut; c.strokeRect(ox, oy, cw, ch);
      }
    } };
    function geoLoose() { if (looseKey !== was) { looseKey = was; loose = feats.some(cf => cf.op === 'cut' && !feats.some(f => f.op !== 'cut' && (f.part || 0) === (cf.part || 0) && overlaps(f, cf))); } return loose; }
    function overlaps(a, b) { const bb = f => { const p = meshes(f).flat(); return [0, 1, 2].map(k => [Math.min(...p.map(q => q[k])), Math.max(...p.map(q => q[k]))]); }; const A = bb(a), B = bb(b); return A.every((r, k) => r[0] < B[k][1] && B[k][0] < r[1]); }
  } });
})();
