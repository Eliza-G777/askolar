-- Supademy: three built-in labs that were on the site's own list but never in the database's, so the live Labs page did not show them.
--   machines-lab        lever, pulleys, gears and engine
--   electricity-maker   magnet, dam and power line
--   geometry-hands      triangles, circles and heights
-- Only adds the rows to the public list of labs. An admin who has already added, renamed or hidden one keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('machines-lab', 'physics', 'builtin', 'Machine workshop: lever, pulleys, gears and engine', 'Grade 9–12', 'Lift a rock with a plank, haul a sack of teff up to the loft, crank gears with your hand, then turn an engine through its four strokes and watch the pressure.', 13, 'Mechanics'),
  ('electricity-maker', 'physics', 'builtin', 'Make electricity: magnet, dam and power line', 'Grade 10–12', 'Push a magnet through a coil with your own hand and light a bulb. Then open the gate of a dam to give a village 220 volts, and send the power to a town without losing it on the way.', 9, 'Electricity'),
  ('geometry-hands', 'math', 'builtin', 'Geometry by hand: triangles, circles and heights', 'Grade 9–10', 'Tear the corners off a triangle and see why they make 180°. Watch c² turn into a² + b², slide points round a circle to find its rules, then measure the stele at Aksum without climbing it.', 4, 'Geometry')
on conflict (id) do nothing;
