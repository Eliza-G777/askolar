// The public pages that have an address of their own: supademy.com/labs/, /labs/ohms-law/, /tutors/ and the rest.
// tools/build-web.mjs writes each one as a finished HTML file: all of its words are in the file, and it needs no script.
// Their titles and descriptions are in netlify/lib/site.mjs (the hand-written pages) and in LABS below (one for each lab).
// A lab's page is made from the lab's own lesson (assets/js/lab-lessons.js), so the two never say different things.
// Nothing here may come from the database: these pages are for everybody and hold nobody's name.

// lab id: [title, without the site's name; description]
export const LABS = {
  'breathing-lab': ['How breathing works: lungs simulation', 'Pull the diaphragm down and watch air rush in. See what altitude, exercise, asthma and smoking do to breathing in this free virtual biology lab.'],
  'cell-explorer': ['Animal and plant cells: interactive diagram', 'Click through the parts of an animal cell and a plant cell, learn what each one does, and test yourself with the labels off. Free Grade 9 biology lab.'],
  'dissection-lab': ['Human body in 3D: virtual dissection', 'Turn a living 3D body, switch its systems on, make it run, then dissect it organ by organ down to the cells. Free virtual anatomy lab, Grades 9 to 12.'],
  'enzyme-lab': ['Enzyme lab: temperature, pH, denaturation', 'Heat, cool and change the pH around catalase, count the oxygen bubbles and watch the enzyme lose its shape. A free virtual enzyme experiment.'],
  'genetics-lab': ['Punnett squares and DNA to protein', 'Transcribe DNA, translate it into a protein, then cross parents in Punnett squares and breed 1,000 offspring to test the ratio. Free genetics lab.'],
  'heart-detail': ['Inside the heart: chambers and blood flow', 'Follow one heartbeat in slow motion through four chambers and their valves, with the ECG beside it. Free interactive heart for Grades 10 to 12.'],
  'bio-studio': ['Design a biology experiment online', 'Choose a variable, set your repeats, run the experiment and use error bars and a t-test to see if the difference is real. Free biology investigation tool.'],
  'membrane-diffusion': ['Diffusion through a cell membrane', 'Watch small molecules slip through the pores of a membrane while big ones stay behind. Change pore size and temperature in this free simulation.'],
  'nerve-muscle': ['Reflexes, nerve signals and muscles', 'Touch a hot pot, time the reflex, then follow the signal along the nerve and into the muscle. A free virtual lab on the nervous system.'],
  'predator-prey': ['Predator and prey population simulation', 'Antelope eat grass, lions eat antelope. Change the birth rates and watch both populations rise and fall in this free ecology simulation.'],
  'balance-equations': ['Balancing chemical equations practice', 'Change the numbers in front of each formula until every atom is balanced, with a hint when you need one. Free chemistry practice for Grades 9 and 10.'],
  'collision-theory': ['Collision theory and reaction rates', 'See particles collide and react, then change the temperature, the concentration and the catalyst to compare the rates. Free chemistry simulation.'],
  'molecule-studio': ['Molecule builder and organic synthesis', 'Build organic molecules, get the IUPAC name, formula and mass, plan a synthesis route and work out yield and limiting reagent. Free chemistry tool.'],
  'ph-scale': ['pH scale and indicators virtual lab', 'Test coffee, vinegar, lemon juice, baking soda and bleach with universal indicator and place them on the pH scale. Free Grade 9 chemistry lab.'],
  'reaction-mixer': ['Virtual chemistry lab: mix chemicals', 'Mix vinegar with baking soda, an acid with a base, or zinc with acid, and see what happens and why. A safe, free virtual chemistry lab.'],
  'titration-lab': ['Acid–base titration virtual lab', 'Drip a base into an acid, watch the pH curve climb, hit the equivalence point and find an unknown concentration. Free titration simulation.'],
  'advanced-calculus': ['Volumes of revolution and Taylor series', 'Spin a curve into a solid, watch polynomials wrap round sin x term by term, and draw slope fields. Free advanced calculus lab.'],
  'applied-math': ['3D shapes, nets, statistics and vectors', 'Unfold solids into nets, run dice and coin experiments, fit a line to data and add vectors. Three free maths tools for Grades 9 to 12.'],
  'calculus-steps': ['Derivatives and integrals step by step', 'Type any function and take it apart one rule at a time: product rule, chain rule and integrals, with every step drawn. Free calculus lab.'],
  'calculus-motion': ['Tangents, areas and motion in calculus', 'Drag a tangent along a curve, fill the area with rectangles, and drive a car whose speed is a derivative. Free calculus simulation, Grades 11 and 12.'],
  'dice-probability': ['Two dice probability simulator', 'Roll two dice a thousand times and compare the totals with the theory. Why is 7 the most common? Free probability simulation for Grades 9 to 11.'],
  'geometry-hands': ['Circle theorems, triangles and Pythagoras', 'Tear the corners off a triangle, slide a point round a circle and measure the stele at Aksum without climbing it. Free geometry lab.'],
  'graph-transformer': ['Graph transformations with sliders', 'Stretch, flip and shift a graph with sliders and see what a, b, h and k do in y = a·f(b(x − h)) + k. Free maths lab for Grades 9 to 12.'],
  'math-studio': ['Derivative solver and gradient descent', 'Get the derivative of a function step by step, the area under it, and see gradient descent run downhill on a contour map. Free maths tool.'],
  'unit-circle': ['Unit circle and sine wave animation', 'Send a point round a circle of radius 1 and watch its height draw the sine wave. Free interactive unit circle for Grades 10 to 12.'],
  'cad-studio': ['Free online 3D design for students', 'Design a part from boxes, cylinders and sketches, check its mass and strength, then export an engineering drawing or an STL file to print.'],
  'circuit-builder': ['Series and parallel circuits simulation', 'Switch two bulbs between series and parallel and compare the current, the voltage and the brightness. Free Grade 9 and 10 circuit simulation.'],
  'circuit-studio': ['Circuit simulator with oscilloscope', 'Wire batteries, resistors, capacitors, diodes and transistors on a grid, then probe the circuit with an oscilloscope. A free electronics bench.'],
  'electricity-maker': ['Electromagnetic induction virtual lab', 'Push a magnet through a coil, run a dam to give a village 220 volts, and send the power to a town. Free lab on induction and transformers.'],
  'forces-motion': ['Forces and motion: F = ma simulation', 'Push a box with different forces, masses and floors, and see how friction and net force decide the acceleration. Free physics simulation.'],
  'machines-lab': ['Simple machines: lever, pulleys and gears', 'Lift a rock with a plank, haul a sack with pulleys, crank gears and turn a four-stroke engine by hand. Free virtual lab on simple machines.'],
  'ohms-law': ['Ohm’s law virtual lab', 'Take readings, plot current against voltage and find the resistance from the slope, like a real experiment. Free Ohm’s law lab for Grade 9.'],
  'optics-bench': ['Lenses, mirrors and prisms: ray diagrams', 'Move an object in front of a lens or a mirror and watch the rays find the image. Split light and find the critical angle. Free optics lab.'],
  'pendulum-energy': ['Pendulum lab: period and energy', 'Does a heavier pendulum swing faster? Time the swing, change mass and length, and watch the energy change. Free physics lab, Grades 10 to 12.'],
  'projectile-motion': ['Projectile motion simulation', 'Aim a cannon on Earth, the Moon or Mars, switch on air resistance and find the angle that goes furthest. Free projectile motion simulator.'],
};

