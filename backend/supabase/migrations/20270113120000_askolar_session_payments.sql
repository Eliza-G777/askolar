-- Askolar, decision D7 (second part): paying a tutoring session's fee. Safe to run again.
-- A session's fee is paid through the payments that courses already use:
--   * "manual": the family pays the tutor directly (mobile money, bank, cash) and says so; the tutor says whether it arrived;
--   * "chapa": online checkout, only once the Askolar team has switched it on; only the server marks it paid.
-- A payment is for a course or for a session, never both. Askolar holds no money and keeps no card, bank or phone details.
-- Course payments behave as before: only their notices and duplicate checks now know a payment can be a session's.

alter table public.payments add column if not exists session_id uuid references public.tutor_sessions on delete set null;
alter table public.payments drop constraint if exists payments_one_thing;
alter table public.payments add constraint payments_one_thing check (course_id is null or session_id is null);
create index if not exists payments_session on public.payments (session_id);
create unique index if not exists payments_session_one_paid on public.payments (session_id) where status = 'paid';
create unique index if not exists payments_session_one_pending on public.payments (session_id) where status = 'pending';

-- Who may read payments is unchanged: the payer, the learner, the learner's parent, the course's staff, the Askolar team.
-- A tutor learns a session's payment state from my_sessions(), which shows no one's details.

insert into public.notification_templates (template, lang, title, body) values
  ('session_fee_claimed',       'en', 'A family says they paid you', '{subject} · {date}. Say whether it arrived.'),
  ('session_fee_claimed',       'am', 'አንድ ቤተሰብ እንደከፈለዎት ገልጿል', '{subject} · {date}። ደርሶዎት እንደሆነ ያረጋግጡ።'),
  ('session_fee_claimed',       'om', 'Maatiin tokko siif kaffaluu himeera', '{subject} · {date}. Si ga''uu isaa mirkaneessi.'),
  ('session_fee_received',      'en', 'Your payment was received', '{subject} · {date}'),
  ('session_fee_received',      'am', 'ክፍያዎ ደርሷል', '{subject} · {date}'),
  ('session_fee_received',      'om', 'Kaffaltiin kee ga''eera', '{subject} · {date}'),
  ('session_fee_missing',       'en', 'The tutor did not receive your payment', '{subject} · {date}. Check how you paid, then tell the tutor.'),
  ('session_fee_missing',       'am', 'አስጠኚው ክፍያዎ አልደረሳቸውም', '{subject} · {date}። እንዴት እንደከፈሉ ያረጋግጡና ለአስጠኚው ይንገሩ።'),
  ('session_fee_missing',       'om', 'Barsiisaan kaffaltii kee hin arganne', '{subject} · {date}. Akkamitti akka kaffalte mirkaneessii barsiisaatti himi.'),
  ('session_fee_tutor_paid',    'en', 'A session was paid for', '{subject} · {date}'),
  ('session_fee_tutor_paid',    'am', 'የአንድ ክፍለ ጊዜ ክፍያ ተከፍሏል', '{subject} · {date}'),
  ('session_fee_tutor_paid',    'om', 'Kaffaltiin yeroo barnootaa kaffalameera', '{subject} · {date}'),
  ('session_fee_return_tutor',  'en', 'Give the fee back', '{subject} · {date} was cancelled after a payment. Give the money back, then mark it given back.'),
  ('session_fee_return_tutor',  'am', 'ክፍያውን ይመልሱ', '{subject} · {date} ከተከፈለ በኋላ ተሰርዟል። ገንዘቡን መልሰው እንደመለሱ ምልክት ያድርጉ።'),
  ('session_fee_return_tutor',  'om', 'Kaffaltii deebisi', '{subject} · {date} erga kaffalamee booda haqameera. Maallaqa deebisiitii akka deebiste mallatteessi.'),
  ('session_fee_return_family', 'en', 'Ask for your fee back', '{subject} · {date} was cancelled. Ask the tutor to give the fee back.'),
  ('session_fee_return_family', 'am', 'ክፍያዎ እንዲመለስ ይጠይቁ', '{subject} · {date} ተሰርዟል። አስጠኚው ክፍያውን እንዲመልሱ ይጠይቁ።'),
  ('session_fee_return_family', 'om', 'Kaffaltiin kee akka deebi''u gaafadhu', '{subject} · {date} haqameera. Barsiisaan kaffaltii akka deebisu gaafadhu.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- Where a payment's notices point: a course's page, or the sessions.
create or replace function public.payment_link(p public.payments, p_for_tutor boolean) returns text
language sql immutable as $$
  select case
    when p.course_id is not null then case when p_for_tutor then '#my/tutors/courses/' else '#tutor-course/' end || p.course_id
    when p.session_id is not null then case when p_for_tutor then '#lectures' else '#my/tutors/mine' end
    else '#my/tutors/payments' end
$$;

-- The words of a session's notice.
create or replace function public.session_notice(p_session uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('subject', left(r.subject, 120), 'date', to_char(s.starts_at at time zone 'Africa/Addis_Ababa', 'DD Mon'))
    from tutor_sessions s join tutor_requests r on r.id = s.request_id where s.id = p_session), jsonb_build_object('subject', '', 'date', ''))
