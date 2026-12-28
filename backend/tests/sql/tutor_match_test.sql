-- Askolar: one request to every matching tutor (the first to accept gets it), "available now", and courses that open at once.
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
create or replace function pg_temp.call(who text, subj text default 'Maths') returns uuid language sql security definer as $$
  select c.id from public.tutor_calls c join public.profiles p on p.id = c.requester_id where p.username = who and c.subject = subj
$$;
create or replace function pg_temp.told(who text, k text) returns bigint language sql security definer as $$
  select count(*) from public.notifications n join public.profiles p on p.id = n.user_id where p.username = who and n.kind = k
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tm_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['tm_t1', 'tm_t2', 'tm_chem', 'tm_new', 'tm_child', 'tm_grown', 'tm_parent', 'tm_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('tm_t1', 'tm_t2', 'tm_chem', 'tm_new');
update profiles set role = 'student', age_band = null where username = 'tm_child';
update profiles set role = 'student', age_band = 'adult' where username = 'tm_grown';
update profiles set role = 'parent' where username in ('tm_parent', 'tm_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Tutor', 'A test tutor who teaches grades 9 to 12 every week.', case when username = 'tm_chem' then array['chemistry'] else array['math'] end, array['9'], true, username <> 'tm_t2',
  case when username = 'tm_new' then 'submitted' else 'approved' end, true, username <> 'tm_new', username <> 'tm_new' from profiles where username in ('tm_t1', 'tm_t2', 'tm_chem', 'tm_new');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('tm_parent'), pg_temp.uid('tm_child'), 'parent', 'active');
set session_replication_role = origin;

-- ---------- a child asks: no tutor sees anything before a parent's yes ----------
select pg_temp.login('tm_child'); set role authenticated;
select call_tutors('math', 'Maths', 'online', '', 'Saturdays', 'I find fractions hard', 'Child', '9', 200, true);
select pg_temp.yes((select status = 'waiting_parent' and needs_parent from tutor_calls where id = pg_temp.call('tm_child')), 'a child''s request waits for a parent');
select pg_temp.refused('select call_tutors(''math'', ''Maths'', ''in_person'', ''Bole'', '''', '''', '''', '''', null, true)', 'parent', 'a child cannot ask for in person');
select pg_temp.refused('select call_tutors(''math'', ''Maths'', ''online'')', 'safety rules', 'the rules have to be accepted');
select pg_temp.refused('select answer_child_tutor_call(pg_temp.call(''tm_child''), true)', 'not found', 'a child cannot approve their own request');
select pg_temp.refused('update tutor_calls set status = ''open''', 'permission', 'a page cannot change a row');
select pg_temp.refused('insert into tutor_calls (requester_id, subject_id, subject, mode, agreed_at, expires_at) values (auth.uid(), ''math'', ''Maths'', ''online'', now(), now())', 'permission', 'a page cannot write a row');
select pg_temp.refused('select announce_tutor_call(pg_temp.call(''tm_child''))', 'permission', 'the helper is not callable');
reset role;
select pg_temp.yes(pg_temp.told('tm_parent', 'tutor.approval') = 1 and pg_temp.told('tm_t1', 'tutor.call') = 0, 'the parent is asked, no tutor is told');
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb and (select count(*) = 0 from tutor_calls), 'a tutor sees nothing while it waits');
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_child''))', 'no longer open', 'and cannot take it');
reset role;
select pg_temp.login('tm_other'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from tutor_calls) and my_tutor_calls() = '[]'::jsonb, 'another parent cannot read it');
select pg_temp.refused('select answer_child_tutor_call(pg_temp.call(''tm_child''), true)', 'not found', 'another parent cannot approve it');
select pg_temp.refused('select cancel_tutor_call(pg_temp.call(''tm_child''))', 'not found', 'another parent cannot cancel it');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused('select open_tutor_calls()', 'permission', 'a visitor cannot list requests');
select pg_temp.refused('select count(*) from tutor_calls', 'permission', 'a visitor cannot read the table');
reset role;

