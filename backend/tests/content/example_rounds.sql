-- PRIVATE: it holds the answers. Never put it in the repository. Made by tools/starter/build.py --answers from example_answers.json.
-- Run it after supademy_starter.sql. It gives the draft rounds their questions, opens them from this moment, and tells it in the news.
begin;
do $supademy$
declare adm uuid := (select id from public.profiles where role = 'admin' order by created_at limit 1); day0 timestamptz := now(); base timestamptz := (select starts_at from public.competitions where id = '50ade300-0013-4000-8000-000000000001');
begin
  if base is null then raise exception 'Run supademy_starter.sql first. Nothing was changed.'; end if;
  if exists (select 1 from public.competitions where id in ('50ade300-0013-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000009') and status <> 'draft') then raise notice 'The rounds are open already. Nothing was changed.'; return; end if;
  perform set_config('askolar.compete', '1', true);   -- the dates of all rounds move together
  update public.competitions set starts_at = starts_at + (day0 - base), ends_at = ends_at + (day0 - base), status = 'published' where id in ('50ade300-0013-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000009');
  update public.competitions set lab_goal = 'Example goal: find the length.' where id = '50ade300-0013-4000-8000-000000000002';
  perform set_config('askolar.compete', '', true);
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000001', 1, 'Example question one', array['a', 'b', 'c', 'd']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000001', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000001', 2, 'Example question two', array['a', 'b', 'c', 'd']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000002', 0) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000101', '50ade300-0013-4000-8000-000000000009', 1, 'Example sum', array['1', '2', '3', '4']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000101', 3) on conflict (question_id) do nothing;
  insert into public.competition_lab_keys (competition_id, target, tolerance) values ('50ade300-0013-4000-8000-000000000002', 7, 0.5) on conflict (competition_id) do nothing;
  insert into public.news (id, tag, title, body, link, link_text, created_by, school_id) values ('50ade300-0012-4000-8000-000000000002', 'Event', 'The Supademy Science Challenge has started', 'A quiz, a lab challenge and a project. Everyone may take part, alone or in a team of up to three.', '#competitions', 'See the challenge', adm, null) on conflict (id) do nothing;
end $supademy$;
commit;

-- The last result must say 4: four open rounds.
select count(*) as "must be 4" from public.competitions where id in ('50ade300-0013-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000009') and status <> 'draft';
