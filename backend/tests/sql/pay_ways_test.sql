-- Askolar: how a tutor is paid (Telebirr, banks, cash), who may see it, "I have paid" with a payment number, and the earnings.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if fragment <> '' and position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.way(u text, w text) returns uuid language sql security definer as $$ select id from public.tutor_pay_ways where tutor_id = pg_temp.uid(u) and way = w $$;
create or replace function pg_temp.pay(u text) returns public.payments language sql security definer as $$ select p from public.payments p where p.user_id = pg_temp.uid(u) order by created_at desc, (status = 'pending') desc limit 1 $$;
create or replace function pg_temp.told(u text, k text) returns bigint language sql security definer as $$ select count(*) from public.notifications where user_id = pg_temp.uid(u) and kind = k $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'pw_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['pw_tutor', 'pw_tutor2', 'pw_child', 'pw_grown', 'pw_parent', 'pw_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('pw_tutor', 'pw_tutor2');
update profiles set role = 'student', age_band = null where username = 'pw_child';
update profiles set role = 'student', age_band = 'adult' where username in ('pw_grown', 'pw_other');
update profiles set role = 'parent' where username = 'pw_parent';
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true from profiles where username in ('pw_tutor', 'pw_tutor2');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('pw_parent'), pg_temp.uid('pw_child'), 'parent', 'active');
insert into courses (id, title, tutor_id, published) values ('00000000-0000-4000-8000-0000000000d1', 'Algebra', pg_temp.uid('pw_tutor'), true);
insert into course_prices (course_id, amount_minor) values ('00000000-0000-4000-8000-0000000000d1', 45000);
insert into course_members (course_id, user_id, status) select '00000000-0000-4000-8000-0000000000d1', id, 'active' from profiles where username in ('pw_child', 'pw_grown');
insert into tutor_requests (id, requester_id, tutor_id, subject, mode, status, needs_parent, parent_ok, agreed_at) values
  ('00000000-0000-4000-8000-0000000000e1', pg_temp.uid('pw_child'), pg_temp.uid('pw_tutor'), 'Maths', 'online', 'accepted', true, true, now()),
  ('00000000-0000-4000-8000-0000000000e2', pg_temp.uid('pw_grown'), pg_temp.uid('pw_tutor'), 'Maths', 'online', 'accepted', false, null, now());
insert into tutor_sessions (id, request_id, starts_at, minutes, fee_minor, status) values
  ('00000000-0000-4000-8000-0000000000f1', '00000000-0000-4000-8000-0000000000e1', now() - interval '2 days', 60, 20000, 'done'),
  ('00000000-0000-4000-8000-0000000000f2', '00000000-0000-4000-8000-0000000000e2', now() - interval '1 day', 60, 30000, 'done');
set session_replication_role = origin;
delete from app_settings where key = 'payments';

-- ---------- a family cannot pay while the tutor has said nothing ----------
select pg_temp.login('pw_grown'); set role authenticated;
select pg_temp.refused('select say_paid(''00000000-0000-4000-8000-0000000000d1'')', 'not said how', 'no way to pay yet');
select pg_temp.refused('select save_pay_way(null, ''telebirr'', ''Me Alemu'', ''0911223344'')', 'only a tutor', 'a student has no ways to be paid');
reset role;

