# Stage 0 · 2. Inventory

Written 2026-12-25 against commit `efc5f16`. Nothing here moves a file or changes code. The tags **[counted]**, **[measured]**, **[estimated]**, **[secondary]**, **[not measured]** mean what they mean in `1-baseline.md`.

## 1. In one paragraph

563 files are tracked in git. **511 would move and 52 would stay** (`file-map.csv` lists every one: old path, new path, rule, reason; no file is unmapped and no two files land on the same path). The public web addresses do not change, because the new `apps/web/` folder becomes the folder Netlify publishes, so `/`, `/assets/...`, `/sw.js`, `/share/...` and `/<school>` stay exactly where they are. The work in Phase 1 is not the moving, it is the references to the old paths: 155 of the tracked text files mention at least one (scripts, tests, workflows, documents and code; section 4).

## 2. The target tree, and three places I would differ from the brief

```
askolar/
  apps/
    web/             index.html, 404.html, manifest, sw.template.js, assets/, content/, share/, tests/e2e/
    mobile/          the Flutter app (today mobile/)
    capacitor/       the fallback trial, never shipped (today capacitor/)
  api/
    functions/       the 8 server functions (today netlify/functions/)
    lib/  tests/  package.json
  backend/
    supabase/        migrations/, functions/ (send-push), config.toml
    tests/           sql/ and run_sql_tests.sh
    demo/            demo and pilot data scripts (today supabase/demo/)
    ALL_IN_ONE.sql   generated
  packages/
    contracts/       routes.json first; roles, status words, error codes, strings and generated types later
  tools/  docs/  .github/  netlify.toml  README.md  SETUP.md  APP.md  CHANGELOG.md
```

1. **`backend/supabase/`, not `backend/migrations/`.** The Supabase command line (used by `migrations.yml`) looks for a folder named `supabase/` inside the project directory. With the folder kept under that name inside `backend/`, the workflow only needs `--workdir backend`. Moving migrations to a differently named folder breaks the tool unless every call passes a path. I have not tested the CLI with `--workdir`; it is a Phase 1 test.
2. **`netlify.toml` stays at the root.** Netlify reads it from the repository root. Inside it, `publish` becomes `apps/web` and `functions` becomes `api/functions`. Deploy preview must show all 8 functions working, since I did not check how Netlify finds the packages the functions import when `package.json` moves to `api/` (the AI functions use `@anthropic-ai/sdk`, `openai` and `@google/genai`).
3. **The Capacitor trial goes to `apps/capacitor/`**, as you said to keep it as a fallback. A branch would keep it out of every build and search. I recommend the folder for now and a branch later (decision D13 in `4-decisions.md`).

One more consequence, in your favour: today `publish = "."`, so Netlify serves the whole repository and `netlify.toml` blocks the non-website folders one by one (15 rules). One was forgotten: **`/netlify/functions/*.mjs` and `/netlify/lib/report.mjs` are downloadable now** [measured by HEAD request]. Publishing only `apps/web` removes the whole class of mistake, so Phase 1 closes it without a rule.

## 3. Where files go (the rules)

| Rule | From | To | Files | Why |
|---|---|---|---|---|
| R01 | `index.html`, `404.html`, `manifest.webmanifest`, `sw.template.js`, `sw.js` | `apps/web/` | 5 | the website entry |
| R02 | `assets/` | `apps/web/assets/` | 138 | website scripts, styles, images, icons |
| R03 | `content/`, `share/` | `apps/web/content/`, `apps/web/share/` | 1 + 6 | website content and share pages |
| R04 | `netlify/functions/`, `netlify/lib/`, `package.json` | `api/functions/`, `api/lib/`, `api/package.json` | 8 + 1 + 1 | server functions need secrets, so they are the start of `api/` |
| R05 | `supabase/migrations/`, `supabase/functions/`, `supabase/config.toml`, `supabase/ALL_IN_ONE.sql`, `supabase/demo/` | `backend/supabase/…`, `backend/ALL_IN_ONE.sql`, `backend/demo/` | 29 + 3 + 1 + 1 + 7 | the database |
| R06 | `tests/sql/`, `tests/run_sql_tests.sh` | `backend/tests/` | 27 + 1 | SQL tests belong with the database |
| R07 | `tests/e2e/` | `apps/web/tests/e2e/` | 47 | browser tests of the website |
| R08 | `tests/tools/` | `api/tests/` | 4 | tests of the server functions |
| R09 | `mobile/` | `apps/mobile/` | 110 | the Flutter app |
| R10 | `capacitor/` | `apps/capacitor/` | 119 | the fallback trial |
| R11 | `tools/routes.json` | `packages/contracts/routes.json` | 1 | the route list is a contract used by web, app and tests |
| R12 | the rest of `tools/`, `tools_build_sw.py` | stay, `tools/build_sw_legacy.py` | 11 + 1 | build and owner scripts |
| R13 | `docs/`, `.github/`, `netlify.toml`, `README.md`, `SETUP.md`, `APP.md`, `CHANGELOG.md`, `.gitignore` | stay | 31 + 4 + 1 + 4 + 1 | project files |

