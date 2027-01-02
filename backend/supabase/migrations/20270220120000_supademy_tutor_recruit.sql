-- Supademy: a better way to recruit tutors. Safe to run again.
--
-- Steps, in order, before a tutor_profile can be submitted for the old ID-and-reference check:
--  1. A subject check (an exam made of the new question kinds; rule-markable kinds are marked at once).
--  2. A short teaching sample (2-3 minutes), video or voice only, on a topic given on the spot, with a
--     random spoken code -- or, instead, a talk with the team (no recording at all; never counts against
--     the applicant). Before recording, the applicant is shown what is kept, who may see it, which AI
--     reads it, when it is deleted, and ticks one box; adults only, and the applicant is told in words,
--     before recording starts, that no child may be seen or heard in the sample.
--  3. A few child-safety situations, answered in the applicant's own words.
--  4. An AI writes down what was said and compares it with a fixed checklist (kept in the application code,
--     not the database): each point carries the sentence it came from. The AI never scores, ranks or calls
--     anybody "suspicious", and never accepts or refuses anyone -- only a person of the team decides, and
--     writes why; a refused applicant reads that reason and can ask for a second look.
--  5. After approval, a trial: the first lessons and the parents' reports are looked at before full standing.
--
-- The ID-in-person and reference check (id_checked, reference_checked, agreed_at, ...) is unchanged and
-- still required; a tutor approved before this migration keeps that approval (recruit_decision is only
-- checked for applicants who submit from now on, by the application, not by a database rule, so nobody
-- already listed is touched).
--
-- The sample is a private recording: only the applicant and platform admins (never school staff) may read
-- it, in its own folder, with a size limit. It is deleted once a decision has been made AND a platform
-- admin has opened it -- no timer, just those two events -- and the same two functions are the only way
-- to read the recording's plain address, so a deleted one cannot be replayed from an old link either.
-- The weekly clean-up of anything left behind (an applicant who never finished, a decision made without
-- the recording ever being opened) is session 2's own job on the upload bucket; this migration only keeps
-- its part of that agreement: a `tutor-samples` object is never older than it needs to be.

alter table public.tutor_profiles add column if not exists subject_check jsonb not null default '{}'::jsonb;
alter table public.tutor_profiles add column if not exists sample_kind text not null default '' check (sample_kind in ('', 'video', 'voice', 'none'));
alter table public.tutor_profiles add column if not exists sample_code text not null default '' check (length(sample_code) <= 12);
alter table public.tutor_profiles add column if not exists sample_consent jsonb not null default '{}'::jsonb;
alter table public.tutor_profiles add column if not exists sample_path text not null default '' check (length(sample_path) <= 300);
alter table public.tutor_profiles add column if not exists sample_recorded_at timestamptz;
alter table public.tutor_profiles add column if not exists sample_seen_by uuid references public.profiles on delete set null;
alter table public.tutor_profiles add column if not exists sample_seen_at timestamptz;
alter table public.tutor_profiles add column if not exists sample_transcript jsonb not null default '{}'::jsonb;
alter table public.tutor_profiles add column if not exists safety_answer text not null default '' check (length(safety_answer) <= 3000);
alter table public.tutor_profiles add column if not exists recruit_decision text not null default '' check (recruit_decision in ('', 'approved', 'refused'));
alter table public.tutor_profiles add column if not exists recruit_decision_note text not null default '' check (length(recruit_decision_note) <= 1000);
alter table public.tutor_profiles add column if not exists recruit_decided_by uuid references public.profiles on delete set null;
alter table public.tutor_profiles add column if not exists recruit_decided_at timestamptz;
alter table public.tutor_profiles add column if not exists recruit_appeal text not null default '' check (length(recruit_appeal) <= 1500);
alter table public.tutor_profiles add column if not exists trial_status text not null default '' check (trial_status in ('', 'trial', 'standing'));
alter table public.tutor_profiles add column if not exists trial_started_at timestamptz;
create index if not exists tutor_profiles_sample_seen_by on public.tutor_profiles (sample_seen_by);
create index if not exists tutor_profiles_recruit_decided_by on public.tutor_profiles (recruit_decided_by);

