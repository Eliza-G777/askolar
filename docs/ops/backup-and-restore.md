# Backup and restore

A **backup** is a copy of everything in the database, saved on your computer. A **restore** puts such a copy into a new,
empty database. The commands below are for PowerShell, run from the project folder.

## Install once

- Python (already used by `start-askolar.bat`).
- The **PostgreSQL command line tools, version 17 or newer** (the live database is version 17):
  <https://www.postgresql.org/download/windows/>. In the installer, "Command Line Tools" is enough.

## Make a backup

1. Supabase -> your project -> **Connect** -> **Session pooler** -> copy the address. Leave `[YOUR-PASSWORD]` in it as it is.
2. Run:

```powershell
$env:BACKUP_DB_URL = 'postgresql://postgres.<reference>:[YOUR-PASSWORD]@aws-0-<region>.pooler.supabase.com:5432/postgres'
python tools/ops/backup.py
```

It asks for the database password (nothing appears while you type). The password is not saved anywhere. The backup
only reads the database, so it is safe to run on the live one. You get a new folder in
`C:\Users\<you>\askolar-backups\`, with the rows (`data.sql.gz`), the list of uploaded files (`files.csv`) and a summary
(`manifest.json`). A folder **without** `manifest.json` did not finish: delete it and run again.

**When:** before every change to the live database, and at least once a week (every day while schools are using it).
Supabase's paid plan also keeps 7 days of daily backups (Database -> Backups). The free plan keeps none you can download.

**Keep it safe.** It holds children's names and marks, and password fingerprints. Keep it on an encrypted drive or in a
password-protected archive (7-Zip, AES). Never put it in the repository, a chat or a shared folder. Delete old ones,
for example keep 14 daily and 6 monthly.

## What the backup does NOT contain, and how to keep it

### 1. Uploaded files (photos of hand-ins, recordings, PDFs)

The database has only their names. Download the files into the same backup folder (running it again fetches only what
is missing):

```powershell
$env:SUPABASE_URL = 'https://<reference>.supabase.co'
$env:SUPABASE_SERVICE_ROLE_KEY = Read-Host 'service_role key (Project Settings -> API Keys)'
python tools/ops/files.py download C:\Users\<you>\askolar-backups\<the folder>
Remove-Item Env:SUPABASE_SERVICE_ROLE_KEY
```

That key opens everything: do not paste it anywhere else.

### 2. Secrets (keep them in a password manager)

- The database password, and your Supabase, Netlify and GitHub logins.
- Netlify -> Environment variables: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `LOGIN_DOMAIN`,
  `SETUP_CODE`, and, if you set them, `CHAPA_SECRET_KEY`, `CHAPA_WEBHOOK_SECRET`, `JITSI_*`, `SITE_URL`, `AI_MODEL`,
  `ERROR_REPORTING`. **`LOGIN_DOMAIN` matters most:** every username signs in as `name@LOGIN_DOMAIN`.
- GitHub -> Settings -> Environments: `SUPABASE_DB_URL`.
- Supabase function secrets (only if you deployed functions): Supabase never shows their values again, so save each one
  when you set it (`WORKER_SECRET`, `PUSH_SECRET`, `FCM_SERVICE_ACCOUNT`, ...).
- Google sign-in client ID and secret, the Chapa account, and later the Firebase key, the Apple certificates and the
  **Android signing key** (lose it and you cannot update the app the normal way).

### 3. Settings clicked in dashboards (write them down once, check after any change)

- Authentication -> Sign In / Providers: Email with "Confirm email" off; "Allow new users to sign up"; Google.
- Authentication -> URL Configuration (Site URL and redirect URLs), Rate Limits, password rules.
- Database -> Extensions: `pg_cron` (deletes old recordings), `pg_net`; any scheduled job you added in the SQL Editor.
- Netlify: branch deploys, domain, visitor access.

### 4. Changes made by hand in the database

A restore builds the tables from the **migrations** in the repository, then fills them. So something you added by hand in
Supabase does not come back by itself: a table added by hand is reported (add `--skip-unknown-tables` to leave it out), a
column added by hand stops the restore with nothing loaded, and a rule or function added by hand is simply missing.
`structure.sql.gz` in the backup shows how the tables looked. Best: change the database only with migrations.

## Restore after a disaster (into a NEW project)

The restore refuses a database that has accounts, and the live projects. It loads all the rows or none.

1. Make a new Supabase project (same region). In Database -> Extensions switch on `pg_cron` (and `pg_net` if you used it).
2. From the new project copy the **Session pooler** address and its **Reference ID** (Project Settings -> General):

```powershell
$env:RESTORE_DB_URL = 'postgresql://postgres.<new reference>:[YOUR-PASSWORD]@aws-0-<region>.pooler.supabase.com:5432/postgres'
python tools/ops/restore.py C:\Users\<you>\askolar-backups\<the folder> --project <new reference>
```

   It builds the tables from the migrations, loads the rows, then counts every table and compares with the backup.
3. Put the files back:

```powershell
$env:SUPABASE_URL = 'https://<new reference>.supabase.co'
$env:SUPABASE_SERVICE_ROLE_KEY = Read-Host 'service_role key of the NEW project'
python tools/ops/files.py upload C:\Users\<you>\askolar-backups\<the folder> --project <new reference>
```

4. Set the dashboard settings above. For Google sign-in, add `https://<new reference>.supabase.co/auth/v1/callback`
   in the Google console.
5. Netlify: put the new `SUPABASE_URL` and keys (keep `LOGIN_DOMAIN`), then redeploy. GitHub: update `SUPABASE_DB_URL`.
   Redeploy Supabase functions if you used them.
6. In `tools/ops/dblib.py` add the new reference to `LIVE_PROJECTS`, so no script can write to it by mistake.
7. Run `python tools/ops/health.py`. Everyone signs in again with their old password.

Anything written after the backup was made is lost. With a paid Supabase plan, try Supabase's own restore first
(Database -> Backups): it keeps files, settings and keys where they are.

## Practise once, before you need it

Restore your latest backup into a spare free Supabase project (steps 1 to 2), look around, then delete the project.
If you installed the PostgreSQL server too, a local database works as well:

```powershell
& 'C:\Program Files\PostgreSQL\17\bin\createdb.exe' -U postgres -h localhost askolar_restore_test
$env:RESTORE_DB_URL = 'postgresql://postgres:[YOUR-PASSWORD]@localhost:5432/askolar_restore_test'
python tools/ops/restore.py C:\Users\<you>\askolar-backups\<the folder>
& 'C:\Program Files\PostgreSQL\17\bin\dropdb.exe' -U postgres -h localhost askolar_restore_test
```

The copy holds real people's data: delete it when you are done, and never restore a live backup into staging.
