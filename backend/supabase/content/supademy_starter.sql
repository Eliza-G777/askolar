-- =====================================================================
-- Supademy's own starter content. Made by tools/starter/build.py from tools/starter/content.py: change it there.
-- NOT a migration, and nothing runs it by itself. IT ADDS CONTENT TO THE DATABASE YOU RUN IT ON.
--
-- Everything here is Supademy's own work: 5 free courses (23 lessons, 4 practice tests), a class with three lab challenges,
-- a club, a competition with three rounds, a maths quiz and two news items. There are no invented people, schools, scores or reviews.
--  * It belongs to the first admin account of the site. That account judges the project round and marks the course work.
--  * Running it again adds only what is missing. It never changes or overwrites what is there, also not what you edited.
--  * The competition starts at the moment you run this file for the first time.
--  * The class has a random code (Admin account → Classes). Members see each other's name and grade: give the code only to students you know.
--  * The tutor page is added only if an account with the username supademy.tutor exists, signed up as a tutor (see README.md beside this file).
--  * All or nothing: if anything fails, nothing is kept.
-- =====================================================================
begin;
set local time zone 'Africa/Addis_Ababa';

do $supademy$
declare adm uuid := (select id from public.profiles where role = 'admin' order by created_at limit 1);
  tut uuid := (select id from public.profiles where lower(username) = 'supademy.tutor' and role = 'tutor');
  day0 timestamptz := now();
begin
  if to_regclass('public.competition_funding') is null then raise exception 'This database is not up to date. Run the Supademy updates first. Nothing was changed.'; end if;
  if adm is null then raise exception 'This project has no admin account, so it may be the wrong project. Nothing was changed.'; end if;
  day0 := coalesce((select starts_at from public.competitions where id = '50ade300-0013-4000-8000-000000000001'), day0);   -- a second run keeps the first dates

  -- free courses, for everyone who is logged in
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000001', 'Start here: how to use Supademy', '', '', 'Four short lessons for your first day: open a lab, study a lesson, get help, and learn in a way that lasts.', '#101A3A', true, 1, adm, null, null, null, false) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000001', '50ade300-0001-4000-8000-000000000001', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000101', '50ade300-0001-4000-8000-000000000001', '50ade300-0002-4000-8000-000000000001', 1, 'lesson', 'Your first lab in five minutes', 'A lab on Supademy is something you do, not something you watch.

## Try it now
1. Open the pendulum lab under this lesson.
2. Drag the ball to one side and let go.
3. Make the string longer. Does one swing take more time or less?
4. Now change only the mass. What happens to the time?

## What you just did
You changed one thing, kept the rest the same, and looked at the result. That is how every fair experiment works.

Each lab also has **Missions**. They are small goals, and the lab checks them for you.', '- Change one thing at a time
- Say what you expect before you try
- Missions check your work for you', 'pendulum-energy', 5, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000102', '50ade300-0001-4000-8000-000000000001', '50ade300-0002-4000-8000-000000000001', 2, 'lesson', 'Lessons, tests and your progress', 'A course is a short list of lessons. Most lessons have a lab, and most courses end with a practice test.

## How to study a lesson
- Read the text once, without stopping.
- Open the lab and test what you read.
- Close the lesson and say the main idea in your own words.
- Mark the lesson as done. Your progress is kept in your account.

## Practice tests
You may take the practice tests in these courses as many times as you like. A wrong answer is useful: it shows you what to read again.', '- Read, try, then say it in your own words
- Practice tests can be repeated
- A wrong answer shows what to read next', '', 5, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000103', '50ade300-0001-4000-8000-000000000001', '50ade300-0002-4000-8000-000000000001', 3, 'lesson', 'Where to get help', 'Everyone gets stuck. Ask early, and say what you have already tried.

- **Your class:** ask your teacher or write under a class post.
- **The Supademy Club:** ask other learners a question.
- **A tutor:** on the Tutors page you can describe what you need. Tutors are checked before they are listed.

## Stay safe
- Do not write phone numbers, addresses or passwords in public places.
- If you are under 18, a parent or guardian must agree before you work with a tutor.
- If a message makes you uncomfortable, report it and tell an adult you trust.', '- Say what you tried when you ask
- Never share a password
- Report anything that feels wrong', '', 5, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000104', '50ade300-0001-4000-8000-000000000001', '50ade300-0002-4000-8000-000000000001', 4, 'lesson', 'Learn it so that it stays', 'Reading the same page five times feels like learning, but most of it is soon forgotten. Two habits work better.

## 1. Test yourself
Close the book and write down everything you remember. Then open it and look for what you missed.

## 2. Leave a gap
Study a topic today, again after two days, and again after a week. Three short visits beat one long night.

## A simple week
- Monday: learn a new lesson and try the lab
- Wednesday: write what you remember, then check
- Saturday: take the practice test

