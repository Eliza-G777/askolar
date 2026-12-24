# Stage 1: what exists in Askolar today

Read-only map. Nothing in the code was changed to make it. Written 2026-12-24 from the repository at commit `4cd4d7b` plus a few later doc-only files.

## 0. How this was made, and how far to trust it

| Source | What it gives | Limit |
|---|---|---|
| The code (`products.js`, `shell.js`, `nav.js`, `navmenus.js`, `doors.js`, `home.js`, `dash-*.js`, the `STEM.pages` list read from the running app) | Which products, menus and pages exist and for whom | Exact for what the code says. A page may still check the person again inside |
| A crawl of the **demo app** (localhost, 1280 px wide) signed in as one demo person per kind | How many taps from the start page to each page. A link in the top-bar dropdown counts 2 (open, click), a link in the side menu or footer 1, a link in the page 1 | Stops at **120 pages per person**, so "not seen" never means "cannot be reached". Demo mode only, so live-only pages and data are not covered |
| Counting words in the scripts and the 36 browser test files in `tests/e2e/` | "Mentions in code" and "browser tests" columns | **Rough**: a text match, not a real call graph. A short name such as `class` also matches `classes`. Use these as a hint, not a figure |
| Sizes | Real file sizes and the real `<script>` and `<link>` list of `index.html` | Exact |

Known gaps in the evidence:
- **Independent teacher (educator) was not crawled.** My sign-up step for that demo person did not take, so that crawl ran as a visitor. I did not use its result. Section 1 describes the educator from the code only.
- The "side menu" item counts are an **upper bound**: they ignore the `when()` conditions some items have. The "dropdown" counts are exact (they come from the same function the site uses).
- Task step counts in section 3 are marked **measured** (taps taken from the crawl) or **estimated** (the page is open, and the steps inside it come from reading the code). None of the estimated ones was clicked through by me.

---

## 1. People and products

### 1.1 Kinds of person and where they land

| Person | Role value | Lands on | Products with a door and dropdown |
|---|---|---|---|
| Visitor | none | `#home` (front page, five product doors) | Labs, Learn, Tutors, Compete, Schools |
| Student | `student` | `#dashboard` | all five |
| Parent | `parent` | `#my/family` | Labs, Tutors, Compete, Schools (the Schools menu becomes the family menu). **Learn shows nothing** (0 items) |
| Independent teacher / educator | `educator` | `#dashboard` | from the code: in the "learner" and "staff" lists, **not** in the "school" lists, so the Schools menu is the public part only |
| School teacher | `teacher` | `#dashboard` | all five |
| School admin | a teacher inside a school whose record says admin | `#my/school` | all five (the demo person has the role value `teacher`) |
| Tutor | `tutor` | `#my/tutors` | Labs, Tutors, Compete (and one Schools item). **Learn shows nothing** |
| Askolar team | `admin` | `#my/admin` | all five, plus the team pages under `#my/admin/…` and `#admin` |

(`STEM.homeFor(u)` in `assets/js/space/` returns these landing pages. `pending` is a fourth, short-lived state: someone who signed in with Google or e-mail and has not yet chosen who they are; they are sent to the "Who are you?" page.)

### 1.2 Menu items each person sees

**Dropdown** = what the top-bar menu of each product shows (exact). **Side** = what the product's side menu can show (upper bound). The dropdown for one product never shows more than eight links.

| Person (demo login) | Labs | Learn | Tutors | Compete | Schools | Sum of dropdowns | Sum of side menus (≤) |
|---|---|---|---|---|---|---|---|
| Visitor | 4 / 4 | 2 / 2 | 3 / 3 | 3 / 3 | 2 / 2 | **14** | 14 |
| Student `demo.liya` | 8 / 16 | 8 / 11 | 6 / 7 | 6 / 13 | 6 / 8 | **34** | 55 |
| Parent `demo.tigist` | 5 / 7 | 0 / 0 | 6 / 7 | 6 / 6 | 4 / 4 | **21** | 24 |
| School teacher `demo.bekele` | 8 / 17 | 8 / 13 | 3 / 4 | 8 / 12 | 6 / 22 | **33** | 68 |
| School admin `demo.almaz` | 8 / 17 | 8 / 13 | 3 / 4 | 8 / 12 | 8 / 22 | **35** | 68 |
| Tutor `demo.tutor` | 5 / 7 | 0 / 0 | 8 / 13 | 6 / 6 | 1 / 1 | **20** | 27 |
| Askolar team `demo.platform` | 8 / 17 | 8 / 13 | 3 / 4 | 8 / 12 | 1 / 22 | **28** | 68 |

