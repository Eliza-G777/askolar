-- =====================================================================
-- Supademy demo schools: LOADS DEMO DATA INTO THE DATABASE YOU RUN IT ON. Made by tools/build_pilot.py; do not edit.
--
--  • Nothing runs this file by itself: it is not a migration. Read backend/supabase/demo/README.md first.
--  • It needs the migrations 20261220120000_askolar_pilot.sql and 20261221120000_askolar_community.sql.
--  • Safe to run again: every row has a fixed id. Running it again restores the demo's words and moves its dates
--    to this week. It never touches a school or an account that is not marked as a demo.
--  • Demo people are added only if their accounts exist (tools/pilot/accounts.mjs makes them). Without them the
--    schools and courses load with no teacher or student names; make the accounts and run this again to add them.
--  • All or nothing: if anything is wrong, nothing is changed.
-- To try it without keeping anything, change the last word of this file from commit to rollback.
-- =====================================================================
begin;
set local time zone 'Africa/Addis_Ababa';
create temp table pilot_in (doc jsonb) on commit drop;
insert into pilot_in values ($pilot$__PILOT__$pilot$::jsonb);

do $$
declare
  monday date := date_trunc('week', now())::date;
  sc jsonb; x jsonb; c jsonb; sid uuid; teacher uuid; people jsonb; who uuid; pos int; at timestamptz;
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'schools' and column_name = 'is_demo') then
    raise exception 'Run the migration 20261220120000_askolar_pilot.sql first';
  end if;
  if to_regclass('public.community_posts') is null then raise exception 'Run the migration 20261221120000_askolar_community.sql first'; end if;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('brana.role_ok', '1', true);

  for sc in select jsonb_array_elements(doc) from pilot_in loop
    sid := (sc->>'id')::uuid;
    if exists (select 1 from schools where (id = sid and not is_demo) or (slug = sc->>'slug' and id <> sid)) then
      raise exception 'The address % belongs to a school that is not this demo. Nothing was changed.', sc->>'slug';
    end if;
    insert into schools (id, slug, name, name_am, city, region, about, tagline, color, accent, teacher_requests, listed, home, is_demo)
    values (sid, sc->>'slug', sc->>'name', sc->>'name_am', sc->>'city', sc->>'region', sc->>'about', sc->>'tagline', sc->>'color', sc->>'accent', false, true, '{"stats": true, "news": true, "clubs": true, "join": false}', true)
    on conflict (id) do update set name = excluded.name, name_am = excluded.name_am, city = excluded.city, region = excluded.region, about = excluded.about,
      tagline = excluded.tagline, color = excluded.color, accent = excluded.accent, teacher_requests = false, home = excluded.home where schools.is_demo;

    -- people: only accounts that the server marked as this demo person (app_metadata cannot be set by a user)
    people := '{}';
    for x in select jsonb_array_elements(sc->'people') loop
      select u.id into who from auth.users u where u.raw_app_meta_data->>'askolar_demo' = x->>'ref' limit 1;
      continue when who is null;
      update profiles set full_name = x->>'name', grade = coalesce(x->>'grade', ''), role = x->>'role', school_id = case when x->>'role' = 'parent' then null else sid end, independent = false, is_demo = true
       where id = who and role <> 'admin';
      if not found then raise exception 'The demo account % has no profile, or is a Supademy admin. Nothing was changed.', x->>'username'; end if;
      people := people || jsonb_build_object(x->>'key', who);
      if coalesce((x->>'admin')::boolean, false) then
        insert into memberships (user_id, school_id, role, source, status) values (who, sid, 'school_admin', 'manual', 'active')
        on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active';
      end if;
    end loop;

    for x in select jsonb_array_elements(sc->'terms') loop
      insert into school_terms (id, school_id, name, starts_on, ends_on, is_current)
      values ((x->>'id')::uuid, sid, x->>'name', monday + (x->>'from')::int, monday + (x->>'to')::int, coalesce((x->>'current')::boolean, false))
      on conflict (id) do update set name = excluded.name, starts_on = excluded.starts_on, ends_on = excluded.ends_on, is_current = excluded.is_current;
    end loop;
    for x in select jsonb_array_elements(sc->'sections') loop
      insert into school_sections (id, school_id, grade, name, homeroom_teacher)
      values ((x->>'id')::uuid, sid, x->>'grade', x->>'name', (people->>(x->>'homeroom'))::uuid)
      on conflict (id) do update set grade = excluded.grade, name = excluded.name, homeroom_teacher = excluded.homeroom_teacher;
    end loop;
    for x in select jsonb_array_elements(sc->'people') loop
      continue when people->>(x->>'key') is null or x->>'section' is null;
      insert into section_members (section_id, user_id)
      select (s->>'id')::uuid, (people->>(x->>'key'))::uuid from jsonb_array_elements(sc->'sections') s where s->>'name' = x->>'section'
      on conflict (user_id) do update set section_id = excluded.section_id;
    end loop;
    for x in select jsonb_array_elements(sc->'events') loop
      insert into school_events (id, school_id, title, kind, starts_on, ends_on, details, public)
      values ((x->>'id')::uuid, sid, x->>'title', x->>'kind', monday + (x->>'from')::int, monday + (x->>'to')::int, x->>'details', (x->>'public')::boolean)
      on conflict (id) do update set title = excluded.title, kind = excluded.kind, starts_on = excluded.starts_on, ends_on = excluded.ends_on, details = excluded.details, public = excluded.public;
    end loop;
    for x in select jsonb_array_elements(sc->'news') loop
      insert into news (id, date, tag, title, body, school_id) values ((x->>'id')::uuid, current_date, x->>'tag', x->>'title', x->>'body', sid)
      on conflict (id) do update set date = excluded.date, tag = excluded.tag, title = excluded.title, body = excluded.body;
    end loop;

    -- clubs: posts and replies need their author's account, so they come only with the demo accounts
    for c in select jsonb_array_elements(sc->'clubs') loop
      insert into communities (id, slug, name, name_am, kind, school_id, description, visibility, join_rule)
      values ((c->>'id')::uuid, c->>'slug', c->>'name', c->>'name_am', 'club', sid, c->>'description', 'public', c->>'join')
      on conflict (id) do update set name = excluded.name, name_am = excluded.name_am, description = excluded.description, visibility = excluded.visibility, join_rule = excluded.join_rule, status = 'active';
      insert into community_members (community_id, user_id, role)
      select (c->>'id')::uuid, (people->>k)::uuid, case when k = c->>'leader' then 'leader' else 'member' end
      from (select c->>'leader' k union all select jsonb_array_elements_text(c->'members')) z where people ? k
      on conflict (community_id, user_id) do update set role = excluded.role;
      insert into community_posts (id, community_id, author_id, kind, title, body, starts_at, ends_at, place, is_public, pinned, created_at)
      select (o->>'id')::uuid, (c->>'id')::uuid, (people->>(o->>'by'))::uuid, o->>'kind', o->>'title', o->>'body', z.s, z.s + make_interval(hours => (o->>'hours')::int), coalesce(o->>'place', ''),
        coalesce((o->>'public')::boolean, false), coalesce((o->>'pinned')::boolean, false), (monday + (o->>'day')::int)::timestamptz + interval '16 hours'
      from jsonb_array_elements(c->'posts') o, lateral (select (monday + (o->>'starts')::int)::timestamptz + make_interval(hours => (o->>'hour')::int) s) z where people ? (o->>'by')
      on conflict (id) do update set title = excluded.title, body = excluded.body, starts_at = excluded.starts_at, ends_at = excluded.ends_at, place = excluded.place, is_public = excluded.is_public, pinned = excluded.pinned, created_at = excluded.created_at, hidden = false;
      insert into community_comments (id, post_id, author_id, body, created_at)
      select (r->>'id')::uuid, (o->>'id')::uuid, (people->>(r->>'by'))::uuid, r->>'body', (monday + (r->>'day')::int)::timestamptz + interval '18 hours'
      from jsonb_array_elements(c->'posts') o, jsonb_array_elements(coalesce(o->'replies', '[]')) r where people ? (o->>'by') and people ? (r->>'by')
      on conflict (id) do update set body = excluded.body, created_at = excluded.created_at;
    end loop;

    pos := 0;
    for c in select jsonb_array_elements(sc->'courses') loop
      pos := pos + 1; teacher := (people->>(c->>'teacher'))::uuid;
      insert into courses (id, title, subject_id, grade, description, color, published, position, code, instructor_id, term_id, meets, syllabus, school_id, created_by)
      values ((c->>'id')::uuid, c->>'title', c->>'subject', c->>'grade', c->>'description', c->>'color', true, pos, c->>'code', teacher, (c->>'term_id')::uuid, c->>'meets', c->'syllabus', sid, teacher)
      on conflict (id) do update set title = excluded.title, subject_id = excluded.subject_id, grade = excluded.grade, description = excluded.description, color = excluded.color,
        published = true, position = excluded.position, code = excluded.code, instructor_id = excluded.instructor_id, term_id = excluded.term_id, meets = excluded.meets,
        syllabus = excluded.syllabus, school_id = excluded.school_id, created_by = excluded.created_by;
      insert into course_sections (course_id, section_id) select (c->>'id')::uuid, s::uuid from jsonb_array_elements_text(c->'section_ids') s on conflict do nothing;
      insert into course_units (id, course_id, position, title, summary, starts_on)
      select (u->>'id')::uuid, (c->>'id')::uuid, n, u->>'title', u->>'summary', monday + (u->>'day')::int from jsonb_array_elements(c->'units') with ordinality t(u, n)
      on conflict (id) do update set position = excluded.position, title = excluded.title, summary = excluded.summary, starts_on = excluded.starts_on;
      insert into lessons (id, course_id, position, title, body, resources, lab_id, minutes, unit_id, kind, slides, takeaways, scheduled_at, release_at, lecturer_id, room)
      select (l->>'id')::uuid, (c->>'id')::uuid, n, l->>'title', l->>'body', coalesce(l->>'resources', ''), coalesce(l->>'lab', ''), (l->>'minutes')::int, (l->>'unit_id')::uuid,
        l->>'kind', coalesce(l->>'slides', ''), coalesce(l->>'takeaways', ''), z.starts, case when coalesce((l->>'open')::boolean, false) then null else z.starts end, teacher, l->>'room'
      from jsonb_array_elements(c->'lessons') with ordinality t(l, n), lateral (select (monday + (l->>'day')::int)::timestamptz + make_interval(hours => (l->>'hour')::int) as starts) z
      on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, resources = excluded.resources, lab_id = excluded.lab_id, minutes = excluded.minutes,
        unit_id = excluded.unit_id, kind = excluded.kind, slides = excluded.slides, takeaways = excluded.takeaways, scheduled_at = excluded.scheduled_at, release_at = excluded.release_at,
        lecturer_id = excluded.lecturer_id, room = excluded.room;
      insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
      select (a->>'id')::uuid, (c->>'id')::uuid, n, a->>'title', a->>'instructions', monday + (a->>'day')::int, (a->>'points')::int, true from jsonb_array_elements(c->'assignments') with ordinality t(a, n)
      on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions, due_date = excluded.due_date, points = excluded.points;
      -- an announcement is signed by whoever is signed in, so the teacher signs it here (also when the teacher's account came later)
      delete from course_announcements where course_id = (c->>'id')::uuid and author_id is null;
      if teacher is not null then perform set_config('request.jwt.claims', json_build_object('sub', teacher, 'role', 'authenticated')::text, true); end if;
      insert into course_announcements (id, course_id, title, body, pinned)
      select (a->>'id')::uuid, (c->>'id')::uuid, a->>'title', a->>'body', coalesce((a->>'pinned')::boolean, false) from jsonb_array_elements(c->'announcements') a
      on conflict (id) do update set title = excluded.title, body = excluded.body, pinned = excluded.pinned;
      perform set_config('request.jwt.claims', '', true);
    end loop;

    -- parents: linked to their child, the way a family code would link them (only when both accounts exist)
    for x in select jsonb_array_elements(sc->'people') loop
      continue when x->>'parent_of' is null or not (people ? (x->>'key')) or not (people ? (x->>'parent_of'));
      insert into guardianships (guardian_id, student_id, relation, status) values ((people->>(x->>'key'))::uuid, (people->>(x->>'parent_of'))::uuid, 'parent', 'active')
      on conflict (guardian_id, student_id) do update set status = 'active';
    end loop;

    -- classes (with a join code that starts with DM): the teacher and the students of the demo school
    for x in select jsonb_array_elements(sc->'classes') loop
      insert into classes (id, name, subject_id, grade, description, color, code, owner_id, school_id, archived)
      values ((x->>'id')::uuid, x->>'name', x->>'subject', x->>'grade', x->>'description', x->>'color', x->>'code', (people->>(x->>'teacher'))::uuid, sid, false)
      on conflict (id) do update set name = excluded.name, subject_id = excluded.subject_id, grade = excluded.grade, description = excluded.description, color = excluded.color,
        owner_id = excluded.owner_id, archived = false where classes.school_id = sid;
      insert into class_members (class_id, user_id, role)
      select (x->>'id')::uuid, (people->>z.k)::uuid, z.r
      from (select x->>'teacher' k, 'teacher' r union all select jsonb_array_elements_text(x->'members'), 'student') z where people ? z.k
      on conflict (class_id, user_id) do update set role = excluded.role;
    end loop;

    -- competitions: for the demo school only (visibility 'school'), so nobody outside it sees them. Rounds follow each other, in the order of the file.
    -- The competition guards check dates against what is already saved, so they are stepped over here: build_pilot.py has checked the same rules.
    perform set_config('supademy.compete', '1', true);
    for c in select jsonb_array_elements(sc->'competitions') loop
      insert into competitions (id, title, subject, kind, summary, details, prize, color, starts_at, ends_at, minutes, visibility, school_id, for_schools, status, created_by, team_max, previous_id)
      values ((c->>'id')::uuid, c->>'title', c->>'subject', c->>'kind', c->>'summary', c->>'details', coalesce(c->>'prize', ''), c->>'color',
        (monday + (c->>'from')::int)::timestamptz, (monday + (c->>'to')::int)::timestamptz + interval '23 hours', nullif(c->>'minutes', '')::int, 'school', sid, true, 'published',
        (select (people->>(p->>'key'))::uuid from jsonb_array_elements(sc->'people') p where coalesce((p->>'admin')::boolean, false) limit 1), coalesce((c->>'team_max')::int, 1), nullif(c->>'previous_id', '')::uuid)
      on conflict (id) do update set title = excluded.title, subject = excluded.subject, summary = excluded.summary, details = excluded.details, color = excluded.color,
        starts_at = excluded.starts_at, ends_at = excluded.ends_at, minutes = excluded.minutes, status = 'published', team_max = excluded.team_max where competitions.school_id = sid;
      -- the questions are written once: a competition that someone has started can no longer change them (and their answer keys stay in competition_keys)
      insert into competition_questions (id, competition_id, position, prompt, options, points)
      select (q->>'id')::uuid, (c->>'id')::uuid, n, q->>'prompt', array(select jsonb_array_elements_text(q->'options')), coalesce((q->>'points')::int, 1)
      from jsonb_array_elements(c->'questions') with ordinality t(q, n) where not exists (select 1 from competition_questions where id = (q->>'id')::uuid);
      insert into competition_keys (question_id, correct) select (q->>'id')::uuid, (q->>'correct')::int from jsonb_array_elements(c->'questions') q where not exists (select 1 from competition_keys where question_id = (q->>'id')::uuid);
      for x in select jsonb_array_elements(c->'teams') loop
        insert into competition_teams (id, competition_id, name, code, captain_id, school_id)
        values ((x->>'id')::uuid, (c->>'id')::uuid, x->>'name', x->>'code', (people->>(x->>'captain'))::uuid, sid)
        on conflict (id) do update set name = excluded.name, captain_id = excluded.captain_id;
      end loop;
      insert into competition_entries (id, competition_id, user_id, school_id, team_id, answers, link, note, score, max_score, status, feedback, started_at, submitted_at)
      select (e->>'id')::uuid, (c->>'id')::uuid, (people->>(e->>'by'))::uuid, sid, nullif(e->>'team_id', '')::uuid, coalesce(e->'answers', '{}'), coalesce(e->>'link', ''), coalesce(e->>'note', ''),
        (e->>'score')::numeric, (e->>'max_score')::numeric, e->>'status', coalesce(e->>'feedback', ''),
        case when e ? 'day' then (monday + (e->>'day')::int)::timestamptz + make_interval(hours => (e->>'hour')::int) - interval '8 minutes' else (monday + (c->>'from')::int)::timestamptz end,
        case when e->>'status' = 'joined' then null else (monday + (e->>'day')::int)::timestamptz + make_interval(hours => (e->>'hour')::int) end
      from jsonb_array_elements(c->'entries') e where people ? (e->>'by')
      on conflict (competition_id, user_id) do update set team_id = excluded.team_id, answers = excluded.answers, link = excluded.link, note = excluded.note, score = excluded.score,
        max_score = excluded.max_score, status = excluded.status, feedback = excluded.feedback, started_at = excluded.started_at, submitted_at = excluded.submitted_at;
    end loop;
    perform set_config('supademy.compete', '', true);
  end loop;
end $$;

-- What is there now
select s.name as demo_school, s.slug as address,
  (select count(*) from profiles p where p.school_id = s.id and p.is_demo) as demo_people,
  (select count(*) from courses c where c.school_id = s.id) as courses,
  (select count(*) from lessons l join courses c on c.id = l.course_id where c.school_id = s.id) as lectures,
  (select count(*) from classes c where c.school_id = s.id) as classes,
  (select count(*) from competitions c where c.school_id = s.id) as competitions
from schools s where s.is_demo order by s.name;
commit;
