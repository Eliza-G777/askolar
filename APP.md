# Brana STEM as a phone and desktop app

Brana STEM is a **Progressive Web App (PWA)**. The same website installs as an app on Android, iPhone/iPad, Windows, Mac, Linux and Chromebook. There is nothing extra to build or upload: the app is the website.

What the app does:
- It gets its own icon and opens in its own window, with no browser address bar.
- Labs, simulations and the Python editor keep working **without internet** after a first visit.
- Updates arrive automatically. When a new version is ready, a bar says **"A new version is ready — Update now"**.
- Logins, classes, exams, certificates and the AI tutor still need the internet.

Students and teachers use their normal Brana STEM username and password in the app.

---

## 1. Install it yourself (everyone)

Open the site (for example `https://dangila-stem.netlify.app`) and:

| Device | How |
|---|---|
| **Android** | Chrome → **Install** button in the site header, or menu **⋮ → Install app / Add to Home screen** |
| **iPhone / iPad** | Safari → **Share ⬆︎ → Add to Home Screen → Add** |
| **Windows / Mac / Linux / Chromebook** | Chrome or Edge → the install icon **⊕** at the right of the address bar (or the **Install** button in the header) |

The page **Get the app** (`/#app`, linked in the footer) shows these steps to students.

---

## 2. Put it in the app stores (optional)

You do not need the stores: installing from the website works everywhere. If you want Brana STEM to appear in **Google Play** or the **Microsoft Store**, use the free tool **PWABuilder** (made by Microsoft):

1. Go to **https://www.pwabuilder.com** and enter your site address.
2. It checks the app. Brana STEM already has everything it needs: a manifest, icons and offline support.
3. Click **Package for stores**:
   - **Android (Google Play):** download the package. PWABuilder gives you a file called `assetlinks.json`. Put it in this project at `.well-known/assetlinks.json`, commit, and let Netlify publish. This proves the app and the website belong together. Then upload the `.aab` file in the Google Play Console. A Google Play developer account costs a one-time fee of US$25.
   - **Windows (Microsoft Store):** download the package and upload it in Microsoft Partner Center. Accounts for individuals are free.
   - **iOS (App Store):** PWABuilder can make an Xcode project, but you need a Mac and an Apple Developer account (US$99/year). Installing from Safari (above) is free and works the same way.
4. **Desktop without a store:** Chrome/Edge install (section 1) already gives a real desktop app with a Start menu or Dock icon.

Store packages open the live website inside, so every update you publish on Netlify reaches the store apps too. You don't need to upload a new store version for normal changes.

---

## 3. For whoever edits the code

- `apps/web/manifest.webmanifest`: the app name, colours, icons and shortcuts (long-press the app icon for Classes, Physics, Code and AI).
- `apps/web/assets/icons/`: app icons. `logo.svg` is the logo; the PNGs are made from it.
- `apps/web/sw.template.js`: the offline helper. **Do not edit `apps/web/sw.js` directly.** After adding or changing files, run:

  ```
  python3 tools/build.py
  ```

  This updates the list of files kept offline and the version number, so installed apps fetch the new version. If you forget, updates still arrive (the app always tries the internet first); only the offline copy of new files may be missing until the student opens them once.
- `apps/web/assets/js/pwa.js`: the Install button, the phone bottom menu, the offline and update bars, and the `#app` page.
- Never saved offline: `/api/*`, Supabase (logins and data) and the AI tutor.
