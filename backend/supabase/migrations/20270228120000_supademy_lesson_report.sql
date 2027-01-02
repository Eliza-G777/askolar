-- Supademy: after the lesson, a report in two minutes. The tutor writes four short notes (what we did, how it
-- went, what to practise, what comes next); AI can turn them into clear sentences in the family's language, but
-- the tutor always reads the draft and chooses what is actually sent -- AI never sends a report by itself. Once
-- sent it reaches the student and, where there is one, the parent who approved the request. Safe to run again.

create table if not exists public.lesson_reports (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.tutor_requests on delete cascade,
  tutor_id    uuid not null references public.profiles on delete cascade,
  did         text not null default '' check (length(did) <= 1000),
  went        text not null default '' check (length(went) <= 1000),
  practice    text not null default '' check (length(practice) <= 1000),
  next        text not null default '' check (length(next) <= 1000),
  created_at  timestamptz not null default now(),
  check (did <> '' or went <> '' or practice <> '' or next <> '')
);
create index if not exists lesson_reports_request on public.lesson_reports (request_id, created_at desc);
create index if not exists lesson_reports_tutor on public.lesson_reports (tutor_id);
alter table public.lesson_reports enable row level security;

drop policy if exists "lesson reports read" on public.lesson_reports;
create policy "lesson reports read" on public.lesson_reports for select
  using (public.in_tutor_request(request_id) or public.is_platform_admin()
    or exists (select 1 from tutor_requests r where r.id = request_id and r.parent_id = (select auth.uid())));
drop policy if exists "lesson reports write" on public.lesson_reports;
create policy "lesson reports write" on public.lesson_reports for insert
  with check (tutor_id = (select auth.uid())
    and exists (select 1 from tutor_requests r where r.id = request_id and r.tutor_id = (select auth.uid()) and r.status in ('accepted', 'completed')));
grant select, insert on public.lesson_reports to authenticated;
grant all on public.lesson_reports to service_role;

create or replace function public.lesson_report_sent() returns trigger
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; tname text;
begin
  select * into r from tutor_requests where id = new.request_id;
  select full_name into tname from profiles where id = r.tutor_id;
  perform notify(r.requester_id, 'tutor.report', 'A report from ' || coalesce(tname, 'your tutor'),
    left(coalesce(nullif(new.did, ''), new.went), 140), '#my/tutors/mine');
  if r.parent_id is not null and r.parent_id <> r.requester_id then
    perform notify(r.parent_id, 'tutor.report', coalesce(tname, 'Your tutor') || '''s report for ' || coalesce(public.display_name(r.requester_id), 'your child'),
      left(coalesce(nullif(new.did, ''), new.went), 140), '#my/tutors/mine');
  end if;
  return new;
end $$;
drop trigger if exists lesson_reports_sent on public.lesson_reports;
create trigger lesson_reports_sent after insert on public.lesson_reports for each row execute function public.lesson_report_sent();

notify pgrst, 'reload schema';
