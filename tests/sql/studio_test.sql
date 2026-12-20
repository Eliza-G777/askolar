-- =====================================================================
-- Askolar 3.2, stage 3: Tutor Studio. Runs after the other tests (same database).
-- One story: a three-round cup with three schools and people without a school, from the public page to
-- certificates; then teams, judging fairness, prizes for people under 18, and what a visitor may see.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
-- refused, and for the reason named (so a typo in the test cannot pass for a refusal)
create or replace function pg_temp.refused_with(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.rows_are(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute q; get diagnostics got = row_count;
  if got <> n then raise exception 'TEST FAILED: % (expected % rows, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;
create or replace function pg_temp.yes(v text, label text) returns void language plpgsql as $$
begin if v is distinct from 'true' then raise exception 'TEST FAILED: %', label; end if; end $$;
-- tutor courses, files, recordings, the whiteboard, the class channel and the library
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'st_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['st_tutor', 'st_tutor2', 'st_stu', 'st_out', 'st_mum', 'st_teach']) n;
update profiles set role = 'tutor', independent = true where username in ('st_tutor', 'st_tutor2');
update profiles set role = 'student', independent = true where username in ('st_stu', 'st_out');
update profiles set role = 'parent', independent = true where username = 'st_mum';
update profiles set role = 'educator', independent = true where username = 'st_teach';
select sync_role_memberships(id) from profiles where username like 'st\_%';
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Maths', 'x', array['math'], 'approved', true, true, now(), true from profiles where username = 'st_tutor';
insert into tutor_profiles (user_id, headline, status) select id, 'Not checked', 'draft' from profiles where username = 'st_tutor2';
insert into guardianships (guardian_id, student_id, status) select g.id, s.id, 'active' from profiles g, profiles s where g.username = 'st_mum' and s.username = 'st_stu';
\set C1 '5c100000-0000-4000-8000-000000000001'
\set C2 '5c100000-0000-4000-8000-000000000002'
\set L1 '5d100000-0000-4000-8000-000000000001'
\set L2 '5d100000-0000-4000-8000-000000000002'
\set L3 '5d100000-0000-4000-8000-000000000003'
set session_replication_role = replica;      -- fixtures: the rules about who may publish are tested in the tutor courses tests
insert into courses (id, title, published, tutor_id, created_by, instructor_id) select :'C1', 'Fractions', true, id, id, id from profiles where username = 'st_tutor';
insert into courses (id, title, published, tutor_id, created_by, instructor_id, shared_for_reuse) select :'C2', 'Other tutor course', true, id, id, id, false from profiles where username = 'st_tutor2';
insert into lessons (id, course_id, title, position) values (:'L1', :'C1', 'Lesson one', 1), (:'L2', :'C1', 'Lesson two', 2), (:'L3', :'C2', 'Their lesson', 1);
insert into course_members (course_id, user_id, status) select :'C1', id, 'active' from profiles where username = 'st_stu';
set session_replication_role = origin;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.path(u text, n int) returns text language sql security definer as $$
  select id::text || '/' || ('5f000000-0000-4000-8000-00000000000' || n) || '.webm' from public.profiles where username = u $$;

-- ---------- Registering files ----------
set role authenticated;
select pg_temp.login('st_tutor');
select pg_temp.is_true($$ select register_file('class', pg_temp.path('st_tutor', 1), 'video/webm', 5000000, 600, 'Class of Monday', '5d100000-0000-4000-8000-000000000001') is not null $$, 'a tutor registers a class recording');
select pg_temp.is_true($$ select expires_at between now() + interval '29 days' and now() + interval '31 days' and not published from studio_files where kind = 'class' $$, 'a class recording lasts 30 days and is not public');
select pg_temp.refused_with($$ select set_file_published((select id from studio_files where kind = 'class'), true) $$, 'stays with the class', 'publishing a class recording');
select pg_temp.refused($$ select register_file('class', pg_temp.path('st_tutor', 2), 'video/webm', 5000000, 60, '', null) $$, 'a class recording with no lecture');
select pg_temp.refused($$ select register_file('solo', pg_temp.path('st_tutor2', 2), 'video/webm', 5000000, 60, '', null) $$, 'a file in another person''s folder');
select pg_temp.refused($$ select register_file('solo', pg_temp.path('st_tutor', 2), 'video/webm', 400000000, 60, '', null) $$, 'a file over 300 MB');
select pg_temp.refused($$ select register_file('solo', 'not-a-path.exe', 'video/webm', 5000, 60, '', null) $$, 'a strange file name');
select pg_temp.refused($$ select register_file('pdf', pg_temp.path('st_tutor', 2), 'video/webm', 5000, 60, '', null) $$, 'a PDF that is not a PDF');
select pg_temp.refused($$ select register_file('solo', pg_temp.path('st_tutor', 2), 'video/webm', 5000, 60, '', '5d100000-0000-4000-8000-000000000003') $$, 'attaching to another tutor''s lecture');
select pg_temp.is_true($$ select register_file('solo', pg_temp.path('st_tutor', 3), 'video/webm', 7000000, 300, 'Fractions alone', '5d100000-0000-4000-8000-000000000002', 5, 290) is not null $$, 'a lesson recorded alone');
select pg_temp.is_true($$ select register_file('intro', pg_temp.path('st_tutor', 4), 'video/webm', 3000000, 45, 'Hello') is not null $$, 'an introduction video');
select pg_temp.login('st_stu');
select pg_temp.refused($$ select register_file('solo', pg_temp.path('st_stu', 6), 'video/webm', 3000, 5, 'x') $$, 'a student uses the studio');
select pg_temp.rows_are($$ select * from studio_files $$, 0, 'a student reads no file rows');
select pg_temp.refused($$ insert into studio_files (kind, path, mime, size_bytes) values ('solo', pg_temp.path('st_stu', 7), 'video/webm', 1) $$, 'writing file rows directly');

-- ---------- Who can read ----------
select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 1)) $$, 'a student with a place reads the class recording');
select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 3)) $$, 'but not a lesson recorded alone before it is published');
select pg_temp.login('st_mum'); select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 1)) $$, 'a linked parent reads the class recording');
select pg_temp.login('st_out'); select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 1)) and (select count(*) from lesson_files('5d100000-0000-4000-8000-000000000001')) = 0 $$, 'a student without a place reads nothing');
select pg_temp.login('st_tutor2'); select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 1)) $$, 'another tutor reads nothing');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 1)) and not can_view_file(pg_temp.path('st_tutor', 3)) and not can_view_file(pg_temp.path('st_tutor', 4)) $$, 'a visitor reads nothing');
select pg_temp.refused($$ select * from studio_files $$, 'a visitor lists files');
select pg_temp.refused($$ select register_file('solo', 'x', 'video/webm', 1) $$, 'a visitor registers a file');
select pg_temp.refused($$ select purge_expired_files() $$, 'a visitor runs the clean-up');
reset role; set role authenticated; select pg_temp.login('st_tutor');
select pg_temp.refused($$ select purge_expired_files() $$, 'a tutor runs the clean-up');
select set_file_published((select id from studio_files where kind = 'solo'), true);
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 3)) and (select count(*) from lesson_files('5d100000-0000-4000-8000-000000000002')) = 1 $$, 'a published lesson is read by students with a place');
select pg_temp.login('st_out'); select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 3)) $$, 'but not by others');
select pg_temp.login('st_tutor'); select set_free_preview('5d100000-0000-4000-8000-000000000002', true);
select pg_temp.refused($$ select set_free_preview('5d100000-0000-4000-8000-000000000003', true) $$, 'a free preview on another tutor''s lecture');
select set_free_preview('5d100000-0000-4000-8000-000000000001', true);
select pg_temp.is_true($$ select not exists (select 1 from lessons where id = '5d100000-0000-4000-8000-000000000002' and free_preview) $$, 'a course has one free preview');
select set_free_preview('5d100000-0000-4000-8000-000000000002', true);
select pg_temp.login('st_out'); select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 3)) $$, 'the free preview is open to anyone signed in');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 3)) and not can_view_file(pg_temp.path('st_tutor', 1)) $$, 'and to visitors, but never the class recording');
-- the tutor's front door
reset role; set role authenticated; select pg_temp.login('st_tutor');
select set_tutor_intro((select id from studio_files where kind = 'intro'));
select pg_temp.refused($$ select set_tutor_intro((select id from studio_files where kind = 'solo')) $$, 'a lesson recording as the introduction');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select can_view_file(pg_temp.path('st_tutor', 4)) and tutor_front('st_tutor')->>'intro' = pg_temp.path('st_tutor', 4) and jsonb_array_length(tutor_front('st_tutor')->'preview') = 1 $$, 'visitors see a listed tutor''s introduction and free preview');
select pg_temp.is_true($$ select tutor_front('st_tutor2') is null $$, 'and nothing of a tutor who is not listed');
reset role; set session_replication_role = replica; update tutor_profiles set status = 'suspended' where user_id = pg_temp.uid('st_tutor'); set session_replication_role = origin; set role anon;
select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 4)) and not can_view_file(pg_temp.path('st_tutor', 3)) and tutor_front('st_tutor') is null $$, 'a paused tutor''s introduction and preview close');
reset role; set session_replication_role = replica; update tutor_profiles set status = 'approved' where user_id = pg_temp.uid('st_tutor'); set session_replication_role = origin;

