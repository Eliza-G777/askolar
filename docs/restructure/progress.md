# Plan C: progress log

A short running log, newest last. Each line says what was done, how it was checked, and what was decided on your behalf.

## 2026-12-25

- **00:03** The Plan C brief arrived. Stage 0 started.
- **02:05** Stage 0 finished: `1-baseline.md`, `2-inventory.md`, `3-design.md`, `4-decisions.md`, `file-map.csv`, `openapi.yaml`, `latency-test.html`. Documents only; no code changed.
- **02:05** You asked me to keep working until 08:30 without stopping and to take the best decision where I would have paused. **Every decision in `4-decisions.md` has a default that I am using.** Change any of them and I will follow. The extra decisions I took are listed in section 3 of that file (X1 to X3).
- Standing limits, unchanged: nothing is run on the live Supabase projects; no migration is applied by me; no secret goes in an app; no row rule is weakened.
- **Phase 1** (files moved, nothing else changed): committed. Full browser suite on a clean copy: two tests failed only while another run shared the machine, and both pass alone.
- **Quick wins:** a speed test page for real phones, the language written to the account only when it changes, badge counts without downloading rows, two partial indexes (migration for you).
- **Phase 2** (build and speed). Decided on your behalf:
  - **esbuild**, not Vite: each script is minified by itself and then joined, so the one shared `STEM` object keeps working. Nothing in the source changes how it runs unbuilt.
  - **Fonts are served by the site**, not by Google; **Amharic and Afaan Oromoo load only when chosen.**
  - **Low-data mode turns itself on for data saver or a 2G link**, not for "3G" (ordinary mobile links often report 3G, and a surprise would be worse than the saving).
  - **Not done: splitting demo code out of the 13 store files.** It would save about 38 KB, but it means reworking each file's private helpers. Better done with the data layer in Phase 3.
  - **Not done: loading each product's pages only when opened.** `STEM.pages` picks the first match in load order, so it needs one route table first (Phase 3).
  - **The budget is a ratchet:** CI fails above 355 KB of first-visit scripts; the target stays 300 KB.
  - **Sharing the machine makes browser tests fail** (the test server drops scripts). Parallel runs use a server with a longer queue.
- **03:26** Phase 1 and the quick wins pushed (`1f3ecc6`). The live site serves all 150 files exactly as that commit has them; private paths answer 404; a school's address opens.
- **Phase 3** (first part): contracts generated from the migrations, every database call checked against them in CI, the copied link rule reduced to one per side. Decided on your behalf:
  - **Checks, not generated app code**, for the other shared rules: the check fails when a copy differs, without reworking the screens that hold them.
  - **One data layer per app is not rewritten yet:** the checker already catches the drift it was meant to prevent; the rewrite comes with the API (Phase 5).
- **04:40** Phase 4, first part, committed (not yet pushed): faster access rules and one-call reads (two migrations for you), the load-test tools, the list-limit check, and live updates only where they matter. Checked: the database suite, the access-rule comparison (same rows for everyone), 164 app tests. Decided on your behalf:
  - **A student's or teacher's screen shows a new mark within two minutes** instead of at once, outside a chat or class page (decision D9).
  - **No clean-up or partitioning of old data** (decision D16): nothing is deleted until you agree retention periods.
  - **Kept boards only above 2,000 entries,** so small competitions are still exact and immediate.
- **05:02** Phase 3 and 4 pushed after the full browser suite passed on the built site (49 of 49). **Phase 5 started** with the rule you gave earlier (D2): a child's tutor request waits for a linked parent; the tutor sees nothing before a yes. Migration `20270106120000_askolar_tutor_parent_ok.sql` (yours to apply). Decided on your behalf:
  - **Requests from minors that no tutor has answered yet are moved back to waiting for a parent** when the migration runs (it asks their parents).
  - **Course places in a tutor's online course are not covered** by this rule: a child can still ask for one, and the tutor sees their name and note; parents are told and can stop it. Say if you want the same wait there.
  - **A parent link made with the child's own family code counts.** A child with a second "parent" account could approve themselves; closing that needs a teacher or phone check.