-- guard_tutor_profile() (20261203130000) let every other column of tutor_profiles pass through untouched; a
-- direct write (not through one of this file's functions) must not be able to set any of the columns above --
-- an applicant could otherwise approve themselves, or set their own spoken code after the fact.
create or replace function public.guard_tutor_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if not public.is_platform_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
      new.status := 'draft'; new.id_checked := false; new.reference_checked := false; new.review_note := '';
      new.reviewed_by := null; new.reviewed_at := null; new.agreed_at := null; new.agreement_version := null; new.submitted_at := null;
      new.subject_check := '{}'::jsonb; new.sample_kind := ''; new.sample_code := ''; new.sample_consent := '{}'::jsonb;
      new.sample_path := ''; new.sample_recorded_at := null; new.sample_seen_by := null; new.sample_seen_at := null; new.sample_transcript := '{}'::jsonb;
      new.recruit_decision := ''; new.recruit_decision_note := ''; new.recruit_decided_by := null; new.recruit_decided_at := null;
      new.trial_status := ''; new.trial_started_at := null;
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
  -- the tutor: never the checks, the decision, or anything the recruiting AI or the team wrote; may only
  -- withdraw a profile that is waiting, ask for a second look (recruit_appeal), or restart a sample through
  -- recruit_start_sample() (which sets askolar.tutor_ok itself and so takes the branch above instead)
  new.id_checked := old.id_checked; new.reference_checked := old.reference_checked; new.review_note := old.review_note;
  new.reviewed_by := old.reviewed_by; new.reviewed_at := old.reviewed_at; new.agreed_at := old.agreed_at;
  new.agreement_version := old.agreement_version; new.submitted_at := old.submitted_at; new.user_id := old.user_id;
  new.subject_check := old.subject_check; new.sample_kind := old.sample_kind; new.sample_code := old.sample_code;
  new.sample_consent := old.sample_consent; new.sample_path := old.sample_path; new.sample_recorded_at := old.sample_recorded_at;
  new.sample_seen_by := old.sample_seen_by; new.sample_seen_at := old.sample_seen_at; new.sample_transcript := old.sample_transcript;
  new.recruit_decision := old.recruit_decision; new.recruit_decision_note := old.recruit_decision_note;
  new.recruit_decided_by := old.recruit_decided_by; new.recruit_decided_at := old.recruit_decided_at;
  new.trial_status := old.trial_status; new.trial_started_at := old.trial_started_at;
  if new.status is distinct from old.status and not (old.status = 'submitted' and new.status = 'draft') then
    raise exception 'Send your profile for checking with the "Send for checking" button';
  end if;
  return new;
end $$;

-- the applicant starts (or restarts) a sample: a fresh random code to say aloud, the chosen kind, consent recorded
create or replace function public.recruit_start_sample(p_kind text, p_ai_company text) returns text
language plpgsql security definer set search_path = public as $$
declare code text; mine record;
begin
  if auth.uid() is null or not public.is_tutor() then raise exception 'Tutors only'; end if;
  if p_kind not in ('video', 'voice', 'none') then raise exception 'Choose a kind'; end if;
  select * into mine from tutor_profiles where user_id = auth.uid();
  if mine is null or mine.recruit_decision <> '' then raise exception 'Not now'; end if;
  code := lpad((trunc(random() * 1000000))::int::text, 6, '0');
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set sample_kind = p_kind, sample_code = case when p_kind = 'none' then '' else code end,
    sample_consent = case when p_kind = 'none' then '{}'::jsonb else jsonb_build_object('ai_company', coalesce(p_ai_company, ''), 'at', now()) end,
    sample_path = '', sample_recorded_at = null, sample_seen_by = null, sample_seen_at = null, sample_transcript = '{}'::jsonb
  where user_id = auth.uid();
  return code;
end $$;
revoke execute on function public.recruit_start_sample(text, text) from public, anon;
grant execute on function public.recruit_start_sample(text, text) to authenticated;

-- whether this person may add one more object to their own sample folder (applicant only, while still deciding)
create or replace function public.recruit_upload_ok(p_name text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(p_name, '/'); mine record;
begin
  if auth.uid() is null or cardinality(parts) < 2 or parts[1] <> auth.uid()::text then return false; end if;
  select * into mine from tutor_profiles where user_id = auth.uid();
  if mine is null or mine.sample_kind not in ('video', 'voice') or mine.recruit_decision <> '' then return false; end if;
  if to_regclass('storage.objects') is null then return true; end if;
  return (select count(*) from storage.objects o where o.bucket_id = 'tutor-samples' and o.name like parts[1] || '/%') < 3;
end $$;
revoke execute on function public.recruit_upload_ok(text) from public, anon;
grant execute on function public.recruit_upload_ok(text) to authenticated;

-- delete the recording once both a decision and a view have happened; called after either one
create or replace function public.recruit_cleanup(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare mine record;
begin
  select * into mine from tutor_profiles where user_id = p_user;
  if mine is null or mine.sample_path = '' then return; end if;
  if mine.recruit_decision = '' or mine.sample_seen_at is null then return; end if;
  if to_regclass('storage.objects') is not null then
    delete from storage.objects where bucket_id = 'tutor-samples' and name = mine.sample_path;
  end if;
  update tutor_profiles set sample_path = '' where user_id = p_user;
end $$;
revoke execute on function public.recruit_cleanup(uuid) from public, anon;

-- the applicant says the recording is ready, at this path
create or replace function public.recruit_sample_done(p_path text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.recruit_upload_ok(p_path) then raise exception 'That recording is not yours to finish'; end if;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set sample_path = p_path, sample_recorded_at = now() where user_id = auth.uid();
end $$;
revoke execute on function public.recruit_sample_done(text) from public, anon;
grant execute on function public.recruit_sample_done(text) to authenticated;

-- the team reads the applicant's own words and the AI's transcript-and-checklist together; marks it seen
create or replace function public.recruit_mark_seen(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Not allowed'; end if;
  update tutor_profiles set sample_seen_by = auth.uid(), sample_seen_at = coalesce(sample_seen_at, now()) where user_id = p_user;
  perform public.recruit_cleanup(p_user);
end $$;
revoke execute on function public.recruit_mark_seen(uuid) from public, anon;
grant execute on function public.recruit_mark_seen(uuid) to authenticated;

-- a person of the team decides; never the AI. A refusal must say why, in words the applicant can read.
create or replace function public.recruit_decide(p_user uuid, p_decision text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Not allowed'; end if;
  if p_decision not in ('approved', 'refused') then raise exception 'Choose approved or refused'; end if;
  if p_decision = 'refused' and coalesce(trim(p_note), '') = '' then raise exception 'Say why, for the applicant to read'; end if;
  update tutor_profiles set recruit_decision = p_decision, recruit_decision_note = coalesce(p_note, ''),
    recruit_decided_by = auth.uid(), recruit_decided_at = now(),
    trial_status = case when p_decision = 'approved' then 'trial' else trial_status end,
    trial_started_at = case when p_decision = 'approved' then now() else trial_started_at end
  where user_id = p_user;
  perform public.recruit_cleanup(p_user);
end $$;
revoke execute on function public.recruit_decide(uuid, text, text) from public, anon;
grant execute on function public.recruit_decide(uuid, text, text) to authenticated;

-- a refused applicant asks for a second look; this does not change the decision by itself
create or replace function public.recruit_appeal(p_text text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Sign in'; end if;
  update tutor_profiles set recruit_appeal = coalesce(p_text, '') where user_id = auth.uid() and recruit_decision = 'refused';
end $$;
revoke execute on function public.recruit_appeal(text) from public, anon;
grant execute on function public.recruit_appeal(text) to authenticated;

do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('tutor-samples', 'tutor-samples', false, 62914560, array['video/webm', 'video/mp4', 'audio/webm', 'audio/mp4', 'audio/mpeg'])
    on conflict (id) do update set public = false, file_size_limit = 62914560,
      allowed_mime_types = array['video/webm', 'video/mp4', 'audio/webm', 'audio/mp4', 'audio/mpeg'];
  end if;
  if to_regclass('storage.objects') is not null then
    drop policy if exists "tutor samples read" on storage.objects;
    create policy "tutor samples read" on storage.objects for select to authenticated using (
      bucket_id = 'tutor-samples' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_platform_admin()));
    drop policy if exists "tutor samples upload" on storage.objects;
    create policy "tutor samples upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'tutor-samples' and public.recruit_upload_ok(name));
    drop policy if exists "tutor samples remove" on storage.objects;
    create policy "tutor samples remove" on storage.objects for delete to authenticated using (
      bucket_id = 'tutor-samples' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_platform_admin()));
  end if;
end $$;
notify pgrst, 'reload schema';
