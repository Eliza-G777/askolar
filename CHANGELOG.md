# Changelog

## Askolar (November 2026)

**No database changes.** Every page, address and feature still works.

- **New name: Askolar** (Amharic አስኮላር). Products: Askolar Studio, Tutors, Academy, Challenges and Community. Settings that still say "BranaSpace", including the one the Phase 1 migration saved, show Askolar on their own, so no migration is needed.
- **Global wording.** The website no longer presents Askolar as made at one school. The footer is Askolar's own; the Brana STEM Club keeps its club page. Dangila General Secondary School stays school 1 in the data.
- **New logo**: a white "A" with a gold crossbar and spark on a blue gradient. New app icons (`assets/icons`), and the manifest and theme colour are updated.
- **Projects are now part of Studio.** Studio's menu has Labs, Projects, and Achievements and tools. Old `#projects` and `#my/projects/...` links open the matching Studio pages.
- **Simpler product colours**: Studio blue, Tutors green, Academy violet, Challenges rose, Community cyan.
- **Afaan Oromoo** (`assets/js/space/i18n-om.js`, first version: please have a native speaker check it). A language menu (English, አማርኛ, Afaan Oromoo) replaces the two-way button.
- **Day and night**: sun and moon icons, plus Light, Dark and Auto in the phone menu and settings.
- **Phones**: a tab bar with Home, Studio, Search, Academy and Menu, and a search sheet (also Ctrl K, or "/"). The menu was redesigned with product tiles, subjects, and language and theme switches. Messages no longer cover the tab bar.
- **Progress by subject**: a ring per subject with completed and in-progress counts, and a "Next lab" or "Continue" link.
- **Tests**: browser tests now block outside websites, so they give the same result on GitHub and offline. This fixes the `regression_core.py` failure, which came from a made-up GeoGebra address answering 410 on GitHub. Tests cover the five products, Oromo, search, the tab bar and the menu.

## UI foundation: the BranaSpace interface (November 2026)

A new look for every page and one app shell for the six products. **No database changes.** Every existing page, address and feature still works.

**Design system** (`assets/css/space.css`)
- Inter for text and Noto Sans Ethiopic for Amharic; deep navy and blue on white and soft grey; thin borders, soft shadows and one quiet accent colour per product.
- Shared building blocks (`STEM.ds` in `assets/js/space/shell.js`): page headers, stat cards, panels, lists, chips, progress bars, empty states and a 24px icon set (`STEM.ico`). Light and dark themes; motion turns off when the device asks for reduced motion.

**App shell** (`assets/js/space/shell.js`)
- Logged-in pages open inside the shell: a product switcher, search across pages, labs and subjects (press `/`), the bell and account in the top bar, a sidebar with the product's sections for your role, and breadcrumbs.
- Switch product without logging in again. The last product you used opens first (`#my`).
- The sidebar only shows what your role uses. Each page and the database still check permissions themselves.
- On phones the sidebar slides in from the ☰ button.
- Every old address (`#physics`, `#classes`, `#exam-…`, `#admin` and so on) opens inside the right product, with the right section marked.

**Dashboards** (`assets/js/space/dash-learn.js`, `assets/js/space/dash-more.js`; addresses `#my/<product>/<section>`)
- My BranaSpace: notifications and account settings.
- Brana Studio: overview, explore labs (search and filters), subjects, my labs, project studios. Lab reports, achievements, coding lab, library and AI Studio are linked.
- Brana Projects: overview, all projects, drafts, published, create (choose a studio) and templates (ideas for each studio).
- Brana Academy for students: overview, assignments, grades, feedback and calendar. For teachers: overview, question bank, marking and reports. For admins: school, teachers and settings.
- Brana Challenges for students: overview with points, open challenges and the class leaderboard; available, in progress, submissions, results, leaderboards and badges. For teachers: set a challenge (opens the class on its Challenges tab) and review submissions.
- Brana Community: a feed of stories and notices, clubs, my posts, notifications, and for staff the reports to review and notices.
- Brana Tutors: an honest preview of what opens in Phase 3. Example screens are labelled.
- Administration: the existing Admin page, one section at a time from the sidebar.

**Website**
- New home page: a hero with an app preview, a stats band from the real lab counts, the six products, a learner's journey, audiences, Studio subjects, certificates and notices.
- Six different product pages (`assets/js/space/landing.js`). Brana Studio runs a real lab in its hero. Tutors shows the safety rules and an example booking screen. Academy lists the real schools. Community shows real stories, clubs and notices. Challenges shows how challenges and leaderboards work.

**Tests**
- New `tests/e2e/test_ui.py`: the shell, switcher, search, menus for each role, every dashboard section for a student, a teacher and an admin, the six product pages, dark mode and the phone layout.

## Phase 1: BranaSpace foundation (November 2026)

**Brand and navigation**
- The platform is now **BranaSpace** ("One Space. Many Ways to Learn."). The club keeps its name, the Brana STEM Club.
- New top menu: Home, Studio, Tutors, Projects, Academy, Challenges, Community. Role-based "My space" menus, a new phone menu and footer.
- New home page and six product pages; a page for Dangila General Secondary School (`#academy/dangila-gss`) and for the Brana STEM Club (`#community/brana-stem-club`, the old About page). Old links keep working.
- Admin → Products switches each product on, to preview, or off. Brana Tutors starts in preview.
- Amharic for the new pages.

**Shared foundation** (database migration `20261128120100_branaspace_foundation.sql`)
- Schools and memberships (several roles per person), guardians, communities, notifications, user reports and moderation, an append-only audit log, product switches.
- Dangila General Secondary School is school 1; every existing class, course, exam, notice and challenge belongs to it. Existing accounts keep their roles.
- Children's privacy: visitors and other schools see a student's first name and initial on the blog and shared profiles. Admin → Users → Age sets age groups.
- The notification bell: marked assignments, new class posts, approved teacher accounts, answers to reports.
- Report links on blog posts, blog comments, class comments and shared profiles; Admin → Reports for teachers and admins; Admin → Audit log.
- The account server function and the setup page write to the audit log.

**Speed**
- Simulations load the first time they are opened: the first download is about 36% smaller (from 60 scripts and 890 KB to 36 scripts and 568 KB on the home page). The offline app still saves every lab.

**Engineering**
- Database changes are Supabase CLI migrations (`supabase/migrations`); `ALL_IN_ONE.sql` is generated from them.
- Security tests for the database (`tests/sql`, about 80 checks, including refused attempts), run on an empty Postgres with the migrations applied twice.
- Browser tests in the repository (`tests/e2e`), including the earlier phases' tests.
- GitHub Actions: checks on every push; database migrations to staging on every push to `main`, and to production after approval.
- Netlify: previews and the staging branch use the staging database.

**Before Phase 1 (production fixes, already in the Brana STEM repository)**
- "Unsupported provider" error: the Google button stays hidden until Google sign-in is switched on in Supabase.
- AI providers that are not switched on are hidden; a chosen model is never swapped silently.
- Smooth day/night switch with no flash; install button in the footer; `#setup` admin-only on the server; demo mode only on local addresses; security headers; repository-only files are not served.