-- ---------- the tutor saves how families pay them ----------
select pg_temp.login('pw_tutor'); set role authenticated;
select save_pay_way(null, 'telebirr', '  Tutor   Alemu ', '+251 911 22-33-44');
select save_pay_way(null, 'cbe', 'Tutor Alemu', '1000 1234 56789');
select save_pay_way(null, 'cash');
select pg_temp.yes(my_pay_ways()->0->>'account_no' = '0911223344' and my_pay_ways()->0->>'account_name' = 'Tutor Alemu' and jsonb_array_length(my_pay_ways()) = 3, 'saved, tidy, in order');
select pg_temp.refused('select save_pay_way(null, ''telebirr'', ''Tutor Alemu'', ''0911 22 33 44'')', 'already added', 'the same number twice');
select pg_temp.refused('select save_pay_way(null, ''mpesa'', ''Tutor Alemu'', ''12345'')', 'phone number', 'a number that is no phone');
select pg_temp.refused('select save_pay_way(null, ''awash'', ''Tutor Alemu'', ''12ab'')', 'account number', 'letters in an account');
select pg_temp.refused('select save_pay_way(null, ''awash'', '''', ''0123456789'')', 'name on the account', 'no name');
select pg_temp.refused('select save_pay_way(null, ''bank'', ''Tutor Alemu'', ''0123456789'')', 'name of the bank', 'another bank needs its name');
select pg_temp.refused('select save_pay_way(null, ''paypal'', ''Tutor Alemu'', ''0123456789'')', 'choose how', 'an unknown way');
select save_pay_way(pg_temp.way('pw_tutor', 'cbe'), 'cbe', 'Tutor Alemu', '1000999988887');
select pg_temp.yes(my_pay_ways()->1->>'account_no' = '1000999988887', 'changed in place');
select save_pay_way(null, 'bank', 'Tutor Alemu', '70001234567', 'Wegagen Bank');
select save_pay_way(null, 'dashen', 'Tutor Alemu', '5000123456789'); select save_pay_way(null, 'awash', 'Tutor Alemu', '01320123456789');
select pg_temp.refused('select save_pay_way(null, ''coop'', ''Tutor Alemu'', ''1000123456789'')', 'up to 6', 'a seventh');
select delete_pay_way(pg_temp.way('pw_tutor', 'awash'));
select pg_temp.refused('insert into tutor_pay_ways (tutor_id, way) values (auth.uid(), ''cash'')', 'permission', 'a page cannot write a row');
select pg_temp.refused('update tutor_pay_ways set account_no = ''1''', 'permission', 'a page cannot change a row');
select pg_temp.refused('select pay_ways_of(auth.uid())', 'permission', 'the helper is not callable');
select pg_temp.refused('select tutor_to_pay(null, null, null)', 'permission', 'nor the other one');
select pg_temp.yes(my_data()->'payments'->'how_families_pay_you'->0->>'account_number' = '0911223344', 'the download of my data has it');
reset role;
select pg_temp.yes(pg_temp.told('pw_tutor', 'payment.ways') = 7, 'the tutor is told of every change');
select pg_temp.yes((select count(*) >= 8 from audit_log where action like 'tutor.pay_way.%') and not exists (select 1 from audit_log where action like 'tutor.pay_way.%' and details::text like '%0911%'), 'the audit list has the changes, without a number');

-- ---------- who sees them ----------
select pg_temp.login('pw_tutor2'); set role authenticated;
select pg_temp.yes(my_pay_ways() = '[]'::jsonb and (select count(*) = 0 from tutor_pay_ways), 'another tutor sees none of it');
select pg_temp.refused('select delete_pay_way(pg_temp.way(''pw_tutor'', ''cbe''))', 'not found', 'nor removes it');
select pg_temp.refused('select save_pay_way(pg_temp.way(''pw_tutor'', ''cbe''), ''cbe'', ''Thief Alemu'', ''1000111122223'')', 'not found', 'nor puts their own number there');
reset role;
select pg_temp.login('pw_other'); set role authenticated;
select pg_temp.yes(pay_ways('00000000-0000-4000-8000-0000000000d1') = '[]'::jsonb and pay_ways(null, null, '00000000-0000-4000-8000-0000000000f2') = '[]'::jsonb, 'someone with nothing to pay sees nothing');
select pg_temp.yes(pay_ways('00000000-0000-4000-8000-0000000000d1', pg_temp.uid('pw_grown')) = '[]'::jsonb, 'nor for another student');
select pg_temp.refused('select say_paid(''00000000-0000-4000-8000-0000000000d1'', pg_temp.uid(''pw_grown''))', 'only for yourself', 'nor says paid for them');
select pg_temp.refused('select say_paid(null, null, ''00000000-0000-4000-8000-0000000000f2'')', 'not found', 'nor for their session');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused('select pay_ways(''00000000-0000-4000-8000-0000000000d1'')', 'permission', 'a visitor cannot ask');
select pg_temp.refused('select count(*) from tutor_pay_ways', 'permission', 'a visitor cannot read the table');
reset role;
select pg_temp.login('pw_child'); set role authenticated;
select pg_temp.yes(jsonb_array_length(pay_ways('00000000-0000-4000-8000-0000000000d1')) = 5, 'a student with a place sees how to pay the course');
select pg_temp.yes(pay_ways(null, null, '00000000-0000-4000-8000-0000000000f1') = '[]'::jsonb, 'a child does not see the tutor''s number for a session');
reset role;
select pg_temp.login('pw_parent'); set role authenticated;
select pg_temp.yes(jsonb_array_length(pay_ways(null, null, '00000000-0000-4000-8000-0000000000f1')) = 5, 'their parent does');
select pg_temp.yes(jsonb_array_length(pay_ways('00000000-0000-4000-8000-0000000000d1', pg_temp.uid('pw_child'))) = 5, 'and for the course');

