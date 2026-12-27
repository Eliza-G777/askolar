-- Askolar 3.4: blocking a person. It hides what they write from the one who blocked, and only from them; nobody learns of it.
\set ON_ERROR_STOP on
reset role;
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
insert into schools (id, slug, name) values ('b10c0000-0000-4000-8000-000000000001', 'bl-a', 'Block School');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'bl_', '')) || ' Surname'), '{"brana":true}' from unnest(array['bl_teach', 'bl_kid', 'bl_bad', 'bl_pal', 'bl_far']) n;
update profiles set role = 'teacher', school_id = 'b10c0000-0000-4000-8000-000000000001' where username = 'bl_teach';
update profiles set role = 'student', school_id = 'b10c0000-0000-4000-8000-000000000001' where username in ('bl_kid', 'bl_bad', 'bl_pal');
update profiles set role = 'student', school_id = null where username = 'bl_far';
insert into communities (id, slug, name, school_id) values ('b10c0000-0000-4000-8000-0000000000c1', 'bl-club', 'Block Club', 'b10c0000-0000-4000-8000-000000000001');
insert into community_members (community_id, user_id, role) select 'b10c0000-0000-4000-8000-0000000000c1', id, 'member' from profiles where username in ('bl_kid', 'bl_bad', 'bl_pal') on conflict do nothing;
insert into classes (id, name, code, owner_id, school_id) select 'b10c0000-0000-4000-8000-0000000000a1', 'Block class', 'BLOCK1', id, school_id from profiles where username = 'bl_teach';
insert into class_members (class_id, user_id) select 'b10c0000-0000-4000-8000-0000000000a1', id from profiles where username in ('bl_kid', 'bl_bad', 'bl_pal') on conflict do nothing;
insert into class_posts (id, class_id, author_id, kind, title, body) select 'b10c0000-0000-4000-8000-0000000000b1', 'b10c0000-0000-4000-8000-0000000000a1', id, 'announcement', 'Bring notebooks', '' from profiles where username = 'bl_teach';
insert into community_posts (id, community_id, author_id, kind, title) select v.id::uuid, 'b10c0000-0000-4000-8000-0000000000c1', p.id, v.kind, v.title
  from (values ('b10c0000-0000-4000-8000-0000000000d1', 'bl_bad', 'post', 'From the one'), ('b10c0000-0000-4000-8000-0000000000d2', 'bl_pal', 'post', 'From a friend'),
    ('b10c0000-0000-4000-8000-0000000000d3', 'bl_teach', 'announcement', 'From the teacher'), ('b10c0000-0000-4000-8000-0000000000d4', 'bl_kid', 'question', 'My question')) v(id, who, kind, title) join profiles p on p.username = v.who;
insert into community_comments (id, post_id, author_id, body) select v.id::uuid, 'b10c0000-0000-4000-8000-0000000000d4', p.id, v.body
  from (values ('b10c0000-0000-4000-8000-0000000000e1', 'bl_bad', 'An unkind reply'), ('b10c0000-0000-4000-8000-0000000000e2', 'bl_pal', 'A kind reply')) v(id, who, body) join profiles p on p.username = v.who;
insert into post_comments (id, post_id, author_id, body) select v.id::uuid, 'b10c0000-0000-4000-8000-0000000000b1', p.id, v.body
  from (values ('b10c0000-0000-4000-8000-0000000000f1', 'bl_bad', 'An unkind comment'), ('b10c0000-0000-4000-8000-0000000000f2', 'bl_pal', 'A kind comment')) v(id, who, body) join profiles p on p.username = v.who;

