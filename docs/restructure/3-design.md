# Stage 0 · 3. Design

This is the design for Plan C. Nothing in it is built. It follows the brief's list in order: scale (section 2), the api and its queue (3), the web build (4), edge and caching (5), public pages (6), school sites (7), environments (8), observability and cost (9), the offline plan (10), and the risks and rollback of every phase (11). Every choice that needs you is collected in `4-decisions.md`, with my recommendation and the cost of each option; here they appear as D1, D2 and so on.

**Evidence tags** (same as `1-baseline.md`):
- **[measured]** I ran it and saw the number.
- **[counted]** I counted it in the code or the migrations.
- **[secondary]** it comes from a vendor's documentation or a web search made during this stage. Prices and limits change, so each one must be read again on the day you decide.
- **[estimated]** my arithmetic from the other kinds. The assumptions are next to it.
- **[not measured]** no evidence yet. The text says how to get it.

## 1. The design on one page

| # | The choice | Why, in one line | Section | You decide |
|---|---|---|---|---|
| 1 | **Every row has an owner** (a person or a school), written into the table and into its policy, and one generated test proves school A cannot see school B. | 73 of 94 tables carry no school today, so every school rule is a chain of joins. | 2.2 | D16 (retention) |
| 2 | **A screen costs at most 2 calls.** Whole-screen reads become database functions (security invoker, so the row rules still apply). | The student home makes about 50 database requests today. | 2.7 | D10 |
| 3 | **Nothing slow runs while a person waits.** Notices to a whole school, report cards, certificates, push and exports go through one queue table with retries and a dead-letter list. | One notice to 5,000 students must not be one request. | 3.5 | D18 |
| 4 | **`api/` is small** and only holds what needs a secret, a queue or another service. It runs as Supabase Edge Functions pinned to Frankfurt, next to the database. The eight Netlify functions move over one at a time. | Same place as the data, one set of secrets, about 1 ms to the database instead of about 100 ms. | 3.6 | **D1** |
| 5 | **The web gets a small build step (esbuild), not a rewrite.** Measured on the real files: all 89 scripts minified are 345 KB with brotli (from 570 KB on the wire today). Moving demo mode out and sending only the person's language takes that to about 267 KB for everything, before any per-page loading. | The 300 KB first-screen budget is reachable in step one. | 4 | D2, D6, D7 |
| 6 | **Public pages get real addresses** (`/tutor/…`, `/competition/…`) and a preview card for Telegram and WhatsApp. **Schools get `school.domain`.** | Link previews cannot read `#` addresses. | 6, 7 | D4, D8, D11 |
| 7 | **Two environments, one release order, a tested rollback.** | Today there is one database and no way to try a migration first. | 8 | D3 |
| 8 | **Errors, slow queries, the queue and the bill are visible** before people write to you. | Today an error is written to a log nobody reads, and only when a switch is on. | 9 | D17 |
| 9 | **Offline is an outbox of repeat-safe writes,** not a sync engine. | Our offline writes are the person's own rows. | 10 | |

**What it costs at the target** (500,000 students, 20,000 online at once), leaving out video, AI, SMS and payment fees: about **US$1,650 to 1,900 a month, about 0.33 to 0.38 US cents per student per month** [estimated, secondary; section 9.3]. About 70 to 80% of that is Supabase's charge per monthly active person. Video can be ten times everything else together (section 5.3), so it is the cost to design around.

**What I could not measure here,** and what each missing number changes: delay from Ethiopian phones (decides D5 and D4), the Supabase side of any query (decides compute size), whether `pg_cron`, `pg_net` and `pg_partman` are switched on in your project (decides D18), and which key type your project signs sessions with (decides how the api checks sign-in, 3.3). Section 6 of `4-decisions.md` lists the dashboard checks that answer these.

## 2. Scale design

### 2.1 The targets as numbers

The brief's targets: about 1,000 schools, 500,000 students, 50,000 teachers and tutors, 20,000 online at once. What each means for load, today and after the design:

