/* Sponsors and funders of competitions: the box on a competition's page, the sponsor's page and the organizers' money page.
   Loaded by name (arena.js, arena-org.js). The data and its rules: store-arena.js and 20270203120000_supademy_competition_money.sql.
   Supademy holds no money: a sponsor sends it to the organizers, and the organizers say that it arrived. */
(() => {
const style = document.createElement('style'); style.textContent = `
.fbar{display:flex;height:12px;border-radius:99px;overflow:hidden;background:var(--line)}.fbar i{display:block;height:100%;background:var(--brand)}.fbar i+i{background:color-mix(in srgb,var(--brand) 38%,var(--line))}
.fnums{display:flex;flex-wrap:wrap;gap:4px 18px;margin:8px 0 0;font-size:15px;color:var(--mut)}.fnums .money{color:var(--ink);font-size:18px}
.fuse{list-style:none;margin:10px 0 0;padding:0;display:grid;gap:6px}.fuse li{display:flex;justify-content:space-between;gap:12px;padding:8px 0;border-top:1px solid var(--line)}.fuse li:first-child{border-top:0}
.spgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(270px,1fr));gap:14px}
.spcard{display:grid;gap:10px;align-content:start;padding:16px;border:1px solid var(--line);border-top:4px solid var(--cc,var(--brand));border-radius:16px;background:var(--panel)}.spcard h3{margin:0;font-size:18px}.spcard p{margin:0}
.fquick{display:flex;flex-wrap:wrap;gap:8px}:root .fquick button{min-height:42px;padding:0 14px;border:1px solid var(--line2);border-radius:99px;background:var(--panel);color:var(--ink);font:inherit;font-weight:600;box-shadow:none}:root .fquick button[aria-pressed=true]{border-color:var(--brand);color:var(--brand-ink);background:color-mix(in srgb,var(--brand) 12%,var(--panel))}
.foffer{display:grid;gap:8px;padding:14px 0;border-top:1px solid var(--line)}.foffer:first-child{border-top:0;padding-top:0}.foffer header{display:flex;flex-wrap:wrap;align-items:center;gap:8px}.foffer header .chip2{margin-left:auto}.foffer p{margin:0}
.fpay{padding:12px;border-radius:12px;background:var(--soft);white-space:pre-line;overflow-wrap:anywhere}
.fsteps{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;margin:18px 0;padding:0;list-style:none;counter-reset:f}.fsteps li{padding:14px;border-radius:14px;background:var(--soft);counter-increment:f}.fsteps b{display:block}.fsteps b::before{content:counter(f) '. '}
.ffoot{margin-top:18px}`; document.head.appendChild(style);
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe, WAYS = STEM.PAY_WAYS || {};
const birr = n => `<b class="money">${(+n || 0).toLocaleString('en-US', { maximumFractionDigits: 2 })}</b> <span>birr</span>`;
const FOR = { any: 'What is needed most', prizes: 'Prizes', costs: 'Costs' }, USED = { prize: 'Prizes', cost: 'Costs', organizer: 'The organizers’ work' };
const STATE = { offered: ['Waiting for an answer', 'amber'], accepted: ['Accepted: send the money', 'blue'], sent: ['Sent: waiting for a yes', 'amber'], received: ['The money arrived', 'green'], declined: ['The organizers said no', ''], withdrawn: ['You took it back', ''] };
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#2546d2', me = () => STEM.state.user;
const canGive = u => !!u && !['student', 'pending'].includes(u.role);
const bar = m => { const g = +m.goal || 1, a = Math.min(100, 100 * m.received / g), b = Math.min(100 - a, 100 * (+m.promised || 0) / g);
  return `<div class="fbar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${Math.round(a)}" aria-label="Money that arrived"><i style="width:${a}%"></i><i style="width:${b}%"></i></div>
  <p class="fnums"><span>${birr(m.received)} <span>arrived</span></span>${+m.promised ? `<span>${birr(m.promised)} <span>promised</span></span>` : ''}<span>${birr(m.goal)} <span>needed</span></span></p>`; };
const usedList = m => { const u = m.used || {}, l = ['prize', 'cost', 'organizer'].filter(k => +u[k]); return l.length ? `<ul class="fuse" aria-label="What the money was used for">${l.map(k => `<li><span>${USED[k]}</span><span>${birr(u[k])}</span></li>`).join('')}</ul>` : ''; };
const shareLine = m => +m.share ? `<p class="note"><span>The organizers keep at most</span> <b>${+m.share}%</b> <span>for their work. The rest goes to prizes and costs.</span></p>` : '<p class="note">All of it goes to prizes and costs. The organizers keep nothing.</p>';

/* ---------- The offer form ---------- */
const offer = (c, done) => {
  const u = me(), m = ui.modal(`<h3>Support this competition</h3><p data-noi18n>${E(c.title)}</p><form class="stackform foform">
    <label>Name of the sponsor <small class="muted">(you, a shop, a company or a group)</small><input name="name" required minlength="2" maxlength="80" value="${E(u.full_name || '')}"></label>
    <label>Amount in birr<input name="amount" type="number" required min="50" max="10000000" step="1" inputmode="numeric" value="1000"></label>
    <div class="fquick" role="group" aria-label="Choose an amount">${[500, 1000, 5000, 20000].map(n => `<button type="button" data-n="${n}" aria-pressed="${n === 1000}">${n.toLocaleString('en-US')}</button>`).join('')}</div>
    <label>What is it for?<select name="for_what">${Object.entries(FOR).map(([k, v]) => `<option value="${k}">${v}</option>`).join('')}</select></label>
    <label>A message to the organizers <small class="muted">(optional)</small><textarea name="message" rows="2" maxlength="500"></textarea></label>
    <label class="check"><input type="checkbox" name="named" checked> Show this name on the competition’s page</label>
    <details><summary>Add a link or a logo</summary><label>Link<input name="url" type="url" maxlength="255" placeholder="https://"></label><label>Logo link<input name="logo_url" type="url" maxlength="255" placeholder="https://"></label></details>
    <p class="note">${ico('shield')} <span>You pay nothing now. The organizers answer first and tell you where to send it. Supademy holds no money.</span></p>
    <p class="formmsg" role="alert"></p><div class="row end"><button type="button" class="btn ghost c">Close</button><button class="btn y">Send the offer</button></div></form>`);
  const f = m.el.querySelector('.foform'), qs = f.querySelectorAll('.fquick button'), mark = () => qs.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.n === f.amount.value)));
  qs.forEach(b => b.onclick = () => { f.amount.value = b.dataset.n; mark(); }); f.amount.oninput = mark; f.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'), msg = f.querySelector('.formmsg'); b.disabled = true; msg.textContent = '';
    try { const v = n => f.elements[n].value.trim(); if ([v('url'), v('logo_url')].some(x => x && !/^https:\/\//i.test(x))) throw new Error('Links must start with https://');
      await store().offerCompetitionFund(c.id, { name: v('name'), amount: v('amount'), for_what: v('for_what'), message: v('message'), url: v('url'), logo_url: v('logo_url'), named: f.elements.named.checked }); m.close(); ui.toast('Thank you! The organizers have been told.'); done(); }
    catch (er) { b.disabled = false; msg.textContent = ui.err(er); } };
};
// one button: offer, or how to get an account that can
const giveBtn = (c, cls = 'btn y') => { const u = me(); return !u ? `<a class="${cls} fgive" href="#login" data-back="${E(c.id)}">Log in to support it</a>` : canGive(u) ? `<button type="button" class="${cls} fgive" data-c="${E(c.id)}">Support this competition</button>` : '<p class="note">An adult with their own account can support it: a parent, a teacher or a company.</p>'; };
const wireGive = (el, list, done) => el.querySelectorAll('.fgive').forEach(b => b.onclick = () => { if (b.dataset.back) { try { sessionStorage.setItem('dscNext', 'my/challenges/sponsor'); } catch (e) {} return; } offer(list.find(c => c.id === b.dataset.c), done); });

