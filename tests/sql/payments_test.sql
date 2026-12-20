-- =====================================================================
-- Security tests for payments (phase 14): the fee, who can pay, who can say "paid", and what a fee closes.
-- Runs after tutor_courses_test.sql (same database); makes its own people and removes them.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create temp table who (name text primary key, id uuid);
grant select on who to authenticated, anon;
insert into who values ('tutor', '7d000000-0000-4000-8000-000000000001'), ('tutor2', '7d000000-0000-4000-8000-000000000002'), ('stu', '7d000000-0000-4000-8000-000000000003'),
  ('stu2', '7d000000-0000-4000-8000-000000000004'), ('stu3', '7d000000-0000-4000-8000-000000000005'), ('mum', '7d000000-0000-4000-8000-000000000006'),
  ('mum2', '7d000000-0000-4000-8000-000000000007'), ('admin', '7d000000-0000-4000-8000-000000000008'), ('other', '7d000000-0000-4000-8000-000000000009');
create or replace function pg_temp.login(p text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from who where name = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.rows_are(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute q; get diagnostics got = row_count;
  if got <> n then raise exception 'TEST FAILED: % (expected %, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;
create or replace function pg_temp.told(p text, k text, n int, label text) returns void language plpgsql security definer as $$
declare got int;
begin
  select count(*) into got from public.notifications where user_id = (select id from who where name = p) and kind = k;
  if got <> n then raise exception 'TEST FAILED: % (expected % messages, got %)', label, n, got; end if;
end $$;
-- the server, after asking the payment provider itself
create or replace function pg_temp.server(q text) returns text language plpgsql as $$
declare v text; keep text := current_setting('request.jwt.claims', true);
begin
  reset role; perform set_config('request.jwt.claims', '{"role":"service_role"}', false);
  execute q into v;
  set role authenticated; perform set_config('request.jwt.claims', keep, false);
  return v;
end $$;

insert into schools (id, slug, name, status) values ('7d5c0000-0000-4000-8000-000000000001', 'payments-school', 'Payments School', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
  select id, 'pay_' || name || '@test.local', json_build_object('username', 'pay_' || name, 'full_name', initcap(name) || ' Bekele')::jsonb, '{"brana":true}'::jsonb from who;
update profiles set role = 'tutor', independent = true, school_id = null where id in (select id from who where name in ('tutor', 'tutor2'));
update profiles set role = 'student', school_id = '7d5c0000-0000-4000-8000-000000000001', grade = 'Grade 9' where id in (select id from who where name in ('stu', 'stu2', 'stu3', 'other'));
update profiles set role = 'parent', independent = true, school_id = null where id in (select id from who where name in ('mum', 'mum2'));
update profiles set role = 'admin', school_id = null where id = (select id from who where name = 'admin');
insert into guardianships (guardian_id, student_id, status) values ((select id from who where name = 'mum'), (select id from who where name = 'stu'), 'active'),
  ((select id from who where name = 'mum2'), (select id from who where name = 'stu3'), 'active');
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Physics', 'x', array['physics'], 'approved', true, true, now(), true from who where name = 'tutor';
insert into tutor_profiles (user_id, headline) select id, 'Not checked yet' from who where name = 'tutor2';
\set C1 '7dc00000-0000-4000-8000-000000000001'
\set L1 '7d100000-0000-4000-8000-000000000001'

-- ---------- A tutor's free course ----------
set role authenticated;
select pg_temp.login('tutor');
select null from save_course_v2('{"id":"7dc00000-0000-4000-8000-000000000001","title":"Pay Physics","subject_id":"physics","published":true}', '[]',
  '[{"id":"7d100000-0000-4000-8000-000000000001","title":"Motion","kind":"lecture","body":"PAID NOTES"}]', '[]', null);
select pg_temp.login('stu'); select null from (select ask_tutor_course(:'C1', true)) x;
select pg_temp.login('tutor'); select null from (select set_course_place(:'C1', (select id from who where name = 'stu'), 'active')) x;
select pg_temp.login('stu');
select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') and (course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'free')::boolean $$, 'a course with no fee opens with a place');

-- ---------- Setting the fee: only the course's own, listed tutor ----------
select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 25000, 'x') $$, 'a student sets a fee');
select pg_temp.refused($$ insert into course_prices (course_id, amount_minor) values ('7dc00000-0000-4000-8000-000000000001', 100) $$, 'a student writes a fee');
select pg_temp.login('tutor2');
select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 25000, 'x') $$, 'another tutor sets a fee');
select pg_temp.login('mum'); select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 25000, 'x') $$, 'a parent sets a fee');
select pg_temp.login('tutor');
select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 50, 'x') $$, 'a fee under 1 birr');
select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 999999999, 'x') $$, 'a fee over a million birr');
select pg_temp.refused($$ insert into course_prices (course_id, amount_minor) values ('7dc00000-0000-4000-8000-000000000001', 100) $$, 'the tutor writes the table directly');
select null from set_course_price(:'C1', 25000, '');
select pg_temp.is_true($$ select (tutor_course_page('7dc00000-0000-4000-8000-000000000001')->'price'->>'amount_minor')::int = 25000 $$, 'the fee is on the course page');

