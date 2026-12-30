# Putting the Supademy app in the stores

The app is one project for Android and iPhone (`apps/mobile/`). GitHub builds it, signs it and, for the iPhone, sends it to Apple. You do not need a
Mac. What it needs from you is accounts and keys, because only their owner can make them. Do the parts in any order; each works without the others.

Names you will be asked for: Android package `et.askolar.askolar_mobile`, iPhone bundle ID `et.askolar.askolarMobile`. **They can never change after the
first upload**, so tell me before that if you want others.

GitHub secrets go in: the repository on GitHub, **Settings, Secrets and variables, Actions, New repository secret**. Never put a key in a file of the
project, in a chat or in an email.

## Part 1. Alerts on the phone (Firebase)

1. At console.firebase.google.com make a project. Google Analytics is not needed.
2. Add an **Android app** with the package name above and download `google-services.json`. Add an **Apple app** with the bundle ID above and download
   `GoogleService-Info.plist`. Skip the other steps Firebase shows; the app does them itself.
3. On your computer: `node tools/firebase-app.mjs google-services.json GoogleService-Info.plist`. It prints one line. Put that line in Netlify as the
   variable `FIREBASE_APP` and deploy the site once. (These values are public. The tool refuses the secret key file.)
4. For the iPhone, also give Firebase your Apple push key: Apple Developer, Keys, new key with "Apple Push Notifications service"; then Firebase,
   Project settings, Cloud Messaging, upload it.
5. Turn on the sender: `backend/supabase/functions/send-push/README.md`. Until its last step, people can turn alerts on but none are sent.

Without step 3 the app does not start Firebase at all and shows no alert settings.

## Part 2. Android (Google Play)

1. Make a Google Play developer account (a one-time fee) and a new app in the Play Console.
2. Make the signing key once, on your computer (Java's `keytool`), and keep the file and its password somewhere safe:

   ```
   keytool -genkeypair -v -keystore askolar.keystore -alias askolar -keyalg RSA -keysize 2048 -validity 10000
   ```

3. Add four GitHub secrets: `ANDROID_KEYSTORE_BASE64` (the file as text: `base64 -w0 askolar.keystore`), `ANDROID_KEYSTORE_PASSWORD`,
   `ANDROID_KEY_ALIAS` (`askolar`) and `ANDROID_KEY_PASSWORD`.
4. GitHub, **Actions, Mobile release, Run workflow**, with a version such as `1.0.0`. Download the bundle from the finished run and upload it in the Play
   Console under **Internal testing** first.

## Part 3. iPhone (TestFlight and the App Store)

1. Join the Apple Developer Program (paid yearly).
2. In Apple Developer, Identifiers, add the bundle ID above and tick **Push Notifications** and **Associated Domains**.
3. In App Store Connect, make a new app with that bundle ID.
4. App Store Connect, Users and Access, Integrations, App Store Connect API: make a **team key** with the **Admin** role (it lets GitHub sign without a Mac).
   The file can be downloaded only once.
5. Add four GitHub secrets: `APPLE_TEAM_ID` (ten letters and digits, on your membership page), `APPSTORE_KEY_ID`, `APPSTORE_ISSUER_ID` and `APPSTORE_KEY_P8`
   (the whole text of the downloaded file).
6. Run **Mobile release** as above. The build appears in App Store Connect under TestFlight after Apple has processed it. Add yourself as a tester and
   install it with Apple's TestFlight app.

### Try it on your own iPhone, without the paid account

GitHub also makes an unsigned iPhone file: **Actions, iPhone file**, the newest run, **Artifacts**. `live` signs in to the real Supademy; `demo` has sample data only.
An iPhone refuses an unsigned file, so a tool on a computer (for example Sideloadly) signs it with an Apple ID while it installs it. With a free Apple ID it works
for 7 days and must then be installed again, and alerts and web links that open the app do not work. It is for your own phone, not for giving to students.

## Part 4. Web links that open the app

`docs/app-links.md`: two values in Netlify, once parts 2 and 3 are done.

## Before you press "Submit for review"

- **Try it on real phones**, an Android and an iPhone: sign in, hand in a photo, open a lab, read a book, record a voice note, get an alert with the app
  closed, sign out. GitHub runs the app on simulated phones; that is not the same thing.
- Listing text, privacy answers and pictures: `docs/store-listing.md`.
- **Give the reviewers a working account.** Both stores ask for a username and password in the review notes. Make one with sample data only.
- **A contact address and how long a deletion takes** must be on the privacy page. Only you know them.
- **Paying for courses is the main risk.** As I understand their rules, Apple and Google want digital courses sold inside an app to use their own payment
  systems, while live lessons with a tutor, one to one, may be paid another way. The app opens the website's payment page for tutor courses. Read the
  current rules (Apple's guideline 3.1, Google Play's Payments policy) and decide before you submit. The safest first version sells no recorded courses in the app.
- **Google sign-in:** the app itself uses only a username and password. If you ever add a Google button to the app, check Apple's guideline 4.8 first.
- Choose the category **Education**. Apple's "Kids" category has much stricter rules, and community and chat features do not fit them.

## What is checked, and what is not

| | State |
|---|---|
| The app on a simulated iPhone and a simulated Android phone | on GitHub at every change to the app (`Mobile app`), with pictures to download |
| The release workflow | written, never run: it needs the keys above |
| Alerts from start to finish | not tried: there is no Firebase project yet |
| Real phones | not tried |
