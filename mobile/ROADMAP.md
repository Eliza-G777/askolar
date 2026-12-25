# Askolar mobile: one connected system on the phone and the big screen

This replaces the earlier feature-by-feature roadmap. The aim is no longer "every page twice": it is that **every part of Askolar connects**, with the phone for people on the move and the big screen for work that needs space. Companion documents: `docs/connected-journeys.md` (eight journeys, step by step, with what is missing) and `docs/device-split.md` (what is phone-native, a phone quick job, or big screen).

**Status words:** done = built and tested; uncommitted = built and tested but not committed; open = not started.

## Already built (kept)

- **App shell:** sign-in with the website account, language, theme, the Askolar look, Home with a door per product and a role-aware second card, the web preview in a phone frame, the Android debug build, the iPhone build check on GitHub. *(done)*
- **Student day:** to do, hand in a written answer, marked, join a class with a code, lectures this week and asking a question, the school calendar, my attendance, report cards. *(done)*
- **Exams:** list, rules, answer one question at a time with a timer, hand in, result and review; the database grades and keeps answer keys hidden until allowed. *(built and tested, 86 Flutter tests; uncommitted)*
- **Compete:** list (open, soon, results, mine), entering alone, teams, team codes, leaderboards for people, teams and schools, my entries and prizes. Quizzes and lab results open the website. *(done)*
- **Parents:** a Family tab with linked children, 30 days of attendance, report cards, classes, exams, a family code to link a child. *(done)*
- **Teachers:** a Teach tab with classes and codes, work waiting for a mark, give a mark and a comment, exam results. *(done)*
- **Labs:** the list of all 29, with 11 that run in the app. *(done)*
- **Books:** the offline library with bookmarks. *(done)*
- **Notifications:** an in-app list with unread count and mark as read. *(done)*
- **Capacitor trial** (`capacitor/`): the website packaged as an app, with its own native-feel layer. *(committed; not yet tried on a phone)*

## Decisions I need before Phase 1 starts

- **D1, the shell.** The "one sign-in everywhere" and "links that open the right place" jobs are very different in a Flutter shell (the app must pass a session into website pages and keep a route table in step) and in the Capacitor shell (the app *is* the website, so the sign-in, the routes and every page are shared for free; native screens would be added only where a phone needs them). **My recommendation:** build the shared pieces on the website side first (routes, notifications, "Next up", search, handoff links), because both shells use them; run the Capacitor trial on a real Android phone and an iPhone in parallel; decide the shell by what that shows. If you choose Flutter regardless, Phase 1 includes the session handoff below.
- **D2, under-18 tutor booking.** Today a student of any age can send an online request straight to a tutor. Proposal: under 18 (from `profiles.age_band`) goes to a parent first; the tutor sees it only after the parent approves.
- **D3, one person with several roles.** All database rules read one role per account. A true multi-role account touches every policy. Proposal: Phase 1 ships the switcher for **a parent's children** and for **linked accounts on one device**; real multi-role gets its own design review before any migration.
- **D4, session handoff design** (Flutter shell only): see the sketch below.
- **D5, email.** "Send to my computer" can always go to the person's notifications. Email needs a sending service from you (there is none today besides sign-in email).
- **D6, who sends push.** A Netlify function or a Supabase Edge Function. Needs the Firebase and Apple accounts either way.
- **D7, tutor fees.** Payments exist for tutor courses only. A fee per one-to-one session is a new product decision (price, refunds, who may charge).

## The connection layer (Phase 1)

1. **One sign-in everywhere.** *(built and tested with fakes, not yet tried on a phone or against a project: `docs/session-handoff.md`)* Flutter shell: the app already holds the session. Sketch for review (D4): the page inside the app gets the session by the app setting it in the page's own storage before the page starts, only for the Askolar address (checked on every navigation), never in a URL, removed on sign-out. Risk: the app and the page would hold the same refresh token, and Supabase rotates it, so one side's copy can go stale and sign the person out. Mitigation: the page owns refreshing while it is open, and the app takes the newest copy back when it closes. Alternative: a single-use code, exchanged by a Netlify function for a session, valid for about a minute, bound to the person and the target page; safer in logs, more moving parts. Capacitor shell: not needed.
2. **Links that open the right place.** One route table (a JSON file read by the website and copied into the app, the same way `sims.json` is). Android App Links and iPhone Universal Links need `/.well-known` files on the site and your signing details. Notification links stay website `#...` routes, which the table maps to a native screen when there is one.
3. **One notification system.** Add per-person language (`profiles.lang`), templates with parameters so each device renders in the reader's language, per-kind settings, and device tokens for push. Every product writes through `notify()`.
4. **"Next up".** One database function, `next_up()`, returns the few things this person should do next: a hand-in due, a booking to approve, an exam open, a round starting, attendance to take. Rules per role come from the existing tables under their policies. The app's Home and the website's home both call it.
5. **Hand off to a big screen.** `send_to_my_computer(link)` writes a notification to the person themselves; a big-screen page can show a QR code that opens the same page on the phone. Computer sign-in by QR is **not** proposed here.
6. **One person, several roles.** Per D3.
7. **Shared search.** `search_all(query, kinds, limit)` over tutors, tutor courses, competitions, books, schools and clubs; only public rows; same results on both.
8. **Payments.** One pay flow on the website; the app opens it and reopens at the right screen. Chapa is already a provider in `pay.mjs`. I will check Chapa's current documentation for the local mobile-money methods its checkout offers before promising any; telebirr directly would be a separate integration needing your merchant account.
9. **Sharing.** Share a tutor, a competition, a course or a certificate as a link through the phone's share sheet.

## Phases (stop after each, with screenshots at 380 px, tablet and desktop, light and dark)

1. **Connection layer.** The nine items above; Home on the app and on the website both show "Next up". *(links done and pushed; the role-based phone bar done and tested, uncommitted; the rest open)*
2. **Tutors**, phone-native for students and parents, and journey 1 up to the booking: search, filters, profile with intro video, reviews, chat, request with the parent step, weak-spot hints. *(open)*
3. **Parents:** children (done), attendance (done), marks, report cards (done), approvals, fees, school notices; journeys 2, 4 and 6. *(partly done)*
4. **Compete, finished:** team management, native quiz rounds, results, certificates and sharing; journey 5. *(partly done)*
5. **Student day, finished:** exams (built), marks, lecture progress and notes, courses and lessons, **hand in by photo**, portfolio and certificates; journey 3. *(partly done)*
6. **Quick jobs:** teachers (attendance, marking, notices, lecture questions), tutors (requests, chat, timetable, earnings, a short lesson from the camera), school admins, judges; journeys 7 and 8. *(Teach tab done)*
7. **Big-screen products bridged:** the lab list with results and a phone flag, Tutor Studio and Lecture Hall as view, record and publish, every big-screen page reachable with the handoff. *(lab list done)*
8. **The phone's strengths and release:** push live, offline lessons, low-data mode, store listings, privacy page, signing, the Android release, the iPhone build. *(open)*

Each phase is done when its journeys work end to end in demo mode and in a staging project, the names and order match the website, and `flutter analyze`, `flutter test`, the SQL tests and the website's browser tests pass.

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
| `lab_results` and a teacher view of lab results (the lecture to lab link already exists: `lessons.lab_id`) | Phases 5 and 7 |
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
