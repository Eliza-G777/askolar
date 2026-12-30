# Runbook: something is wrong with Supademy

Short steps for a bad night. Do them in order; stop when the problem is gone.

**Start here:** `python tools/ops/health.py` says which part is down ([what its answers mean](ops/health.md)).
Planned work: [release and rollback](ops/release.md) · [backup and restore](ops/backup-and-restore.md) ·
[staging](ops/staging.md) · [costs](ops/costs.md).

## Where things run

| Part | Where | How a change gets there |
|---|---|---|
| Website | Netlify (supademy.netlify.app). Publishes `apps/web/dist`, built by `node tools/build-web.mjs` | A push to `main` |
| Server functions | Netlify, `netlify/functions` | The same push |
| Database, sign-in, files | Supabase | Only you: migrations are applied by hand |
| Phone app | `apps/mobile` (not in the stores yet) | A new build |

## First five minutes

1. **What broke, and since when?** Note one page, one kind of person, and the time.
2. **GitHub → Actions.** `Checks` (database and browser), `Phone app against a database`, `Mobile app`. A red run on the last commit points to that commit.
3. **Netlify → Deploys.** When was the last publish? Does the time match?
4. **Netlify → Logs → Functions** for anything under `/api/`. Lines starting `[askolar-error]` are error reports (only while `ERROR_REPORTING=on`; they carry no names).
5. **Supabase → Logs** for refused or slow database requests.

## Put the website back

1. Netlify → Deploys → open the last deploy that worked → **Publish deploy**. It takes seconds and builds nothing.
2. Turn off auto publishing (Netlify calls it locking the deploy), or the next push publishes over it.
3. In the repository: `git revert <the bad commit>`, check that the tests pass, push, then unlock publishing.

Phones and browsers keep a copy of the site for offline use. The older deploy has its own version number, so they fetch it in the background and switch by themselves, or show "A new version of Supademy is ready". No one needs to clear anything.

## The database

- **Never edit a migration that has been applied.** Undo with a new migration that reverses it, and run `bash backend/tests/run_sql_tests.sh` before applying it.
- Before applying any migration, try it on a copy or a staging project first.
- **Backups:** make your own with `python tools/ops/backup.py`, and look now, not during the problem, at Supabase → Database → Backups to see what your plan keeps. Restore one to a new project once, to know that it works: [backup and restore](ops/backup-and-restore.md).
- **Slow, full or a queue piling up:** the four ready-made questions in [health](ops/health.md).

## Turn a part off without a deploy

| To stop | Where |
|---|---|
| New students creating accounts with a class code | Administration (`#admin`) → People, the sign-up box |
| Teachers, schools, tutors or parents signing up | Administration (`#admin`) → People, the sign-up boxes |
| Online checkout | Administration → Payments (`#my/admin/payments`). Paying a tutor directly keeps working |
| Browser error reports | Netlify setting `ERROR_REPORTING`: remove it or set anything other than `on`, then redeploy |
| Push notifications | They are off until you set `push_enabled` in `app_settings` and deploy a sender |

## A secret got out

1. Supabase → Project Settings → API keys: replace the key that leaked (the service role key is the dangerous one: it passes every rule).
2. Netlify → Environment variables: put the new value in, and redeploy. Do the same for any AI, Chapa or setup key.
3. The website reads the public settings from `/api/config`, and so does the phone app at each start, unless a build had them baked in.
4. `node tools/check-secrets.mjs` checks that no secret is in the files that ship. A secret that was ever committed must be replaced even after it is removed.

## One school or one account is the problem

- Reset a password, change a role or remove an account: Administration → People.
- Do not delete rows by hand in the database to fix a screen; other records point at them.

## Afterwards

Write three lines in `CHANGELOG.md`: what people saw, what caused it, what stops it next time. Add a test that would have caught it.
