/* Fees and payments for tutor courses (phase 14, v3.1). LIVE: the database decides who has paid and what a fee closes, see
   backend/supabase/migrations/*_askolar_payments.sql; online checkout goes through the Netlify function /api/pay, which asks the
   payment provider itself before the database is told "paid". DEMO: this browser copies the same rules, and says it is a demo:
   no money moves, and the "online" way is a stand-in that a person confirms by hand. */
(() => {
/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space;
  const missing = e => /PGRST202|does not exist|schema cache/i.test((e && (e.message || e.code)) || '');
  const list = async (p, empty = []) => { try { return (await p) || empty; } catch (e) { if (missing(e)) return empty; throw e; } };
  return {
    setCoursePrice: (id, amountMinor, howToPay = '') => rpc('set_course_price', { p_course: id, p_amount_minor: amountMinor || 0, p_how_to_pay: howToPay }),
    async coursePaymentInfo(id, student = null) { try { return await rpc('course_payment_info', { p_course: id, p_student: student }); } catch (e) { if (missing(e)) return { free: true }; throw e; } },
    startCoursePayment: (id, { student = null, provider = 'manual' } = {}) => rpc('start_course_payment', { p_course: id, p_student: student, p_provider: provider }),
    claimManualPayment: id => rpc('claim_manual_payment', { p_payment: id }),
    answerManualPayment: (id, received) => rpc('answer_manual_payment', { p_payment: id, p_received: !!received }),
    cancelCoursePayment: id => rpc('cancel_course_payment', { p_payment: id }),
    waiveCourseFee: (id, userId) => rpc('waive_course_fee', { p_course: id, p_user: userId }),
    refundPayment: (id, reason = '') => rpc('refund_payment', { p_payment: id, p_reason: reason }),
    myPayments: () => list(rpc('my_payments')),
    coursePayments: id => list(rpc('course_payments', { p_course: id }), null),
    paymentProviders: () => list(rpc('payment_providers'), ['manual']),
    setPaymentsSetting: chapa => rpc('set_payments_setting', { p_chapa: !!chapa }),
    // online checkout: the server makes the payment page and, after the provider says so, tells the database
    async payOnline(paymentId) { const tok = await s.accessToken(); return STEM.callApi('/api/pay', { action: 'checkout', payment_id: paymentId }, tok, 'Online payment'); }
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, db = () => S.db(), me = () => S.me(), { save, uid, nowISO } = S;
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const T = () => { const d = db(); d.course_prices = d.course_prices || []; d.payments = d.payments || []; return d; };
  const run = f => { try { const v = f(T()); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const audit = (action, target, details) => STEM.demoAudit && STEM.demoAudit(action, 'payment', target, details, null);
  const U = id => (db().users || []).find(u => u.id === id) || {};
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); };
  const guards = (sid, gid = (me() || {}).id) => (db().guardianships || []).some(g => g.student_id === sid && g.guardian_id === gid && g.status === 'active');
  const short = u => { const p = String(u.full_name || u.username || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
  const nameOf = u => me() && (u.id === me().id || me().role === 'admin' || guards(u.id) || u.age_band === 'adult') ? u.full_name || u.username : short(u);
  const course = id => (db().courses || []).find(c => c.id === id && c.tutor_id);
  const isOpen = c => !!c && c.published && ((db().tutor_profiles || []).find(t => t.user_id === c.tutor_id) || {}).status === 'approved' && U(c.tutor_id).role === 'tutor';
  const paused = id => ((db().tutor_profiles || []).find(t => t.user_id === id) || {}).status === 'suspended';
  const mine = c => !!c && me() && c.tutor_id === me().id && me().role === 'tutor' && !paused(me().id);
  const price = id => T().course_prices.find(p => p.course_id === id);
  const feeMet = (id, user) => !price(id) || T().payments.some(p => p.course_id === id && p.user_id === user && p.status === 'paid');
  const place = (id, user) => (db().course_members || []).find(m => m.course_id === id && m.user_id === user);
  const providers = () => ['manual'].concat(db().payments_chapa ? ['chapa'] : []);
  const row = p => ({ id: p.id, course_id: p.course_id, course_title: p.course_title, student: nameOf(U(p.user_id)), amount_minor: p.amount_minor, currency: p.currency, provider: p.provider, status: p.status,
    claimed_at: p.claimed_at || null, paid_at: p.paid_at || null, created_at: p.created_at, mine: p.payer_id === (me() || {}).id });
  const pay = id => T().payments.find(p => p.id === id);
  // where a payment's notices point, and what else is waiting for the same thing: a course place, or one session
  const linkOf = p => p.session_id ? '#my/tutors/mine' : '#tutor-course/' + p.course_id;
  const sameThing = (a, b) => a.session_id ? a.session_id === b.session_id : a.course_id === b.course_id && a.user_id === b.user_id;
  const paid = (p, how) => { Object.assign(p, { status: 'paid', paid_at: nowISO(), updated_at: nowISO() });
    notify(p.payer_id, 'payment.paid', 'Your payment was received', p.course_title, linkOf(p));
    if (p.user_id !== p.payer_id) notify(p.user_id, 'payment.paid', p.session_id ? 'Your payment was received' : 'Your place is paid for', p.course_title, linkOf(p));
    audit('payment.paid', p.id, { provider: how, amount_minor: p.amount_minor }); };

  const base = { tutorCourses: s.tutorCourses.bind(s), tutorCoursePage: s.tutorCoursePage.bind(s), myTutorCourses: s.myTutorCourses.bind(s), myCoursePlaces: s.myCoursePlaces.bind(s),
    tutorCoursePeople: s.tutorCoursePeople.bind(s), deleteCourse: s.deleteCourse.bind(s), setCoursePlace: s.setCoursePlace.bind(s) };
  const withPrice = c => { if (!c) return c; const p = price(c.id); return { ...c, price: p ? { amount_minor: p.amount_minor, currency: p.currency } : null }; };
  return {
    // the same course cards, now with their fee
    tutorCourses: async u => (await base.tutorCourses(u)).map(withPrice),
    tutorCoursePage: async id => withPrice(await base.tutorCoursePage(id)),
    myTutorCourses: async () => (await base.myTutorCourses()).map(c => ({ ...withPrice(c), to_confirm: T().payments.filter(p => p.course_id === c.id && p.status === 'pending' && p.provider === 'manual' && p.claimed_at).length })),
    myCoursePlaces: async () => (await base.myCoursePlaces()).map(c => ({ ...withPrice(c), fee_met: feeMet(c.id, c.user_id) })),
    async tutorCoursePeople(id) { const l = await base.tutorCoursePeople(id); return l.map(p => ({ ...p, fee_met: feeMet(id, p.user_id), pending_payment: (T().payments.find(x => x.course_id === id && x.user_id === p.user_id && x.status === 'pending') || {}).id || null })); },
    setCoursePrice: (id, amountMinor, howToPay = '') => run(d => { const c = course(id); if (!mine(c)) throw new Error('Course not found'); if (!isOpen(c)) throw new Error('You can set a fee once the Supademy team lists your tutor profile');
      if (!amountMinor) { d.course_prices = d.course_prices.filter(p => p.course_id !== id); audit('tutor.course.price', id, { free: true }); return; }
      if (amountMinor < 100 || amountMinor > 100000000) throw new Error('A fee is between 1 and 1,000,000 birr');
      const p = price(id), first = !p; if (p) Object.assign(p, { amount_minor: amountMinor, how_to_pay: String(howToPay || '').trim().slice(0, 500), updated_at: nowISO() });
      else d.course_prices.push({ course_id: id, amount_minor: amountMinor, currency: 'ETB', how_to_pay: String(howToPay || '').trim().slice(0, 500), updated_at: nowISO() });
      // places that are open when a fee is first set stay open
      if (first) (db().course_members || []).filter(m => m.course_id === id && m.status === 'active' && !feeMet(id, m.user_id) ).forEach(m => d.payments.push({ id: uid(), course_id: id, course_title: c.title, tutor_id: c.tutor_id, user_id: m.user_id, payer_id: c.tutor_id, amount_minor: 0, currency: 'ETB', provider: 'waived', status: 'paid', tx_ref: 'ask-' + uid(), paid_at: nowISO(), confirmed_by: c.tutor_id, note: 'Had a place before the fee was set', created_at: nowISO(), updated_at: nowISO() }));
      audit('tutor.course.price', id, { amount_minor: amountMinor }); }),
    coursePaymentInfo: (id, student = null) => run(d => { const u = need(), sid = student || u.id; if (!(sid === u.id || guards(sid))) return null;
      const pr = price(id); if (!pr) return { free: true }; const m = place(id, sid), met = feeMet(id, sid);
      const last = d.payments.filter(p => p.course_id === id && p.user_id === sid).sort((a, b) => (b.status === 'paid') - (a.status === 'paid') || (b.status === 'pending') - (a.status === 'pending') || String(b.created_at).localeCompare(String(a.created_at)))[0];
      return { free: false, amount_minor: pr.amount_minor, currency: pr.currency, fee_met: met, place: m && m.status, providers: providers(), how_to_pay: m && m.status === 'active' && !met ? pr.how_to_pay : '',
        payment: last ? { id: last.id, status: last.status, provider: last.provider, amount_minor: last.amount_minor, claimed_at: last.claimed_at || null, paid_at: last.paid_at || null, tx_ref: last.status === 'pending' ? last.tx_ref : undefined } : null }; }),
    startCoursePayment: (id, { student = null, provider = 'manual' } = {}) => run(d => { const u = need(), sid = student || u.id, c = course(id), pr = price(id);
      if (sid !== u.id && !guards(sid)) throw new Error('You can pay only for yourself or a child linked to your account');
      if (!providers().includes(provider)) throw new Error('That way of paying is not switched on');
      if (!c || !c.published || !pr) throw new Error('This course has no fee');
      const m = place(id, sid); if (!m || m.status !== 'active') throw new Error('The tutor has to give a place first');
      if (!isOpen(c)) throw new Error('This course is not open'); if (feeMet(id, sid)) throw new Error('The fee is already paid');
      if (provider === 'manual' && !pr.how_to_pay) throw new Error('The tutor has not said how to pay them yet. Ask the tutor.');
      d.payments.filter(p => p.course_id === id && p.user_id === sid && p.status === 'pending').forEach(p => { p.status = 'cancelled'; p.updated_at = nowISO(); });
      const p = { id: uid(), course_id: id, course_title: c.title, tutor_id: c.tutor_id, user_id: sid, payer_id: u.id, amount_minor: pr.amount_minor, currency: pr.currency, provider, status: 'pending', tx_ref: 'ask-' + uid(), claimed_at: null, paid_at: null, note: '', created_at: nowISO(), updated_at: nowISO() };
      d.payments.push(p); return { id: p.id, tx_ref: p.tx_ref, amount_minor: p.amount_minor, currency: p.currency, provider }; }),
    claimManualPayment: id => run(() => { const p = pay(id); if (!p || p.payer_id !== need().id || p.provider !== 'manual' || p.status !== 'pending') throw new Error('Payment not found');
      if (p.session_id && p.claimed_at) return;
      p.claimed_at = nowISO(); p.updated_at = nowISO(); notify(p.tutor_id, 'payment.claimed', 'A family says they paid you', p.course_title, p.session_id ? '#lectures' : '#my/tutors/courses/' + p.course_id); }),
    answerManualPayment: (id, received) => run(() => { const p = pay(id); if (!p || p.tutor_id !== need().id || p.provider !== 'manual' || p.status !== 'pending' || paused(me().id)) throw new Error('Payment not found');
      if (received) { p.confirmed_by = me().id; paid(p, 'manual'); } else { Object.assign(p, { status: 'failed', note: 'The tutor did not receive it', updated_at: nowISO() }); notify(p.payer_id, 'payment.failed', 'The tutor did not receive your payment', p.course_title, linkOf(p)); } }),
    cancelCoursePayment: id => run(() => { const p = pay(id); if (!p || p.payer_id !== need().id || p.status !== 'pending') throw new Error('Payment not found'); Object.assign(p, { status: 'cancelled', updated_at: nowISO() }); }),
    waiveCourseFee: (id, userId) => run(d => { const c = course(id); if (!mine(c)) throw new Error('Course not found'); const m = place(id, userId);
      if (!m || m.status !== 'active') throw new Error('This student has no place'); if (feeMet(id, userId)) throw new Error('Nothing to waive');
      d.payments.filter(p => p.course_id === id && p.user_id === userId && p.status === 'pending').forEach(p => { p.status = 'cancelled'; });
      d.payments.push({ id: uid(), course_id: id, course_title: c.title, tutor_id: c.tutor_id, user_id: userId, payer_id: me().id, amount_minor: 0, currency: 'ETB', provider: 'waived', status: 'paid', tx_ref: 'ask-' + uid(), paid_at: nowISO(), confirmed_by: me().id, note: 'The tutor waived the fee', created_at: nowISO(), updated_at: nowISO() });
      notify(userId, 'payment.paid', 'The tutor opened your place without a fee', c.title, '#tutor-course/' + c.id); audit('payment.waived', id, { user: userId }); }),
    refundPayment: (id, reason = '') => run(() => { const p = pay(id), team = need().role === 'admin';
      if (!p || p.status !== 'paid' || !(team || (p.tutor_id === me().id && ['manual', 'waived'].includes(p.provider) && !paused(me().id)))) throw new Error('Payment not found');
      Object.assign(p, { status: 'refunded', note: String(reason || '').trim().slice(0, 500), updated_at: nowISO() });
      notify(p.payer_id, 'payment.refunded', p.provider === 'waived' ? 'The tutor ended your free place' : 'Your payment was marked as given back', p.course_title, '#my/tutors/payments'); audit('payment.refunded', id, { provider: p.provider }); }),
    myPayments: () => run(d => { const u = need(); return d.payments.filter(p => p.payer_id === u.id || p.user_id === u.id || guards(p.user_id)).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).map(row); }),
    coursePayments: id => run(d => { const c = course(id); if (!mine(c) && !(me() && me().role === 'admin' && c)) return null;
      const all = d.payments.filter(p => p.course_id === id).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at)));
      return { fee: price(id) ? { amount_minor: price(id).amount_minor, how_to_pay: price(id).how_to_pay } : null, received_minor: all.filter(p => p.status === 'paid').reduce((n, p) => n + p.amount_minor, 0), paid: all.filter(p => p.status === 'paid' && p.provider !== 'waived').length,
        rows: all.map(p => ({ id: p.id, student: nameOf(U(p.user_id)), user_id: p.user_id, amount_minor: p.amount_minor, provider: p.provider, status: p.status, claimed_at: p.claimed_at || null, paid_at: p.paid_at || null, created_at: p.created_at, note: p.note || '' })) }; }),
    paymentProviders: () => Promise.resolve(providers()),
    setPaymentsSetting: chapa => run(d => { if (need().role !== 'admin') throw new Error('Only the Supademy team can change this'); d.payments_chapa = !!chapa; audit('payments.setting', 'payments', { chapa: !!chapa }); }),
    // Demo only: stands in for the payment provider telling the server a payment went through. No money moves.
    demoProviderPaid: id => run(() => { const p = pay(id); if (!p || p.provider !== 'chapa' || p.payer_id !== need().id) throw new Error('Payment not found');
      if (p.status === 'paid') return; p.status = 'pending'; paid(p, 'chapa'); T().payments.filter(x => sameThing(p, x) && x.status === 'pending' && x.id !== p.id).forEach(x => { x.status = 'cancelled'; }); }),
    payOnline: async () => { throw new Error('Online payment is not available in the demo. Use "Confirm (demo)" instead.'); },
    async deleteCourse(id) { await base.deleteCourse(id); return run(d => { d.course_prices = d.course_prices.filter(p => p.course_id !== id); }); }
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