Format: dropdown / side. The same page is listed in more than one product for the same person: for example **Certificates** is in both Learn and Compete, **Calendar** and **Reports** appear in more than one place, and the Schools block of `nav.js` lists **Report cards**, **Attendance**, **Classes**, **People** and **Families** more than once for school staff (two to three entries each in the table; some are filtered by group or by a `when()` test, so a person may see fewer, and I did not check which). These repeats are findings for Stage 2, not errors in the count.

Top bar on a signed-in start page (crawl, student): 172 distinct links on the page, of which only 2 are visible in the top bar, 17 in the side menu, 10 in the page body and 2 elsewhere. The other 141 sit inside closed menus and the footer.

### 1.3 Products, doors and side menus in the code

- `STEM.APPS` (the "apps" that own a side menu): home, family, studio, tutors, academy, school, challenges, community, explore, admin. Of these, `studio` is **Labs**, `academy` is **Learn**, `challenges` is **Compete**, `school` is **Schools**.
- `STEM.NAV` (menus, one table for dropdown and side menu): studio, academy, tutors, challenges, school, family.
- Five front doors (`STEM.DOORS`): Labs, Learn, Tutors, Compete, Schools. Explore is under "More".
- Old names still alive in the code and the crawl: `#studio`, `#academy`, `#challenges`, `#community`, `#explore`, `#projects`, `#guide`, `#coding`, `#club`, and the side page `#my/studio` (still reachable in 2 taps for six kinds of person after the Labs merge).

---

## 2. Every page

69 pages are registered in `STEM.pages` at run time (read from the running app). They come from 57 `STEM.pages.push` calls plus a loop that makes the product door pages. Routes with a trailing `-…` take an id (for example `#course-<id>`). Not listed here: about 30 simulation pages and the many `#my/<app>/<page>` pages, which are all served by the one `my` page (`dash-learn.js`) from the tables in `nav.js` and the `STEM.appPages` functions.

\* Roles allowed: from the page's registration. "anyone" means the page itself does not restrict by role (it may still show less to a visitor). Role names are shortened.
\*\* Mentions in code: how many times the route text appears in the scripts and `index.html`. Rough.
\*\*\* Browser tests: how many of the 36 test files appear to mention the route. Rough.
Last column: kinds of person whose crawl found the page, with the fewest taps: V visitor, S student, P parent, T teacher, A school admin, U tutor, X team. A route not found within 120 pages shows "not in crawl".