-- a student who already had a place keeps it
select pg_temp.login('stu');
select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') and course_fee_met('7dc00000-0000-4000-8000-000000000001', auth.uid()) $$, 'a place from before the fee stays open');
select pg_temp.is_true($$ select exists (select 1 from payments where user_id = auth.uid() and provider = 'waived' and status = 'paid' and amount_minor = 0) $$, 'and says why');
select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001') $$, 'paying a fee that is already met');
select pg_temp.is_true($$ select (course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'how_to_pay') = '' $$, 'no payment details for someone who owes nothing');

-- ---------- A new place is shut until the fee is met ----------
select pg_temp.login('stu2'); select null from (select ask_tutor_course(:'C1', true)) x;
select pg_temp.login('tutor'); select null from (select set_course_place(:'C1', (select id from who where name = 'stu2'), 'active')) x;
select pg_temp.login('stu2');
select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'a place with an unpaid fee does not open the course');
select pg_temp.is_true($$ select not exists (select 1 from lessons where course_id = '7dc00000-0000-4000-8000-000000000001') and not exists (select 1 from course_outline('7dc00000-0000-4000-8000-000000000001')) $$, 'nor its lectures');
select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001') $$, 'paying the tutor before they say how');
select pg_temp.login('tutor'); select null from set_course_price(:'C1', 25000, 'Telebirr to 0911 000 000, write the child''s name');
select pg_temp.login('stu2');
select pg_temp.is_true($$ select course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'how_to_pay' like 'Telebirr%' and not (course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'fee_met')::boolean $$, 'the family sees how to pay');
select pg_temp.is_true($$ select (course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'amount_minor')::int = 25000 $$, 'and the fee');
select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001', null, 'chapa') $$, 'online checkout while it is off');
select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001', null, 'cash-machine') $$, 'a way of paying that does not exist');
select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3')) $$, 'paying for a student who is not yours');
select pg_temp.login('other'); select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001') $$, 'paying with no place');
select pg_temp.is_true($$ select course_payment_info('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu2')) is null $$, 'someone else reads nothing about a family''s payment');
select pg_temp.login('stu2');
select null from (select start_course_payment('7dc00000-0000-4000-8000-000000000001')) x;
select null from (select start_course_payment('7dc00000-0000-4000-8000-000000000001')) x;
select pg_temp.is_true($$ select count(*) filter (where status = 'pending') = 1 and count(*) filter (where status = 'cancelled') = 1 from payments where user_id = auth.uid() $$, 'starting again replaces the unfinished payment');

