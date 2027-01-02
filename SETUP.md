# Going live: setup guide

Supademy runs in **demo mode** only on your own computer (localhost). On the live site it always uses the database. You need free accounts on **GitHub**, **Netlify** and **Supabase**.

You never need to edit `apps/web/assets/js/config.js`. All settings go into Netlify.

> **Moving from the Brana STEM repository?** Keep the **same Supabase project**, so every existing account, class and result stays. Use the **same `LOGIN_DOMAIN`** value as before (`dangila-stem.netlify.app`): usernames are turned into `username@LOGIN_DOMAIN`, so a different value would stop existing students logging in. Then follow steps 1 to 5. The database update (step 2) only adds things.

---

## 1. Put the code on GitHub

1. Create the new repository (for example `branaspace`).
2. Upload **everything** in the project folder (including the hidden `.github` folder), or push it with git. Use `main` as the branch.
3. Create a second branch called `staging`. Changes are tried there first (step 4).

## 2. The database (Supabase)

**Two projects.** Use your existing project for **production**, and create a second, empty one for **staging** (the free plan allows two active projects). Staging is for trying changes with test accounts only: never copy real students' data into it.

In **each** project:

1. **Authentication → Sign In / Providers**: under **Email**, turn **off** "Confirm email". Leave "Allow new users to sign up" **off**, unless you want *Sign in with Google* (see below).
2. **Project Settings → API Keys → Legacy API keys** (and **Data API** for the URL): keep this page open for step 3.
3. Bring the database up to date, in one of two ways:

**A. Automatically with GitHub Actions (recommended).** In GitHub open **Settings → Environments** and create two environments, `staging` and `production`. In `production`, tick **Required reviewers** and add yourself (so production changes wait for a click). In each environment add the secret `SUPABASE_DB_URL`: in Supabase press **Connect** at the top, choose **Session pooler**, and copy the URI (put in the database password). Then:
- Every push to `main` that changes `backend/supabase/migrations` updates **staging** by itself.
- To update **production**: **Actions → Database migrations → Run workflow → production**, then approve it.

The first run on a database that was set up by pasting `ALL_IN_ONE.sql` re-runs the first migration. That is safe: it was written to run again and keeps all data.

**B. By hand.** **SQL Editor → New query**, paste **all** of `backend/supabase/ALL_IN_ONE.sql` and click **Run**. The last result must say **tables_found = 102**. Safe to run again; run it again after every update that changes the database. It also turns on live updates: it adds the tables pages listen to into Supabase Realtime (on by default in every Supabase project; nothing to switch on).

You do **not** need to create users in Supabase. The site does that.

## 3. Netlify

Create a new Netlify site from the GitHub repository: **Add new project → Import an existing project → GitHub → askolar** (your copy of the repository). The build command is `node tools/build-web.mjs` and the publish directory is `apps/web/dist` (both are already in `netlify.toml`).

**Environment variables** (**Project configuration → Environment variables**). Add these five. For each one choose **Different value for each deploy context**: put the **production** Supabase values in *Production*, and the **staging** values in *Deploy Previews* and *Branch deploys*. That way previews and the staging branch can never touch real students' data.

| Key | Value | Secret? |
|---|---|---|
| `SUPABASE_URL` | Project URL, e.g. `https://abcd1234.supabase.co` (nothing after `.co`) | no |
| `SUPABASE_ANON_KEY` | the **anon public** key (starts with `eyJ`) | no |
| `SUPABASE_SERVICE_ROLE_KEY` | the **service_role** key (starts with `eyJ`) | **yes** |
| `LOGIN_DOMAIN` | `dangila-stem.netlify.app` (keep the old value: see the note at the top) | no |
| `SETUP_CODE` | a secret word you choose, e.g. `Tana-Lake-2026` | **yes** |

Then:
- **Build & deploy → Branches and deploy contexts**: production branch `main`; under **Branch deploys** add `staging`. The staging site is then at `https://staging--YOUR-SITE.netlify.app`.
- **Domain management**: remove `branastudio.com` from the old site first, then add it here (and `www.branastudio.com`). Netlify renews the HTTPS certificate by itself.
- **Access & security → Visitor access**: make sure the production site is open to everyone, so students can use it.
- **Deploys → Trigger deploy → Deploy site**, and wait for **Published**.

## 4. Check everything and create your admin account

