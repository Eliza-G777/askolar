-- =====================================================================
-- Askolar Payments for tutor courses (phase 14, v3.1). Run after 20261223120000_askolar_tutor_courses.sql. Safe to run again.
-- A tutor can put a fee on a course. A student with a place (or a linked parent) pays it, and only then opens the lectures.
--  • The fee and the money are the database's: a page can neither mark a payment paid nor open a paid course for free.
--  • Two ways to pay. "manual": the family pays the tutor directly (mobile money, bank, cash) and the tutor confirms
--    they received it. "chapa": hosted online checkout; only the server, after asking Chapa itself, can mark it paid
--    (record_payment_result is for the service role only). Online checkout stays OFF until the Askolar team switches it on.
--  • Askolar stores no card, bank or phone details of families. A tutor's own payment instructions are shown only to the
--    student with a place and their linked parent.
--  • A payment is a record that is never edited or deleted by a page: a mistake is a refund, which keeps the history.
--  • Places that were active before a fee was set keep their place (a "waived" record says so).
-- =====================================================================

-- ---------- The fee ----------
create table if not exists public.course_prices (
  course_id    uuid primary key references public.courses on delete cascade,
  amount_minor int  not null check (amount_minor between 100 and 100000000),      -- santim: 100 = 1 birr
  currency     text not null default 'ETB' check (currency = 'ETB'),
  how_to_pay   text not null default '' check (length(how_to_pay) <= 500),         -- the tutor's own words for paying them directly
  updated_at   timestamptz not null default now()
);

-- ---------- The record of every payment ----------
create table if not exists public.payments (
  id           uuid primary key default gen_random_uuid(),
  course_id    uuid references public.courses on delete set null,
  course_title text not null default '',
  tutor_id     uuid references public.profiles on delete set null,
  user_id      uuid references public.profiles on delete set null,               -- the student who gets the place
  payer_id     uuid references public.profiles on delete set null,               -- who pays: the student or a linked parent
  amount_minor int  not null check (amount_minor between 0 and 100000000),
  currency     text not null default 'ETB' check (currency = 'ETB'),
  provider     text not null check (provider in ('manual', 'chapa', 'waived')),
  status       text not null default 'pending' check (status in ('pending', 'paid', 'failed', 'cancelled', 'refunded')),
  tx_ref       text not null unique default ('ask-' || replace(gen_random_uuid()::text, '-', '')),
  provider_ref text not null default '' check (length(provider_ref) <= 200),
  claimed_at   timestamptz,                                                         -- manual: the family says they paid
  paid_at      timestamptz,
  confirmed_by uuid references public.profiles on delete set null,
  note         text not null default '' check (length(note) <= 500),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create unique index if not exists payments_one_paid on public.payments (course_id, user_id) where status = 'paid';
create unique index if not exists payments_one_pending on public.payments (course_id, user_id) where status = 'pending';
create index if not exists payments_user on public.payments (user_id, created_at desc);
create index if not exists payments_payer on public.payments (payer_id, created_at desc);
create index if not exists payments_course on public.payments (course_id, created_at desc);

alter table public.course_prices enable row level security;
alter table public.payments enable row level security;
drop policy if exists "course prices staff" on public.course_prices;
create policy "course prices staff" on public.course_prices for select to authenticated using (public.staff_of_course(course_id));
drop policy if exists "payments read" on public.payments;
create policy "payments read" on public.payments for select to authenticated
  using (payer_id = auth.uid() or user_id = auth.uid() or public.is_guardian_of(user_id) or public.staff_of_course(course_id) or public.is_platform_admin());
revoke all on public.course_prices, public.payments from anon, authenticated;       -- every change goes through the functions below
grant select on public.course_prices, public.payments to authenticated;
grant all on public.course_prices, public.payments to service_role;

-- ---------- Has this student met the fee? ----------
create or replace function public.course_fee_met(p_course uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from course_prices where course_id = p_course)
      or exists (select 1 from payments where course_id = p_course and user_id = p_user and status = 'paid')
$$;
revoke execute on function public.course_fee_met(uuid, uuid) from public, anon;
grant execute on function public.course_fee_met(uuid, uuid) to authenticated, service_role;

-- A place opens the lectures only when the fee is met (the rest of this function is as it was in phase 13)
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published and c.tutor_id is null
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
  or exists (
    select 1 from courses c join course_members m on m.course_id = c.id and m.user_id = auth.uid() and m.status = 'active'
    where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
      and public.course_fee_met(c.id, auth.uid()))
$$;

-- A fee set on a course that already has students does not lock them out
create or replace function public.course_price_set() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, paid_at, confirmed_by, note)
    select c.id, c.title, c.tutor_id, m.user_id, c.tutor_id, 0, 'waived', 'paid', now(), c.tutor_id, 'Had a place before the fee was set'
    from course_members m join courses c on c.id = m.course_id
    where m.course_id = new.course_id and m.status = 'active'
      and not exists (select 1 from payments p where p.course_id = m.course_id and p.user_id = m.user_id and p.status = 'paid');
  return null;
