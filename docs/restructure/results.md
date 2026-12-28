# Plan C: results so far

Written for the owner of Askolar and anyone building it. It is updated as phases finish. Numbers are measured unless marked **estimated**.

## Pick up here (phase stop, 27 December 2026)

**Finished in this phase: the phone app has the school system, Explore and sign-up.** A student, a parent, a teacher and a school admin each have a school portal of their own. Class pages, the gradebook, clubs, stories, a school's page and its look, competition entries and checking a certificate are app screens. 71 of the 100 website addresses open an app screen; the other 29 are listed, with the reason, in `apps/mobile/ROADMAP.md`. Then the last pieces that were missing: blocking a person, lecture notes, my portfolio, a tutor's earnings, and recording a short lesson. All of it works with sample data. **None of it has been used on a real phone or against the live project.**

**The next phase: real phones and real data.** In this order:
1. **You:** apply the waiting migrations, oldest first. Until then the live site and a connected app cannot use what depends on them.
2. **You:** a staging Supabase project, and Apple Developer, Google Play and Firebase accounts (`docs/mobile-release.md`, step by step).
3. **Then:** the app on one iPhone and one Android phone against staging, one journey for each kind of person, and the faults that shows.
4. **Then:** Phases 6 and 7: school web addresses, staging releases, monitoring and backups.

**Also yours:** a contact address and a deletion time for the privacy page, whether digital courses may be paid for from the iPhone app, and a native speaker for the Amharic and Afaan Oromoo.

## Added on 27 December: project studios and missions

- **Four project studios for advanced students**, on the website and packed in the phone app:
  - **Electronics bench:** 13 kinds of part and wire, an oscilloscope, time you can pause, a netlist and a parts list to download.
  - **Engineering design studio:** turned shapes, repeats and mirror, mass and centre of mass, a bill of materials, a strength check, a drawing and an STL file.
  - **Synthesis studio:** a route built step by step, with the limiting reagent, the yield and the atom economy, and a lab plan to download.
  - **Investigation studio (new, biology):** design an experiment, choose levels and repeats, and get raw data, error bars, a best line and a t-test.
- **Five starting projects** for the studios, such as a smooth power supply and a bracket for 500 N.
- **Small real projects you can make and share** (added the same night, website and phone app):
  - **Electronics:** parts drawn as they look, light and temperature sensors, push button, buzzer, motor, servo, relay, logic gates, a 555 timer, and a board programmed with blocks whose program downloads as Arduino code. Six gadgets to start from.
  - **Engineering:** machines with moving parts (axles, gears, hinges, slides, a crank and piston), a gear feature, round corners, holes you can see through, undo, and an STL file for each part. Five machines to start from.
  - **Chemistry:** "Make a product" works out the amounts, cost, safety and steps for soap, a fruit scent, starch plastic and copper plating, with a lab sheet to download.
  - **Biology:** "My own experiment" takes real readings, typed or pasted, and gives the graph, averages, best line and t-test. Five experiments that need only simple things.
  - **Project page:** what it is for, how it works, how it was tested, what to improve; others can try it and make their own version, which links back. It prints or saves as PDF.
  - **Ten more starting projects,** in three languages.
- **Limits:** the board is not a full Arduino and there is no circuit-board layout; parts of a machine move but do not push one another; the strength check is a simple bending sum. A teacher should check the chemistry recipes before anyone makes them.
- **Missions in 15 older labs,** three each, so each of the 35 labs now has goals to reach. A teacher can set any of them as a class challenge. The Ohm's law lab can hide a true mystery resistor, and the reactions lab times each run.
- **An exam keeps its answers,** and a parent's Learn page and faint text are fixed.
- **For you to apply:** `20270128120000` (exam questions) and `20270129120000` (the studios). Until the second one is applied the site does not list the Investigation studio, and the other three keep their old names.
- The studios' words in Amharic and Afaan Oromoo still need a native speaker. Text inside a lab is in English.

## Added on 26 December

