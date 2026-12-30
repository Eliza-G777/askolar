// What the website tells phones about the app: only public values, only when they are right.   node tests/tools/phone_app_test.mjs
import { readFileSync } from 'node:fs';
import links from '../../netlify/functions/app-links.mjs';
import settings from '../../netlify/functions/config.mjs';
import { ANDROID_ID, IPHONE_ID, appleLinks, assetLinks, publicFirebase } from '../../netlify/lib/phone-app.mjs';
import { fromFiles } from '../../tools/firebase-app.mjs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const fails = f => { try { f(); return ''; } catch (e) { return e.message; } };
const root = new URL('../../', import.meta.url), read = p => readFileSync(new URL(p, root), 'utf8');

const good = { projectId: 'askolar-app', senderId: '123456789012', android: { appId: '1:123456789012:android:abcdef0123456789', apiKey: 'AIzaSyA-1234567890_abcdefghij' }, ios: { appId: '1:123456789012:ios:abcdef0123456789', apiKey: 'AIzaSyB-1234567890_abcdefghij' } };
const get = async () => (await (await settings(new Request('https://x.example/api/config'))).json());

// Firebase values
delete process.env.FIREBASE_APP;
check(!('push' in await get()), 'no setting: the public settings are as before');
process.env.FIREBASE_APP = JSON.stringify({ ...good, private_key: 'SECRET', android: { ...good.android, extra: 'SECRET' } });
let c = await get();
check(JSON.stringify(c.push) === JSON.stringify(good), 'the public values are given to the app');
check(!JSON.stringify(c).includes('SECRET'), 'nothing else in the setting is ever published');
process.env.FIREBASE_APP = JSON.stringify({ type: 'service_account', project_id: 'x', private_key: '-----BEGIN' });
check(!('push' in await get()), 'the secret key pasted by mistake publishes nothing');
check(publicFirebase('not json') === null && publicFirebase('') === null && publicFirebase('[]') === null, 'nonsense counts as missing');
check(publicFirebase(JSON.stringify({ ...good, senderId: '999999999999' })) === null, 'an app of another project is refused');
check(!('ios' in publicFirebase(JSON.stringify({ ...good, ios: undefined }))), 'Android alone is fine');

// The helper that reads Firebase's two files
const g = JSON.stringify({ project_info: { project_number: '123456789012', project_id: 'askolar-app' }, client: [{ client_info: { mobilesdk_app_id: good.android.appId, android_client_info: { package_name: ANDROID_ID } }, api_key: [{ current_key: good.android.apiKey }] }] });
const plist = `<plist><dict><key>API_KEY</key>\n<string>${good.ios.apiKey}</string><key>GCM_SENDER_ID</key><string>123456789012</string><key>BUNDLE_ID</key><string>${IPHONE_ID}</string><key>PROJECT_ID</key><string>askolar-app</string><key>GOOGLE_APP_ID</key><string>${good.ios.appId}</string></dict></plist>`;
check(fromFiles([g, plist]) === JSON.stringify(good) && JSON.stringify(JSON.parse(fromFiles([plist, g])).android) === JSON.stringify(good.android), 'both files make the setting, in either order');
check(/secret service-account key/.test(fails(() => fromFiles(['{"private_key":"x"}']))), 'the secret key file is refused, and says where it belongs');
check(/not for et\.askolar/.test(fails(() => fromFiles([g.replace(ANDROID_ID, 'com.other')]))), 'a file for another app is refused');
check(/different Firebase projects/.test(fails(() => fromFiles([g, plist.replace('askolar-app', 'other-app')]))), 'files of two projects are refused');

// The link files
const ask = async p => { const r = await links(new Request('https://x.example/.well-known/' + p)); return { status: r.status, type: r.headers.get('content-type'), body: await r.json() }; };
delete process.env.ANDROID_CERT_SHA256; delete process.env.APPLE_TEAM_ID;
check((await ask('assetlinks.json')).status === 404 && (await ask('apple-app-site-association')).status === 404, 'no signing details: 404, never a made-up file');
const fp = Array.from({ length: 32 }, (_, i) => i.toString(16).padStart(2, '0')).join(':');
process.env.ANDROID_CERT_SHA256 = `${fp}, wrong, ${fp.toUpperCase()}`; process.env.APPLE_TEAM_ID = 'ab12cd34ef';
let a = await ask('assetlinks.json');
check(a.status === 200 && a.type === 'application/json' && a.body[0].target.package_name === ANDROID_ID && a.body[0].target.sha256_cert_fingerprints.join() === fp.toUpperCase(), 'Android: the right app and only real fingerprints');
a = await ask('apple-app-site-association');
check(a.status === 200 && a.body.applinks.details[0].appIDs[0] === `AB12CD34EF.${IPHONE_ID}`, 'iPhone: the right app');
check(assetLinks('') === null && appleLinks('TEAM') === null, 'wrong details count as missing');

// Apple's rule: the first component that fits decides. A small copy of its matching, to try real addresses.
const wild = (pat, s) => new RegExp('^' + pat.replace(/[.+^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*').replace(/\?/g, '.') + '$').test(s);
const opens = url => { const u = new URL(url); for (const r of appleLinks('AB12CD34EF').applinks.details[0].components) {
  if (r['/'] && !wild(r['/'], u.pathname)) continue; if (r['#'] && !wild(r['#'], u.hash.slice(1))) continue;
  if (r['?'] && !Object.entries(r['?']).every(([k, v]) => u.searchParams.has(k) && wild(v, u.searchParams.get(k)))) continue;
  return !r.exclude; } return false; };
const s = 'https://supademy.netlify.app';
check(['/#my/learn', '/#competition/1', '/c/12', '/t/abebe', '/k/1', '/s/a-school', '/v/ABC'].every(p => opens(s + p)), 'our pages and shared cards open the app');
check(['/', '/#access_token=x&type=recovery', '/#error=denied&error_code=403', '/?code=abc#login', '/api/config', '/c/', '/assets/x.js'].every(p => !opens(s + p)), 'signing in with Google, email links and files stay in the browser');

// The names agree with the two phone projects, and the app asks for the same addresses.
check(read('apps/mobile/android/app/build.gradle.kts').includes(`applicationId = "${ANDROID_ID}"`) && read('apps/mobile/ios/Runner.xcodeproj/project.pbxproj').includes(`PRODUCT_BUNDLE_IDENTIFIER = ${IPHONE_ID};`), 'the app names match the phone projects');
const manifest = read('apps/mobile/android/app/src/main/AndroidManifest.xml');
check(['c', 't', 'k', 's', 'v'].every(x => manifest.includes(`android:pathPrefix="/${x}/"`)) && read('apps/mobile/ios/Runner/Runner.entitlements').includes('applinks:supademy.netlify.app'), 'both phones ask for these links');
console.log(failed ? `${failed} failed` : 'All passed'); process.exit(failed ? 1 : 0);
