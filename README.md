# Askolar

**One Space. Many Ways to Learn.** Askolar is a learning platform that started as Brana STEM, the website of the Brana STEM Club at Dangila General Secondary School in Ethiopia. It brings six products together under one account:

| Product | What it is | Status |
|---|---|---|
| **Askolar Studio** (`#studio`) | 29 interactive labs in physics, chemistry, biology and maths, 5 project studios, a Python coding lab, AI tutor and AI Studio, lab reports, certificates. Works offline once installed. | Working |
| **Askolar Tutors** (`#tutors`) | Home and online tutoring for K–12: checked tutors, guardian approval, tutor courses with an optional fee in birr (paid to the tutor directly, or online through Chapa when the Askolar team switches it on), and live classes in a Jitsi video room. | Tutor courses: 3.0; fees and live classes: 3.1 (see CHANGELOG) |
| **Askolar Projects** (`#projects`) | Projects from the studios, shareable profiles and CVs. | Working (team projects in Phase 5) |
| **Askolar Academy** (`#academy`) | A school's classes, courses, assignments, exams and notices. Dangila General Secondary School is school 1. | Working for one school (several schools in Phase 4) |
| **Askolar Challenges** (`#challenges`) | Class challenges in the labs, badges, leaderboards, timed exams. | Working (competitions in Phase 6) |
| **Askolar Community** (`#community`) | The Brana STEM Club (community 1), the blog, notices. | Working (discussions and events in Phase 6) |

The architecture and the phased roadmap are in the Askolar architecture document. Phase 1 (this version) is the foundation: brand and navigation, product pages, the shared data foundation, and products that load on first visit. See [CHANGELOG.md](CHANGELOG.md).

**To go live, follow [SETUP.md](SETUP.md).** Demo mode (everything saved in one browser) runs only on your own computer (localhost), never on the live site. Demo accounts: `elizabeth / admin123`, `teacher / teacher123` and `abebe / student123`.

## How it is built

- **Plain HTML, CSS and JavaScript** with no framework and no build step for the site itself. Hosted on **Netlify**; works as an installable app with offline labs.
- **Supabase** (Postgres) for accounts and data. **Row-level security on every table**: the database itself decides what each person may see or change. Changes with rules (marking, certificates, reports, roles) run inside database functions.
- **Netlify Functions** for anything that needs a secret: creating accounts, the setup check, the AI tutor. Every function checks the caller's login and role itself.
- **One data layer, two back ends**: `STEM.store` talks to Supabase on the live site, or to the browser in demo mode, with the same functions.

### Shared foundation (Phase 1)

Every product uses the same accounts and services, so none of them has its own login or database:

- **Schools and memberships**: a person can hold several roles (platform admin, school admin, teacher, student, parent, tutor). `profiles.role` still works and keeps memberships in step.
- **Guardians**: parents linked to a student's account (the linking steps arrive with Askolar Tutors).
- **Communities**: clubs and groups, starting with the Brana STEM Club.
- **Notifications**: the bell; made only by the database.
- **Reports and moderation**: the Report link and the queue in Admin → Reports.
- **Audit log**: append-only record of important changes.
- **Product switches**: Admin → Products.
- **Children's privacy**: students count as children until an adult says otherwise; visitors see only a child's first name and initial.

## Folders

