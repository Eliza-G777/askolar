# Stage 2: redundancy, dead weight, friction, inconsistency, speed

Read-only. Nothing in the code was changed. Evidence comes from the repository at `4cd4d7b`, the Stage 1 crawl of the demo app, and a few extra scripted checks. Facts are in [1-map.md](1-map.md).

**Confidence:** **high** = measured or read directly in the code; **medium** = the facts are measured but whether it is a real problem needs a person to look at the screens; **low** = a hint to check.

**What I did not assess** (so Stage 3 does not pretend I did): which of the 64 confirmation dialogs are needed; which forms ask for something the system already knows (beyond reading the sign-up code); whether the screens behind each pair of look-alike routes (A5, A6) are really the same content; contrast on every page in every look; the independent-teacher home (not crawled); anything on live data (the crawl was demo only).

**Suspicions that did not hold up** (good news, listed so nobody hunts them again): escaping, toasts, confirmations, Markdown and embeds are already shared (see A9); only 2 of 351 data-layer functions look unused (B1); only about 3% of CSS class names are unused (B2).

---

## A. Things that do the same job twice

| # | Finding | Evidence | Confidence |
|---|---|---|---|
| A1 | **Courses exist in three costumes.** Classes (a roster, posts, assignments), courses (weeks, lessons, marks) and tutor courses. Tutor courses are the same data as courses with a second set of pages. | Tables `classes`, `class_members`, `class_posts`, `assignments` vs `courses`, `course_units`, `course_members`, `course_announcements`. `store-tutor-courses.js` reads `d.courses` and `course_units`. Pages `#course-<id>` and `#tutor-course/<id>`; menus "My classes", "Courses", "My courses" (Tutors), "Tutor courses". | Tutor courses = same data: **high**. Whether classes and courses should merge: **medium** (a class is a group of people, a course is content; they may need to stay two ideas but with one name each) |
| A2 | **Exams, competitions and challenges** are three systems for "a timed task with a score". | Tables `exams` + `exam_questions` + `attempts`; `competitions` + 12 `competition_*` tables; `challenges` + `challenge_submissions`. Menus: Learn → Exams; Compete → Competitions and Class challenges. "Set a challenge" is listed in **Labs → Teach** and in **Compete**, and a third entry point `#my/challenges/organize/start` exists. | **medium** |
| A3 | **Clubs and community groups are one thing with several names.** One table `communities` holds both (a school's club has `school_id`). | Routes `#club`, `#community`, `#my/community`, `#my/community/clubs`, `#my/school/clubs`; menu "Community and clubs"; the 3.x migration says "the clubs and groups that already exist". | Same data: **high**. Naming: **high** |
| A4 | **"Notices" is two routes and three other things.** | Same label "Notices" opens `#my/school/notices` for students and `#my/school/news` for staff. Other announcement places: `class_posts`, `course_announcements`, community posts, `school_events`. Separately, the Askolar team's site news table is also called `news`. | Label duplicate: **high**. Whether to merge the other places: **medium** |
| A5 | **Many home-like screens.** | A student reaches, in one tap, `#dashboard`, `#my/home/space`, `#my/home/journey`, `#my/labs`, `#my/academy`, `#my/challenges`, `#my/school`, `#my/tutors`, and each product menu also has an "Overview" item. Role homes: `#dashboard` (student, teachers), `#my/family`, `#my/school`, `#my/tutors`, `#my/admin`. | Count: **high**. Content overlap: **not compared** |
| A6 | **Public twin and in-shell twin of the same page.** | In the student crawl both exist at one tap: `#labs` and `#my/labs/labs`; `#competitions` and `#my/challenges/competitions`; `#tutors` and `#my/tutors`; `#learn` and `#my/academy`; `#schools` and `#my/school`; and three routes for project studios: `#studio`, `#my/studio`, `#my/labs/studios`. The Labs merge left `#my/studio` reachable from six kinds of person. | Routes exist: **high**. Same content: **low** (not compared) |
| A7 | **Progress, marks and certificates are shown in many places.** | Marks: `#my/academy/grades`, `#my/challenges/results`, `#my/labs/mylabs`, `#reports`, `#profile` (portfolio), `#my/home/journey`. "Certificates" is a menu item in both Learn and Compete for the same page `#certificates`. Tables: `certificates`, `competition_awards`, `badges`, `report_cards`, `lesson_progress`, `lab_progress`, `assessment_scores`, `attempts`. | **medium** |
| A8 | **Menu entries that look repeated.** *(Corrected in Stage 4, part 2.)* In the Schools block of `nav.js`, Report cards, Attendance, Classes, People and Families are each listed more than once, but the variants are mutually exclusive (`when: isSA` against `when: !isSA`, or student against staff), so a person sees each once. The real repeats were: Certificates in both Learn and Compete for the same page, and the label "Notices" for two routes (student and staff). | `nav.js`, re-read with the `when` conditions. | **high** |
| A9 | **Helpers: mostly already shared.** Escaping: one definition. Toasts: `ui.toast` used 297 times in 54 files. Confirmations: `ui.confirm` 64 of 65 uses. Markdown: one converter (`lectures.js`). Embeds: one (`lectures.js`). **The real copies are:** (1) **dates**: `ui.fmtDate` plus at least 7 local formatters (`lectures.js` `when`, `hm` and a day heading; `arena.js` `dt`; `community.js` `when`; `dash-learn.js`; `school-admin.js`; `home.js`); (2) **ids**: `uid` in `store.js`, `newId` in `store-lectures.js`, `sid` in `studio-room.js`, and inline `crypto.randomUUID` in `store-studio.js` and `store-books.js`; (3) **money and prices**: `money` in `payments-ui.js`, `price` in `tutors.js` (twice). | Grep counts as listed. | **high** |
| A10 | **Every rule is written twice on purpose: live and demo.** 351 data-layer functions; 310 are defined in two places (LIVE for Supabase, DEMO for the browser). Example: `profileOk` in `store-tutors.js` copies the database rules. This is the largest duplication in the code and the reason a change takes twice as long. | `store*.js` scan. | **high**; cannot be removed without giving up demo mode, only contained |

---

## B. Dead or nearly dead

| # | Finding | Evidence | Confidence |
|---|---|---|---|
| B1 | Two data-layer functions are never mentioned outside their own definition: `deleteClass` (`store.js` lines 320 and 639) and `listReportCards` (`store-schooladmin.js` lines 47 and 139). | Whole-repo word count, including tests. They could be called through a variable name, so check before removing. | **medium** |
| B2 | About 47 of about 1,570 CSS class names appear in no script and no `index.html` (style.css 18, space.css 27, lectures.css 1, askolar.css 1). Examples: `acctform`, `coursehead`, `fclub`, `fteam`, `tutorfab`, `tuthero`, `dstat`. Some are built from pieces in code (`s-biology`, `st-*`), so the real figure is lower. | Class-name scan. | **medium**; small either way |
| B3 | 108 of 2,010 translation entries (5%) have English text found nowhere in the scripts (59 in `i18n.js`, 28 in `i18n-space.js`, 16 in `i18n-om.js`, 5 in `i18n-doors.js`). Text built from parts will look unused when it is not. | Entry scan. Translation works by swapping the exact English text on screen, so **any label I shorten needs its Amharic and Afaan Oromoo entries changed in the same step** (a risk for Stage 4). | **medium** |
| B4 | **Four sign-up switches exist but only one has a screen.** The database holds `signup` (students), `educator_signup`, `school_signup`, `tutor_signup` and `parent_signup`; `netlify/functions/signup.mjs` reads them all (`kind + '_signup'`), but the Askolar team's page (`admin.js`, line 215) only has the checkbox for students. The other four can be changed only in the database. | Code and migrations. | **high** |
| B5 | **Old-name leftovers.** "brana" appears in 23 script/HTML files (42 lines), "Brana" in 8 (21), "BranaSpace" in 1; in SQL files 7; in test files 23. Most are **internal and should stay** (saved-data keys like `branaBrand`, `branaOpenProject`; the applied first migration `brana_stem_base.sql`; the live project name `brana-stem`; certificate codes `BRS-…`). People can see: "Brana STEM" in a few Amharic labels and about text (`i18n.js` lines 22–31, 173) and the cad-studio export "Brana Studio part". `brand.js` already rewrites the old platform name on screen. | grep. | internal: **high**; visible: **medium** |
| B6 | **Aliases kept on purpose, not dead:** the five product door pages `#studio`, `#academy`, `#challenges`, `#community`, `#explore`, plus `#projects`, `#guide`, `#coding`, `#club`, `#poster/…` have no in-app link (by my count) but exist for old links and QR posters. Stage 3 must keep them working. | Page list, link count. | **high** |
| B7 | 10 pages are mentioned by no browser test file: `help`, `tutors-how`, `labs-grade`, `ai` and the door aliases. | Test scan. | **medium** (rough text match) |

---

## C. Friction

| # | Finding | Evidence | Confidence |
|---|---|---|---|
| C1 | **Signed-in pages have no visible page title (`<h1>`).** The only `<h1>` in the page is a hidden copy of the old home heading "One Space. Many Ways to Learn." Of 11 student routes I checked, only `#labs` and `#tutors` have a visible `<h1>`; the other 9 (`#dashboard`, `#learn`, `#my/academy`, `#classes`, `#certificates`, `#competitions`, `#my/tutors`, `#schools`, `#my/school`) have none. A screen reader finds no title, and the page-level wording of every screen is only an `<h2>`. | Scripted DOM check, 2026-12-24. | **high** |
| C2 | **Menus bury the choices.** On a student's home only 2 links are in the top bar and 17 in the side menu; 141 of 172 links are inside closed menus or the footer. The dropdown sums to 34 items for a student, 33 for a teacher, 35 for a school admin. | Crawl and `STEM.nav.groups`. | counts **high**; is it too many: **medium** |
| C3 | ~~The Learn menu returns nothing for parents and tutors, yet Learn is a door.~~ *(Not a problem, found in Stage 4, part 2.)* The top bar already leaves the Learn door out for those roles (`productSplit` filters by what the person may open); only the menu function returns nothing for them. | Scripted check of the tutor's and parent's top bar. | **high** |
| C4 | **Long everyday tasks.** Making a course with a week of lectures: about 6–10 steps inside the editor (estimate). Publishing a tutor course with a free preview: the same. Entering a public competition as a visitor: 3 taps to the enter page, then an account. | Section 3 of the map. | step counts are **estimates** |
| C5 | **Three starting places for "run a challenge or competition":** Labs → Teach → "Set a challenge", Compete → "Set a challenge", and `#my/challenges/organize/start`. Team and school admin see all three in the crawl. | `nav.js`, crawl. | **medium** |
| C6 | **Words differ for one thing.** "Classes / My classes"; "Notices / News"; "Overview / Home / My Space / Dashboard / My Journey"; "Marks" (the label) and `grades` (the route); "Compete" (door), `challenges` (route key), "Competitions", "Class challenges"; "Courses" (Learn) vs "My courses" (Tutors, two meanings) vs "Tutor courses". | `nav.js`, routes. | **high** |
| C7 | **Pages with no next action.** In the demo, 14 pages show nothing to tap in the page body: `#certificates` (for six kinds of person), and for students `#exams`, `#my/academy/attendance`, `#my/academy/reportcards`, `#my/school/notices`, `#my/challenges/leaderboards`. Some are fine (the audit log is read-only), but an empty list with no "what to do next" is the likeliest cause. | Crawl. | **low** (demo data may be what is empty) |
| C8 | **Dates and numbers speak English in every language.** `ui.fmtDate` and the other date formatters call `toLocaleDateString('en-GB', …)`, so an Amharic or Afaan Oromoo page shows English month names and the Western calendar. | `ui.js` line 15, `lectures.js`, `arena.js`. | **high** |
| C9 | **The student home repeats itself and still shows an old product.** The greeting "Good morning, Liya" is in the big card and again in the progress card; "Home" and "My Space" are listed at the top of the side menu and again at the bottom; the product switcher is called "My Space" while the page is called Home; two avatars sit next to each other in the top bar ("T" and "LD Liya"); the four quick tiles are Learn, Labs, **Studio** and Explore, so a Studio tile is still there after the Labs merge and Compete has no tile. A "Demo mode" bar sits above every signed-in page. | Screenshot `img/before-student-home-desktop.png` and `img/before-student-home-phone.png`. | **high** (seen), whether to remove each: **medium** |

---

## D. Inconsistency

| # | Finding | Evidence | Confidence |
|---|---|---|---|
| D1 | **Four stylesheets, one theme by accident.** `style.css` (101 KB, 1,076 lines), `space.css` (179 KB, 1,627 lines), `lectures.css` (14 KB), `askolar.css` (9 KB, generated). 104 selectors are defined in two or more files (for example `header.top`, `footer.site`, `body`, `h1`–`h3`), so the look depends on file order. 82 `!important`. | CSS scan. | **high** |
| D2 | **Colours are hard-coded in ways the four looks cannot reach.** 1,007 hex colours in the CSS (315 distinct); 664 of them outside the theme blocks (style 219, space 407, lectures 34, askolar 4); 342 more in script strings and 199 inline `style="` attributes in the non-lab scripts. These do not change with the look or the night theme. | Scan. | counts **high**; visible breakage **medium** (I checked key pages only, in `regression_skins.py`) |
| D3 | **No type, size or corner scale.** 65 distinct font sizes (e.g. 14, 13, 15, 12, 14.5 and 12.5 px each used 39–113 times), 23 distinct border radii, 29 distinct media-query conditions (breakpoints at 600, 640, 760, 900, 1023 and 1024 px). | Scan. | **high** |
| D4 | **Buttons.** `.btn` is used 72 times, but there are 15 other button-like classes (`iconbtn`, `linkbtn`, `menubtn`, `installbtn`, `ddbtn`, `langbtn`, `likebtn`, `themebtn`, `gbtn`, `sidebtn`, `shbtn`, `hbtn`, `ratebtn` and more). | Scan. | **high** |
| D5 | **Contrast.** Only the key pages are checked in all four looks (`regression_skins.py`, 31 checks). I have not checked every page. | | **n/a** |
| D6 | **A button nobody can read.** On a tutor course page, a visitor sees "Create a free account" as white text on a white button. The 3.2.1 note you pasted earlier says this was fixed; in this repository it is not. | `img/before-tutor-course-desktop.png`. | **high** |

---

## E. Speed

| # | Finding | Evidence | Confidence |
|---|---|---|---|
| E1 | **All 89 scripts (1.84 MB) and 4 stylesheets (303 KB) load before the first screen, in order, with no `defer`.** Same for every kind of person. | `index.html`. | **high** |
| E2 | **What loads that a first screen does not need (size on the first visit):** data layer 14 files 397 KB; old pages folder 18 files 359 KB; other product screens 20 files 339 KB; translations 6 files 148 KB (needed only for Amharic or Afaan Oromoo); core 17 files 144 KB; school screens 127 KB; competitions 107 KB; lectures, classroom, studio and community 96 KB; tutors and payments 83 KB. A visitor on the front page needs the core, the landing page, the menus and one language. | Script sizes from `index.html`. | sizes **high** |
| E3 | **Why it is not already lazy:** every page registers itself by running its script (`STEM.pages.push(...)`), so the router only knows a page after its file ran. Lazy loading needs a route → file table first, a small build step, and the offline cache must still hold every file. Only `core.js` and `store-pilot.js` use the lazy loader today. | Code. | **high** |
| E4 | **The offline cache grows with every file.** `sw.js` lists 143 files and hashes their bytes, so any edit changes the cache name and re-downloads the lot. The cache is named `brana-<version>`, another old-name leftover. | `tools/build.py`, `sw.js`. | **high** |

---

## What this means for Stage 3

The strongest, safest wins, in the order I would propose them: one naming scheme and one visible title on every page (C1, C6, A4, A8); fewer starting places for the same job (A5, A6, C5); one shared date, id and money helper that follows the chosen language (A9, C8); the three small admin and menu gaps (B4, C3); and then the design-system and load-time work (D1–D4, E1–E3), which is the largest and the riskiest because it touches every page and the offline cache.
