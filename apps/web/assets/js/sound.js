/* Lab sound effects: tiny sounds made in the browser (no sound files to download), so they work offline.
   Off by default. Switch on with the loudspeaker button in a lab or in Menu → Settings. */
(() => {
let on = false; try { on = localStorage.getItem('branaSound') === 'on'; } catch (e) {}
let ctx = null, last = {};
const ac = () => { if (!ctx) { const A = window.AudioContext || window.webkitAudioContext; if (!A) return null; ctx = new A(); } if (ctx.state === 'suspended') ctx.resume(); return ctx; };
const tone = (f0, f1, dur, type = 'sine', vol = .12, delay = 0) => { const c = ac(); if (!c) return; const t = c.currentTime + delay, o = c.createOscillator(), g = c.createGain();
  o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + .01); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g).connect(c.destination); o.start(t); o.stop(t + dur + .02); };
const noise = (dur, vol = .1, hp = 800, delay = 0) => { const c = ac(); if (!c) return; const t = c.currentTime + delay, n = Math.floor(c.sampleRate * dur), b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / n) ** 2;
  const s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain(); s.buffer = b; f.type = 'highpass'; f.frequency.value = hp; g.gain.value = vol; s.connect(f).connect(g).connect(c.destination); s.start(t); };
const SOUNDS = {
  drip: () => tone(900 + Math.random() * 200, 380, .09, 'sine', .1),
  bubble: () => tone(300 + Math.random() * 300, 900, .06, 'sine', .05),
  ding: () => { tone(880, 880, .35, 'triangle', .09); tone(1320, 1320, .45, 'triangle', .05, .08); },
  spark: () => { noise(.25, .18, 2500); tone(120, 60, .2, 'sawtooth', .05); },
  whoosh: () => noise(.35, .09, 400),
  thud: () => { tone(140, 50, .18, 'sine', .2); noise(.12, .05, 300); },
  click: () => tone(1500, 1200, .03, 'square', .03),
  pop: () => tone(500, 1200, .08, 'sine', .1)
};
STEM.sound = {
  get on() { return on; },
  set(v) { on = !!v; try { localStorage.setItem('branaSound', on ? 'on' : 'off'); } catch (e) {} if (on) { ac(); SOUNDS.click(); } document.querySelectorAll('.ksound, .soundbtn').forEach(b => { b.innerHTML = STEM.ico ? STEM.ico(on ? 'sound' : 'mute') : on ? 'On' : 'Off'; /* a packed page (the phone app's labs) has no icon set */ b.setAttribute('aria-pressed', String(on)); b.title = on ? 'Sound on (click to mute)' : 'Sound off (click for lab sounds)'; }); },
  // one short piece of a note that goes on: a buzzer calls it again and again
  beep(f) { const now = performance.now(); if (!on || now - (last.beep || 0) < 85) return; last.beep = now; try { tone(f, f, .11, 'square', .035); } catch (e) {} },
  // play a named sound; the same sound is not repeated more often than every `gap` ms
  play(name, gap = 60) { if (!on || !SOUNDS[name]) return; const now = performance.now(); if (now - (last[name] || 0) < gap) return; last[name] = now; try { SOUNDS[name](); } catch (e) {} }
};
document.addEventListener('click', e => { const b = e.target.closest && e.target.closest('.ksound, .soundbtn'); if (b) { e.preventDefault(); STEM.sound.set(!on); } });
})();
