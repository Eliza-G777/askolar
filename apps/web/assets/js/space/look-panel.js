/* The look chooser. #look: a person's own colours and text, for everybody, also without an account. In the school's site editor: the
   look of the school, and which products it uses. Every change shows at once. The rules themselves are in assets/js/look.js. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico;
const style = document.createElement('style'); style.textContent = `
.lk{display:grid;gap:26px;max-width:940px}.lk fieldset{border:0;margin:0;padding:0;min-width:0}.lk legend{padding:0;margin:0 0 10px;font-weight:700;font-size:17px}
.lkskins{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,200px),1fr));gap:10px}
:root .lkskins button{display:grid;gap:8px;padding:12px;border:2px solid var(--line2);border-radius:14px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;text-align:start;cursor:pointer}
:root .lk button[aria-pressed=true]{border-color:var(--brand);outline:2px solid color-mix(in srgb,var(--brand) 28%,transparent);outline-offset:1px}
.lkpic{display:grid;grid-template-columns:1fr auto;gap:6px;align-items:center;padding:10px;border-radius:9px;border:1px solid var(--line2)}.lkpic i{height:7px;border-radius:9px;background:currentColor;opacity:.75}.lkpic i+i{width:60%;opacity:.35;grid-row:2}.lkpic em{grid-row:1/3;grid-column:2;width:46px;height:24px;border-radius:7px}
.lkskins small{color:var(--mut);line-height:1.4}
.lkcolors{display:flex;flex-wrap:wrap;gap:10px;align-items:center}
:root .lkcolors button{width:46px;height:46px;padding:0;border:3px solid var(--panel);border-radius:50%;background:var(--c);box-shadow:0 0 0 1.5px var(--line);cursor:pointer}:root .lkcolors button.none{width:auto;padding:0 16px;border-radius:99px;background:var(--panel);color:var(--ink);font:inherit;font-weight:600}
.lkcolors label{display:inline-flex;align-items:center;gap:8px;min-height:46px;font-weight:600}.lkcolors input{width:46px;height:46px;padding:0;border:0;background:none;cursor:pointer}
.lkrow{display:flex;flex-wrap:wrap;gap:8px}:root .lkrow button{min-height:46px;padding:0 18px;border:2px solid var(--line2);border-radius:11px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;font-weight:600;cursor:pointer}
.lkchecks{display:grid;gap:6px}:root .lk .lkchecks label{display:flex;flex-direction:row;gap:12px;align-items:center;min-height:48px;padding:6px 12px;border:1px solid var(--line);border-radius:12px;background:var(--panel);cursor:pointer}.lkchecks input{width:20px;height:20px;flex:none;accent-color:var(--brand)}.lkchecks b{display:block}.lkchecks small{color:var(--mut)}
.lktry{padding:18px;border:1px solid var(--line);border-radius:var(--r);background:var(--surface)}.lktry h3{margin:0 0 6px}.lktry p{margin:0 0 12px}
.sclook .lkskins{grid-template-columns:repeat(auto-fill,minmax(130px,1fr))}.sclook .lkskins small{display:none}
`; document.head.appendChild(style);
const COLORS = ['#2546d2', '#0b6e75', '#2f6b1f', '#b3380a', '#be185d', '#5b3fc4', '#7a4523', '#334155'];
const SIZES = [['small', 'Small'], ['', 'Normal'], ['large', 'Large'], ['huge', 'Very large']], CORNERS = [['square', 'Straight'], ['', 'As the look has them'], ['round', 'Round']];
const seg = (name, list, v) => `<div class="lkrow" data-set="${name}">${list.map(([k, t]) => `<button type="button" data-v="${k}" aria-pressed="${(v || '') === k}">${t}</button>`).join('')}</div>`;
const skins = (v, first) => `<div class="lkskins" data-set="skin"><button type="button" data-v="" aria-pressed="${!v}"><b>${first}</b><small>${E('Nothing of your own: it changes when the site does.')}</small></button>${Object.entries(STEM.SKINS).map(([k, s]) => { const [a, , ink, , paper] = s.swatch;
  return `<button type="button" data-v="${k}" aria-pressed="${v === k}"><span class="lkpic" style="background:${paper};color:${ink}"><i></i><i></i><em style="background:${a}"></em></span><b>${E(s.name)}</b><small>${E(s.line)}</small></button>`; }).join('')}</div>`;

/* a person's own look */
STEM.lookPanel = el => {
  const v = STEM.look.mine(), sc = STEM.look.school(), check = (k, t, s) => `<label><input type="checkbox" data-k="${k}" ${v[k] ? 'checked' : ''}><span><b>${t}</b><small>${s}</small></span></label>`;
  el.innerHTML = `<div class="lk"><fieldset><legend>Day or night</legend><div class="lkrow">${[['light', 'Light'], ['dark', 'Dark'], ['auto', 'Auto']].map(([k, t]) => `<button type="button" data-settheme="${k}" aria-pressed="${STEM.theme.mode === k}">${t}</button>`).join('')}</div></fieldset>
    <fieldset><legend>Look</legend>${skins(v.skin, sc ? 'My school’s look' : 'The site’s look')}</fieldset>
    <fieldset><legend>Colour of buttons and links</legend><div class="lkcolors" data-set="color"><button type="button" class="none" data-v="" aria-pressed="${!v.color}">From the look</button>${COLORS.map(c => `<button type="button" data-v="${c}" style="--c:${c}" aria-label="Colour ${c}" aria-pressed="${v.color === c}"></button>`).join('')}<label><input type="color" value="${E(v.color || '#2546d2')}"> <span>Another colour</span></label></div></fieldset>
    <fieldset><legend>Text size</legend>${seg('size', SIZES, v.size)}</fieldset><fieldset><legend>Corners</legend>${seg('corners', CORNERS, v.corners)}</fieldset>
    <fieldset><legend>Easier to read</legend><div class="lkchecks">${check('easy', 'More space between letters and lines', 'Helps with long texts and with dyslexia.')}${check('clear', 'Stronger lines and grey text', 'Helps in sunlight and with weak eyes.')}${check('calm', 'No moving parts', 'Pictures and menus change at once.')}</div></fieldset>
    <div class="lktry"><h3>This is how it looks</h3><p>A pendulum swings back and forth. The longer the string, the slower it swings.</p><div class="row"><button type="button" class="btn y sm">Main button</button><button type="button" class="btn ghost sm">Other button</button></div></div>
    <div class="row"><button type="button" class="btn ghost lkreset">Back to normal</button><p class="note">Kept on this device, only for you.</p></div></div>`;
  el.onclick = e => { const b = e.target.closest('[data-v]'), box = b && b.closest('[data-set]'); if (e.target.closest('.lkreset')) { STEM.look.clear(); STEM.theme.set('auto'); STEM.lookPanel(el); return; }
    if (!box) return; STEM.look.set({ [box.dataset.set]: b.dataset.v }); box.querySelectorAll('[data-v]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); };
  el.oninput = e => { const t = e.target; if (t.type === 'color') { STEM.look.set({ color: t.value }); el.querySelectorAll('[data-set=color] [data-v]').forEach(x => x.setAttribute('aria-pressed', 'false')); } else if (t.dataset.k) STEM.look.set({ [t.dataset.k]: t.checked }); };
};

/* the school's look and the products it uses. value: schools.home.look; returns a reader of the form */
STEM.schoolLook = (el, sc) => {
  const v = { on: false, skin: '', corners: '', hide: [], ...((sc.home || {}).look || {}) }, list = STEM.PRODUCTS.filter(p => !p.sub && !['school', 'home'].includes(p.id) && STEM.products.switches()[p.id] !== 'off');
  el.innerHTML = `<div class="lk"><div class="lkchecks"><label><input type="checkbox" data-k="on" ${v.on ? 'checked' : ''}><span><b>Use our look for everybody in the school</b><small>Our main colour and look on every page, for our students, teachers and parents. A person can still choose their own.</small></span></label></div>
    <fieldset><legend>Look</legend>${skins(v.skin, 'The site’s look')}</fieldset><fieldset><legend>Corners</legend>${seg('corners', CORNERS, v.corners)}</fieldset>
    <fieldset><legend>What our school uses</legend><p class="note">Take away what you do not need. It leaves the menus of your people; nothing is deleted.</p><div class="lkchecks">${list.map(p => `<label><input type="checkbox" data-p="${E(p.id)}" ${v.hide.includes(p.id) ? '' : 'checked'}><span><b>${E(p.name)}</b></span></label>`).join('')}</div></fieldset></div>`;
  el.onclick = e => { const b = e.target.closest('[data-v]'), box = b && b.closest('[data-set]'); if (!box) return; v[box.dataset.set] = b.dataset.v; box.querySelectorAll('[data-v]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); if (box.dataset.set === 'skin') { el.querySelector('[data-k=on]').checked = true; } };
  return () => ({ on: el.querySelector('[data-k=on]').checked, skin: v.skin, corners: v.corners, hide: [...el.querySelectorAll('[data-p]')].filter(x => !x.checked).map(x => x.dataset.p) });
};
})();