// what a subject's page says before its labs. key: the subject's id; path: its address
export const SUBJECTS = {
  physics: { path: '/labs/physics/', name: 'Physics', title: 'Free physics simulations for Grades 9 to 12', description: 'Free physics labs that run in the browser: Ohm’s law, circuits, projectiles, forces, pendulums, optics, electricity and machines, for Grades 9 to 12.',
    h1: 'Physics labs you can run yourself', text: ['These labs cover electricity, motion, energy, light and machines. In each one you change something, take readings, plot them and work out the law, the way you would on a bench.',
      'Start with <a href="/labs/ohms-law/">Ohm’s law</a> if you are in Grade 9. It is short, and it shows how to record readings and draw the best straight line, which the other physics labs use too. The electronics bench and the engineering design studio are open-ended: you design something of your own and save it as a project.'] },
  chemistry: { path: '/labs/chemistry/', name: 'Chemistry', title: 'Free virtual chemistry lab, Grades 9 to 12', description: 'Mix chemicals, run a titration, test pH, balance equations and build molecules in a free virtual chemistry lab. No glassware and nothing to spill.',
    h1: 'A chemistry lab with nothing to spill', text: ['Many schools have too little glassware, or chemicals that are hard to replace. Here you can repeat an experiment as often as you like, and look closer than any microscope lets you: at the particles themselves.',
      'For Grade 9, begin with <a href="/labs/ph-scale/">pH and indicators</a> and <a href="/labs/balance-equations/">balancing equations</a>. For Grades 10 to 12, the <a href="/labs/titration-lab/">titration</a> has both strong and weak acids, and the synthesis studio plans a whole route with its yields.'] },
  biology: { path: '/labs/biology/', name: 'Biology', title: 'Free virtual biology labs, Grades 9 to 12', description: 'Explore a 3D human body, cells, the heart, breathing, nerves, enzymes and genetics in free virtual biology labs for Grades 9 to 12.',
    h1: 'Biology labs, from a cell to a whole body', text: ['See a cell, a beating heart and a whole human body in motion, and find out what each part does by changing something and watching what follows.',
      'The <a href="/labs/dissection-lab/">human body lab</a> is the largest: a body in 3D that breathes, runs and digests, which you can then dissect organ by organ. The <a href="/labs/bio-studio/">investigation studio</a> teaches how to design a fair experiment, with repeats and a test of whether a difference is real.'] },
  math: { path: '/labs/maths/', name: 'Mathematics', title: 'Free maths simulations: graphs to calculus', description: 'Move graphs with sliders, spin the unit circle, roll dice, prove circle theorems and take functions apart in free maths labs for Grades 9 to 12.',
    h1: 'Maths you can move with your hands', text: ['A formula is easier to believe when you have pushed it around. In these labs you drag points, move sliders and roll dice thousands of times, and see the rule appear.',
      'Grades 9 and 10 can start with <a href="/labs/geometry-hands/">geometry by hand</a> or <a href="/labs/graph-transformer/">graph transformations</a>. Grades 11 and 12 have four calculus labs, from the slope of a curve to volumes of revolution.'] },
};

