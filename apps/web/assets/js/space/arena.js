/* Supademy 3.2, stage 2: the Competition Arena, the pages everyone sees.
   #competition/<id>           the public page: banner, countdown, prizes, sponsors, rules, rounds, live boards, winners, share and poster
   #competition/<id>/enter     the same page, at the entry form (where "Continue with Google" and "Create an account" bring people back to)
   #competition/<id>/lab       the lab challenge: open the lab, type the number you got
   #poster/competition/<id>    a printable poster with a QR code
   The data comes from store.competitionPublic (public fields only). Marks, ranks and who may enter are decided by the database.
   The pages themselves are in compete-page.js; here is what other pages need of them. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user;
const t = iso => new Date(iso).getTime();
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#4338ca';
const okImg = u => /^https:\/\/[^\s"'<>]+$/i.test(u || '') || /^\/assets\/[A-Za-z0-9_\-./]+$/.test(u || '');
const okLink = u => /^https:\/\/[^\s"'<>]+$/i.test(u || '');
const rel = u => u && u.startsWith('/') ? u.slice(1) : u;       // "/assets/…" works on a site that lives in a folder too
let skew = 0;                                                    // the database clock minus this phone's clock
const now = () => Date.now() + skew;
const dt = iso => iso ? STEM.fmt.dateTime(iso) : '';
const KIND = { quiz: ['Quiz', 'edit'], lab: ['Lab challenge', 'flask'], project: ['Project or hackathon', 'cube'] };
const MEDAL = ['🥇', '🥈', '🥉'];
const phase = STEM.competitionPhase;
STEM.competitionUrl = id => STEM.at.url('competition/' + id);

/* ---------- Coming back after sign-up: the entry form ---------- */
const ENTER = 'askolarEnter';
STEM.enterAfter = {
  set(id) { try { sessionStorage.setItem(ENTER, JSON.stringify({ id, at: Date.now() })); } catch (e) {} },
  get() { try { const o = JSON.parse(sessionStorage.getItem(ENTER) || 'null'); return o && /^[0-9a-z-]{8,40}$/.test(o.id) && Date.now() - o.at < 2 * 36e5 ? o.id : null; } catch (e) { return null; } },
  clear() { try { sessionStorage.removeItem(ENTER); } catch (e) {} }
};
// used by the sign-in and sign-up steps: where to go instead of the home page. Nothing for an account that is still being set up.
STEM.enterNow = u => { const id = STEM.enterAfter.get(); if (!id || !u || !u.role || u.role === 'pending' || u.request) return ''; STEM.enterAfter.clear(); return 'competition/' + id + '/enter'; };

/* ---------- The public page ---------- */
// sponsors and funders (fund.js), only when a page needs them
STEM.fundKit = async () => { await STEM.loadScript('assets/js/space/fund.js'); return STEM.fund; };
STEM.pages.unshift({ name: 'sponsor', match: r => r === 'sponsor' ? {} : null, title: () => 'Sponsor a competition', render: async el => (await STEM.fundKit()).publicPage(el) });
// One competition, its lab challenge and its poster are in compete-page.js, fetched when one of them opens (with its words in the other languages)
const pageCode = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/compete-words.js').catch(() => {}); await Promise.all([STEM.loadScript('assets/js/space/practice.js'), STEM.loadScript('assets/js/space/compete-page.js')]); return STEM.competePage; };
const later = (name, re, title, extra = {}) => STEM.pages.unshift({ name, match: r => { const m = re.exec(r); return m ? { id: m[1], enter: !!m[2] } : null; }, title, ...extra,
  async render(el, p) { el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`; const at = STEM.at.hash, k = await pageCode(); if (STEM.at.hash === at) await k[name](el, p); } });
later('competition', /^competition\/([0-9a-z-]{8,40})(\/enter)?$/, () => (STEM.state.comp || {}).title || 'Competition');
later('competition-lab', /^competition\/([0-9a-z-]{8,40})\/lab$/, () => 'Lab challenge', { roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'] });
later('poster-competition', /^poster\/competition\/([0-9a-z-]{8,40})$/, () => 'Poster');

const winnersHTML = ws => ws && ws.length ? `<ol class="awin">${ws.map(w => `<li><span class="pmedal" aria-hidden="true">${MEDAL[w.place - 1] || w.place}</span><div><b>${E(w.name)}</b><small>${w.kind === 'team' ? 'Team' : 'Person'}${w.school ? ' · ' + E(w.school) : ''}${w.club ? ' · ' + E(w.club) : ''}${w.score != null ? ' · ' + +w.score + (w.max_score ? '/' + +w.max_score : '') : ''}</small><span class="vh">Place ${+w.place}</span></div></li>`).join('')}</ol>` : '';

/* ---------- The list of competitions: past winners ---------- */
const list = STEM.pages.find(p => p.name === 'competitions');
if (list && !list._arena) { const r0 = list.render; list._arena = true; list.render = async function (el, p) { await r0.call(this, el, p);
  const w = await safe(() => store().pastWinners ? store().pastWinners(6) : [], []);
  const host = el.querySelector('.band .wrap'); if (!host || !w.length) return;
  host.insertAdjacentHTML('beforeend', `<section class="apast"><h2 class="ah">${ico('trophy')} Past winners</h2><div class="kgrid">${w.map(x => `<a class="kcard past apastc" href="#competition/${E(x.id)}"><b class="cctitle">${E(x.title)}</b><span class="ccsub">${E(x.subject || 'Any subject')}${x.results_at ? ' · ' + E(ui.fmtDate(x.results_at)) : ''}</span>${winnersHTML((x.winners || []).slice(0, 3))}</a>`).join('')}</div></section>`); }; }

/* ---------- "Our wins" for school and club pages ---------- */
STEM.ourWins = async (el, o) => { const w = await safe(() => store().competitionWins ? store().competitionWins(o) : [], []); if (!w.length || !el || !el.isConnected) return;
  el.insertAdjacentHTML('beforeend', `<div class="band owinsband"><div class="wrap"><section class="card owins" aria-label="Our wins"><h2 class="ah">${ico('trophy')} Our wins</h2><ul class="awins">${w.map(x => `<li><span class="pmedal" aria-hidden="true">${MEDAL[x.place - 1] || x.place}</span><div><b>${E(x.title)}</b><small>${x.as === 'school' || x.as === 'club' ? 'Best ' + x.as + ' · place ' + +x.place : (x.as === 'team' ? 'Team ' : '') + E(x.who) + ' · place ' + +x.place}${x.date ? ' · ' + E(ui.fmtDate(x.date)) : ''}</small></div></li>`).join('')}</ul></section></div></div>`); };
// the school page and the club page show them after they are drawn
const wins = (name, find) => { const pg = STEM.pages.find(p => p.name === name); if (!pg || pg._wins) return; pg._wins = true; const r0 = pg.render;
  pg.render = async function (el, p) { await r0.call(this, el, p); try { const o = await find(p); if (o) STEM.ourWins(el, o); } catch (e) { /* the page is fine without it */ } }; };
wins('schoolsite', async p => { if (p.sub) return null; const sc = (await safe(() => store().listSchools(), [])).find(x => x.slug === p.slug); return sc ? { school: sc.id } : null; });
wins('community-page', async p => { if (p.post) return null; const c = await safe(() => store().getCommunity(p.slug), null); return c ? { community: c.id } : null; });
STEM.arenaTools = { phase, now, sync: iso => { skew = t(iso) - Date.now(); }, rel, dt, hex, okImg, okLink, KIND, MEDAL, winnersHTML };
})();