end $$;
drop trigger if exists course_prices_set on public.course_prices;
create trigger course_prices_set after insert on public.course_prices for each row execute function public.course_price_set();

-- ---------- What everyone may read: the fee is public, the way to pay is not ----------
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id),
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'),
    'price', (select jsonb_build_object('amount_minor', x.amount_minor, 'currency', x.currency) from course_prices x where x.course_id = c.id))
  from profiles p where p.id = c.tutor_id
$$;

create or replace function public.tutor_course_people(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then
    coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', display_name(m.user_id), 'grade', p.grade, 'status', m.status, 'note', m.note, 'updated_at', m.updated_at,
        'done', (select count(*) from lesson_progress lp where lp.course_id = p_course and lp.user_id = m.user_id),
        'fee_met', public.course_fee_met(p_course, m.user_id),
        'pending_payment', (select pm.id from payments pm where pm.course_id = p_course and pm.user_id = m.user_id and pm.status = 'pending')) order by m.updated_at desc)
      from course_members m join profiles p on p.id = m.user_id where m.course_id = p_course), '[]'::jsonb) end
$$;
create or replace function public.my_course_places() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('user_id', m.user_id, 'student', display_name(m.user_id), 'status', m.status, 'updated_at', m.updated_at,
      'done', (select count(*) from lesson_progress lp where lp.course_id = c.id and lp.user_id = m.user_id),
      'fee_met', public.course_fee_met(c.id, m.user_id)) order by m.updated_at desc), '[]'::jsonb)
  from course_members m join courses c on c.id = m.course_id
  where auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
$$;

-- The tutor's own courses, with the people waiting for an answer and the payments waiting for their yes
create or replace function public.my_tutor_courses() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('waiting', (select count(*) from course_members m where m.course_id = c.id and m.status = 'requested'),
      'to_confirm', (select count(*) from payments p where p.course_id = c.id and p.status = 'pending' and p.provider = 'manual' and p.claimed_at is not null)) order by c.created_at desc), '[]'::jsonb)
  from courses c where c.tutor_id = auth.uid() and public.tutor_not_paused()
$$;

-- ---------- The tutor sets the fee ----------
create or replace function public.set_course_price(p_course uuid, p_amount_minor int, p_how_to_pay text default '') returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'You can set a fee once the Askolar team lists your tutor profile'; end if;
  if coalesce(p_amount_minor, 0) = 0 then
    delete from course_prices where course_id = c.id;
    perform audit('tutor.course.price', 'course', c.id::text, jsonb_build_object('free', true), null);
    return;
  end if;
  if p_amount_minor not between 100 and 100000000 then raise exception 'A fee is between 1 and 1,000,000 birr'; end if;
  insert into course_prices (course_id, amount_minor, how_to_pay) values (c.id, p_amount_minor, left(trim(coalesce(p_how_to_pay, '')), 500))
  on conflict (course_id) do update set amount_minor = excluded.amount_minor, how_to_pay = excluded.how_to_pay, updated_at = now();
  perform audit('tutor.course.price', 'course', c.id::text, jsonb_build_object('amount_minor', p_amount_minor), null);
end $$;

-- Which online ways to pay the Askolar team has switched on (no keys are ever kept here)
create or replace function public.payment_providers() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(p) filter (where p = 'manual' or coalesce((select (value->>p)::boolean from app_settings where key = 'payments'), false)), '[]'::jsonb)
  from unnest(array['manual', 'chapa']) p
