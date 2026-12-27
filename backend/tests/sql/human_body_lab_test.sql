-- The Human body explorer merged into the dissection lab: what people had under the old name moves, nothing is lost or counted twice,
-- an admin's own words are kept, and running the file again changes nothing. Rolled back at the end.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

begin;
select pg_temp.yes((select title = 'The human body: explore and dissect' and published and position = 0 from public.labs where id = 'dissection-lab'), 'the merged lab has its new title and place');
select pg_temp.yes((select not published from public.labs where id = 'body-explorer'), 'the old lab is hidden, not deleted');

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'hb_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['hb_teacher', 'hb_abel', 'hb_hana']) n;
set session_replication_role = replica;
insert into courses (id, school_id, title, subject_id, published, created_by) values ('4b000000-0000-4000-8000-000000000001', default_school(), 'Bodies', 'biology', true, pg_temp.uid('hb_teacher'));
insert into lessons (id, course_id, position, title, lab_id) values ('4b000000-0000-4000-8000-000000000002', '4b000000-0000-4000-8000-000000000001', 1, 'The heart', 'body-explorer'),
  ('4b000000-0000-4000-8000-000000000003', '4b000000-0000-4000-8000-000000000001', 2, 'The pendulum', 'pendulum-energy');
insert into classes (id, name, code, owner_id, school_id) values ('4b000000-0000-4000-8000-000000000004', 'HB class', 'HBCLASS1', pg_temp.uid('hb_teacher'), default_school());
insert into class_posts (class_id, author_id, kind, title, ref_id) values ('4b000000-0000-4000-8000-000000000004', pg_temp.uid('hb_teacher'), 'lab', 'Do this lab', 'body-explorer');
insert into challenges (class_id, lab_id, title, created_by) values ('4b000000-0000-4000-8000-000000000004', 'body-explorer', 'Heart rate', pg_temp.uid('hb_teacher'));
insert into assignments (id, course_id, title, published, steps) values ('4b000000-0000-4000-8000-000000000005', '4b000000-0000-4000-8000-000000000001', 'Three steps', true,
  '[{"kind":"read","title":"First"},{"kind":"lab","lab_id":"body-explorer","task":"Run"},{"kind":"lab","lab_id":"heart-detail"}]');
insert into lab_reports (user_id, lab_id, title) values (pg_temp.uid('hb_abel'), 'body-explorer', 'My body report');
insert into lab_results (user_id, lesson_id, course_id, lab_id, note) values (pg_temp.uid('hb_abel'), '4b000000-0000-4000-8000-000000000002', '4b000000-0000-4000-8000-000000000001', 'body-explorer', 'It sped up');
insert into lab_progress (user_id, lab_id, subject_id, seconds, interactions, completed, first_at, last_at) values
  (pg_temp.uid('hb_abel'), 'body-explorer', 'biology', 130, 12, true, '2026-10-01', '2026-10-02'),
  (pg_temp.uid('hb_abel'), 'dissection-lab', 'biology', 40, 5, false, '2026-11-01', '2026-11-02'),
  (pg_temp.uid('hb_hana'), 'body-explorer', 'biology', 30, 3, false, '2026-10-05', '2026-10-05');
insert into ratings (target_type, target_id, user_id, stars) values ('lab', 'body-explorer', pg_temp.uid('hb_abel'), 5), ('lab', 'dissection-lab', pg_temp.uid('hb_abel'), 3), ('lab', 'body-explorer', pg_temp.uid('hb_hana'), 4);
set session_replication_role = origin;
-- an admin has written their own title for the merged lab, and moved it
update public.labs set title = 'Our body lab', position = 7 where id = 'dissection-lab';

\ir ../../supabase/migrations/20270120120000_askolar_human_body_lab.sql

select pg_temp.yes((select title = 'Our body lab' and position = 7 from public.labs where id = 'dissection-lab'), 'an admin''s own title and place are kept');
select pg_temp.yes((select seconds = 170 and interactions = 17 and completed and first_at = '2026-10-01' and last_at = '2026-11-02' from lab_progress where user_id = pg_temp.uid('hb_abel') and lab_id = 'dissection-lab'), 'time and actions add up, and finished stays finished');
select pg_temp.yes((select seconds = 30 and not completed from lab_progress where user_id = pg_temp.uid('hb_hana') and lab_id = 'dissection-lab'), 'progress in the old lab alone moves over');
select pg_temp.yes(not exists (select 1 from lab_progress where lab_id = 'body-explorer'), 'nobody is counted twice');
select pg_temp.yes((select array_agg(lab_id order by position) = '{dissection-lab,pendulum-energy}' from lessons where course_id = '4b000000-0000-4000-8000-000000000001'), 'the lecture opens the merged lab, others are untouched');
select pg_temp.yes((select ref_id = 'dissection-lab' from class_posts where title = 'Do this lab'), 'class work points at the merged lab');
select pg_temp.yes((select lab_id = 'dissection-lab' from challenges where title = 'Heart rate'), 'and so does the challenge');
select pg_temp.yes((select steps = '[{"kind":"read","title":"First"},{"kind":"lab","lab_id":"dissection-lab","task":"Run"},{"kind":"lab","lab_id":"heart-detail"}]' from assignments where id = '4b000000-0000-4000-8000-000000000005'), 'the activity keeps its steps in order');
select pg_temp.yes((select lab_id = 'dissection-lab' from lab_reports where title = 'My body report') and (select lab_id = 'dissection-lab' and note = 'It sped up' from lab_results where lesson_id = '4b000000-0000-4000-8000-000000000002'), 'the report and the saved result keep their words');
select pg_temp.yes((select stars = 3 from ratings where target_id = 'dissection-lab' and user_id = pg_temp.uid('hb_abel')) and (select stars = 4 from ratings where target_id = 'dissection-lab' and user_id = pg_temp.uid('hb_hana')), 'one rating a person: their rating of the merged lab wins');

\ir ../../supabase/migrations/20270120120000_askolar_human_body_lab.sql
select pg_temp.yes((select seconds = 170 from lab_progress where user_id = pg_temp.uid('hb_abel') and lab_id = 'dissection-lab'), 'running it again adds nothing');
rollback;
select 'human body lab: all passed';
