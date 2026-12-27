-- Askolar: a project in any lab.
--   * projects.lab_id  the lab it was made in, so the lab can show it again; filled in for the five studios' existing projects
--   * projects.listed  the owner's own choice, off by default: people of their school find it on that lab's page
--   * lab_projects()   what a signed-in person sees on a lab: their own projects, and those their school has listed there;
--                      a teacher also sees the drafts of students they may already see (the rule "projects read" has always had)
--   * unlist_project() a student's teacher takes a project off the school's list
--   * public_project() now shows a student's first name and initial, except to themselves, their teachers and their parent,
--                      and lets a teacher open only the private projects of students they may see, as "projects read" does
-- Safe to run again.
alter table public.projects add column if not exists lab_id text references public.labs on delete set null;
alter table public.projects add column if not exists listed boolean not null default false;
alter table public.projects drop constraint if exists projects_kind_check;
alter table public.projects add constraint projects_kind_check check (kind in ('circuit','cad','molecule','dissection','math','lab','other'));
create index if not exists projects_lab on public.projects (lab_id, updated_at desc);

-- a studio's project belongs to its studio, also when an older app or page saves it without saying so
create or replace function public.project_lab() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.lab_id is null then
    select l.id into new.lab_id from labs l where l.id = case new.kind when 'circuit' then 'circuit-studio' when 'cad' then 'cad-studio'
      when 'molecule' then 'molecule-studio' when 'dissection' then 'dissection-lab' when 'math' then 'math-studio' end;
  end if;
  if new.lab_id is null then new.listed := false; end if;   -- nowhere to list it
  return new;
end $$;
drop trigger if exists project_lab on public.projects;
create trigger project_lab before insert or update on public.projects for each row execute function public.project_lab();
update public.projects set lab_id = null where lab_id is null and kind in ('circuit','cad','molecule','dissection','math');

-- Whose project it is: a student's full name only for themselves, their teachers and their parent; first name and initial for everyone else, classmates included
create or replace function public.project_owner(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.id = auth.uid() or (p.role not in ('student','pending') and not is_minor(p.id)) or staff_sees_user(p.id) or is_guardian_of(p.id) then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) || case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end) end
  from profiles p where p.id = p_user
$$;

create or replace function public.lab_projects(p_lab text, p_limit int default 24) returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select id, role, school_id from profiles where id = auth.uid() and role in ('student','teacher','admin','educator')),
  seen as (
    select x.id, x.title, x.user_id, x.is_public, x.listed, x.updated_at, x.user_id = me.id as mine
    from me, projects x join profiles o on o.id = x.user_id
    where x.lab_id = p_lab and (x.user_id = me.id
      or (x.listed and me.school_id is not null and o.school_id = me.school_id)
      or (me.role in ('teacher','admin','educator') and staff_sees_user(x.user_id)))
    order by (x.user_id = me.id) desc, x.updated_at desc limit least(greatest(coalesce(p_limit, 24), 1), 60))
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'owner', case when s.mine then null else project_owner(s.user_id) end,
    'mine', s.mine, 'is_public', s.is_public, 'listed', s.listed, 'updated_at', s.updated_at) order by s.mine desc, s.updated_at desc), '[]'::jsonb) from seen s
$$;

create or replace function public.unlist_project(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update projects set listed = false where id = p_id and (user_id = auth.uid() or staff_sees_user(user_id));
  if not found then raise exception 'Only the owner or their teacher can do this'; end if;
end $$;

create or replace function public.public_project(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'data', x.data, 'is_public', x.is_public,
    'lab_id', x.lab_id, 'listed', x.listed, 'updated_at', x.updated_at, 'owner', project_owner(p.id), 'username', p.username, 'mine', x.user_id is not distinct from auth.uid(),
    'can_unlist', x.listed and x.user_id is distinct from auth.uid() and staff_sees_user(x.user_id))
  from projects x join profiles p on p.id = x.user_id
  where x.id = p_id and (x.is_public or x.user_id = auth.uid() or staff_sees_user(x.user_id)
    or (x.listed and exists (select 1 from profiles me where me.id = auth.uid() and me.role in ('student','teacher','admin') and me.school_id = p.school_id)))
$$;

revoke all on function public.lab_projects(text, int), public.unlist_project(uuid), public.project_owner(uuid) from public, anon, authenticated;
grant execute on function public.lab_projects(text, int), public.unlist_project(uuid) to authenticated, service_role;
grant execute on function public.public_project(uuid) to anon, authenticated, service_role;
notify pgrst, 'reload schema';
