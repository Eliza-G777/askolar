/* Tutoring sessions: what a tutor sets on an accepted request, and what both sides see.
   Tutors:   #lectures (above the lectures they give) and "Set a session" on #my/tutors/requests
   Families: #my/tutors/mine, and the next session on #my/tutors
   The database decides everything (backend/supabase/migrations/*_tutor_sessions.sql and *_session_payments.sql): who may set,
   finish or cancel a session, and who may say a fee was paid or received. Supademy holds no money. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico;
const LENGTHS = [30, 60, 90, 120];
const pad = n => String(n).padStart(2, '0');
const hm = d => pad(d.getHours()) + ':' + pad(d.getMinutes());
const ymd = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const birr = minor => ((+minor || 0) / 100).toLocaleString('en-US', { maximumFractionDigits: 2 });
const day = d => STEM.fmt.date(d, { weekday: 'short', day: 'numeric', month: 'short' });
const when = x => `<span>${E(day(x.at))}</span> · <span data-noi18n>${hm(x.at)}–${hm(x.end)}</span>`;

// one row of my_sessions(), with its times as dates and where its fee stands
const read = x => {
  const at = new Date(x.starts_at), end = new Date(+at + (+x.minutes || 60) * 6e4), pay = x.payment || {}, fee = +x.fee_minor || 0;
  const paid = pay.status === 'paid', waiting = pay.status === 'pending' && pay.provider === 'manual' && !!pay.claimed_at;
  return { ...x, at, end, pay, fee, paid, waiting, toReturn: paid && x.status === 'cancelled',
    payable: fee > 0 && x.status !== 'cancelled' && !paid && !waiting,
    started: at <= Date.now(), coming: x.status === 'scheduled' && end > Date.now() };
};
// null where the database has no sessions yet: the part is then left out
const load = async () => {
  const list = store().mySessions ? await store().mySessions() : null;
  return list && list.map(read).filter(x => !isNaN(x.at));
};

/* ---------- One session ---------- */
const btn = (a, label, cls = 'ghost') => `<button type="button" class="btn ${cls} sm" data-a="${a}">${label}</button>`;
const line = (tone, text) => `<span class="sessflag ${tone}">${text}</span>`;
// the fee: where it stands, and what this side can do about it
const money = x => {
  if (x.fee <= 0) return '';
  let note = '', acts = [];
  if (x.toReturn) {
    note = line('bad', x.as_tutor ? 'Give the fee back' : 'Ask the tutor for the fee back');
    // money paid online is returned by the Supademy team, not by the tutor
    if (x.as_tutor && x.pay.provider === 'manual') acts = [btn('gaveback', 'I gave it back', 'y')];
  } else if (x.paid) note = D.chip('Paid', 'green');
  else if (x.pay.status === 'refunded') note = D.chip('Fee given back', 'amber');
  else if (x.waiting) {
    if (x.as_tutor) { note = line('warn', 'They say they paid you') + (x.pay.way || x.pay.ref ? ` <small><span>${E(STEM.PAY_WAYS[x.pay.way] || '')}</span> <span data-noi18n>${E(x.pay.ref || '')}</span></small>` : ''); acts = [btn('received', 'I received it', 'y'), btn('missing', 'Not received')]; }
    else note = D.chip('Waiting for the tutor to confirm', 'amber');
  } else if (x.status !== 'cancelled') {
    // before the time there is nothing for a tutor to chase
    if (x.as_tutor) { if (x.status !== 'scheduled' || x.started) note = line('warn', 'Not paid yet'); }
    else {
      if (x.pay.status === 'failed') note = line('bad', 'The tutor did not receive it. Check, then tell them again.');
      if (x.pay.status === 'pending') note = line('warn', 'The online payment was not finished');
      acts = [btn('paid', 'Pay the tutor', 'y')];
      if (x.online) acts.push(store().mode === 'demo' && x.pay.status === 'pending' && x.pay.provider === 'chapa'
        ? btn('demopaid', 'Demo only: pretend the provider confirmed it') : btn('online', 'Pay online'));
    }
  }
  return (note ? `<p class="sessmoney">${note}</p>` : '') + (acts.length ? `<div class="row sessacts">${acts.join('')}</div>` : '');
};
const card = (x, { done = false, drop = false } = {}) => `<li class="sesscard${x.status === 'done' ? ' ok' : x.status === 'cancelled' ? ' off' : ''}" data-id="${E(x.id)}">
  <div class="sessdate" aria-hidden="true"><b>${x.at.getDate()}</b><small>${E(STEM.fmt.date(x.at, { month: 'short' }))}</small></div>
  <div class="sessbody">
    <div class="sesstop"><b data-noi18n>${E(x.with || x.subject)}</b>${x.fee ? `<span class="sessfee"><b>${birr(x.fee)}</b> <span>birr</span></span>` : ''}</div>
    <p class="sesswhen">${when(x)} · <span>${+x.minutes} minutes</span></p>
    <p class="sessmeta"><span>${E(x.subject)}</span> · <span>${x.mode === 'in_person' ? 'In person' : 'Online'}</span>${x.child ? ` · <span data-noi18n>${E(x.child)}</span>` : ''}${x.status !== 'scheduled' ? ' ' + D.chip(x.status === 'done' ? 'Done' : 'Cancelled', x.status === 'done' ? 'green' : '') : ''}</p>
    ${x.note ? `<p class="sessnote" data-noi18n>“${E(x.note)}”</p>` : ''}
    ${money(x)}
    ${done || drop ? `<div class="row sessacts">${done ? btn('done', 'It happened') : ''}${drop ? '<button type="button" class="linkbtn" data-a="cancel">Cancel session</button>' : ''}</div>` : ''}
  </div></li>`;

