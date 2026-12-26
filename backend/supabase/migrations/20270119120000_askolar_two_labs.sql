-- Askolar: two new built-in labs.
--   calculus-steps   take any function apart, rule by rule: derivatives and integrals
--   breathing-lab    breathing and gas exchange
-- Only adds the two rows to the public list of labs. An admin who has already added, renamed or hidden one keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('calculus-steps', 'math',    'builtin', 'Take a function apart: derivatives and integrals', 'Grade 11–12', 'Type any function and break it down one rule at a time: you choose the rule, the lab shows what each part becomes and how the parts join. Then slide along the curve, or stretch the area under it, and see the answer drawn.', 1, 'Calculus'),
  ('breathing-lab',  'biology', 'builtin', 'Breathing and gas exchange', 'Grade 9–12', 'Pull the diaphragm down yourself and feel how the chest draws air in. Then run, climb to Addis Ababa and Ras Dashen, or see what asthma and smoking do, and follow the oxygen into the blood.', 1, 'Human body')
on conflict (id) do nothing;
