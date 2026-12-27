/* Biology: enzyme catalysis and denaturation (catalase breaks down hydrogen peroxide: 2 H2O2 → 2 H2O + O2).
   Lab view: test tube in a water bath, oxygen bubbles. Molecule view: enzymes, substrates, active sites, unfolding. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const sig = x => 1 / (1 + Math.exp(-x));
const PH_COL = ['#e3262b', '#ef4d27', '#f57d20', '#f9a61a', '#f7cd16', '#d6d91c', '#8cc63f', '#3fae49', '#1aa06b', '#13999e', '#2172b8', '#3851a3', '#4a3b93', '#5d2c84'];
SIMS.push({ id: 'enzyme-lab', subject: 'biology', position: 0, title: 'Enzymes: catalysis and denaturation', level: 'Grade 10–12',
  blurb: 'Heat, cool and change the pH around catalase. Watch oxygen bubbles, zoom in to the molecules, and see the enzyme unfold when it gets too hot.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Lab view', 'Molecule view'], aria: 'Enzyme reaction chamber', panel: `
      <div class="row tight presets"><button type="button" class="btn ghost sm" data-p="body">Human body optimal</button><button type="button" class="btn ghost sm" data-p="ice">Ice bath</button><button type="button" class="btn ghost sm" data-p="boil">Boiling</button></div>
      ${slider('tp', 'Temperature', 0, 80, 1, 25, ' °C')}${slider('ph', 'pH', 1, 14, 0.1, 7, '')}${slider('su', 'Hydrogen peroxide (substrate)', 0, 100, 1, 50, ' %')}${slider('en', 'Catalase (enzyme)', 1, 5, 1, 2, '×')}
      <div class="stats"><div class="stat"><small>Oxygen bubbles</small><b class="o-rate">0 /s</b></div><div class="stat"><small>Active enzyme</small><b class="o-act">100%</b></div><div class="stat"><small>Denatured</small><b class="o-den">0%</b></div><div class="stat"><small>State</small><b class="o-st">Working</b></div></div>
      <div class="kgraphbox"><div class="row tight kgsel"><button type="button" class="btn sm on" data-g="T">Rate vs temperature</button><button type="button" class="btn sm ghost" data-g="pH">Rate vs pH</button></div><canvas class="kgraph" aria-label="Reaction rate graph"></canvas></div>
      <div class="row"><button type="button" class="btn y rec">Record trial</button><button type="button" class="btn ghost fresh">Fresh enzyme</button></div>
      <div class="out msg" aria-live="polite"><p>Catalase speeds up 2 H₂O₂ → 2 H₂O + O₂. Change one thing at a time and watch the bubbles.</p></div>` });
    const g = k => +$('.' + k, el).value;
    const units = { tp: ' °C', ph: '', su: ' %', en: '×' };
    const setv = (k, v) => { $('.' + k, el).value = v; $('.' + k + 'v', el).textContent = (+v).toFixed(k === 'ph' ? 1 : 0) + units[k]; };
    Object.keys(units).forEach(k => $('.' + k, el).addEventListener('input', () => setv(k, g(k))));
    const PRE = { body: { tp: 37, ph: 7, su: 70, en: 3 }, ice: { tp: 2, ph: 7, su: 70, en: 3 }, boil: { tp: 80, ph: 7, su: 70, en: 3 } };
    el.querySelectorAll('.presets button').forEach(b => b.onclick = () => Object.entries(PRE[b.dataset.p]).forEach(([k, v]) => setv(k, v)));
    let view = 0; kit.views(el, ['Lab view', 'Molecule view'], v => view = v);
    let gmode = 'T'; el.querySelectorAll('.kgsel button').forEach(b => b.onclick = () => { gmode = b.dataset.g; el.querySelectorAll('.kgsel button').forEach(x => { x.classList.toggle('on', x === b); x.classList.toggle('ghost', x !== b); }); });
    const log = kit.logger(el, ['Temp (°C)', 'pH', 'Substrate (%)', 'Enzyme', 'Rate (bubbles/s)', 'Active enzyme (%)'], { name: 'enzyme-trials' });
    const MAXR = 60;
    const fT = t => Math.pow(2, (Math.min(t, 40) - 37) / 10) * (t > 40 ? Math.exp(-(t - 40) / 25) : 1); // warmer = faster collisions
    const fP = p => Math.exp(-Math.pow((p - 7) / 1.9, 2));
    const harm = (t, p) => clamp(Math.max(sig((t - 54) / 2.2), sig((Math.abs(p - 7) - 4.6) / 0.35)), 0, 1); // how strongly bonds break
    const rateOf = (t, p, s, e, d) => MAXR * (e / 5) * fT(t) * fP(p) * (1 - d) * (s / (20 + s)) * 1.2;
    let den = 0, rate = 0, peak = 0;
    const mis = kit.missions(el, [
      { id: 'opt', title: 'Find the best temperature', hint: 'Fresh enzyme, pH near 7: which temperature gives the most bubbles? (Human body temperature)', check: s => s.t >= 35 && s.t <= 39 && s.p >= 6.5 && s.p <= 7.5 && s.d < 0.05 && s.rate > 5 },
      { id: 'max', title: 'Make the reaction as fast as you can', hint: 'Use pH, substrate and enzyme amount too. Reach at least 85% of the top speed.', check: s => s.rate >= 0.85 * rateOf(37, 7, 100, 5, 0) },
      { id: 'den', title: 'Denature the enzyme and watch the reaction stop', hint: 'Heat above 55 °C, or use very strong acid or base. Then cool it down again: does it come back?', check: s => s.d > 0.85 && s.rate < 1 }
    ], 'enzyme-lab');
    $('.rec', el).onclick = () => log.add([g('tp'), g('ph').toFixed(1), g('su'), g('en') + '×', rate.toFixed(1), Math.round((1 - den) * 100)]);
    $('.fresh', el).onclick = () => { den = 0; mols.forEach(m => { m.unf = 0; }); };
    // molecules for the micro view
    const mols = Array.from({ length: 10 }, (_, i) => ({ x: Math.random(), y: Math.random(), a: Math.random() * 6, unf: 0, busy: 0, vx: 0, vy: 0, i }));
    const subs = Array.from({ length: 70 }, () => ({ x: Math.random(), y: Math.random(), vx: 0, vy: 0 }));
    let o2 = [], bubbles = [], acc = 0, lastMsg = '';
    return { frame(dt) {
      const t = g('tp'), p = g('ph'), s = g('su'), e = g('en');
      const h = harm(t, p); if (h > den) den = Math.min(1, den + (h - den) * dt * 0.8); // unfolding is not undone by cooling
      rate = rateOf(t, p, s, e, den); peak = Math.max(peak, rate);
      $('.o-rate', el).textContent = rate.toFixed(1) + ' /s'; $('.o-act', el).textContent = Math.round((1 - den) * 100) + '%'; $('.o-den', el).textContent = Math.round(den * 100) + '%';
      $('.o-st', el).textContent = den > .6 ? 'Denatured' : t < 8 ? 'Very slow' : rate > MAXR * .55 ? 'Fast' : rate > 3 ? 'Working' : 'Slow';
      const why = den > .25 ? (t > 50 ? '<b>Protein denatured!</b> Heat makes the enzyme shake so hard that the hydrogen bonds holding its folded shape break. The active site loses its shape, so H₂O₂ no longer fits. Cooling down does not refold it: press “Fresh enzyme”.' : '<b>Protein denatured!</b> Extreme pH changes the charges on the enzyme’s amino acids. The ionic and hydrogen bonds that hold its shape break, so the active site is ruined.') : null;
      kit.warn(el, why);
      const msg = s === 0 ? 'No substrate: nothing to break down, so no bubbles.' : t < 8 && den < .2 ? 'Cold: molecules move slowly, so they meet the active site less often. The enzyme is not damaged; warm it up.' : den > .6 ? 'Almost no bubbles: the enzymes have lost their shape.' : rate > MAXR * .55 ? 'Lots of oxygen! Many enzyme–substrate collisions per second.' : 'Catalase speeds up 2 H₂O₂ → 2 H₂O + O₂. Change one thing at a time and watch the bubbles.';
      if (msg !== lastMsg) { $('.msg', el).innerHTML = `<p>${msg}</p>`; lastMsg = msg; }
      mis.check({ t, p, s, e, d: den, rate });
      const cv = $('.fig canvas', el), { c, w, h: H } = fit(cv); c.clearRect(0, 0, w, H);
      if (view === 0) {
        // water bath
        const bx = w * .18, bw = w * .64, by = H * .42, bh = H * .5, warm = clamp((t - 20) / 60, 0, 1), cold = clamp((20 - t) / 20, 0, 1);
        c.fillStyle = T.card; c.fillRect(0, 0, w, H);
        c.fillStyle = `rgba(${Math.round(80 + 170 * warm)},${Math.round(150 + 60 * cold - 60 * warm)},${Math.round(230 - 150 * warm)},.28)`; c.fillRect(bx, by, bw, bh);
        c.strokeStyle = T.mut; c.lineWidth = 2; c.strokeRect(bx, by, bw, bh);
        c.strokeStyle = `rgb(${Math.round(120 + 135 * warm)},${Math.round(80 - 40 * warm)},40)`; c.lineWidth = 3; c.beginPath(); for (let i = 0; i <= 20; i++) { const x = bx + 10 + i * (bw - 20) / 20; c.lineTo(x, by + bh - 10 - (i % 2) * 8); } c.stroke();
        if (cold > .5) { c.fillStyle = 'rgba(255,255,255,.7)'; for (let i = 0; i < 6; i++) c.fillRect(bx + 20 + i * bw / 6, by + 10 + (i % 3) * 14, 18, 14); }
        // tube
        const tx = w * .5, tw = Math.min(70, w * .12), ty = H * .12, th = H * .72;
        const foam = clamp(rate / MAXR, 0, 1);
        c.fillStyle = 'rgba(200,225,255,.55)'; c.beginPath(); c.roundRect(tx - tw / 2, ty + th * .42, tw, th * .58, [0, 0, tw / 2, tw / 2]); c.fill();
        c.fillStyle = 'rgba(255,255,255,.85)'; c.fillRect(tx - tw / 2 + 2, ty + th * .42 - foam * th * .35, tw - 4, foam * th * .35);
        c.strokeStyle = T.ink; c.lineWidth = 2.5; c.beginPath(); c.moveTo(tx - tw / 2, ty); c.lineTo(tx - tw / 2, ty + th - tw / 2); c.arc(tx, ty + th - tw / 2, tw / 2, Math.PI, 0, true); c.lineTo(tx + tw / 2, ty); c.stroke();
        // bubbles
        acc += rate * dt * 0.8; while (acc > 1) { acc--; bubbles.push({ x: tx + (Math.random() - .5) * (tw - 14), y: ty + th - 12, r: 2 + Math.random() * 4, v: 30 + Math.random() * 40 }); }
        c.strokeStyle = 'rgba(40,90,170,.7)'; c.lineWidth = 1.2;
        bubbles = bubbles.filter(b => { b.y -= b.v * dt; b.x += Math.sin(b.y / 9) * .3; c.beginPath(); c.arc(b.x, b.y, b.r, 0, 7); c.stroke(); return b.y > ty + th * .42 - foam * th * .35; });
        // pH drop indicator + thermometer
        const ix = w * .84, iy = H * .18; c.fillStyle = PH_COL[clamp(Math.round(p) - 1, 0, 13)]; c.beginPath(); c.arc(ix, iy + 40, 14, 0, 7); c.fill(); c.fillStyle = T.ink; c.font = '12px system-ui,sans-serif'; c.textAlign = 'center'; c.fillText('pH ' + p.toFixed(1), ix, iy + 72);
        c.beginPath(); c.moveTo(ix - 6, iy); c.lineTo(ix + 6, iy); c.lineTo(ix + 3, iy + 22); c.lineTo(ix - 3, iy + 22); c.closePath(); c.strokeStyle = T.mut; c.stroke();
        const thx = w * .1, thy = H * .1, thh = H * .7; c.strokeStyle = T.ink; c.lineWidth = 2; c.strokeRect(thx - 5, thy, 10, thh); c.fillStyle = t > 54 ? '#d64535' : '#e5483a'; c.fillRect(thx - 3, thy + thh * (1 - t / 80), 6, thh * t / 80); c.beginPath(); c.arc(thx, thy + thh + 8, 9, 0, 7); c.fill();
        c.fillStyle = T.ink; c.textAlign = 'left'; c.fillText(t + ' °C', thx + 12, thy + thh * (1 - t / 80) + 4);
        c.fillStyle = T.mut; c.fillText('Water bath', bx + 8, by + bh - 20); c.textAlign = 'center'; c.fillText('H₂O₂ + catalase', tx, ty - 6);
      } else {
        // molecule view
        c.fillStyle = T.card; c.fillRect(0, 0, w, H);
        const speed = 0.04 + 0.22 * Math.sqrt(Math.max(1, t + 273) / 310) * (0.3 + t / 60);
        const nE = 3 + e * 2, R = Math.min(w, H) * .055;
        const nS = Math.round(10 + s * .6);
        subs.forEach((q, i) => { if (i >= nS) return; q.vx += (Math.random() - .5) * speed * dt * 6; q.vy += (Math.random() - .5) * speed * dt * 6; q.vx *= .96; q.vy *= .96; q.x += q.vx * dt * 3; q.y += q.vy * dt * 3; if (q.x < 0 || q.x > 1) q.vx *= -1; if (q.y < 0 || q.y > 1) q.vy *= -1; q.x = clamp(q.x, 0, 1); q.y = clamp(q.y, 0, 1); });
        mols.forEach((m, i) => {
          if (i >= nE) return;
          m.unf += ((den > 0 ? (i / nE < den ? 1 : 0) : 0) - m.unf) * dt * 1.5;
          m.x += Math.sin(performance.now() / 1500 + i) * .0006; m.a += dt * .3 * (i % 2 ? 1 : -1);
          const X = .1 + (m.i % 5) * .2, Y = .25 + Math.floor(m.i / 5) * .5, ex = (X + (m.x - .5) * .06) * w, ey = (Y + (m.y - .5) * .1) * H;
          if (m.unf < .5) {
            // folded enzyme with active-site notch
            c.save(); c.translate(ex, ey); c.rotate(m.a); c.fillStyle = m.busy > 0 ? '#2c9a59' : '#3d8a5a'; c.globalAlpha = 1 - m.unf;
            c.beginPath(); for (let k = 0; k <= 40; k++) { const ang = k / 40 * Math.PI * 2, notch = Math.abs(ang - Math.PI * .1) < .45 ? .45 : 1; const rr = R * (1 + .08 * Math.sin(ang * 5)) * notch; c.lineTo(Math.cos(ang) * rr, Math.sin(ang) * rr); } c.closePath(); c.fill();
            c.fillStyle = '#fff'; c.globalAlpha = .9; c.font = '10px system-ui'; c.textAlign = 'center'; c.fillText(m.busy > 0 ? 'ES' : 'E', 0, 4); c.restore();
            // catch nearby substrate
            if (m.busy > 0) m.busy -= dt; else {
              const site = { x: ex + Math.cos(m.a + Math.PI * .1) * R * .7, y: ey + Math.sin(m.a + Math.PI * .1) * R * .7 };
              for (let k = 0; k < nS; k++) { const q = subs[k]; if (Math.hypot(q.x * w - site.x, q.y * H - site.y) < R * .6 && Math.random() < fT(t) * fP(p) * (1 - m.unf) * .6) { m.busy = .35; q.x = Math.random(); q.y = Math.random(); o2.push({ x: site.x, y: site.y, life: 1.2 }); break; } }
            }
          } else {
            // unfolded chain
            c.strokeStyle = '#8a6d3b'; c.lineWidth = 3; c.beginPath(); for (let k = 0; k <= 30; k++) { const xx = ex - R * 1.6 + k * R * 3.2 / 30, yy = ey + Math.sin(k * .9 + performance.now() / 400 + i) * R * .45; k ? c.lineTo(xx, yy) : c.moveTo(xx, yy); } c.stroke();
          }
        });
        subs.forEach((q, i) => { if (i >= nS) return; const x = q.x * w, y = q.y * H; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(x - 3, y, 3.2, 0, 7); c.arc(x + 3, y, 3.2, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(x - 7, y - 3, 1.8, 0, 7); c.arc(x + 7, y + 3, 1.8, 0, 7); c.fill(); });
        o2 = o2.filter(b => { b.life -= dt; b.y -= 40 * dt; c.fillStyle = `rgba(61,111,230,${b.life})`; c.beginPath(); c.arc(b.x - 3, b.y, 3, 0, 7); c.arc(b.x + 3, b.y, 3, 0, 7); c.fill(); return b.life > 0; });
        c.font = '12px system-ui,sans-serif'; c.textAlign = 'left'; let lx = 12; const ly = H - 12;
        [['#e5483a', 'H₂O₂ (substrate)'], ['#3d6fe6', 'O₂ released'], ['#2c9a59', 'Enzyme (E), ES = enzyme with substrate'], ['#8a6d3b', 'Unfolded enzyme']].forEach(([col, txt]) => { c.fillStyle = col; c.beginPath(); c.arc(lx + 5, ly - 4, 5, 0, 7); c.fill(); c.fillStyle = T.ink; c.fillText(txt, lx + 14, ly); lx += c.measureText(txt).width + 32; });
      }
      // graph
      const gc = $('.kgraph', el), G = fit(gc), gw = G.w, gh = G.h; G.c.clearRect(0, 0, gw, gh);
      const pts = [];
      if (gmode === 'T') for (let x = 0; x <= 80; x += 1) pts.push([x, rateOf(x, p, s, e, harm(x, p))]);
      else for (let x = 1; x <= 14; x += .1) pts.push([x, rateOf(t, x, s, e, harm(t, x))]);
      kit.plot(G.c, 40, 8, gw - 50, gh - 40, { xr: gmode === 'T' ? [0, 80] : [1, 14], yr: [0, MAXR * 1.25], xl: gmode === 'T' ? 'Temperature (°C)' : 'pH', yl: 'Bubbles/s', series: [{ pts, color: '#2c9a59', width: 2.5 }], marks: [{ x: gmode === 'T' ? t : p, y: rate, color: den > .5 ? '#d64535' : '#1b3a8c', r: 5, label: 'now' }] });
    } };
  } });
})();
