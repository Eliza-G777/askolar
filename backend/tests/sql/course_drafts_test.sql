-- Drafts of the AI course maker: only the owner sees them, and a course is published only when every part was ticked.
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
begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}' from unnest(array['cd_teach', 'cd_mate', 'cd_child']) n;
insert into schools (name, slug) values ('CD School', 'cd-school');
set session_replication_role = replica;
update profiles set role = 'teacher', school_id = (select id from schools where slug = 'cd-school') where username in ('cd_teach', 'cd_mate');
update profiles set role = 'student', school_id = (select id from schools where slug = 'cd-school') where username = 'cd_child';
set session_replication_role = origin;
select pg_temp.login('cd_teach'); set role authenticated;
insert into course_drafts (id, title, step, data) values ('d5000000-0000-4000-8000-000000000001', 'Light', 'check', '{"lessons":[{"ok":{"goal":true,"text":true,"example":true,"lab":true,"questions":true}}]}');
insert into courses (id, title, school_id) values ('d5000000-0000-4000-8000-0000000000c1', 'Light', my_school());
insert into lessons (course_id, position, title) values ('d5000000-0000-4000-8000-0000000000c1', 1, 'Shadows');
select pg_temp.refused('select finish_course_draft(''d5000000-0000-4000-8000-000000000001'', ''d5000000-0000-4000-8000-0000000000c1'')', 'lesson 1', 'nothing is published while a part is not ticked');
update course_drafts set data = jsonb_set(data, '{lessons,0,ok,task}', 'true') where id = 'd5000000-0000-4000-8000-000000000001';
select pg_temp.yes((finish_course_draft('d5000000-0000-4000-8000-000000000001', 'd5000000-0000-4000-8000-0000000000c1')->>'published')::boolean, 'a course with every tick is published');
select pg_temp.yes((select published and syllabus->'ai'->>'by' = 'Person cd_teach' from courses where id = 'd5000000-0000-4000-8000-0000000000c1') and (select step = 'done' and course_id is not null from course_drafts), 'the course says who checked it');
select pg_temp.refused('update course_drafts set owner_id = owner_id', 'permission', 'a draft cannot be given away');
insert into course_drafts (title) values ('Another');
select pg_temp.refused('insert into course_drafts (title, data) values (''Big'', jsonb_build_object(''x'', repeat(''a'', 3000001)))', 'check', 'a draft has a size limit');
reset role; select pg_temp.login('cd_mate'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from course_drafts), 'a colleague does not see the draft');
update course_drafts set title = 'Mine now'; delete from course_drafts;
select pg_temp.refused('select finish_course_draft(''d5000000-0000-4000-8000-000000000001'', ''d5000000-0000-4000-8000-0000000000c1'')', 'not found', 'and cannot finish it');
reset role; select pg_temp.yes((select count(*) = 2 and bool_and(title <> 'Mine now') from course_drafts where owner_id = (select id from profiles where username = 'cd_teach')), 'nor change or delete it');
select pg_temp.login('cd_child'); set role authenticated;
select pg_temp.refused('insert into course_drafts (title) values (''A child'')', 'teach', 'a student cannot make a draft');
reset role; select pg_temp.login(null); set role anon;
select pg_temp.refused('select * from course_drafts', 'permission', 'a visitor sees nothing');
reset role;
rollback;
select 'course drafts: all passed';
