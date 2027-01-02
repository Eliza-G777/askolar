/* Logic grid: who has what? The clues are made so that exactly one answer fits. */
STEM.games.define('grid', { make(r, level) {
  const n = level === 1 ? 3 : 4, people = r.shuffle(['Amina', 'Bekele', 'Chen', 'Diego', 'Elif', 'Fatuma', 'Kofi', 'Lakshmi', 'Mei', 'Noor', 'Omar', 'Sofia']).slice(0, n), things = r.shuffle(['a cat', 'a kite', 'a drum', 'a bike', 'a book', 'a ball', 'a lamp', 'a flute']).slice(0, n);
  const secret = r.shuffle(things.map((_, i) => i)); // person p has thing secret[p]
  const perms = (k => { const out = []; const go = (a, rest) => { if (!rest.length) out.push(a); rest.forEach((x, i) => go(a.concat(x), rest.filter((_, j) => j !== i))); }; go([], Array.from({ length: k }, (_, i) => i)); return out; })(n);
  const pool = []; for (let p = 0; p < n; p++) for (let t = 0; t < n; t++) { const has = secret[p] === t; pool.push(has ? { f: s => s[p] === t, text: `${people[p]} has ${things[t]}.`, late: level === 3 } : { f: s => s[p] !== t, text: `${people[p]} does not have ${things[t]}.` });
    for (let q = p + 1; q < n; q++) if (secret[p] === t || secret[q] === t) pool.push({ f: s => s[p] === t || s[q] === t, text: `${people[p]} or ${people[q]} has ${things[t]}.` }); }
  const clues = []; let alive = perms; const avail = r.shuffle(pool).sort((x, y) => (x.late ? 1 : 0) - (y.late ? 1 : 0));
  for (const c of avail) { if (alive.length === 1) break; const next = alive.filter(c.f); if (next.length < alive.length && next.length >= 1) { clues.push(c); alive = next; } }
  const sol = alive[0], text = clues.map(c => c.text);
  return { answer: people.map((p, i) => `${p}: ${things[sol[i]]}`).join('; '), explain: 'Start with a clue that names one person and one thing. Then cross out what cannot be, and see what is left.', check: a => a.every((t, i) => t === sol[i]),
    draw(el, submit) { el.innerHTML = `<p>Who has what? Every person has a different thing.</p><ul style="margin:0;padding-left:20px">${text.map(t => `<li>${t}</li>`).join('')}</ul><div class="grow" style="align-items:end">${people.map((p, i) => `<label style="display:grid;gap:4px"><b>${p}</b><select class="gi" data-i="${i}" style="width:auto"><option value="">Choose</option>${things.map((t, j) => `<option value="${j}">${t}</option>`).join('')}</select></label>`).join('')}</div><div class="grow"><button type="button" class="btn y gcheck">Check</button></div><p class="note gmsg" aria-live="polite"></p>`;
      el.querySelector('.gcheck').onclick = () => { const v = [...el.querySelectorAll('select')].map(s => s.value === '' ? -1 : +s.value); if (v.includes(-1)) { el.querySelector('.gmsg').textContent = 'Choose a thing for everybody.'; return; } if (new Set(v).size < n) { el.querySelector('.gmsg').textContent = 'Every person has a different thing.'; return; } submit(v); }; } };
} });