/* ---------- On the competition's public page ---------- */
const box = async (slot, comp) => {
  const m = await safe(() => store().competitionMoney(comp.id), null); if (!m || !slot.isConnected || (!m.open && !+m.received)) return;
  slot.innerHTML = `<section class="card cfund"><h2 class="ah">${ico('wallet')} ${m.open ? 'Help make it happen' : 'Paid for by its sponsors'}</h2>${bar(m)}${m.note ? `<p>${E(m.note)}</p>` : ''}${usedList(m)}${shareLine(m)}
    ${m.open && !comp.organizer ? `<div class="row">${giveBtn({ id: m.id })}<a class="btn ghost" href="#sponsor">How it works</a></div>` : ''}${comp.organizer ? `<p><a class="btn ghost sm" href="#my/challenges/organize/${E(m.id)}/money">Money and sponsors</a></p>` : ''}</section>`;
  wireGive(slot, [{ id: m.id, title: comp.title }], () => { location.hash = 'my/challenges/sponsor'; });
};

/* ---------- The sponsor's page ---------- */
const mineCard = f => { const [t, tone] = STATE[f.status] || STATE.offered;
  return `<article class="foffer" data-f="${E(f.id)}"><header><b><a href="#competition/${E(f.competition_id)}" data-noi18n>${E(f.title)}</a></b>${birr(f.amount)}${D.chip(t, tone)}</header>
    <p class="note"><span>Offered as</span> <span data-noi18n>${E(f.name)}</span> · <span>Hosted by</span> <span data-noi18n>${E(f.host)}</span></p>${f.answer ? `<div class="fpay" data-noi18n>${E(f.answer)}</div>` : ''}
    ${f.status === 'accepted' ? `<p><b>Where to send it</b></p><p class="fpay" data-noi18n>${E(f.pay_to)}</p><form class="row fsent"><label>How did you send it?<select name="way">${Object.entries(WAYS).map(([k, v]) => `<option value="${k}">${E(v)}</option>`).join('')}</select></label><label>Payment number <small class="muted">(from your message)</small><input name="ref" maxlength="40" autocomplete="off" autocapitalize="characters" spellcheck="false"></label><button class="btn y">I have sent it</button></form><p class="formmsg" role="alert"></p>` : ''}
    ${['offered', 'accepted'].includes(f.status) ? '<p><button type="button" class="linkbtn fback">Take the offer back</button></p>' : ''}
    ${f.status === 'received' ? `<h4 style="margin:6px 0 0">What your support did</h4><p><b>${+f.entrants}</b> <span>people took part</span>${+f.schools ? ` · <b>${+f.schools}</b> <span>schools</span>` : ''}</p>${(f.spends || []).length ? `<ul class="fuse">${f.spends.map(s => `<li><span><span>${USED[s.kind]}</span>: <span data-noi18n>${E(s.what)}</span></span><span>${birr(s.amount)}</span></li>`).join('')}</ul>` : '<p class="note">The organizers have not written down what the money was used for yet.</p>'}` : ''}</article>`; };
