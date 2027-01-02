-- Supademy 1.1: the weekly goal. Counted from saved work, a goal of your own, weeks in a row with one week off in four
-- forgiven, six fixed cheers from a parent or a class teacher, and nobody else reads or sends anything.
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
create or replace function pg_temp.id(p text) returns uuid language sql security definer as $$ select id from public.profiles where username = p $$;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', n), '{"brana":true}'
  from unnest(array['wg_kid', 'wg_mum', 'wg_teach', 'wg_other', 'wg_peer']) n;
update profiles set role = 'student' where username in ('wg_kid', 'wg_other', 'wg_peer');
update profiles set role = 'parent' where username = 'wg_mum';
update profiles set role = 'teacher' where username in ('wg_teach');
insert into guardianships (guardian_id, student_id, status) values (pg_temp.id('wg_mum'), pg_temp.id('wg_kid'), 'active');
insert into classes (id, name, code, owner_id, school_id) values ('9a1d0000-0000-4000-8000-0000000000a1', 'Goal class', 'WGOAL1', pg_temp.id('wg_teach'), default_school());
insert into class_members (class_id, user_id) values ('9a1d0000-0000-4000-8000-0000000000a1', pg_temp.id('wg_kid')) on conflict do nothing;

-- saved work: this week two labs on two days and one more lab later; the three weeks before on two days each; a week off;
-- then two more good weeks
do $$ declare m timestamptz := date_trunc('week', now() at time zone 'UTC') at time zone 'UTC'; k uuid := pg_temp.id('wg_kid'); w int;
begin
  insert into lab_progress (user_id, lab_id, seconds, completed, first_at, last_at) values
    (k, 'gw-a', 600, false, m, m + interval '1 day'), (k, 'gw-b', 900, true, m, m + interval '1 day 3 hours'), (k, 'gw-c', 300, false, m, m + interval '3 days'),
    (k, 'gw-short', 20, false, m, m + interval '4 days');
  foreach w in array array[1, 2, 3, 5, 6] loop
    insert into lab_progress (user_id, lab_id, seconds, completed, first_at, last_at) values
      (k, 'gw-p' || w || 'a', 300, true, m - w * interval '7 days', m - w * interval '7 days' + interval '1 day'),
      (k, 'gw-p' || w || 'b', 300, true, m - w * interval '7 days', m - w * interval '7 days' + interval '2 days');
  end loop;
end $$;

select pg_temp.login('wg_kid');
do $$ declare w jsonb; begin
  w := my_week();
  assert w->'goal' = 'null'::jsonb and (w->>'weeks_in_a_row')::int = 0, 'no goal yet';
  assert (w->'suggest'->>'unit') = 'days' and (w->'suggest'->>'target')::int between 2 and 7, 'a goal is suggested from the last four weeks';
  assert (w->>'labs')::int = 3, 'a lab counts when touched for a minute or finished; a few seconds do not';
  assert (w->>'minutes')::int = 30, 'minutes come from the labs of the week';
  assert jsonb_array_length(w->'days') = 7, 'seven days';
  assert (w->'days'->>1) = 'true' and (w->'days'->>3) = 'true' and (w->'days'->>4) = 'false', 'the days with saved work are marked';
  w := set_weekly_goal('days', 2);
  assert (w->>'done')::int = 2 and (w->>'weeks_in_a_row')::int = 6, 'two days this week; this week, three weeks, the week off forgiven, two more: 6 (' || (w->>'weeks_in_a_row') || ')';
  w := set_weekly_goal('labs', 3);
  assert (w->>'done')::int = 3 and (w->>'unit') = 'labs', 'labs counted';
  w := set_weekly_goal('minutes', 60);
  assert (w->>'done')::int = 30 and (w->>'weeks_in_a_row')::int = 0, 'minutes counted; earlier weeks held 10 minutes a day, so 20 of 60 never met it';
  w := set_weekly_goal('days', 6);
  assert (w->>'weeks_in_a_row')::int = 0, 'two empty weeks in a row break it';
  w := set_weekly_goal('', null);
  assert w->'goal' = 'null'::jsonb, 'the goal can be cleared';
end $$;
select pg_temp.says($$select set_weekly_goal('days', 9)$$, 'out of range', 'nine days is not a week');
select pg_temp.says($$select set_weekly_goal('lives', 3)$$, 'Choose', 'an unknown unit');
select pg_temp.says($$select send_cheer(pg_temp.id('wg_kid'), 1)$$, 'Not allowed', 'a child cannot cheer themself');
select pg_temp.says($$select my_week(pg_temp.id('wg_other'))$$, 'Not allowed', 'a child cannot read a classmate');
select set_weekly_goal('days', 2);

-- a parent and the class teacher
select pg_temp.login('wg_mum');
do $$ begin assert (my_week(pg_temp.id('wg_kid'))->>'done')::int = 2, 'a parent reads the child''s week'; end $$;
select send_cheer(pg_temp.id('wg_kid'), 3);
select pg_temp.says($$select send_cheer(pg_temp.id('wg_kid'), 7)$$, 'six cheers', 'only six fixed cheers');

select pg_temp.login('wg_teach');
select send_cheer(pg_temp.id('wg_kid'), 6);
select pg_temp.says($$select send_cheer(pg_temp.id('wg_other'), 1)$$, 'Not allowed', 'a teacher cannot cheer a student of somebody else');
select pg_temp.login('wg_other');
select pg_temp.says($$select my_week(pg_temp.id('wg_kid'))$$, 'Not allowed', 'a stranger cannot read a child''s week');
select pg_temp.says($$select send_cheer(pg_temp.id('wg_kid'), 2)$$, 'Not allowed', 'a stranger cannot cheer');
select pg_temp.login('wg_kid');
do $$ declare w jsonb; begin
  w := my_week();
  assert jsonb_array_length(w->'cheers') = 2, 'the child sees both cheers';
  assert w->'cheers'->0->>'from' in ('parent', 'teacher') and (w->'cheers'->0->>'number')::int in (3, 6), 'a cheer is a number and who sent it, nothing else';
end $$;
select pg_temp.login('wg_mum');
select send_cheer(pg_temp.id('wg_kid'), 1); select send_cheer(pg_temp.id('wg_kid'), 2);
select pg_temp.says($$select send_cheer(pg_temp.id('wg_kid'), 4)$$, 'enough', 'three cheers a day at most');
select pg_temp.login(null);
select pg_temp.says($$select my_week()$$, 'log in', 'a visitor has no week');

reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where email like 'wg\_%@test.local';
do $$ begin assert not exists (select 1 from weekly_goals w where not exists (select 1 from profiles p where p.id = w.user_id)) and not exists (select 1 from cheers c where not exists (select 1 from profiles p where p.id = c.child_id)), 'deleting the account takes the goal and cheers'; end $$;
delete from classes where id = '9a1d0000-0000-4000-8000-0000000000a1';
select 'Weekly goal tests passed';
