-- Supademy: before the lesson, a brief. Off by default; a family turns it on for one tutor relationship; then,
-- and only then, that tutor reads which subjects the student's last-21-days marks were weak in, and which labs
-- they started but did not finish. Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.req(child text, tutor text) returns uuid language sql security definer as $$
  select r.id from public.tutor_requests r join public.profiles p on p.id = r.requester_id join public.profiles t on t.id = r.tutor_id
   where p.username = child and t.username = tutor
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tb_', ''))), '{"brana":true}'
from unnest(array['tb_tutor', 'tb_tutor2', 'tb_child', 'tb_parent', 'tb_other', 'tb_grown']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('tb_tutor', 'tb_tutor2');
update profiles set role = 'student', age_band = null where username = 'tb_child';
update profiles set role = 'student', age_band = 'adult' where username = 'tb_grown';
update profiles set role = 'parent' where username in ('tb_parent', 'tb_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true
  from profiles where username in ('tb_tutor', 'tb_tutor2');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('tb_parent'), pg_temp.uid('tb_child'), 'parent', 'active');
insert into exams (id, title, subject_id, pass_mark, max_attempts, published)
  values ('44444444-4444-4000-8000-000000000001', 'Fractions', 'math', 60, 0, true);
insert into attempts (exam_id, user_id, percent, submitted_at)
  values ('44444444-4444-4000-8000-000000000001', pg_temp.uid('tb_child'), 40, now());
insert into lab_progress (user_id, lab_id, subject_id, completed, last_at)
  values (pg_temp.uid('tb_child'), 'circuit-builder', 'physics', false, now());
set session_replication_role = origin;

-- ---------- a child asks, the parent approves without sharing ----------
select pg_temp.login('tb_child'); set role authenticated;
select request_tutor(pg_temp.uid('tb_tutor'), 'Maths', 'online', '', '', '', 'Child', '9', true);
reset role;
select pg_temp.login('tb_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('tb_child', 'tb_tutor'), true);
reset role;
select pg_temp.login('tb_tutor'); set role authenticated;
select set_tutor_request(pg_temp.req('tb_child', 'tb_tutor'), 'accepted');
select pg_temp.refused($$ select tutor_lesson_brief(pg_temp.req('tb_child', 'tb_tutor')) $$, 'not shared yet, so no brief');
reset role;

-- the parent turns sharing on afterwards
select pg_temp.login('tb_parent'); set role authenticated;
select set_tutor_request_progress(pg_temp.req('tb_child', 'tb_tutor'), true);
select pg_temp.yes((select share_progress from tutor_requests where id = pg_temp.req('tb_child', 'tb_tutor')), 'the linked parent turned sharing on');
reset role;

-- now the tutor reads the brief: the weak subject and the unfinished lab
select pg_temp.login('tb_tutor'); set role authenticated;
select pg_temp.yes((select (tutor_lesson_brief(pg_temp.req('tb_child', 'tb_tutor'))->'weak_subjects'->0->>'subject') = 'math'), 'the weak subject from the last three weeks is read');
select pg_temp.yes((select (tutor_lesson_brief(pg_temp.req('tb_child', 'tb_tutor'))->'labs_to_finish'->0->>'lab_id') = 'circuit-builder'), 'the unfinished lab is read');
select pg_temp.refused($$ select tutor_lesson_brief(pg_temp.req('tb_child', 'tb_other')) $$, 'a request that does not exist for this tutor is refused');
reset role;

-- ---------- a stranger cannot read or toggle it ----------
select pg_temp.login('tb_other'); set role authenticated;
select pg_temp.refused($$ select tutor_lesson_brief(pg_temp.req('tb_child', 'tb_tutor')) $$, 'a tutor who is not this request''s tutor cannot read the brief');
select pg_temp.refused($$ select set_tutor_request_progress(pg_temp.req('tb_child', 'tb_tutor'), false) $$, 'an unlinked person cannot turn sharing off');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused($$ select tutor_lesson_brief(pg_temp.req('tb_child', 'tb_tutor')) $$, 'a visitor cannot read the brief');
reset role;

-- ---------- an adult student manages their own sharing, with no parent involved ----------
select pg_temp.login('tb_grown'); set role authenticated;
select request_tutor(pg_temp.uid('tb_tutor2'), 'Maths', 'online', '', '', '', '', '', true);
select pg_temp.yes((select not needs_parent from tutor_requests where id = pg_temp.req('tb_grown', 'tb_tutor2')), 'an adult student asks directly, no parent step');
reset role;
select pg_temp.login('tb_tutor2'); set role authenticated;
select set_tutor_request(pg_temp.req('tb_grown', 'tb_tutor2'), 'accepted');
reset role;
select pg_temp.login('tb_grown'); set role authenticated;
select set_tutor_request_progress(pg_temp.req('tb_grown', 'tb_tutor2'), true);
reset role;
select pg_temp.login('tb_tutor2'); set role authenticated;
select pg_temp.yes((select tutor_lesson_brief(pg_temp.req('tb_grown', 'tb_tutor2')) is not null), 'an adult student sharing for themselves lets the tutor read a brief (even with nothing to show)');
reset role;

rollback;
select 'tutor lesson brief: ok';