-- ---------- the parent says yes: matching listed tutors see it, without a name ----------
select pg_temp.login('tm_parent'); set role authenticated;
select pg_temp.yes(my_tutor_calls()->0->>'child' = 'Child Bekele', 'the parent sees whose request it is');
select answer_child_tutor_call(pg_temp.call('tm_child'), true);
select pg_temp.refused('select answer_child_tutor_call(pg_temp.call(''tm_child''), false)', 'already', 'answered once');
reset role;
select pg_temp.yes(pg_temp.told('tm_t1', 'tutor.call') = 1 and pg_temp.told('tm_t2', 'tutor.call') = 1 and pg_temp.told('tm_chem', 'tutor.call') = 0 and pg_temp.told('tm_new', 'tutor.call') = 0,
  'tutors of the subject are told; others, and tutors still being checked, are not');
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.yes(jsonb_array_length(open_tutor_calls()) = 1 and open_tutor_calls()->0->>'learner_grade' = '9', 'the tutor sees the request');
select pg_temp.yes(open_tutor_calls()::text not like '%Bekele%' and open_tutor_calls()::text not like '%Child%' and not (open_tutor_calls()->0 ? 'requester_id'), 'with no name and no id of the child');
select pg_temp.yes((select count(*) = 0 from tutor_calls), 'the row itself stays closed to tutors');
reset role;
select pg_temp.login('tm_chem'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb, 'a tutor of another subject does not see it');
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_child''))', 'not found', 'and cannot take it');
reset role;
select pg_temp.login('tm_new'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb, 'an unchecked tutor sees no requests');
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_child''))', 'not found', 'an unchecked tutor cannot take one');
select pg_temp.refused('select set_tutor_available(3)', 'lists your', 'an unchecked tutor cannot be available');
reset role;

-- ---------- the first tutor gets it, and it is an ordinary accepted request ----------
select pg_temp.login('tm_t1'); set role authenticated;
select take_tutor_call(pg_temp.call('tm_child'));
select pg_temp.yes((select count(*) = 1 and bool_and(status = 'accepted' and needs_parent and parent_ok and learner_grade = '9') from tutor_requests), 'the tutor has an accepted request');
insert into tutor_messages (request_id, body) select id, 'Hello' from tutor_requests;
reset role;
select pg_temp.login('tm_t2'); set role authenticated;
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_child''))', 'faster', 'the second tutor is too late');
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb and (select count(*) = 0 from tutor_requests), 'and sees nothing of it');
reset role;
select pg_temp.yes(pg_temp.told('tm_child', 'tutor.request.accepted') = 1 and pg_temp.told('tm_parent', 'tutor.approval') = 2, 'the child and the parent learn who accepted');
select pg_temp.login('tm_parent'); set role authenticated;
select pg_temp.yes(my_tutor_calls()->0->'tutor'->>'username' = 'tm_t1', 'the parent sees the tutor');
select cancel_tutor_call(pg_temp.call('tm_child'));
select pg_temp.refused('select cancel_tutor_call(pg_temp.call(''tm_child''))', 'not possible', 'ended once');
select pg_temp.yes((select bool_and(status = 'cancelled') from tutor_requests), 'a parent can end it after a tutor accepted');
reset role;
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.refused('insert into tutor_messages (request_id, body) select id, ''Still there?'' from tutor_requests', '', 'and the tutor can write no more');
reset role;

