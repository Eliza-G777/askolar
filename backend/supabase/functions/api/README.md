# The Askolar API (Plan C, Phase 5)

One Supabase Edge Function, `api`, and a second one, `worker`, that does the slow jobs. The addresses are those of
`docs/restructure/openapi.yaml`. **Nothing is deployed.** The website and the phone app still use the Netlify functions,
and nothing changes for anyone until you deploy these and the apps are switched over.

## What is in it

| Addresses | Same rules as |
|---|---|
| `/signup` | `netlify/functions/signup.mjs` |
| `/users…` | `netlify/functions/users.mjs` |
| `/setup` | `netlify/functions/setup.mjs` |
| `/payments/…` | `netlify/functions/pay.mjs` |
| `/classroom/…` | `netlify/functions/classroom.mjs` |
| `/reports` | `netlify/functions/report.mjs` |
| `/report-cards/publish`, `/competitions/{id}/certificates`, `/jobs/{id}` | new: queued, done by the worker |

Not carried over:

- **The AI tutor** (`netlify/functions/tutor.mjs`) uses Netlify's AI Gateway, which supplies the AI providers' keys.
  Supabase has no such thing, so moving it needs your own provider keys and their bills. It stays on Netlify.
- **`/api/config`** tells the website where Supabase is, so it cannot itself live on Supabase.

## Differences from the Netlify functions

- Errors are `{ code, message, retry_after }` (codes: `packages/contracts/errors.json`).
- Sign-in is `Authorization: Bearer <token>`; `x-brana-auth` is still read.
- The sign-in is checked with Supabase on every request, not only against the public keys as the design draft said:
  a removed or signed-out account is refused at once, and there is no token-checking code of our own.
- Rate limits: sign-up 60 an hour and 200 a day from one network address (a whole class signs up from the school's one
  address; the draft's 5 an hour would have stopped it), 2000 an hour in all; setup code guesses 10 an hour in all.
- `Idempotency-Key` on `POST /signup` and `POST /users`: a request sent twice is carried out once. A repeated
  `/users` answer lists the accounts without their passwords, because passwords are never stored.
- New generated passwords are longer (two words and four digits).

## Deploying (when you decide to; each step touches production)

Run from `backend/`, with the Supabase command line logged in.

1. Apply the migrations, including `20270111120000_askolar_api_queue.sql`.
2. Set the secrets (`SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are already there):

       supabase secrets set SITE_URL=https://askolar.netlify.app LOGIN_DOMAIN=<the value set in Netlify> WORKER_SECRET=<a long random text>

   Only if used: `SETUP_CODE`, `CHAPA_SECRET_KEY`, `CHAPA_WEBHOOK_SECRET`, `JITSI_DOMAIN`, `JITSI_APP_ID`,
   `JITSI_APP_SECRET`, `ERROR_REPORTING`, `PUBLIC_API_URL`, `ALLOWED_ORIGINS`.
   `LOGIN_DOMAIN` must be the same as in Netlify, or people's usernames stop matching their accounts.
3. Deploy. Each function checks the caller itself, and some addresses are for people who are not signed in:

       supabase functions deploy api --no-verify-jwt --project-ref <ref>
       supabase functions deploy worker --no-verify-jwt --project-ref <ref>

4. Start the worker every minute, if `pg_cron` and `pg_net` are switched on (SQL editor):

       select cron.schedule('askolar-worker', '* * * * *', $$
         select net.http_post(url := 'https://<ref>.supabase.co/functions/v1/worker',
                              headers := jsonb_build_object('x-worker-secret', '<WORKER_SECRET>'))
       $$);

The base address is then `https://<ref>.supabase.co/functions/v1/api/v1`.

## Tests

    node tests/tools/api_test.mjs        # the functions, with a pretend Supabase and Chapa
    bash backend/tests/run_sql_tests.sh  # the database side (tests/sql/api_queue_test.sql)

Not tried: a real Supabase project, Deno (the entry points are two lines each), Chapa's live service.
