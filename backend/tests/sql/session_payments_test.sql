-- Askolar, decision D7: paying a session's fee. Who can say "paid", who can see it, and what a cancelled session does.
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
create or replace function pg_temp.req(child text) returns uuid language sql security definer as $$
  select r.id from public.tutor_requests r join public.profiles p on p.id = r.requester_id join public.profiles t on t.id = r.tutor_id
   where p.username = child and t.username = 'sp_tutor'
$$;
-- the session of a given length (each session here has its own length, so it names itself)
create or replace function pg_temp.se(m int) returns uuid language sql security definer as $$ select id from public.tutor_sessions where minutes = m $$;
-- its payment, as the timetable of the person asking shows it
create or replace function pg_temp.pay(m int) returns jsonb language sql as $$
  select x->'payment' from jsonb_array_elements(public.my_sessions()) x where x->>'id' = pg_temp.se(m)::text
$$;
-- the newest payment row of a session, and notices, read past the row rules
create or replace function pg_temp.row_of(m int) returns public.payments language sql security definer as $$
  select p from public.payments p where p.session_id = pg_temp.se(m) order by (p.status = 'paid') desc, (p.status = 'pending') desc, p.created_at desc limit 1
$$;
create or replace function pg_temp.told(u text, k text) returns bigint language sql security definer as $$
  select count(*) from public.notifications where user_id = pg_temp.uid(u) and kind = k
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'sp_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['sp_tutor', 'sp_tutor2', 'sp_child', 'sp_parent', 'sp_other', 'sp_admin']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('sp_tutor', 'sp_tutor2');
update profiles set role = 'student', age_band = null where username = 'sp_child';
update profiles set role = 'parent' where username in ('sp_parent', 'sp_other');
update profiles set role = 'admin' where username = 'sp_admin';
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true
  from profiles where username in ('sp_tutor', 'sp_tutor2');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('sp_parent'), pg_temp.uid('sp_child'), 'parent', 'active');
set session_replication_role = origin;
delete from app_settings where key = 'payments';