- **05:30** The phone app has its own Tutors screens (list, profile, request with the parent step, my requests, chat); 172 app tests pass. Sessions, timetable and fees (D7) are next in this product and need a new migration.
- **05:45** The tutor's side is native too (requests, messages). Pushed after the full browser suite passed on the built site (48 of 49; the one failure was a timing wait, fixed and rerun).
- **05:55** Parents are told when a child's work is marked (migration `20270107120000`, yours to apply). Decided on your behalf: only the child's first name travels, and the parent can switch it off with the Family group.
- **06:00** School notices tell the school's students and linked parents, and a parent's School tab in the app is native (migration `20270108120000`, yours to apply). Decided on your behalf: only events the school marked public are shown to parents (the existing rule), and the notice for a parent opens `#my/family/school`.
- **06:35** Competition quizzes are taken natively in the app (the database's own start, questions and hand-in). 184 app tests pass.
- **06:20** Phone app: Compete shows your team (members, invite code) and your certificates with a share link; teachers take attendance and mark natively; a school admin reads, posts and removes notices. 183 app tests pass. School notices for families (06:00) are pushed; the full browser suite passed first (49 of 49).
- **06:34 to 06:39** A teacher's School is the school's board and coming events; a school admin's People and Reports are native. 187 app tests pass.
- **06:50** A tutor's Schedule is native (coming lectures of their own courses). Found and fixed a live-only bug: the app's database client sorts descending unless told, so tutor chats showed upside down and the school's people list ran Z to A. Every sort now states its direction and a test guards it. 189 app tests pass.
- **06:55** The app's live data code runs against a real database for the first time (local Postgres, every migration, demo schools, PostgREST): 12 checks, reads and writes, all pass after the sort fix. Added to GitHub as its own workflow. Real Supabase Auth, Storage and Realtime still need a staging project.
- **07:26** Phone app: leave a competition; teachers confirm school teams (13 live checks). Website crawl in live mode against the local database: eight kinds of people, 85 pages each, no fault found (the only two errors come from server functions that do not run locally).
- **07:29** Parents see what was paid for tutor courses (14 live checks).
- **07:34** The app shows what it last read when there is no network. Decided on your behalf: kept per person, removed on sign-out, never sign-in, writes, exam or quiz papers or answer keys (15 live checks).
- **07:38** Judges mark competition entries from the phone (16 live checks, 201 app tests).
- **07:41** Preview cards for shared links (`netlify/functions/card.mjs`) and `docs/runbook.md`, pushed. Decided on your behalf: an ordinary server function, not an edge function (same runtime the site already uses, testable here); share buttons unchanged until it is seen live.
- **07:43 The live site answers 503 `usage_exceeded`** (Netlify has paused it). Nothing more is pushed to `main`; see `results.md`, first thing to do.
- **07:46** Found that the web preview no longer compiled (a 64-bit number in the offline code; phone builds were fine). Fixed, and the app's checks now build the web preview too. Deploys will skip pushes that change nothing on the website. These commits are local only.
- **08:00** The newest screens checked in Amharic and Afaan Oromoo on a 360 px phone: nothing overflows (208 app tests, analysis clean). The web preview loads for every kind of person with no errors. Committed locally, not pushed.
- **08:03** Found and fixed two sign-out faults in the app. Signing out with no network failed partway and left the person's saved data on the phone; a login ended by the server was never noticed (210 app tests). Committed locally, not pushed.
- **08:07** The website had the same fault: with no network, "Log out" kept the login and a reload signed the person back in. Confirmed with the library the site loads, fixed, with a browser test that failed before the fix. Committed locally, not pushed.
- **08:19** All 50 browser tests pass on the built site with the sign-out fix. GitHub checks for the last push (`e7ad71e`) passed. The live site still answers 503. Stopped here: the local commits wait for the Netlify account.
- **08:22** The database suite and the 16 live-data checks also pass on the final code. My test servers are stopped; only the iPhone preview runs.
- **08:50** Pushed the ten local commits at your OK (`e595ea9`). The live site still answered 503.
- **09:12** Phase 3 finished: the attendance rate, the competition phase and the phone menu now have one set of worked examples that the website and the app are both tested against. Two disagreements fixed: the app showed a higher attendance rate than the school, and a school admin with an independent teacher's account got the teacher menu on the website. 213 app tests and all 50 browser tests pass. Nothing in the database changed. Not done: type checking the JavaScript, translated database errors.
- **09:55** Phase 4: the website asks for each thing once per screen (student home 75 requests to 30, parent home 19 to 11), measured against the local database. Fixed two older faults found on the way: a sign-in during a slow start was lost, and a saved login arriving late was ignored. No database change.
- **10:15** A student's school work comes in one read (migration `20270109120000`, yours to apply): student home 18 requests, Learn 12, about 60 ms at 500,000 students.
- **10:20** First load test with 20 students at once: about 75 screens a second on the development PC, none failed. All 51 browser tests and the database suite pass.
- **11:00** Phone app and website: a photo of paper work can be handed in (migration `20270110120000`, yours to apply). Decided on your behalf: at most four photos of 5 MB, no PDF; a linked parent may open them; they cannot change after marking. Phase 5 (the API server) waits for your choice of where it runs (decision D1), so this Phase 8 item went first.
- **11:30** Phase 5: the API server and worker are written as Supabase Edge Functions, tested with a pretend Supabase (70 checks) and against the database (queue, limits, repeat protection). Nothing deployed. Decided on your behalf: the sign-in is checked with Supabase on each request; sign-up limit raised to 60 an hour per address (a class shares one); the AI tutor stays on Netlify (it uses Netlify's AI keys).
