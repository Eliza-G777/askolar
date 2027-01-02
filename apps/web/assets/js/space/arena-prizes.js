/* Prizes and ranks: the kind of each prize, small extra prizes, the ranks of the season, and what everybody may read after the results.
   Loaded by name (arena.js, arena-edit.js, compete-page.js). */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, safe = D.safe, store = () => STEM.arenaCodeStore(), me = () => STEM.state.user;
const css = document.createElement('style');
css.textContent = `.apz{display:grid;gap:12px}.apz .row{display:flex;flex-wrap:wrap;gap:10px;align-items:end}.apz label{display:grid;gap:4px;font-size:var(--text)}.apz select,.apz input:not([type=checkbox]){font:inherit;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:9px 11px;min-height:44px}
.apz .note{font-size:.9rem;margin:0}.apz .chk{display:flex;gap:8px;align-items:center;min-height:44px}.apz ul{list-style:none;margin:0;padding:0;display:grid;gap:8px}.apz li{display:flex;flex-wrap:wrap;gap:8px;align-items:center;border:1px solid var(--line2);border-radius:12px;padding:10px 12px;background:var(--panel)}
.apz .tabs{display:flex;gap:8px;flex-wrap:wrap}.apz .tabs button{min-height:44px}.tabs button[aria-pressed=true]{background:var(--brand);color:var(--brand-ink,#fff);border-color:var(--brand)}.apz .rk{font-size:1.6rem;font-weight:700}.apz .bar{height:10px;border-radius:999px;background:var(--line2);overflow:hidden}.apz .bar i{display:block;height:100%;background:var(--brand)}
.apz .pl{min-width:2.2em;font-weight:700}.apz .me{border-color:var(--brand)}`;
document.head.appendChild(css);
const KINDS = [['gift', 'A gift'], ['money', 'Money'], ['lessons', 'Free lessons'], ['front_lab', 'Your lab on the front page'], ['talk', 'A talk with somebody from the field'], ['school_cup', 'The school cup']];
const EXTRAS = [['explanation', 'Best explanation'], ['language', 'Best in a local language'], ['first_school', 'Best first-time school'], ['helpful', 'Most helpful person']];
const RANKS = { bronze: 'Bronze', silver: 'Silver', gold: 'Gold', platinum: 'Platinum', master: 'Master' };
const VIEWS = [['me', 'Me'], ['class', 'My class'], ['top', 'Top']];

// the page "Your rank": the three-month season, me first
async function rank(el) {
  const s = store(), u = me();
  if (!u) { el.innerHTML = ui.band('Your rank') + '<div class="band"><div class="wrap"><p>Log in to see your rank.</p><a class="btn y" href="#login">Log in</a></div></div>'; return; }
  const r = await safe(() => s.myRank(), null);
  let scope = 'me';
  el.innerHTML = ui.band('Your rank', 'A season lasts three months. Problems you solve and competitions you finish give points. Then it starts again.') + '<div class="band"><div class="wrap apz"></div></div>';
  const host = el.querySelector('.apz');
  if (!r) { host.innerHTML = '<p class="note">Ranks open when the database has been updated.</p>'; return; }
  const next = r.next_rank ? `${r.to_next} points to ${RANKS[r.next_rank]}` : 'You are at the top rank of this season.';
  const share = r.next_rank ? Math.min(100, Math.round(100 * (r.points - ({ bronze: 0, silver: 50, gold: 150, platinum: 400 })[r.rank]) / ({ bronze: 50, silver: 100, gold: 250, platinum: 500 })[r.rank])) : 100;
  host.innerHTML = `<section class="cact"><p class="rk">${E(RANKS[r.rank] || r.rank)}</p><p>${+r.points} points this season, which started on ${E(r.season)}.</p><div class="bar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${share}" aria-label="Progress to the next rank"><i style="width:${share}%"></i></div><p class="note">${E(next)}</p></section>
    <div class="tabs" role="group" aria-label="Who to show">${VIEWS.map(([k, n]) => `<button type="button" class="btn ghost" data-k="${k}" aria-pressed="${k === scope}">${n}</button>`).join('')}</div><div class="list" aria-live="polite"></div>`;
  const list = host.querySelector('.list');
  const draw = async () => {
    host.querySelectorAll('.tabs button').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.k === scope)));
    const L = await safe(() => s.seasonBoard(scope), []);
    list.innerHTML = L.length ? `<ul>${L.map(x => `<li class="${x.is_me ? 'me' : ''}"><span class="pl">${+x.place}</span><b>${E(x.who)}</b><span>${E(RANKS[x.rank] || x.rank)} · ${+x.points} points</span></li>`).join('')}</ul>` + (scope === 'class' && L.length < 2 ? '<p class="note">Your class has nobody else here yet.</p>' : '') : '<p class="note">Nobody here yet.</p>';
  };
  host.querySelectorAll('.tabs button').forEach(b => b.onclick = () => { scope = b.dataset.k; draw(); });
  await draw();
}

