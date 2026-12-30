# Supademy mobile

The Supademy phone app (Flutter), one project for Android and iPhone. GitHub runs it on a simulated phone of each kind; it has not been tried on a real one.

**The bottom bar** has five places and depends on who you are. Home is always first and Me always last; notifications are a bell in the top bar. Visitor: Home, Tutors, Compete, Labs, Sign in. Student: Home, Learn, Tutors, Compete, Me. Parent: Home, Family, Tutors, School, Me. Teacher: Home, Classes, Marking, School, Me. Tutor: Home, Requests, Schedule, Messages, Me. School admin: Home, People, Notices, Reports, Me. A place that is not built natively yet (Tutors, Requests, Schedule, Messages, People, Reports, and for now Marking and School) opens its website page inside the app. A number on a place means work is waiting (work to do, work to mark, tutor requests). Learn has top tabs: Today, Classes, Exams, Labs and Books. The website's phone bar uses the same places in the same order (`STEM.tabSet` in `assets/js/pwa.js`), and the one-word labels in three languages are kept in step by a test.

In the web preview, add `?as=student`, `?as=parent`, `?as=teacher`, `?as=tutor` or `?as=schooladmin` to see each person's bar without logging in.

**What is in this first version**
- **Home**: a greeting, a notifications bell and a door for every product: Labs, Learn, Tutors, Compete, Schools, Explore and Books. Compete is native (browse, join alone, make or join a team, my prizes; taking a quiz opens the website). Tutors, Schools and Explore open that part of the website full screen, with a Back button (the website asks for the login itself). The cards slide in. Tabs fade between each other, taps give a light buzz, and the phone's Back button goes back inside a website page, then to Home, then out of the app.
- **Books**: the library, and the website's reader packed inside the app (`tools/build_mobile_reader.py`; its stand-in is `apps/mobile/reader/`). `lib/book_pack.dart` fetches a book's parts and keeps them on the phone; `lib/screens/reader_page.dart` answers what the reader asks.
- **Labs**: every lab of the website, packed inside the app (`tools/build_mobile_labs.py`), so they open without internet. The pictures on the lab cards are made by `tools/build_lab_pictures.py`. Results and progress wait on the phone until there is a connection.
- **Learn** (native): a student's classes, what is waiting to be done, what is handed in and what is marked, in three views (To do, Marked, Classes) with pull-to-refresh and a detail sheet for each piece of work (instructions, marks and teacher feedback). Two more views, **Calendar** (coming school events) and **Attendance** (my rate and each day), read the school's calendar and the person's own attendance record. **Lectures** lists this week's lectures and the last week's, with a detail sheet (key points, slides and recording links, room and time) and a box to ask the teacher a question. The database only returns a lecture from its release time. It reads with the person's own login, so the database rules decide what a student sees. You can **hand in** a written answer (and change it until it is marked), and **join a class** with the teacher's code. Attaching a file opens the website page for the work. Teachers and other roles see a short note and a link to the website. When the app is not connected it shows clearly labelled sample work, so the screens can be tried without a login.
- **Books**: the library of textbooks, teacher guides, national exam information and guides, with shelves, filters and search. The list is built into the app (a copy of `tools/library/books.json`), so it works with no internet. When the app is connected it uses the live list instead (approved books only) and falls back to the built-in list if anything fails. You can bookmark books (kept on the phone), show only the saved ones, jump to a shelf, and clear the filters in one tap. Books open over https in the phone's browser; Supademy does not host them.
- **Account**: log in with your Supademy username and password (the same account as the website; a show-password button, and after logging in you land on Home with a welcome), language (English, Amharic, Afaan Oromoo) and theme (same as phone, light, dark).

- **Notifications**: the bell on Home shows the number unread. The page lists them newest first, tapping one marks it read and opens its website page, and one button marks all as read.

**The plan for everything else** is in `ROADMAP.md`, phase by phase.

**Not in this version** (these open the website for now): exams, attaching files to work, and native screens for Tutors, Schools and Explore, and the rest of Compete (leaderboards, judging, team management). Also not here: push notifications, offline lessons, opening teacher-shared PDFs. When the app is not connected, hand-ins, joining a class (sample code `DEMO11`) and notifications work on sample data kept in memory only.

## Connected to Supabase

A build with no settings asks the website for them: at start-up the app reads `https://supademy.netlify.app/api/config` (the same public project address, public key and login domain the website reads), keeps the last good answer on the phone for offline starts, and only accepts a project address like `https://<ref>.supabase.co`. So a plain `flutter build apk` is connected, and a person signs in with the same username and password as on the website. Account shows "Connected to Supademy" or "Not connected: you see sample data".

