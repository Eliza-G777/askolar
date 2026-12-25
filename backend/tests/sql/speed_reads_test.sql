-- Askolar, Plan C Phase 4: the one-call reads give what the many calls gave, to the same people, and large
-- competition boards are kept for a minute. Everything is inside a transaction that is rolled back.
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
create or replace function pg_temp.cid(t text) returns uuid language sql security definer as $$ select id from public.competitions where title = t $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['sr_admin', 'sr_teach', 'sr_s1', 'sr_s2', 'sr_other', 'sr_par']) n;
insert into schools (slug, name, status, listed) values ('sr-school', 'SR School', 'active', true), ('sr-other', 'SR Other', 'active', true);
update profiles set school_id = (select id from schools where slug = 'sr-school'), role = case when username in ('sr_admin', 'sr_teach') then 'teacher' else role end
 where username in ('sr_admin', 'sr_teach', 'sr_s1', 'sr_s2');
update profiles set role = 'teacher', school_id = (select id from schools where slug = 'sr-other') where username = 'sr_other';
update profiles set role = 'parent' where username = 'sr_par';
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('sr_par'), pg_temp.uid('sr_s1'), 'parent', 'active');

-- ---------- marking ----------
insert into courses (title, published, created_by, school_id) select 'SR course', true, pg_temp.uid('sr_teach'), id from schools where slug = 'sr-school';
insert into assignments (course_id, title, published) select id, 'SR work', true from courses where title = 'SR course';
insert into submissions (assignment_id, user_id, answer)
select a.id, pg_temp.uid(u), 'x' from assignments a, unnest(array['sr_s1', 'sr_s2']) u where a.title = 'SR work';
select pg_temp.login('sr_teach');
set role authenticated;
-- marked the way a teacher marks (a mark given while handing in is thrown away by the database)
update submissions set grade = 70 where user_id = pg_temp.uid('sr_s2') and assignment_id = (select id from assignments where title = 'SR work');
select pg_temp.yes(my_ungraded_count() = 1, 'the teacher has one hand-in to mark');
select pg_temp.yes((select count(*) = 1 and min(user_id::text) = pg_temp.uid('sr_s1')::text from my_ungraded()), 'and the list holds it');
select pg_temp.yes(my_ungraded_count() = (select count(*) from submissions where grade is null), 'the badge matches what the teacher can see');
reset role; select pg_temp.login('sr_s1'); set role authenticated;
select pg_temp.yes(my_ungraded_count() = 0 and (select count(*) from my_ungraded()) = 0, 'a student has nothing to mark');
reset role; select pg_temp.login('sr_other'); set role authenticated;
select pg_temp.yes(my_ungraded_count() = 0, 'a teacher of another school sees none of it');
reset role; select pg_temp.login(null); set role anon;
select pg_temp.refused('select public.my_ungraded_count()', 'a visitor asks how much marking there is');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);

-- ---------- report cards of a section ----------
insert into school_terms (school_id, name, starts_on, ends_on) select id, 'SR term', current_date - 60, current_date + 30 from schools where slug = 'sr-school';
insert into school_sections (school_id, grade, name) select id, '9', 'SR 9A' from schools where slug = 'sr-school';
insert into section_members (section_id, user_id) select s.id, pg_temp.uid(u) from school_sections s, unnest(array['sr_s1', 'sr_s2']) u where s.name = 'SR 9A';
insert into report_cards (school_id, term_id, user_id, published, homeroom_comment)
select t.school_id, t.id, pg_temp.uid('sr_s1'), true, 'Well done' from school_terms t where t.name = 'SR term';
select pg_temp.login('sr_admin');
set role authenticated;
select pg_temp.yes(
  (select jsonb_typeof(x.c) = 'object' and (select count(*) from jsonb_object_keys(x.c)) = 2
          and x.c -> pg_temp.uid('sr_s1')::text = report_card(pg_temp.uid('sr_s1'), x.term)
          and x.c -> pg_temp.uid('sr_s2')::text = report_card(pg_temp.uid('sr_s2'), x.term)
     from (select t.id as term, report_cards_for(t.id, s.id) as c from school_terms t, school_sections s where t.name = 'SR term' and s.name = 'SR 9A') x),
  'the section''s report cards are each student''s own card');
reset role; select pg_temp.login('sr_other'); set role authenticated;
select pg_temp.yes(report_cards_for((select id from school_terms where name = 'SR term' limit 1), (select id from school_sections where name = 'SR 9A' limit 1)) is not distinct from '{}'::jsonb
  or (select count(*) from school_terms where name = 'SR term') = 0, 'another school gets no report cards');
reset role; select pg_temp.login('sr_s1'); set role authenticated;
select pg_temp.yes(coalesce((select report_cards_for(t.id, s.id) from school_terms t, school_sections s where t.name = 'SR term' and s.name = 'SR 9A'), '{}'::jsonb) = '{}'::jsonb,
  'a student gets no section''s report cards, not even with their own in it');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);

