-- =====================================================================
-- Askolar: Telebirr and the other ways to pay a tutor, and what a tutor earned. Safe to run again.
-- Needs 20270201120000_askolar_tutor_match.sql and everything before it.
--
--  • A tutor saves once how families pay them: Telebirr, CBE Birr, M-Pesa, a bank account or cash. It counts for every
--    course and every session. The words written with a course's fee ("how to pay") still work, and may be left empty.
--  • These are the tutor's own account details, so they are not public. Only someone with a fee to pay that tutor right now
--    sees them: the student with a place or their linked parent, and for a child's session the parent, not the child.
--  • "I have paid" may carry the way used and the payment number from the bank's or Telebirr's message, so the tutor finds the
--    money quickly. A number that was already used for another payment to the same tutor is marked for the tutor.
--  • As before, Askolar holds no money and moves none, and the tutor alone says whether the money arrived.
--  • A change of these details is written to the audit list, without the number, and the tutor is told.
-- =====================================================================

-- ---------- How a tutor is paid ----------
create table if not exists public.tutor_pay_ways (
  id           uuid primary key default gen_random_uuid(),
  tutor_id     uuid not null references public.profiles on delete cascade,
  way          text not null check (way in ('telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash')),
  bank         text not null default '' check (length(bank) <= 60),                 -- the bank's name, for 'bank' only
  account_name text not null default '' check (length(account_name) <= 80),         -- the name a family sees before it sends
  account_no   text not null default '' check (account_no ~ '^[0-9]{0,20}$'),
  created_at   timestamptz not null default clock_timestamp(),
  updated_at   timestamptz not null default now()
);
create unique index if not exists tutor_pay_ways_once on public.tutor_pay_ways (tutor_id, way, account_no);
drop trigger if exists tutor_pay_ways_touch on public.tutor_pay_ways;
create trigger tutor_pay_ways_touch before update on public.tutor_pay_ways for each row execute function public.touch_updated_at();
alter table public.tutor_pay_ways enable row level security;
drop policy if exists "tutor pay ways own" on public.tutor_pay_ways;
create policy "tutor pay ways own" on public.tutor_pay_ways for select to authenticated using (tutor_id = (select auth.uid()));
revoke all on public.tutor_pay_ways from anon, authenticated;       -- every change goes through the functions below
grant select on public.tutor_pay_ways to authenticated;
grant all on public.tutor_pay_ways to service_role;

alter table public.payments add column if not exists pay_way text not null default '' check (length(pay_way) <= 20);
alter table public.payments add column if not exists pay_ref text not null default '' check (length(pay_ref) <= 40);
create index if not exists payments_tutor on public.payments (tutor_id, created_at desc);
create index if not exists payments_ref on public.payments (tutor_id, pay_ref) where pay_ref <> '';

insert into public.notification_templates (template, lang, title, body) values
  ('pay_ways_changed', 'en', 'How families pay you was changed', 'If this was not you, change your password now and check the numbers.'),
  ('pay_ways_changed', 'am', 'ቤተሰቦች ለእርስዎ የሚከፍሉበት መንገድ ተቀይሯል', 'እርስዎ ካልቀየሩት አሁኑኑ የይለፍ ቃልዎን ይቀይሩና ቁጥሮቹን ያረጋግጡ።'),
  ('pay_ways_changed', 'om', 'Karaan maatiin ittiin siif kaffalan jijjiirameera', 'Yoo si hin taane ta''e, amma jecha icciitii kee jijjiiriitii lakkoofsota mirkaneessi.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

create or replace function public.pay_ways_of(p_tutor uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'way', w.way, 'bank', w.bank, 'account_name', w.account_name, 'account_no', w.account_no) order by w.created_at, w.id), '[]'::jsonb)
  from tutor_pay_ways w where w.tutor_id = p_tutor
$$;

create or replace function public.my_pay_ways() returns jsonb
language sql stable security definer set search_path = public as $$ select public.pay_ways_of(auth.uid()) $$;