-- ---------- 30 days, then gone ----------
update studio_files set expires_at = now() - interval '1 day' where kind = 'class';
set role authenticated; select pg_temp.login('st_stu');
select pg_temp.is_true($$ select not can_view_file(pg_temp.path('st_tutor', 1)) $$, 'an expired class recording is closed');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.is_true($$ select purge_expired_files() = 1 $$, 'the clean-up finds the expired class recording');
select pg_temp.is_true($$ select not exists (select 1 from studio_files where kind = 'class') $$, 'the clean-up deletes expired class recordings');
select pg_temp.is_true($$ select exists (select 1 from studio_files where kind = 'solo') $$, 'and keeps the published lesson');

-- ---------- Storage rules ----------
set role authenticated; select pg_temp.login('st_tutor');
select pg_temp.is_true($$ select exists (select 1 from storage.buckets where id = 'studio-files' and not public and file_size_limit = 314572800) $$, 'the bucket is private with a size cap');
insert into storage.objects (bucket_id, name) values ('studio-files', pg_temp.path('st_tutor', 8));
select pg_temp.refused($$ insert into storage.objects (bucket_id, name) values ('studio-files', pg_temp.path('st_tutor2', 8)) $$, 'uploading into another person''s folder');
select pg_temp.login('st_stu'); select pg_temp.refused($$ insert into storage.objects (bucket_id, name) values ('studio-files', pg_temp.path('st_stu', 8)) $$, 'a student uploads to the studio');
select pg_temp.refused($$ insert into storage.objects (bucket_id, name) values ('studio-files', 'x/y') $$, 'uploading to a wrong path');
select pg_temp.rows_are($$ delete from storage.objects where name = pg_temp.path('st_tutor', 8) $$, 0, 'a student cannot delete another person''s object');