- **Labs on the website teach:** a predict, test, explain guide beside every lab, a data notebook with a graph, a best straight line with its gradient and units, squared, rooted and 1 ÷ x axes, a class vote, a printable worksheet, and redrawn pictures. A linked lab opens as its own screen on a phone.
- **Labs you work by hand:** 15 labs where you take hold of the thing itself, a lab that takes any function apart rule by rule (derivatives and integrals), breathing and gas exchange, and a redrawn heart (migration `20270119120000`, for you to apply).
- **Search and lost addresses:** the website's search also finds books, tutors, competitions, schools and clubs, through the same `search_all` as the app. Everyday addresses lead to the right page, and Help has a search box. School, family and Administration pages load when they are opened. No migration.
- **Courses from videos:** a tutor pastes YouTube links or chooses files and has a course; a channel and six videos on their page (migration `20270125120000`, for you to apply). An approved tutor can change these videos without a new check, as with their text; the Askolar team sees the links in the tutor checks.
- **Three new labs:** electricity, machines and geometry by hand. A calmer Labs menu and theatre view.
- **Projects in every lab:** ideas, saving and reopening a setup, a list per lab, and sharing by link or with the school (migration `20270124120000`, for you to apply; it also stops a shared project from giving a student's full name).
- **Theatre view:** any lab fills the screen with its picture always in sight and one tab at a time beside it; "Picture only" is for a projector.
- **Nerve signals and muscles:** a new lab, from a reflex to the ions, the gap and the muscle's pull (migration `20270122120000`, for you to apply).
- **One lab for the human body:** the explorer and the dissection are merged into a 3D body with ten live vital signs, and a drawn version for phones without a graphics chip (migration `20270120120000`, for you to apply). Until it is applied the live site still shows the old title, and work saved under the old lab's name is not yet counted for the merged one.
- **Reading:** a book with a PDF opens in Askolar's own reader as a story, one topic at a time (migrations `20270121120000` and `20270123120000`, for you to apply; then an admin adds the PDFs, many at once, in the **library desk**, see `SETUP.md`). Only two built-in books have a direct PDF today: English Grade 9 and the curriculum framework.
- **Parents and schools:** a school sees how many students and families have read each notice, as numbers only (migration `20270118120000`, for you to apply).
- **Amharic and Afaan Oromoo:** the 72 database refusals people are most likely to meet are translated, written once in `packages/contracts/refusals.json`. A native speaker still needs to read them.
- **The app:** lessons can be marked done, with a course's progress. Since 27 December every lab is inside the app and works offline, a course can be kept on the phone, and certificates, school pages and tutor courses have their own screens. The book reader is inside the app too: a book saved on the phone opens without internet, and the library goes on where somebody stopped. Tutors and teachers write a whole course on the phone.
- **Not tried:** none of this has been used on a real phone or against the live project. GitHub could not give the iPhone build a Mac on the last push.

## Page timing, measured again (26 December)

Same method as [the baseline](1-baseline.md): a slow 4G phone four times slower than the PC, demo mode, so no database time, the middle of three runs. "Usable" is when the screen has been drawn.

| Screen | First visit usable, before → now | First paint | Repeat visit usable | Requests |
|---|---|---|---|---|
| Front page (visitor) | 6.1 s → 4.1 s | 4.1 s → 2.4 s | 3.6 s → 1.1 s | 97 → 16 |
| Student home | 7.4 s → 4.4 s | 4.0 s → 2.4 s | 4.8 s → 1.6 s | 96 → 17 |
| Learn | 6.4 s → 3.9 s | 4.0 s → 2.4 s | 3.7 s → 1.2 s | 96 → 15 |
| Lecture Hall | 6.8 s → 4.1 s | 4.0 s → 2.4 s | 4.4 s → 1.3 s | 96 → 15 |
| Tutors | 7.0 s → 4.3 s | 4.1 s → 2.4 s | 4.5 s → 1.5 s | 96 → 17 |
| Compete | 7.5 s → 4.4 s | 4.0 s → 2.4 s | 5.3 s → 1.6 s | 96 → 15 |
| A lab (pendulum) | 10.9 s → 4.5 s | 4.1 s → 2.4 s | 7.7 s → 1.4 s | 108 → 21 |

- **Weight of a first visit:** the front page is 575 KB (646 KB before, which did not count the fonts, then fetched from Google). The measurement showed every English visitor to it also downloading the 190 KB Amharic font, for a few ornamental letters and subject names; those now use the phone's own font.
- **What held a lab back (6.6 s earlier the same day):** not the download but the phone's processor. Opening one lab built an empty frame for each of its subject's twenty or more outside labs, laid out the whole subject page to show one lab, and started all eight Askolar labs. A linked lab now starts alone. Skipping the layout of off-screen labs on the subject page itself (`content-visibility`) was tried too and gained nothing, so it is not used.
- **Not measured:** a real phone, and the time the database adds.

## Where each phase stands (2026-12-25)

| Phase | State |
|---|---|
| 0. Measure and design | Done: `1-baseline.md` to `4-decisions.md` |
| 1. Move the files | Done and live |
| 2. Build step and website speed | Done and live; page timing not yet re-measured (below) |
| 3. Contracts and one data layer | Done, except type checking of the JavaScript and error codes (below) |
| 4. Database for scale | Two parts done: faster access rules, one-call reads, kept competition boards, live updates, list limits, load-test tools (migrations wait for you); and the website asks for each thing once per screen. Whole-screen database functions and summary tables are not built |
| 5. API and queue | Built and tested here, **not deployed**: the Edge Functions `api` and `worker` (`backend/supabase/functions/`), the queue, limits and repeat protection (migration `20270111120000`), the under-18 tutor rule. Not moved: the AI tutor, `/api/config`. The apps still call Netlify |
| 6 and 7 | Started: preview cards for shared competition and certificate links, a runbook (`docs/runbook.md`), and a rule that skips deploys which change nothing. Not done: school web addresses, staging, monitoring, backups |
| 8. The phone app on the new base | Built with sample data: every bottom-bar place is the app's own screen except the Askolar team's, and so is the school system. With no network the app shows what it last read; hand-ins and registers are sent later. Alerts and the store builds are written and wait for your keys. Not tried on a real phone |
| 9 to 11 | Not started |

## The phone app (Phase 8)

| Who | The app's own screens | Still the website, inside the app |
|---|---|---|
| Visitor | Home, Tutors, Compete, Labs, Explore, schools, sign-in and sign-up | Help and about pages |
| Student | Home, Learn (today, classes, courses with their lessons, photo hand-ins, exams, test marks, all 34 labs, books), Tutors with sessions and fees, Compete (team, certificates, quizzes, lab and project entries), the school portal, clubs | Course quizzes, the portfolio as others see it |
| Parent | Home, Family (children, marks, report cards, linking), Tutors (approving a child's request, sessions and paying their fees), School, payment history, course fees | Paying online (the website's course page) |
| Teacher | Home, Classes with their pages and attendance, gradebook, Marking (with confirming school teams and judging entries), School | Building courses, lectures and exams |
| Tutor | Home, Requests, Schedule (tutoring sessions, their fees, and lectures), Messages, earnings, a course from videos, recording a short lesson | Writing lectures, the studio, live teaching |
| School admin | Home, People, Notices, Reports, school year, sections, calendar, families, classes, the school's page and its look | Printing report cards, the first setup |
| Askolar team | Home | Everything else |

**With no network.** The app keeps the last answer to each read, per signed-in person, and throws it away on sign-out, including a sign-out with no network and a login the server ends by itself (that last one is not yet tried against a real Supabase project). Sign-in, writes, exam and quiz papers and answer keys are never kept. A hand-in or a register written with no network is kept and sent later; photos still need a connection.

**How it is checked.** 499 app tests (six of them open the newest screens on a 360 px phone in Amharic and Afaan Oromoo, where nothing overflows), plus 16 checks that run the app's live data code against a real database: a local Postgres with every migration and the demo schools, served by PostgREST (the API server Supabase uses), with the row rules on. That found one real fault: the app's database client sorts newest or Z-to-A first unless told otherwise, so tutor chats showed upside down and the school's people list ran Z to A. Fixed, with a test that stops it coming back. Real Supabase sign-in, file storage and live updates still need a staging project.

## Shared rules (Phase 3)

| | Before | After |
|---|---|---|
| Rules with a test that fails when the website and the app differ | 2 (in-app links, notification groups) | 5: also the attendance rate, the competition phase and the phone menu for each kind of person |
| Screens that ask the database themselves | none, but nothing stopped one | none, and a test now fails if one does (both apps) |
| Attendance rate worked out | 4 separate sums on the website, another in the app | one function on each side, same examples |
| Competition phase on the website | 2 copies | 1 |
| Disagreements found | | 2, both fixed: the app showed a higher attendance rate than the school (89% against 80% on the sample register); a school admin with an independent teacher's account got the teacher menu on the website |

The attendance rule chosen is the website's: an excused day is a day not attended. If excused days should be left out instead, it is one rule in `packages/contracts/rules.json` and one function on each side.

Not done: `// @ts-check` on the data layer (the calls are already checked against the database by `tests/contracts/check_calls.mjs`), and error codes: a refusal written by the database still reaches the screen in English in all three languages.

**To roll back:** revert the Phase 3 commit. Nothing in the database changed.

## Website (Phase 2)

| | Before (baseline) | After |
|---|---|---|
| Script files before the first screen | 89 files, 570 KB compressed | a few joined files, 297 KB compressed (limit and target 300) |
| Stylesheets | 64 KB compressed | 46 KB |
| Repeat visit | about 96 requests checked again | hashed files are kept by the browser for a year |
| Fonts | from Google | served by the site; Amharic and Afaan Oromoo words fetched only when chosen |

## Requests per screen on the website (Phase 4)

Database requests when a signed-in person opens the screen, counted with the website connected to a local copy of the database (every migration, the demo schools). Screens show the same text as before.

| Screen | Before | After |
|---|---|---|
| Student home | 75 (45 of them repeats) | 30 |
| Student Learn | 61 | 24 |
| Teacher home | 22 | 16 |
| Parent home | 19 | 11 |
| Student home, coming back to it | 25 | 22 |

Two causes: the first screen was drawn twice after sign-in, and each part of a screen asked for the same classes, work and progress. Reads are now shared for ten seconds and forgotten as soon as anything is written or changes. Subjects, labs and the school are also asked at the same time instead of one after another.

Fixed on the way, both older faults: a sign-in made while a slow start was still loading was lost (a "Welcome" and then the login page again), and a saved login that took more than 9 seconds to arrive was ignored.

**With one more migration** (`20270109120000_askolar_school_work`, yours to apply): the student's school work comes in one call, so the home takes 18 requests and Learn 12, and the number no longer grows with the number of classes and courses (before, each further course cost seven). At 500,000 students that call takes about 60 ms of database time. Until it is applied the website asks the old way.

**To roll back:** revert the commits. The new database function changes no data and can stay or be dropped.

## Database at the target size (Phase 4)

A local copy with 1,000 schools and 500,000 students (`tools/loadtest/`). Database time only, median of three; the network from Ethiopia is extra and not measured.

| What a screen asks | Old rules | New (both migrations) |
|---|---|---|
| A student's courses | over 20,000 ms (timed out) | 14 ms |
| A student's "next up" | 18,472 ms | 56 ms |
| A student's classes | 6,602 ms | 10 ms |
| Exams, and their question counts | 2,358 and 16,036 ms | 5 and 8 ms |
| A teacher's courses | timed out | 25 ms |
| People a teacher sees (first 1,000) | timed out | 136 ms |
| The "to mark" badge | timed out | 22 ms |
| A national cup board, 100,000 entries | 1,167 ms on every view | 18 ms (worked out once a minute, about 1 s) |
| Search | 240 ms | 15 ms |

Who sees what did not change: 272,194 reads and write attempts for 26 people give the same result before and after (`tools/check_rls_equivalence.py`).

## Many students at once (Phase 4)

`bash tools/loadtest/busy.sh`: 20 connections for 60 seconds on the 500,000-student copy, each transaction one screen as one student. Measured on the 8-core development PC with the load generator on the same machine, so the times say how the screens compare, not what Supabase will give.

| Screen | Share of the mix | Average under load |
|---|---|---|
| The notification bell | 50% | 5 ms |
| Student home | 20% | 656 ms |
| Student Learn | 15% | 364 ms |
| Competition list | 10% | 749 ms (in this data all 100,000 entries are in one cup, which makes the database read the whole table for each competition; with entries spread over competitions it uses the index) |
| A national cup board | 5% | 43 ms |

About 75 screens a second, none failed. Not tried: more connections, longer runs, or a real Supabase size.

## Live traffic (Phase 4)

| | Before | After |
|---|---|---|
| Live subscriptions per signed-in person | changes on 27 tables, all the time | none, except while a class page or a tutor chat is open (that one thing) |
| The notification bell | asks every 60 s | every 2 minutes, up to 10 while nothing is new |

At 20,000 people online with their pages in front of them, the bell alone goes from about 330 requests a second to between 33 and 170 (**estimated** from the intervals).

## Cost per student

**Estimated**, from `3-design.md` section 9.3 (not measured; prices read from vendors' pages and to be re-checked): about US$1,660 to 1,870 a month at 500,000 active students, about **0.33 to 0.37 US cents per student a month**, leaving out video, AI, SMS, email and payment fees. About 70 to 80% of it is Supabase's charge per monthly active person.

## Not done yet, and why

- **Real delay from Ethiopian phones:** only you can collect it. Send people `https://askolar.netlify.app/speedtest.html`.
- **A load test on a staging server:** the run with many students at once was on the development PC only.
- **Whole-screen database functions** for the student home, a lecture page, a tutor profile and a parent's family view: the student's school work now has one; the home still makes 18 requests. Each of the others needs a migration.
- **Summary tables** for attendance totals and school dashboards: the staff dashboards still read a school's rows.
- **Partitioning and clean-up jobs:** no data is removed until retention periods are agreed (decision D16).
- **Paging** for the tutor directory and the platform team's lists (listed with reasons in `tests/contracts/unbounded_lists.json`).

## Since then (25 to 26 December)

- A softer look on the website and in the app: pale blue instead of dark navy, counts ruled like a mark book, a Labs menu in three columns.
- A written hand-in or a register made without a network is kept on the phone and sent later.
- "Download my data", and early warnings for teachers and school admins (two migrations, `20270117120000` and `20270117130000`).
- Telegram notices, switched off, with the connect button in account settings (migration `20270117150000`).
- Backup, restore, staging, health check and release checklist in `docs/ops/`. Not yet tried against a real Supabase project.

Also yours to do: apply those three migrations and `20270117140000`; read `docs/ops/backup-and-restore.md` and take a first backup; to turn Telegram on, create a bot and set it up as `backend/supabase/functions/telegram/` describes. New Amharic and Afaan Oromoo sentences need a native reader.

## What you need to do

0. **The live website is paused by Netlify.** Found on 25 December at about 07:41: every address, static files included, answers 503 `usage_exceeded`, and it still did at 09:03. Open Netlify → Usage & billing, then upgrade or wait for the next cycle. Netlify's pricing page lists 15 credits per production deploy and 300 a month on the Free plan, and `main` was pushed 24 times between midnight and then, so those deploys are a likely cause. The later fixes, the website sign-out fix among them, were pushed to GitHub at about 08:50 (`e595ea9`) and are not live yet. Once the account is sorted, if the site comes back with an old version, use Netlify → Deploys → Trigger deploy.
1. Apply the migrations to the `askolar` project (see `CHANGELOG.md`; `backend/supabase/ALL_IN_ONE.sql` holds all of them and can be run again safely). The newest are `20270129120000` (the project studios), `20270128120000` (exam questions), `20270127120000` (blocking a person), `20270125120000` (a tutor's YouTube channel and videos), `20270124120000` (projects in every lab, with a privacy fix), `20270123120000` (the library desk), `20270122120000` (the nerve lab), `20270121120000` (the book reader) and `20270120120000` (the human body lab). `20270112120000` and `20270113120000` are tutoring sessions and their fees. `20270106120000_askolar_tutor_parent_ok` also sends minors' unanswered tutor requests back to their parents.
   Decide how a parent link is proven: today a family code made by the child is enough, so a child with a second "parent" account could approve themselves.
2. To switch to the new API server (not needed for anything to keep working): follow `backend/supabase/functions/api/README.md`. Then tell me, and I will point the website and app at it.
3. Run `tools/pilot/accounts.mjs` if the demo school people are wanted on the live site.
4. Open `/speedtest.html` on your phone and ask others in Ethiopia to do the same.
5. For push notifications later: Firebase and Apple developer accounts.
6. Ask whoever reviews the Amharic and Afaan Oromoo to look at the newest phrases (sessions and fees), and at one word: a competition's "Enter" button reads the same as "Sign in" in both languages.
7. Decide whether "Log out" on the website should sign out this device only. Today it signs you out everywhere, the phone included.
8. Before a store submission: give the privacy page a contact address, say how long deleting an account takes, have its text checked by someone who knows the law, and decide whether you also need a terms page.