Totals: 511 move, 52 stay, 563 files. The complete list is `docs/restructure/file-map.csv`. The generator is a 60-line script I kept out of the repository (this stage is documents only); Phase 1 will commit it with the move so the same rules can be re-run and checked.

**Generated and untracked files to keep in mind.** `sw.js` is committed but generated (`tools/build.py`); Phase 2 stops committing it and writes it into the build folder. `supabase/ALL_IN_ONE.sql`, `assets/js/sims/index.js`, `assets/js/space/pilot-data.js`, `supabase/demo/load_demo_schools.sql` and the three files in `mobile/assets` (`books.json`, `sims.json`, `routes.json`) are generated and checked in CI with `git diff --exit-code`. `assets/js/skins.js` and the library lists are generated too but not checked. Each moves and its generator's paths change with it. `supabase/config.toml` is tracked but its project id was changed by someone else and is deliberately never committed from here. The stray root `package-lock.json` is untracked and stays out.

## 4. What breaks when files move (Phase 1's real work)

Files that mention each old path [counted by searching all 563 tracked text files]:

| Old path | Files mentioning it | Where (workflows / tools / tests / docs / netlify / code) |
|---|---|---|
| `assets/` | 50 | 3 / 6 / 1 / 10 / 1 / 29 |
| `supabase/migrations` | 29 | 1 / 2 / 6 / 3 / 0 / 17 |
| `supabase/` (demo, functions, config, ALL_IN_ONE) | 24 | 1 / 4 / 4 / 3 / 1 / 11 |
| `tests/e2e` | 55 | 1 / 2 / 45 / 4 / 0 / 3 |
| `tests/sql`, `run_sql_tests` | 11 | 1 / 0 / 8 / 2 / 0 / 0 |
| `tests/tools` | 8 | 1 / 0 / 4 / 2 / 0 / 1 |
| `mobile/` | 10 | 1 / 2 / 1 / 4 / 0 / 2 |
| `netlify/functions`, `netlify/lib` | 8 | 0 / 0 / 2 / 3 / 1 / 2 |
| `routes.json` | 13 | 1 / 2 / 1 / 3 / 0 / 6 |
| `sw.template.js`, `sw.js` | 11 | 1 / 1 / 0 / 4 / 1 / 4 |
| `capacitor/` | 10 | 1 / 0 / 0 / 3 / 0 / 6 |

Many of these are comments and documents. The ones that decide whether anything still works:

- **`netlify.toml`**: `publish`, `functions.directory`, and the repository-folder 404 rules (which become unnecessary).
- **`tools/build.py`**: `ROOT = parent.parent`, reads `assets/js/sims` and `sw.template.js`, writes `sw.js` and `assets/js/sims/index.js`. Every other generator has the same shape: `build_sql.py`, `build_pilot.py` (writes `supabase/demo/load_demo_schools.sql` and `assets/js/space/pilot-data.js`), `build_skins.py`, `build_library.py`, `make_share.py`, `build_mobile_assets.py` (reads `assets/js/sims/index.js`, `tools/routes.json`, `tools/library/books.json`; writes into `mobile/assets`).
- **The four workflows**: `checks.yml` (SQL runner, browser runner, six generated-file checks), `migrations.yml` (`paths: supabase/migrations/**` and the CLI), `mobile.yml` (`paths`, `working-directory: mobile`, and the simulation-list check), `capacitor.yml` (`paths` and `working-directory: capacitor`).
- **`apps/capacitor/scripts/bundle.mjs`** copies the website from `..`, which becomes `../web`.
- **The 45 test files that mention `tests/e2e` and the 8 that mention `tests/sql` or `run_sql_tests.sh`**: some of them open repository files by relative path, and I have not sorted which.
- **`tools/pilot/accounts.mjs`**, which you run: it must keep working or its instructions in `docs/` change.

**What does not break.** Public addresses (see section 1). The offline helper's file list, because it is made of root-relative URLs (`/assets/...`) and `apps/web` stays the root. The `#` routes, QR posters and shared links, which are in the address after `#`. The 8 function addresses (`/api/...`) because each function declares its own path (`export const config = { path: '/api/…' }`). The GitHub status-check names.

