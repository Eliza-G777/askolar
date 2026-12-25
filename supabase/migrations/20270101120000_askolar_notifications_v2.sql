-- Askolar 3.4 (Phase 1, part c): notifications that speak the reader's language, per-kind settings, device tokens for
-- push (switched OFF), the push outbox, and "send to my computer".
-- Safe to run again. Nothing here sends anything by itself: push needs the switch `push_enabled` in app_settings AND a sender
-- (the Edge Function in supabase/functions/send-push) AND your Firebase and Apple keys.

-- 1. Each person's language. Notifications are written once and shown in the reader's language when they are read.
alter table public.profiles add column if not exists lang text;
alter table public.profiles drop constraint if exists profiles_lang_check;
alter table public.profiles add constraint profiles_lang_check check (lang is null or lang in ('en', 'am', 'om'));

create or replace function public.set_my_language(p_lang text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_lang is null or p_lang not in ('en', 'am', 'om') then raise exception 'Choose English (en), Amharic (am) or Afaan Oromoo (om)'; end if;
  update profiles set lang = p_lang where id = auth.uid();
end $$;
revoke execute on function public.set_my_language(text) from public, anon;
grant execute on function public.set_my_language(text) to authenticated;

-- 2. Templates: a notification can carry a template name and values instead of fixed text.
create table if not exists public.notification_templates (
  template text not null check (template ~ '^[a-z_]{2,40}$'),
  lang     text not null check (lang in ('en', 'am', 'om')),
  title    text not null check (length(title) between 1 and 200),
  body     text not null default '' check (length(body) <= 1000),
  primary key (template, lang)
);
alter table public.notification_templates enable row level security;
drop policy if exists "templates read" on public.notification_templates;
create policy "templates read" on public.notification_templates for select using (true);   -- plain public text; nobody can change it from the app
revoke insert, update, delete on public.notification_templates from anon, authenticated;

alter table public.notifications add column if not exists template text;
alter table public.notifications add column if not exists params jsonb not null default '{}'::jsonb;
alter table public.notifications drop constraint if exists notifications_template_check;
alter table public.notifications add constraint notifications_template_check check (template is null or template ~ '^[a-z_]{2,40}$');
alter table public.notifications drop constraint if exists notifications_params_check;
alter table public.notifications add constraint notifications_params_check check (jsonb_typeof(params) = 'object' and length(params::text) <= 2000);

-- {name} in a template becomes the value of "name" in the notification's params.
create or replace function public.render_text(p_text text, p_params jsonb) returns text
language plpgsql immutable as $$
declare r record; t text := coalesce(p_text, '');
begin
  for r in select key, value from jsonb_each_text(coalesce(p_params, '{}'::jsonb)) loop
    t := replace(t, '{' || r.key || '}', coalesce(r.value, ''));
  end loop;
  return t;
end $$;

-- One text per notification, in the reader's language (their profile, else English, else the text stored when it was written).
create or replace function public.render_notification(p_id uuid) returns table (id uuid, user_id uuid, kind text, title text, body text, link text, read_at timestamptz, created_at timestamptz, lang text)
language sql stable security definer set search_path = public as $$
  select n.id, n.user_id, n.kind,
         case when n.template is null then n.title else coalesce(public.render_text(coalesce(tl.title, te.title), n.params), n.title) end,
         case when n.template is null then n.body  else coalesce(public.render_text(coalesce(tl.body,  te.body),  n.params), n.body)  end,
         n.link, n.read_at, n.created_at, coalesce(p.lang, 'en')
  from notifications n
  left join profiles p on p.id = n.user_id
  left join notification_templates tl on tl.template = n.template and tl.lang = coalesce(p.lang, 'en')
  left join notification_templates te on te.template = n.template and te.lang = 'en'
  where n.id = p_id
$$;
revoke execute on function public.render_notification(uuid) from public, anon, authenticated;   -- for the push sender (service role) only
grant execute on function public.render_notification(uuid) to service_role;

create or replace function public.my_notifications(p_limit int default 30) returns table (id uuid, kind text, title text, body text, link text, read_at timestamptz, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select n.id, n.kind,
         case when n.template is null then n.title else coalesce(public.render_text(coalesce(tl.title, te.title), n.params), n.title) end,
         case when n.template is null then n.body  else coalesce(public.render_text(coalesce(tl.body,  te.body),  n.params), n.body)  end,
         n.link, n.read_at, n.created_at
  from notifications n
  left join notification_templates tl on tl.template = n.template and tl.lang = coalesce((select lang from profiles where id = auth.uid()), 'en')
  left join notification_templates te on te.template = n.template and te.lang = 'en'
  where n.user_id = auth.uid()
  order by n.created_at desc
  limit least(greatest(coalesce(p_limit, 30), 1), 200)
$$;
revoke execute on function public.my_notifications(int) from public, anon;
grant execute on function public.my_notifications(int) to authenticated;

-- Writing a templated notification. The stored title and body are the English text, so an older app still shows something sensible.
create or replace function public.notify_t(p_user uuid, p_kind text, p_template text, p_params jsonb default '{}'::jsonb, p_link text default '') returns void
language plpgsql security definer set search_path = public as $$
declare tt text; tb text;
begin
  if p_user is null then return; end if;
  select title, body into tt, tb from notification_templates where template = p_template and lang = 'en';
  if tt is null then raise exception 'No English text for the notification template %', p_template; end if;
  insert into notifications (user_id, kind, title, body, link, template, params)
  values (p_user, p_kind, left(public.render_text(tt, p_params), 200), left(public.render_text(tb, p_params), 1000), coalesce(p_link, ''), p_template, coalesce(p_params, '{}'::jsonb));
  delete from notifications where user_id = p_user and read_at is not null and read_at < now() - interval '60 days';   -- same tidy-up as notify()
end $$;
revoke execute on function public.notify_t(uuid, text, text, jsonb, text) from public, anon, authenticated;
grant execute on function public.notify_t(uuid, text, text, jsonb, text) to service_role;

insert into public.notification_templates (template, lang, title, body) values
  ('assignment_marked', 'en', 'Your assignment was marked', '{title}'),
  ('assignment_marked', 'am', 'የክፍል ሥራዎ ተመርምሯል', '{title}'),
  ('assignment_marked', 'om', 'Hojiin kee sirraa''eera', '{title}'),
  ('handoff_computer',  'en', 'Open this on your computer', 'You sent this page from your phone. Tap to open it.'),
  ('handoff_computer',  'am', 'ይህን በኮምፒውተርዎ ይክፈቱ', 'ይህን ገጽ ከስልክዎ ልከውታል። ለመክፈት ይንኩ።'),
  ('handoff_computer',  'om', 'Kana kompiitara kee irratti bani', 'Fuulli kun bilbila keetii ergameera. Bananiif tuqi.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- The first real notification to use a template: a marked assignment (it used fixed English text before).
create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify_t(new.user_id, 'assignment.marked', 'assignment_marked', jsonb_build_object('title', coalesce(t, '')), '#assignment-' || new.assignment_id);
  end if;
  return new;
end $$;

-- 3. Settings per kind of notification. "system" ones (security, payments, approvals of your own account) cannot be turned off.
create or replace function public.notification_group(p_kind text) returns text
language sql immutable as $$
  select case
    when p_kind ~ '^tutor\.course\.guardian' then 'system'   -- a parent's approval for a child's course: never switched off
    when p_kind ~ '^(tutor|session)' then 'tutors'
    when p_kind ~ '^(competition|team|challenge|round)' then 'compete'
    when p_kind ~ '^(family|guardian|child)' then 'family'
    when p_kind ~ '^(assignment|class|classroom|community|course|lecture|exam|attendance|news|notice|school\.news|report|marks)' then 'school'
    else 'system'   -- account, school.ready, payment and the like
  end
$$;

create table if not exists public.notification_prefs (
  user_id uuid not null references public.profiles on delete cascade,
  grp     text not null check (grp in ('school', 'tutors', 'compete', 'family')),
  in_app  boolean not null default true,
  push    boolean not null default true,
  primary key (user_id, grp)
);
alter table public.notification_prefs enable row level security;
drop policy if exists "prefs own" on public.notification_prefs;
create policy "prefs own" on public.notification_prefs for all using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Every producer (a database trigger, notify(), notify_t()) inserts into notifications, so the setting is applied there, once.
create or replace function public.notifications_prefs_gate() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not in_app) then
    return null;   -- this person turned this kind off in the app
  end if;
  return new;
end $$;
drop trigger if exists notifications_gate on public.notifications;
create trigger notifications_gate before insert on public.notifications for each row execute function public.notifications_prefs_gate();

-- 4. Phones that may get push. A token belongs to whoever signed in on that phone last (a shared phone moves it to the new person).
create table if not exists public.device_tokens (
  id       uuid primary key default gen_random_uuid(),
  user_id  uuid not null references public.profiles on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  token    text not null check (length(token) between 20 and 4096),
  seen_at  timestamptz not null default now(),
  unique (token)
);
create index if not exists device_tokens_user on public.device_tokens (user_id);
alter table public.device_tokens enable row level security;
drop policy if exists "tokens own read" on public.device_tokens;
create policy "tokens own read" on public.device_tokens for select using (user_id = (select auth.uid()));
revoke insert, update, delete on public.device_tokens from anon, authenticated;

create or replace function public.register_device(p_platform text, p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  insert into device_tokens (user_id, platform, token) values (auth.uid(), p_platform, p_token)
  on conflict (token) do update set user_id = auth.uid(), platform = excluded.platform, seen_at = now();
end $$;
create or replace function public.unregister_device(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from device_tokens where token = p_token and user_id = auth.uid()
$$;
revoke execute on function public.register_device(text, text), public.unregister_device(text) from public, anon;
grant execute on function public.register_device(text, text), public.unregister_device(text) to authenticated;

-- 5. The outbox the push sender reads (service role only). A row is added only when the switch is on, the person has a phone
-- registered, and they have not turned push off for that kind.
insert into public.app_settings (key, value) values ('push_enabled', 'false'::jsonb) on conflict (key) do nothing;

create table if not exists public.push_outbox (
  id              bigint generated always as identity primary key,
  notification_id uuid not null references public.notifications on delete cascade,
  user_id         uuid not null,
  status          text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts        int not null default 0,
  error           text,
  created_at      timestamptz not null default now(),
  sent_at         timestamptz
);
create index if not exists push_outbox_pending on public.push_outbox (created_at) where status = 'pending';
create index if not exists push_outbox_notification on public.push_outbox (notification_id);
alter table public.push_outbox enable row level security;   -- no policy: only the service role can read or write it
revoke all on public.push_outbox from anon, authenticated;

create or replace function public.enqueue_push() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce((select value = 'true'::jsonb from app_settings where key = 'push_enabled'), false) is not true then return new; end if;
  if not exists (select 1 from device_tokens where user_id = new.user_id) then return new; end if;
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not push) then return new; end if;
  insert into push_outbox (notification_id, user_id) values (new.id, new.user_id);
  return new;
end $$;
drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications for each row execute function public.enqueue_push();

-- 6. "Open on a computer": a notification to yourself that opens the same page on the big screen.
create or replace function public.send_to_my_computer(p_link text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_link is null or p_link !~ '^#[A-Za-z0-9/_.-]{1,200}$' then raise exception 'That is not a page of Askolar'; end if;
  if (select count(*) from notifications where user_id = auth.uid() and kind = 'handoff.computer' and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'You have sent many pages in the last hour. Try again later';
  end if;
  perform public.notify_t(auth.uid(), 'handoff.computer', 'handoff_computer', jsonb_build_object('page', p_link), p_link);
end $$;
revoke execute on function public.send_to_my_computer(text) from public, anon;
grant execute on function public.send_to_my_computer(text) to authenticated;

notify pgrst, 'reload schema';
