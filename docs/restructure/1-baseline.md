# Stage 0 · 1. Baseline

Written 2026-12-25 against commit `efc5f16` (the website files are those of `ab98952` + `084c706`; nothing in this stage changed code).

**How to read the numbers.** Every figure is tagged:

- **[measured]** a run I did, with the method in section 2.
- **[counted]** counted from the code, the migrations or the repository. Exact for what the files say; it does not prove what happens at run time.
- **[estimated]** arithmetic on measured or counted numbers, with the assumption stated.
- **[secondary]** a fact from a web search or a fetched page, not from a provider document I read myself. Check before relying on it.
- **[not measured]** a thing I could not measure from this machine. Section 11 lists them all.

## 1. The ten numbers that matter

1. **First visit moves about 2.3 MB** [measured]. 0.65 MB for the page itself (590 KB of script, 64 KB of style) plus about 1.7 MB that the offline helper (service worker) downloads again in the background, because it precaches 143 files with `cache: 'reload'`. Fonts come on top: +61 KB for Latin text and +259 KB for Amharic text, from Google's servers (section 5) [measured, separately].
2. **Slow 4G on a phone four times slower than my PC: the first screen is usable after 6.1 to 7.5 s on a first visit and 3.6 to 5.3 s on a repeat visit** (a lab takes 10.8 s) [measured]. Repeat visits are limited by the processor, not the network.
3. **Nothing paints for about 4.0 s on a first visit, on every screen** [measured]. This is probably pessimistic: the throttle shares bandwidth equally between 96 requests, where a real phone would put the stylesheets first (section 2, caveats).
4. **89 script files load before any screen, 1.87 MB raw, 570 KB compressed, none deferred** [counted]. On a typical screen only **28%** of those bytes run [measured]. 26 files (39% of the bytes) run 10% or less of their code on the landing page.
5. **The student home makes 32 store calls (31 asynchronous), about 50 database requests, in 5 to 6 sequential rounds** [measured trace, counted queries]. The same data is fetched more than once: `listClasses` 4 times, `mySubmissions` 3 times, `myProgress`, `getClass`, `listCourses` and `getCourse` twice each. The target in the brief is 2 calls.
6. **Every repeat visit sends about 96 conditional requests** [measured on plain HTTP: all 304, no body]. At 500,000 students and 20 visits a month that is about 960 million requests a month, roughly **US$1,280 a month** at Netlify's quoted request price [estimated, secondary]. Hashed, immutable file names remove almost all of it.
7. **The database is in Frankfurt** (`eu-central-1`, Postgres 17.12) [measured: project metadata only, no query run]. Supabase has no region in Africa or the Middle East [secondary, from its regions page]. The delay from Ethiopian phones is **[not measured]**; section 9 gives the test page.
8. **Of 111 table reads in the store, 103 have no row limit, 75 use `select *`, 13 filter on a column that no index starts with, and 8 page through a whole table in the browser** [counted].
9. **The page keeps itself fresh with polling and live subscriptions that grow with the number of people online** [counted]: the bell asks every 60 s, tab badges every 90 s, the page re-draws on a 60 s check, competition leaderboards poll every 30 s, and every signed-in person subscribes to changes on 27 tables.
10. **The site publishes the whole repository** (`publish = "."`) and hides folders one by one. The source of the server functions is downloadable today (`/netlify/functions/pay.mjs` answers 200) [measured, HEAD request only; I did not read the files]. They contain no keys (those come from Netlify settings), but it breaks the rule written in `netlify.toml`.

## 2. Method and caveats

**Machine and browser.** A Windows 11 PC, Chromium 161 driven by Playwright (headless).

**Phone profile** (Chrome DevTools Protocol): network 1.6 Mbps down, 750 kbps up, 150 ms round trip (Chrome's "Slow 4G"); processor slowed 4×; screen 360×800 at pixel ratio 2; Android Chrome user agent.

**Server.** The site as committed, served by a small Node HTTP/2-over-TLS server with brotli (quality 5), ETags and `Cache-Control: public, max-age=0, must-revalidate` for site files and `no-cache` for `sw.js` and `/content/`, which are Netlify's real headers (section 6). The two Google Fonts `<link>` lines were removed from the test copy, because from the sandbox they distorted the run (a first attempt hung 8 to 10 s on a repeat visit when the offline helper's own font request bypassed my route). Section 5 measures the fonts on their own.

