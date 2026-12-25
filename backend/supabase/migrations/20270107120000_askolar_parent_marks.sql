-- Askolar 3.4: a parent is told when a child's assignment is marked. (The Family page already shows the mark to a linked
-- parent; this only tells them it is there.) Safe to run again: it replaces one trigger function and one notification text.
-- Rules: only a linked (active) grown-up is told, by the child's first name; the kind 'family.mark' is in the Family group,
-- so the parent can switch it off in Settings; the student is told exactly as before.

insert into public.notification_templates (template, lang, title, body) values
  ('child_marked', 'en', '{name}: an assignment was marked', '{title}'),
  ('child_marked', 'am', '{name}፦ የክፍል ሥራ ተመርምሯል', '{title}'),
  ('child_marked', 'om', '{name}: hojiin sirreeffameera', '{title}')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text; first_name text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify_t(new.user_id, 'assignment.marked', 'assignment_marked', jsonb_build_object('title', coalesce(t, '')), '#assignment-' || new.assignment_id);
    select split_part(trim(full_name), ' ', 1) into first_name from profiles where id = new.user_id;
    perform public.notify_t(g.guardian_id, 'family.mark', 'child_marked', jsonb_build_object('name', coalesce(first_name, ''), 'title', coalesce(t, '')), '#my/family')
      from guardianships g where g.student_id = new.user_id and g.status = 'active' and not public.is_minor(g.guardian_id);
  end if;
  return new;
end $$;
revoke execute on function public.notify_assignment_marked() from public, anon, authenticated;
