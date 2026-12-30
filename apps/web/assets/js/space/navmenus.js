/* Supademy 3.2: a dropdown for each product in the top bar.
   What is inside comes from the same table as the product's side menu (nav.js), so both show the same groups in the same order:
   1. what anyone can do here, 2. "My ...", 3. the role's tools. A visitor sees what is public and, last, a sign-up link.
   Each also has one live card. The Labs menu keeps its search and subjects (labsmenu.js) and takes its links from the same table. */
(() => {
const { E } = STEM.ui, ico = n => STEM.ico ? STEM.ico(n) : '';
const me = () => STEM.state.user;
const row = x => `<a class="pmrow" href="${E(x.href)}"><span class="pmi">${ico(x.icon)}</span><span><b>${E(x.label)}</b>${x.line ? `<small>${E(x.line)}</small>` : ''}</span></a>`;
// the groups and the sign-up link of one product, as the dropdown shows them
// Supademy 3.3: a dropdown shows at most six links; the rest are in the product's side menu, one tap away ("More in …").
const MAXROWS = 6;
STEM.productGroupsHTML = (id, u = me()) => {
  let groups = STEM.nav.groups(id, u), su = !u && STEM.nav.signup(id), left = MAXROWS, cut = false;
  groups = groups.map(gr => { const items = gr.items.slice(0, Math.max(0, left)); if (items.length < gr.items.length) cut = true; left -= items.length; return { ...gr, items }; }).filter(gr => gr.items.length);
  const p = STEM.products.get(id), more = cut && p ? `<a class="pmsign pmmore" href="${E(STEM.productHref(p, u))}" data-from="${E(id)}">More in ${E(p.name)} ${ico('arrow')}</a>` : '';
  return groups.map(gr => `<div class="pmgrp"${gr.title ? ` data-g="${E(gr.title)}"` : ''}>${gr.title ? `<p class="pmgt">${E(gr.title)}</p>` : ''}${gr.items.map(row).join('')}</div>`).join('')
    + more + (su ? `<a class="pmsign" href="${E(su[1])}" data-from="${E(id)}">${E(su[0])} ${ico('arrow')}</a>` : '');
};
const FEATURE = {
  academy: () => `<b>${ico('spark')} AI tutor in every lesson</b><p>Stuck? Ask for a hint. It guides you; it does not do the work for you.</p>`,
  challenges: () => `<div class="pmlive" data-live="comp">${STEM.ui.skeleton('Loading competitions…', 2)}</div>`,
  tutors: () => `<b>${ico('shield')} Every tutor is checked</b><p>The Supademy team sees each tutor’s ID and calls a reference before families can find them.</p><a class="pmgo" href="#tutors/how">How it works ${ico('arrow')}</a>`,
  school: () => `<b>${ico('school')} Run the whole school</b><p>Terms, sections, attendance, marks, report cards and parents, with a website for every school.</p>`
};
STEM.productMenu = (id, u = me()) => { const head = STEM.nav.head(id), p = STEM.products.get(id); if (!head || !p || id === 'studio') return '';
  return `<div class="pmwrap" style="--pc:${p.color}"><div class="pmhead"><b>${E(head[0])}</b><small>${E(head[1])}</small></div><div class="pmgrid"><div class="pmlist">${STEM.productGroupsHTML(id, u)}</div><div class="pmfeat">${(FEATURE[id] || (() => ''))()}</div></div></div>`; };

// "More": the products this person has not chosen, then the places that are not a product
STEM.moreMenu = (u = me(), rest = []) => {
  const links = [['#community', 'users', 'Community and clubs', 'Clubs, stories and events'], ['#blog', 'book', 'Blog', 'Stories from learners and teachers'], ['#about', 'globe', 'About Supademy', 'Who we are'], ['#help', 'message', 'Help', 'Answers and how to reach us']];
  return `<div class="pmwrap" style="--pc:#475569"><div class="pmhead"><b>More</b><small>Everything else in Supademy.</small></div><div class="pmlist pmone">
    ${rest.length ? `<div class="pmgrp" data-g="More products"><p class="pmgt">More products</p>${rest.map(p => row({ href: STEM.productHref(p, u), icon: p.id, label: p.short, line: p.line })).join('')}</div>` : ''}
    <div class="pmgrp">${links.map(([href, icon, label, line]) => row({ href, icon, label, line })).join('')}</div></div></div>`;
};

// live parts, filled the first time a menu opens
STEM.productMenuFill = async box => { const live = box.querySelector('.pmlive[data-live="comp"]'); if (!live || live.dataset.done) return; live.dataset.done = '1';
  let list = []; try { list = (await STEM.store.listCompetitions()).filter(c => STEM.competitionPhase && STEM.competitionPhase(c) === 'open'); } catch (e) {}
  live.innerHTML = list.length ? `<b>${ico('live')} Open now</b>${list.slice(0, 2).map(c => `<a class="pmcomp" href="#competition/${E(c.id)}" style="--cc:${E(c.color)}"><span>${E(c.subject || 'Any subject')}</span><b>${E(c.title)}</b><small>${c.entrants} joined</small></a>`).join('')}<a class="pmgo" href="#competitions">Every competition ${ico('arrow')}</a>`
    : `<b>${ico('live')} Competitions</b><p>New competitions are on the way. Schools can run their own.</p><a class="pmgo" href="#competitions">See them ${ico('arrow')}</a>`; };
})();