-- nobody but the server and the tutor says "paid"
select pg_temp.refused($$ update payments set status = 'paid' where user_id = auth.uid() $$, 'a student marks their own payment paid');
select pg_temp.refused($$ insert into payments (course_id, user_id, amount_minor, provider, status) values ('7dc00000-0000-4000-8000-000000000001', auth.uid(), 0, 'waived', 'paid') $$, 'a student writes a payment');
select pg_temp.refused($$ select record_payment_result((select tx_ref from payments where user_id = auth.uid() and status = 'pending'), true, 'x', 25000) $$, 'a student reports the provider''s news');
select pg_temp.refused($$ select answer_manual_payment((select id from payments where user_id = auth.uid() and status = 'pending'), true) $$, 'a student confirms their own payment');
select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'still closed');
select null from (select claim_manual_payment((select id from payments where user_id = auth.uid() and status = 'pending'))) x;
select pg_temp.told('tutor', 'payment.claimed', 1, 'the tutor is told the family says they paid');
select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'saying "I paid" opens nothing');
select pg_temp.login('tutor2'); select pg_temp.refused($$ select answer_manual_payment((select id from payments where user_id = (select id from who where name = 'stu2') and status = 'pending'), true) $$, 'another tutor confirms');
select pg_temp.is_true($$ select count(*) = 0 from payments $$, 'and cannot read the payments');
select pg_temp.login('other'); select pg_temp.is_true($$ select not exists (select 1 from payments) and jsonb_array_length(my_payments()) = 0 $$, 'a stranger reads no payments');
select pg_temp.login('stu'); select pg_temp.is_true($$ select not exists (select 1 from payments where user_id = (select id from who where name = 'stu2')) $$, 'a classmate does not see another''s payment');

select pg_temp.login('tutor');
select pg_temp.is_true($$ select (course_payments('7dc00000-0000-4000-8000-000000000001')->>'received_minor')::int = 0 and jsonb_array_length(course_payments('7dc00000-0000-4000-8000-000000000001')->'rows') >= 2 $$, 'the tutor sees what is waiting');
select null from (select answer_manual_payment((select id from payments where user_id = (select id from who where name = 'stu2') and status = 'pending'), true)) x;
select pg_temp.told('stu2', 'payment.paid', 1, 'the student is told');
select pg_temp.login('stu2');
select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') and exists (select 1 from lessons where course_id = '7dc00000-0000-4000-8000-000000000001') $$, 'once the tutor confirms, the course opens');
select pg_temp.is_true($$ select (course_payment_info('7dc00000-0000-4000-8000-000000000001')->>'how_to_pay') = '' and (course_payment_info('7dc00000-0000-4000-8000-000000000001')->'payment'->>'status') = 'paid' $$, 'and the payment details are put away');
select pg_temp.refused($$ select answer_manual_payment((select id from payments where user_id = auth.uid() and status = 'paid'), false) $$, 'a paid payment is not answered again');
select pg_temp.login('tutor');
select pg_temp.is_true($$ select (course_payments('7dc00000-0000-4000-8000-000000000001')->>'received_minor')::int = 25000 and (course_payments('7dc00000-0000-4000-8000-000000000001')->>'paid')::int = 1 $$, 'the tutor''s total counts only money, not waived places');

-- a visitor sees the fee but never how to pay
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select tutor_course_page('7dc00000-0000-4000-8000-000000000001')::text like '%25000%' and tutor_course_page('7dc00000-0000-4000-8000-000000000001')::text not like '%Telebirr%' and tutor_courses('pay_tutor')::text not like '%Telebirr%' $$, 'a visitor sees the fee, not how to pay');
select pg_temp.refused($$ select 1 from payments $$, 'a visitor reads payments');
select pg_temp.refused($$ select 1 from course_prices $$, 'a visitor reads fees');
reset role; set role authenticated;