$$;

-- The family pays a session's fee: the person who asked for the tutor, or a child's parent.
create or replace function public.pay_session(p_session uuid, p_provider text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare s tutor_sessions; r tutor_requests; pay payments;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into s from tutor_sessions where id = p_session for update;        -- one payment change at a time per session
  if s.id is not null then select * into r from tutor_requests where id = s.request_id; end if;
  if s.id is null or not coalesce(r.requester_id = auth.uid() or (r.needs_parent and public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid())), false) then
    raise exception 'Session not found';
  end if;
  if s.status = 'cancelled' then raise exception 'That session was cancelled'; end if;
  if s.fee_minor <= 0 then raise exception 'This session has no fee'; end if;
  if p_provider is null or p_provider not in ('manual', 'chapa') or not (to_jsonb(p_provider) in (select jsonb_array_elements(payment_providers()))) then
    raise exception 'That way of paying is not switched on';
  end if;
  if exists (select 1 from payments where session_id = s.id and status = 'paid') then raise exception 'The fee is already paid'; end if;
  select * into pay from payments where session_id = s.id and status = 'pending';
  if pay.id is not null and pay.provider = 'manual' and pay.claimed_at is not null then
    if p_provider <> 'manual' then raise exception 'You already told the tutor you paid. Wait for their answer.'; end if;
    -- "I paid" pressed again: the tutor was already told once
    return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
  end if;
  -- an online payment that was not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where session_id = s.id and status = 'pending';
  insert into payments (session_id, course_title, tutor_id, user_id, payer_id, amount_minor, currency, provider, claimed_at)
    values (s.id, left('Tutoring: ' || r.subject || ' · ' || to_char(s.starts_at at time zone 'Africa/Addis_Ababa', 'DD Mon'), 200),
            r.tutor_id, r.requester_id, auth.uid(), s.fee_minor, s.currency, p_provider, case when p_provider = 'manual' then now() end)
    returning * into pay;
  if p_provider = 'manual' then
    perform notify_t(r.tutor_id, 'payment.claimed', 'session_fee_claimed', public.session_notice(s.id), '#lectures');
  end if;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- Manual: the family says they paid (courses start a payment first; a session's is claimed when it is made).
create or replace function public.claim_manual_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and payer_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  if pay.session_id is not null and pay.claimed_at is not null then return; end if;
  update payments set claimed_at = now(), updated_at = now() where id = pay.id;
  perform notify(pay.tutor_id, 'payment.claimed', 'A family says they paid you', pay.course_title, public.payment_link(pay, true));
end $$;

-- Manual: the tutor says yes (they received it) or no (they did not).
create or replace function public.answer_manual_payment(p_payment uuid, p_received boolean) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments; words jsonb; gone boolean;
begin
  select * into pay from payments where id = p_payment and tutor_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null or not tutor_not_paused() then raise exception 'Payment not found'; end if;
  words := public.session_notice(pay.session_id);
  gone := exists (select 1 from tutor_sessions where id = pay.session_id and status = 'cancelled');
  if coalesce(p_received, false) then
    update payments set status = 'paid', paid_at = now(), confirmed_by = auth.uid(), updated_at = now() where id = pay.id;
    if pay.session_id is not null then
      perform notify_t(pay.payer_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
      if pay.user_id is distinct from pay.payer_id then
        perform notify_t(pay.user_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
      end if;
    else
      perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, public.payment_link(pay, false));
      if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, public.payment_link(pay, false)); end if;
    end if;
    perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'manual', 'amount_minor', pay.amount_minor), null);
  else
    update payments set status = 'failed', note = 'The tutor did not receive it', updated_at = now() where id = pay.id;
    if pay.session_id is not null then
      perform notify_t(pay.payer_id, 'payment.failed', 'session_fee_missing', words, public.payment_link(pay, false));
    else
      perform notify(pay.payer_id, 'payment.failed', 'The tutor did not receive your payment', pay.course_title, public.payment_link(pay, false));
    end if;
  end if;
end $$;