**Runs.** Seven screens, three cold runs each (fresh browser profile, nothing cached, service worker cleared) and three warm runs (second visit, service worker active). The tables show medians. One extra unthrottled run per screen collected code coverage.

**Data.** Demo mode: the data is in the browser, so **no database time is included.** I count the store calls each screen makes (every one is at least one request in live mode) and add them up from the code.

**"Usable"** means the router has finished drawing the page (`STEM.current.r` equals the address and a frame has painted).

**Caveats you should keep in mind**

- The emulated throttle shares bandwidth equally between the 96 requests. Real browsers give stylesheets priority over late scripts, so first paint (FCP) is probably earlier on a real phone than the 4.0 s measured here. "Usable" depends less on this.
- DNS, TCP and TLS set-up (2 to 3 round trips) happen before the first byte on a real first visit and are not in the emulated numbers.
- The offline helper installs in the background during a first visit and competes for bandwidth; the emulation does not reproduce that fully.
- A 4× processor slowdown on a fast PC is a stand-in for a cheap Android phone, not a measurement of one.
- Only the visitor and the student were measured. Teacher, parent, tutor and school-admin screens were not.
- One outlier: the lab's third warm run made 179 requests and 1,478 KB, so the service worker lost control during that run. I did not chase it. The lab's warm runs ranged 4.4 to 10.0 s.
- Real latency from this PC to the AWS regions varied from one run to the next by up to 16 times for the same region (for example N. Virginia 36 ms and 578 ms in two runs, and a region that answered in one run and not in the next). So one measurement from one place is a rough picture, which is why section 9 asks many phones.

## 3. Results per screen [measured]

Medians of three runs. **Cold** = first visit. **Warm** = second visit. Time columns are seconds on the profile above.

| Screen | Cold usable | Cold FCP | Cold LCP | Wire KB | Requests | Main-thread busy | Style + layout | DOM nodes |
|---|---|---|---|---|---|---|---|---|
| Landing (visitor) | 6.06 | 4.10 | 8.08 | 646 | 97 | 5.21 | 2.33 | 1,115 |
| Student home | 7.35 | 4.02 | 4.38 | 646 | 96 | 4.68 | 1.64 | 1,438 |
| Learn | 6.35 | 4.02 | 4.35 | 646 | 96 | 3.58 | 1.17 | 1,307 |
| Lecture Hall | 6.80 | 4.02 | 4.42 | 646 | 96 | 4.11 | 1.19 | 1,310 |
| Tutors | 6.98 | 4.07 | 7.32 | 646 | 96 | 4.61 | 1.80 | 1,526 |
| Compete | 7.49 | 4.00 | 4.32 | 646 | 96 | 4.75 | 2.00 | 1,421 |
| A lab (pendulum) | 10.85 | 4.08 | 10.14 | 648 | 108 | 9.61 | 2.98 | 2,740 |

| Screen | Warm usable | Warm FCP | Warm LCP | Wire KB | From service worker | Main-thread busy |
|---|---|---|---|---|---|---|
| Landing (visitor) | 3.64 | 0.94 | 6.05 | 0.06 | 95 | 5.97 |
| Student home | 4.78 | 1.04 | 1.49 | 0.06 | 95 | 4.71 |
| Learn | 3.66 | 0.73 | 1.20 | 0.06 | 95 | 3.68 |
| Lecture Hall | 4.38 | 1.12 | 1.54 | 0.06 | 95 | 4.22 |
| Tutors | 4.51 | 0.96 | 4.92 | 0.06 | 95 | 4.68 |
| Compete | 5.26 | 1.18 | 1.59 | 0.06 | 95 | 5.14 |
| A lab (pendulum) | 7.65 | 0.52 | 6.49 | 0.06 | 105 | 10.86 |

Readings:

- Cold runs are consistent from run to run (within 15%; the landing page varied most, 5.5 to 6.2 s), except the lab (7.3 to 11.9 s).
- **A repeat visit is not much faster in the part that matters**: the 4× slower processor spends 3.6 to 5.2 s running scripts and laying out 1,100 to 1,500 elements even when every byte comes from the cache. The cost is the amount of code that runs and the size of the page, not the download.
- The landing page's warm LCP of 6.05 s and the Tutors page's 4.92 s are not explained. I did not find which element is the largest paint.
- "Script duration" as Chrome counts it is only 0.25 to 0.46 s. Most of the busy time is layout, style and everything else the page does while building its screens.