```
apps/web/                      the website: this is the folder Netlify publishes (the paths below are inside it)
  index.html                     page shell, home page, club and guide pages
  assets/css/style.css           base styles for every page
  assets/css/space.css           Askolar design system: app shell, dashboards, product pages
  assets/js/core.js              shared helpers, and loading of simulations on first use
  assets/js/config.js            settings that are not secret
  assets/js/i18n.js              English ↔ Amharic, day and night mode
  assets/js/brand.js             platform name and colours (Admin → Site & Branding)
  assets/js/store.js             data layer: Supabase (live) or this browser (demo)
  assets/js/ui.js                tables, dialogs, toasts, site data
  assets/js/labkit.js            shared parts for the bigger labs (loaded with the first lab)
  assets/js/sims/*.js            one file per simulation; sims/index.js is the generated list
  assets/js/pages/*.js           pages: labs, account, classes, courses, exams, admin, blog, profile …
  assets/js/space/               Askolar shared services
      products.js                the six products and their on/preview/off switches
      store-space.js             data functions for schools, clubs, notifications, reports, audit log
      pages.js                   school page, club pages, product cards
      landing.js                 the six product landing pages
      shell.js                   app shell: sidebar, product switcher, search, breadcrumbs, building blocks (STEM.ds)
      dash-learn.js              dashboards: My Askolar, Studio, Academy (#my/<product>/<section>)
      dash-more.js               dashboards: Tutors, Studio projects, Challenges, Community, Administration
      notify.js                  notification bell and the Report dialog
      admin-space.js             Admin tabs: Products, Schools, Reports, Audit log
      i18n-space.js              Amharic for the Askolar pages
      i18n-om.js                 Afaan Oromoo (first version, to be checked by a native speaker)
  assets/js/pwa.js               the app: install, phone menu, offline and update notices
  assets/js/app.js               menus, router, start-up
  tests/e2e/                   browser tests (Playwright) in demo mode; run_all.py runs them all; outside websites are blocked (localonly.py)
apps/mobile/                   the Flutter phone app (see apps/mobile/README.md)
apps/capacitor/                the website packaged as an app: a trial kept as a fallback, not shipped
backend/supabase/migrations/*.sql   database changes, in order (Supabase CLI: run it from backend/)
backend/supabase/ALL_IN_ONE.sql     all migrations in one file, for the SQL Editor (generated)
backend/supabase/functions/    Supabase Edge Functions (the push sender)
backend/supabase/demo/         demo and pilot data scripts: run by hand, never automatically
backend/tests/run_sql_tests.sh      runs the migrations twice on an empty Postgres, then the security tests
backend/tests/sql/             security tests: each role tries what it should and should not do
packages/contracts/routes.json      the route table the website, the app and the tests share
netlify/functions/*.mjs        server functions (config, setup, signup, users, tutor, pay, classroom)
tools/build.py                 makes sims/index.js and sw.js (run after changing files)
tools/build_sql.py             makes backend/supabase/ALL_IN_ONE.sql from the migrations
tools/                         the other build tools and the pilot account script
.github/workflows/             Checks on every push; Database migrations to staging and production
docs/                          notes, reviews and the restructure plan (docs/restructure/)
```

## Working on it

```
python tools/preview.py              # website :8834 and phone app preview :8833 on sample data, also from a phone on the same Wi-Fi (Windows: double-click start-askolar.bat)
python3 -m http.server 8770 --directory apps/web   # then open http://localhost:8770 (demo mode)
python3 tools/build.py               # after adding or changing any site file or simulation
python3 tools/build_sql.py           # after adding or changing a migration
bash backend/tests/run_sql_tests.sh          # needs a local Postgres (PGHOST, PGUSER …)
python3 apps/web/tests/e2e/run_all.py         # needs: pip install playwright && python -m playwright install chromium
```

**Database changes** are new files in `backend/supabase/migrations/` named `YYYYMMDDHHMMSS_what_it_does.sql`. Write them so they can run again (`create … if not exists`, `drop policy if exists` before `create policy`, guarded constraints), switch on row-level security in the same file as the table, and add tests to `backend/tests/sql/`. Never weaken an existing rule to make a new feature work.

**Adding a coded simulation**: copy a file in `apps/web/assets/js/sims/`, change its `id`, `subject`, `title` and `mount` code, run `python3 tools/build.py`, and commit. Then open **Admin → Labs** and press **Add them to the site**.

## Certificate levels (per subject)

1. **Explorer**: open every lab
2. **Investigator**: complete every lab and pass at least one exam
3. **Scientist**: pass at least two exams with a best-score average of 85% or more
4. **STEM Scholar**: Investigator in every subject

A lab counts as completed after 2 minutes of active use (and 10 actions in built-in simulations).

## Before Askolar

### Brana STEM phase 7: branding, reports, challenges, blog, Google sign-in

