-- Askolar: photos of paper work. Who may add, see and remove them, and that marked work cannot change.
-- Everything is inside a transaction that is rolled back.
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
create or replace function pg_temp.aid(t text) returns uuid language sql security definer as $$ select id from public.assignments where title = t $$;
-- a photo's path in the bucket
create or replace function pg_temp.path(u text, a text, f text) returns text language sql security definer as $$ select pg_temp.uid(u) || '/' || pg_temp.aid(a) || '/' || f $$;
create or replace function pg_temp.sees(p text) returns boolean language sql as $$ select exists (select 1 from storage.objects where bucket_id = 'hand-ins' and name = p) $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['hf_teach', 'hf_other_teach', 'hf_kid', 'hf_mate', 'hf_mum', 'hf_stranger']) n;
insert into schools (slug, name, status, listed) values ('hf-school', 'HF School', 'active', true), ('hf-far', 'HF Far', 'active', true);
update profiles set school_id = (select id from schools where slug = 'hf-school'), role = case when username = 'hf_teach' then 'teacher' else role end
 where username in ('hf_teach', 'hf_kid', 'hf_mate');
update profiles set school_id = (select id from schools where slug = 'hf-far'), role = 'teacher' where username = 'hf_other_teach';
update profiles set role = 'parent' where username in ('hf_mum', 'hf_stranger');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('hf_mum'), pg_temp.uid('hf_kid'), 'parent', 'active');
insert into courses (title, published, school_id, created_by) select 'HF course', true, (select id from schools where slug = 'hf-school'), pg_temp.uid('hf_teach');
insert into assignments (course_id, title, published) select id, t, true from courses, unnest(array['HF sheet', 'HF other sheet']) t where courses.title = 'HF course';

-- ---------- the student adds photos and hands in ----------
select pg_temp.login('hf_kid'); set role authenticated;
insert into storage.objects (bucket_id, name) values ('hand-ins', pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), ('hand-ins', pg_temp.path('hf_kid', 'HF sheet', 'b.jpg'));
insert into submissions (assignment_id, user_id, answer, files)
  values (pg_temp.aid('HF sheet'), pg_temp.uid('hf_kid'), 'on paper', array[pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')]);
do $$ begin
  perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('hand-ins', pg_temp.path('hf_mate', 'HF sheet', 'x.jpg')) $q$, 'a photo in a classmate''s folder');
  perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('hand-ins', pg_temp.uid('hf_kid') || '/loose.jpg') $q$, 'a photo outside a hand-in');
  perform pg_temp.refused($q$ update submissions set files = array[pg_temp.path('hf_mate', 'HF sheet', 'x.jpg')] where user_id = pg_temp.uid('hf_kid') $q$, 'pointing at a classmate''s photo');
  perform pg_temp.refused($q$ update submissions set files = array[pg_temp.path('hf_kid', 'HF other sheet', 'x.jpg')] where user_id = pg_temp.uid('hf_kid') $q$, 'pointing at another assignment''s photo');
  perform pg_temp.refused($q$ update submissions set files = array(select pg_temp.path('hf_kid', 'HF sheet', n || '.jpg') from generate_series(1, 5) n) where user_id = pg_temp.uid('hf_kid') $q$, 'five photos');
end $$;
do $$ declare n int; begin
  update storage.objects set name = name where bucket_id = 'hand-ins';
  get diagnostics n = row_count;
  perform pg_temp.yes(n = 0, 'a photo cannot be replaced');
  delete from storage.objects where name = pg_temp.path('hf_kid', 'HF sheet', 'b.jpg');
  get diagnostics n = row_count;
  perform pg_temp.yes(n = 1, 'the student removes a photo before marking');
end $$;

-- ---------- who can open them ----------
reset role; select pg_temp.login('hf_teach'); set role authenticated;
do $$ begin perform pg_temp.yes(pg_temp.sees(pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), 'the course''s teacher sees the photo'); end $$;
reset role; select pg_temp.login('hf_mum'); set role authenticated;
do $$ begin perform pg_temp.yes(pg_temp.sees(pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), 'the linked parent sees it'); end $$;
reset role; select pg_temp.login('hf_mate'); set role authenticated;
do $$ begin
  perform pg_temp.yes(not pg_temp.sees(pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), 'a classmate does not');
  perform pg_temp.refused($q$ insert into submissions (assignment_id, user_id, answer, files) values (pg_temp.aid('HF sheet'), pg_temp.uid('hf_mate'), 'x', array[pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')]) $q$, 'a classmate handing in the same photo');
end $$;
reset role; select pg_temp.login('hf_stranger'); set role authenticated;
do $$ begin perform pg_temp.yes(not pg_temp.sees(pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), 'another parent does not'); end $$;
reset role; select pg_temp.login('hf_other_teach'); set role authenticated;
do $$ begin perform pg_temp.yes(not pg_temp.sees(pg_temp.path('hf_kid', 'HF sheet', 'a.jpg')), 'a teacher of another school does not'); end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin perform pg_temp.yes(not pg_temp.sees('x'), 'a visitor sees nothing'); end $$;
select pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('hand-ins', 'a/b/c.jpg') $q$, 'a visitor adding a photo');

-- ---------- marking ----------
reset role; select pg_temp.login('hf_teach'); set role authenticated;
update submissions set grade = 8, files = '{}' where assignment_id = pg_temp.aid('HF sheet') and user_id = pg_temp.uid('hf_kid');
reset role; select pg_temp.login('hf_kid'); set role authenticated;
do $$ declare n int; begin
  perform pg_temp.yes((select cardinality(files) = 1 and grade = 8 from submissions where user_id = pg_temp.uid('hf_kid') and assignment_id = pg_temp.aid('HF sheet')), 'marking keeps the photos');
  delete from storage.objects where name = pg_temp.path('hf_kid', 'HF sheet', 'a.jpg');
  get diagnostics n = row_count;
  perform pg_temp.yes(n = 0, 'a marked photo stays');
  update submissions set files = '{}' where user_id = pg_temp.uid('hf_kid');
  get diagnostics n = row_count;
  perform pg_temp.yes(n = 0, 'a marked hand-in cannot be changed');
  perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('hand-ins', pg_temp.path('hf_kid', 'HF sheet', 'late.jpg')) $q$, 'adding a photo after marking');
end $$;

reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
rollback;
\echo 'hand-in photo tests passed'
