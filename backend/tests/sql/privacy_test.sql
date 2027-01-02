-- Supademy 1.1: the privacy centre. A hidden name is on no board and no list, a child starts with the most private choices,
-- a parent can choose and lock, and nobody reads or changes the choices of somebody else.
\set ON_ERROR_STOP on
reset role;
drop trigger if exists test_short_name on public.profiles;   -- what the older tests assume (short_names.sql)
drop function if exists public.test_short_name();
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.says(q text, words text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if sqlerrm not like '%' || words || '%' then raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end if;
    return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.id(p text) returns uuid language sql security definer as $$ select id from public.profiles where username = p $$;

insert into schools (id, slug, name) values ('9a1c0000-0000-4000-8000-000000000001', 'pv-a', 'Privacy School'), ('9a1c0000-0000-4000-8000-000000000002', 'pv-b', 'Other School');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', f), '{"brana":true}'
  from (values ('pv_teach', 'Teresa Teacher'), ('pv_kid', 'Zawadi Secretname'), ('pv_pal', 'Paul Friendly'), ('pv_far', 'Farid Faraway'), ('pv_mum', 'Maya Secretname'), ('pv_tutor', 'Tomas Tutor'), ('pv_adult', 'Ada Grownup'), ('pv_sis', 'Sister Young')) v(n, f);
update profiles set role = 'teacher', school_id = '9a1c0000-0000-4000-8000-000000000001' where username = 'pv_teach';
update profiles set role = 'student', school_id = '9a1c0000-0000-4000-8000-000000000001' where username in ('pv_kid', 'pv_pal');
update profiles set role = 'student', school_id = '9a1c0000-0000-4000-8000-000000000002' where username = 'pv_far';
update profiles set role = 'student', school_id = null where username in ('pv_adult', 'pv_sis');
update profiles set age_band = 'adult' where username = 'pv_adult';
update profiles set role = 'parent', school_id = null where username = 'pv_mum';
update profiles set role = 'tutor', school_id = null where username = 'pv_tutor';
insert into guardianships (guardian_id, student_id, status) values (pg_temp.id('pv_mum'), pg_temp.id('pv_kid'), 'active');
insert into classes (id, name, code, owner_id, school_id, leaderboard) values ('9a1c0000-0000-4000-8000-0000000000a1', 'Privacy class', 'PRIVA1', pg_temp.id('pv_teach'), '9a1c0000-0000-4000-8000-000000000001', true);
insert into class_members (class_id, user_id) values ('9a1c0000-0000-4000-8000-0000000000a1', pg_temp.id('pv_kid')), ('9a1c0000-0000-4000-8000-0000000000a1', pg_temp.id('pv_pal')) on conflict do nothing;
insert into courses (id, title, published, school_id, created_by) values ('9a1c0000-0000-4000-8000-0000000000c1', 'Privacy course', true, '9a1c0000-0000-4000-8000-000000000001', pg_temp.id('pv_teach'));
insert into lessons (id, course_id, title) values ('9a1c0000-0000-4000-8000-0000000000c2', '9a1c0000-0000-4000-8000-0000000000c1', 'Privacy lesson');
set session_replication_role = replica;   -- these rows are made as if their writers had written them
insert into lecture_questions (lesson_id, course_id, author_id, body) values ('9a1c0000-0000-4000-8000-0000000000c2', '9a1c0000-0000-4000-8000-0000000000c1', pg_temp.id('pv_kid'), 'What is a mole?');
insert into blog_posts (id, user_id, title, body, published) values ('9a1c0000-0000-4000-8000-0000000000b1', pg_temp.id('pv_kid'), 'My bean', 'It grew.', true), ('9a1c0000-0000-4000-8000-0000000000b2', pg_temp.id('pv_pal'), 'My magnet', 'It pulls.', true);
insert into blog_comments (post_id, user_id, body) values ('9a1c0000-0000-4000-8000-0000000000b2', pg_temp.id('pv_kid'), 'Good one');
insert into lab_reports (id, user_id, title, shared) values ('9a1c0000-0000-4000-8000-0000000000e1', pg_temp.id('pv_kid'), 'Bean report', true);
insert into projects (id, user_id, kind, title, is_public) values ('9a1c0000-0000-4000-8000-0000000000e2', pg_temp.id('pv_kid'), 'circuit', 'A lamp', true);
insert into cv_profiles (user_id, headline, is_public, photo) values (pg_temp.id('pv_kid'), 'I like plants', false, 'data:image/png;base64,AAAA');
insert into certificates (user_id, code, level, subject_id) select pg_temp.id('pv_kid'), 'BRS-PRIV-0001', 1, id from subjects limit 1;
insert into communities (id, slug, name, school_id, visibility) values ('9a1c0000-0000-4000-8000-0000000000d1', 'pv-club', 'Privacy Club', null, 'public');
insert into community_members (community_id, user_id, role) values ('9a1c0000-0000-4000-8000-0000000000d1', pg_temp.id('pv_kid'), 'member'), ('9a1c0000-0000-4000-8000-0000000000d1', pg_temp.id('pv_pal'), 'member'), ('9a1c0000-0000-4000-8000-0000000000d1', pg_temp.id('pv_far'), 'leader') on conflict do nothing;
insert into community_posts (id, community_id, author_id, kind, title) values ('9a1c0000-0000-4000-8000-0000000000d2', '9a1c0000-0000-4000-8000-0000000000d1', pg_temp.id('pv_kid'), 'question', 'Who grows beans?');
insert into community_comments (post_id, author_id, body) values ('9a1c0000-0000-4000-8000-0000000000d2', pg_temp.id('pv_kid'), 'I do');
insert into competitions (id, title, status, visibility, kind, created_by, results_at, starts_at, ends_at)
  values ('9a1c0000-0000-4000-8000-0000000000f1', 'Privacy cup', 'published', 'public', 'quiz', pg_temp.id('pv_tutor'), now(), now() - interval '9 days', now() - interval '1 day');
insert into competition_entries (competition_id, user_id, score, max_score, submitted_at, started_at) values
  ('9a1c0000-0000-4000-8000-0000000000f1', pg_temp.id('pv_kid'), 9, 10, now() - interval '2 days', now() - interval '3 days'), ('9a1c0000-0000-4000-8000-0000000000f1', pg_temp.id('pv_pal'), 5, 10, now() - interval '2 days', now() - interval '3 days');
set session_replication_role = origin;

-- Everywhere somebody's name can be read, as one text for each place
create or replace function pg_temp.places() returns table (place text, holds text) language sql as $$
  select 'the name itself', display_name(pg_temp.id('pv_kid'))
  union all select 'the class list', (select string_agg(full_name || ' ' || username, ', ') from class_people('9a1c0000-0000-4000-8000-0000000000a1'))
  union all select 'the class board', (select string_agg(full_name, ', ') from class_leaderboard('9a1c0000-0000-4000-8000-0000000000a1'))
  union all select 'questions under a lesson', (select string_agg(author_name, ', ') from lecture_qa('9a1c0000-0000-4000-8000-0000000000c2') where not mine)
  union all select 'the blog', blog_list()::text
  union all select 'a blog post', blog_get('9a1c0000-0000-4000-8000-0000000000b1')::text
  union all select 'a comment on a blog', blog_get('9a1c0000-0000-4000-8000-0000000000b2')::text
  union all select 'a shared report', public_report('9a1c0000-0000-4000-8000-0000000000e1')::text
  union all select 'a shared project', public_project('9a1c0000-0000-4000-8000-0000000000e2')::text
  union all select 'a club''s posts', (select string_agg(to_jsonb(f)::text, ' ') from community_feed('9a1c0000-0000-4000-8000-0000000000d1') f)
  union all select 'a club''s replies', (select string_agg(to_jsonb(f)::text, ' ') from community_thread('9a1c0000-0000-4000-8000-0000000000d2') f)
  union all select 'the old competition board', (select string_agg(name, ', ') from competition_board('9a1c0000-0000-4000-8000-0000000000f1'))
  union all select 'the competition boards', competition_boards('9a1c0000-0000-4000-8000-0000000000f1')::text
  union all select 'the public page of the competition', competition_public('9a1c0000-0000-4000-8000-0000000000f1')::text
  union all select 'winners of before', competition_past_winners(30)::text
  union all select 'our wins', competition_wins('9a1c0000-0000-4000-8000-000000000001')::text
  union all select 'search', search_all('Zawadi', null, 20)::text
$$;
create or replace function pg_temp.no_name(who text) returns void language plpgsql as $$
declare r record; seen int := 0;
begin
  for r in select * from pg_temp.places() loop
    if r.holds is not null then seen := seen + 1; end if;
    if r.holds ~* 'zawadi|secretname|pv_kid' then raise exception 'SECURITY TEST FAILED: % reads a hidden name in %: %', who, r.place, left(r.holds, 300); end if;
  end loop;
  if seen < 10 then raise exception 'TEST FAILED: % saw only % places', who, seen; end if;
end $$;

-- ---------- A child nobody has asked yet ----------
do $$ declare v record; begin
  select * into v from privacy_of(pg_temp.id('pv_kid'));
  assert v.board = 'hidden' and v.write = 'nobody' and v.profile = 'off' and v.ai = false, 'a child starts with the most private choices';
  select * into v from privacy_of(pg_temp.id('pv_adult'));
  assert v.board = 'full' and v.write = 'all' and v.profile = 'off' and v.ai, 'a grown-up keeps what they had';
end $$;
set role authenticated;
select pg_temp.login('pv_pal'); select pg_temp.no_name('a classmate');
select pg_temp.login('pv_far'); select pg_temp.no_name('somebody from another school');
reset role; set role anon;
select pg_temp.login(null);
do $$ declare t text; begin
  t := blog_list()::text || blog_get('9a1c0000-0000-4000-8000-0000000000b1')::text || public_report('9a1c0000-0000-4000-8000-0000000000e1')::text || public_project('9a1c0000-0000-4000-8000-0000000000e2')::text
    || competition_boards('9a1c0000-0000-4000-8000-0000000000f1')::text || competition_past_winners(30)::text || display_name(pg_temp.id('pv_kid'));
  assert t !~* 'zawadi|secretname|pv_kid', 'SECURITY TEST FAILED: a visitor reads a hidden name';
  assert t ~ 'Student \d{4}', 'something stands in its place';
  assert public_cv('pv_kid') is null, 'a page that is off is not there';
end $$;
reset role; set role authenticated;
-- the people who look after the child see who it is
select pg_temp.login('pv_teach');
do $$ begin
  assert display_name(pg_temp.id('pv_kid')) = 'Zawadi Secretname', 'the teacher sees the full name';
  assert exists (select 1 from class_people('9a1c0000-0000-4000-8000-0000000000a1') where full_name = 'Zawadi Secretname' and username = 'pv_kid'), 'the teacher''s class list is whole';
  assert exists (select 1 from class_leaderboard('9a1c0000-0000-4000-8000-0000000000a1') where full_name = 'Zawadi Secretname'), 'and the class board';
  assert exists (select 1 from lecture_qa('9a1c0000-0000-4000-8000-0000000000c2') where author_name = 'Zawadi Secretname'), 'and who asked';
end $$;
-- the organizer, who is a stranger to the child
select pg_temp.login('pv_tutor');
do $$ declare t text; begin
  select string_agg(e::text, ' ') into t from competition_entries_for('9a1c0000-0000-4000-8000-0000000000f1') e;
  assert t ~ 'Student \d{4}' and t !~* 'zawadi|secretname|pv_kid', 'SECURITY TEST FAILED: the organizer reads a hidden name among the entries';
  select string_agg(e::text, ' ') into t from competition_results_for('9a1c0000-0000-4000-8000-0000000000f1') e;
  assert t ~ 'Student \d{4}' and t !~* 'zawadi|secretname|pv_kid', 'SECURITY TEST FAILED: the organizer reads a hidden name among the results';
end $$;
select pg_temp.login('pv_mum');
do $$ begin assert display_name(pg_temp.id('pv_kid')) = 'Zawadi Secretname', 'the parent sees the full name'; end $$;

-- ---------- Nobody reads or changes the choices of somebody else ----------
select pg_temp.login('pv_far');
select pg_temp.says($$select * from privacy_choices$$, 'permission denied', 'reading the table');
select pg_temp.says($$insert into privacy_choices (user_id, board) values (auth.uid(), 'short')$$, 'permission denied', 'writing the table');
select pg_temp.says(format($$select * from privacy_of(%L)$$, pg_temp.id('pv_kid')), 'permission denied', 'asking for the choices of somebody else');
select pg_temp.says(format($$select set_privacy('{"board":"short"}', %L)$$, pg_temp.id('pv_kid')), 'cannot change', 'changing somebody else''s choices');
do $$ begin assert my_privacy(pg_temp.id('pv_kid')) is null, 'SECURITY TEST FAILED: a stranger reads the choices'; end $$;
select pg_temp.login('pv_teach');
select pg_temp.says(format($$select set_privacy('{"ai":true}', %L)$$, pg_temp.id('pv_kid')), 'cannot change', 'a teacher is not a parent');
select pg_temp.says($$select set_privacy('{"board":"hidden"}')$$, 'who teaches them', 'a teacher hides their name');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.says($$select my_privacy()$$, 'permission denied', 'a visitor asks');
select pg_temp.says($$select set_privacy('{}')$$, 'permission denied', 'a visitor changes');
reset role; set role authenticated;

-- ---------- The child chooses ----------
select pg_temp.login('pv_kid');
select pg_temp.says($$select set_privacy('{"board":"full"}')$$, 'for grown-ups', 'a child shows the full name to everybody');
select pg_temp.says($$select set_privacy('{"write":"all"}')$$, 'for grown-ups', 'a child lets everybody write');
select pg_temp.says($$select set_privacy('{"board":"nick"}')$$, 'Write a nickname', 'a nickname that is empty');
select pg_temp.says($$select set_privacy('{"nick":"call 0911223344"}')$$, 'phone number', 'a phone number');
select pg_temp.says($$select set_privacy('{"nick":"x@y.example"}')$$, 'phone number', 'an address');
select pg_temp.says($$select set_privacy('{"nick":"Supademy Team"}')$$, 'from the team', 'a name of the team');
select pg_temp.says($$select set_privacy('{"locked_by":null}')$$, 'Unknown choice', 'a choice that does not exist');
select pg_temp.says($$select set_privacy('{"board":null}')$$, 'Unknown choice', 'no value');
select pg_temp.says($$select set_privacy('{}', null, true)$$, 'Only a parent', 'a child locks');
do $$ declare j jsonb; begin
  j := set_privacy('{"nick":"  Green   Heron ","board":"nick"}');
  assert j->>'nick' = 'Green Heron' and j->>'board' = 'nick' and j->'seen'->'stranger'->>'name' = 'Green Heron' and j->'seen'->'teacher'->>'name' = 'Zawadi Secretname', 'a nickname';
  assert (set_privacy('{"nick":"ዘዋዲ"}'))->>'nick' = 'ዘዋዲ', 'in any alphabet';
  perform set_privacy('{"nick":"Green Heron"}');
end $$;
select pg_temp.login('pv_pal'); select pg_temp.no_name('a classmate who sees a nickname');
do $$ begin
  assert exists (select 1 from class_leaderboard('9a1c0000-0000-4000-8000-0000000000a1') where full_name = 'Green Heron'), 'the nickname is on the class board';
  assert competition_boards('9a1c0000-0000-4000-8000-0000000000f1')::text like '%Green Heron%', 'and on the competition board';
end $$;
select pg_temp.says(format('select remove_nickname(%L)', pg_temp.id('pv_kid')), 'Only the school', 'a classmate takes a nickname away');
select pg_temp.login('pv_teach');
select remove_nickname(pg_temp.id('pv_kid'));
select pg_temp.login('pv_kid');
do $$ declare j jsonb; begin
  j := my_privacy(); assert j->>'board' = 'hidden' and j->>'nick' = '', 'a teacher took the nickname away';
  perform set_privacy('{"board":"short"}');
end $$;
select pg_temp.login('pv_pal');
do $$ begin
  assert display_name(pg_temp.id('pv_kid')) = 'Zawadi S.', 'first name and initial';
  assert (select count(*) from pg_temp.places() where holds ~ 'Zawadi S\.') >= 10, 'on the boards too';
  assert (select count(*) from pg_temp.places() where holds ~ 'Secretname') = 0, 'SECURITY TEST FAILED: the family name is read';
end $$;

-- ---------- The public page ----------
do $$ begin assert public_cv('pv_kid') is null, 'off'; end $$;
select pg_temp.login('pv_kid'); select null from set_privacy('{"profile":"school"}');
select pg_temp.login('pv_pal');
do $$ declare j jsonb; begin
  j := public_cv('pv_kid'); assert j->>'full_name' = 'Zawadi S.' and j->>'photo' = '' and (j->>'for_school')::boolean, 'somebody of the same school, without the photo';
  assert j->'certificates'->0->>'code' is null, 'SECURITY TEST FAILED: a certificate''s code leads to the full name';
end $$;
select pg_temp.login('pv_far'); do $$ begin assert public_cv('pv_kid') is null, 'SECURITY TEST FAILED: another school sees the page'; end $$;
select pg_temp.login('pv_kid'); select null from set_privacy('{"profile":"on"}');
reset role; set role anon; select pg_temp.login(null);
do $$ begin assert public_cv('pv_kid')->>'full_name' = 'Zawadi S.', 'on: everybody'; end $$;
reset role; set role authenticated;
-- the switch on the profile page still works by itself
select pg_temp.login('pv_kid');
update cv_profiles set is_public = false where user_id = auth.uid();
do $$ begin assert my_privacy()->>'profile' = 'off' , 'the profile page turned it off'; end $$;

-- ---------- Who may write ----------
select null from set_privacy('{"write":"nobody"}');
select pg_temp.login('pv_pal');
select pg_temp.says($$insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Hello')$$, 'row-level security', 'nobody may write');
do $$ begin assert (blog_get('9a1c0000-0000-4000-8000-0000000000b1')->>'can_comment')::boolean = false, 'and the page knows'; end $$;
select pg_temp.login('pv_kid'); select null from set_privacy('{"write":"teachers"}');
insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'My own answer');
select pg_temp.login('pv_pal');
select pg_temp.says($$insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Hello')$$, 'row-level security', 'a classmate is not a teacher');
select pg_temp.login('pv_teach'); insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Well done');
select pg_temp.login('pv_tutor');
select pg_temp.says($$insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Hello')$$, 'row-level security', 'a tutor who is a stranger');
select pg_temp.login('pv_kid'); select null from set_privacy('{"write":"classes"}');
select pg_temp.login('pv_pal'); insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Hello');
select pg_temp.login('pv_far');
select pg_temp.says($$insert into blog_comments (post_id, body) values ('9a1c0000-0000-4000-8000-0000000000b1', 'Hello')$$, 'row-level security', 'somebody from another school');
reset role;
do $$ begin
  insert into person_blocks (user_id, blocked_id) values (pg_temp.id('pv_kid'), pg_temp.id('pv_pal'));
  assert not may_write_to(pg_temp.id('pv_kid'), pg_temp.id('pv_pal')), 'somebody who was blocked';
  assert may_write_to(pg_temp.id('pv_kid'), pg_temp.id('pv_mum')), 'a parent always';
  assert not may_write_to(pg_temp.id('pv_kid'), null), 'a visitor never';
  assert may_write_to(pg_temp.id('pv_adult'), pg_temp.id('pv_far')), 'a grown-up as before';
  delete from person_blocks where user_id = pg_temp.id('pv_kid');
  -- a tutor the family agreed on, also when nobody may write, sees a first name and not a number
  update privacy_choices set write = 'nobody', board = 'hidden' where user_id = pg_temp.id('pv_kid');
  assert display_name_for(pg_temp.id('pv_kid'), pg_temp.id('pv_tutor')) ~ '^Student \d{4}$', 'a tutor who is a stranger reads no name';
  insert into tutor_requests (tutor_id, requester_id, subject, mode, status, agreed_at) values (pg_temp.id('pv_tutor'), pg_temp.id('pv_kid'), 'Biology', 'online', 'accepted', now());
  assert may_write_to(pg_temp.id('pv_kid'), pg_temp.id('pv_tutor')) and display_name_for(pg_temp.id('pv_kid'), pg_temp.id('pv_tutor')) = 'Zawadi S.', 'an agreed tutor';
  assert display_name_for(pg_temp.id('pv_kid'), pg_temp.id('pv_pal')) ~ '^Student \d{4}$', 'in a notice for a classmate';
  assert display_name_for(pg_temp.id('pv_kid'), pg_temp.id('pv_teach')) = 'Zawadi Secretname', 'in a notice for the teacher';
end $$;

-- ---------- The parent's lock ----------
set role authenticated;
select pg_temp.login('pv_mum');
do $$ declare j jsonb; begin
  j := set_privacy('{"board":"short","write":"teachers","profile":"off","ai":false}', pg_temp.id('pv_kid'), true);
  assert (j->>'locked')::boolean and (j->>'can_change')::boolean and j->>'board' = 'short', 'the parent chose and locked';
  perform set_privacy('{"ai":false}', pg_temp.id('pv_kid'));
end $$;
select pg_temp.says(format($$select set_privacy('{"ai":true}', %L)$$, pg_temp.id('pv_pal')), 'cannot change', 'somebody else''s child');
select pg_temp.login('pv_kid');
select pg_temp.says($$select set_privacy('{"ai":true}')$$, 'Your parent chose this', 'the child changes a locked choice');
select pg_temp.says($$update cv_profiles set is_public = true where user_id = auth.uid()$$, 'Your parent chose this', 'around the lock, on the profile page');
do $$ begin
  assert (my_privacy()->>'locked')::boolean and not (my_privacy()->>'can_change')::boolean, 'the child sees that it is locked';
  assert (select count(*) from notifications where user_id = auth.uid() and kind = 'privacy') = 1, 'one notice, not two';
  assert my_data()->'privacy'->>'board' = 'short', 'the choices are in the downloaded data';
end $$;
reset role;
do $$ begin
  update guardianships set status = 'revoked' where student_id = pg_temp.id('pv_kid');
end $$;
set role authenticated; select pg_temp.login('pv_kid');
do $$ begin assert (set_privacy('{"ai":true}')->>'ai')::boolean, 'no parent is linked any more: the lock is over'; end $$;
select pg_temp.login('pv_mum');
select pg_temp.says(format($$select set_privacy('{"ai":false}', %L)$$, pg_temp.id('pv_kid')), 'cannot change', 'a parent who is not linked any more');
reset role;
set session_replication_role = replica; delete from competitions where id = '9a1c0000-0000-4000-8000-0000000000f1'; delete from competition_entries where competition_id = '9a1c0000-0000-4000-8000-0000000000f1'; set session_replication_role = origin;
-- deleting the account takes the choices along
delete from auth.users where email like 'pv\_%@test.local';
do $$ begin assert not exists (select 1 from privacy_choices c where not exists (select 1 from profiles p where p.id = c.user_id)), 'nothing stays'; end $$;
delete from communities where id = '9a1c0000-0000-4000-8000-0000000000d1'; delete from classes where id = '9a1c0000-0000-4000-8000-0000000000a1'; delete from courses where id = '9a1c0000-0000-4000-8000-0000000000c1'; delete from schools where slug in ('pv-a', 'pv-b');
select 'Privacy tests passed';
