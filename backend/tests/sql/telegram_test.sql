-- Telegram notices: off until switched on, a person links and unlinks only their own chat, and only the bot reads codes and the queue.
-- Everything is rolled back.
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
create or replace function pg_temp.queued(u text) returns bigint language sql security definer as $$
  select count(*) from public.telegram_outbox o join public.profiles p on p.id = o.user_id where p.username = u
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tg_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['tg_one', 'tg_two']) n;

set role anon;
select pg_temp.login(null);
select pg_temp.refused($q$select telegram_link_code()$q$, 'a visitor gets no code');
select pg_temp.refused($q$select telegram_status()$q$, 'a visitor reads no status');

set role authenticated;
select pg_temp.login('tg_one');
select pg_temp.yes((telegram_status()->>'on')::boolean = false and (telegram_status()->>'linked')::boolean = false, 'off and not linked to begin with');
select pg_temp.refused($q$select telegram_link_code()$q$, 'no code while it is off');

reset role;
update app_settings set value = 'true'::jsonb where key = 'telegram_enabled';
update app_settings set value = '"askolar_test_bot"'::jsonb where key = 'telegram_bot';

set role authenticated;
select pg_temp.login('tg_one');
select pg_temp.yes((telegram_status()->>'on')::boolean, 'on once the switch and the bot name are set');
create temp table tg_code as select telegram_link_code() as code;
select pg_temp.yes(length((select code from tg_code)) = 32, 'a long random code');
select pg_temp.refused($q$select * from telegram_codes$q$, 'nobody reads the codes');
select pg_temp.refused($q$select * from telegram_outbox$q$, 'nobody reads the queue');
select pg_temp.refused($q$insert into telegram_links (user_id, chat_id) values (auth.uid(), 5)$q$, 'nobody writes a link directly');
select pg_temp.refused($q$select telegram_link_chat((select code from tg_code), 5)$q$, 'a person cannot call the bot''s function');

reset role;
grant select on tg_code to service_role;
set role service_role;
select pg_temp.yes(telegram_link_chat('not-a-code', 111) is null, 'a wrong code links nothing');
select pg_temp.yes(telegram_link_chat((select code from tg_code), 111) = 'en', 'the right code links the chat and says the language');
select pg_temp.yes(telegram_link_chat((select code from tg_code), 222) is null, 'a code works once');

set role authenticated;
select pg_temp.login('tg_one');
select pg_temp.yes((telegram_status()->>'linked')::boolean and (select chat_id from telegram_links) = 111, 'the person sees their own link');
select pg_temp.login('tg_two');
select pg_temp.yes((telegram_status()->>'linked')::boolean = false and (select count(*) from telegram_links) = 0, 'nobody sees another''s link');

reset role;
select public.notify_t(pg_temp.uid('tg_one'), 'assignment.marked', 'assignment_marked', '{"title":"Algebra"}', '#assignment-1');
select public.notify_t(pg_temp.uid('tg_two'), 'assignment.marked', 'assignment_marked', '{"title":"Algebra"}', '#assignment-1');
select pg_temp.yes(pg_temp.queued('tg_one') = 1 and pg_temp.queued('tg_two') = 0, 'only a linked person''s notice is queued');
insert into notification_prefs (user_id, grp, in_app, push) values (pg_temp.uid('tg_one'), public.notification_group('assignment.marked'), true, false)
  on conflict (user_id, grp) do update set push = false;
select public.notify_t(pg_temp.uid('tg_one'), 'assignment.marked', 'assignment_marked', '{"title":"Fractions"}', '');
select pg_temp.yes(pg_temp.queued('tg_one') = 1, 'turning a kind off on the phone turns it off here too');

set role authenticated;
select pg_temp.login('tg_one');
select unlink_telegram();
select pg_temp.yes((telegram_status()->>'linked')::boolean = false, 'unlinked');

reset role;
set role service_role;
select pg_temp.yes(telegram_unlink_chat(111) = false, 'nothing left to unlink');
reset role;
rollback;
select 'telegram tests passed';