const fundCard = c => `<article class="spcard" style="--cc:${hex(c.color)}"><h3><a href="#competition/${E(c.id)}" data-noi18n>${E(c.title)}</a></h3><p class="note"><span>Hosted by</span> <span data-noi18n>${E(c.host)}</span> · <span>${+c.entrants} entered</span></p>${bar(c)}${c.note ? `<p>${E(c.note)}</p>` : ''}${giveBtn(c, 'btn')}</article>`;
const HOW = `<ol class="fsteps"><li><b>Choose</b>Pick a competition and offer an amount. You pay nothing yet.</li><li><b>Send</b>The organizers say yes and tell you where to send it: Telebirr, a bank or cash.</li><li><b>See what it did</b>Your name goes on the page if you like, and you see what each birr was used for.</li></ol>`;
const page = async (el, pub) => {
  const again = () => page(el, pub);
  if (!pub) el.innerHTML = D.head('Sponsor a competition', 'Pay for prizes, travel and materials, and see what your money did.') + `<div class="fmine"></div><div class="fall">${ui.loading}</div>`;
  const [mine, list] = await Promise.all([!pub && canGive(me()) ? safe(() => store().myCompetitionFunds(), null) : null, safe(() => store().competitionsToFund(30), [])]);
  const M = el.querySelector('.fmine'), A = el.querySelector('.fall'); if (!A) return;
  if (M) M.innerHTML = mine && mine.length ? D.panel('My offers', mine.map(mineCard).join('')) : '';
  A.innerHTML = (pub ? '' : mine && mine.length ? '' : HOW) + `<h3>Competitions that look for sponsors</h3>` + (list.length ? `<div class="spgrid">${list.map(fundCard).join('')}</div>` : D.empty('No competition is looking for sponsors right now.', '<a class="btn ghost" href="#competitions">See all competitions</a>'));
  wireGive(A, list, () => { if (pub) location.hash = 'my/challenges/sponsor'; else again(); });
  if (M) M.querySelectorAll('.foffer').forEach(x => { const id = x.dataset.f, f = x.querySelector('.fsent'), b = x.querySelector('.fback');
    if (f) f.onsubmit = async e => { e.preventDefault(); try { await store().sentCompetitionFund(id, f.way.value, f.ref.value); ui.toast('The organizers have been told.'); again(); } catch (er) { x.querySelector('.formmsg').textContent = ui.err(er); } };
    if (b) b.onclick = async () => { if (!await ui.confirm('Take this offer back?', 'Take it back', true)) return; try { await store().withdrawCompetitionFund(id); again(); } catch (er) { ui.toast(ui.err(er), 'bad'); } }; });
};
const publicPage = async el => {
  el.innerHTML = `<section class="chero"><div class="wrap"><p class="ckick"><a href="#competitions">${ico('trophy')} Competitions</a></p><h2>Help young people show what they can do</h2><p>A shop, a company, a former student or a parent can pay for the prizes of a school competition. Taking part always stays free.</p>${canGive(me()) ? '<div class="row"><a class="btn y" href="#my/challenges/sponsor">My offers</a></div>' : ''}</div></section>
    <div class="band"><div class="wrap">${HOW}<div class="fall">${ui.loading}</div><p class="note ffoot">${ico('shield')} <span>Supademy holds no money. It goes straight to the school or team that runs the competition, and they write down what it was used for.</span></p></div></div>`;
  await page(el, true);
};

