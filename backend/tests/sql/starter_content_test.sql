-- =====================================================================
-- Supademy's own starter content (backend/supabase/content): it loads, twice without harm, shows the right things to the right
-- people, keeps every answer secret, and comes out again. It cleans up after itself, so no other test sees it.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '', false);

create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.nothing(q text, label text) returns void language plpgsql as $$
declare n int;
begin
  begin execute 'select count(*) from (' || q || ') x' into n; exception when insufficient_privilege then return; end;
  if n > 0 then raise exception 'SECURITY TEST FAILED: %', label; end if;
end $$;
create temp table before_run as select (select count(*) from public.courses) c, (select count(*) from public.competitions) k, (select count(*) from public.communities) m, (select count(*) from public.exams) e;
grant select on before_run to public;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (id, email) values ('50ade3ff-0000-4000-8000-000000000001', 'supademy.tutor@test.local') on conflict do nothing;
insert into public.profiles (id, username, full_name, role) values ('50ade3ff-0000-4000-8000-000000000001', 'supademy.tutor', 'Supademy team', 'tutor')
  on conflict (id) do update set username = excluded.username, full_name = excluded.full_name, role = 'tutor';
select null from set_config('request.jwt.claims', '', false);

\ir ../../supabase/content/supademy_starter.sql
update public.lessons set title = 'My own title' where id = '50ade300-0003-4000-8000-000000000201';
create temp table first_run as select (select starts_at from public.competitions where id = '50ade300-0013-4000-8000-000000000001') s, (select count(*) from public.lessons) l, (select count(*) from public.competition_criteria) r;
\ir ../../supabase/content/supademy_starter.sql
select pg_temp.is_true($q$ select title = 'My own title' from public.lessons where id = '50ade300-0003-4000-8000-000000000201' $q$, 'a second run keeps what the owner edited');
select pg_temp.is_true($q$ select s = (select starts_at from public.competitions where id = '50ade300-0013-4000-8000-000000000001') and l = (select count(*) from public.lessons) and r = (select count(*) from public.competition_criteria) from first_run $q$, 'a second run adds nothing and moves no date');
select pg_temp.is_true($q$ select not exists (select 1 from public.lessons l where l.id::text like '50ade300%' and l.lab_id <> '' and not exists (select 1 from public.labs b where b.id = l.lab_id)) $q$, 'every lesson''s lab exists');

select pg_temp.is_true($q$ select count(*) = 4 from public.competitions where id::text like '50ade300%' and status = 'draft' $q$, 'the rounds wait as drafts, because their questions are private');
select pg_temp.is_true($q$ select not exists (select 1 from public.competition_questions where competition_id::text like '50ade300%') and not exists (select 1 from public.competition_lab_keys where competition_id::text like '50ade300%') $q$, 'the public file holds no question and no target');
\ir ../content/example_rounds.sql
create temp table opened as select id, starts_at from public.competitions where id::text like '50ade300%';
\ir ../content/example_rounds.sql
select pg_temp.is_true($q$ select count(*) = 4 from public.competitions c join opened o using (id) where c.status = 'published' and c.starts_at = o.starts_at $q$, 'the private file opens the rounds, and a second run moves no date');
select pg_temp.is_true($q$ select count(*) = 3 and bool_and(k.correct is not null) from public.competition_questions q left join public.competition_keys k on k.question_id = q.id where q.competition_id::text like '50ade300%' $q$, 'every question has its answer');
select pg_temp.is_true($q$ select c.lab_goal like 'Example goal%' and k.target = 7 from public.competitions c join public.competition_lab_keys k on k.competition_id = c.id where c.id = '50ade300-0013-4000-8000-000000000002' $q$, 'the lab round has its goal and target');

create temp table klass as select code from public.classes where id = '50ade300-0007-4000-8000-000000000001'; grant select on klass to public;
select pg_temp.is_true($q$ select length(code) >= 6 and code <> 'SUPADEMY' from klass $q$, 'the class has a code nobody can guess');
-- a student
set role authenticated; select pg_temp.login('sara');
select pg_temp.is_true($q$ select count(*) = 5 from public.courses where id::text like '50ade300%' $q$, 'a student sees the five courses, and not the tutor''s unlisted one');
select pg_temp.is_true($q$ select count(*) = 23 from public.lessons where id::text like '50ade300%' $q$, 'and their lessons');
select pg_temp.is_true($q$ select count(*) = 4 from public.exams where id::text like '50ade300%' $q$, 'and the practice tests');
select pg_temp.nothing($q$ select answer from public.exam_questions where exam_id::text like '50ade300%' $q$, 'the answers of the practice tests');
select pg_temp.nothing($q$ select * from public.competition_keys $q$, 'the answers of the competition');
select pg_temp.nothing($q$ select * from public.competition_lab_keys $q$, 'the target of the lab round');
select pg_temp.nothing($q$ select * from public.challenge_keys $q$, 'the answers of the class challenges');
select pg_temp.is_true($q$ select (public.join_class((select code from klass))).name = 'Supademy Starter Class' $q$, 'a student joins the class with its code');
select pg_temp.is_true($q$ select count(*) = 3 from public.challenges where class_id = '50ade300-0007-4000-8000-000000000001' $q$, 'its challenges are there');
reset role; select pg_temp.login(null);
select pg_temp.is_true($q$ select status = 'draft' and not id_checked and not reference_checked from public.tutor_profiles where user_id = '50ade3ff-0000-4000-8000-000000000001' $q$, 'the tutor page waits for the usual checks');
select null from set_config('askolar.tutor_ok', '1', false);
update public.tutor_profiles set id_checked = true, reference_checked = true where user_id = '50ade3ff-0000-4000-8000-000000000001';
update public.tutor_profiles set status = 'approved' where user_id = '50ade3ff-0000-4000-8000-000000000001';
select null from set_config('askolar.tutor_ok', '', false);
\ir ../../supabase/content/supademy_starter.sql
select pg_temp.is_true($q$ select published from public.courses where id = '50ade300-0001-4000-8000-000000000006' $q$, 'once the page is approved, the next run publishes the tutor''s course');

\ir ../../supabase/content/remove_supademy_starter.sql
select pg_temp.is_true($q$ select c = (select count(*) from public.courses) and k = (select count(*) from public.competitions) and m = (select count(*) from public.communities) and e = (select count(*) from public.exams) from before_run $q$, 'the remover takes all of it out and nothing else');
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from public.profiles where id = '50ade3ff-0000-4000-8000-000000000001'; delete from auth.users where id = '50ade3ff-0000-4000-8000-000000000001';
select 'STARTER CONTENT TESTS PASSED';