- **Admin → Site & Branding**: platform name (English/Amharic), tagline, colour, logo, certificate issuer. Saved in `app_settings.brand`, cached in the browser.
- **New labs**: Ray optics bench (lenses, mirrors, prism, critical angle), Genetics (DNA → protein, mutations, Punnett squares up to 3 traits), Advanced calculus (area and volume of revolution, Taylor series, slope fields with Euler), Applied maths (3D nets, probability and line fitting, vectors and wave interference).
- **Upgrades**: Mini CAD exports STL with the holes really cut out (solid geometry); the hydrocarbon builder names rings (cyclo-), alcohols and carboxylic acids; optional lab sounds and effects (drops and colour flashes in titration, sparks and smoke in the circuit designer, strobe trails and landing dust in projectiles).
- **Lab reports** (`apps/web/assets/js/pages/reports.js`), **teacher challenges, badges and grade sheets** (`challenges.js`), **blog** (`blog.js`), **simulation library** (`library.js`), **CSV student import** (Admin → Users), **offline progress file**.
- **Speed**: pages show at once from the last saved copy while the database loads; database calls give up after 15 s; a stuck page offers “Try again / Go home”; menu links reload the current page.
- Database: now part of the first migration (`backend/supabase/migrations/…_brana_stem_base.sql`).

### Brana STEM phase 4: Physics, anatomy and reaction labs, classroom, sign-up

- **Physics** now contains electricity and mechanics: circuit builder, Ohm's law, PhET circuit kit, **projectile motion** (planets, target game), **pendulum and energy** (KE/PE bars, measured vs formula period, damping) and **forces and motion** (F = m × a with friction and a velocity graph).
- **Biology anatomy**: **human body explorer** (clickable organs with English and Amharic names; animated blood flow, breathing, digestion and nerve signals; exercise mode), **inside the heart** (four chambers, valves opening and closing, blood flow through each phase, slow motion), **cell explorer** (animal and plant cells, clickable organelles, quiz).
- **Chemistry**: **collision theory** (particles react only with enough energy; temperature, concentration and catalyst; rate graph with earlier runs kept for comparison) and a **balancing equations** game with atom counts and molecule pictures.
- **Classroom** (`apps/web/assets/js/pages/classes.js`): classes with a join code; Stream (announcements and comments); Classwork (courses, labs, exams, assignments, materials with due dates and each student's status); People; Grades (gradebook with CSV); a "To do" list on the student dashboard.
- **Student sign-up** with a class code (`netlify/functions/signup.mjs`), which the admin can switch off.
- Database changes: now part of the first migration.

### Brana STEM phase 3: easier setup, Amharic, night mode, AI Studio, e-learning

- **Settings from Netlify** (`netlify/functions/config.mjs`): the site reads its Supabase URL and anon key from Netlify environment variables, so `config.js` stays empty.
- **Setup page** `/#setup` (`netlify/functions/setup.mjs`, `apps/web/assets/js/pages/setup.js`): checks every connection and creates or repairs the admin account. Only a logged-in admin can use it (checked on the server), except before the first admin exists; repairs also need `SETUP_CODE`.
- **English ↔ Amharic** (`apps/web/assets/js/i18n.js`): one button translates menus, buttons and pages. The translations are an editable list.
- **Day / night mode**: one button, remembered on each device.
- **AI Studio** `/#ai` (`apps/web/assets/js/pages/studio.js`): Claude, ChatGPT and Gemini through Netlify AI Gateway, with seven tools (ask, explain simply, step-by-step solver, English↔Amharic translation, flashcards, practice quiz, writing feedback) and side-by-side model comparison. The admin manages the model list and limits.
- **E-learning** `/#learn` (`apps/web/assets/js/pages/learn.js`): courses with lessons (text, video, links, a lab, an exam), lesson completion, assignments with teacher marking and feedback, and course progress reports.

### Brana STEM phase 2: AI tutor and coding lab

- **AI tutor** (`netlify/functions/tutor.mjs`, `apps/web/assets/js/pages/tutor.js`): a chat panel on every lab page that knows the subject and lab, teaches with hints, and answers in Amharic or English. It runs through Netlify AI Gateway, with daily limits per student and teacher stored in Supabase (`ai_usage`, `app_settings`). The admin can switch it on or off per subject and add subject instructions. Teachers can draft exam questions with it.
- **Coding lab** (`apps/web/assets/js/python.js`, `apps/web/assets/js/pages/code.js`): Python (Pyodide) runs in a Web Worker in the browser, with an editor, program input, matplotlib graphs, a 20-second stop for endless loops, automatic checks, and a playground with examples. Coding exercises are a fourth lab kind (`code`) and count towards certificates.
- Database changes: now part of the first migration.