/* ---------- The whole part: what needs sorting out first, then what is coming and what happened ---------- */
const groups = (list, tutor) => {
  if (tutor) {
    // a fee to confirm or to give back is not folded away with the rest
    const owed = list.filter(x => x.status !== 'scheduled' && (x.waiting || x.toReturn));
    return { owed, toMark: list.filter(x => x.status === 'scheduled' && x.started), coming: list.filter(x => x.status === 'scheduled' && !x.started),
      earlier: list.filter(x => x.status !== 'scheduled' && !owed.includes(x)).reverse().slice(0, 10) };
  }
  const owed = list.filter(x => !x.coming && (x.toReturn || x.waiting || (x.payable && (x.status === 'done' || x.started))));
  return { owed, toMark: [], coming: list.filter(x => x.coming), earlier: list.filter(x => x.status === 'done' && !owed.includes(x)).reverse().slice(0, 5) };
};
const section = (box, all, { tutor = false, accepted = [] } = {}) => {
  const list = all.filter(x => !!x.as_tutor === tutor), g = groups(list, tutor);
  const part = (label, rows, opts) => rows.length ? `${label ? `<h4 class="sesslabel">${label}</h4>` : ''}<ul class="sesslist">${rows.map(x => card(x, opts)).join('')}</ul>` : '';
  const none = !g.owed.length && !g.toMark.length && !g.coming.length && !g.earlier.length;
  if (!tutor && none) { box.innerHTML = ''; return; }
  box.innerHTML = `<section class="sess"><div class="sesshead"><h3>Tutoring sessions</h3>${tutor && accepted.length ? `<button type="button" class="btn y sm" data-a="add">${ico('plus')} Set a session</button>` : ''}</div>
    ${tutor && !accepted.length ? '<p class="muted small">Accept a request first, then set its sessions.</p>' : ''}
    ${tutor && none && accepted.length ? '<p class="muted">No sessions yet. Set one for a student you accepted.</p>' : ''}
    ${part('Payments to sort out', g.owed)}${part('Did these happen?', g.toMark, { done: true, drop: true })}${part(tutor || g.owed.length ? 'Coming up' : '', g.coming, { drop: true })}
    ${!tutor && (g.owed.length || g.coming.some(x => x.fee)) ? '<p class="muted small">You pay the tutor yourself and the tutor confirms it here. Supademy holds no money.</p>' : ''}
    ${g.earlier.length ? `<details class="sessold"><summary><span>Earlier</span> <span data-noi18n>(${g.earlier.length})</span></summary>${part('', g.earlier)}</details>` : ''}</section>`;
  wire(box, list, accepted);
};