**How Phase 1 will prove nothing changed** (as the brief asks): the SQL suite, the browser suite, Flutter analysis and tests, a Netlify deploy preview, and a comparison of every file the preview serves, as a list of `url → sha256`, against the same list from the current site. They should differ only where a file contains a path. `sw.js` should be byte-identical, because its version is a hash of file contents, not paths [counted, `tools/build.py:50-58`].

## 5. Server functions and where each one goes

### Netlify Functions (8 files, 801 lines, plus 1 helper)

Every function declares its own address. None has a schedule.

| Function | Address | What it does | Secrets and settings it reads | Called from | Where it goes |
|---|---|---|---|---|---|
| `classroom.mjs` (48 lines) | `/api/classroom` | Turns a lesson id into a video-room address, and a signed token if the team runs its own Jitsi server. The database decides who may enter. | `SUPABASE_URL`, service-role key (or anon key), optional `JITSI_DOMAIN`, `JITSI_APP_ID`, `JITSI_APP_SECRET`, `JITSI_AUD` | `assets/js/space/store-classroom.js:13` | `api/` (it signs with a secret). |
| `config.mjs` (18) | `/api/config` | Gives the browser, the phone app and the Capacitor shell the **public** database address, anon key, login domain and error-reporting switch. | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `LOGIN_DOMAIN`, `ERROR_REPORTING` | `store.js:731, 742`, `mobile/lib/remote_config.dart:50`, `capacitor/native/native.js:25`, the latency test | **Stops being a function.** The values are public; write them into the build as a static file. This removes the 3.5 s first-visit wait. Keep a function only if you want to change the values without a deploy. |
| `pay.mjs` (84) | `/api/pay` | Starts a Chapa checkout for a tutor-course fee, and receives Chapa's confirmation (webhook). Off until the team enables it. | `SUPABASE_URL`, service-role key, `CHAPA_SECRET_KEY`, `CHAPA_WEBHOOK_SECRET`, optional `SITE_URL` | `assets/js/space/store-payments.js:25`; Chapa calls it | `api/`, with idempotency (Phase 5). |
| `report.mjs` (17) + `lib/report.mjs` (20) | `/api/report` | Receives browser error reports **only** when `ERROR_REPORTING` is on, scrubs them, writes a line to the function log. | `ERROR_REPORTING` | `assets/js/errors.js:16` | `api/` (or replaced by a reporting service, Phase 7). |
| `setup.mjs` (133) | `/api/setup` | First-run checklist and first-admin creation (needs `SETUP_CODE` until an admin exists, then admins only). | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, service-role key, `LOGIN_DOMAIN`, `SETUP_CODE`, `ANTHROPIC_API_KEY`, `ANTHROPIC_BASE_URL` | `assets/js/pages/setup.js:14, 69` | `api/`. |
| `signup.mjs` (114) | `/api/signup` | Self sign-up for students, independent teachers and school teachers. Reads class and school codes and creates the account. | `SUPABASE_URL`, service-role key, `LOGIN_DOMAIN` | `store.js:649` | `api/`, with rate limits (it creates accounts). |
| `tutor.mjs` (218) | `/api/tutor` | The AI tutor: checks the person's daily quota (`ai_usage`), calls the AI provider, returns the answer. | `SUPABASE_URL`, service-role key, `AI_MODEL`, `ANTHROPIC_API_KEY`/`ANTHROPIC_BASE_URL`, `OPENAI_API_KEY`/`OPENAI_BASE_URL`, `GEMINI_API_KEY`/`GOOGLE_API_KEY`/`GOOGLE_GEMINI_BASE_URL` | `CFG.tutorApi` in the AI page | `api/`, moved last. Its cost is the biggest unknown in the cost model. |
| `users.mjs` (169) | `/api/users` | Account management for teachers and the admin: create, reset, remove logins. | `SUPABASE_URL`, service-role key, `LOGIN_DOMAIN` | `CFG.usersApi` in the admin pages | `api/`. |

Notes:

- **Secrets.** Every function that needs the service-role key (`classroom`, `pay`, `setup`, `signup`, `tutor`, `users`) bypasses row-level security. That is why they belong in `api/` and why each needs its own check of who is calling. None of the secrets is in the repository.
- **`package.json` pins `latest`** for three AI packages and has no lockfile in the repository (the stray root `package-lock.json` is not tracked). A build can pick up a new major version without anyone choosing it. Phase 1 should pin and commit a lockfile under `api/`.
- **Region** of Netlify Functions: not stated in anything I read (see baseline section 6).
- **There is no shared rate limiter** in any function. `signup` and `users` create accounts; they will need one (design section 3).

