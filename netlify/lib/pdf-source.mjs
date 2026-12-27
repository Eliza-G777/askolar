// A PDF on somebody else's website, read safely: used by the book reader's relay (functions/book.mjs) and by the library desk's link test
// (functions/book-check.mjs). Only public https addresses, never one inside a network, and never more than was asked for.
import dns from 'node:dns/promises';
import { isIP } from 'node:net';

export const PART = 524288, BIGGEST = 300 * 1024 * 1024;
export class Refused extends Error { constructor(status, message) { super(message); this.status = status; } }

const NOT_PDF = 'The link opens a web page, not a PDF. Use the address of the PDF file itself.';
export const mustBePdf = bytes => { if (!bytes.subarray(0, 1024).includes('%PDF-')) throw new Refused(415, NOT_PDF); };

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
async function open(link, headers, until, hops = 0, key = null) {   // until: one time limit for the whole way, redirects and all   // key: headers for this one website, never passed on to another
  const u = new URL(link);
  if (u.protocol !== 'https:' || u.port || u.username || isIP(u.hostname.replace(/^\[|\]$/g, '')) || !u.hostname.includes('.')) throw new Refused(422, 'This book’s link cannot be used in the reader. It must be an ordinary https address.');
  let ips; try { ips = await Promise.race([dns.lookup(u.hostname, { all: true }), new Promise((_, no) => { if (until.aborted) no(until.reason); until.addEventListener('abort', () => no(until.reason), { once: true }); })]); } catch { throw new Refused(502, 'The publisher’s website did not answer. Try again later.'); }
  if (!ips.length || ips.some(a => inside(a.address))) throw new Refused(422, 'This book’s link cannot be used in the reader. It must be an ordinary https address.');
  let r; try { r = await fetch(u, { headers: { ...headers, ...(key && u.host === key.host ? key.headers : {}) }, redirect: 'manual', signal: until }); } catch { throw new Refused(502, 'The publisher’s website did not answer. Try again later.'); }
  if (r.status >= 300 && r.status < 400 && r.headers.get('location')) {
    if (hops > 4) throw new Refused(502, 'The publisher’s website did not answer. Try again later.');
    if (r.body) r.body.cancel().catch(() => {});
    return open(new URL(r.headers.get('location'), u).href, headers, until, hops + 1, key);
  }
  return r;
}

// bytes from..to of the file, even from a website that can only send the whole of it
export async function piece(link, from, { length = PART, wait = 20000, headers = null } = {}) {
  const r = await open(link, { Range: `bytes=${from}-${from + length - 1}`, 'Accept-Encoding': 'identity', Accept: 'application/pdf,*/*' }, AbortSignal.timeout(wait), 0, headers && { host: new URL(link).host, headers });
  if (r.status === 416) throw new Refused(416, 'There is no such part of this book.');
  if (r.status === 206) {
    const m = /^bytes (\d+)-(\d+)\/(\d+)$/.exec(r.headers.get('content-range') || '');
    if (!m || +m[1] !== from) throw new Refused(502, 'The publisher’s website did not send the book properly.');
    if (+m[3] > BIGGEST) throw new Refused(413, 'This book is too large for the reader (more than 300 MB).');
    return { bytes: await take(r, 0, length), size: +m[3], whole: false };
  }
  if (r.status !== 200) throw new Refused(502, `The publisher’s website answered “${r.status}” for this book. The link may have changed.`);
  const size = +(r.headers.get('content-length') || 0);
  if (size > BIGGEST) throw new Refused(413, 'This book is too large for the reader (more than 300 MB).');
  if (/text\/html/i.test(r.headers.get('content-type') || '')) throw new Refused(415, NOT_PDF);
  if (size) return { bytes: await take(r, from, length), size, whole: true };
  const all = await take(r, 0, 40 * 1024 * 1024);   // a website that does not say how long the file is
  if (from >= all.length) throw new Refused(416, 'There is no such part of this book.');
  return { bytes: all.subarray(from, from + length), size: all.length, whole: true };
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

// Can this link be read, and how large is it? "whole": the website cannot send a part, so each part of the book costs it the whole file.
export async function look(link) {
  const { bytes, size, whole } = await piece(direct(link), 0, { length: 1024 });
  mustBePdf(bytes); return { size, whole };
}
