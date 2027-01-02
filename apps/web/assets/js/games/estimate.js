/* How many, how big: a good guess, quickly. Dots shown for a moment, or a sum to estimate. */
STEM.games.define('estimate', { make(r, level) {
  const tol = level === 1 ? .3 : level === 2 ? .2 : .12, dots = r.int(0, 1) === 0;
  let n, a, b, html;
  if (dots) { n = r.int(level === 1 ? 15 : 30, level === 3 ? 160 : level === 2 ? 110 : 60); const seen = new Set(), pts = []; while (pts.length < n) { const x = r.int(6, 294), y = r.int(6, 144), k = Math.round(x / 14) + ',' + Math.round(y / 14); if (seen.has(k)) continue; seen.add(k); pts.push([x, y]); } html = `<svg viewBox="0 0 300 150" width="100%" style="max-width:420px;border:1px solid var(--line2);border-radius:12px" role="img" aria-label="Dots shown for a moment">${pts.map(p => `<circle cx="${p[0]}" cy="${p[1]}" r="4" fill="currentColor"/>`).join('')}</svg>`; }
  else { a = r.int(level === 1 ? 12 : 23, level === 3 ? 97 : 79); b = r.int(level === 1 ? 6 : 12, level === 3 ? 68 : 49); n = a * b; }
  return { answer: String(n), explain: dots ? `There were ${n} dots. A good way: count one small block, then see how many blocks there are.` : `${a} × ${b} = ${n}. A good way: round to ${Math.round(a / 10) * 10} × ${Math.round(b / 10) * 10} and then adjust.`,
    check: v => Math.abs(v - n) / n <= tol,
    draw(el, submit) { const ask = () => { el.innerHTML = `<p>${dots ? 'About how many dots were there?' : `About how much is <span class="gbig">${a} × ${b}</span>?`}</p><p class="note">You do not need the exact number. Within ${Math.round(tol * 100)} out of 100 counts as right.</p><form class="grow"><input class="gi" inputmode="numeric" autocomplete="off" aria-label="Your estimate"><button class="btn y">Check</button></form>`;
        el.querySelector('form').onsubmit = e => { e.preventDefault(); const v = +el.querySelector('input').value.replace(',', '.'); if (!isFinite(v) || el.querySelector('input').value.trim() === '') return; submit(v); }; el.querySelector('input').focus();
      };
      if (!dots) return ask(); el.innerHTML = `<p>Look. The dots go away in a moment.</p>${html}`; setTimeout(() => { if (el.isConnected) ask(); }, level === 3 ? 1500 : 2500); } };
} });
