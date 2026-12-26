/* Physics: projectile range on Earth, the Moon and Mars, with optional air resistance.
   Range view (cannon, target, trails, wind) and Vector & energy view (vx, vy, drag arrows, kinetic and potential energy). */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const WORLDS = { earth: { name: 'Earth', g: 9.81, rho: 1.2, sky: '#cfe3ff', ground: '#6aa84f' }, moon: { name: 'Moon', g: 1.62, rho: 0, sky: '#20232b', ground: '#9a9a9a' }, mars: { name: 'Mars', g: 3.72, rho: 0.02, sky: '#e9b48a', ground: '#b5562f' } };
const COLORS = ['#e5483a', '#3d6fe6', '#2c9a59', '#e9a400', '#7a4fd6', '#0e8a8a', '#be185d'];
SIMS.push({ id: 'projectile-motion', subject: 'physics', title: 'Projectile range: Earth, Moon and Mars', level: 'Grade 9–12',
  blurb: 'Aim a cannon, switch planets and air resistance, and see velocity and energy as the ball flies. Log every shot and hit the targets.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Range view', 'Vectors and energy'], aria: 'Firing range', panel: `
      <div class="row tight presets">${Object.entries(WORLDS).map(([k, w]) => `<button type="button" class="btn sm ${k === 'earth' ? 'y' : 'ghost'}" data-w="${k}">${w.name} ${w.g} m/s²</button>`).join('')}</div>
      ${slider('ang', 'Launch angle', 0, 90, 1, 45, '°')}${slider('spd', 'Launch speed', 5, 50, 0.1, 20, ' m/s')}${slider('ms', 'Ball mass', 1, 20, 1, 5, ' kg')}${slider('tg', 'Target distance', 10, 200, 1, 75, ' m')}
      <div class="checks"><label><input type="checkbox" class="drag"> Air resistance</label><label><input type="checkbox" class="slow"> Slow motion (0.25×)</label></div>
      <div class="row"><button type="button" class="btn y fire">Fire</button><button type="button" class="btn ghost lg">Log shot</button><button type="button" class="btn ghost clr">Clear paths</button></div>
      <div class="stats"><div class="stat"><small>Time</small><b class="o-t">0.00 s</b></div><div class="stat"><small>Distance x</small><b class="o-x">0.0 m</b></div><div class="stat"><small>Height y</small><b class="o-y">0.0 m</b></div><div class="stat"><small>Highest point</small><b class="o-h">–</b></div></div>
      <div class="kgraphbox"><b class="note">Height against distance (every shot)</b><canvas class="kgraph" aria-label="Trajectory graph"></canvas></div>
      <div class="out msg" aria-live="polite"><p>Predict first, then fire. Which angle sends the ball furthest?</p></div>` });
    const g = k => +$('.' + k, el).value, U = { ang: '°', spd: ' m/s', ms: ' kg', tg: ' m' };
    Object.keys(U).forEach(k => $('.' + k, el).addEventListener('input', () => { $('.' + k + 'v', el).textContent = (k === 'spd' ? g(k).toFixed(1) : g(k)) + U[k]; }));
    let world = 'earth', view = 0; kit.views(el, ['Range view', 'Vectors and energy'], v => view = v);
    el.querySelectorAll('.presets button').forEach(b => b.onclick = () => { world = b.dataset.w; el.querySelectorAll('.presets button').forEach(x => { x.classList.toggle('y', x === b); x.classList.toggle('ghost', x !== b); }); });
    const log = kit.logger(el, ['Angle (°)', 'Speed (m/s)', 'Planet', 'g (m/s²)', 'Mass (kg)', 'Air', 'Max height (m)', 'Range (m)', 'Flight time (s)', 'Target hit'], { name: 'projectile-shots' });
    let dust = [], puffT = 0, trails = [], ball = null, last = null, hits = 0, flags = {};
    const radius = m => Math.cbrt(3 * m / (4 * Math.PI * 7800)); // iron ball
    const kdrag = (m, W) => $('.drag', el).checked ? 0.5 * W.rho * 0.47 * Math.PI * radius(m) ** 2 / m : 0;
    const mis = kit.missions(el, [
      { id: 'e45', title: 'Hit the target at 75 m with a 45° launch', hint: 'Earth, no air resistance. Only change the speed. (Range = v² ÷ g at 45°.)', check: () => flags.e45 },
      { id: 'mars', title: 'Hit the same 75 m target on Mars', hint: 'g on Mars is 3.72 m/s². Do you need more or less speed?', check: () => flags.mars },
      { id: 'air', title: 'Hit a target with air resistance on', hint: 'On Earth, drag makes the ball fall short. A heavier ball feels less drag.', check: () => flags.air }
    ], 'projectile-motion');
    $('.fire', el).onclick = () => {
      if (ball) return;
      const a = g('ang') * Math.PI / 180, v = g('spd'), W = WORLDS[world];
      ball = { x: 0, y: 0, vx: v * Math.cos(a), vy: v * Math.sin(a), t: 0, maxH: 0, pts: [[0, 0]], col: COLORS[trails.length % COLORS.length], ang: g('ang'), v, world, m: g('ms'), k: kdrag(g('ms'), W), air: $('.drag', el).checked, target: g('tg') };
      STEM.markTried('projectile-motion'); puffT = .35; if (STEM.sound) STEM.sound.play('whoosh');
    };
    $('.lg', el).onclick = () => { if (!last) { STEM.ui.toast('Fire a shot first'); return; } const L = last; log.add([L.ang, L.v.toFixed(1), WORLDS[L.world].name, WORLDS[L.world].g, L.m, L.air ? 'on' : 'off', L.maxH.toFixed(1), L.R.toFixed(1), L.t.toFixed(2), L.hit ? 'yes' : 'no']); };
    $('.clr', el).onclick = () => { trails = []; };
    // one pull on the arrow sets angle and speed together; the flag can be carried to a new distance
    let geo = null, held = null;
    const hand = kit.grab($('.fig canvas', el), {
      aim: { move(x, y) { const dx = x - geo.x0, dy = geo.y0 - y; kit.put(el, 'ang', clamp(Math.atan2(dy, Math.max(dx, 0.01)) * 180 / Math.PI, 0, 90)); kit.put(el, 'spd', (Math.hypot(dx, dy) - 44) / 2.4); } },
      flag: { down() { held = geo.xmax; }, move(x) { kit.put(el, 'tg', (x - geo.L) / geo.sc); }, up() { held = null; } }
    });
    let windT = 0; const wind = Array.from({ length: 40 }, () => ({ x: Math.random(), y: Math.random() }));
    return { frame(dt) {
      const W = WORLDS[world], ang = g('ang'), spd = g('spd');
      kit.warn(el, ang === 0 ? '<b>Misfire:</b> at 0° the ball leaves along the ground and never rises: its time in the air is zero. Raise the barrel.' : spd > 45 ? '<b>Barrel stress:</b> above 45 m/s a real school cannon would be unsafe. In the simulation it still fires, so you can explore.' : null);
      // move the ball (many small steps, so drag is accurate)
      if (ball) {
        const slow = $('.slow', el).checked ? 0.25 : 1, ideal = 2 * ball.vy / W.g, scale = slow * Math.max(1, ideal / 3.5);
        let left = dt * scale; const h = 1 / 400;
        while (left > 0 && ball) {
          const s = Math.min(h, left); left -= s;
          const v = Math.hypot(ball.vx, ball.vy), ax = -ball.k * v * ball.vx, ay = -W.g - ball.k * v * ball.vy;
          ball.vx += ax * s; ball.vy += ay * s; ball.x += ball.vx * s; ball.y += ball.vy * s; ball.t += s; ball.maxH = Math.max(ball.maxH, ball.y);
          if (ball.pts.length < 2000 && (ball.pts.length < 2 || Math.hypot(ball.x - ball.pts[ball.pts.length - 1][0], ball.y - ball.pts[ball.pts.length - 1][1]) > .3)) ball.pts.push([ball.x, ball.y]);
          if (ball.y < 0 && ball.t > 0.001 || ball.t > 200) {
            const R = ball.x, hit = Math.abs(R - ball.target) <= 2; ball.pts.push([R, 0]);
            last = { ...ball, R, hit }; trails.push({ pts: ball.pts, col: ball.col, R, ang: ball.ang });
            for (let k = 0; k < 16; k++) { const a = Math.PI * (0.1 + 0.8 * Math.random()); dust.push({ x: R, y: 0, vx: Math.cos(a) * (2 + Math.random() * 6), vy: Math.sin(a) * (2 + Math.random() * 6), t: 0 }); }
            if (STEM.sound) STEM.sound.play(hit ? 'ding' : 'thud');
            if (hit) { hits++; if (ball.world === 'earth' && !ball.air && ball.ang === 45 && ball.target === 75) flags.e45 = 1; if (ball.world === 'mars' && ball.target === 75) flags.mars = 1; if (ball.air && ball.world === 'earth') flags.air = 1; }
            const off = R - ball.target;
            $('.msg', el).innerHTML = hit ? `<p class="eq">🎯 Hit! Landed at ${R.toFixed(1)} m</p><p>Flight time ${ball.t.toFixed(2)} s, highest point ${ball.maxH.toFixed(1)} m. Press “Log shot” to keep it.</p>`
              : `<p class="eq">Landed at ${R.toFixed(1)} m: ${off > 0 ? 'too far' : 'too short'} by ${Math.abs(off).toFixed(1)} m</p><p>${ball.air ? 'Air resistance took energy away, so the ball fell shorter and steeper than the ideal parabola.' : `Ideal range = v²·sin(2θ) ÷ g = ${(ball.v ** 2 * Math.sin(2 * ball.ang * Math.PI / 180) / W.g).toFixed(1)} m.`}</p>`;
            ball = null;
          }
        }
      }
      mis.check({});
      const cur = ball || last;
      $('.o-t', el).textContent = (cur ? cur.t : 0).toFixed(2) + ' s'; $('.o-x', el).textContent = (cur ? cur.x : 0).toFixed(1) + ' m'; $('.o-y', el).textContent = Math.max(0, cur ? cur.y : 0).toFixed(1) + ' m'; $('.o-h', el).textContent = cur ? cur.maxH.toFixed(1) + ' m' : '–';
      // ---- draw the range
      const cv = $('.fig canvas', el), { c, w, h: H } = fit(cv);
      const ideal = spd * spd / W.g, xmax = held || Math.max(g('tg') * 1.25, Math.min(ideal * 1.1, 400), ...trails.map(t => t.R * 1.08), 20);
      const L = 40, B = H - 40, sc = Math.min((w - L - 20) / xmax, (B - 30) / Math.max(10, xmax * 0.55)), X = x => L + x * sc, Y = y => B - y * sc;
      const sky = c.createLinearGradient(0, 0, 0, B); sky.addColorStop(0, W.sky); sky.addColorStop(1, view ? T.card : '#ffffff'); c.fillStyle = view ? T.card : sky; c.fillRect(0, 0, w, H);
      c.fillStyle = W.ground; c.fillRect(0, B, w, H - B); c.fillStyle = 'rgba(0,0,0,.08)'; for (let x = 0; x < w; x += 14) c.fillRect(x, B + 6 + (x % 28 ? 6 : 0), 6, 2);
      c.fillStyle = view ? T.mut : '#1f2937'; c.font = '11px system-ui,sans-serif'; c.textAlign = 'center';
      const step = xmax > 250 ? 50 : xmax > 100 ? 20 : xmax > 40 ? 10 : 5; for (let x = 0; x <= xmax; x += step) { c.fillRect(X(x), B, 1, 6); c.fillText(x + ' m', X(x), B + 20); }
      if (W.rho > 0 && $('.drag', el).checked && !view) { windT += dt; c.strokeStyle = 'rgba(255,255,255,.7)'; c.lineWidth = 1; wind.forEach(p => { p.x -= dt * .08 * (W.rho / 1.2 + .2); if (p.x < 0) p.x = 1; const x = p.x * w, y = p.y * B * .9; c.beginPath(); c.moveTo(x, y); c.lineTo(x + 14, y); c.stroke(); }); }
      // target
      const tx = X(g('tg')); c.fillStyle = '#d64535'; c.fillRect(tx - 2 * sc, B - 3, 4 * sc, 6); c.fillRect(tx - 1, B - 34, 2, 34); c.beginPath(); c.moveTo(tx + 1, B - 34); c.lineTo(tx + 20, B - 27); c.lineTo(tx + 1, B - 20); c.fill();
      c.fillStyle = view ? T.ink : '#1f2937'; c.fillText(g('tg') + ' m', tx, B - 40);
      geo = { L, sc, xmax, x0: X(0), y0: B - 6 }; if (ball) hand.off('aim'); else hand.at('aim', X(0) + Math.cos(ang * Math.PI / 180) * (44 + spd * 2.4), B - 6 - Math.sin(ang * Math.PI / 180) * (44 + spd * 2.4), 9);
      if (!view) hand.at('flag', tx + 9, B - 27, 11); else hand.off('flag');
      // cannon
      c.save(); c.translate(X(0), B - 6); c.rotate(-ang * Math.PI / 180); c.fillStyle = '#374151'; c.beginPath(); c.roundRect(-6, -7, 40, 14, 5); c.fill(); c.restore();
      c.fillStyle = '#1f2937'; c.beginPath(); c.arc(X(0), B - 4, 11, 0, 7); c.fill();
      // trails
      trails.forEach(t => { c.strokeStyle = t.col; c.lineWidth = 2.2; c.globalAlpha = .85; c.beginPath(); t.pts.forEach((p, i) => i ? c.lineTo(X(p[0]), Y(p[1])) : c.moveTo(X(p[0]), Y(p[1]))); c.stroke(); c.globalAlpha = 1; });
      // strobe dots along each path (like a long-exposure photo), the launch puff and landing dust
      trails.concat(ball ? [{ pts: ball.pts, col: ball.col }] : []).forEach(t => { c.fillStyle = t.col; const step = Math.max(4, Math.floor(t.pts.length / 18)); for (let i = 0; i < t.pts.length; i += step) { c.globalAlpha = .55; c.beginPath(); c.arc(X(t.pts[i][0]), Y(t.pts[i][1]), 3, 0, 7); c.fill(); } c.globalAlpha = 1; });
      if (puffT > 0) { puffT -= dt; const k = 1 - puffT / .35; c.fillStyle = `rgba(160,160,170,${.5 * (1 - k)})`; for (let i = 0; i < 4; i++) { c.beginPath(); c.arc(X(0) + 14 + i * 7 * k * 2, B - 14 - i * 5 * k, 6 + 14 * k, 0, 7); c.fill(); } }
      dust = dust.filter(d => { d.t += dt; if (d.t > 1) return false; d.vy -= 9.8 * dt; d.x += d.vx * dt; d.y = Math.max(0, d.y + d.vy * dt); c.fillStyle = `rgba(150,120,80,${.7 * (1 - d.t)})`; c.beginPath(); c.arc(X(d.x), Y(d.y), 2.5 + 3 * d.t, 0, 7); c.fill(); return true; });
      if (ball) {
        c.strokeStyle = ball.col; c.lineWidth = 2.5; c.beginPath(); ball.pts.forEach((p, i) => i ? c.lineTo(X(p[0]), Y(p[1])) : c.moveTo(X(p[0]), Y(p[1]))); c.stroke();
        const bx = X(ball.x), by = Y(Math.max(0, ball.y)); c.fillStyle = '#111827'; c.beginPath(); c.arc(bx, by, 6 + ball.m / 5, 0, 7); c.fill();
        if (view) {
          const s = 4, arrow = (dx, dy, col, label) => { const ex = bx + dx * s, ey = by - dy * s; c.strokeStyle = col; c.fillStyle = col; c.lineWidth = 3; c.beginPath(); c.moveTo(bx, by); c.lineTo(ex, ey); c.stroke(); const a = Math.atan2(ey - by, ex - bx); c.beginPath(); c.moveTo(ex, ey); c.lineTo(ex - 9 * Math.cos(a - .4), ey - 9 * Math.sin(a - .4)); c.lineTo(ex - 9 * Math.cos(a + .4), ey - 9 * Math.sin(a + .4)); c.fill(); c.font = 'bold 12px system-ui'; c.fillText(label, ex + 6, ey - 4); };
          arrow(ball.vx, 0, '#3d6fe6', `vx ${ball.vx.toFixed(1)}`); arrow(0, ball.vy, '#2c9a59', `vy ${ball.vy.toFixed(1)}`);
          if (ball.k) { const v = Math.hypot(ball.vx, ball.vy), f = ball.k * v * 4; arrow(-ball.vx / v * f * v / 4, -ball.vy / v * f * v / 4, '#d64535', 'drag'); }
        }
      }
      if (view) {
        // energy bars for the flying (or last) ball
        const b = ball || last; if (b) { const m = b.m, v2 = b.vx * b.vx + b.vy * b.vy, KE = .5 * m * v2, PE = m * W.g * Math.max(0, b.y), E0 = .5 * m * b.v * b.v, lost = Math.max(0, E0 - KE - PE);
          const bx0 = w - 170, by0 = 20, bh = 120; c.fillStyle = T.bg; c.fillRect(bx0 - 10, by0 - 10, 170, bh + 50); c.strokeStyle = T.line || T.mut; c.strokeRect(bx0 - 10, by0 - 10, 170, bh + 50);
          [['KE', KE, '#3d6fe6'], ['PE', PE, '#2c9a59'], ['Lost to air', lost, '#d64535']].forEach(([n, v, col], i) => { const hh = bh * v / E0; c.fillStyle = col; c.fillRect(bx0 + i * 52, by0 + bh - hh, 36, hh); c.fillStyle = T.ink; c.font = '11px system-ui'; c.textAlign = 'center'; c.fillText(n, bx0 + i * 52 + 18, by0 + bh + 14); c.fillText(Math.round(v) + ' J', bx0 + i * 52 + 18, by0 + bh + 28); });
        }
      }
      if (!ball) { // the pull: an arrow as long as the launch speed
        const a = ang * Math.PI / 180, len = 44 + spd * 2.4, ex = X(0) + Math.cos(a) * len, ey = B - 6 - Math.sin(a) * len;
        c.strokeStyle = '#d64535'; c.lineWidth = 3; c.setLineDash([7, 5]); c.beginPath(); c.moveTo(X(0) + Math.cos(a) * 38, B - 6 - Math.sin(a) * 38); c.lineTo(ex, ey); c.stroke(); c.setLineDash([]); c.fillStyle = '#d64535'; c.beginPath(); c.arc(ex, ey, 9, 0, 7); c.fill();
      }
      hand.draw(c);
      c.textAlign = 'left'; c.font = '12px system-ui,sans-serif'; c.fillStyle = view ? T.ink : (world === 'moon' ? '#fff' : '#1f2937');
      c.fillText(`${W.name}: g = ${W.g} m/s²${$('.drag', el).checked ? (W.rho ? ' · air on' : ' · no air here') : ''}${$('.slow', el).checked ? ' · slow motion' : ''}`, 12, 20);
      // graph of all shots
      const G = fit($('.kgraph', el)); G.c.clearRect(0, 0, G.w, G.h);
      const all = trails.concat(ball ? [{ pts: ball.pts, col: ball.col }] : []), gx = Math.max(10, ...all.map(t => Math.max(...t.pts.map(p => p[0])))), gy = Math.max(5, ...all.map(t => Math.max(...t.pts.map(p => p[1]))));
      kit.plot(G.c, 36, 8, G.w - 46, G.h - 40, { xr: [0, Math.ceil(gx * 1.05)], yr: [0, Math.ceil(gy * 1.15)], xl: 'Distance (m)', yl: 'Height (m)', series: all.map(t => ({ pts: t.pts, color: t.col })), vline: g('tg') });
    } };
  } });
})();
