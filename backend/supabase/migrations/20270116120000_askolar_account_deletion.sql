-- A person can ask for their account to be deleted, see that they asked, and take it back. The Askolar team sees the open requests,
-- removes the account by hand, and marks the request done. Nothing is deleted automatically: how long a school's records have to be kept
-- is not decided yet. Both app stores require that the asking can be done inside the app. Safe to run again.

create table if not exists public.deletion_requests (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid references public.profiles on delete set null,   -- empty once the account is gone: nothing personal stays behind
  note       text not null default '' check (length(note) <= 500),
  status     text not null default 'open' check (status in ('open', 'cancelled', 'done')),
  created_at timestamptz not null default now(),
  closed_at  timestamptz,
  closed_by  uuid references public.profiles on delete set null
);
create unique index if not exists deletion_requests_one_open on public.deletion_requests (user_id) where status = 'open';
create index if not exists deletion_requests_status on public.deletion_requests (status, created_at);
create index if not exists deletion_requests_user on public.deletion_requests (user_id);
create index if not exists deletion_requests_closed_by on public.deletion_requests (closed_by);
-- When the account goes, the note goes with it, also on a request that was still open
create or replace function public.deletion_request_forget() returns trigger language plpgsql set search_path = public as $$
begin
  if new.user_id is null then new.note := ''; end if;
  return new;
end $$;
drop trigger if exists deletion_requests_forget on public.deletion_requests;
create trigger deletion_requests_forget before update of user_id on public.deletion_requests for each row execute function public.deletion_request_forget();
alter table public.deletion_requests enable row level security;
drop policy if exists "deletion requests read" on public.deletion_requests;
create policy "deletion requests read" on public.deletion_requests for select using (user_id = (select auth.uid()) or (select public.is_platform_admin()));
-- no insert, update or delete policy: every change goes through the functions below
revoke all on public.deletion_requests from anon, authenticated;
grant select on public.deletion_requests to authenticated;

insert into public.notification_templates (template, lang, title, body) values
  ('deletion_asked', 'en', 'Account deletion asked', '{name} asked for their account to be deleted.'),
  ('deletion_asked', 'am', 'መለያ እንዲሰረዝ ተጠይቋል', '{name} መለያቸው እንዲሰረዝ ጠይቀዋል።'),
  ('deletion_asked', 'om', 'Herregni akka haqamu gaafatameera', '{name} herregni isaanii akka haqamu gaafataniiru.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- Ask. Asking again while a request is open changes nothing. The team is told at most once a day per person.
create or replace function public.request_account_deletion(p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); r deletion_requests; told boolean; admin record; who text;
begin
  if me is null or not exists (select 1 from profiles where id = me) then raise exception 'Log in first'; end if;
  if length(coalesce(p_note, '')) > 500 then raise exception 'Keep the note under 500 characters'; end if;
  select * into r from deletion_requests where user_id = me and status = 'open';
  if r.id is null then
    told := exists (select 1 from deletion_requests where user_id = me and created_at > now() - interval '1 day');
    insert into deletion_requests (user_id, note) values (me, coalesce(trim(p_note), ''))
      on conflict (user_id) where status = 'open' do nothing returning * into r;
    if r.id is null then select * into r from deletion_requests where user_id = me and status = 'open'; return to_jsonb(r) - 'closed_by'; end if;
    if not told then
      select coalesce(nullif(full_name, ''), username) into who from profiles where id = me;
      for admin in select p.id from profiles p where p.id <> me and (p.role = 'admin'
          or exists (select 1 from memberships m where m.user_id = p.id and m.role = 'platform_admin' and m.status = 'active')) loop
        perform notify_t(admin.id, 'account.deletion', 'deletion_asked', jsonb_build_object('name', who), '#admin');
      end loop;
    end if;
  end if;
  return to_jsonb(r) - 'closed_by';
end $$;

create or replace function public.cancel_account_deletion() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  update deletion_requests set status = 'cancelled', note = '', closed_at = now(), closed_by = auth.uid() where user_id = auth.uid() and status = 'open';
end $$;

-- The caller's own open request, or nothing.
create or replace function public.my_deletion_request() returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(r) - 'closed_by' from deletion_requests r where r.user_id = auth.uid() and r.status = 'open'
$$;

-- The Askolar team: the open requests with who asked.
create or replace function public.deletion_request_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Askolar team'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'created_at', r.created_at, 'note', r.note, 'user_id', r.user_id,
            'username', coalesce(p.username, ''), 'full_name', coalesce(p.full_name, ''), 'role', coalesce(p.role, ''),
            'school', coalesce(s.name, ''), 'child', p.id is not null and public.is_minor(p.id)) order by r.created_at), '[]'::jsonb)
          from deletion_requests r left join profiles p on p.id = r.user_id left join schools s on s.id = p.school_id
          where r.status = 'open');
end $$;

-- The Askolar team marks a request handled (after removing the account), or closes it as not going ahead.
create or replace function public.close_deletion_request(p_id uuid, p_done boolean default true) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Askolar team'; end if;
  update deletion_requests set status = case when p_done then 'done' else 'cancelled' end, note = '', closed_at = now(), closed_by = auth.uid()
    where id = p_id and status = 'open';
  if not found then raise exception 'That request is not open any more'; end if;
end $$;

revoke execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.my_deletion_request(),
  public.deletion_request_list(), public.close_deletion_request(uuid, boolean) from public, anon;
grant execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.my_deletion_request(),
  public.deletion_request_list(), public.close_deletion_request(uuid, boolean) to authenticated, service_role;
