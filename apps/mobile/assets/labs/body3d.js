/* The human body in 3D for the dissection lab. Nothing is downloaded: each part is a shape worked out by formulas
   (a distance field), turned into a mesh once when the lab opens, then lit by the graphics chip.
     const B = STEM.body3d(canvas)      null when the device cannot draw in 3D (the lab then uses its flat drawing)
     B.build(ms)                        builds parts for about that many milliseconds; returns how much is ready, 0 to 1
     B.draw(view)                       draws one picture (see draw() for what a view holds)
     B.pick(x, y)                       which part is under a point; B.at([x, y, z]) where a point of the body is on the canvas
   Lengths are centimetres: x to the viewer's right (the body's left), y up, z towards the viewer. */
(() => {
const S = Math.sqrt, { abs, min, max, sin, cos, exp, PI } = Math;
const clamp = (v, a, b) => v < a ? a : v > b ? b : v, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { x = clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };

// ---------- shapes ----------
const ell = (x, y, z, cx, cy, cz, a, b, c) => { x = (x - cx) / a; y = (y - cy) / b; z = (z - cz) / c; const k = S(x * x + y * y + z * z), v = S(x * x / (a * a) + y * y / (b * b) + z * z / (c * c)); return v < 1e-6 ? -min(a, b, c) : k * (k - 1) / v; };
const un = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * .25; };      // joined smoothly
const cut = (a, b, k) => -un(-a, b, k);                                                                    // a with b taken out of it
const rod = (x, y, z, ax, ay, az, ra, bx, by, bz, rb) => { const ux = bx - ax, uy = by - ay, uz = bz - az, t = clamp(((x - ax) * ux + (y - ay) * uy + (z - az) * uz) / (ux * ux + uy * uy + uz * uz), 0, 1); x -= ax + ux * t; y -= ay + uy * t; z -= az + uz * t; return S(x * x + y * y + z * z) - mix(ra, rb, t); };
const PERM = new Uint8Array(512); { let r = 7; for (let i = 0; i < 512; i++) { r = (r * 1103515245 + 12345) & 0x7fffffff; PERM[i] = r >> 16 & 255; } for (let i = 0; i < 256; i++) PERM[i + 256] = PERM[i]; }
const vn = (x, y, z) => { const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z); x -= i; y -= j; z -= k; x = x * x * (3 - 2 * x); y = y * y * (3 - 2 * y); z = z * z * (3 - 2 * z);
  const h = (a, b, c) => PERM[PERM[PERM[i + a & 255] + (j + b & 255)] + (k + c & 255)] / 255; return mix(mix(mix(h(0, 0, 0), h(1, 0, 0), x), mix(h(0, 1, 0), h(1, 1, 0), x), y), mix(mix(h(0, 0, 1), h(1, 0, 1), x), mix(h(0, 1, 1), h(1, 1, 1), x), y), z); };

// a mesh of the surface where f is 0, on a grid of step q (surface nets), with normals and how hidden each point is
const EDGES = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]];
const net = (f, lo, hi, q, paint, near) => {
  const nx = Math.ceil((hi[0] - lo[0]) / q) + 1, ny = Math.ceil((hi[1] - lo[1]) / q) + 1, nz = Math.ceil((hi[2] - lo[2]) / q) + 1, N = nx * ny, g = new Float32Array(N * nz), B = 5, far = q * B * 1.7;
  for (let k = 0; k < nz; k += B) for (let j = 0; j < ny; j += B) for (let i = 0; i < nx; i += B) {
    const a = min(i + B, nx), b = min(j + B, ny), c = min(k + B, nz), d = f(lo[0] + (i + a - 1) / 2 * q, lo[1] + (j + b - 1) / 2 * q, lo[2] + (k + c - 1) / 2 * q), skip = abs(d) > far;
    for (let r = k; r < c; r++) for (let s = j; s < b; s++) for (let t = i, p = r * N + s * nx + i; t < a; t++, p++) g[p] = skip ? d : f(lo[0] + t * q, lo[1] + s * q, lo[2] + r * q);
  }
  const at = new Int32Array(N * nz).fill(-1), P = [], I = [], v = new Float32Array(8);
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0, p = k * N + j * nx; i < nx - 1; i++, p++) {
    let m = 0; for (let c = 0; c < 8; c++) { v[c] = g[p + (c & 1) + (c & 2 ? nx : 0) + (c & 4 ? N : 0)]; if (v[c] < 0) m |= 1 << c; } if (!m || m === 255) continue;
    let x = 0, y = 0, z = 0, n = 0; for (const [a, b] of EDGES) if ((m >> a & 1) !== (m >> b & 1)) { const t = v[a] / (v[a] - v[b]); x += (a & 1) + t * ((b & 1) - (a & 1)); y += (a >> 1 & 1) + t * ((b >> 1 & 1) - (a >> 1 & 1)); z += (a >> 2) + t * ((b >> 2) - (a >> 2)); n++; }
    at[p] = P.length / 3; P.push(lo[0] + (i + x / n) * q, lo[1] + (j + y / n) * q, lo[2] + (k + z / n) * q);
  }
  const quad = (a, b, c, d, flip) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; flip ? I.push(a, c, b, a, d, c) : I.push(a, b, c, a, c, d); };
  for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const p = k * N + j * nx + i, s = g[p] < 0;
    if (s !== g[p + 1] < 0) quad(at[p - nx - N], at[p - N], at[p], at[p - nx], !s);
    if (s !== g[p + nx] < 0) quad(at[p - N - 1], at[p - 1], at[p], at[p - N], !s);
    if (s !== g[p + N] < 0) quad(at[p - 1 - nx], at[p - nx], at[p], at[p - 1], !s); }
  const n = P.length / 3, Nn = new Float32Array(n * 3), A = new Float32Array(n), C = new Uint8Array(n * 4), e = q * .4, F = near || f;
  for (let i = 0; i < n; i++) { let x = P[i * 3], y = P[i * 3 + 1], z = P[i * 3 + 2], a, b, c, l; for (let r = 0; r < 2; r++) { a = f(x + e, y, z) - f(x - e, y, z); b = f(x, y + e, z) - f(x, y - e, z); c = f(x, y, z + e) - f(x, y, z - e); l = S(a * a + b * b + c * c) || 1; a /= l; b /= l; c /= l; if (!r) { const d = clamp(f(x, y, z) / max(.4, l / (2 * e)), -q * .5, q * .5); x -= a * d; y -= b * d; z -= c * d; } }
    P[i * 3] = x; P[i * 3 + 1] = y; P[i * 3 + 2] = z; Nn[i * 3] = a; Nn[i * 3 + 1] = b; Nn[i * 3 + 2] = c;
    let o = 0; for (let r = 1; r < 5; r++) { const h = r * r * .22; o += max(0, h - F(x + a * h, y + b * h, z + c * h)) / h * (1.15 - r * .2); } A[i] = clamp(1 - o * .5, .12, 1);
    const w = paint(x, y, z, a, b, c); C[i * 4] = w[0]; C[i * 4 + 1] = w[1]; C[i * 4 + 2] = w[2]; C[i * 4 + 3] = w[3] == null ? 255 : w[3]; }
  return { P: new Float32Array(P), N: Nn, A, C, L: new Float32Array(n), I };
};
// a smooth line through points
const curve = (pts, n) => { const out = [], m = pts.length - 1; for (let i = 0; i <= n; i++) { const u = i / n * m, k = min(m - 1, Math.floor(u)), t = u - k, a = pts[max(0, k - 1)], b = pts[k], c = pts[k + 1], d = pts[min(m, k + 2)]; out.push(b.map((_, j) => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t))); } return out; };
// a tube along a line of points [x, y, z, radius]; shape(s, angle) changes the radius, flat makes the section an oval
const tube = (pts, n, m, paint, { shape, flat, up = [0, 1, 0], ao = 1 } = {}) => {
  const c = curve(pts, n), P = [], N = [], A = [], C = [], L = [], I = []; let u = up, s = 0; const cap = 3, ring = [];
  for (let i = 0; i <= n; i++) { const a = c[max(0, i - 1)], b = c[min(n, i + 1)]; let t = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], l = S(t[0] * t[0] + t[1] * t[1] + t[2] * t[2]) || 1; t = t.map(v => v / l); const d = (flat ? up : u)[0] * t[0] + (flat ? up : u)[1] * t[1] + (flat ? up : u)[2] * t[2]; let w = (flat ? up : u).map((v, j) => v - d * t[j]); l = S(w[0] * w[0] + w[1] * w[1] + w[2] * w[2]); if (l < .05) { w = abs(t[0]) < .8 ? [1, 0, 0] : [0, 0, 1]; const e = w[0] * t[0] + w[2] * t[2]; w = w.map((v, j) => v - e * t[j]); l = S(w[0] * w[0] + w[1] * w[1] + w[2] * w[2]); } u = w.map(v => v / l);
    const r = [t[1] * u[2] - t[2] * u[1], t[2] * u[0] - t[0] * u[2], t[0] * u[1] - t[1] * u[0]]; if (i) s += S((c[i][0] - c[i - 1][0]) ** 2 + (c[i][1] - c[i - 1][1]) ** 2 + (c[i][2] - c[i - 1][2]) ** 2); ring.push([c[i], t, u, r, s]); }
  const put = ([p, t, uu, r, len], back, k) => { for (let j = 0; j < m; j++) { const a = j / m * 2 * PI, R = p[3] * (shape ? shape(len, a) : 1) * k, x = cos(a), y = sin(a) * (flat || 1), q = [0, 1, 2].map(e => p[e] + (uu[e] * x + r[e] * y) * R + t[e] * back * p[3]), nn = [0, 1, 2].map(e => (uu[e] * x * (flat || 1) + r[e] * sin(a)) * k + t[e] * back), l = S(nn[0] ** 2 + nn[1] ** 2 + nn[2] ** 2) || 1; P.push(...q); N.push(nn[0] / l, nn[1] / l, nn[2] / l); A.push(typeof ao === 'function' ? ao(q[0], q[1], q[2], nn[0] / l, nn[1] / l, nn[2] / l) : ao); L.push(len); const w = paint(q[0], q[1], q[2], len, a); C.push(w[0], w[1], w[2], w[3] == null ? 255 : w[3]); } };
  for (let i = cap; i > 0; i--) put(ring[0], -sin(i / cap * PI / 2) * .8, max(.02, cos(i / cap * PI / 2))); ring.forEach(r => put(r, 0, 1)); for (let i = 1; i <= cap; i++) put(ring[n], sin(i / cap * PI / 2) * .8, max(.02, cos(i / cap * PI / 2)));
  const rows = P.length / 3 / m; for (let i = 0; i < rows - 1; i++) for (let j = 0; j < m; j++) { const a = i * m + j, b = i * m + (j + 1) % m; I.push(a, b, a + m, b, b + m, a + m); }
  // the smooth normals of a bumpy tube
  if (shape) { N.fill(0); for (let i = 0; i < I.length; i += 3) { const [a, b, d] = [I[i] * 3, I[i + 1] * 3, I[i + 2] * 3], ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[d] - P[a], vy = P[d + 1] - P[a + 1], vz = P[d + 2] - P[a + 2], x = uy * vz - uz * vy, y = uz * vx - ux * vz, z = ux * vy - uy * vx; for (const k of [a, b, d]) { N[k] += x; N[k + 1] += y; N[k + 2] += z; } } for (let i = 0; i < N.length; i += 3) { const l = S(N[i] ** 2 + N[i + 1] ** 2 + N[i + 2] ** 2) || 1; N[i] /= l; N[i + 1] /= l; N[i + 2] /= l; } }
  return { P: new Float32Array(P), N: new Float32Array(N), A: new Float32Array(A), C: new Uint8Array(C), L: new Float32Array(L), I };
};
const join = list => { const n = list.reduce((a, g) => a + g.P.length / 3, 0), o = { P: new Float32Array(n * 3), N: new Float32Array(n * 3), A: new Float32Array(n), C: new Uint8Array(n * 4), L: new Float32Array(n), I: [] }; let v = 0; for (const g of list) { o.P.set(g.P, v * 3); o.N.set(g.N, v * 3); o.A.set(g.A, v); o.C.set(g.C, v * 4); o.L.set(g.L, v); for (const i of g.I) o.I.push(i + v); v += g.P.length / 3; } return o; };
// a sheet of muscle over a height h(x, z), in rings out from the middle; edge(angle) is how far out it goes; it has an upper and a lower face
const dome = (h, rings, spokes, [cx, cz, a, b], edge, thick, paint) => { const P = [], N = [], A = [], C = [], I = [], e = .12;
  for (const s of [1, -1]) for (let i = 0; i <= rings; i++) for (let j = 0; j < spokes; j++) { const f = j / spokes * 2 * PI, r = max(.004, i / rings) * edge(f), x = cx + a * r * cos(f), z = cz + b * r * sin(f), y = h(x, z), u = -(h(x + e, z) - h(x - e, z)) / (2 * e), w = -(h(x, z + e) - h(x, z - e)) / (2 * e), l = S(u * u + 1 + w * w) * s; P.push(x + u / l * thick, y + thick / l, z + w / l * thick); N.push(u / l, 1 / l, w / l); A.push(s > 0 ? .95 : .6); C.push(...paint(x, y, z), 255); }
  const row = (rings + 1) * spokes; for (let i = 0; i < rings; i++) for (let j = 0; j < spokes; j++) { const p = i * spokes + j, q = i * spokes + (j + 1) % spokes; I.push(p, q, p + spokes, q, q + spokes, p + spokes, row + p, row + p + spokes, row + q, row + q, row + p + spokes, row + q + spokes); }
  for (let j = 0; j < spokes; j++) { const p = rings * spokes + j, q = rings * spokes + (j + 1) % spokes; I.push(p, q, row + p, q, row + q, row + p); }
  return { P: new Float32Array(P), N: new Float32Array(N), A: new Float32Array(A), C: new Uint8Array(C), L: new Float32Array(A.length), I }; };