-- ---------- Online checkout: only after the admin switches it on, only the server marks it paid ----------
select pg_temp.login('tutor'); select pg_temp.refused($$ select set_payments_setting(true) $$, 'a tutor switches online payments on');
select pg_temp.login('admin'); select null from set_payments_setting(true);
select pg_temp.is_true($$ select payment_providers() ? 'chapa' $$, 'the Askolar team switches it on');
select pg_temp.login('stu3'); select null from (select ask_tutor_course(:'C1', true)) x;
select pg_temp.login('tutor'); select null from (select set_course_place(:'C1', (select id from who where name = 'stu3'), 'active')) x;
select pg_temp.login('mum'); select pg_temp.refused($$ select start_course_payment('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3'), 'chapa') $$, 'a parent pays for a child who is not linked to them');
select pg_temp.login('mum2');
create temp table pays (n text primary key, id uuid, ref text);
grant select on pays to authenticated;
insert into pays select 'a', (x->>'id')::uuid, x->>'tx_ref' from (select start_course_payment('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3'), 'chapa') x) q;
select pg_temp.refused($$ select record_payment_result((select ref from pays where n = 'a'), true, 'CH123', 25000) $$, 'the parent says the provider was paid');
select pg_temp.is_true($$ select pg_temp.server($q$ select record_payment_result((select ref from pays where n = 'a'), true, 'CH123', 100) $q$) = 'failed' $$, 'a payment of the wrong amount does not open the course');
select pg_temp.login('stu3'); select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'still closed');
select pg_temp.login('mum2');
insert into pays select 'b', (x->>'id')::uuid, x->>'tx_ref' from (select start_course_payment('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3'), 'chapa') x) q;
insert into pays select 'c', (x->>'id')::uuid, x->>'tx_ref' from (select start_course_payment('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3'), 'chapa') x) q;
select pg_temp.is_true($$ select pg_temp.server($q$ select record_payment_result((select ref from pays where n = 'b'), true, 'CH124', 25000) $q$) = 'paid' $$, 'a late "paid" for a payment that was replaced still counts: the money arrived');
select pg_temp.is_true($$ select pg_temp.server($q$ select record_payment_result((select ref from pays where n = 'b'), true, 'CH124', 25000) $q$) = 'paid' $$, 'the same news twice changes nothing');
select pg_temp.is_true($$ select (select count(*) from payments where user_id = (select id from who where name = 'stu3') and status = 'paid') = 1 and not exists (select 1 from payments where user_id = (select id from who where name = 'stu3') and status = 'pending') $$, 'one paid, nothing left waiting');
select pg_temp.login('stu3'); select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'the child''s course opens when the parent''s payment is verified');
select pg_temp.told('mum2', 'payment.paid', 1, 'the parent is told');
select pg_temp.told('stu3', 'payment.paid', 1, 'and the child');
select pg_temp.login('mum2'); select pg_temp.is_true($$ select jsonb_array_length(my_payments()) >= 3 and (my_payments()->0->>'mine')::boolean $$, 'the parent sees the payments they made');
select pg_temp.login('mum'); select pg_temp.is_true($$ select not exists (select 1 from jsonb_array_elements(my_payments()) e where e->>'student' like 'Stu3%') $$, 'another parent does not');
select pg_temp.refused($$ select pg_temp.server($q$ select record_payment_result('no-such-ref', true, 'x', 25000) $q$) $$, 'news about a payment that does not exist');