create or replace function public.save_pay_way(p_id uuid, p_way text, p_account_name text default '', p_account_no text default '', p_bank text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare no text := regexp_replace(coalesce(p_account_no, ''), '[\s().-]', '', 'g'); nm text := trim(regexp_replace(coalesce(p_account_name, ''), '\s+', ' ', 'g'));
  bk text := trim(coalesce(p_bank, '')); w text := coalesce(p_way, ''); got uuid;
begin
  if not tutor_not_paused() then raise exception 'Only a tutor can set how families pay them'; end if;
  if w not in ('telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash') then raise exception 'Choose how families pay you'; end if;
  if w <> 'bank' then bk := ''; elsif length(bk) not between 2 and 60 then raise exception 'Write the name of the bank'; end if;
  if w = 'cash' then no := ''; nm := '';
  else
    if length(nm) not between 2 and 80 then raise exception 'Write the name on the account'; end if;
    if w in ('telebirr', 'cbebirr', 'mpesa') then
      no := regexp_replace(no, '^(\+?251|0)?([79][0-9]{8})$', '0\2');
      if no !~ '^0[79][0-9]{8}$' then raise exception 'Check the phone number. It looks like 09 or 07 and eight more digits.'; end if;
    elsif no !~ '^[0-9]{6,20}$' then raise exception 'Check the account number. Write its digits only.'; end if;
  end if;
  perform pg_advisory_xact_lock(hashtext('pay-ways-' || auth.uid()::text));
  if exists (select 1 from tutor_pay_ways where tutor_id = auth.uid() and way = w and account_no = no and id is distinct from p_id) then raise exception 'You already added this one'; end if;
  if p_id is null then
    if (select count(*) from tutor_pay_ways where tutor_id = auth.uid()) >= 6 then raise exception 'You can keep up to 6 ways. Remove one first.'; end if;
    insert into tutor_pay_ways (tutor_id, way, bank, account_name, account_no) values (auth.uid(), w, bk, nm, no) returning id into got;
  else
    update tutor_pay_ways set way = w, bank = bk, account_name = nm, account_no = no where id = p_id and tutor_id = auth.uid() returning id into got;
    if got is null then raise exception 'This way to pay was not found'; end if;
  end if;
  perform audit('tutor.pay_way.saved', 'tutor', auth.uid()::text, jsonb_build_object('way', w), null);
  perform notify_t(auth.uid(), 'payment.ways', 'pay_ways_changed', '{}'::jsonb, '#my/tutors/payments');
  return got;
end $$;

create or replace function public.delete_pay_way(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare w text;
begin
  delete from tutor_pay_ways where id = p_id and tutor_id = auth.uid() returning way into w;
  if w is null then raise exception 'This way to pay was not found'; end if;
  perform audit('tutor.pay_way.removed', 'tutor', auth.uid()::text, jsonb_build_object('way', w), null);
end $$;

-- ---------- What a family with a fee to pay sees ----------
-- The tutor this person may pay now for this course place or this session; null when there is nothing for them to pay.
create or replace function public.tutor_to_pay(p_course uuid, p_student uuid, p_session uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null or (p_course is null) = (p_session is null) then null
    when p_course is not null then (
      select c.tutor_id from courses c join course_prices x on x.course_id = c.id
        join course_members m on m.course_id = c.id and m.user_id = coalesce(p_student, auth.uid()) and m.status = 'active'
      where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
        and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id)) and not public.course_fee_met(c.id, m.user_id))
    else (
      select r.tutor_id from tutor_sessions s join tutor_requests r on r.id = s.request_id
      where s.id = p_session and s.fee_minor > 0 and s.status <> 'cancelled'
        and case when r.needs_parent then public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid()) else r.requester_id = auth.uid() end
        and not exists (select 1 from tutor_profiles t where t.user_id = r.tutor_id and t.status = 'suspended')
        and not exists (select 1 from payments p where p.session_id = s.id and p.status = 'paid')) end
$$;

