# The phone app against a real database

The app's demo mode never touches the database client. These checks run the app's **live** code (the same classes the app
uses when it is connected) against a throwaway database on your computer, served the way Supabase serves it:

- a new Postgres database with the Supabase stand-in, every migration, the demo schools and the demo tutor;
- [PostgREST](https://github.com/PostgREST/postgrest/releases), the API server Supabase itself uses, so the row rules,
  joins and database functions behave as they will on a real project;
- a few sign-in calls answered like Supabase Auth (every demo person's password is `demo1234`);
- a few extras the demo data lacks (an exam, a published report card, a second class with a join code).

It refuses to run against any database that is not on your computer, and it never talks to a real project.

## Run it

You need Postgres running locally (PG* variables set if it is not on the default port), its `psql`, a PostgREST program
from the release page, and Flutter.

```bash
python backend/tests/live/serve.py --postgrest /path/to/postgrest --out /tmp/askolar-live.json   # keeps running
cd apps/mobile
ASKOLAR_LIVE_TEST=/tmp/askolar-live.json flutter test test_live/                                  # in a second terminal
```

Start the server again before each run: the checks write to the database, so they expect a fresh copy.
On Windows, PostgREST needs `libpq.dll`: add your Postgres `bin` folder to `PATH`.

GitHub runs the same thing in `.github/workflows/app-data.yml` when the app or the database changes.

## What it does not cover

Real Supabase Auth (email links, token expiry), Storage, Realtime, and the size of real data. Those need a staging project.
