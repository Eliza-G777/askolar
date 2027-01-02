-- Supademy 1.1: Today. At most four steps, a clear end, new every day, works for anybody, nobody marks for somebody else.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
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
select n || '@test.local', jsonb_build_object('username', n, 'full_name', n), '{"brana":true}' from unnest(array['td_solo', 'td_busy']) n;
update profiles set role = 'student' where username in ('td_solo', 'td_busy');
insert into subjects (id, name, color, description, position, published) values ('today-test', 'Today test', '#336699', 'x', 997, true) on conflict (id) do update set published = true;
insert into labs (id, subject_id, kind, title, level, blurb, position, published) select 'td-lab-' || g, 'today-test', 'builtin', 'Today lab ' || g, 'Grade 9', 'x', g, true from generate_series(1, 3) g on conflict (id) do nothing;

select pg_temp.login('td_solo');
do $$ declare t jsonb; begin
  t := my_today();
  assert jsonb_array_length(t->'steps') <= 4 and jsonb_array_length(t->'steps') >= 2, 'at most four steps, and some for somebody with no school: ' || t::text;
  assert (t->>'finished')::boolean = false and (t->>'minutes')::int between 1 and 30, 'not finished, about twenty minutes at most: ' || t->>'minutes';
  assert exists (select 1 from jsonb_array_elements(t->'steps') s where s->>'kind' = 'practice') and exists (select 1 from jsonb_array_elements(t->'steps') s where s->>'kind' = 'puzzle'), 'practice and a puzzle';
  assert not exists (select 1 from jsonb_array_elements(t->'steps') s where s->>'title' is null or s->>'link' is null or s->>'minutes' is null or s->>'done' is null), 'every step has a title, minutes, a link and done';
end $$;
select pg_temp.says($$select mark_today('lab')$$, 'Choose', 'an unknown kind');
select mark_today('practice'); select mark_today('practice'); select mark_today('puzzle');
do $$ declare t jsonb; begin
  t := my_today();
  assert (select bool_and((s->>'done')::boolean) from jsonb_array_elements(t->'steps') s where s->>'kind' in ('practice', 'puzzle')), 'practice and puzzle are done after they are marked';
end $$;
-- a lab worked on today is done, and with the rest done the day is finished
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from lab_progress where user_id = pg_temp.id('td_solo');
insert into lab_progress (user_id, lab_id, seconds, completed, last_at) values (pg_temp.id('td_solo'), 'td-lab-1', 300, false, now());
select pg_temp.login('td_solo');
do $$ declare t jsonb; begin
  t := my_today();
  assert exists (select 1 from jsonb_array_elements(t->'steps') s where s->>'kind' = 'lab' and (s->>'done')::boolean), 'a lab worked on today is done';
  assert (t->>'finished')::boolean and (t->>'minutes')::int = 0, 'the end: done for today: ' || t::text;
end $$;
-- somebody else starts with an empty day, and yesterday's marks do not carry over
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into today_done (user_id, day, kind) values (pg_temp.id('td_busy'), (now() at time zone 'UTC')::date - 1, 'practice');
select pg_temp.login('td_busy');
do $$ declare t jsonb; begin
  t := my_today();
  assert not exists (select 1 from jsonb_array_elements(t->'steps') s where s->>'kind' = 'practice' and (s->>'done')::boolean), 'a mark of yesterday does not count today';
end $$;
select pg_temp.login(null);
select pg_temp.says($$select my_today()$$, 'log in', 'a visitor');
select pg_temp.says($$select mark_today('practice')$$, 'log in', 'a visitor marking');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where email like 'td\_%@test.local';
do $$ begin assert not exists (select 1 from today_done t where not exists (select 1 from profiles p where p.id = t.user_id)), 'accounts take their marks along'; end $$;
set session_replication_role = replica; delete from labs where subject_id = 'today-test'; delete from subjects where id = 'today-test'; set session_replication_role = origin;
select 'Today tests passed';