Sleep matters too. Your brain keeps working on what you learned while you rest.', '- Test yourself instead of reading again
- Come back after a few days
- Sleep is part of studying', '', 8, null, false) on conflict (id) do nothing;
  insert into public.exams (id, title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by, school_id) values ('50ade300-0004-4000-8000-000000000002', 'Practice test: Motion, forces and energy', 'physics', 'Grade 9–10', '8 questions. Take it as many times as you like.', 15, 60, 0, true, adm, null) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000201', '50ade300-0004-4000-8000-000000000002', 1, 'What is the unit of force?', '["Joule", "Newton", "Watt", "Metre"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000202', '50ade300-0004-4000-8000-000000000002', 2, 'A cyclist travels 120 m in 20 s. What is the average speed?', '["4 m/s", "6 m/s", "100 m/s", "140 m/s"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000203', '50ade300-0004-4000-8000-000000000002', 3, 'Which quantity has a direction?', '["Speed", "Mass", "Velocity", "Time"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000204', '50ade300-0004-4000-8000-000000000002', 4, 'A net force of 30 N acts on a 10 kg box. What is its acceleration?', '["0.3 m/s²", "3 m/s²", "20 m/s²", "300 m/s²"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000205', '50ade300-0004-4000-8000-000000000002', 5, 'The forces on a moving object are balanced. What does it do?', '["It stops at once", "It speeds up", "It keeps the same velocity", "It turns around"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000206', '50ade300-0004-4000-8000-000000000002', 6, 'How much work is done when a force of 20 N moves a box 5 m in the direction of the force?', '["4 J", "15 J", "25 J", "100 J"]'::jsonb, 3, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000207', '50ade300-0004-4000-8000-000000000002', 7, 'Where does a swinging pendulum have the most kinetic energy?', '["At the highest point", "At the lowest point", "Halfway up", "It is the same everywhere"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000208', '50ade300-0004-4000-8000-000000000002', 8, 'A lever lets you lift a stone with less force. What must be larger?', '["The mass of the stone", "The distance you move your end", "The energy of the stone", "The friction"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000002', 'Motion, forces and energy', 'physics', 'Grade 9–10', 'From speed to energy in five lessons. Each idea comes with a worked example and a lab where you can test it.', '#1d4ed8', true, 2, adm, null, null, null, false) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000002', '50ade300-0001-4000-8000-000000000002', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000201', '50ade300-0001-4000-8000-000000000002', '50ade300-0002-4000-8000-000000000002', 1, 'lesson', 'Speed, velocity and acceleration', '**Speed** says how fast something moves. **Velocity** says how fast and in which direction. **Acceleration** says how quickly the velocity changes.

## The formulas
- speed = distance ÷ time
- acceleration = change in velocity ÷ time

## A worked example
A bus speeds up from 4 m/s to 16 m/s in 6 s.
1. Change in velocity: 16 − 4 = 12 m/s
2. Divide by the time: 12 ÷ 6 = 2
3. Add the unit: the acceleration is **2 m/s²**

## Think about it
A runner goes once around a 400 m track in 80 s and stops where they began. The average speed is 5 m/s. The average velocity is zero, because the runner ended at the starting point.', '- Speed = distance ÷ time
- Velocity has a direction
- Acceleration is measured in m/s²', 'projectile-motion', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000202', '50ade300-0001-4000-8000-000000000002', '50ade300-0002-4000-8000-000000000002', 2, 'lesson', 'Forces and Newton’s second law', 'A force is a push or a pull, measured in newtons (N). When the forces on an object balance, its velocity does not change. When they do not balance, it accelerates.

## Newton’s second law
**F = m × a**, where F is the net force: what is left after all the forces are added.

## A worked example
You push a 20 kg box with 100 N on a wooden floor. Friction pulls back with 58.8 N.
1. Net force: 100 − 58.8 = 41.2 N
2. a = F ÷ m = 41.2 ÷ 20
3. The acceleration is about **2.1 m/s²**

## In the lab
Choose the wooden floor and set the push to 100 N and the mass to 20 kg. Do you get the same answer? Now find the largest push that does not move the box.', '- Balanced forces: the velocity stays the same
- F = m × a uses the net force
- Friction acts against the motion', 'forces-motion', 25, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000203', '50ade300-0001-4000-8000-000000000002', '50ade300-0002-4000-8000-000000000002', 3, 'lesson', 'Throwing things: projectile motion', 'A ball that is thrown moves in two ways at once. Sideways it keeps a steady speed. Up and down, gravity changes its speed by 9.8 m/s every second. Together they make a curve called a parabola.

## In the lab
1. Turn air resistance off.
2. Launch at 30°, 45° and 60° with the same speed and record how far the ball goes.
3. Which angle goes farthest? Which two land in the same place?
4. Turn air resistance on and try again.

## What you should find
Without air, 45° goes farthest from level ground, and 30° and 60° land at the same distance. With air, the best angle is a little lower than 45°.', '- Sideways speed stays the same without air
- Gravity changes only the up and down speed
- 45° goes farthest without air, on level ground', 'projectile-motion', 25, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000204', '50ade300-0001-4000-8000-000000000002', '50ade300-0002-4000-8000-000000000002', 4, 'lesson', 'Work, energy and power', '**Work** is done when a force moves something: work = force × distance. It is measured in joules (J).

**Energy** is the ability to do work. Two kinds you can calculate:
- Kinetic energy (moving): ½ × m × v²
- Potential energy (lifted): m × g × h

**Power** is how quickly work is done: power = work ÷ time, in watts (W).

## A worked example
A 50 kg student climbs stairs that are 3 m high in 6 s.
1. Work = m × g × h = 50 × 9.8 × 3 = 1,470 J
2. Power = 1,470 ÷ 6 = **245 W**

## In the lab
Watch the energy bars while the pendulum swings. At the top, almost all the energy is potential. At the bottom, it is kinetic. The total stays the same when there is no air resistance.', '- Work = force × distance
- Energy changes form but is not lost
- Power = work ÷ time', 'pendulum-energy', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000205', '50ade300-0001-4000-8000-000000000002', '50ade300-0002-4000-8000-000000000002', 5, 'lesson', 'Simple machines', 'A machine lets you use a smaller force. You pay for it with distance: you must push or pull farther.

## The lever
A lever balances when force × distance is the same on both sides of the pivot.

A 200 kg stone weighs 200 × 9.8 = 1,960 N. It sits 0.5 m from the pivot, and you push 2.5 m from the pivot.
1. 1,960 × 0.5 = 980
2. 980 ÷ 2.5 = **392 N**

You lift the stone with a fifth of its weight, but your hand moves five times as far as the stone.

## In the lab
Move the pivot closer to the stone and watch how the push you need changes. Then try the pulleys.', '- A machine swaps force for distance
- Lever: force × distance is equal on both sides
- Pulleys share the weight between ropes', 'machines-lab', 20, '50ade300-0004-4000-8000-000000000002', false) on conflict (id) do nothing;
  insert into public.assignments (id, course_id, position, title, instructions, points, published) values ('50ade300-0006-4000-8000-000000000002', '50ade300-0001-4000-8000-000000000002', 1, 'Physics around you', 'Write your answers with units and show your working.
1. A minibus covers 90 km in 1.5 hours. What is its average speed in km/h and in m/s? (3)
2. A 1,200 kg car speeds up at 1.5 m/s². What net force does it need? (2)
3. Find one lever at home or at school. Draw it, and mark the pivot, the load and your push. (3)
4. Why does a loaded truck need more distance to stop than an empty one? (2)', 10, true) on conflict (id) do nothing;
  insert into public.exams (id, title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by, school_id) values ('50ade300-0004-4000-8000-000000000003', 'Practice test: Reactions, acids and bases', 'chemistry', 'Grade 9–10', '8 questions. Take it as many times as you like.', 15, 60, 0, true, adm, null) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000301', '50ade300-0004-4000-8000-000000000003', 1, 'Which equation is balanced?', '["H₂ + O₂ → H₂O", "2H₂ + O₂ → 2H₂O", "H₂ + O₂ → 2H₂O", "2H₂ + 2O₂ → 2H₂O"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000302', '50ade300-0004-4000-8000-000000000003', 2, 'What may you change when you balance an equation?', '["The small numbers inside a formula", "The numbers in front of a formula", "The symbols", "The arrow"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000303', '50ade300-0004-4000-8000-000000000003', 3, 'Vinegar and baking soda make bubbles. Which gas is it?', '["Oxygen", "Hydrogen", "Carbon dioxide", "Nitrogen"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000304', '50ade300-0004-4000-8000-000000000003', 4, 'What is a precipitate?', '["A gas", "A solid that forms in a liquid", "A kind of acid", "A flame"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000305', '50ade300-0004-4000-8000-000000000003', 5, 'Why does heat make most reactions faster?', '["Particles become heavier", "Particles move faster and hit harder", "There are more atoms", "The catalyst melts"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000306', '50ade300-0004-4000-8000-000000000003', 6, 'A solution has pH 3. What is it?', '["An acid", "A base", "Neutral", "Pure water"]'::jsonb, 0, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000307', '50ade300-0004-4000-8000-000000000003', 7, 'How many times more hydrogen ions does pH 2 have than pH 4?', '["2", "10", "20", "100"]'::jsonb, 3, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000308', '50ade300-0004-4000-8000-000000000003', 8, 'What do an acid and a base make when they neutralise each other?', '["Only a gas", "A salt and water", "A metal", "Oxygen and water"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000003', 'Reactions, acids and bases', 'chemistry', 'Grade 9–10', 'Balance equations, mix chemicals safely on the screen, and find out what pH really tells you.', '#0f766e', true, 3, adm, null, null, null, false) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000003', '50ade300-0001-4000-8000-000000000003', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000301', '50ade300-0001-4000-8000-000000000003', '50ade300-0002-4000-8000-000000000003', 1, 'lesson', 'Balancing chemical equations', 'In a chemical reaction atoms are not made or destroyed. They only change partners. So both sides of an equation must have the same number of each atom.

## A worked example: hydrogen burns
H₂ + O₂ → H₂O
1. Oxygen: 2 on the left, 1 on the right. Put a 2 in front of H₂O.
2. Hydrogen: now 4 on the right, 2 on the left. Put a 2 in front of H₂.
3. Check: 4 H and 2 O on both sides.

**2H₂ + O₂ → 2H₂O**

## Two rules
- Change only the numbers in front. Never change the small numbers inside a formula, because that makes a different substance.
- Leave an element that stands alone until the end.', '- Atoms are never lost in a reaction
- Change only the numbers in front
- Always check every atom at the end', 'balance-equations', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000302', '50ade300-0001-4000-8000-000000000003', '50ade300-0002-4000-8000-000000000003', 2, 'lesson', 'Signs of a chemical reaction', 'How do you know that something new has been made? Look for these signs:
- bubbles of a gas
- a solid that appears in a clear liquid (a **precipitate**)
- a change of colour
- heat given out or taken in

## In the lab
1. Mix vinegar and baking soda. The gas is carbon dioxide.
2. Mix silver nitrate and salt water. The white solid is silver chloride.
3. Put zinc in hydrochloric acid. The gas is hydrogen.

## Stay safe
The screen is a safe place to mix anything. In a real laboratory, wear goggles, never taste a chemical, and only mix what your teacher tells you to.', '- Gas, solid, colour and heat are signs
- A precipitate is a solid formed in a liquid
- Never mix real chemicals without a teacher', 'reaction-mixer', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000303', '50ade300-0001-4000-8000-000000000003', '50ade300-0002-4000-8000-000000000003', 3, 'lesson', 'What makes a reaction fast?', 'Particles react only when they collide with enough energy. Anything that gives more good collisions makes the reaction faster.

- **Higher temperature:** particles move faster and hit harder.
- **Higher concentration:** there are more particles, so they meet more often.
- **Smaller pieces:** more surface can be reached.
- **A catalyst:** the reaction needs less energy to start. The catalyst is not used up.

## In the lab
Run the reaction cold, then hot, and keep the other settings the same. Compare the two lines on the graph. Then put the temperature back and add the catalyst.

## At home
Food spoils more slowly in a refrigerator, because the cold slows the reactions inside it.', '- Particles must collide with enough energy
- Heat, concentration and surface speed it up
- A catalyst is not used up', 'collision-theory', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000304', '50ade300-0001-4000-8000-000000000003', '50ade300-0002-4000-8000-000000000003', 4, 'lesson', 'The pH scale', 'pH tells you how acidic or basic a solution is. The scale usually runs from 0 to 14.
- below 7: acid
- 7: neutral, like pure water
- above 7: base (also called alkali when it is dissolved in water)

## Each step is ten times
A solution with pH 3 has ten times as many hydrogen ions as one with pH 4, and a hundred times as many as one with pH 5.

## Everyday examples
- lemon juice: about 2
- milk: about 6.5
- soap: about 9 to 10
- bleach: about 12 to 13

Use the lab to find where tomato, coffee and stomach acid belong.', '- Below 7 is acid, above 7 is base
- One step means ten times
- Pure water is neutral, pH 7', 'ph-scale', 15, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000305', '50ade300-0001-4000-8000-000000000003', '50ade300-0002-4000-8000-000000000003', 5, 'lesson', 'Neutralisation and titration', 'When an acid and a base react, they make a salt and water. This is **neutralisation**:

HCl + NaOH → NaCl + H₂O

## Finding an unknown acid
In a titration you add a base, drop by drop, until the acid is just used up. An indicator changes colour at that moment.

## A worked example
25.0 mL of HCl needs 20.0 mL of 0.100 M NaOH.
1. Moles of NaOH: 0.0200 L × 0.100 = 0.00200 mol
2. One HCl reacts with one NaOH, so there were 0.00200 mol of HCl
3. Concentration: 0.00200 ÷ 0.0250 = **0.0800 M**

## In the lab
Add the base quickly at first, then drop by drop near the end. One drop too many and you must start again.', '- Acid + base → salt + water
- The indicator shows when to stop
- moles = concentration × volume in litres', 'titration-lab', 25, '50ade300-0004-4000-8000-000000000003', false) on conflict (id) do nothing;
  insert into public.assignments (id, course_id, position, title, instructions, points, published) values ('50ade300-0006-4000-8000-000000000003', '50ade300-0001-4000-8000-000000000003', 1, 'Chemistry in the kitchen', 'Do not mix cleaning products or taste chemicals for this task.
1. Balance: Mg + O₂ → MgO. (2)
2. Name one acid and one base that you can find at home. (2)
3. Tea with lemon changes colour. Which sign of a reaction is this, and what does the lemon do? (3)
4. Why does chopped wood burn faster than one big log? Use the word surface. (3)', 10, true) on conflict (id) do nothing;
  insert into public.exams (id, title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by, school_id) values ('50ade300-0004-4000-8000-000000000004', 'Practice test: From cells to a beating heart', 'biology', 'Grade 9–10', '8 questions. Take it as many times as you like.', 15, 60, 0, true, adm, null) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000401', '50ade300-0004-4000-8000-000000000004', 1, 'Which part of the cell holds the DNA?', '["The ribosome", "The nucleus", "The cell wall", "The vacuole"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000402', '50ade300-0004-4000-8000-000000000004', 2, 'Which part is found in plant cells but not in animal cells?', '["The nucleus", "Mitochondria", "Chloroplasts", "Ribosomes"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000403', '50ade300-0004-4000-8000-000000000004', 3, 'In which direction do particles diffuse?', '["From few to many", "From many to few", "Only upwards", "They do not move"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000404', '50ade300-0004-4000-8000-000000000004', 4, 'What is osmosis?', '["The movement of starch into a cell", "The diffusion of water through a partially permeable membrane", "The making of sugar with light", "The breaking of food by enzymes"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000405', '50ade300-0004-4000-8000-000000000004', 5, 'What happens to most human enzymes at 80 °C?', '["They work fastest", "They lose their shape and stop working", "They become living cells", "Nothing"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000406', '50ade300-0004-4000-8000-000000000004', 6, 'Which chamber pumps blood to the whole body?', '["The right atrium", "The right ventricle", "The left atrium", "The left ventricle"]'::jsonb, 3, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000407', '50ade300-0004-4000-8000-000000000004', 7, 'What do the valves of the heart do?', '["Clean the blood", "Stop blood from flowing back", "Make red blood cells", "Add oxygen"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000408', '50ade300-0004-4000-8000-000000000004', 8, 'What does the diaphragm do when you breathe in?', '["It moves down", "It moves up", "It stops", "It fills with air"]'::jsonb, 0, 1) on conflict (id) do nothing;
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000004', 'From cells to a beating heart', 'biology', 'Grade 9–10', 'Look inside a cell, see how things get in and out of it, and follow the oxygen from your lungs to your heart.', '#15803d', true, 4, adm, null, null, null, false) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000004', '50ade300-0001-4000-8000-000000000004', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000401', '50ade300-0001-4000-8000-000000000004', '50ade300-0002-4000-8000-000000000004', 1, 'lesson', 'Inside plant and animal cells', 'Every living thing is made of cells. Each part of a cell has a job.
- **Nucleus:** holds the DNA and controls the cell
- **Cell membrane:** decides what goes in and out
- **Mitochondria:** release energy from food
- **Ribosomes:** build proteins
- **Cytoplasm:** the jelly where many reactions happen

## Only in plant cells
- **Cell wall:** keeps the cell in shape
- **Chloroplasts:** make sugar using light
- **A large vacuole:** stores water and keeps the cell firm

## In the lab
Switch between the two cells. Close your eyes and name three parts that only the plant cell has.', '- Each part of a cell has a job
- Mitochondria release energy
- Only plant cells have a wall and chloroplasts', 'cell-explorer', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000402', '50ade300-0001-4000-8000-000000000004', '50ade300-0002-4000-8000-000000000004', 2, 'lesson', 'Getting in and out: diffusion', 'Particles move about all the time. They spread from where there are many to where there are few. This is **diffusion**, and it needs no energy from the cell.

A cell membrane is **partially permeable**: small molecules such as oxygen pass, large ones such as starch do not.

## Osmosis
Osmosis is the diffusion of water through such a membrane. Water moves from the weaker solution to the stronger one. That is why a slice of potato becomes soft in very salty water.

## In the lab
1. Let the particles spread and wait until both sides look the same. Do they stop moving?
2. Make the pores smaller. Which molecules can still pass?', '- Diffusion goes from many to few
- The membrane lets small molecules pass
- Osmosis is the diffusion of water', 'membrane-diffusion', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000403', '50ade300-0001-4000-8000-000000000004', '50ade300-0002-4000-8000-000000000004', 3, 'lesson', 'Enzymes: the workers of the cell', 'An enzyme is a protein that speeds up one reaction. It has a special place, the **active site**, where only the right molecule fits, like a key in a lock.

## Heat and pH
- When it gets warmer, an enzyme works faster, up to a point.
- Most enzymes in the human body work best near 37 °C.
- When it gets too hot, the enzyme loses its shape and stops working. We say it is **denatured**.
- Each enzyme also has a pH it likes best. The enzyme pepsin works in the acid of your stomach.

## In the lab
Measure the bubbles at 10, 20, 30, 40, 50 and 60 °C, and keep the pH the same. Draw the graph. Why does it go up and then fall?', '- An enzyme fits one kind of molecule
- It works best at one temperature and pH
- Too much heat destroys its shape', 'enzyme-lab', 25, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000404', '50ade300-0001-4000-8000-000000000004', '50ade300-0002-4000-8000-000000000004', 4, 'lesson', 'The heart', 'Your heart is a muscle with four chambers. The two **atria** at the top receive blood. The two **ventricles** at the bottom push it out.

## The path of the blood
1. Blood with little oxygen comes from the body to the right atrium.
2. The right ventricle sends it to the lungs, where it takes up oxygen.
3. It comes back to the left atrium.
4. The left ventricle pumps it to the whole body.

The wall of the left ventricle is the thickest, because it pushes blood the farthest. **Valves** stop the blood from flowing back.

## Try this
Count your pulse for 30 seconds and double it. Then run on the spot for one minute and count again. What changed, and why?', '- Right side to the lungs, left side to the body
- Valves stop blood from flowing back
- Exercise makes the heart beat faster', 'heart-detail', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000405', '50ade300-0001-4000-8000-000000000004', '50ade300-0002-4000-8000-000000000004', 5, 'lesson', 'Breathing and gas exchange', 'When you breathe in, the **diaphragm** moves down and the ribs move up and out. The chest gets bigger, the pressure inside falls, and air flows in.

## In the air sacs
The lungs end in millions of tiny sacs called **alveoli**. Oxygen diffuses from the air into the blood, and carbon dioxide diffuses the other way. It works well because:
- the walls are only one cell thick
- together the sacs have a very large surface
- blood keeps flowing past them

## High up
On a high mountain such as Ras Dashen, the air is thinner, so each breath brings less oxygen. You breathe faster. After some weeks, the body makes more red blood cells.

Use the lab to compare sea level, Addis Ababa and Ras Dashen.', '- The diaphragm moves down to draw air in
- Gases move by diffusion in the alveoli
- Thin air means less oxygen in each breath', 'breathing-lab', 20, '50ade300-0004-4000-8000-000000000004', false) on conflict (id) do nothing;
  insert into public.assignments (id, course_id, position, title, instructions, points, published) values ('50ade300-0006-4000-8000-000000000004', '50ade300-0001-4000-8000-000000000004', 1, 'Your pulse experiment', 'Stop if you feel unwell. If you have a heart or breathing problem, measure someone else instead.
1. Measure your pulse at rest three times. Write the three numbers and their average. (3)
2. Walk quickly or run on the spot for one minute. Measure again at once, then after 1, 2 and 3 minutes. (3)
3. Draw a graph of pulse against time. (2)
4. Explain in two sentences why the pulse went up and came down again. (2)', 10, true) on conflict (id) do nothing;
  insert into public.exams (id, title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by, school_id) values ('50ade300-0004-4000-8000-000000000005', 'Practice test: Graphs, shapes and chance', 'math', 'Grade 9–11', '8 questions. Take it as many times as you like.', 15, 60, 0, true, adm, null) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000501', '50ade300-0004-4000-8000-000000000005', 1, 'What is the lowest point of y = (x − 2)² + 5?', '["(2, 5)", "(−2, 5)", "(5, 2)", "(2, −5)"]'::jsonb, 0, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000502', '50ade300-0004-4000-8000-000000000005', 2, 'What does a negative a do to y = ax²?', '["Moves it left", "Turns it upside down", "Moves it down", "Makes it a straight line"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000503', '50ade300-0004-4000-8000-000000000005', 3, 'A right triangle has short sides 6 and 8. How long is the longest side?', '["7", "10", "14", "100"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000504', '50ade300-0004-4000-8000-000000000005', 4, 'For which triangles is a² + b² = c² true?', '["All triangles", "Right triangles", "Only small triangles", "Triangles with three equal sides"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000505', '50ade300-0004-4000-8000-000000000005', 5, 'What is sin 90°?', '["0", "½", "1", "−1"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000506', '50ade300-0004-4000-8000-000000000005', 6, 'What is sin²θ + cos²θ for every angle θ?', '["0", "1", "2", "It depends on θ"]'::jsonb, 1, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000507', '50ade300-0004-4000-8000-000000000005', 7, 'You roll one die. What is the chance of an even number?', '["1/6", "1/3", "1/2", "2/3"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.exam_questions (id, exam_id, position, question, options, answer, points) values ('50ade300-0005-4000-8000-000000000508', '50ade300-0004-4000-8000-000000000005', 8, 'Two dice are rolled. Which total is the most likely?', '["2", "6", "7", "12"]'::jsonb, 2, 1) on conflict (id) do nothing;
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000005', 'Graphs, shapes and chance', 'math', 'Grade 9–11', 'Four ideas you will use again and again: functions, right triangles, the unit circle and probability.', '#7c3aed', true, 5, adm, null, null, null, false) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000005', '50ade300-0001-4000-8000-000000000005', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000501', '50ade300-0001-4000-8000-000000000005', '50ade300-0002-4000-8000-000000000005', 1, 'lesson', 'Moving a graph', 'Take the curve y = x². Four numbers can change it: y = a(x − h)² + k.
- **h** moves it to the right
- **k** moves it up
- **a** stretches it. If a is negative, the curve turns upside down.

## A worked example
y = 2(x − 3)² + 1
1. The lowest point is where the bracket is zero: x = 3
2. There, y = 1
3. The lowest point is **(3, 1)**, and the curve is narrower than y = x²

## Careful
(x − 3) moves the curve to the **right**, not to the left. Try it in the lab and explain why.', '- h moves right, k moves up
- A negative a turns the curve over
- The turning point is (h, k)', 'graph-transformer', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000502', '50ade300-0001-4000-8000-000000000005', '50ade300-0002-4000-8000-000000000005', 2, 'lesson', 'Pythagoras and heights you cannot reach', 'In a right triangle, the square on the longest side equals the other two squares together: **a² + b² = c²**.

## A worked example
A ladder is 5 m long. Its foot is 3 m from the wall. How high does it reach?
1. 3² + h² = 5²
2. h² = 25 − 9 = 16
3. h = **4 m**

## How tall is a tree?
Stand 20 m from the tree. The top is at an angle of 35° above your eyes.
1. tan 35° ≈ 0.70, so 20 × 0.70 = 14 m
2. Add the height of your eyes, about 1.5 m
3. The tree is about **15.5 m** tall

You can measure the height of a building or an obelisk the same way.', '- a² + b² = c² only in a right triangle
- tan = height ÷ distance
- Do not forget the height of your eyes', 'geometry-hands', 25, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000503', '50ade300-0001-4000-8000-000000000005', '50ade300-0002-4000-8000-000000000005', 3, 'lesson', 'The unit circle', 'Draw a circle with radius 1. A point goes around it. For every angle θ:
- cos θ is how far the point is to the side
- sin θ is how high it is

## Values worth knowing
- θ = 0°: cos = 1, sin = 0
- θ = 30°: sin = ½
- θ = 60°: cos = ½
- θ = 90°: cos = 0, sin = 1

By Pythagoras, sin²θ + cos²θ = 1 for every angle.

## In the lab
Let the point turn and watch the height draw a wave. That is where the sine wave comes from. For which angles is sin θ negative?', '- cos is sideways, sin is height
- sin²θ + cos²θ = 1
- The turning height draws the sine wave', 'unit-circle', 20, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000504', '50ade300-0001-4000-8000-000000000005', '50ade300-0002-4000-8000-000000000005', 4, 'lesson', 'What is the chance?', 'Probability says how likely something is, from 0 (impossible) to 1 (certain).

**probability = results you want ÷ all equally likely results**

## Two dice
Two dice can fall in 6 × 6 = 36 ways. A total of 7 can happen in 6 ways: 1+6, 2+5, 3+4, 4+3, 5+2 and 6+1.

The chance is 6 ÷ 36 = 1/6, about **16.7%**.

## In the lab
1. Roll 10 times and count the sevens.
2. Roll 1,000 times. Is the result closer to 16.7%?

The more you roll, the closer you usually get. This is the law of large numbers. But dice have no memory: after three sevens in a row, the chance of the next one is still 1/6.', '- Probability is between 0 and 1
- Count the equally likely results
- Many trials come close to the theory', 'dice-probability', 20, '50ade300-0004-4000-8000-000000000005', false) on conflict (id) do nothing;
  insert into public.assignments (id, course_id, position, title, instructions, points, published) values ('50ade300-0006-4000-8000-000000000005', '50ade300-0001-4000-8000-000000000005', 1, 'Measure something tall', 'Work with a friend, and do not climb anything.
1. Choose a tree, a pole or a building. Measure how far you stand from it. (2)
2. Measure the angle to its top. You can use a protractor, a thread and a small weight. (3)
3. Calculate the height and show your working. Add the height of your eyes. (3)
4. Stand somewhere else and measure again. How close are your two answers? (2)', 10, true) on conflict (id) do nothing;
  -- the class: its code is made by the database, and only the owner sees it
  insert into public.classes (id, name, subject_id, grade, description, color, owner_id, school_id, leaderboard) values ('50ade300-0007-4000-8000-000000000001', 'Supademy Starter Class', 'physics', 'Grade 9–12', 'Three lab challenges that the computer marks at once. Join with the code from your teacher.', '#101A3A', adm, null, false) on conflict do nothing;
  insert into public.class_posts (id, class_id, author_id, kind, title, body) values ('50ade300-0008-4000-8000-000000000001', '50ade300-0007-4000-8000-000000000001', adm, 'announcement', 'Welcome to the class', 'Start with the three challenges. Each one gives you a problem and a lab to test your answer. You will see at once if you are right, and you can try again.

Be kind, and please do not write phone numbers or addresses here.') on conflict (id) do nothing;
  insert into public.challenges (id, class_id, lab_id, title, instructions, kind, unit, points, created_by, school_id) values ('50ade300-0009-4000-8000-000000000001', '50ade300-0007-4000-8000-000000000001', 'ohms-law', 'Find the current', 'A 12 V battery is connected to a 4 Ω resistor. How large is the current in amperes? Use Ohm’s law first, then set the lab to 12 V and 4 Ω and read the ammeter.', 'number', 'A', 10, adm, null) on conflict (id) do nothing;
  insert into public.challenge_keys (challenge_id, answer, tolerance) values ('50ade300-0009-4000-8000-000000000001', 3, 0.05) on conflict (challenge_id) do nothing;
  insert into public.challenges (id, class_id, lab_id, title, instructions, kind, unit, points, created_by, school_id) values ('50ade300-0009-4000-8000-000000000002', '50ade300-0007-4000-8000-000000000001', 'forces-motion', 'Push the box', 'You push a 20 kg box with 100 N on the wooden floor (friction number 0.3). What is its acceleration in m/s²? Use g = 9.8 m/s², and give two decimals. Then check it in the lab.', 'number', 'm/s²', 15, adm, null) on conflict (id) do nothing;
  insert into public.challenge_keys (challenge_id, answer, tolerance) values ('50ade300-0009-4000-8000-000000000002', 2.06, 0.05) on conflict (challenge_id) do nothing;
  insert into public.challenges (id, class_id, lab_id, title, instructions, kind, unit, points, created_by, school_id) values ('50ade300-0009-4000-8000-000000000003', '50ade300-0007-4000-8000-000000000001', 'pendulum-energy', 'One metre of string', 'How many seconds does one full swing take for a pendulum with a 1 m string on Earth? Use a small angle, and give one decimal.', 'number', 's', 10, adm, null) on conflict (id) do nothing;
  insert into public.challenge_keys (challenge_id, answer, tolerance) values ('50ade300-0009-4000-8000-000000000003', 2.0, 0.1) on conflict (challenge_id) do nothing;
  -- the club
  insert into public.communities (id, slug, name, name_am, kind, school_id, description, visibility, join_rule) values ('50ade300-0010-4000-8000-000000000001', 'supademy-club', 'Supademy Club', 'የሱፓደሚ ክበብ', 'club', null, 'The club for everyone on Supademy. Ask a question, show what you made, and help someone else.', 'public', 'open') on conflict (id) do nothing;
  insert into public.community_members (community_id, user_id, role) values ('50ade300-0010-4000-8000-000000000001', adm, 'leader') on conflict do nothing;
  insert into public.community_posts (id, community_id, author_id, kind, title, body, is_public, pinned) values ('50ade300-0011-4000-8000-000000000001', '50ade300-0010-4000-8000-000000000001', adm, 'announcement', 'Welcome to the Supademy Club', 'This is the place to ask, share and help. Tell us what you are learning and which lab you like best.

Three rules: be kind, stay on the topic, and keep phone numbers and addresses private.', true, true) on conflict (id) do nothing;
  insert into public.community_posts (id, community_id, author_id, kind, title, body, is_public, pinned) values ('50ade300-0011-4000-8000-000000000002', '50ade300-0010-4000-8000-000000000001', adm, 'question', 'Which lab should we build next?', 'We are planning new labs. What is hard to understand from a book alone in your subject? Write the topic and your grade.', false, false) on conflict (id) do nothing;
  -- the competition: three rounds, then a quiz of its own
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, eligibility, previous_id, lab_id, lab_goal, lab_unit, lab_tries) values ('50ade300-0013-4000-8000-000000000001', 'Supademy Science Challenge', 'Science', 'quiz', 'Ten questions from physics, chemistry, biology and maths. Take part alone or in a team of up to three.', 'Round 1: a quiz with ten questions. You have 15 minutes from the moment you start, and Supademy marks it.
Round 2: a lab challenge.
Round 3: a project, judged with a rubric that everyone can read.

Prepare with the free courses in physics, chemistry, biology and maths.', '#101A3A', day0 + interval '0 days', day0 + interval '21 days', 15, 'public', true, 'published', adm, 1, 3, 'Students of any school, and learners without a school.', null, '', '', '', 3) on conflict (id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000001', 1, 'A car travels 150 km in 2 hours. What is its average speed?', array['50 km/h', '75 km/h', '148 km/h', '300 km/h']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000001', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000001', 2, 'Which gas do plants take in to make sugar?', array['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000002', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000001', 3, 'What is the pH of pure water at room temperature?', array['0', '1', '7', '14']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000003', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000004', '50ade300-0013-4000-8000-000000000001', 4, 'Solve 3x + 5 = 20.', array['x = 3', 'x = 5', 'x = 15', 'x = 25']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000004', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000005', '50ade300-0013-4000-8000-000000000001', 5, 'Which part of a cell releases energy from food?', array['The mitochondria', 'The nucleus', 'The cell wall', 'The vacuole']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000005', 0) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000006', '50ade300-0013-4000-8000-000000000001', 6, 'A 6 V battery is connected to a 3 Ω resistor. What is the current?', array['0.5 A', '2 A', '9 A', '18 A']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000006', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000007', '50ade300-0013-4000-8000-000000000001', 7, 'How many atoms are in one molecule of H₂O?', array['1', '2', '3', '4']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000007', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000008', '50ade300-0013-4000-8000-000000000001', 8, 'A right triangle has short sides 3 and 4. How long is the longest side?', array['5', '6', '7', '12']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000008', 0) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000009', '50ade300-0013-4000-8000-000000000001', 9, 'Where does light travel fastest?', array['In water', 'In glass', 'In air', 'In a vacuum']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000009', 3) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000010', '50ade300-0013-4000-8000-000000000001', 10, 'Two coins are tossed. What is the chance that both show heads?', array['1/2', '1/3', '1/4', '1/8']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000010', 2) on conflict (question_id) do nothing;
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, eligibility, previous_id, lab_id, lab_goal, lab_unit, lab_tries) values ('50ade300-0013-4000-8000-000000000002', 'Supademy Science Challenge: Lab round', 'Science', 'lab', 'Use the pendulum lab to find one number.', 'Work out your answer, test it in the lab and send the number. You have three tries.', '#101A3A', day0 + interval '22 days', day0 + interval '29 days', null, 'public', true, 'published', adm, 1, 3, 'Students of any school, and learners without a school.', '50ade300-0013-4000-8000-000000000001', 'pendulum-energy', 'Find the length of string that makes one full swing take 2.0 seconds on Earth. Use a small angle.', 'm', 3) on conflict (id) do nothing;
  insert into public.competition_lab_keys (competition_id, target, tolerance) values ('50ade300-0013-4000-8000-000000000002', 1.0, 0.05) on conflict (competition_id) do nothing;
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, eligibility, previous_id, lab_id, lab_goal, lab_unit, lab_tries) values ('50ade300-0013-4000-8000-000000000003', 'Supademy Science Challenge: Project round', 'Science', 'project', 'Build or explain something that solves a problem around you, and share a link to it.', 'Use at least one idea from science or maths. It can be a model, a poster, a short video, a program or an experiment. Say what you tried, what happened and what you would change.', '#101A3A', day0 + interval '30 days', day0 + interval '44 days', null, 'public', true, 'published', adm, 1, 3, 'Students of any school, and learners without a school.', '50ade300-0013-4000-8000-000000000002', '', '', '', 3) on conflict (id) do nothing;
  if not exists (select 1 from public.competition_criteria where competition_id = '50ade300-0013-4000-8000-000000000003') then
    insert into public.competition_criteria (competition_id, position, name, details, points) values ('50ade300-0013-4000-8000-000000000003', 1, 'Idea', 'Does it answer a real problem?', 10);
    insert into public.competition_criteria (competition_id, position, name, details, points) values ('50ade300-0013-4000-8000-000000000003', 2, 'Science', 'Is the science or maths correct and explained?', 10);
    insert into public.competition_criteria (competition_id, position, name, details, points) values ('50ade300-0013-4000-8000-000000000003', 3, 'Testing', 'Was it tried, measured and improved?', 10);
    insert into public.competition_criteria (competition_id, position, name, details, points) values ('50ade300-0013-4000-8000-000000000003', 4, 'Presentation', 'Is it easy to follow?', 5);
  end if;
  insert into public.competition_prizes (competition_id, place, title) values ('50ade300-0013-4000-8000-000000000001', 1, 'Gold badge and a Supademy certificate') on conflict (competition_id, place) do nothing;
  insert into public.competition_prizes (competition_id, place, title) values ('50ade300-0013-4000-8000-000000000001', 2, 'Silver badge and a Supademy certificate') on conflict (competition_id, place) do nothing;
  insert into public.competition_prizes (competition_id, place, title) values ('50ade300-0013-4000-8000-000000000001', 3, 'Bronze badge and a Supademy certificate') on conflict (competition_id, place) do nothing;
  insert into public.competitions (id, title, subject, kind, summary, details, color, starts_at, ends_at, minutes, visibility, for_schools, status, created_by, team_min, team_max, eligibility) values ('50ade300-0013-4000-8000-000000000009', 'Supademy Maths Sprint', 'Mathematics', 'quiz', 'Eight quick questions in ten minutes. For one person.', 'Keep paper and a pen next to you. The questions come in a different order for each person.', '#7c3aed', day0 + interval '0 days', day0 + interval '30 days', 10, 'public', true, 'published', adm, 1, 1, 'Everyone.') on conflict (id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000101', '50ade300-0013-4000-8000-000000000009', 1, 'What is 15% of 200?', array['15', '20', '30', '35']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000101', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000102', '50ade300-0013-4000-8000-000000000009', 2, 'What is 3/4 as a decimal?', array['0.34', '0.43', '0.75', '1.33']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000102', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000103', '50ade300-0013-4000-8000-000000000009', 3, 'What is the next number: 2, 6, 18, 54, …?', array['72', '108', '162', '216']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000103', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000104', '50ade300-0013-4000-8000-000000000009', 4, 'What is the area of a triangle with base 10 cm and height 6 cm?', array['16 cm²', '30 cm²', '60 cm²', '120 cm²']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000104', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000105', '50ade300-0013-4000-8000-000000000009', 5, 'Which number is prime?', array['21', '27', '29', '33']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000105', 2) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000106', '50ade300-0013-4000-8000-000000000009', 6, 'A price rises from 80 birr to 100 birr. What is the increase in per cent?', array['20%', '25%', '80%', '125%']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000106', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000107', '50ade300-0013-4000-8000-000000000009', 7, 'What is the average of 4, 8 and 12?', array['6', '8', '12', '24']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000107', 1) on conflict (question_id) do nothing;
  insert into public.competition_questions (id, competition_id, position, prompt, options, points) values ('50ade300-0014-4000-8000-000000000108', '50ade300-0013-4000-8000-000000000009', 8, 'What is 2³ × 2²?', array['10', '12', '32', '64']::text[], 1) on conflict (id) do nothing;
  insert into public.competition_keys (question_id, correct) values ('50ade300-0014-4000-8000-000000000108', 2) on conflict (question_id) do nothing;
  -- news
  insert into public.news (id, tag, title, body, link, link_text, created_by, school_id) values ('50ade300-0012-4000-8000-000000000001', 'News', 'Five free courses are open', 'How to use Supademy, physics, chemistry, biology and maths. Each lesson is short, and most have a lab you can try at once.', '#my/academy', 'Open the courses', adm, null) on conflict (id) do nothing;
  insert into public.news (id, tag, title, body, link, link_text, created_by, school_id) values ('50ade300-0012-4000-8000-000000000002', 'Event', 'The Supademy Science Challenge has started', 'A quiz, a lab challenge and a project. Everyone may take part, alone or in a team of up to three.', '#competitions', 'See the challenge', adm, null) on conflict (id) do nothing;
  -- the team's tutor page: only for an account that exists, and it is listed only after the usual checks in Admin → Tutors
  if tut is not null then
  insert into public.tutor_profiles (user_id, headline, bio, subjects, grades, languages, online, in_person) values (tut, 'The Supademy team: physics, chemistry and maths, grades 7 to 12', 'This page belongs to the Supademy team, not to one person. Ask us for help with a lesson, a lab or an exam topic. We answer in writing and can plan an online session with you.

For students under 18, a parent or guardian must agree first.', array['Physics', 'Chemistry', 'Mathematics']::text[], array['Grade 7', 'Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12']::text[], array['English', 'Amharic']::text[], true, false) on conflict (user_id) do nothing;
  update public.tutor_profiles set headline = 'The Supademy team: physics, chemistry and maths, grades 7 to 12', bio = 'This page belongs to the Supademy team, not to one person. Ask us for help with a lesson, a lab or an exam topic. We answer in writing and can plan an online session with you.

For students under 18, a parent or guardian must agree first.', subjects = array['Physics', 'Chemistry', 'Mathematics']::text[], grades = array['Grade 7', 'Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12']::text[], languages = array['English', 'Amharic']::text[] where user_id = tut and headline = '' and bio = '';
  insert into public.courses (id, title, subject_id, grade, description, color, published, position, created_by, school_id, tutor_id, instructor_id, instant) values ('50ade300-0001-4000-8000-000000000006', 'Solve any word problem', 'math', 'Grade 7–10', 'Three short lessons with one method that works for almost every word problem. Free.', '#0f766e', public.tutor_is_open(tut), 6, tut, null, tut, tut, true) on conflict (id) do nothing;
  insert into public.course_units (id, course_id, position, title, summary) values ('50ade300-0002-4000-8000-000000000006', '50ade300-0001-4000-8000-000000000006', 1, 'Lessons', '') on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000601', '50ade300-0001-4000-8000-000000000006', '50ade300-0002-4000-8000-000000000006', 1, 'lesson', 'Read it twice, draw it once', 'Most mistakes in word problems happen before the calculation starts.

## The method
1. Read the problem once to understand the story.
2. Read it again and write down every number with its unit.
3. Write what you must find, with a question mark.
4. Draw a simple picture.

## Try it
“A farmer walks 6 km to the market in 1.5 hours and comes back in 1 hour. What is the average speed for the whole trip?”

Write the list and draw the picture. Do not calculate yet.', '- Read twice before you calculate
- Write each number with its unit
- A small drawing helps', '', 10, null, true) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000602', '50ade300-0001-4000-8000-000000000006', '50ade300-0002-4000-8000-000000000006', 2, 'lesson', 'Turn words into maths', 'Some words nearly always mean the same thing.
- “altogether”, “in total”: add
- “left”, “fewer”: subtract
- “each”, “per”, “of”: often multiply or divide

## The farmer again
1. Total distance: 6 + 6 = 12 km
2. Total time: 1.5 + 1 = 2.5 hours
3. Average speed: 12 ÷ 2.5 = **4.8 km/h**

The average of 4 km/h and 6 km/h would be 5 km/h. That is wrong here, because the farmer walked for a longer time at the slower speed.', '- Look for words that show the operation
- Average speed = total distance ÷ total time
- Do not average two speeds', '', 12, null, false) on conflict (id) do nothing;
  insert into public.lessons (id, course_id, unit_id, position, kind, title, body, takeaways, lab_id, minutes, exam_id, free_preview) values ('50ade300-0003-4000-8000-000000000603', '50ade300-0001-4000-8000-000000000006', '50ade300-0002-4000-8000-000000000006', 3, 'lesson', 'Check your answer', 'Before you move on, ask three questions.
1. **Is the unit right?** A speed cannot be in kilometres.
2. **Is the size sensible?** Nobody walks at 48 km/h.
3. **Does it fit the story?** Put the answer back into the problem.

## Practice
A water tank holds 500 litres. A tap fills 20 litres each minute, and 5 litres leak out each minute. How long does it take to fill the empty tank?

Each minute the tank gains 15 litres, so it takes 500 ÷ 15 ≈ 33.3 minutes. Check: 33.3 × 15 ≈ 500. Good.', '- Check the unit, the size and the story
- Put your answer back into the problem', '', 8, null, false) on conflict (id) do nothing;
  update public.courses set published = true where id = '50ade300-0001-4000-8000-000000000006' and not published and public.tutor_is_open(tut);   -- a second run, after the page was approved
  end if;
end $supademy$;
commit;

-- The last result must say 13: five courses, four tests and four competition rounds.
select (select count(*) from public.courses where id in ('50ade300-0001-4000-8000-000000000001', '50ade300-0001-4000-8000-000000000002', '50ade300-0001-4000-8000-000000000003', '50ade300-0001-4000-8000-000000000004', '50ade300-0001-4000-8000-000000000005')) + (select count(*) from public.exams where id in ('50ade300-0004-4000-8000-000000000002', '50ade300-0004-4000-8000-000000000003', '50ade300-0004-4000-8000-000000000004', '50ade300-0004-4000-8000-000000000005')) + (select count(*) from public.competitions where id in ('50ade300-0013-4000-8000-000000000001', '50ade300-0013-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000009')) as "must be 13";