$$;
create or replace function public.set_payments_setting(p_chapa boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Only the Askolar team can change this'; end if;
  insert into app_settings (key, value) values ('payments', jsonb_build_object('chapa', coalesce(p_chapa, false)))
  on conflict (key) do update set value = excluded.value;
  perform audit('payments.setting', 'setting', 'payments', jsonb_build_object('chapa', coalesce(p_chapa, false)), null);
end $$;

-- ---------- What a family sees before and while paying ----------
create or replace function public.course_payment_info(p_course uuid, p_student uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); m course_members; pr course_prices; last_p payments; paid boolean;
begin
  if auth.uid() is null or not (s = auth.uid() or is_guardian_of(s)) then return null; end if;
  select * into pr from course_prices where course_id = p_course;
  if pr.course_id is null then return jsonb_build_object('free', true); end if;
  select * into m from course_members where course_id = p_course and user_id = s;
  select * into last_p from payments where course_id = p_course and user_id = s order by (status = 'paid') desc, (status = 'pending') desc, created_at desc limit 1;
  paid := course_fee_met(p_course, s);
  return jsonb_build_object('free', false, 'amount_minor', pr.amount_minor, 'currency', pr.currency, 'fee_met', paid, 'place', m.status,
    'providers', payment_providers(),
    'how_to_pay', case when m.status = 'active' and not paid then pr.how_to_pay else '' end,
    'payment', case when last_p.id is null then null else jsonb_build_object('id', last_p.id, 'status', last_p.status, 'provider', last_p.provider, 'amount_minor', last_p.amount_minor,
      'claimed_at', last_p.claimed_at, 'paid_at', last_p.paid_at, 'tx_ref', case when last_p.status = 'pending' then last_p.tx_ref end) end);
end $$;

-- ---------- Paying ----------
-- Start a payment for a student's place (the student, or a linked parent). One payment waits at a time.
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
  if p_provider = 'manual' and pr.how_to_pay = '' then raise exception 'The tutor has not said how to pay them yet. Ask the tutor.'; end if;
  -- a payment that was started but not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = s and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider)
    values (c.id, c.title, c.tutor_id, s, auth.uid(), pr.amount_minor, p_provider) returning * into pay;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- Manual: the family says they paid the tutor
create or replace function public.claim_manual_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and payer_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  update payments set claimed_at = now(), updated_at = now() where id = pay.id;
  perform notify(pay.tutor_id, 'payment.claimed', 'A family says they paid you', pay.course_title, '#my/tutors/courses/' || pay.course_id);
end $$;

-- Manual: the tutor says yes (they received it) or no (they did not)
create or replace function public.answer_manual_payment(p_payment uuid, p_received boolean) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and tutor_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null or not tutor_not_paused() then raise exception 'Payment not found'; end if;
  if coalesce(p_received, false) then
    update payments set status = 'paid', paid_at = now(), confirmed_by = auth.uid(), updated_at = now() where id = pay.id;
    perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, '#tutor-course/' || pay.course_id);
    if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, '#tutor-course/' || pay.course_id); end if;
    perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'manual', 'amount_minor', pay.amount_minor), null);
  else
    update payments set status = 'failed', note = 'The tutor did not receive it', updated_at = now() where id = pay.id;
    perform notify(pay.payer_id, 'payment.failed', 'The tutor did not receive your payment', pay.course_title, '#tutor-course/' || pay.course_id);
  end if;
end $$;

-- Online: only the server, after asking the provider itself, says what happened to a payment.
create or replace function public.record_payment_result(p_tx_ref text, p_paid boolean, p_provider_ref text default '', p_amount_minor int default null, p_currency text default 'ETB') returns text
language plpgsql security definer set search_path = public as $$
declare pay payments;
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
  if exists (select 1 from payments where course_id = pay.course_id and user_id = pay.user_id and status = 'paid' and id <> pay.id) then
    perform audit('payment.duplicate', 'payment', pay.id::text, jsonb_build_object('amount_minor', pay.amount_minor), null);   -- paid twice: the Askolar team returns one
    update payments set note = 'Paid twice: to be returned', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    return pay.status;
  end if;
  update payments set status = 'paid', paid_at = now(), provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
  update payments set status = 'cancelled', updated_at = now() where course_id = pay.course_id and user_id = pay.user_id and status = 'pending' and id <> pay.id;   -- the family paid: nothing else is waiting
  perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, '#tutor-course/' || pay.course_id);
  if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, '#tutor-course/' || pay.course_id); end if;
  perform notify(pay.tutor_id, 'payment.paid', 'A place in your course was paid for', pay.course_title, '#my/tutors/courses/' || pay.course_id);
  perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'chapa', 'amount_minor', pay.amount_minor), null);
  return 'paid';
end $$;

-- The family cancels a payment they started but did not finish
create or replace function public.cancel_course_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update payments set status = 'cancelled', updated_at = now() where id = p_payment and payer_id = auth.uid() and status = 'pending';
  if not found then raise exception 'Payment not found'; end if;
end $$;