select pg_temp.login('sp_child'); set role authenticated;
select request_tutor(pg_temp.uid('sp_tutor'), 'Maths', 'online', '', '', 'Private words', 'Child', '9', true);
reset role;
select pg_temp.login('sp_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('sp_child'), true);
reset role;
select pg_temp.login('sp_tutor'); set role authenticated;
select set_tutor_request(pg_temp.req('sp_child'), 'accepted');
select schedule_session(pg_temp.req('sp_child'), now() + interval '1 day', 60, 20000);
select schedule_session(pg_temp.req('sp_child'), now() + interval '2 days', 45, 0);
select schedule_session(pg_temp.req('sp_child'), now() + interval '3 days', 30, 15000);
select schedule_session(pg_temp.req('sp_child'), now() + interval '4 days', 75, 10000);
select schedule_session(pg_temp.req('sp_child'), now() + interval '5 days', 90, 30000);
select schedule_session(pg_temp.req('sp_child'), now() + interval '6 days', 120, 40000);

-- ---------- who may pay ----------
select pg_temp.refused('select pay_session(pg_temp.se(60))', 'not found', 'the tutor cannot pay their own session');
select pg_temp.yes((select bool_and((x->>'online') = 'false' and x->'payment' = 'null'::jsonb) from jsonb_array_elements(my_sessions()) x), 'no payments yet, online off');
reset role;
select pg_temp.login('sp_other'); set role authenticated;
select pg_temp.refused('select pay_session(pg_temp.se(60))', 'not found', 'another family cannot pay or find it');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused('select pay_session(pg_temp.se(60))', '', 'signed out: nothing');
reset role;
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.refused('select pay_session(pg_temp.se(45))', 'no fee', 'a free session has nothing to pay');
select pg_temp.refused('select pay_session(pg_temp.se(60), ''chapa'')', 'not switched on', 'no online checkout while it is off');
select pg_temp.refused('select pay_session(pg_temp.se(60), ''waived'')', 'not switched on', 'a family cannot waive');
select pg_temp.refused('insert into payments (session_id, amount_minor, provider, status) values (pg_temp.se(60), 20000, ''manual'', ''paid'')', '', 'no direct writes');
select pg_temp.refused('select record_payment_result(''ask-x'', true)', '', 'a family cannot say the provider paid');

-- ---------- paying the tutor directly ----------
select pay_session(pg_temp.se(60));
select pg_temp.yes(pg_temp.pay(60)->>'status' = 'pending' and pg_temp.pay(60)->>'provider' = 'manual' and pg_temp.pay(60)->>'claimed_at' is not null, 'waiting for the tutor');
select pg_temp.yes(pg_temp.told('sp_tutor', 'payment.claimed') = 1, 'the tutor is told once');
select pay_session(pg_temp.se(60));
reset role;
select pg_temp.login('sp_child'); set role authenticated;
select pay_session(pg_temp.se(60));      -- the learner may say it too (as for a course); nothing new happens
reset role;
select pg_temp.yes(pg_temp.told('sp_tutor', 'payment.claimed') = 1 and (select count(*) = 1 from payments where session_id = pg_temp.se(60)), 'pressing again changes nothing');
select pg_temp.yes((pg_temp.row_of(60)).course_title like 'Tutoring: Maths%' and (pg_temp.row_of(60)).course_id is null and (pg_temp.row_of(60)).payer_id = pg_temp.uid('sp_parent'), 'the record names the session');

-- ---------- who may see and answer it ----------
select pg_temp.login('sp_tutor'); set role authenticated;
select pg_temp.yes(pg_temp.pay(60)->>'status' = 'pending' and (select count(*) = 0 from payments), 'the tutor sees the state, not the payment rows');
select pg_temp.refused('select pay_session(pg_temp.se(60))', 'not found', 'the tutor still cannot pay');
reset role;
select pg_temp.login('sp_tutor2'); set role authenticated;
select pg_temp.refused('select answer_manual_payment((pg_temp.row_of(60)).id, true)', 'not found', 'another tutor cannot answer');
reset role;
select pg_temp.login('sp_other'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from payments) and my_payments() = '[]'::jsonb, 'another family sees no payment');
reset role;
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from payments) and jsonb_array_length(my_payments()) = 1, 'the parent sees their own');
select pg_temp.refused('select answer_manual_payment((pg_temp.row_of(60)).id, true)', 'not found', 'the payer cannot confirm it');
reset role;

-- not received, then pay again, then received
select pg_temp.login('sp_tutor'); set role authenticated;
select answer_manual_payment((pg_temp.row_of(60)).id, false);
reset role;
select pg_temp.yes((pg_temp.row_of(60)).status = 'failed' and pg_temp.told('sp_parent', 'payment.failed') = 1, 'the family is told it did not arrive');
select pg_temp.yes((select link = '#my/tutors/mine' from notifications where user_id = pg_temp.uid('sp_parent') and kind = 'payment.failed'), 'and the notice opens their sessions');
update payments set created_at = created_at - interval '1 minute' where status = 'failed';   -- one transaction has one clock; real calls do not
select pg_temp.login('sp_parent'); set role authenticated;
select pay_session(pg_temp.se(60));
reset role;
select pg_temp.login('sp_tutor'); set role authenticated;
select answer_manual_payment((pg_temp.row_of(60)).id, true);
reset role;
select pg_temp.yes((pg_temp.row_of(60)).status = 'paid' and pg_temp.told('sp_parent', 'payment.paid') = 1 and pg_temp.told('sp_child', 'payment.paid') = 1, 'paid, and both are told');
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.refused('select pay_session(pg_temp.se(60))', 'already paid', 'not paid twice');
reset role;

-- in Amharic for a reader who chose it
update profiles set lang = 'am' where username = 'sp_parent';
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.yes((select title = 'ክፍያዎ ደርሷል' from my_notifications(50) where kind = 'payment.paid'), 'the notice is read in Amharic');
reset role;
update profiles set lang = 'en' where username = 'sp_parent';

