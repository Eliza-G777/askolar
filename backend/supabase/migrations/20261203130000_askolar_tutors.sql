-- =====================================================================
-- Askolar Tutors: tutors offer lessons, families find them and ask for a session. Safe to run again.
--
--  • A tutor (profiles.role = 'tutor') writes a profile and accepts the tutor agreement, then sends it for
--    checking. The Askolar team checks the tutor's Fayda ID in person and one reference, and only then lists
--    the profile. Askolar never stores ID numbers: only that the check was done, when and by whom.
--  • Students may ask for online sessions; in-person sessions must be asked for by a parent account.
--    A request names an area (town, sub-city), never a home address.
--  • Tutor and family write to each other only after the tutor accepts. The Askolar team can read these
--    messages to keep children safe, and both sides are told so.
--  • No payments: a tutor may write their price as information only.
-- =====================================================================

create or replace function public.is_tutor() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'tutor' from profiles where id = auth.uid()), false)
$$;
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid()
$$;

-- ---------- Tutor profiles ----------
create table if not exists public.tutor_profiles (
  user_id            uuid primary key references public.profiles on delete cascade,
  headline           text not null default '' check (length(headline) <= 120),
  bio                text not null default '' check (length(bio) <= 4000),
  photo              text not null default '' check (length(photo) <= 300000 and (photo = '' or photo ~ '^https://' or photo ~ '^data:image/(png|jpeg|webp);base64,')),
  subjects           text[] not null default '{}' check (cardinality(subjects) <= 12),
  grades             text[] not null default '{}' check (cardinality(grades) <= 16),
  languages          text[] not null default '{}' check (cardinality(languages) <= 8),
  online             boolean not null default true,
  in_person          boolean not null default false,
  areas              text not null default '' check (length(areas) <= 200),        -- towns or sub-cities, never a home address
  rate_note          text not null default '' check (length(rate_note) <= 80),     -- information only: Askolar takes no payments
  availability       jsonb not null default '{}'::jsonb,                            -- {"mon": ["morning","evening"], ...}
  color              text not null default '#059669' check (color ~ '^#[0-9a-fA-F]{6}$'),
  listed             boolean not null default true,                                  -- the tutor can hide their profile
  status             text not null default 'draft' check (status in ('draft','submitted','approved','rejected','suspended')),
  agreed_at          timestamptz,
  agreement_version  int,
  id_checked         boolean not null default false,
  reference_checked  boolean not null default false,
  review_note        text not null default '' check (length(review_note) <= 1000),  -- from the Askolar team to the tutor
  reviewed_by        uuid references public.profiles on delete set null,
  reviewed_at        timestamptz,
  submitted_at       timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index if not exists tutor_profiles_listed on public.tutor_profiles (status, listed);
drop trigger if exists tutor_profiles_touch on public.tutor_profiles;
create trigger tutor_profiles_touch before update on public.tutor_profiles for each row execute function public.touch_updated_at();
alter table public.tutor_profiles enable row level security;
drop policy if exists "tutor profiles read" on public.tutor_profiles;
create policy "tutor profiles read" on public.tutor_profiles for select
  using ((status = 'approved' and listed) or user_id = auth.uid() or public.is_platform_admin());
drop policy if exists "tutor profiles own" on public.tutor_profiles;
create policy "tutor profiles own" on public.tutor_profiles for insert with check (user_id = auth.uid() and public.is_tutor());
drop policy if exists "tutor profiles edit" on public.tutor_profiles;
create policy "tutor profiles edit" on public.tutor_profiles for update
  using ((user_id = auth.uid() and public.is_tutor()) or public.is_platform_admin())
  with check ((user_id = auth.uid() and public.is_tutor()) or public.is_platform_admin());
grant select on public.tutor_profiles to anon, authenticated;
grant insert, update on public.tutor_profiles to authenticated;
grant all on public.tutor_profiles to service_role;

-- What a tutor may change themself, and what only the Askolar team decides
create or replace function public.guard_tutor_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if not public.is_platform_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
      new.status := 'draft'; new.id_checked := false; new.reference_checked := false; new.review_note := '';
      new.reviewed_by := null; new.reviewed_at := null; new.agreed_at := null; new.agreement_version := null; new.submitted_at := null;
    end if;
    return new;
  end if;
  if public.is_platform_admin() or coalesce(auth.jwt()->>'role', '') = 'service_role' or coalesce(current_setting('askolar.tutor_ok', true), '') = '1' then
    if new.status = 'approved' and old.status is distinct from 'approved' and not (new.id_checked and new.reference_checked) then
      raise exception 'Check the tutor''s ID and a reference before approving';
    end if;
    if new.status is distinct from old.status or new.review_note is distinct from old.review_note then
      new.reviewed_by := auth.uid(); new.reviewed_at := now();
    end if;
    return new;
  end if;
  -- the tutor: never the checks or the decision; may only withdraw a profile that is waiting
  new.id_checked := old.id_checked; new.reference_checked := old.reference_checked; new.review_note := old.review_note;
  new.reviewed_by := old.reviewed_by; new.reviewed_at := old.reviewed_at; new.agreed_at := old.agreed_at;
  new.agreement_version := old.agreement_version; new.submitted_at := old.submitted_at; new.user_id := old.user_id;
  if new.status is distinct from old.status and not (old.status = 'submitted' and new.status = 'draft') then
    raise exception 'Send your profile for checking with the "Send for checking" button';
  end if;
  return new;
end $$;
drop trigger if exists tutor_profiles_guard on public.tutor_profiles;
create trigger tutor_profiles_guard before insert or update on public.tutor_profiles for each row execute function public.guard_tutor_profile();

create or replace function public.tutor_profile_changed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected','suspended') then
    perform notify(new.user_id, 'tutor.' || new.status,
      case new.status when 'approved' then 'Your tutor profile is listed' when 'rejected' then 'Your tutor profile needs changes' else 'Your tutor profile is paused' end,
      coalesce(nullif(new.review_note, ''), case new.status when 'approved' then 'Families can now find you and ask for sessions.' else 'Open My tutoring to see what the Askolar team wrote.' end), '#my/tutors');
    perform audit('tutor.' || new.status, 'tutor', new.user_id::text, jsonb_build_object('username', (select username from profiles where id = new.user_id)), null);
  end if;
  return new;
end $$;
drop trigger if exists tutor_profiles_changed on public.tutor_profiles;
create trigger tutor_profiles_changed after update on public.tutor_profiles for each row execute function public.tutor_profile_changed();

-- The agreement texts (the platform admin edits them in Admin → Tutors). The first time only, Tutors also
-- leaves "coming soon" (if the admin had not changed that switch).
do $$
begin
  if not exists (select 1 from public.app_settings where key = 'tutors') then
    update public.app_settings set value = jsonb_set(value, '{tutors}', '"on"') where key = 'products' and value->>'tutors' = 'preview';
    insert into public.app_settings (key, value) values ('tutors', jsonb_build_object('version', 1, 'starter', true,
      'tutor_agreement', E'1. I am the person in this profile, and I show my Fayda ID to the Askolar team.\n2. I meet a child in person only when a parent has asked for the session, and a parent or another adult is at home or we meet in a public place.\n3. I never ask a student for their home address, photos or private phone number. Parents arrange in-person details.\n4. My messages are about learning. I am polite, patient and on time.\n5. I tell the Askolar team at once about anything that worries me.\n6. I understand that the Askolar team can read messages to keep children safe, and can pause my profile.',
      'family_rules', E'1. Students can ask for online sessions. In-person sessions are asked for by a parent.\n2. Write only your area (town or sub-city) here, never your home address. Agree on in-person details with the tutor by phone.\n3. For a session with a child, a parent or another adult is at home, or you meet in a public place.\n4. Tell the Askolar team at once about anything that worries you (use Report).\n5. The Askolar team can read messages to keep children safe.'));
  end if;
end $$;
insert into public.app_settings (key, value) values ('tutor_signup', '{"enabled": true}'), ('parent_signup', '{"enabled": true}') on conflict (key) do nothing;

create or replace function public.accept_tutor_agreement() returns timestamptz
language plpgsql security definer set search_path = public as $$
declare v int := coalesce((select (value->>'version')::int from app_settings where key = 'tutors'), 1);
begin
  if not is_tutor() then raise exception 'Only tutors accept the tutor agreement'; end if;
  insert into tutor_profiles (user_id) values (auth.uid()) on conflict do nothing;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set agreed_at = now(), agreement_version = v where user_id = auth.uid();
  return now();
end $$;
create or replace function public.submit_tutor_profile() returns void
language plpgsql security definer set search_path = public as $$
declare t tutor_profiles;
begin
  if not is_tutor() then raise exception 'Only tutors can do this'; end if;
  select * into t from tutor_profiles where user_id = auth.uid();
  if t.user_id is null then raise exception 'Write your profile first'; end if;
  if t.status not in ('draft','rejected') then raise exception 'Your profile is already sent'; end if;
  if t.agreed_at is null then raise exception 'Accept the tutor agreement first'; end if;
  if length(trim(t.headline)) < 5 or cardinality(t.subjects) = 0 or length(trim(t.bio)) < 40 or not (t.online or t.in_person) then
    raise exception 'Add a headline, at least one subject, how you teach, and a few sentences about yourself (40 letters or more)';
  end if;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set status = 'submitted', submitted_at = now() where user_id = auth.uid();
  perform notify(p.id, 'tutor.submitted', 'A tutor profile is waiting for checking', (select full_name from profiles where id = auth.uid()), '#my/admin/tutors')
    from profiles p where p.role = 'admin';
end $$;

-- ---------- Session requests ----------
create table if not exists public.tutor_requests (
  id             uuid primary key default gen_random_uuid(),
  tutor_id       uuid not null references public.profiles on delete cascade,
  requester_id   uuid not null references public.profiles on delete cascade,
  learner_name   text not null default '' check (length(learner_name) <= 40),   -- first name only
  learner_grade  text not null default '' check (length(learner_grade) <= 20),
  subject        text not null check (length(trim(subject)) between 2 and 60),
  mode           text not null check (mode in ('online','in_person')),
  area           text not null default '' check (length(area) <= 120),
  times          text not null default '' check (length(times) <= 300),
  message        text not null default '' check (length(message) <= 1000),
  status         text not null default 'requested' check (status in ('requested','accepted','declined','cancelled','completed')),
  tutor_note     text not null default '' check (length(tutor_note) <= 500),
  agreed_at      timestamptz not null,
  responded_at   timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (tutor_id <> requester_id)
);
create index if not exists tutor_requests_tutor on public.tutor_requests (tutor_id, status, created_at desc);
create index if not exists tutor_requests_requester on public.tutor_requests (requester_id, created_at desc);
drop trigger if exists tutor_requests_touch on public.tutor_requests;
create trigger tutor_requests_touch before update on public.tutor_requests for each row execute function public.touch_updated_at();
alter table public.tutor_requests enable row level security;
drop policy if exists "tutor requests read" on public.tutor_requests;
create policy "tutor requests read" on public.tutor_requests for select
  using (tutor_id = auth.uid() or requester_id = auth.uid() or public.is_platform_admin());
revoke insert, update, delete on public.tutor_requests from anon, authenticated;   -- only through request_tutor and set_tutor_request
grant select on public.tutor_requests to authenticated;
grant all on public.tutor_requests to service_role;

create or replace function public.request_tutor(p_tutor uuid, p_subject text, p_mode text, p_area text default '', p_times text default '',
  p_message text default '', p_learner_name text default '', p_learner_grade text default '', p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; t tutor_profiles; rid uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student','parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  select * into t from tutor_profiles where user_id = p_tutor and status = 'approved' and listed;
  if t.user_id is null or (select role from profiles where id = p_tutor) <> 'tutor' then raise exception 'This tutor is not available'; end if;
  if p_mode not in ('online','in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if (p_mode = 'online' and not t.online) or (p_mode = 'in_person' and not t.in_person) then raise exception 'This tutor does not teach that way'; end if;
  if exists (select 1 from tutor_requests where tutor_id = p_tutor and requester_id = me.id and status in ('requested','accepted')) then
    raise exception 'You already have an open request with this tutor';
  end if;
  if (select count(*) from tutor_requests where requester_id = me.id and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, agreed_at)
  values (p_tutor, me.id, left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), left(trim(p_subject), 60), p_mode,
          case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
          left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), now())
  returning id into rid;
  perform notify(p_tutor, 'tutor.request', 'New session request: ' || left(trim(p_subject), 60), display_name(me.id) || case when p_mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
  return rid;
end $$;

-- The tutor accepts, declines or completes; the family cancels
create or replace function public.set_tutor_request(p_id uuid, p_status text, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; other uuid; ok boolean := false;
begin
  select * into r from tutor_requests where id = p_id;
  if r.id is null or auth.uid() not in (r.tutor_id, r.requester_id) then raise exception 'Request not found'; end if;
  if auth.uid() = r.tutor_id then
    ok := (r.status = 'requested' and p_status in ('accepted','declined')) or (r.status = 'accepted' and p_status in ('completed','cancelled'));
    other := r.requester_id;
  else
    ok := r.status in ('requested','accepted') and p_status = 'cancelled';
    other := r.tutor_id;
  end if;
  if not ok then raise exception 'That change is not possible now'; end if;
  update tutor_requests set status = p_status, responded_at = coalesce(responded_at, now()),
    tutor_note = case when auth.uid() = r.tutor_id and p_note is not null and p_note <> '' then left(trim(p_note), 500) else tutor_note end
  where id = p_id;
  perform notify(other, 'tutor.request.' || p_status,
    case p_status when 'accepted' then 'Your tutor request was accepted' when 'declined' then 'Your tutor request was declined'
      when 'completed' then 'Sessions marked as finished: you can write a review' else 'A tutor request was cancelled' end,
    r.subject, case when other = r.tutor_id then '#my/tutors/requests' else '#my/tutors/mine' end);
end $$;

-- ---------- Messages between a tutor and a family (after the tutor accepts) ----------
create table if not exists public.tutor_messages (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.tutor_requests on delete cascade,
  sender_id   uuid references public.profiles on delete set null default auth.uid(),
  body        text not null check (length(trim(body)) between 1 and 2000),
  created_at  timestamptz not null default now()
);
create index if not exists tutor_messages_request on public.tutor_messages (request_id, created_at);
alter table public.tutor_messages enable row level security;
create or replace function public.in_tutor_request(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests where id = p_request and auth.uid() in (tutor_id, requester_id))
$$;
drop policy if exists "tutor messages read" on public.tutor_messages;
create policy "tutor messages read" on public.tutor_messages for select using (public.in_tutor_request(request_id) or public.is_platform_admin());
drop policy if exists "tutor messages send" on public.tutor_messages;
create policy "tutor messages send" on public.tutor_messages for insert
  with check (sender_id = auth.uid() and exists (select 1 from tutor_requests r where r.id = request_id and auth.uid() in (r.tutor_id, r.requester_id) and r.status in ('accepted','completed')));
grant select, insert on public.tutor_messages to authenticated;
grant all on public.tutor_messages to service_role;
create or replace function public.tutor_message_sent() returns trigger
language plpgsql security definer set search_path = public as $$
declare r tutor_requests;
begin
  if (select count(*) from tutor_messages where sender_id = new.sender_id and created_at > now() - interval '10 minutes') > 30 then
    raise exception 'You are sending messages very fast. Please wait a few minutes.';
  end if;
  select * into r from tutor_requests where id = new.request_id;
  perform notify(case when new.sender_id = r.tutor_id then r.requester_id else r.tutor_id end, 'tutor.message', 'New message: ' || r.subject,
    left(new.body, 140), case when new.sender_id = r.tutor_id then '#my/tutors/mine' else '#my/tutors/requests' end);
  return new;
end $$;
drop trigger if exists tutor_messages_sent on public.tutor_messages;
create trigger tutor_messages_sent before insert on public.tutor_messages for each row execute function public.tutor_message_sent();

-- ---------- Reviews (after the sessions are finished) ----------
create table if not exists public.tutor_reviews (
  request_id  uuid primary key references public.tutor_requests on delete cascade,
  tutor_id    uuid not null references public.profiles on delete cascade,
  author_id   uuid not null references public.profiles on delete cascade default auth.uid(),
  stars       int not null check (stars between 1 and 5),
  comment     text not null default '' check (length(comment) <= 1000),
  created_at  timestamptz not null default now()
);
create index if not exists tutor_reviews_tutor on public.tutor_reviews (tutor_id, created_at desc);
alter table public.tutor_reviews enable row level security;
drop policy if exists "tutor reviews read" on public.tutor_reviews;
create policy "tutor reviews read" on public.tutor_reviews for select using (author_id = auth.uid() or tutor_id = auth.uid() or public.is_platform_admin());
drop policy if exists "tutor reviews write" on public.tutor_reviews;
create policy "tutor reviews write" on public.tutor_reviews for insert
  with check (author_id = auth.uid() and exists (select 1 from tutor_requests r where r.id = request_id and r.requester_id = auth.uid() and r.tutor_id = tutor_reviews.tutor_id and r.status = 'completed'));
drop policy if exists "tutor reviews remove" on public.tutor_reviews;
create policy "tutor reviews remove" on public.tutor_reviews for delete using (author_id = auth.uid() or public.is_platform_admin());
grant select, insert, delete on public.tutor_reviews to authenticated;
grant all on public.tutor_reviews to service_role;

-- ---------- Public reading: listed tutors, their numbers and their reviews (children's names shortened) ----------
create or replace function public.tutor_card(t tutor_profiles) returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(t) - 'id_checked' - 'reference_checked' - 'review_note' - 'reviewed_by' - 'reviewed_at' - 'agreed_at' - 'agreement_version' - 'submitted_at'
    || jsonb_build_object('full_name', p.full_name, 'username', p.username, 'verified', t.id_checked and t.reference_checked,
       'stars', (select round(avg(stars)::numeric, 1) from tutor_reviews where tutor_id = t.user_id), 'reviews', (select count(*) from tutor_reviews where tutor_id = t.user_id),
       'sessions', (select count(*) from tutor_requests where tutor_id = t.user_id and status in ('accepted','completed')))
  from profiles p where p.id = t.user_id
$$;
create or replace function public.tutor_directory() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(tutor_card(t) order by t.reviewed_at desc nulls last), '[]'::jsonb)
  from tutor_profiles t join profiles p on p.id = t.user_id where t.status = 'approved' and t.listed and p.role = 'tutor'
$$;
create or replace function public.tutor_page(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select tutor_card(t) || jsonb_build_object('review_list', coalesce((select jsonb_agg(jsonb_build_object('stars', r.stars, 'comment', r.comment, 'created_at', r.created_at, 'author', display_name(r.author_id)) order by r.created_at desc)
    from tutor_reviews r where r.tutor_id = t.user_id), '[]'::jsonb))
  from tutor_profiles t join profiles p on p.id = t.user_id
  where p.username = lower(trim(p_username)) and p.role = 'tutor'
    and ((t.status = 'approved' and t.listed) or t.user_id = auth.uid() or is_platform_admin())
$$;
-- Names in requests and messages: a tutor sees the family's display name (a child's name shortened)
create or replace function public.tutor_request_people(p_ids uuid[]) returns table (id uuid, name text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.role from profiles p
  where p.id = any(p_ids) and (p.id = auth.uid() or is_platform_admin() or exists (
    select 1 from tutor_requests r where auth.uid() in (r.tutor_id, r.requester_id) and p.id in (r.tutor_id, r.requester_id)))
$$;

-- Reports can point at tutor profiles and messages
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','tutor_profile','tutor_message','tutor_request','other'));

-- ---------- Permissions ----------
grant execute on function public.is_tutor(), public.my_role(), public.in_tutor_request(uuid), public.tutor_directory(), public.tutor_page(text) to anon, authenticated, service_role;
grant execute on function public.accept_tutor_agreement(), public.submit_tutor_profile(), public.request_tutor(uuid, text, text, text, text, text, text, text, boolean),
  public.set_tutor_request(uuid, text, text), public.tutor_request_people(uuid[]) to authenticated, service_role;
revoke execute on function public.accept_tutor_agreement(), public.submit_tutor_profile(), public.request_tutor(uuid, text, text, text, text, text, text, text, boolean),
  public.set_tutor_request(uuid, text, text), public.tutor_request_people(uuid[]) from anon, public;
revoke execute on function public.tutor_card(tutor_profiles), public.guard_tutor_profile(), public.tutor_profile_changed(), public.tutor_message_sent() from public, anon, authenticated;
notify pgrst, 'reload schema';