/* ---------- What the buttons do (the database checks every one again) ---------- */
const act = async (f, said) => { try { await f(); if (said) ui.toast(said); } catch (e) { ui.toast(ui.err(e), 'bad'); } STEM.route({ keepScroll: true }); };
const wire = (box, list, accepted) => box.querySelectorAll('[data-a]').forEach(b => { b.onclick = async () => {
  const a = b.dataset.a;
  if (a === 'add') return form(accepted, '', list);
  const x = list.find(y => y.id === b.closest('[data-id]').dataset.id); if (!x) return;
  const once = (f, said) => { b.disabled = true; return act(f, said); };
  if (a === 'done') return once(() => store().setSession(x.id, 'done'), 'Marked as done.');
  if (a === 'cancel') return (await ui.confirm('Cancel this session? The other side is told.', 'Cancel session', true)) && once(() => store().setSession(x.id, 'cancelled'), 'The session is cancelled.');
  if (a === 'paid') { b.disabled = true; let l = []; try { l = (await store().payWays({ session: x.id })) || []; if (l.length) (await STEM.payKit()).pay({ amount: x.fee, ways: l, to: x.with, send: y => store().sayPaid({ session: x.id, ...y }) }); } catch (e) { ui.toast(ui.err(e), 'bad'); return; } finally { b.disabled = false; } if (l.length) return; }
  if (a === 'paid') return (await ui.confirm(`Did you pay ${birr(x.fee)} birr to ${x.with}? The tutor will be asked to confirm.`, 'Yes, I paid')) && once(() => store().paySession(x.id, 'manual'), 'The tutor has been told.');
  if (a === 'received' || a === 'missing') return once(() => store().answerManualPayment(x.pay.id, a === 'received'), a === 'received' ? 'Marked as received.' : 'The family was told.');
  if (a === 'gaveback') return (await ui.confirm(`Did you give ${birr(x.fee)} birr back to the family?`, 'I gave it back')) && once(() => store().refundPayment(x.pay.id, 'Given back by the tutor'), 'Fee given back');
  if (a === 'demopaid') return once(() => store().demoProviderPaid(x.pay.id), 'Demo payment confirmed');
  if (a === 'online') {
    b.disabled = true;
    try {
      const p = await store().paySession(x.id, 'chapa');
      if (store().mode !== 'demo') { const r = await store().payOnline(p.id); if (r && r.checkout_url) { location.href = r.checkout_url; return; } }
    } catch (e) { ui.toast(ui.err(e), 'bad'); }
    STEM.route({ keepScroll: true });
  }
}; });