-- ---------- competition boards ----------
insert into competitions (title, kind, status, visibility, starts_at, ends_at)
values ('SR big cup', 'quiz', 'published', 'public', now() - interval '1 day', now() + interval '1 day'),
       ('SR small cup', 'quiz', 'published', 'public', now() - interval '1 day', now() + interval '1 day');
-- 2,005 entrants without the sign-up machinery
set session_replication_role = replica;
insert into profiles (id, username, full_name, role) select md5('sr-e' || i)::uuid, 'sr_e' || i, 'Entrant ' || i, 'student' from generate_series(1, 2005) i;
insert into competition_entries (competition_id, user_id, score, max_score, status, submitted_at)
select pg_temp.cid('SR big cup'), md5('sr-e' || i)::uuid, i % 100, 100, 'submitted', now() from generate_series(1, 2005) i;
insert into competition_entries (competition_id, user_id, school_id, score, max_score, status, submitted_at)
select pg_temp.cid('SR big cup'), pg_temp.uid('sr_s1'), s.id, 100, 100, 'submitted', now() - interval '1 minute' from schools s where s.slug = 'sr-school';
insert into competition_entries (competition_id, user_id, score, max_score, status, submitted_at)
select pg_temp.cid('SR small cup'), md5('sr-e' || i)::uuid, i, 100, 'submitted', now() from generate_series(1, 3) i;
set session_replication_role = origin;

select pg_temp.login('sr_s1');
set role authenticated;
select pg_temp.yes((select jsonb_array_length(b -> 'people') = 50 and b -> 'people' -> 0 ->> 'name' = 'Person s.' and (b -> 'people' -> 0 ->> 'is_me')::boolean
    and not (b -> 'people' -> 1 ->> 'is_me')::boolean and b -> 'people' -> 0 -> 'uid' is null and b -> 'schools' -> 0 ->> 'name' = 'SR School'
  from (select competition_boards(pg_temp.cid('SR big cup')) as b) x), 'the big board: fifty people, me marked, no ids');
select pg_temp.refused('select * from public.competition_board_cache', 'a signed-in person reads the kept boards');
select pg_temp.refused('select public.competition_board_data(pg_temp.cid(''SR big cup''))', 'a signed-in person asks for the board with ids');
reset role; select pg_temp.login(null); set role anon;
select pg_temp.yes((select (b -> 'people' -> 0 -> 'is_me') = 'null'::jsonb and b -> 'people' -> 0 ->> 'name' = 'Person s.' from (select competition_boards(pg_temp.cid('SR big cup')) as b) x),
  'a visitor reads the same board, as nobody');
select pg_temp.yes((select competition_public(pg_temp.cid('SR big cup')) -> 'boards' -> 'people' -> 0 ->> 'name') = 'Person s.', 'the public page still shows the board');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.yes((select count(*) from competition_board_cache where competition_id = pg_temp.cid('SR big cup')) = 1, 'the big board is kept');
select pg_temp.yes((select competition_boards(pg_temp.cid('SR small cup')) -> 'people' -> 0 ->> 'score') = '3'
  and not exists (select 1 from competition_board_cache where competition_id = pg_temp.cid('SR small cup')), 'a small board is not kept');
-- a new top score shows after the minute is up
update competition_entries set score = 500 where competition_id = pg_temp.cid('SR big cup') and user_id = md5('sr-e7')::uuid;
select pg_temp.yes((select competition_boards(pg_temp.cid('SR big cup')) -> 'people' -> 0 ->> 'score') = '100', 'within the minute the kept board shows');
update competition_board_cache set computed_at = now() - interval '2 minutes' where competition_id = pg_temp.cid('SR big cup');
select pg_temp.yes((select competition_boards(pg_temp.cid('SR big cup')) -> 'people' -> 0 ->> 'score') = '500', 'after a minute it is worked out again');
delete from competition_entries where competition_id = pg_temp.cid('SR big cup') and user_id = md5('sr-e7')::uuid;
select pg_temp.yes(not exists (select 1 from competition_board_cache where competition_id = pg_temp.cid('SR big cup')), 'removing an entry drops the kept board');
select pg_temp.yes((select competition_boards(pg_temp.cid('SR big cup')) -> 'people' -> 0 ->> 'score') = '100', 'and the next view works it out without it');

-- a school's wins: the finished big cup puts SR School first among schools
-- (results are published through the organizer's functions; the test only needs a finished cup)
set session_replication_role = replica;
update competitions set results_at = now() - interval '1 hour' where title = 'SR big cup';
set session_replication_role = origin;
select pg_temp.yes((select exists (select 1 from jsonb_array_elements(competition_wins(id, null)) w where w ->> 'title' = 'SR big cup' and w ->> 'as' = 'school' and w ->> 'place' = '1')
                       and exists (select 1 from jsonb_array_elements(competition_wins(id, null)) w where w ->> 'title' = 'SR big cup' and w ->> 'as' = 'person' and w ->> 'who' = 'Person s.')
                    from schools where slug = 'sr-school'), 'the school sees its wins');
rollback;
select 'speed reads: ok';
