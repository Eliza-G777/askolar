# Askolar mobile: the road to every feature

The website has 5 products, about 69 pages and 8 kinds of people. The phone app gets all of it in phases. Each phase ends with working, tested screens, and everything not yet native is still reachable through the website inside the app, so nothing is ever missing, only not yet native.

**How a phase works:** read the website's own data calls, reuse the database rules that already exist (the database decides who may see or change what, never the app), build the screens in English, Amharic and Afaan Oromoo, add widget tests and logic tests, then check it in the web preview and the APK. A phase never needs a database change unless it says so. If one does, it is a new migration file for you to apply.

## Phase 0: the app itself (done)
Sign-in with the website account, language and theme, the Askolar look, the web preview in a phone frame, the Android build, the iPhone build check on GitHub.

## Phase 1: reach everything, and the student's school work (done)
- Home with a door for Labs, Learn, Tutors, Compete, Schools, Explore and Books. The products that are not native yet open the website full screen with a Back button.
- Books: the library of textbooks, exams and guides, offline, with bookmarks.
- Learn: classes, to do, handed in, marked, lectures this week, the school calendar, my attendance.
- Hand in a written answer, join a class with a code, ask a question about a lecture.
- Notifications bell with unread count, mark as read, open the linked page.

## Phase 2: finish the student day (in progress)
Done so far: lectures this week, the school calendar, my attendance record and report cards (in Learn). Still to do, in this order:
- **Exams:** list, start, answer, submit, see the result and answers. Needs care: the database must keep answer keys hidden until allowed (it already does through its own functions; the app only calls them).
- **Lecture hall extras:** lecture progress ("done"), private notes, reading the teacher's answers to questions.
- **Courses:** open a course, its weeks and lessons, mark a lesson done.
- **Portfolio and certificates:** see them, share a certificate code.

## Phase 3: Compete (in progress)
- **Done (native):** the Compete page with Open now, Coming soon, Results and Mine; a detail sheet; join alone; make a team; join a team with its code; my entries and my prizes; the public leaderboard of a competition (people, teams, schools). Taking a quiz or sending a lab result stays on the website, where answers are checked.
- **Still to do:** team management (confirm members, leave), past winners, judging, certificates as files.
- Competitions: open now, coming soon, results and winners; enter alone or with a team; team management (invite, accept, leave).
- Challenges set by teachers; leaderboards and badges; my certificates.
- Needs: the competition rules already enforce who may enter (age, school, team size). The app only shows the messages.

## Phase 4: Tutors and families (families done; tutors still to do)
- **Done (native):** a parent gets a Family tab: the linked children, and for each child the last 30 days of attendance, recent days away, published report cards, classes with percentages, exams, labs and certificates. Linking a child with a family code works in the app. It uses `my_family`, `child_overview`, `report_card` and `use_family_code`, which check the link in the database.
- **Students and parents:** find a checked tutor (filters), a tutor's page and reviews, request a booking, tutor courses and the free preview lesson.
- **Parents (still to do):** approve a booking for a child, see attendance and report cards, pay a tutor's fee. Child-safety rules stay in the database: a child's data is only visible to the linked parent.
- **Payments:** the website handles the payment; the app opens it. The app never sees card details.

## Phase 5: Teachers and schools (teacher home done)
- **Done (native):** a teacher gets a Teach tab: stats (classes, students, work to mark, published exams), the work waiting for a mark (read the answer, give a mark and a comment), my classes with their join codes (tap to copy) and recent exam attempts. It reads the same tables as the website's teacher home, under the same row-level security.
- **Still to do for teachers:** attendance, marks entry, posting to a class, setting an assignment. **School admin and the Askolar team** have no native screens yet.
- **Teachers:** my classes, mark work (read the answer, give a mark and feedback), take attendance, enter marks, post to a class, set an assignment.
- **School admin:** people and approvals, sections and terms, notices, report cards.
- These screens are denser and often easier on a tablet; they are built after the student screens are solid.

## Phase 6: Explore, Labs and tutors' tools
- **Explore:** clubs, stories, community posts (the safe version: first name and initial only for other students).
- **Labs:** done so far: the Labs tab lists all 29 simulations; 11 of them run natively (pendulum, projectile, Ohm's law, forces and motion, unit circle, two dice, pH, graph transformer, predators and prey, titration, balancing equations); the other 18 open the website's lab. Still to do: the heavier labs (cell, body, heart, circuit builder, optics, calculus, CAD), a lab list with progress, saved projects.
- **Tutor Studio:** build a course, record a lesson, go live (camera and microphone permissions are needed).

## Phase 7: the phone's own strengths
- **One sign-in everywhere:** today the website pages inside the app ask for the login again. Phase 7 passes the app's session into them.
- **Push notifications** (Firebase for Android, Apple's service for iPhone). Needs a Firebase project and an Apple Developer account from you.
- **Offline lessons:** download a course for slow internet.
- **Links and QR posters:** open `askolar.netlify.app/#...` links and school QR codes straight into the app.
- **Release:** app icon and splash screen, signing keys, store listings, privacy page, review notes. iPhone release needs the Apple Developer Program and a Mac or a cloud build service.

## Things only you can provide
- Apple Developer account and Firebase project (Phase 7).
- App icon artwork (a PNG or a design).
- A native reader's review of the Amharic and Afaan Oromoo text.
- A staging Supabase project to test the live reads and writes (every phase).
