# Release and rollback checklist

**The order is always: 1 database, 2 server, 3 apps.** The new database must still work with the old website and the old
phone app, so a release only **adds** (a column, a table, a function). Remove or rename something only in a later
release, when nothing uses it any more.

How this repository reaches people:

| Part | How it is deployed |
|---|---|
| Database (`backend/supabase/migrations`) | GitHub -> Actions -> **Database migrations**. A push to `main` updates **staging** (if its secret is set). **Production only when you press Run workflow** and approve. |
| Website and server functions (`apps/web`, `netlify/`) | Netlify builds and publishes on **every push to `main`** that changes them. Each live deploy costs credits, so push once. |
| Supabase functions (`backend/supabase/functions`) | Only by hand, with the Supabase command line. |
| Phone app (`apps/mobile`) | A new build. Not in the stores yet. |

## Before

- [ ] The change is on a branch, not on `main`.
- [ ] Actions -> **Checks** is green; if the app changed, **Mobile app** and **Phone app against a database** too.
- [ ] New migration: its number is later than the newest one; `python tools/build_sql.py` and
      `python tools/gen-db-contract.py` were run and their files committed (Checks fail otherwise). On Windows type
      `$env:PYTHONUTF8 = 1` first; the second script needs PostgreSQL on your computer.
- [ ] Website changed on Windows: `apps/web/sw.js` must be rebuilt from a copy with Linux line endings. Commit your
      change, then:

```powershell
$env:PYTHONUTF8 = 1
git -c core.autocrlf=false clone . ..\askolar-lf
python ..\askolar-lf\tools\build.py
Copy-Item ..\askolar-lf\apps\web\sw.js apps\web\sw.js     # then commit sw.js
Remove-Item -Recurse -Force ..\askolar-lf
```

## 1. Database (skip if there is no new migration)

- [ ] Staging: Actions -> Database migrations -> Run workflow -> **Use workflow from: your branch** -> `staging`.
      Try the change on the staging site.
- [ ] Back up the live database and files ([backup-and-restore.md](backup-and-restore.md)).
- [ ] Run the workflow again from your branch with `production`, and approve it. Read the step **Show what will run**:
      it must list only the migrations you expect. If it adds an index to a big table, pick a quiet hour.
- [ ] `python tools/ops/health.py`, then click through the live site: it is still the **old** website and must work.

Pasted SQL by hand instead? Then tell the command line it was applied (SETUP.md, "Updating the database safely").

## 2. Server: website and functions

- [ ] Merge the branch into `main` and push **once**.
- [ ] Netlify -> Deploys shows **Published** (or "skipped" when nothing on the site changed).
- [ ] Supabase functions changed? Follow the README in that function's folder: staging project first, then live.
- [ ] `python tools/ops/health.py`; sign in as a student and a teacher; try the thing you changed.

## 3. Apps

- [ ] Only after 1 and 2 are live.
- [ ] Raise `version:` in `apps/mobile/pubspec.yaml`, build, and try it on a real phone.
- [ ] Release to a few people first. Old versions stay on phones for weeks: the database must keep serving them.

## After

- [ ] Netlify -> Logs -> Functions and Supabase -> Logs: no new errors. Look again the next day.
- [ ] Write what changed in `CHANGELOG.md`.

# Rollback: something is wrong after a release

Go back in the opposite order, and only as far as needed.

**Phone app.** An installed app cannot be taken back. Stop the rollout, switch the feature off on the server if you can,
and release a fixed version with a higher number.

**Website and server functions** (about a minute, costs no credits):
1. Netlify -> Deploys -> the last good deploy -> **Publish deploy**.
2. **Lock** auto publishing, or the next push publishes the bad code again.
3. `git revert <the bad commit>`, wait for green Checks, push, unlock.

**Supabase functions.** `git worktree add ..\good <last good commit>` and deploy from there.

**Database.** Never edit or delete a migration that was applied. Write a **new** one that undoes the change, then follow
step 1 again (staging first). Restoring a backup is only for lost or damaged data: everything written since it is gone.

## One thing to watch

The workflow installs the newest Supabase command line, which warns that `--db-url` will be removed in version 4. If the
job one day fails with an unknown option, set `version:` in `.github/workflows/migrations.yml` to the last 3.x version.
