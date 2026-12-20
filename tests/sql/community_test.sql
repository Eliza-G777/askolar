-- =====================================================================
-- The community feed: joining clubs, who reads and writes, moderation, reports and children's privacy.
-- Runs after pilot_test.sql (same database).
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

-- Two schools; school A: a teacher who is its admin, a plain teacher, three students. School B: a teacher and a student. A parent and a tutor.
insert into schools (id, slug, name) values ('c0a00000-0000-4000-8000-000000000001', 'club-a', 'Club School A'), ('c0b00000-0000-4000-8000-000000000001', 'club-b', 'Club School B');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'c_', '')) || ' Surname'), '{"brana":true}' from unnest(array['c_head', 'c_teach', 'c_kid', 'c_pal', 'c_out', 'c_bteach', 'c_bkid', 'c_parent', 'c_tutor']) n;
update profiles set role = 'teacher', school_id = 'c0a00000-0000-4000-8000-000000000001' where username in ('c_head', 'c_teach');
update profiles set role = 'student', school_id = 'c0a00000-0000-4000-8000-000000000001' where username in ('c_kid', 'c_pal', 'c_out');
update profiles set role = 'teacher', school_id = 'c0b00000-0000-4000-8000-000000000001' where username = 'c_bteach';
update profiles set role = 'student', school_id = 'c0b00000-0000-4000-8000-000000000001' where username = 'c_bkid';
update profiles set role = 'parent', school_id = null where username = 'c_parent';
update profiles set role = 'tutor', school_id = null where username = 'c_tutor';
insert into memberships (user_id, school_id, role) select id, school_id, 'school_admin' from profiles where username = 'c_head';

-- ---------- Making a club ----------
set role authenticated;
select pg_temp.login('c_teach');
select pg_temp.refused($$insert into communities (slug, name, school_id) values ('x-club', 'X', 'c0a00000-0000-4000-8000-000000000001')$$, 'a plain teacher makes a club');
select pg_temp.login('c_head');
select pg_temp.refused($$insert into communities (slug, name, school_id) values ('x-club', 'X', 'c0b00000-0000-4000-8000-000000000001')$$, 'a school admin makes a club in another school');
insert into communities (id, slug, name, school_id, visibility, join_rule) values ('c0c00000-0000-4000-8000-000000000001', 'club-open', 'Open Club', 'c0a00000-0000-4000-8000-000000000001', 'public', 'open'),
  ('c0c00000-0000-4000-8000-000000000002', 'club-ask', 'Ask Club', 'c0a00000-0000-4000-8000-000000000001', 'school', 'ask'), ('c0c00000-0000-4000-8000-000000000003', 'club-closed', 'Closed Club', 'c0a00000-0000-4000-8000-000000000001', 'members', 'closed');
select pg_temp.is_true($$select bool_and(role = 'leader') and count(*) = 3 from community_status(null) where id::text like 'c0c%'$$, 'whoever makes a club leads it');