const both = pts => [pts, pts.map(([x, ...r]) => [-x, ...r])];

// ---------- the body, in centimetres ----------
const HEAD = 2.6;   // the head sits this much lower than its own numbers say
const torso = (x, y, z) => { const X = abs(x); let d = un(ell(x, y, z, 0, 9, -.8, 16.6, 16.5, 10.4), ell(x, y, z, 0, -10, -.3, 13.6, 18, 9.6), 9); d = un(d, ell(x, y, z, 0, -24, -1, 14.4, 12, 10), 8);
  d = un(d, rod(X, y, z, 3, 17, -2.4, 6.4, 15, 17.4, -2, 5), 5); d = un(d, rod(x, y, z, 0, 18, -2.4, 6.8, 0, 30, -1.8, 5.3), 5); d = un(d, ell(X, y, z, 7.2, 12.6, 5.8, 7.6, 4.8, 2.7), 6); d = cut(d, ell(x, y, z, 0, -9.5, 10.2, .7, .9, 1.1), 1);
  d = un(d, rod(X, y, z, 7.4, -28, -.8, 7.9, 8.2, -50, -.6, 6.8), 4); d = un(d, cut(rod(X, y, z, 18.8, 16, -1.9, 5.3, 25.8, -7, -1.2, 4.1), y + 6.4, 1.6), 2.4); return cut(d, y + 41, 1.6); };
const face = (x, y, z) => { y += HEAD; const X = abs(x); let d = un(ell(x, y, z, 0, 45.6, -1.6, 7.7, 9.3, 9.5), ell(x, y, z, 0, 39, 1.8, 6, 6.8, 6.6), 5); d = un(d, rod(x, y, z, 0, 25, -2.2, 5.2, 0, 36, -1.6, 5), 3.4);
  d = un(d, ell(X, y, z, 3.8, 41, 5.2, 2.6, 2.4, 2.4), 2.6); d = cut(d, ell(X, y, z, 3, 44, 9.2, 2, 1.2, 1.7), 1.8); d = un(d, ell(X, y, z, 3, 43.9, 6, 1.7, 1.25, 1.7), .8); d = un(d, ell(X, y, z, 3.1, 46.1, 6.9, 2.4, .6, .9), 2.4);
  d = un(d, rod(x, y, z, 0, 45.6, 7.5, .75, 0, 41.7, 9.2, 1.05), 1.4); d = un(d, ell(X, y, z, 1, 41.3, 8.4, .85, .75, .9), .8); d = un(d, ell(x, y, z, 0, 38.5, 7.8, 2.3, .72, 1), .8); d = un(d, ell(x, y, z, 0, 37.2, 7.5, 2, .8, 1.1), .7); d = cut(d, ell(x, y, z, 0, 37.86, 9.5, 2.2, .08, .9), .34);
  return un(d, cut(ell(X, y, z, 8, 43, -1.4, .9, 3, 1.9), ell(X, y, z, 8.9, 43.2, -1, .6, 1.9, 1.1), .5), .8); };
const skinAt = (x, y, z) => { const d = torso(x, y, z); return y > 16 ? un(d, face(x, y, z), 2.5) : d; };
// a point pushed inwards until it lies this deep under the skin (bones and what is behind them)
const tuck = ([x, y, z, r], deep) => { for (let k = 0; k < 9; k++) { const d = torso(x, y, z) + deep; if (d <= .02) break; const e = .4, a = torso(x + e, y, z) - torso(x - e, y, z), b = torso(x, y + e, z) - torso(x, y - e, z), c = torso(x, y, z + e) - torso(x, y, z - e), l = S(a * a + b * b + c * c) || 1; x -= a / l * d; y -= b / l * d * .3; z -= c / l * d; } return [x, y, z, r]; };

const lungs = (x, y, z) => { const X = abs(x), left = x > 0; const f = 1 + (y - 8) * .021; let d = ell(6.6 + (X - 6.6) * f, y, -1.8 + (z + 1.8) * f, 6.8, 9, -1.8, 5.1, 12.4, 7); d = cut(d, ell(x, y, z, .6, 6, .6, 3.2, 15, 6.6), 1.6); d = cut(d, ell(X, y, z, 6, -10.4, -1.4, 11.4, 11.4, 11), 1.2); if (left) d = cut(d, ell(x, y, z, 3.4, 3.4, 3.6, 5.6, 6.2, 5), 1.4);
  const g = a => .34 * exp(-a * a * 9); d += g((y - 7.5) * .78 - (z + 2) * -.62 + 1) + (left ? 0 : g(z > 0 ? y - 9.4 + X * .04 : 9)); return d; };
