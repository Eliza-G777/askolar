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
- **`askolar://` links** (for example `askolar://competition/<id>` or `askolar://exams`) open the app on Android and iPhone. The same
  address written as `https://askolar.netlify.app/#competition/<id>` is also understood once it reaches the app.
- **Refused on purpose:** any other site, any other scheme, an address with a space, a query or more than 200 characters. Such a link opens nothing.

## What does not work yet: web links opening the app

A poster or a message with an `https://askolar.netlify.app/#...` address still opens in the phone's browser. Android App Links and iPhone
Universal Links need two things only the owner can provide:

| | You provide | I then add |
|---|---|---|
| Android | the SHA-256 fingerprint of the release signing key | `/.well-known/assetlinks.json` on the site and an `autoVerify` https intent filter in `AndroidManifest.xml` |
| iPhone | the Apple Team ID | `/.well-known/apple-app-site-association` (served as `application/json`) and the Associated Domains entitlement `applinks:askolar.netlify.app` |

I did not write placeholder files: a made-up fingerprint would be a file that looks real and is not.

## Changing a route

1. Edit `packages/contracts/routes.json` (a new page needs a line with a pattern and a sample; a new native screen also needs the app to handle its `app` name).
2. `python tools/build_mobile_assets.py`
3. `python apps/web/tests/e2e/run_all.py` and, in `apps/mobile/`, `flutter test`.