-- ---------- Joining ----------
select pg_temp.login('c_kid');
select pg_temp.is_true($$select join_community('c0c00000-0000-4000-8000-000000000001') = 'member'$$, 'a student joins an open club at once');
select pg_temp.is_true($$select join_community('c0c00000-0000-4000-8000-000000000002') = 'asked' and join_community('c0c00000-0000-4000-8000-000000000002') = 'asked'$$, 'a student asks to join');
select pg_temp.refused($$select join_community('c0c00000-0000-4000-8000-000000000003')$$, 'a student joins a closed club');
select pg_temp.is_true($$select count(*) = 0 from community_status(null) where id = 'c0c00000-0000-4000-8000-000000000003'$$, 'a members-only club is not listed for others');
select pg_temp.refused($$insert into community_members (community_id, user_id, role) values ('c0c00000-0000-4000-8000-000000000002', auth.uid(), 'leader')$$, 'a student makes themself leader');
select pg_temp.rows_are($$update community_members set role = 'leader' where user_id = auth.uid()$$, 0, 'a member makes themself leader');
select pg_temp.refused($$select set_community_member('c0c00000-0000-4000-8000-000000000002', auth.uid(), 'accept')$$, 'a student accepts their own request');
select pg_temp.refused($$insert into community_requests (community_id, user_id) values ('c0c00000-0000-4000-8000-000000000002', auth.uid())$$, 'a request is written directly');
select pg_temp.rows_are($$select * from community_people('c0c00000-0000-4000-8000-000000000001')$$, 0, 'a member does not get the list of people');
select pg_temp.login('c_bkid');
select pg_temp.refused($$select join_community('c0c00000-0000-4000-8000-000000000001')$$, 'a student of another school joins');
select pg_temp.login('c_parent'); select pg_temp.refused($$select join_community('c0c00000-0000-4000-8000-000000000001')$$, 'a parent joins a school club');
select pg_temp.refused($$select join_community(default_community())$$, 'an adult outsider joins');
select pg_temp.login('c_tutor'); select pg_temp.refused($$select join_community('c0c00000-0000-4000-8000-000000000001')$$, 'a tutor joins a school club');
select pg_temp.login('c_head');
select pg_temp.refused($$insert into community_members (community_id, user_id) select 'c0c00000-0000-4000-8000-000000000001', id from (select 'c0000000-0000-4000-8000-000000000000'::uuid id) z$$, 'a leader adds someone who is not of the school');
select pg_temp.rows_are($$select * from community_people('c0c00000-0000-4000-8000-000000000002') where asked$$, 1, 'a leader sees the request');
select set_community_member('c0c00000-0000-4000-8000-000000000002', (select user_id from community_people('c0c00000-0000-4000-8000-000000000002') where asked), 'accept');
select pg_temp.refused($$select leave_community('c0c00000-0000-4000-8000-000000000001')$$, 'the last leader leaves');

-- ---------- Posting ----------
select pg_temp.login('c_kid');
select pg_temp.is_true($$select count(*) = 1 from notifications where kind = 'community.joined'$$, 'the student is told they were accepted');
insert into community_posts (id, community_id, kind, title, body, pinned, is_public) values ('c0d00000-0000-4000-8000-000000000001', 'c0c00000-0000-4000-8000-000000000001', 'question', 'Why is the sky blue?', 'Light 299792458 m/s', true, false);
select pg_temp.is_true($$select not pinned and author_id = auth.uid() from community_posts where id = 'c0d00000-0000-4000-8000-000000000001'$$, 'a member cannot pin their own post');
select pg_temp.refused($$insert into community_posts (community_id, kind, title) values ('c0c00000-0000-4000-8000-000000000001', 'announcement', 'Hello')$$, 'a member posts an announcement');
select pg_temp.refused($$insert into community_posts (community_id, kind, title, starts_at) values ('c0c00000-0000-4000-8000-000000000001', 'event', 'Party', now())$$, 'a member posts an event');
select pg_temp.refused($$insert into community_posts (community_id, body) values ('c0c00000-0000-4000-8000-000000000001', 'call me 0911 234 567')$$, 'a phone number is posted');
select pg_temp.refused($$insert into community_posts (community_id, body) values ('c0c00000-0000-4000-8000-000000000001', '+251911234567')$$, 'an international phone number is posted');
select pg_temp.refused($$insert into community_posts (community_id, body) values ('c0c00000-0000-4000-8000-000000000001', 'write to me@example.com')$$, 'an email address is posted');
insert into community_posts (community_id, author_id, body) select 'c0c00000-0000-4000-8000-000000000001', auth.uid(), 'mine';
select pg_temp.refused($$insert into community_posts (community_id, author_id, body) values ('c0c00000-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111', 'as someone else'); select 1 / (select count(*) from community_posts where body = 'as someone else' and author_id <> auth.uid())$$, 'a post in someone else''s name');
delete from community_posts where body in ('mine', 'as someone else');
select pg_temp.login('c_head');
insert into community_posts (id, community_id, kind, title, body, starts_at, place, is_public) values
  ('c0d00000-0000-4000-8000-000000000002', 'c0c00000-0000-4000-8000-000000000001', 'event', 'Star night', 'Bring a coat', now() + interval '3 days', 'School yard', true),
  ('c0d00000-0000-4000-8000-000000000003', 'c0c00000-0000-4000-8000-000000000001', 'announcement', 'For our school', 'Inside', null, '', false);