-- Online: only the server, after asking the provider itself, says what happened to a payment.
create or replace function public.record_payment_result(p_tx_ref text, p_paid boolean, p_provider_ref text default '', p_amount_minor int default null, p_currency text default 'ETB') returns text
language plpgsql security definer set search_path = public as $$
declare pay payments; words jsonb; gone boolean;
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' and auth.uid() is not null then raise exception 'Not allowed'; end if;
  select * into pay from payments where tx_ref = p_tx_ref and provider = 'chapa' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  if pay.status in ('paid', 'refunded') then return pay.status; end if;                 -- the same news twice changes nothing
  if not coalesce(p_paid, false) then
    if pay.status = 'pending' then update payments set status = 'failed', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id; end if;
    return 'failed';
  end if;
  if p_amount_minor is distinct from pay.amount_minor or coalesce(p_currency, 'ETB') <> pay.currency then
    update payments set status = 'failed', note = 'The amount paid did not match the fee', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    perform audit('payment.mismatch', 'payment', pay.id::text, jsonb_build_object('expected', pay.amount_minor, 'got', p_amount_minor), null);
    return 'failed';
  end if;
  if exists (select 1 from payments q where q.status = 'paid' and q.id <> pay.id
              and case when pay.session_id is not null then q.session_id = pay.session_id else q.course_id = pay.course_id and q.user_id = pay.user_id end) then
    perform audit('payment.duplicate', 'payment', pay.id::text, jsonb_build_object('amount_minor', pay.amount_minor), null);   -- paid twice: the Askolar team returns one
    update payments set note = 'Paid twice: to be returned', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    return pay.status;
  end if;
  gone := exists (select 1 from tutor_sessions where id = pay.session_id and status = 'cancelled');
  update payments set status = 'paid', paid_at = now(), provider_ref = left(coalesce(p_provider_ref, ''), 200),
         note = case when gone then 'The session was cancelled: to be returned' else note end, updated_at = now() where id = pay.id;
  update payments q set status = 'cancelled', updated_at = now() where q.status = 'pending' and q.id <> pay.id     -- the family paid: nothing else is waiting
     and case when pay.session_id is not null then q.session_id = pay.session_id else q.course_id = pay.course_id and q.user_id = pay.user_id end;
  if pay.session_id is not null then
    words := public.session_notice(pay.session_id);
    perform notify_t(pay.payer_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
    if pay.user_id is distinct from pay.payer_id then
      perform notify_t(pay.user_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
    end if;
    perform notify_t(pay.tutor_id, 'payment.paid', 'session_fee_tutor_paid', words, public.payment_link(pay, true));
  else
    perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, public.payment_link(pay, false));
    if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, public.payment_link(pay, false)); end if;
    perform notify(pay.tutor_id, 'payment.paid', 'A place in your course was paid for', pay.course_title, public.payment_link(pay, true));
  end if;
  perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'chapa', 'amount_minor', pay.amount_minor), null);
  return 'paid';
end $$;

-- A cancelled session: an unfinished online checkout is dropped. A direct payment the family reported stays, so the tutor
-- can answer it; money already received is to be given back, and both sides are told.
create or replace function public.session_payment_close() returns trigger
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  if new.status = 'cancelled' and old.status is distinct from 'cancelled' then
    update payments set status = 'cancelled', updated_at = now()
     where session_id = new.id and status = 'pending' and not (provider = 'manual' and claimed_at is not null);
    select * into pay from payments where session_id = new.id and status in ('paid', 'pending') order by (status = 'paid') desc limit 1;
    if pay.id is not null then
      perform notify_t(pay.tutor_id, 'payment.return', 'session_fee_return_tutor', public.session_notice(new.id), '#lectures');
      perform notify_t(pay.payer_id, 'payment.return', 'session_fee_return_family', public.session_notice(new.id), '#my/tutors/mine');
    end if;
  end if;
  return new;
end $$;
drop trigger if exists tutor_session_payment_close on public.tutor_sessions;
create trigger tutor_session_payment_close after update of status on public.tutor_sessions for each row execute function public.session_payment_close();

-- The timetable of the person asking, now with each session's payment and whether online checkout is on.
create or replace function public.my_sessions() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.item order by x.starts_at), '[]'::jsonb) from (
    select s.starts_at, jsonb_build_object(
        'id', s.id, 'request_id', r.id, 'subject', r.subject, 'mode', r.mode,
        'starts_at', s.starts_at, 'minutes', s.minutes, 'fee_minor', s.fee_minor, 'currency', s.currency, 'status', s.status, 'note', s.note,
        'as_tutor', r.tutor_id = auth.uid(),
        -- each side sees the other's short name (a child's is first name and initial)
        'with', case when r.tutor_id = auth.uid() then public.display_name(r.requester_id) else public.display_name(r.tutor_id) end,
        'child', case when r.needs_parent and r.requester_id <> auth.uid() and r.tutor_id <> auth.uid() then public.display_name(r.requester_id) end,
        'payment', (select jsonb_build_object('id', p.id, 'status', p.status, 'provider', p.provider, 'claimed_at', p.claimed_at)
                      from payments p where p.session_id = s.id order by (p.status = 'paid') desc, (p.status = 'pending') desc, p.created_at desc limit 1),
        'online', o.online) as item
      from tutor_requests r join tutor_sessions s on s.request_id = r.id
     cross join (select public.payment_providers() ? 'chapa' as online) o
     where auth.uid() is not null and s.starts_at > now() - interval '60 days'
       and (   r.requester_id = auth.uid()
            or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
            or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))
     order by s.starts_at limit 200) x
$$;

revoke execute on function public.payment_link(public.payments, boolean), public.session_notice(uuid), public.session_payment_close() from public, anon, authenticated;
revoke execute on function public.pay_session(uuid, text) from public, anon;
grant execute on function public.pay_session(uuid, text) to authenticated, service_role;
revoke execute on function public.record_payment_result(text, boolean, text, int, text) from public, anon, authenticated;
grant execute on function public.record_payment_result(text, boolean, text, int, text) to service_role;

notify pgrst, 'reload schema';