// Set a session on one of the accepted requests; the last one for that student fills in the time, length and fee.
const form = (accepted, requestId, list) => {
  if (!accepted.length) return;
  const name = r => [r.learner_name || (r.requester || {}).name || '', r.subject].filter(Boolean).join(' · ');
  const tomorrow = new Date(), last = new Date(); tomorrow.setDate(tomorrow.getDate() + 1); last.setDate(last.getDate() + 179);
  const first = accepted.some(r => r.id === requestId) ? requestId : accepted[0].id;
  const m = ui.modal(`<h3>Set a session</h3><form class="stackform sessform" novalidate>
    ${accepted.length > 1 ? `<label>Learner<select name="request">${accepted.map(r => `<option value="${E(r.id)}" ${r.id === first ? 'selected' : ''} data-noi18n>${E(name(r))}</option>`).join('')}</select></label>` : `<p class="muted" data-noi18n>${E(name(accepted[0]))}</p>`}
    <div class="grid2"><label>Day<input type="date" name="day" min="${ymd(new Date())}" max="${ymd(last)}" value="${ymd(tomorrow)}"></label><label>Time<input type="time" name="time"></label></div>
    <label>Length<select name="minutes"></select></label>
    <label>Fee in birr (optional)<input name="fee" inputmode="decimal" autocomplete="off"></label>
    <p class="muted small">The family pays you directly and you confirm it here. Supademy holds no money.</p>
    <label>Note for the family (optional)<input name="note" maxlength="300"></label>
    <p class="formmsg" role="alert"></p>
    <div class="row end"><button type="button" class="btn ghost c">Close</button><button class="btn y go">Set a session</button></div></form>`);
  const f = m.el.querySelector('.sessform'), F = f.elements, which = () => F.request ? F.request.value : first;
  const likeLast = () => {
    const x = list.filter(s => s.request_id === which() && s.status !== 'cancelled').pop(), mins = x ? +x.minutes : 60;
    F.time.value = x ? hm(x.at) : '16:00';
    F.minutes.innerHTML = [...new Set([...LENGTHS, mins])].sort((a, b) => a - b).map(n => `<option value="${n}" ${n === mins ? 'selected' : ''}>${n} minutes</option>`).join('');
    F.fee.value = x && x.fee ? String(x.fee / 100) : '';
  };
  if (F.request) F.request.onchange = likeLast;
  likeLast();
  m.el.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => {
    e.preventDefault();
    const msg = f.querySelector('.formmsg'), text = F.fee.value.trim().replace(',', '.'), sum = text === '' ? 0 : Number(text), at = new Date(F.day.value + 'T' + F.time.value);
    if (!Number.isFinite(sum) || sum < 0) { msg.textContent = 'Write the fee as a number, or leave it empty.'; return; }
    if (isNaN(at)) { msg.textContent = 'Choose a day and a time.'; return; }
    msg.textContent = ''; f.querySelector('.go').disabled = true;
    try {
      await store().scheduleSession({ request_id: which(), starts_at: at.toISOString(), minutes: +F.minutes.value, fee_minor: Math.round(sum * 100), note: F.note.value.trim() });
      m.close(); ui.toast('The session is set and the family is told.'); STEM.route({ keepScroll: true });
    } catch (er) { msg.textContent = ui.err(er); f.querySelector('.go').disabled = false; }
  };
};

// Loads and draws into a box. A database without sessions yet leaves the box empty.
const mount = async (box, { tutor = false } = {}) => {
  if (!box) return;
  try {
    const list = await load(); if (!list) return;
    const accepted = tutor ? (await store().incomingTutorRequests()).filter(r => r.status === 'accepted') : [];
    section(box, list, { tutor, accepted });
  } catch (e) { box.innerHTML = `<p class="note">${E(ui.err(e))}</p>`; }
};
// One row that opens the place where the sessions live: fees a tutor has to sort out, then this side's next session.
const nextRow = (list, tutor) => {
  const href = tutor ? '#lectures' : '#my/tutors/mine', mine = (list || []).filter(y => !!y.as_tutor === tutor);
  const row = (badge, title, small) => `<a class="sessnext" href="${href}">${badge}<span class="sessbody"><b>${title}</b><small>${small}</small></span><span aria-hidden="true">→</span></a>`;
  const owed = tutor ? groups(mine, true).owed : [], x = mine.find(y => y.coming);
  return (owed.length ? row(`<span class="sessdate warn" aria-hidden="true"><b>${owed.length}</b></span>`, 'Payments to sort out', `<span data-noi18n>${E(owed.map(y => y.with).join(', '))}</span>`) : '')
    + (x ? row(`<span class="sessdate" aria-hidden="true"><b>${x.at.getDate()}</b><small>${E(STEM.fmt.date(x.at, { month: 'short' }))}</small></span>`, 'Next session', `${when(x)} · <span data-noi18n>${E(x.with || x.subject)}</span>`) : '');
};

// Just these sessions, with the buttons for their fees (the tutor's Earnings page).
const cards = (box, rows) => { box.innerHTML = `<ul class="sesslist">${rows.map(x => card(x)).join('')}</ul>`; wire(box, rows, []); };

STEM.sessions = { load, mount, section, form, nextRow, cards, when };
})();
