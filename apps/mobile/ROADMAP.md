# Supademy mobile: the road from the Flutter app to the full Supademy system

> **Order of work (2026-12-25):** the order of phases is now **Plan C**, in `docs/restructure/` (start with `4-decisions.md` and `progress.md`). This file stays as the plan for the Flutter parts, which Plan C schedules in its Phase 8. Plan C also limits the app to the phone-first products and says to stop rewriting labs in Dart.

**What "final functionality" means here.** Every task a person can do on the Supademy website can be done from the app, in one of three ways, chosen by what suits a phone:

- **N, native:** a full screen in the app. For the daily, short, on-the-move work: the student day, parents, tutor search and requests, competitions, books, notifications, quick jobs for teachers, tutors and school admins, and the labs that work well on a phone.
- **Q, quick job:** a small part of a bigger product, done in a few taps (take attendance, give a mark, accept a tutor request, send a notice).
- **B, big screen, opened from the app:** work that needs space or a keyboard (building courses and exams, school setup, running competitions, the Supademy team pages, labs with a large canvas). The app shows the website page inside the app with the person already signed in, says "best on a tablet or computer", and can send the link to their computer.

Nothing is left out: a page either has a native screen or opens inside the app signed in. **Parity is therefore measured by the route table** (`packages/contracts/routes.json`, 99 website routes): a route is "native" when it maps to a native screen, and "in the app" otherwise. The goal is not that every route becomes native, but that every route is reachable from the app signed in, and that every phone-native journey in `docs/device-split.md` is native.

Companion documents: `docs/connected-journeys.md` (eight journeys, step by step, with what is missing), `docs/device-split.md` (N, Q or B for each product), `docs/session-handoff.md` (the one sign-in).

**Status words:** done = built, tested and pushed; built = built and tested here but not tried on a phone or a live project; open = not started. Sizes are rough guesses for planning, not promises: S is about a day of focused work, M a few days, L a couple of weeks, and live testing can add time.

## Where we are (27 December 2026)

| Measure | Now |
|---|---|
| Website routes (the route table) | 100 |
| ...that open a native screen in the app | 85 |
| ...that open the website page inside the app | 15 (listed under "What still opens the website"; signed in once the one sign-in is tried on a phone) |
| Labs that run in the app | all 35, packed with the app, without internet |
| Books | open in the app's own reader; what was read, or saved whole, opens without internet |
| Bottom-bar places that are still website pages | the Supademy team's three |
| Flutter tests | 576 written, and `flutter analyze` is clean |
| Live checks against a real database | 16: the app's own data code with every migration, the demo schools and the row rules (`backend/tests/live/`) |
| Checks on GitHub | the app's tests, the unsigned iPhone build, and the app on a simulated iPhone and Android phone; see the latest run |
| Tried on a real phone | **no** (the web preview only) |
| Tried against a hosted Supabase project | **no** (a staging project is needed for real sign-in, file storage and live updates) |

**What still opens the website, on purpose:**
- Wide-screen work: a course's sections, fees and subtitles, lecture writing, running a competition, results tables, printing posters and report cards, the first setup and the Supademy team pages.
- Paying online: the pay page is the website's, because no payment is taken inside the app.
- Pages to read or show: about, privacy, a printable certificate, and the Python page.
- Parts of a class page: ratings, the table of all marks, adding a student who already has an account, and choosing which mission of a lab a challenge asks for.

**Blocking a person** works in the app and on the website once you apply migration `20270127120000`. Apple asks for it in apps where people post. What a blocked person writes in clubs and under class posts is not shown and sends no notification; notices and events by the school's staff still show, and whoever looks after a club or a class still sees everything in it.

