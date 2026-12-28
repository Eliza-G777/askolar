/* How a tutor is paid (Telebirr, CBE Birr, M-Pesa, a bank, cash), "I have paid" with a payment number, and the earnings, in the data layer.
   LIVE: the database checks every rule (backend/supabase/migrations/*_askolar_pay_ways.sql); before that update the lists are null and the
   pages show the older, simpler way. DEMO: this browser copies the same rules, and no money moves. The screens: pay-ways.js. */
(() => {
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || ''));
const NAMES = STEM.PAY_WAYS = { telebirr: 'Telebirr', cbebirr: 'CBE Birr', mpesa: 'M-Pesa', cbe: 'Commercial Bank of Ethiopia', awash: 'Awash Bank', dashen: 'Dashen Bank', abyssinia: 'Bank of Abyssinia', coop: 'Cooperative Bank of Oromia', bank: 'Another bank', cash: 'Cash' };

/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space, orNull = async p => { try { return await p; } catch (e) { if (missing(e)) return null; throw e; } };
  return {
    myPayWays: () => orNull(rpc('my_pay_ways')),
    savePayWay: w => rpc('save_pay_way', { p_id: w.id || null, p_way: w.way, p_account_name: w.account_name || '', p_account_no: w.account_no || '', p_bank: w.bank || '' }),
    deletePayWay: id => rpc('delete_pay_way', { p_id: id }),
    payWays: ({ course = null, student = null, session = null }) => orNull(rpc('pay_ways', { p_course: course, p_student: student, p_session: session })),
    sayPaid: ({ course = null, student = null, session = null, way = null, ref = '' }) => rpc('say_paid', { p_course: course, p_student: student, p_session: session, p_way: way, p_ref: ref }),
    myEarnings: () => orNull(rpc('my_earnings'))
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const { db, save, uid, nowISO } = s._space, me = () => s._space.me();
  const run = async f => { const v = await f(); save(); return v === undefined ? undefined : JSON.parse(JSON.stringify(v)); };
  const W = () => { const d = db(); d.pay_ways = d.pay_ways || []; return d.pay_ways; }, P = () => { const d = db(); d.payments = d.payments || []; return d.payments; };
  const U = id => db().users.find(u => u.id === id) || {}, prof = id => (db().tutor_profiles || []).find(t => t.user_id === id) || {};
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); }, tutor = () => { const u = need(); if (u.role !== 'tutor' || prof(u.id).status === 'suspended') throw new Error('Only a tutor can set how families pay them'); return u; };
  const guards = kid => (db().guardianships || []).some(g => g.student_id === kid && g.guardian_id === (me() || {}).id && g.status === 'active');
  const isChild = u => u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role);
  const out = w => ({ id: w.id, way: w.way, bank: w.bank, account_name: w.account_name, account_no: w.account_no });
  // the tutor this person may pay now, or nothing
  const toPay = ({ course, student, session }) => { const u = me(); if (!u || !course === !session) return null;
    if (course) { const sid = student || u.id, c = (db().courses || []).find(x => x.id === course && x.published && x.tutor_id), m = (db().course_members || []).find(x => x.course_id === course && x.user_id === sid);
      return c && m && m.status === 'active' && (sid === u.id || guards(sid)) && prof(c.tutor_id).status === 'approved' && (db().course_prices || []).some(p => p.course_id === course) && !P().some(p => p.course_id === course && p.user_id === sid && p.status === 'paid') ? c.tutor_id : null; }
    const x = (db().tutor_sessions || []).find(y => y.id === session), r = x && (db().tutor_requests || []).find(y => y.id === x.request_id);
    return r && x.fee_minor > 0 && x.status !== 'cancelled' && (r.needs_parent ? guards(r.requester_id) && !isChild(u) : r.requester_id === u.id) && prof(r.tutor_id).status !== 'suspended' && !P().some(p => p.session_id === session && p.status === 'paid') ? r.tutor_id : null; };
  const old = { start: s.startCoursePayment.bind(s), claim: s.claimManualPayment.bind(s), session: s.paySession.bind(s), mine: s.myPayments.bind(s), course: s.coursePayments.bind(s), sessions: s.mySessions.bind(s) };
  const extra = p => { const x = P().find(y => y.id === p.id) || {}; return { ...p, way: x.pay_way || '', ref: x.pay_ref || '' }; };
  return {
    myPayWays: () => run(() => W().filter(w => w.tutor_id === need().id).map(out)),
    savePayWay: d => run(() => { const u = tutor(), w = d.way, name = String(d.account_name || '').trim().replace(/\s+/g, ' '), bank = w === 'bank' ? String(d.bank || '').trim() : ''; let no = String(d.account_no || '').replace(/[\s().-]/g, '');
      if (!NAMES[w]) throw new Error('Choose how families pay you');
      if (w === 'bank' && (bank.length < 2 || bank.length > 60)) throw new Error('Write the name of the bank');
      if (w !== 'cash') { if (name.length < 2 || name.length > 80) throw new Error('Write the name on the account');
        if (['telebirr', 'cbebirr', 'mpesa'].includes(w)) { no = no.replace(/^(?:\+?251|0)?([79]\d{8})$/, '0$1'); if (!/^0[79]\d{8}$/.test(no)) throw new Error('Check the phone number. It looks like 09 or 07 and eight more digits.'); }
        else if (!/^\d{6,20}$/.test(no)) throw new Error('Check the account number. Write its digits only.'); }
      const row = { way: w, bank, account_name: w === 'cash' ? '' : name, account_no: w === 'cash' ? '' : no }, mine = W().filter(x => x.tutor_id === u.id);
      if (mine.some(x => x.way === w && x.account_no === row.account_no && x.id !== d.id)) throw new Error('You already added this one');
      if (d.id) { const x = mine.find(y => y.id === d.id); if (!x) throw new Error('This way to pay was not found'); Object.assign(x, row); return x.id; }
      if (mine.length >= 6) throw new Error('You can keep up to 6 ways. Remove one first.');
      const x = { id: uid(), tutor_id: u.id, ...row, created_at: nowISO() }; W().push(x); return x.id; }),
    deletePayWay: id => run(() => { const i = W().findIndex(w => w.id === id && w.tutor_id === need().id); if (i < 0) throw new Error('This way to pay was not found'); W().splice(i, 1); }),
    payWays: q => run(() => { const t = toPay(q); return t ? W().filter(w => w.tutor_id === t).map(out) : []; }),
    sayPaid: q => run(async () => { const u = need(), { course, student = null, session, way } = q, sid = student || u.id, ref = String(q.ref || '').replace(/\s/g, '').toUpperCase(); if (!course === !session) throw new Error('Payment not found');
      if (ref && !/^[A-Z0-9/-]{4,40}$/.test(ref)) throw new Error('Check the payment number. It has only letters and digits.');
      const w = way && W().find(x => x.id === way && x.tutor_id === toPay(q)); if (way && !w) throw new Error('The tutor changed how to pay. Open this page again.');
      if (toPay(q) && P().some(p => p.status === 'pending' && p.provider === 'manual' && p.claimed_at && (course ? p.course_id === course && p.user_id === sid : p.session_id === session))) throw new Error('You already told the tutor you paid. Wait for their answer.');
      // the older rule still decides; a course whose tutor saved a way needs no words of its own
      const price = course && (db().course_prices || []).find(p => p.course_id === course), blank = price && !price.how_to_pay && w; if (blank) price.how_to_pay = '-';
      let id; try { id = (course ? await old.start(course, { student, provider: 'manual' }) : await old.session(session, 'manual')).id; } finally { if (blank) ((db().course_prices || []).find(p => p.course_id === course) || {}).how_to_pay = ''; }
      const p = P().find(x => x.id === id); if (p.payer_id === u.id) Object.assign(p, { pay_way: w ? w.way : '', pay_ref: ref });
      if (course) await old.claim(id); return id; }),
    async myPayments() { return (await old.mine()).map(extra); },
    async coursePayments(id) { const r = await old.course(id); return r && { ...r, rows: r.rows.map(extra) }; },
    async mySessions() { return (await old.sessions()).map(x => x.payment ? { ...x, payment: extra(x.payment) } : x); },
    myEarnings: () => run(async () => { const u = need(); if (u.role !== 'tutor') return null;
      const off = p => !!p.session_id && ((db().tutor_sessions || []).find(x => x.id === p.session_id) || {}).status === 'cancelled', month = t => { const d = new Date(+new Date(t) + 108e5); return d.toISOString().slice(0, 7); };   // Addis Ababa is 3 hours ahead
      const mine = P().filter(p => p.tutor_id === u.id && p.provider !== 'waived'), got = mine.filter(p => p.status === 'paid' && p.provider === 'manual' && !off(p)), waits = mine.filter(p => p.status === 'pending' && p.claimed_at), sum = l => l.reduce((n, p) => n + p.amount_minor, 0);
      const unpaid = ((await old.sessions()) || []).filter(x => x.as_tutor && x.status === 'done' && x.fee_minor > 0 && !(x.payment && (['paid', 'refunded'].includes(x.payment.status) || (x.payment.status === 'pending' && x.payment.claimed_at))));
      const this_ = month(new Date()), [y, m] = this_.split('-').map(Number), months = [5, 4, 3, 2, 1, 0].map(b => new Date(Date.UTC(y, m - 1 - b, 1)).toISOString().slice(0, 7));
      const short = x => { const p = String(x.full_name || x.username || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
      return { received_minor: sum(got), month_minor: sum(got.filter(p => month(p.paid_at) === this_)), online_minor: sum(mine.filter(p => p.status === 'paid' && p.provider === 'chapa' && !off(p))), waiting: waits.length, waiting_minor: sum(waits),
        unpaid: unpaid.length, unpaid_minor: unpaid.reduce((n, x) => n + x.fee_minor, 0), months: months.map(k => ({ month: k, amount_minor: sum(got.filter(p => month(p.paid_at) === k)) })),
        rows: mine.filter(p => ['paid', 'refunded'].includes(p.status) || p.claimed_at).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).slice(0, 500).map(p => ({ id: p.id, course_id: p.course_id, session_id: p.session_id, title: p.course_title, student: U(p.user_id).age_band === 'adult' ? U(p.user_id).full_name : short(U(p.user_id)),
          amount_minor: p.amount_minor, currency: p.currency, provider: p.provider, status: p.status, way: p.pay_way || '', ref: p.pay_ref || '', to_return: off(p) && p.status === 'paid', claimed_at: p.claimed_at || null, paid_at: p.paid_at || null, created_at: p.created_at,
          ref_seen: !!p.pay_ref && mine.some(q => q.id !== p.id && q.pay_ref === p.pay_ref && ['pending', 'paid', 'refunded'].includes(q.status)) })) }; })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
