-- Supademy: favourite tutors -- a heart on a tutor's card and page, and favourites first in Find a tutor.
-- Safe to run again.

create table if not exists public.tutor_favourites (
  user_id   uuid not null references public.profiles on delete cascade,
  tutor_id  uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, tutor_id)
);
alter table public.tutor_favourites enable row level security;
drop policy if exists "tutor favourites own" on public.tutor_favourites;
create policy "tutor favourites own" on public.tutor_favourites for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
grant select, insert, delete on public.tutor_favourites to authenticated;

create index if not exists tutor_favourites_tutor on public.tutor_favourites (tutor_id);

-- the caller's own list of tutor ids, newest first
create or replace function public.my_favourite_tutors() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(tutor_id order by created_at desc), '{}'::uuid[])
  from tutor_favourites where user_id = auth.uid()
$$;
revoke execute on function public.my_favourite_tutors() from public, anon;
grant execute on function public.my_favourite_tutors() to authenticated;

create or replace function public.set_favourite_tutor(p_tutor uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if not exists (select 1 from tutor_profiles where user_id = p_tutor) then raise exception 'Tutor not found'; end if;
  if p_on then insert into tutor_favourites (user_id, tutor_id) values (auth.uid(), p_tutor) on conflict do nothing;
  else delete from tutor_favourites where user_id = auth.uid() and tutor_id = p_tutor; end if;
end $$;
revoke execute on function public.set_favourite_tutor(uuid, boolean) from public, anon;
grant execute on function public.set_favourite_tutor(uuid, boolean) to authenticated;
notify pgrst, 'reload schema';