select pg_temp.refused($$insert into community_posts (community_id, body, is_public) values ('c0c00000-0000-4000-8000-000000000001', 'chat', true)$$, 'a discussion is made public');
update community_posts set title = 'Rewritten', pinned = true where id = 'c0d00000-0000-4000-8000-000000000001';
select pg_temp.is_true($$select title = 'Why is the sky blue?' and pinned from community_posts where id = 'c0d00000-0000-4000-8000-000000000001'$$, 'a leader pins a post but cannot rewrite it');
insert into community_comments (id, post_id, body) values ('c0e00000-0000-4000-8000-000000000001', 'c0d00000-0000-4000-8000-000000000001', 'Blue light scatters more.');

-- ---------- Who reads what ----------
select pg_temp.login('c_kid');
select pg_temp.is_true($$select count(*) = 3 and bool_and(access = 2) from community_feed()$$, 'a member reads everything in the club');
select pg_temp.is_true($$select count(*) = 1 from community_thread('c0d00000-0000-4000-8000-000000000001')$$, 'and the replies');
select pg_temp.is_true($$select count(*) = 1 from notifications where kind = 'community.comment' and link = '#community/club-open/c0d00000-0000-4000-8000-000000000001'$$, 'the author is told about a reply');
select pg_temp.is_true($$select count(*) = 2 from notifications where kind in ('community.event', 'community.announcement')$$, 'members are told about events and announcements');
insert into community_likes (post_id) values ('c0d00000-0000-4000-8000-000000000002');
select pg_temp.login('c_out');
select pg_temp.is_true($$select string_agg(kind, ',' order by kind) = 'announcement,event' from community_feed()$$, 'someone of the school who did not join sees announcements and events only');
select pg_temp.is_true($$select string_agg(kind, ',' order by kind) = 'announcement,event' from community_posts$$, 'also when reading the table');
select pg_temp.rows_are($$select * from community_thread('c0d00000-0000-4000-8000-000000000001')$$, 0, 'and no replies');
select pg_temp.rows_are($$select * from community_comments$$, 0, 'also in the table');
select pg_temp.refused($$insert into community_comments (post_id, body) values ('c0d00000-0000-4000-8000-000000000001', 'hi')$$, 'someone who did not join comments');
select pg_temp.refused($$insert into community_posts (community_id, body) values ('c0c00000-0000-4000-8000-000000000001', 'hi')$$, 'someone who did not join posts');
select pg_temp.rows_are($$select * from community_likes$$, 0, 'who is going is private');
select pg_temp.is_true($$select likes = 1 from community_feed() where kind = 'event'$$, 'only the number is shown');
select pg_temp.login('c_bteach');
select pg_temp.rows_are($$select * from community_feed('c0c00000-0000-4000-8000-000000000001')$$, 0, 'a teacher of another school reads a club');
select pg_temp.rows_are($$select * from community_posts$$, 0, 'a teacher of another school reads the table');
select pg_temp.rows_are($$select * from community_people('c0c00000-0000-4000-8000-000000000001')$$, 0, 'a teacher of another school lists its people');
select pg_temp.refused($$select moderate_community('community_post', 'c0d00000-0000-4000-8000-000000000001', true)$$, 'a teacher of another school moderates');
select pg_temp.login(null);
set role anon;
select pg_temp.is_true($$select count(*) = 1 and bool_and(title = 'Star night') from community_public('c0c00000-0000-4000-8000-000000000001')$$, 'a visitor sees only what was made public');
select pg_temp.refused($$select author_id from community_posts$$, 'a visitor reads the posts table');
select pg_temp.refused($$select * from community_feed()$$, 'a visitor reads the feed');
select pg_temp.refused($$select * from community_people('c0c00000-0000-4000-8000-000000000001')$$, 'a visitor lists people');
select pg_temp.is_true($$select access = 0 and role is null and not can_join from community_status(array['c0c00000-0000-4000-8000-000000000001']::uuid[])$$, 'a visitor has no access inside');

