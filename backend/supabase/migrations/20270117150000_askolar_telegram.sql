-- Notices on Telegram, switched off until the owner turns it on (backend/supabase/functions/telegram/README.md).
-- A person links their own chat with a one-time code, and can unlink it. Messages follow their "On this phone" choices.
-- Safe to run again.
insert into public.app_settings (key, value) values ('telegram_enabled', 'false'::jsonb) on conflict (key) do nothing;
insert into public.app_settings (key, value) values ('telegram_bot', '""'::jsonb) on conflict (key) do nothing;   -- the bot's name, without @

create table if not exists public.telegram_links (
  user_id   uuid primary key references public.profiles on delete cascade,
  chat_id   bigint not null unique,
  linked_at timestamptz not null default now()
);
alter table public.telegram_links enable row level security;
drop policy if exists "telegram own link" on public.telegram_links;
create policy "telegram own link" on public.telegram_links for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.telegram_links from anon, authenticated;
grant select on public.telegram_links to authenticated;

create table if not exists public.telegram_codes (
  code       text primary key,
  user_id    uuid not null references public.profiles on delete cascade,
  expires_at timestamptz not null
);
create index if not exists telegram_codes_user on public.telegram_codes (user_id);
alter table public.telegram_codes enable row level security;   -- no policy: only the functions below and the service role
revoke all on public.telegram_codes from anon, authenticated;

create table if not exists public.telegram_outbox (
  id              bigint generated always as identity primary key,
  notification_id uuid not null references public.notifications on delete cascade,
  user_id         uuid not null,
  status          text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts        int not null default 0,
  error           text,
  created_at      timestamptz not null default now(),
  sent_at         timestamptz
);
create index if not exists telegram_outbox_pending on public.telegram_outbox (created_at) where status = 'pending';
create index if not exists telegram_outbox_notification on public.telegram_outbox (notification_id);
alter table public.telegram_outbox enable row level security;   -- no policy: only the service role
revoke all on public.telegram_outbox from anon, authenticated;

create or replace function public.enqueue_telegram() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce((select value = 'true'::jsonb from app_settings where key = 'telegram_enabled'), false) is not true then return new; end if;
  if not exists (select 1 from telegram_links where user_id = new.user_id) then return new; end if;
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not push) then return new; end if;
  insert into telegram_outbox (notification_id, user_id) values (new.id, new.user_id);
  return new;
end $$;
drop trigger if exists notifications_telegram on public.notifications;
create trigger notifications_telegram after insert on public.notifications for each row execute function public.enqueue_telegram();

-- What the settings screen shows: whether Telegram is on for the site, whether this person has linked a chat, and the bot's name
create or replace function public.telegram_status() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'on', coalesce((select value = 'true'::jsonb from app_settings where key = 'telegram_enabled'), false)
          and coalesce((select value #>> '{}' from app_settings where key = 'telegram_bot'), '') <> '',
    'linked', exists (select 1 from telegram_links where user_id = auth.uid()),
    'bot', coalesce((select value #>> '{}' from app_settings where key = 'telegram_bot'), ''))
$$;

-- A code to open the bot with (t.me/<bot>?start=<code>). One at a time, good for ten minutes.
create or replace function public.telegram_link_code() returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if not coalesce((telegram_status()->>'on')::boolean, false) then raise exception 'Telegram is not switched on yet'; end if;
  c := replace(gen_random_uuid()::text, '-', '');
  delete from telegram_codes where user_id = auth.uid() or expires_at < now();
  insert into telegram_codes (code, user_id, expires_at) values (c, auth.uid(), now() + interval '10 minutes');
  return c;
end $$;

create or replace function public.unlink_telegram() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  delete from telegram_links where user_id = auth.uid();
  delete from telegram_codes where user_id = auth.uid();
end $$;

-- For the bot only (service role): what happens when someone presses Start with a code, or sends /stop
create or replace function public.telegram_link_chat(p_code text, p_chat bigint) returns text
language plpgsql security definer set search_path = public as $$
declare u uuid; l text;
begin
  select user_id into u from telegram_codes where code = p_code and expires_at > now();
  if u is null then return null; end if;
  delete from telegram_codes where user_id = u;
  delete from telegram_links where chat_id = p_chat or user_id = u;
  insert into telegram_links (user_id, chat_id) values (u, p_chat);
  select coalesce(lang, 'en') into l from profiles where id = u;
  return l;   -- the person's language, for the reply
end $$;

create or replace function public.telegram_unlink_chat(p_chat bigint) returns boolean
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from telegram_links where chat_id = p_chat;
  get diagnostics n = row_count;
  return n > 0;
end $$;

revoke execute on function public.enqueue_telegram() from public, anon, authenticated;
revoke execute on function public.telegram_status(), public.telegram_link_code(), public.unlink_telegram() from public, anon;
grant execute on function public.telegram_status(), public.telegram_link_code(), public.unlink_telegram() to authenticated;
revoke execute on function public.telegram_link_chat(text, bigint), public.telegram_unlink_chat(bigint) from public, anon, authenticated;
grant execute on function public.telegram_link_chat(text, bigint), public.telegram_unlink_chat(bigint) to service_role;

notify pgrst, 'reload schema';
