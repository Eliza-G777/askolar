/* Reach the number: use the numbers once each, with + - x, working left to right, to land exactly on the target. */
STEM.games.define('reach', { make(r, level) {
  const n = level + 2, hi = level === 3 ? 12 : 9, ops = level === 1 ? ['+', '-'] : ['+', '-', '*'];
  let nums, steps, total;
  for (let tries = 0; tries < 200; tries++) {
    nums = Array.from({ length: n }, () => r.int(1, hi)); const order = r.shuffle(nums.map((_, i) => i)); total = nums[order[0]]; steps = [String(total)];
    for (let k = 1; k < n; k++) { const o = r.pick(ops), v = nums[order[k]]; const t = o === '+' ? total + v : o === '-' ? total - v : total * v; if (t < 1 || t > 250) { total = -1; break; } steps.push(o, String(v)); total = t; }
    if (total > 0 && total !== nums[order[0]]) break;
  }
  const target = total, sym = o => o === '*' ? '×' : o === '-' ? '−' : '+';
  return { answer: steps.map(s => ['+', '-', '*'].includes(s) ? sym(s) : s).join(' ') + ' = ' + target, explain: 'Work from left to right: each step uses the total so far and one more number.',
    check: a => a === target,
    draw(el, submit) {
      let used = [], tokens = [];
      el.innerHTML = `<p>Reach <span class="gbig">${target}</span></p><p class="note">Use each number once at most. Press a number, then a sign, then a number. Work from left to right.</p><div class="grow gnums"></div><div class="grow gops">${ops.map(o => `<button type="button" class="gk" data-o="${o}" aria-label="${o === '*' ? 'times' : o === '-' ? 'minus' : 'plus'}">${sym(o)}</button>`).join('')}</div><p class="gbig gexp" aria-live="polite">&nbsp;</p><div class="grow"><button type="button" class="gk gundo">Undo</button><button type="button" class="btn y gcheck">Check</button></div>`;
      const nb = el.querySelector('.gnums'); nums.forEach((v, i) => { const b = document.createElement('button'); b.type = 'button'; b.className = 'gk'; b.textContent = v; b.dataset.i = i; nb.appendChild(b); });
      const calc = () => { let t = +tokens[0]; for (let k = 1; k < tokens.length; k += 2) { const o = tokens[k], v = +tokens[k + 1]; if (tokens[k + 1] === undefined) break; t = o === '+' ? t + v : o === '-' ? t - v : t * v; } return t; };
      const show = () => { el.querySelector('.gexp').textContent = tokens.length ? tokens.map(s => ['+', '-', '*'].includes(s) ? sym(s) : s).join(' ') + (tokens.length % 2 ? ' = ' + calc() : '') : '\u00a0';
        const wantNum = tokens.length % 2 === 0; nb.querySelectorAll('button').forEach(b => { b.disabled = !wantNum || used.includes(+b.dataset.i); }); el.querySelectorAll('.gops button').forEach(b => { b.disabled = wantNum; }); };
      nb.onclick = e => { const b = e.target.closest('button'); if (!b || b.disabled) return; used.push(+b.dataset.i); tokens.push(String(nums[+b.dataset.i])); show(); };
      el.querySelector('.gops').onclick = e => { const b = e.target.closest('button'); if (!b || b.disabled) return; tokens.push(b.dataset.o); show(); };
      el.querySelector('.gundo').onclick = () => { const t = tokens.pop(); if (t !== undefined && !['+', '-', '*'].includes(t)) used.pop(); show(); };
      el.querySelector('.gcheck').onclick = () => { if (tokens.length % 2 === 0) { tokens.pop(); } if (tokens.length < 3) return; submit(calc()); };
      show();
    } };
} });
