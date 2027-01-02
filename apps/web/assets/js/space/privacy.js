/* The privacy centre: one page in plain words, at #privacy (the notice of what we keep is still there, lower down).
   How my name shows on boards, who may write to me, my public page, the AI helper, what others see of me, a parent's lock,
   and what we keep. Loaded by name (space/pages.js); the words are in lang/privacy-words.js.
   LIVE: my_privacy and set_privacy of the database (20270215120000_supademy_privacy.sql). Before that update the page says so and the
   rest of it still works. DEMO: this browser keeps the choices and follows the same rules; the names on the sample boards stay shortened as before. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, S = STEM.store, me = () => STEM.state.user;
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || e));
const ADULT_ROLES = ['teacher', 'admin', 'educator', 'tutor'];

/* ---------- the data layer ---------- */
const live = () => {
  const { rpc } = S._space;
  return {
    myPrivacy: person => rpc('my_privacy', { p_person: person || null }),
    setPrivacy: (choices, person, lock) => rpc('set_privacy', { p_choices: choices, p_person: person || null, p_lock: lock === undefined ? null : lock })
  };
};
/* @demo-only const demo = () => ({}); */
const demo = () => {
  const { db, save, uid, nowISO } = S._space, D = () => db(), K = () => (D().privacy = D().privacy || {});
  const U = id => D().users.find(u => u.id === id) || {};
  const child = u => u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role);
  const kin = (p, g) => (D().guardianships || []).some(x => x.status === 'active' && x.student_id === p && x.guardian_id === g);
  const short = n => { const [a, b] = String(n || '').trim().split(/\s+/); return a + (b ? ' ' + b[0] + '.' : ''); };
  const view = id => { const u = U(id), c = K()[id] || {}, k = child(u);
    return { board: k ? (c.board === 'short' || (c.board === 'nick' && c.nick) ? c.board : 'hidden') : (c.board === 'nick' && !c.nick ? 'hidden' : c.board || 'full'), nick: c.nick || '',
      write: k ? (['classes', 'teachers'].includes(c.write) ? c.write : 'nobody') : c.write || 'all', profile: c.profile || 'off', ai: c.ai === undefined ? !k : c.ai, child: k, locked: !!c.locked_by && k && (D().guardianships || []).some(x => x.student_id === id && x.status === 'active') }; };
  const chosen = id => { const v = view(id), u = U(id); return v.board === 'full' ? u.full_name : v.board === 'short' ? short(u.full_name) : v.board === 'nick' ? v.nick : (['student', 'pending'].includes(u.role) ? 'Student ' : 'Member ') + (1000 + parseInt(String(u.id).replace(/\W/g, '').slice(0, 6), 36) % 9000); };
  const out = id => { const u = U(id), v = view(id);
    return { person: id, name: u.full_name, board: v.board, nick: v.nick, write: v.write, profile: v.profile, ai: v.ai, child: v.child, teaches: ADULT_ROLES.includes(u.role), locked: v.locked, mine: id === me().id, can_change: id !== me().id || !v.locked,
      seen: { classmate: { name: chosen(id), page: v.profile !== 'off', write: ['all', 'classes'].includes(v.write) }, teacher: { name: u.full_name, page: true, write: v.write !== 'nobody' }, stranger: { name: chosen(id), page: v.profile === 'on', write: v.write === 'all' } } }; };
  const keeps = id => id === me().id || (kin(id, me().id) && !child(me()) && child(U(id)));
  return {
    async myPrivacy(person) { const id = person || me().id; return keeps(id) ? out(id) : null; },
    async setPrivacy(ch, person, lock) {
      const id = person || me().id, self = id === me().id, u = U(id), v = view(id), c = K()[id] = K()[id] || {};
      if (!keeps(id)) throw new Error('You cannot change these choices');
      if (self && v.locked) throw new Error('Your parent chose this');
      if (self && lock != null) throw new Error('Only a parent can lock these choices');
      if (v.child && (ch.board === 'full' || ch.write === 'all')) throw new Error('That choice is for grown-ups');
      if (ADULT_ROLES.includes(u.role) && ['nick', 'hidden'].includes(ch.board)) throw new Error('Students and parents must know who teaches them, so your name stays visible');
      let nick = ch.nick === undefined ? c.nick || '' : String(ch.nick).replace(/\s+/g, ' ').trim();
      if (nick) { if (nick.length < 2 || nick.length > 24) throw new Error('A nickname has 2 to 24 letters'); if (/[<>@/\\:"{}[\]|]|\d{5,}|www|http|\.com|\.org|\.net/i.test(nick)) throw new Error('A nickname cannot hold a link, an address or a phone number'); if (/supademy|admin|moderator|teacher|support/i.test(nick)) throw new Error('Choose another nickname: this one looks like somebody from the team'); }
      if (ch.board === 'nick' && !nick) throw new Error('Write a nickname first');
      Object.assign(c, ch.board !== undefined ? { board: ch.board } : {}, ch.write !== undefined ? { write: ch.write } : {}, ch.profile !== undefined ? { profile: ch.profile } : {}, ch.ai !== undefined ? { ai: !!ch.ai } : {}, { nick });
      if (ch.profile !== undefined) { const cv = (D().cvs = D().cvs || []).find(x => x.user_id === id); if (cv) cv.is_public = ch.profile === 'on'; else if (ch.profile === 'on') D().cvs.push({ user_id: id, headline: '', bio: '', photo: '', skills: [], interests: '', links: [], is_public: true, updated_at: nowISO() }); }
      if (lock != null) c.locked_by = lock ? me().id : null;
      save(); return out(id); }
  };
};
/* @end-demo-only */
if (!S.myPrivacy) Object.assign(S, S.mode === 'live' ? live() : demo());

/* ---------- the page ---------- */
const css = document.createElement('style');
css.textContent = `
.pcn{max-width:760px;margin-inline:auto}.pcn h2{margin:0 0 4px;font-size:1.25rem}.pcn h3{margin:0 0 2px;font-size:1.02rem}
.pcn .pcrow{display:grid;gap:10px;padding:18px 0;border-top:1px solid var(--line2)}.pcn .pcrow:first-of-type{border-top:0}
.pcn .pch{color:var(--mut);font-size:var(--text);margin:0}
.pcn fieldset{border:0;margin:0;padding:0;display:grid;gap:2px}.pcn legend{padding:0;font-weight:650;font-size:1.02rem;margin-bottom:2px}
.pcn .pcopt{display:flex;align-items:center;gap:12px;min-height:44px;padding:4px 2px;cursor:pointer}.pcn .pcopt input{width:20px;height:20px;flex:none;accent-color:var(--solid)}
.pcn .pcopt small{display:block;color:var(--mut);font-size:var(--small)}.pcn .pcopt[aria-disabled=true]{cursor:default;color:var(--mut)}
.pcn .pcnick{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 4px 34px}.pcn .pcnick input{flex:1 1 180px;min-height:44px}
.pcn .pcwho{display:flex;flex-wrap:wrap;gap:8px}.pcn .pcwho button{min-height:44px;padding:0 16px;border-radius:var(--r);border:1px solid var(--field);background:var(--panel);color:var(--ink);font:inherit;cursor:pointer}
.pcn .pcwho button[aria-pressed=true]{background:var(--solid);border-color:var(--solid);color:#fff}
.pcn .pcsee{border:1px solid var(--line);border-radius:var(--r);padding:4px 16px;background:var(--panel)}.pcn .pcsee p{display:flex;justify-content:space-between;gap:12px;margin:0;padding:10px 0;border-top:1px solid var(--line2)}.pcn .pcsee p:first-child{border-top:0}
.pcn .pclock{border:1px solid var(--line);border-inline-start:4px solid var(--solid);border-radius:var(--r);padding:12px 16px;background:var(--panel);display:flex;gap:12px;align-items:center}.pcn .pclock svg{width:22px;height:22px;flex:none}
.pcn .pckids{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:6px}.pcn table{width:100%;font-size:var(--text)}.pcn th{text-align:start;color:var(--mut);font-weight:600}.pcn td,.pcn th{padding:10px 10px 10px 0;vertical-align:top;border-top:1px solid var(--line2)}.pcn thead th{border-top:0;background:none}
.pcn .pcmsg{min-height:1.4em;margin:0;color:var(--mut)}.pcn details{border-top:1px solid var(--line2);padding-top:14px;margin-top:8px}.pcn summary{cursor:pointer;font-weight:650;min-height:44px;display:flex;align-items:center}
@media(max-width:600px){.pcn table,.pcn tbody,.pcn tr,.pcn td{display:block}.pcn thead{display:none}.pcn tr{padding:10px 0;border-top:1px solid var(--line2)}.pcn td{border:0;padding:2px 0}.pcn td::before{content:attr(data-h) ": ";color:var(--mut)}.pcn td:first-child::before{content:""}.pcn td:first-child{font-weight:650}}`;
document.head.appendChild(css);

const KEEP = [
  ['Your account', 'Your name, username, grade and the email address you sign in with, if any.', 'To run your account and show who you are to your class.', 'You, your school, your linked parent and your teachers.', 'Until the account is deleted.'],
  ['School work', 'Classes, marks, attendance, answers, hand-ins and lab results.', 'To teach you and show your progress.', 'You, your teachers, your school and your linked parent.', 'Until the account is deleted.'],
  ['What you write', 'Posts, comments, questions and messages.', 'So others in that place can read and answer.', 'The people of the class, club or page where you wrote it.', 'Until you or a moderator remove it, or the account is deleted.'],
  ['Competitions', 'Your entries, results and prizes.', 'To rank entries and give prizes.', 'The organisers. A board shows the name you chose.', 'Until the account is deleted.'],
  ['Tutoring and payments', 'Requests, sessions and payment records.', 'To arrange lessons and show what was paid.', 'You, your parent and the tutor you asked.', 'Until the account is deleted.'],
  ['AI helper', 'The number of questions you asked each day. Your chats stay on this device.', 'To keep the helper fair for everybody.', 'You. The question itself goes to the AI service that answers it.', 'The daily number is kept; chats until you delete them.'],
  ['These choices', 'What you chose on this page, and who changed it.', 'To follow them everywhere.', 'You and your linked parent.', 'Until the account is deleted.']
];

const OPT = {
  board: [['full', 'Full name', d => d.name, true], ['short', 'First name and initial', d => short(d.name)], ['nick', 'A nickname', () => ''], ['hidden', 'Hidden', () => 'Student 4821']],
  write: [['all', 'Everybody', () => '', true], ['classes', 'People in my classes', () => ''], ['teachers', 'Only teachers and tutors', () => ''], ['nobody', 'Nobody', () => '']],
  profile: [['off', 'Off', () => ''], ['school', 'Only my school', () => ''], ['on', 'On: anyone with the link', () => '']]
};
const short = n => { const [a, b] = String(n || '').trim().split(/\s+/); return a + (b ? ' ' + b[0] + '.' : ''); };

function choices(box, d, done) {
  const can = d.can_change, note = d.locked && d.mine ? `<div class="pclock" role="note">${ico('lock')}<span><b>Your parent chose this</b><br><small class="muted">Ask your parent if you want to change something.</small></span></div>` : '';
  const radios = (key, legend, hint, skip = []) => `<fieldset class="pcrow" ${can ? '' : 'disabled'}><legend>${legend}</legend>${hint ? `<p class="pch">${hint}</p>` : ''}${OPT[key].filter(o => !skip.includes(o[0]) && !(o[3] && d.child)).map(([v, label, ex]) => {
    const e = ex(d); return `<label class="pcopt" ${can ? '' : 'aria-disabled="true"'}><input type="radio" name="${key}" value="${v}" ${d[key] === v ? 'checked' : ''}><span>${label}${e ? `<small data-noi18n>${E(e)}</small>` : ''}</span></label>${v === 'nick' && key === 'board' ? `<div class="pcnick"><input name="nick" maxlength="24" aria-label="Nickname" placeholder="Nickname" value="${E(d.nick)}" ${can ? '' : 'disabled'}><button type="button" class="btn ghost sm pcsave" ${can ? '' : 'disabled'}>Save nickname</button></div>` : ''}`; }).join('')}</fieldset>`;
  box.innerHTML = `${note}
    ${d.teaches ? `<div class="pcrow"><h3>Your name</h3><p class="pch">Your students and their parents must know who teaches them, so your name stays visible.</p></div>` : radios('board', 'Your name on boards and lists', 'Boards are competition results, class leaderboards and lists in clubs. Your teachers and your parent always see your full name.')}
    ${radios('write', 'Who may write to you', 'Comments on your posts and messages. Your parent, your teachers and a tutor you asked can always write.')}
    ${radios('profile', 'Your public page', 'Your CV page. A child\u2019s public page never shows a photo or the full name.')}
    <div class="pcrow"><h3>AI helper</h3><p class="pch">Your question goes to an AI service that answers it. Your chats stay on this device. The helper can make mistakes.</p>
      <label class="pcopt" ${can ? '' : 'aria-disabled="true"'}><input type="checkbox" name="ai" ${d.ai ? 'checked' : ''} ${can ? '' : 'disabled'}><span>Let me use the AI helper</span></label>
      ${d.mine ? '<div><button type="button" class="btn ghost sm pcchats">Delete my AI chats</button></div>' : ''}</div>
    <div class="pcrow"><h3>See what others see</h3><div class="pcwho" role="group" aria-label="See what others see">${[['classmate', 'A classmate'], ['teacher', 'A teacher'], ['stranger', 'A stranger']].map(([k, l], i) => `<button type="button" data-w="${k}" aria-pressed="${i === 0}">${l}</button>`).join('')}</div><div class="pcsee" aria-live="polite"></div></div>
    <p class="pcmsg" role="status" aria-live="polite"></p>`;
  const msg = box.querySelector('.pcmsg'), see = box.querySelector('.pcsee');
  const draw = w => { const s = d.seen[w]; see.innerHTML = `<p><span>Name</span><b data-noi18n>${E(s.name)}</b></p><p><span>Public page</span><b>${s.page ? 'Can be opened' : 'Not there'}</b></p><p><span>May write to you</span><b>${s.write ? 'Yes' : 'No'}</b></p>`; };
  draw('classmate');
  box.querySelectorAll('[data-w]').forEach(b => b.onclick = () => { box.querySelectorAll('[data-w]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); draw(b.dataset.w); });
  const save = async ch => { msg.textContent = ''; try { const r = await S.setPrivacy(ch, d.mine ? null : d.person); Object.assign(d, r); ui.toast('Saved'); done(); } catch (x) { msg.textContent = ui.err(x); choices(box, d, done); } };
  box.querySelectorAll('input[type=radio]').forEach(r => r.onchange = () => { if (r.name === 'board' && r.value === 'nick' && !box.querySelector('[name=nick]').value.trim()) { box.querySelector('[name=nick]').focus(); msg.textContent = 'Write a nickname first'; return; } save({ [r.name]: r.value, ...(r.name === 'board' && r.value === 'nick' ? { nick: box.querySelector('[name=nick]').value } : {}) }); });
  const ni = box.querySelector('.pcsave'); if (ni) ni.onclick = () => save({ nick: box.querySelector('[name=nick]').value, board: 'nick' });
  const ai = box.querySelector('[name=ai]'); if (ai) ai.onchange = () => save({ ai: ai.checked });
  const ch = box.querySelector('.pcchats'); if (ch) ch.onclick = () => { try { Object.keys(sessionStorage).filter(k => k.startsWith('dscTutor_')).forEach(k => sessionStorage.removeItem(k)); } catch (e) {} ui.toast('Your AI chats on this device are deleted'); };
}

async function centre(el) {
  const u = me(), kids = u.role === 'parent' ? ((await S.myFamily().catch(() => null)) || {}).children || [] : [];
  let who = null, box;
  const lockBar = d => d.child && !d.mine ? `<label class="pcopt"><input type="checkbox" class="pclk" ${d.locked ? 'checked' : ''}><span>Lock these choices, so my child cannot change them<small>${d.locked ? 'Your child sees "Your parent chose this".' : 'Until you unlock them, your child can change them on this page.'}</small></span></label>` : '';
  const load = async () => {
    box.innerHTML = ui.loading;
    let d; try { d = await S.myPrivacy(who); } catch (e) { box.innerHTML = `<p class="note">${E(missing(e) ? 'Privacy choices need the latest database update. Everything else on this page works.' : ui.err(e))}</p>`; return; }
    if (!d) { box.innerHTML = '<p class="note">These choices are not available to you.</p>'; return; }
    box.innerHTML = `${who ? `<p class="pch">Choices for <b data-noi18n>${E(d.name)}</b></p>` : ''}${lockBar(d)}<div class="pcbody"></div>`;
    choices(box.querySelector('.pcbody'), d, () => {});
    const lk = box.querySelector('.pclk'); if (lk) lk.onchange = async () => { try { await S.setPrivacy({}, who, lk.checked); ui.toast(lk.checked ? 'Locked' : 'Unlocked'); load(); } catch (x) { ui.toast(ui.err(x), 'bad'); lk.checked = !lk.checked; } };
  };
  el.querySelector('.pcmain').innerHTML = `${kids.length ? `<div class="pcrow"><h3>Whose choices?</h3><div class="pckids" role="group" aria-label="Whose choices">${[['', 'Mine'], ...kids.map(k => [k.id, k.full_name])].map(([id, n], i) => `<button type="button" class="btn ghost sm" data-k="${E(id)}" aria-pressed="${i === 0}"><span ${id ? 'data-noi18n' : ''}>${E(n)}</span></button>`).join('')}</div></div>` : ''}<div class="pcbox"></div>`;
  box = el.querySelector('.pcbox');
  el.querySelectorAll('[data-k]').forEach(b => b.onclick = () => { el.querySelectorAll('[data-k]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); who = b.dataset.k || null; load(); });
  await load();
}

function keeps() {
  return `<div class="pcrow"><h2>What we keep</h2><table><thead><tr><th>What</th><th>Why</th><th>Who sees it</th><th>For how long</th></tr></thead><tbody>${KEEP.map(([a, what, why, who, how]) => `<tr><td>${a}<br><small class="muted">${what}</small></td><td data-h="Why">${why}</td><td data-h="Who sees it">${who}</td><td data-h="For how long">${how}</td></tr>`).join('')}</tbody></table>
    <div class="pcacct"></div></div>`;
}

STEM.privacy.open = async el => {
  if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/privacy-words.js').catch(() => {});
  const u = me();
  el.innerHTML = ui.band('Privacy', u ? 'Who sees what about you, in plain words. You can change it at any time.' : 'What Supademy keeps about you, and who can see it.') +
    `<div class="band"><div class="wrap pcn">${u ? '<div class="pcmain"></div>' : ''}${keeps()}<details open><summary>The full privacy notice</summary><div class="pcnote"></div></details></div></div>`;
  if (u) await centre(el);
  const tmp = document.createElement('div'); STEM.privacy.page(tmp);   // the notice, as before
  el.querySelector('.pcnote').appendChild(tmp.querySelector('.pv'));
  if (u) { const grid = document.createElement('div'); grid.innerHTML = '<span></span>'; el.querySelector('.pcacct').appendChild(grid); await STEM.privacy.panel(grid); }
  if (STEM.i18n.lang !== 'en' && STEM.i18n.refresh) STEM.i18n.refresh();
};
new MutationObserver(async () => { const l = STEM.i18n.lang; if (l === 'en' || !document.querySelector('.pcn')) return; await STEM.i18n.load(l); await STEM.loadScript('assets/js/lang/privacy-words.js').catch(() => {}); if (STEM.i18n.lang === l) STEM.i18n.refresh(); }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

// Before the AI helper is used: off for a child until somebody who may decides. Resolves true when the helper may be used.
STEM.privacyAi = async () => {
  let d; try { d = await S.myPrivacy(); } catch (e) { return !missing(e) ? false : true; }   // a database without this part has no switch yet
  if (!d || d.ai) return true;
  if (d.locked) { ui.toast('Your parent chose this', 'bad'); return false; }
  if (!await ui.confirm('Use the AI helper? Your question goes to an AI service that answers it. Your chats stay on this device, and you can turn the helper off on the Privacy page.', 'Turn it on')) return false;
  try { await S.setPrivacy({ ai: true }); return true; } catch (x) { ui.toast(ui.err(x), 'bad'); return false; }
};
})();
