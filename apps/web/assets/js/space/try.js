/* /try: look around Supademy as a student, a parent, a teacher, the head of a school or a tutor, in a sample school that lives only in this browser.
   Only the file try.html of the built site starts this (window.STEM_TRY): the normal site never holds a sample store in use, and nothing here goes to the server.
   The bar says "Sample school, nothing is saved", walks through five steps for the person chosen, and "Make my own account" keeps the labs that were done.
   Loaded by name from app.js. Words: lang/try-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, S = () => STEM.store;
const PEOPLE = {
  student: { user: 'demo.liya', name: 'a student', line: 'Do a lab, see your week, your goal and your certificate.' },
  parent: { user: 'demo.tigist', name: 'a parent', line: 'See how your child is doing, and who sees what.' },
  teacher: { user: 'demo.bekele', name: 'a teacher', line: 'Your class today: marking, marks, attendance.' },
  head: { user: 'demo.almaz', name: 'the head of a school', line: 'Attendance, people, timetable and report cards of a whole school.' },
  tutor: { user: 'demo.tutor', name: 'a tutor', line: 'Requests, courses, payments and your own page.' }
};
const steps = async who => {
  const lab = (STEM.SIMS && STEM.SIMS[0] && STEM.SIMS[0].id) || 'labs';
  if (who === 'student') return [['Today: four small steps', '#today'], ['A lab you can touch', '#' + lab], ['Your week and your goal', '#dashboard'], ['A certificate', '#certificates'], ['A competition', '#competitions']];
  if (who === 'parent') { let kid = ''; try { const f = await S().myFamily(); kid = (f.children[0] || {}).id || ''; } catch (e) { /* none */ }
    return [['Your children', '#my/family'], ['One child, in detail', kid ? '#my/family/child/' + kid : '#my/family'], ['A report to print', kid ? '#report/' + kid : '#report'], ['Report cards', '#my/family/reportcards'], ['What others see of your child', '#privacy']]; }
  if (who === 'teacher') return [['Your classroom today', '#dashboard'], ['Work to mark', '#my/academy/marking'], ['The gradebook', '#my/academy/gradebook'], ['Attendance', '#my/academy/attendance'], ['Report cards', '#my/academy/reportcards']];
  if (who === 'head') return [['Your school', '#my/school'], ['The people of the school', '#my/school/people'], ['The timetable', '#my/school/timetable'], ['Report cards', '#my/school/reportcards'], ['Your own school page', '#my/school/site']];
  return [['Your tutor space', '#my/tutors'], ['Requests from families', '#my/tutors/requests'], ['Your courses', '#my/tutors/courses'], ['Payments', '#my/tutors/payments'], ['Your public page', '#my/tutors/page']];
};
const K = 'supademyTry';
const kept = () => { try { return JSON.parse(sessionStorage.getItem(K) || '{}'); } catch (e) { return {}; } };
const keep = o => { try { sessionStorage.setItem(K, JSON.stringify(o)); } catch (e) { /* kept for this page only */ } };

const STYLE = `.trybar{position:sticky;top:0;z-index:60;background:var(--fresh,#1b2c66);color:#fff;font-size:var(--text,14px)}.trybar .wrap{display:flex;flex-wrap:wrap;gap:8px 14px;align-items:center;padding:8px 16px}
.trybar b{font-weight:700}.trybar span{flex:1 1 260px}.trybar .btn{min-height:36px}.trybar a.btn,.trybar button.btn{background:#fff;color:#101a3a;border:0}.trybar .btn.ghost{background:transparent;color:#fff;border:1px solid #fff}
.trywho{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;margin-top:16px}.trywho button{text-align:start;display:grid;gap:4px;padding:16px;border:1px solid var(--line);border-radius:var(--r,12px);background:var(--card,#fff);cursor:pointer;color:inherit;font:inherit}
.trywho button:hover,.trywho button:focus-visible{border-color:var(--fresh)}.trywho b{font-size:var(--read,16px)}.trywho small{color:var(--muted);font-size:var(--small,13px)}`;
const style = () => { if (!document.getElementById('trycss')) { const s = document.createElement('style'); s.id = 'trycss'; s.textContent = STYLE; document.head.appendChild(s); } };

/* the work done in the sample school goes to the queue that a new account empties (pages/reports.js) */

const bar = async () => {
  const st = kept(); let el = document.getElementById('tryBar'); if (!el) { el = document.createElement('div'); el.id = 'tryBar'; el.className = 'trybar'; el.setAttribute('role', 'region'); el.setAttribute('aria-label', 'Sample school'); document.body.prepend(el); }
  const who = st.who, P = PEOPLE[who], list = who ? await steps(who) : [], i = Math.min(st.step || 0, Math.max(list.length - 1, 0));
  el.innerHTML = `<div class="wrap"><span><b>Sample school, nothing is saved.</b> ${P ? `You are looking around as ${E(P.name)}. <span data-noi18n>Step ${i + 1} of ${list.length}:</span> ${E(list[i][0])}.` : 'Choose who you want to be.'}</span>
    ${P ? `<a class="btn sm" href="${E(list[Math.min(i + 1, list.length - 1)][1])}" data-next>${i + 1 < list.length ? 'Next step' : 'The last step'}</a><a class="btn ghost sm" href="#try">Someone else</a>` : ''}<button type="button" class="btn sm own">Make my own account</button></div>`;
  const nx = el.querySelector('[data-next]'); if (nx) nx.onclick = () => { keep({ ...st, step: Math.min(i + 1, list.length - 1) }); setTimeout(bar, 0); };
  el.querySelector('.own').onclick = async () => { location.href = location.origin + '/#signup'; };
};

async function page(el) {
  style(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/try-words.js').catch(() => {});
  el.innerHTML = ui.band('Look around Supademy', 'Pick who you want to be. You will see a sample school. It lives only in this browser, and nothing you do is kept.') +
    `<div class="band"><div class="wrap"><div class="trywho">${Object.entries(PEOPLE).map(([k, p]) => `<button type="button" data-who="${k}"><b>Look around as ${E(p.name)}</b><small>${E(p.line)}</small></button>`).join('')}</div></div></div>`;
  el.querySelectorAll('[data-who]').forEach(b => b.onclick = async () => { const who = b.dataset.who; b.disabled = true;
    try { await S().signOut(); await S().signIn(PEOPLE[who].user, 'demo1234'); } catch (e) { ui.toast(ui.err(e), 'bad'); b.disabled = false; return; }
    const list = await steps(who); keep({ who, step: 0 }); STEM.at.hash = list[0][1].slice(1); bar(); });
}
STEM.tryPage = page;
STEM.tryStart = async () => {
  style();
  if (!sessionStorage.getItem(K + 'On')) { try { S().resetDemo(); sessionStorage.setItem(K + 'On', '1'); } catch (e) { /* stays as it was */ } }
  window.addEventListener('hashchange', () => { const st = kept(); if (!st.who) return; steps(st.who).then(list => { const at = list.findIndex(x => x[1] === STEM.at.hash); if (at >= 0 && at !== st.step) { keep({ ...st, step: at }); } bar(); }); });
  if (!STEM.at.hash || STEM.at.hash === '#' || STEM.at.hash === '#home') STEM.at.hash = 'try';
  await bar();
};
})();