-- ---------- The whiteboard and the class channel ----------
select pg_temp.login('st_tutor');
select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') = 'host' $$, 'the host may open the channel');
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') is null $$, 'a student cannot join before the class is live');
select pg_temp.login('st_tutor'); select null from start_classroom('5d100000-0000-4000-8000-000000000001');
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') = 'student' $$, 'a student joins while it is live');
select pg_temp.login('st_mum'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') = 'observer' $$, 'a linked parent joins as an observer');
select pg_temp.login('st_out'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') is null $$, 'someone with no place cannot');
select pg_temp.login('st_tutor2'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') is null and class_channel_role('class:nonsense') is null $$, 'another tutor cannot, and a made-up name gives nothing');
-- the channel rules themselves
select pg_temp.login('st_stu'); select set_config('realtime.topic', 'class:5d100000-0000-4000-8000-000000000001', false);
select pg_temp.refused($$ insert into realtime.messages (topic, event, payload) values ('class:5d100000-0000-4000-8000-000000000001', 'show', '{}') $$, 'a student sends to the class');
select pg_temp.is_true($$ select true $$, 'ok');
select pg_temp.login('st_tutor'); insert into realtime.messages (topic, event, payload) values ('class:5d100000-0000-4000-8000-000000000001', 'show', '{}');
select pg_temp.login('st_stu'); select pg_temp.rows_are($$ select * from realtime.messages where topic = 'class:5d100000-0000-4000-8000-000000000001' $$, 1, 'a student reads what the host sends');
select pg_temp.login('st_out'); select pg_temp.rows_are($$ select * from realtime.messages $$, 0, 'someone outside reads nothing');
select set_config('realtime.topic', '', false);
-- the board
select pg_temp.login('st_tutor'); select save_board('5d100000-0000-4000-8000-000000000001', '[{"t":"pen","c":"#000","w":3,"p":[[1,1],[5,5]]}]');
select pg_temp.refused($$ select save_board('5d100000-0000-4000-8000-000000000001', '{"a":1}') $$, 'a board that is not a list');
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select jsonb_array_length(lesson_board('5d100000-0000-4000-8000-000000000001')) = 1 $$, 'a student reads the board of their class');
select pg_temp.refused($$ select save_board('5d100000-0000-4000-8000-000000000001', '[]') $$, 'a student saves the board');
select pg_temp.login('st_out'); select pg_temp.is_true($$ select lesson_board('5d100000-0000-4000-8000-000000000001') is null $$, 'others cannot read it');
select pg_temp.refused($$ select * from lesson_boards $$, 'reading board rows directly');
select pg_temp.login('st_tutor'); select null from end_classroom('5d100000-0000-4000-8000-000000000001');
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select class_channel_role('class:5d100000-0000-4000-8000-000000000001') is null $$, 'the channel closes when the class ends');

-- ---------- The library ----------
select pg_temp.login('st_tutor');
insert into lesson_items (lesson_id, kind, ref, title) values ('5d100000-0000-4000-8000-000000000001', 'lab', 'pendulum-energy', 'Pendulum');
insert into lesson_items (lesson_id, kind, ref, title) values ('5d100000-0000-4000-8000-000000000001', 'lecture', '5d100000-0000-4000-8000-000000000002', 'Lesson two');
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000001', 'lab', 'Not A Lab!!') $$, 'a made-up lab name');
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000001', 'lecture', '5d100000-0000-4000-8000-000000000003') $$, 'reusing a lecture its owner did not share');
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000001', 'course', '5c100000-0000-4000-8000-000000000002') $$, 'reusing a course its owner did not share');
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000001', 'file', '5f000000-0000-4000-8000-000000000099') $$, 'adding a file that is not mine');
insert into lesson_items (lesson_id, kind, ref) select '5d100000-0000-4000-8000-000000000001', 'file', id::text from studio_files where kind = 'solo';
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000003', 'lab', 'pendulum-energy') $$, 'adding to another tutor''s lecture');
select pg_temp.is_true($$ select (library_search('')->'courses')::text not like '%Other tutor course%' $$, 'the library hides what was not shared');
reset role; update courses set shared_for_reuse = true where id = :'C2'; set role authenticated; select pg_temp.login('st_tutor');
select pg_temp.is_true($$ select (library_search('other')->'courses')::text like '%Other tutor course%' $$, 'and shows it once the owner shares it');
insert into lesson_items (lesson_id, kind, ref, title) values ('5d100000-0000-4000-8000-000000000001', 'lecture', '5d100000-0000-4000-8000-000000000003', 'Their lesson');
select pg_temp.login('st_stu'); select pg_temp.is_true($$ select count(*) = 4 from lesson_items where lesson_id = '5d100000-0000-4000-8000-000000000001' $$, 'a student with a place sees the items');
select pg_temp.refused($$ insert into lesson_items (lesson_id, kind, ref) values ('5d100000-0000-4000-8000-000000000001', 'lab', 'some-lab') $$, 'a student adds an item');
select pg_temp.is_true($$ select library_search('') is null $$, 'a student has no library');
select pg_temp.login('st_out'); select pg_temp.rows_are($$ select * from lesson_items $$, 0, 'someone without a place sees no items');

-- ---------- Clean up ----------
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from storage.objects where bucket_id = 'studio-files';
delete from courses where id in (:'C1', :'C2');
delete from auth.users where email like 'st\_%@test.local';
select 'Studio tests passed';
