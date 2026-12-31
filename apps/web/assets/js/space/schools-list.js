/* The list of schools (#schools), for visitors and for people signed in. Loaded when the page opens (portal.js).
   Your own school stands first with its everyday links. The others stand under their region, a few at a time, and the
   demo schools under a heading of their own. Searching or choosing a region looks through all of them. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const FEW = 8;
const css = document.createElement('style');
css.textContent = `
.sdmine{display:flex;flex-wrap:wrap;align-items:center;gap:14px 18px;padding:18px 20px;margin-bottom:26px;border:1px solid var(--line2);border-radius:14px;background:var(--panel)}
.sdmine>div{flex:1 1 220px;min-width:0}.sdmine small{color:var(--mut)}.sdmine h3{margin:0;font-size:19px;line-height:1.25}
.sdmine nav{display:flex;flex-wrap:wrap;align-items:center;gap:6px 18px}.sdmine nav a:not(.btn){display:inline-flex;align-items:center;min-height:44px}
.sdfind{display:flex;flex-wrap:wrap;gap:10px;margin-bottom:8px}.sdfind .fsearch{flex:1 1 260px}.sdfind select{flex:0 1 240px;min-height:44px}
.sdgrp{margin-top:26px}.sdgrp>header{display:flex;align-items:baseline;gap:10px;margin-bottom:10px}.sdgrp h3{margin:0;font-size:18px}.sdgrp header span,.sdgrp>p{color:var(--mut);font-size:14px}.sdgrp>p{margin:-6px 0 10px}
.sdrows{border:1px solid var(--line2);border-radius:14px;background:var(--panel);overflow:hidden}
.sdrows .schcard{display:grid;grid-template-columns:44px minmax(0,1fr) minmax(0,220px) 20px;gap:4px 16px;align-items:center;padding:14px 18px;border:0;border-radius:0;box-shadow:none;background:none}
.sdrows .schcard+.schcard{border-top:1px solid var(--line2)}.sdrows .schcard:hover{background:color-mix(in srgb,var(--pc,#1d4ed8) 6%,transparent)}
.sdrows .schcard:focus-visible{outline:3px solid var(--pc,#1d4ed8);outline-offset:-3px}
.sdrows .slg,.sdmine .slg{width:44px;height:44px;border-radius:10px}.sdrows .slg.none{font-size:19px}.sdmine .slg{width:56px;height:56px}
.sdname b{font-size:16px;line-height:1.3}.sdname small{display:block;color:var(--mut);line-height:1.4}.sdplace{display:flex;align-items:center;gap:6px;color:var(--ink2,var(--ink));font-size:14.5px}
.sdplace .ico,.sdgo{width:16px;height:16px;color:var(--mut);flex:none}.sdall{margin-top:10px}
.sdjoin{display:flex;flex-wrap:wrap;align-items:center;gap:10px 22px;margin-top:34px;padding-top:22px;border-top:1px solid var(--line2)}.sdjoin p{flex:1 1 280px;margin:0}.sdjoin a:not(.btn){display:inline-flex;align-items:center;min-height:44px}
@media(max-width:640px){.sdrows .schcard{grid-template-columns:44px minmax(0,1fr) 16px;padding:14px}.sdrows .slg{grid-row:1/3;align-self:start}.sdplace{grid-column:2;grid-row:2}.sdgo{grid-column:3;grid-row:1/3}.sdfind select{flex:1 1 100%}.sdmine{padding:16px}}`;
document.head.appendChild(css);

const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#1d4ed8';
const same = (a, b) => (a || '').trim().toLowerCase() === (b || '').trim().toLowerCase();
const logo = s => s.logo && !STEM.lowData.skip(s.logo) ? `<img class="slg" src="${E(s.logo)}" alt="">` : `<span class="slg none" aria-hidden="true" style="--sc:${hex(s.color)};--son:${ui.onColor(hex(s.color))}">${E((s.name || '?').trim().charAt(0))}</span>`;
const count = n => `${n} school${n === 1 ? '' : 's'}`;

STEM.schoolsList = async box => {
  const list = await safe(() => STEM.store.listSchools(), []), my = STEM.state.mySchool, u = STEM.state.user;
  const many = new Set(list.map(s => s.country).filter(Boolean)).size > 1;   // the country is named only where there is more than one
  const region = s => s.is_demo ? 'demo' : [s.region || (many ? '' : 'Other places'), many ? s.country : ''].filter(Boolean).join(', ') || 'Other places';
  const groups = new Map(); list.forEach(s => { const k = region(s); groups.set(k, [...(groups.get(k) || []), s]); });
  const last = k => k === 'demo' ? 2 : k === 'Other places' ? 1 : 0, keys = [...groups.keys()].sort((a, b) => last(a) - last(b) || a.localeCompare(b));
  const text = new Map(list.map(s => [s, [s.name, s.name_am, s.city, s.region, s.country, s.tagline].join(' ').toLowerCase()]));
  const row = s => { const town = same(s.city, s.region) || s.is_demo ? [s.city, same(s.city, s.region) ? '' : s.region].filter(Boolean).join(', ') : s.city;
    return `<a class="schcard" ${STEM.at.link('s/' + s.slug)}>${logo(s)}<span class="sdname"><b>${E(s.name)}</b>${STEM.demoTag(s)}${s.name_am && !same(s.name_am, s.name) ? `<small lang="am">${E(s.name_am)}</small>` : ''}${s.tagline ? `<small>${E(s.tagline)}</small>` : ''}</span>
      <span class="sdplace">${town ? ico('pin') + `<span>${E(town)}</span>` : ''}</span>${ico('chev', 'sdgo')}</a>`; };
  const links = !my || !u ? '' : [['#my/school/timetable', 'Timetable'], ['#my/school/notices', 'Notices'], ['#s/' + my.slug, 'School site']].map(([h, t]) => `<a href="${E(h)}">${t}</a>`).join('');
  box.innerHTML = `
    ${my && u ? `<section class="sdmine" style="--sc:${hex(my.color)}">${logo(my)}<div><small>Your school</small><h3>${E(my.name)}</h3></div><nav aria-label="Your school"><a class="btn" href="#my/school">Open my portal</a>${links}</nav></section>` : ''}
    <div class="sdfind"><div class="fsearch">${ico('search')}<input type="search" class="sq" placeholder="Search by school name or town" aria-label="Search schools"></div>
      ${keys.length > 1 ? `<select class="sreg" aria-label="Region"><option value="">All regions</option>${keys.map(k => `<option value="${E(k)}">${E(k === 'demo' ? 'Demo schools' : k)}</option>`).join('')}</select>` : ''}</div>
    <p class="muted scount" role="status"></p><div class="sdlist"></div>
    <p class="empty snone" hidden>No school matches. Try another name or town.</p>
    <div class="sdjoin schcta"><p>Is your school not here yet?</p><a class="btn" href="#signup-school">Bring your school</a><a href="#signup-teacher">I teach at a school on Supademy</a></div>`;
  const q = box.querySelector('.sq'), reg = box.querySelector('.sreg'), out = box.querySelector('.sdlist'), open = new Set();
  const draw = () => {
    const v = q.value.toLowerCase().trim(), only = reg ? reg.value : ''; let n = 0;
    out.innerHTML = keys.filter(k => !only || k === only).map(k => {
      const all = groups.get(k).filter(s => !v || text.get(s).includes(v)); n += all.length; if (!all.length) return '';
      const some = v || only || open.has(k) || all.length <= FEW + 2 ? all : all.slice(0, FEW);
      return `<section class="sdgrp"><header><h3>${E(k === 'demo' ? 'Demo schools' : k)}</h3><span>${count(all.length)}</span></header>${k === 'demo' ? '<p>Made-up schools with sample data, to look around in.</p>' : ''}
        <div class="sdrows">${some.map(row).join('')}</div>${some.length < all.length ? `<button type="button" class="btn ghost sm sdall" data-k="${E(k)}">Show all</button>` : ''}</section>`; }).join('');
    box.querySelector('.scount').textContent = v || only ? count(n) : ''; box.querySelector('.snone').hidden = n > 0 || !list.length;
    if (!list.length) out.innerHTML = '<p class="empty">No schools are listed yet.</p>';
  };
  q.oninput = draw; if (reg) reg.onchange = draw;
  out.onclick = e => { const b = e.target.closest('.sdall'); if (!b) return; const at = [...out.querySelectorAll('.sdgrp')].indexOf(b.closest('.sdgrp')); open.add(b.dataset.k); draw(); const next = out.querySelectorAll('.sdgrp')[at].querySelectorAll('.schcard')[FEW]; if (next) next.focus(); };
  draw();
};
})();