| What | Today | After the design | Basis |
|---|---|---|---|
| Student home | 32 store calls, about 50 database requests, 5 to 6 rounds | **2 calls**, 1 to 2 rounds | [measured, counted] |
| A 10-minute morning rush (20,000 people open their home) | about 1,700 requests per second | about 67 per second | [estimated] 20,000 × 50 ÷ 600 s, then × 2 ÷ 600 s |
| The bell, 20,000 online | 333 requests per second (every 60 s) | about 170 per second of one-row reads (every 120 s), only while the tab is visible | [counted, estimated] |
| One big competition board, all 20,000 watching | 667 runs of the board query per second (every 30 s) | **one refresh per 10 to 30 s per board, whoever is watching** | [counted, estimated] |
| Live subscriptions | 20,000 people × 27 tables | 20,000 people × 0 tables; a few rooms (live class, chat, live board) only while that screen is open | [counted] |
| The teacher's marking badge | reads the whole submissions table every 90 s | reads one counter row | [counted] |
| Language setting | one `UPDATE` on every full page load | only when the person changes it | [counted] |
| First screen of script | 570 KB on the wire, 89 files before any screen | at most 300 KB; no page adds more than 150 KB (the brief's budget) | [measured] |

**The screen budget,** a rule for every key screen, checked in CI from Phase 4: at most 2 calls; lists default to 20 rows and never exceed 100; the response is at most 50 KB compressed; the server time is at most 200 ms at the 95th percentile at the target load. These are design targets, not measurements. The Phase 4 load test proves or fails them (2.8).

### 2.2 Every row has an owner

**Today** [counted]: 21 of 94 tables carry a `school_id`: `audit_log, challenges, classes, communities, competition_awards, competition_entries, competition_teams, competitions, courses, exams, memberships, news, profiles, report_cards, reports, school_events, school_pages, school_requests, school_secrets, school_sections, school_terms`. Of the 16 fast-growing tables I checked, 13 have none (notifications, attendance, submissions, attempts, lab progress, lesson progress, class posts, tutor messages, lab reports, push outbox, assessment scores, payments, lecture questions). A staff rule on any of them is a chain of joins through class or course membership, run for every row.

**The other 73, sorted by what they are** (a first pass from the table names and foreign keys; Phase 4 starts by checking it with you):

| Kind | Count | Rule | Tables |
|---|---|---|---|
| **Platform** | 7 | no owner; read by everyone or by the Askolar team only | `app_settings, labs, subjects, library_books, notification_templates, team_members, schools` |
| **Competition children** | 9 | take the owner from their competition (`school_id` there, or null for a platform-run one) | `competition_attempts, criteria, judges, keys, lab_keys, marks, prizes, questions, sponsors` |
| **Person-owned** | 21 | `user_id` is the owner; a school copy is added only where staff read them in bulk (marks, certificates) | `ai_usage, blog_comments, blog_likes, blog_posts, certificates, cv_profiles, device_tokens, family_codes, guardianships, lab_progress, lab_reports, notification_prefs, notifications, payments, projects, push_outbox, ratings, tutor_messages, tutor_profiles, tutor_requests, tutor_reviews` |
| **School context** | 36 | gain `school_id` | `assessment_scores, assessments, assignment_keys, assignments, attempts, attendance, badges, challenge_keys, challenge_submissions, class_members, class_posts, classroom_visits, community_comments/likes/members/posts/requests, course_announcements/members/prices/sections/units, exam_questions, lecture_notes, lecture_question_votes, lecture_questions, lesson_boards/items/progress/rooms, lessons, post_comments, post_likes, section_members, studio_files, submissions` |

**The rule.** `school_id uuid null` on every school-context table (null means an independent teacher or tutor, which Askolar supports). It is **set by a `before insert` trigger from the parent row** (`class_id → classes.school_id`), never by the client, so nobody can plant a row in another school. It is the first column of an index on every list the staff read, such as `(school_id, class_id, created_at desc)`.

**The policy pattern** (an illustration, not a migration):

```sql
-- staff of a school read that school's rows: one index lookup, no join chain
create policy staff_read on public.attendance for select to authenticated
  using ( school_id = any ( (select app.my_staff_school_ids()) ) );
-- a person's own rows
create policy own_read on public.submissions for select to authenticated
  using ( user_id = (select auth.uid()) );
```

`app.my_staff_school_ids()` is a `stable security definer` function that returns the schools a person staffs, from `memberships`, **evaluated once per statement** because it sits in a `(select …)`. [secondary: Supabase's performance guidance for row rules, from memory, not re-read in this stage.] It replaces the 207 policies' repeated joins (36 contain a subquery, and the helpers `is_platform_admin` and `is_educator` each appear in 22 of them) [counted].

**Why now.** Adding a column and backfilling it is cheap while the tables are small and expensive at 100 million rows. The same column makes four later jobs possible: partitioning and archiving per school (2.3), a per-school summary as a `group by` (2.4), switching a school off, and exporting or deleting one school without touching the others.

**Switch off, export, delete.** `schools.status` is `active`, `suspended` or `archived`. The helper above returns no schools for a suspended one, so its staff and students are shut out by the same rule that lets them in. Export is a job that writes each school-owned table, filtered by `school_id`, to a file in storage. Delete is a job that removes rows in dependency order after a 30-day wait. Both are jobs (3.5) because of their size.

**The proof.** One generated SQL test: for every table in the classification, a user of school A tries to read, insert, update and delete a row of school B and must get nothing or an error. The classification lives in one file (`backend/tables.yaml`), and a second test fails if any table in `public` is missing from it, so a new table cannot ship without an owner. Policy changes go one table per migration, each with its own SQL test, and each migration comes with a read-only `verify_*.sql` that you can run after applying it.

**How it is applied** (Phase 4): add the column as nullable, backfill in batches of 10,000 rows by a job, add the trigger, create the index (`create index concurrently` needs its own migration file with nothing else in it; check that against the migration runner), then switch the policy. **Risk:** a wrong policy can leak or lock people out. The mitigation is staging first, generated data at the target size, the cross-school matrix, and one table per migration.

### 2.3 The tables that will grow fastest

[estimated] from 560,000 people and the assumptions in the second column; real numbers arrive with the pilot.

| Table | New rows a year at the target | Assumption | How it is kept small |
|---|---|---|---|
| `notifications` | 75 to 300 million | 560,000 people × 2.5 to 10 a week × 52 | Monthly partitions. Read ones deleted after 90 days, unread after 1 year. The bell reads a counter (2.4), not this table. |
| `push_outbox` | as many as pushes sent | | Deleted 7 days after sending. Monthly partitions. |
| `attendance` | 100 million as built (one row per student per section per day: its key is `(section_id, user_id, day)`), up to 600 million if per-period registers are added | 500,000 × 200 days × 1 to 6 | `attendance_summary` per student and term. Raw rows partitioned by `day` (which is already in the key, so partitioning is allowed); a past year can be exported per school and removed on request. |
| `lesson_progress` | up to 100 million | one row per person per completed lesson (its key is `(user_id, lesson_id)`) | Not append-only, so it grows with completions, not with visits. Archived when a course closes. |
| `submissions` | about 30 million | 500,000 × 60 hand-ins | Stays: it is the record. Photos go to storage, not into rows. Indexed `(assignment_id)` and `(user_id, created_at desc)` (the second is missing today). |
| `assessment_scores` | about 50 million | 500,000 × 10 subjects × 10 marks | Stays: it is the record. Report cards read a snapshot (2.4). |
| `attempts` (exams, quizzes) | 20 to 50 million | | Kept 2 years, then only the summary. |
| `tutor_messages`, `class_posts` | tens of millions | | Monthly partitions. Kept 2 years. |
| `classroom_visits` | about 50 million | 500,000 × 100 | Analytics only: monthly partitions, kept 90 days. |
| `audit_log` | 10 to 50 million | | Monthly partitions; 1 year online, then exported to a compressed file in storage. |
| `payments` | under 1 million | | Stays forever: legal records. |

**Partitioning rules.** Only tables that no other table points to are partitioned (a foreign key into a partitioned table must include the partition key, which is awkward). `pg_partman` is on Supabase's list of pre-installed extensions and is run by `pg_cron` [secondary: Supabase's extension guide]. Whether it is enabled in your project is a dashboard check (4-decisions, section 6).

**Retention periods are proposals.** Keeping children's records is a legal question as well as a storage question: D16 asks you and a local lawyer, and Phase 10 depends on the answer.

**A growth alarm.** A weekly check lists any table over 50 million rows, over 10 GB, or growing over 20% a month (9.1).

### 2.4 Summary tables: reads that must not scan

A read that adds up many rows is done once, by a job or a trigger, and read many times as one row. Tables updated by a job are preferred to materialized views, because a view is rebuilt in full. A materialized view is used only when a full rebuild takes under 5 seconds and runs at most hourly.

| Summary | Replaces | Updated by | Read by |
|---|---|---|---|
| `notification_counts (user_id, unread)` | a count over the person's notifications, every 60 s | a trigger on `notifications` (insert and read), as an `insert … on conflict do update` | the bell: one row by primary key |
| `competition_board_cache (competition_id, scope, payload, as_of)` | `competition_boards()` run per viewer every 30 s | a job every 10 to 30 s for open competitions only; frozen on close | every viewer; also cacheable at the edge for 10 s |
| `attendance_summary (student, class, term, present, late, absent, excused)` | counting attendance rows | a trigger, with a nightly check job | parents, teachers, dashboards, report cards |
| `report_card_snapshot (student, term, payload, published_at)` | `report_card()` (3 joins, 6 subqueries, 7 aggregates) run once per student, 6 at a time | the "publish report cards" job, in chunks by class | the report card page: one row |
| `class_leaderboard_cache` | `class_leaderboard()` on view | a job after marking changes (debounced) | class pages |
| `school_dashboard_daily (school_id, day, …)` | live counts on the school dashboard | a nightly job | school admin |
| `platform_counters` | `platform_stats()` | a nightly job | the front page and the team |

**Hot-row warning.** A counter updated by many writers at once can queue on one row. A person's own `notification_counts` row has few writers; a school-wide counter would not, which is why school totals are a nightly job and not a trigger.

### 2.5 Connections, compute, and limits that are not the database

**Connections.** The apps never open database connections. They call PostgREST over HTTP, which pools them. "20,000 online" is a request rate (2.1), not 20,000 connections. The api and the worker use the **transaction pooler**, not a direct connection [secondary: Supabase's connection guidance]. Compute sizes [secondary, from earlier in this stage; larger sizes are on Supabase's pricing page, not re-read]: Micro about US$10 (60 direct and 200 pooled connections), Small US$15 (90 and 400), Medium US$60 (120 and 600), Large US$110 (160 and 800).

**When to move up a compute size, or add a read replica.** Signs, watched weekly (9.1): CPU over 60% at the peak for 15 minutes, a cache hit ratio under 99%, connections over 70% of the pooler's limit, the 95th percentile of a key screen's function over 200 ms, disk over 70%. A **read replica** helps when reads dominate the CPU and the heavy reads can be a second or two behind: leaderboards, dashboards, search, public lists. It must not serve a read that follows the person's own write. A replica is billed as another database [secondary]. Which of the apps' calls go to it is read from Supabase's documentation on the day it is built.

**Sign-in limits are per IP address, and schools share one address** [secondary: Supabase's Auth rate-limit page]. By default Supabase allows **30 sign-ups or sign-ins per 5 minutes per IP address, and 150 token refreshes per 5 minutes per IP address**. A class of 45 students signing in together from one school connection, or from phones behind one mobile-carrier address, would see "too many requests" errors for the last 15. The limits can be raised in the dashboard (Authentication → Rate Limits) or by the Management API. This must be raised **before the first pilot class**; it is on the checks list in `4-decisions.md`. Server-side calls share the server's address unless IP forwarding is switched on (`Sb-Forwarded-For`). Whether our `users` and `signup` functions' admin calls count against these limits is **[not measured]**; test it on staging.

**Monthly active people are the biggest bill** (9.3). Supabase charges per person who signs in or refreshes a session in the month. Nothing in this design reduces it; the design only avoids adding to it.

### 2.6 Live updates (Realtime)

**Today** [counted]: every signed-in person opens one Realtime connection and subscribes to Postgres Changes on 27 tables (`live.js`), and the page redraws on a 60-second check as well. [secondary] Postgres Changes are processed on one thread, and each change is checked against each subscriber's row rules, so the work grows with changes × subscribers. A compute upgrade does not help much. Supabase's own guidance at scale is Broadcast, or a separate public table without row rules. The Pro plan's default is 500 connections at once, adjustable [secondary]; the real limit of your project is **[not measured]**.

**Design** (D9), in three levels, cheapest first:

1. **Most screens do not need push at all.** They refresh when opened, when the tab becomes visible again, and by pull-to-refresh. The 27-table subscription goes.
2. **The bell and the badges poll a one-row counter** (`notification_counts`, 2.4) every 120 s with jitter, only while the tab is visible, with the interval doubling up to 10 minutes while nothing changes. At 20,000 online this is about 170 reads per second of one row by primary key, which is small.
3. **Rooms that must be instant** use a channel that exists only while the screen is open: a live class, a tutor chat, a competition board during a live round. Chat and class posts can use Postgres Changes with a filter on one id, because only the few people in that room subscribe. A live board or a "class is starting" signal uses **Broadcast from the database**: a trigger calls `realtime.send(payload, event, topic, true)`, and a policy on `realtime.messages` lets only the right people join [secondary: Supabase's Broadcast and Realtime Authorization pages]. **Gotchas from those pages:** messages are kept 3 days and the table is partitioned by day, and today's partition is created when a client first connects, so a broadcast sent before anyone has connected can fail with a warning. Our clients connect at sign-in, so this is mostly theoretical, but a test must cover it.

**Cost of the change:** a new notification appears in up to two minutes instead of within a second (and the bell already polls every 60 s today). I think that is acceptable. Say so if it is not.

### 2.7 Whole-screen reads: at most 2 calls

A whole-screen read is a Postgres function the app calls once. It is **`security invoker`**, so the person's row rules apply to everything inside it, **`stable`**, with a fixed `search_path`, every array bounded, and its output capped.

| Screen | Function | Returns | Calls today → target |
|---|---|---|---|
| Student home | `student_home()` | the person's basics, today's items, "Next up", classes with counts, unread count, the last 3 notices, certificate count | about 32 → 1 |
| Lecture page | `lecture_page(id)` | the lecture, its notes, the person's progress, the open questions (first page), the linked lab | about 19 → 1 to 2 |
| Tutor profile | `tutor_profile(slug)` | profile, reviews (first page), next free slots, whether a request is allowed | about 21 → 1 |
| Parent's family view | `family_overview()` | each child with attendance summary, latest marks, fees due | several per child → 1 |
| Competition page | `competition_page(id)` | the competition, my entry or team, the board snapshot, rounds | about 20 → 1 to 2 |
| School dashboard | `school_dashboard()` | the day's summary from `school_dashboard_daily` plus today's absences | many → 1 |
| Marking queue | `marking_queue(class_id, page)` | the next 20 hand-ins to mark, with the count | whole-table read → 1 |

`next_up()` and `search_all()` already exist as migrations that are waiting for you to apply them (`20270102120000`, `20270103120000`).

**When it is an api endpoint and not a function:** only when it needs a secret, an outside service, or a cache shared by many people (public pages). Everything else stays in the database, so the rules are enforced where the data is.

**A list without a limit fails the build.** From Phase 4, a CI script scans `assets` and the Dart code for table reads with no `limit`, `range`, single-row filter or paging, and fails on new ones. Its first run is the list I already made: 103 reads with no limit, 75 with `select *`, 8 that page through a whole table [counted].

### 2.8 The load test (Phase 4)

On a staging copy (a local Postgres or the staging project), a generator script creates 1,000 schools and 500,000 students with realistic classes, submissions and notifications. A load tool (k6 is free) replays the traces of the 7 key screens through PostgREST at 300 requests per second, which is about twice the morning-rush figure. The test **passes** when the 95th percentile of each whole-screen function is at most 200 ms, there are no sequential scans on the large tables (`EXPLAIN` plans are kept), and the error rate is under 0.1%. The result and the fixes go into `results.md`. [not measured: this is the plan, not a result.]

## 3. The api and the queue

### 3.1 What goes where

Three questions, asked in order for every new feature:

1. **Can the database enforce it and return it in one call?** Then it is a database function (2.7). This is the default.
2. **Is it plain reads and writes of the person's own rows?** Then the app calls the table directly and the row rules decide.
3. **Does it need a secret, another company's service, or more time than a request should take?** Only then it is `api/`, and anything slow is put in the queue (3.5) and answered with a job id.

**What exists today** [counted]: eight Netlify functions (`classroom, config, pay, report, setup, signup, tutor, users`) plus one shared file (`netlify/lib/report.mjs`). Six hold the service-role key (`classroom, pay, setup, signup, tutor, users`). They disagree on the sign-in header (`x-brana-auth` in some, `Authorization: Bearer` in others), they answer errors as `{ "error": "<an English sentence>" }` with no code, and each one asks Supabase who the caller is with a call to `/auth/v1/user` (for example `users.mjs` line 63). They all use the web-standard shape (`export default async (req) => new Response(…)` and `export const config = { path }`), and `pay.mjs` takes its settings and its fetch function as parameters, so it can already be tested against a fake.

### 3.2 The endpoints

The full contract is `docs/restructure/openapi.yaml` (OpenAPI 3.0.3, validated). It has 22 paths and 24 operations: 18 exist today (marked `x-today`), 6 are new, and 12 need the service-role key. In groups:

| Group | Operations | Needs a secret | State |
|---|---|---|---|
| Accounts | `POST /signup`; `POST /users` (create), `POST /users/{id}/password`, `PATCH` and `DELETE /users/{id}`, `POST /users/{id}/role`; `GET` and `POST /setup` (check, first admin) | service-role key | exists |
| Payments | `POST /payments/checkout`, `GET /payments/return`, `POST /payments/webhook/chapa` | service-role key and the Chapa keys | exists |
| Classroom | `POST /classroom/{lessonId}/join` and `/start` | service-role key | exists |
| AI tutor | `POST /ai/tutor` | the AI providers' keys | exists |
| Error reports | `POST /reports` | none (it only logs) | exists; becomes a database function (9.1) |
| Queue | `GET /jobs/{id}`, `POST /report-cards/publish`, `POST /competitions/{id}/certificates` | service-role key | **new** |
| Whole-screen reads | `student_home`, `next_up`, `search_all`, `notification_counts`, `competition_board`, `report_card` as `/rpc/…` on Supabase itself | none (the row rules apply) | `report_card` exists; `next_up` and `search_all` are migrations waiting for you to apply; the other three are new |

**Versioning.** New addresses live under `/api/v1/…`. The old `/api/<name>` addresses keep working until both apps have moved. For POST requests they are **rewrites (status 200), not redirects**, because a redirect makes some clients drop the body. After that they answer 410 with the new address in the message.

**Errors.** One shape everywhere: `{ "code": "…", "message": "…", "retry_after": 12 }`. The apps show their own text for each `code` in the person's language, taken from `packages/contracts`, so the api never sends a sentence to be shown. About a dozen codes, each with one HTTP status: `unauthenticated` (401), `forbidden` (403), `age_rule` (403: a linked parent must approve first), `not_found` (404), `invalid` (422), `conflict` (409), `too_large` (413), `payment_failed` (402), `rate_limited` (429, with `Retry-After`), `not_enabled` (503: the feature switch is off), `unavailable` (503: an outside service is down), `server_error` (500).

### 3.3 Who is calling

**Today** each function asks Supabase "who is this?" on every request, which is an extra network call and a way to fail when Auth is slow.

**Design.** Use `supabase.auth.getClaims(token)` from the supabase-js library inside the api. [secondary, verified in this stage: Supabase's reference] When the project signs sessions with an **asymmetric key**, `getClaims()` checks the token **locally** against the project's public keys (served at `/auth/v1/.well-known/jwks.json`, cached by the library), with no network call. When the project still uses the old shared secret, it falls back to asking the Auth server, as today. So the same code is correct in both cases, and it gets faster once the project is on asymmetric keys. Supabase says new projects use asymmetric keys by default; its blog and its changelog give two different dates (May and October 2025), so **whether yours does is [not measured]**. It is a one-minute dashboard check (Project Settings → JWT Keys), and if it shows the old secret, moving to asymmetric keys is a switch Supabase supports. I will not make that change; it is on your list.

**Rules for the api's own checks.** The header is `Authorization: Bearer <access token>` only (the `x-brana-auth` header goes when both apps have moved). A token stays valid until it expires (one hour by default [secondary]), so a person who has been suspended or whose role has changed can still hold a valid token. **Every privileged or destructive route therefore reads the person's current `role` and `status` from the database,** and only low-risk reads may trust the token's claims.

### 3.4 Rate limits, idempotency

**Rate limits, two layers.**
1. **At the edge** (the CDN, D4): blunt abuse by address, such as a flood against `/api/v1/signup`, where the CDN offers rules.
2. **In the api:** a function `app.rate_hit(key, window_seconds, max)` does one upsert on `rate_limits(key, bucket)` and says whether the call may go on. It is used where a call costs money or can be abused: sign-up, password reset, checkout, AI questions (alongside the per-day cap in `ai_usage`), and the error report. Cheap reads are not counted, because counting would cost more than the read. Keys use the **person's id** when signed in and the address only for anonymous routes, because schools share addresses. The numbers are the `x-rate-limit` lines in `openapi.yaml`. Rows older than an hour are deleted by a job.

**One thing to know:** today's sign-up code allows 5 per hour and 30 per day per address [counted]. A class that signs itself up from one school connection will be stopped at 30. Schools are meant to create accounts through the admin `users` route, which is separate, but the pilot should be told, or the limit should rise for requests that carry a valid school code. This is on the checks list.

**Idempotency** ("doing it twice has the same result"):
- Every POST that creates something takes an **`Idempotency-Key`** header: creating users, starting a checkout, publishing report cards, issuing certificates. The api stores `(person, key, request hash, response)` for 24 hours. The same key with the same body returns the stored response. The same key with a different body is a `conflict`. The apps make the key once per action (a UUID) and reuse it when they retry on a bad network.
- **Payments** are repeat-safe by `tx_ref`: the return page and Chapa's webhook both end in `record_payment_result` for the same reference [counted: `pay.mjs`]. I have **not read that SQL function's body**, so Phase 5 starts with a test that calls it twice and with a late failure after a success, and fixes it if it is not repeat-safe.
- **Notifications** carry a `dedup_key` with a unique index, so a retried job cannot notify twice.

### 3.5 The queue

**One table, one pattern.** `jobs (id, lane, kind, payload, school_id, run_at, status, attempts, max_attempts, locked_by, locked_until, last_error, idem_key, created_at, finished_at)`. `status` is `queued`, `running`, `done`, `failed` or `dead`. The existing `push_outbox` (built in the connection layer) stays as the push-specific outbox; it follows the same pattern, so one worker can later serve both.

**Claiming.** A worker calls a function `claim_jobs(worker, n, lease_seconds)`:

```sql
-- an illustration of the claim, not a migration
update jobs set status='running', locked_by=$1, locked_until=now()+interval '120 seconds', attempts=attempts+1
 where id in (select id from jobs where status='queued' and run_at<=now()
               order by lane, run_at limit $2 for update skip locked)
returning *;
```

`for update skip locked` lets many workers take different jobs without waiting for each other. A job that stays `running` after `locked_until` (the worker died) goes back to `queued` at the next claim, so a crash loses nothing.

**Retries.** A failure sets `run_at = now() + 30 s × 2^attempts` with 0 to 20% jitter, up to one hour. After `max_attempts` (6 by default) the job becomes `dead`.

**Dead letters.** An admin page lists dead jobs with their last error and a Retry button. An alert fires when any job is dead or the oldest queued job is over 5 minutes old (9.1).

**Two lanes.** `interactive` (a person is waiting for a certificate or a published report card) is claimed before `bulk` (exports, deletes, fan-outs), so a school export cannot hold up a competition's certificates.

**The first kinds:**

| Kind | What it does | Why not in a request |
|---|---|---|
| `notify_fanout` | a notice to a class or a school becomes notification rows, 1,000 at a time, re-queuing itself with a cursor | a school-wide notice is up to 5,000 rows |
| `push_send` | sends push messages from the outbox (needs your Firebase and Apple keys; a switch that is off until then) | an outside service |
| `report_cards_publish` | builds the snapshots, chunked by class | each card is 3 joins and 6 subqueries today |
| `certificates_issue` | issues a competition's certificates | today one request issues them all |
| `summary_refresh` | the jobs in 2.4 | scheduled |
| `export_school`, `delete_school` | 2.2 | size |
| `sms_send`, `email_send` | Phase 9, and "a clear place for email" | outside services; no provider chosen |

**Every handler is repeat-safe,** because a job can run twice (a lease that expired while a worker was only slow). Handlers insert with unique keys and update with "set to" rather than "add to".

**The worker.** An Edge Function called `worker` (D1, D18):
- **On a schedule:** `pg_cron` calls it through `pg_net` every minute, or every 30 seconds where the extension supports a seconds interval. [secondary, verified in this stage: Supabase's cron guide describes `'30 seconds'` schedules for Postgres 15.1.1.61 or later, and your project is on Postgres 17.12, while the `pg_net` page describes one-minute precision, so test the 30 seconds on staging before relying on it. `pg_net` is meant for about 200 requests per second and keeps responses 6 hours.]
- **On demand:** the api calls it right after an enqueue for the `interactive` lane.
- **Whether `pg_cron` and `pg_net` are on in your project is [not measured].** If `pg_cron` is off, the fallback is a scheduled GitHub Actions workflow calling the worker every 5 minutes (best effort), which is slower but works.
- Each run claims a batch, works for at most about 100 seconds (under the 150-second limit of the free plan [secondary]), and stops. At most a few workers run at once; the leases make more than one safe.

### 3.6 Where `api/` and the worker run (D1: your decision)

The traffic is small. [estimated] Today's features make about 0.3 million calls a month at the target (account batches and resets about 60,000, payments about 75,000, the worker about 100,000, the rest AI). With live classes and the AI tutor at full use it is about 7 million. **So hosting cost is not the deciding factor. Distance to the database, ease of running, and one set of secrets are.**

| | **A. Keep Netlify Functions** | **B. Supabase Edge Functions** (recommended) | **C. A small always-on Node server** |
|---|---|---|---|
| Where it runs | Ohio by default for sites made after October 2023; Frankfurt can be chosen per function [secondary, verified]. **`netlify.toml` sets no region** [counted], so these eight very likely run in Ohio. | Frankfurt, next to the database, and can be pinned there [secondary] | wherever you put it, for example a small server in Frankfurt |
| Distance to the database | Ohio to Frankfurt is about 100 ms each way [estimated], and `users.mjs` makes at least 3 calls in a row | about 1 to 2 ms [estimated] | about 1 to 2 ms if in Frankfurt |
| Distance from Ethiopia | the same as B once in Frankfurt; to Ohio it is longer [not measured; the phone test settles it] | | |
| One request that makes 4 database calls | about 220 ms to reach Ohio plus 4 × 105 ms = about 640 ms [estimated] | about 130 ms to reach Frankfurt plus 4 × 2 ms = about 140 ms [estimated] | about 140 ms |
| Limits per call | 60 s synchronous, 15 minutes for a background function [secondary, verified] | 150 s on the free plan, 400 s on Pro; 256 MB; **2 s of CPU per request, not counting waiting** [secondary] | none you did not set |
| Starts cold | yes [not measured] | yes, usually short [not measured] | no |
| Runs on a schedule | yes (scheduled functions) | yes, from `pg_cron` through `pg_net` inside the database | cron on the server |
| Secrets | Netlify settings | Supabase function secrets, next to the database's own | server settings |
| Cost at 0.3 to 7 million calls a month | read Netlify's current function price before deciding [not read] | Pro includes 2 million, then about US$2 per million [secondary]: US$0 to about 10 | US$5 to 20 a month for a small server [estimated] |
| What you run | nothing extra | nothing extra | **an operating system:** updates, restarts, monitoring, certificates |
| Port effort | none | small: `process.env` becomes `Deno.env.get`, the handler is wrapped in `Deno.serve`, the logic stays (the handlers already use `Request` and `Response`); the AI SDKs in `tutor.mjs` need checking [not verified] | small |

**Recommendation: B for the worker and all new endpoints, and the eight Netlify functions move over one at a time.** The order, easiest and least risky first:

1. `report`: becomes a database function (`report_error`), no function at all (9.1).
2. `config`: becomes a static `config.json` written at build time. This also removes the 3.5-second wait on `/api/config` that a first visit makes today before the live store can start [counted].
3. `classroom`, then `setup`, then `signup` and `users` together.
4. `pay`: last of the money paths, with both versions live for a while. Both verify with Chapa and both end in the repeat-safe `record_payment_result`. You switch the webhook address in the Chapa dashboard only when staging has proved it.
5. `tutor` (the AI): last, because it carries provider SDKs and keys.

**Why not stay on Netlify:** it is not wrong, but it costs about 100 ms for every database call from the function unless the region is changed, it keeps a second set of secrets, and it cannot be started from inside the database. Setting the Netlify functions' region to Frankfurt is a **one-line quick win** you can take now whatever you decide (4-decisions, section 7). **Why not C:** it adds a server to patch. Add it later only if a job needs something Edge Functions cannot do, such as a heavy PDF or zip build above the memory limit.

**Risks of B:** the CPU limit means report-card building must be chunked (it is, in 3.5); function logs are kept only briefly [not verified], so errors are written to our own table (9.1); a Supabase outage then takes the database, sign-in and the api together (but a database outage already stops everything that matters, and the static site and the PWA's cached pages stay up); the Deno runtime differs from Node in places.

**Stop here for D1.** I will not start Phase 5 hosting work before you choose.

## 4. The web build

### 4.1 What a build step can do, measured

I minified the real files with esbuild 0.25.12, in the order `index.html` loads them (89 blocking scripts, none deferred), and compressed the result the way a build would (brotli at its top level, and gzip). [measured]

| Step | Size | gzip | brotli |
|---|---|---|---|
| **As served today**, 89 files | 1,827.9 KB raw | | about 570 KB on the wire in my baseline server |
| **Minified only** | 1,455.5 KB | 453.5 KB | **344.7 KB** |
| + **demo-mode code moved to its own file** (13 store files, 214.6 KB of raw code that a live site never runs) | 1,287.5 KB | 403.5 KB | **306.5 KB** (38.2 KB less) |
| + **only the person's language** (the Amharic lists are about 90 KB raw, the Afaan Oromoo lists about 57 KB, and English needs neither) | | | English **about 267 KB**, Afaan Oromoo about 282 KB, Amharic about 291 KB [estimated: I measured the Amharic list in `i18n.js` at 12.2 KB and Afaan Oromoo at 15.3 KB, and assumed `i18n-space.js` (also Amharic, 45.5 KB raw) compresses the same] |
| The four stylesheets, minified | 299.2 KB raw, 284.1 KB minified | 55.8 KB | **45.5 KB** |

Two things this tells us:

1. **The 300 KB first-screen budget is already reachable with step one, before any lazy loading.** All the scripts of the whole site, for an English speaker, are about 267 KB. A first screen will load a fraction of that. [estimated from the group sizes below] about 70 KB for the landing page and about 170 KB for a busy signed-in screen.
2. **A minifier does not remove demo mode by itself.** I tried replacing the 14 `s.mode === 'demo'` tests with `false` and the minified file shrank by only 1.8 KB, because each `demo` function is a local inside its file's wrapper and the minifier keeps it. The code has to be moved into its own file, which is a small change in 13 files (4.3, step 2).

Sizes by group, each group minified on its own (brotli): core 16 files 33.4 KB; the data layer `store.js` 18.9 KB; the 13 space data layers 58.9 KB; 18 older pages 75.3 KB; 39 space pages 165.2 KB; the Amharic switching code and list in `i18n.js` 13.2 KB; the lab index 2.4 KB. The biggest single files after minifying: `store.js` 70 KB, `school-admin.js` 48 KB, `school.js` 45 KB, `i18n.js` 44 KB, `i18n-space.js` 43 KB, `store-arena.js` 43 KB, `compete.js` 42 KB, `lectures.js` 42 KB.

**What this does not show.** Netlify compresses on the fly at a lower brotli level than the top level I used here, so real wire sizes will be somewhat larger [not measured]. And on repeat visits the limit is the processor, not the network (the baseline's main-thread time is 3.6 to 5.2 s on the throttled phone [measured]). Less code to parse helps, but **running less at start** helps more: 28% of the bytes that load are used on a typical screen [measured]. Phase 2 re-measures with the same throttled profile as the baseline.

### 4.2 The tool: esbuild or Vite (D2)

| | **esbuild** (recommended) | **Vite** |
|---|---|---|
| What it is | one fast program that joins, shrinks and splits files | a development server plus a bundler (Rollup) around a plugin system [secondary] |
| Fit with 89 files that share one global (`STEM`) in a fixed order | good: it can join classic scripts in the same order with no code change (that is how I measured above) | poor at first: it expects ES modules with `import`, so 89 files would need editing before it helps |
| Needs a dev server | no: the site runs from plain files today | its main strength, which we do not need now |
| Handles `index.html` | no: we write about 60 lines to rewrite the script tags and hash names | yes |
| Extra dependencies | one binary | the bundler, a config and plugins |
| Later, when files become ES modules | bundles them natively | bundles them natively |

**Recommendation: esbuild now.** Revisit Vite only if we move the whole site to ES modules in Phase 3 or later and want its dev server. **Risk of a home-made build script:** we own it. The mitigation is that it stays small (250 lines or fewer), it has its own tests, and **from Phase 2 the browser suite runs against `dist/`, the built site,** so a build bug fails CI before it reaches anyone.

### 4.3 What the build does, step by step (Phase 2)

1. **Join, shrink, hash, split.** A list file (`scripts.json`) keeps today's order and names the groups. For each group the build writes one classic script (so the global `STEM` still works) with a hash in its name, such as `core.4f9a1c.js`, then rewrites `index.html`'s script tags and writes the list that the service worker needs. No code changes; the existing browser suite is the check.
2. **Move demo mode out** (the one change that touches code). In each of the 13 store files, `const demo = s => { … }` moves to `store-<name>.demo.js` and registers itself as `STEM.demo.<name>`; the wiring line becomes `else if (s.mode === 'demo') Object.assign(s, STEM.demo.<name>(s))`. The live `index.html` never loads the demo bundle. On demo hosts (`localhost`, `file:`), a three-line loader in the page adds it before the app starts. The browser tests run in demo mode, so they exercise this path.
3. **Languages.** The Amharic and Afaan Oromoo word lists become two packs, `lang-am.[hash].js` and `lang-om.[hash].js`. `STEM.i18n.set(lang)` is already the single entry point, so the loader is about 15 lines: load the pack of the stored language before the first paint (preloaded, so it does not add a round trip), and load the other only if the person switches. English loads none.
4. **Product bundles on demand.** The router already looks a page up in `STEM.pages`. A build-written map `STEM.lazyRoutes = { compete: 'compete.3b7e.js', … }` lets it load the missing bundle once and try again (about 20 lines in the router, to be confirmed when written). The groups come from `tools/routes.json` (69 routes, each with its product). While the first screen is idle, the likely next bundle is fetched quietly (from the home to Learn, for example). Each lab loads only its own file.
5. **Fonts.** The page asks Google for a stylesheet in its `<head>` that blocks drawing; it holds 34 `@font-face` blocks over 10 files (12.9 KB), and the files cost +61 KB for Latin text and +259 KB for Amharic [measured, `1-baseline.md` section 5]. They are downloaded, kept under `/fonts/`, and served by us with a year of caching, `font-display: swap`, and only Inter Latin preloaded. That removes two extra hosts (DNS, TLS) from the first visit. For Amharic, the 198 KB Ethiopic file stays on demand through `unicode-range`; whether the phone's own Noto Sans Ethiopic can be used first is decided by looking at real phones (D6).
6. **The service worker.** Today it downloads 143 files (about 1.7 MB) in the background on the first visit, with `cache: 'reload'`, while the page is still loading [measured]. In the new build, the list is made from the build output: **the shell only** (core, the live data layer, the first stylesheet and Inter Latin, at most 300 KB), everything else cached when first used, and hashed names that never change, so `cache: 'reload'` is not needed. A new version shows a "Refresh" prompt rather than reloading under the person (D7).
7. **Budgets, checked in CI.** `tools/check-budgets.mjs` reads `dist/` and `budgets.json`, compresses the files with brotli, and **fails the build** if: the scripts of any entry route (landing, student home, Learn, a lecture, Tutors, Compete, a lab) exceed **300 KB**; any page bundle exceeds **150 KB**; the first stylesheets exceed **60 KB** (46 KB today after minifying); the service worker's shell exceeds **300 KB**. Time on a slow phone is **not** checked per push (it is too noisy). The same throttled harness as the baseline runs once a week and posts its numbers.
8. **Types by checking, not rewriting.** `// @ts-check` and JSDoc types, checked with `tsc --noEmit` (`allowJs`, `checkJs`), starting with the data layer and `packages/contracts`, growing file by file. Database types come from `supabase gen types typescript`, **run against a database built from the migration files (the one the SQL tests already use), never against the live project.** The root `package.json` today pins `@anthropic-ai/sdk`, `openai` and `@google/genai` to `latest` with no lock file [counted]; Phase 1 pins them and adds a lock file, which also stops a surprise upgrade breaking the AI tutor.

### 4.4 Installing as an app, and saving data

**PWA.** A web app manifest exists. What is added: maskable icons, `display: standalone`, a proper offline page, the update prompt above, and the install button on Android (`beforeinstallprompt`). On iPhone there is no install prompt; the page shows the "Add to Home Screen" steps.

**Low-data mode** is a setting, switched on by itself when the phone reports data saving (`navigator.connection.saveData`) or a slow connection type. It means: text first, images and video only on a tap, no background downloads, polling three times slower, lists of 10 rows instead of 20.

## 5. Edge and caching

### 5.1 The CDN (D4)

Today the site sits directly on Netlify's CDN, and its repeat visits are the expensive part: about 96 conditional requests per visit, 960 million a month at the target, about US$1,280 a month at Netlify's quoted price [baseline, estimated, secondary]. **Hashed, immutable file names remove about 95% of that** (a changed file gets a new name, so the browser never asks), and that happens in Phase 2 with no change of host.

What a different front door could add, and what it costs:

| | Stay on Netlify's CDN | Put Cloudflare in front, or host the static files on Cloudflare |
|---|---|---|
| Edge near Ethiopia | Netlify's African edge is **[not measured]** | Cloudflare lists an Addis Ababa location [secondary]; whether Ethiopian networks reach it is **[not measured]** |
| Wildcard school sites (`*.domain`) | wildcard subdomains need Netlify's own DNS on a paid plan [secondary, not re-read] | a proxied wildcard record is available on the free plan [secondary, not re-read] |
| Cache rules, blunt rate limits | basic headers and redirects | rules and limits at the edge [secondary] |
| Cost of requests | credits per request | a static host with no per-request charge exists (Cloudflare Pages is one; I have not read its terms) |
| Moving parts | one | two, or a host change |

**Recommendation:** do Phase 2 first and **measure** (the speed-test page gives real delay from Ethiopian phones). Decide on Cloudflare when the bill or the delay data says so, not before. If it is chosen, the wildcard school sites and the preview-card function (6) both become simpler.

### 5.2 What is cached where

| Content | Same for everyone? | At the edge | In the browser |
|---|---|---|---|
| Files with a hash in the name (scripts, styles, fonts, images, labs) | yes | `public, max-age=31536000, immutable` | the same |
| `index.html`, `sw.js`, the manifest, `config.json` | yes | `no-cache` (it must always check, and a check that answers "unchanged" is tiny) | |
| **Public lists** (books, labs, public competitions, the tutor index, public school cards) | yes | **snapshots**: a job writes `competitions.json`, `tutors-index.json` and so on to a public storage bucket every 5 minutes; the CDN keeps them 60 s | 5 minutes |
| **Anything that depends on who is signed in** (school pages, marks, family, exams, chat) | no | **never shared-cached**: the CDN cannot know who may see it | a short private cache (15 to 60 s) at most |
| Tokens, payments, marks, children's data, exam content | no | `no-store` | `no-store` |

**The rule that follows:** signed-in traffic is made cheap by **fewer calls and summary tables** (2.4, 2.7), not by a CDN. Anonymous traffic (visitors, link previews, the front page) is made nearly free by **snapshots**: 50,000 visitors a day should cost the database almost nothing.

### 5.3 Images and video

**Images.** The browser shrinks each upload before sending it (three sizes drawn on a canvas and saved as WebP), so storage and delivery cost almost nothing and there is no resizing service to pay for. Supabase can also resize on request on paid plans, billed per original image [secondary, from memory, price not re-read]; I would not use it. Images below the fold use `loading="lazy"`, `decoding="async"` and fixed width and height, so the page does not jump.

**Video is the biggest cost in the whole design** [estimated, secondary]. The assumption: 500,000 students each watching 60 minutes a month, which is 30 million minutes, about 250 TB at a phone-sized 1.1 Mbit/s.

| Option | Cost per month at that volume |
|---|---|
| Cloudflare Stream (US$5 per 1,000 minutes stored, US$1 per 1,000 minutes delivered) | about **US$30,000** |
| Bunny delivery (US$0.005 to 0.01 per GB) | about **US$1,250 to 2,500** |
| A teacher's own YouTube or Drive link, as the book library does today | **US$0** to us |

So the design avoids hosting video wherever it can: slides with audio, a low default size on mobile data, "download on Wi-Fi", and school-supplied links. When video does become a feature at scale, the table `media (provider, external_id, …)` points at any provider so it can be swapped. The decision (D15) can wait until then.

## 6. Public pages

### 6.1 What exists

- **Six static share cards** in `share/` (`academy, challenges, create, school, studio, tutors`), each with its own title, description and a 1200 × 630 picture (`assets/share/*.png`), and a redirect into the app [counted]. So a shared link to a **product** already shows a preview on Telegram and WhatsApp.
- **A school's address** `askolar.netlify.app/<school>`: a Netlify rule sends any single-word path that is not a real file to `index.html`, and a five-line snippet at the top of `app.js` rewrites it to `#s/<school>` [counted: `netlify.toml` last two rules, `app.js` line 3]. QR posters printed with it must keep working (the brief).

### 6.2 What is missing

A card for **one tutor, one competition, one course, one certificate, one lab**. Those are the links people share. They are `#` addresses today, and a link-preview robot neither runs the page's script nor reads anything after the `#`, so every such link shows the same front-page card. (The same is true of search engines.)

### 6.3 The design (D8)

**Real addresses for six kinds,** all two segments, so they cannot collide with the one-word school addresses:

| Kind | Address | Opens the existing route |
|---|---|---|
| Tutor | `/tutor/<slug>` | `#tutor/<slug>` |
| Competition | `/competition/<slug>` | its current hash route |
| Course | `/course/<slug>` | its current hash route |
| Certificate | `/cert/<code>` | the verification page |
| Lab | `/lab/<id>` | the lab |
| School | `/<slug>` (kept) and `slug.domain` (7) | `#s/<slug>` |

The page stays a single app. One rule per prefix sends it to `index.html` (placed before the `/:school` rule), and the snippet in `app.js` becomes a small table of path patterns to hash routes. The address bar keeps the pretty path. **Every `#…` link keeps working** unchanged; nothing is removed.

**Preview cards for robots.** A small function in front of those six prefixes, in the edge (a Netlify Edge Function or a Cloudflare Worker, D4 and D8):

1. If the visitor's browser name is a known preview robot (WhatsApp, TelegramBot, facebookexternalhit, Twitterbot, LinkedInBot, Slackbot, Discordbot), it asks Supabase for one record through a public function `public_<kind>(slug)`. That function can be called without signing in, and it returns **only the fields the owner made public**: name, one line, picture.
2. It answers a small HTML page: `<title>`, `og:*`, `twitter:*`, a canonical link, and a refresh into the app. The answer is cached 5 to 10 minutes at the edge.
3. Anyone else, and any error, gets `index.html`. **The function fails open**, so a bug in it can never break the site.

The picture is the product's existing card until a record has its own (a tutor's photo, a competition's banner). Pre-building thousands of static pages is not needed: the edge cache does the same on demand.

**Privacy of public pages.**
- Only what the owner marked public. A tutor who is not yet approved, a private competition and a draft course answer "not found" with a generic card.
- A **certificate page** shows the holder's name only if the person turned sharing on (a guardian does it for under-18s; it is off by default). Without it, it shows first name and initial, the same rule as the rest of the site. The code is at least 128 bits random and not guessable, and the verification call is rate-limited by address.
- A school's public page shows what the school chose to publish (`school_pages`).

**From the app,** the Share buttons share these real addresses, not `#` ones, so Telegram shows a card. A Telegram mini app or bot comes in Phase 9.

**Search engines** are not a goal of Phase 6. A `sitemap.xml` of public kinds belongs to Phase 10 ("findability").

## 7. School sites

### 7.1 The address

`<school>.<domain>`, where the domain name is yours to choose (D4). The brief writes `school.domain`.

- **DNS and certificate.** One wildcard record, `*.domain`, to the same site, and one wildcard certificate. Netlify supports wildcard subdomains with its own DNS on a paid plan; Cloudflare supports a proxied wildcard record on the free plan [secondary, both not re-read in this stage]. This is part of D4.
- **How the app finds the school:** from `location.hostname`, before anything else. If the first label is not a reserved name, the app asks for one cached public function, `public_school(slug)`, which returns the school's name, logo, colours and languages (about 1 KB), and applies them as the site's theme (it already has switchable looks). An unknown name shows a friendly "school not found" with a link to the main site.
- **No flash of the wrong colours on repeat visits:** the school's branding is stored in `localStorage` under its name, and a tiny inline script applies it before the first paint. The first visit uses the default look for one round trip.
- **The old path `/<slug>` keeps working** for ever, for the QR posters. It can later redirect to the subdomain, but it does not have to.

### 7.2 Reserved names

A school cannot choose these as its name (checked in the database, with a SQL test, and again in the app): `www app api admin staging dev test status mail email smtp cdn static assets files img docs help support blog news school schools tutor tutors compete competition learn labs books library studio arena pay payments billing login signin signup register auth account accounts askolar team about contact privacy terms ftp ns1 ns2 localhost`, anything of fewer than 3 characters, anything that is also a path used by the site (`index`, `share`, `assets`, `supabase`, …), and a list of words that must not be public. A name is lowercase letters, digits and hyphens, 3 to 30 characters, no hyphen at either end, unique. A renamed school keeps its old name as a redirect for 12 months.

### 7.3 Sign-in across subdomains (D11)

**The catch.** A browser keeps `localStorage` per origin, and Supabase keeps the session there. So a person signed in at `askolar.netlify.app` is **not** signed in at `tana.domain`, and the other way round.

| Option | What it means | Cost |
|---|---|---|
| **1. Sign in once per site** (recommended to start) | each school address has its own session | one extra sign-in for a person who uses both. Most people belong to one school; a parent with children at two schools signs in twice. Tutors live on the main site. |
| 2. One session on `.domain` as a cookie | the session moves from `localStorage` to a cookie shared by all subdomains | cookies are limited to about 4 KB and the session is 2 to 3 KB (so it must be chunked); the cookie goes with **every** request, including to the CDN; and one XSS on any subdomain can then read the session of all of them. |
| 3. School addresses are only a front door | `tana.domain` shows the school page, then sends the person to the main site with `?school=tana` | one origin, one session; but the school's address disappears from the bar after sign-in, which loses the "our own site" feel. |

**Recommendation:** option 1, and option 3 as the fallback if the pilot shows that the extra sign-in annoys people.

**Link to the app's session hand-over (the brief's earlier decision D4).** The app puts its session into a website page's own storage only for **our own addresses**. With school sites, the allowed list is: the main host, plus `<name>.domain` **only for registered, non-reserved school names,** each checked against the list before anything is written. This is safe only while **no page on those origins runs content written by a user** (user text is escaped today). A future "school page builder" that lets a school paste HTML must not run on the same origin; it would have to be sandboxed or served from a different domain.

### 7.4 A school's own domain, and staff email, later

- **Own domain** (`learn.myschool.edu.et`): the school points a CNAME at `<name>.<domain>` and proves ownership with a DNS record; a table `school_domains (host, school_id, verified_at)` is the allow list, and the app trusts a host only if it is listed. Cloudflare for SaaS offers custom hostnames, 100 free and then US$0.10 each, up to 50,000 on a non-Enterprise plan, and **wildcard custom hostnames are Enterprise-only** [secondary]. Netlify's domain aliases would also work for a small number of schools; the limits are **[not read]**.
- **Staff email:** `schools.email_domain`, verified by a DNS record, would allow "sign up with your school email". Nothing is built: the earlier roadmap said no email provider yet, so this only leaves a clear place for it. The queue already has an `email_send` kind waiting.

### 7.5 One school at a time

Switching a school off, exporting it and deleting it are jobs keyed by `school_id` (2.2). Because nothing else touches those rows, they cannot affect another school. A school can also have its own limits (for example the number of students a plan allows) as a row in `school_plans`, enforced in the database.

## 8. Environments, releases, rollback

### 8.1 Two environments (D3)

| | **Live** | **Staging** |
|---|---|---|
| Supabase | the `askolar` project (Frankfurt) | **a new project in the same region** [you create it] |
| Site | the production Netlify site | a Netlify **branch deploy** called `staging`, pointing at the staging project |
| Data | real | generated: 1,000 schools, 500,000 students for the load test (2.8), small and varied for daily use |
| Public settings | `config.json` written at build time | the same file, with the staging project's address and public key |
| Who applies migrations | **you**, by hand | CI, automatically |

Supabase also offers preview branches per pull request, billed per hour of life [secondary, price not re-read]. One staging project is simpler and enough; a branch per PR can come later. A free-plan project pauses after a week without use [secondary, from memory], which matters for a staging project that CI uses only now and then, so a small paid project is likely better.

**Public settings baked in.** The site reads the project address and public key from a `config.json` written when it is built, instead of asking `/api/config` at run time. A first visit stops waiting up to 3.5 s on that function [counted: `store.js` lines 724 to 750]. Nothing secret is in it; the public key is public by design.

### 8.2 The release order

1. **A pull request** runs: the SQL tests (a local Postgres), the contracts check, the browser suite against `dist/`, the Flutter analysis and tests, and the budgets check.
2. **Merge to `main`** deploys to **staging**: the migrations are applied (the existing `migrations.yml` job, once it has a staging project to talk to), the api functions are deployed, the staging site is published, and a smoke test signs in with test accounts, opens the student home (and checks it makes at most 2 calls), runs a lab, loads a competition.
3. **A manual promote** (a GitHub environment named `production` with you as the required reviewer) then does it on live, **in this order: migrations (expand only), api, web, and the mobile apps through their store tracks.** Contract migrations (drops and renames) come in a later release.

**Today's red runs.** The "Database migrations" workflow shows red on every push that touches a migration, because its `migrate` job needs a staging database address (`SUPABASE_DB_URL`) that does not exist yet; its `checks` job, which is the part that matters, passes [counted from the Actions results]. Until D3 is decided, the job can be made to skip itself when the secret is missing, so a red run means something. That is a small change to a CI file and is on the quick-wins list for your approval.

### 8.3 Migration rules

- **Expand, then contract.** First add (a nullable column, a new table, a function under a new name). Code that works with both the old and the new schema ships. Only a release later is anything dropped or renamed.
- Every migration is **repeat-safe** (`if not exists`), has a **SQL test**, and, if it changes a row rule, a **`verify_*.sql`** that you can run after applying it.
- **Large backfills are jobs,** not migrations. An index on a big table is `create index concurrently`, in a file of its own (to be checked against the migration runner, 2.2).
- **Existing migrations are never edited.**

### 8.4 Rollback, layer by layer

| Layer | How it goes back | How long | What can't be undone |
|---|---|---|---|
| **Web** | Netlify's "publish deploy" on the previous build; the old hashed files are still on the CDN, so open pages keep working | about a minute | nothing |
| **Service worker** | a new version replaces it; a bad one is replaced by redeploying the previous file with a higher version | minutes | a bad worker can sit in a browser until it updates, so the worker's own update check is tested |
| **api** | redeploy the previous commit; during the move period the old Netlify functions are still there, and `config.json` holds the api address, so the apps can be pointed back by a config change | minutes | |
| **Database** | **a forward fix:** a new migration that reverses the behaviour. Applied migrations are never edited. For a disaster: backups (daily on the plans that include them, point-in-time recovery as a paid add-on [secondary]) and **a restore that has been tried on a copy (Phase 7)** | an hour or more | data written since the bad migration |
| **Mobile** | an installed app cannot be recalled. The server holds `mobile_min_version` and feature flags in `app_settings`; a staged rollout (Play Console percentages, TestFlight, phased release) is halted | minutes for flags, days for a fix | a defect in an old installed binary |

## 9. Observability and cost

### 9.1 What is watched, and what raises the alarm

| What | How it is seen | Alarm when | Where you see it |
|---|---|---|---|
| **Errors in the browser** | the existing error report (`assets/js/errors.js`) calls a database function `report_error` instead of `/api/report` | a new error group appears, or any group passes 100 a day | an admin "Errors" page, and a daily digest |
| **Errors in the api and the worker** | the same function, from the same scrub | same | same |
| **Errors in the phone app** | the same function, from Dart | same | same |
| **Slow queries** | `pg_stat_statements` (on by default on Supabase [secondary]), read in Supabase's Query Performance report; a weekly job copies the top 20 by total time into `query_stats_weekly` to show trends | a whole-screen function over 200 ms at the 95th percentile, or any query over 1 s | weekly review |
| **The queue** | `jobs_health()`: depth, age of the oldest job, dead count, rate per kind | oldest queued over 5 minutes, any dead job, a failure rate over 5% | the admin "Jobs" page and an alert |
| **Is it up** | a scheduled GitHub Actions workflow every 15 minutes calls `/config.json`, a public function and `/api/v1/health` (which checks the database and the queue depth) on live and staging | two failures in a row | an alert (best effort: scheduled workflows can run late) |
| **Capacity** | Supabase's dashboard: CPU, memory, disk, connections, Realtime connections, egress, monthly active people | the thresholds in 2.5 | a 10-minute weekly checklist in the runbook |
| **Growth** | a weekly job lists tables over 50 million rows, over 10 GB, or growing over 20% a month | any | the weekly digest |
| **Cost** | the monthly invoice divided by monthly active people (9.3) | over 1.3 times the forecast | a note in `docs/ops/costs.md` each month |

**What exists** [counted]: a browser error report that sends a kind, a short message and the file and line to `/api/report`. That function writes **one scrubbed line to the Netlify log, and only while `ERROR_REPORTING` is "on"; nothing is stored** (`netlify/functions/report.mjs`). The scrub is already careful (it removes tokens, email addresses, the query part of addresses, ids, numbers and long secrets: `netlify/lib/report.mjs`). **The design keeps that privacy rule and adds a place to put the result:** a table `client_errors (day, hash, area, kind, message, route, app_version, platform, count)` keyed by `(day, hash)`, written by `report_error()` with `insert … on conflict do update set count = count + 1`, so a thousand identical errors are one row with a count. The function can be called without signing in, so it has a size limit, a generous limit per address (3.4), and a daily cap per group. It never stores a person's id or a request body. Rows are kept 30 days. The scrub is written once in `packages/contracts` and used by the web, the api and the Dart code.

**Why not a vendor's error tool now:** its script would cost the first-screen budget on every page, while our report is about 1 KB. A vendor can be added to the phone app or the api later, if the table is not enough.

### 9.2 Where alerts go (D17)

| Option | Cost | Good | Bad |
|---|---|---|---|
| **A Telegram bot** that writes to a private chat of the team (recommended) | free | instant, reaches a phone, fits the Phase 9 bot | needs a bot token (a secret, kept in the api) |
| A notification inside the app to the Askolar team accounts | free | uses our own system | it is the system that may be failing |
| A GitHub issue (for the live probe) | free | needs nothing else | slow to notice |
| Email | a provider is not chosen (earlier decision) | | not now |

### 9.3 Cost per student

[estimated, secondary] All prices are from vendors' pages read earlier in this stage or from memory, and must be read again when it matters. Assumptions: 500,000 monthly active people (the brief's students; **parents would add to it**), 20,000 online at once, hashed files (so Netlify's request count is small), the api on Supabase Edge Functions, an average of 2 to 4 MB of database traffic per student a month.

| Item | Basis | Low (US$/month) | High |
|---|---|---|---|
| Supabase Pro plan | base | 25 | 25 |
| **Monthly active people** | (500,000 − 100,000 included) × US$0.00325 | **1,300** | **1,300** |
| Compute | a Large instance (a Medium is US$60) | 110 | 110 |
| A read replica | billed as another database; only if reads need it (2.5) | 0 | 110 |
| Database traffic | 1 to 2 TB, 250 GB included, then US$0.09 per GB | 68 | 158 |
| Storage | about 1 TB, 100 GB included, then US$0.021 per GB | 20 | 20 |
| Point-in-time recovery | an add-on, about US$100 for 7 days [from memory, not re-read] | 100 | 100 |
| Edge Functions | 0.3 to 7 million calls, 2 million included, then US$2 per million | 0 | 10 |
| Netlify | plan plus about 1 million requests with hashed files | 35 | 35 |
| Domain | about US$15 a year | 1 | 1 |
| **Total** | | **about 1,660** | **about 1,870** |
| **Per student per month** | ÷ 500,000 | **0.33 US cents** | **0.37 US cents** |

**Left out** (each one can be large): **video** (5.3), the **AI tutor** (usage-capped per person per day in `ai_usage`; the price per question depends on the provider and **is not known**), **SMS** (Phase 9; Ethiopian prices not researched), **payment fees** (a share of what is paid), **email** (no provider yet), and staff time.

**What stands out.** About 70 to 80% is Supabase's charge per monthly active person, and nothing in this design reduces it. Each extra 100,000 monthly active parents add US$325. **The request bill is the cost that the design does remove:** repeat visits cost about **US$1,280 a month** at today's 96 requests each (baseline, estimated), almost as much as the whole of Supabase's person charge; with hashed files it is about **US$13**.

**Cost watch.** Each month: the invoice divided by monthly active people, written in `docs/ops/costs.md` beside the forecast. An alert at 1.3 times the forecast.

## 10. Offline

### 10.1 What is saved, and where

| What | Where | Rule |
|---|---|---|
| The app shell (core scripts and styles, Latin font) | the service worker's cache, at most 300 KB | named by hash, replaced by a new version |
| The person's classes, this week's lectures, and books they pressed "Save offline" on | the browser's database (IndexedDB), or SQLite in the phone app | explicit; a quota of 100 MB in the browser and 500 MB in the app; removed at sign-out |
| Book PDFs | the browser's Cache Storage, or a file in the app | only when the person asks |
| **Writes made offline**: a hand-in (text, later a photo), an attendance mark, a notification marked read | an **outbox**: `{ id (a UUID), operation, payload, created_at, tries }` | sent in order when the phone is online again; the `id` is the idempotency key (3.4), so a repeat is harmless |
| **Exams** | **not offline** | integrity: the questions and the answer keys never leave the database |

**Conflicts.** A hand-in or an attendance mark is the person's own row, so the rule is "the last write wins", with one exception: after a teacher has marked or locked a row, the server refuses with `conflict`, and the app shows the item as "not sent, already marked" instead of losing it silently.

**Sending.** Android Chrome can send in the background; iPhone Safari cannot, so there it is "send when the app next opens", with a banner "3 items waiting to send". The Flutter app uses the system's background-task support where it allows it, and tells the person what is waiting.

### 10.2 Is a sync engine worth it? Not now.

A sync engine (PowerSync, ElectricSQL, Replicache and similar) keeps a local copy of a slice of the database and merges edits both ways. It pays when many people edit **the same** data offline. Our offline writes are each person's **own** rows, the outbox above covers them, and the engines would put a second copy of the data, with its own rules, beside the row rules that are the core of safety here. **Revisit at Phase 9** if teachers need to edit a whole class register or marks offline with merges. The data layer is one interface per app, so the change would stay in one place.

## 11. Risks and rollback, phase by phase

| Phase | The main risk | How it would show | How it goes back |
|---|---|---|---|
| **1. Move files** | A broken path. 155 files mention an old path; the service worker's list, Netlify's publish folder (it becomes `apps/web`, which also stops the repository being published), the mobile asset builder, the workflows | the SQL, browser and Flutter tests; a deploy preview compared with today's site | revert the **one** move commit (moves and behaviour are separate commits) |
| **2. Build and speed** | The build ships a broken or stale bundle; the service worker loops on updates; a demo or language split loses a string | the browser suite runs against `dist/`; the budgets check; a weekly throttled run | switch Netlify's publish folder back to the unbuilt source, which stays in the repository until the phase is finished |
| **3. Contracts and types** | False confidence; large mechanical edits | the contract tests disagree on purpose when two sides drift | revert by commit; low risk |
| **4. Database for scale** | **The highest risk.** A wrong row rule can leak data or lock people out; a backfill can lock a table; an index can be slow to build | staging with generated data first; the cross-school matrix; `verify_*.sql` after you apply it | **a forward fix** (never edit an applied migration); backups for a disaster; one table per migration so a mistake is small |
| **5. Api and queue** | A payment or a notification done twice; a stuck queue; a secret in the wrong place | idempotency tests; `jobs_health()`; a check that fails the build if an app asks for a secret | the old Netlify functions stay live; the api address is in `config.json`, so the apps switch back by config |
| **6. School sites, public pages, edge** | Wildcard DNS or certificate trouble; the one-word school rule colliding with a new path; a card served for the wrong record; a private record shown | the reserved-name test; the card function is tried against private, draft and unapproved records | remove the wildcard record and the function route; the function fails open to `index.html` |
| **7. Observability and release** | Alert fatigue; a promote gate that blocks an emergency fix | a monthly review of what fired and what was acted on | a documented "break glass" manual path, which is used rarely and noted when used |
| **8. Mobile on the new base** | Store review (below); a removed Dart lab that the website cannot yet replace on a phone | the phone check of 2-inventory section 7, before any lab is removed | server flags and a halted staged rollout |
| **9. Offline, SMS, Telegram** | SMS cost and abuse (fake sign-up codes sent to many numbers); outbox conflicts; a stolen bot token | per-number and per-day limits; a monthly SMS bill alarm | feature flags; revoke and replace the token |
| **10. Insights and trust** | Data-protection compliance; an "early warning" label that harms a child | review with you before any child's data is used for a new purpose | switch the feature off; delete the derived data |
| **11. Beyond one country** | Data-residency rules; a second language pack with no reviewer | review per country | a country is a switch, not a code branch |

**Store review risks in Phase 8, none checked in this stage** [from memory, not verified]: Apple has asked for "Sign in with Apple" or an equivalent when another third-party sign-in such as Google is offered; both stores require **account deletion inside the app**, and **I found no delete-my-account function or privacy page in the code** (the roadmap lists it in Phase 8); Google's Families policy applies if an app is aimed at children; selling digital courses through a payment page opened from an iPhone app may be treated differently from paying for a tutoring session. Each needs to be read against the stores' current rules before submitting.

**Data protection in Phase 10.** Ethiopia passed a personal data protection law in 2024 [from memory; not read; I am not a lawyer]. The retention periods in 2.3 and the data download and deletion for each person depend on it. You asked me to check with you first; D16 is that check.

## 12. What this design leaves open

The choices that need you are in `4-decisions.md`, each with my recommendation and what each option costs, and the phase that needs the answer:

| | Choice | Needed by |
|---|---|---|
| D1 | Where `api/` and the worker run | Phase 5 |
| D2 | The web build tool | Phase 2 |
| D3 | A staging project, and the red migrations runs | before Phase 4 |
| D4 | DNS, CDN and the domain name | Phase 2 (CDN question), Phase 6 (wildcard) |
| D5 | Where the database lives | Phase 4, after the phone test |
| D6 | Fonts | Phase 2 |
| D7 | The service worker | Phase 2 |
| D8 | Public pages | Phase 6 |
| D9 | What replaces the 27 live subscriptions | Phase 4 |
| D10 | Whole-screen reads as database functions | Phase 4 |
| D11 | Sign-in across school sites | Phase 6 |
| D12 | Host the phone speed test on the site | now |
| D13 | Where the Capacitor trial lives | Phase 1 |
| D14 | The payment provider | Phase 5 |
| D15 | Video | when video becomes a feature |
| D16 | Retention periods and the data-protection check | Phase 4 and Phase 10 |
| D17 | Where alerts go | Phase 7 |
| D18 | Scheduled jobs (`pg_cron`, `pg_net`) | Phase 5 |

**What this design deliberately does not do:** rewrite the website in a framework; add a sync engine; run in more than one region; run its own servers; replace Supabase's sign-in; or change any row rule on its own. Every row-rule change is a migration for you to apply.