1. Open **https://branastudio.com/#setup** (and the staging address with `/#setup`). Before any admin exists, this page is open so you can create the first admin. After that, only a logged-in admin can open it: the link is at the bottom of every page, for admins only.
2. Every line should show a green ✓. Each red ✗ says exactly what to fix.
3. Only on a new database: use **Create or repair the admin account** with your `SETUP_CODE`, a username and a new password.
4. Log in. On staging, create a few test accounts (Admin → Users) and try the change there before it reaches `main`.

**Every change after that:** work on `staging` (or a pull request, which gets its own preview with the staging database). GitHub runs the checks (**Actions → Checks**). When they pass and the staging site looks right, merge into `main`: Netlify publishes the site, and the database update waits for your approval as described in step 2A.

## 5. Add people and try the features

1. **Admin → Users → Add teachers**. Teachers use **Students → Add students** to create student logins and print the slips.
2. **Courses**: open "Electricity basics", or build your own with **+ New course**.
3. **Exam builder**: create and publish an exam.
4. **AI tutor and AI Studio**: these need Netlify's AI Gateway, which switches on after a production deploy on a **credit-based plan** (Free, Personal or Pro; check under **Billing**). Set daily limits and allowed models in **Admin → AI tutor**.
5. **Coding**: open the Coding lab and press **Run**. Python downloads (about 10 MB) the first time.

---

## Everyday tasks

| Task | Where |
|---|---|
| Create a class and get its join code | Classes → + New class |
| Post an announcement, add classwork with a due date | Class → Stream / Classwork |
| See a class gradebook | Class → Grades (Download CSV) |
| Let students sign up themselves (on/off) | Admin → Users (tick box at the top) |
| Switch language English ↔ Amharic | **አማርኛ / English** button at the top |
| Day or night mode | ☾ / ☀ button at the top |
| Create a course with lessons, videos, labs, exams and assignments | Courses → + New course |
| Mark assignments, see course progress | Course page → Progress report / an assignment |
| Add a lab without code (PhET, GeoGebra, hands-on guide, Python exercise) | Admin → Labs → Add a lab |
| Add a subject | Admin → Subjects |
| Post a notice | Admin → Notices (teachers: Notices) |
| Create, publish or copy an exam; write questions with AI | Exam builder |
| Class progress, CSV download | Students |
| Reset a forgotten password | Students → the student → Reset password |
| Make someone a teacher or admin | Admin → Users → Role |
| AI limits, models, AI on or off per subject | Admin → AI tutor, Admin → Subjects |
| Locked out of the admin account | Ask another admin to reset your password (Admin → Users), or in Supabase open Authentication → Users, find your login, and send a password reset or set a new password. The /#setup page only opens for a logged-in admin. |
| Check a certificate | Footer → Check a certificate |

## Improving the Amharic

All Amharic text is in `apps/web/assets/js/i18n.js`, in the list called `AM`, as `'English on screen': 'Amharic'`. Edit any line on GitHub to improve a translation, or add new lines. Text people type (notices, course and lab titles) shows as it was written. To show something in both languages, write it in both.

## About page, team and footer

**Admin → About & team**: write the club's mission, where and when you meet, an email and a phone number, and add your leaders, teacher advisors and members with their photos. Photos are made small automatically, so pages stay fast. Everything appears on the **About** page and in the footer.

## Project studios and student CVs

Five studios let students make real work and save it as a **project**: the Circuit designer (Physics → Electricity), Mini CAD (Physics → Mechanics, exports STL for 3D printing), the Hydrocarbon and reaction builder (Chemistry), the Virtual dissection (Biology) and the Calculus solver with gradient descent (Mathematics).

Each student has **My profile**: photo, headline, about, skills and links. They choose which projects to show. Their CV is private until they tick “Make my CV public”; then anyone with the link (`/#u-username`) can see it, and it prints as a one-page CV. Teachers can always see their students' profiles and projects.

## Teachers signing up

Teachers can create their own account at **Log in → Teacher sign-up** (`/#signup-teacher`).

- **With the school teacher code** they become teachers at once. The code is in **Admin → Users** (only you, the admin, can see it). Give it only to real teachers, and press **New code** if it leaks.
- **Without the code** their account waits for you. You will see "teachers waiting for your approval" on your overview page and at the top of **Admin → Users**: press **Approve** or **Reject**.
- To stop teacher sign-up completely, untick "Teachers may sign up" in **Admin → Users**.

## The app (phones and computers)

Supademy installs as an app on Android, iPhone, Windows, Mac and Chromebook, straight from the website: no store needed. Students can follow the steps at **Get the app** (`/#app`, in the footer). See [APP.md](APP.md) for Google Play / Microsoft Store packaging.

