# Supademy as a phone app with Capacitor (trial)

This folder packages the **Supademy website itself** as an Android and an iPhone app. Nothing in the website changes: `npm run bundle`
copies it into `www/`, adds two script tags (the app shim and a bundled copy of the sign-in library) and Capacitor wraps `www/`.
Because it is the same site, every page and every kind of person works, with one set of translations, tests and database rules.
The Flutter app in `../mobile/` is untouched; this folder is not part of the published website (Netlify publishes only `apps/web`).

## What the app shim does (`native/native.js` and `native/native.css`)
Runs only inside the app. The website's own files are not edited.
1. `/api/...` calls go to `https://supademy.netlify.app` (the bundle has no server of its own).
2. **Demo mode is switched off.** With no internet on a first launch the site says it cannot reach the server, as on the real website; it never pretends to be a demo.
3. The service worker is off (the bundle is the offline copy).
4. **It feels like an app** (each phone feature is used only if its plugin is there):
   - a light haptic tap on buttons, tabs and cards, and a success or error buzz when a notice appears;
   - each page change slides in a little; presses scale down; no grey tap flash, long-press menu, rubber-band bounce, double-tap zoom or text selection on buttons and bars;
   - inputs are at least 16px so the iPhone does not zoom in; the website's "install the app" prompts are hidden;
   - links to other websites open in the system browser sheet (`@capacitor/browser`), so the app is never replaced by a web page;
   - Share opens the phone's share sheet (`@capacitor/share`; links and text, not files);
   - the status bar takes the colour of the top bar and switches icon colour with the light and dark theme;
   - with the keyboard up the field scrolls into view and the bottom bar is hidden instead of floating above the keyboard;
   - the Supademy splash screen (green, with the mark) stays until the first page is drawn, and the launcher icon is the Supademy mark (made from `assets/*.png` by `npx capacitor-assets generate`);
   - Android Back closes an open dialog first, then goes back one page, then leaves the app.

The site also loads its sign-in library (supabase-js) from a CDN on every start. The app carries the same version (2.45.4) so a
launch with no signal can still use the settings saved on the last good visit. Capacitor's native HTTP is on (`CapacitorHttp`), so calls are not blocked by browser cross-origin rules; no Netlify function was changed.

## Run it
```
cd apps/capacitor
npm ci
npm run bundle          # website -> www/ (+ shim)
npm run check           # every file the page asks for is there, no key-shaped secret got in
python tests/check_native.py   # headless: live vs offline vs cached, never demo, Back button (needs Playwright)
npm run sync            # bundle + copy into android/ and ios/
```
**Android** (JDK 21 and Android SDK platform 37 are needed; Capacitor 9): `cd android && ./gradlew assembleDebug` gives `app/build/outputs/apk/debug/app-debug.apk`.
**iPhone** needs a Mac: open `ios/App/App.xcodeproj` in Xcode (Swift Package Manager, no CocoaPods), choose your team under Signing, run on your phone.
After changing the website, run `npm run sync` again. `www/` is generated and not committed.

## What was tested, and what was not
Tested here (and by the `Capacitor trial` GitHub workflow):
- the bundle is complete (143 files, 3.5 MB) and holds no service key, JWT, live payment key or private key;
- the shim, in a headless browser with a faked server: live when the server answers; `unavailable` (never demo) with no internet and no saved settings; live from saved settings when offline; the plain browser is unchanged; Back and status bar calls;
- the Android debug APK compiles (6.7 MB; `et.askolar.app`, internet permission, the site and sign-in library inside, no service worker).

**Not tested (no phone, no emulator, no real Supabase project here):**
- the app running on a real device or emulator, how the 89 scripts perform on a cheap phone, and the labs offline on a phone;
- real sign-in (email and password) through the app against a live project;
- **Google/OAuth sign-in:** the redirect would leave the app; it needs a deep link plus the Capacitor App plugin's `appUrlOpen`. Not built;
- **push notifications:** need a Firebase project (Android) and an Apple Developer account with APNs (iPhone); not built;
- camera/QR scanning, share sheet, biometric unlock: plugins not added yet;
- the iPhone project compiling (only on a Mac; the GitHub workflow tries it on a Mac runner);
- **notch, Dynamic Island and home bar:** the page runs edge to edge; `native.css` pads the top bar and the bottom bar with the system safe areas and the status bar colour follows the top bar. Checked only in a headless browser, not on a device (Android 15+ edge-to-edge behaviour is also unchecked);
- app icon and splash: still Capacitor's defaults; release signing and the stores.

Risks to weigh: App Store review (guideline 4.2, "minimum functionality") can reject a website in a wrapper, native features such as push and
camera are the usual answer; very cheap phones may run the heavier labs slowly; the site loads fonts from Google Fonts, which fall back
to system fonts when offline.

## Decision test for the trial
Switch to this as the main app if, on a real mid-range Android phone and an iPhone: sign-in works for a student, a teacher, a parent and a tutor;
a few labs and books open with and without internet; a push can be received; and it feels as fast as the website in Chrome/Safari.
Otherwise keep the Flutter app and treat this as a quick shell for the website.
