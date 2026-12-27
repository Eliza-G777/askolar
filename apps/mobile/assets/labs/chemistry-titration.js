/* Chemistry: acid–base titration. NaOH (0.200 M) from a burette into 10.0 mL of acid.
   Strong acid (HCl) or weak acid (CH3COOH, Ka = 1.8×10⁻⁵). pH from the charge balance, solved exactly. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const VA = 10, CB = 0.2, KW = 1e-14, KA = 1.8e-5;
const IND = {
  php: { name: 'Phenolphthalein', lo: 8.2, hi: 10, a: [255, 255, 255, 0.05], b: [232, 62, 140, 0.75], from: 'colourless', to: 'pink' },
  btb: { name: 'Bromothymol blue', lo: 6.0, hi: 7.6, a: [233, 200, 40, 0.75], b: [40, 90, 200, 0.75], from: 'yellow', to: 'blue' },
  mo: { name: 'Methyl orange', lo: 3.1, hi: 4.4, a: [220, 40, 40, 0.75], b: [240, 190, 40, 0.75], from: 'red', to: 'yellow' }
};
// pH of the flask: strong or weak acid (total Ca·Va mol) after Vb mL of base
const pHof = (weak, ca, vb) => {
  const V = (VA + vb) / 1000, nA = ca * VA / 1000, nB = CB * vb / 1000, Na = nB / V, CaT = nA / V;
  if (!weak) { const D = CaT - Na; const h = (D + Math.sqrt(D * D + 4 * KW)) / 2; return -Math.log10(h); }
  // weak: h + Na = CaT·Ka/(Ka+h) + Kw/h  → bisection on log h
  let lo = -14, hi = 0;
  for (let i = 0; i < 80; i++) { const m = (lo + hi) / 2, h = 10 ** m, f = h + Na - CaT * KA / (KA + h) - KW / h; if (f > 0) hi = m; else lo = m; }
  return -(lo + hi) / 2;
};
const mix = (A, B, t) => A.map((v, i) => v + (B[i] - v) * t);
SIMS.push({ id: 'titration-lab', subject: 'chemistry', position: 0, title: 'Acid–base titration', level: 'Grade 10–12',
  blurb: 'Drip a base into an acid, watch the indicator change colour and the pH curve rise. Hit the equivalence point and find an unknown concentration.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Lab bench', 'Particle view'], aria: 'Titration bench', panel: `
      <div class="row tight presets"><button type="button" class="btn ghost sm" data-p="ss">Strong acid–strong base</button><button type="button" class="btn ghost sm" data-p="ws">Weak acid–strong base</button><button type="button" class="btn ghost sm" data-p="unk">Unknown acid</button></div>
      <div class="grid2"><label><b>Acid</b><select class="acid"><option value="s">HCl (strong)</option><option value="w">CH₃COOH (weak)</option></select></label>
      <label><b>Indicator</b><select class="ind">${Object.entries(IND).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label></div>
      <div class="cawrap">${slider('ca', 'Acid concentration', 0.1, 1, 0.05, 0.2, ' M')}</div>
      <div><b class="flabel">Burette tap</b><div class="chips tap" role="radiogroup" aria-label="Burette tap"><button type="button" data-r="0" class="on">Closed</button><button type="button" data-r="0.15">Slow drip</button><button type="button" data-r="1.2">Fast stream</button></div></div>
      <div class="row"><button type="button" class="btn y drop">+1 drop (0.10 mL)</button><button type="button" class="btn ghost refill">Refill and restart</button><button type="button" class="btn ghost rec">Record</button></div>
      <div class="stats"><div class="stat"><small>pH meter</small><b class="o-ph">–</b></div><div class="stat"><small>Base added</small><b class="o-vb">0.00 mL</b></div><div class="stat"><small>Acid left</small><b class="o-na">–</b></div><div class="stat"><small>Base added (moles)</small><b class="o-nb">0</b></div></div>
      <div class="kgraphbox"><b class="note">Titration curve: pH against volume of NaOH added</b><canvas class="kgraph" aria-label="Titration curve"></canvas></div>
      <form class="row unkform" hidden><label style="flex:1"><b>Your answer: acid concentration</b><input class="unk" type="number" step="0.001" min="0" max="2" placeholder="e.g. 0.350" inputmode="decimal"></label><button class="btn y">Check</button></form>
      <div class="out msg" aria-live="polite"></div>` });
    const g = k => $('.' + k, el);
    let view = 0; kit.views(el, ['Lab bench', 'Particle view'], v => view = v);
    const log = kit.logger(el, ['Base added (mL)', 'pH', 'Indicator colour'], { name: 'titration' });
    let ripples = [], lastCol = null, vb = 0, rate = 0, curve = [], lastLog = -1, unknown = null, overshot = false, slowNear = false, spin = 0, drops = [], seen = {};
    const weak = () => g('acid').value === 'w', ca = () => unknown ?? +g('ca').value, veq = () => ca() * VA / CB;
    const ind = () => IND[g('ind').value];
    const colorAt = ph => { const I = ind(), t = clamp((ph - I.lo) / (I.hi - I.lo), 0, 1); return mix(I.a, I.b, t); };
    const colName = ph => { const I = ind(); return ph < I.lo ? I.from : ph > I.hi ? I.to : 'changing'; };
    const setTap = r => { rate = r; el.querySelectorAll('.tap button').forEach(b => b.classList.toggle('on', +b.dataset.r === r)); };
    el.querySelectorAll('.tap button').forEach(b => b.onclick = () => setTap(+b.dataset.r));
    // hold the tap on the burette to pour; let go and it closes
    const hand = kit.grab($('.fig canvas', el), { tap: { down() { setTap(0.6); STEM.markTried('titration-lab'); }, up() { setTap(0); } } }, 'Hold to pour');
    const restart = () => { vb = 0; curve = [[0, pHof(weak(), ca(), 0)]]; lastLog = -1; overshot = false; drops = []; setTap(0); msg(); };
    const msg = (t) => { $('.msg', el).innerHTML = `<p>${t || (unknown != null ? 'Unknown acid! Titrate it with 0.200 M NaOH, find the equivalence volume, then work out its concentration: C<sub>acid</sub> = 0.200 × V<sub>base</sub> ÷ 10.0 mL.' : `10.0 mL of ${weak() ? 'ethanoic acid' : 'hydrochloric acid'} in the flask, 0.200 M NaOH in the burette. Open the tap slowly and watch the indicator.`)}</p>`; };
    g('acid').onchange = () => { restart(); };
    g('ca').addEventListener('input', () => { $('.cav', el).textContent = (+g('ca').value).toFixed(2) + ' M'; restart(); });
    g('ind').onchange = () => {};
    $('.refill', el).onclick = restart;
    const addVol = v => { const before = vb; vb = clamp(vb + v, 0, 50); curve.push([vb, pHof(weak(), ca(), vb)]); if (Math.floor(vb / 0.5) !== Math.floor(before / 0.5) || v <= 0.11) autolog(); drops.push({ y: 0, v: 0 }); };
    const autolog = () => { if (Math.abs(vb - lastLog) < 0.05) return; lastLog = vb; const ph = pHof(weak(), ca(), vb); log.add([vb.toFixed(2), ph.toFixed(2), colName(ph)]); };
    $('.drop', el).onclick = () => { if (vb >= 50) return; addVol(0.1); };
    $('.rec', el).onclick = () => { lastLog = -1; autolog(); };
    el.querySelectorAll('.presets button').forEach(b => b.onclick = () => {
      const k = b.dataset.p; unknown = null; $('.unkform', el).hidden = true; $('.cawrap', el).hidden = false;
      if (k === 'ss') { g('acid').value = 's'; g('ca').value = 0.2; g('ind').value = 'php'; }
      if (k === 'ws') { g('acid').value = 'w'; g('ca').value = 0.2; g('ind').value = 'php'; }
      if (k === 'unk') { g('acid').value = 's'; unknown = Math.round((0.15 + Math.random() * 0.65) * 1000) / 1000; $('.unkform', el).hidden = false; $('.cawrap', el).hidden = true; g('ind').value = 'php'; }
      $('.cav', el).textContent = (+g('ca').value).toFixed(2) + ' M'; restart();
    });
    $('.unkform', el).onsubmit = e => { e.preventDefault(); const v = +g('unk').value; if (!v) return;
      const ok = Math.abs(v - unknown) / unknown <= 0.03; unkSolved = unkSolved || ok;
      msg(ok ? `✓ Correct! The acid was ${unknown.toFixed(3)} M. You found V<sub>eq</sub> ≈ ${veq().toFixed(2)} mL.` : `Not quite. Check your equivalence volume (where the pH jumps) and use C = 0.200 × V ÷ 10.0.`); };
    let unkSolved = false;
    const mis = kit.missions(el, [
      { id: 'eq', title: 'Hit the equivalence point (±0.2 mL)', hint: 'Close the tap exactly where the indicator changes for good. Use single drops near the end.', check: s => s.rate === 0 && s.vb > 1 && Math.abs(s.vb - s.veq) <= 0.2 },
      { id: 'unk', title: 'Find the concentration of an unknown acid', hint: 'Press “Unknown acid”, titrate, then type your answer below.', check: () => unkSolved },
      { id: 'ind', title: 'Test three indicators', hint: 'See each indicator in both of its colours. Which changes at the right pH for this titration?', check: () => Object.keys(IND).every(k => seen[k] && seen[k].size >= 2) }
    ], 'titration-lab');
    restart();
    const parts = Array.from({ length: 90 }, () => ({ x: Math.random(), y: Math.random(), vx: (Math.random() - .5) * .2, vy: (Math.random() - .5) * .2, k: 0, flash: 0 }));
    return { frame(dt) {
      if (rate > 0 && vb < 50) { const before = vb; vb = Math.min(50, vb + rate * dt); curve.push([vb, pHof(weak(), ca(), vb)]); if (Math.floor(vb / 0.5) !== Math.floor(before / 0.5)) autolog(); if (Math.random() < rate * dt * 8) drops.push({ y: 0, v: 0 }); }
      const ph = pHof(weak(), ca(), vb), V = veq();
      if (vb > V + 0.5 && !overshot && rate > 1) { overshot = true; }
      if (vb < V) overshot = false;
      kit.warn(el, overshot ? '<b>Titration overshot!</b> The fast stream went past the equivalence point. Near the end, switch to single drops: one drop can change the pH by several units. Press “Refill and restart” and try again.' : null);
      const I = g('ind').value; seen[I] = seen[I] || new Set(); seen[I].add(ph < IND[I].lo ? 'a' : ph > IND[I].hi ? 'b' : 'm');
      mis.check({ vb, veq: V, rate });
      $('.o-ph', el).textContent = ph.toFixed(2); $('.o-vb', el).textContent = vb.toFixed(2) + ' mL';
      const nA = ca() * VA / 1000, nB = CB * vb / 1000; $('.o-na', el).textContent = Math.max(0, (nA - nB) * 1000).toFixed(2) + ' mmol'; $('.o-nb', el).textContent = (nB * 1000).toFixed(2) + ' mmol';
      const col = colorAt(ph);
      const cv = $('.fig canvas', el), { c, w, h: full } = fit(cv); c.clearRect(0, 0, w, full); c.fillStyle = T.card; c.fillRect(0, 0, w, full);
      const H = view === 0 ? Math.min(full, (full - 42) / .89) : full;   // the bench leaves room for the caption under the flask on a low screen
      if (view === 0) {
        const bx = w * .42, top = H * .05, bh = H * .5, bw = 18;
        // stand
        c.fillStyle = T.mut; c.fillRect(w * .2, top, 6, H * .88); c.fillRect(w * .14, H * .93, w * .5, 8); c.fillRect(w * .2, top + 30, bx - w * .2, 4);
        // burette
        c.fillStyle = 'rgba(200,220,255,.35)'; c.fillRect(bx - bw / 2, top, bw, bh);
        const level = top + bh * (vb / 50); c.fillStyle = 'rgba(120,170,255,.55)'; c.fillRect(bx - bw / 2, level, bw, top + bh - level);
        c.strokeStyle = T.ink; c.lineWidth = 1.5; c.strokeRect(bx - bw / 2, top, bw, bh);
        c.fillStyle = T.mut; c.font = '10px system-ui,sans-serif'; c.textAlign = 'right';
        for (let m = 0; m <= 50; m += 5) { const y = top + bh * m / 50; c.fillRect(bx - bw / 2, y, m % 10 ? 5 : 9, 1); if (m % 10 === 0) c.fillText(m, bx - bw / 2 - 4, y + 3); }
        c.fillStyle = T.ink; c.fillRect(bx - 3, top + bh, 6, 22); c.save(); c.translate(bx, top + bh + 10); c.rotate(rate > 0 ? 0 : Math.PI / 2); c.fillStyle = rate > 1 ? '#d64535' : rate > 0 ? '#e9a400' : T.mut; c.fillRect(-12, -3, 24, 6); c.restore(); hand.at('tap', bx, top + bh + 10, 11);
        c.textAlign = 'left'; c.fillStyle = T.ink; c.font = '12px system-ui,sans-serif'; c.fillText('NaOH 0.200 M', bx + 16, top + 14); c.fillText('Reading: ' + vb.toFixed(2) + ' mL', bx + 16, top + 30);
        // flask
        const fx = bx, fy = H * .62, fw = Math.min(170, w * .3), fh = H * .27;
        const flask = () => { c.beginPath(); c.moveTo(fx - 14, fy); c.lineTo(fx - 14, fy + fh * .3); c.lineTo(fx - fw / 2, fy + fh); c.lineTo(fx + fw / 2, fy + fh); c.lineTo(fx + 14, fy + fh * .3); c.lineTo(fx + 14, fy); c.closePath(); };
        const lvl = fy + fh * (0.62 - Math.min(.2, vb / 250));
        c.save(); flask(); c.clip();
        c.fillStyle = 'rgba(190,215,245,.45)'; c.fillRect(fx - fw / 2, lvl, fw, fh);
        c.fillStyle = `rgba(${col[0]},${col[1]},${col[2]},${col[3]})`; c.fillRect(fx - fw / 2, lvl, fw, fh);
        spin += dt * 9; c.strokeStyle = 'rgba(255,255,255,.6)'; c.lineWidth = 2; c.beginPath(); c.ellipse(fx, fy + fh * .8, fw * .22, 6, 0, spin % 6.28, spin % 6.28 + 2); c.stroke(); c.restore();
        flask(); c.strokeStyle = T.ink; c.lineWidth = 2; c.stroke();
        c.fillStyle = 'rgba(255,255,255,.25)'; c.fillRect(fx - 10, fy - 4, 20, 4);
        // drops
        drops = drops.filter(d => { d.v += 900 * dt; d.y += d.v * dt; const y = top + bh + 24 + d.y; c.fillStyle = 'rgba(120,170,255,.9)'; c.beginPath(); c.arc(bx, y, 3, 0, 7); c.fill(); if (y >= lvl) { ripples.push({ x: bx, y: lvl, r: 2, a: 1 }); if (STEM.sound) STEM.sound.play('drip', 90); } return y < lvl; });
        // ripples where drops land, and a short colour flash that fades as the stirrer mixes it in
        ripples = ripples.filter(r => { r.r += 60 * dt; r.a -= 1.6 * dt; if (r.a <= 0) return false; c.strokeStyle = `rgba(255,255,255,${r.a * .8})`; c.lineWidth = 1.5; c.beginPath(); c.ellipse(r.x, r.y + 2, r.r, r.r * .3, 0, 0, 7); c.stroke(); if (r.r < 18) { c.fillStyle = `rgba(${col[0]},${col[1]},${col[2]},${Math.min(.9, col[3] + .35) * r.a})`; c.beginPath(); c.ellipse(r.x, r.y + 10, r.r * 1.4, 8, 0, 0, 7); c.fill(); } return true; });
        { const cn = colName(ph); if (lastCol && cn !== lastCol && STEM.sound) STEM.sound.play('ding', 600); lastCol = cn; }
        // stirrer
        c.fillStyle = T.ink; c.fillRect(fx - fw / 2 - 10, fy + fh + 2, fw + 20, 16); c.fillStyle = '#2c9a59'; c.beginPath(); c.arc(fx + fw / 2 - 2, fy + fh + 10, 3, 0, 7); c.fill();
        c.save(); c.translate(fx, fy + fh - 6); c.rotate(spin); c.fillStyle = '#fff'; c.fillRect(-12, -2.5, 24, 5); c.restore();
        // pH meter
        const mx = w * .74, my = H * .5; c.fillStyle = '#1f2a44'; c.beginPath(); c.roundRect(mx, my, w * .2, 64, 8); c.fill();
        c.fillStyle = '#7CFC9a'; c.font = 'bold 26px ui-monospace,monospace'; c.textAlign = 'center'; c.fillText(ph.toFixed(2), mx + w * .1, my + 38); c.font = '10px system-ui'; c.fillStyle = '#9aa6bb'; c.fillText('pH meter', mx + w * .1, my + 56);
        c.strokeStyle = T.mut; c.lineWidth = 2; c.beginPath(); c.moveTo(mx, my + 32); c.quadraticCurveTo(fx + 30, my - 20, fx + 10, lvl + 10); c.stroke();
        c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'center'; c.fillText(`${(unknown != null ? '?' : ca().toFixed(2)) } M ${weak() ? 'CH₃COOH' : 'HCl'} + ${ind().name}`, fx, fy + fh + 36);
      } else {
        // particle view: H⁺ (red), OH⁻ (blue), water (grey), HA (purple, weak acid only)
        // particles show amounts: acid left, water made, and extra base (40 particles = all the acid at the start)
        const nA0 = ca() * VA, nBm = CB * vb, left = Math.max(0, nA0 - nBm) / nA0, extra = Math.min(1.2, Math.max(0, nBm - nA0) / nA0), made = Math.min(nA0, nBm) / nA0;
        const nHA = weak() ? Math.round(40 * left * .85) : 0, nH = Math.round(40 * left) - nHA + (left === 0 && ph < 7 ? 1 : 0), nOH = Math.round(40 * extra), nW = Math.round(8 + 34 * made);
        const want = []; for (let i = 0; i < 90; i++) want.push(i < nH ? 1 : i < nH + nOH ? 2 : i < nH + nOH + nHA ? 3 : i < nH + nOH + nHA + nW ? 0 : -1);
        parts.forEach((q, i) => { if (q.k !== want[i]) { if (q.k && !want[i]) q.flash = .6; q.k = want[i]; } q.vx += (Math.random() - .5) * dt; q.vy += (Math.random() - .5) * dt; q.vx *= .98; q.vy *= .98; q.x += q.vx * dt; q.y += q.vy * dt; if (q.x < .03 || q.x > .97) q.vx *= -1; if (q.y < .05 || q.y > .9) q.vy *= -1; q.x = clamp(q.x, .03, .97); q.y = clamp(q.y, .05, .9);
          const x = q.x * w, y = q.y * H, k = q.k;
          if (q.flash > 0) { q.flash -= dt; c.fillStyle = `rgba(242,183,5,${q.flash})`; c.beginPath(); c.arc(x, y, 12, 0, 7); c.fill(); }
          if (k === 1) { c.fillStyle = '#e5483a'; c.beginPath(); c.arc(x, y, 5, 0, 7); c.fill(); c.fillStyle = '#fff'; c.font = 'bold 8px system-ui'; c.textAlign = 'center'; c.fillText('+', x, y + 3); }
          else if (k === 2) { c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(x - 3, y, 5.5, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(x + 4, y - 2, 3, 0, 7); c.fill(); }
          else if (k === 3) { c.fillStyle = '#7a4fd6'; c.beginPath(); c.arc(x, y, 6.5, 0, 7); c.fill(); c.fillStyle = '#fff'; c.font = '8px system-ui'; c.textAlign = 'center'; c.fillText('HA', x, y + 3); }
          else if (k === 0) { c.fillStyle = 'rgba(140,150,170,.55)'; c.beginPath(); c.arc(x, y, 4.5, 0, 7); c.arc(x + 4, y + 3, 2.5, 0, 7); c.arc(x - 4, y + 3, 2.5, 0, 7); c.fill(); } });
        c.font = '12px system-ui,sans-serif'; c.textAlign = 'left'; let lx = 12; const ly = H - 12;
        [['#e5483a', 'H⁺'], ['#3d6fe6', 'OH⁻'], ['#8c96aa', 'H₂O'], ...(weak() ? [['#7a4fd6', 'CH₃COOH (HA, not split up)']] : [])].forEach(([cc, t]) => { c.fillStyle = cc; c.beginPath(); c.arc(lx + 5, ly - 4, 5, 0, 7); c.fill(); c.fillStyle = T.ink; c.fillText(t, lx + 14, ly); lx += c.measureText(t).width + 30; });
        c.fillStyle = T.ink; c.fillText(`H⁺ + OH⁻ → H₂O   (pH ${ph.toFixed(2)}: ${ph < 6.9 ? 'more H⁺' : ph > 7.1 ? 'more OH⁻' : 'neutral'})`, 12, 20);
      }
      if (view) hand.off('tap'); hand.draw(c);
      // curve
      const gc = $('.kgraph', el), G = fit(gc); G.c.clearRect(0, 0, G.w, G.h);
      const xmax = Math.max(10, Math.min(50, Math.ceil((Math.max(vb, unknown != null ? 10 : V * 1.6)) / 5) * 5));
      kit.plot(G.c, 36, 8, G.w - 46, G.h - 40, { xr: [0, xmax], yr: [0, 14], xl: 'NaOH added (mL)', yl: 'pH', yticks: 7, series: [{ pts: curve, color: '#e5483a', width: 2.5 }], marks: [{ x: vb, y: ph, color: '#1b3a8c', r: 4 }], vline: unknown == null && vb > V ? V : null });
    } };
  } });
})();