const steps = list => `<ol class="steps">${list.map(([b, t]) => `<li><b>${b}</b> ${t}</li>`).join('')}</ol>`;
const list = items => `<ul>${items.map(x => `<li>${x}</li>`).join('')}</ul>`;
const facts = items => `<dl>${items.map(([b, t]) => `<dt>${b}</dt><dd>${t}</dd>`).join('')}</dl>`;

// The hand-written pages. h1, lead, open: [button, the app's page], then the text.
export const BODIES = {
  '/tutors/': { h1: 'Find a tutor in Ethiopia, online or at home', lead: 'Choose by subject, grade and how you want to learn. The Supademy team checks every tutor’s ID and calls a reference before families can see them.', open: ['Find a tutor', 'tutors'],
    html: `<h2>How it works</h2>${steps([['Find.', 'Look through the tutors by subject, grade, language and price, or ask all of them at once.'], ['Ask.', 'Send a request with the times that suit you. Students can ask for online lessons. Only a parent can ask for lessons in person.'],
      ['Agree.', 'When a tutor accepts, you write to each other on Supademy and agree on the details and the price.'], ['Review.', 'After the lessons, say how they went, so that other families can choose well.']])}
    <h2>How tutors are checked</h2><p>A member of the Supademy team sees the tutor’s Fayda ID in person and calls one reference. ID numbers are not stored. Every tutor also accepts a set of safety rules before being listed.</p>
    <h2>What keeps children safe</h2>${list(['A tutor sees nothing about a child until the child’s parent has approved the request.', 'A request names only an area, never a home address.', 'Messages stay on Supademy, where the team can read them if something is wrong.', 'Anybody can report a profile, and the team can pause a tutor at once.'])}
    <h2>What it costs</h2><p>Each tutor sets a price, and you see it before you agree. You pay the tutor directly. Some tutors also sell courses made of recorded lessons, which you can follow in your own time.</p>
    <h2>Teach on Supademy</h2><p>If you teach well, you can be listed too. Make a tutor account, write a short profile, and the team will meet you to check your ID. You decide when you are free, which requests to take and what to charge.</p><p><a href="/#signup-tutor">Start teaching</a>, or read <a href="/parents/">what parents can see and decide</a>.</p>` },
  '/compete/': { h1: 'Student competitions in every subject', lead: 'Quizzes that are marked at once and hackathons judged by people. Enter alone, in a team or for your school.', open: ['See the competitions', 'competitions'],
    html: `<h2>Two kinds of competition</h2>${facts([['Quizzes', 'You answer against the clock and see your result straight away. The answers stay on the server, so nobody can look them up in the page.'], ['Hackathons', 'You build or write something, alone or with a team, and hand it in before the deadline. Judges read the entries and score them.']])}
    <h2>How to enter</h2>${steps([['Make a free account.', 'You need one so that your result is yours.'], ['Choose a competition.', 'Each has its own page with the subject, the dates, the rules and any prizes.'], ['Take part.', 'Practise first in the <a href="/labs/">free labs</a>; many questions come from the same topics.'], ['See where you came.', 'Results go on a leaderboard, and your points count for your school too.']])}
    <h2>Certificates</h2><p>A certificate from Supademy carries a code. Anybody can type that code on the site and see whether the certificate is real.</p>
    <h2>For teachers</h2><p>Teachers can run a competition for their own school or open one to every school. Inside a class they can also set smaller challenges in a lab: find a value, finish a mission, or write a report.</p><p>See what else is there <a href="/schools/">for schools and teachers</a>.</p>` },
  '/books/': { h1: 'Ethiopian textbooks and exam guides, Grades 7 to 12', lead: 'One list of the official places to read student textbooks, teacher guides and national exam information, sorted by subject and grade.', open: ['Open the book list', 'books'],
    html: `<h2>What is in the list</h2>${facts([['Student textbooks', 'Mathematics, physics, chemistry, biology, information technology, technical drawing and English for the secondary grades, with mathematics and general science for Grades 7 and 8.'], ['Teacher guides', 'Guides for Grades 9 to 12 in mathematics, physics, chemistry, biology, information technology and technical drawing.'],
      ['National exams', 'The official pages about the Grade 12 and Grade 8 national exams.'], ['Free guides', 'Open textbooks and lessons from places such as OpenStax, LibreTexts and Khan Academy.']])}
    <h2>Where the books come from</h2><p>Most links lead to the Ministry of Education’s own sites, such as its eLearn portal, where you choose the subject and the grade. Supademy does not copy those books. It helps you find the right page without searching for it.</p>
    <h2>Read, then try it</h2><p>A chapter is easier to remember when you have seen it happen. After reading about electric current, take readings in the <a href="/labs/ohms-law/">Ohm’s law lab</a>. After cells, open the <a href="/labs/cell-explorer/">cell explorer</a>. Every lab says which grades it suits.</p>${list(['<a href="/labs/physics/">Physics labs</a>', '<a href="/labs/chemistry/">Chemistry labs</a>', '<a href="/labs/biology/">Biology labs</a>', '<a href="/labs/maths/">Maths labs</a>'])}` },
  '/schools/': { h1: 'One place for your school’s classes, marks and notices', lead: 'Every school on Supademy gets its own space, with its own page, teachers, students, classes, report cards and access for parents.', open: ['Add your school', 'signup-school'],
    html: `<h2>What each person gets</h2>${facts([['Students', 'Their classes, courses, assignments and exams, with marks, feedback and a calendar.'], ['Teachers', 'Classes that students join with a code, a question bank and exam builder, a gradebook, and marking in one list.'], ['School admins', 'Teachers, students and classes, attendance, report cards, notices and the school’s own page.'], ['Parents', 'Their own child’s marks, attendance and report cards. <a href="/parents/">What parents see</a>.']])}
    <h2>How to start</h2>${steps([['Make a school account.', 'You choose the school’s address, such as supademy.com/your-school.'], ['Add your teachers.', 'They join with the school’s teacher code.'], ['Make the classes.', 'Each class gets a code for its students.'], ['Teach.', 'Start with one class and one assignment, and add the rest when you are ready.']])}
    <h2>Exams and marks</h2><p>Exams can be timed and shuffled, and most questions are marked as soon as a student finishes. Teachers can also type in marks from tests on paper. The gradebook weighs them and puts the result on the report card.</p>
    <h2>Labs for schools without a lab</h2><p>The <a href="/labs/">virtual labs</a> are free, with or without a school account. A teacher can put one inside a lesson and ask for a lab report. A lab that has been opened once in the installed app also works without internet.</p>
    <h2>Languages</h2><p>The school’s space can be used in English, Amharic, Afaan Oromoo and Swahili, and each person chooses their own.</p><p>Read <a href="/how-it-works/">how Supademy works</a> for everyone else, or <a href="/privacy/">what is kept and who can see it</a>.</p>` },
  '/parents/': { h1: 'What parents can see and decide', lead: 'Link your child once, then follow marks, attendance and report cards from your own phone. A tutor needs your yes before teaching your child.', open: ['Make a parent account', 'signup-parent'],
    html: `<h2>Link your child</h2>${steps([['Get the family code.', 'Your child makes one on the page “My family”, or the school gives you a printed slip.'], ['Type it in your account.', 'You can link more than one child and switch between them.']])}
    <h2>What you can see</h2>${list(['Marks and report cards', 'Days present, late and absent', 'Assignments that are waiting or handed in', 'Notices from the school'])}
    <h2>What you decide</h2><p>When a child asks for a tutor, the request comes to you first. The tutor sees no name, no message and no contact until you agree. Lessons at home can only be arranged by a parent. People under 18 cannot pay on Supademy.</p>
    <h2>What other people see</h2><p>To other people on the site your child is a first name and an initial. The child’s teachers and the school’s staff see school work. Nobody’s home address is shown.</p>
    <h2>If something is wrong</h2><p>Every post and comment has a “Report” link, and so does every tutor’s profile. The answer comes to your notifications.</p><p>Read about <a href="/tutors/">how tutors are checked</a> and <a href="/privacy/">what Supademy keeps</a>.</p>` },
  '/how-it-works/': { h1: 'How Supademy works', lead: 'Use one part of it or all of it. The labs need no account; everything else starts with a free one.', open: ['Open Supademy', 'home'],
    html: `<h2>If you are a student</h2><p>Open any <a href="/labs/">lab</a> and try it. With an account your results are kept, you can join your class with the code your teacher gives you, and you can earn a certificate by finishing a subject’s labs and passing its exams.</p>
    <h2>If you teach</h2><p>Join your school with its teacher code, or teach on your own. Make a class, share its code, and set lessons, assignments, exams and labs. Marks go into one gradebook.</p>
    <h2>If you run a school</h2><p>Your school gets its own space and its own address. Add teachers, make classes, take attendance, send notices and print report cards. <a href="/schools/">More for schools</a>.</p>
    <h2>If you are a parent</h2><p>Link your child with a code to see marks and attendance, and decide about tutors. <a href="/parents/">More for parents</a>.</p>
    <h2>If you are learning on your own</h2><p>You don’t need a school. Use the labs, find <a href="/books/">textbooks</a>, enter <a href="/compete/">competitions</a> or ask a <a href="/tutors/">tutor</a>.</p>
    <h2>What is free</h2><p>The labs, the code playground and the competitions are free for everyone. Some tutors and courses ask for a fee, which you see before you agree.</p>
    <h2>Slow or costly internet</h2><p>You can install Supademy on a phone or a computer from the browser. Labs you have opened then work without internet. In the account settings, “Save data” keeps pictures and videos waiting until you tap them.</p>
    <h2>Languages</h2><p>English, Amharic, Afaan Oromoo and Swahili. The lessons inside the labs are in English, the language of science lessons from Grade 9.</p>` },
  '/about/': { h1: 'About Supademy', lead: 'One space where students learn by doing: virtual labs, projects, school classes, challenges and a safe learning community.', open: ['Open Supademy', 'home'],
    html: `<h2>Why it exists</h2><p>Many students read about experiments they never get to do. A lab needs a room, equipment and chemicals, and many schools go without. Supademy puts the experiment on the screen a student already has, and builds the rest of school life round it: classes, books, competitions, tutors and a way for parents to follow along.</p>
    <h2>What is here</h2>${list(['<a href="/labs/">Virtual labs</a> in physics, chemistry, biology and mathematics, free and without an account', '<a href="/schools/">A space for each school</a>, with classes, exams, marks and report cards', '<a href="/tutors/">Tutors</a> whose ID has been checked', '<a href="/compete/">Competitions</a> in every subject', '<a href="/books/">Textbooks and exam guides</a> for Ethiopian grades'])}
    <h2>Where it starts</h2><p>Supademy starts in Ethiopia. The labs are written for the Ethiopian grades, and their examples come from here: breathing on Ras Dashen, the stele at Aksum, teff on a pulley. The site can be used in English, Amharic, Afaan Oromoo and Swahili.</p>
    <h2>What we hold to</h2>${list(['Every lab is free for everyone.', 'A child is shown to others by first name and an initial.', 'We do not sell anybody’s information.'])}<p>Read <a href="/privacy/">the privacy page</a> or <a href="/how-it-works/">how it works</a>.</p>` },
};

