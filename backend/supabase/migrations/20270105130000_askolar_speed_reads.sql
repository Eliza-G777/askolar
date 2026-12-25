-- Askolar, Plan C Phase 4: one request where a screen made many, and summaries where a screen summed everything.
--   * my_ungraded_count() / my_ungraded(): the teacher's "to mark" badge and list, from their own courses only
--     (it asked every 90 s by counting every hand-in the database holds: 0.5 s at 500,000 students)
--   * report_cards_for(term, section): a section's report cards in one call instead of one per student
--   * competition boards: for very large competitions they are worked out once a minute (ten minutes once the
--     results are out) and kept, instead of ranking every entry on every view (1 s for 100,000 entries)
--   * search looks at competitions directly instead of counting every competition's entries first
-- Nobody can see anything they could not see before. Safe to run again.

-- ---------------------------------------------------------------------------------------------------------------
-- Marking

create or replace function public.my_ungraded_count() returns bigint language sql stable security definer set search_path = public as $$
  select count(*) from assignments a join submissions s on s.assignment_id = a.id and s.grade is null
   where a.course_id in (select public.my_staff_course_ids())
$$;

create or replace function public.my_ungraded(p_limit int default 40) returns setof public.submissions language sql stable security definer set search_path = public as $$
  select s.* from assignments a join submissions s on s.assignment_id = a.id and s.grade is null
   where a.course_id in (select public.my_staff_course_ids())
   order by s.submitted_at desc, s.id
   limit least(greatest(coalesce(p_limit, 40), 1), 200)
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- A section's report cards in one call, for the school's staff: {student id: card}. Each card is exactly what
-- report_card() returns, with its own checks.

create or replace function public.report_cards_for(p_term uuid, p_section uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(x.user_id, x.card) filter (where x.card is not null), '{}'::jsonb)
    from (select m.user_id, public.report_card(m.user_id, p_term) as card
            from school_sections s
            join school_terms t on t.id = p_term and t.school_id = s.school_id
            join section_members m on m.section_id = s.id
           where s.id = p_section and public.staff_in(s.school_id)
           order by m.user_id
           limit 200) x
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Competition boards

-- kept boards of very large competitions; only the functions below read or write it
create table if not exists public.competition_board_cache (
  competition_id uuid primary key references public.competitions(id) on delete cascade,
  board jsonb not null,
  computed_at timestamptz not null default now()
);
alter table public.competition_board_cache enable row level security;
revoke all on public.competition_board_cache from public, anon, authenticated;

-- the boards as they are now, with the ids that say who "you" are (never sent out)
create or replace function public.competition_board_data(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with u as materialized (select * from public.competition_unit_rows(p_comp))
  select jsonb_build_object(
    'people', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', public.arena_short_name(p.full_name), 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'uid', u.user_id) x
        from u join profiles p on p.id = u.user_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id where u.team_id is null order by u.place, u.submitted_at limit 50) t), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', t.name, 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'tid', t.id) x
        from u join competition_teams t on t.id = u.team_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id order by u.place, u.submitted_at limit 50) t2), '[]'::jsonb),
    'clubs', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', cm.name, 'slug', cm.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.community_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.community_id, u.score, row_number() over (partition by u.community_id order by u.score desc) n from u where u.community_id is not null) q group by q.community_id) r
        join communities cm on cm.id = r.community_id and cm.visibility = 'public' order by r.points desc limit 20) t3), '[]'::jsonb),
    'schools', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', s.name, 'slug', s.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.school_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.school_id, u.score, row_number() over (partition by u.school_id order by u.score desc) n from u where u.school_id is not null) q group by q.school_id) r
        join schools s on s.id = r.school_id order by r.points desc limit 20) t4), '[]'::jsonb),
    -- the first three places that belong to a school or a club, with which one, for "Our wins"
    'top', coalesce((select jsonb_agg(jsonb_build_object('place', u.place, 'team', u.team_id is not null, 'school_id', u.school_id, 'community_id', u.community_id,
        'who', case when u.team_id is not null then (select t.name from competition_teams t where t.id = u.team_id)
                    else public.arena_short_name((select p.full_name from profiles p where p.id = u.user_id)) end) order by u.place, u.submitted_at) from u
        where u.place <= 3 and (u.school_id is not null or u.community_id is not null)), '[]'::jsonb))
$$;

