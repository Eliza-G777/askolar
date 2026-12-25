-- ONE FILE: demo schools + sample cups + demo tutor (if an account named demo.tutor exists). Paste into the Supabase SQL editor and run. STAGING FIRST.
-- Needs the migrations applied first (backend/supabase/ALL_IN_ONE.sql does them all, and is safe to run again).

-- =====================================================================
-- Askolar demo schools: LOADS DEMO DATA INTO THE DATABASE YOU RUN IT ON. Made by tools/build_pilot.py; do not edit.
--
--  • Nothing runs this file by itself: it is not a migration. Read backend/supabase/demo/README.md first.
--  • It needs the migrations 20261220120000_askolar_pilot.sql and 20261221120000_askolar_community.sql.
--  • Safe to run again: every row has a fixed id. Running it again restores the demo's words and moves its dates
--    to this week. It never touches a school or an account that is not marked as a demo.
--  • Demo people are added only if their accounts exist (tools/pilot/accounts.mjs makes them). Without them the
--    schools and courses load with no teacher or student names; make the accounts and run this again to add them.
--  • All or nothing: if anything is wrong, nothing is changed.
-- To try it without keeping anything, change the last word of this file from commit to rollback.
-- =====================================================================
begin;
set local time zone 'Africa/Addis_Ababa';
create temp table pilot_in (doc jsonb) on commit drop;
insert into pilot_in values ($pilot$[
 {
  "key": "tana",
  "slug": "demo-tana-secondary",
  "name": "Tana Demo Secondary School",
  "name_am": "ጣና ማሳያ ሁለተኛ ደረጃ ትምህርት ቤት",
  "city": "Bahir Dar",
  "region": "Amhara",
  "color": "#1d4ed8",
  "accent": "#f59e0b",
  "tagline": "A demo school: see how Askolar works for a secondary school",
  "about": "This is a demo school. Its people and results are invented, so you can look around freely.\n\nTana Demo Secondary School shows a school with grades 9 to 12 that teaches science and mathematics with lectures, labs and weekly problem sets.",
  "terms": [
   {
    "key": "t1",
    "name": "Semester 1",
    "from": -42,
    "to": 84,
    "current": true,
    "id": "d125a0b6-857b-5b4b-b440-a78829bad123"
   },
   {
    "key": "t2",
    "name": "Semester 2",
    "from": 98,
    "to": 224,
    "id": "9ba549a0-c6e7-5181-8ca4-adf5da765d81"
   }
  ],
  "people": [
   {
    "key": "almaz",
    "username": "demo.almaz",
    "name": "Almaz Demo-Tesfaye",
    "role": "teacher",
    "admin": true,
    "id": "04dfea59-4a9a-52d4-9ecc-ad6582e8ce9c",
    "ref": "tana/almaz"
   },
   {
    "key": "bekele",
    "username": "demo.bekele",
    "name": "Bekele Demo-Worku",
    "role": "teacher",
    "id": "fd4d41ee-df34-5f14-bb0b-57f629d38c36",
    "ref": "tana/bekele"
   },
   {
    "key": "liya",
    "username": "demo.liya",
    "name": "Liya Demo-Girma",
    "role": "student",
    "grade": "Grade 11",
    "section": "11A",
    "id": "146400f8-8795-528f-aca4-6afd012259d8",
    "ref": "tana/liya"
   },
   {
    "key": "natnael",
    "username": "demo.natnael",
    "name": "Natnael Demo-Assefa",
    "role": "student",
    "grade": "Grade 11",
    "section": "11A",
    "id": "e005c25c-0030-5fb0-b6f9-1264403a15b5",
    "ref": "tana/natnael"
   },
   {
    "key": "ruth",
    "username": "demo.ruth",
    "name": "Ruth Demo-Haile",
    "role": "student",
    "grade": "Grade 11",
    "section": "11B",
    "id": "c5863a98-4edf-54e7-b776-ca6f42364dc4",
    "ref": "tana/ruth"
   },
   {
    "key": "yared",
    "username": "demo.yared",
    "name": "Yared Demo-Mulu",
    "role": "student",
    "grade": "Grade 9",
    "section": "9A",
    "id": "9659c401-13d7-5f34-b9fa-48a30530d719",
    "ref": "tana/yared"
   },
   {
    "key": "tigist",
    "username": "demo.tigist",
    "name": "Tigist Demo-Girma",
    "role": "parent",
    "parent_of": "liya",
    "id": "325ae18a-96f4-5c59-9661-96af5161e05a",
    "ref": "tana/tigist"
   }
  ],
  "sections": [
   {
    "name": "9A",
    "grade": "Grade 9",
    "homeroom": "bekele",
    "id": "34ee20c3-7851-5eed-b73e-30e31e93d4d5"
   },
   {
    "name": "11A",
    "grade": "Grade 11",
    "homeroom": "almaz",
    "id": "bdfc0d27-9c42-541d-ba1c-e631e618de93"
   },
   {
    "name": "11B",
    "grade": "Grade 11",
    "homeroom": "bekele",
    "id": "87b3dd6c-b2c3-50b1-acf2-7c2b66d4246f"
   }
  ],
  "events": [
   {
    "key": "fair",
    "title": "Science fair",
    "kind": "event",
    "from": 18,
    "details": "Each section shows two projects in the main hall. Families are welcome from 14:00.",
    "public": true,
    "id": "17798636-7047-508e-8a2d-bcd926ca164c"
   },
   {
    "key": "mid",
    "title": "Mid-term exams",
    "kind": "exam",
    "from": 28,
    "to": 32,
    "details": "The timetable for each section is with the homeroom teacher.",
    "public": true,
    "id": "5dbfc4c0-5acd-5970-b6ee-cf04659a88a7"
   },
   {
    "key": "staff",
    "title": "Teachers' planning meeting",
    "kind": "meeting",
    "from": 9,
    "details": "Staff room, 15:30.",
    "public": false,
    "id": "669c3364-dd9f-5673-ba39-bebf5f9d10a7"
   }
  ],
  "news": [
   {
    "key": "welcome",
    "tag": "Notice",
    "title": "Semester 1 courses are open",
    "body": "Every course has its syllabus, weekly lectures and first assignment online. Read the syllabus before your first class.",
    "id": "5d4299b7-7112-5fd9-9959-da37e240552e"
   }
  ],
  "clubs": [
   {
    "key": "science",
    "slug": "demo-tana-science-club",
    "name": "Tana Demo Science Club",
    "name_am": "ጣና ማሳያ የሳይንስ ክበብ",
    "join": "open",
    "leader": "bekele",
    "members": [
     "liya",
     "natnael"
    ],
    "description": "We build and test things after school every Wednesday. This is the club of a demo school.",
    "posts": [
     {
      "key": "fair",
      "by": "bekele",
      "kind": "announcement",
      "title": "Teams for the science fair",
      "body": "Work in teams of two or three. By next Wednesday, write one question you can answer with a measurement, and list what you need to measure it.",
      "day": -5,
      "public": true,
      "pinned": true,
      "id": "8bd772d0-29fd-5de9-b906-bf232f85275f"
     },
     {
      "key": "bridge",
      "by": "bekele",
      "kind": "event",
      "title": "Paper bridge challenge",
      "body": "Each team gets ten sheets of paper and some tape. The bridge that holds the most coins over a 30 cm gap wins. Come with a sketch.",
      "day": -2,
      "starts": 9,
      "hour": 15,
      "hours": 2,
      "place": "Physics lab",
      "public": true,
      "id": "947d5309-ec12-5570-b2ca-c28a73bb80c5"
     },
     {
      "key": "pendulum",
      "by": "liya",
      "kind": "question",
      "title": "Does a heavier pendulum swing faster?",
      "body": "We timed 20 swings with a small stone and with a big one. The times were almost the same. Did we measure badly, or is that right?",
      "day": -3,
      "replies": [
       {
        "key": "r1",
        "by": "natnael",
        "body": "We got the same. When we made the string longer, it did get slower.",
        "day": -3,
        "id": "82b16a6c-5c23-53ce-bedd-156fcbf42613"
       },
       {
        "key": "r2",
        "by": "bekele",
        "body": "Your measurement is right: for small swings the time depends on the length, not on the mass. Try four lengths and draw a graph.",
        "day": -2,
        "id": "41f16be7-0e72-59fe-8ee7-f6028c356f38"
       }
      ],
      "id": "e905850d-a6ed-526d-9523-7db3efcabd26"
     }
    ],
    "id": "25627151-3652-5284-bfa9-a88492fa5387"
   }
  ],
  "classes": [
   {
    "key": "physlab",
    "name": "Demo Grade 11 physics lab group",
    "subject": "physics",
    "grade": "Grade 11",
    "color": "#e9a400",
    "teacher": "almaz",
    "members": [
     "liya",
     "natnael",
     "ruth"
    ],
    "description": "A small group that meets in the physics lab on Wednesdays. This is a class of a demo school.",
    "id": "b61055b0-df54-5d2c-a445-e1a171552e07",
    "code": "DMB61055"
   }
  ],
  "competitions": [
   {
    "key": "cup1",
    "title": "Demo Tana Science Quiz Cup: round 1",
    "subject": "Physics",
    "kind": "quiz",
    "color": "#e9a400",
    "from": -2,
    "to": 5,
    "minutes": 10,
    "team_max": 3,
    "summary": "Five questions on motion and forces. Compete alone or in a team of up to three. This competition belongs to a demo school.",
    "details": "Open to the students of Tana Demo Secondary School.\nYou have 10 minutes after you open the questions.\nA team hands in once, and every member carries the team's score.",
    "questions": [
     {
      "prompt": "A car speeds up from rest. Which quantity is the rate of change of its velocity?",
      "options": [
       "Displacement",
       "Acceleration",
       "Momentum",
       "Force"
      ],
      "correct": 1,
      "points": 1,
      "id": "d60be955-0b52-506a-950b-7284d4b71044"
     },
     {
      "prompt": "What is the unit of force?",
      "options": [
       "Joule",
       "Watt",
       "Newton",
       "Pascal"
      ],
      "correct": 2,
      "points": 1,
      "id": "8b509521-118e-5d4d-a042-8532073fd8c4"
     },
     {
      "prompt": "A 2 kg trolley is pushed with a net force of 6 N. What is its acceleration?",
      "options": [
       "3 m/s²",
       "12 m/s²",
       "0.33 m/s²",
       "4 m/s²"
      ],
      "correct": 0,
      "points": 2,
      "id": "707c0eb3-04e0-505a-b75c-68a79f32af2e"
     },
     {
      "prompt": "Which is a vector quantity?",
      "options": [
       "Speed",
       "Distance",
       "Mass",
       "Velocity"
      ],
      "correct": 3,
      "points": 1,
      "id": "0f50633c-975e-590e-8581-e94a96ab397a"
     },
     {
      "prompt": "An object moves at a steady speed in a straight line. The net force on it is…",
      "options": [
       "Zero",
       "Equal to its weight",
       "Equal to its speed",
       "Always upward"
      ],
      "correct": 0,
      "points": 1,
      "id": "1e312c7a-ce67-58ca-8581-401286c105b0"
     }
    ],
    "teams": [
     {
      "key": "atoms",
      "name": "Demo Atoms",
      "captain": "liya",
      "members": [
       "liya",
       "natnael"
      ],
      "id": "54b52473-10d2-5c31-bc18-9ed610b6a189",
      "code": "DM54B524"
     }
    ],
    "entries": [
     {
      "by": "liya",
      "team": "atoms",
      "status": "submitted",
      "answers": {
       "d60be955-0b52-506a-950b-7284d4b71044": 1,
       "8b509521-118e-5d4d-a042-8532073fd8c4": 2,
       "707c0eb3-04e0-505a-b75c-68a79f32af2e": 0,
       "0f50633c-975e-590e-8581-e94a96ab397a": 0,
       "1e312c7a-ce67-58ca-8581-401286c105b0": 1
      },
      "day": -1,
      "hour": 10,
      "id": "e767a8a0-36e4-520d-a3f2-b17fa5ca3fd3",
      "team_id": "54b52473-10d2-5c31-bc18-9ed610b6a189",
      "score": 4,
      "max_score": 6
     },
     {
      "by": "natnael",
      "team": "atoms",
      "status": "submitted",
      "answers": {
       "d60be955-0b52-506a-950b-7284d4b71044": 1,
       "8b509521-118e-5d4d-a042-8532073fd8c4": 2,
       "707c0eb3-04e0-505a-b75c-68a79f32af2e": 0,
       "0f50633c-975e-590e-8581-e94a96ab397a": 0,
       "1e312c7a-ce67-58ca-8581-401286c105b0": 1
      },
      "day": -1,
      "hour": 10,
      "id": "22e0fa09-5de0-5e36-a5f6-18551678893d",
      "team_id": "54b52473-10d2-5c31-bc18-9ed610b6a189",
      "score": 4,
      "max_score": 6
     },
     {
      "by": "ruth",
      "status": "joined",
      "id": "e3faaf9c-effd-53c3-9bd1-33ae4829029d",
      "team_id": null
     }
    ],
    "id": "67dd862d-e6ee-55bf-85ee-67bdf67c9ac6",
    "previous_id": null
   },
   {
    "key": "cup2",
    "previous": "cup1",
    "title": "Demo Tana Science Quiz Cup: round 2 (final)",
    "subject": "Physics",
    "kind": "quiz",
    "color": "#e9a400",
    "from": 7,
    "to": 12,
    "minutes": 10,
    "team_max": 3,
    "summary": "The final round, for the teams and students the organizers send on from round 1. This competition belongs to a demo school.",
    "details": "Nobody joins this round directly: the best of round 1 are sent on by the organizers.\nPoints start again from zero.",
    "questions": [
     {
      "prompt": "What does a velocity-time graph's slope show?",
      "options": [
       "Distance",
       "Acceleration",
       "Mass",
       "Energy"
      ],
      "correct": 1,
      "points": 1,
      "id": "c3dcfa10-84f9-5d31-8f17-23bcb1246682"
     },
     {
      "prompt": "Two forces of 5 N and 3 N pull in opposite directions on one object. The net force is…",
      "options": [
       "8 N",
       "15 N",
       "2 N",
       "0 N"
      ],
      "correct": 2,
      "points": 1,
      "id": "d35ac195-d767-579a-a0d0-da0d7d4abd96"
     },
     {
      "prompt": "Kinetic energy depends on mass and…",
      "options": [
       "Speed squared",
       "Height",
       "Time only",
       "Colour"
      ],
      "correct": 0,
      "points": 2,
      "id": "a4b0e42e-f972-5f50-867d-7dda9ee51066"
     }
    ],
    "teams": [],
    "entries": [],
    "id": "d2779593-f4a1-54e9-9571-26a41fa39c1a",
    "previous_id": "67dd862d-e6ee-55bf-85ee-67bdf67c9ac6"
   }
  ],
  "courses": [
   {
    "key": "phys",
    "code": "PHYS 111",
    "title": "Physics: motion, forces and energy",
    "subject": "physics",
    "grade": "Grade 11",
    "color": "#e9a400",
    "teacher": "almaz",
    "term": "t1",
    "sections": [
     "11A"
    ],
    "meets": "Mon and Wed, 10:00–10:45 · Physics lab",
    "description": "How things move and why. You describe motion with numbers and graphs, explain it with Newton's laws, then solve the same problems again with energy. Each week has two lectures, and most weeks use an Askolar lab.",
    "syllabus": {
     "objectives": "- Describe motion with displacement, velocity and acceleration\n- Read and draw velocity–time graphs\n- Use Newton's three laws to predict what an object will do\n- Solve problems with work, kinetic energy and potential energy\n- Plan a fair experiment, record results and explain the uncertainty",
     "grading": "- Weekly problem sets: 20%\n- Two lab reports: 20%\n- Mid-term exam: 25%\n- Final exam: 35%",
     "textbook": "Your Grade 11 Physics student textbook: the chapters on motion, dynamics, and work and energy. Extra reading: OpenStax College Physics, chapters 2, 4 and 7 (free online).",
     "office_hours": "Tuesday and Thursday, 14:00–15:00, Physics lab. You can also ask under any lecture.",
     "policies": "- Write the units in every answer\n- Work together on problem sets, but write your own solution\n- Late work loses 10% a day, up to three days\n- If you miss a lab, agree a new time with your teacher within a week"
    },
    "units": [
     {
      "key": "w1",
      "title": "Week 1: Describing motion",
      "summary": "Position, displacement, velocity and acceleration.",
      "day": -7,
      "id": "bef6da78-cf8c-571b-9520-44f4d84e15ba"
     },
     {
      "key": "w2",
      "title": "Week 2: Forces and Newton's laws",
      "summary": "What makes motion change.",
      "day": 0,
      "id": "388d70a5-0794-5ca8-bf70-817e96b7e40f"
     },
     {
      "key": "w3",
      "title": "Week 3: Work and energy",
      "summary": "A second way to solve motion problems.",
      "day": 7,
      "id": "48d84a57-b356-5f27-8e9c-0db832ae574d"
     }
    ],
    "lessons": [
     {
      "key": "l1",
      "unit": "w1",
      "kind": "lecture",
      "title": "Displacement and velocity",
      "minutes": 45,
      "room": "Physics lab",
      "day": -7,
      "hour": 10,
      "slides": "# Displacement and velocity\nPHYS 111 · Lecture 1\n---\n## Distance or displacement?\n- **Distance** is the length of the path\n- **Displacement** goes straight from start to finish, with a direction\n---\n## Average velocity\nvelocity = displacement ÷ time\n\nA cyclist goes 900 m north in 180 s: **5 m/s north**\n---\n## Try it\nYou walk 30 m east, then 10 m west, in 20 s.\n1. What is your distance?\n2. What is your displacement?\n3. What is your average velocity?",
      "body": "## Two different questions\n**Distance** answers \"how far did you travel?\" It is a scalar: it has only a size. **Displacement** answers \"how far are you from where you started, and in which direction?\" It is a vector.\n\nIf you walk 30 m east and 10 m back west, your distance is 40 m and your displacement is 20 m east.\n\n## Speed and velocity\n- Average speed = distance ÷ time\n- Average velocity = displacement ÷ time\n\nFor that walk, in 20 s, the average speed is 2 m/s and the average velocity is 1 m/s east.",
      "takeaways": "- Distance is a scalar; displacement is a vector\n- Average velocity = displacement ÷ time\n- Going back to the start gives zero displacement",
      "resources": "OpenStax College Physics, chapter 2 | https://openstax.org/details/books/college-physics-2e",
      "id": "11cfe5a6-4869-5628-aa7a-36bb65bc2cbb",
      "unit_id": "bef6da78-cf8c-571b-9520-44f4d84e15ba"
     },
     {
      "key": "l2",
      "unit": "w1",
      "kind": "lecture",
      "title": "Acceleration and velocity–time graphs",
      "minutes": 45,
      "room": "Physics lab",
      "day": -5,
      "hour": 10,
      "lab": "projectile-motion",
      "slides": "# Acceleration\nPHYS 111 · Lecture 2\n---\n## What it means\na = (v − u) ÷ t\n\nA bus goes from 4 m/s to 16 m/s in 6 s: **a = 2 m/s²**\n---\n## Reading a velocity–time graph\n- The **slope** is the acceleration\n- The **area** under the line is the displacement\n---\n## In the lab\nLaunch at 30°, 45° and 60°. Which part of the velocity stays the same?",
      "body": "Acceleration tells you how quickly velocity changes. Its unit is metres per second, per second: m/s².\n\n## A worked example\nA bus speeds up from 4 m/s to 16 m/s in 6 s.\n1. Write what you know: u = 4 m/s, v = 16 m/s, t = 6 s\n2. Use a = (v − u) ÷ t = 12 ÷ 6\n3. Answer with the unit: 2 m/s²\n\n## How far did it go?\nThe area under the graph is a trapezium: ½ × (4 + 16) × 6 = 60 m.",
      "takeaways": "- a = (v − u) ÷ t\n- The slope of a velocity–time graph is the acceleration\n- The area under it is the displacement",
      "resources": "",
      "id": "88c11bf8-b9fb-58c8-bf07-a809be1afb0e",
      "unit_id": "bef6da78-cf8c-571b-9520-44f4d84e15ba"
     },
     {
      "key": "l3",
      "unit": "w2",
      "kind": "lecture",
      "title": "Newton's first and second laws",
      "minutes": 45,
      "room": "Physics lab",
      "day": 0,
      "hour": 10,
      "lab": "forces-motion",
      "slides": "# Newton's first and second laws\nPHYS 111 · Lecture 3\n---\n## First law\nWith no resultant force, velocity does not change.\n---\n## Second law\n**F = m × a**\n\nA resultant force of 12 N on a 3 kg trolley gives **4 m/s²**\n---\n## Draw the forces first\n1. Draw the object as a box\n2. Draw every force as an arrow\n3. Find the resultant\n4. Then use F = ma",
      "body": "When a bus brakes, you lurch forward. Nothing pushed you: your body kept its velocity while the bus lost its own. That is the first law.\n\nThe second law gives the size of the change: the resultant force equals mass times acceleration. **Resultant** is the important word. A 3 kg trolley pulled with 15 N against 3 N of friction has a resultant of 12 N, so it accelerates at 4 m/s².",
      "takeaways": "- No resultant force means constant velocity\n- F = ma uses the resultant force\n- Draw the forces before you calculate",
      "resources": "OpenStax College Physics, chapter 4 | https://openstax.org/details/books/college-physics-2e",
      "id": "2d332675-e2f9-561e-963b-4982987318df",
      "unit_id": "388d70a5-0794-5ca8-bf70-817e96b7e40f"
     },
     {
      "key": "l4",
      "unit": "w2",
      "kind": "tutorial",
      "title": "Tutorial: forces on a slope",
      "minutes": 45,
      "room": "Room 12",
      "day": 2,
      "hour": 10,
      "open": true,
      "body": "Bring problem set 1. We will work through the questions most people found hard, then solve this one together.\n\nA 2 kg box rests on a slope of 30°.\n1. Draw the forces on the box.\n2. Find the part of its weight along the slope. Use g = 10 m/s².\n3. How big is the friction that holds it still?",
      "takeaways": "- Split the weight into a part along the slope and a part into it",
      "resources": "",
      "id": "fd6ff32c-7f1b-5749-939c-afd4f870a198",
      "unit_id": "388d70a5-0794-5ca8-bf70-817e96b7e40f"
     },
     {
      "key": "l5",
      "unit": "w3",
      "kind": "lecture",
      "title": "Work, kinetic energy and power",
      "minutes": 45,
      "room": "Physics lab",
      "day": 7,
      "hour": 10,
      "lab": "pendulum-energy",
      "slides": "# Work and energy\nPHYS 111 · Lecture 4\n---\n## Work\nwork = force × distance moved in the direction of the force\n---\n## Kinetic energy\nEₖ = ½ m v²\n\nTwice the speed, **four times** the energy\n---\n## Power\npower = work ÷ time",
      "body": "Work is energy moved by a force. Lifting a 5 kg bag by 2 m needs 5 × 10 × 2 = 100 J.\n\nKinetic energy grows with the square of speed. That is why a car at 80 km/h needs about four times the braking distance of a car at 40 km/h.\n\nPower is how quickly work is done. Lifting that bag in 4 s takes 25 W.",
      "takeaways": "- Work is measured in joules\n- Kinetic energy depends on speed squared\n- Power = work ÷ time",
      "resources": "",
      "id": "7b09d1ba-f5c1-522c-97a1-65cd7ed92f28",
      "unit_id": "48d84a57-b356-5f27-8e9c-0db832ae574d"
     }
    ],
    "assignments": [
     {
      "key": "a1",
      "title": "Problem set 1: describing motion",
      "points": 20,
      "day": 3,
      "instructions": "Show your working and write the units.\n1. A runner covers 400 m, one full lap of a track, in 80 s. Find the average speed and the average velocity. Explain the difference. (6)\n2. A motorbike speeds up from 5 m/s to 20 m/s in 5 s. Find its acceleration. (4)\n3. Sketch its velocity–time graph and use it to find the distance covered. (6)\n4. Give an example where an object has zero velocity but is accelerating. (4)",
      "id": "2e968309-2c41-50aa-a3f9-7548c7e0422e"
     },
     {
      "key": "a2",
      "title": "Lab report: force and acceleration",
      "points": 25,
      "day": 14,
      "instructions": "Use the forces and motion lab.\n- Keep the mass the same and change the force at least five times\n- Record your results in a table\n- Draw a graph of acceleration against force\n- Use the slope to find the mass, and compare it with the true value\n- Give one reason why a real experiment would not match perfectly",
      "id": "9eee94db-5a41-5f98-b06e-79d25cc77ae3"
     }
    ],
    "announcements": [
     {
      "key": "n1",
      "title": "Welcome to PHYS 111",
      "day": -8,
      "pinned": true,
      "body": "Read the syllabus before Monday and bring a ruler and a calculator. If something in a lecture is not clear, ask under it: other students are probably wondering too.",
      "id": "cc9f25f7-2161-559f-8792-2b0b82252f6f"
     },
     {
      "key": "n2",
      "title": "Problem set 1 is due this week",
      "day": -1,
      "body": "Question 3 is easier if you draw the graph first. We will talk about it in the tutorial.",
      "id": "05949ea5-b3e7-54f9-9e89-13a10deaddf7"
     }
    ],
    "id": "2d30463e-9203-5312-8eb3-03581ff84c53",
    "section_ids": [
     "bdfc0d27-9c42-541d-ba1c-e631e618de93"
    ],
    "term_id": "d125a0b6-857b-5b4b-b440-a78829bad123"
   },
   {
    "key": "math",
    "code": "MATH 101",
    "title": "Mathematics: linear equations and functions",
    "subject": "math",
    "grade": "Grade 9",
    "color": "#2563eb",
    "teacher": "bekele",
    "term": "t1",
    "sections": [
     "9A"
    ],
    "meets": "Tue and Thu, 08:30–09:15 · Room 4",
    "description": "From solving one equation to describing a whole relationship. You solve linear equations, draw straight-line graphs and use them for real questions about prices, journeys and phone plans.",
    "syllabus": {
     "objectives": "- Solve linear equations with the unknown on one or both sides\n- Find the slope and intercept of a straight line\n- Move between an equation, a table and a graph\n- Write an equation for a real situation and check that the answer makes sense",
     "grading": "- Weekly exercises: 25%\n- Short quizzes: 20%\n- Mid-term exam: 25%\n- Final exam: 30%",
     "textbook": "Your Grade 9 Mathematics student textbook: the chapters on equations and on functions. You need squared paper and a ruler.",
     "office_hours": "Wednesday, 13:30–14:30, Room 4.",
     "policies": "- Show every step: the method earns marks even when the answer is wrong\n- Check answers by putting them back in the equation\n- Calculators are allowed only when the question says so"
    },
    "units": [
     {
      "key": "w1",
      "title": "Week 1: Linear equations",
      "summary": "Keeping both sides balanced.",
      "day": -7,
      "id": "73d8ec09-c3f6-5bf7-b608-9f9f47a798d8"
     },
     {
      "key": "w2",
      "title": "Week 2: Straight-line graphs",
      "summary": "Slope, intercept and y = mx + c.",
      "day": 0,
      "id": "e0a38062-4984-59a2-ad2a-fa1f1eaecf37"
     }
    ],
    "lessons": [
     {
      "key": "l1",
      "unit": "w1",
      "kind": "lecture",
      "title": "Solving an equation step by step",
      "minutes": 45,
      "room": "Room 4",
      "day": -6,
      "hour": 8,
      "slides": "# Solving an equation\nMATH 101 · Lecture 1\n---\n## The idea\nDo the **same thing to both sides**\n---\n## Example\n3x + 5 = 20\n1. Take away 5: 3x = 15\n2. Divide by 3: x = 5\n---\n## Check\n3 × 5 + 5 = 20 ✓",
      "body": "An equation is like a balance. Whatever you do to one side, do to the other.\n\n## Unknown on both sides\nSolve 5x − 4 = 2x + 8.\n1. Take 2x from both sides: 3x − 4 = 8\n2. Add 4 to both sides: 3x = 12\n3. Divide by 3: x = 4\n\nCheck: 5 × 4 − 4 = 16 and 2 × 4 + 8 = 16.",
      "takeaways": "- Do the same to both sides\n- Collect the unknown on one side first\n- Always check",
      "resources": "",
      "id": "0f105862-a6a7-506e-badf-2e29cb1923f0",
      "unit_id": "73d8ec09-c3f6-5bf7-b608-9f9f47a798d8"
     },
     {
      "key": "l2",
      "unit": "w2",
      "kind": "lecture",
      "title": "Slope and intercept",
      "minutes": 45,
      "room": "Room 4",
      "day": 1,
      "hour": 8,
      "lab": "graph-transformer",
      "slides": "# Slope and intercept\nMATH 101 · Lecture 2\n---\n## y = mx + c\n- **m** is the slope: how much y changes when x grows by 1\n- **c** is the intercept: the value of y when x is 0\n---\n## A taxi fare\n20 birr to start, then 12 birr for each kilometre\n\ny = 12x + 20",
      "body": "Every straight line that is not vertical can be written as y = mx + c.\n\nA taxi costs 20 birr to start and 12 birr per kilometre. After x kilometres the fare is y = 12x + 20. The slope, 12, is the price of one more kilometre. The intercept, 20, is what you pay before moving.\n\nFor 92 birr: 12x + 20 = 92, so x = 6 km.",
      "takeaways": "- m is the slope, c is the intercept\n- In a real question, say what m and c mean",
      "resources": "",
      "id": "135795e0-4371-527d-96fd-79a8ae8da773",
      "unit_id": "e0a38062-4984-59a2-ad2a-fa1f1eaecf37"
     }
    ],
    "assignments": [
     {
      "key": "a1",
      "title": "Exercise 1: equations you can check",
      "points": 15,
      "day": 4,
      "instructions": "Solve each equation and check your answer.\n1. 4x + 7 = 31 (3)\n2. 6x − 5 = 2x + 11 (4)\n3. 3(x − 2) = 15 (4)\n4. Sara has 50 birr and buys pens at 8 birr each. She has 10 birr left. Write an equation and find how many pens she bought. (4)",
      "id": "27f56727-de97-5da8-8008-2be4418a1ede"
     }
    ],
    "announcements": [
     {
      "key": "n1",
      "title": "Bring squared paper next week",
      "day": -2,
      "pinned": false,
      "body": "We start drawing straight-line graphs. One sheet of squared paper and a ruler are enough.",
      "id": "1153fa2f-dc19-54a9-af44-93c97ef5420f"
     }
    ],
    "id": "8be1c1c3-ae93-5010-88d7-108ca0ca4ef1",
    "section_ids": [
     "34ee20c3-7851-5eed-b73e-30e31e93d4d5"
    ],
    "term_id": "d125a0b6-857b-5b4b-b440-a78829bad123"
   }
  ],
  "id": "23c15222-76ac-52a3-b3cb-8acdb774a648"
 },
 {
  "key": "addis",
  "slug": "demo-entoto-academy",
  "name": "Entoto Demo Academy",
  "name_am": "እንጦጦ ማሳያ አካዳሚ",
  "city": "Addis Ababa",
  "region": "Addis Ababa",
  "color": "#0f766e",
  "accent": "#e11d48",
  "tagline": "A demo school: biology and coding, with project work",
  "about": "This is a demo school. Its people and results are invented, so you can look around freely.\n\nEntoto Demo Academy shows a smaller school where students learn biology and programming, and finish each term with a project.",
  "terms": [
   {
    "key": "t1",
    "name": "Term 1",
    "from": -35,
    "to": 56,
    "current": true,
    "id": "fa41649d-22d7-55fe-b593-14b32713cc82"
   }
  ],
  "people": [
   {
    "key": "selam",
    "username": "demo.selamawit",
    "name": "Selamawit Demo-Kassa",
    "role": "teacher",
    "admin": true,
    "id": "8b721bb5-bd6a-511e-b2cb-44804dea75da",
    "ref": "addis/selam"
   },
   {
    "key": "dawit",
    "username": "demo.dawit",
    "name": "Dawit Demo-Lemma",
    "role": "teacher",
    "id": "5bc861c8-8bb7-5f9d-abda-f7b7ff12b7e3",
    "ref": "addis/dawit"
   },
   {
    "key": "bethel",
    "username": "demo.bethel",
    "name": "Bethel Demo-Abate",
    "role": "student",
    "grade": "Grade 10",
    "section": "10A",
    "id": "444a301b-4111-5365-b451-b9417b1f65e5",
    "ref": "addis/bethel"
   },
   {
    "key": "kaleb",
    "username": "demo.kaleb",
    "name": "Kaleb Demo-Negash",
    "role": "student",
    "grade": "Grade 10",
    "section": "10A",
    "id": "df237c46-a96d-55d2-aa53-813821fcb80c",
    "ref": "addis/kaleb"
   },
   {
    "key": "hermela",
    "username": "demo.hermela",
    "name": "Hermela Demo-Tadesse",
    "role": "student",
    "grade": "Grade 9",
    "section": "9B",
    "id": "885c692f-00c7-5a59-be35-d08d89633b3a",
    "ref": "addis/hermela"
   },
   {
    "key": "hiwot",
    "username": "demo.hiwot",
    "name": "Hiwot Demo-Abate",
    "role": "parent",
    "parent_of": "bethel",
    "id": "b70671ec-156e-54b8-a880-c8776e4abfac",
    "ref": "addis/hiwot"
   }
  ],
  "sections": [
   {
    "name": "9B",
    "grade": "Grade 9",
    "homeroom": "dawit",
    "id": "28d0b03d-1c1b-5c09-9055-e219db7b7e07"
   },
   {
    "name": "10A",
    "grade": "Grade 10",
    "homeroom": "selam",
    "id": "db3dcd9a-6450-5480-bd46-89e402013872"
   }
  ],
  "events": [
   {
    "key": "open",
    "title": "Open afternoon for families",
    "kind": "event",
    "from": 11,
    "details": "Visit a biology lesson and see the students' programs, from 14:00 to 16:30.",
    "public": true,
    "id": "a9261cac-d04b-5699-b1da-86d9eb074b71"
   },
   {
    "key": "proj",
    "title": "Project week",
    "kind": "event",
    "from": 35,
    "to": 39,
    "details": "Normal lessons stop, and every student finishes and presents a project.",
    "public": true,
    "id": "8306f2a7-9be8-5c07-82ed-0e806c5dd57d"
   }
  ],
  "news": [
   {
    "key": "project",
    "tag": "Notice",
    "title": "Choose your term project",
    "body": "Talk to your teacher about an idea before project week. Small and finished is better than big and half done.",
    "id": "31020d2d-4857-5ce5-b023-83f9b0827547"
   }
  ],
  "clubs": [
   {
    "key": "code",
    "slug": "demo-entoto-coding-club",
    "name": "Entoto Demo Coding Club",
    "name_am": "እንጦጦ ማሳያ የኮዲንግ ክበብ",
    "join": "ask",
    "leader": "dawit",
    "members": [
     "bethel",
     "hermela"
    ],
    "description": "We write small programs and games in Python and help each other fix them. This is the club of a demo school.",
    "posts": [
     {
      "key": "welcome",
      "by": "dawit",
      "kind": "announcement",
      "title": "What we make this semester",
      "body": "First a number-guessing game, then a quiz program that keeps the score, and last a project you choose. You do not need to know any Python to start.",
      "day": -6,
      "public": true,
      "pinned": true,
      "id": "4d4eab30-de09-5de0-87a3-b3b2fafc4b0a"
     },
     {
      "key": "show",
      "by": "dawit",
      "kind": "event",
      "title": "Show your game",
      "body": "Five minutes each: show your game, then show one line of code you are proud of.",
      "day": -1,
      "starts": 10,
      "hour": 15,
      "hours": 2,
      "place": "Computer room",
      "public": true,
      "id": "7da4f469-302d-5060-9d7c-9afdf3765d1b"
     },
     {
      "key": "loop",
      "by": "hermela",
      "kind": "question",
      "title": "My loop never stops",
      "body": "I use while guess != number and it keeps asking even when the guess is right. I read the guess with input().",
      "day": -4,
      "replies": [
       {
        "key": "r1",
        "by": "bethel",
        "body": "input() gives text, not a number. Put int() around it.",
        "day": -4,
        "id": "0c6a84dc-9b85-58a0-beaf-38854a44b5e3"
       },
       {
        "key": "r2",
        "by": "dawit",
        "body": "Exactly. '7' and 7 are not equal in Python. Print type(guess) to see it yourself.",
        "day": -3,
        "id": "76cfbcad-63f6-52d4-b5ba-13a4b3551f65"
       }
      ],
      "id": "0b2a56ce-d5ef-582e-af9a-47b2b9509932"
     }
    ],
    "id": "70220539-4f95-5f8d-a5fa-2141a4d7c7d3"
   }
  ],
  "classes": [
   {
    "key": "codeclub",
    "name": "Demo Python practice group",
    "subject": "coding",
    "grade": "Grade 9",
    "color": "#0e8a8a",
    "teacher": "dawit",
    "members": [
     "hermela",
     "bethel",
     "kaleb"
    ],
    "description": "Practice problems for the Programming with Python course. This is a class of a demo school.",
    "id": "421ade5b-25bc-516b-a923-058739aa1935",
    "code": "DM421ADE"
   }
  ],
  "competitions": [
   {
    "key": "build",
    "title": "Demo Entoto Build-a-solution Challenge",
    "subject": "Engineering",
    "kind": "project",
    "color": "#16a34a",
    "from": -5,
    "to": 16,
    "team_max": 1,
    "summary": "Build or draw something that solves a small problem at school or at home, and share a link. This competition belongs to a demo school.",
    "details": "Share a link that starts with https:// (a video, photos, a document or code).\nJudges look at the idea, how well it works and how clearly you explain it.",
    "questions": [],
    "teams": [],
    "entries": [
     {
      "by": "bethel",
      "status": "judged",
      "link": "https://example.org/demo/rain-gauge",
      "note": "A rain gauge from a plastic bottle, with a scale in millimetres. We measured the rain for one week.",
      "score": 84,
      "feedback": "Clear idea and a careful week of readings. Next time, compare with the school's official gauge.",
      "day": -2,
      "hour": 15,
      "id": "9ab74aca-c6af-5bec-b151-2e7f03bd4641",
      "team_id": null
     },
     {
      "by": "kaleb",
      "status": "submitted",
      "link": "https://example.org/demo/solar-lamp",
      "note": "A small lamp that charges in the sun and lights a desk in the evening.",
      "day": -1,
      "hour": 16,
      "id": "5a07f950-e152-5dea-b592-bc01b1726c92",
      "team_id": null
     },
     {
      "by": "hermela",
      "status": "joined",
      "id": "ff7989a4-38fa-5327-9bbd-f953e82f62d6",
      "team_id": null
     }
    ],
    "id": "b7028b78-e160-5eae-9517-2be1e2317903",
    "previous_id": null
   }
  ],
  "courses": [
   {
    "key": "bio",
    "code": "BIOL 102",
    "title": "Biology: cells and how they work",
    "subject": "biology",
    "grade": "Grade 10",
    "color": "#16a34a",
    "teacher": "selam",
    "term": "t1",
    "sections": [
     "10A"
    ],
    "meets": "Mon and Thu, 11:00–11:45 · Biology room",
    "description": "Everything alive is made of cells. You learn the parts of a cell, how substances move in and out, and how enzymes control the reactions that keep it alive.",
    "syllabus": {
     "objectives": "- Name the main parts of animal and plant cells and say what each does\n- Compare diffusion, osmosis and active transport\n- Explain how temperature and pH change an enzyme's work\n- Read a results table, draw a graph and write a conclusion",
     "grading": "- Lab notebook: 30%\n- Short quizzes: 20%\n- Term project: 20%\n- Final exam: 30%",
     "textbook": "Your Grade 10 Biology student textbook: the chapters on cells and on enzymes. Extra reading: OpenStax Concepts of Biology, chapters 3 and 4 (free online).",
     "office_hours": "Friday, 12:30–13:30, Biology room.",
     "policies": "- Draw with a sharp pencil and label with a ruler\n- Write results down during the experiment, not afterwards\n- Wash your hands after practical work; no food in the Biology room"
    },
    "units": [
     {
      "key": "w1",
      "title": "Week 1: Inside a cell",
      "summary": "The parts of a cell and their jobs.",
      "day": -7,
      "id": "3dfa1c36-98ee-5f70-af52-5ac992d395bd"
     },
     {
      "key": "w2",
      "title": "Week 2: In and out of the cell",
      "summary": "Diffusion, osmosis and active transport.",
      "day": 0,
      "id": "1121c012-893f-535e-b633-f9dd496c48e1"
     },
     {
      "key": "w3",
      "title": "Week 3: Enzymes",
      "summary": "How cells control their reactions.",
      "day": 7,
      "id": "a534b10d-c37f-5622-ad26-934002d5791b"
     }
    ],
    "lessons": [
     {
      "key": "l1",
      "unit": "w1",
      "kind": "lecture",
      "title": "The parts of a cell",
      "minutes": 45,
      "room": "Biology room",
      "day": -7,
      "hour": 11,
      "lab": "cell-explorer",
      "slides": "# The parts of a cell\nBIOL 102 · Lecture 1\n---\n## In both animal and plant cells\n- **Nucleus**: holds the DNA\n- **Mitochondria**: release energy\n- **Cell membrane**: controls what goes in and out\n- **Ribosomes**: make proteins\n---\n## Only in plant cells\n- Cell wall\n- Chloroplasts\n- A large permanent vacuole",
      "body": "Think of a cell as a small workshop. The nucleus keeps the instructions, ribosomes build proteins from them, and mitochondria release the energy the work needs. The membrane is the door: it decides what comes in and goes out.\n\nPlant cells have three extra parts: a stiff **cell wall** for support, **chloroplasts** that catch light, and a large **vacuole** that keeps the cell firm.",
      "takeaways": "- Structure fits function\n- Plant cells also have a wall, chloroplasts and a large vacuole",
      "resources": "OpenStax Concepts of Biology, chapter 3 | https://openstax.org/details/books/concepts-biology",
      "id": "1003dc3e-08f2-544b-af60-950c3a877f21",
      "unit_id": "3dfa1c36-98ee-5f70-af52-5ac992d395bd"
     },
     {
      "key": "l2",
      "unit": "w2",
      "kind": "lecture",
      "title": "Diffusion and osmosis",
      "minutes": 45,
      "room": "Biology room",
      "day": 0,
      "hour": 11,
      "lab": "membrane-diffusion",
      "slides": "# Diffusion and osmosis\nBIOL 102 · Lecture 2\n---\n## Diffusion\nParticles spread from **high** to **low** concentration\n---\n## Osmosis\nWater moves through a partly permeable membrane towards the more concentrated solution\n---\n## Predict\nA potato strip is left in very salty water. Will it get longer or shorter?",
      "body": "**Diffusion** needs no energy from the cell: particles move at random, so more of them leave a crowded place than enter it.\n\n**Osmosis** is the diffusion of water through a partly permeable membrane. In salty water, water leaves a potato's cells and the strip becomes shorter and soft.\n\n**Active transport** is different. It moves substances from low to high concentration, so it needs energy. Root hairs use it to take in minerals.",
      "takeaways": "- Diffusion and osmosis need no energy from the cell\n- Active transport goes against the concentration and needs energy",
      "resources": "",
      "id": "4c4f3dc6-e344-5121-82fc-7ebf62368600",
      "unit_id": "1121c012-893f-535e-b633-f9dd496c48e1"
     },
     {
      "key": "l3",
      "unit": "w3",
      "kind": "lab",
      "title": "Lab session: enzymes and temperature",
      "minutes": 60,
      "room": "Biology room",
      "day": 7,
      "hour": 11,
      "lab": "enzyme-lab",
      "body": "You will measure how fast an enzyme works at six temperatures.\n1. Keep the pH and the amount of enzyme the same\n2. Change only the temperature\n3. Repeat each reading twice and find the average\n4. Draw a graph and mark the best temperature\n\nAbove the best temperature the enzyme's shape changes and it stops working: it is **denatured**.",
      "takeaways": "- Change one thing at a time\n- Too much heat denatures an enzyme",
      "resources": "",
      "id": "b0f104ce-5ee7-5136-ac9d-837a2137ec2a",
      "unit_id": "a534b10d-c37f-5622-ad26-934002d5791b"
     }
    ],
    "assignments": [
     {
      "key": "a1",
      "title": "Potato strips: explain the results",
      "points": 20,
      "day": 4,
      "instructions": "Three potato strips, each 50 mm long, were left for an hour. In pure water the strip grew to 53 mm, in weak salt water it stayed at 50 mm, and in strong salt water it shrank to 46 mm.\n1. Find the percentage change in length for each strip. (6)\n2. Explain each result with the word osmosis. (9)\n3. Which solution is closest to the inside of the potato cells? Say why. (5)",
      "id": "f963b1d4-b5b1-5447-9de6-71abd0aefadf"
     }
    ],
    "announcements": [
     {
      "key": "n1",
      "title": "Bring your lab notebook",
      "day": -6,
      "pinned": true,
      "body": "You need it for every Thursday lesson. Put the date, the aim and a results table ready before we start.",
      "id": "6d23ec59-f31b-5d49-9d76-e39f3e97d947"
     }
    ],
    "id": "edcb7dfe-dfe3-55ef-b0a0-5b829ab2b3c9",
    "section_ids": [
     "db3dcd9a-6450-5480-bd46-89e402013872"
    ],
    "term_id": "fa41649d-22d7-55fe-b593-14b32713cc82"
   },
   {
    "key": "code",
    "code": "CODE 100",
    "title": "Programming with Python",
    "subject": "coding",
    "grade": "Grade 9",
    "color": "#0e8a8a",
    "teacher": "dawit",
    "term": "t1",
    "sections": [
     "9B"
    ],
    "meets": "Tue and Fri, 09:30–10:15 · Computer room",
    "description": "Write real programs from the first lesson. You start with short instructions and finish with a program that solves a problem you chose yourself. Everything runs in the browser.",
    "syllabus": {
     "objectives": "- Store and change values with variables\n- Make decisions with if, elif and else\n- Repeat work with loops\n- Split a program into functions and test each one\n- Find and correct your own mistakes",
     "grading": "- Weekly programs: 40%\n- Two short tests: 20%\n- Term project: 40%",
     "textbook": "No book to buy. We use the lecture notes and the free Python tutorial at docs.python.org.",
     "office_hours": "Tuesday, 13:00–14:00, Computer room.",
     "policies": "- You may look things up, but you must be able to explain every line you hand in\n- Save your work at the end of each lesson\n- Help a classmate with questions, not by typing for them"
    },
    "units": [
     {
      "key": "w1",
      "title": "Week 1: First programs",
      "summary": "Output, input and variables.",
      "day": -7,
      "id": "69663be2-6483-53ba-aca4-027dac1bef35"
     },
     {
      "key": "w2",
      "title": "Week 2: Decisions",
      "summary": "Programs that choose.",
      "day": 0,
      "id": "06cbaa16-5ba4-5d11-97a5-e3ff432e9237"
     }
    ],
    "lessons": [
     {
      "key": "l1",
      "unit": "w1",
      "kind": "lecture",
      "title": "Variables and input",
      "minutes": 45,
      "room": "Computer room",
      "day": -6,
      "hour": 9,
      "slides": "# Variables and input\nCODE 100 · Lecture 1\n---\n## A variable is a name for a value\n`price = 12`\n---\n## Ask the user\n`name = input('Your name? ')`\n---\n## Watch out\n`input()` always gives **text**. Use `int()` to get a whole number.",
      "body": "A program is a list of instructions that run from top to bottom.\n\nTry these lines in the Python playground:\n1. `price = 12`\n2. `count = int(input('How many pens? '))`\n3. `print('You pay', price * count, 'birr')`\n\nWithout `int()`, Python keeps the answer as text, and 12 times the text \"3\" repeats it twelve times. Try it and see.",
      "takeaways": "- A variable is a name for a value\n- input() gives text; int() turns it into a whole number",
      "resources": "The Python tutorial | https://docs.python.org/3/tutorial/",
      "id": "8bd3c45a-ce3a-5e84-967f-5ac05cb344b0",
      "unit_id": "69663be2-6483-53ba-aca4-027dac1bef35"
     },
     {
      "key": "l2",
      "unit": "w2",
      "kind": "lecture",
      "title": "Making decisions with if",
      "minutes": 45,
      "room": "Computer room",
      "day": 1,
      "hour": 9,
      "slides": "# Making decisions\nCODE 100 · Lecture 2\n---\n## if, elif, else\nPython checks from the top and runs only the **first** block that is true\n---\n## Compare\n- `==` is equal to\n- `>=` is at least\n- `!=` is not equal to",
      "body": "Programs become useful when they can choose.\n\nTo turn a mark into a message, check the highest mark first: `if mark >= 85`, then `elif mark >= 50`, then `else`. If you check for 50 first, a mark of 90 stops there and never reaches the better message.\n\nThe lines inside each block must be indented by the same amount.",
      "takeaways": "- The order of the checks matters\n- One = stores a value; two == compare",
      "resources": "",
      "id": "65bd1710-e85b-5d78-8ec9-66dbe4c0f831",
      "unit_id": "06cbaa16-5ba4-5d11-97a5-e3ff432e9237"
     }
    ],
    "assignments": [
     {
      "key": "a1",
      "title": "Program 1: the shop bill",
      "points": 20,
      "day": 8,
      "instructions": "Write a program that asks for the price of one item and how many the customer buys, then prints the total.\n- If the total is 500 birr or more, take off 10%\n- Print a clear message with the unit, birr\n- Test it with at least three different inputs and paste what it printed\n- Write one sentence about a mistake you made and how you found it",
      "id": "5e5bfe46-c826-5dd9-87d3-935e84cddc0a"
     }
    ],
    "announcements": [
     {
      "key": "n1",
      "title": "Your project idea",
      "day": -1,
      "pinned": false,
      "body": "Start a list of small problems a program could solve at home or at school. We choose one each in week 4.",
      "id": "21360fb9-9fc5-5937-920f-ec8dbfc03834"
     }
    ],
    "id": "500cad7f-98a6-533b-a353-138136e07cf5",
    "section_ids": [
     "28d0b03d-1c1b-5c09-9055-e219db7b7e07"
    ],
    "term_id": "fa41649d-22d7-55fe-b593-14b32713cc82"
   }
  ],
  "id": "49ba09c9-644b-54bb-8415-0531291efedc"
 }
]$pilot$::jsonb);

