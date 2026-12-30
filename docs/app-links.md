# Links that open the app

One table says where every website address goes: `packages/contracts/routes.json` (78 lines). The website checks it against its own pages in
`apps/web/tests/e2e/regression_routes.py`. The phone app reads a copy, `apps/mobile/assets/routes.json`, made by `python tools/build_mobile_assets.py`
(GitHub fails a push when the copy is out of date). The first line that matches an address wins.

A line with an `app` field names a screen the app has itself (`learn`, `compete`, `competition`, `notifications`, `labs`, `books`, `account`,
`home`); `view` picks a part of Learn. A line with no `app` shows the website page inside the app. An address the table does not know is
passed to the website, which decides.

## What works now

- **Notifications:** tapping one opens the app's own screen when there is one, otherwise the website page inside the app. Every link a
  notification can carry (read from the database migrations) is checked against the table by the website test.
- **`supademy://` links** (for example `supademy://competition/<id>` or `supademy://exams`; the older `askolar://` works too) open the app on Android and iPhone. The same
  address written as `https://supademy.com/#competition/<id>`, on the Netlify address or on a school's own (`<school>.supademy.com`), is also
  understood once it reaches the app.
- **Refused on purpose:** any other site, any other scheme, an address with a space, a query or more than 200 characters. Such a link opens nothing.

## Web links opening the app: ready, waiting for two values from you

Until they are set, a shared `https://supademy.netlify.app/...` link opens in the phone's browser, as it does now.

| | Put in Netlify | Where to find it |
|---|---|---|
| Android | `ANDROID_CERT_SHA256` | Play Console, your app, App integrity: the SHA-256 of the **app signing key**. Add the upload key's too, with a comma (the release run prints it). |
| iPhone | `APPLE_TEAM_ID` | your Apple Developer membership page |

The website then answers `/.well-known/assetlinks.json` and `/.well-known/apple-app-site-association` (`netlify/functions/app-links.mjs`). Before that
both answer 404: a made-up value would be a file that looks real and is not.

| Address | Android | iPhone |
|---|---|---|
| Shared links: `/c/` competition, `/t/` tutor, `/k/` course, `/s/` school, `/v/` certificate | app | app |
| A page: `/#my/learn` | browser (Android cannot tell it from the home address) | app |
| The home address, and coming back from Google sign-in or an email link | browser | browser |

## Changing a route

1. Edit `packages/contracts/routes.json` (a new page needs a line with a pattern and a sample; a new native screen also needs the app to handle its `app` name).
2. `python tools/build_mobile_assets.py`
3. `python apps/web/tests/e2e/run_all.py` and, in `apps/mobile/`, `flutter test`.
