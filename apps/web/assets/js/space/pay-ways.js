/* How a tutor is paid, how a family pays, and the tutor's earnings. Loaded by name when one of these is opened (payments-ui.js, sessions-ui.js).
   The data and its rules: store-pay-ways.js. Supademy holds no money: the family sends it to the tutor, and the tutor confirms it. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, NAMES = STEM.PAY_WAYS, PHONE = ['telebirr', 'cbebirr', 'mpesa'];
const birr = n => ((+n || 0) / 100).toLocaleString('en-US', { maximumFractionDigits: 2 });
const again = () => STEM.route({ keepScroll: true });
const act = async (f, msg) => { try { await f(); ui.toast(msg); if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); } catch (e) { ui.toast(ui.err(e), 'bad'); } again(); };
const name = w => w.way === 'bank' ? `<b data-noi18n>${E(w.bank)}</b>` : `<b>${E(NAMES[w.way] || w.way)}</b>`;
const line = w => `<span class="payw">${name(w)}${w.way === 'cash' ? '' : `<br><span data-noi18n>${E(w.account_name)}<br><b class="money">${E(w.account_no)}</b></span>`}</span>`;
const trail = r => [r.way ? `<span>${E(NAMES[r.way] || r.way)}</span>` : '', r.ref ? `<span data-noi18n>${E(r.ref)}</span>` : ''].filter(Boolean).join(' · ');

/* ---------- A family pays: where to send it, then "I have paid" with the payment number ---------- */
const pay = ({ amount, ways, how = '', to = '', send }) => {
  const m = ui.modal(`<h3>Pay the tutor</h3><p>${money(amount)}${to ? ` · <span data-noi18n>${E(to)}</span>` : ''}</p><form class="stackform payform">
    <h4 style="margin:0">1. Send the money</h4><ul class="tupeople">${ways.map((w, i) => `<li style="flex-wrap:nowrap"><label class="check"><input type="radio" name="way" value="${E(w.id)}" data-w="${E(w.way)}"${i ? '' : ' checked'}> ${line(w)}</label>${w.account_no ? `<button type="button" class="btn ghost sm paycopy" data-no="${E(w.account_no)}">Copy</button>` : ''}</li>`).join('')}</ul>
    ${how ? `<blockquote class="payhow" data-noi18n>${E(how)}</blockquote>` : ''}
    <p class="note">${ico('shield')} Check the name before you send. Supademy holds no money and never asks for your PIN.</p>
    <h4 style="margin:0">2. Tell the tutor</h4><label class="payref">Payment number <small class="muted">(in the message you get after you pay)</small><input name="ref" maxlength="40" autocomplete="off" autocapitalize="characters" spellcheck="false"></label>
    <p class="formmsg" role="alert"></p><div class="row end"><button type="button" class="btn ghost c">Close</button><button class="btn y">I have paid</button></div></form>`);
  const f = m.el.querySelector('.payform'), ref = f.querySelector('.payref'), one = () => f.querySelector('[name=way]:checked');
  const draw = () => { ref.hidden = !!one() && one().dataset.w === 'cash'; };
  f.querySelectorAll('[name=way]').forEach(x => x.onchange = draw); draw();
  f.querySelectorAll('.paycopy').forEach(b => b.onclick = () => { b.closest('li').querySelector('input').checked = true; draw(); ui.copy(b.dataset.no); });
  f.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'), msg = f.querySelector('.formmsg'); b.disabled = true; msg.textContent = '';
    try { await send({ way: one() ? one().value : null, ref: ref.hidden ? '' : f.elements.ref.value }); m.close(); ui.toast('The tutor has been told.'); again(); } catch (er) { b.disabled = false; msg.textContent = ui.err(er); } };
};
const money = n => `<b class="money">${birr(n)}</b> <span>birr</span>`;