-- ---------- grown-ups, limits, in person, blocking, expiry ----------
select pg_temp.login('tm_grown'); set role authenticated;
select call_tutors('math', 'Maths', 'online', 'My house 5', '', 'Algebra', 'Grown', 'University', null, true);
select pg_temp.yes((select status = 'open' and area = '' from tutor_calls), 'an adult''s request opens at once, and online keeps no area');
select call_tutors('chemistry', 'Chemistry', 'online', '', '', '', '', '', null, true);
select pg_temp.refused('select call_tutors(''math'', ''Physics'', ''online'', '''', '''', '''', '''', '''', null, true)', '2 open', 'two open requests at most');
select cancel_tutor_call(pg_temp.call('tm_grown', 'Chemistry'));
select pg_temp.yes(my_data()->'tutoring'->'requests_to_every_tutor'->0->>'your_message' = 'Algebra', 'the download of my data has it');
reset role;
insert into person_blocks (user_id, blocked_id) values (pg_temp.uid('tm_grown'), pg_temp.uid('tm_t1'));
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb, 'a tutor the family blocked does not see it');
reset role;
delete from person_blocks where user_id = pg_temp.uid('tm_grown');
select pg_temp.login('tm_parent'); set role authenticated;
select call_tutors('math', 'Maths', 'in_person', 'Bahir Dar', '', '', 'Sara', '9', null, true);
reset role;
select pg_temp.login('tm_t2'); set role authenticated;
select pg_temp.yes(jsonb_array_length(open_tutor_calls()) = 1, 'a tutor who teaches only online does not see the in-person request');
reset role;
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.yes(jsonb_array_length(open_tutor_calls()) = 2, 'one who teaches both ways sees both');
select pg_temp.yes(set_tutor_available(3) between now() + interval '2 hours' and now() + interval '4 hours', 'available for three hours');
select pg_temp.yes((select bool_or(x->>'username' = 'tm_t1' and (x->>'available_until')::timestamptz > now()) from jsonb_array_elements(tutor_directory()) x), 'families see it');
select pg_temp.yes(set_tutor_available(99) <= now() + interval '12 hours' and set_tutor_available(0) is null, 'twelve hours at most, and it can be switched off');
reset role;
update tutor_calls set expires_at = now() - interval '1 minute' where requester_id = pg_temp.uid('tm_grown');
select pg_temp.login('tm_t2'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb, 'an old request is gone');
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_grown''))', 'no longer open', 'and cannot be taken');
reset role;
set session_replication_role = replica; update tutor_profiles set status = 'suspended' where user_id = pg_temp.uid('tm_t1'); set session_replication_role = origin;
select pg_temp.login('tm_t1'); set role authenticated;
select pg_temp.yes(open_tutor_calls() = '[]'::jsonb, 'a paused tutor sees no requests');
select pg_temp.refused('select take_tutor_call(pg_temp.call(''tm_parent''))', '', 'a paused tutor cannot take one');
reset role;
set session_replication_role = replica; update tutor_profiles set status = 'approved' where user_id = pg_temp.uid('tm_t1'); set session_replication_role = origin;

-- ---------- a course that opens at once ----------
select pg_temp.login('tm_t1'); set role authenticated;
insert into courses (id, title, published) values ('00000000-0000-4000-8000-0000000000c1', 'Algebra in a week', true);
select set_course_price('00000000-0000-4000-8000-0000000000c1', 15000, 'Telebirr');
select set_course_instant('00000000-0000-4000-8000-0000000000c1', true);
reset role;
select pg_temp.login('tm_t2'); set role authenticated;
select pg_temp.refused('select set_course_instant(''00000000-0000-4000-8000-0000000000c1'', false)', 'not found', 'only its own tutor changes it');
reset role;
select pg_temp.login('tm_grown'); set role authenticated;
select pg_temp.yes((tutor_course_page('00000000-0000-4000-8000-0000000000c1')->>'instant')::boolean, 'the page says it opens at once');
select pg_temp.yes(ask_tutor_course('00000000-0000-4000-8000-0000000000c1', true) = 'active', 'the place is there at once');
select pg_temp.yes(not course_visible('00000000-0000-4000-8000-0000000000c1'), 'but the lectures wait for the fee');
reset role;
select pg_temp.login('tm_child'); set role authenticated;
select ask_tutor_course('00000000-0000-4000-8000-0000000000c1', true);
reset role;
select pg_temp.yes(pg_temp.told('tm_parent', 'tutor.course.guardian') = 1, 'a parent is told about a child''s place');
select pg_temp.login('tm_parent'); set role authenticated;
select set_course_place('00000000-0000-4000-8000-0000000000c1', pg_temp.uid('tm_child'), 'stopped');
reset role;
select pg_temp.login('tm_child'); set role authenticated;
select pg_temp.refused('select ask_tutor_course(''00000000-0000-4000-8000-0000000000c1'', true)', 'parent', 'a place a parent ended does not open again');
reset role;
select pg_temp.login('tm_t1'); set role authenticated;
select set_course_place('00000000-0000-4000-8000-0000000000c1', pg_temp.uid('tm_grown'), 'removed');
reset role;
select pg_temp.login('tm_grown'); set role authenticated;
select pg_temp.refused('select ask_tutor_course(''00000000-0000-4000-8000-0000000000c1'', true)', 'ended this place', 'nor one the tutor ended');
reset role;
rollback;
select 'tutor match tests passed';