- To point the app somewhere else, pass `--dart-define=SUPABASE_URL=...`, `SUPABASE_ANON_KEY=...` and `LOGIN_DOMAIN=...`; they win over the website's answer. `--dart-define=SITE_URL=...` changes which website it asks.
- To build a demo that never connects, pass `--dart-define=REMOTE_CONFIG=false`.
- The web preview never connects (it stays on sample data).
- **One sign-in:** the website pages inside the app (Tutors, Requests, Schedule, People and so on) are given the person's login, only for our own address, and without the refresh token. How it works, what was checked, and what is not yet tried on a phone: `docs/session-handoff.md`.

## See it in a browser (web preview)

The app also builds for the web, which is the quickest way to look at it without a phone or emulator:

```
cd apps/mobile
flutter build web --release
cd build/web && python3 -m http.server 8833
```

Then open `http://localhost:8833/preview.html`: it shows the app inside a phone-shaped frame. Or run `flutter run -d chrome` for a live-reload session. On the web there is no embedded browser, so the Labs tab shows a button that opens the website in a new tab. Everything else, including Learn with its sample work, works as on a phone.

## Run it

You need the Flutter SDK (this project was written against Flutter 3.50) and an Android phone or emulator.

```
cd apps/mobile
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR-PUBLIC-KEY \
  --dart-define=LOGIN_DOMAIN=YOUR-LOGIN-DOMAIN
```

- `SUPABASE_ANON_KEY` is the **public** key (anon or publishable). **Never** use the service key in an app.
- `LOGIN_DOMAIN` is the same value as `LOGIN_DOMAIN` in Netlify: a username `liya` signs in as `liya@LOGIN_DOMAIN`.
- `SITE_URL` (optional) is the website the Labs and Learn tabs show. It defaults to `https://supademy.netlify.app`.
- Without these settings the app still opens: Labs and Books work, and logging in says it is not connected.
- Use your **staging** project while testing.

## Put it on an iPhone

An iPhone app can only be built on a Mac with Xcode, and it must be signed with an Apple account. This repository's GitHub check builds the iPhone project **unsigned**, which proves it compiles but cannot be installed.

- **Today, with no Mac:** open the Supademy website in Safari on the iPhone, tap Share, then "Add to Home Screen". The website is an installable web app and has the labs, classes and books.
- **To get this app on your own iPhone:** you need a Mac, Xcode, and an Apple ID. On the Mac: `cd apps/mobile && flutter pub get && open ios/Runner.xcworkspace`, choose your team under Signing, plug in the iPhone and press Run (a free Apple ID works, but the app stops opening after 7 days).
- **To share it with other people (TestFlight, App Store):** no Mac needed. GitHub signs and sends it once your Apple keys are in the repository's secrets: `docs/mobile-release.md`.

## Check it

```
cd apps/mobile
flutter analyze
flutter test
```

`test/logic_test.dart` covers the login name rule, book filtering and shelves, and that every phrase exists in all three languages. `test/app_test.dart` drives the app: the tabs, Books search, a wrong and a right login, the not-connected message and the language switch.

## Website pages inside the app

A web view is not a browser: most of what is missing fails without a word. `lib/screens/site_tab.dart` answers it, with the rules in `lib/page_tools.dart`:

- the page's questions (`alert`, `confirm`, `prompt`), for our own pages only;
- file buttons, the camera and the microphone (Android; an iPhone has its own);
- a file the page makes goes to the phone's share sheet; `print()` says it works on a computer;
- frames (videos, live classes, other sites' labs) load in place; a link to another website opens outside.

Test it on a phone screen, with a simulator, an emulator or a phone attached:

```
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/phone_test.dart
```

## Alerts

`lib/push.dart`. Off until the website publishes the Firebase values (`docs/mobile-release.md`, part 1). Nobody is asked before they press "Turn on", and signing out takes the phone's address off the server.

## Keeping the book list in step

`apps/mobile/assets/books.json` is made from the website's list. After you edit `tools/library/books.json`, run `python3 tools/build_mobile_assets.py` (and `tools/build_library.py` for the website).

## Before a release

- Amharic and Afaan Oromoo text in `lib/i18n.dart` needs a native-reader review.
- Everything else, step by step: `docs/mobile-release.md`. Listing text and privacy answers: `docs/store-listing.md`.
