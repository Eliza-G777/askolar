-- Supademy 1.1: certificates people are proud of (contract F). Safe to run again.
--  * New codes start with SUP-; old BRS- and ASK-COMP- codes stay valid (a trigger writes the prefix of every new code).
--  * A fair rule for the levels: a fixed number of labs with saved work (at most ten in a subject), not "every published lab".
--    The rule is never harder than before and nobody loses a certificate: rows are only ever added.
--  * New kinds: a finished course (signed by its teacher or tutor) and a published project. Competition ones exist already.
--  * Checking a code says what was done and names a lab to try. A child's name is the first name only on the public check.

alter table public.certificates add column if not exists kind text not null default 'level';
alter table public.certificates add column if not exists course_id uuid references public.courses on delete set null;
alter table public.certificates add column if not exists project_id uuid references public.projects on delete set null;
alter table public.certificates add column if not exists signer text not null default '';
alter table public.certificates drop constraint if exists certificates_kind_check;
alter table public.certificates add constraint certificates_kind_check check (kind in ('level', 'competition', 'course', 'project'));
create index if not exists certificates_course on public.certificates (course_id);
create index if not exists certificates_project on public.certificates (project_id);
update public.certificates set kind = 'competition' where subject_id like 'competition:%' and kind = 'level';

-- the code and the kind of every new certificate, whichever function made it
create or replace function public.certificate_defaults() returns trigger
language plpgsql set search_path = public as $$
begin
  new.code := 'SUP-' || regexp_replace(new.code, '^(SUP|BRS|ASK)-', '');
  new.kind := case when new.subject_id like 'competition:%' then 'competition' when new.subject_id like 'course:%' then 'course'
                   when new.subject_id like 'project:%' then 'project' else 'level' end;
  return new;
end $$;
drop trigger if exists certificates_defaults on public.certificates;
create trigger certificates_defaults before insert on public.certificates for each row execute function public.certificate_defaults();

-- Progress toward each level, per subject. A lab has saved work when it was worked on for a minute, finished, or has a saved result.
--   Level 1 Explorer:     saved work in 10 labs of the subject (all of them when there are fewer than ten)
--   Level 2 Investigator: Explorer, 10 labs finished, and at least one exam passed
--   Level 3 Scientist:    Investigator, at least two exams passed, best scores average 85% or more
--   STEM Scholar ('all'): Investigator in every subject
create or replace function public.certificate_status(p_user uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare uid uuid := coalesce(p_user, auth.uid()); out jsonb := '[]'; s record;
  total int; need int; saved int; done int; passed int; avg_best numeric; lvl int;
begin
  if uid is null or (uid is distinct from auth.uid() and not is_staff()) then raise exception 'Not allowed'; end if;
  for s in select * from subjects where published order by position loop
    select count(*) into total from labs where subject_id = s.id and published;
    need := least(total, 10);
    select count(*) filter (where p.completed or p.seconds >= 60 or exists (select 1 from lab_results r where r.user_id = uid and r.lab_id = p.lab_id)),
           count(*) filter (where p.completed) into saved, done
      from lab_progress p join labs l on l.id = p.lab_id and l.published and l.subject_id = s.id
     where p.user_id = uid;
    select count(*), coalesce(avg(best), 0) into passed, avg_best from (
      select max(a.percent) as best from attempts a join exams e on e.id = a.exam_id
       where a.user_id = uid and e.subject_id = s.id group by a.exam_id having bool_or(a.passed)) t;
    lvl := 0;
    if need > 0 and saved >= need then lvl := 1; end if;
    if lvl = 1 and done >= need and passed >= 1 then lvl := 2; end if;
    if lvl = 2 and passed >= 2 and avg_best >= 85 then lvl := 3; end if;
    out := out || jsonb_build_array(jsonb_build_object('subject_id', s.id, 'labs_total', total, 'labs_need', need, 'labs_saved', saved,
      'labs_opened', saved, 'labs_completed', done, 'exams_passed', passed, 'avg_best', round(avg_best, 1), 'level', lvl));
  end loop;
  return out;
end $$;

-- A finished course: every lesson done. Signed by the person who made the course.
create or replace function public.claim_course_certificate(p_course uuid) returns public.certificates
language plpgsql security definer set search_path = public as $$
declare c courses; r certificates; n int; k int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from courses where id = p_course and published;
  if c.id is null then raise exception 'That course is not open'; end if;
  select count(*) into n from lessons where course_id = p_course;
  select count(*) into k from lesson_progress where user_id = auth.uid() and course_id = p_course and lesson_id in (select id from lessons where course_id = p_course);
  if n = 0 or k < n then raise exception 'Finish every lesson of the course first (% of %)', k, n; end if;
  insert into certificates (user_id, subject_id, level, code, kind, course_id, title, signer)
  values (auth.uid(), 'course:' || p_course, 1, 'SUP-COURSE-' || upper(substr(md5(gen_random_uuid()::text), 1, 8)), 'course', p_course, left(c.title, 120),
          coalesce((select full_name from profiles where id = c.created_by), ''))
  on conflict (user_id, subject_id, level) do nothing;
  select * into r from certificates where user_id = auth.uid() and subject_id = 'course:' || p_course and level = 1;
  return r;
end $$;

-- A project the student has published.
create or replace function public.claim_project_certificate(p_project uuid) returns public.certificates
language plpgsql security definer set search_path = public as $$
declare pr projects; r certificates;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into pr from projects where id = p_project and user_id = auth.uid();
  if pr.id is null then raise exception 'That is not your project'; end if;
  if not pr.is_public then raise exception 'Publish the project first'; end if;
  insert into certificates (user_id, subject_id, level, code, kind, project_id, title)
  values (auth.uid(), 'project:' || p_project, 1, 'SUP-PROJ-' || upper(substr(md5(gen_random_uuid()::text), 1, 8)), 'project', p_project, left(pr.title, 120))
  on conflict (user_id, subject_id, level) do nothing;
  select * into r from certificates where user_id = auth.uid() and subject_id = 'project:' || p_project and level = 1;
  return r;
end $$;

-- Anyone can check a code. What they learn: who (first name only for a child), what was done, when, and a lab to try.
create or replace function public.verify_certificate(p_code text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('valid', true,
                     'full_name', case when public.is_minor(c.user_id) then split_part(trim(p.full_name), ' ', 1) else p.full_name end,
                     'subject_id', c.subject_id, 'subject_name', coalesce(s.name, 'All subjects'), 'level', c.level, 'issued_at', c.issued_at, 'code', c.code, 'kind', c.kind,
                     'title', c.title, 'place', c.place, 'team', c.team, 'signer', c.signer,
                     'lab_id', (select l.id from labs l where l.subject_id = c.subject_id and l.published order by l.position limit 1),
                     'sponsors', case when c.kind = 'competition' then coalesce((select jsonb_agg(z.name order by z.position) from competition_sponsors z
                                    where z.competition_id = public.competition_root(c.competition_id)), '[]'::jsonb) else '[]'::jsonb end)
                   from certificates c join profiles p on p.id = c.user_id left join subjects s on s.id = c.subject_id
                   where upper(c.code) = upper(trim(p_code))),
                  jsonb_build_object('valid', false))
$$;

revoke all on function public.claim_course_certificate(uuid), public.claim_project_certificate(uuid) from public, anon;
grant execute on function public.claim_course_certificate(uuid), public.claim_project_certificate(uuid) to authenticated, service_role;
grant execute on function public.verify_certificate(text) to anon, authenticated;

notify pgrst, 'reload schema';
