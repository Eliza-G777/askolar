# One sign-in: how the app gives its login to website pages

Status: option A is built in the Flutter app (`apps/mobile/lib/handoff.dart`, `apps/mobile/lib/screens/site_tab.dart`) and tested with fakes.
It has **not** been tried on a phone or against a real Supabase project. Option B is written down for later and not built.

## The problem

The app has native screens (Learn, Compete, Labs, Books, Family, Teach). Everything else opens the website inside the app.
Before this change the person had to sign in a second time on each of those pages, because the website did not know who they were.

## Option A (built): the app writes the login into the page's own storage

The website's login library (supabase-js) keeps its session in the page's `localStorage` under `sb-<project>-auth-token`.
When a website page opens inside the app, the app writes the person's login into that key, then (at most once per page address) reloads the
page if the login was not there in time for the page's own start-up.

Three rules, each with a test in `apps/mobile/test/logic_test.dart`:

1. **Only our own address.** The page must be `https`, on the app's site host (`supademy.netlify.app` unless built with `SITE_URL`), with no user name
   in the address and no other port. `https://supademy.netlify.app@evil.example/`, `https://supademy.netlify.app.evil.example/`, `http://...`
   and `file://...` are all refused before any script is made. The Supabase address must be `*.supabase.co`.
2. **Nothing goes in an address.** The token is inside a script the app runs in the page, never in a link, a query string or a fragment.
3. **The page gets the access token only, with an empty refresh token.**

### Why rule 3 (the token clash)

A refresh token can be used once. If the app and the page each held it, whichever refreshed second would be using a used token, and
Supabase's reuse detection can then revoke the whole login, signing the person out of the app and the website everywhere.
So the app is the only holder of the refresh token. It renews its own session, and pushes the new access token into the page:

- when a page starts and when it finishes loading,
- every 20 minutes while a page is open,
- when the app comes back to the front,
- and the app renews first if the token has under 10 minutes left, so a page is never given one that is about to run out.

A page is never given an expired token or one with under a minute left (the script is simply not made). That matters: see the probe below.

### What I checked in supabase-js 2.45.4 (the version the website loads), with a fake storage and a fake network

| Stored session | Result |
|---|---|
| valid for 50 minutes, empty refresh token | session kept, no network call |
| 30 seconds left, empty refresh token | session kept, no network call |
| expired, empty refresh token | the library raises `AuthSessionMissingError` inside itself at start-up (an unhandled error in the page) |
| with a refresh token | not run: a page holding a refresh token is exactly what rule 3 avoids |

So an empty refresh token is safe **only while the token is valid**, which is why the app never leaves an expired one in a page and
keeps the page's copy fresh. The library reads storage again on each call, so replacing the value is enough: no page code is involved.
(Probe script: not kept in the repository; it is a 30-line Node file that creates a `createClient` with an in-memory `storage`.)

### Signing out

`AppState.signOut` calls `clearSitePageLogin()`: it clears the web view's saved page data (local storage, cache, cookies), so the next person
to use the phone does not find the login. It clears all of the website's saved data in the app, not only the token, which also resets the
website's own remembered choices inside the app (for example its language), because a half-clear is harder to prove safe.
If the person signs out on a website page inside the app, only the page's copy goes; the app stays signed in until they sign out of the app.

### The app's own settings (the other half of "connected")

A build with no `--dart-define` settings now asks the website for the same public settings the website uses (`/api/config`:
project address, public key, login domain), keeps the last good answer on the phone for offline starts, and only accepts a project
address of the form `https://<ref>.supabase.co`. `--dart-define` values win when present; `--dart-define=REMOTE_CONFIG=false` turns the
lookup off. The web preview never asks, so it stays on sample data. Account shows a quiet line saying which of the two it is.

## Known limits (not hidden)

- Not tried on a device: how early `onPageStarted` runs relative to the page's own start-up differs by phone and web-view version. The
  once-per-address reload is the safety net; on a slow phone the person may see one extra load.
- Not tried against a live project: the live reads and the refresh call are written but untested.
- A page left open for hours depends on the 20-minute check; if the phone's web view is paused in the background the next check is on return to the app.
- The website pages themselves were not changed. A website sign-in done inside the app (typing a password in the page) writes a full session
  (with a refresh token) that the app then replaces on the next push; that is intended (the app is the one sign-in).
- Social sign-in (Google) is not part of this.

## How to check it on a phone (needs your Supabase settings; nothing here touches production by itself)

1. Build or run the app. It reads the settings from the website. Account shows "Connected to Supademy".
2. Sign in as a test person. Open Tutors (a website page). It should show the person as signed in, with no second login.
3. Wait past 20 minutes, or send the app to the background and back, and use a page that reads data. It should still work.
4. Sign out of the app, then open Tutors again. It should show the signed-out page.

## Option B (written down, not built): a single-use code, for handing off to the phone's own browser

For opening a page in Safari or Chrome instead of the in-app web view (for example a Studio page that needs a big screen), the app cannot write
into that browser's storage. Design, for later:

1. The app asks a database function `make_handoff_code(target)`, which stores a random one-time code, the person, the target page and an expiry
   of 60 seconds (only a hash of the code is stored), and returns the code.
2. The app opens `https://supademy.netlify.app/#handoff/<code>` in the browser. The code is useless without the database and works once.
3. The page calls `redeem_handoff_code(code)`, which marks it used and returns a session for that person (a service-side job, because a client
   cannot mint a session), then removes the code from the address with `history.replaceState`.
4. Needs: a table with row-level security (no client can read it), the two functions, a rate limit, SQL tests that a used or expired code fails and
   that one person cannot redeem another's, and a small Netlify or Edge Function to mint the session. It is a new login path, so it needs a
   security review before it is built. It does not replace option A.
