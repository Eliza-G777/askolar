-- Askolar, decision D2: a child's tutor request waits for a linked parent, and the tutor sees nothing of it until
-- the parent says yes. Everything is inside a transaction that is rolled back.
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
-- (named by tutor: everything here happens in one transaction, so the request times are all the same)
create or replace function pg_temp.req(child text, tutor text default 'tp_tutor') returns uuid language sql security definer as $$
  select r.id from public.tutor_requests r join public.profiles p on p.id = r.requester_id join public.profiles t on t.id = r.tutor_id
   where p.username = child and t.username = tutor
$$;
create or replace function pg_temp.seen(child text) returns bigint language sql as $$
  select count(*) from public.tutor_requests where requester_id = pg_temp.uid(child)
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tp_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['tp_tutor', 'tp_tutor2', 'tp_child', 'tp_lonely', 'tp_grown', 'tp_parent', 'tp_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('tp_tutor', 'tp_tutor2');
update profiles set role = 'student', age_band = null where username in ('tp_child', 'tp_lonely');
update profiles set role = 'student', age_band = 'adult' where username = 'tp_grown';
update profiles set role = 'parent' where username in ('tp_parent', 'tp_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true
  from profiles where username in ('tp_tutor', 'tp_tutor2');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('tp_parent'), pg_temp.uid('tp_child'), 'parent', 'active');
set session_replication_role = origin;

-- ---------- a child asks ----------
select pg_temp.login('tp_child'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor'), 'Maths', 'online', '', 'Saturdays', 'I find fractions hard', 'Child', '9', true);
select pg_temp.yes((select status = 'waiting_parent' and needs_parent and parent_ok is null from tutor_requests where id = pg_temp.req('tp_child')), 'a child''s request waits for a parent');
select pg_temp.refused('select request_tutor(pg_temp.uid(''tp_tutor''), ''Maths'', ''online'', '''', '''', '''', '''', '''', true)', 'already', 'no second open request with the same tutor');
select pg_temp.refused('select answer_child_tutor_request(pg_temp.req(''tp_child''), true)', 'not found', 'a child cannot approve their own request');
select pg_temp.refused('select request_tutor(pg_temp.uid(''tp_tutor2''), ''Maths'', ''in_person'', ''Bole'', '''', '''', '''', '''', true)', 'parent', 'a child still cannot ask for in person');
reset role;

-- the tutor sees nothing: no row, no name, no notification, no way to act on it
select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.yes(pg_temp.seen('tp_child') = 0 and (select count(*) from tutor_requests) = 0, 'the tutor cannot read a waiting request');
select pg_temp.yes((select count(*) = 0 from tutor_request_people(array[pg_temp.uid('tp_child')])), 'the tutor cannot learn the child''s name');
select pg_temp.yes((select count(*) = 0 from notifications where kind like 'tutor.%'), 'the tutor is not told');
select pg_temp.yes((select count(*) = 0 from next_up() where kind = 'request'), 'nothing to answer appears');
select pg_temp.refused('select set_tutor_request(pg_temp.req(''tp_child''), ''accepted'')', 'not found', 'the tutor cannot accept it');
select pg_temp.refused('insert into tutor_messages (request_id, body) values (pg_temp.req(''tp_child''), ''hello'')', '', 'the tutor cannot write to it');
reset role;

-- someone else's parent sees nothing and cannot answer
select pg_temp.login('tp_other'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from tutor_requests), 'another parent cannot read it');
select pg_temp.refused('select answer_child_tutor_request(pg_temp.req(''tp_child''), true)', 'not found', 'another parent cannot approve it');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused('select answer_child_tutor_request(pg_temp.req(''tp_child''), true)', '', 'a visitor cannot approve anything');
reset role;

-- the linked parent sees it, is asked, and says yes
select pg_temp.login('tp_parent'); set role authenticated;
select pg_temp.yes((select count(*) = 1 and min(message) = 'I find fractions hard' from tutor_requests), 'the parent reads their child''s request');
select pg_temp.yes((select count(*) = 1 from notifications where kind = 'tutor.approval' and body like '%Maths%'), 'the parent is asked');
select pg_temp.yes((select count(*) = 1 and min(n) = 1 from next_up() where kind = 'approve'), 'it is the parent''s next thing to do');
select pg_temp.yes((select name from tutor_request_people(array[pg_temp.uid('tp_child')]) limit 1) = 'Child Bekele', 'the parent sees their child''s full name');
select answer_child_tutor_request(pg_temp.req('tp_child'), true);
select pg_temp.refused('select answer_child_tutor_request(pg_temp.req(''tp_child''), false)', 'already', 'an answer is given once');
reset role;

-- now the tutor sees it, with a short name
select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.yes((select count(*) = 1 and min(status) = 'requested' from tutor_requests), 'after the yes the tutor reads the request');
select pg_temp.yes((select count(*) = 1 from notifications where kind = 'tutor.request' and body like 'Child B.%' and body not like '%Bekele%'), 'the notification carries a short name only');
select pg_temp.yes((select name from tutor_request_people(array[pg_temp.uid('tp_child')]) limit 1) = 'Child B.', 'and so does the name in the list');
select set_tutor_request(pg_temp.req('tp_child'), 'accepted');
reset role;
select pg_temp.login('tp_child'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from notifications where kind = 'tutor.approval.yes'), 'the child is told the parent said yes');
reset role;

-- ---------- a parent says no ----------
select pg_temp.login('tp_child'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor2'), 'Physics', 'online', '', '', '', '', '', true);
reset role; select pg_temp.login('tp_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('tp_child', 'tp_tutor2'), false);
reset role; select pg_temp.login('tp_tutor2'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from tutor_requests) and (select count(*) = 0 from notifications where kind like 'tutor.%'), 'a refused request never reaches the tutor');
reset role; select pg_temp.login('tp_child'); set role authenticated;
select pg_temp.yes((select status from tutor_requests where id = pg_temp.req('tp_child', 'tp_tutor2')) = 'parent_declined'
  and (select count(*) = 1 from notifications where kind = 'tutor.approval.no'), 'the child is told the parent said no');
reset role;

-- ---------- a child with no linked parent; cancelling while it waits ----------
select pg_temp.login('tp_lonely'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor'), 'Maths', 'online', '', '', '', '', '', true);
select pg_temp.yes((select status from tutor_requests where id = pg_temp.req('tp_lonely')) = 'waiting_parent', 'it waits with no parent linked');
reset role;
-- a parent linked afterwards can answer it
set session_replication_role = replica;
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('tp_other'), pg_temp.uid('tp_lonely'), 'parent', 'active');
set session_replication_role = origin;
select pg_temp.login('tp_other'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from next_up() where kind = 'approve'), 'a parent linked later finds it waiting');
reset role;
select pg_temp.login('tp_lonely'); set role authenticated;
select set_tutor_request(pg_temp.req('tp_lonely'), 'cancelled');
reset role; select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.yes(pg_temp.seen('tp_lonely') = 0 and (select count(*) = 0 from notifications where kind = 'tutor.request.cancelled'), 'the tutor never hears of a cancelled waiting request');
reset role;

-- ---------- adults and parents ask directly ----------
select pg_temp.login('tp_grown'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor'), 'Maths', 'online', '', '', '', '', '', true);
select pg_temp.yes((select status = 'requested' and not needs_parent from tutor_requests where id = pg_temp.req('tp_grown')), 'an adult student asks directly');
reset role; select pg_temp.login('tp_parent'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor2'), 'Maths', 'in_person', 'Bole', '', '', 'Child', '9', true);
select pg_temp.yes((select status = 'requested' from tutor_requests where requester_id = pg_temp.uid('tp_parent')), 'a parent asks directly, also for in person');
reset role; select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.yes(pg_temp.seen('tp_grown') = 1, 'the tutor sees the adult''s request');
reset role;

rollback;
select 'tutor parent ok: ok';
