// What the website tells phones about the Supademy app. Everything here is public by nature: Firebase's app values are inside every copy of an
// app, and the two link files are read by Apple and Google. Anything that is not exactly the expected shape is left out, so a private key
// pasted by mistake can never be published.
export const ANDROID_ID = 'com.supademy.app', IPHONE_ID = 'com.supademy.app';

/** The four public Firebase values for each kind of phone, from the text of the FIREBASE_APP setting (made by tools/firebase-app.mjs). Null when unusable. */
export function publicFirebase(text) {
  let j; try { j = JSON.parse(String(text || '')); } catch { return null; }
  if (!j || typeof j !== 'object') return null;
  const projectId = String(j.projectId || ''), senderId = String(j.senderId || '');
  if (!/^[a-z0-9-]{4,40}$/.test(projectId) || !/^\d{6,20}$/.test(senderId)) return null;
  const phone = (p, kind) => {
    const appId = String((p && p.appId) || ''), apiKey = String((p && p.apiKey) || '');
    return new RegExp(`^1:${senderId}:${kind}:[0-9a-f]{8,64}$`).test(appId) && /^[A-Za-z0-9_-]{20,80}$/.test(apiKey) ? { appId, apiKey } : null;
  };
  const android = phone(j.android, 'android'), ios = phone(j.ios, 'ios');
  return android || ios ? { projectId, senderId, ...(android && { android }), ...(ios && { ios }) } : null;
}

/** Android: which signing keys may open our links. Google Play signs with its own key, so there are usually two, separated by commas. */
export function assetLinks(fingerprints) {
  const keys = String(fingerprints || '').toUpperCase().split(/[\s,]+/).filter(k => /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(k));
  return keys.length ? [{ relation: ['delegate_permission/common.handle_all_urls', 'delegate_permission/common.get_login_creds'], target: { namespace: 'android_app', package_name: ANDROID_ID, sha256_cert_fingerprints: [...new Set(keys)] } }] : null;
}

/** iPhone: which of our addresses open the app. The first rule that fits wins, so what must stay in the browser (coming back from Google or an email link) is first. */
export function appleLinks(teamId) {
  const team = String(teamId || '').trim().toUpperCase();
  if (!/^[A-Z0-9]{10}$/.test(team)) return null;
  const app = `${team}.${IPHONE_ID}`;
  return {
    applinks: { details: [{ appIDs: [app], components: [
      { '/': '/', '#': '*access_token=*', exclude: true }, { '/': '/', '#': '*error*=*', exclude: true }, { '/': '/', '?': { code: '?*' }, exclude: true },
      { '/': '/', '#': '?*' }, { '/': '/app/?*' },
      ...['c', 't', 'k', 's', 'v'].map(x => ({ '/': `/${x}/?*` })),
    ] }] },
    webcredentials: { apps: [app] },
  };
}
