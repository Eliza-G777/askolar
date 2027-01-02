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
const KIND = { quiz: ['Quiz', 'edit'], lab: ['Lab challenge', 'flask'], project: ['Project or hackathon', 'cube'], code: ['Code problems', 'pen'], quest: ['Lab quest', 'flask'], data: ['Data challenge', 'chart'] };
const phase = STEM.competitionPhase;
STEM.competitionUrl = id => STEM.at.url('competition/' + id);

/* ---------- Coming back after sign-up: the entry form ---------- */
const ENTER = 'askolarEnter';
STEM.enterAfter = {
  set(id, to = '') { try { sessionStorage.setItem(ENTER, JSON.stringify({ id, to, at: Date.now() })); } catch (e) {} },        // to: another page than the entry form, such as a code problem
  read() { try { const o = JSON.parse(sessionStorage.getItem(ENTER) || 'null'); return o && /^[0-9a-z-]{3,60}$/.test(o.id) && Date.now() - o.at < 2 * 36e5 ? o : null; } catch (e) { return null; } },
  get() { return (this.read() || {}).id || null; },
  clear() { try { sessionStorage.removeItem(ENTER); } catch (e) {} }
};
// used by the sign-in and sign-up steps: where to go instead of the home page. Nothing for an account that is still being set up.
STEM.enterNow = u => { const o = STEM.enterAfter.read(); if (!o || !u || !u.role || u.role === 'pending' || u.request) return ''; STEM.enterAfter.clear(); return /^competitions?\/[0-9a-z\/-]{3,140}$/.test(o.to || '') ? o.to : 'competition/' + o.id + '/enter'; };

/* ---------- The public page ---------- */
// sponsors and funders (fund.js), only when a page needs them
STEM.fundKit = async () => { await STEM.loadScript('assets/js/space/fund.js'); return STEM.fund; };
STEM.pages.unshift({ name: 'sponsor', match: r => r === 'sponsor' ? {} : null, title: () => 'Sponsor a competition', render: async el => (await STEM.fundKit()).publicPage(el) });
// One competition, its lab challenge and its poster are in compete-page.js, fetched when one of them opens (with its words in the other languages)
const pageCode = async () => { await Promise.all([words(), STEM.loadScript('assets/js/space/practice.js'), STEM.loadScript('assets/js/space/store-arena-code.js')]); await STEM.loadScript('assets/js/space/compete-page.js'); STEM.arenaCodeStore(); return STEM.competePage; };
// The new parts of the arena (1.1), each in files of its own: STEM.arenaKit('home' | 'code' | 'edit'), or only its data: STEM.arenaKit()
const words = async () => { if (STEM.i18n.lang !== 'en') await Promise.all(['compete-words', 'arena-words'].map(w => STEM.loadScript(`assets/js/lang/${w}.js`).catch(() => {}))); };
STEM.arenaKit = async part => { await Promise.all([words(), STEM.loadScript('assets/js/space/store-arena-code.js'), STEM.loadScript('assets/js/space/arena-problems.js'), part === 'code' || part === 'edit' ? STEM.loadScript('assets/js/space/arena-run.js') : 0]);
  if (part === 'edit') await STEM.loadScript('assets/js/space/arena-edit.js'); else if (part) await STEM.loadScript('assets/js/space/arena-code.js'); if (part === 'home') await STEM.loadScript('assets/js/space/arena-home.js'); STEM.arenaCodeStore(); return STEM; };
