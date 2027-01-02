/* Balance: keep both sides equal and find x. */
STEM.games.define('balance', { make(r, level) {
  const x = r.int(1, level === 3 ? 15 : 12); let L, R, steps;
  if (level === 1) { const a = r.int(2, 15); if (r.int(0, 1)) { L = `x + ${a}`; R = x + a; steps = `Take ${a} from both sides: x = ${R} − ${a} = ${x}.`; } else { L = `x − ${a}`; R = x - a; steps = `Add ${a} to both sides: x = ${R} + ${a} = ${x}.`; } }
  else if (level === 2) { const a = r.int(2, 9), b = r.int(1, 12); if (r.int(0, 1)) { L = `${a}x`; R = a * x; steps = `Divide both sides by ${a}: x = ${R} ÷ ${a} = ${x}.`; } else { L = `${a}x + ${b}`; R = a * x + b; steps = `Take ${b} from both sides: ${a}x = ${R - b}. Then divide both sides by ${a}: x = ${x}.`; } }
  else { let a = r.int(3, 9), c = r.int(1, a - 1), b = r.int(1, 15); const d = b + (a - c) * x; L = `${a}x + ${b}`; R = `${c}x + ${d}`; steps = `Take ${c}x from both sides: ${a - c}x + ${b} = ${d}. Take ${b} from both sides: ${a - c}x = ${d - b}. Divide by ${a - c}: x = ${x}.`; }
  return { answer: 'x = ' + x, explain: steps, check: a => a === x,
    draw(el, submit) { el.innerHTML = `<p class="note">Both sides weigh the same. What you do to one side, do to the other.</p><div class="grow" style="justify-content:center"><span class="gcard gbig" style="padding:14px 20px">${L}</span><span class="gbig" aria-label="equals">=</span><span class="gcard gbig" style="padding:14px 20px">${R}</span></div><form class="grow"><label>x = <input class="gi" inputmode="numeric" autocomplete="off" aria-label="Your value for x"></label><button class="btn y">Check</button></form>`;
      el.querySelector('form').onsubmit = e => { e.preventDefault(); const v = el.querySelector('input').value.trim().replace(',', '.'); if (v === '' || isNaN(+v)) return; submit(+v); }; } };
} });
