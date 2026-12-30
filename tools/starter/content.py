"""Supademy's own starter content: what a new visitor finds on the first day. Real lessons, tests and a competition, all by Supademy.
Nothing here is an invented person, school, review, score or prize. tools/starter/build.py turns it into SQL.
A lesson: (title, lab id, minutes, body, takeaways). A test question: (question, options, number of the right option from 0)."""

COURSES = [
 dict(key='1', title='Start here: how to use Supademy', subject='', grade='', color='#101A3A',
  about='Four short lessons for your first day: open a lab, study a lesson, get help, and learn in a way that lasts.',
  lessons=[
   ('Your first lab in five minutes', 'pendulum-energy', 5, '''A lab on Supademy is something you do, not something you watch.

## Try it now
1. Open the pendulum lab under this lesson.
2. Drag the ball to one side and let go.
3. Make the string longer. Does one swing take more time or less?
4. Now change only the mass. What happens to the time?

## What you just did
You changed one thing, kept the rest the same, and looked at the result. That is how every fair experiment works.

Each lab also has **Missions**. They are small goals, and the lab checks them for you.''',
    '- Change one thing at a time\n- Say what you expect before you try\n- Missions check your work for you'),
   ('Lessons, tests and your progress', '', 5, '''A course is a short list of lessons. Most lessons have a lab, and most courses end with a practice test.

## How to study a lesson
- Read the text once, without stopping.
- Open the lab and test what you read.
- Close the lesson and say the main idea in your own words.
- Mark the lesson as done. Your progress is kept in your account.

## Practice tests
You may take the practice tests in these courses as many times as you like. A wrong answer is useful: it shows you what to read again.''',
    '- Read, try, then say it in your own words\n- Practice tests can be repeated\n- A wrong answer shows what to read next'),
   ('Where to get help', '', 5, '''Everyone gets stuck. Ask early, and say what you have already tried.

- **Your class:** ask your teacher or write under a class post.
- **The Supademy Club:** ask other learners a question.
- **A tutor:** on the Tutors page you can describe what you need. Tutors are checked before they are listed.

## Stay safe
- Do not write phone numbers, addresses or passwords in public places.
- If you are under 18, a parent or guardian must agree before you work with a tutor.
- If a message makes you uncomfortable, report it and tell an adult you trust.''',
    '- Say what you tried when you ask\n- Never share a password\n- Report anything that feels wrong'),
   ('Learn it so that it stays', '', 8, '''Reading the same page five times feels like learning, but most of it is soon forgotten. Two habits work better.

## 1. Test yourself
Close the book and write down everything you remember. Then open it and look for what you missed.

## 2. Leave a gap
Study a topic today, again after two days, and again after a week. Three short visits beat one long night.

## A simple week
- Monday: learn a new lesson and try the lab
- Wednesday: write what you remember, then check
- Saturday: take the practice test

Sleep matters too. Your brain keeps working on what you learned while you rest.''',
    '- Test yourself instead of reading again\n- Come back after a few days\n- Sleep is part of studying'),
  ]),
 dict(key='2', title='Motion, forces and energy', subject='physics', grade='Grade 9–10', color='#1d4ed8',
  about='From speed to energy in five lessons. Each idea comes with a worked example and a lab where you can test it.',
  lessons=[
   ('Speed, velocity and acceleration', 'projectile-motion', 20, '''**Speed** says how fast something moves. **Velocity** says how fast and in which direction. **Acceleration** says how quickly the velocity changes.

## The formulas
- speed = distance ÷ time
- acceleration = change in velocity ÷ time

## A worked example
A bus speeds up from 4 m/s to 16 m/s in 6 s.
1. Change in velocity: 16 − 4 = 12 m/s
2. Divide by the time: 12 ÷ 6 = 2
3. Add the unit: the acceleration is **2 m/s²**

## Think about it
A runner goes once around a 400 m track in 80 s and stops where they began. The average speed is 5 m/s. The average velocity is zero, because the runner ended at the starting point.''',
    '- Speed = distance ÷ time\n- Velocity has a direction\n- Acceleration is measured in m/s²'),
   ('Forces and Newton’s second law', 'forces-motion', 25, '''A force is a push or a pull, measured in newtons (N). When the forces on an object balance, its velocity does not change. When they do not balance, it accelerates.

## Newton’s second law
**F = m × a**, where F is the net force: what is left after all the forces are added.

## A worked example
You push a 20 kg box with 100 N on a wooden floor. Friction pulls back with 58.8 N.
1. Net force: 100 − 58.8 = 41.2 N
2. a = F ÷ m = 41.2 ÷ 20
3. The acceleration is about **2.1 m/s²**

## In the lab
Choose the wooden floor and set the push to 100 N and the mass to 20 kg. Do you get the same answer? Now find the largest push that does not move the box.''',
    '- Balanced forces: the velocity stays the same\n- F = m × a uses the net force\n- Friction acts against the motion'),
   ('Throwing things: projectile motion', 'projectile-motion', 25, '''A ball that is thrown moves in two ways at once. Sideways it keeps a steady speed. Up and down, gravity changes its speed by 9.8 m/s every second. Together they make a curve called a parabola.

## In the lab
1. Turn air resistance off.
2. Launch at 30°, 45° and 60° with the same speed and record how far the ball goes.
3. Which angle goes farthest? Which two land in the same place?
4. Turn air resistance on and try again.

## What you should find
Without air, 45° goes farthest from level ground, and 30° and 60° land at the same distance. With air, the best angle is a little lower than 45°.''',
    '- Sideways speed stays the same without air\n- Gravity changes only the up and down speed\n- 45° goes farthest without air, on level ground'),
   ('Work, energy and power', 'pendulum-energy', 20, '''**Work** is done when a force moves something: work = force × distance. It is measured in joules (J).

**Energy** is the ability to do work. Two kinds you can calculate:
- Kinetic energy (moving): ½ × m × v²
- Potential energy (lifted): m × g × h

**Power** is how quickly work is done: power = work ÷ time, in watts (W).

## A worked example
A 50 kg student climbs stairs that are 3 m high in 6 s.
1. Work = m × g × h = 50 × 9.8 × 3 = 1,470 J
2. Power = 1,470 ÷ 6 = **245 W**

## In the lab
Watch the energy bars while the pendulum swings. At the top, almost all the energy is potential. At the bottom, it is kinetic. The total stays the same when there is no air resistance.''',
    '- Work = force × distance\n- Energy changes form but is not lost\n- Power = work ÷ time'),
   ('Simple machines', 'machines-lab', 20, '''A machine lets you use a smaller force. You pay for it with distance: you must push or pull farther.

## The lever
A lever balances when force × distance is the same on both sides of the pivot.

A 200 kg stone weighs 200 × 9.8 = 1,960 N. It sits 0.5 m from the pivot, and you push 2.5 m from the pivot.
1. 1,960 × 0.5 = 980
2. 980 ÷ 2.5 = **392 N**

You lift the stone with a fifth of its weight, but your hand moves five times as far as the stone.

## In the lab
Move the pivot closer to the stone and watch how the push you need changes. Then try the pulleys.''',
    '- A machine swaps force for distance\n- Lever: force × distance is equal on both sides\n- Pulleys share the weight between ropes'),
  ],
  work=('Physics around you', 10, '''Write your answers with units and show your working.
1. A minibus covers 90 km in 1.5 hours. What is its average speed in km/h and in m/s? (3)
2. A 1,200 kg car speeds up at 1.5 m/s². What net force does it need? (2)
3. Find one lever at home or at school. Draw it, and mark the pivot, the load and your push. (3)
4. Why does a loaded truck need more distance to stop than an empty one? (2)'''),
  test=[
   ('What is the unit of force?', ['Joule', 'Newton', 'Watt', 'Metre'], 1),
   ('A cyclist travels 120 m in 20 s. What is the average speed?', ['4 m/s', '6 m/s', '100 m/s', '140 m/s'], 1),
   ('Which quantity has a direction?', ['Speed', 'Mass', 'Velocity', 'Time'], 2),
   ('A net force of 30 N acts on a 10 kg box. What is its acceleration?', ['0.3 m/s²', '3 m/s²', '20 m/s²', '300 m/s²'], 1),
   ('The forces on a moving object are balanced. What does it do?', ['It stops at once', 'It speeds up', 'It keeps the same velocity', 'It turns around'], 2),
   ('How much work is done when a force of 20 N moves a box 5 m in the direction of the force?', ['4 J', '15 J', '25 J', '100 J'], 3),
   ('Where does a swinging pendulum have the most kinetic energy?', ['At the highest point', 'At the lowest point', 'Halfway up', 'It is the same everywhere'], 1),
   ('A lever lets you lift a stone with less force. What must be larger?', ['The mass of the stone', 'The distance you move your end', 'The energy of the stone', 'The friction'], 1),
  ]),
 dict(key='3', title='Reactions, acids and bases', subject='chemistry', grade='Grade 9–10', color='#0f766e',
  about='Balance equations, mix chemicals safely on the screen, and find out what pH really tells you.',
  lessons=[
   ('Balancing chemical equations', 'balance-equations', 20, '''In a chemical reaction atoms are not made or destroyed. They only change partners. So both sides of an equation must have the same number of each atom.

## A worked example: hydrogen burns
H₂ + O₂ → H₂O
1. Oxygen: 2 on the left, 1 on the right. Put a 2 in front of H₂O.
2. Hydrogen: now 4 on the right, 2 on the left. Put a 2 in front of H₂.
3. Check: 4 H and 2 O on both sides.

**2H₂ + O₂ → 2H₂O**

## Two rules
- Change only the numbers in front. Never change the small numbers inside a formula, because that makes a different substance.
- Leave an element that stands alone until the end.''',
    '- Atoms are never lost in a reaction\n- Change only the numbers in front\n- Always check every atom at the end'),
   ('Signs of a chemical reaction', 'reaction-mixer', 20, '''How do you know that something new has been made? Look for these signs:
- bubbles of a gas
- a solid that appears in a clear liquid (a **precipitate**)
- a change of colour
- heat given out or taken in

## In the lab
1. Mix vinegar and baking soda. The gas is carbon dioxide.
2. Mix silver nitrate and salt water. The white solid is silver chloride.
3. Put zinc in hydrochloric acid. The gas is hydrogen.

## Stay safe
The screen is a safe place to mix anything. In a real laboratory, wear goggles, never taste a chemical, and only mix what your teacher tells you to.''',
    '- Gas, solid, colour and heat are signs\n- A precipitate is a solid formed in a liquid\n- Never mix real chemicals without a teacher'),
   ('What makes a reaction fast?', 'collision-theory', 20, '''Particles react only when they collide with enough energy. Anything that gives more good collisions makes the reaction faster.

- **Higher temperature:** particles move faster and hit harder.
- **Higher concentration:** there are more particles, so they meet more often.
- **Smaller pieces:** more surface can be reached.
- **A catalyst:** the reaction needs less energy to start. The catalyst is not used up.

## In the lab
Run the reaction cold, then hot, and keep the other settings the same. Compare the two lines on the graph. Then put the temperature back and add the catalyst.

## At home
Food spoils more slowly in a refrigerator, because the cold slows the reactions inside it.''',
    '- Particles must collide with enough energy\n- Heat, concentration and surface speed it up\n- A catalyst is not used up'),
   ('The pH scale', 'ph-scale', 15, '''pH tells you how acidic or basic a solution is. The scale usually runs from 0 to 14.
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

Use the lab to find where tomato, coffee and stomach acid belong.''',
    '- Below 7 is acid, above 7 is base\n- One step means ten times\n- Pure water is neutral, pH 7'),
   ('Neutralisation and titration', 'titration-lab', 25, '''When an acid and a base react, they make a salt and water. This is **neutralisation**:

HCl + NaOH → NaCl + H₂O

## Finding an unknown acid
In a titration you add a base, drop by drop, until the acid is just used up. An indicator changes colour at that moment.

## A worked example
25.0 mL of HCl needs 20.0 mL of 0.100 M NaOH.
1. Moles of NaOH: 0.0200 L × 0.100 = 0.00200 mol
2. One HCl reacts with one NaOH, so there were 0.00200 mol of HCl
3. Concentration: 0.00200 ÷ 0.0250 = **0.0800 M**

## In the lab
Add the base quickly at first, then drop by drop near the end. One drop too many and you must start again.''',
    '- Acid + base → salt + water\n- The indicator shows when to stop\n- moles = concentration × volume in litres'),
  ],
  work=('Chemistry in the kitchen', 10, '''Do not mix cleaning products or taste chemicals for this task.
1. Balance: Mg + O₂ → MgO. (2)
2. Name one acid and one base that you can find at home. (2)
3. Tea with lemon changes colour. Which sign of a reaction is this, and what does the lemon do? (3)
4. Why does chopped wood burn faster than one big log? Use the word surface. (3)'''),
  test=[
   ('Which equation is balanced?', ['H₂ + O₂ → H₂O', '2H₂ + O₂ → 2H₂O', 'H₂ + O₂ → 2H₂O', '2H₂ + 2O₂ → 2H₂O'], 1),
   ('What may you change when you balance an equation?', ['The small numbers inside a formula', 'The numbers in front of a formula', 'The symbols', 'The arrow'], 1),
   ('Vinegar and baking soda make bubbles. Which gas is it?', ['Oxygen', 'Hydrogen', 'Carbon dioxide', 'Nitrogen'], 2),
   ('What is a precipitate?', ['A gas', 'A solid that forms in a liquid', 'A kind of acid', 'A flame'], 1),
   ('Why does heat make most reactions faster?', ['Particles become heavier', 'Particles move faster and hit harder', 'There are more atoms', 'The catalyst melts'], 1),
   ('A solution has pH 3. What is it?', ['An acid', 'A base', 'Neutral', 'Pure water'], 0),
   ('How many times more hydrogen ions does pH 2 have than pH 4?', ['2', '10', '20', '100'], 3),
   ('What do an acid and a base make when they neutralise each other?', ['Only a gas', 'A salt and water', 'A metal', 'Oxygen and water'], 1),
  ]),
 dict(key='4', title='From cells to a beating heart', subject='biology', grade='Grade 9–10', color='#15803d',
  about='Look inside a cell, see how things get in and out of it, and follow the oxygen from your lungs to your heart.',
  lessons=[
   ('Inside plant and animal cells', 'cell-explorer', 20, '''Every living thing is made of cells. Each part of a cell has a job.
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
Switch between the two cells. Close your eyes and name three parts that only the plant cell has.''',
    '- Each part of a cell has a job\n- Mitochondria release energy\n- Only plant cells have a wall and chloroplasts'),
   ('Getting in and out: diffusion', 'membrane-diffusion', 20, '''Particles move about all the time. They spread from where there are many to where there are few. This is **diffusion**, and it needs no energy from the cell.

A cell membrane is **partially permeable**: small molecules such as oxygen pass, large ones such as starch do not.

## Osmosis
Osmosis is the diffusion of water through such a membrane. Water moves from the weaker solution to the stronger one. That is why a slice of potato becomes soft in very salty water.

## In the lab
1. Let the particles spread and wait until both sides look the same. Do they stop moving?
2. Make the pores smaller. Which molecules can still pass?''',
    '- Diffusion goes from many to few\n- The membrane lets small molecules pass\n- Osmosis is the diffusion of water'),
   ('Enzymes: the workers of the cell', 'enzyme-lab', 25, '''An enzyme is a protein that speeds up one reaction. It has a special place, the **active site**, where only the right molecule fits, like a key in a lock.

## Heat and pH
- When it gets warmer, an enzyme works faster, up to a point.
- Most enzymes in the human body work best near 37 °C.
- When it gets too hot, the enzyme loses its shape and stops working. We say it is **denatured**.
- Each enzyme also has a pH it likes best. The enzyme pepsin works in the acid of your stomach.

## In the lab
Measure the bubbles at 10, 20, 30, 40, 50 and 60 °C, and keep the pH the same. Draw the graph. Why does it go up and then fall?''',
    '- An enzyme fits one kind of molecule\n- It works best at one temperature and pH\n- Too much heat destroys its shape'),
   ('The heart', 'heart-detail', 20, '''Your heart is a muscle with four chambers. The two **atria** at the top receive blood. The two **ventricles** at the bottom push it out.

## The path of the blood
1. Blood with little oxygen comes from the body to the right atrium.
2. The right ventricle sends it to the lungs, where it takes up oxygen.
3. It comes back to the left atrium.
4. The left ventricle pumps it to the whole body.

The wall of the left ventricle is the thickest, because it pushes blood the farthest. **Valves** stop the blood from flowing back.

## Try this
Count your pulse for 30 seconds and double it. Then run on the spot for one minute and count again. What changed, and why?''',
    '- Right side to the lungs, left side to the body\n- Valves stop blood from flowing back\n- Exercise makes the heart beat faster'),
   ('Breathing and gas exchange', 'breathing-lab', 20, '''When you breathe in, the **diaphragm** moves down and the ribs move up and out. The chest gets bigger, the pressure inside falls, and air flows in.

## In the air sacs
The lungs end in millions of tiny sacs called **alveoli**. Oxygen diffuses from the air into the blood, and carbon dioxide diffuses the other way. It works well because:
- the walls are only one cell thick
- together the sacs have a very large surface
- blood keeps flowing past them

## High up
On a high mountain such as Ras Dashen, the air is thinner, so each breath brings less oxygen. You breathe faster. After some weeks, the body makes more red blood cells.

Use the lab to compare sea level, Addis Ababa and Ras Dashen.''',
    '- The diaphragm moves down to draw air in\n- Gases move by diffusion in the alveoli\n- Thin air means less oxygen in each breath'),
  ],
  work=('Your pulse experiment', 10, '''Stop if you feel unwell. If you have a heart or breathing problem, measure someone else instead.
1. Measure your pulse at rest three times. Write the three numbers and their average. (3)
2. Walk quickly or run on the spot for one minute. Measure again at once, then after 1, 2 and 3 minutes. (3)
3. Draw a graph of pulse against time. (2)
4. Explain in two sentences why the pulse went up and came down again. (2)'''),
  test=[
   ('Which part of the cell holds the DNA?', ['The ribosome', 'The nucleus', 'The cell wall', 'The vacuole'], 1),
   ('Which part is found in plant cells but not in animal cells?', ['The nucleus', 'Mitochondria', 'Chloroplasts', 'Ribosomes'], 2),
   ('In which direction do particles diffuse?', ['From few to many', 'From many to few', 'Only upwards', 'They do not move'], 1),
   ('What is osmosis?', ['The movement of starch into a cell', 'The diffusion of water through a partially permeable membrane', 'The making of sugar with light', 'The breaking of food by enzymes'], 1),
   ('What happens to most human enzymes at 80 °C?', ['They work fastest', 'They lose their shape and stop working', 'They become living cells', 'Nothing'], 1),
   ('Which chamber pumps blood to the whole body?', ['The right atrium', 'The right ventricle', 'The left atrium', 'The left ventricle'], 3),
   ('What do the valves of the heart do?', ['Clean the blood', 'Stop blood from flowing back', 'Make red blood cells', 'Add oxygen'], 1),
   ('What does the diaphragm do when you breathe in?', ['It moves down', 'It moves up', 'It stops', 'It fills with air'], 0),
  ]),
 dict(key='5', title='Graphs, shapes and chance', subject='math', grade='Grade 9–11', color='#7c3aed',
  about='Four ideas you will use again and again: functions, right triangles, the unit circle and probability.',
  lessons=[
   ('Moving a graph', 'graph-transformer', 20, '''Take the curve y = x². Four numbers can change it: y = a(x − h)² + k.
- **h** moves it to the right
- **k** moves it up
- **a** stretches it. If a is negative, the curve turns upside down.

## A worked example
y = 2(x − 3)² + 1
1. The lowest point is where the bracket is zero: x = 3
2. There, y = 1
3. The lowest point is **(3, 1)**, and the curve is narrower than y = x²

## Careful
(x − 3) moves the curve to the **right**, not to the left. Try it in the lab and explain why.''',
    '- h moves right, k moves up\n- A negative a turns the curve over\n- The turning point is (h, k)'),
   ('Pythagoras and heights you cannot reach', 'geometry-hands', 25, '''In a right triangle, the square on the longest side equals the other two squares together: **a² + b² = c²**.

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

You can measure the height of a building or an obelisk the same way.''',
    '- a² + b² = c² only in a right triangle\n- tan = height ÷ distance\n- Do not forget the height of your eyes'),
   ('The unit circle', 'unit-circle', 20, '''Draw a circle with radius 1. A point goes around it. For every angle θ:
- cos θ is how far the point is to the side
- sin θ is how high it is

## Values worth knowing
- θ = 0°: cos = 1, sin = 0
- θ = 30°: sin = ½
- θ = 60°: cos = ½
- θ = 90°: cos = 0, sin = 1

By Pythagoras, sin²θ + cos²θ = 1 for every angle.

## In the lab
Let the point turn and watch the height draw a wave. That is where the sine wave comes from. For which angles is sin θ negative?''',
    '- cos is sideways, sin is height\n- sin²θ + cos²θ = 1\n- The turning height draws the sine wave'),
   ('What is the chance?', 'dice-probability', 20, '''Probability says how likely something is, from 0 (impossible) to 1 (certain).

**probability = results you want ÷ all equally likely results**

## Two dice
Two dice can fall in 6 × 6 = 36 ways. A total of 7 can happen in 6 ways: 1+6, 2+5, 3+4, 4+3, 5+2 and 6+1.

The chance is 6 ÷ 36 = 1/6, about **16.7%**.

## In the lab
1. Roll 10 times and count the sevens.
2. Roll 1,000 times. Is the result closer to 16.7%?

The more you roll, the closer you usually get. This is the law of large numbers. But dice have no memory: after three sevens in a row, the chance of the next one is still 1/6.''',
    '- Probability is between 0 and 1\n- Count the equally likely results\n- Many trials come close to the theory'),
  ],
  work=('Measure something tall', 10, '''Work with a friend, and do not climb anything.
1. Choose a tree, a pole or a building. Measure how far you stand from it. (2)
2. Measure the angle to its top. You can use a protractor, a thread and a small weight. (3)
3. Calculate the height and show your working. Add the height of your eyes. (3)
4. Stand somewhere else and measure again. How close are your two answers? (2)'''),
  test=[
   ('What is the lowest point of y = (x − 2)² + 5?', ['(2, 5)', '(−2, 5)', '(5, 2)', '(2, −5)'], 0),
   ('What does a negative a do to y = ax²?', ['Moves it left', 'Turns it upside down', 'Moves it down', 'Makes it a straight line'], 1),
   ('A right triangle has short sides 6 and 8. How long is the longest side?', ['7', '10', '14', '100'], 1),
   ('For which triangles is a² + b² = c² true?', ['All triangles', 'Right triangles', 'Only small triangles', 'Triangles with three equal sides'], 1),
   ('What is sin 90°?', ['0', '½', '1', '−1'], 2),
   ('What is sin²θ + cos²θ for every angle θ?', ['0', '1', '2', 'It depends on θ'], 1),
   ('You roll one die. What is the chance of an even number?', ['1/6', '1/3', '1/2', '2/3'], 2),
   ('Two dice are rolled. Which total is the most likely?', ['2', '6', '7', '12'], 2),
  ]),
]

