# Stage 3: the plan (for your approval; no code has been changed)

Built on [1-map.md](1-map.md) and [2-findings.md](2-findings.md). Finding numbers (A1, C6 …) point to the second file. Nothing below is done yet.

**What I need from you:** say which items to keep, drop or change (section 6 lists the decisions I cannot make for you). After your answer I do Stage 4 in the seven parts of your brief and stop after each with screenshots and test results.

**Ground rules kept throughout:** no database rule, privacy rule, child-safety rule or payment rule is weakened; nothing is run against the live Supabase projects; **none of the items below needs a database migration** (the one that touches a setting, S10, uses switches that already exist); every old `#…` route keeps working through a redirect (section 2); `python3 tools/build.py` after any file added, moved or removed; English, Amharic and Afaan Oromoo labels are changed together; all SQL and browser tests pass at the end of every part.

---

## 1. Simplifications, ranked by benefit for the effort

Effort: S small, M medium, L large. Risk is for the tests and for people's habits.

| # | Change | Who sees a difference | Merged or removed | Old route → new | Effort / risk | Tests probably affected |
|---|---|---|---|---|---|---|
| S1 | **One page title and one set of words.** Every page gets a visible `<h1>` from one page-header component; one glossary decides the label for each thing (C1, C6). | Everyone. Screen-reader users get a title on every page | The hidden old home `<h1>`. Labels collapse as in the glossary below | none | S / low | `regression_polish`, `regression_merge`, `regression_products`, `test_ui` (anything reading a label or a heading) |
| S2 | **Clean the student home and the other homes** (C9): one greeting, one avatar, "Home" listed once in the side menu, the product switcher no longer called "My Space", the Studio tile replaced by Compete, the demo bar slimmer | Students first, then the other homes | Duplicate greeting, duplicate Home/My Space links, stale Studio tile | none | S / low | `regression_family`, `regression_products`, `test_phase1` |
| S3 | **One home per kind of person, built from the same blocks** (A5): `#dashboard` for student, school teacher and independent teacher; `#my/family`, `#my/school`, `#my/tutors`, `#my/admin` stay as the role homes. "My Space" and "My Journey" become one "My journey" page; the per-product "Overview" menu items go (the product tab already opens its overview) | Everyone signed in | `#my/home/space`, `#my/home/journey`, the "Overview" items | `#my/home/space` → the person's home; `#my/home/journey` stays and becomes the one journey page | M / medium | `regression_family`, `regression_products`, `test_phase1`, `test_ui`, `regression_school_admin`, `regression_tutors`, `regression_tutor_courses` |
| S4 | **One Studio place.** `#my/studio` → `#my/labs/studios`; the aliases `#studio` and `#projects` already go to Labs and stay (A6) | Anyone with an old link | `#my/studio` page | `#my/studio` → `#my/labs/studios` | S / low | `regression_merge` |
| S5 | **One word for clubs and groups: "Clubs and groups"**, under Community in More. One page with tabs (A3) | Students, teachers, school admins | The separate `#my/school/clubs` and `#my/community/clubs` screens become tabs of one page | `#club` → `#community`; `#my/school/clubs`, `#my/community/clubs` → `#my/community/clubs` | M / medium | `regression_community`, `regression_schools`, `regression_school_admin` |
| S6 | **One "Notices"** (A4): the same route and label for everyone; staff get a "Write a notice" button on it | Students and school staff | `#my/school/news` | `#my/school/news` → `#my/school/notices` | M / medium | `regression_school_admin`, `regression_portal`, `regression_schools` |
| S7 | **One place to start a challenge or competition** (A2, C5): Compete → "Run one" (teachers and school admins; the Askolar team's competition setup stays under `#my/admin`). Remove "Set a challenge" from Labs → Teach and the third entry | Teachers, school admins, team | The duplicate menu entries | `#my/challenges/organize/start` stays as the page; the removed menu entries have no route of their own | S / low | `regression_arena`, `regression_competitions` |
| S8 | **One menu table, each page once per product, shorter lists** (A8, C2): the dropdown shows at most 6 items per product, then "More in <product>"; Certificates sit under "My journey", not in both Learn and Compete; Schools staff entries listed once | Everyone | Repeated entries; the dropdown total for a student goes from 34 to about 20 | none | M / medium | `regression_products`, `regression_merge`, `test_ui` (counts, labels) |
| S9 | **Hide a door whose menu would be empty** (C3): Learn for parents and tutors | Parents, tutors | The empty Learn menu | none | S / low | `regression_family`, `regression_tutors` |
| S10 | **Put the four missing sign-up switches on the Askolar team's page** (B4): educator, school, tutor and parent sign-up beside the student one | Askolar team only | none (adds screens) | none | S / low (no migration: the settings and the Netlify function already exist) | `regression_accounts`, `regression_core` (the Askolar team page) |
| S11 | **One date, time, number, money and id helper, in the chosen language** (A9, C8): `STEM.fmt` and `STEM.id`, using the browser's Amharic and Afaan Oromoo month names where it has them (Gregorian calendar), English where it does not; the Ethiopian calendar is not included unless you ask | Everyone reading dates. Today Amharic and Afaan Oromoo pages show English months | About 7 local date formatters, 5 id makers, 3 money formatters | none | M / medium | tests that match date text (`en-GB` style) |
| S12 | **Tutor courses and courses: one data model (already true), two pages, one shared component** (A1). I do **not** propose merging the routes: the public tutor page is a shop window for visitors, the course page is a classroom for members | Nobody, except less duplicate code | Duplicate page parts | none | M / low | `regression_tutor_courses` |
| S13 | **Old-name leftovers that people can see** (B5): "Brana STEM" in a few labels, the cad export text and the cache name `brana-<version>`. Internal keys (`branaBrand`, `BRS-`, the `brana-stem` project name, applied migrations) stay, because renaming them would lose saved data or break applied history | A few labels | those strings | none | S / low | tests that read those strings |
| S14 | **Delete what nothing uses**, after a second check: `deleteClass`, `listReportCards` (B1); about 47 unused CSS classes during the CSS merge (B2); translation entries that nothing shows (B3, after checking each, because some are built from pieces) | Nobody | as listed | none | S / low | none expected |
| S15 | **Speed in two steps** (E1–E3). Step 1: add `defer` to all 89 scripts (keeps their order; the page draws before they run). Step 2: load product code only when its page opens, from a route → file table made by `tools/build.py`; the offline cache still holds every file | Everyone on a slow phone | nothing removed; the first load gets lighter | none | L / **high**: every page registers itself by running its script, so the route table must be complete, and the offline worker must still cache all files | the whole browser suite, `regression_offline` |
| S16 | **The design system and the redesign** (section 3), the largest item | Everyone | four stylesheets become four layers; hard-coded colours become tokens | none | L / high for visual tests | all browser tests, screenshots |

**Glossary for S1 (the first words I would settle; EN / AM / OM follow your approval):** Home (not Dashboard, My Space or Overview); My journey (the one place for progress, marks and certificates); Classes (rosters) and Courses (content); Notices (not News); Competitions (open to everyone) and Class challenges (set by a teacher); Clubs and groups; Marks (not Grades).

---

## 2. Old routes and where they go

| Old route | New | Reason |
|---|---|---|
| `#my/home/space` | the person's home | S3 |
| `#my/studio` | `#my/labs/studios` | S4 |
| `#club`, `#my/school/clubs`, `#my/community/clubs` | `#community` (Clubs tab) | S5 |
| `#my/school/news` | `#my/school/notices` | S6 |
| `#studio`, `#projects`, `#academy`, `#challenges`, `#explore`, `#guide`, `#coding`, `#poster/…` | unchanged (QR posters and shared links) | kept on purpose (B6) |
| `#my/<product>` overview pages | stay as routes (the product tab opens them) | S3 |

Every redirect gets a test that opens the old route and checks where it lands.

---

## 3. Redesign direction: one design system for every product and every look

### 3.1 Tokens
- **Colour** (the names that already exist in `assets/css/askolar.css`, kept): `--bg --ink --mut --card --line --brand --soft`, plus new `--on-brand`, `--pc` (the product colour of the current page) and `--danger`. The four looks stay **token sets** made by `tools/build_skins.py`; they only supply values. No colour is written as `#hex` in CSS or script strings outside labs and illustrations (today: 664 in CSS, 342 in script strings, 199 inline styles).
- **Type scale:** 13, 15, 18, 24, 32 px (today 65 sizes). Headings keep the serif; Amharic keeps its own font.
- **Spacing scale:** 4, 8, 12, 16, 24, 32.
- **Radius:** 10, 14, 99 (today 23).
- **Shadow:** two levels (card, raised).
- **Breakpoints:** 760 px and 1024 px, plus `prefers-reduced-motion` (today 29 conditions).
- **Touch target:** 44 px minimum everywhere.

### 3.2 Stylesheet structure
Four layers in this order, declared with `@layer tokens, base, components, pages;` so order no longer depends on which file loads last: `tokens.css`, `base.css`, `components.css`, `pages.css`. The generated looks file stays last. Targets: no selector defined in two layers, `!important` only inside the reduced-motion and print rules, one button class with variants (today 16 button-like classes).

### 3.3 Component set (each built once, documented in one page `docs/design.md`)
page header (title, one line, one main action) · product bar · side menu · phone bottom bar (Home, Learn, Labs, Compete, More) · card · list row · table · tabs · form field · buttons (primary, secondary, ghost, danger; one size) · badge · empty state (a sentence and one action, which answers C7) · toast · dialog · stepper.

### 3.4 Three mock-ups, before and after
The "after" screens are static HTML in `docs/review/mockups/` using the proposed components and today's Askolar tokens. Icons are placeholder emoji. These are **mock-ups, not built features**.

| Screen | Before (real demo screen) | After (mock-up) |
|---|---|---|
| Student home | ![](img/before-student-home-desktop.png) | ![](img/after-student-home-desktop.png) |
| Student home, phone | ![](img/before-student-home-phone.png) | ![](img/after-student-home-phone.png) |
| A lecture | ![](img/before-lecture-desktop.png) | ![](img/after-lecture-desktop.png) |
| A tutor's course page | ![](img/before-tutor-course-desktop.png) | ![](img/after-tutor-course-desktop.png) |

What the mock-ups change: one greeting; one product bar instead of a product switcher plus a side-menu header; the side menu only lists the current product; a page header with one title and one action; one "next up" card; tiles that name the five products; a bottom bar on phones; the unreadable white "Create a free account" button becomes a gold one with dark text. Phone versions of the lecture and tutor course are in `img/` as well.

---

## 4. Targets, measured the same way at the end

| Measure | Now | Target |
|---|---|---|
| Taps from the person's home to the page for each key task (map, section 3) | 1–2 for most; 3 for entering a public competition; about 6–10 steps inside course creation (estimate) | no task over 3 taps to its page; course creation and tutor course publishing ≤ 6 steps inside the editor (estimate, I will count the steps I can click) |
| Dropdown items summed over the five products | visitor 14 · student 34 · parent 21 · school teacher 33 · school admin 35 · tutor 20 · team 28 | visitor ≤ 14 · student ≤ 22 · parent ≤ 16 · teacher ≤ 24 · school admin ≤ 24 · tutor ≤ 16 · team ≤ 22 |
| Pages with a visible `<h1>` (11 student routes checked) | 2 of 11 | 11 of 11, and every page in the new automated check |
| JavaScript before the first screen | 89 scripts, 1.84 MB, blocking | all deferred; after S15 step 2 about 30 scripts and 0.7 MB or less (needs the route table) |
| CSS before the first screen | 4 files, 303 KB | 4 layers plus looks, 220 KB or less |
| CSS: hard-coded hex colours outside tokens | 664 in CSS, 342 in scripts, 199 inline styles | 50 or fewer (labs and illustrations only) |
| CSS: font sizes / radii / breakpoints / button classes | 65 / 23 / 6 / 16 | 5 / 3 / 2 / 1 base class with variants |
| Duplicated helpers | dates 8, ids 5, money 3 | 1 each |
| Automated accessibility check (new `regression_a11y.py`: visible `<h1>`, labels on fields, targets ≥ 44 px, contrast in all four looks, light and dark, on the main screens of each kind of person) | not measured; 9 of 11 checked pages fail the `<h1>` rule | 0 failures |
| Tests | all SQL and all browser tests pass | the same, plus the new redirect, `h1` and look tests, with counts |

I will say in `4-results.md` which targets were missed and why.

---

## 5. How Stage 4 would run (your seven parts)

| Part | Contents |
|---|---|
| 1. Foundations | tokens and four layers (S16 base), shared `STEM.fmt` / `STEM.id` (S11), page-header component and the visible `<h1>` (S1), one button class; remove the unused CSS and the two unused functions (S14) |
| 2. Navigation and homes | S2, S3, S8, S9, the phone bottom bar, the redirects of section 2 |
| 3. Merges and removals | S4, S5, S6, S7, S10, S12, S13, one feature group at a time, each with its redirects, i18n (EN, AM, OM), tests and a changelog line |
| 4. Screen-by-screen redesign | landing and the five front doors; Learn, lecture hall and course editor; Tutors and Tutor Studio; Compete and the Arena; Schools portal and school admin; account, notifications, settings; the Askolar team pages. Before and after screenshots for each, desktop and 380 px, light and dark |
| 5. The phone app | same names, order and look as the website for the screens they share (Home, Books, Account), and the new glossary in all three languages |
| 6. Speed | S15 step 1 (`defer`) first, then step 2 only if you approve the route table; offline app re-checked |
| 7. Finish | `docs/review/4-results.md`, a 3.3 changelog entry listing every moved or removed page and its redirect, all tests with counts, screenshots of the main screens for every kind of person |

---

## 6. Decisions I need from you

1. **Course pages (S12):** keep two pages (public tutor course, member course) with one shared component, as proposed, or merge them?
2. **Menu length (S8):** a maximum of 6 items per product dropdown with "More in …" — or keep up to 8?
3. **Certificates (S8):** move to "My journey", or keep a copy in Compete?
4. **Explore:** keep under More, or fold into Labs?
5. **Calendar (S11):** Gregorian dates with Amharic and Afaan Oromoo month names (proposed), or also the Ethiopian calendar?
6. **Speed step 2 (S15):** do the route table and lazy loading (largest gain, highest risk), or stop after `defer`?
7. **Publishing these notes:** Netlify serves every folder not listed in `netlify.toml`, so `docs/` would be public. Shall I hide `/docs/*` the way `/mobile/*` is hidden, and commit these files?
8. **Anything above to drop or change?** Items marked "medium" or "high" risk are the ones I would drop first if you want less change.

## 7. What I will not do

Apply anything to a live Supabase project; edit an applied migration; change a rule in the database; rename the internal saved-data keys; claim a translation is right before a native reader has looked at it (the Amharic and Afaan Oromoo wording for new labels will be marked for review).
