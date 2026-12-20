# Demo schools: how to review, load and remove them

Two invented schools, **Tana Demo Secondary School** and **Entoto Demo Academy**, with four complete courses, a club
each, a class each, three school-only competitions, and thirteen demo people (including two parents). Every school, account and person says "Demo", in its name and in a label on the site.
Their numbers are left out of the platform statistics, and their notices stay off the public notice board.

Everything comes from `tools/pilot/pilot.json`. After changing it, run `python3 tools/build_pilot.py`.

## What is only in the browser

The demo mode also has a demo tutor (`demo.tutor`) and a demo Askolar-team account (`demo.platform`), both password `demo1234`. They are
**not** in `load_demo_schools.sql` or `accounts.mjs`: a live tutor needs real checks, and a live Askolar-team account is
a real admin. In the Administration hub, a "Demo sample data" panel shows the counts and a Reload button; reloading never
adds a second copy. The demo quizzes are invented, and their answer keys ship in `assets/js/space/pilot-data.js` and in the SQL file.

## Review without touching any database

Open the site with no Supabase settings (demo mode) and go to **Schools**. Each demo school's page has
"Open it as" buttons for its people. Everything stays in your browser; "Reset demo data" starts again.

## Put them on the live site

Try every step on the staging project first. Steps marked **CHANGES THE DATABASE** change whichever project you run them on.

| # | Step | Changes production? |
|---|---|---|
| 1 | Back up the database (Supabase → Database → Backups). | No |
| 2 | Run the migrations: GitHub → Actions → the migrations workflow, with production chosen. | **CHANGES THE DATABASE**: adds columns, tables, functions and rules. Existing rows stay. |
| 3 | Deploy the site (Netlify) from the same commit. | Changes the live site, not the data. |
| 4 | Look first: `node tools/pilot/accounts.mjs` | No, it only reads. |
| 5 | Make the accounts: `node tools/pilot/accounts.mjs --apply --project <ref>` | **CHANGES THE DATABASE**: adds up to 13 logins. Passwords are shown once: keep them. |
| 6 | Rehearse: open `load_demo_schools.sql`, change the last word `commit` to `rollback`, run it in the SQL Editor. | No, everything is undone. |
| 7 | Load: run `load_demo_schools.sql` unchanged. | **CHANGES THE DATABASE**: adds or refreshes only the two demo schools. |

Steps 4 and 5 need `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` and `LOGIN_DOMAIN` in your terminal, as in Netlify. Never
put the service role key in a file of this project.

Without step 5 the schools and courses still load, but with no teacher, student or club post. Make the accounts later and run step 7
again to add them.

**Running it again is safe.** Every row has a fixed id. A second run restores the demo's words and moves its dates to this
week. It stops, changing nothing, if one of its addresses belongs to a school that is not the demo.

## Review on the live site

1. Not logged in: open **Schools**, then each demo school. You should see public events, the notice and the club's public posts; no names of students and no courses.
2. As `demo.liya` (section 11A): PHYS 111, with its weeks, lectures, problem sets and syllabus. A lecture later this week must say when it opens and show no slides.
3. As `demo.yared` (section 9A): MATH 101 and not PHYS 111.
4. As `demo.bekele` (teacher): the courses, the lecture plan and the science club.
5. As a real student of a real school: none of the demo courses in your list.

## Remove them

Run `remove_demo_schools.sql` in the SQL Editor. **CHANGES THE DATABASE**: deletes the demo schools, everything in them
and the demo accounts. Real schools are not touched, and it stops if a real person has been put in a demo school.

## The demo tutor and the sample cup (Askolar 3.2)

`load_demo_tutor_and_cup.sql` adds the sample "Askolar Schools Cup 2026" (quiz, lab challenge, project final) and a finished 2025 maths cup, made by the first admin account, and, if an account with the username `demo.tutor` exists, a listed tutor profile with one published course and a free preview lesson. It invents no entries or scores and adds no video. Run it **on staging first**, in the SQL editor, after the migrations up to `20261228120000_askolar_studio.sql`. It **CHANGES THE DATABASE** you run it on. It is safe to run again (fixed ids). `remove_demo_tutor_and_cup.sql` removes only what it made. To make the tutor account, sign up on staging as a tutor with the username `demo.tutor`; the demo schools' people come from `tools/pilot/accounts.mjs` as above.