-- ---------- Giving money back, waiving, and removing the fee ----------
select pg_temp.login('stu2'); select pg_temp.refused($$ select refund_payment((select id from payments where user_id = auth.uid() and status = 'paid'), 'x') $$, 'a student refunds themself');
select pg_temp.login('tutor');
select pg_temp.refused($$ select refund_payment((select id from payments where user_id = (select id from who where name = 'stu3') and status = 'paid'), 'x') $$, 'a tutor marks an online payment as given back (the Askolar team does that)');
select null from (select refund_payment((select id from payments where user_id = (select id from who where name = 'stu2') and status = 'paid'), 'Left the course')) x;
select pg_temp.login('stu2'); select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'a refund closes the course again');
select pg_temp.is_true($$ select exists (select 1 from payments where user_id = auth.uid() and status = 'refunded') $$, 'and the history is kept');
-- the tutor lets a student in without a fee
select pg_temp.login('tutor');
select pg_temp.refused($$ select waive_course_fee('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'other')) $$, 'waiving the fee of someone with no place');
select pg_temp.refused($$ select waive_course_fee('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu3')) $$, 'waiving a fee that was paid');
select pg_temp.login('stu2'); select pg_temp.refused($$ select waive_course_fee('7dc00000-0000-4000-8000-000000000001', auth.uid()) $$, 'a student waives their own fee');
select pg_temp.login('tutor2'); select pg_temp.refused($$ select waive_course_fee('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu2')) $$, 'another tutor waives it');
select pg_temp.login('tutor'); select null from waive_course_fee(:'C1', (select id from who where name = 'stu2'));
select pg_temp.login('stu2'); select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'a waived fee opens the course');
select pg_temp.told('stu2', 'payment.paid', 2, 'and the student is told');

-- the Askolar team returns an online payment
select pg_temp.login('admin');
select null from (select refund_payment((select id from payments where user_id = (select id from who where name = 'stu3') and status = 'paid'), 'Returned through the provider')) x;
select pg_temp.login('stu3'); select pg_temp.is_true($$ select not course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'the Askolar team''s refund closes it');
select pg_temp.told('mum2', 'payment.refunded', 1, 'the parent is told');

-- taking the fee off opens the course to everyone with a place; putting it back does not lock them out
select pg_temp.login('tutor'); select null from set_course_price(:'C1', 0);
select pg_temp.login('stu3'); select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'with no fee the place opens the course');
select pg_temp.login('tutor'); select null from set_course_price(:'C1', 30000, 'Bank');
select pg_temp.login('stu3'); select pg_temp.is_true($$ select course_visible('7dc00000-0000-4000-8000-000000000001') $$, 'a new fee does not lock out the places that are open');
select pg_temp.login('stu2'); select pg_temp.is_true($$ select (select amount_minor from payments where user_id = auth.uid() and status = 'paid' and provider = 'waived') = 0 $$, 'a changed fee does not change what was paid');

-- a paused tutor cannot take or set fees
select pg_temp.login('admin'); update tutor_profiles set status = 'suspended' where user_id = (select id from who where name = 'tutor');
select pg_temp.login('tutor');
select pg_temp.refused($$ select set_course_price('7dc00000-0000-4000-8000-000000000001', 100, 'x') $$, 'a paused tutor sets a fee');
select pg_temp.refused($$ select waive_course_fee('7dc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu2')) $$, 'a paused tutor waives a fee');
select pg_temp.is_true($$ select course_payments('7dc00000-0000-4000-8000-000000000001') is null $$, 'a paused tutor reads no payments');
select pg_temp.login('admin'); update tutor_profiles set status = 'approved' where user_id = (select id from who where name = 'tutor');

-- ---------- The record outlives the course ----------
select pg_temp.login('tutor');
select pg_temp.rows_are($$ delete from courses where id = '7dc00000-0000-4000-8000-000000000001' $$, 1, 'the tutor deletes the course');
select pg_temp.login('mum2'); select pg_temp.is_true($$ select jsonb_array_length(my_payments()) >= 3 and my_payments()->0->>'course_title' = 'Pay Physics' $$, 'a family keeps its payment history');
reset role; select pg_temp.login(null);
select pg_temp.is_true($$ select count(*) >= 5 from audit_log where action like 'payment.%' or action = 'tutor.course.price' $$, 'fees, payments and refunds are written down');
select pg_temp.is_true($$ select count(*) = 0 from notifications where kind like 'payment.%' and link !~ '^#[A-Za-z0-9/_.-]{1,200}$' $$, 'every message links to a real page');
delete from payments where course_title = 'Pay Physics';
delete from app_settings where key = 'payments';
delete from auth.users where email like 'pay\_%@test.local';
delete from schools where slug = 'payments-school';
select 'Payments tests passed';