| Page (name) | Route | File | Roles allowed* | Mentions in code** | Browser tests*** | Seen in crawl (cost) |
|---|---|---|---|---|---|---|
| poster-competition | #poster | space/arena.js | anyone | 13 | 3 | V2 |
| competition | #competition | space/arena.js | anyone | 96 | 4 | V2 S1 P2 T2 A2 U2 X2 |
| poster | #poster | space/doors.js | anyone | 13 | 3 | V2 |
| help | #help | space/doors.js | anyone | 3 | 0 | V1 S1 P1 T1 A1 U1 X1 |
| tutors-how | #tutors/how | space/doors.js | anyone | 4 | 0 | V2 U1 |
| tutors-courses | #tutors/courses | space/doors.js | anyone | 2 | 2 | V2 U1 |
| labs-grade | #labs/grade | space/doors.js | anyone | 2 | 0 | V2 S2 T2 A2 U2 |
| labs-subjects | #labs/subjects | space/doors.js | anyone | 1 | 1 | V2 |
| learn-door | #learn | space/doors.js | anyone | 21 | 3 | V1 S1 P1 T1 A1 U1 X1 |
| poster-tutor | #poster | space/studio-ui.js | anyone | 13 | 3 | V2 |
| oldschool | #academy | space/school.js | anyone | 22 | 14 | V1 S1 P1 T1 A1 U1 X1 |
| subject | #subject | pages/labs.js | anyone | 0 | 3 | not in crawl |
| login | #login | pages/account.js | anyone | 55 | 21 | V1 S1 P1 T1 A1 U1 X1 |
| certificates | #certificates | pages/account.js | any signed-in | 29 | 3 | S1 P2 T2 A2 U2 X2 |
| cert | #cert-… | pages/account.js | any signed-in | 33 | 1 | not in crawl |
| verify | #verify | pages/account.js | anyone | 10 | 4 | V1 S1 P1 T1 A1 U1 X1 |
| exams | #exams | pages/exams.js | stu,tea,adm,edu | 27 | 1 | S2 P2 T2 A2 U2 X2 |
| exam | #exam-… | pages/exams.js | stu,tea,adm,edu | 39 | 2 | not in crawl |
| edit | #edit-… | pages/exams.js | tea,adm,edu | 10 | 1 | X2 |
| results | #results-… | pages/exams.js | tea,adm,edu | 9 | 2 | not in crawl |
| students | #students | pages/staff.js | tea,adm,edu | 14 | 4 | not in crawl |
| student | #student-… | pages/staff.js | tea,adm,edu | 30 | 13 | not in crawl |
| admin | #admin | pages/admin.js | tea,adm | 7 | 15 | X2 |
| code | #code | pages/code.js | anyone | 17 | 3 | V1 S1 P1 T1 A1 U1 X1 |
| setup | #setup | pages/setup.js | anyone | 12 | 2 | V1 S1 P1 T1 A1 U1 X1 |
| ai | #ai | pages/studio.js | stu,tea,adm,edu | 2 | 0 | S2 T2 A2 |
| learn | #learn | pages/learn.js | stu,tea,adm,edu | 21 | 3 | V1 S1 P1 T1 A1 U1 X1 |
| assignment | #assignment-… | pages/learn.js | stu,tea,adm,edu,tut | 18 | 2 | S1 X2 |
| course-report | #course-report-… | pages/learn.js | tea,adm,edu,tut | 4 | 1 | not in crawl |
| course | #course-… | pages/lectures.js | stu,tea,adm,edu,tut | 69 | 5 | S2 T2 A2 U2 X2 |
| lesson | #lesson-… | pages/lectures.js | stu,tea,adm,edu,tut | 19 | 5 | not in crawl |
| course-edit | #course-edit-… | pages/lectures.js | tea,adm,edu,tut | 14 | 3 | T2 A2 U2 X2 |
| lectures | #lectures | pages/lectures.js | stu,tea,adm,edu,tut | 13 | 2 | S2 T2 A2 U1 |
| classes | #classes | pages/classes.js | stu,tea,adm,edu | 53 | 3 | S2 T1 A2 X1 |
| class | #class-… | pages/classes.js | stu,tea,adm,edu | 92 | 2 | S2 T1 A2 X2 |
| signup | #signup | pages/classes.js | anyone | 69 | 10 | V1 S1 P1 T1 A1 U1 X1 |
| about | #about | pages/about.js | anyone | 13 | 3 | V1 S1 P1 T1 A1 U1 X1 |
| profile | #profile | pages/profile.js | stu,tea,adm,edu | 20 | 5 | S1 P1 T1 A1 U1 X1 |
| cv | #u-… | pages/profile.js | anyone | 12 | 6 | not in crawl |
| project | #project-… | pages/profile.js | anyone | 15 | 2 | not in crawl |
| reports | #reports | pages/reports.js | stu,tea,adm,pen,edu | 11 | 3 | not in crawl |
| report | #report-… | pages/reports.js | anyone | 22 | 3 | not in crawl |
| blog | #blog | pages/blog.js | anyone | 26 | 2 | V1 S1 P1 T1 A1 U1 X1 |
| userblog | #blog-… | pages/blog.js | anyone | 26 | 2 | V1 S1 P1 T1 A1 U1 X1 |
| post | #post-… | pages/blog.js | anyone | 26 | 3 | not in crawl |
| write | #write | pages/blog.js | stu,tea,adm,edu | 18 | 1 | not in crawl |
| library | #library | pages/library.js | anyone | 9 | 2 | V1 S1 T1 A1 U1 |
| my | #my | space/dash-learn.js | any signed-in | 726 | 23 | V2 S1 P0 T1 A0 U0 X0 |
| community-page | #community | space/community.js | anyone | 49 | 5 | V1 S1 P1 T1 A1 U1 X1 |
| studio-alias | #studio | space/landing.js | anyone | 3 | 9 | not in crawl |
| product-studio | #product-studio | (generated: loop in landing/tutors/family) | anyone | 0 | 0 | not in crawl |
| product-projects | #projects | space/landing.js | anyone | 3 | 5 | not in crawl |
| product-academy | #product-academy | (generated: loop in landing/tutors/family) | anyone | 0 | 0 | not in crawl |
| product-challenges | #product-challenges | (generated: loop in landing/tutors/family) | anyone | 0 | 0 | not in crawl |
| product-community | #product-community | (generated: loop in landing/tutors/family) | anyone | 0 | 0 | not in crawl |
| schoolsite | #schoolsite | space/school.js | anyone | 0 | 0 | not in crawl |
| product-tutors | #tutors | space/tutors.js | anyone | 24 | 13 | V1 S1 P1 T1 A1 U1 X1 |
| tutor | #tutor | space/tutors.js | anyone | 71 | 8 | V2 U1 |
| tutor-course | #tutor-course | space/tutor-courses.js | anyone | 22 | 4 | V2 |
| schools | #schools | space/portal.js | anyone | 26 | 9 | V1 S1 P1 T1 A1 U1 X1 |
| competitions | #competitions | space/compete.js | anyone | 38 | 6 | V1 S1 P1 T1 A1 U1 X1 |
| competition | #competition | space/arena.js | anyone | 96 | 4 | V2 S1 P2 T2 A2 U2 X2 |
| competition-play | #competition | space/compete.js | any signed-in | 96 | 4 | V2 S1 P2 T2 A2 U2 X2 |
| welcome | #welcome | space/onboard.js | any signed-in | 3 | 3 | not in crawl |
| product-explore | #product-explore | (generated: loop in landing/tutors/family) | anyone | 0 | 0 | not in crawl |
| dashboard | #dashboard | pages/account.js | any signed-in | 40 | 12 | S0 P1 T0 A1 U1 X1 |
| books | #books | space/books.js | anyone | 3 | 2 | V2 S2 T2 A2 |
| competition-lab | #competition | space/arena.js | any signed-in | 96 | 4 | V2 S1 P2 T2 A2 U2 X2 |
| app | #app | pwa.js | anyone | 17 | 11 | V1 S1 P1 T1 A1 U1 X1 |