## Students signing up

Students open the login page and choose **Create an account with your class code**. They type the class code, their name, grade, a username and a password, and they are added to that class straight away. Teachers can still create accounts in bulk (Students → Add students). To stop self sign-up, untick the box in Admin → Users.

## Sign in with Google (Gmail)

Everyone (students, teachers, parents, tutors and school admins) can sign up and log in with their Google account. Supademy's code is ready; you only switch it on (about 10 minutes):

1. Go to **console.cloud.google.com** → make a project (e.g. "Supademy") → **APIs & Services → OAuth consent screen**: choose *External*, app name "Supademy", your email, then **Publish app**.
2. **APIs & Services → Credentials → Create credentials → OAuth client ID** → *Web application*. Under **Authorised redirect URIs** add: `https://ujxnvyfkckujucqqvmiv.supabase.co/auth/v1/callback` (your Supabase URL + `/auth/v1/callback`). Copy the **Client ID** and **Client secret**.
3. In Supabase: **Authentication → Sign In / Providers → Google**: turn it on, paste the Client ID and secret, Save. On the same page turn **on** "Allow new users to sign up".
4. **Authentication → URL Configuration**: Site URL = your site's address, now `https://supademy.com`, and add `https://supademy.com/**`, `https://*.supademy.com/**` (school addresses) and `https://supademy.netlify.app/**` under Redirect URLs (keep the old `https://dangila-stem.netlify.app/**` too if people still use it). If this still names the old address, Google sends people back to the old site. The **Setup check** page (`#setup`) shows the exact addresses for the site you are on.
5. Done: the login page (and "Create an account") show **Continue with Google** as soon as Google is on. After Google, a new person lands on **Welcome**: they choose *student* (with a class code, or on their own), *teacher at a school* (with the school's teacher code, or asking to join), *independent teacher*, *parent*, *tutor* or *a school*. The database applies the same rules as the sign-up form (and your switches in Admin → Users). Then they pick the products they want.

## Site & Branding

**Admin → Site & Branding**: change the name (English and Amharic), tagline, brand colour, logo and the certificate issuer line. The header, footer, About page, page titles and certificates change for everyone at once. "Back to Brana STEM" undoes it. (The name under the app icon on phones stays "Brana STEM".)

## Lab reports, challenges and badges

- Under every lab there is a **📝 Lab report** drawer: hypothesis, method, snapshots of the simulation, the data table, conclusion. Print it as a PDF, save it to the profile, or hand it in. Drafts stay in the browser, even offline.
- **Class → Challenges** (teachers): make a challenge from a lab. *Number answers* (e.g. "volume of revolution of y = x² from 0 to 1" = 0.628) and *lab missions* are graded automatically; *lab reports* you mark yourself. Passing gives the badge you chose; badges show on the student's CV. The table at the bottom is the class progress: print it as a grade sheet or download CSV.

## Blog

Everyone with an account can write posts (**Blog → Write a post**) with a cover picture and tags; anyone can read published posts, and logged-in users can like and comment. Teachers and the admin can hide or delete any post or comment.

## Books that open in the reader

**Books and exams** has a reader that turns a PDF into a story, one topic at a time. A book needs its PDF:

1. Apply the migrations `20270121120000_askolar_book_reader.sql` and `20270123120000_askolar_library_desk.sql`.
2. Log in as a Supademy admin and open **Books and exams > Library desk**. The table shows which textbooks are ready.
3. For many books at once, paste the links, one on each line, with the name of the book before the link when the address does not say it (`Physics grade 9 https://…`), and press **Find the books**. Or choose the PDF files. For one book, press its place in the table.
4. Look at each row: the book the desk chose, and the result of its check. Change the book if it is wrong. Rows with a red message are not saved.
5. Tick the box only if the publishers allow Supademy to show the books, then press **Save**.
6. Press **Test every link** from time to time: a publisher can move or remove a file.

**A link is better than an upload.** Use the address of the PDF itself (`https://…`), not of a page about it. For Google Drive or Dropbox, share the file so that anyone with the link can open it, then use the share link. A linked book can be up to 300 MB. An uploaded one can be up to 50 MB, and it uses the storage of your Supabase plan; if the plan's own limit for one file is lower, that limit counts.

Either way the book passes through the site's own function (`/api/book`, which needs `SUPABASE_URL` and `SUPABASE_ANON_KEY`, already set for the site), so reading uses some of the Netlify plan's bandwidth and function calls; each part is kept by the network for a day, so a class reading the same book shares one copy. Testing a link (`/api/book-check`) also needs `SUPABASE_SERVICE_ROLE_KEY`, to know that an admin is asking. Links can be tested only on the live site, not in demo mode. The AI help in the reader uses the same AI setup and daily limit as the AI tutor.

## Simulation library and bulk import

- **Simulations → Simulation library**: 37 free simulations from PhET and Falstad. The admin can add any of them to a subject with one click. They need the internet; our own labs work offline.
- **Admin → Users → Import students (CSV)**: a whole class at once. Columns `full_name, username, password, grade, class_code` (only the name is needed). Print the login slips at the end.
- Shared computers with bad internet: lab time that cannot be saved waits in the browser and is sent later. Students can also use **My profile → Progress file** to carry it on a USB stick.

## Supademy products, notifications and reports

- **Admin → Products**: switch each product **on**, to **preview** (only its page shows, marked "Coming soon") or **off** (hidden). Supademy Studio is always on. Supademy Tutors starts in preview until it is built (Phase 3).
- **The bell** (top right, for logged-in people) shows marked assignments, new class posts, approved teacher accounts and answers to reports. The database creates these; nobody can send one by hand.
- **Report**: blog posts, blog comments, class comments and shared profiles have a small **Report** link. Reports go to **Admin → Reports**, which teachers see too. Look at the item, act if needed (for example delete it), then press **Resolved** or **No action needed**; the person who reported is thanked.
- **Admin → Audit log**: who changed roles, age groups, settings, schools and reports, and who removed someone else's post. Entries can never be changed or deleted.
- **Age groups** (Admin → Users → Age): students count as children until a teacher or admin sets **Adult**. Visitors and other schools see a child's first name and initial only (for example "Abebe K.") on the blog and shared profiles.
- **Schools and clubs**: Dangila General Secondary School is school 1 (`#academy/dangila-gss`) and the Brana STEM Club is community 1 (`#community/brana-stem-club`, the old About page). Admins can edit the school page from that page.

## Fees, payments and the live classroom (v3.1)

Nothing here is needed to use the site; each part is off or uses a safe default until you set it.

| Variable (Netlify) | What it is | When |
|---|---|---|
| `CHAPA_SECRET_KEY` | your Chapa secret key | to offer **online checkout** |
| `CHAPA_WEBHOOK_SECRET` | the secret you give Chapa for webhooks | to offer online checkout |
| `SITE_URL` | the site's address, e.g. `https://askolar.example` | optional (default: the address of the request) |
| `JITSI_DOMAIN` | your own Jitsi server, e.g. `video.example.org` | optional (default `meet.jit.si`, a public server, whose calls open in their own window) |
| `JAAS_APP_ID`, `JAAS_KEY_ID`, `JAAS_PRIVATE_KEY` | Jitsi's paid service; comes before `JITSI_DOMAIN` when all three are set | optional |
| `JITSI_APP_ID`, `JITSI_APP_SECRET` | the token login of your own Jitsi server (HS256) | optional; makes the class need a signed token |

- **Paying the tutor directly** needs nothing: the tutor sets a fee and says how to pay them; the family pays outside Supademy; the tutor confirms.
- **Online checkout:** set the two Chapa variables, give Chapa `https://YOUR-SITE/api/pay` as the webhook address, then switch it on in **Admin → Payments**. Money paid online goes to **your own Chapa account**; paying it on to tutors is up to you and is not tracked in the app. Refund an online payment in the Chapa dashboard first, then mark it as given back in Supademy. This has not been tried against Chapa's live service: test with a small payment first.
- **Live classroom:** works with the public server `meet.jit.si` with no setup (anyone holding the address can enter, so it is given out only while a class is live). That server does not allow its calls inside another site, so the call opens in its own window. With Jitsi's paid service or your own server the call stands inside the page. For your own server, run Jitsi with token authentication, set the three `JITSI_*` variables, and change the address in the `Permissions-Policy` header in `netlify.toml`.
- Database: run `20261224120000_askolar_payments.sql` and `20261225120000_askolar_classroom.sql` (they are in `ALL_IN_ONE.sql` too).

## Updating the database safely (staging first, then production)

Every database change is a new file in `backend/supabase/migrations/`. Each one is written to run again, never deletes data, and keeps row-level security on. Nothing reaches production until you approve it.

**The order, every time**
1. Merge the change. GitHub's **Checks** run the SQL tests and the browser tests (**Actions → Checks**). Do not go on if they are red.
2. **Staging:** **Actions → Database migrations → Run workflow → staging** (it also runs by itself on every push to `main` that changes migrations). Or paste `backend/supabase/ALL_IN_ONE.sql` in the staging project's SQL Editor.
3. Try it on the staging site: open a public page while signed out (a tutor page, a competition page, certificate checking), then sign in as a student, a teacher and an admin. Check the thing that changed.
4. **Production:** **Actions → Database migrations → Run workflow → production**, then approve it. If a migration says it briefly blocks writes (adding indexes does), run it when few people are online.

**If you pasted SQL by hand, the migration history is out of date.** The GitHub workflow uses the Supabase CLI, which keeps a list of the migrations it has run. A migration you pasted yourself is not on that list, so the CLI would try to run it again. That is harmless here (every file is safe to run again), but you can tell the CLI the truth instead. On your computer, with the Supabase CLI installed and the **staging** session pooler address from **Connect** (never the production one by mistake):

```
supabase migration list --db-url "<session pooler address>"
supabase migration repair --status applied 20261229120000 --db-url "<session pooler address>"
```

Use the number at the start of the file name of each migration you pasted by hand. `supabase migration list` shows which ones the CLI thinks are missing. Repair changes only the CLI's list, not your data. Do the same for production only after the same steps worked on staging.

**Leaked-password protection (Supabase's own switch, please turn it on).** **Authentication → Sign In / Providers → Email** (the password settings): turn on **Prevent use of leaked passwords**, and keep the minimum length at 8 or more. Supabase then refuses passwords that appear in public breach lists. It applies to new passwords. It is a setting in each project, so do it in staging and in production. It can need a paid Supabase plan; if the switch is greyed out, the plan does not include it.

**Backups.** **Supabase → Database → Backups.** Paid plans keep daily backups (going back to any minute is an extra add-on); the free plan has no downloadable backups. On every plan, make your own copy with `python tools/ops/backup.py` before every production update ([backup and restore](docs/ops/backup-and-restore.md)). Before a production migration, make sure a backup or an export from the same day exists. Check once that you know how to restore: restoring replaces the whole database, so practise on staging, not on production.

**Recordings.** Class recordings made in the Tutor Studio are deleted after 30 days. Turn on **Database → Extensions → pg_cron** once, then run `backend/supabase/migrations/20261228120000_askolar_studio.sql` again (or run `select public.purge_expired_files();` by hand now and then) so the clean-up is scheduled.

**Error reporting (optional, off by default).** To see crashes, add the Netlify variable `ERROR_REPORTING` with the value `on` and redeploy. Reports (kind of error, a short message with personal details cut out, file and line) go only to **Netlify → Logs → Functions** (search `[askolar-error]`). They hold no names, student work, messages or IP addresses. Remove the variable to turn it off.

## If something goes wrong

**"The server did not answer", "error 401", or students cannot open the site:** Netlify's *Visitor access* is locking the site to your Netlify team. Open Netlify → your project → **Project configuration → Access & security → Visitor access**, and set **Team login protection** to **Non-production deploys only** (or turn it off). Then reload the site. The live site must be open to everyone, because students log in with the club's own accounts.

- **A button does nothing after an update**: the browser is still using old files. Press **Ctrl + Shift + R** (or clear the browser cache) once.

Log in as an admin and open **/#setup** first: it checks every connection.
- **Website mode: DEMO**: `SUPABASE_URL` or `SUPABASE_ANON_KEY` is missing in Netlify, or you didn't redeploy after adding them.
- **"Wrong username or password"**: before the first admin exists, create the admin on /#setup. After that, another admin (or Supabase → Authentication → Users) resets the password.
- **"The setup code is wrong"**: type exactly the `SETUP_CODE` value from Netlify (it is case-sensitive).
- **"The AI service is not active yet"**: do one production deploy and check the plan has AI features.
- **Python never finishes loading**: the network may block cdn.jsdelivr.net. Try another network once.
- **Backups**: see "Updating the database safely" above. Also download CSVs from the Students page now and then.

## Keeping it safe

- Students see only their own progress, results and submissions. Teachers see everyone's.
- Exam answers never reach students' browsers. Students cannot give themselves grades.
- The service_role key and SETUP_CODE live only in Netlify (marked secret). The /#setup page never shows keys, names or emails, and the server only answers it for a logged-in admin (or before the first admin exists).
- If a secret key leaks, create a new one in Supabase, update Netlify and redeploy.