/* ---------- A tutor: how families pay me ---------- */
const form = (w = {}) => {
  const m = ui.modal(`<h3>How families pay you</h3><form class="stackform wayform"><label>Pay with<select name="way">${Object.entries(NAMES).map(([k, l]) => `<option value="${k}"${k === w.way ? ' selected' : ''}>${E(l)}</option>`).join('')}</select></label>
    <label class="wbank">Name of the bank<input name="bank" maxlength="60" value="${E(w.bank || '')}"></label>
    <label class="wacc">Name on the account<input name="account_name" maxlength="80" autocomplete="name" value="${E(w.account_name || (STEM.state.user || {}).full_name || '')}"></label>
    <label class="wacc"><span class="wno"></span><input name="account_no" inputmode="numeric" maxlength="30" autocomplete="off" value="${E(w.account_no || '')}"></label>
    <p class="note">${ico('shield')} Only a family with a fee to pay you sees this. Never write a PIN or a password.</p>
    <p class="formmsg" role="alert"></p><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></form>`);
  const f = m.el.querySelector('.wayform'), F = f.elements, draw = () => { const k = F.way.value; f.querySelector('.wbank').hidden = k !== 'bank'; f.querySelectorAll('.wacc').forEach(x => { x.hidden = k === 'cash'; });
    f.querySelector('.wno').textContent = PHONE.includes(k) ? 'Phone number' : 'Account number'; F.account_no.placeholder = PHONE.includes(k) ? '09…' : ''; };
  F.way.onchange = draw; draw(); f.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'), msg = f.querySelector('.formmsg'); b.disabled = true; msg.textContent = '';
    try { await store().savePayWay({ id: w.id, way: F.way.value, bank: F.bank.value, account_name: F.account_name.value, account_no: F.account_no.value }); m.close(); ui.toast('Saved'); again(); } catch (er) { b.disabled = false; msg.textContent = ui.err(er); } };
};
const editor = ways => D.panel('How families pay you', ways.length ? `<ul class="tupeople payways">${ways.map(w => `<li data-w="${E(w.id)}">${line(w)}<span class="row tight">${w.way === 'cash' ? '' : '<button type="button" class="btn ghost sm wedit">Change</button>'}<button type="button" class="btn ghost sm wdrop">Remove</button></span></li>`).join('')}</ul><p class="muted small">Only a family with a fee to pay you sees this.</p>`
  : '<p>Add your Telebirr, bank or M-Pesa once. Families see it when they have a fee to pay you, for every course and session.</p>', `<button type="button" class="btn ${ways.length ? 'ghost' : 'y'} sm wadd">${ico('plus')} Add</button>`);
const editorWire = (el, ways) => { el.querySelectorAll('.wadd').forEach(b => b.onclick = () => form()); el.querySelectorAll('.payways li').forEach(li => { const w = ways.find(x => x.id === li.dataset.w), ed = li.querySelector('.wedit'); if (ed) ed.onclick = () => form(w);
  li.querySelector('.wdrop').onclick = async () => { if (await ui.confirm('Remove this? Families no longer see it.', 'Remove', true)) act(() => store().deletePayWay(w.id), 'Removed'); }; }); };

/* ---------- A tutor: what came in ---------- */
const STATUS = { paid: ['Paid', 'green'], refunded: ['Given back', ''], pending: ['Says they paid', 'amber'], failed: ['Not received', ''], cancelled: ['Cancelled', ''] };
const row = r => { const t = trail(r), wait = r.status === 'pending';
  return `<li data-id="${E(r.id)}"><span><b data-noi18n>${E(r.student)}</b> <small class="muted"><a href="${r.course_id ? '#my/tutors/courses/' + E(r.course_id) : '#lectures'}" data-noi18n>${E(r.title)}</a> · ${money(r.amount_minor)}</small>${t ? `<br><small>${t}</small>` : ''}${wait && r.ref_seen ? '<br><span class="sessflag warn">This number was sent with another payment too. Check it.</span>' : ''}${wait ? '' : `<br><small class="muted">${E(D.date(r.paid_at || r.created_at))}</small>`}</span>
    <span class="row tight">${wait ? '<button class="btn y sm payok">I received it</button><button class="btn ghost sm payno">Not received</button>' : r.to_return ? '<span class="sessflag bad">Give the fee back</span>' + (r.provider === 'manual' ? '<button class="btn y sm payback">I gave it back</button>' : '') : D.chip(...(STATUS[r.status] || [r.status, '']))}</span></li>`; };
