-- =====================================================================
-- Supademy 1.1, arena, part 5: a report button and a take-down for shown solutions. New file, safe to run again. Needs 20270217120000.
-- A solution that somebody chose to show can be read by others who solved the problem. Any of them may report it; the organizers of the
-- round (or the staff, for the daily problems) read the report and take it down or keep it. A taken-down solution is never shown again.
-- =====================================================================

alter table public.arena_submissions add column if not exists taken_down boolean not null default false;
create or replace function public.keep_taken_down() returns trigger
language plpgsql as $$
begin
  if old.taken_down then new.taken_down := true; new.shared := false; end if;
  if new.taken_down then new.shared := false; end if;
  return new;
end $$;
drop trigger if exists arena_submissions_taken_down on public.arena_submissions;
create trigger arena_submissions_taken_down before update on public.arena_submissions for each row execute function public.keep_taken_down();

create table if not exists public.arena_reports (
  id            uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.arena_submissions on delete cascade,
  reporter_id   uuid not null references public.profiles on delete cascade,
  reason        text not null check (length(trim(reason)) between 3 and 300),
  status        text not null default 'open' check (status in ('open', 'taken_down', 'kept')),
  decided_by    uuid references public.profiles on delete set null,
  decided_at    timestamptz,
  created_at    timestamptz not null default now(),
  unique (submission_id, reporter_id)
);
create index if not exists arena_reports_reporter on public.arena_reports (reporter_id);
create index if not exists arena_reports_decided_by on public.arena_reports (decided_by);
create index if not exists arena_reports_open on public.arena_reports (created_at) where status = 'open';
alter table public.arena_reports enable row level security;
revoke all on public.arena_reports from public, anon, authenticated;
grant all on public.arena_reports to service_role;
-- no policies: reports are read and decided through the functions below

-- who may decide about a solution: the staff, and for a round the organizers and judges
create or replace function public.may_moderate_solution(p_submission uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from arena_submissions s where s.id = p_submission
    and (public.is_staff() or (s.competition_id is not null and (public.organizes_competition(s.competition_id) or public.is_competition_judge(s.competition_id)))))
$$;

create or replace function public.report_solution(p_submission uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare s arena_submissions;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select * into s from arena_submissions where id = p_submission;
  if s.id is null or not s.shared or s.taken_down then raise exception 'This solution is not shown'; end if;
  if s.user_id = auth.uid() then raise exception 'This is your own solution'; end if;
  if not exists (select 1 from arena_submissions m where m.problem_id = s.problem_id and m.user_id = auth.uid() and m.accepted) then raise exception 'Only somebody who solved the problem can read and report it'; end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then raise exception 'Say in a few words what is wrong'; end if;
  if (select count(*) from arena_reports r where r.reporter_id = auth.uid() and r.created_at > now() - interval '1 day') >= 20 then raise exception 'You have sent many reports today. Try again tomorrow'; end if;
  insert into arena_reports (submission_id, reporter_id, reason) values (p_submission, auth.uid(), left(trim(p_reason), 300)) on conflict (submission_id, reporter_id) do nothing;
  perform public.notify(c.created_by, 'arena.report', 'A shown solution was reported', c.title, '#my/challenges/organize/' || c.id::text) from arena_submissions x join competitions c on c.id = x.competition_id where x.id = p_submission and c.created_by is not null;
end $$;

create or replace function public.reports_to_review(p_comp uuid default null) returns table (id uuid, submission_id uuid, problem text, lang text, code text, reason text, created_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  return query select r.id, r.submission_id, p.title, s.lang, s.code, r.reason, r.created_at
    from arena_reports r join arena_submissions s on s.id = r.submission_id join arena_problems p on p.id = s.problem_id
    where r.status = 'open' and public.may_moderate_solution(s.id) and (p_comp is null or s.competition_id = p_comp) order by r.created_at limit 50;
end $$;

create or replace function public.decide_report(p_report uuid, p_take_down boolean) returns void
language plpgsql security definer set search_path = public as $$
declare r arena_reports; s arena_submissions;
begin
  select * into r from arena_reports where id = p_report;
  if r.id is null or not public.may_moderate_solution(r.submission_id) then raise exception 'Only the organizers or the staff can decide about a report'; end if;
  select * into s from arena_submissions where id = r.submission_id;
  update arena_reports set status = case when p_take_down then 'taken_down' else 'kept' end, decided_by = auth.uid(), decided_at = now() where submission_id = r.submission_id and status = 'open';
  if p_take_down then
    update arena_submissions set taken_down = true, shared = false where id = s.id;
    perform public.notify(s.user_id, 'arena.takedown', 'A solution you showed was taken down', 'It was reported, and the organizers decided it should not be shown.', '#compete');
  end if;
end $$;

-- a round's organizers may also take a solution down without a report
create or replace function public.take_down_solution(p_submission uuid) returns void
language plpgsql security definer set search_path = public as $$
declare s arena_submissions;
begin
  if not public.may_moderate_solution(p_submission) then raise exception 'Only the organizers or the staff can do this'; end if;
  select * into s from arena_submissions where id = p_submission;
  update arena_submissions set taken_down = true, shared = false where id = p_submission;
  update arena_reports set status = 'taken_down', decided_by = auth.uid(), decided_at = now() where submission_id = p_submission and status = 'open';
  perform public.notify(s.user_id, 'arena.takedown', 'A solution you showed was taken down', 'The organizers decided it should not be shown.', '#compete');
end $$;

revoke all on function public.keep_taken_down(), public.may_moderate_solution(uuid) from public, anon, authenticated;
revoke all on function public.report_solution(uuid, text), public.reports_to_review(uuid), public.decide_report(uuid, boolean), public.take_down_solution(uuid) from public, anon, authenticated;
grant execute on function public.report_solution(uuid, text), public.reports_to_review(uuid), public.decide_report(uuid, boolean), public.take_down_solution(uuid) to authenticated, service_role;
notify pgrst, 'reload schema';
