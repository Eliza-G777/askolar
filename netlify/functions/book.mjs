// The book reader's page source: passes on a book's PDF, one part at a time, from the publisher's own address.
// A browser may not read a PDF from another website, so the reader (assets/js/space/reader.js) asks here.
//
// GET /api/book?id=<book id>&part=<0, 1, 2 …>[&v=<tag of the link>]   → up to 512 KB of the PDF; X-Book-Size is the whole size
//
// Only the books in the library can be read this way: the address comes from the database (a link an Askolar admin set or approved),
// never from the request, so this is not an open relay. Nothing is stored here; the network keeps a part for a day.
// Needs: SUPABASE_URL and SUPABASE_ANON_KEY (the public key: the row rules decide which books exist for a visitor).
import dns from 'node:dns/promises';
import { isIP } from 'node:net';
import { logError } from '../lib/report.mjs';

export const PART = 524288, BIGGEST = 300 * 1024 * 1024;
const normUrl = u => { const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(String(u || '')); return m ? `https://${m[1].toLowerCase()}.supabase.co` : String(u || '').trim().replace(/\/+$/, ''); };
const no = (status, error) => new Response(JSON.stringify({ error }), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
class Refused extends Error { constructor(status, message) { super(message); this.status = status; } }

// the same short tag as in reader.js: a changed link is a new address, so an old copy is never shown for it
export const tag = s => { let h = 5381; for (const c of String(s)) h = (h * 33 ^ c.codePointAt(0)) >>> 0; return h.toString(36); };

// Links people copy from a file service open a page about the file; this is the address of the file itself.
export const direct = link => {
  const u = new URL(link), drive = /^(drive|docs)\.google\.com$/.test(u.hostname) && (/\/file\/d\/([\w-]{10,})/.exec(u.pathname) || [, u.searchParams.get('id')])[1];
  if (drive) return `https://drive.usercontent.google.com/download?id=${encodeURIComponent(drive)}&export=download&confirm=t`;
  if (/(^|\.)dropbox\.com$/.test(u.hostname)) { u.searchParams.delete('raw'); u.searchParams.set('dl', '1'); return u.href; }
  return u.href;
};

// never an address inside a network: only public https websites
const inside = ip => /^(0|10|127)\.|^169\.254\.|^192\.168\.|^172\.(1[6-9]|2\d|3[01])\.|^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.|^(22[4-9]|2[3-5]\d)\.|^::|^f[cdef]/i.test(ip);
async function open(link, headers, hops = 0) {
  const u = new URL(link);
  if (u.protocol !== 'https:' || u.port || u.username || isIP(u.hostname.replace(/^\[|\]$/g, '')) || !u.hostname.includes('.')) throw new Refused(422, 'This book’s link cannot be used in the reader. It must be an ordinary https address.');
  let ips; try { ips = await dns.lookup(u.hostname, { all: true }); } catch { throw new Refused(502, 'The publisher’s website did not answer. Try again later.'); }
  if (!ips.length || ips.some(a => inside(a.address))) throw new Refused(422, 'This book’s link cannot be used in the reader. It must be an ordinary https address.');
  let r; try { r = await fetch(u, { headers, redirect: 'manual', signal: AbortSignal.timeout(20000) }); } catch { throw new Refused(502, 'The publisher’s website did not answer. Try again later.'); }
  if (r.status >= 300 && r.status < 400 && r.headers.get('location')) {
    if (hops > 4) throw new Refused(502, 'The publisher’s website did not answer. Try again later.');
    if (r.body) r.body.cancel().catch(() => {});
    return open(new URL(r.headers.get('location'), u).href, headers, hops + 1);
  }
  return r;
}

// bytes from..to of the file, even from a website that can only send the whole of it
async function piece(link, from) {
  const r = await open(link, { Range: `bytes=${from}-${from + PART - 1}`, 'Accept-Encoding': 'identity', Accept: 'application/pdf,*/*' });
  if (r.status === 416) throw new Refused(416, 'There is no such part of this book.');
  if (r.status === 206) {
    const m = /^bytes (\d+)-(\d+)\/(\d+)$/.exec(r.headers.get('content-range') || '');
    if (!m || +m[1] !== from) throw new Refused(502, 'The publisher’s website did not send the book properly.');
    if (+m[3] > BIGGEST) throw new Refused(413, 'This book is too large for the reader (more than 300 MB).');
    return { bytes: await take(r, 0), size: +m[3] };
  }
  if (r.status !== 200) throw new Refused(502, `The publisher’s website answered “${r.status}” for this book. The link may have changed.`);
  const size = +(r.headers.get('content-length') || 0);
  if (size > BIGGEST) throw new Refused(413, 'This book is too large for the reader (more than 300 MB).');
  if (/text\/html/i.test(r.headers.get('content-type') || '')) throw new Refused(415, 'The link opens a web page, not a PDF. Use the address of the PDF file itself.');
  if (size) return { bytes: await take(r, from), size };
  const all = await take(r, 0, 40 * 1024 * 1024);   // a website that does not say how long the file is
  if (from >= all.length) throw new Refused(416, 'There is no such part of this book.');
  return { bytes: all.subarray(from, from + PART), size: all.length };
}
async function take(r, skip, most = PART) {
  const out = []; let seen = 0, got = 0;
  for await (const c of r.body) {
    const a = c.subarray(Math.max(0, Math.min(c.length, skip - seen))); seen += c.length;
    if (a.length) { const b = a.subarray(0, most - got); out.push(b); got += b.length; }
    if (got >= most) break;
  }
  return Buffer.concat(out);
}

async function bookLink(id) {
  const base = normUrl(process.env.SUPABASE_URL), key = (process.env.SUPABASE_ANON_KEY || '').trim();
  if (!base || !key) throw new Refused(503, 'The library is not connected yet.');
  const ask = cols => fetch(`${base}/rest/v1/library_books?select=${cols}&id=eq.${encodeURIComponent(id)}&published=is.true&limit=1`, { headers: { apikey: key, Authorization: `Bearer ${key}` }, signal: AbortSignal.timeout(8000) });
  let r = await ask('url,read_url'); if (r.status === 400) r = await ask('url');   // before the reader's migration there is no read_url
  if (!r.ok) throw new Refused(502, 'The library did not answer. Try again in a minute.');
  const row = (await r.json())[0]; if (!row) throw new Refused(404, 'That book is not in the library.');
  if (row.read_url) return row.read_url;
  if (/\.pdf($|[?#])/i.test(row.url || '')) return row.url;
  throw new Refused(409, 'This book has no PDF link yet.');
}

export default async req => {
  try {
    if (req.method !== 'GET') return no(405, 'Use GET');
    const q = new URL(req.url).searchParams, id = q.get('id') || '', part = q.get('part') || '0';
    if (!/^[a-z0-9-]{1,80}$/.test(id) || !/^\d{1,3}$/.test(part)) return no(400, 'Bad request');
    const link = await bookLink(id), { bytes, size } = await piece(direct(link), +part * PART);
    if (part === '0' && !bytes.subarray(0, 1024).includes('%PDF-')) return no(415, 'The link opens a web page, not a PDF. Use the address of the PDF file itself.');
    const keep = q.get('v') === tag(link);
    return new Response(bytes, { headers: {
      'Content-Type': 'application/octet-stream', 'X-Book-Size': String(size), 'X-Content-Type-Options': 'nosniff',
      'Cache-Control': keep ? 'public, max-age=86400' : 'no-store',
      ...(keep ? { 'Netlify-CDN-Cache-Control': 'public, durable, max-age=86400', 'Netlify-Vary': 'query=id|part|v' } : {})
    } });
  } catch (e) {
    if (e instanceof Refused) return no(e.status, e.message);
    logError('book', e); return no(502, 'The book could not be fetched. Try again in a minute.');
  }
};

// a whole class behind one school address reads at the same time, so the limit is generous
export const config = { path: '/api/book', rateLimit: { windowLimit: 900, windowSize: 60, aggregateBy: ['ip', 'domain'] } };
