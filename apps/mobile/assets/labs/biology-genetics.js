/* Biology: genetics lab.
   1. DNA → protein: transcribe a DNA strand into mRNA, translate codons into amino acids, and make mutations
      (substitution, insertion, deletion) to see silent, missense, nonsense and frameshift effects.
   2. Punnett squares: one, two or three traits, parent genotypes, phenotype ratios, and a breeding test. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
// Standard genetic code (mRNA codons → amino acid, 3-letter)
const AA = {}; (() => { const b = 'UCAG', aa = 'FFLLSSSSYY**CC*WLLLLPPPPHHQQRRRRIIIMTTTTNNKKSSRRVVVVAAAADDEEGGGG'; let i = 0; for (const x of b) for (const y of b) for (const z of b) AA[x + y + z] = aa[i++]; })();
const NAME3 = { A: 'Ala', R: 'Arg', N: 'Asn', D: 'Asp', C: 'Cys', Q: 'Gln', E: 'Glu', G: 'Gly', H: 'His', I: 'Ile', L: 'Leu', K: 'Lys', M: 'Met', F: 'Phe', P: 'Pro', S: 'Ser', T: 'Thr', W: 'Trp', Y: 'Tyr', V: 'Val', '*': 'STOP' };
const AACOL = c => c === '*' ? '#d64535' : c === 'M' ? '#2c9a59' : 'FWYLIVMAPG'.includes(c) ? '#c99400' : 'DE'.includes(c) ? '#e5483a' : 'KRH'.includes(c) ? '#3d6fe6' : '#7a4fd6';
const BASECOL = { A: '#e5483a', T: '#f2b705', U: '#f2b705', G: '#2c9a59', C: '#3d6fe6' };
const START = 'ATGGCCTTCAAGGGTGAACTGTGGTAA'; // coding strand: Met-Ala-Phe-Lys-Gly-Glu-Leu-Trp-STOP
const TRAITS = [
  { L: 'Y', name: 'Seed colour', dom: 'Yellow', rec: 'Green' },
  { L: 'R', name: 'Seed shape', dom: 'Round', rec: 'Wrinkled' },
  { L: 'T', name: 'Plant height', dom: 'Tall', rec: 'Short' }
];
const translate = coding => { const m = coding.replace(/T/g, 'U'); const start = m.indexOf('AUG'); const out = []; if (start < 0) return { start, codons: [], m }; for (let i = start; i + 3 <= m.length; i += 3) { const cd = m.slice(i, i + 3), a = AA[cd]; out.push({ cd, a, i }); if (a === '*') break; } return { start, codons: out, m }; };
SIMS.push({ id: 'genetics-lab', subject: 'biology', position: 1, title: 'Genetics: DNA to protein and Punnett squares', level: 'Grade 10–12',
  blurb: 'Transcribe DNA into mRNA, translate it into a protein, and see what different mutations do. Then cross parents in Punnett squares with up to three traits and test the ratios by breeding.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['DNA to protein', 'Punnett square'], aria: 'Genetics drawing', panel: `
      <div class="pv pv0">
        <label><b>DNA coding strand (A, T, G, C)</b><input class="dna" spellcheck="false" autocomplete="off" maxlength="60" value="${START}" style="font-family:ui-monospace,monospace;letter-spacing:1px"></label>
        <div class="row tight"><button type="button" class="btn ghost sm step">▶ Transcribe and translate</button><button type="button" class="btn ghost sm reset0">Original gene</button></div>
        <div><b class="flabel">Make a mutation at position</b><div class="grid2">${slider('mp', 'Base number', 1, 27, 1, 9, '')}<label>New base<select class="mb"><option>A</option><option>T</option><option>G</option><option>C</option></select></label></div>
          <div class="row tight"><button type="button" class="btn ghost sm" data-mu="sub">Substitute</button><button type="button" class="btn ghost sm" data-mu="ins">Insert</button><button type="button" class="btn ghost sm" data-mu="del">Delete</button></div></div>
        <div class="mathbox o-prot"></div>
        <p class="note o-mut"></p>
      </div>
      <div class="pv pv1" hidden>
        <label><b>Number of traits</b><select class="nt"><option value="1">1 (monohybrid)</option><option value="2">2 (dihybrid)</option><option value="3">3 (trihybrid)</option></select></label>
        <div class="ptraits"></div>
        <div class="row tight"><button type="button" class="btn ghost sm breed" data-n="100">Breed 100 offspring</button><button type="button" class="btn ghost sm breed" data-n="1000">Breed 1000</button></div>
        <div class="mathbox o-ratio"></div>
      </div>
      <div class="row"><button type="button" class="btn y rec">Record</button></div>
      <div class="out msg" aria-live="polite"></div>` });
    let view = 0; kit.views(el, ['DNA to protein', 'Punnett square'], v => { view = v; el.querySelectorAll('.pv').forEach((p, i) => p.hidden = i !== v); });
    const g = k => +$('.' + k, el).value;
    $('.mp', el).addEventListener('input', () => { $('.mpv', el).textContent = g('mp'); });
    const log = kit.logger(el, ['Tool', 'Input', 'Result', 'Ratio / effect'], { name: 'genetics' });
    const flags = {};
    const mis = kit.missions(el, [
      { id: 'mono', title: 'Get the 3 : 1 ratio', hint: 'Cross two heterozygous parents (Yy × Yy). Three in four offspring show the dominant trait.', check: () => flags.mono },
      { id: 'di', title: 'Show the 9 : 3 : 3 : 1 dihybrid ratio', hint: 'Two traits, both parents YyRr.', check: () => flags.di },
      { id: 'mut', title: 'Make a nonsense mutation and a frameshift', hint: 'Nonsense: one base change that makes a STOP codon early. Frameshift: insert or delete one base.', check: () => flags.non && flags.fs }
    ], 'genetics-lab');
    // ---- DNA
    let anim = 0, playing = false, lastEffect = '';
    const clean = () => $('.dna', el).value.toUpperCase().replace(/[^ATGC]/g, '');
    const ref = () => translate(START);
    const prot = t => t.codons.map(c => c.a).join('');
    $('.dna', el).addEventListener('input', () => { const p = $('.dna', el).selectionStart; $('.dna', el).value = clean(); try { $('.dna', el).setSelectionRange(p, p); } catch (e) {} anim = 99; update(); });
    $('.step', el).onclick = () => { anim = 0; playing = true; STEM.markTried('genetics-lab'); };
    $('.reset0', el).onclick = () => { $('.dna', el).value = START; lastEffect = ''; anim = 99; update(); };
    el.querySelectorAll('[data-mu]').forEach(b => b.onclick = () => { let s = clean(); const i = clamp(g('mp'), 1, s.length) - 1, nb = $('.mb', el).value, before = prot(translate(s));
      if (b.dataset.mu === 'sub') s = s.slice(0, i) + nb + s.slice(i + 1); else if (b.dataset.mu === 'ins') s = s.slice(0, i) + nb + s.slice(i); else s = s.slice(0, i) + s.slice(i + 1);
      $('.dna', el).value = s; const after = prot(translate(s)), r = prot(ref());
      let eff; if (b.dataset.mu !== 'sub') { eff = '<b>Frameshift mutation:</b> adding or removing one base shifts every codon after it, so the rest of the protein is wrong.'; flags.fs = 1; }
      else if (after === before) eff = '<b>Silent mutation:</b> the new codon still codes for the same amino acid (the code has spare codons).';
      else if (after.indexOf('*') >= 0 && after.indexOf('*') < before.indexOf('*')) { eff = '<b>Nonsense mutation:</b> the change made an early STOP codon, so the protein is cut short and usually does not work.'; flags.non = 1; }
      else eff = '<b>Missense mutation:</b> one amino acid changed. This can be harmless or serious: sickle-cell anaemia is one changed amino acid in haemoglobin.';
      lastEffect = eff; anim = 99; update(); if (STEM.sound) STEM.sound.play('pop'); });
    const update = () => {
      const s = clean(), t = translate(s), p = t.codons.map(c => NAME3[c.a]);
      $('.mp', el).max = Math.max(1, s.length);
      $('.o-prot', el).innerHTML = `<b>mRNA:</b> ${E(t.m)}<br><b>Protein:</b> ${t.start < 0 ? 'no start codon (AUG), so no protein' : E(p.join('–'))}`;
      $('.o-mut', el).innerHTML = lastEffect || 'Every 3 bases (a codon) code for one amino acid. Translation starts at AUG and stops at UAA, UAG or UGA.';
    };
    update();
    // ---- Punnett
    const geno = { Y: ['Yy', 'Yy'], R: ['Rr', 'Rr'], T: ['Tt', 'Tt'] };
    const drawTraits = () => { const n = g('nt'); $('.ptraits', el).innerHTML = TRAITS.slice(0, n).map(tr => `<div class="grid2"><label>${E(tr.name)} – parent 1<select data-l="${tr.L}" data-p="0">${[tr.L + tr.L, tr.L + tr.L.toLowerCase(), tr.L.toLowerCase() + tr.L.toLowerCase()].map(gg => `<option ${geno[tr.L][0] === gg ? 'selected' : ''}>${gg}</option>`).join('')}</select></label><label>parent 2<select data-l="${tr.L}" data-p="1">${[tr.L + tr.L, tr.L + tr.L.toLowerCase(), tr.L.toLowerCase() + tr.L.toLowerCase()].map(gg => `<option ${geno[tr.L][1] === gg ? 'selected' : ''}>${gg}</option>`).join('')}</select></label></div><p class="note">${E(tr.L)} = ${E(tr.dom)} (dominant), ${E(tr.L.toLowerCase())} = ${E(tr.rec)}</p>`).join('');
      $('.ptraits', el).querySelectorAll('select').forEach(sl => sl.onchange = () => { geno[sl.dataset.l][+sl.dataset.p] = sl.value; bred = null; }); };
    $('.nt', el).onchange = () => { drawTraits(); bred = null; }; drawTraits();
    const gametes = p => { const n = g('nt'); let out = ['']; TRAITS.slice(0, n).forEach(tr => { const al = geno[tr.L][p].split(''); out = out.flatMap(x => al.map(a => x + a)); }); return out; };
    const pheno = gt => TRAITS.slice(0, g('nt')).map((tr, i) => /[A-Z]/.test(gt[2 * i] + gt[2 * i + 1]) ? tr.dom : tr.rec).join(', ');
    const combine = (a, b) => a.split('').map((x, i) => [x, b[i]].sort((p, q) => (p === p.toLowerCase()) - (q === q.toLowerCase())).join('')).join('');
    const square = () => { const A = gametes(0), B = gametes(1), cells = B.map(b => A.map(a => combine(a, b))); const counts = {}; cells.flat().forEach(c => { const p = pheno(c); counts[p] = (counts[p] || 0) + 1; }); return { A, B, cells, counts, total: A.length * B.length }; };
    let bred = null;
    el.querySelectorAll('.breed').forEach(b => b.onclick = () => { const S = square(), n = +b.dataset.n, out = {}; const all = S.cells.flat(); for (let i = 0; i < n; i++) { const c = all[Math.floor(Math.random() * all.length)], p = pheno(c); out[p] = (out[p] || 0) + 1; } bred = { n, out }; if (STEM.sound) STEM.sound.play('bubble'); });
    const ratioText = counts => { const v = Object.values(counts), gg = v.reduce((a, b) => { while (b) [a, b] = [b, a % b]; return a; }); return Object.entries(counts).sort((a, b) => b[1] - a[1]).map(([p, k]) => `${k / gg}`).join(' : '); };
    $('.rec', el).onclick = () => { if (view === 0) { const t = translate(clean()); log.add(['DNA', clean(), t.codons.map(c => NAME3[c.a]).join('-'), lastEffect.replace(/<[^>]+>/g, '').split(':')[0] || 'original']); } else { const S = square(); log.add(['Punnett', TRAITS.slice(0, g('nt')).map(tr => geno[tr.L].join(' × ')).join('; '), Object.entries(S.counts).map(([p, k]) => `${p}: ${k}/${S.total}`).join(' | '), ratioText(S.counts)]); } };
    let lastMsg = '';
    return { frame(dt) {
      mis.check({});
      const cv = $('.fig canvas', el), { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      if (view === 0) {
        const s = clean(), t = translate(s), n = s.length, bw = clamp((w - 40) / Math.max(n, 12), 9, 26), x0 = (w - bw * n) / 2;
        if (playing) { anim += dt * 6; if (anim > n + 12) playing = false; if (Math.floor(anim) !== Math.floor(anim - dt * 6) && STEM.sound && anim < n) STEM.sound.play('click', 40); }
        const shown = playing ? Math.floor(anim) : n;
        const comp = { A: 'T', T: 'A', G: 'C', C: 'G' };
        const row = (y, label, seq, fn, upto) => { c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(label, 10, y - 16);
          seq.split('').forEach((b, i) => { if (i >= upto) return; const x = x0 + i * bw; c.fillStyle = BASECOL[b] || '#888'; c.globalAlpha = .9; c.fillRect(x + 1, y - 10, bw - 2, 22); c.globalAlpha = 1; c.fillStyle = '#fff'; c.font = `bold ${Math.min(14, bw * .7)}px ui-monospace,monospace`; c.textAlign = 'center'; c.fillText(b, x + bw / 2, y + 6); if (fn) fn(i, x); }); };
        // each line keeps room for its own label, however low the picture is
        const y1 = Math.max(32, h * .14), y2 = Math.max(y1 + 44, h * .27), y3 = Math.max(y2 + 48, h * .46), y4 = Math.max(y3 + 78, h * .66);
        row(y1, 'DNA coding strand (5′ → 3′)', s, null, n);
        row(y2, 'DNA template strand (3′ → 5′)', s.split('').map(b => comp[b]).join(''), null, n);
        const m = s.replace(/T/g, 'U');
        row(y3, 'mRNA (made by RNA polymerase, read 5′ → 3′)', m, null, shown);
        if (playing && shown < n) { const x = x0 + shown * bw; c.fillStyle = 'rgba(122,79,214,.35)'; c.beginPath(); c.ellipse(x, (y2 + y3) / 2, 26, 40, 0, 0, 7); c.fill(); c.fillStyle = T.ink; c.font = '11px system-ui'; c.textAlign = 'center'; c.fillText('RNA polymerase', x, (y2 + y3) / 2 - 46); }
        // codons and amino acids
        const cod = t.codons.filter(cd => cd.i + 3 <= shown);
        cod.forEach((cd, k) => { const x = x0 + cd.i * bw; c.strokeStyle = T.ink; c.lineWidth = 1.5; c.strokeRect(x + .5, y3 - 11, bw * 3 - 1, 24);
          const cx = x + bw * 1.5, cy = y4; c.fillStyle = AACOL(cd.a); c.beginPath(); c.arc(cx, cy, Math.min(20, bw * 1.4), 0, 7); c.fill(); c.fillStyle = '#fff'; c.font = `bold ${Math.min(12, bw * .8)}px system-ui`; c.textAlign = 'center'; c.fillText(NAME3[cd.a], cx, cy + 4);
          if (k) { const px = x0 + cod[k - 1].i * bw + bw * 1.5; c.strokeStyle = T.mut; c.lineWidth = 3; c.beginPath(); c.moveTo(px + Math.min(20, bw * 1.4), cy); c.lineTo(cx - Math.min(20, bw * 1.4), cy); c.stroke(); } });
        if (t.start >= 0 && (!playing || shown > t.start)) { const x = x0 + t.start * bw; c.fillStyle = '#2c9a59'; c.font = 'bold 11px system-ui'; c.textAlign = 'left'; c.fillText('START (AUG)', x, y3 + 28); }
        c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('Protein (chain of amino acids, made by a ribosome)', 10, y4 - 30);
        c.fillText('Colours: A red · T/U yellow · G green · C blue', 10, h - 12);
      } else {
        const S = square(), n = S.A.length, size = Math.min((w - 80) / (n + 1), (h - 70) / (n + 1), 90), x0 = (w - size * (n + 1)) / 2, y0 = 30;
        const all = Object.entries(S.counts).sort((a, b) => b[1] - a[1]), palette = ['#2c9a59', '#3d6fe6', '#c99400', '#e5483a', '#7a4fd6', '#0e8a8a', '#d6336c', '#64748b'], colOf = p => palette[all.findIndex(x => x[0] === p) % palette.length];
        c.font = `bold ${Math.max(9, Math.min(14, size / 5))}px ui-monospace,monospace`; c.textAlign = 'center';
        S.A.forEach((a, i) => { c.fillStyle = T.ink; c.fillText(a, x0 + size * (i + 1.5), y0 + size * .6); });
        S.B.forEach((b, j) => { c.fillStyle = T.ink; c.fillText(b, x0 + size * .5, y0 + size * (j + 1.6)); });
        S.cells.forEach((rw, j) => rw.forEach((cl, i) => { const x = x0 + size * (i + 1), y = y0 + size * (j + 1); c.fillStyle = colOf(pheno(cl)) + '33'; c.fillRect(x, y, size - 2, size - 2); c.strokeStyle = colOf(pheno(cl)); c.strokeRect(x, y, size - 2, size - 2); c.fillStyle = T.ink; c.fillText(cl, x + size / 2, y + size / 2 + 4); }));
        c.fillStyle = T.mut; c.font = '11px system-ui'; c.textAlign = 'left'; c.fillText('Parent 1 gametes →', x0 + size, y0 + 10); c.save(); c.translate(x0 + 10, y0 + size * 1.2); c.rotate(Math.PI / 2); c.fillText('Parent 2 gametes →', 0, 0); c.restore();
        const ratio = ratioText(S.counts);
        $('.o-ratio', el).innerHTML = `<b>Phenotype ratio ${E(ratio)}</b><br>${all.map(([p, k]) => `<span style="color:${colOf(p)}">■</span> ${E(p)}: ${k}/${S.total} = ${(k / S.total * 100).toFixed(1)}%${bred ? ` · bred: ${bred.out[p] || 0}/${bred.n}` : ''}`).join('<br>')}`;
        const gs = TRAITS.slice(0, g('nt')).map(tr => geno[tr.L]);
        if (g('nt') === 1 && ratio === '3 : 1') flags.mono = 1;
        if (g('nt') === 2 && ratio === '9 : 3 : 3 : 1') flags.di = 1;
        const m = bred ? `You bred ${bred.n} offspring. Real results wobble around the expected ratio; the more offspring, the closer they get.` : g('nt') === 1 ? 'Each parent passes on one of its two alleles. A capital letter (dominant) hides a small letter (recessive).' : 'Each trait is inherited on its own (independent assortment), so the ratios multiply: 3:1 × 3:1 = 9:3:3:1.';
        if (m !== lastMsg) { $('.msg', el).innerHTML = `<p>${m}</p>`; lastMsg = m; }
      }
    } };
  } });
})();