const list = l => `<ul class="tupeople payrows">${l.map(row).join('')}</ul>`;
// a spreadsheet must not run what someone typed as a name
const cell = v => /^[=+\-@\t]/.test(String(v)) ? "'" + v : v;
const earnings = async (el, e) => {
  const ways = (await D.safe(() => store().myPayWays(), [])) || [], open = e.rows.filter(r => r.status === 'pending' || r.to_return), done = e.rows.filter(r => !open.includes(r) && ['paid', 'refunded'].includes(r.status));
  const top = Math.max(...e.months.map(x => x.amount_minor)), SHOW = 10, month = k => { const [y, m] = k.split('-'); return STEM.fmt.date(new Date(+y, +m - 1, 1), { month: 'short' }); };
  el.innerHTML = D.head('Earnings', 'What families paid you, and what waits for your answer.', `<a class="btn ghost sm" href="#lectures">${ico('calendar')} Schedule</a>`) +
    (ways.length ? '' : editor(ways)) +
    D.stats([{ label: 'Birr this month', value: birr(e.month_minor) }, { label: 'Birr received', value: birr(e.received_minor) }, { label: 'Birr waiting for your answer', value: birr(e.waiting_minor) }].concat(e.unpaid ? [{ label: 'Birr not paid yet', value: birr(e.unpaid_minor), href: '#lectures' }] : [])) +
    (open.length ? D.panel('Waiting for your answer', '<div class="earnopen">' + list(open) + '</div>') : '') +
    (top ? D.panel('Month by month', `<ul class="tupeople earnmonths">${e.months.map(x => `<li><span style="width:3.5em" data-noi18n>${E(month(x.month))}</span><span style="flex:1">${D.bar(x.amount_minor / top * 100)}</span><b class="money" data-noi18n>${birr(x.amount_minor)}</b></li>`).join('')}</ul>`) : '') +
    (ways.length ? editor(ways) : '') +
    (done.length ? D.panel('Received', '<div class="earndone">' + list(done.slice(0, SHOW)) + (done.length > SHOW ? '<button type="button" class="btn ghost sm earnmore">Show all</button>' : '') + '</div>', `<button type="button" class="btn ghost sm earncsv">Download</button>`) : '') +
    (!open.length && !done.length ? D.empty('No payments yet. When a family pays for a session or a course, it shows here.', '<a class="btn sm" href="#lectures">Schedule</a>') : '') +
    (e.online_minor ? `<p class="note"><span>Paid by online checkout, to be sent on to you by the Supademy team:</span> ${money(e.online_minor)}</p>` : '') +
    '<p class="note">Supademy holds no money and takes no share: families pay you directly, and you confirm it here.</p>';
  editorWire(el, ways);
  const wire = () => el.querySelectorAll('.payrows li').forEach(li => { const id = li.dataset.id, on = (s, f) => { const b = li.querySelector(s); if (b) b.onclick = f; }, r = e.rows.find(x => x.id === id);
    on('.payok', () => act(() => store().answerManualPayment(id, true), 'Marked as received.')); on('.payno', () => act(() => store().answerManualPayment(id, false), 'The family was told.'));
    on('.payback', async () => { if (await ui.confirm(`Did you give ${birr(r.amount_minor)} birr back to the family?`, 'I gave it back')) act(() => store().refundPayment(id, 'Given back by the tutor'), 'Fee given back'); }); });
  wire();
  const more = el.querySelector('.earnmore'); if (more) more.onclick = () => { el.querySelector('.earndone').innerHTML = list(done); wire(); };
  const csv = el.querySelector('.earncsv'); if (csv) csv.onclick = () => ui.download('supademy-earnings.csv', '\ufeff' + ui.csv([['Date', 'Student', 'For', 'Birr', 'Paid with', 'Payment number', 'Status'], ...done.map(r => [String(r.paid_at || r.created_at).slice(0, 10), cell(r.student), cell(r.title), r.amount_minor / 100, NAMES[r.way] || '', r.ref, STATUS[r.status][0]])]));
};
STEM.ways = { pay, editor, editorWire, earnings, form };
})();
