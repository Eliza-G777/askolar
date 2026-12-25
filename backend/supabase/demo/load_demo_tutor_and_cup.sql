-- =====================================================================
-- Askolar demo tutor and sample cup: LOADS DEMO DATA INTO THE DATABASE YOU RUN IT ON. Not a migration; nothing runs it by itself.
-- Run it on STAGING first (see backend/supabase/demo/README.md). It needs all migrations up to 20261228120000_askolar_studio.sql.
--
--  • The sample cup ("Askolar Schools Cup 2026": quiz, lab challenge, project final, plus a finished 2025 maths cup) is created
--    by the first Askolar-team (admin) account. It uses fixed ids, so running this again only restores its words and moves its dates to this week.
--  • The demo tutor is added only if an ordinary account with the username  demo.tutor  already exists (make it by signing up as a tutor).
--    It then gets a listed profile, one published course "Demo: Fractions with a tutor" with three lectures and a free preview.
--    Nothing is invented for a person who does not exist. No video is added: the tutor records their own in My studio.
--  • No entries or scores are made up. Remove everything this file made with backend/supabase/demo/remove_demo_tutor_and_cup.sql.
--  • All or nothing. To try it without keeping anything, change the last word of this file from commit to rollback.
-- =====================================================================
begin;
set local time zone 'Africa/Addis_Ababa';

do $$
declare adm uuid := (select id from public.profiles where role = 'admin' order by created_at limit 1);
  c1 uuid := 'dc000000-0000-4000-8000-000000000001'; c2 uuid := 'dc000000-0000-4000-8000-000000000002'; c3 uuid := 'dc000000-0000-4000-8000-000000000003'; old uuid := 'dc000000-0000-4000-8000-000000000004';
  q uuid; i int; r record;
begin
  if adm is null then raise exception 'This project has no admin account yet. Make your own account first.'; end if;
  -- start clean: only rows with the demo ids
  delete from public.competitions where id in (c1, c2, c3, old);
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, banner_url, eligibility, results_at) values
   (c1, 'Askolar Schools Cup 2026 · Qualifier', 'Science', 'quiz', 'The big one. A quiz, a lab challenge and a project final. Schools, clubs and people compete for the cup.',
    E'Round 1: a 15-minute quiz, marked by Askolar. Questions come in a different order for each person.\nRound 2: a lab challenge.\nRound 3: a project final, judged on a rubric.', '#4338ca', now() - interval '2 days', now() + interval '6 days', 15, 'public', true, 'published', adm, 1, 5, '/assets/img/arena-cup.svg',
    'Students in any school, and students who are not in one.', null),
   (old, 'Askolar Maths Cup 2025', 'Mathematics', 'quiz', 'Last year''s maths cup.', '', '#0f766e', now() - interval '120 days', now() - interval '110 days', null, 'public', true, 'closed', adm, 1, 1, '', '', now() - interval '108 days');
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, banner_url, eligibility, previous_id, lab_id, lab_goal, lab_unit, lab_tries) values
   (c2, 'Askolar Schools Cup 2026 · Lab challenge', 'Science', 'lab', 'Open the pendulum lab and make the energy come out right.', 'Get the number the organizer asked for, within the tolerance. You have 3 tries.', '#4338ca', now() + interval '7 days', now() + interval '11 days', 30, 'public', true, 'published', adm, 1, 5, '/assets/img/arena-cup.svg', 'Everyone who passed the qualifier.', c1, 'pendulum-energy', 'Find the energy in joules', 's', 3);
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, status, visibility, for_schools, created_by, team_min, team_max, banner_url, eligibility, previous_id) values
   (c3, 'Askolar Schools Cup 2026 · Final', 'Science', 'project', 'Build something that uses what you learned, and share a link.', 'Judges mark it on a rubric.', '#4338ca', now() + interval '12 days', now() + interval '19 days', 'published', 'public', true, adm, 1, 5, '/assets/img/arena-cup.svg', 'Everyone who passed the lab challenge.', c2);
  insert into public.competition_lab_keys (competition_id, target, tolerance) values (c2, 2.0, 0.1) on conflict (competition_id) do update set target = excluded.target, tolerance = excluded.tolerance;
  i := 0;
  for r in select * from (values ('Content', 'Is the idea right and complete?', 10), ('Method', 'Is it clear how it was made?', 10), ('Presentation', 'Is it easy to follow?', 5)) v(n, d, p) loop
    i := i + 1; insert into public.competition_criteria (competition_id, position, name, details, points) values (c3, i, r.n, r.d, r.p); end loop;
  insert into public.competition_prizes (competition_id, place, title, details) values
    (c1, 1, 'Gold trophy and a lab kit for the winner', 'For the student or team in first place'), (c1, 2, 'Silver medal and a book voucher', ''), (c1, 3, 'Bronze medal and a book voucher', ''), (old, 1, 'Gold medal', '');
  insert into public.competition_sponsors (competition_id, position, name, url, logo_url) values (c1, 1, 'Askolar Labs', 'https://askolar.example/labs', ''), (c1, 2, 'Tana Learning Fund', 'https://askolar.example/tana', '');
  i := 0;
  for r in select * from (values ('What is the unit of force?', array['Joule','Newton','Watt','Pascal'], 1), ('Which gas do plants take in for photosynthesis?', array['Oxygen','Nitrogen','Carbon dioxide','Hydrogen'], 2),
      ('What is 15% of 200?', array['15','30','20','35'], 1), ('Which organ pumps blood around the body?', array['Lungs','Heart','Liver','Kidney'], 1), ('Solve: 3x + 5 = 20', array['x = 3','x = 5','x = 15','x = 25'], 1),
      ('Light travels fastest in…', array['Water','Glass','Air','A vacuum'], 3)) v(p, o, k) loop
    i := i + 1; q := gen_random_uuid(); insert into public.competition_questions (id, competition_id, position, prompt, options, points) values (q, c1, i, r.p, r.o, 1); insert into public.competition_keys (question_id, correct) values (q, r.k); end loop;