# The members of a class see each other's full name and grade, so its code is a random one that the owner gives only to students they know.
CLASS = dict(name='Supademy Starter Class', subject='physics', grade='Grade 9–12', color='#101A3A',
 about='Three lab challenges that the computer marks at once. Join with the code from your teacher.',
 posts=[('announcement', 'Welcome to the class', '''Start with the three challenges. Each one gives you a problem and a lab to test your answer. You will see at once if you are right, and you can try again.

Be kind, and please do not write phone numbers or addresses here.''')],
 # title, lab, what to do, unit, points, answer, tolerance
 challenges=[
  ('Find the current', 'ohms-law', 'A 12 V battery is connected to a 4 Ω resistor. How large is the current in amperes? Use Ohm’s law first, then set the lab to 12 V and 4 Ω and read the ammeter.', 'A', 10, 3, 0.05),
  ('Push the box', 'forces-motion', 'You push a 20 kg box with 100 N on the wooden floor (friction number 0.3). What is its acceleration in m/s²? Use g = 9.8 m/s², and give two decimals. Then check it in the lab.', 'm/s²', 15, 2.06, 0.05),
  ('One metre of string', 'pendulum-energy', 'How many seconds does one full swing take for a pendulum with a 1 m string on Earth? Use a small angle, and give one decimal.', 's', 10, 2.0, 0.1),
 ])

