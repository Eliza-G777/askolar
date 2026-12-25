-- Askolar: lab results saved to a lecture. A student writes and reads their own; the course's teachers read them;
-- nobody else does, and nobody writes the table directly. Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', pg_temp.uid(p), 'role', 'authenticated')::text end, false)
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

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'lr_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['lr_teacher', 'lr_abel', 'lr_hana', 'lr_farteacher', 'lr_far']) n;
set session_replication_role = replica;
insert into schools (id, slug, name, status) values ('1ab00000-0000-4000-8000-000000000002', 'lab-results-far', 'Far School', 'active');
update profiles set role = 'teacher', school_id = default_school() where username = 'lr_teacher';
update profiles set role = 'student', school_id = default_school() where username in ('lr_abel', 'lr_hana');
update profiles set role = 'teacher', school_id = '1ab00000-0000-4000-8000-000000000002' where username = 'lr_farteacher';
update profiles set role = 'student', school_id = '1ab00000-0000-4000-8000-000000000002' where username = 'lr_far';
insert into courses (id, school_id, title, subject_id, published, created_by)
values ('1abc0000-0000-4000-8000-000000000001', default_school(), 'Waves', 'physics', true, pg_temp.uid('lr_teacher'));
insert into lessons (id, course_id, position, title, lab_id, release_at) values
  ('1abd0000-0000-4000-8000-000000000001', '1abc0000-0000-4000-8000-000000000001', 1, 'The pendulum', 'pendulum-energy', null),
  ('1abd0000-0000-4000-8000-000000000002', '1abc0000-0000-4000-8000-000000000001', 2, 'No lab here', '', null),
  ('1abd0000-0000-4000-8000-000000000003', '1abc0000-0000-4000-8000-000000000001', 3, 'Next month', 'pendulum-energy', now() + interval '30 days');
set session_replication_role = origin;

-- ---------- A student saves what they found ----------
set role authenticated;
select pg_temp.login('lr_abel');
select null from save_lab_result('1abd0000-0000-4000-8000-000000000001', '  A longer string swings more slowly.  ',
  jsonb_build_array(jsonb_build_object('label', 'Length', 'value', '1 m'), jsonb_build_object('label', repeat('x', 200), 'value', '2.01 s'),
                    jsonb_build_object('label', '', 'value', 'nothing'), 'not an object'::text, jsonb_build_object('label', 'no value')));
select pg_temp.yes(count(*) = 1 and bool_and(note = 'A longer string swings more slowly.' and lab_id = 'pendulum-energy'
  and course_id = '1abc0000-0000-4000-8000-000000000001' and jsonb_array_length(readings) = 2 and length(readings->1->>'label') = 80),
  'the result is saved, trimmed, with only real readings') from lab_results;
select null from save_lab_result('1abd0000-0000-4000-8000-000000000001', 'It takes about 2 s.', '[]');
select pg_temp.yes(count(*) = 1 and bool_and(note = 'It takes about 2 s.' and readings = '[]'::jsonb), 'saving again changes the same result') from lab_results;

select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000001', '   ', '[]') $$, 'write what you found', 'an empty result');
select pg_temp.refused(format('select save_lab_result(%L, %L)', '1abd0000-0000-4000-8000-000000000001', repeat('a', 2001)), 'under 2000', 'a very long note');
select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000002', 'x') $$, 'no lab', 'a lecture without a lab');
select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000003', 'x') $$, 'not open', 'a lecture not released yet');
select pg_temp.refused($$ insert into lab_results (user_id, lesson_id, course_id, lab_id, note) values (auth.uid(), '1abd0000-0000-4000-8000-000000000002', '1abc0000-0000-4000-8000-000000000001', 'x', 'y') $$, '', 'writing the table directly');
select pg_temp.refused($$ update lab_results set note = 'changed' $$, '', 'changing the table directly');
select pg_temp.refused($$ delete from lab_results $$, '', 'deleting from the table directly');

-- ---------- Who can read it ----------
select pg_temp.login('lr_hana');
select pg_temp.yes(count(*) = 0, 'a classmate sees nothing of it') from lab_results;
select pg_temp.yes(lesson_lab_results('1abd0000-0000-4000-8000-000000000001') = '[]'::jsonb, 'a student cannot list the class''s results');

select pg_temp.login('lr_far');
select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000001', 'x') $$, 'not open', 'a student of another school');

select pg_temp.login('lr_teacher');
select pg_temp.yes(count(*) = 1, 'the teacher reads the class''s results') from lab_results;
select pg_temp.yes(jsonb_array_length(j) = 1 and j->0->>'name' = 'Abel Bekele' and j->0->>'note' = 'It takes about 2 s.', 'with the student''s name')
  from lesson_lab_results('1abd0000-0000-4000-8000-000000000001') j;
select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000001', 'x') $$, 'saved by students', 'a teacher''s own result');

select pg_temp.login('lr_farteacher');
select pg_temp.yes(count(*) = 0, 'another school''s teacher sees nothing') from lab_results;
select pg_temp.yes(lesson_lab_results('1abd0000-0000-4000-8000-000000000001') = '[]'::jsonb, 'nor through the list');

set role anon;
select pg_temp.login(null);
select pg_temp.refused($$ select save_lab_result('1abd0000-0000-4000-8000-000000000001', 'x') $$, '', 'saving without an account');
select pg_temp.refused($$ select lesson_lab_results('1abd0000-0000-4000-8000-000000000001') $$, '', 'listing without an account');
select pg_temp.refused($$ select * from lab_results $$, '', 'reading without an account');
rollback;
reset role;
select 'lab results tests passed';