// for the organizers: what kind of prize each place is, and the four small prizes
async function organizer(host, c) {
  const s = store(), main = STEM.store;
  const prizes = await safe(() => main.listPrizes(c.id), []), gifts = await safe(() => s.prizeGifts(c.id), []);
  const box = document.createElement('section'); box.className = 'apz'; host.append(box);
  const kindOf = p => (gifts.find(g => g.place === p) || {});
  const drawGifts = () => prizes.length ? `<h3>What each prize is</h3><p class="note">A money prize is shown to the public only when you say the money is in place.</p>${prizes.map(p => { const g = kindOf(p.place); return `<div class="row apgift" data-p="${+p.place}"><b>${+p.place}. ${E(p.title)}</b><label>Kind<select class="k">${KINDS.map(([k, n]) => `<option value="${k}"${k === (g.kind || 'gift') ? ' selected' : ''}>${n}</option>`).join('')}</select></label><label class="chk"><input type="checkbox" class="ip"${g.in_place ? ' checked' : ''}> The money is in place</label><button type="button" class="btn ghost sm apsave">Save</button><span class="note apm" aria-live="polite"></span></div>`; }).join('')}` : '';
  const [people, extras, helpers] = await Promise.all([safe(() => s.roundPeople(c.id), []), safe(() => s.roundExtras(c.id), []), safe(() => s.helpfulCandidates(c.id), [])]);
  const schools = [...new Map(people.filter(p => p.school_id).map(p => [p.school_id, p.school || 'A school'])).entries()];
  const drawExtras = () => `<h3>Small prizes</h3><p class="note">One for each. Everybody can read them after the results.${helpers.length ? ' Thanked most for their solutions: ' + helpers.map(h => `${E(h.who)} (${+h.thanks})`).join(', ') + '.' : ''}</p>${EXTRAS.map(([k, n]) => { const have = extras.find(x => x.kind === k); return `<div class="row apx" data-k="${k}"><b>${n}</b>${k === 'first_school' ? `<label>School<select class="sc">${schools.map(([id, name]) => `<option value="${E(id)}">${E(name)}</option>`).join('') || '<option value="">No school</option>'}</select></label>` : `<label>Person<select class="pe">${people.map(p => `<option value="${E(p.user_id)}">${E(p.who)}</option>`).join('') || '<option value="">Nobody yet</option>'}</select></label>`}<label>A few words<input class="no" maxlength="200" value="${E(have ? have.note : '')}"></label><button type="button" class="btn ghost sm apgive">Give</button><span class="note apm" aria-live="polite">${have ? 'Given: ' + E(have.who) : ''}</span></div>`; }).join('')}`;
  box.innerHTML = D.panel('Prizes', drawGifts() + drawExtras());
  box.querySelectorAll('.apsave').forEach(b => b.onclick = async () => { const r = b.closest('.apgift'), m = r.querySelector('.apm'); try { await s.setPrizeGift(c.id, +r.dataset.p, r.querySelector('.k').value, r.querySelector('.ip').checked); m.textContent = 'Saved'; } catch (e) { m.textContent = ui.err(e); } });
  box.querySelectorAll('.apgive').forEach(b => b.onclick = async () => { const r = b.closest('.apx'), m = r.querySelector('.apm'), k = r.dataset.k; try { await s.giveExtra(c.id, k, k === 'first_school' ? null : r.querySelector('.pe').value, k === 'first_school' ? r.querySelector('.sc').value : null, r.querySelector('.no').value); m.textContent = 'Given'; } catch (e) { m.textContent = ui.err(e); } });
}

// what everybody reads on the page of a round once the results are out
async function shown(host, c) {
  const L = await safe(() => store().roundExtras(c.id), []); if (!L.length) return;
  const n = Object.fromEntries(EXTRAS);
  const box = document.createElement('section'); box.className = 'apz cact'; box.innerHTML = `<h2>Small prizes</h2><ul>${L.map(x => `<li><b>${E(n[x.kind] || x.kind)}</b> ${E(x.who)}${x.note ? ` <span class="note">${E(x.note)}</span>` : ''}</li>`).join('')}</ul>`; host.append(box);
}
STEM.arenaPrizes = { rank, organizer, shown };
})();