CLUB = dict(slug='supademy-club', name='Supademy Club', name_am='የሱፓደሚ ክበብ',
 about='The club for everyone on Supademy. Ask a question, show what you made, and help someone else.',
 posts=[('announcement', 'Welcome to the Supademy Club', 'This is the place to ask, share and help. Tell us what you are learning and which lab you like best.\n\nThree rules: be kind, stay on the topic, and keep phone numbers and addresses private.', True, True),
  ('question', 'Which lab should we build next?', 'We are planning new labs. What is hard to understand from a book alone in your subject? Write the topic and your grade.', False, False)])

NEWS = [('News', 'Five free courses are open', 'How to use Supademy, physics, chemistry, biology and maths. Each lesson is short, and most have a lab you can try at once.', '#my/academy', 'Open the courses'),
 ('Event', 'The Supademy Science Challenge has started', 'A quiz, a lab challenge and a project. Everyone may take part, alone or in a team of up to three.', '#competitions', 'See the challenge')]

CUP = dict(title='Supademy Science Challenge', color='#101A3A',
 rounds=[
  dict(name='Quiz', kind='quiz', start=0, end=21, minutes=15, summary='Ten questions from physics, chemistry, biology and maths. Take part alone or in a team of up to three.',
   details='Round 1: a quiz with ten questions. You have 15 minutes from the moment you start, and Supademy marks it.\nRound 2: a lab challenge.\nRound 3: a project, judged with a rubric that everyone can read.\n\nPrepare with the free courses in physics, chemistry, biology and maths.'),
  dict(name='Lab round', kind='lab', start=22, end=29, minutes=None, summary='Use the pendulum lab to find one number.', details='Work out your answer, test it in the lab and send the number. You have three tries.',
   lab='pendulum-energy', goal='Find the length of string that makes one full swing take 2.0 seconds on Earth. Use a small angle.', unit='m', tries=3, target=1.0, tolerance=0.05),
  dict(name='Project round', kind='project', start=30, end=44, minutes=None, summary='Build or explain something that solves a problem around you, and share a link to it.',
   details='Use at least one idea from science or maths. It can be a model, a poster, a short video, a program or an experiment. Say what you tried, what happened and what you would change.'),
 ],
 prizes=[(1, 'Gold badge and a Supademy certificate'), (2, 'Silver badge and a Supademy certificate'), (3, 'Bronze badge and a Supademy certificate')],
 rubric=[('Idea', 'Does it answer a real problem?', 10), ('Science', 'Is the science or maths correct and explained?', 10), ('Testing', 'Was it tried, measured and improved?', 10), ('Presentation', 'Is it easy to follow?', 5)],
 quiz=[
  ('A car travels 150 km in 2 hours. What is its average speed?', ['50 km/h', '75 km/h', '148 km/h', '300 km/h'], 1),
  ('Which gas do plants take in to make sugar?', ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'], 2),
  ('What is the pH of pure water at room temperature?', ['0', '1', '7', '14'], 2),
  ('Solve 3x + 5 = 20.', ['x = 3', 'x = 5', 'x = 15', 'x = 25'], 1),
  ('Which part of a cell releases energy from food?', ['The mitochondria', 'The nucleus', 'The cell wall', 'The vacuole'], 0),
  ('A 6 V battery is connected to a 3 Ω resistor. What is the current?', ['0.5 A', '2 A', '9 A', '18 A'], 1),
  ('How many atoms are in one molecule of H₂O?', ['1', '2', '3', '4'], 2),
  ('A right triangle has short sides 3 and 4. How long is the longest side?', ['5', '6', '7', '12'], 0),
  ('Where does light travel fastest?', ['In water', 'In glass', 'In air', 'In a vacuum'], 3),
  ('Two coins are tossed. What is the chance that both show heads?', ['1/2', '1/3', '1/4', '1/8'], 2),
 ])
SPRINT = dict(title='Supademy Maths Sprint', color='#7c3aed', start=0, end=30, minutes=10, summary='Eight quick questions in ten minutes. For one person.',
 details='Keep paper and a pen next to you. The questions come in a different order for each person.',
 quiz=[
  ('What is 15% of 200?', ['15', '20', '30', '35'], 2),
  ('What is 3/4 as a decimal?', ['0.34', '0.43', '0.75', '1.33'], 2),
  ('What is the next number: 2, 6, 18, 54, …?', ['72', '108', '162', '216'], 2),
  ('What is the area of a triangle with base 10 cm and height 6 cm?', ['16 cm²', '30 cm²', '60 cm²', '120 cm²'], 1),
  ('Which number is prime?', ['21', '27', '29', '33'], 2),
  ('A price rises from 80 birr to 100 birr. What is the increase in per cent?', ['20%', '25%', '80%', '125%'], 1),
  ('What is the average of 4, 8 and 12?', ['6', '8', '12', '24'], 1),
  ('What is 2³ × 2²?', ['10', '12', '32', '64'], 2),
 ])

# Only for an account the owner makes: username supademy.tutor, signed up as a tutor. The profile still goes through the usual checks.
TUTOR = dict(username='supademy.tutor', headline='The Supademy team: physics, chemistry and maths, grades 7 to 12',
 bio='This page belongs to the Supademy team, not to one person. Ask us for help with a lesson, a lab or an exam topic. We answer in writing and can plan an online session with you.\n\nFor students under 18, a parent or guardian must agree first.',
 subjects=['Physics', 'Chemistry', 'Mathematics'], grades=['Grade 7', 'Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'], languages=['English', 'Amharic'],
 course=dict(key='6', title='Solve any word problem', subject='math', grade='Grade 7–10', color='#0f766e', about='Three short lessons with one method that works for almost every word problem. Free.',
  lessons=[
   ('Read it twice, draw it once', '', 10, '''Most mistakes in word problems happen before the calculation starts.

## The method
1. Read the problem once to understand the story.
2. Read it again and write down every number with its unit.
3. Write what you must find, with a question mark.
4. Draw a simple picture.

## Try it
“A farmer walks 6 km to the market in 1.5 hours and comes back in 1 hour. What is the average speed for the whole trip?”

Write the list and draw the picture. Do not calculate yet.''', '- Read twice before you calculate\n- Write each number with its unit\n- A small drawing helps'),
   ('Turn words into maths', '', 12, '''Some words nearly always mean the same thing.
- “altogether”, “in total”: add
- “left”, “fewer”: subtract
- “each”, “per”, “of”: often multiply or divide

## The farmer again
1. Total distance: 6 + 6 = 12 km
2. Total time: 1.5 + 1 = 2.5 hours
3. Average speed: 12 ÷ 2.5 = **4.8 km/h**

The average of 4 km/h and 6 km/h would be 5 km/h. That is wrong here, because the farmer walked for a longer time at the slower speed.''', '- Look for words that show the operation\n- Average speed = total distance ÷ total time\n- Do not average two speeds'),
   ('Check your answer', '', 8, '''Before you move on, ask three questions.
1. **Is the unit right?** A speed cannot be in kilometres.
2. **Is the size sensible?** Nobody walks at 48 km/h.
3. **Does it fit the story?** Put the answer back into the problem.

## Practice
A water tank holds 500 litres. A tap fills 20 litres each minute, and 5 litres leak out each minute. How long does it take to fill the empty tank?

Each minute the tank gains 15 litres, so it takes 500 ÷ 15 ≈ 33.3 minutes. Check: 33.3 × 15 ≈ 500. Good.''', '- Check the unit, the size and the story\n- Put your answer back into the problem'),
  ]))