Pages with **no browser test file mentioning them** (by the rough match): `help`, `tutors-how`, `labs-grade`, `ai`, `product-studio`, `product-academy`, `product-challenges`, `product-community`, `product-explore`, `schoolsite`. Several of these are just aliases.

Pages with **no inbound link in the code** (by the rough match): the five `product-*` door pages and `schoolsite` (they are reached by their short names, `#studio`, `#academy` and so on, from outside links and QR posters), and `subject` (reached by subject names).

---

## 3. Key tasks, step by step

A "tap" is one tap or click. "Start" is the person's own home. **M** = measured by the crawl (taps to the page); **E** = the steps inside the page are estimated from the code.

### Visitor (starts on `#home`)

| Task | Path | Taps |
|---|---|---|
| Try a lab | Home → `#labs` → choose a lab (e.g. `#pendulum-energy`) | **2–3 (M)**, and the lab runs at once |
| Find a tutor | Home → `#tutors` → `#tutor/<name>` | **2 (M)** to a tutor page |
| Open a public competition and enter it | Home → `#competitions` → `#competition/cup-2026-r1` → `…/enter` → sign in or sign up → form | **3 (M)** to the enter page, then an account is needed (sign-up 3–4 more screens E) |
| Find a school | Home → `#schools` → `#s/demo-tana-secondary` | **2 (M)** |

### Student (starts on `#dashboard`)

| Task | Path | Taps |
|---|---|---|
| Join a class with a code | `#classes` (2) → code field → Join | **2 (M)** + 2 (E) |
| Open this week's lecture and ask a question | `#lectures` (2) → open the lecture (3) → question box → send | **3 (M)** + 2 (E) |
| Hand in an assignment | `#my/academy/assignments` (1) → open one (2) → write or attach → hand in | **2 (M)** + 2 (E) |
| Take an exam | `#exams` (2) → open exam → answer → submit | **2 (M)** + 3 to many (E) |
| Enter a competition with a team | `#competitions` (1) → competition (2) → enter (3) → team page (`#my/challenges/entries/team`, 2 from home) → name team, invite → submit | **3 (M)** + 3–4 (E) |
| See marks | `#my/academy/grades` (2) | **2 (M)** |

### Parent (starts on `#my/family`)

| Task | Path | Taps |
|---|---|---|
| Link a child | `#my/family/link` (1) → code or username → send | **1 (M)** + 2 (E) |
| See attendance and report cards | `#my/family/child/<id>` (1) and `#my/family/reportcards` (1) | **1 (M)** |
| Book a tutor | `#my/tutors` (1) → a tutor → ask for a session → send | **1 (M)** + 3 (E) |
| Pay a tutor fee | `#my/tutors/payments` (2) → pay | **2 (M)** + 1–2 (E) |

### Teacher (school teacher, starts on `#dashboard`)