const heart = (x, y, z) => { z += 2.2; let d = un(rod(x, y, z, .9, 5.9, 3.4, 4, 5, .5, 5.4, 2.2), ell(x, y, z, 2.6, 2.8, 4.6, 4.3, 4, 3.5), 2); d = un(d, ell(x, y, z, -.6, 3.9, 4.8, 3.8, 3.9, 3.1), 1.8); d = un(d, ell(x, y, z, -3.1, 6.9, 2.9, 2.3, 3.1, 2.5), .9); d = un(d, ell(x, y, z, 3.9, 8.7, 2.9, 1.9, 1.3, 1.6), .7); return d + .16 * exp(-((x * .62 + y * .5 - 3.4 - (z - 5) * .1) ** 2) * 3) * step(1, 4, z); };
const liver = (x, y, z) => { let d = un(ell(x, y, z, -4.7, -5, -.4, 6.6, 5.4, 6.2), ell(x, y, z, 3.2, -3.6, 1.8, 6, 3, 3.8), 3); d = cut(d, ell(x, y, z, -1.2, -14.5, -2, 10, 7.6, 7), 1.6); return d + .1 * exp(-((x - .2) ** 2) * 9) * step(0, 3, z); };
const fundus = (x, y, z) => rod(x, y, z, 5.4, -1.7, -1.6, 2.7, 7.6, -4.6, .6, 3.1);
const stomach = (x, y, z) => { let d = un(fundus(x, y, z), rod(x, y, z, 7.6, -4.6, .6, 3.1, 4.6, -9, 3, 2.7), 1.6); d = un(d, rod(x, y, z, 4.6, -9, 3, 2.6, -1.4, -9.2, 3, 1.5), 1.8); d = un(d, rod(x, y, z, 1.8, 1.8, -3, .85, 4.2, -.8, -1.6, 1.3), 1.4); return d - .06 * sin((y + x * .4) * 1.5) * step(-8, 0, y); };
const spleen = (x, y, z) => ell(x, y, z, 9.2, -4.2, -4.4, 1.8, 4, 2.8) + .1 * sin(y * 1.6);
const pancreas = (x, y, z) => un(rod(x, y, z, -2.2, -10.4, -.6, 1.7, 2, -8.6, -2, 1.3), rod(x, y, z, 2, -8.6, -2, 1.3, 9, -5.4, -4, .9), 1) + .16 * (vn(x * 1.6, y * 1.6, z * 1.6) - .5);
const kidney = (x, y, z) => { const X = abs(x), s = x < 0 ? -.9 : 0; const d = ell(X - (y - s + 9.4) * -.16, y, z, 6.7, -9.4 + s, -5.4, 2.7, 5, 2); return cut(d, ell(X, y, z, 3.9, -9.4 + s, -4.6, 1.5, 1.6, 1.9), .9); };
const bladder = (x, y, z) => un(ell(x, y, z, 0, -28.6, 3, 3.9, 2.7, 3), ell(x, y, z, 0, -26.6, 4.2, 1.6, 1.5, 1.6), 1.4);
const stem = (x, y, z) => rod(x, y, z, 0, 42, -3.4, 1.7, 0, 35, -4, .95), small = (x, y, z) => ell(abs(x), y, z, 1.9, 41, -6.4, 3.1, 2.2, 2.9);   // the brain stem and the cerebellum
const brain = (x, y, z) => { y += HEAD; const X = abs(x); let d = un(ell(X, y, z, 2.3, 46.3, -1.6, 3.7, 5.2, 7), ell(X, y, z, 3.4, 43.7, .4, 2.5, 2.4, 3.9), 1); d = max(d, .14 - X * (y > 42 ? 1 : .3)); d = max(d, 41.7 - y);
  return min(d, small(x, y, z), stem(x, y, z)); };
const skull = (x, y, z) => { y += HEAD; const X = abs(x); let d = un(ell(x, y, z, 0, 45.6, -1.6, 7, 8.6, 8.8), ell(x, y, z, 0, 40, 2.4, 4.7, 5, 5.2), 3); d = un(d, rod(X, y, z, 5, 41, -.6, .9, 1.4, 35.6, 4.8, 1), 1); d = cut(d, ell(x, y, z, 0, 45.8, -1.6, 6.2, 7.8, 8), .3); d = cut(d, ell(x, y, z, 0, 36.6, .6, 3.6, 5, 4.4), .6); d = cut(d, ell(X, y, z, 3, 43.8, 7, 1.9, 1.7, 3), .5); d = cut(d, ell(X, y, z, .55, 40.9, 8, .7, 1.5, 2), .4); d = cut(d, ell(X, y, z, 6.4, 39, 3.4, 1.4, 2.4, 2.4), .8); return d; };
const pelvis = (x, y, z) => { const X = abs(x); let d = ell(X, y, z, 7.6, -20.6, -3.6, 4.7, 6.2, 5.2); d = cut(d, ell(X, y, z, 6.2, -19.4, -.8, 4.9, 7.4, 5), .5); d = un(d, rod(X, y, z, 8.2, -26, -1.6, 1.8, 1, -29.4, 3.4, 1.1), 1.4); d = un(d, rod(X, y, z, 8.2, -26, -2, 1.8, 5.2, -33, -3.4, 1.5), 1.2); d = un(d, rod(X, y, z, 5.2, -33, -3.4, 1.4, 1, -30, 3, .9), 1); d = cut(d, ell(X, y, z, 5.2, -29.8, .4, 1.9, 1.9, 4), .5); return un(d, un(ell(x, y, z, 0, -22.6, -7, 3.4, 4.4, 1.5), rod(x, y, z, 0, -26, -8, 1.5, 0, -31, -7, .6), 1), .8); };
const back = y => y > 24 ? mix(-3.4, -4.6, step(40, 24, y)) : y > -6 ? -4.6 - 2.6 * sin(PI * clamp((24 - y) / 30, 0, 1)) : -4.6 - 1.4 * step(-6, -13, y) * -1 - 2.6 * step(-13, -24, y);   // where the spine is

const RIB = Array.from({ length: 12 }, (_, i) => { const w = [6.4, 9, 10.8, 11.8, 12.4, 12.8, 12.9, 12.7, 12.2, 11.6, 10.8, 9.6][i], dep = [5, 6.4, 7.6, 8.2, 8.7, 8.9, 8.9, 8.7, 8.3, 7.8, 7.4, 6.9][i], y = 19 - i * 2.6, drop = [3.2, 4.8, 6, 7, 7.8, 8.4, 8.8, 8.8, 8.4, 7.6, 4.6, 3][i], end = i < 7 ? 2.42 : i < 10 ? 2.42 - (i - 6) * .16 : 1.45 - (i - 10) * .25;
  const at = (f, r) => tuck([w * sin(f) ** .8, y - drop * (1 - cos(f)) / 2 * 1.02 + (i ? .5 : 0) * sin(f), -.9 - dep * cos(f), r], 2.75), e = at(end, .56), q = i < 7 ? [1.7, 16.4 - i * 2.2, 9] : [4 + (i - 7) * 1.7, .2 - (i - 7) * 2.1, 9], z = tuck([...q, .54], 2.8);
  return { bone: Array.from({ length: 12 }, (_, k) => at(.24 + (end - .24) * k / 11, .62)), tip: i < 10 ? [e, tuck([mix(e[0], z[0], .5), min(e[1], z[1]) + (i < 4 ? .2 : -.1 * (i - 3)) + abs(e[1] - z[1]) * .3, mix(e[2], z[2], .5) + 1.4, .56], 2.8), z] : null }; });
const GUT = (() => { const p = [[-1.6, -9.6, 1.6], [-4.2, -11, -.4], [-3.6, -13.4, -1.6], [2, -12.6, -1.6]]; let k = 0; const wob = (a, b) => (vn(a * 1.7 + 3, b * 2.3, 5) - .5) * 2;
  [[-13.6, 3.4, 6], [-15.2, 2, 5], [-16.8, 4, 7], [-18.6, 1.8, 5], [-20, 3.8, 6], [-21.8, 2, 5], [-23.4, 3.4, 6]].forEach(([y, z, n], r) => { const s = r % 2 ? -1 : 1; for (let i = 0; i < n; i++, k++) p.push([s * mix(-5.9, 5.9, i / (n - 1)) * (1 - .12 * (r > 4)) + wob(k, 1) * .8, y + (k % 2 ? 1.2 : -.9) + wob(k, 2) * .9, z + (k % 2 ? .7 : -1) + wob(k, 3) * .8]); }); p.push([-7, -23.6, 1]); return p; })();
const COLON = [[-8.2, -25.2, 1.6], [-9, -21.6, 1.4], [-9.2, -15.6, .8], [-9, -11.4, .4], [-7.2, -10.2, 2.4], [-3.2, -12, 4.3], [2.2, -12.4, 4.4], [6.8, -9.8, 2.2], [9, -7.6, -1], [9.3, -13, -.8], [9, -20, .4], [7, -24.6, 1.4], [3, -25.6, .2], [.6, -25.4, -2.8], [0, -30, -4]];
const FOOD = [[0, 37.8, 7.4], [0, 35, 2], [0, 28, -1.6], [0, 14, -3.6], [1.2, 3.6, -3.4], [5, -1.2, -1.4], [7.6, -4.6, .8], [4.6, -9, 3], [-1.4, -9.2, 3], ...GUT.slice(1), ...COLON.slice(0)];
const AORTA = [[.6, 7.6, .8, 1.4], [.1, 11.6, .8, 1.4], [1, 14.4, -.4, 1.35], [2.4, 14, -2.8, 1.25], [2.2, 9.6, -4.6, 1.1], [1.1, 0, -5.4, 1], [.9, -10, -4.4, .9], [.8, -17, -3.6, .85]];
const CAVA = [[-2.6, 15.4, .2, 1], [-3, 10, .4, 1.1], [-3, 5.4, 0, 1.15], [-2.4, 0, -2, 1.1], [-1.4, -8, -4, 1.05], [-1.3, -17.2, -3.8, 1]];
const ART = [...both([[2, 13.6, -1, .6], [5, 17.4, -.6, .55], [12, 18, -1, .5], [18, 14, -1.4, .45], [22, -4, -1.2, .4]]), [[1, 14.4, .4, .5], [2.3, 22, .6, .5], [3, 32, .8, .45], [3.6, 40, 1, .3]], [[.2, 14.2, 1.2, .6], [-1.8, 18, 1, .5], [-2.6, 26, .8, .5], [-3.4, 40, 1, .3]], ...both([[.8, -16.8, -3.6, .7], [4, -22, -1.6, .6], [8, -29.6, 2.4, .55], [9, -40, 1, .45]]), ...both([[.9, -7.6, -4.6, .4], [3, -8.2, -5, .42], [5, -9.4, -5, .4]])];
const VEN = [...both([[2.2, 15.2, 1.6, .7], [6, 16.6, .4, .6], [12.6, 16.8, -.2, .5], [18.8, 12.6, -.6, .45], [22.6, -4, -.2, .4]]), ...both([[2.4, 15.2, 1.6, .65], [3.6, 22, 1.4, .6], [4.4, 34, 1.2, .45]]), ...both([[1.2, -16.8, -3.8, .75], [3.6, -22.4, -2.4, .65], [7, -29.8, 1.8, .6], [8, -40, .6, .5]]), ...both([[1.3, -8.4, -4, .5], [3.2, -8.8, -4.3, .52], [5, -9.8, -4.4, .5]])];
const NERVE = [[[0, 38, -4, .9], ...[34, 28, 22, 14, 6, -2, -10].map(y => [0, y, back(y) - 1.5, .5])], ...both([[.6, 24, -5.4, .32], [5, 20.6, -3.4, .34], [13, 18, -2, .32], [19.6, 9, -2, .28], [22.4, -4.6, -1.8, .22]]), ...both([[.5, -11, -7.4, .4], [3, -19, -7.4, .42], [7, -27, -6.4, .42], [8.6, -40, -4, .36]]), ...[16, 11, 6, 1, -4].flatMap(y => both([[.5, y, back(y) - 1.2, .2], [7, y - .6, -7.4, .18], [12, y - 3.4, -1.6, .15]]))];

