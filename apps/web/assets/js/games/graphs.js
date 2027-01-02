/* Which graph is lying: the same numbers drawn twice, once honestly and once to mislead. */
STEM.games.define('graphs', { make(r, level) {
  const labels = r.pick([['Mon', 'Tue', 'Wed', 'Thu', 'Fri'], ['Jan', 'Feb', 'Mar', 'Apr', 'May'], ['A', 'B', 'C', 'D', 'E']]), base = r.int(40, 80), vals = labels.map(() => base + r.int(0, 9));
  const what = r.pick(['Books read', 'Goals scored', 'Litres of water', 'Students present']), trick = level === 1 ? 'cut' : r.pick(['cut', 'squeeze']);
  const W = 240, H = 150, P = 24, chart = (lie) => { const lo = lie && trick === 'cut' ? Math.min(...vals) - 3 : 0, hi = Math.max(...vals) + (lie && trick === 'squeeze' ? 240 : 10), bw = (W - 2 * P) / vals.length;
    const bars = vals.map((v, i) => { const h = (v - lo) / (hi - lo) * (H - 2 * P); return `<rect x="${P + i * bw + 4}" y="${H - P - h}" width="${bw - 8}" height="${h}" fill="currentColor"/><text x="${P + i * bw + bw / 2}" y="${H - 8}" font-size="10" text-anchor="middle" fill="currentColor">${labels[i]}</text>`; }).join('');
    const ticks = [lo, Math.round((lo + hi) / 2), hi].map((t, k) => `<text x="${P - 4}" y="${H - P - k * (H - 2 * P) / 2 + 3}" font-size="9" text-anchor="end" fill="currentColor">${Math.round(t)}</text>`).join('');
    return `<svg viewBox="0 0 ${W} ${H}" width="100%" role="img" aria-label="Bar chart of ${what}">${ticks}<line x1="${P}" y1="${H - P}" x2="${W - P}" y2="${H - P}" stroke="currentColor"/>${bars}</svg>`; };
  const liarFirst = r.int(0, 1) === 1;
  return { answer: 'Graph ' + (liarFirst ? 'A' : 'B'), explain: trick === 'cut' ? 'This graph starts its side numbers high, not at zero. Small differences look huge. An honest bar chart starts at zero.' : 'This graph squeezes the side numbers so that real differences look like nothing. Both graphs must use a fair scale.', check: a => a === (liarFirst ? 'A' : 'B'),
    draw(el, submit) { const A = chart(liarFirst), B = chart(!liarFirst); el.innerHTML = `<p>Both graphs show the same numbers: <b>${what}</b>. Which one is lying?</p><div class="grow" style="align-items:stretch">${[['A', A], ['B', B]].map(([k, svg]) => `<div style="flex:1 1 220px"><b>Graph ${k}</b>${svg}<button type="button" class="gk" data-k="${k}" style="width:100%">Graph ${k} is lying</button></div>`).join('')}</div>`;
      el.querySelectorAll('button[data-k]').forEach(b => b.onclick = () => submit(b.dataset.k)); } };
} });
