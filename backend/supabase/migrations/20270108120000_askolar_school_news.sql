-- Askolar 3.4 (Plan C, Parents): a school notice reaches the school's students and their linked parents, and a parent can
-- read their children's schools' notices and public calendar in one call. Safe to run again.
-- Rules: only a notice of a school notifies (news of Askolar itself tells nobody). Students of that school, and the active,
-- grown-up parents or guardians of those students, are told once each, never the person who wrote it, in their own language,
-- unless they switched the School group off. Parents see only events the school marked public, the same rule as before.

insert into public.notification_templates (template, lang, title, body) values
  ('school_notice', 'en', 'New notice from {school}', '{title}'),
  ('school_notice', 'am', 'ከ{school} አዲስ ማስታወቂያ', '{title}'),
  ('school_notice', 'om', 'Beeksisa haaraa {school} irraa', '{title}')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- One set-based insert (no loop): the settings gate and the push queue on notifications apply to every row as usual.
create or replace function public.notify_school_news() returns trigger
language plpgsql security definer set search_path = public as $$
declare p jsonb; t text; b text;
begin
  if new.school_id is null then return new; end if;
  select jsonb_build_object('school', left(name, 120), 'title', left(new.title, 200)) into p from schools where id = new.school_id;
  if p is null then return new; end if;
  select title, body into t, b from notification_templates where template = 'school_notice' and lang = 'en';
  insert into notifications (user_id, kind, title, body, link, template, params)
  select distinct on (r.user_id) r.user_id, 'school.news', left(public.render_text(t, p), 200), left(public.render_text(b, p), 1000),
         r.link, 'school_notice', p
  from (
    select id as user_id, '#my/school/notices' as link, 1 as pref from profiles where school_id = new.school_id and role = 'student'
    union all
    select g.guardian_id, '#my/family/school', 2 from guardianships g join profiles s on s.id = g.student_id
     where s.school_id = new.school_id and s.role = 'student' and g.status = 'active' and not public.is_minor(g.guardian_id)
  ) r
  where r.user_id is distinct from new.created_by
  order by r.user_id, r.pref;
  return new;
end $$;
revoke execute on function public.notify_school_news() from public, anon, authenticated;
drop trigger if exists news_notify on public.news;
create trigger news_notify after insert on public.news for each row execute function public.notify_school_news();

-- A parent's School screen in one call: the schools their linked children attend, the newest notices and the coming public events.
create or replace function public.family_school(p_limit int default 10) returns jsonb
language sql stable security definer set search_path = public as $$
  with kids as (
    select p.school_id, string_agg(split_part(trim(p.full_name), ' ', 1), ', ' order by p.full_name) as names
    from guardianships g join profiles p on p.id = g.student_id
    where g.guardian_id = auth.uid() and g.status = 'active' and p.school_id is not null
    group by p.school_id
  )
  select jsonb_build_object(
    'schools', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'slug', s.slug, 'children', k.names) order by s.name)
                         from kids k join schools s on s.id = k.school_id), '[]'::jsonb),
    'notices', coalesce((select jsonb_agg(to_jsonb(x) order by x.date desc, x.created_at desc) from (
                  select n.id, n.date, n.tag, n.title, n.body, n.link, n.link_text, n.school_id, n.created_at
                  from news n where n.school_id in (select school_id from kids)
                  order by n.date desc, n.created_at desc limit least(greatest(coalesce(p_limit, 10), 1), 50)) x), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(to_jsonb(y) order by y.starts_on, y.title) from (
                  select e.id, e.school_id, e.title, e.kind, e.starts_on, e.ends_on, e.details
                  from school_events e join schools s on s.id = e.school_id and s.status = 'active'
                  where e.school_id in (select school_id from kids) and e.public and coalesce(e.ends_on, e.starts_on) >= current_date
                  order by e.starts_on, e.title limit 20) y), '[]'::jsonb))
$$;
revoke execute on function public.family_school(int) from public, anon;
grant execute on function public.family_school(int) to authenticated;
