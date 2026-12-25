-- Askolar 3.4 (Phase 1, part f): one search over what anybody may already see.
--
--   search_all(query, kinds, limit)  ->  (kind, ref, title, detail, link, rank)
--
-- It finds approved and listed tutors, published tutor courses, competitions, library books, active schools and public clubs.
-- It is a convenience over doors that already exist, not a new door:
--   • it runs with the CALLER's own rules (security invoker), never with more;
--   • tutors and tutor courses are read through tutor_directory() and tutor_courses(), the same public doors the Tutors page uses;
--   • competitions are read through competition_list(), so a school-only competition appears only for that school's people and a draft never does;
--   • books are only the published ones, schools only the active ones, clubs only the active public ones (a club limited to a school or to
--     its members never shows up in a search, for anybody);
--   • people are not searchable: no student, parent or teacher name can be found here.
-- It returns sentences-free facts (a kind, an id, a title, a short detail and a link to a page of the website), never a private column.
-- A query shorter than 2 or longer than 60 characters returns nothing; % and _ in the query are plain characters, not wildcards;
-- at most 30 rows come back. Running this file again changes nothing.

create or replace function public.search_all(p_query text, p_kinds text[] default null, p_limit int default 20)
returns table (kind text, ref text, title text, detail text, link text, rank int)
language plpgsql stable security invoker set search_path = public as $$
#variable_conflict use_column
declare
  q   text := regexp_replace(lower(btrim(coalesce(p_query, ''))), '\s+', ' ', 'g');
  pat text;
  lim int  := least(greatest(coalesce(p_limit, 20), 1), 30);
  want text[] := coalesce(p_kinds, array['tutor', 'tutor_course', 'competition', 'book', 'school', 'club']);
begin
  if length(q) < 2 or length(q) > 60 then return; end if;
  pat := '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  return query
  select r.kind, r.ref, r.title, r.detail, r.link, r.rank from (
    select * from (
      select 'tutor'::text as kind, t->>'username' as ref, coalesce(nullif(t->>'full_name', ''), t->>'username') as title,
             concat_ws(' · ', nullif(t->>'headline', ''), nullif(array_to_string(array(select jsonb_array_elements_text(coalesce(t->'subjects', '[]'::jsonb))), ', '), '')) as detail,
             '#tutor/' || (t->>'username') as link,
             case when lower(coalesce(t->>'full_name', '')) like pat escape '\' then 1 else 2 end as rank
      from jsonb_array_elements(public.tutor_directory()) t
      where 'tutor' = any(want) and (lower(coalesce(t->>'full_name', '')) like pat escape '\' or lower(coalesce(t->>'headline', '')) like pat escape '\'
                                     or lower(coalesce(t->>'subjects', '')) like pat escape '\' or lower(coalesce(t->>'areas', '')) like pat escape '\')
      order by 6, 3 limit lim) a
    union all
    select * from (
      select 'tutor_course'::text, c->>'id', c->>'title',
             concat_ws(' · ', nullif(c->>'tutor_name', ''), nullif(c->>'grade', '')),
             '#tutor-course/' || (c->>'id'),
             case when lower(coalesce(c->>'title', '')) like pat escape '\' then 1 else 2 end
      from jsonb_array_elements(public.tutor_courses()) c
      where 'tutor_course' = any(want) and (lower(coalesce(c->>'title', '')) like pat escape '\' or lower(coalesce(c->>'description', '')) like pat escape '\'
                                            or lower(coalesce(c->>'tutor_name', '')) like pat escape '\')
      order by 6, 3 limit lim) b
    union all
    select * from (
      select 'competition'::text, c.id::text, c.title, concat_ws(' · ', nullif(c.kind, ''), nullif(c.subject, '')), '#competition/' || c.id::text,
             case when lower(c.title) like pat escape '\' then 1 else 2 end
      from public.competition_list() c
      where 'competition' = any(want) and c.status <> 'draft'
        and (lower(c.title) like pat escape '\' or lower(coalesce(c.summary, '')) like pat escape '\' or lower(coalesce(c.subject, '')) like pat escape '\')
      order by 6, 3 limit lim) d
    union all
    select * from (
      select 'book'::text, b.id, b.title, concat_ws(' · ', b.kind, b.subject, 'grade ' || b.grade, nullif(b.source, '')), '#library',
             case when lower(b.title) like pat escape '\' then 1 else 2 end
      from public.library_books b
      where 'book' = any(want) and b.published
        and (lower(b.title) like pat escape '\' or lower(b.subject) like pat escape '\' or lower(b.source) like pat escape '\')
      order by 6, 3 limit lim) e
    union all
    select * from (
      select 'school'::text, s.id::text, s.name, concat_ws(' · ', nullif(s.city, ''), nullif(s.region, '')), '#s/' || s.slug,
             case when lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' then 1 else 2 end
      from public.schools s
      where 'school' = any(want) and s.status = 'active'
        and (lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' or lower(s.city) like pat escape '\' or lower(s.region) like pat escape '\')
      order by 6, 3 limit lim) f
    union all
    select * from (
      select 'club'::text, k.id::text, k.name, k.kind, '#community/' || k.slug,
             case when lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' then 1 else 2 end
      from public.communities k
      where 'club' = any(want) and k.status = 'active' and k.visibility = 'public'
        and (lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' or lower(k.description) like pat escape '\')
      order by 6, 3 limit lim) g
  ) r
  order by r.rank, r.title, r.ref
  limit lim;
end $$;

revoke execute on function public.search_all(text, text[], int) from public;
grant execute on function public.search_all(text, text[], int) to anon, authenticated, service_role;

notify pgrst, 'reload schema';
