/* The workbench every project studio stands on, so that each tool has one place:
   - the bar: undo, redo, Start from…, the views, what runs, and a menu with the rest
   - the tool cabinet: drawers of tiles with a picture. Beside the drawing where there is room, over it on a narrower page,
     under it on a phone
   - the drawing, and next to it only what belongs to the chosen thing
   A studio still writes its own buttons and what they do. K.bench moves them here; nothing about them changes.
   Undo and redo read the studio's own project data (K.projects), so whatever can be saved can be taken back. */
(() => {
const E = STEM.escapeHTML, $ = STEM.$, K = STEM.kit;
const svg = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${d}"/></svg>`;
const I = K.icons = {
  undo: 'M9 7L4 12l5 5M4 12h10a5 5 0 0 1 5 5v2', redo: 'M15 7l5 5-5 5M20 12H10a5 5 0 0 0-5 5v2',
  start: 'M4 5h7v6H4zM13 5h7v6h-7zM4 13h7v6H4zM16.5 13.5v5M14 16h5', more: 'M5 12h.01M12 12h.01M19 12h.01', save: 'M5 4h11l3 3v13H5zM8 4v5h7V4M8 20v-6h8v6',
  hand: 'M9 11V5.5a1.5 1.5 0 0 1 3 0V11m0-4.5a1.5 1.5 0 0 1 3 0V11m0-2.5a1.5 1.5 0 0 1 3 0V15a6 6 0 0 1-6 6c-2.5 0-4-1-5.2-3L5 14.2a1.5 1.5 0 0 1 2.5-1.6L9 14.5'
};
const style = () => { if (document.getElementById('benchcss')) return; const s = document.createElement('style'); s.id = 'benchcss'; s.textContent = `
.wb .kproj{border-radius:12px 12px 0 0;border-bottom:0;margin:0}
.wb .klab{gap:14px}
.wb .kmain{gap:0;border:1px solid var(--line);border-radius:0 0 12px 12px;background:var(--panel,var(--bg));grid-template-columns:minmax(0,1fr) minmax(280px,340px);align-items:stretch}
.wb .kfigwrap{display:flex;flex-direction:column;gap:0;min-width:0}
.wb .kpanel{padding:14px 16px;border:0;border-radius:0;background:none;border-inline-start:1px solid var(--line);align-content:start;max-height:calc(min(66vh,600px) + 56px);overflow:auto}
.sim:not(.staged) .wb .kfigwrap{position:relative;top:auto}
.wbbar{display:flex;flex-wrap:wrap;align-items:center;gap:4px 6px;padding:6px 8px;border-bottom:1px solid var(--line);min-height:56px;box-sizing:border-box}
.wbbar .kviews{align-self:center;margin:0!important}
.wbsnd{display:flex;align-items:center;gap:8px;padding:0 10px;font-size:var(--text);font-weight:600}.wbsnd .ksound{position:static;margin:0}
.wb .kpanel .grid3{grid-template-columns:1fr 1fr}.wb .kpanel .fedit{border:0;padding:0;background:none}
.wb .kpanel :is(.solv,.gd):not([hidden]){display:grid;gap:12px}
.wbgap{flex:1 1 0}
.wbrule{width:1px;height:24px;background:var(--line);margin:0 2px}
.wbt{display:inline-flex;align-items:center;justify-content:center;gap:7px;min-width:44px;min-height:44px;padding:4px 10px;border:0;border-radius:8px;background:none;color:var(--ink);font:inherit;font-size:var(--text);font-weight:600;cursor:pointer}
.wbt svg{width:20px;height:20px;flex:none}
.wbt:hover:not(:disabled),.wbt[aria-expanded=true]{background:color-mix(in srgb,var(--tint) 11%,transparent)}
.wbt:disabled{opacity:.38;cursor:default}
.wbrun{display:flex;flex-wrap:wrap;align-items:center;gap:6px}
.wbrun .row,.wbrun .ktool{display:flex;align-items:center;gap:6px;flex-wrap:nowrap}
.wbrun .row[hidden]{display:none}
.wbrun .flabel{display:none}
.wbrun label{display:flex!important;align-items:center;gap:6px!important}
.wbrun select{width:auto!important}
.wbdesk{display:flex;flex-direction:column;flex:1 1 auto;min-height:0;min-width:0;position:relative}
.wb .wbdesk .fig{flex:1 1 auto;height:min(66vh,600px);min-height:340px;border:0;border-radius:0 0 0 12px}
.wbfloat{position:absolute;z-index:2;inset-inline-end:10px;top:10px;display:flex;gap:2px;padding:3px;border:1px solid var(--line);border-radius:10px;background:var(--panel,var(--bg))}
.wbfloat .ktool{gap:2px;flex-wrap:nowrap}
.wbfloat .btn{min-height:36px;padding:4px 9px;border:0;box-shadow:none;background:none;font-size:var(--text)}
/* the cabinet: every drawer is a heading and its tiles. In a row the headings come first and the open drawer under them. */
.wbshelf{display:flex;flex-wrap:wrap;align-content:flex-start;gap:4px;padding:8px;border-bottom:1px solid var(--line);background:color-mix(in srgb,var(--tint) 5%,var(--bg))}
.wbshelf[hidden]{display:none}
.wbdr{order:1;display:flex;align-items:center;gap:6px;min-height:40px;padding:4px 10px;border:0;border-radius:8px;background:none;color:var(--mut);font:inherit;font-size:var(--text);font-weight:600;text-align:start;cursor:pointer}
.wbdr:hover{color:var(--ink)}
.wbdr[aria-expanded=true]{background:color-mix(in srgb,var(--tint) 14%,transparent);color:var(--ink)}
.wbtiles{order:2;flex:1 0 100%;display:grid;grid-template-columns:repeat(auto-fill,minmax(80px,1fr));gap:6px}
.wbtiles[hidden]{display:none}
.wbshelf .wbtile{display:flex;flex-direction:column;align-items:center;justify-content:flex-start;gap:3px;min-height:74px;min-width:0;padding:6px 3px;border:1px solid var(--line);border-radius:9px;background:var(--panel,var(--bg));color:var(--ink);box-shadow:none;font:inherit;font-size:var(--text);font-weight:600;line-height:1.15;text-align:center;white-space:normal;overflow-wrap:anywhere;cursor:pointer;transform:none}
.wbshelf .wbtile:hover{border-color:var(--brand)}
.wbshelf .wbtile:is(.on,[aria-pressed=true]){border-color:var(--brand);box-shadow:inset 0 0 0 1.5px var(--brand);background:color-mix(in srgb,var(--tint) 10%,var(--panel,var(--bg)));color:var(--ink)}
.wbtile .wbi{display:grid;place-items:center;width:100%;height:38px;pointer-events:none}
.wbtile .wbi svg{width:30px;height:30px}.wbtile .wbi canvas{width:64px;height:38px}
.wbtile .wbi b{font-size:18px;font-weight:650}
.wbshelf>.wbtile{order:0;flex:1 0 100%;flex-direction:row;justify-content:center;min-height:44px;padding:4px 10px}
.wbshelf>.wbtile .wbi{width:24px;height:24px}.wbshelf>.wbtile .wbi svg{width:22px;height:22px}
.wbwide .wbdesk{flex-direction:row;align-items:stretch}
.wbwide .wbdesk .fig{width:0}
.wbwide .wbshelf{flex:0 0 196px;flex-direction:column;flex-wrap:nowrap;align-items:stretch;border-bottom:0;border-inline-end:1px solid var(--line);height:0;min-height:100%;overflow-y:auto;scrollbar-width:thin;box-sizing:border-box}
.wbwide .wbshelf>*{order:0;flex:none}
.wbwide .wbtiles{grid-template-columns:1fr 1fr;padding:2px 0 8px}
/* on a phone the cabinet leads the controls */
.kpanel>.wbshelf{margin:0;padding:0 0 12px;background:none}
.kpanel>.wbshelf .wbdr{flex:1 0 auto;justify-content:center;min-height:44px}
.wbpop{position:fixed;inset:auto;margin:0;z-index:60;width:min(440px,calc(100vw - 20px));max-height:min(70vh,560px);overflow:auto;box-sizing:border-box;padding:14px;border:1px solid var(--line);border-radius:12px;background:var(--panel,var(--bg));color:var(--ink);box-shadow:0 10px 34px rgba(16,24,42,.22)}
.wbpop.slim{width:min(270px,calc(100vw - 20px));padding:8px}
.wbpop:not([popover]):not(.open){display:none}
.wbpop h4{margin:12px 0 6px;font-size:var(--text)}.wbpop h4:first-child{margin-top:0}
.wbpop .ktool{display:grid;grid-template-columns:repeat(auto-fill,minmax(130px,1fr));gap:6px}
.wbpop .btn{justify-content:flex-start;text-align:start;min-height:44px;width:100%;box-shadow:none}
.wbpop.slim{display:none}.wbpop.slim:is(.open,:popover-open){display:grid;gap:2px}
.wbpop.slim .btn{border:0;background:none;border-radius:8px}.wbpop.slim .btn:hover{background:color-mix(in srgb,var(--tint) 11%,transparent)}
.wbpop.slim label{display:grid;gap:4px;padding:8px 10px;font-size:var(--text)}.wbpop.slim label[hidden]{display:none}
.wbsave{display:none}.staged .wbsave{display:inline-flex}
@media(max-width:980px){.wb .kmain{grid-template-columns:minmax(0,1fr)}.wb .kpanel{border-inline-start:0;border-top:1px solid var(--line);max-height:none;overflow:visible}.wb .wbdesk .fig{border-radius:0}}
@media(max-width:820px){.wbbar{padding:4px;gap:2px;min-height:52px}.wbt{padding:4px 8px;min-width:42px}.wbgap,.staged .wbsave{display:none}.wbbar .kviews{flex:1 1 0;min-width:0;flex-wrap:nowrap!important;overflow-x:auto;scrollbar-width:none}.wbbar .kviews button{white-space:nowrap;flex:1 0 auto}.wbrun{order:9;flex:1 0 100%;flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none}.wbrun:not(:has(>:not([hidden]))){display:none}.wbrun>*{flex:none}.wbt .wbl{display:none}.wbrule{display:none}.wb .kviews button{padding:6px 8px;font-size:var(--text)}.wbfloat{top:auto;bottom:6px;inset-inline-end:6px}.wbfloat .btn{padding:4px 7px;min-height:36px}}
/* a studio filling the screen */
.staged .wb .kmain{border:0;border-radius:0;background:none}
.staged .fstage:not(.fig)>.wbbar,.staged .fstage:not(.fig)>.wbdesk{margin:0!important}
.staged .wb .wbdesk{flex:1 1 0}
.staged .wb .wbdesk .fig{flex:1 1 0;height:auto;min-height:0!important;border-radius:0}
.staged .wbwide .wbdesk .fig{width:0}
.staged .wb .kpanel{max-height:none;overflow:visible}
`; document.head.append(s); };

// A menu that opens over everything, kept inside the studio
const pops = new Set(), top = 'showPopover' in HTMLElement.prototype;
const isOpen = p => top ? p.matches(':popover-open') : p.classList.contains('open');   // the menu itself, not its button: a menu whose place on the page moves closes without a word
const openPop = (p, b) => {
  if (top) { if (!p.matches(':popover-open')) p.showPopover(); } else p.classList.add('open');
  b.setAttribute('aria-expanded', true); const r = b.getBoundingClientRect(), w = p.offsetWidth, h = p.offsetHeight;
  p.style.left = Math.max(10, Math.min(innerWidth - w - 10, r.left)) + 'px';
  p.style.top = Math.max(10, Math.min(innerHeight - h - 10, r.bottom + 6)) + 'px';
};
const shut = p => { if (top) { if (p.matches(':popover-open')) p.hidePopover(); } else p.classList.remove('open'); p.__b.setAttribute('aria-expanded', false); };
document.addEventListener('scroll', e => pops.forEach(p => { if (isOpen(p) && e.target !== p) openPop(p, p.__b); }), { capture: true, passive: true });   // an open menu stays with its button
if (!top) document.addEventListener('pointerdown', e => pops.forEach(p => { if (!p.contains(e.target) && !p.__b.contains(e.target)) shut(p); }));
const menu = (bar, cls, label, icon, words, nodes, slim) => {
  const b = document.createElement('button'), p = document.createElement('div'); b.type = 'button'; b.className = 'wbt ' + cls; b.setAttribute('aria-haspopup', 'true'); b.setAttribute('aria-expanded', 'false'); b.title = label; b.setAttribute('aria-label', label);
  b.innerHTML = svg(icon) + (words ? `<span class="wbl">${E(words)}</span>` : ''); p.className = 'wbpop' + (slim ? ' slim' : ''); if (top) p.setAttribute('popover', 'auto');
  p.append(...nodes); p.__b = b; bar.append(b, p); pops.add(p);
  let was = false; b.addEventListener('pointerdown', () => { was = isOpen(p); });
  b.onclick = e => { if (was || (!e.detail && isOpen(p))) { was = false; shut(p); } else openPop(p, b); };
  if (top) p.addEventListener('toggle', e => { if (e.newState === 'closed') b.setAttribute('aria-expanded', false); });
  p.addEventListener('click', e => { if (e.target.closest('button')) shut(p); });
  return b;
};
// For whoever moves a bench (the lab guide does when it arrives): the menu that is open in it, to open again after the move
K.openMenu = el => { const p = [...pops].find(x => el.contains(x) && isOpen(x)); return () => { if (p) openPop(p, p.__b); }; };
// Brings a button that waits in a drawer or a menu into sight
K.reveal = node => { const t = node.closest('.wbtiles'), p = node.closest('.wbpop'); if (t && t.hidden) t.previousElementSibling.click(); if (p) openPop(p, p.__b); node.scrollIntoView({ block: 'nearest' }); };

/* ---------- Undo and redo ---------- */
let mine = null;   // the studio last touched: the keyboard belongs to it
const typing = e => e.target.closest && e.target.closest('input:not([type=range],[type=checkbox],[type=radio],[type=color]),textarea,select,[contenteditable]');
document.addEventListener('keydown', e => {
  if (!mine || !mine.el.isConnected || !(e.ctrlKey || e.metaKey) || e.altKey || typing(e) || document.querySelector('.modal')) return;
  const k = e.key.toLowerCase(); if (k === 'z' && !e.shiftKey) { e.preventDefault(); mine.undo(); } else if (k === 'y' || (k === 'z' && e.shiftKey)) { e.preventDefault(); mine.redo(); }
});
const history = (el, work, onChange) => {
  const past = [], next = []; let now = null, from = null, at = 0, down = false;
  const read = () => { try { return JSON.stringify(work.get()); } catch (e) { return now; } };
  const look = () => {
    if (now === null) return; const s = read(); if (s === now) return;
    const box = document.activeElement && el.contains(document.activeElement) && document.activeElement.matches('input,textarea') ? document.activeElement : null, t = performance.now();
    if (!(box && box === from && t - at < 1500)) { past.push(now); if (past.length > 60) past.shift(); }   // letters typed one after another are one step
    from = box; at = t; now = s; next.length = 0; onChange();
  };
  const go = (a, b) => { look(); if (!a.length) return; b.push(now); const s = a.pop(); work.set(JSON.parse(s)); now = read(); from = null; onChange(); };
  const h = { el, undo: () => go(past, next), redo: () => go(next, past), get can() { return [past.length > 0, next.length > 0]; }, look };
  ['pointerdown', 'keydown', 'focusin'].forEach(k => el.addEventListener(k, () => { mine = h; if (now === null) now = read(); }, true));   // what a studio opens with is not a step
  el.addEventListener('pointerdown', () => { down = true; }, true); ['pointerup', 'pointercancel'].forEach(k => addEventListener(k, () => { down = false; }));
  let seen = false; const timer = setInterval(() => { if (!el.isConnected) { if (seen) clearInterval(timer); return; } seen = true; if (!down) look(); }, 250);
  return h;
};

/* K.bench(el, { hand, shelf, start, run, float, more, set, paint })
   hand: the button that is always in reach · shelf: [[drawer, [[button, picture], …]], …], picture an SVG path, some HTML or a canvas
   start: { label, groups: [[heading, node], …] } · run, float, more: lists of nodes · set(data, setData): puts a step back
   paint(): draws the pictures again when day turns to night */
K.bench = (el, o) => {
  style(); el.classList.add('wb');
  const wrap = $('.kfigwrap', el), fig = $('.fig', wrap), panel = $('.kpanel', el), views = $('.kviews', wrap), sound = $('.ksound', wrap), work = el.__work;
  const bar = document.createElement('div'), desk = document.createElement('div'); bar.className = 'wbbar'; bar.setAttribute('role', 'toolbar'); bar.setAttribute('aria-label', 'Workbench'); desk.className = 'wbdesk';
  const t = (cls, label, icon, words) => { const b = document.createElement('button'); b.type = 'button'; b.className = 'wbt ' + cls; b.title = label; b.setAttribute('aria-label', label); b.innerHTML = svg(icon) + (words ? `<span class="wbl">${E(words)}</span>` : ''); return b; };
  const rule = () => { const r = document.createElement('span'); r.className = 'wbrule'; return r; };
  const undo = t('undo', 'Undo (Ctrl+Z)', I.undo), redo = t('redo', 'Redo (Ctrl+Y)', I.redo); bar.append(undo, redo, rule());
  if (o.start) { const nodes = o.start.groups.flatMap(([h, n]) => { const x = document.createElement('h4'); x.textContent = h; return h ? [x, n] : [n]; }); menu(bar, 'wbstart', o.start.label, I.start, o.start.label, nodes); }
  if (views) bar.append(views);
  if (o.run) { const r = document.createElement('div'); r.className = 'wbrun'; r.append(...o.run); bar.append(r); }
  const gap = document.createElement('span'); gap.className = 'wbgap'; bar.append(gap);
  const save = t('wbsave', 'Save project', I.save, 'Save'); save.onclick = () => { const s = $('.kproj .ksave', el) || $('.kproj a.btn', el); if (s) s.click(); }; bar.append(save);
  const snd = document.createElement('div'); if (sound) { const w = document.createElement('span'); w.textContent = 'Lab sounds'; snd.className = 'wbsnd'; snd.append(sound, w); }
  if (sound || o.more) menu(bar, 'wbmore', 'More tools', I.more, '', [...(o.more || []), ...(sound ? [snd] : [])], true);
  fig.before(bar, desk); desk.append(fig);
  if (o.float) { const f = document.createElement('div'); f.className = 'wbfloat'; f.append(...o.float); fig.append(f); }

  let shelf = null;
  const picture = (b, pic) => { const s = document.createElement('span'); s.className = 'wbi'; if (pic instanceof Node) s.append(pic); else s.innerHTML = /^M/.test(pic) ? svg(pic) : pic; const w = document.createElement('span'); w.textContent = b.textContent; b.className = 'wbtile ' + b.className.replace(/\b(btn|ghost|sm|y)\b/g, '').trim(); b.replaceChildren(s, w); return b; };
  if (o.shelf) {
    shelf = document.createElement('div'); shelf.className = 'wbshelf tools'; shelf.setAttribute('role', 'group'); shelf.setAttribute('aria-label', 'Tool cabinet');
    if (o.hand) shelf.append(picture(o.hand, I.hand));
    const open = d => shelf.querySelectorAll('.wbdr').forEach(x => { const on = x === d; x.setAttribute('aria-expanded', on); x.nextElementSibling.hidden = !on; });
    o.shelf.forEach(([name, list], i) => { const d = document.createElement('button'), box = document.createElement('div'); d.type = 'button'; d.className = 'wbdr'; d.textContent = name; d.setAttribute('aria-expanded', !i); box.className = 'wbtiles'; box.hidden = !!i;
      box.append(...list.map(([b, pic]) => picture(b, pic))); d.onclick = () => open(d); if (o.shelf.length === 1) d.hidden = true; shelf.append(d, box); });
  }
  const small = matchMedia('(max-width:820px)');
  const place = () => { if (!shelf) return; if (small.matches) { if (shelf.parentNode !== panel) panel.prepend(shelf); } else if (shelf.parentNode !== desk) desk.prepend(shelf); };
  small.addEventListener('change', place); place();
  new ResizeObserver(() => { const w = !!shelf && !small.matches && wrap.clientWidth >= 700; if (wrap.classList.contains('wbwide') !== w) { wrap.classList.toggle('wbwide', w); requestAnimationFrame(() => dispatchEvent(new Event('resize'))); } }).observe(wrap);

  const h = work ? history(el, { get: work.getData, set: d => (o.set ? o.set(d, work.setData) : work.setData(d)) }, () => { const [a, b] = h.can; undo.disabled = !a; redo.disabled = !b; }) : null;
  undo.disabled = redo.disabled = true; if (h) { undo.onclick = h.undo; redo.onclick = h.redo; } else { undo.hidden = redo.hidden = true; }
  if (o.paint) { let was = ''; const again = () => { const th = document.documentElement.getAttribute('data-theme') + STEM.T.ink; if (th !== was) { was = th; o.paint(); } if (el.isConnected || !was) setTimeout(again, 700); }; setTimeout(() => { o.paint(); again(); }, 0); }
  return { shelf, history: h, hide(yes) { if (shelf) shelf.hidden = yes; }, show(b) { const box = b && b.closest('.wbtiles'); if (box && box.hidden) box.previousElementSibling.click(); } };
};
})();
