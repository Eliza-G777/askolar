# Stage 0 · 4. Decisions

Written 2026-12-25. The brief said to stop here and wait for your answers. You then asked me to keep working through the night without stopping, and to take the best decision where I would have paused. So **every decision below has a default that I am working with now**, chosen to be cheap to undo and to need nothing from you that you have not already given. Change any of them in the morning and I will follow.

**What the defaults never do,** whatever the decision: run anything on the live Supabase projects; apply a migration or load data there; weaken a row rule; put a secret in an app; or deploy something that needs an account I do not have. Anything that needs one of those is written, tested on a local copy, and left for you, with the exact steps.

Evidence tags are the ones in `1-baseline.md` and `3-design.md`.

## 1. What each phase needs from you

| Phase | Needs these decisions | The default I use | Waiting on you for |
|---|---|---|---|
| 1. Move the files | D13 (Capacitor), the folder layout (section 4) | `apps/capacitor/`; the layout below with one extra deviation | nothing |
| 2. Build and speed | D2, D6, D7, D12 | esbuild; self-host fonts; small service-worker shell; host the speed test | nothing |
| 3. Contracts and types | none new | | nothing |
| 4. Database for scale | D3, D5, D9, D10, D16 | local Postgres only; Frankfurt; counters and rooms; whole-screen functions; **no retention job shipped** | **you apply the migrations**; a staging project (D3) for the load test |
| 5. Api and queue | D1, D14, D18 | Edge Functions in Frankfurt; Chapa stays; `pg_cron` if enabled | **you deploy and set the secrets**; the `pg_cron`/`pg_net` check |
| 6. School sites, public pages, edge | D4, D8, D11 | stay on Netlify; Netlify Edge Function for cards; sign in once per site | a domain name and its DNS |
| 7. Observability and release | D3, D17 | Telegram bot (design only) | a staging project, a bot token |
| 8. Mobile on the new base | none new | | Firebase and Apple accounts for push; the app icon |
| 9 to 11 | D15, D16 | deferred | your word and a local lawyer |

## 2. The decisions

Each one: the question, the options with what each costs, and the default in force.

### D1. Where `api/` and the worker run (Phase 5) — 3.6
- **A. Keep Netlify Functions:** no work, but about 100 ms per database call from Ohio (no region is set), a second set of secrets, and nothing starts them from inside the database.
- **B. Supabase Edge Functions pinned to Frankfurt:** about 1 to 2 ms to the database, one set of secrets, the database can start jobs; a small port (the handlers already use `Request`/`Response`); the AI SDKs need checking.
- **C. A small always-on Node server:** no cold starts and no limits, but you would patch and watch a machine.
- **Default: B**, moved one function at a time (`report`, `config`, `classroom`, `setup`, `signup`+`users`, `pay`, `tutor`). Until you deploy, the Netlify functions keep serving.

### D2. The web build tool (Phase 2) — 4.2
- **esbuild:** one binary; joins today's 89 scripts in order with no code change; I measured it.
- **Vite:** needs ES modules first, so a mass edit of 89 files before it helps.
- **Default: esbuild.** Vite is revisited only if the site moves wholesale to ES modules.

### D3. A staging Supabase project (before Phase 4) — 8.1
- **A new project in Frankfurt:** a small paid project is likely better than a free one that pauses after a week [secondary]. Cost: about the Pro base price plus compute, **[not priced]**; or the free plan at US$0 with the pause.
- **None yet:** all tests run on a local Postgres; the load test (2.8) runs on a generated local copy, which is slower and not the same server.
- **Default: none yet.** And the `migrate` job, which fails on every migration push because it has no staging address, is made to **skip itself** until the secret exists (a CI-file change, section 7).
- **Waiting on you** when you want the real load test and the staging deploys.

### D4. DNS, CDN and the domain name (Phase 2 question, Phase 6 wildcard) — 5.1, 7.1
- **Stay on Netlify's CDN:** nothing to do; hashed files remove about 95% of the request cost.
- **Cloudflare in front, or static files on Cloudflare:** an Addis Ababa location and a free wildcard record [secondary]; one more part to run.
- **Default: stay on Netlify,** measure after Phase 2 (the phone test gives the delay), decide then. **No wildcard school-site work starts without a domain name from you.**

### D5. Where the database lives — 1 (baseline, section 6)
- **Frankfurt (today).** Supabase has no region in Africa or the Middle East [secondary]; the nearest are in Europe and Mumbai.
- **Move:** a new project and a data move, only if the phone test shows a clearly better region.
- **Default: stay.** The decision is made on the real Ethiopian numbers, not before.

### D6. Fonts (Phase 2) — 4.3 step 5
- **Self-host** the 10 files, a year of caching, `font-display: swap`, only Inter Latin preloaded: removes two hosts and a blocking stylesheet (+61 KB Latin, +259 KB Amharic today).
- **Also use the phone's own Ethiopic font first:** saves the 198 KB file for most Amharic users, but the look differs a little between phones; decided by looking at real phones.
- **Default: self-host now;** the system-font-first option is left as a measured experiment, off.

