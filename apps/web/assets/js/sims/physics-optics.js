/* Physics: ray optics bench.
   Convex and concave lenses, concave and convex mirrors (ray diagrams, image position and size),
   a glass prism (refraction and dispersion into colours) and a semicircular glass block (critical angle and
   total internal reflection). Lens formula 1/f = 1/u + 1/v (real is positive), magnification m = −v/u. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const r2 = v => +(+v).toFixed(2), DEG = Math.PI / 180;
const EL = {
  convex: { name: 'Convex lens (converging)', kind: 'lens', sign: 1 },
  concave: { name: 'Concave lens (diverging)', kind: 'lens', sign: -1 },
  cmirror: { name: 'Concave mirror', kind: 'mirror', sign: 1 },
  vmirror: { name: 'Convex mirror', kind: 'mirror', sign: -1 },
  prism: { name: 'Glass prism', kind: 'prism' },
  block: { name: 'Semicircular glass block', kind: 'block' }
};
const RAINBOW = [['#e5262b', -1], ['#f57d20', -.66], ['#f7cd16', -.33], ['#3fae49', 0], ['#2172b8', .33], ['#3851a3', .66], ['#7a3fa8', 1]];
SIMS.push({ id: 'optics-bench', subject: 'physics', position: 12, title: 'Ray optics bench: lenses, mirrors and prisms', level: 'Grade 10–12',
  blurb: 'Move an object in front of lenses and mirrors and watch the rays find the image. Split white light with a prism, and find the critical angle where light is totally reflected.',
  mount(el) {
    el.innerHTML = kit.shell({ aria: 'Optical bench with light rays', panel: `
      <label><b>Optical element</b><select class="oe">${Object.entries(EL).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
      <div class="lw">${slider('ff', 'Focal length f', 5, 30, 0.5, 10, ' cm')}${slider('uu', 'Object distance u', 2, 60, 0.5, 30, ' cm')}${slider('ho', 'Object height', 1, 8, 0.5, 4, ' cm')}</div>
      <div class="pw" hidden>${slider('nn', 'Refractive index n', 1.0, 2.4, 0.01, 1.5, '')}${slider('ia', 'Angle of incidence', 0, 89, 0.5, 40, '°')}
        <div class="checks"><label><input type="checkbox" class="white" checked> White light (show the colours)</label></div></div>
      <div class="stats"><div class="stat"><small class="l1">Image distance v</small><b class="o1">–</b></div><div class="stat"><small class="l2">Magnification</small><b class="o2">–</b></div><div class="stat"><small class="l3">Image</small><b class="o3">–</b></div></div>
      <div class="mathbox o-eq"></div>
      <div class="row tight presets"><span class="note">Try:</span><button type="button" class="btn ghost sm" data-p="2f">Object at 2f</button><button type="button" class="btn ghost sm" data-p="mag">Magnifying glass</button><button type="button" class="btn ghost sm" data-p="proj">Projector</button></div>
      <div class="row"><button type="button" class="btn y rec">Record</button></div>
      <div class="out msg" aria-live="polite"></div>` });
    const g = k => +$('.' + k, el).value, setv = (k, v) => { $('.' + k, el).value = v; $('.' + k + 'v', el).textContent = (+v).toFixed(k === 'nn' ? 2 : 1).replace(/\.0$/, '') + (k === 'ia' ? '°' : k === 'nn' ? '' : ' cm'); };
    ['ff', 'uu', 'ho', 'nn', 'ia'].forEach(k => $('.' + k, el).addEventListener('input', () => { setv(k, g(k)); STEM.markTried('optics-bench'); }));
    const kind = () => EL[$('.oe', el).value].kind;
    $('.oe', el).onchange = () => { const k = kind(); $('.lw', el).hidden = k === 'prism' || k === 'block'; $('.pw', el).hidden = !$('.lw', el).hidden; $('.presets', el).hidden = !$('.pw', el).hidden; if (k === 'block') setv('ia', 30); };
    el.querySelectorAll('.presets button').forEach(b => b.onclick = () => { const f = g('ff'); if (b.dataset.p === '2f') { $('.oe', el).value = 'convex'; setv('uu', 2 * f); } if (b.dataset.p === 'mag') { $('.oe', el).value = 'convex'; setv('uu', r2(f * .5)); } if (b.dataset.p === 'proj') { $('.oe', el).value = 'convex'; setv('uu', r2(f * 1.3)); } $('.oe', el).onchange(); });
    const log = kit.logger(el, ['Element', 'f or n', 'u or angle', 'v or angle out', 'm', 'Image / result'], { name: 'optics-bench' });
    const flags = {};
    const mis = kit.missions(el, [
      { id: 'same', title: 'Make a real image the same size as the object', hint: 'Convex lens. Where must the object be? (Try a distance of 2f.) The image is inverted, magnification −1.', check: () => flags.same },
      { id: 'mag', title: 'Make a magnifying glass: a virtual, upright image at least 2× bigger', hint: 'Put the object closer to a convex lens than its focal point.', check: () => flags.mag },
      { id: 'tir', title: 'Find the critical angle and make total internal reflection', hint: 'Semicircular block: increase the angle until the refracted ray disappears. For n = 1.5, the critical angle is sin⁻¹(1/1.5).', check: () => flags.tir }
    ], 'optics-bench');
    let res = {};
    $('.rec', el).onclick = () => { const k = $('.oe', el).value; if (kind() === 'lens' || kind() === 'mirror') log.add([EL[k].name, g('ff') + ' cm', g('uu') + ' cm', isFinite(res.v) ? r2(res.v) + ' cm' : '∞', isFinite(res.m) ? r2(res.m) : '–', res.desc]); else log.add([EL[k].name, 'n = ' + g('nn'), g('ia') + '°', res.out != null ? r2(res.out) + '°' : 'TIR', '', res.desc]); };
    // move the object, the focal point or the ray itself (the scale stays still while something is held)
    let geo = {}, still = null; const hold = { down() { still = geo.s; }, up() { still = null; } };
    const hand = kit.grab($('.fig canvas', el), {
      object: { ...hold, move(x, y) { kit.put(el, 'uu', (geo.ox - x) / geo.s); kit.put(el, 'ho', (geo.oy - y) / geo.s); } },
      focus: { ...hold, move(x) { kit.put(el, 'ff', (geo.ox - x) / geo.s); } },
      ray: { move(x, y) { kit.put(el, 'ia', geo.angle(x, y)); } }
    });
    let lastMsg = '';
    const msg = t => { if (t !== lastMsg) { $('.msg', el).innerHTML = `<p>${t}</p>`; lastMsg = t; } };
    return { frame() {
      mis.check({});
      const cv = $('.fig canvas', el), { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const k = $('.oe', el).value, K = EL[k];
      if (K.kind === 'lens' || K.kind === 'mirror') {
        const f = g('ff') * K.sign, u = g('uu'), ho = g('ho'), mirror = K.kind === 'mirror';
        const v = Math.abs(u - f) < 1e-6 ? Infinity : 1 / (1 / f - 1 / u), m = isFinite(v) ? -v / u : Infinity, hi = m * ho;
        const real = isFinite(v) && v > 0, desc = !isFinite(v) ? 'No image (rays parallel)' : `${real ? 'Real' : 'Virtual'}, ${m < 0 ? 'inverted' : 'upright'}, ${Math.abs(m) > 1.02 ? 'magnified' : Math.abs(m) < .98 ? 'diminished' : 'same size'}`;
        res = { v, m, desc };
        $('.l1', el).textContent = 'Image distance v'; $('.l2', el).textContent = 'Magnification m'; $('.l3', el).textContent = 'Image';
        $('.o1', el).textContent = isFinite(v) ? r2(v) + ' cm' : '∞'; $('.o2', el).textContent = isFinite(m) ? r2(m) + '×' : '∞'; $('.o3', el).textContent = desc;
        $('.o-eq', el).innerHTML = `1/f = 1/u + 1/v → 1/v = 1/${r2(f)} − 1/${u} → v = <b>${isFinite(v) ? r2(v) : '∞'} cm</b>${isFinite(v) && v < 0 ? ' (negative: virtual image, on the same side as the object' + (mirror ? ', behind the mirror)' : ')') : ''}<br>m = −v/u = <b>${isFinite(m) ? r2(m) : '∞'}</b>, image height = ${isFinite(hi) ? r2(hi) : '∞'} cm`;
        if (k === 'convex' && real && Math.abs(m + 1) < 0.03) flags.same = 1;
        if (k === 'convex' && !real && isFinite(m) && m >= 2) flags.mag = 1;
        msg(k === 'convex' ? (u > 2 * g('ff') ? 'Object beyond 2f: the image is real, inverted and smaller, like in a camera or your eye.' : Math.abs(u - 2 * g('ff')) < .3 ? 'Object at 2f: the image is at 2f on the other side, the same size, inverted.' : u > g('ff') ? 'Between f and 2f: a real, inverted, magnified image, like a projector.' : Math.abs(u - g('ff')) < .3 ? 'At the focal point the rays come out parallel: no image forms (a torch or lighthouse).' : 'Inside f: rays spread out, but seem to come from a bigger, upright, virtual image: a magnifying glass.')
          : k === 'concave' ? 'A diverging lens always makes a virtual, upright, smaller image. Used in glasses for short sight.' : k === 'cmirror' ? 'A concave mirror works like a convex lens but reflects: make-up mirrors and car headlights.' : 'A convex mirror always gives a small, upright, virtual image with a wide view: shop and road safety mirrors.');
        // drawing
        const span = Math.max(u * 1.15, isFinite(v) ? Math.abs(v) * 1.15 : 0, g('ff') * 2.4, 20), s = still || Math.min((w * .46) / span, h * .38 / Math.max(ho, Math.min(Math.abs(isFinite(hi) ? hi : ho), 30), 4)), ox = mirror ? w * .7 : w * .5, oy = h * .55;
        const X = d => ox - d * s; // object side is to the left; distances measured towards the left are positive for u
        c.strokeStyle = T.mut; c.lineWidth = 1; c.beginPath(); c.moveTo(0, oy); c.lineTo(w, oy); c.stroke();
        // focal points
        c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'center';
        const F = g('ff');
        [[F, 'F'], [2 * F, '2F']].forEach(([d, l]) => { [ox - d * s, mirror ? null : ox + d * s].forEach(x => { if (x == null || x < 0 || x > w) return; c.beginPath(); c.arc(x, oy, 3.5, 0, 7); c.fill(); c.fillText(l, x, oy + 18); }); });
        // element
        const H = h * .4; c.strokeStyle = '#3d6fe6'; c.lineWidth = 3;
        if (!mirror) { c.fillStyle = 'rgba(120,170,255,.25)'; c.beginPath(); if (K.sign > 0) { c.ellipse(ox, oy, 10, H, 0, 0, 7); } else { c.moveTo(ox - 12, oy - H); c.lineTo(ox + 12, oy - H); c.quadraticCurveTo(ox + 2, oy, ox + 12, oy + H); c.lineTo(ox - 12, oy + H); c.quadraticCurveTo(ox - 2, oy, ox - 12, oy - H); } c.fill(); c.stroke(); }
        else { c.beginPath(); const bow = K.sign > 0 ? 16 : -16; c.moveTo(ox, oy - H); c.quadraticCurveTo(ox + bow, oy, ox, oy + H); c.stroke(); c.strokeStyle = T.mut; c.lineWidth = 1; for (let y = -H; y < H; y += 10) { c.beginPath(); c.moveTo(ox + (K.sign > 0 ? 8 : -8) + 4, oy + y); c.lineTo(ox + (K.sign > 0 ? 8 : -8) + 12, oy + y + 8); c.stroke(); } }
        // object arrow
        const objX = X(u), objT = oy - ho * s;
        const arrow = (x, y0, y1, col, dash) => { c.strokeStyle = col; c.fillStyle = col; c.lineWidth = 3.5; c.setLineDash(dash ? [6, 4] : []); c.beginPath(); c.moveTo(x, y0); c.lineTo(x, y1); c.stroke(); c.setLineDash([]); const d = y1 < y0 ? 1 : -1; c.beginPath(); c.moveTo(x, y1); c.lineTo(x - 7, y1 + 10 * d); c.lineTo(x + 7, y1 + 10 * d); c.fill(); };
        arrow(objX, oy, objT, '#e5483a'); geo = { s, ox, oy }; hand.off('ray'); hand.at('object', objX, objT, 9); hand.at('focus', ox - F * s, oy, 7);
        // image position. Lens: image at +v (right of the lens; negative v = left, virtual).
        // Mirror: light goes back to the left, so the image is at −v (in front if real, behind the mirror if virtual).
        const imgX = !isFinite(v) ? null : mirror ? ox - v * s : ox + v * s, imgT = isFinite(hi) ? oy - hi * s : null;
        // three principal rays leave the object tip and meet the lens/mirror at height yh:
        // parallel to the axis, through the centre, and through (or towards) the focal point
        const hits = [objT, oy, oy - s * (-ho * f / (u - f))], cols = ['#f2b705', '#2c9a59', '#7a4fd6'];
        hits.forEach((yh, i) => { if (!isFinite(yh) || Math.abs(yh - oy) > H * 1.4) return;
          c.strokeStyle = cols[i]; c.lineWidth = 1.8; c.beginPath(); c.moveTo(objX, objT); c.lineTo(ox, yh); c.stroke();
          let dx, dy;
          if (imgX != null && isFinite(imgT)) { dx = real ? imgX - ox : ox - imgX; dy = real ? imgT - yh : yh - imgT; }
          else { dx = mirror ? -(ox - objX) : ox - objX; dy = oy - objT; } // object at F: all rays leave parallel
          const L = Math.hypot(dx, dy) || 1; c.beginPath(); c.moveTo(ox, yh); c.lineTo(ox + dx / L * 3000, yh + dy / L * 3000); c.stroke();
          if (imgX != null && isFinite(imgT) && !real) { c.setLineDash([5, 4]); c.globalAlpha = .7; c.beginPath(); c.moveTo(ox, yh); c.lineTo(imgX, imgT); c.stroke(); c.setLineDash([]); c.globalAlpha = 1; } });
        if (imgX != null && isFinite(imgT) && imgX > -200 && imgX < w + 200) arrow(imgX, oy, imgT, '#e5483a', !real);
        c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'left'; c.fillText(K.name, 12, 22); c.font = '12px system-ui'; c.fillStyle = T.mut; c.fillText(isFinite(v) ? (real ? 'Real image (rays really meet)' : 'Virtual image (dashed: rays only seem to come from here)') : 'Rays come out parallel: no image', 12, 40);
      } else if (K.kind === 'prism') {
        const n = g('nn'), i1 = g('ia') * DEG, A = 60 * DEG, cx = w * .5, cy = h * .58, side = Math.min(w, h) * .55;
        const P = [[cx, cy - side * .58], [cx - side / 2, cy + side * .29], [cx + side / 2, cy + side * .29]];
        c.fillStyle = 'rgba(120,170,255,.22)'; c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); P.forEach((p, j) => j ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])); c.closePath(); c.fill(); c.stroke();
        // entry point on the left face; face normal points out to the lower-left
        const ent = [P[0][0] * .45 + P[1][0] * .55, P[0][1] * .45 + P[1][1] * .55], nL = [-Math.cos(30 * DEG), -Math.sin(30 * DEG)];
        const rotv = (v, a) => [v[0] * Math.cos(a) - v[1] * Math.sin(a), v[0] * Math.sin(a) + v[1] * Math.cos(a)];
        const dIn = rotv([-nL[0], -nL[1]], -i1); // incoming ray direction (angle i1 from the inward normal)
        c.strokeStyle = '#ffffff'; c.lineWidth = 3; c.shadowColor = 'rgba(0,0,0,.4)'; c.shadowBlur = 2; c.beginPath(); c.moveTo(ent[0] - dIn[0] * 400, ent[1] - dIn[1] * 400); c.lineTo(ent[0], ent[1]); c.stroke(); c.shadowBlur = 0;
        c.strokeStyle = T.ink; c.lineWidth = 3; c.globalAlpha = .5; c.beginPath(); c.moveTo(ent[0] - dIn[0] * 400, ent[1] - dIn[1] * 400); c.lineTo(ent[0], ent[1]); c.stroke(); c.globalAlpha = 1;
        const lamp = Math.min(120, ent[0] * .8); geo = { angle: (x, y) => 30 - Math.atan2(ent[1] - y, ent[0] - x) / DEG }; hand.off('object'); hand.off('focus');
        const lx = ent[0] - dIn[0] * lamp, ly = ent[1] - dIn[1] * lamp; c.fillStyle = '#e9a400'; c.beginPath(); c.arc(lx, ly, 9, 0, 7); c.fill(); hand.at('ray', lx, ly, 9);
        const outs = [];
        (($('.white', el).checked) ? RAINBOW : [['#e5483a', 0]]).forEach(([col, dn]) => {
          const nc = n + dn * 0.03 * (n - 1) / 0.5; const r1 = Math.asin(Math.sin(i1) / nc); const d1 = rotv([-nL[0], -nL[1]], -r1);
          // second face (right): from P[0] to P[2]; outward normal to the lower-right
          const a = P[0], b = P[2], e = [b[0] - a[0], b[1] - a[1]], den = d1[0] * e[1] - d1[1] * e[0]; if (Math.abs(den) < 1e-9) return;
          const tt = ((a[0] - ent[0]) * e[1] - (a[1] - ent[1]) * e[0]) / den, ex = [ent[0] + d1[0] * tt, ent[1] + d1[1] * tt];
          c.strokeStyle = col; c.lineWidth = 2; c.globalAlpha = .85; c.beginPath(); c.moveTo(ent[0], ent[1]); c.lineTo(ex[0], ex[1]); c.stroke();
          const nR = [Math.cos(30 * DEG), -Math.sin(30 * DEG)], ci = Math.acos(clamp(d1[0] * nR[0] + d1[1] * nR[1], -1, 1)), sr = nc * Math.sin(ci);
          const cr = d1[0] * nR[1] - d1[1] * nR[0];
          if (sr > 1) { const rf = [d1[0] - 2 * (d1[0] * nR[0] + d1[1] * nR[1]) * nR[0], d1[1] - 2 * (d1[0] * nR[0] + d1[1] * nR[1]) * nR[1]]; c.beginPath(); c.moveTo(ex[0], ex[1]); c.lineTo(ex[0] + rf[0] * 120, ex[1] + rf[1] * 120); c.stroke(); outs.push(null); }
          else { const ro = Math.asin(sr) * Math.sign(-cr || 1), od = rotv(nR, ro); c.beginPath(); c.moveTo(ex[0], ex[1]); c.lineTo(ex[0] + od[0] * 600, ex[1] + od[1] * 600); c.stroke(); outs.push(Math.asin(sr) / DEG); }
          c.globalAlpha = 1; });
        const dev = outs[3] != null ? g('ia') + outs[3] - 60 : null;
        res = { out: outs[3] ?? outs[0], desc: outs.every(o => o == null) ? 'Total internal reflection inside the prism' : 'Refracted' + ($('.white', el).checked ? ' and split into colours' : '') };
        $('.l1', el).textContent = 'Angle in glass'; $('.l2', el).textContent = 'Leaves at'; $('.l3', el).textContent = 'Deviation';
        $('.o1', el).textContent = r2(Math.asin(Math.sin(i1) / n) / DEG) + '°'; $('.o2', el).textContent = outs[3] != null || outs[0] != null ? r2(outs[3] ?? outs[0]) + '°' : 'TIR'; $('.o3', el).textContent = dev != null ? r2(dev) + '°' : '–';
        $('.o-eq', el).innerHTML = `Snell’s law: n₁ sin i = n₂ sin r → 1 × sin ${g('ia')}° = ${n} × sin r → r = <b>${r2(Math.asin(Math.sin(i1) / n) / DEG)}°</b><br>Violet light bends more than red (n is slightly bigger for violet): this is <b>dispersion</b>, how rainbows form.`;
        msg('White light is a mix of colours. Each colour slows down by a different amount in glass, so each bends by a different angle.');
        c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'left'; c.fillText(`Glass prism, n = ${n}`, 12, 22);
      } else {
        // semicircular block: ray aims at the centre of the flat face through the curved side (no bending there)
        const n = g('nn'), a = g('ia') * DEG, cx = w * .5, cy = h * .42, R = Math.min(w, h) * .36, crit = n > 1 ? Math.asin(1 / n) / DEG : 90;
        c.fillStyle = 'rgba(120,170,255,.22)'; c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); c.arc(cx, cy, R, 0, Math.PI); c.closePath(); c.fill(); c.stroke();
        c.strokeStyle = T.mut; c.setLineDash([4, 4]); c.beginPath(); c.moveTo(cx, cy - R * .8); c.lineTo(cx, cy + R * 1.05); c.stroke(); c.setLineDash([]);
        const src = [cx - Math.sin(a) * R * 1.4, cy + Math.cos(a) * R * 1.4];
        c.strokeStyle = '#e5483a'; c.lineWidth = 3; c.beginPath(); c.moveTo(src[0], src[1]); c.lineTo(cx, cy); c.stroke();
        geo = { angle: (x, y) => Math.atan2(cx - x, y - cy) / DEG }; hand.off('object'); hand.off('focus'); c.fillStyle = '#e9a400'; c.beginPath(); c.arc(src[0], src[1], 9, 0, 7); c.fill(); hand.at('ray', src[0], src[1], 9);
        const sr = n * Math.sin(a), tir = sr > 1;
        const refl = [cx + Math.sin(a) * R, cy + Math.cos(a) * R]; c.globalAlpha = tir ? 1 : clamp(.15 + Math.pow(Math.sin(a) * n, 8), .15, .9); c.beginPath(); c.moveTo(cx, cy); c.lineTo(refl[0], refl[1]); c.stroke(); c.globalAlpha = 1;
        let out = null; if (!tir) { const r = Math.asin(sr); out = r / DEG; c.lineWidth = 3 * (1 - Math.pow(sr, 6)) + .5; c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.sin(r) * R * 1.4, cy - Math.cos(r) * R * 1.4); c.stroke(); }
        if (tir && Math.abs(g('nn') - 1.5) < 0.6) flags.tir = 1;
        res = { out, desc: tir ? 'Total internal reflection' : 'Refracted out (and partly reflected)' };
        $('.l1', el).textContent = 'Critical angle'; $('.l2', el).textContent = 'Refracted at'; $('.l3', el).textContent = 'Result';
        $('.o1', el).textContent = r2(crit) + '°'; $('.o2', el).textContent = tir ? '—' : r2(out) + '°'; $('.o3', el).textContent = tir ? 'Total internal reflection' : 'Refraction';
        $('.o-eq', el).innerHTML = `Critical angle: sin c = 1/n = 1/${n} → c = <b>${r2(crit)}°</b><br>${tir ? `${g('ia')}° is bigger than c: <b>all</b> the light reflects back into the glass.` : `n sin i = sin r → ${n} × sin ${g('ia')}° = ${r2(sr)} → r = ${r2(out)}°`}`;
        msg(tir ? 'Total internal reflection! This is how optical fibres carry internet signals under the sea, and why diamonds sparkle (n = 2.42).' : 'Increase the angle slowly. Watch the refracted ray bend further from the normal and get dimmer.');
        if (tir && STEM.sound && !res.played) { STEM.sound.play('ding', 2000); }
        c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'left'; c.fillText(`Semicircular block, n = ${n}`, 12, 22); c.font = '12px system-ui'; c.fillStyle = T.mut; c.fillText('Dashed line: the normal', 12, 40);
      }
      hand.draw(c);
    } };
  } });
})();