// ---------- paint: skin, muscle, organs (red, green, blue) ----------
const tint = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const onto = (f, pts, r) => curve(pts, 26).map(([x, y, z], i, all) => { for (let k = 0; k < 5; k++) { const e = .15, d = f(x, y, z), a = f(x + e, y, z) - f(x - e, y, z), b = f(x, y + e, z) - f(x, y - e, z), c = f(x, y, z + e) - f(x, y, z - e), l = S(a * a + b * b + c * c) || 1; x -= a / l * d; y -= b / l * d; z -= c / l * d; } return [x, y, z, r * (1 - .7 * i / all.length)]; });   // a vessel lying on an organ
const red = () => [186, 34, 30], blue = () => [58, 74, 142], fat = [214, 178, 118];
const inChest = (x, y, z) => min(heart(x, y, z), lungs(x, y, z)), inBelly = (x, y, z) => min(liver(x, y, z), stomach(x, y, z));
const hair = (x, y, z) => step(-.4, .6, (y - 47.6) * .55 - (z - 2.6) * .52 + (abs(x) > 6 ? .6 : 0) + (vn(x * 3, y * 3, z * 3) - .5) * .4);

// name: [the organ it belongs to, surface (see the shader), roughness, how to make it]
const PARTS = {
  skin: ['skin', 2, .55, () => net(skinAt, [-31.4, -42, -14], [31.4, 27, 13], .95, (x, y, z) => tint([108, 78, 63], [70, 48, 40], exp(-(x * x + (y + 9.6) ** 2) * 2) * .5 * (z > 0)))],
  head: ['skin', 2, .5, () => net(skinAt, [-10, 25.4, -13], [10, 53.6, 12.4], .5, (x, y, z) => { y += HEAD; const h = hair(x, y, z), lip = exp(-(x * x * .16 + (y - 37.8) ** 2 * 1.5)) * (z > 6.6); return [...tint(tint([108, 78, 63], [104, 62, 57], lip), [19, 17, 17], h), 255 - 120 * h]; })],
  fat: ['skin', 5, .4, () => net((x, y, z) => torso(x, y, z) + .55 + .1 * vn(x * 1.5, y * 1.5, z * 1.5), [-17, -30, -1], [17, 21.8, 13], .8, () => [232, 190, 104])],
  flesh: ['muscle', 1, .42, () => net((x, y, z) => { const X = abs(x), a = X < 5.8 && y < 3.4 && z > 0; return torso(x, y, z) + 1.35 + (a ? .5 * exp(-X * X * 7) + .4 * exp(-((X - 5.6) ** 2) * 3) + .34 * (exp(-((y + .6) ** 2) * 5) + exp(-((y + 6) ** 2) * 5) + exp(-((y + 11.6) ** 2) * 5)) : 0) + (y > 3 && z > 0 ? .5 * exp(-((y - 4.8 - X * .06) ** 2) * 1.2) * step(1, 5, X) : 0); }, [-18, -31, -13], [18, 23, 12.5], .72, () => [112, 42, 38])],
  ribs: ['bone', 3, .5, () => join([...RIB.flatMap((r, i) => [1, -1].flatMap(s => { const f = p => [p[0] * s, p[1], p[2], p[3]], o = { flat: .55, ao: (x, y, z) => mix(.55, 1, step(-10, 2, z)) }; return [tube(r.bone.map(f), 26, 8, () => [226, 208, 172], o), ...(r.tip ? [tube(r.tip.map(f), 10, 8, () => [196, 206, 206], o)] : [])]; })),
    // the breastbone in two halves, so that it can be cut and opened
    ...[1, -1].map(d => { const g = tube([[0, 17.8, 9, 1.9], [0, 15.6, 9, 2.1], [0, 13.6, 9, 1.35], [0, 8, 9, 1.6], [0, 3.4, 9, 1.4], [0, .4, 9, .7]].map(p => tuck(p, 2.7)), 24, 14, () => [228, 210, 176], { flat: .34, up: [1, 0, 0] }); for (let i = 0; i < g.P.length; i += 3) if (g.P[i] * d < .03) { g.P[i] = .03 * d; g.N[i] = -d; g.N[i + 1] = g.N[i + 2] = 0; } return g; })])],
  collar: ['bone', 3, .5, () => join(both([[1.6, 18.8, 8, .8], [6, 19.4, 7, .62], [11, 19.6, 4, .62], [15.4, 19.6, 0, .85]].map(p => tuck(p, 1.9))).map(p => tube(p, 18, 9, () => [228, 210, 176])))],
  spine: ['bone', 3, .55, () => { const v = []; const line = []; for (let i = 0; i <= 56; i++) { const y = 37 - i * 1.06; line.push([0, y, back(y), mix(1.15, 2.2, step(36, -8, y))]); } v.push(tube(line, 168, 14, (x, y, z, s) => (s % 2.5) < .55 ? [170, 184, 190] : [222, 204, 168], { shape: s => { const u = (s % 2.5) / 2.5; return u < .22 ? 1.02 : 1 - .16 * sin((u - .22) / .78 * PI); }, ao: .8 })); for (let y = 35.4; y > -21; y -= 2.5) { const b = back(y), k = mix(.7, 1.2, step(36, -8, y)); v.push(tube([[0, y, b - 1.4 * k, .5 * k], [0, y - 1.1, b - 3.6 * k, .38 * k]], 4, 6, () => [218, 200, 164], { ao: .7 })); both([[.8 * k, y, b - 1 * k, .5 * k], [2.9 * k, y - .1, b - 1.6 * k, .36 * k]]).forEach(p => v.push(tube(p, 4, 6, () => [218, 200, 164], { ao: .7 }))); } return join(v); }],
  pelvis: ['bone', 3, .55, () => net(pelvis, [-13.2, -35.6, -10.4], [13.2, -13, 5.6], .55, () => [222, 204, 168])],
  skull: ['skull', 3, .5, () => net(skull, [-8, 30.4, -11.4], [8, 52.6, 9.6], .5, (x, y, z) => tint([228, 212, 180], [120, 96, 70], z > 5 && abs(y + HEAD - 37.6) < .16 && abs(x) < 3 ? .8 : 0))],
  brain: ['brain', 6, .3, () => net(brain, [-7.4, 31.4, -10.4], [7.4, 50, 7], .42, (x, y, z) => { const a = stem(x, y + HEAD, z), b = small(x, y + HEAD, z); return a < .2 && a < b ? [226, 200, 160, 0] : b < .2 ? [206, 150, 132, 128] : [224, 168, 154, 255]; })],
  windpipe: ['lungs', 0, .35, () => { const col = (x, y, z, s) => s % 1.15 < .7 ? [224, 206, 192] : [184, 120, 112], sh = s => s % 1.15 < .7 ? 1.05 : .92; return join([tube([[0, 32.4, 1.6, 1.3], [0, 27, .6, 1.2], [0, 17, -.6, 1.1], [0, 12.4, -1.4, 1.1]], 70, 12, col, { shape: sh }), tube([[0, 12.8, -1.4, .95], [-3, 10, -1.6, .8], [-6, 8, -1.8, .6]], 24, 10, col, { shape: sh }), tube([[0, 12.8, -1.4, .95], [3.2, 9.8, -1.8, .75], [6, 7.6, -2, .55]], 24, 10, col, { shape: sh })]); }],
  lungs: ['lungs', 4, .34, () => net(lungs, [-12.8, -4, -9.8], [12.8, 22.2, 6.4], .52, (x, y, z) => { const n = vn(x * .5, y * .5, z * .5); return tint([204, 142, 138], [172, 108, 110], n); }, inChest)],
  heart: ['heart', 0, .2, () => net(heart, [-6.6, -3.4, -3.8], [8.6, 11, 7.2], .34, (x, y, z) => { const q = x * .62 + y * .5 - 3.4 - (z - 2.8) * .1, g = exp(-q * q * 2.2) * step(0, 2.4, z) * .8 + step(7.4, 9, y) * .3; return tint(x < -1.6 && y > 4.6 ? [92, 34, 38] : [104, 28, 30], fat, clamp(g * (.25 + 1.1 * vn(x * 1.6, y * 1.6, z * 1.6)), 0, .75)); }, inChest)],
  coronary: ['heart', 7, .22, () => join([[[1.6, 8.4, 5.6], [2.6, 5.4, 7.6], [4.4, 1.6, 8.6], [5.8, -1.4, 7.4]], [[2.6, 5.6, 7.8], [4.6, 4.8, 7], [6.2, 2.6, 6]], [[2.9, 4.6, 8], [1.4, 2.6, 8.6], [1.2, 0, 8]], [[-.6, 8, 5], [-2.6, 5.4, 6.6], [-3.2, 2.6, 6], [-1.4, -.2, 6.4]], [[3.6, 3, 8.4], [5.6, 2, 7.4], [6.6, .6, 6]]].map((p, i) => tube(onto(heart, p, i % 3 ? .2 : .27), 26, 7, i === 1 ? blue : red)))],
  roots: ['heart', 7, .25, () => join([tube(AORTA.slice(0, 5), 34, 14, () => [196, 60, 50]), tube([[1.6, 7.4, 3, 1.3], [2.2, 10.2, 2.4, 1.3], [3, 11.4, .2, 1.1], [5.2, 10.4, -1.8, .8]], 22, 12, () => [84, 92, 150]), tube([[2.6, 11, .8, .9], [-1.6, 10.8, -1, .8], [-5, 9.6, -1.8, .7]], 16, 10, () => [84, 92, 150]), tube(CAVA.slice(0, 3), 20, 12, blue), ...ART.slice(2, 4).map(p => tube(p.slice(0, 2), 8, 8, () => [196, 60, 50]))])],
  vessels: ['vessels', 7, .28, () => join([tube(AORTA.slice(4), 40, 12, red), ...ART.map(p => tube(p, 34, 8, red))])],
  veins: ['vessels', 7, .28, () => join([tube(CAVA.slice(2), 40, 12, blue), ...VEN.map(p => tube(p, 34, 8, blue))])],
  diaphragm: ['diaphragm', 1.25, .42, () => { const top = (x, z) => { let y = 3; for (let k = 0; k < 24 && y > -9; k++) { const d = min(liver(x, y, z), fundus(x, y, z), spleen(x, y, z)) - .22; if (d < .03) return y; y -= max(.05, d * .8); } return -20; };
    return dome((x, z) => { const X = abs(x), r = S((x / 11.8) ** 2 + ((z + 1.4) / 7.6) ** 2), base = -10.6 + 11.4 * S(max(0, 1 - ((X - 6) / 11.4) ** 2 - ((z + 1.4) / 11) ** 2)) - 1.2 * exp(-((x - 2.4) ** 2 + (z - 2) ** 2) / 12) - 7.4 * r ** 6; return max(base, top(x, z)); }, 26, 72, [0, -1.4, 11.8, 7.6], f => min(1, 5 / (7.6 * max(.001, sin(f)))), .16, (x, y, z) => tint([206, 168, 146], [128, 40, 36], step(4.4, 7, S(x * x + (z + 1) ** 2 * 2.2)))); }],
  liver: ['liver', 0, .16, () => net(liver, [-12.2, -11.4, -7.6], [10.2, 2, 6.8], .46, (x, y, z) => tint(tint([92, 36, 29], [70, 24, 22], vn(x * .5, y * .5, z * .5)), [206, 160, 128], exp(-((x - .2) ** 2) * 5) * step(1, 3, z) * .3), inBelly)],
  gall: ['liver', 0, .16, () => tube([[-3.4, -7, .8, .5], [-3.9, -8.2, 2.6, 1.2], [-4.4, -9.6, 4.2, 1.35]], 16, 12, () => [66, 88, 46])],
  stomach: ['stomach', 8, .2, () => net(stomach, [-3.6, -12.4, -5.2], [11.4, 5.6, 6.6], .42, (x, y, z) => tint([198, 122, 108], [172, 92, 86], vn(x * .7, y * .7, z * .7)), inBelly)],
  gullet: ['stomach', 8, .3, () => tube([[0, 32, -.4, .75], [0, 22, -2.4, .8], [0, 12, -3.6, .8], [1, 3.6, -3.4, .85], [2.8, .8, -2.4, .95]], 60, 10, () => [198, 122, 110])],
  spleen: ['spleen', 0, .2, () => net(spleen, [6.8, -9, -8], [11.6, .6, -.8], .4, () => [96, 34, 52])],
  pancreas: ['pancreas', 5, .3, () => net(pancreas, [-4.6, -12.8, -5.6], [10.6, -3.8, 1.6], .36, () => [222, 172, 118])],
  kidneyR: ['kidney', 0, .2, () => net(kidney, [-10.6, -16.6, -8.2], [-3, -3.6, -2.6], .38, () => [92, 38, 34])],
  kidneyL: ['kidney', 0, .2, () => net(kidney, [3, -16, -8.2], [10.6, -3.6, -2.6], .38, () => [92, 38, 34])],
  kidneycut: ['kidney', 9, .3, () => net((x, y, z) => max(kidney(x, y, z), z + 5), [3, -16, -8.2], [10.6, -3.6, -4.2], .26, () => [92, 38, 34])],
  adrenal: ['kidney', 5, .35, () => join([[[4.5, -5.7, -5.2, .42], [5.5, -4.3, -5.4, .7], [6.9, -4.8, -5.4, .42]], [[-4.6, -6.5, -5.2, .42], [-5.6, -5.1, -5.4, .7], [-6.9, -5.7, -5.4, .42]]].map(p => tube(p, 14, 9, () => [204, 150, 84], { flat: .6 })))],
  ureter: ['kidney', 0, .3, () => join(both([[4.6, -10, -4.6, .5], [3.6, -13, -4, .32], [3.8, -20, -3.4, .28], [3.6, -26, -1.4, .28], [1.6, -29, 1.6, .28]]).map(p => tube(p, 34, 7, () => [224, 186, 120])))],
  bladder: ['bladder', 0, .22, () => net(bladder, [-4.8, -32, -.6], [4.8, -24.6, 6.8], .4, () => [192, 136, 116])],
  gut: ['intestine', 8, .2, () => tube(GUT.map(p => [...p, 1.22]), 420, 11, (x, y, z, s) => tint([226, 160, 142], [204, 128, 114], .5 + .5 * sin(s * 1.9)), { shape: s => 1 + .045 * sin(s * 3.8), ao: (x, y, z, a, b, c) => clamp(.52 + .5 * c + (z - 3) * .06, .28, 1) })],
  colon: ['intestine', 8, .22, () => tube(COLON.map((p, i) => [...p, i < 2 ? 2.3 : i > 10 ? 1.5 : 1.95]), 220, 14, (x, y, z, s, a) => tint([192, 130, 112], [216, 176, 138], exp(-(sin(a * 1.5) ** 2) * 60) * .8), { shape: (s, a) => 1 - .2 * exp(-(sin(s * 1.18) ** 2) * 9) + .03 * sin(a * 3), ao: (x, y, z, a, b, c) => clamp(.62 + .4 * c, .35, 1) })],
  nerves: ['nerves', 7, .4, () => join(NERVE.map((p, i) => tube(p, i ? 30 : 60, i ? 6 : 9, () => [236, 208, 112])))]
};
const HOME = { heart: [1.6, 5.2, 2.2], lungs: [0, 9.4, -1.6], liver: [-2.6, -4.6, .8], stomach: [5, -4.4, .8], intestine: [0, -17.4, 2.4], kidney: [0, -9.8, -5.2], bladder: [0, -28.4, 3], brain: [0, 43.4, -1.6], spleen: [9.2, -4.2, -4.4], pancreas: [3, -8.2, -2], diaphragm: [0, -2.4, 0], bone: [0, 6, 0], skull: [0, 41.4, 0], vessels: [0, 0, -2], nerves: [0, 4, -6], skin: [0, 5, 0], muscle: [0, -4, 0] };
const REACH = { heart: 9.4, lungs: 17.6, liver: 13.6, stomach: 12, intestine: 12.6, kidney: 9.6, bladder: 6.2, brain: 10.6, spleen: 6.6, pancreas: 8.6, diaphragm: 14, skull: 13, bone: 30, skin: 50, muscle: 30, vessels: 46, nerves: 46 };