do $$
declare
  monday date := date_trunc('week', now())::date;
  sc jsonb; x jsonb; c jsonb; sid uuid; teacher uuid; people jsonb; who uuid; pos int; at timestamptz;
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'schools' and column_name = 'is_demo') then
    raise exception 'Run the migration 20261220120000_askolar_pilot.sql first';
  end if;
  if to_regclass('public.community_posts') is null then raise exception 'Run the migration 20261221120000_askolar_community.sql first'; end if;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('brana.role_ok', '1', true);

  for sc in select jsonb_array_elements(doc) from pilot_in loop
    sid := (sc->>'id')::uuid;
    if exists (select 1 from schools where (id = sid and not is_demo) or (slug = sc->>'slug' and id <> sid)) then
      raise exception 'The address % belongs to a school that is not this demo. Nothing was changed.', sc->>'slug';
    end if;
    insert into schools (id, slug, name, name_am, city, region, about, tagline, color, accent, teacher_requests, listed, home, is_demo)
    values (sid, sc->>'slug', sc->>'name', sc->>'name_am', sc->>'city', sc->>'region', sc->>'about', sc->>'tagline', sc->>'color', sc->>'accent', false, true, '{"stats": true, "news": true, "clubs": true, "join": false}', true)
    on conflict (id) do update set name = excluded.name, name_am = excluded.name_am, city = excluded.city, region = excluded.region, about = excluded.about,
      tagline = excluded.tagline, color = excluded.color, accent = excluded.accent, teacher_requests = false, home = excluded.home where schools.is_demo;

    -- people: only accounts that the server marked as this demo person (app_metadata cannot be set by a user)
    people := '{}';
    for x in select jsonb_array_elements(sc->'people') loop
      select u.id into who from auth.users u where u.raw_app_meta_data->>'askolar_demo' = x->>'ref' limit 1;
      continue when who is null;
      update profiles set full_name = x->>'name', grade = coalesce(x->>'grade', ''), role = x->>'role', school_id = case when x->>'role' = 'parent' then null else sid end, independent = false, is_demo = true
       where id = who and role <> 'admin';
      if not found then raise exception 'The demo account % has no profile, or is an Askolar admin. Nothing was changed.', x->>'username'; end if;
      people := people || jsonb_build_object(x->>'key', who);
      if coalesce((x->>'admin')::boolean, false) then
        insert into memberships (user_id, school_id, role, source, status) values (who, sid, 'school_admin', 'manual', 'active')
        on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active';
      end if;
    end loop;

    for x in select jsonb_array_elements(sc->'terms') loop
      insert into school_terms (id, school_id, name, starts_on, ends_on, is_current)
      values ((x->>'id')::uuid, sid, x->>'name', monday + (x->>'from')::int, monday + (x->>'to')::int, coalesce((x->>'current')::boolean, false))
      on conflict (id) do update set name = excluded.name, starts_on = excluded.starts_on, ends_on = excluded.ends_on, is_current = excluded.is_current;
    end loop;
    for x in select jsonb_array_elements(sc->'sections') loop
      insert into school_sections (id, school_id, grade, name, homeroom_teacher)
      values ((x->>'id')::uuid, sid, x->>'grade', x->>'name', (people->>(x->>'homeroom'))::uuid)
      on conflict (id) do update set grade = excluded.grade, name = excluded.name, homeroom_teacher = excluded.homeroom_teacher;
    end loop;
    for x in select jsonb_array_elements(sc->'people') loop
      continue when people->>(x->>'key') is null or x->>'section' is null;
      insert into section_members (section_id, user_id)
      select (s->>'id')::uuid, (people->>(x->>'key'))::uuid from jsonb_array_elements(sc->'sections') s where s->>'name' = x->>'section'
      on conflict (user_id) do update set section_id = excluded.section_id;
    end loop;
    for x in select jsonb_array_elements(sc->'events') loop
      insert into school_events (id, school_id, title, kind, starts_on, ends_on, details, public)
      values ((x->>'id')::uuid, sid, x->>'title', x->>'kind', monday + (x->>'from')::int, monday + (x->>'to')::int, x->>'details', (x->>'public')::boolean)
      on conflict (id) do update set title = excluded.title, kind = excluded.kind, starts_on = excluded.starts_on, ends_on = excluded.ends_on, details = excluded.details, public = excluded.public;
    end loop;
    for x in select jsonb_array_elements(sc->'news') loop
      insert into news (id, date, tag, title, body, school_id) values ((x->>'id')::uuid, current_date, x->>'tag', x->>'title', x->>'body', sid)
      on conflict (id) do update set date = excluded.date, tag = excluded.tag, title = excluded.title, body = excluded.body;
    end loop;

    -- clubs: posts and replies need their author's account, so they come only with the demo accounts
    for c in select jsonb_array_elements(sc->'clubs') loop
      insert into communities (id, slug, name, name_am, kind, school_id, description, visibility, join_rule)
      values ((c->>'id')::uuid, c->>'slug', c->>'name', c->>'name_am', 'club', sid, c->>'description', 'public', c->>'join')
      on conflict (id) do update set name = excluded.name, name_am = excluded.name_am, description = excluded.description, visibility = excluded.visibility, join_rule = excluded.join_rule, status = 'active';
      insert into community_members (community_id, user_id, role)
      select (c->>'id')::uuid, (people->>k)::uuid, case when k = c->>'leader' then 'leader' else 'member' end
      from (select c->>'leader' k union all select jsonb_array_elements_text(c->'members')) z where people ? k
      on conflict (community_id, user_id) do update set role = excluded.role;
      insert into community_posts (id, community_id, author_id, kind, title, body, starts_at, ends_at, place, is_public, pinned, created_at)
      select (o->>'id')::uuid, (c->>'id')::uuid, (people->>(o->>'by'))::uuid, o->>'kind', o->>'title', o->>'body', z.s, z.s + make_interval(hours => (o->>'hours')::int), coalesce(o->>'place', ''),
        coalesce((o->>'public')::boolean, false), coalesce((o->>'pinned')::boolean, false), (monday + (o->>'day')::int)::timestamptz + interval '16 hours'
      from jsonb_array_elements(c->'posts') o, lateral (select (monday + (o->>'starts')::int)::timestamptz + make_interval(hours => (o->>'hour')::int) s) z where people ? (o->>'by')
      on conflict (id) do update set title = excluded.title, body = excluded.body, starts_at = excluded.starts_at, ends_at = excluded.ends_at, place = excluded.place, is_public = excluded.is_public, pinned = excluded.pinned, created_at = excluded.created_at, hidden = false;
      insert into community_comments (id, post_id, author_id, body, created_at)
      select (r->>'id')::uuid, (o->>'id')::uuid, (people->>(r->>'by'))::uuid, r->>'body', (monday + (r->>'day')::int)::timestamptz + interval '18 hours'
      from jsonb_array_elements(c->'posts') o, jsonb_array_elements(coalesce(o->'replies', '[]')) r where people ? (o->>'by') and people ? (r->>'by')
      on conflict (id) do update set body = excluded.body, created_at = excluded.created_at;
    end loop;

    pos := 0;
    for c in select jsonb_array_elements(sc->'courses') loop
      pos := pos + 1; teacher := (people->>(c->>'teacher'))::uuid;
      insert into courses (id, title, subject_id, grade, description, color, published, position, code, instructor_id, term_id, meets, syllabus, school_id, created_by)
      values ((c->>'id')::uuid, c->>'title', c->>'subject', c->>'grade', c->>'description', c->>'color', true, pos, c->>'code', teacher, (c->>'term_id')::uuid, c->>'meets', c->'syllabus', sid, teacher)
      on conflict (id) do update set title = excluded.title, subject_id = excluded.subject_id, grade = excluded.grade, description = excluded.description, color = excluded.color,
        published = true, position = excluded.position, code = excluded.code, instructor_id = excluded.instructor_id, term_id = excluded.term_id, meets = excluded.meets,
        syllabus = excluded.syllabus, school_id = excluded.school_id, created_by = excluded.created_by;
      insert into course_sections (course_id, section_id) select (c->>'id')::uuid, s::uuid from jsonb_array_elements_text(c->'section_ids') s on conflict do nothing;
      insert into course_units (id, course_id, position, title, summary, starts_on)
      select (u->>'id')::uuid, (c->>'id')::uuid, n, u->>'title', u->>'summary', monday + (u->>'day')::int from jsonb_array_elements(c->'units') with ordinality t(u, n)
      on conflict (id) do update set position = excluded.position, title = excluded.title, summary = excluded.summary, starts_on = excluded.starts_on;
      insert into lessons (id, course_id, position, title, body, resources, lab_id, minutes, unit_id, kind, slides, takeaways, scheduled_at, release_at, lecturer_id, room)
      select (l->>'id')::uuid, (c->>'id')::uuid, n, l->>'title', l->>'body', coalesce(l->>'resources', ''), coalesce(l->>'lab', ''), (l->>'minutes')::int, (l->>'unit_id')::uuid,
        l->>'kind', coalesce(l->>'slides', ''), coalesce(l->>'takeaways', ''), z.starts, case when coalesce((l->>'open')::boolean, false) then null else z.starts end, teacher, l->>'room'
      from jsonb_array_elements(c->'lessons') with ordinality t(l, n), lateral (select (monday + (l->>'day')::int)::timestamptz + make_interval(hours => (l->>'hour')::int) as starts) z
      on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, resources = excluded.resources, lab_id = excluded.lab_id, minutes = excluded.minutes,
        unit_id = excluded.unit_id, kind = excluded.kind, slides = excluded.slides, takeaways = excluded.takeaways, scheduled_at = excluded.scheduled_at, release_at = excluded.release_at,
        lecturer_id = excluded.lecturer_id, room = excluded.room;
      insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
      select (a->>'id')::uuid, (c->>'id')::uuid, n, a->>'title', a->>'instructions', monday + (a->>'day')::int, (a->>'points')::int, true from jsonb_array_elements(c->'assignments') with ordinality t(a, n)
      on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions, due_date = excluded.due_date, points = excluded.points;
      -- an announcement is signed by whoever is signed in, so the teacher signs it here (also when the teacher's account came later)
      delete from course_announcements where course_id = (c->>'id')::uuid and author_id is null;
      if teacher is not null then perform set_config('request.jwt.claims', json_build_object('sub', teacher, 'role', 'authenticated')::text, true); end if;
      insert into course_announcements (id, course_id, title, body, pinned)
      select (a->>'id')::uuid, (c->>'id')::uuid, a->>'title', a->>'body', coalesce((a->>'pinned')::boolean, false) from jsonb_array_elements(c->'announcements') a
      on conflict (id) do update set title = excluded.title, body = excluded.body, pinned = excluded.pinned;
      perform set_config('request.jwt.claims', '', true);
    end loop;

    -- parents: linked to their child, the way a family code would link them (only when both accounts exist)
    for x in select jsonb_array_elements(sc->'people') loop
      continue when x->>'parent_of' is null or not (people ? (x->>'key')) or not (people ? (x->>'parent_of'));
      insert into guardianships (guardian_id, student_id, relation, status) values ((people->>(x->>'key'))::uuid, (people->>(x->>'parent_of'))::uuid, 'parent', 'active')
      on conflict (guardian_id, student_id) do update set status = 'active';
    end loop;

    -- classes (with a join code that starts with DM): the teacher and the students of the demo school
    for x in select jsonb_array_elements(sc->'classes') loop
      insert into classes (id, name, subject_id, grade, description, color, code, owner_id, school_id, archived)
      values ((x->>'id')::uuid, x->>'name', x->>'subject', x->>'grade', x->>'description', x->>'color', x->>'code', (people->>(x->>'teacher'))::uuid, sid, false)
      on conflict (id) do update set name = excluded.name, subject_id = excluded.subject_id, grade = excluded.grade, description = excluded.description, color = excluded.color,
        owner_id = excluded.owner_id, archived = false where classes.school_id = sid;
      insert into class_members (class_id, user_id, role)
      select (x->>'id')::uuid, (people->>z.k)::uuid, z.r
      from (select x->>'teacher' k, 'teacher' r union all select jsonb_array_elements_text(x->'members'), 'student') z where people ? z.k
      on conflict (class_id, user_id) do update set role = excluded.role;
    end loop;

    -- competitions: for the demo school only (visibility 'school'), so nobody outside it sees them. Rounds follow each other, in the order of the file.
    -- The competition guards check dates against what is already saved, so they are stepped over here: build_pilot.py has checked the same rules.
    perform set_config('askolar.compete', '1', true);
    for c in select jsonb_array_elements(sc->'competitions') loop
      insert into competitions (id, title, subject, kind, summary, details, prize, color, starts_at, ends_at, minutes, visibility, school_id, for_schools, status, created_by, team_max, previous_id)
      values ((c->>'id')::uuid, c->>'title', c->>'subject', c->>'kind', c->>'summary', c->>'details', coalesce(c->>'prize', ''), c->>'color',
        (monday + (c->>'from')::int)::timestamptz, (monday + (c->>'to')::int)::timestamptz + interval '23 hours', nullif(c->>'minutes', '')::int, 'school', sid, true, 'published',
        (select (people->>(p->>'key'))::uuid from jsonb_array_elements(sc->'people') p where coalesce((p->>'admin')::boolean, false) limit 1), coalesce((c->>'team_max')::int, 1), nullif(c->>'previous_id', '')::uuid)
      on conflict (id) do update set title = excluded.title, subject = excluded.subject, summary = excluded.summary, details = excluded.details, color = excluded.color,
        starts_at = excluded.starts_at, ends_at = excluded.ends_at, minutes = excluded.minutes, status = 'published', team_max = excluded.team_max where competitions.school_id = sid;
      -- the questions are written once: a competition that someone has started can no longer change them (and their answer keys stay in competition_keys)
      insert into competition_questions (id, competition_id, position, prompt, options, points)
      select (q->>'id')::uuid, (c->>'id')::uuid, n, q->>'prompt', array(select jsonb_array_elements_text(q->'options')), coalesce((q->>'points')::int, 1)
      from jsonb_array_elements(c->'questions') with ordinality t(q, n) where not exists (select 1 from competition_questions where id = (q->>'id')::uuid);
      insert into competition_keys (question_id, correct) select (q->>'id')::uuid, (q->>'correct')::int from jsonb_array_elements(c->'questions') q where not exists (select 1 from competition_keys where question_id = (q->>'id')::uuid);
      for x in select jsonb_array_elements(c->'teams') loop
        insert into competition_teams (id, competition_id, name, code, captain_id, school_id)
        values ((x->>'id')::uuid, (c->>'id')::uuid, x->>'name', x->>'code', (people->>(x->>'captain'))::uuid, sid)
        on conflict (id) do update set name = excluded.name, captain_id = excluded.captain_id;
      end loop;
      insert into competition_entries (id, competition_id, user_id, school_id, team_id, answers, link, note, score, max_score, status, feedback, started_at, submitted_at)
      select (e->>'id')::uuid, (c->>'id')::uuid, (people->>(e->>'by'))::uuid, sid, nullif(e->>'team_id', '')::uuid, coalesce(e->'answers', '{}'), coalesce(e->>'link', ''), coalesce(e->>'note', ''),
        (e->>'score')::numeric, (e->>'max_score')::numeric, e->>'status', coalesce(e->>'feedback', ''),
        case when e ? 'day' then (monday + (e->>'day')::int)::timestamptz + make_interval(hours => (e->>'hour')::int) - interval '8 minutes' else (monday + (c->>'from')::int)::timestamptz end,
        case when e->>'status' = 'joined' then null else (monday + (e->>'day')::int)::timestamptz + make_interval(hours => (e->>'hour')::int) end
      from jsonb_array_elements(c->'entries') e where people ? (e->>'by')
      on conflict (competition_id, user_id) do update set team_id = excluded.team_id, answers = excluded.answers, link = excluded.link, note = excluded.note, score = excluded.score,
        max_score = excluded.max_score, status = excluded.status, feedback = excluded.feedback, started_at = excluded.started_at, submitted_at = excluded.submitted_at;
    end loop;
    perform set_config('askolar.compete', '', true);
  end loop;
end $$;

-- What is there now
select s.name as demo_school, s.slug as address,
  (select count(*) from profiles p where p.school_id = s.id and p.is_demo) as demo_people,
  (select count(*) from courses c where c.school_id = s.id) as courses,
  (select count(*) from lessons l join courses c on c.id = l.course_id where c.school_id = s.id) as lectures,
  (select count(*) from classes c where c.school_id = s.id) as classes,
  (select count(*) from competitions c where c.school_id = s.id) as competitions
from schools s where s.is_demo order by s.name;
commit;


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
