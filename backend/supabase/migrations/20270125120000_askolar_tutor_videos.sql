-- Askolar 3.4: a tutor's YouTube on their own page: the address of the channel, and up to six videos.
-- Needs 20261203130000_askolar_tutors.sql first. Safe to run again. Who may read and change a tutor profile stays as it is:
-- everyone reads a listed tutor's profile, and only the tutor and the Askolar team change it. Only YouTube's own ids and addresses fit.
create or replace function public.video_list_ok(v jsonb) returns boolean
language sql immutable set search_path = public as $$
  select case when jsonb_typeof(v) is distinct from 'array' then false when jsonb_array_length(v) > 6 then false
    else not exists (select 1 from jsonb_array_elements(v) x
      where jsonb_typeof(x) is distinct from 'object' or coalesce(x->>'id', '') !~ '^[A-Za-z0-9_-]{11}$'
         or length(coalesce(x->>'title', '')) > 160 or (x - 'id' - 'title') <> '{}'::jsonb) end
$$;
alter table public.tutor_profiles add column if not exists channel_url text not null default '';
alter table public.tutor_profiles add column if not exists videos jsonb not null default '[]'::jsonb;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_channel') then
    alter table public.tutor_profiles add constraint tutor_profiles_channel check (channel_url = ''
      or (length(channel_url) <= 160 and channel_url ~ '^https://www\.youtube\.com/(@[A-Za-z0-9._-]{3,60}|(channel|c|user)/[A-Za-z0-9._-]{2,80})$'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_videos') then
    alter table public.tutor_profiles add constraint tutor_profiles_videos check (public.video_list_ok(videos));
  end if;
end $$;
notify pgrst, 'reload schema';