## 4. Code and style that load before the first screen

**Scripts** [counted]: 89 `<script src>` files at the end of `index.html`, 1,871,543 bytes raw, 597,926 gzip, 569,523 brotli. None has `defer` or `async`. Two small inline scripts. The offline helper's file list has 143 entries.

**Style** [counted]: `style.css` 101,021 B, `space.css` 182,278 B, `lectures.css` 13,885 B, `askolar.css` 9,224 B (306,408 B raw, about 64 KB on the wire), plus Google Fonts.

**Largest scripts (raw bytes)**

| File | Bytes | What it is |
|---|---|---|
| `store.js` | 98,035 | the database layer (live and demo) |
| `space/school-admin.js` | 60,414 | school admin pages |
| `space/store-arena.js` | 56,309 | competition database layer |
| `space/school.js` | 54,966 | school portal pages |
| `pages/lectures.js` | 53,044 | Lecture Hall |
| `space/compete.js` | 52,238 | competitions |
| `i18n.js` | 50,958 | English and Amharic text |
| `space/tutors.js` | 49,595 | tutors |
| `space/i18n-space.js` | 46,606 | more text |
| `space/shell.js` | 45,023 | menus and page frame |

All of them load for a visitor on the landing page.

**What actually runs** [measured, unthrottled coverage run, 7 screens]:

- On one screen, 28.0 to 28.9% of script bytes are used (528 to 577 KB of 1.89 to 2.00 MB raw).
- By file, taking the best of the 7 screens: 17 files (504 KB raw) never use more than 10% of their code, 34 more (753 KB) never use more than 25%. Only 27 files (423 KB) use half or more.
- Files that run almost nothing on any of the seven screens: `pages/admin.js` 41,111 B (1.8% used), `pages/exams.js` 24,285 B (4.2%), `pages/setup.js` 9,632 B (2.4%).
- Largest unused amounts: `store.js` (97,972 B, 24% used at best), `school-admin.js` (6% used), `school.js` (9%), `lectures.js` (9%), `compete.js` (12%), `store-arena.js` (20%), `tutors.js` (21%), `classes.js` (8%), `dash-learn.js` (8%).
- The three languages' text (about 153 KB raw across `i18n.js`, `i18n-space.js`, `i18n-om.js`, `i18n-doors.js`, `i18n-arena.js`) all load whichever language the person uses.

**How much could wait** [estimated]. If every file that runs 10% or less of its code on a given screen loaded only when needed, the first load would shrink from about 560 KB to about 340 to 380 KB compressed (38 to 39% of bytes could wait on the landing page and the student home; 33 to 36% on Compete and the lab). Minifying should take roughly another quarter off (a typical figure, not measured here) and loading one language's text instead of three a little more, which would reach the 300 KB budget in the brief. The estimate uses the average compression ratio (0.304) of the whole set, so treat it as a plan, not a promise.

## 5. Fonts: the thing my baseline left out

`index.html` line 19 loads a stylesheet from `fonts.googleapis.com` (Inter and Noto Sans Ethiopic), with a preconnect to `fonts.gstatic.com`. A stylesheet in the page head blocks painting until it arrives or fails. The offline helper passes this host through "network first", so a bad link can make it wait.

Fetched on 2026-12-25 with an Android Chrome user agent [measured]:

- The stylesheet is 12,870 bytes with 34 `@font-face` blocks over 10 distinct font files (each file covers all weights).
- Latin text needs Inter `latin`, 48,260 B. Total: **61 KB** with the stylesheet.
- Amharic text needs Noto Sans Ethiopic `ethiopic`, 198,028 B, on top. Total: **259 KB**.
- Everything else (Cyrillic, Greek, Vietnamese, Latin-extended and Noto's own Latin) is downloaded only when a character needs it.

So an Amharic phone on a first visit downloads 259 KB of fonts, about 40% as many bytes as the whole page, from two other hosts, after two more DNS lookups and TLS set-ups. Self-hosting the same files behind the site's own connection removes the extra hosts and the blocking stylesheet. Both fonts are open-licence (OFL); confirm before shipping.

## 6. Where things are served from

- **Database** [measured: project metadata]: Supabase project `askolar`, `eu-central-1` (Frankfurt), Postgres 17.12, healthy. The older `brana-stem` project is in `us-east-1`. No query was run on either.
- **Supabase regions** [secondary]: 17, none in Africa or the Middle East: US (4), Canada (1), Europe (6, including Zurich and Stockholm), Mumbai, Singapore, Tokyo, Seoul, Sydney (5 in Asia-Pacific), São Paulo (1). The nearest to Ethiopia by geography are Frankfurt, Zurich and Mumbai; the real order by network delay is unknown until section 9 is done.
- **Site hosting** [measured, response headers]: `Server: Netlify`, `Content-Encoding: br`, `Cache-Control: public,max-age=0,must-revalidate` (so the browser asks the server about every file on every visit), weak ETags, `sw.js` `no-cache`. I could not check the protocol: my local `curl` has no HTTP/2. Whether Netlify serves Ethiopia from an African edge location is **[not measured]**.
- **CDN presence** [secondary]: Cloudflare lists an Addis Ababa location as operational. That matters only if Cloudflare sits in front of the site.
- **Server functions** (`/api/*`, 8 of them): Netlify Functions. Their region is not stated in anything I read; I believe it is in the United States (from memory, **unverified**). Each one that talks to the database (Frankfurt) pays that distance per call.
- **First visit waits for `/api/config`** [counted, `assets/js/store.js:724-750`]: before the live store can start, the page asks a function for the database address and key, with a 3.5 s timeout. Later visits use a copy saved in `localStorage` and refresh it after 3 s. The values are public, so they could be written into the page at build time and the wait would disappear.
- **Whole repository is published** [measured by HEAD request]: `/netlify/functions/pay.mjs` and `/netlify/lib/report.mjs` answer 200. Every other repository folder listed in `netlify.toml` answers 404. `/netlify.toml` answers 404.

## 7. What every screen asks the database

**How many store methods and queries** [counted by reading the code]: 343 live store methods; 316 make database calls: 228 table calls, 154 `rpc` calls, 2 calls to a server function. The website calls 147 of the 310 SQL functions in the migrations. 94 tables, 184 primary-key, unique or index entries.

**Calls per screen** [measured trace; the estimated database requests are counted from the code inside each method, so they include branches that may not run]:

| Screen | Store calls (async) | Database requests (estimated) | Sequential rounds | Repeats on the same screen |
|---|---|---|---|---|
| Landing | 9 (8) | 7 | 4 | none |
| Student home | 32 (31) | 50 | 5 to 6 | `listClasses` ×4, `mySubmissions` ×3, `myProgress` ×2, `getClass` ×2, `listCourses` ×2, `getCourse` ×2 |
| Learn | 22 (21) | 32 | 5 | `listClasses` ×2, `listCourses` ×2, `getCourse` ×2 |
| Lecture Hall | 19 (18) | 26 | 6 | `listClasses` ×2 |
| Tutors | 21 (20) | 28 | 5 | `listClasses` ×2, `tutorDirectory` ×2 |
| Compete | 20 (19) | 29 | 6 | `listClasses` ×2 |
| A lab | 8 (7) | 6 | 4 | none |

A "round" is a burst of calls started together, separated from the next by more than 60 ms in the demo trace (median of three runs; the student home gave 5, 6 and 5). On live data each round costs at least one round trip. At the 150 ms the profile assumes, the student home waits at least 0.75 s for data; at a 300 ms round trip, 1.5 s. This comes on top of the database's own time and after the scripts have run.

Every page starts with the same calls whatever the page is: twelve for a signed-in person (`init`, `getBrand`, `mySchool`, `getProducts`, `getSubjects`, `getLabs`, `myProgress`, `listClasses`, `getAbout`, `listTeam`, `unreadCount`, `setMyLanguage`) and eight for a visitor (the brand, products, subjects, labs, about text, team and news).

**Shape of the table reads** [counted: 111 reads over 63 tables]:

- 103 have no `limit` and are not single-row reads. The database's API caps a response at its maximum row setting (Supabase's default is 1,000 rows [secondary, from memory; check the project setting]), so a list that grows past it is silently cut, not slow.
- 75 use `select *`.
- 25 have no filter at all (subjects, labs, news, team, classes, courses, exams, profiles, attempts, certificates, schools, notifications…). Row-level security narrows them, but that cost is paid per row.
- 8 page through the entire table from the browser (`allLessonProgress`, `allSubmissions`, `listExams` (with all its questions), `listProfiles`, `allProgress`, `allAttempts`, `allCertificates`).
- 13 filter on a column that no index starts with (section 8).

