-- Supademy: after the lesson, a report. Only the request's own tutor can write one, only while the request is
-- accepted or finished; once written, the student, the approving parent, and the tutor can read it, nobody else.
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
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'lr_', ''))), '{"brana":true}'
from unnest(array['lr_tutor', 'lr_child', 'lr_parent', 'lr_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username = 'lr_tutor';
update profiles set role = 'student', age_band = null where username = 'lr_child';
update profiles set role = 'parent' where username in ('lr_parent', 'lr_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
  values (pg_temp.uid('lr_tutor'), 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true);
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('lr_parent'), pg_temp.uid('lr_child'), 'parent', 'active');
set session_replication_role = origin;

select pg_temp.login('lr_child'); set role authenticated;
select request_tutor(pg_temp.uid('lr_tutor'), 'Maths', 'online', '', '', '', 'Child', '9', true);
reset role;
select pg_temp.login('lr_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('lr_child', 'lr_tutor'), true);
reset role;

-- ---------- nobody can write a report before the tutor accepts ----------
select pg_temp.login('lr_tutor'); set role authenticated;
select pg_temp.refused($$ insert into lesson_reports (request_id, tutor_id, did) values (pg_temp.req('lr_child', 'lr_tutor'), pg_temp.uid('lr_tutor'), 'Fractions') $$, 'a report cannot be written before the request is accepted');
select set_tutor_request(pg_temp.req('lr_child', 'lr_tutor'), 'accepted');
reset role;

-- ---------- the tutor writes one, a student cannot write their own, a stranger cannot either ----------
select pg_temp.login('lr_child'); set role authenticated;
select pg_temp.refused($$ insert into lesson_reports (request_id, tutor_id, did) values (pg_temp.req('lr_child', 'lr_tutor'), pg_temp.uid('lr_child'), 'Fractions') $$, 'the student cannot write their own report');
reset role;
select pg_temp.login('lr_other'); set role authenticated;
select pg_temp.refused($$ insert into lesson_reports (request_id, tutor_id, did) values (pg_temp.req('lr_child', 'lr_tutor'), pg_temp.uid('lr_other'), 'Fractions') $$, 'a stranger cannot write a report for this request');
reset role;
select pg_temp.login('lr_tutor'); set role authenticated;
select pg_temp.refused($$ insert into lesson_reports (request_id, tutor_id) values (pg_temp.req('lr_child', 'lr_tutor'), pg_temp.uid('lr_tutor')) $$, 'a report with every field empty is refused');
insert into lesson_reports (request_id, tutor_id, did, went, practice, next)
  values (pg_temp.req('lr_child', 'lr_tutor'), pg_temp.uid('lr_tutor'), 'We covered fractions.', 'Went well.', 'Ten sums a day.', 'Decimals next time.');
reset role;

-- ---------- the student, the approving parent and the tutor can read it; a stranger cannot ----------
select pg_temp.login('lr_child'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from lesson_reports where request_id = pg_temp.req('lr_child', 'lr_tutor')), 'the student reads the report');
reset role;
select pg_temp.login('lr_parent'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from lesson_reports where request_id = pg_temp.req('lr_child', 'lr_tutor')), 'the approving parent reads the report too');
reset role;
select pg_temp.login('lr_other'); set role authenticated;
select pg_temp.yes((select not exists (select 1 from lesson_reports where request_id = pg_temp.req('lr_child', 'lr_tutor'))), 'a stranger parent reads nothing');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.yes((select not exists (select 1 from lesson_reports where request_id = pg_temp.req('lr_child', 'lr_tutor'))), 'a visitor reads nothing');
reset role;

rollback;
select 'lesson report: ok';