**Built and tested:**
- **27 December, night:** the website's look across the app (its letters, cards, gold buttons, page headings and bottom bar); for teachers, writing exams, reading their results, and students with their records and logins; public profiles, projects, lab reports and a person's stories; the AI studio; help and how tutoring works; a class's challenges and leaderboard. Not tried on a real phone or against a real database.
- **27 December, evening:** the book reader and the library inside the app (go on reading, save a book on the phone, a PDF of one's own, reading aloud), and writing a whole course on the phone for tutors and teachers. Not tried on a real phone.
- **27 December, later:** blocking a person, a lecture's slides, videos and transcript with one's own notes, my portfolio, a tutor's earnings, and recording a short lesson with the phone's camera (not tried on a real phone).
- **27 December:** the school portal for each kind of person, the school admin's screens, class pages, the gradebook, Explore with clubs and stories, sign-up, password, certificate check, reviews, and lab and project entries.
- **Also since 07:00 on 25 December:** leaving a competition; teachers confirm school teams and judge competition entries; parents see what was paid for tutor courses; with no network the app shows what it last read; teachers answer questions asked on their lectures; school admins let in or decline people waiting to join.
- **App shell:** sign-in with the website account, language (English, Amharic, Afaan Oromoo), theme, the Supademy look, a role-based bottom bar (five places for each of six kinds of person, with a bell in the top bar and badges for waiting work), Home with a door per product and a card for the person's own work, web preview in a phone frame, Android debug build, unsigned iPhone build on GitHub.
- **Connected to Supabase:** the app reads the website's public settings, so a plain build is connected; Account shows whether it is.
- **One sign-in (built):** website pages inside the app are given the login (access token only, own address only). Not yet tried on a phone.
- **Links:** one route table shared by the website and the app; website links, notification links and `askolar://` links open the right place.
- **Student day:** courses with their weeks and lessons, to do, hand in a written answer or photos of paper work, marks, join a class with a code, lectures this week and asking a question, the school calendar, my attendance, report cards, exams (list, rules, one question at a time with a timer, result and review).
- **Compete:** list (open, soon, results, mine), enter alone, teams and team codes, my team, quizzes taken in the app, leaderboards for people, teams and schools, my entries, prizes and certificates. Lab challenge results and project entries open the website.
- **Parents:** linked children, 30 days of attendance, report cards, classes, exams, a family code to link a child, tutoring sessions and paying their fees, payment history.
- **Teachers:** classes with their codes, work waiting for a mark, give a mark and a comment, exam results, take attendance, the school's notice board and coming events.
- **Tutors:** requests, messages and a schedule of sessions (with their fees) and coming lectures.
- **School admins:** people (with the teacher code), notices and today's attendance report.
- **Labs:** all 34, running in the app. **Books:** the library with bookmarks, and the reader. **Notifications:** an in-app list with an unread count.
- **Capacitor trial** (`apps/capacitor/`): the website packaged as an app with a native feel. D1 keeps it as a fallback; it is not shipped.

## Decisions (settled)

- **D1, the shell:** Flutter stays the app. The Capacitor trial stays in its folder as a fallback and is not shipped.
- **D2, under-18 tutor requests:** a child's request goes to the linked parent first; the tutor sees nothing (no name, no message, no contact) until the parent approves. With no linked parent the request waits and the app helps them link one. Adults book directly. In-person requests still need a parent account. Enforced in the database (row-level security and functions) with SQL tests that prove a tutor cannot read an unapproved request.
- **D3, several roles:** Phase 1 builds only the parent's child switcher and the linked-account switcher. A design note (`docs/multi-role-design.md`) is written and I **stop for your review before touching any rule**.
- **D4, session handoff:** option A (built). Option B, a single-use code for the phone's own browser, stays written down for later. One change from the brief: the page gets no refresh token (see `docs/session-handoff.md`).
- **D5, email:** not now. "Open on a computer" goes to the person's own notifications; a clear place is left for an email provider.
- **D6, push:** a Supabase Edge Function fed by an outbox table that new notifications are added to, behind a switch that is off, so push needs only your Firebase and Apple keys. Each person's language is stored, and a notification is rendered in it when it is read, not when it is written.
- **D7, session fees:** yes, in Phase 2: tutor sessions and a timetable (request, approved, scheduled sessions, done, fee), the fee recorded per session and paid through the existing pay function. No new payment provider until you confirm Chapa or telebirr after I check their current documentation.
- **Left out on purpose:** signing a computer in by scanning a QR code with the phone (needs a security design first) and telebirr (later).

## The route to the end: phases, each ending in a stop

A phase is **done** only when: its journeys work end to end in demo mode (and in a staging project once you provide one), the names and order match the website, the screenshots are taken (phone at 380 px, tablet, desktop, light and dark), and `flutter analyze`, `flutter test`, the SQL tests and the website's browser tests pass. Every database change is a new migration file with SQL tests, **applied by you**, never by me on a live project. After each phase I stop for your review.

| # | Phase | Size | Status |
|---|---|---|---|
| 0 | Foundation: shell, look, bar, student day, Compete, parents, teachers, Labs 11/29, Books, exams | | **done** |
| 1 | Connection layer: links, one sign-in, notifications, Next up, switcher, search, sharing | L | **mostly done**: links, bar, one sign-in, notifications, Next up and the app's switcher, search and sharing; the website's switcher, push, and your review of `docs/multi-role-design.md` open |
| 2 | Tutors, native, with the parent step, sessions and fees | L | **done**: search, profile, request, parent step, chat, sessions, timetable and session fees, in the app and on the website (not tried on a phone or a live project) |
| 3 | Parents, finished: marks, approvals, fees, school notices | M | **done** in the app: told about marks, approvals, session fees, course fees (migration `20270115120000`), school notices, payment history, how many have read a notice (migration `20270118120000`) |
| 4 | Compete, finished: native quiz rounds, team management, certificates | M | **done** in the app, with lab and project entries |
| 5 | Student day, finished: hand in a photo, lecture notes and progress, courses and lessons, portfolio, lab results | L | **mostly done**: photo hand-in (migration `20270110120000`, not tried on a phone), courses with lessons, lab results saved to a lecture (migration `20270114120000`), test marks, lecture notes, lesson progress, portfolio |
| 6 | Quick jobs: teachers, tutors, school admins, judges | L | **mostly done**: attendance, marking, notices, today's report, people, judging, requests, timetable, approving people, lecture questions, a tutor's earnings, recording a short lesson |
| 7 | Big-screen products bridged, and the labs | L | **mostly done**: every lab is packed in the app, and wide pages open signed in with a note, and a course is written on the phone (weeks, lessons, files, homework); fees, sections and subtitles stay on the website |
| 8 | The phone's strengths and the release: push, offline, low data, store listings, signing | L | **built, waiting for your accounts and keys** (`docs/mobile-release.md`); real phones not tried |

### Phase 1: the connection layer *(mostly done)*

Small commits, one part at a time, pushed after each when the tests pass. Demo mode shows every new piece working with demo data.

| Part | What | Status |
|---|---|---|
| a | Links that open the right place: one route table for the website and the app | **done** |
| bar | The role-based bottom bar on the phone and the website's phone view, bell, badges, labels in three languages | **done** |
| b | One sign-in, and the app connected to Supabase through the website's own settings | **built** (not tried on a phone or a live project) |
| c | Notifications and settings: `profiles.lang`, templates rendered in the reader's language, per-kind settings, device tokens, the push outbox and Edge Function behind an off switch, `send_to_my_computer` | **built** (migration `20270101120000` for you to apply; the push function is written and its rules tested, but not deployed or tried against Firebase) |
| d | "Next up": `next_up()`, on the app's Home and the website's home | **done** (database function, the app's card and the website's card; the badge counts are still open) |
| e | The parent's child switcher and the linked-account switcher, and `docs/multi-role-design.md`. **Stop for your review before any rule changes** | **app done** (child switcher, accounts remembered by username only); the website's switcher is next; the design note awaits your review |
| f | Shared search: `search_all` over tutors, tutor courses, competitions, books, schools and clubs; public rows only | **done** in the app and on the website (a migration for you to apply) |
| g | Sharing: a tutor, a competition, a course or a certificate as a link through the phone's share sheet | **app done** (public pages and a competition); the website's buttons and link previews are next |

**Exit:** screenshots, test counts, the list of migrations for you to apply, and the taps before and after for journeys 4 and 6.

### Phase 2: Tutors (journeys 1 and 7)

- **Native for students and parents:** search and filters, tutor profile with intro video, reviews, the request with the parent step (D2), chat, weak-spot hints from marks, and the booking up to payment.
- **Sessions and fees (D7):** `tutor_sessions`, a timetable, reminders, a fee per session paid through the existing pay function, with the app reopening at the right screen after payment.
- **Database:** `request_tutor` change (status `awaiting_guardian`), `decide_tutor_request()`, `tutor_mark_shares` (off by default), `tutor_sessions`, `weak_spots()`, `suggest_tutors()`, a reminder scheduler, intro-video limits. SQL tests prove a tutor cannot read an unapproved request.
- **Website side:** the same parent-approval step on the website's tutor pages, so both agree. *Done (migration `20270106120000_askolar_tutor_parent_ok.sql`, for you to apply).*
- **Exit:** journey 1 and the parent half of journey 6 work in demo mode; tutor-side screens come in Phase 6.

### Phase 3: Parents, finished (journeys 2, 4 and 6)

- Marks as they arrive, tutor-request approvals, fee payments, and school notices with read receipts.
- **Database:** a guardian call in the marking trigger, `child_marks(student)`, a notification trigger for school notices (none today), `notice_reads` and `notice_read_counts()`.
- **Exit:** a new family can link a child, approve a tutor, pay, and read a school notice, all in the app.

### Phase 4: Compete, finished (journey 5)

- Native quiz rounds (answers checked on the server, the answer key never sent), team management (confirm members, leave a team), results and certificates as a share-able screen.
- **Database:** `team_suggestions(competition)`, team leave and confirm functions. Quiz and lab rounds keep the exam-style rules the arena already has.
- **Exit:** from a poster's QR code to a certificate, on the phone.

### Phase 5: The student day, finished (journey 3)

- **Hand in text and a photo of paper work** (private bucket with rules for the owner, the class teacher and a linked parent; size and type limits), lecture notes and progress, courses and lessons, portfolio and certificates.
- **Labs save a result to the course**, not only completion (`lab_results`), so a lecture can send a student to a lab and back with the result.
- **Database:** `submissions.attachments` and the bucket, `lab_results` and a teacher view of them (the lecture-to-lab link already exists: `lessons.lab_id`).
- **Exit:** journey 3 end to end in demo mode.

### Phase 6: Quick jobs (journeys 7 and 8)

- **Teachers:** attendance in two taps (`save_attendance` exists), marking as its own native tab, post a notice, answer a lecture question.
- **Tutors:** requests (accept or decline), chat, timetable, earnings, record a short lesson from the camera and publish it.
- **School admins:** approve people (`approve_school_request`), send a notice, today's attendance.
- **Judges:** score an entry.
- **Database:** `attendance_today(school)`, a timetable read (to check), short-lesson buckets with limits.
- **Exit:** journeys 7 and 8 work on a phone.

### Phase 7: Big-screen products bridged, and the other 18 labs

- Every big-screen page (Tutor Studio, Lecture Hall writing, exam and quiz building, school setup, report-card printing, running competitions, the Supademy team pages) opens in the app signed in, with the "best on a tablet or computer" note, "open on a computer" and the QR code that opens the page on the phone. Tutor Studio and Lecture Hall also get phone views: read, record, publish.
- **Labs:** the 18 labs that are not native yet are sorted into three: ones that can be made native (a `phone` flag on each simulation), ones that stay on the website but are marked phone-friendly, and ones that need a tablet (cell explorer, circuit builder, CAD, calculus, optics, body explorer and others).
- **Exit:** the route-table count shows every route reachable signed in, and the native share is reported against the plan above.

### Phase 8: The phone's strengths and the release

- **Built on 26 December, waiting for your accounts and keys** (`docs/mobile-release.md`): alerts on both phones, web links that open the app, icons and start screens, store text and privacy answers, signing, and a GitHub workflow that makes the Android bundle and sends the iPhone build to TestFlight. Website pages inside the app work as in a browser (questions, files, camera, microphone), and GitHub runs the app on a simulated iPhone and Android phone.
- **Built on 27 December:** a course kept on the phone for reading without internet, a data-saving switch, every lab of the website packed inside the app, my certificates, school pages, tutor courses for families and the tutor's own list of requests, links to a course or lesson, and a note on pages that are easier on a computer.
- **Still open:** badge counts from the database, and trying all of it on real phones.
- **Release steps:** R1 internal builds (APK and a TestFlight-style build); R2 a closed beta with real teachers and students on a staging project; R3 the store submission; R4 a staged roll-out.
- **Things the stores ask for:** done: a privacy page (`#privacy`, linked in the app's Me tab) and "Ask to delete my account" in the app and on the website (the team deletes by hand; migration `20270116120000`). Still yours: a contact address on that page, how long a deletion takes (Apple asks for it), a legal check of the text, and a terms page if you want one.
- **Store-review risks to check against the stores' current rules before submitting:** the website offers Google sign-in, and Apple may require an equivalent sign-in option if the app offers any third-party sign-in (the app is username and password only, so this matters only if Google sign-in is added to it); and selling digital courses through a payment page opened from an iPhone app may be treated differently from paying a person for a tutoring session. I have not verified either, so they are risks, not conclusions.
- **Child safety and privacy** stay as on the website: other students show as first name and initial, and the database enforces access.

## The connection layer, in detail (Phase 1)

1. **One sign-in everywhere.** *Built; see `docs/session-handoff.md`.* The app writes the person's login into the page's own storage, only for our own https address, never in a URL, without the refresh token, renewed while a page is open and cleared on sign-out. Not yet tried on a phone or against a project.
2. **Links that open the right place.** *Done.* One route table (`packages/contracts/routes.json`, a copy in the app). Android App Links and iPhone Universal Links need `/.well-known` files on the site and your signing details, which come with Phase 8. Notification links stay website `#...` routes, which the table maps to a native screen when there is one.
3. **One notification system.** *Open (part c).* Per-person language (`profiles.lang`), templates with parameters so each device renders in the reader's language, per-kind settings, device tokens for push, and the push outbox. Every product writes through `notify()`.
4. **"Next up".** *Open (part d).* One database function, `next_up()`, returns the few things this person should do next: a hand-in due, a booking to approve, an exam open, a round starting, attendance to take. Rules per role come from the existing tables under their policies. The app's Home and the website's home both call it.
5. **Hand off to a big screen.** *Open (part c).* `send_to_my_computer(link)` writes a notification to the person themselves; a big-screen page can show a QR code that opens the same page on the phone. Computer sign-in by QR is **not** proposed here.
6. **One person, several roles.** *Open (part e).* Per D3.
7. **Shared search.** *Open (part f).* `search_all(query, kinds, limit)` over tutors, tutor courses, competitions, books, schools and clubs; only public rows; same results on both.
8. **Payments.** *Phase 2.* One pay flow on the website; the app opens it and reopens at the right screen. Chapa is already a provider in `pay.mjs`. I will check Chapa's current documentation for the local mobile-money methods its checkout offers before promising any; telebirr directly would be a separate integration needing your merchant account.
9. **Sharing.** *Open (part g).* Share a tutor, a competition, a course or a certificate as a link through the phone's share sheet.

## Final state by product (the parity checklist)

N native, Q quick job, B big screen opened from the app signed in. "Now" is what exists today.

| Product | Final | Now | Phase |
|---|---|---|---|
| Home and the bar | N | N | done |
| Sign-in, sign-up, language, theme, settings | N | N | done |
| Notifications | N | N, with settings; push waits for keys | 8 |
| Learn: to do, marks, lectures, calendar, attendance, report cards, classes, exams | N | N | done |
| Learn: lecture notes and progress, courses and lessons, portfolio | N | N (others see a portfolio on its website page) | 5 |
| Learn: hand in a photo | N | built | 5 |
| Labs (34) | N | N, packed with the app | done |
| Books and the exam library | N | N | done |
| Tutors (search, profile, request, chat, sessions, fees) | N | N | done |
| Tutor's own work (requests, timetable, earnings, short lessons) | Q | Q | 6 |
| Tutor Studio (build courses) | N for the course itself, B for fees, sections and subtitles | B | 7 (done) |
| Compete (list, enter, teams, leaderboards) | N | N | done |
| Compete (quiz rounds, team management, certificates) | N | N | done |
| Running competitions, judging | B (score an entry: Q) | B, scoring Q | done |
| Parents (children, attendance, report cards, exams) | N | N | done |
| Parents (marks, approvals, fees, notices) | N | N | done |
| Teachers: classes, marking, gradebook, exam results | N / Q | N | done |
| Teachers: attendance, notices, lecture questions | Q | Q | done |
| Lecture Hall writing, exam and quiz building | B | B; a lecture's time Q | done |
| School admin: approvals, notices, today's attendance | Q | Q | done |
| School year, sections, calendar, families, classes, the school's page | B | N | done |
| Timetables and report-card printing | B | B | done |
| Schools, public pages | N | N | done |
| Explore (clubs, community posts, stories) | N to read and post short text; B to manage | N, and running a club N | done |
| Certificates | N view and share | N, and checking a code N; the printable page W | done |
| Supademy team pages | B | B | done |
| Search, sharing, Next up | N | N | done |

## Database needs (all new migration files with SQL tests; none applied by me)

| New | For |
|---|---|
| `profiles.lang`; `notifications.template`, `params`; `notification_prefs(user, group, in_app, push)`; `device_tokens(user, platform, token, seen_at)` | the notification system (Phase 1) |
| `next_up()` | Phase 1 |
| `send_to_my_computer(link)` | Phase 1 |
| `search_all(query, kinds, limit)` and search indexes | Phase 1 |
| a one-time handoff table and Netlify function | only if D4 chooses the code design |
| `weak_spots()`, `suggest_tutors(subject, grade)` | Phase 2 |
| `request_tutor` change (status `awaiting_guardian`), `decide_tutor_request()`, `tutor_mark_shares` | Phase 2, D2 |
| `tutor_sessions`, a reminder scheduler (Supabase `pg_cron` or a Netlify scheduled function), session fee columns | Phases 2 and 6, D7 |
| a guardian call in the marking trigger; `child_marks(student)` | Phase 3 |
| a notification when a school notice is posted (none today: `news` has no trigger), `notice_reads`, `notice_read_counts()` | Phase 3 |
| `team_suggestions(competition)`, team leave and confirm functions | Phase 4 |
| `submissions.attachments` and a private `submissions` bucket with rules for the owner, the class teacher and a linked parent; size and type limits | Phase 5 |
| `lab_results` and a teacher view of lab results (migration `20270114120000`, written; the lecture to lab link is `lessons.lab_id`) | Phases 5 and 7 |
| `attendance_today(school)`, a timetable read (to check) | Phase 6 |
| intro-video and short-lesson buckets with limits | Phases 2 and 6 |
| `account_roles` and an active-role switch | only after the D3 design review |

Website-only, no database: a `phone` flag on each simulation, the shared route table, an "Open in the app" hint on phones.

## Only you can provide

- A **staging Supabase project** for live tests (everything above is demo-mode-tested until then).
- A **Firebase project** (Android push) and an **Apple Developer account** (iPhone push and release); the app signing keys and your Android signing fingerprint and Apple team id for web links.
- The **app icon** artwork (there is a placeholder made from the website's mark).
- The **payment provider** choice, its account and its terms; an **email service** if you want email handoff.
- A **native speaker's review** of the Amharic and Afaan Oromoo text.
- For the privacy page: a **contact address**, **how long deleting an account takes**, a **legal check** of its text, and a **terms page** if you want one.
