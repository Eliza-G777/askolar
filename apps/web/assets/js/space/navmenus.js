/* The dropdown of each product in the top bar.
   What is inside comes from the same table as the product's side menu (nav.js), so both show the same groups in the same order:
   1. what anyone can do here, 2. "My ...", 3. the role's tools. A visitor sees what is public and, last, a sign-up link.
   Every menu is built the same way: groups with a heading, side by side when there are more than five links. Compete starts with the
   competitions themselves. The Labs menu keeps its search and subjects (labsmenu.js) and takes its links from the same table. */
(() => {
const { E } = STEM.ui, ico = n => STEM.ico ? STEM.ico(n) : '';
const me = () => STEM.state.user;
const row = x => `<a class="pmrow" href="${E(x.href)}"><span class="pmi">${ico(x.icon)}</span><span><b>${E(x.label)}</b>${x.line ? `<small>${E(x.line)}</small>` : ''}</span></a>`;
const group = gr => `<div class="pmgrp"${gr.title ? ` data-g="${E(gr.title)}"` : ''}>${gr.title ? `<p class="pmgt">${E(gr.title)}</p>` : ''}${gr.items.map(row).join('')}</div>`;
// at most eight links; the rest are in the product's side menu, one tap away ("More in …")
const MAXROWS = 8;
const parts = (id, u) => {
  const su = !u && STEM.nav.signup(id), p = STEM.products.get(id); let left = MAXROWS, cut = false;
  const groups = STEM.nav.groups(id, u).map((gr, n) => { const items = gr.items.slice(0, Math.max(0, left)); if (items.length < gr.items.length) cut = true; left -= items.length; return { ...gr, title: gr.title || (n ? '' : STEM.nav.head(id)[0]), items }; }).filter(gr => gr.items.length);
  return { groups, end: (cut && p ? `<a class="pmsign pmmore" href="${E(STEM.productHref(p, u))}" data-from="${E(id)}">More in ${E(p.name)}</a>` : '') + (su ? `<a class="pmsign" href="${E(su[1])}" data-from="${E(id)}">${E(su[0])}</a>` : '') };
};
STEM.productGroupsHTML = (id, u = me()) => { const x = parts(id, u); return x.groups.map(group).join('') + x.end; };
// the groups in one column, or in two of about the same height (never out of order)
const columns = groups => { const n = groups.map(g => g.items.length + 1), all = n.reduce((a, b) => a + b, 0); if (groups.length < 2 || all - groups.length <= (groups[0].items.length < 2 ? 6 : 5)) return [groups];
  let best = 1, d = 1e9, sum = 0; n.slice(0, -1).forEach((x, i) => { sum += x; const e = Math.abs(all - 2 * sum); if (e < d) { d = e; best = i + 1; } }); return [groups.slice(0, best), groups.slice(best)]; };
const menu = (groups, { first = '', end = '', note = '' } = {}) => { const cols = columns(groups);
  return `<div class="pmwrap" data-cols="${cols.length + (first ? 1 : 0)}">${first}<div class="pmlist" style="--n:${cols.length}">${cols.map(c => `<div class="pmcol">${c.map(group).join('')}</div>`).join('')}${end}</div>${note}</div>`; };
STEM.productMenu = (id, u = me()) => { if (!STEM.nav.head(id) || !STEM.products.get(id) || id === 'studio') return ''; const x = parts(id, u);
  return menu(x.groups, { end: x.end,
    first: id === 'challenges' ? `<div class="pmlive" data-live="comp"><p class="pmgt">Competitions</p>${STEM.ui.skeleton('Loading competitions…', 3)}</div>` : '',
    note: id === 'tutors' ? `<p class="pmnote">${ico('shield')}<span>Every tutor is checked</span></p>` : '' }); };

// "More": the products this person has not chosen, then the places that are not a product
STEM.moreMenu = (u = me(), rest = []) => menu([
  ...(rest.length ? [{ title: 'More products', items: rest.map(p => ({ href: STEM.productHref(p, u), icon: p.id, label: p.short, line: p.line })) }] : []),
  { title: 'Supademy', items: [['#community', 'users', 'Community and clubs', 'Clubs, stories and events'], ['#blog', 'book', 'Blog', 'Stories from learners and teachers'], ['#about', 'globe', 'About Supademy', 'Who we are'], ['#help', 'message', 'Help', 'Answers and how to reach us']].map(([href, icon, label, line]) => ({ href, icon, label, line })) }]);

// the competitions, filled the first time the menu opens: open ones by their last day, then the coming ones, then the latest results
STEM.productMenuFill = async box => { const live = box.querySelector('.pmlive[data-live="comp"]'); if (!live || live.dataset.done) return; live.dataset.done = '1';
  const at = x => new Date(x).getTime(), ph = STEM.competitionPhase; let all = [];
  try { all = (await STEM.store.listCompetitions()).filter(c => c.status !== 'draft' && (!c.previous_id || c.mine)); } catch (e) { delete live.dataset.done; }
  const of = (k, by) => all.filter(c => ph(c) === k).sort(by), next = [...of('open', (a, b) => at(a.ends_at) - at(b.ends_at)), ...of('soon', (a, b) => at(a.starts_at) - at(b.starts_at))].slice(0, 5);
  const list = [...next, ...of('past', (a, b) => at(b.ends_at) - at(a.ends_at)).slice(0, next.length > 3 ? 0 : 2)];
  live.innerHTML = `<p class="pmgt">Competitions</p>${list.map(c => `<a class="pmcomp" data-ph="${ph(c)}" href="#competition/${E(c.id)}"><b>${E(c.title)}</b><small><span>${E(STEM.competitionWhen(c))}</span>${c.entrants ? `<span>${c.entrants} joined</span>` : ''}</small></a>`).join('')
    || '<p class="pmnone">New competitions are on the way. Schools can run their own.</p>'}<a class="pmsign" href="#competitions">Every competition</a>`; };
})();
