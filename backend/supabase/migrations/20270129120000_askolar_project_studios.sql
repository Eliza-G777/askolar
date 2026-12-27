-- Askolar: the four project studios for advanced students.
--   * a new biology lab, the investigation studio
--   * the circuit, design and chemistry studios have new names and descriptions, because they now do more
-- An admin's own title, description, place or "hidden" is never changed. No tables, functions or policies change. Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch)
select 'bio-studio', 'biology', 'builtin', 'Investigation studio: design an experiment and analyse it', 'Grade 10–12',
  'Work the way a biologist does. Choose a living system, pick the one thing you will change and what you will hold still, decide how many levels and how many repeats, then run it. The studio gives you raw data with the variation life really has, means with error bars, a line of best fit and a t-test that says whether a difference is real. Save the design and download the data for your project.', 1, 'Investigations'
where exists (select 1 from public.subjects where id = 'biology')
on conflict (id) do nothing;
update public.labs set title = 'Electronics bench: design and test a circuit' where id = 'circuit-studio' and title in ('Circuit designer studio');
update public.labs set blurb = 'Design and test a real circuit: batteries and a signal generator, resistors and a potentiometer, capacitors, coils, diodes, LEDs, transistors, switches and meters. Wire them on the grid, watch every current and voltage, put a probe on the oscilloscope and export the netlist. Save it as a project.'
  where id = 'circuit-studio' and blurb in ('Design your own circuit like an engineer: place batteries, resistors, bulbs, LEDs, switches and meters on a breadboard grid, wire them, and see every current and voltage. Save it as a project.');
update public.labs set title = 'Engineering design studio: design a part in 3D' where id = 'cad-studio' and title in ('Mini CAD: design a 3D part');
update public.labs set blurb = 'Design a real part: boxes, cylinders, sketches you extrude and profiles you turn on a wheel; cut holes; repeat a feature in a line or round a circle; mirror it. Get its mass, centre of mass, a bill of materials and a strength check, then an engineering drawing and an STL file to print.'
  where id = 'cad-studio' and blurb in ('Build a part from boxes, cylinders and extruded sketches, turn it in 3D, choose a material and get its volume and mass. Save it as a project.');
update public.labs set title = 'Synthesis studio: plan a route and work out the amounts' where id = 'molecule-studio' and title in ('Hydrocarbon and reaction builder');
update public.labs set blurb = 'Build chains and rings, alkenes, alkynes, alcohols and acids; get the IUPAC name, formula and mass. Then work like a chemist: follow a reaction to its product, build a synthesis route step by step, and work out the amounts — moles, the limiting reagent, the yield you could get and the atom economy. Save the route as a project and download the lab plan.'
  where id = 'molecule-studio' and blurb in ('Build alkanes, alkenes and alkynes with branches and halogens. Get the name, formula and mass, then brainstorm reactions: combustion, addition and substitution, balanced for you.', 'Build chains and rings (cyclohexane), alkenes, alkynes, alcohols and carboxylic acids, with branches and halogens. Get the IUPAC name, formula and mass, then brainstorm reactions, balanced for you.');