create or replace function public.pay_ways(p_course uuid default null, p_student uuid default null, p_session uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select public.pay_ways_of(public.tutor_to_pay(p_course, p_student, p_session))
$$;

-- As before; but a tutor who saved a way to be paid no longer has to write it with every fee
create or replace function public.start_course_payment(p_course uuid, p_student uuid default null, p_provider text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); c courses; pr course_prices; m course_members; pay payments;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if s <> auth.uid() and not is_guardian_of(s) then raise exception 'You can pay only for yourself or a child linked to your account'; end if;
  if p_provider not in ('manual', 'chapa') or not (to_jsonb(p_provider) in (select jsonb_array_elements(payment_providers()))) then
    raise exception 'That way of paying is not switched on';
  end if;
  perform pg_advisory_xact_lock(hashtext('course-pay-' || p_course::text || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into pr from course_prices where course_id = p_course;
  select * into m from course_members where course_id = p_course and user_id = s;
  if c.id is null or pr.course_id is null then raise exception 'This course has no fee'; end if;
  if m.status is distinct from 'active' then raise exception 'The tutor has to give a place first'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'This course is not open'; end if;
  if course_fee_met(p_course, s) then raise exception 'The fee is already paid'; end if;
  if p_provider = 'manual' and pr.how_to_pay = '' and not exists (select 1 from tutor_pay_ways where tutor_id = c.tutor_id) then
    raise exception 'The tutor has not said how to pay them yet. Ask the tutor.';
  end if;
  -- a payment that was started but not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = s and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider)
    values (c.id, c.title, c.tutor_id, s, auth.uid(), pr.amount_minor, p_provider) returning * into pay;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- "I have paid", in one step, with the way used and the payment number. All the older rules of paying still decide.
create or replace function public.say_paid(p_course uuid default null, p_student uuid default null, p_session uuid default null, p_way uuid default null, p_ref text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); ref text := upper(regexp_replace(coalesce(p_ref, ''), '\s', '', 'g')); w text := ''; got uuid; told constant text := 'You already told the tutor you paid. Wait for their answer.';
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if (p_course is null) = (p_session is null) then raise exception 'Payment not found'; end if;
  if ref <> '' and ref !~ '^[A-Z0-9/-]{4,40}$' then raise exception 'Check the payment number. It has only letters and digits.'; end if;
  if p_way is not null then
    select way into w from tutor_pay_ways where id = p_way and tutor_id = tutor_to_pay(p_course, p_student, p_session);
    if w is null then raise exception 'The tutor changed how to pay. Open this page again.'; end if;
  end if;
  if p_course is not null then
    perform pg_advisory_xact_lock(hashtext('course-pay-' || p_course::text || s::text));
    if (s = auth.uid() or is_guardian_of(s)) and exists (select 1 from payments where course_id = p_course and user_id = s and status = 'pending' and provider = 'manual' and claimed_at is not null) then raise exception '%', told; end if;
    got := (start_course_payment(p_course, p_student, 'manual')->>'id')::uuid;
    update payments set pay_way = w, pay_ref = ref where id = got;
    perform claim_manual_payment(got);
  else
    perform 1 from tutor_sessions where id = p_session for update;
    if tutor_to_pay(null, null, p_session) is not null and exists (select 1 from payments where session_id = p_session and status = 'pending' and provider = 'manual' and claimed_at is not null) then raise exception '%', told; end if;
    got := (pay_session(p_session, 'manual')->>'id')::uuid;
    update payments set pay_way = w, pay_ref = ref where id = got and payer_id = auth.uid() and pay_way = '' and pay_ref = '';
  end if;
  return got;
end $$;

-- The three lists of payments, as before, now with the way used and the payment number
create or replace function public.my_payments() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'course_id', p.course_id, 'course_title', p.course_title, 'student', display_name(p.user_id), 'amount_minor', p.amount_minor,
    'currency', p.currency, 'provider', p.provider, 'status', p.status, 'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'mine', p.payer_id = auth.uid(), 'way', p.pay_way, 'ref', p.pay_ref) order by p.created_at desc), '[]'::jsonb)
  from payments p where auth.uid() is not null and (p.payer_id = auth.uid() or p.user_id = auth.uid() or public.is_guardian_of(p.user_id))
$$;
create or replace function public.course_payments(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from payments where course_id = p_course and status = 'paid'), 0),
    'paid', (select count(*) from payments where course_id = p_course and status = 'paid' and provider <> 'waived'),
    'fee', (select jsonb_build_object('amount_minor', x.amount_minor, 'how_to_pay', x.how_to_pay) from course_prices x where x.course_id = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'student', display_name(p.user_id), 'user_id', p.user_id, 'amount_minor', p.amount_minor, 'provider', p.provider, 'status', p.status,
      'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'note', p.note, 'way', p.pay_way, 'ref', p.pay_ref) order by p.created_at desc) from payments p where p.course_id = p_course), '[]'::jsonb)) end
$$;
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
        'payment', (select jsonb_build_object('id', p.id, 'status', p.status, 'provider', p.provider, 'claimed_at', p.claimed_at, 'way', p.pay_way, 'ref', p.pay_ref)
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

-- ---------- What a tutor earned ----------
-- "Received" is money the tutor confirmed. Money paid through online checkout is with Askolar first, so it is counted apart.
-- A fee of a cancelled session is to be given back, so it is not counted. Months are those of Addis Ababa.
create or replace function public.my_earnings() returns jsonb
language sql stable security definer set search_path = public as $$
  with mine as (
    select p.*, (p.paid_at at time zone 'Africa/Addis_Ababa')::date as day, coalesce(s.status = 'cancelled', false) as dropped,
           p.pay_ref <> '' and exists (select 1 from payments q where q.tutor_id = p.tutor_id and q.pay_ref = p.pay_ref and q.id <> p.id and q.status in ('pending', 'paid', 'refunded')) as ref_seen
    from payments p left join tutor_sessions s on s.id = p.session_id
    where p.tutor_id = auth.uid() and p.provider <> 'waived'
  ), got as (select * from mine where status = 'paid' and provider = 'manual' and not dropped),
  today as (select date_trunc('month', now() at time zone 'Africa/Addis_Ababa')::date as month),
  unpaid as (
    select s.fee_minor from tutor_sessions s join tutor_requests r on r.id = s.request_id
    where r.tutor_id = auth.uid() and s.status = 'done' and s.fee_minor > 0
      and not exists (select 1 from payments p where p.session_id = s.id and (p.status in ('paid', 'refunded') or (p.status = 'pending' and p.claimed_at is not null))))
  select case when public.is_tutor() then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from got), 0),
    'month_minor', coalesce((select sum(amount_minor) from got, today where day >= today.month), 0),
    'online_minor', coalesce((select sum(amount_minor) from mine where status = 'paid' and provider = 'chapa' and not dropped), 0),
    'waiting', (select count(*) from mine where status = 'pending' and claimed_at is not null),
    'waiting_minor', coalesce((select sum(amount_minor) from mine where status = 'pending' and claimed_at is not null), 0),
    'unpaid', (select count(*) from unpaid),
    'unpaid_minor', coalesce((select sum(fee_minor) from unpaid), 0),
    'months', (select jsonb_agg(jsonb_build_object('month', to_char(m, 'YYYY-MM'),
        'amount_minor', coalesce((select sum(amount_minor) from got where day >= m and day < m + interval '1 month'), 0)) order by m)
      from today, generate_series(today.month - interval '5 months', today.month, interval '1 month') m),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'course_id', x.course_id, 'session_id', x.session_id, 'title', x.course_title, 'student', display_name(x.user_id), 'amount_minor', x.amount_minor,
        'currency', x.currency, 'provider', x.provider, 'status', x.status, 'way', x.pay_way, 'ref', x.pay_ref, 'ref_seen', x.ref_seen, 'to_return', x.dropped and x.status = 'paid',
        'claimed_at', x.claimed_at, 'paid_at', x.paid_at, 'created_at', x.created_at) order by x.created_at desc)
      from (select * from mine where status in ('paid', 'refunded') or claimed_at is not null order by created_at desc limit 500) x), '[]'::jsonb)) end