### D7. The service worker (Phase 2) — 4.3 step 6
- **A small shell (300 KB at most), hashed names, a "Refresh" prompt:** the first visit stops downloading 1.7 MB in the background.
- **Keep precaching everything:** the offline pages work at once, at the price of the 1.7 MB.
- **Default: small shell.** Anything the person opens is cached on first use; books are saved on request.

### D8. Public pages (Phase 6) — 6.3
- **Real addresses plus a preview card made by an edge function for robots** (it fails open to the normal page).
- **Static pre-built pages:** more machinery for the same result.
- **Default: real addresses and an edge function** (a Netlify Edge Function, since that needs no new account).

### D9. What replaces the 27 live subscriptions (Phase 4) — 2.6
- **Poll a one-row counter every 120 s, and open a room channel only while a chat, live class or live board is on screen.**
- **Broadcast from the database for every notification:** instant, but one extra row written for each of 75 to 300 million notifications a year.
- **Default: counters and rooms.** A new notification shows within two minutes.

### D10. Whole-screen reads as database functions (Phase 4) — 2.7
- **Database functions (`security invoker`)** with the contract in `openapi.yaml`: one call, the row rules apply.
- **Api endpoints:** a second hop and a second place to get access rules wrong.
- **Default: database functions.**

### D11. Sign-in across school sites (Phase 6) — 7.3
- **Once per site** (default), a shared cookie on the domain, or school addresses as a front door only. See the table in 7.3.
- **Default: once per site;** the front-door option is the fallback if the pilot dislikes it.

### D12. Host the phone speed test (now) — baseline, section 9
- **Copy `latency-test.html` to the site as `speedtest.html`:** a one-file change, no effect on the offline helper's list; then `https://<site>/speedtest.html` can be sent to 30 to 50 people in Ethiopia.
- **Default: do it,** as its own small commit after the Phase 1 move. The page collects nothing; it shows what the visitor's phone measured and lets them copy it.

### D13. Where the Capacitor trial lives (Phase 1)
- **`apps/capacitor/` in the repository (default):** it keeps its three CI jobs and is one folder away.
- **A branch:** out of every build and search, but invisible and easy to forget.
- **Default: folder.** Never shipped, never deleted.

### D14. The payment provider (Phase 5)
- **Chapa is what is built** (`pay.mjs`: checkout, return page, a signed webhook, a verify call). **telebirr** comes later, and only after I check its current documentation.
- **Default: Chapa stays,** moved to Edge Functions last, with a parallel run, and a test that the SQL function `record_payment_result` is repeat-safe.

### D15. Video (when video becomes a feature) — 5.3
- Cloudflare Stream (about US$30,000 a month at the target), Bunny delivery (about US$1,250 to 2,500), or teachers' own links (free to us).
- **Default: no hosted video.** A `media` table keeps the provider swappable.

### D16. Retention and the data-protection check (Phase 4 and Phase 10) — 2.3, 11
- The periods in 2.3 (notifications 90 days read and 1 year unread, audit 1 year, visits 90 days, and so on) are proposals; keeping children's records is also a legal question.
- **Default: I write no deletion or archiving job.** Partitioning and the counters go ahead; **no data is removed until you and a local lawyer agree the periods.**

### D17. Where alerts go (Phase 7) — 9.2
- **A Telegram bot to a private team chat (default),** an in-app notice to the team, a GitHub issue, or email later.
- **Default: Telegram, design only,** because it needs a bot token (a secret) from you.

### D18. Scheduled jobs (Phase 5) — 3.5
- **`pg_cron` calling the worker through `pg_net`** if both are on in your project **[not measured]**; otherwise a scheduled GitHub Actions workflow every 5 minutes.
- **Default: migrations that do not assume the extensions** (they check first), so they apply either way.

## 3. What I decided on my own, beyond the list

| # | What | Why |
|---|---|---|
| X1 | **Phase 1 leaves `netlify/functions/`, `netlify/lib/` and the root `package.json` where they are.** The inventory (rule R04) moved them to `api/`. | Whether Netlify still finds the three AI packages after `package.json` moves cannot be proved without a deploy preview, which I cannot run. They move in Phase 5 when they are rewritten anyway. Publishing only `apps/web` already stops the source being downloadable. |
| X2 | **The speed-test page is hosted** (D12). | You asked for real numbers from Ethiopia, and a page that cannot be opened cannot be measured. |
| X3 | **The pushes go to `main`** as before, after the tests pass, but Phase 1 and 2 are compared with the live site afterwards (a list of `address → sha256` before and after). | You asked me not to stop; this is the check I would have asked for in a deploy preview. |
| X4 | **The demo scripts and `ALL_IN_ONE.sql` stay inside `backend/supabase/`** (`backend/supabase/demo/`, `backend/supabase/ALL_IN_ONE.sql`), not in `backend/demo/` and `backend/ALL_IN_ONE.sql` as the inventory said. | The SQL runner works from `backend/`, so every path in it and in the 27 SQL tests (`supabase/migrations/…`, `supabase/demo/…`, `tests/sql/…`) stays exactly as it was: no SQL file or test changed in the move, and nothing was left to break. |
| X5 | **`tests/tools/` and `tools_build_sw.py` stay where they are** (the inventory moved the first to `api/tests/` and renamed the second). | `tests/tools/` tests the Netlify functions that X1 leaves in place; `tools_build_sw.py` is the entry point old instructions still name. Both move with the api in Phase 5. |