const codePage = (name, re, title, go, extra = {}) => STEM.pages.unshift({ name, match: r => re.exec(r), title, ...extra, async render(el, m) { const at = STEM.at.hash, k = await STEM.arenaKit('code'); if (STEM.at.hash === at) await go(k.arenaCode, el, m); } });
const ANYONE = ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'];
codePage('arena-code', /^competitions\/code$/, () => 'Code problems', (k, el) => k.list(el));
codePage('arena-problem', /^competitions\/code\/([0-9a-z-]{3,60})$/, m => ((STEM.ARENA_PROBLEMS || []).find(p => p.id === m[1]) || {}).title || 'Code problem', (k, el, m) => k.problem(el, m[1]));
codePage('arena-round', /^competition\/([0-9a-z-]{8,40})\/code(?:\/([0-9a-z-]{3,60}))?$/, () => 'Code problems', (k, el, m) => k.round(el, m[1], m[2]), { roles: ANYONE });
codePage('arena-final', /^competition\/([0-9a-z-]{8,40})\/final$/, () => 'Final check', (k, el, m) => k.final(el, m[1]), { roles: ANYONE });
const later = (name, re, title, extra = {}) => STEM.pages.unshift({ name, match: r => { const m = re.exec(r); return m ? { id: m[1], enter: !!m[2] } : null; }, title, ...extra,
  async render(el, p) { el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`; const at = STEM.at.hash, k = await pageCode(); if (STEM.at.hash === at) await k[name](el, p); } });
later('competition', /^competition\/([0-9a-z-]{8,40})(\/enter)?$/, () => (STEM.state.comp || {}).title || 'Competition');
STEM.pages.unshift({ name: 'arena-quest', match: r => { const m = /^competition\/([0-9a-z-]{8,40})\/quest$/.exec(r); return m ? { id: m[1] } : null; }, title: () => 'Lab quest', roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'], async render(el, { id }) { const at = STEM.at.hash; await STEM.arenaKit(); await STEM.loadScript('assets/js/space/arena-quests.js'); if (STEM.at.hash === at) await STEM.arenaQuests.page(el, id); } });
const workPage = (name, re, title, go, extra = {}) => STEM.pages.unshift({ name, match: r => re.exec(r), title, ...extra, async render(el, m) { const at = STEM.at.hash; await STEM.arenaKit(); await STEM.loadScript('assets/js/space/arena-works.js'); if (STEM.at.hash === at) await go(STEM.arenaWorks, el, m); } });
STEM.pages.unshift({ name: 'arena-data', match: r => { const m = /^competition\/([0-9a-z-]{8,40})\/data$/.exec(r); return m ? { id: m[1] } : null; }, title: () => 'Data challenge', roles: ANYONE, async render(el, { id }) { const at = STEM.at.hash; await STEM.arenaKit(); await STEM.loadScript('assets/js/space/arena-data.js'); if (STEM.at.hash === at) await STEM.arenaData.page(el, id); } });
STEM.pages.unshift({ name: 'arena-games', match: r => /^games(?:\/[a-z]+)?$/.test(r) ? { r } : null, title: () => 'Mind games', async render(el, { r }) { const at = STEM.at.hash; await STEM.arenaKit(); await STEM.loadScript('assets/js/space/games.js'); if (STEM.at.hash === at) await STEM.games.page(el, r); } });
workPage('arena-work-form', /^competition\/([0-9a-z-]{8,40})\/work$/, () => 'Your work', (k, el, m) => k.form(el, m[1]), { roles: ANYONE });
workPage('arena-works', /^competition\/([0-9a-z-]{8,40})\/works$/, () => 'Works', (k, el, m) => k.gallery(el, m[1]));
workPage('arena-work', /^work\/([0-9a-f-]{36})$/, () => 'A work', (k, el, m) => k.view(el, m[1]));
workPage('arena-build-form', /^build\/work$/, () => 'Your work', (k, el) => k.form(el, null), { roles: ANYONE });
STEM.pages.unshift({ name: 'arena-rank', match: r => r === 'rank' ? [r] : null, title: () => 'Your rank', roles: ANYONE, async render(el) { const at = STEM.at.hash; await STEM.arenaKit(); await STEM.loadScript('assets/js/space/arena-prizes.js'); if (STEM.at.hash === at) await STEM.arenaPrizes.rank(el); } });
workPage('arena-build', /^build$/, () => 'Build for Supademy', (k, el) => k.build(el));
later('competition-lab', /^competition\/([0-9a-z-]{8,40})\/lab$/, () => 'Lab challenge', { roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'] });
later('poster-competition', /^poster\/competition\/([0-9a-z-]{8,40})$/, () => 'Poster');

const winnersHTML = ws => ws && ws.length ? `<ol class="awin">${ws.map(w => `<li><span class="pmedal" aria-hidden="true">${+w.place}</span><div><b>${E(w.name)}</b><small>${w.kind === 'team' ? 'Team' : 'Person'}${w.school ? ' · ' + E(w.school) : ''}${w.club ? ' · ' + E(w.club) : ''}${w.score != null ? ' · ' + +w.score + (w.max_score ? '/' + +w.max_score : '') : ''}</small><span class="vh">Place ${+w.place}</span></div></li>`).join('')}</ol>` : '';

/* ---------- "Our wins" for school and club pages ---------- */
STEM.ourWins = async (el, o) => { const w = await safe(() => store().competitionWins ? store().competitionWins(o) : [], []); if (!w.length || !el || !el.isConnected) return;
  el.insertAdjacentHTML('beforeend', `<div class="band owinsband"><div class="wrap"><section class="card owins" aria-label="Our wins"><h2 class="ah">${ico('trophy')} Our wins</h2><ul class="awins">${w.map(x => `<li><span class="pmedal" aria-hidden="true">${+x.place}</span><div><b>${E(x.title)}</b><small>${x.as === 'school' || x.as === 'club' ? 'Best ' + x.as + ' · place ' + +x.place : (x.as === 'team' ? 'Team ' : '') + E(x.who) + ' · place ' + +x.place}${x.date ? ' · ' + E(ui.fmtDate(x.date)) : ''}</small></div></li>`).join('')}</ul></section></div></div>`); };
// the school page and the club page show them after they are drawn
const wins = (name, find) => { const pg = STEM.pages.find(p => p.name === name); if (!pg || pg._wins) return; pg._wins = true; const r0 = pg.render;
  pg.render = async function (el, p) { await r0.call(this, el, p); try { const o = await find(p); if (o) STEM.ourWins(el, o); } catch (e) { /* the page is fine without it */ } }; };
wins('schoolsite', async p => { if (p.sub) return null; const sc = (await safe(() => store().listSchools(), [])).find(x => x.slug === p.slug); return sc ? { school: sc.id } : null; });
wins('community-page', async p => { if (p.post) return null; const c = await safe(() => store().getCommunity(p.slug), null); return c ? { community: c.id } : null; });
STEM.arenaTools = { phase, now, sync: iso => { skew = t(iso) - Date.now(); }, rel, dt, hex, okImg, okLink, KIND, winnersHTML };
})();
