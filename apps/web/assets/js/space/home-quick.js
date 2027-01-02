/* Shortcuts on every home: each person picks the pages they use most, from the pages their own menus have.
   STEM.homeQuick(box, { '#my/academy': '5 to do' }) fills box. Kept on this device, for each person. Loaded by name. */
(() => {
const style = document.createElement('style'); style.textContent = `
.hq{padding:16px;border:1px solid var(--line);border-radius:var(--r,16px);background:var(--panel);min-width:0}
.hq>header{display:flex;align-items:center;justify-content:space-between;gap:10px;margin:0 0 10px}.hq h3{margin:0;font-size:17px}
:root .hq .hqb{min-height:40px;padding:0 10px;border:0;border-radius:10px;background:none;box-shadow:none;color:var(--brand-ink);font:inherit;font-weight:600;font-size:14.5px;cursor:pointer}.hq .hqb:hover{background:var(--surface)}
.hqs{display:grid;grid-template-columns:repeat(auto-fit,minmax(84px,1fr));gap:4px;margin:0;padding:0;list-style:none}
.hqs li{position:relative;min-width:0}
.hqs a,.hqs .hqi{display:grid;justify-items:center;align-content:start;gap:6px;height:100%;padding:12px 6px 10px;border-radius:14px;color:var(--ink);text-decoration:none;text-align:center}
.hqs a:hover{background:var(--surface)}
.hqs em{display:grid;place-items:center;width:46px;height:46px;border-radius:14px;background:color-mix(in srgb,var(--tint) 11%,var(--panel));color:var(--brand-ink)}.hqs em .ico{width:23px;height:23px}
.hqs b{font-size:var(--text);line-height:1.25;font-weight:650;overflow-wrap:anywhere}.hqs small{font-size:var(--text);line-height:1.3;color:var(--mut)}
.hqe{display:flex;justify-content:center;gap:4px;margin-top:2px}
:root .hqe button{display:grid;place-items:center;width:32px;height:32px;min-height:0;padding:0;border:1px solid var(--line2);border-radius:9px;background:var(--panel);box-shadow:none;color:var(--ink);cursor:pointer}.hqe button:disabled{opacity:.35}.hqe .ico{width:15px;height:15px}.hqe [data-m="-1"] .ico{transform:rotate(180deg)}
.hqadd{display:grid;gap:12px;margin-top:14px;padding-top:14px;border-top:1px solid var(--line)}
.hqadd p{margin:0;color:var(--mut);font-size:var(--text)}.hqadd h4{margin:0 0 6px;font-size:var(--text);color:var(--mut)}.hqadd div>span{display:flex;flex-wrap:wrap;gap:8px}
:root .hqadd [data-add]{display:inline-flex;align-items:center;gap:6px;min-height:42px;padding:0 13px;border:1px solid var(--line2);border-radius:99px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;font-size:var(--text);font-weight:600;cursor:pointer}.hqadd [data-add]:hover{border-color:var(--brand)}.hqadd .ico{width:15px;height:15px}
@media(max-width:560px){.hq{padding:12px 10px}.hqs{grid-template-columns:repeat(4,minmax(0,1fr));gap:2px}.hqs.on{grid-template-columns:repeat(3,minmax(0,1fr))}.hqs a,.hqs .hqi{padding:8px 2px}.hqs b{font-size:var(--text)}.hqs small{font-size:var(--small)}}`;
document.head.append(style);
const { E } = STEM.ui, ico = STEM.ico, MAX = 8;
const FIRST = { student: ['#my/academy', '#my/labs', '#competitions', '#my/tutors', '#books', '#ai', '#my/academy/grades', '#classes'], teacher: ['#classes', '#my/academy/marking', '#my/academy/attendance', '#learn', '#my/labs/teach', '#my/academy/gradebook', '#exams', '#my/challenges/organize'],
  tutor: ['#my/tutors/requests', '#my/tutors/courses', '#my/tutors/payments', '#my/tutors/messages', '#lectures', '#my/tutors/profile'], parent: ['#my/family', '#my/tutors', '#my/tutors/mine', '#my/tutors/payments', '#my/home/notifications', '#schools'],
  admin: ['#my/admin/users', '#my/admin/schools', '#my/admin/tutors', '#my/admin/reports', '#competitions', '#my/admin/news', '#my/admin/products', '#setup'] };
FIRST.educator = FIRST.teacher; FIRST.pending = ['#my/labs', '#books', '#competitions', '#my/home/settings'];
// every page the menus of this person hold, once
const pages = () => { const S = STEM.shell, out = new Map(), put = (group, i) => { if (i && i.href && !i.soon && !out.has(i.href)) out.set(i.href, { href: i.href, label: i.href === '#competitions' ? 'Compete' : i.label, icon: i.icon || 'arrow', group }); };
  const r = STEM.state.user.role, P = id => (STEM.products.get && STEM.products.get(id)) || {};
  for (const a of [...S.myApps(), ...S.moreApps(), ...S.adminApps().map(x => ({ ...S.APPS[x.id], admin: 1 })), S.APPS.home]) { const id = a.id === 'family' ? 'school' : a.id, items = S.groupsFor(a).flatMap(g => g.items), name = a.admin ? 'Administration' : a.name || P(id).name || '';
    items.forEach(i => put(name, i.key !== 'overview' || a.id === 'home' ? i : { ...i, label: a.admin ? 'Administration' : r === 'tutor' && a.id === 'tutors' ? i.label : name || i.label, icon: a.icon || i.icon }));
    if (!a.admin && a.id !== 'home') STEM.nav.groups(id).flatMap(g => g.items).forEach(i => put(name, i)); }
  return out; };
STEM.homeQuick = (box, notes = {}) => {
  const u = STEM.state.user; if (!u || !box) return; const KEY = 'askolarQuick:' + u.id, all = pages(); let edit = false;
  let mine; try { mine = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) {}
  let list = (Array.isArray(mine) ? mine : (FIRST[u.role] || FIRST.pending)).filter(h => all.has(h)).slice(0, MAX);
  const save = () => { try { localStorage.setItem(KEY, JSON.stringify(list)); } catch (e) {} };
  const face = x => `<em>${ico(x.icon)}</em><b>${E(x.label)}</b>`;
  const draw = () => { const left = [...all.values()].filter(x => !list.includes(x.href)), groups = [...new Set(left.map(x => x.group))];
    box.className = 'hq'; box.setAttribute('aria-label', 'Your shortcuts');
    box.innerHTML = `<header><h3>Shortcuts</h3><button type="button" class="hqb" data-edit aria-expanded="${edit}">${edit ? 'Done' : 'Change'}</button></header><ul class="hqs${edit ? ' on' : ''}">${list.map((h, i) => { const x = all.get(h);
      return `<li data-h="${E(h)}">${edit ? `<div class="hqi">${face(x)}<span class="hqe"><button type="button" data-m="-1" aria-label="Move earlier"${i ? '' : ' disabled'}>${ico('arrow')}</button><button type="button" data-off aria-label="Remove">${ico('x')}</button><button type="button" data-m="1" aria-label="Move later"${i < list.length - 1 ? '' : ' disabled'}>${ico('arrow')}</button></span></div>` : `<a href="${E(h)}">${face(x)}${notes[h] ? `<small>${E(notes[h])}</small>` : ''}</a>`}</li>`; }).join('')}</ul>` +
      (edit ? `<div class="hqadd"><p>${list.length >= MAX ? 'Eight is the most. Remove one to add another.' : 'Tap a page to add it here.'}</p>${list.length >= MAX ? '' : groups.map(g => `<div><h4>${E(g)}</h4><span>${left.filter(x => x.group === g).map(x => `<button type="button" data-add="${E(x.href)}">${ico('plus')}<span>${E(x.label)}</span></button>`).join('')}</span></div>`).join('')}<div><button type="button" class="hqb" data-first>Back to the usual ones</button></div></div>` : ''); };
  box.onclick = e => { const b = e.target.closest('button'); if (!b) return; const d = b.dataset, h = (b.closest('li') || { dataset: {} }).dataset.h, i = list.indexOf(h);
    if ('edit' in d) edit = !edit; else if (d.add) list.push(d.add); else if ('off' in d) list.splice(i, 1); else if (d.m) { const j = i + +d.m; [list[i], list[j]] = [list[j], list[i]]; } else if ('first' in d) list = (FIRST[u.role] || FIRST.pending).filter(x => all.has(x));
    if (!('edit' in d)) save(); draw();
    const back = 'edit' in d ? '[data-edit]' : d.m ? `li[data-h="${CSS.escape(h)}"] [data-m="${d.m}"]:not(:disabled),li[data-h="${CSS.escape(h)}"] [data-off]` : '[data-edit]'; const f = box.querySelector(back); if (f) f.focus({ preventScroll: true }); };
  draw();
};
})();