### Supabase Edge Function (1)

| Function | State | Where it goes |
|---|---|---|
| `supabase/functions/send-push` (`index.ts`, `push.js`, `README.md`) | Written and tested (`tests/tools/push_test.mjs`), **not deployed**. Sends the push outbox through Firebase once keys exist; behind a switch that is off (`push_enabled`) [your earlier roadmap decision "D6", already made]. | `backend/supabase/functions/send-push`. Stays. |

### SQL functions

310 are defined in the 29 migrations; the website calls 147 of them [counted]. They are where whole-screen reads belong (Phase 4). `security definer` functions bypass row-level security and must check who is calling; `security invoker` ones, such as `next_up` and `search_all`, run with the caller's rights.

### Scheduled jobs

**One exists**, and it is conditional: the studio migration schedules `askolar-purge-recordings` daily at 03:17 with `pg_cron` to delete class recordings older than 30 days, **only if the `pg_cron` extension is on**, otherwise it logs a notice and expects a manual run [counted, `20261228120000_askolar_studio.sql:182-198`]. Whether it is running on the live database is **[not measured]**.

## 6. Rules written in more than one place

Each of these is a decision copied by hand. They are the places where web, app and database can drift apart, and the first things `packages/contracts` should own.

| Rule | Web | App (Dart) | Database | Risk |
|---|---|---|---|---|
| In-app link must match `^#[A-Za-z0-9/_.-]{1,200}$` (the only links a notification may carry) | `space/home.js:150`, `space/store-space.js:44` and `:128` | `handoff.dart:30`, `models.dart:254, 270, 291`, `services.dart:570`, `routes.dart:64` (a variant without `#`) | `…branaspace_foundation.sql:413, 504`, `…notifications_v2.sql:221` | 11 copies of one security-relevant pattern. A change in one and not another opens or blocks links. |
| Competition phase (open, soon, past) | `space/compete.js:10` | `models.dart:315` (`enum CompPhase`) and its logic | `competition_list` | The three disagree at the exact second a competition starts or ends. |
| Attendance rate (excused days left out) | `space/school-admin.js:20, 47` | `models.dart:195` | `child_overview`, `report_card` | A parent's number can differ from the school's. |
| Display name for another student: first name and initial | `space/store-tutors.js:67` (`shortName`) | `models.dart` (names arrive shortened) | `…competitions.sql:220, 334`, `…classroom.sql:58` | Privacy rule. The database is the real guard; keep one definition. |
| Notification groups `school`, `tutors`, `compete`, `family` | `space/store-space.js:117` | `models.dart:295`, `services.dart:551` | `notification_group()` in `…notifications_v2.sql` | A fifth group in one place only is dropped or rejected. |
| Roles (`student`, `teacher`, `educator`, `admin`, `pending`, `parent`, `tutor`, school admin by school role) | `pwa.js` (`STEM.tabSet`), `space/products.js`, `shell.js` | `bar.dart`, `models.dart` | `profiles_role_check` in `…askolar_accounts.sql:14` | Menu and rights disagree for a new role. |
| Bottom-bar sets and one-word labels in three languages | `pwa.js` (`STEM.tabLabels`) | `bar.dart`, `i18n.dart` (`bar…` keys) | none | A browser test compares the two today (`regression_tabbar.py`). The only duplicated rule with a test. |
| Search query length (2 to 60 letters) | none (the website has no `store-search.js`) | the search page | `search_all` (`length(q) < 2 or length(q) > 60`) | The website cannot use search yet. |
| All text in English, Amharic and Afaan Oromoo | `i18n.js` 50,958 B, `i18n-space.js` 46,606, `i18n-om.js` 36,143, `i18n-doors.js` 11,883, `i18n-arena.js` 7,775 (153 KB) | `i18n.dart` 61,515 B | `notification_templates` (rendered in the reader's language) | Three separate sets of translations for the same words. |
| Username characters (`a-z 0-9 . _ -`) | `store.js:336` | sign-in forms | `base_stem.sql:1267` | Low. |
| Which pages are public (can be shared) | `tools/routes.json` | `share.dart:11` (a regex of public page patterns) | none | The list in the app is hand-copied from the routes. |

## 7. Dart screens that repeat a website feature

The app is 8,601 lines of Dart in `mobile/lib` [counted]. Under Plan C the app keeps the phone-first products and sends everything else to the website. This table says what each part is and what happens to it.

| Dart file(s) | Lines | Does | Plan C verdict | When |
|---|---|---|---|---|
| `sims.dart`, `screens/sims_native.dart`, `screens/sims_more.dart` | 287 + 291 + 693 = 1,271 | **11 labs rewritten in Dart**: pendulum, projectile, Ohm's law, forces, unit circle, dice, pH, graphs, predator and prey, titration, balance | **Retire.** Stop adding labs in Dart (decided). | Each lab goes when its website version passes the phone check below. |
| `screens/labs.dart` | 136 | The Labs hub: list, search and subject chips for the 29 labs, native or website | **Retire** with the labs; the website's `#labs` page replaces it. | After at least the 11 labs above pass the phone check. |
| `screens/teacher.dart` | 271 | The teacher dashboard (classes, marking list) | **Review.** Keep only quick jobs (a mark, attendance); marking and class setup open the website. | Phase 8 |
| `screens/learn.dart` | 998 | The student's day: to do, hand-in, lectures, calendar, attendance, report cards | **Keep** (core). Calendar, attendance and report cards repeat website screens and are the first to check against the contracts. | — |
| `screens/exams.dart` | 309 | Take an exam | **Keep** (core). | — |
| `screens/compete.dart` | 422 | Competitions, entering, teams, leaderboard | **Keep** (core). | — |
| `screens/family.dart`, `screens/notices.dart` | 310 + 132 | Parent: children, attendance, report cards, notices | **Keep** (core). | — |
| `screens/books.dart` | 262 | Books library, saved offline | **Keep** (core, offline). | — |
| `screens/home.dart`, `shell.dart`, `site_tab.dart`, `account.dart`, `notify_settings.dart`, `search.dart`, `next_up.dart` | 252 + 448 + 143 + 313 + 95 + 244 + 170 | The shell, the website window, account, settings, search, "Next up" | **Keep.** | — |
| `services.dart`, `models.dart`, `i18n.dart`, `routes.dart`, `bar.dart` | 991 + 622 + 465 + 117 + 126 | The data layer, models, text, routes, bar | **Keep**, but this is where the duplicated rules of section 6 live: Phase 3 replaces the copied parts with generated ones. | Phase 3 |

Labs are 1,407 lines (16% of the app, with the hub).

**The phone check before a Dart lab is retired** (my proposal, for you to change): the website version has to
1. fit a 380 px screen with no sideways scroll, controls at least 44 px;
2. be usable in under 5 s on the "slow 4G, 4× slower processor" profile on a repeat visit; and
3. run smoothly while dragging a slider.

**Today the website lab does not pass 2.** The pendulum lab took 10.8 s cold and 4.4 to 10 s warm [measured, baseline section 3]. So retiring the Dart labs depends on the Phase 2 speed work, and the 11 Dart labs stay until then.

## 8. Everything else in the repository that Phase 1 must account for

- **`tests/e2e/` (47 files)** is the browser suite: about 45 minutes in one run, not parallel. It will move with `apps/web/`.
- **`tests/sql/` (27 files)** runs against Postgres 15 in CI and locally on port 54329 in my setup. It needs `supabase/migrations` by relative path.
- **`docs/review/`** (26 files) and the other `docs/*.md` mention old paths in prose. A scripted search-and-replace, then a read.
- **`share/`** holds 6 pre-built share pages made by `tools/make_share.py`; Phase 6 replaces them with real public pages.
- **Both phone shells** (`apps/mobile`, `apps/capacitor`) carry their own generated icons, splash images and platform folders: 40 + 19 files under `mobile/ios` and `mobile/android` and 27 + 77 under `capacitor/ios` and `capacitor/android`. They move as they are.
- **CHANGELOG.md** gets one entry for the move, then one per phase.

## 9. Risks of the move and how each is handled

| Risk | Why it matters | Handling |
|---|---|---|
| A moved file is missed and a page breaks | 511 moves | `file-map.csv` is complete and collision-free; the served-file hash comparison catches the rest |
| The Supabase CLI does not find the migrations | `migrations.yml` would fail or, worse, apply nothing | keep the folder named `supabase/` under `backend/`; test `supabase migration list --workdir backend` on a copy; the workflow only runs against staging unless started by hand |
| Netlify cannot find the function dependencies after `package.json` moves | all 8 functions fail on deploy | deploy preview first; fall back to a `package.json` copy at the root |
| The two phone shells stop building | a path in a script or workflow | their own workflows run in the Phase 1 check |
| History is hard to follow | people reading `git log` for a moved file | `git mv` only, in a commit with no content changes; `git log --follow` keeps working |

Rollback for Phase 1 is one `git revert` of the move commit (and of the path-fix commit), because moving and changing are separate commits, as the brief requires.