-- The tutor lets a student in without a fee (a scholarship, a friend, a trial)
create or replace function public.waive_course_fee(p_course uuid, p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not exists (select 1 from course_members where course_id = p_course and user_id = p_user and status = 'active') then raise exception 'This student has no place'; end if;
  if course_fee_met(p_course, p_user) then raise exception 'Nothing to waive'; end if;
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = p_user and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, paid_at, confirmed_by, note)
    values (c.id, c.title, c.tutor_id, p_user, auth.uid(), 0, 'waived', 'paid', now(), auth.uid(), 'The tutor waived the fee');
  perform notify(p_user, 'payment.paid', 'The tutor opened your place without a fee', c.title, '#tutor-course/' || c.id);
  perform tell_guardians(p_user, 'tutor.course.guardian', 'The tutor opened your child''s place without a fee', c.title);
  perform audit('payment.waived', 'course', c.id::text, jsonb_build_object('user', p_user), null);
end $$;

-- Money given back. The tutor can mark a payment they took directly; the Askolar team any payment (it returns online payments from the provider first).
create or replace function public.refund_payment(p_payment uuid, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare pay payments; by_team boolean := is_platform_admin();
begin
  select * into pay from payments where id = p_payment and status = 'paid' for update;
  if pay.id is null or not (by_team or (pay.tutor_id = auth.uid() and pay.provider in ('manual', 'waived') and tutor_not_paused())) then raise exception 'Payment not found'; end if;
  update payments set status = 'refunded', note = left(trim(coalesce(p_reason, '')), 500), updated_at = now() where id = pay.id;
  perform notify(pay.payer_id, 'payment.refunded', case when pay.provider = 'waived' then 'The tutor ended your free place' else 'Your payment was marked as given back' end, pay.course_title, '#my/tutors/payments');
  perform audit('payment.refunded', 'payment', pay.id::text, jsonb_build_object('provider', pay.provider, 'amount_minor', pay.amount_minor), null);
end $$;

-- ---------- Lists ----------
-- Payments I made, or my children's
create or replace function public.my_payments() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'course_id', p.course_id, 'course_title', p.course_title, 'student', display_name(p.user_id), 'amount_minor', p.amount_minor,
    'currency', p.currency, 'provider', p.provider, 'status', p.status, 'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'mine', p.payer_id = auth.uid()) order by p.created_at desc), '[]'::jsonb)
  from payments p where auth.uid() is not null and (p.payer_id = auth.uid() or p.user_id = auth.uid() or public.is_guardian_of(p.user_id))
$$;
-- The payments of one course, for its tutor, with what has come in
create or replace function public.course_payments(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from payments where course_id = p_course and status = 'paid'), 0),
    'paid', (select count(*) from payments where course_id = p_course and status = 'paid' and provider <> 'waived'),
    'fee', (select jsonb_build_object('amount_minor', x.amount_minor, 'how_to_pay', x.how_to_pay) from course_prices x where x.course_id = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'student', display_name(p.user_id), 'user_id', p.user_id, 'amount_minor', p.amount_minor, 'provider', p.provider, 'status', p.status,
      'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'note', p.note) order by p.created_at desc) from payments p where p.course_id = p_course), '[]'::jsonb)) end
$$;

-- ---------- Permissions ----------
revoke execute on function public.set_course_price(uuid, int, text), public.set_payments_setting(boolean), public.course_payment_info(uuid, uuid),
  public.start_course_payment(uuid, uuid, text), public.claim_manual_payment(uuid), public.answer_manual_payment(uuid, boolean), public.cancel_course_payment(uuid),
  public.waive_course_fee(uuid, uuid), public.refund_payment(uuid, text), public.my_payments(), public.course_payments(uuid), public.payment_providers() from public, anon;
grant execute on function public.set_course_price(uuid, int, text), public.set_payments_setting(boolean), public.course_payment_info(uuid, uuid),
  public.start_course_payment(uuid, uuid, text), public.claim_manual_payment(uuid), public.answer_manual_payment(uuid, boolean), public.cancel_course_payment(uuid),
  public.waive_course_fee(uuid, uuid), public.refund_payment(uuid, text), public.my_payments(), public.course_payments(uuid), public.payment_providers() to authenticated, service_role;
revoke execute on function public.record_payment_result(text, boolean, text, int, text) from public, anon, authenticated;
grant execute on function public.record_payment_result(text, boolean, text, int, text) to service_role;
revoke execute on function public.course_price_set() from public, anon, authenticated;
notify pgrst, 'reload schema';