-- ---------- Reports and moderation ----------
set role authenticated;
select pg_temp.login('c_kid');
insert into reports (reporter_id, target_type, target_id, target_label, reason, school_id) values (auth.uid(), 'community_comment', 'c0e00000-0000-4000-8000-000000000001', 'x', 'other', null);
select pg_temp.is_true($$select school_id = 'c0a00000-0000-4000-8000-000000000001' and target_link = '#community/club-open/c0d00000-0000-4000-8000-000000000001' from reports where target_type = 'community_comment'$$, 'a report goes to the club''s school with the right link');
select pg_temp.login('c_bkid');
select pg_temp.refused($$insert into reports (reporter_id, target_type, target_id, reason) values (auth.uid(), 'community_post', 'c0d00000-0000-4000-8000-000000000001', 'other')$$, 'someone reports a post they cannot see');
select pg_temp.login('c_teach');
select pg_temp.rows_are($$select * from reports where target_type = 'community_comment'$$, 1, 'a teacher of the school sees the report');
select moderate_community('community_post', 'c0d00000-0000-4000-8000-000000000001', true, 'Please be kind');
select pg_temp.login('c_kid');
select pg_temp.is_true($$select hidden from community_feed() where id = 'c0d00000-0000-4000-8000-000000000001'$$, 'the author still sees that it was hidden');
update community_posts set hidden = false where id = 'c0d00000-0000-4000-8000-000000000001';
select pg_temp.is_true($$select hidden from community_posts where id = 'c0d00000-0000-4000-8000-000000000001'$$, 'and cannot show it again');
select pg_temp.is_true($$select count(*) = 1 from notifications where kind = 'community.hidden' and body = 'Please be kind'$$, 'the author is told why');
select pg_temp.login('c_pal');
select join_community('c0c00000-0000-4000-8000-000000000001') \gset
select pg_temp.rows_are($$select * from community_feed() where kind = 'question'$$, 0, 'members no longer see a hidden post');
select pg_temp.rows_are($$select * from community_posts where kind = 'question'$$, 0, 'also in the table');
select pg_temp.rows_are($$delete from community_posts$$, 0, 'a member deletes other people''s posts');
select pg_temp.login('c_head');
select pg_temp.is_true($$select count(*) = 1 from audit_log where action = 'community.hide'$$, 'hiding is in the audit log');

-- ---------- Editing a club ----------
select pg_temp.login('c_head');
select pg_temp.rows_are($$update communities set description = 'New words' where id = 'c0c00000-0000-4000-8000-000000000001'$$, 1, 'a school admin edits a club of the school');
update communities set school_id = 'c0b00000-0000-4000-8000-000000000001' where id = 'c0c00000-0000-4000-8000-000000000001';
select pg_temp.is_true($$select school_id = 'c0a00000-0000-4000-8000-000000000001' from communities where id = 'c0c00000-0000-4000-8000-000000000001'$$, 'a club cannot be moved to another school');
select pg_temp.login('c_bteach');
select pg_temp.rows_are($$update communities set description = 'x' where id = 'c0c00000-0000-4000-8000-000000000001'$$, 0, 'a teacher of another school edits a club');

-- ---------- Leaving the school ----------
reset role;
select pg_temp.login(null);
update profiles set school_id = 'c0b00000-0000-4000-8000-000000000001' where username = 'c_kid';
select pg_temp.is_true($$select count(*) = 0 from community_members m join profiles p on p.id = m.user_id where p.username = 'c_kid'$$, 'a person who leaves a school leaves its clubs');
set role authenticated;
select pg_temp.login('c_kid');
select pg_temp.rows_are($$select * from community_feed()$$, 0, 'and reads nothing there');
reset role;
select pg_temp.login(null);
delete from reports where target_type like 'community%';
delete from schools where slug in ('club-a', 'club-b');
delete from auth.users where email like 'c\_%@test.local';
select pg_temp.is_true($$select count(*) = 0 from community_posts$$, 'nothing is left behind');
select 'Community tests passed';