const SHORT = [['/labs/', 'Labs'], ['/tutors/', 'Tutors'], ['/compete/', 'Compete'], ['/books/', 'Books'], ['/schools/', 'Schools'], ['/parents/', 'Parents']];
const FOOT = [...SHORT, ['/how-it-works/', 'How it works'], ['/about/', 'About'], ['/help/', 'Help'], ['/privacy/', 'Privacy']];

const CSS = `:root{--bg:#fff;--soft:#f3f5fb;--ink:#141b33;--dim:#4d5878;--line:#dce1ee;--link:#23379b;--navy:#101a3a;color-scheme:light}
@media(prefers-color-scheme:dark){:root{--bg:#0d142b;--soft:#162042;--ink:#e9edf9;--dim:#b2bcd8;--line:#2a3661;--link:#a9baff;color-scheme:dark}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.65 Inter,system-ui,sans-serif;overflow-wrap:break-word}
a{color:var(--link)}a:focus-visible{outline:3px solid #ffc533;outline-offset:2px;border-radius:4px}img{max-width:100%;height:auto}
.in{max-width:1080px;margin:0 auto;padding:0 20px}.bar{background:var(--navy)}.bar .in{display:flex;flex-wrap:wrap;align-items:center;gap:0 22px;padding-top:6px;padding-bottom:6px}
.bar a{color:#fff;text-decoration:none;min-height:44px;display:inline-flex;align-items:center;font-size:15.5px}.bar a:hover{text-decoration:underline}.bar .home{font-weight:700;font-size:19px;gap:8px;margin-right:auto}.bar nav{display:flex;flex-wrap:wrap;gap:0 20px}@media(max-width:560px){.bar nav{width:100%;justify-content:space-between;gap:0 8px}.bar nav a{font-size:14.5px}}
main.in{padding-top:44px;padding-bottom:56px}main.in:has(.crumb){padding-top:14px}.crumb{font-size:15px;color:var(--dim);margin:0 0 14px}.crumb a{display:inline-block;padding:8px 0}
h1{font-size:clamp(30px,5.4vw,46px);line-height:1.14;letter-spacing:-.022em;margin:0 0 16px;max-width:20ch;text-wrap:balance}h2{font-size:23px;line-height:1.3;letter-spacing:-.01em;margin:40px 0 10px}
.lead{font-size:19px;color:var(--dim);margin:0 0 24px;max-width:58ch}.text{max-width:68ch}.text li{margin:6px 0}
.top2{display:grid;gap:28px 48px;align-items:center}@media(min-width:820px){.top2{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}}.shot{display:block;width:100%;border-radius:14px;border:1px solid var(--line)}
.go{display:inline-flex;align-items:center;min-height:50px;padding:10px 24px;border-radius:12px;background:#ffc533;color:#101a3a;font-weight:700;text-decoration:none}.go:hover{background:#ffd363}.small{font-size:15px;color:var(--dim);margin:12px 0 0}
.steps{padding-left:1.4em}.steps li{padding-left:.3em}dl{margin:0}dt{font-weight:700;margin-top:14px}dd{margin:2px 0 0}
.ask{background:var(--soft);border-radius:14px;padding:4px 22px 14px;margin-top:36px}.ask h2{margin-top:18px}.ask ul{padding-left:1.2em}
.labs{list-style:none;margin:18px 0 0;padding:0;display:grid;gap:26px 24px;grid-template-columns:repeat(auto-fill,minmax(min(100%,290px),1fr))}.labs img{display:block;width:100%;border-radius:12px;border:1px solid var(--line)}.labs a{font-weight:700;display:inline-block;padding:10px 0 2px}.labs p{margin:0;font-size:15.5px;line-height:1.5;color:var(--dim)}
footer{border-top:1px solid var(--line);background:var(--soft);font-size:15.5px}footer .in{padding-top:22px;padding-bottom:30px}footer nav{display:flex;flex-wrap:wrap;gap:0 22px}footer nav a{min-height:44px;display:inline-flex;align-items:center}footer p{color:var(--dim);margin:12px 0 0}`;

