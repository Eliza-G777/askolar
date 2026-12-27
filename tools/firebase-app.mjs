// Makes the one line that switches phone alerts on: the public Firebase values, for the FIREBASE_APP setting in Netlify.
//   node tools/firebase-app.mjs google-services.json GoogleService-Info.plist
// Give one file or both, in any order. It reads the files and prints; nothing is sent or saved. Keep both files out of the repository all the same.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { ANDROID_ID, IPHONE_ID, publicFirebase } from '../netlify/lib/phone-app.mjs';

export function fromFiles(texts) {
  const out = {};
  for (const text of texts) {
    if (/"private_key"/.test(text)) throw new Error('This is the secret service-account key, not an app file. It belongs only in Supabase (see backend/supabase/functions/send-push/README.md).');
    let project, sender, kind, app;
    if (text.trimStart().startsWith('{')) {
      const j = JSON.parse(text), c = (j.client || []).find(x => x.client_info?.android_client_info?.package_name === ANDROID_ID);
      if (!c) throw new Error(`The Android file is not for ${ANDROID_ID}. In Firebase, add an Android app with exactly that package name.`);
      [project, sender, kind] = [j.project_info.project_id, j.project_info.project_number, 'android'];
      app = { appId: c.client_info.mobilesdk_app_id, apiKey: c.api_key[0].current_key };
    } else {
      const v = k => new RegExp(`<key>${k}</key>\\s*<string>([^<]*)</string>`).exec(text)?.[1];
      if (v('BUNDLE_ID') !== IPHONE_ID) throw new Error(`The iPhone file is not for ${IPHONE_ID}. In Firebase, add an Apple app with exactly that bundle ID.`);
      [project, sender, kind] = [v('PROJECT_ID'), v('GCM_SENDER_ID'), 'ios'];
      app = { appId: v('GOOGLE_APP_ID'), apiKey: v('API_KEY') };
    }
    if (out.projectId && out.projectId !== project) throw new Error('The two files are from different Firebase projects.');
    Object.assign(out, { projectId: project, senderId: String(sender), [kind]: app });
  }
  const ok = publicFirebase(JSON.stringify(out));
  if (!ok || Object.keys(out).length !== Object.keys(ok).length) throw new Error('These files do not hold the values I expect. Download them again from Firebase.');
  return JSON.stringify(ok);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = process.argv.slice(2);
  if (!files.length) { console.error('Usage: node tools/firebase-app.mjs google-services.json GoogleService-Info.plist'); process.exit(2); }
  try { console.log(fromFiles(files.map(f => readFileSync(f, 'utf8')))); } catch (e) { console.error(e.message); process.exit(1); }
}
