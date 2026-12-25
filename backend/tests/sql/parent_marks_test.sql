-- Askolar 3.4: a linked parent is told when a child's assignment is marked, in their own language, unless they switched
-- family notifications off; nobody else is told, and the student is told as before.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['pm_kid', 'pm_mum', 'pm_dad', 'pm_quiet', 'pm_pending', 'pm_young', 'pm_teach']) n;
update profiles set role = 'parent' where username in ('pm_mum', 'pm_dad', 'pm_quiet', 'pm_pending', 'pm_young');
update profiles set role = 'teacher' where username = 'pm_teach';
update profiles set full_name = 'Hana Bekele' where username = 'pm_kid';
update profiles set lang = 'am' where username = 'pm_dad';
update profiles set age_band = '13to17' where username = 'pm_young';
insert into guardianships (guardian_id, student_id, relation, status)
select p.id, (select id from profiles where username = 'pm_kid'), 'parent', case p.username when 'pm_pending' then 'pending' else 'active' end
from profiles p where p.username in ('pm_mum', 'pm_dad', 'pm_quiet', 'pm_pending', 'pm_young');
insert into notification_prefs (user_id, grp, in_app, push) select id, 'family', false, false from profiles where username = 'pm_quiet';
insert into courses (title, published, created_by) select 'PM course', true, id from profiles where username = 'pm_teach';
insert into assignments (course_id, title, published) select id, 'PM essay', true from courses where title = 'PM course';
insert into submissions (assignment_id, user_id, answer) select a.id, (select id from profiles where username = 'pm_kid'), 'x' from assignments a where a.title = 'PM essay';
delete from notifications where user_id in (select id from profiles where username like 'pm\_%');

select pg_temp.login('pm_teach');   -- only staff can mark
update submissions set grade = 8 where assignment_id = (select id from assignments where title = 'PM essay');

do $$
declare n notifications; c int;
begin
  select * into n from notifications where user_id = (select id from profiles where username = 'pm_kid') and kind = 'assignment.marked';
  if n.title <> 'Your assignment was marked' or n.body <> 'PM essay' then raise exception 'TEST FAILED: the student got "%" / "%"', n.title, n.body; end if;
  select * into n from notifications where user_id = (select id from profiles where username = 'pm_mum');
  if n.kind <> 'family.mark' or n.title <> 'Hana: an assignment was marked' or n.body <> 'PM essay' or n.link <> '#my/family' then
    raise exception 'TEST FAILED: the parent got % "%" / "%" %', n.kind, n.title, n.body, n.link; end if;
  -- a surname never travels, only the first name
  if position('Bekele' in n.title || n.body) > 0 then raise exception 'SECURITY TEST FAILED: the child''s family name is in the notification'; end if;
  select count(*) into c from notifications where user_id in (select id from profiles where username in ('pm_quiet', 'pm_pending', 'pm_young'));
  if c <> 0 then raise exception 'SECURITY TEST FAILED: % notifications reached a parent who is switched off, unconfirmed or under age', c; end if;
  if (select count(*) from notifications where kind = 'family.mark' and user_id in (select id from profiles where username like 'pm\_%')) <> 2 then
    raise exception 'TEST FAILED: expected exactly the two linked parents'; end if;
  if public.notification_group('family.mark') <> 'family' then raise exception 'TEST FAILED: the Family switch does not cover it'; end if;
end $$;

-- the parent who reads Amharic sees it in Amharic
select pg_temp.login('pm_dad'); set role authenticated;
do $$ declare t text; begin
  select title into t from public.my_notifications(10);
  if t <> 'Hana፦ የክፍል ሥራ ተመርምሯል' then raise exception 'TEST FAILED: the Amharic title was "%"', t; end if;
end $$;
reset role;

-- marking with the same grade again tells nobody a second time
select pg_temp.login('pm_teach');
update submissions set grade = 8 where assignment_id = (select id from assignments where title = 'PM essay');
do $$ begin
  if (select count(*) from notifications where kind = 'family.mark' and user_id in (select id from profiles where username like 'pm\_%')) <> 2 then
    raise exception 'TEST FAILED: an unchanged grade sent the notice again'; end if;
end $$;
select pg_temp.login(null);

delete from courses where title = 'PM course';
delete from auth.users where email like 'pm\_%@test.local';
select 'parent marks tests passed';