$$;

revoke execute on function public.pay_ways_of(uuid), public.tutor_to_pay(uuid, uuid, uuid) from public, anon, authenticated;
revoke execute on function public.my_pay_ways(), public.save_pay_way(uuid, text, text, text, text), public.delete_pay_way(uuid), public.pay_ways(uuid, uuid, uuid),
  public.say_paid(uuid, uuid, uuid, uuid, text), public.my_earnings(), public.start_course_payment(uuid, uuid, text) from public, anon;
grant execute on function public.my_pay_ways(), public.save_pay_way(uuid, text, text, text, text), public.delete_pay_way(uuid), public.pay_ways(uuid, uuid, uuid),
  public.say_paid(uuid, uuid, uuid, uuid, text), public.my_earnings(), public.start_course_payment(uuid, uuid, text) to authenticated, service_role;

-- "Download my data" also holds a tutor's ways to be paid, and the way and number a family gave with a payment
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''for_you_or_by_you'', coalesce('; mark2 text := '''you_paid'', p.payer_id = me.id,';
begin
  if position('how_families_pay_you' in d) > 0 then return; end if;
  if position(mark in d) = 0 or position(mark2 in d) = 0 then raise exception 'my_data() has changed: add tutor_pay_ways to it by hand'; end if;
  d := replace(d, mark2, mark2 || ' ''way'', p.pay_way, ''payment_number'', p.pay_ref,');
  execute replace(d, mark, $new$'how_families_pay_you', coalesce((select jsonb_agg(jsonb_build_object('way', w.way, 'bank', w.bank, 'account_name', w.account_name, 'account_number', w.account_no, 'added', w.created_at) order by w.created_at)
        from tutor_pay_ways w where w.tutor_id = me.id), '[]'::jsonb),
      $new$ || mark);
end $patch$;
notify pgrst, 'reload schema';
