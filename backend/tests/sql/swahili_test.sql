-- Swahili: a person keeps it as their language, and their notifications come in it.
\set ON_ERROR_STOP on
reset role;
\i supabase/migrations/20270204120000_supademy_swahili.sql
\i supabase/migrations/20270204120000_supademy_swahili.sql
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
values ('sw_a@test.local', '{"username":"sw_a","full_name":"Person A"}', '{"brana":true}');
select null from set_config('request.jwt.claims', json_build_object('sub', (select id from public.profiles where username = 'sw_a'), 'role', 'authenticated')::text, false);
set role authenticated;
select public.set_my_language('sw');
do $$ begin
  if (select lang from public.profiles where username = 'sw_a') <> 'sw' then raise exception 'TEST FAILED: Swahili was not saved'; end if;
  begin perform public.set_my_language('xx'); raise exception 'a made-up language was saved'; exception when others then
    if sqlerrm not like 'Choose%' then raise exception 'TEST FAILED: %', sqlerrm; end if; end;
end $$;
reset role; select null from set_config('request.jwt.claims', '', false); set role anon;
do $$ begin
  begin perform public.set_my_language('sw'); raise exception 'SECURITY TEST FAILED: a visitor set a language'; exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ declare missing text; begin
  select string_agg(template, ', ') into missing from public.notification_templates e where lang = 'en' and not exists (select 1 from public.notification_templates s where s.template = e.template and s.lang = 'sw');
  if missing is not null then raise exception 'TEST FAILED: no Swahili for %', missing; end if;
  -- each text has the same holes as the English one
  select string_agg(e.template, ', ') into missing from public.notification_templates e join public.notification_templates s on s.template = e.template and s.lang = 'sw'
   where e.lang = 'en' and (select array_agg(distinct m[1] order by m[1]) from regexp_matches(e.title || ' ' || coalesce(e.body, ''), '\{(\w+)\}', 'g') m)
     is distinct from (select array_agg(distinct m[1] order by m[1]) from regexp_matches(s.title || ' ' || coalesce(s.body, ''), '\{(\w+)\}', 'g') m);
  if missing is not null then raise exception 'TEST FAILED: different holes in %', missing; end if;
end $$;
select 'swahili ok' as result;