**Standing load while a page is open** [counted]:

| Activity | Every | Source |
|---|---|---|
| `unreadCount` (the bell) | page load, tab return, and 60 s while visible | `assets/js/space/notify.js:14, 43, 47` |
| Tab badges (a teacher's `allSubmissions`, a student's work list, a tutor's requests) | 90 s at most | `assets/js/pwa.js:129-135, 155` |
| Page re-draw check | 60 s; re-draws if 3 min old (15 min when live updates are connected) | `assets/js/live.js:20, 90-96` |
| Competition leaderboard (`competition_boards`) | 30 s per viewer of an open or upcoming competition | `assets/js/space/arena.js:161` |
| Live class "has it started?" | 20 s | `assets/js/space/classroom-ui.js:48` |
| Language sync (`set_my_language` **writes** the profile row) | every full page load | `assets/js/space/notify.js:89-91`, SQL `update profiles set lang = …` with no check that it changed |
| Live updates (Supabase Realtime): one subscription to changes on 27 tables per signed-in person | while signed in | `assets/js/live.js:19-27, 99-113` |

## 8. Indexes and the likely 20 slowest

**Index coverage** [counted from the migrations; the actual database may differ if someone changed it by hand]:

- 94 tables created; RLS enabled on 65 of them in migrations that I could parse; 207 distinct policies; 36 (17%) contain a subquery; the most used policy helpers are `is_platform_admin`, `is_educator` (22 each), `staff_of_course` (19), `staff_sees_user`, `staff_of_class` (17), `organizes_competition` (16). They are `stable security definer` SQL functions, which is a good start, but each is evaluated per row.
- **Only 21 of the 94 tables carry a `school_id`.** Of the 16 fast-growing tables I checked, 13 have none: `notifications`, `attendance`, `submissions`, `attempts`, `lab_progress`, `lesson_progress`, `class_posts`, `tutor_messages`, `lab_reports`, `push_outbox`, `assessment_scores`, `payments`, `lecture_questions`. Only `competition_entries`, `audit_log` and `report_cards` have it. See the scale design in `3-design.md`.
- **Correction, 2026-12-25:** this count missed that `20261230120000_askolar_hardening_speed` (not yet applied to `askolar`) builds an index for every foreign key, with names made at run time. After it, only the unread-notifications and unmarked-submissions filters lack a suitable index; `20270104120000_askolar_speed_unread` adds both.
- **Filters with no index that starts with the column** (the 13): `lab_reports(user_id)`, `challenges(class_id)` ×2, `ai_usage(day)`, `assignments(course_id)`, `submissions(user_id)`, `exam_questions(exam_id)`, `assessment_scores(user_id)`, `report_cards(user_id, published)`, `communities(status)`, `notifications(read_at is null)`, `school_requests(user_id)`, `tutor_reviews(author_id)`.
- `submissions` has only its primary key and `unique (assignment_id, user_id)`. A student's own submissions (`user_id`) cannot use that. This is called 3 times on the student home.
- `notifications` has `(user_id, created_at desc)`. The unread count filters on `read_at is null` after that, so it reads every notification the person has ever had.
- Indexes that look right: `attendance (user_id, day)`, `tutor_requests (tutor_id, status, created_at)`, `competition_entries (competition_id, score)`, `tutor_messages (request_id, created_at)`, `audit_log (school_id, at)`.

**How I ranked** [estimated]: points for a read of a fast-growing table with no limit, a filter with no leading index, `select *`, a whole-table page-through, being called from a screen everyone opens, repeating on the same screen, polling, and for SQL functions the number of joins, subqueries and aggregates. SQL function scores come from the parsed definitions (for example `competition_boards`: 8 joins, 13 subqueries, 8 aggregates over entries, teams, schools and communities).

**Confidence.** *High* = the code path and the scale arithmetic are both visible in the repository. *Medium* = the shape is costly but the real cost needs `EXPLAIN` on a copy with generated data (Phase 4). *Low* = a guess. Nothing here has been run against a database.

| # | What | Where | Why it will hurt at 500,000 students | Confidence | First fix (phase) |
|---|---|---|---|---|---|
| 1 | `unreadCount` bell | `store-space.js:98`, polled by `notify.js:14,43` | 20,000 people online ask every 60 s: 333 calls/s all day. Filters `read_at is null` over the table that grows fastest (estimated at 75 to 300 million rows a year, which is 0.75 to 3 notifications per student per school day). | High | partial index on unread; fold into the home call; Broadcast instead of polling (4, 8) |
| 2 | Student home fan-out | `dash-learn.js` and 12 store methods | About 50 database requests, 6 rounds, repeated reads. A morning rush of 20,000 homes in 10 minutes is about 1,700 requests/s, against a database of 2 to 4 cores. | High | one `student_home()` call (4) |
| 3 | Teacher "marking" badge | `pwa.js:132` calls `allSubmissions()` | `select *` of every submission the teacher can see, with answer text, every 90 s per open tab, just to count the ungraded ones. | High | a count function (4) |
| 4 | Competition leaderboard polling | `arena.js:161` → `competition_boards` | 8 joins, 13 subqueries, 8 aggregates. Every viewer polls every 30 s: 20,000 viewers = 667 runs/s. | High on shape, Medium on cost | summary table refreshed by a job, public JSON cached by the CDN (4, 6) |
| 5 | Live-update subscriptions | `live.js:19-27, 99-113` | A socket per signed-in person on 27 tables. Supabase's Pro quota is 500 concurrent connections and 500 messages/s [secondary]; database changes are processed on one thread and a compute upgrade does not help much [secondary]. | High on design, Medium on limits | narrow it to a few rooms with Broadcast (4, 5) |
| 6 | Language write on every load | `notify.js:89-91`, `set_my_language` | An `UPDATE profiles` per page load even when nothing changed: about 10 million row writes a month at 500,000 × 20 visits, on the most-read table, plus change events. | High | send only if different; SQL `where lang is distinct from` (4) |
| 7 | `listProfiles()` | `store.js:708`; `admin.js:193`, `classes.js:159`, `account.js:237` | Pages through every visible profile in the browser. `account.js:237` loads all of them to find one name. | High | search by id / paginated list (4) |
| 8 | `competition_list` entrant counts | student home, Compete | A count of entries per competition on every list view; 100,000 entries in a national cup. | Medium | counter column or summary table (4) |
| 9 | `report_card` ×N | `school-admin.js:181` (6 at a time, per student) | 2,000 students = 2,000 calls, each aggregating scores and attendance, at the end of term when everyone opens at once. | High on shape | compute once at publish, store the result (4, 5) |
| 10 | `child_overview` | `school-admin.js:404` | 10 subqueries and 10 aggregates over attempts, attendance, certificates and classes, for every parent view. | Medium | summary table (4) |
| 11 | `class_leaderboard` | `dash-more.js:63, 95` | One call per class per person; 8 subqueries over attempts and certificates. | Medium | summary table (4) |
| 12 | `submissions` by `user_id` | `store.js:670` | No index starts with `user_id`; about 30 million rows a year. | High | index `(user_id, …)` (4) |
| 13 | `assessment_scores` and `report_cards` by `user_id` | `store-schooladmin.js:44, 51` | Their keys start with `assessment_id` / `term_id`. About 20 million score rows. | High | indexes (4) |
| 14 | `listExams` reads every question | `store.js:683` | Pages through all exams and all questions to show a list. | High | counts in one function (4) |
| 15 | `all*` page-throughs | `store.js:663, 672, 709-711` | Every student's progress, attempts and certificates that the caller may see, pulled to the browser by `classes.js:190`, `learn.js:112`, `staff.js:5`. | High | aggregate functions per class or course (4) |
| 16 | `competitionEntries` | `store-open.js:93`, `compete.js:272` | All entries of a competition, uncapped; cut silently at the API's row limit. | High | paginate and rank in SQL (4) |
| 17 | `class_posts`, `tutor_messages` | `store.js:625`, `store-tutors.js:42` | A whole year of posts or a whole chat per open. Indexed but not limited. | High | latest 20 + "older" (4) |
| 18 | `next_up` | the new home block | `security invoker` with 4 joins; runs on every home. Not measured yet. | Medium | measure first (4) |
| 19 | `issue_competition_certificates` | organiser action | 4 joins, 9 subqueries, runs inside one request for every entrant. Will time out on a large cup. | High on shape | background job (5) |
| 20 | `platform_stats` | team home | 14 subqueries, 12 aggregates (`count` over profiles, lab progress, classes, schools). Rare, but a full-table count each time. | High | counters refreshed hourly (4) |

Smaller things I noted but did not rank: `lab_reports(user_id)`, `assignments(course_id)` and `exam_questions(exam_id)` have no index except the primary key; `challenges(class_id)` neither.

## 9. Measuring delay from Ethiopian phones

I wrote and tested a one-page test: [`speedtest.html`](../../apps/web/speedtest.html) (published on the site as `/speedtest.html`). It runs in the phone's browser and sends nothing anywhere itself.

**What it does** (about two minutes, under 1 MB):

- Asks the Askolar site, the Supabase project and 12 AWS regions (Frankfurt, London, Paris, Ireland, Stockholm, Milan, Mumbai, Bahrain, UAE, Tel Aviv, Cape Town, N. Virginia) for a tiny answer, 5 to 7 times each, and shows the median and the first try. The first try includes DNS and TLS, which is what a first visit pays.
- Downloads three of the site's own files to see the real speed, and runs a small processor test.
- Shows the language choice in English, Amharic and Afaan Oromoo (the Amharic and Afaan Oromoo text needs a native speaker's check).
- Offers one button that copies a plain-text result to paste into Telegram or WhatsApp. People send it themselves; there is no server collecting it.
- States honestly that, like any website, the servers it asks can see the phone's internet address.

**Tested** here at 360 px in a headless Chromium: it loads, runs, copes with unreachable regions (a blocked region is dropped after two silent tries, so the test cannot hang), copies in both clipboard paths, has no sideways scroll in English, Amharic or Afaan Oromoo, and logs only the expected 404 for `/api/config` on a host that has no such function (it then skips the database line, or you pass `?sb=https://<ref>.supabase.co`).

**To use it you must host it** (your decision, section D12 of 4-decisions): it needs to be opened from a web address, not from a file. The simplest way is to copy it to the site's top folder as `speedtest.html` (a one-file website change with no effect on the offline helper's file list); then `https://<your site>/speedtest.html` works and also reads the database address from `/api/config` by itself.

**Who to ask.** 30 to 50 people: teachers, students and parents in at least three cities (for example Addis Ababa, Adama and Bahir Dar), on both mobile operators and on home Wi-Fi, on cheap Android phones and on iPhones. Ask each to run it twice, on mobile data and on Wi-Fi, and paste the text into one Telegram group.

**How I will read it.**

- Median "Database" and "Askolar" delay, first try and repeat, per network type and city.
- Whether Frankfurt, Zurich-side or Mumbai-side regions are consistently faster. Moving the database is justified only if another region is faster by roughly a third across most people, because a move costs a new project, a data migration and re-created sign-ins. Supabase has no African region either way.
- The phone's JavaScript time against my laptop's, to calibrate the 4× slowdown.

## 10. What this baseline says about the plan

- **The biggest lever is the number of calls per screen**, not the database size: 50 requests per home is a 25× multiplier on everything downstream, and about 1,700 requests/s in a morning rush.
- **Speed after the first visit is a processor problem.** Hashed file names will fix revalidation and the download, but not the 1,100 to 1,500 elements and the 4 s of script and layout on a cheap phone. Smaller first screens and less work per page matter as much as caching.
- **Everything that polls scales with the number of people online** and must be replaced before the target of 20,000 at once is credible.
- **The cheap wins do not depend on the restructure:** self-host the fonts, bake the public settings into the page, stop the 90 s whole-table badge, the language write, and the missing indexes. Section 7 of 4-decisions lists them.

## 11. What I could not measure

- Real delay and bandwidth from Ethiopia (section 9).
- The Supabase side of any call: query time, pooler waits, RLS cost. Needs a staging project with generated data and `EXPLAIN`.
- The live site's HTTP version and Netlify's edge location for Ethiopia.
- Real cheap-phone processors, memory pressure and the app's web view (the app was not measured at all).
- Teacher, parent, tutor and school-admin screens.
- The cost of the offline helper's background install competing with the page on a real network.
- The Realtime limits of the actual project (plan, configured limits).
- Whether `pg_cron` is enabled on the live database (the studio migration schedules a daily recording clean-up only if it is).

## 12. Files in this stage

- `apps/web/speedtest.html`: the phone test (it was `docs/restructure/latency-test.html` until it was published).
- Measurement scripts and raw data (not in the repository): `baseline.json` (all runs, traces and per-file coverage), `queries.json` (every store method's database calls), `indexes.json`, `rpcs.json` (SQL function complexity). I can commit them under `docs/restructure/data/` if you want to keep the evidence in the repository.
