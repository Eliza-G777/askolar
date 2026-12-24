# Askolar mobile

The Askolar phone app (Flutter, Android first; the iPhone project files are generated but not tried).

**What is in this first version**
- **Home**: a greeting and three doors (Labs, Learn, Books) that slide in. Tabs fade between each other, taps give a light buzz, and the phone's Back button goes back inside a website page, then to Home, then out of the app.
- **Labs** and **Learn**: the Askolar website pages inside the app. Links to other websites open in the phone's browser. The website asks for the login itself, as it does in a browser. These two tabs need internet.
- **Books**: the library of textbooks, teacher guides, national exam information and guides, with shelves, filters and search. The list is built into the app (a copy of `tools/library/books.json`), so it works with no internet. When the app is connected it uses the live list instead (approved books only) and falls back to the built-in list if anything fails. You can bookmark books (kept on the phone), show only the saved ones, jump to a shelf, and clear the filters in one tap. Books open over https in the phone's browser; Askolar does not host them.
- **Account**: log in with your Askolar username and password (the same account as the website; a show-password button, and after logging in you land on Home with a welcome), language (English, Amharic, Afaan Oromoo) and theme (same as phone, light, dark).

**Not in this version**: native classes, assignments and marks screens, notifications, offline lessons, opening teacher-shared PDFs. Learn shows the website for now.

## Run it

You need the Flutter SDK (this project was written against Flutter 3.50) and an Android phone or emulator.

```
cd mobile
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR-PUBLIC-KEY \
  --dart-define=LOGIN_DOMAIN=YOUR-LOGIN-DOMAIN
```

- `SUPABASE_ANON_KEY` is the **public** key (anon or publishable). **Never** use the service key in an app.
- `LOGIN_DOMAIN` is the same value as `LOGIN_DOMAIN` in Netlify: a username `liya` signs in as `liya@LOGIN_DOMAIN`.
- `SITE_URL` (optional) is the website the Labs and Learn tabs show. It defaults to `https://askolar.netlify.app`.
- Without these settings the app still opens: Labs and Books work, and logging in says it is not connected.
- Use your **staging** project while testing.

## Put it on an iPhone

An iPhone app can only be built on a Mac with Xcode, and it must be signed with an Apple account. This repository's GitHub check builds the iPhone project **unsigned**, which proves it compiles but cannot be installed.

- **Today, with no Mac:** open the Askolar website in Safari on the iPhone, tap Share, then "Add to Home Screen". The website is an installable web app and has the labs, classes and books.
- **To get this app on your own iPhone:** you need a Mac, Xcode, and an Apple ID. On the Mac: `cd mobile && flutter pub get && open ios/Runner.xcworkspace`, choose your team under Signing, plug in the iPhone and press Run (a free Apple ID works, but the app stops opening after 7 days).
- **To share it with other people (TestFlight, App Store):** the Apple Developer Program (paid yearly) is needed, and the app must be signed and uploaded from a Mac or from a cloud build service. Set a real bundle id in Xcode first (it is `et.askolar.askolarMobile` now).

## Check it

```
cd mobile
flutter analyze
flutter test
```

`test/logic_test.dart` covers the login name rule, book filtering and shelves, and that every phrase exists in all three languages. `test/app_test.dart` drives the app: the tabs, Books search, a wrong and a right login, the not-connected message and the language switch.

## Keeping the book list in step

`mobile/assets/books.json` is made from the website's list. After you edit `tools/library/books.json`, run `python3 tools/build_mobile_assets.py` (and `tools/build_library.py` for the website).

## Before a release

- Amharic and Afaan Oromoo text in `lib/i18n.dart` needs a native-reader review.
- Replace the default Flutter launcher icons and splash screen with Askolar artwork.
- Set the Android application id, signing key and version, and add a privacy notice.