const SOLID = { heart, lungs, liver, stomach, brain, kidney, bladder, spleen, pancreas, skull, skin: skinAt };
// how far along FOOD each stage begins: mouth, food pipe, stomach, small intestine, large intestine
const STAGE = [0, 1, 4.6, 8, 8 + GUT.length].map(i => i / (FOOD.length - 1));

// ---------- the shaders ----------
const VERT = `attribute vec3 p;attribute vec4 n;attribute vec4 c;attribute float s;
uniform mat4 uM;uniform mat4 uL;uniform vec3 uOff,uPiv,uSize,uFood;uniform float uDoor,uGulp;varying vec3 vP,vN,vW;varying vec4 vC,vS;varying float vA,vL;
void main(){vec3 q=p,m=n.xyz*2.-1.;
if(uDoor>0.&&q.z>-1.){float g=sign(q.x+.0001),k=uDoor*1.75*smoothstep(-1.,2.5,q.z),C=cos(k),D=sin(k);vec2 h=vec2(13.4*g,-1.),d=vec2(q.x,q.z)-h;d.x*=g;d=vec2(d.x*C+d.y*D,-d.x*D+d.y*C);d.x*=g;q.x=h.x+d.x;q.z=h.y+d.y;vec2 e=vec2(m.x*g,m.z);e=vec2(e.x*C+e.y*D,-e.x*D+e.y*C);m.x=e.x*g;m.z=e.y;}
q=uPiv+(q-uPiv)*uSize;vec3 f=q-uFood;q+=m*uGulp*exp(-dot(f,f)*.16);q+=uOff;
vP=p;vW=q;vN=m;vC=c;vA=n.w;vL=s;vS=uL*vec4(q,1.);gl_Position=uM*vec4(q,1.);}`;
// where the cut has opened: x half-width of the opening at height y (uCut: lowest point of the blade, how far the edges are pulled back, full half-width, 1 = in use)
const OPEN = `uniform vec4 uCut;uniform float uCap;varying vec3 vP;
float open(float y){float t=20.,b=uCut.x,k=clamp((t-y)*(y-b)/max(1.,(t-b)*(t-b))*4.,0.,1.),lens=.62*sqrt(k),v=(y+4.)/23.2,full=v*v<1.?uCut.z*pow(1.-v*v*v*v,.4):0.;return mix(lens,full,uCut.y);}
bool gone(){if(uCap>0.&&vP.y>mix(60.,43.6+vP.z*.06,uCap))return true;return uCut.w>0.&&vP.z>0.&&vP.y<20.2&&abs(vP.x)<open(vP.y);}`;
const FRAG = `precision highp float;varying vec3 vN,vW;varying vec4 vC,vS;varying float vA,vL;
uniform vec3 uEye,uFood,uKey;uniform float uMat,uRough,uFlow,uGhost,uHot,uDim,uShade,uGlowR,uDeep,uSoft;uniform sampler2D uMap;uniform vec3 uTint;
${OPEN}
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float vn(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
float far(vec4 c){return dot(c,vec4(1.,1./255.,1./65025.,1./16581375.));}
float lit(){vec3 q=vS.xyz/vS.w*.5+.5;if(q.x<.01||q.x>.99||q.y<.01||q.y>.99)return 1.;float s=0.;for(int i=0;i<2;i++)for(int j=0;j<2;j++){vec2 o=(vec2(float(i),float(j))-.5)*.0021;s+=step(q.z-.0045,far(texture2D(uMap,q.xy+o)));}return s*.25;}
float cells(vec3 x){vec3 i=floor(x-.5);float a=9.,b=9.;for(int k=0;k<8;k++){float n=float(k);vec3 g=i+vec3(mod(n,2.),mod(floor(n*.5),2.),floor(n*.25)),d=x-g-.5-.62*(vec3(h3(g),h3(g+7.3),h3(g+13.1))-.5);float l=dot(d,d);if(l<a){b=a;a=l;}else if(l<b)b=l;}return sqrt(b)-sqrt(a);}
float fold(vec3 p){if(vC.a<.25)return 1.;if(vC.a<.75)return abs(sin(p.y*7.+p.z*1.4+.25*sin(p.x*2.)));p+=.75*sin(p.yzx*.85+vec3(1.,3.,5.))+.42*sin(p.zxy*1.9+vec3(2.,0.,4.));p*=2.05;return abs(dot(sin(p),cos(p.yzx)));}
vec3 warp(vec3 q){return q+.55*sin(q.yzx*1.7+vec3(0.,2.,4.))+.3*sin(q.zxy*3.1+1.);}
float hgt(vec3 q){if(uMat<.5||uMat>7.5)return vn(q*1.6)*.32+vn(q*5.)*.05;if(uMat<1.5)return 0.;if(uMat<2.5)return vn(q*7.)*.03+vn(q*2.)*.05;if(uMat<3.5)return vn(q*3.)*.3+vn(q*9.)*.14;if(uMat<4.5)return vn(q*1.3)*.16+vn(q*4.)*.05;if(uMat<5.5)return vn(q*2.7)*.9;if(uMat<6.5)return sqrt(min(1.,fold(q)*1.25))*(vC.a<.75?.16:.95)+vn(q*5.)*.04;return vn(q*2.)*.05;}
vec3 bend(vec3 N,vec3 q){vec2 e=vec2(uMat>5.5&&uMat<6.5?.045:.07,0.);float h=hgt(q);vec3 g=(vec3(hgt(q+e.xyy),hgt(q+e.yxy),hgt(q+e.yyx))-h)/e.x;return normalize(N-(g-N*dot(g,N))*.42);}
float ribs(vec2 a){return vn(vec3(a,1.))*.7+vn(vec3(a.x*2.7,a.y*1.7,5.))*.4;}
void main(){if(gone())discard;bool front=gl_FrontFacing;vec3 N=normalize(vN),V=normalize(uEye-vW);if(!front)N=-N;vec3 c=pow(vC.rgb,vec3(2.2));float h=0.,gloss=uRough,ao=mix(vA,.46+.54*vA,uSoft),x=abs(vP.x),spec=1.;bool grain=false;
if(uGhost>0.){float e=1.-abs(dot(N,V));gl_FragColor=vec4(mix(uTint,vC.rgb,uMat==2.?0.:.55),(.05+.75*pow(e,2.6))*uGhost);if(uGlowR>0.){vec3 d=vW-uFood;float g=exp(-dot(d,d)/uGlowR);gl_FragColor=mix(gl_FragColor,vec4(1.,.76,.25,1.),g*.9);}return;}
if(uMat<.5||uMat>7.5){h=vn(vP*1.4)*.6+vn(vP*5.)*.3;c*=.8+.36*h;float v=abs(vn(warp(vP)*.7+3.)-.5);c=mix(c,vec3(.34,.03,.03),(1.-smoothstep(.0,.022,v))*(uMat>7.5?.45:.16));}
else if(uMat<1.5){float y=vP.y,f,t=0.;if(uMat>1.1){f=atan(vP.z+1.4,vP.x)*22.;t=1.-smoothstep(4.2,6.6,length((vP.xz+vec2(0.,1.))*vec2(1.,1.48)));}else if(vP.z<0.||!front){f=vP.y*3.+x*2.;}else if(y>3.4+x*.06&&x<15.5&&y<19.){f=atan(y-14.5,x-18.5)*30.;t=(1.-smoothstep(.2,.9,x))*.7;}else if(x<5.7){f=vP.x*7.;t=max(1.-smoothstep(.15,.5,x),max(max(1.-smoothstep(.05,.38,abs(y+.6)),1.-smoothstep(.05,.38,abs(y+6.))),1.-smoothstep(.05,.38,abs(y+11.6))));t=max(t,smoothstep(5.3,5.7,x));}else{f=(y*.85+x)*4.6;t=1.-smoothstep(5.7,6.5,x);}
vec2 a=vec2(f,(vP.x+vP.y)*.12);h=ribs(a);c*=.62+.62*h;c=mix(c,vec3(.55,.42,.36),clamp(t*.8,0.,1.));N=normalize(N+(ribs(a+vec2(.25,0.))-h)*(1.-t)*.55*normalize(cross(N,vec3(.2,1.,.1))));grain=true;}
else if(uMat<2.5){h=vn(vP*9.)*.5+vn(vP*1.1)*.5;c*=.9+.2*h;spec=.38;gloss=mix(.75,gloss,vC.a);c+=vec3(.03,.007,.002)*vC.a*vC.a*pow(1.-abs(dot(N,V)),2.);}
else if(uMat<3.5){h=vn(vP*3.)*.5+vn(vP*11.)*.5;c*=.8+.32*h;spec=.45;}
else if(uMat<4.5){float l=1.-smoothstep(.01,.085,cells(vP*.95+.12*sin(vP.yzx*4.)));c*=.82+.3*vn(vP*2.6);c=mix(c,vec3(.20,.07,.09),l*.36);c=mix(c,vec3(.24,.10,.13),smoothstep(.62,.9,vn(vP*.8+5.))*.28);}
else if(uMat<5.5){h=vn(vP*2.7);c*=.62+.6*h;}
else if(uMat<6.5){float r=fold(vP),v=abs(vn(warp(vP)*.9+2.)-.5),d=smoothstep(.0,.42,r);h=vn(vP*7.)*.3;c*=.9+.2*h;c=mix(c,vec3(.45,.05,.06),(1.-smoothstep(.0,.02,v))*.4*d);c*=mix(vC.a<.75?vec3(.62,.42,.38):vec3(.42,.16,.15),vec3(1.),d);ao=(.5+.5*vA)*mix(.5,1.,d);spec=d;}
else{h=vn(vP*5.)*.4;c*=.9+.2*h;if(uFlow>-9.){float b=fract(vL*.12-uFlow);c*=.75+1.5*smoothstep(.55,.95,b)*(1.-smoothstep(.95,1.,b));}}
if(uMat>8.5&&vN.z>.85&&vP.z>-5.25){vec2 o=vec2(vP.x-4.9,vP.y+9.4),u=vec2(o.x,o.y*.62);float e=length(vec2((vP.x+o.y*.16-6.7)/2.66,o.y/4.92)),r=length(u),f=atan(u.y,u.x)*2.05,k=abs(f-floor(f+.5)),fine=vn(vP*13.);
vec3 bark=vec3(.50,.17,.12)*(.8+.4*fine),pyr=vec3(.27,.045,.05)*(.75+.35*sin(f*62.)*smoothstep(1.2,2.2,r)+.3*fine),cup=vec3(.80,.62,.36)*(.85+.2*fine);
float py=(1.-smoothstep(.0,.05,k-.4*clamp((r-1.12)/1.35,0.,1.)))*step(1.12,r)*(1.-smoothstep(.72,.78,e));c=mix(bark,pyr,py);float stem=max(1.-smoothstep(.82,.95,r),(1.-smoothstep(.13,.2,k))*(1.-smoothstep(1.28,1.42,r)));c=mix(c,vec3(.74,.50,.16)*(.8+.4*fine),(1.-smoothstep(1.0,1.25,r))*.9);c=mix(c,cup,stem);c=mix(c,vec3(.16,.03,.025),smoothstep(.945,.975,e));N=normalize(vN);grain=true;ao=1.;spec=.7;}
if(!front){c=uMat>1.5&&uMat<2.5?vec3(.5,.24,.1)*(.7+.5*vn(vP*3.)):c*.55;ao*=.75;}
if(uCut.w>0.&&vP.z>0.){float wide=open(vP.y),r=abs(vP.x)-wide;if(vP.y<20.2&&wide>.03){float w=1.-smoothstep(.0,uMat==2.?.34:.5,r);c=mix(c,uMat==2.?vec3(.62,.16,.09):uMat==1.?vec3(.3,.02,.02):vec3(.62,.33,.08),w*.85);ao*=1.-.35*w;}}
if(!grain)N=bend(N,vP);float nl=dot(N,uKey),sh=uShade>0.?lit():1.;
float deep=1.-uDeep*smoothstep(4.,-9.,vP.z)*.55;vec3 sky=mix(vec3(.24,.22,.22),vec3(.52,.57,.64),N.y*.5+.5)*ao*ao*deep;
float w=max(0.,(nl+.28)/1.28);vec3 key=vec3(1.75,1.66,1.54)*mix(vec3(w*w)*vec3(1.,.55,.45),vec3(max(nl,0.)),vec3(.62))*mix(.3,1.,sh)*mix(.55,1.,ao);
vec3 col=c*(sky+key);
vec3 H=normalize(uKey+V);float p=2./(gloss*gloss*gloss*gloss)-2.,nh=max(dot(N,H),0.),F=.04+.96*pow(1.-max(dot(H,V),0.),5.);col+=spec*vec3(1.,.97,.93)*min(6.,(p+8.)*.04*pow(nh,p))*F*3.2*max(nl,0.)*sh*ao;
vec3 R=reflect(-V,N);float box=smoothstep(.55,.95,dot(R,normalize(vec3(-.5,.55,.65))))*.5+smoothstep(.7,1.,dot(R,normalize(vec3(.85,.15,.35))))*.35;float fr=.04+.7*pow(1.-max(dot(N,V),0.),4.);col+=spec*(1.-gloss)*box*fr*1.7*ao*vec3(.9,.95,1.);
if(uGlowR>0.){vec3 d=vW-uFood;col+=vec3(1.4,.75,.12)*exp(-dot(d,d)/uGlowR);}
col+=uHot*(c*.55+vec3(.10,.09,.05)+.35*vec3(1.,.8,.4)*pow(1.-max(dot(N,V),0.),2.5));col*=1.-uDim;
col=(col*(2.51*col+.03))/(col*(2.43*col+.59)+.14);gl_FragColor=vec4(pow(clamp(col,0.,1.),vec3(1./2.2)),1.);}`;
const FLAT = `precision highp float;uniform vec4 uId;${OPEN}
void main(){if(gone())discard;if(uId.w>0.){gl_FragColor=uId;return;}vec4 e=fract(gl_FragCoord.z*vec4(1.,255.,65025.,16581375.));gl_FragColor=e-e.yzww*vec4(1./255.,1./255.,1./255.,0.);}`;

