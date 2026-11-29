/* Logos for classes and courses: a line icon on the class/subject colour, or an uploaded picture.
   A logo is saved as '' (use the subject's icon), 'icon:<name>', or a small picture (data:image/...). */
(() => {
const { E } = STEM.ui;
const ICONS = {
  atom: 'M12 12m-1.6 0a1.6 1.6 0 1 0 3.2 0a1.6 1.6 0 1 0-3.2 0M12 3c4 0 7 4 7 9s-3 9-7 9-7-4-7-9 3-9 7-9zM3.5 7.5c2-3.5 7.5-3 12 0s7 8.5 5 12-7.5 3-12 0-7-8.5-5-12z',
  flask: 'M9 3h6M10 3v6L4.5 18.5A1.7 1.7 0 0 0 6 21h12a1.7 1.7 0 0 0 1.5-2.5L14 9V3M7.5 15h9',
  bolt: 'M13 2 4 14h7l-1 8 9-12h-7l1-8z',
  gear: 'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z',
  leaf: 'M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.5 19 2c1 2 2 4.2 2 8 0 5.5-4.8 10-10 10zM2 21c0-3 1.9-5.4 5.1-6',
  dna: 'M7 3c0 6 10 6 10 12s-10 6-10 6M17 3c0 6-10 6-10 12s10 6 10 6M8 6h8M8 18h8M9.5 9.5h5M9.5 14.5h5',
  heart: 'M19 14c1.5-1.5 3-3.2 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.8 0-3 .5-4.5 2-1.5-1.5-2.7-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4 3 5.5l7 7z',
  microscope: 'M6 18h8M3 22h18M14 22a7 7 0 1 0 0-14h-1M9 14h2M9 12a2 2 0 0 1-2-2V6h6v4a2 2 0 0 1-2 2zM12 6V3a1 1 0 0 0-1-1H9a1 1 0 0 0-1 1v3',
  calc: 'M6 2h12a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM8 6h8M8 10v0M12 10v0M16 10v0M8 14v0M12 14v0M16 14v0M8 18v0M12 18v0M16 18v0',
  sigma: 'M18 7V4H6l6 8-6 8h12v-3',
  chart: 'M3 3v18h18M7 15l4-4 3 3 6-7',
  code: 'M16 18l6-6-6-6M8 6l-6 6 6 6',
  globe: 'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM2 12h20M12 2a15 15 0 0 1 4 10 15 15 0 0 1-4 10 15 15 0 0 1-4-10 15 15 0 0 1 4-10z',
  rocket: 'M4.5 16.5c-1.5 1.3-2 5-2 5s3.7-.5 5-2c.7-.8.7-2.1-.1-2.9a2.2 2.2 0 0 0-2.9-.1zM12 15l-3-3a22 22 0 0 1 2-3.9A12.9 12.9 0 0 1 22 2c0 2.7-.8 7.5-6 11a22.4 22.4 0 0 1-4 2zM9 12H4s.6-3 2-4c1.6-1.1 5 0 5 0M12 15v5s3-.6 4-2c1.1-1.6 0-5 0-5',
  magnet: 'M6 15a6 6 0 0 0 12 0V5h-4v10a2 2 0 0 1-4 0V5H6zM6 9h4M14 9h4',
  book: 'M4 19.5A2.5 2.5 0 0 1 6.5 17H20V2H6.5A2.5 2.5 0 0 0 4 4.5v15zM4 19.5A2.5 2.5 0 0 0 6.5 22H20v-5',
  bulb: 'M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7c.6.5 1 1.3 1 2.3h6c0-1 .4-1.8 1-2.3A7 7 0 0 0 12 2z',
  planet: 'M12 18a6 6 0 1 0 0-12 6 6 0 0 0 0 12zM3.5 15.5C1.5 18 2 20 4 20.5c2.5.6 7.5-1.4 11.5-4.5s6.3-7.3 5.4-9.4c-.5-1.2-2.2-1.4-4.4-.6'
};
const SUBJECT_ICON = { chemistry: 'flask', physics: 'bolt', biology: 'leaf', math: 'sigma', coding: 'code' };
const SWATCHES = () => [...new Set(STEM.state.subjects.map(s => s.color).concat(['#1b3a8c', '#0e6b5c', '#7a4fd6', '#c2410c', '#be185d', '#334155']))].slice(0, 12);
const path = name => ICONS[name] || ICONS.atom;

STEM.logos = {
  ICONS, SUBJECT_ICON,
  // A square tile: picture, or white icon on the colour
  html(logo, color, subjectId, cls = 'logo') {
    if (logo && /^data:image\//.test(logo)) return `<span class="${cls} pic" style="--lc:${E(color)};background-image:url('${E(logo)}')" aria-hidden="true"></span>`;
    const name = logo && logo.startsWith('icon:') ? logo.slice(5) : SUBJECT_ICON[subjectId] || 'atom';
    return `<span class="${cls}" style="--lc:${E(color)}" aria-hidden="true"><svg viewBox="0 0 24 24"><path d="${path(name)}"/></svg></span>`;
  },
  // Picker inside a form. Returns { get(): {logo, color} }
  picker(box, { logo = '', color = '#1b3a8c', subjectId = '', withColor = true } = {}) {
    let cur = { logo, color };
    const draw = () => {
      box.innerHTML = `<div class="lpick"><div class="lprev">${STEM.logos.html(cur.logo, cur.color, subjectId, 'logo big')}</div>
        <div class="lopts"><div class="licons" role="radiogroup" aria-label="Logo">${Object.keys(ICONS).map(k => `<button type="button" role="radio" aria-label="${k}" aria-checked="${cur.logo === 'icon:' + k}" data-i="${k}" class="${cur.logo === 'icon:' + k ? 'on' : ''}"><svg viewBox="0 0 24 24"><path d="${ICONS[k]}"/></svg></button>`).join('')}</div>
        ${withColor ? `<div class="lsw" role="radiogroup" aria-label="Colour">${SWATCHES().map(c => `<button type="button" role="radio" aria-label="Colour ${c}" aria-checked="${cur.color.toLowerCase() === c.toLowerCase()}" data-c="${c}" style="background:${c}" class="${cur.color.toLowerCase() === c.toLowerCase() ? 'on' : ''}"></button>`).join('')}<label class="lcustom" title="Any colour"><input type="color" value="${E(cur.color)}" aria-label="Any colour"></label></div>` : ''}
        <div class="row"><button type="button" class="btn ghost sm lup">Upload a picture</button>${cur.logo ? '<button type="button" class="btn ghost sm lreset">Use the subject icon</button>' : ''}</div></div></div>`;
      box.querySelectorAll('.licons button').forEach(b => b.onclick = () => { cur.logo = 'icon:' + b.dataset.i; draw(); });
      box.querySelectorAll('.lsw button').forEach(b => b.onclick = () => { cur.color = b.dataset.c; draw(); });
      const ci = box.querySelector('.lcustom input'); if (ci) ci.onchange = () => { cur.color = ci.value; draw(); };
      box.querySelector('.lup').onclick = async () => { try { const d = await STEM.pickImage(256); if (d) { cur.logo = d; draw(); } } catch (e) { STEM.ui.toast(STEM.ui.err(e), 'bad'); } };
      const r = box.querySelector('.lreset'); if (r) r.onclick = () => { cur.logo = ''; draw(); };
    };
    draw();
    return { get: () => ({ ...cur }), setSubject: (sid, col) => { subjectId = sid; if (col) cur.color = col; draw(); } };
  }
};
})();