| Task | Path | Taps |
|---|---|---|
| Make a course with a week of lectures | `#course-edit-new` (2) → title → week → add lectures → publish | **2 (M)** + about 6–10 (E), the longest everyday task |
| Mark work | `#my/academy/marking` (1) → open work → mark | **1 (M)** + 2 (E) |
| Take attendance | `#my/academy/attendance` (1) → tick → save | **1 (M)** + 2 (E) |
| Enter marks | `#my/academy/gradebook` (2) → cell → type | **2 (M)** + 1 per mark (E) |

### School admin (starts on `#my/school`)

| Task | Path | Taps |
|---|---|---|
| Set up terms and sections | `#my/school/year` (1) and `#my/school/sections` (1) | **1 (M)** each + form (E) |
| Add teachers | `#my/school/people` (1) → add | **1 (M)** + 2–3 (E) |
| Publish a notice | `#my/school/news` (1) → write → publish | **1 (M)** + 2 (E) |
| Print report cards | `#my/school/reportcards` (1) → pick section → print | **1 (M)** + 2 (E) |

### Tutor (starts on `#my/tutors`)

| Task | Path | Taps |
|---|---|---|
| Set up a profile | `#my/tutors/profile` (1) | **1 (M)** + form (E) |
| Publish a course with a free preview | `#my/tutors/courses` (1) → new → weeks and lessons → mark one free → publish | **1 (M)** + 6–10 (E) |
| Record a lesson | `#my/tutors/studio` (1) | **1 (M)** + record (E) |
| Teach live and show a lab | `#lectures` (1) → live room → pick a lab | **1 (M)** + 2–3 (E) |

### Askolar team (starts on `#my/admin`)

| Task | Path | Taps |
|---|---|---|
| Approve a tutor | `#my/admin/tutors` (1) → open → approve | **1 (M)** + 2 (E) |
| Run a competition | `#my/challenges/create` (2) or `#my/challenges/organize/start` (2) | **2 (M)** + form (E) |
| Change the site's look | `#my/admin/brand` (1) → pick a look → save | **1 (M)** + 2 (E) |

Note: for the team, "Run a competition" has **two** starting places in the menus (`create` and `organize/start`), and for the school admin, **Set up terms** has two places (`year` and `sections`). Whether they are the same screen is a Stage 2 question.

---

## 4. Sizes

### 4.1 Scripts and stylesheets

| Item | Count | Size |
|---|---|---|
| All JavaScript in `assets/js` | 120 files | 2,282,826 bytes (2.28 MB) |
| of which `assets/js` (core) | 19 | 299 KB |
| `assets/js/pages` | 18 | 368 KB |
| `assets/js/sims` (labs) | 30 | 398 KB |
| `assets/js/space` (products) | 53 | 1.22 MB |
| CSS | 4 hand-written + 1 generated | style.css 101 KB (1,076 lines), space.css 179 KB (1,627 lines), lectures.css 13.7 KB (107 lines), askolar.css about 9 KB (generated) |

Largest scripts: `store.js` 98 KB, `school-admin.js` 60 KB, `store-arena.js` 56 KB, `school.js` 55 KB, `pages/lectures.js` 53 KB, `compete.js` 52 KB, `sims/biology-dissection.js` 52 KB, `i18n.js` 51 KB, `tutors.js` 50 KB, `shell.js` 45 KB, `i18n-space.js` 44 KB, `classes.js` 42 KB, `admin.js` 40 KB, `store-open.js` 39 KB, `pilot-data.js` 39 KB.

### 4.2 What loads on the first visit

`index.html` (24 KB) loads **89 scripts and 4 stylesheets before the first screen**:
- JavaScript: **1,842,309 bytes**, no `defer` and no `async`, so each script blocks the page in turn.
- CSS: **303,066 bytes**.
- Not loaded on the first visit: 30 lab simulations (loaded when a lab opens) plus `labkit.js` and `pilot-data.js`. Only two files in the whole app (`core.js`, `store-pilot.js`) call the lazy loader.
- Every kind of person loads the same 89 scripts: a visitor on the front page loads the school-admin, arena, tutor and exam code too.

### 4.3 Offline copy

`sw.js` caches the same files (`tools/build.py` lists them and hashes their bytes), so the offline app grows with every added file.

---

## 5. What the next stage will use

Stage 2 will start from the facts above, in particular: the repeated Schools menu items (section 1.2), the old names that still work (1.3), the 89 blocking scripts (4.2), and the pages with no test or no link (section 2).
