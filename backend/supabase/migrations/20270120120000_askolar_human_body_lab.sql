-- Askolar: the Human body explorer and the virtual dissection are one lab now (dissection-lab): explore a living body, then dissect it.
-- 1. The merged lab gets its new title, words and place in the list, but only where an admin has not written their own.
-- 2. What people already have under the old name (progress, lessons, class work, challenges, reports, results, ratings) moves to the merged lab.
-- 3. The old row stays in the list, hidden: old links open the merged lab.
-- Competitions keep the name they were made with (their challenge may have begun); their link opens the merged lab as well.
-- No access rule changes. Safe to run again.

update public.labs set title = 'The human body: explore and dissect' where id = 'dissection-lab' and title = 'Virtual dissection: organ to molecule';
update public.labs set blurb = 'A living body in 3D. Turn it, switch on its systems, make it run and give it a meal. Then start the dissection: take the scalpel, lift the organs out, and zoom from an organ to its cells and molecules.'
 where id = 'dissection-lab' and blurb = 'Peel back skin and muscle, pick an organ, and zoom in level by level: organ, tissue, cell and molecule, with what each part does.';
update public.labs set position = 0 where id = 'dissection-lab' and position = 10;
update public.labs set published = false where id = 'body-explorer' and published;

-- progress: one row per person and lab, so time and actions are added together, and "finished" stays finished
insert into public.lab_progress as p (user_id, lab_id, subject_id, seconds, interactions, completed, first_at, last_at)
select user_id, 'dissection-lab', subject_id, seconds, interactions, completed, first_at, last_at from public.lab_progress where lab_id = 'body-explorer'
on conflict (user_id, lab_id) do update set
  seconds      = p.seconds + excluded.seconds,
  interactions = p.interactions + excluded.interactions,
  completed    = p.completed or excluded.completed,
  first_at     = least(p.first_at, excluded.first_at),
  last_at      = greatest(p.last_at, excluded.last_at);
delete from public.lab_progress where lab_id = 'body-explorer';

update public.lessons     set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.class_posts set ref_id = 'dissection-lab' where kind = 'lab' and ref_id = 'body-explorer';
update public.challenges  set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.lab_reports set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.lab_results set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.assignments a set steps = (
    select jsonb_agg(case when s.step->>'lab_id' = 'body-explorer' then jsonb_set(s.step, '{lab_id}', '"dissection-lab"') else s.step end order by s.n)
      from jsonb_array_elements(a.steps) with ordinality as s(step, n))
 where jsonb_typeof(a.steps) = 'array' and a.steps @> '[{"lab_id": "body-explorer"}]';

-- ratings: a person rates a lab once, so a rating of the old lab moves only where they have not rated the merged one
update public.ratings r set target_id = 'dissection-lab'
 where r.target_type = 'lab' and r.target_id = 'body-explorer'
   and not exists (select 1 from public.ratings n where n.target_type = 'lab' and n.target_id = 'dissection-lab' and n.user_id = r.user_id);