-- the boards to show: worked out now for small competitions; kept for large ones (more than 2,000 entries), one
-- person's request refreshing them while everyone else reads the kept copy
create or replace function public.competition_board_cached(p_comp uuid) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare kept competition_board_cache; fresh interval; res jsonb;
begin
  if not exists (select 1 from competition_entries where competition_id = p_comp offset 2000 limit 1) then
    return public.competition_board_data(p_comp);
  end if;
  select * into kept from competition_board_cache where competition_id = p_comp;
  select case when c.results_at is not null and c.results_at < now() then interval '10 minutes' else interval '1 minute' end
    into fresh from competitions c where c.id = p_comp;
  if kept.competition_id is not null and kept.computed_at > now() - fresh then return kept.board; end if;
  if kept.competition_id is not null and not pg_try_advisory_xact_lock(hashtext('competition_board'), hashtext(p_comp::text)) then
    return kept.board;   -- someone else is working it out
  end if;
  res := public.competition_board_data(p_comp);
  insert into competition_board_cache (competition_id, board, computed_at) values (p_comp, res, now())
    on conflict (competition_id) do update set board = excluded.board, computed_at = excluded.computed_at;
  return res;
end $$;

-- an entry that is taken away must leave the kept board at once
create or replace function public.competition_board_forget() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from competition_board_cache where competition_id in (select competition_id from gone);
  return null;
end $$;
drop trigger if exists competition_board_forget on public.competition_entries;
create trigger competition_board_forget after delete on public.competition_entries
  referencing old table as gone for each statement execute function public.competition_board_forget();

create or replace function public.competition_boards(p_comp uuid) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare b jsonb;
begin
  if not public.competition_visible(p_comp) then return jsonb_build_object('people', '[]'::jsonb, 'teams', '[]'::jsonb, 'clubs', '[]'::jsonb, 'schools', '[]'::jsonb); end if;
  b := public.competition_board_cached(p_comp);
  return jsonb_build_object(
    'people', coalesce((select jsonb_agg((x - 'uid') || jsonb_build_object('is_me', (x->>'uid')::uuid = auth.uid()) order by n) from jsonb_array_elements(b->'people') with ordinality as t(x, n)), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg((x - 'tid') || jsonb_build_object('is_me', public.in_competition_team((x->>'tid')::uuid)) order by n) from jsonb_array_elements(b->'teams') with ordinality as t(x, n)), '[]'::jsonb),
    'clubs', b->'clubs', 'schools', b->'schools');
end $$;

-- the functions that show boards inside them may write the kept copy, so they are volatile now; the same text
-- otherwise (the arena migration has the originals)
alter function public.competition_public(uuid) volatile;
alter function public.competition_club_board(uuid) volatile;

create or replace function public.competition_wins(p_school uuid default null, p_community uuid default null) returns jsonb
language sql volatile security definer set search_path = public as $$
  with fin as (select c.id, c.title, c.subject, c.results_at from competitions c
               where c.visibility = 'public' and c.status <> 'draft' and c.results_at is not null and not exists (select 1 from competitions n where n.previous_id = c.id)),
  boards as materialized (select f.*, public.competition_board_cached(f.id) as board from fin f),
  hit as (
    select f.id, f.title, f.subject, f.results_at, (e.v->>'place')::int as place, case when (e.v->>'team')::boolean then 'team' else 'person' end as as_what, e.v->>'who' as who
    from boards f cross join lateral jsonb_array_elements(f.board->'top') as e(v)
    where (p_school is not null and e.v->>'school_id' = p_school::text) or (p_community is not null and e.v->>'community_id' = p_community::text)
    union all
    select f.id, f.title, f.subject, f.results_at, (e.v->>'rank')::int, case when p_school is not null then 'school' else 'club' end, e.v->>'name'
    from boards f cross join lateral jsonb_array_elements(case when p_school is not null then f.board->'schools' else f.board->'clubs' end) as e(v)
    where (e.v->>'rank')::int <= 3 and ((p_school is not null and e.v->>'slug' = (select slug from schools where id = p_school)) or (p_community is not null and e.v->>'slug' = (select slug from communities where id = p_community))))
  select coalesce(jsonb_agg(jsonb_build_object('competition_id', r.id, 'title', r.title, 'subject', r.subject, 'date', r.results_at, 'place', r.place, 'as', r.as_what, 'who', r.who) order by r.results_at desc, r.place), '[]'::jsonb)
  from (select * from hit order by results_at desc, place limit 20) r
$$;

revoke all on function public.competition_board_data(uuid), public.competition_board_cached(uuid), public.competition_board_forget()
  from public, anon, authenticated;
grant execute on function public.competition_board_data(uuid), public.competition_board_cached(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- Search: the competitions themselves, not competition_list() (which counts every entry of every competition)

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
      from public.competitions c
      where 'competition' = any(want) and c.status <> 'draft' and public.competition_visible(c.id)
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

do $$
declare f text;
begin
  foreach f in array array['my_ungraded_count()', 'my_ungraded(integer)', 'report_cards_for(uuid,uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