## 4. The folder layout: the deviations from the brief

1. **`backend/supabase/`, not `backend/migrations/`** (the Supabase command line wants a folder called `supabase/`; the migrations workflow runs the command from `backend/`). X4 keeps the demo scripts and `ALL_IN_ONE.sql` in that folder too.
2. **`netlify.toml` stays at the root;** `publish` becomes `apps/web`.
3. **The Capacitor trial goes to `apps/capacitor/`** (D13).
4. **New: `netlify/`, the root `package.json`, `tests/tools/` and `tools_build_sw.py` stay for now** (X1, X5).

## 5. Things only you can provide

| What | Needed by |
|---|---|
| Apply the migrations that are waiting, and every new one I write (I never apply them) | now, then each phase |
| A staging Supabase project | Phase 4 (the real load test) |
| Netlify and domain access, and the school domain name | Phase 6 |
| A decision on `api/` hosting that you confirm (D1) and the secrets set in Supabase | Phase 5 |
| A Telegram bot token | Phase 7 |
| Firebase and Apple developer accounts | Phase 8 (push, store release) |
| The app icon | Phase 8 |
| Real phone tests from Ethiopia (the page is in D12) | Phase 2 onwards |
| A native speaker's review of the Amharic and Afaan Oromoo text | any time |
| A local lawyer's view on children's data and retention | Phase 10 |

## 6. Checks only you can do in a dashboard

Each takes a minute and answers a question I could not measure.

1. **Supabase → Authentication → Rate Limits.** The defaults are 30 sign-ups or sign-ins and 150 token refreshes per 5 minutes **per IP address** [secondary]. Raise them **before the first pilot class**, because a school shares one address.
2. **Supabase → Project Settings → JWT Keys.** Asymmetric (good: local checks) or the legacy shared secret (still works)?
3. **Supabase → Database → Extensions.** Are `pg_cron`, `pg_net`, `pg_partman` and `pg_stat_statements` on? This decides D18 and the partitioning plan.
4. **Supabase → Realtime → Settings.** The plan's limits on concurrent connections and messages per second.
5. **Supabase → Settings → Billing.** The plan, the compute size and whether point-in-time recovery is on.
6. **Netlify → Site configuration → Functions.** Which **region** the functions run in (very likely Ohio: `netlify.toml` sets none).
7. **Netlify → Site configuration → Build & deploy.** Are deploy previews on for pull requests? Branch deploys?
8. **Netlify → Environment variables.** Set `ERROR_REPORTING` to `on` if you want the existing browser error reports to show in the function log until Phase 7 stores them.
9. **The seven migrations waiting for you** (`20261229120000` to `20270103120000`), and every new one: apply them in order, and say so.

## 7. Quick wins that do not depend on the restructure

Each is a small change that is worth taking whatever you decide. **Done** means I take it as its own commit after Phase 1 (unless it is yours).

| # | Quick win | Who | Done? |
|---|---|---|---|
| Q1 | Host the speed-test page (D12) | me | yes, after Phase 1 |
| Q2 | Stop writing the language on every page load (`notify.js` 89 to 91): write only when it changes | me | yes |
| Q3 | Stop the teacher's 90-second whole-table badge (`pwa.js`): count instead of reading every submission | me | yes |
| Q4 | A migration with the missing indexes: `lab_reports(user_id)`, `challenges(class_id)`, `ai_usage(day)`, `assignments(course_id)`, `submissions(user_id, created_at desc)`, `exam_questions(exam_id)`, `assessment_scores(user_id)`, `report_cards(user_id, published)`, `communities(status)`, `school_requests(user_id)`, `tutor_reviews(author_id)`, and a partial index on unread notifications | me writes, **you apply** | yes |
| Q5 | Make the "Database migrations" `migrate` job skip itself when there is no staging secret | me | yes |
| Q6 | Pin the three AI packages in `package.json` to the versions that work now (they are `latest`) | me | in Phase 5 |
| Q7 | Self-host the fonts and bake the public settings into the page | me | in Phase 2 |
| Q8 | Set the Netlify functions' region to Frankfurt | you (dashboard) or me (`netlify.toml`) | you decide |
| Q9 | Raise the Auth rate limits (section 6, item 1) | **you** | before the pilot |
| Q10 | `/netlify/*` still downloadable | closed by Phase 1 | yes |
