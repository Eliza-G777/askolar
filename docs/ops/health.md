# Is everything working?

## The health check

From your computer:

```powershell
python tools/ops/health.py                                        # the live site
python tools/ops/health.py --site https://staging--supademy.netlify.app
```

Or on GitHub: Actions -> **Health check** -> Run workflow (it runs only when you press it). It only reads, using the
public key every visitor's browser already gets.

| It says | What to do |
|---|---|
| `Netlify has PAUSED the site` | Netlify -> Usage and billing: the monthly credits are used up. Buy credits, change the plan, or wait for the new month. |
| `public settings ... DANGER` | A secret key is being handed to browsers. Make a new key in Supabase **now**, then fix `SUPABASE_ANON_KEY` in Netlify. |
| `server functions` fails or warns | Netlify -> Logs -> Functions. Check the three `SUPABASE_` variables. |
| `database: ...` fails | Supabase -> the project: is it paused? Then Logs, and <https://status.supabase.com>. |
| `VISITORS CAN READ: <table>` | A security rule is wrong. In Supabase's SQL Editor close the table at once: `revoke select on public.<table> from anon;` then fix the rule with a new migration. |

## Be told by itself (off until you switch it on)

GitHub can look once an hour and write to you once when Supademy breaks and once when it is back: an issue in the
repository, which GitHub also sends by email. Switch it on: the repository on GitHub -> Settings -> Secrets and
variables -> Actions -> **Variables** -> New repository variable, name `HEALTH_WATCH`, value `on`. Delete the variable to
switch it off. To get the emails, watch the repository or keep email notifications on in your GitHub settings.

- It asks for the home page, the public settings, the sign-in service and one row of the public subjects list, with the
  public key every browser gets. It needs no secret and never writes to the database.
- It looks twice, 90 seconds apart, so one lost answer does not wake you.
- The repository is public, so the message says what to do and never names a table, a key or an address.
- GitHub stops hourly jobs in a repository where nothing was pushed for 60 days; it sends an email first.
- Try it on your computer without writing anything: `python tools/ops/watch.py --dry-run`

While the site is down you can still test the database:
`python tools/ops/health.py --supabase-url https://<reference>.supabase.co --key <the anon or publishable key>`

## Four questions for the database

Supabase -> **SQL Editor** -> paste one whole file -> Run. They only read.

| File in `tools/ops/sql/` | Question |
|---|---|
| `slowest-queries.sql` | What is taking the database's time? |
| `biggest-tables.sql` | What is filling it up, and how close is it to the plan's limit? |
| `queue-waiting.sql` | Is slow work (report cards, certificates, notifications) piling up? |
| `queue-failures.sql` | What failed, and why? |

Look once a week. When something is wrong on a bad night, start with [the runbook](../runbook.md).