/* ---------- The organizers' money page ---------- */
const orgCard = f => { const [t, tone] = { offered: ['Waiting for your answer', 'amber'], accepted: ['Waiting for the money', 'blue'], sent: ['Did it arrive?', 'amber'], received: ['The money arrived', 'green'], declined: ['You said no', ''] }[f.status] || ['', ''];
  return `<article class="foffer" data-f="${E(f.id)}"><header><b data-noi18n>${E(f.name)}</b>${birr(f.amount)}${D.chip(t, tone)}</header><p class="note"><span>${FOR[f.for_what] || FOR.any}</span>${f.by && f.by !== f.name ? ` · <span>from</span> <span data-noi18n>${E(f.by)}</span>` : ''}${f.named ? '' : ' · <span>wants to stay unnamed</span>'}</p>${f.message ? `<div class="fpay" data-noi18n>${E(f.message)}</div>` : ''}
    ${f.status === 'offered' && !f.mine ? `<form class="stackform fans"><label>Where should they send it?<textarea name="to" rows="2" maxlength="300" placeholder="e.g. Telebirr 0911 00 00 00, the school’s name"></textarea></label><label>A few words back <small class="muted">(optional)</small><input name="answer" maxlength="300"></label><div class="row"><button class="btn y" value="1">Say yes</button><button type="button" class="btn ghost fno">Say no</button></div><p class="formmsg" role="alert"></p></form>` : ''}
    ${f.status === 'sent' ? `<p>${f.way ? `<span>${E(WAYS[f.way] || f.way)}</span>` : ''}${f.ref ? ` · <b data-noi18n>${E(f.ref)}</b>` : ''}</p><div class="row"><button type="button" class="btn y fgot">Yes, it arrived</button><button type="button" class="btn ghost fnot">I cannot find it</button></div>` : ''}
    ${f.status === 'accepted' ? '<div class="row"><button type="button" class="btn ghost sm fgot">It already arrived</button></div>' : ''}</article>`; };
