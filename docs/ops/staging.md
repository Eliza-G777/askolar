# Staging: a practice copy of Supademy

Staging is a second Supabase project and a second address for the site, with **test people only**. Try every database
change there before the live one. Commands are for PowerShell, run from the project folder; you need the tools listed in
[backup-and-restore.md](backup-and-restore.md).

## Build it (once)

1. Supabase -> **New project**, for example `askolar-staging`, same region as live. Note its **Reference ID**
   (Project Settings -> General). A free project goes to sleep after a week without use.
2. Database -> Extensions: switch on `pg_cron` (optional, for the clean-up of old recordings).
3. Connect -> **Session pooler** -> copy the address, leave `[YOUR-PASSWORD]` in it. Then:

```powershell
$env:STAGING_DB_URL = 'postgresql://postgres.<staging reference>:[YOUR-PASSWORD]@aws-0-<region>.pooler.supabase.com:5432/postgres'
python tools/ops/staging.py --project <staging reference> --check   # says what it would do, changes nothing
python tools/ops/staging.py --project <staging reference>           # does it
```

4. Point the staging site at it: Netlify -> Environment variables. For **Branch deploys** and **Deploy Previews** set the
   staging project's `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY`, set `LOGIN_DOMAIN` to
   `staging.askolar.test`, and choose a `SETUP_CODE`. Keep the *Production* values as they are. Turn on the branch deploy
   `staging` (SETUP.md, step 3), then make the branch and send it: `git push origin main:staging`. Branch deploys cost no
   Netlify credits.
5. Authentication: the same settings as live (SETUP.md, step 2).
6. Open `https://staging--supademy.netlify.app/#setup`, create the admin and a few test accounts. For demo schools see
   `backend/supabase/demo/README.md`.

## Keep it up to date

- **Automatic:** GitHub -> Settings -> Environments -> `staging` -> secret `SUPABASE_DB_URL` = the staging Session pooler
  address with the password written in. Every push to `main` that adds a migration then updates staging.
- **By hand:** run the last command of step 3 again. Only the new migrations are applied.

## What the script refuses

- The live projects (their references are listed in `tools/ops/dblib.py`).
- An address whose project is not the one you wrote after `--project`.
- A database with an account that is not a test account. Test accounts are `...@...test` (such as
  `name@staging.askolar.test`) and the demo people. If you signed in on staging with your own Google account, name it:
  `$env:STAGING_OWN_ACCOUNTS = 'you@gmail.com'`.

**Never put real students in staging**: no live backup, no copied lists.
