-- Askolar: one new built-in lab.
--   nerve-muscle   nerve signals and muscles: the reflex, the signal along a nerve, the gap, and the muscle's pull
-- Only adds the row to the public list of labs. An admin who has already added, renamed or hidden it keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('nerve-muscle', 'biology', 'builtin', 'Nerve signals and muscles', 'Grade 10–12', 'Touch a hot coffee pot and time the reflex. Then follow the signal down the nerve ion by ion, across the gap, and into the muscle, and find out what insulation, cold, a numbing injection and insect killer do to it.', 2, 'Human body')
on conflict (id) do nothing;