-- ---------- a cancelled session ----------
-- paid, then cancelled: both sides are told to settle it, and the tutor can mark it given back
select pg_temp.login('sp_parent'); set role authenticated;
select set_session(pg_temp.se(60), 'cancelled');
reset role;
select pg_temp.yes(pg_temp.told('sp_tutor', 'payment.return') = 1 and pg_temp.told('sp_parent', 'payment.return') = 1 and (pg_temp.row_of(60)).status = 'paid', 'money to give back is said to both');
select pg_temp.login('sp_tutor'); set role authenticated;
select refund_payment((pg_temp.row_of(60)).id, 'Cancelled');
select pg_temp.yes(pg_temp.pay(60)->>'status' = 'refunded', 'given back');
reset role;
-- said "I paid", then cancelled: the tutor can still answer, and a "yes" asks for the money back
select pg_temp.login('sp_parent'); set role authenticated;
select pay_session(pg_temp.se(30));
reset role;
select pg_temp.login('sp_tutor'); set role authenticated;
select set_session(pg_temp.se(30), 'cancelled');
select pg_temp.yes(pg_temp.pay(30)->>'status' = 'pending', 'the reported payment is kept to be answered');
select answer_manual_payment((pg_temp.row_of(30)).id, true);
reset role;
select pg_temp.yes(pg_temp.told('sp_tutor', 'payment.return') = 2 and (select count(*) = 1 from notifications where user_id = pg_temp.uid('sp_parent') and template = 'session_fee_return_family' and kind = 'payment.paid'), 'and the family is told to ask for it back');
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.refused('select pay_session(pg_temp.se(30))', 'cancelled', 'a cancelled session is not paid');
reset role;

-- ---------- online checkout, once the team switches it on ----------
select pg_temp.login('sp_admin'); set role authenticated;
select set_payments_setting(true);
reset role;
select pg_temp.login('sp_parent'); set role authenticated;
select pg_temp.yes((select bool_and((x->>'online')::boolean) from jsonb_array_elements(my_sessions()) x), 'the timetable says online is on');
select pay_session(pg_temp.se(75), 'chapa');
select pg_temp.yes(pg_temp.pay(75)->>'provider' = 'chapa' and pg_temp.pay(75)->>'claimed_at' is null, 'an online payment waits for the provider');
select pay_session(pg_temp.se(75), 'manual');    -- changed their mind before finishing: the online one is dropped
select pg_temp.yes(pg_temp.pay(75)->>'provider' = 'manual', 'now waiting for the tutor');
select pg_temp.refused('select pay_session(pg_temp.se(75), ''chapa'')', 'already told', 'not online while the tutor is answering');
select pay_session(pg_temp.se(90), 'chapa');
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.yes(record_payment_result((pg_temp.row_of(90)).tx_ref, true, 'CH-1', 30000, 'ETB') = 'paid', 'the provider confirms');
select pg_temp.yes(record_payment_result((pg_temp.row_of(90)).tx_ref, true, 'CH-1', 30000, 'ETB') = 'paid', 'the same news again changes nothing');
select pg_temp.yes(pg_temp.told('sp_tutor', 'payment.paid') = 1 and (select link = '#lectures' from notifications where user_id = pg_temp.uid('sp_tutor') and kind = 'payment.paid'), 'the tutor is told once');
-- a checkout left open is dropped when the session is cancelled, and money that still arrives is marked to be returned
select pg_temp.login('sp_parent'); set role authenticated;
select pay_session(pg_temp.se(120), 'chapa');
select set_session(pg_temp.se(120), 'cancelled');
select pg_temp.yes((pg_temp.row_of(120)).status = 'cancelled', 'the open checkout is dropped');
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.yes(record_payment_result((pg_temp.row_of(120)).tx_ref, true, 'CH-2', 40000, 'ETB') = 'paid', 'money taken is recorded');
select pg_temp.yes((pg_temp.row_of(120)).note like '%to be returned%' and (select count(*) = 1 from notifications where user_id = pg_temp.uid('sp_parent') and kind = 'payment.paid' and params->>'date' = (session_notice(pg_temp.se(120))->>'date') and template = 'session_fee_return_family'), 'and marked to be returned');

-- ---------- a payment is for one thing ----------
select pg_temp.refused('insert into payments (course_id, session_id, amount_minor, provider) values (gen_random_uuid(), pg_temp.se(90), 100, ''manual'')', '', 'never a course and a session at once');
rollback;
select 'session payment tests passed';