// ---------- 4 by 4 matrices (by columns) ----------
const mul = (a, b) => { const o = new Float32Array(16); for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) o[i * 4 + j] = a[j] * b[i * 4] + a[4 + j] * b[i * 4 + 1] + a[8 + j] * b[i * 4 + 2] + a[12 + j] * b[i * 4 + 3]; return o; };
const move = (x, y, z) => [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1], turnY = a => [cos(a), 0, -sin(a), 0, 0, 1, 0, 0, sin(a), 0, cos(a), 0, 0, 0, 0, 1], turnX = a => [1, 0, 0, 0, 0, cos(a), sin(a), 0, 0, -sin(a), cos(a), 0, 0, 0, 0, 1];
const lens = (f, asp, n, r) => { const t = 1 / Math.tan(f / 2); return [t / asp, 0, 0, 0, 0, t, 0, 0, 0, 0, (r + n) / (n - r), -1, 0, 0, 2 * r * n / (n - r), 0]; }, box = (w, h, n, r) => [1 / w, 0, 0, 0, 0, 1 / h, 0, 0, 0, 0, -2 / (r - n), 0, 0, 0, -(r + n) / (r - n), 1];

const SYSTEMS = { blood: ['heart', 'vessels'], air: ['lungs', 'diaphragm'], food: ['stomach', 'liver', 'pancreas', 'intestine'], nerve: ['brain', 'nerves'], bone: ['bone', 'skull'], water: ['kidney', 'bladder'] };