-- ---------- I have paid ----------
select pg_temp.refused('select say_paid(null, null, ''00000000-0000-4000-8000-0000000000f1'', pg_temp.way(''pw_tutor'', ''telebirr''), ''<b>x</b>'')', 'payment number', 'a number with signs in it');
select pg_temp.refused('select say_paid(null, null, ''00000000-0000-4000-8000-0000000000f1'', gen_random_uuid(), ''CKR8A1B2C3'')', 'changed how to pay', 'a way that is not this tutor''s');
select say_paid(null, null, '00000000-0000-4000-8000-0000000000f1', pg_temp.way('pw_tutor', 'telebirr'), 'ckr8 a1b2c3');
select pg_temp.refused('select say_paid(null, null, ''00000000-0000-4000-8000-0000000000f1'')', 'already told', 'only once');
select pg_temp.yes(my_payments()->0->>'ref' = 'CKR8A1B2C3' and my_payments()->0->>'way' = 'telebirr' and my_payments()->0->>'status' = 'pending', 'kept with the payment');
reset role;
select pg_temp.login('pw_grown'); set role authenticated;
select say_paid('00000000-0000-4000-8000-0000000000d1', null, null, pg_temp.way('pw_tutor', 'cbe'), 'CKR8A1B2C3');
select pg_temp.refused('select say_paid(''00000000-0000-4000-8000-0000000000d1'')', 'already told', 'a course fee, also only once');
select pg_temp.yes(not course_fee_met('00000000-0000-4000-8000-0000000000d1', auth.uid()), 'saying so opens nothing');
select pg_temp.refused('select answer_manual_payment((pg_temp.pay(''pw_grown'')).id, true)', 'not found', 'the family cannot confirm it');
select pg_temp.yes(my_earnings() is null, 'a student has no earnings');
reset role;

-- ---------- the tutor confirms, and the earnings ----------
select pg_temp.yes(pg_temp.told('pw_tutor', 'payment.claimed') = 2, 'the tutor is told of both');
select pg_temp.login('pw_tutor'); set role authenticated;
select pg_temp.yes((my_earnings()->>'waiting')::int = 2 and (my_earnings()->>'waiting_minor')::int = 65000 and (my_earnings()->>'received_minor')::int = 0, 'both wait, nothing is received');
select pg_temp.yes((my_earnings()->>'unpaid')::int = 1 and (my_earnings()->>'unpaid_minor')::int = 30000, 'one session that happened has no payment');
select pg_temp.yes((select bool_and((x->>'ref_seen')::boolean) from jsonb_array_elements(my_earnings()->'rows') x), 'one payment number used for two payments is marked');
select pg_temp.yes(my_earnings()::text not like '%Child Alemu%', 'a child''s full name is not shown');
select pg_temp.yes(course_payments('00000000-0000-4000-8000-0000000000d1')->'rows'->0->>'ref' = 'CKR8A1B2C3', 'the course page shows the number');
select pg_temp.yes((select x->'payment'->>'way' from jsonb_array_elements(my_sessions()) x where x->>'id' = '00000000-0000-4000-8000-0000000000f1') = 'telebirr', 'and the timetable the way');
select answer_manual_payment((pg_temp.pay('pw_grown')).id, true);
select pg_temp.yes((my_earnings()->>'received_minor')::int = 45000 and (my_earnings()->>'month_minor')::int = 45000 and (my_earnings()->>'waiting')::int = 1, 'confirmed money is received');
select pg_temp.yes(jsonb_array_length(my_earnings()->'months') = 6 and (my_earnings()->'months'->5->>'amount_minor')::int = 45000 and (my_earnings()->'months'->0->>'amount_minor')::int = 0, 'six months, this one last');
select refund_payment((pg_temp.pay('pw_grown')).id, 'Given back');
select pg_temp.yes((my_earnings()->>'received_minor')::int = 0, 'money given back is not counted');
reset role;
select pg_temp.login('pw_grown'); set role authenticated;
select pg_temp.yes(jsonb_array_length(pay_ways('00000000-0000-4000-8000-0000000000d1')) = 5, 'and it can be paid again');
reset role;
set session_replication_role = replica;
update tutor_profiles set status = 'suspended' where user_id = pg_temp.uid('pw_tutor');
set session_replication_role = origin;
select pg_temp.login('pw_grown'); set role authenticated;
select pg_temp.yes(pay_ways('00000000-0000-4000-8000-0000000000d1') = '[]'::jsonb and pay_ways(null, null, '00000000-0000-4000-8000-0000000000f2') = '[]'::jsonb, 'a paused tutor''s numbers are not shown');
reset role;
select pg_temp.login('pw_tutor'); set role authenticated;
select pg_temp.refused('select save_pay_way(null, ''coop'', ''Tutor Alemu'', ''1000123456789'')', 'only a tutor', 'nor changed');
reset role;
select pg_temp.login('pw_tutor2'); set role authenticated;
select pg_temp.yes((my_earnings()->>'received_minor')::int = 0 and my_earnings()->'rows' = '[]'::jsonb, 'another tutor sees none of these payments');
reset role;
rollback;
select 'pay ways tests passed';