set role authenticated;
select pg_temp.login('bl_kid');
do $$ begin
  assert (select count(*) from community_feed('b10c0000-0000-4000-8000-0000000000c1')) = 4, 'before: every post';
  assert (select comments from community_feed(p_post := 'b10c0000-0000-4000-8000-0000000000d4')) = 2, 'before: two replies';
  assert (select count(*) from post_comments where post_id = 'b10c0000-0000-4000-8000-0000000000b1') = 2, 'before: two class comments';
  assert block_author('community_comment', 'b10c0000-0000-4000-8000-0000000000e1') = 'Bad S.', 'the short name comes back, not the full one';
  assert block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d2') = 'Pal S.', 'a post works too';
  perform unblock_person((select id from my_blocks() where name = 'Pal S.'));
  assert (select count(*) from my_blocks()) = 1, 'unblocked again';
  assert (select array_agg(title order by title) from community_feed('b10c0000-0000-4000-8000-0000000000c1')) = array['From a friend', 'From the teacher', 'My question'], 'their post is gone from the feed';
  assert not exists (select 1 from community_feed(p_post := 'b10c0000-0000-4000-8000-0000000000d1')), 'and cannot be opened by its link';
  assert (select array_agg(body) from community_thread('b10c0000-0000-4000-8000-0000000000d4')) = array['A kind reply'], 'their reply is gone';
  assert (select comments from community_feed(p_post := 'b10c0000-0000-4000-8000-0000000000d4')) = 1, 'and is not counted';
  assert (select array_agg(body) from post_comments where post_id = 'b10c0000-0000-4000-8000-0000000000b1') = array['A kind comment'], 'their class comment is gone';
end $$;
select pg_temp.says($$select block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d4')$$, 'cannot block yourself', 'blocking oneself');
select pg_temp.says($$select block_author('profile', 'b10c0000-0000-4000-8000-0000000000d4')$$, 'Nobody can be blocked', 'another kind of thing');
select pg_temp.says($$select * from person_blocks$$, 'permission denied', 'reading the table');
select pg_temp.says($$insert into person_blocks (user_id, blocked_id) select id, auth.uid() from profiles limit 1$$, 'permission denied', 'writing a block for somebody else');
-- a teacher's announcement still shows after the teacher is blocked
do $$ begin
  perform block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d3');
  assert exists (select 1 from community_feed('b10c0000-0000-4000-8000-0000000000c1') where title = 'From the teacher'), 'nobody misses a notice of the school';
end $$;
-- the others: they see everything, and learn nothing
select pg_temp.login('bl_bad');
do $$ begin
  assert (select count(*) from community_feed('b10c0000-0000-4000-8000-0000000000c1')) = 4, 'the blocked person notices nothing';
  assert (select count(*) from my_blocks()) = 0, 'and sees no block';
  assert not i_blocked((select id from profiles where username = 'bl_bad')), 'and learns nothing from the helper';
end $$;
insert into community_comments (post_id, body) values ('b10c0000-0000-4000-8000-0000000000d4', 'Again');
select pg_temp.login('bl_pal');
do $$ begin assert (select count(*) from community_thread('b10c0000-0000-4000-8000-0000000000d4')) = 3, 'another member still sees all replies'; end $$;
insert into community_comments (post_id, body) values ('b10c0000-0000-4000-8000-0000000000d4', 'Hello');
-- people who look after the club or the class keep seeing everything
select pg_temp.login('bl_teach');
select pg_temp.says($$select block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d1')$$, 'You look after this group', 'a teacher blocks in their own club');
select pg_temp.says($$select block_author('post_comment', 'b10c0000-0000-4000-8000-0000000000f1')$$, 'You look after this group', 'a teacher blocks in their own class');
-- somebody from outside cannot use it to find out who wrote what, and a visitor cannot use it at all
select pg_temp.login('bl_far');
select pg_temp.says($$select block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d1')$$, 'no longer exists', 'a post they cannot see');
select pg_temp.says($$select block_author('community_comment', 'b10c0000-0000-4000-8000-0000000000e1')$$, 'no longer exists', 'a reply they cannot see');
select pg_temp.says($$select block_author('post_comment', 'b10c0000-0000-4000-8000-0000000000f1')$$, 'no longer exists', 'a class comment they cannot see');
reset role;
set role anon;
select pg_temp.login(null);
select pg_temp.says($$select block_author('community_post', 'b10c0000-0000-4000-8000-0000000000d1')$$, 'permission denied', 'a visitor');
select pg_temp.says($$select * from my_blocks()$$, 'permission denied', 'a visitor reads blocks');
reset role;
do $$ begin
  assert (select count(*) from notifications n join profiles p on p.id = n.user_id where p.username = 'bl_kid' and n.kind = 'community.comment' and n.body = 'Again') = 0, 'no notification about a blocked person';
  assert (select count(*) from notifications n join profiles p on p.id = n.user_id where p.username = 'bl_kid' and n.kind = 'community.comment' and n.body = 'Hello') = 1, 'but about the others';
end $$;
delete from auth.users where email like 'bl\_%@test.local';
delete from schools where id = 'b10c0000-0000-4000-8000-000000000001';
select 'Person block tests passed';