end $$;

-- the demo tutor, only if the account exists
do $$
declare t uuid := (select id from public.profiles where lower(username) = 'demo.tutor' and role = 'tutor'); cid uuid := 'dc000000-0000-4000-8000-0000000000a1'; u uuid := 'dc000000-0000-4000-8000-0000000000b1';
begin
  if t is null then raise notice 'No tutor account named demo.tutor, so no demo tutor was added. The cup was loaded.'; return; end if;
  perform set_config('askolar.tutor_ok', '1', true);
  insert into public.tutor_profiles (user_id, headline, bio, subjects, grades, languages, online, in_person, hour_rate, rate_note, color, listed)
  values (t, 'Demo tutor: maths and physics, grades 7 to 10', 'This is a demo profile to show how a tutor page looks. It is not a real person.', array['mathematics','physics'], array['Grade 7','Grade 8','Grade 9','Grade 10'], array['English','Amharic'], true, false, 250, 'Demo price', '#059669', true)
  on conflict (user_id) do update set headline = excluded.headline, bio = excluded.bio, listed = true;
  update public.tutor_profiles set status = 'approved', id_checked = true, reference_checked = true, agreed_at = now(), agreement_version = 1, submitted_at = now(), reviewed_at = now() where user_id = t;
  delete from public.courses where id = cid;
  insert into public.courses (id, title, subject_id, grade, description, color, published, created_by, tutor_id, instructor_id, meets) values
    (cid, 'Demo: Fractions with a tutor', 'mathematics', 'Grade 7', 'A short demo course: halves, quarters and how to compare them. Not a real course.', '#059669', true, t, t, t, 'Saturdays 10:00');
  insert into public.course_units (id, course_id, position, title, summary) values (u, cid, 1, 'Week 1: Fractions', 'Halves and quarters');
  insert into public.lessons (course_id, position, unit_id, title, kind, minutes, slides, takeaways, free_preview, body) values
    (cid, 1, u, 'What is a fraction?', 'lecture', 30, E'# What is a fraction?\n---\n## Half\n- one of two equal parts\n---\n## Quarter\n- one of four equal parts', '- A fraction is a part of a whole', true, 'Free preview lesson.'),
    (cid, 2, u, 'Comparing fractions', 'lecture', 45, E'# Comparing fractions\n---\n## Same bottom number\n- the bigger top number is bigger', '- Compare by making the bottoms equal', false, ''),
    (cid, 3, u, 'Adding fractions', 'lecture', 45, E'# Adding fractions\n---\n## Same bottom number\n- add the top numbers', '- Add the tops, keep the bottom', false, '');
end $$;
commit;