/* Everything the build needs: given the labs, their lessons and the site's texts, the finished pages.
   -> [{ path, route, title, description, picture, pictureText, body, data }] ; `page` wraps a body in the frame. */
export const makePages = ({ BRAND, SITE, PAGES, sims, lessons, help, privacy, esc }) => {
  const labs = sims.filter(s => LABS[s.id]).map(s => ({ ...s, path: `/labs/${s.id}/`, on: SUBJECTS[s.subject] }));
  const missing = sims.filter(s => !LABS[s.id]).map(s => s.id), extra = Object.keys(LABS).filter(id => !sims.some(s => s.id === id));
  if (missing.length || extra.length) throw new Error(`apps/web/pages.mjs, LABS: ${missing.length ? 'no words for ' + missing.join(', ') : ''} ${extra.length ? 'no such lab: ' + extra.join(', ') : ''}`);
  const shot = (s, first) => `<picture><source srcset="/assets/img/labs/${s.id}-dark.webp" media="(prefers-color-scheme:dark)"><img${first ? ' class="shot" fetchpriority="high"' : ' loading="lazy"'} src="/assets/img/labs/${s.id}-light.webp" width="480" height="320" alt="${esc(s.title)}: the lab on screen"></picture>`;
  const cards = (list, h = 'h3') => `<ul class="labs">${list.map(s => `<li>${shot(s)}<a href="${s.path}">${esc(s.title)}</a><p>${esc(s.blurb.split(/(?<=[.?!])\s/).slice(0, 2).join(' '))}</p></li>`).join('')}</ul>`;
  const crumbs = trail => ({ html: `<nav class="crumb" aria-label="Where you are">${trail.map(([p, n], i) => i < trail.length - 1 ? `<a href="${p}">${esc(n)}</a> / ` : `<span aria-current="page">${esc(n)}</span>`).join('')}</nav>`,
    data: { '@type': 'BreadcrumbList', itemListElement: trail.map(([p, n], i) => ({ '@type': 'ListItem', position: i + 1, name: n, item: SITE + p })) } });
  const button = ([label, route], note = '') => `<a class="go" href="/#${route}">${esc(label)}</a>${note ? `<p class="small">${note}</p>` : ''}`;
  const out = [];
  const LABPIC = { picture: 'assets/share/studio.png', pictureText: `${BRAND} labs` };

  // ---- one page for each lab ----
  for (const s of labs) {
    const l = lessons[s.id]; if (!l) throw new Error(`the lab ${s.id} has no lesson in assets/js/lab-lessons.js`);
    const [title, description] = LABS[s.id], c = crumbs([['/labs/', 'Labs'], [s.on.path, s.on.name], [s.path, s.title]]);
    const same = labs.filter(x => x.subject === s.subject), at = same.indexOf(s), next = [1, 2, 3].map(i => same[(at + i) % same.length]);
    out.push({ path: s.path, route: s.id, title: `${title} · ${BRAND}`, description, ...LABPIC,
      data: [c.data, { '@type': 'LearningResource', name: s.title, description, url: SITE + s.path, learningResourceType: 'Interactive simulation', educationalLevel: s.level, about: s.on.name, inLanguage: 'en', isAccessibleForFree: true, provider: { '@id': SITE + '/#organization' } }],
      body: `${c.html}<div class="top2"><div><h1>${esc(s.title)}</h1><p class="lead">${esc(s.blurb)}</p>${button(['Open the lab', s.id], `${esc(s.level)}. Free, and no account needed.`)}</div>${shot(s, true)}</div>
<div class="text"><section class="ask"><h2>Guess first</h2><p>${esc(l.q)}</p><ul>${l.a.map(a => `<li>${esc(a)}</li>`).join('')}</ul></section>
<h2>What to do in the lab</h2><ol class="steps">${l.steps.map(x => `<li>${esc(x)}</li>`).join('')}</ol>
<h2>The answer, and why</h2><p><b>${esc(l.a[l.r])}.</b> ${esc(l.why)}</p>
<h2>Explain it in your own words</h2><p>${esc(l.ask)}</p><h2>Outside school</h2><p>${esc(l.life)}</p></div>
<h2>More ${esc(s.on.name.toLowerCase())} labs</h2>${cards(next)}<p><a href="${s.on.path}">All ${esc(s.on.name.toLowerCase())} labs</a></p>` });
  }

  // ---- one for each subject ----
  for (const [id, x] of Object.entries(SUBJECTS)) {
    const own = labs.filter(s => s.subject === id), c = crumbs([['/labs/', 'Labs'], [x.path, x.name]]);
    if (!own.length) throw new Error('no labs for the subject ' + id);
    out.push({ path: x.path, route: id, title: `${x.title} · ${BRAND}`, description: x.description, ...LABPIC, data: [c.data],
      body: `${c.html}<h1>${x.h1}</h1><div class="text">${x.text.map((t, i) => `<p${i ? '' : ' class="lead"'}>${t}</p>`).join('')}</div>${button([`Open the ${x.name.toLowerCase()} labs`, id], 'Free, and no account needed.')}<h2>The ${own.length} ${x.name.toLowerCase()} labs</h2>${cards(own)}` });
  }

  // ---- the hand-written ones ----
  for (const p of PAGES.filter(p => p.path !== '/')) {
    let b = BODIES[p.path];
    if (p.path === '/labs/') b = { h1: 'Free virtual science labs for Grades 9 to 12', lead: `${labs.length} experiments in physics, chemistry, biology and maths that run in your browser. Change something, take readings, and find out why.`, open: ['Open the labs', 'labs'],
      html: `<h2>How a lab works</h2><p>Each lab begins with a question to guess. Then you run the experiment, write down what you measured and compare it with your guess. The explanation comes last, when it means something. You can repeat a lab as often as you like, and nothing breaks.</p><h2>What you need</h2><p>A phone or a computer with a browser. No account and no payment. If you install Supademy, the labs you have opened also work without internet.</p>`,
      after: Object.entries(SUBJECTS).map(([id, x]) => `<h2><a href="${x.path}">${x.name}</a></h2>${cards(labs.filter(s => s.subject === id))}`).join('') };
    if (p.path === '/help/') b = { h1: 'Help', lead: 'Answers to the questions people ask most.', open: ['Search the answers', 'help'], html: help.map(([g, qs]) => `<h2>${esc(g)}</h2>${facts(qs.map(([q, a]) => [esc(q), esc(a)]))}`).join('') };
    if (p.path === '/privacy/') b = { h1: 'Privacy', lead: 'What Supademy keeps about you, who can see it, and what you can change.', open: ['Read it in your language', 'privacy'], html: privacy.map(([h, xs]) => `<h2>${esc(h)}</h2>${list(xs.map(esc))}`).join('') };
    if (!b) throw new Error(`apps/web/pages.mjs has no text for ${p.path}`);
    out.push({ ...p, data: [], body: `<h1>${b.h1}</h1><p class="lead">${b.lead}</p>${button(b.open)}<div class="text">${b.html}</div>${b.after || ''}` });
  }
  return out;
};

export const page = ({ tags, facts, body, path, font, BRAND, nl }) => `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
${tags}
${facts}
<link rel="icon" href="/assets/icons/logo.svg" type="image/svg+xml">
<link rel="icon" href="/assets/icons/favicon-32.png" sizes="32x32">
<link rel="apple-touch-icon" href="/assets/icons/apple-touch-icon.png">
<meta name="theme-color" content="#101a3a">
<style>@font-face{font-family:Inter;font-weight:400 700;font-display:swap;src:url(/${font}) format('woff2')}
${CSS}</style>
</head>
<body>
<header class="bar"><div class="in"><a class="home" href="/"><img src="/assets/icons/logo.svg" width="30" height="30" alt="">${BRAND}</a><nav aria-label="Pages">${SHORT.map(([p, n]) => `<a href="${p}"${p === path ? ' aria-current="page"' : ''}>${n}</a>`).join('')}</nav></div></header>
<main class="in">
${body}
</main>
<footer><div class="in"><nav aria-label="More pages">${FOOT.map(([p, n]) => `<a href="${p}">${n}</a>`).join('')}</nav><p>${BRAND}. Learn by doing, starting in Ethiopia.</p></div></footer>
</body>
</html>
`.replace(/\n/g, nl);
