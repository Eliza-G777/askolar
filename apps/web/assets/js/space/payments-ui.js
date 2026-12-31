/* Fees and payments for tutor courses (phase 14, v3.1).
   Families: the fee and how to pay on #tutor-course/<id>, and #my/tutors/payments (payments made, for a student or a linked parent)
   Tutors:   the fee, who has paid and what to confirm, on #my/tutors/courses/<id>
   Supademy team: #my/admin/payments (switch online checkout on or off)
   The database decides who has paid and what a fee closes (backend/supabase/migrations/*_askolar_payments.sql). Supademy keeps no card,
   bank or phone details. Paying the tutor directly is between the family and the tutor; the tutor confirms it here. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
Object.assign(STEM.UI_ICONS, { wallet: 'M3 7h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 7l2-3h12v3M16 13.5h.01', video: 'M3 7h11v10H3zM14 11l7-4v10l-7-4' });
const add = (app, k, f) => { const P = STEM.appPages; (P[app] = P[app] || {})[k] = f; };
const act = async (f, msg) => { try { await f(); if (msg) ui.toast(msg); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
const money = p => { const a = (+(p && p.amount_minor) || 0) / 100; return `<b class="money">${E(a.toLocaleString('en-US', { maximumFractionDigits: 2 }))}</b> <span>birr</span>`; };
const STATUS = { pending: ['Waiting', 'amber'], paid: ['Paid', 'green'], failed: ['Not received', ''], cancelled: ['Cancelled', ''], refunded: ['Given back', ''] };
const WAY = { manual: 'Paid to the tutor directly', chapa: 'Online checkout', waived: 'No fee' };
const chip = s => D.chip(STATUS[s][0], STATUS[s][1]);
const demo = () => store().mode === 'demo';
// how a tutor is paid (Telebirr, banks, cash) and the earnings page: pay-ways.js, with its words, only when one is opened
const kit = STEM.payKit = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/maker-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/pay-ways.js'); return STEM.ways; };
const names = l => l.map(w => w.way === 'bank' ? `<span data-noi18n>${E(w.bank)}</span>` : `<span>${E(STEM.PAY_WAYS[w.way])}</span>`).join(' · ');
const trail = r => r.way || r.ref ? `<br><small>${r.way ? `<span>${E(STEM.PAY_WAYS[r.way] || r.way)}</span>` : ''} <span data-noi18n>${E(r.ref)}</span></small>` : '';

/* ---------- A family: what a place costs and how to pay ---------- */
// one entry per student with a place and a fee: { id, name, info }
const status = async (c, u, kids) => {
  if (!u || !c.price || !store().coursePaymentInfo) return [];
  const mine = id => (c.places.find(p => p.user_id === id) || {}).status === 'active';
  const t = u.role === 'student' ? (mine(u.id) ? [{ id: u.id, name: '' }] : []) : u.role === 'parent' ? kids.filter(k => mine(k.id)).map(k => ({ id: k.id, name: k.full_name })) : [];
  const all = await Promise.all(t.map(async x => ({ ...x, info: await safe(() => store().coursePaymentInfo(c.id, x.id === u.id ? null : x.id), null) })));
  await Promise.all(all.map(async x => { if (x.info && !x.info.free && !x.info.fee_met) x.info.ways = (await safe(() => store().payWays({ course: c.id, student: x.id === u.id ? null : x.id }), [])) || []; }));
  return all.filter(x => x.info && !x.info.free);
};
const owed = fees => fees.some(f => !f.info.fee_met);
const html = (c, fees) => fees.map(({ id, name, info }) => {
  const p = info.payment, on = info.providers || [], ways = info.ways || [], direct = ways.length ? `<p class="muted">${names(ways)}</p>` : '', btn = '<button class="btn y payways">Pay the tutor</button>', head = `<h3>${ico('wallet')} ${name ? `Fee for ${E(name)}` : 'The fee'}</h3>`;
  if (info.fee_met) return `<section class="lhcard paycard" data-s="${E(id)}">${head}<p>${chip('paid')} ${p && p.provider === 'waived' ? 'The tutor opened this place without a fee.' : 'The fee is paid and the course is open.'}</p></section>`;
  const steps = !p || p.status !== 'pending' ? `${p && p.status === 'failed' ? '<p class="note">The tutor did not receive the last payment. Check the details and try again.</p>' : ''}${p && p.status === 'refunded' ? '<p class="note">The last payment was given back.</p>' : ''}
      <div class="row">${on.includes('manual') && ways.length ? btn : on.includes('manual') && info.how_to_pay ? '<button class="btn y payman">Pay the tutor directly</button>' : ''}${on.includes('chapa') ? '<button class="btn payon">Pay online</button>' : ''}</div>
      ${info.how_to_pay || ways.length ? '' : '<p class="note">The tutor has not said how to pay them yet. Write to the tutor, or pay online if it is offered.</p>'}`
    : p.provider === 'manual' ? `${info.how_to_pay && !ways.length ? `<p>Pay the tutor this way:</p><blockquote class="payhow">${E(info.how_to_pay)}</blockquote>` : ''}
      <p class="note">${ico('shield')} Supademy does not take part in this payment. The tutor confirms here when it arrives, and then the course opens.</p>
      <div class="row">${p.claimed_at ? `${D.chip('Waiting for the tutor to confirm', 'amber')}` : ways.length ? btn : '<button class="btn y payclaim">I have paid</button>'}<button class="btn ghost paycancel">Cancel this payment</button></div>`
    : `<p>${D.chip('Waiting for the payment', 'amber')}</p><div class="row">${demo() ? '<button class="btn ghost paydemo">Demo only: pretend the provider confirmed it</button>' : '<button class="btn y payon">Continue to the payment page</button>'}<button class="btn ghost paycancel">Cancel this payment</button></div>`;
  return `<section class="lhcard paycard" data-s="${E(id)}" data-p="${E(p ? p.id : '')}">${head}<p>${money(info)}</p>${direct}${steps}</section>`;
}).join('');
const wire = (el, c, u, fees = []) => el.querySelectorAll('.paycard').forEach(card => { const sid = card.dataset.s, student = sid === (u || {}).id ? null : sid, pid = card.dataset.p, b = s => card.querySelector(s);
  if (b('.payways')) b('.payways').onclick = async () => { const { info, name } = fees.find(f => f.id === sid); try { (await kit()).pay({ amount: info.amount_minor, ways: info.ways, how: info.how_to_pay, to: name, send: x => store().sayPaid({ course: c.id, student, ...x }) }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  if (b('.payman')) b('.payman').onclick = () => act(() => store().startCoursePayment(c.id, { student, provider: 'manual' }), 'Now pay the tutor, then tap "I have paid"');
  if (b('.payon')) b('.payon').onclick = async () => { try { let id = pid; if (!id || !card.querySelector('.paycancel')) id = (await store().startCoursePayment(c.id, { student, provider: 'chapa' })).id;
    const r = await store().payOnline(id); if (r && r.checkout_url) location.href = r.checkout_url; else STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); STEM.route({ keepScroll: true }); } };
  if (b('.payclaim')) b('.payclaim').onclick = () => act(() => store().claimManualPayment(pid), 'The tutor has been told');
  if (b('.paycancel')) b('.paycancel').onclick = () => act(() => store().cancelCoursePayment(pid), 'Cancelled');
  if (b('.paydemo')) b('.paydemo').onclick = () => act(() => store().demoProviderPaid(pid), 'Demo payment confirmed'); });

/* ---------- A tutor: the fee, and what is waiting ---------- */
const tutorHtml = (c, pays, online) => {
  const fee = pays && pays.fee, rows = (pays && pays.rows) || [];
  const row = r => `<li data-id="${E(r.id)}" data-u="${E(r.user_id)}"><span><b>${E(r.student)}</b> <small class="muted">${E(WAY[r.provider])}${r.provider === 'waived' ? '' : ` · ${money(r)}`}</small>${trail(r)}${r.note ? `<br><small class="muted">${E(r.note)}</small>` : ''}</span>
      <span class="row tight">${chip(r.status)}${r.status === 'pending' && r.provider === 'manual' ? `${r.claimed_at ? D.chip('Says they paid', 'amber') : ''}<button class="btn y sm payok">I received it</button><button class="btn ghost sm payno">Not received</button>` : ''}${r.status === 'paid' && r.provider !== 'chapa' ? '<button class="btn ghost sm payback">Mark as given back</button>' : ''}</span></li>`;
  return `<p class="muted feeline">${fee ? `<span>Fee for a place:</span> ${money(fee)}` : 'This course is free.'}</p><form class="stackform feeform"><label>Fee for a place, in birr <small class="muted">(empty or 0 means free)</small><input name="fee" type="number" min="0" max="1000000" step="1" inputmode="decimal" value="${fee ? E(fee.amount_minor / 100) : ''}"></label>
      <p class="payfrom" hidden></p><label>How families pay you <small class="muted">(shown only to a student with a place and their linked parent)</small><textarea name="how" rows="3" maxlength="500" placeholder="For example: Telebirr, then write your child's name">${E(fee ? fee.how_to_pay : '')}</textarea></label>
      <p class="note">${ico('shield')} Do not write anything private beyond how to pay you. Supademy does not hold this money: the family pays you directly, you confirm here when it arrives, and the course opens for that student.</p>${online ? '<p class="note">Online checkout is also on: the Supademy team arranges how that money reaches you.</p>' : ''}
      ${'instant' in c ? `<label class="check"><input type="checkbox" name="instant"${c.instant ? ' checked' : ''}> Students join at any time, without waiting for your yes</label>` : ''}<div class="row"><button class="btn y">Save the fee</button></div></form>
    ${pays ? `<h4>Payments</h4>${pays.rows.length ? `<p class="muted">${money({ amount_minor: pays.received_minor })} <span>received</span></p><ul class="tupeople payrows">${rows.map(row).join('')}</ul>` : D.empty('No payments yet.')}` : ''}`;
};
const tutorWire = (el, c) => {
  // the ways saved once count for this course too; the words are then only an extra
  const from = el.querySelector('.payfrom'); if (from) safe(() => store().myPayWays(), null).then(l => { if (!l || !from.isConnected) return; from.hidden = false; from.innerHTML = (l.length ? `<span>Families see:</span> ${names(l)} ` : '') + `<a href="#my/tutors/payments">${l.length ? 'Change' : 'Add your Telebirr or bank'}</a>`; });
  const f = el.querySelector('.feeform'); if (f) f.onsubmit = e => { e.preventDefault(); const v = f.fee.value.trim() === '' ? 0 : Math.round(parseFloat(f.fee.value) * 100);
    if (Number.isNaN(v)) { ui.toast('Write the fee as a number', 'bad'); return; } act(async () => { await store().setCoursePrice(c.id, v, f.how.value); if (f.instant && f.instant.checked !== !!c.instant) await store().setCourseInstant(c.id, f.instant.checked); }, v ? 'The fee was saved' : 'The course is free'); };
  el.querySelectorAll('.payrows li').forEach(li => { const id = li.dataset.id, b = s => li.querySelector(s);
    if (b('.payok')) b('.payok').onclick = () => act(() => store().answerManualPayment(id, true), 'The student can now open the course');
    if (b('.payno')) b('.payno').onclick = () => act(() => store().answerManualPayment(id, false), 'The family was told');
    if (b('.payback')) b('.payback').onclick = async () => { if (await ui.confirm('Mark this payment as given back? The student can no longer open the course.', 'Mark as given back', true)) act(() => store().refundPayment(id, 'Given back by the tutor'), 'Marked as given back'); }; });
  el.querySelectorAll('.tuwaive').forEach(b => b.onclick = async () => { const u = b.closest('li').dataset.u; if (await ui.confirm('Open this place without a fee?', 'Waive the fee')) act(() => store().waiveCourseFee(c.id, u), 'The place is open without a fee'); });
};
STEM.pay = { money, status, owed, html, wire, tutorHtml, tutorWire, chip };

/* ---------- #my/tutors/payments for a tutor: session fees and course fees in one place ---------- */
const earnings = async el => {
  el.innerHTML = D.head('Earnings') + ui.loading;
  const now = await safe(() => store().myEarnings(), null); if (now) return (await kit()).earnings(el, now);
  // before the database has my_earnings(): the older page
  const [sessions, courses] = await Promise.all([safe(() => STEM.sessions.load(), null), safe(() => store().myTutorCourses(), [])]);
  const pays = await Promise.all(courses.map(c => safe(() => store().coursePayments(c.id), null)));
  const rows = courses.flatMap((c, i) => ((pays[i] || {}).rows || []).filter(r => r.provider !== 'waived').map(r => ({ ...r, course_id: c.id, course: c.title })));
  const fees = (sessions || []).filter(x => x.as_tutor && x.fee > 0);
  // what needs the tutor: "I paid" not answered yet, or a fee to give back
  const open = fees.filter(x => x.waiting || x.toReturn), claimed = rows.filter(r => r.status === 'pending' && r.claimed_at);
  const settled = fees.filter(x => !open.includes(x) && (x.paid || x.pay.status === 'refunded' || x.status === 'done')).reverse().slice(0, 20);
  const others = rows.filter(r => r.status === 'paid' || r.status === 'refunded');
  const got = fees.filter(x => x.paid && x.status !== 'cancelled').reduce((n, x) => n + x.fee, 0) + rows.filter(r => r.status === 'paid').reduce((n, r) => n + r.amount_minor, 0);
  const todo = open.length + claimed.length;
  const row = r => `<li data-id="${E(r.id)}"><span><b data-noi18n>${E(r.student)}</b> <small class="muted"><a href="#my/tutors/courses/${E(r.course_id)}" data-noi18n>${E(r.course)}</a> · ${money(r)}</small></span>
    <span class="row tight">${r.status === 'pending' ? `${D.chip('Says they paid', 'amber')}<button class="btn y sm payok">I received it</button><button class="btn ghost sm payno">Not received</button>` : chip(r.status)}</span></li>`;
  const list = l => l.length ? `<ul class="tupeople payrows">${l.map(row).join('')}</ul>` : '';
  el.innerHTML = D.head('Earnings', 'What families paid you, and what waits for your answer.', `<a class="btn ghost sm" href="#lectures">${ico('calendar')} Schedule</a>`) +
    D.stats([{ label: 'Birr received', value: (got / 100).toLocaleString('en-US', { maximumFractionDigits: 2 }), icon: 'wallet', tone: 'var(--ok)' },
      { label: 'Waiting for your answer', value: todo, icon: 'inbox', tone: todo ? 'var(--warn)' : '#64748b' }]) +
    (todo ? D.panel('Waiting for your answer', '<div class="earnopen"></div>' + list(claimed)) : '') +
    (settled.length ? D.panel('Tutoring sessions', '<div class="earndone"></div>') : '') +
    (others.length ? D.panel('Tutor courses', list(others)) : '') +
    (!todo && !settled.length && !others.length ? D.empty('No payments yet. When a family pays for a session or a course, it shows here.', `<a class="btn sm" href="#lectures">Schedule</a>`) : '') +
    '<p class="note">Session fees from the last 60 days are counted. Supademy holds no money: families pay you directly, and you confirm it here.</p>';
  const box = sel => el.querySelector(sel);
  if (box('.earnopen') && open.length) STEM.sessions.cards(box('.earnopen'), open);
  if (box('.earndone')) STEM.sessions.cards(box('.earndone'), settled);
  el.querySelectorAll('.payrows li').forEach(li => { const id = li.dataset.id, b = s => li.querySelector(s);
    if (b('.payok')) b('.payok').onclick = () => act(() => store().answerManualPayment(id, true), 'The student can now open the course');
    if (b('.payno')) b('.payno').onclick = () => act(() => store().answerManualPayment(id, false), 'The family was told'); });
};

/* ---------- #my/tutors/payments: payments I made, or my children's ---------- */
add('tutors', 'payments', async (el, u) => {
  if (u.role === 'tutor') return earnings(el);
  if (!['student', 'parent'].includes(u.role)) { location.replace('#my/tutors'); return; }
  el.innerHTML = D.head('Payments') + ui.loading;
  const all = await safe(() => store().myPayments(), []), parent = u.role === 'parent';
  el.innerHTML = D.head('Payments', parent ? 'What you paid for your children\'s tutor courses and sessions.' : 'What was paid for your tutor courses and sessions.', `<a class="btn ghost sm" href="#my/tutors/places">${ico('book')} Tutor courses</a>`) +
    (all.length ? `<ul class="tupeople payrows">${all.map(p => `<li data-id="${E(p.id)}"><span><b>${p.course_id ? `<a href="#tutor-course/${E(p.course_id)}">${E(p.course_title)}</a>` : E(p.course_title)}</b> <small class="muted">${parent ? E(p.student) + ' · ' : ''}${E(WAY[p.provider])}${p.provider === 'waived' ? '' : ` · ${money(p)}`}</small>${trail(p)}<br><small class="muted">${E(D.ago(p.created_at))}</small></span><span class="row tight">${chip(p.status)}${p.status === 'pending' && p.mine ? `${p.provider === 'manual' && !p.claimed_at ? '<button class="btn y sm payclaim">I have paid</button>' : ''}<button class="btn ghost sm paycancel">Cancel</button>` : ''}</span></li>`).join('')}</ul>`
      : D.empty('No payments yet. When a tutor course has a fee, you pay after the tutor gives you a place.', `<a class="btn sm" href="#my/tutors/places">Tutor courses</a>`)) +
    '<p class="note">Supademy keeps no card, bank or phone details of families. When you pay a tutor directly, the payment is between you and the tutor.</p>';
  el.querySelectorAll('.payrows li').forEach(li => { const id = li.dataset.id, b = s => li.querySelector(s);
    if (b('.payclaim')) b('.payclaim').onclick = () => act(() => store().claimManualPayment(id), 'The tutor has been told');
    if (b('.paycancel')) b('.paycancel').onclick = () => act(() => store().cancelCoursePayment(id), 'Cancelled'); });
});

/* ---------- #my/admin/payments: online checkout is the Supademy team's switch ---------- */
add('admin', 'payments', async (el) => {
  el.innerHTML = D.head('Payments') + ui.loading;
  const on = ((await safe(() => store().paymentProviders(), ['manual'])) || []).includes('chapa');
  el.innerHTML = D.head('Payments', 'Tutors set a fee on a course. Families pay the tutor directly, and the tutor confirms. Online checkout is optional.') +
    D.panel('Paying the tutor directly', '<p>Always on. The family pays the tutor outside Supademy (mobile money, bank or cash) and the tutor confirms here. Supademy holds no money.</p>') +
    D.panel('Online checkout', `<p>${D.chip(on ? 'On' : 'Off', on ? 'green' : '')}</p>
      <p class="muted">Online checkout uses Chapa&rsquo;s hosted payment page. Supademy never sees card or phone details, and a payment counts only after the server has asked Chapa itself.</p>
      <ul class="plain"><li>Before switching it on, add <code>CHAPA_SECRET_KEY</code> and <code>CHAPA_WEBHOOK_SECRET</code> in Netlify, and give Chapa the address <code>/api/pay</code> as the webhook.</li>
      <li>Money paid online goes to Supademy&rsquo;s own Chapa account. Paying it on to tutors is done by the Supademy team and is not tracked in the app yet.</li>
      <li>Refunds of online payments are made in the Chapa dashboard first; then mark the payment as given back here.</li></ul>
      <div class="row"><button class="btn ${on ? 'ghost' : 'y'} paytoggle">${on ? 'Switch online checkout off' : 'Switch online checkout on'}</button></div>`);
  el.querySelector('.paytoggle').onclick = async () => { if (await ui.confirm(on ? 'Switch online checkout off? Payments already started can still be completed.' : 'Switch online checkout on? Families will see "Pay online".', on ? 'Switch off' : 'Switch on', on)) act(() => store().setPaymentsSetting(!on), on ? 'Online checkout is off' : 'Online checkout is on'); };
});
})();
