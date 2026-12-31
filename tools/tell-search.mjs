// Tells Bing, and the other search engines that share IndexNow, which pages of the LIVE site are new or changed. Google does not take part.
//   node tools/tell-search.mjs          shows what would be sent
//   node tools/tell-search.mjs --send   sends every address in the live sitemap
//   node tools/tell-search.mjs --send /labs/ohms-law/ /books/   sends only these
// Run it after a publish that adds or changes public pages, not every day. Only public addresses are sent.
import { SITE, INDEXNOW } from '../netlify/lib/site.mjs';
const args = process.argv.slice(2), send = args.includes('--send'), only = args.filter(a => a.startsWith('/'));
const get = async p => { const r = await fetch(SITE + p); if (!r.ok) throw new Error(`${p} answers ${r.status}`); return r.text(); };
const stop = m => { console.error(m); process.exit(1); };
if (await get('/indexnow.txt').then(t => t.trim(), e => e.message) !== INDEXNOW) stop('The live site does not hold this key at /indexnow.txt yet: publish first.');
const all = [...(await get('/sitemap.xml') + await get('/sitemap-live.xml').catch(() => '')).matchAll(/<loc>([^<]+)<\/loc>/g)].map(m => m[1]);
const urls = only.length ? only.map(p => SITE + p) : all, odd = urls.filter(u => !all.includes(u));
if (odd.length) stop('Not in the live sitemap: ' + odd.join(' '));
console.log(`${urls.length} addresses, from ${urls[0]} to ${urls[urls.length - 1]}`);
if (!send) { console.log('Nothing was sent. Add --send to send them.'); process.exit(0); }
const res = await fetch('https://www.bing.com/indexnow', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=utf-8' },
  body: JSON.stringify({ host: new URL(SITE).host, key: INDEXNOW, keyLocation: SITE + '/indexnow.txt', urlList: urls }) });
// Bing's own address: it passes the message on to the others, and api.indexnow.org could not be reached from the owner's network.
// 200: taken. 202: taken, the key is still to be read back.
console.log(res.status, res.ok ? 'taken' : 'refused: ' + (await res.text()).slice(0, 300)); if (!res.ok) process.exitCode = 1;