const UNDER = ['diaphragm', 'liver', 'stomach', 'spleen'];   // these move with each breath

// this same file, run as a worker, makes the shapes and hands them over
if (typeof document === 'undefined') { self.onmessage = () => { for (const name in PARTS) { const g = PARTS[name][3](); g.I = new Uint16Array(g.I); self.postMessage([name, g], [g.P.buffer, g.N.buffer, g.A.buffer, g.C.buffer, g.L.buffer, g.I.buffer]); } self.close(); }; return; }
const SRC = document.currentScript && document.currentScript.src;

STEM.body3d = cv => {
  const gl = cv.getContext('webgl', { failIfMajorPerformanceCaveat: !window.SOFT3D, alpha: true, antialias: true, premultipliedAlpha: false, powerPreference: 'low-power' }); if (!gl) return null;
  // a computer without a graphics chip draws 3D in software, a few seconds a picture: better the flat drawing (tests ask for it with SOFT3D)
  const chip = gl.getExtension('WEBGL_debug_renderer_info'), by = String(gl.getParameter(chip ? chip.UNMASKED_RENDERER_WEBGL : gl.RENDERER)); if (!window.SOFT3D && /swiftshader|llvmpipe|softpipe|software|basic render/i.test(by)) { const x = gl.getExtension('WEBGL_lose_context'); if (x) x.loseContext(); return null; }
  const hi = gl.getShaderPrecisionFormat(gl.FRAGMENT_SHADER, gl.HIGH_FLOAT); if (!hi || !hi.precision) return null;
  const make = (v, f) => { const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) { console.warn('body3d', gl.getShaderInfoLog(o)); return null; } gl.attachShader(p, o); } ['p', 'n', 'c', 's'].forEach((a, i) => gl.bindAttribLocation(p, i, a)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) { console.warn('body3d', gl.getProgramInfoLog(p)); return null; } const u = {}; for (let i = 0, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i < n; i++) { const k = gl.getActiveUniform(p, i).name; u[k] = gl.getUniformLocation(p, k); } return { p, u }; };
  const main = make(VERT, FRAG.replace('if(gone())discard;', '')), cutting = make(VERT, FRAG), flat = make(VERT, FLAT), CUTS = ['skin', 'head', 'fat', 'flesh', 'skull']; if (!main || !cutting || !flat) return null;
  const parts = [], jobs = Object.keys(PARTS), total = jobs.length; let made = [], helper = null;
  try { if (SRC) { helper = new Worker(SRC); helper.onmessage = e => made.push(e.data); helper.onerror = () => { helper = null; }; helper.postMessage(0); } } catch (e) { helper = null; }
  const load = g => { const n = g.P.length / 3, b = new ArrayBuffer(n * 24), f = new Float32Array(b), u = new Uint8Array(b); for (let i = 0; i < n; i++) { f[i * 6] = g.P[i * 3]; f[i * 6 + 1] = g.P[i * 3 + 1]; f[i * 6 + 2] = g.P[i * 3 + 2]; for (let k = 0; k < 3; k++) u[i * 24 + 12 + k] = (g.N[i * 3 + k] * .5 + .5) * 255; u[i * 24 + 15] = g.A[i] * 255; u.set(g.C.subarray(i * 4, i * 4 + 4), i * 24 + 16); f[i * 6 + 5] = g.L[i]; }
    const v = gl.createBuffer(), e = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, v); gl.bufferData(gl.ARRAY_BUFFER, b, gl.STATIC_DRAW); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, e); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, g.I.buffer ? g.I : new Uint16Array(g.I), gl.STATIC_DRAW); return { v, e, n: g.I.length }; };
  const surface = (w, h) => { const t = gl.createTexture(), f = gl.createFramebuffer(), d = gl.createRenderbuffer(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null); [[gl.TEXTURE_MIN_FILTER, gl.NEAREST], [gl.TEXTURE_MAG_FILTER, gl.NEAREST], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]].forEach(([k, v]) => gl.texParameteri(gl.TEXTURE_2D, k, v)); gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); gl.bindRenderbuffer(gl.RENDERBUFFER, d); gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT16, w, h); gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, d); gl.bindFramebuffer(gl.FRAMEBUFFER, null); return { t, f, w, h }; };
  const SH = 1024, shadow = surface(SH, SH), ids = surface(256, 256);
  let M = mul(move(0, 0, 0), move(0, 0, 0)), eye = [0, 0, 100], axes = [[1, 0, 0], [0, 1, 0]], W = 1, H = 1, last = null, scale = +window.SOFT3D || 1.6, slow = 0, crawl = 0, heavy = false, shades = true, lost = false;
  cv.addEventListener('webglcontextlost', e => { e.preventDefault(); lost = true; });
  for (let i = 0; i < 4; i++) gl.enableVertexAttribArray(i);
  const show = (part, v) => { const o = part.organ, L = v.open || {}, only = v.only; if (part.name === 'kidneycut') return only === 'kidney'; if (only === 'kidney' && part.name === 'kidneyL') return false; if (only) return o === only || (only === 'lungs' && part.name === 'windpipe'); if (part.name === 'fat') return !v.sys && (L.skin > 0 || v.blade > 0 && v.layer === 'skin'); if (v.sys) return o !== 'muscle' && part.name !== 'fat'; if (part.name === 'nerves') return false; if (o !== 'skin' && !L.skin && !(v.blade > 0) && !(v.off && v.off[o])) return false; if (o !== 'skin' && o !== 'muscle' && !L.muscle && !(v.layer === 'muscle' && v.blade > 0) && !(v.off && v.off[o])) return false; return true; };
  const pass = (prog, v, mode, some) => { const u = prog.u, L = v.open || {}; gl.useProgram(prog.p); gl.uniformMatrix4fv(u.uM, false, mode === 'shadow' ? v.light : mode === 'pick' ? v.pickM : M); if (u.uL) gl.uniformMatrix4fv(u.uL, false, v.light);
    if (mode === 'draw') { gl.uniform3fv(u.uEye, eye); gl.uniform3fv(u.uKey, v.key); gl.uniform1f(u.uShade, shades && !v.sys ? 1 : 0); gl.uniform3fv(u.uTint, v.dark ? [.55, .72, .95] : [.16, .3, .52]); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, shadow.t); gl.uniform1i(u.uMap, 0); }
    const food = v.food || [0, 900, 0]; gl.uniform3fv(u.uFood, food); const beat = v.beat || 0, air = v.air || 0;
    const seen = parts.filter(p => show(p, v) && (!some || some(p))), ghostly = p => v.sys && !v.sys.some(k => SYSTEMS[k].includes(p.organ)), solid = seen.filter(p => !ghostly(p)), ghosts = mode === 'draw' ? seen.filter(ghostly) : [];
    const paint = (p, ghost) => { const o = p.organ, away = (v.off && v.off[o]) || [0, 0, 0], lift = away[0] || away[1] || away[2], off = !v.only && UNDER.includes(o) ? [away[0], away[1] - .6 * air, away[2]] : away; gl.uniform3fv(u.uOff, off); gl.uniform3fv(u.uPiv, HOME[o]);
      let z = [1, 1, 1]; if (o === 'heart' && p.name !== 'roots') { const k = 1 - .055 * beat; z = [k, 1 - .035 * beat, k]; } else if (p.name === 'lungs') z = [1 + .035 * air, 1 + .045 * air, 1 + .05 * air]; else if (p.name === 'diaphragm') z = [1, 1 - .12 * air, 1]; else if (o === 'bone' && p.name === 'ribs') z = [1 + .012 * air, 1, 1 + .02 * air]; gl.uniform3fv(u.uSize, v.lifted === o ? z.map(k => k * 1.05) : z);
      gl.uniform1f(u.uDoor, p.name === 'ribs' && !v.sys && !v.only ? L.bone || 0 : 0); gl.uniform1f(u.uGulp, v.food && (o === 'stomach' || o === 'intestine') ? (p.name === 'stomach' ? .5 : .55) : 0);
      const layer = p.name === 'skin' || p.name === 'fat' ? 'skin' : p.name === 'flesh' ? 'muscle' : null, c = [20, 0, 0, 0]; if (layer && !v.sys) { c[0] = v.layer === layer ? mix(20, -25.6, v.blade || 0) : L[layer] > 0 ? -25.6 : 20; c[1] = L[layer] || 0; c[2] = p.name === 'skin' ? 12.8 : p.name === 'fat' ? 12.35 : 11.6; c[3] = c[0] < 19.9 || c[1] > 0 ? 1 : 0; } gl.uniform4fv(u.uCut, c); gl.uniform1f(u.uCap, (p.name === 'head' || p.name === 'skull') && !v.sys ? step(.3, 1, L.bone || 0) : 0);
      if (mode === 'draw') { if (ghost) gl.uniform3fv(u.uTint, (v.dark ? [.55, .72, .95] : [.16, .3, .52]).map((t, i) => mix(t, (v.dark ? [1, .5, .36] : [.74, .2, .1])[i], o === 'skin' ? v.warm || 0 : 0))); gl.uniform1f(u.uMat, p.mat); gl.uniform1f(u.uRough, p.rough); gl.uniform1f(u.uGhost, ghost ? (p.organ === 'skin' ? .85 : p.organ === 'bone' || p.organ === 'skull' ? .32 : .5) * (v.dark ? 1.7 : 1) : 0); gl.uniform1f(u.uHot, v.hot === o ? .55 : 0); gl.uniform1f(u.uDim, 0); gl.uniform1f(u.uFlow, v.flow != null && (o === 'vessels' || p.name === 'roots') ? (p.name === 'veins' ? -v.flow : v.flow) : v.spark != null && o === 'nerves' ? v.spark : -10); gl.uniform1f(u.uGlowR, v.food ? 5 : 0); gl.uniform1f(u.uSoft, lift || v.only || v.sys ? 1 : 0); gl.uniform1f(u.uDeep, lift || v.only || v.sys || o === 'skin' || o === 'muscle' ? 0 : 1); }
      else gl.uniform4fv(u.uId, mode === 'pick' ? [(p.k + 1) / 255, 0, 0, 1] : [0, 0, 0, 0]);
      gl.bindBuffer(gl.ARRAY_BUFFER, p.g.v); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 24, 0); gl.vertexAttribPointer(1, 4, gl.UNSIGNED_BYTE, true, 24, 12); gl.vertexAttribPointer(2, 4, gl.UNSIGNED_BYTE, true, 24, 16); gl.vertexAttribPointer(3, 1, gl.FLOAT, false, 24, 20); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, p.g.e); gl.drawElements(gl.TRIANGLES, p.g.n, gl.UNSIGNED_SHORT, 0); };
    gl.enable(gl.DEPTH_TEST); gl.disable(gl.BLEND); gl.depthMask(true); solid.forEach(p => paint(p, false));
    if (ghosts.length) { gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false); gl.enable(gl.CULL_FACE); ghosts.forEach(p => paint(p, true)); gl.disable(gl.CULL_FACE); gl.depthMask(true); gl.disable(gl.BLEND); } };
  const B = {
    HOME, REACH, SYSTEMS, STAGE, FOOD: curve(FOOD, 400), on: (k, q) => SOLID[k] ? onto(SOLID[k], [q, q], 0)[0].slice(0, 3) : q,
    get lost() { return lost; }, get heavy() { return heavy; }, get ready() { return 1 - jobs.length / total; }, get axes() { return axes; }, has: name => parts.some(p => p.name === name), front(y, deep = 0) { let a = -2, b = 16; for (let i = 0; i < 18; i++) { const m = (a + b) / 2; torso(0, y, m) + deep < 0 ? a = m : b = m; } return a; },
    build(ms = 12) { const t = performance.now(); while (jobs.length && performance.now() - t < ms) { let name, g; if (helper) { if (!made.length) break; [name, g] = made.shift(); jobs.splice(jobs.indexOf(name), 1); } else { name = jobs.shift(); g = PARTS[name][3](); } const [organ, mat, rough] = PARTS[name]; parts.push({ name, organ, mat, rough, k: parts.length, g: load(g) }); } return B.ready; },
    // v: { yaw, pitch, far, look: [x, y, z], open: { skin, muscle, bone } 0–1, layer, blade 0–1, off: { organ: [x, y, z] }, only, sys: [names], hot, lifted, beat, air, food: [x, y, z], flow, spark, dark, warm 0–1 (the skin of the glass body reddens), dt }
    draw(v) {
      if (lost) return; const t0 = performance.now(), w = cv.clientWidth, h = cv.clientHeight; W = w; H = h; const pw = max(2, Math.round(w * scale)), ph = max(2, Math.round(h * scale)); if (cv.width !== pw || cv.height !== ph) { cv.width = pw; cv.height = ph; }
      const look = v.look || [0, 0, 0], turn = mul(turnX(v.pitch || 0), turnY(v.yaw || 0)), view = mul(move(0, 0, -v.far), mul(turn, move(-look[0], -look[1], -look[2]))); M = mul(lens(.5, w / h, 5, 400), view);
      const inv = (x, y, z) => [turn[0] * x + turn[1] * y + turn[2] * z, turn[4] * x + turn[5] * y + turn[6] * z, turn[8] * x + turn[9] * y + turn[10] * z]; eye = inv(0, 0, v.far).map((c, i) => c + look[i]); axes = [inv(1, 0, 0), inv(0, 1, 0), inv(0, 0, 1)]; const k = inv(-.46, .56, .69), kl = S(k[0] ** 2 + k[1] ** 2 + k[2] ** 2); v.key = k.map(c => c / kl);
      const size = v.only ? (REACH[v.only] || 14) * 1.5 : 46, up = abs(v.key[1]) > .95 ? [1, 0, 0] : [0, 1, 0], z = v.key, xx = [up[1] * z[2] - up[2] * z[1], up[2] * z[0] - up[0] * z[2], up[0] * z[1] - up[1] * z[0]], xl = S(xx[0] ** 2 + xx[1] ** 2 + xx[2] ** 2), x = xx.map(c => c / xl), y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]], c = v.only ? look : [0, 4, 0], dot = a => a[0] * c[0] + a[1] * c[1] + a[2] * c[2];
      v.light = mul(box(size, size, 1, 160), [x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0, -dot(x), -dot(y), -dot(z) - 80, 1]); last = v;
      if (shades && !v.sys) { gl.bindFramebuffer(gl.FRAMEBUFFER, shadow.f); gl.viewport(0, 0, SH, SH); gl.clearColor(1, 1, 1, 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(1.5, 3); pass(flat, v, 'shadow'); gl.disable(gl.POLYGON_OFFSET_FILL); gl.bindFramebuffer(gl.FRAMEBUFFER, null); }
      gl.viewport(0, 0, pw, ph); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); if (!v.only) pass(cutting, v, 'draw', p => !v.sys && CUTS.includes(p.name)); pass(main, v, 'draw', p => v.sys || v.only || !CUTS.includes(p.name));
      const took = v.dt || (performance.now() - t0) / 1000; slow = mix(slow, took, .08); if (!jobs.length && slow > .05) { slow = .02; if (scale > 1.2) scale = 1.1; else if (shades) shades = false; else if (scale > .75) scale = .75; else if (took > .1) heavy = true; }
      crawl = took > .35 && took < 6 ? crawl + 1 : 0; if (crawl > 3) heavy = true;   // a slow phone gets a simpler picture
    },
    at(p) { const q = [0, 1, 3].map(i => M[i] * p[0] + M[4 + i] * p[1] + M[8 + i] * p[2] + M[12 + i]); return [(q[0] / q[2] * .5 + .5) * W, (.5 - q[1] / q[2] * .5) * H]; },
    free() { const x = gl.getExtension('WEBGL_lose_context'); lost = true; if (helper) helper.terminate(); if (x) x.loseContext(); },
    pick(x, y) { if (!last || lost) return null; const s = 9, a = [W / s, 0, 0, 0, 0, H / s, 0, 0, 0, 0, 1, 0, -(x / W * 2 - 1) * W / s, -(1 - y / H * 2) * H / s, 0, 1]; last.pickM = mul(a, M); gl.bindFramebuffer(gl.FRAMEBUFFER, ids.f); gl.viewport(0, 0, 9, 9); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); pass(flat, last, 'pick'); const px = new Uint8Array(4); gl.readPixels(4, 4, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px); gl.bindFramebuffer(gl.FRAMEBUFFER, null); const p = px[3] && parts[px[0] - 1]; return p ? p.organ : null; }
  };
  return B;
};
})();