const desk = async (el, id, tabs = '') => {
  const s = store(), c = await safe(() => s.getCompetition(id), null), again = () => desk(el, id, tabs);
  if (!c || !c.organizer) { el.innerHTML = D.head('Not found') + D.empty('This competition does not exist, or you do not organize it.', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  const d = await safe(() => s.competitionMoneyDesk(id), undefined), top = D.head('Money and sponsors: ' + E(c.title), 'Say what the competition needs. Shops, companies and parents can pay for it.', `<a class="btn ghost sm" href="#competition/${E(id)}">Public page</a>`) + tabs;
  if (!d) { el.innerHTML = top + D.empty(d === null ? 'This needs the latest database update. Ask the site admin.' : 'This part could not be loaded. Try again.'); return; }
  if (c.visibility !== 'public') { el.innerHTML = top + D.empty('Only a public competition can look for sponsors. This one is only for your school.', `<a class="btn ghost" href="#my/challenges/organize/${E(id)}">Change who can take part</a>`); return; }
  const m = d.money, left = m ? m.received - ['prize', 'cost', 'organizer'].reduce((a, k) => a + (+(m.used || {})[k] || 0), 0) : 0;
  el.innerHTML = top + `${m ? `<section class="panel"><div class="pbody">${bar(m)}</div></section>` : ''}<div class="dgrid2">
    ${D.panel(m ? 'Offers' : 'How it works', m ? (d.funds.length ? d.funds.map(orgCard).join('') : `<p>${c.status === 'published' ? 'No offers yet. Share the page with shops, companies and former students.' : 'Open the competition first. Then sponsors can see it.'}</p>`) : '<ul class="checks"><li>Write how much you need and what it is for.</li><li>Sponsors offer an amount. You say yes and tell them where to send it.</li><li>When it arrives, their name goes on the page.</li><li>You write down what the money was used for, and they see it.</li></ul>')}
    ${D.panel('What you need', `<form class="stackform fset"><label>How much, in birr<input name="goal" type="number" required min="100" max="10000000" step="1" inputmode="numeric" value="${m ? +m.goal : ''}" placeholder="20000"></label><label>What it is for<textarea name="note" rows="3" maxlength="400" placeholder="e.g. Prizes for the first three, and travel for the finalists">${E(m ? m.note : '')}</textarea></label>
      <label>The organizers’ part <small class="muted">(for your work, at most 30%)</small><select name="share">${[0, 5, 10, 15, 20, 25, 30].map(n => `<option value="${n}" ${m && +m.share === n ? 'selected' : ''}>${n}%</option>`).join('')}</select></label><p class="note">Everyone sees this number before they give.</p>
      <label class="check"><input type="checkbox" name="open" ${!m || m.open || c.status !== 'published' ? 'checked' : ''}> Look for sponsors now</label><div class="row"><button class="btn y">Save</button></div><p class="formmsg" role="alert"></p></form>`)}
    ${m && +m.received ? D.panel('What the money was used for', `<p>${birr(Math.max(0, left))} <span>not used yet</span></p>${d.spends.length ? `<ul class="fuse">${d.spends.map(x => `<li><span><span>${USED[x.kind]}</span>: <span data-noi18n>${E(x.what)}</span></span><span>${birr(x.amount)} <button type="button" class="iconbtn fdel" data-s="${E(x.id)}" aria-label="Remove">${ico('trash')}</button></span></li>`).join('')}</ul>` : ''}
      <form class="row fspend"><label>For<select name="kind"><option value="prize">Prizes</option><option value="cost">Costs</option>${+m.share ? '<option value="organizer">The organizers’ work</option>' : ''}</select></label><label>What was it?<input name="what" required minlength="2" maxlength="120" placeholder="e.g. Three medals"></label><label>Birr<input name="amount" type="number" required min="1" step="0.01" inputmode="decimal"></label><button class="btn">Add</button></form><p class="formmsg" role="alert"></p>`, '', 'span2') : ''}</div>`;
  const go = async (f, msg, out) => { try { await f(); if (msg) ui.toast(msg); again(); } catch (er) { if (out) out.textContent = ui.err(er); else ui.toast(ui.err(er), 'bad'); } };
  const fs = el.querySelector('.fset'); fs.onsubmit = e => { e.preventDefault(); go(() => s.setCompetitionFunding(id, { open: fs.open.checked, goal: fs.goal.value, share: fs.share.value, note: fs.note.value }), 'Saved', fs.querySelector('.formmsg')); };
  el.querySelectorAll('.foffer').forEach(x => { const fid = x.dataset.f, a = x.querySelector('.fans'), on = (sel, f) => { const b = x.querySelector(sel); if (b) b.onclick = f; };
    if (a) { a.onsubmit = e => { e.preventDefault(); go(() => s.answerCompetitionFund(fid, true, a.to.value, a.answer.value), 'The sponsor has been told.', a.querySelector('.formmsg')); }; }
    on('.fno', async () => { if (await ui.confirm('Say no to this offer?', 'Say no', true)) go(() => s.answerCompetitionFund(fid, false, '', a.answer.value), 'The sponsor has been told.'); });
    on('.fgot', async () => { if (await ui.confirm('Have you seen this money in your account or in your hand?', 'Yes, it arrived')) go(() => s.receiveCompetitionFund(fid, true), 'Thank you. The sponsor has been told.'); });
    on('.fnot', () => go(() => s.receiveCompetitionFund(fid, false), 'The sponsor has been told.')); });
  const sp = el.querySelector('.fspend'); if (sp) sp.onsubmit = e => { e.preventDefault(); go(() => s.addCompetitionSpend(id, { kind: sp.kind.value, what: sp.what.value, amount: sp.amount.value }), 'Saved', sp.nextElementSibling); };
  el.querySelectorAll('.fdel').forEach(b => b.onclick = async () => { if (await ui.confirm('Remove this line?', 'Remove', true)) go(() => s.removeCompetitionSpend(b.dataset.s), ''); });
};
STEM.fund = { box, page, publicPage, desk };
})();
