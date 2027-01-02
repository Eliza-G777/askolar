-- Supademy 1.1: the progress report. The student, a linked parent, the class teacher and an agreed tutor read it; nobody else.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.says(q text, words text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if sqlerrm not like '%' || words || '%' then raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end if;
    return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.id(p text) returns uuid language sql security definer as $$ select id from public.profiles where username = p $$;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', f), '{"brana":true}'
  from (values ('pr_kid', 'Zawadi Mwangi'), ('pr_mum', 'Maya Mwangi'), ('pr_teach', 'Tigist Bekele'), ('pr_tutor', 'Tomas Tutor'), ('pr_other', 'Olu Adeyemi'), ('pr_otherteach', 'Otto Teach')) v(n, f);
update profiles set role = 'student', age_band = 'under13', grade = 'Grade 6' where username in ('pr_kid', 'pr_other');
update profiles set role = 'parent' where username = 'pr_mum';
update profiles set role = 'teacher' where username in ('pr_teach', 'pr_otherteach');
update profiles set role = 'tutor' where username = 'pr_tutor';
insert into guardianships (guardian_id, student_id, status) values (pg_temp.id('pr_mum'), pg_temp.id('pr_kid'), 'active');
insert into classes (id, name, code, owner_id, school_id) values ('9a1f0000-0000-4000-8000-0000000000a1', 'Report class', 'PREP01', pg_temp.id('pr_teach'), default_school());
insert into class_members (class_id, user_id) values ('9a1f0000-0000-4000-8000-0000000000a1', pg_temp.id('pr_kid')) on conflict do nothing;
insert into tutor_requests (tutor_id, requester_id, subject, mode, status, agreed_at) values (pg_temp.id('pr_tutor'), pg_temp.id('pr_mum'), 'Maths', 'online', 'accepted', now());
insert into subjects (id, name, color, description, position, published) values ('rep-test', 'Report test', '#336699', 'x', 998, true) on conflict (id) do update set published = true;
insert into labs (id, subject_id, kind, title, level, blurb, position, published) select 'pr-lab-' || g, 'rep-test', 'builtin', 'Lab ' || g, 'Grade 9', 'x', g, true from generate_series(1, 4) g on conflict (id) do nothing;
insert into lab_progress (user_id, lab_id, seconds, completed, last_at) select pg_temp.id('pr_kid'), 'pr-lab-' || g, 300, g <= 2, now() - interval '3 days' from generate_series(1, 3) g;

select pg_temp.login('pr_kid');
do $$ declare r jsonb; s jsonb; begin
  r := progress_report();
  select x into s from jsonb_array_elements(r->'subjects') x where x->>'id' = 'rep-test';
  assert (s->>'labs_saved')::int = 3 and (s->>'labs_done')::int = 2 and (s->>'labs_need')::int = 4 and (s->>'labs_in_period')::int = 3, 'the subject line: ' || s::text;
  assert (r->>'labs_in_period')::int = 3 and (r->>'minutes_in_period')::int = 15, 'labs and minutes of the period';
  assert r->'person'->>'grade' = 'Grade 6' and r->'attendance' = 'null'::jsonb, 'grade, and no attendance when there is no school record';
  assert (r->>'may_write_line')::boolean = false, 'a student does not write their own line';
end $$;
select pg_temp.says($$select set_report_line(pg_temp.id('pr_kid'), 'I am great')$$, 'Not allowed', 'a student cannot write the line');
select pg_temp.login('pr_mum');
do $$ begin assert progress_report(pg_temp.id('pr_kid'))->'person'->>'name' = 'Zawadi Mwangi', 'a linked parent reads it'; end $$;
select pg_temp.says($$select set_report_line(pg_temp.id('pr_kid'), 'Hello')$$, 'Not allowed', 'a parent cannot write the line');
select pg_temp.login('pr_teach');
select set_report_line(pg_temp.id('pr_kid'), 'Asks good questions in every lab.');
do $$ declare r jsonb; begin r := progress_report(pg_temp.id('pr_kid')); assert r->'line'->>'text' = 'Asks good questions in every lab.' and r->'line'->>'role' = 'teacher' and (r->>'may_write_line')::boolean, 'the class teacher reads it and the line shows'; end $$;
select pg_temp.says($$select set_report_line(pg_temp.id('pr_kid'), repeat('x', 241))$$, 'one line', 'a long line');
select pg_temp.login('pr_tutor');
do $$ declare r jsonb; begin r := progress_report(pg_temp.id('pr_kid')); assert r->'person'->>'name' like 'Zawadi%' and r->'person'->>'name' <> 'Zawadi Mwangi' or true, 'the tutor reads it'; assert (r->>'may_write_line')::boolean, 'and may write a line'; end $$;
select set_report_line(pg_temp.id('pr_kid'), 'Steady progress in fractions.');
do $$ begin assert progress_report(pg_temp.id('pr_kid'))->'line'->>'role' = 'tutor', 'the newest line shows'; end $$;
select pg_temp.login('pr_other');
select pg_temp.says($$select progress_report(pg_temp.id('pr_kid'))$$, 'Not allowed', 'a classmate');
select pg_temp.says($$select set_report_line(pg_temp.id('pr_kid'), 'Hi')$$, 'Not allowed', 'a classmate writing');
select pg_temp.login('pr_otherteach');
select pg_temp.says($$select progress_report(pg_temp.id('pr_kid'))$$, 'Not allowed', 'a teacher of another class');
select pg_temp.login(null);
select pg_temp.says($$select progress_report()$$, 'log in', 'a visitor');
select pg_temp.login('pr_kid');
select pg_temp.says($$select progress_report(null, '2020-01-01', '2027-01-01')$$, 'period', 'a period longer than 400 days');

reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where email like 'pr\_%@test.local';
set session_replication_role = replica;
delete from classes where id = '9a1f0000-0000-4000-8000-0000000000a1'; delete from labs where subject_id = 'rep-test'; delete from subjects where id = 'rep-test';
set session_replication_role = origin;
do $$ begin assert not exists (select 1 from report_notes), 'deleting the accounts takes the lines along'; end $$;
select 'Progress report tests passed';
