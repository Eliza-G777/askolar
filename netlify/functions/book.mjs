// The book reader's page source: passes on a book's PDF, one part at a time, from the publisher's own address or from the library's own files.
// A browser may not read a PDF from another website, so the reader (assets/js/space/reader.js) asks here. An uploaded book comes this way too:
// a reader pays only for the pages they open, and only once.
//
// GET /api/book?id=<book id>&part=<0, 1, 2 …>[&v=<tag of the link or the file>]   → up to 512 KB of the PDF; X-Book-Size is the whole size
//
// Only the books in the library can be read this way: the address comes from the database (a link or a file a Supademy admin set or approved),
// never from the request, so this is not an open relay. Nothing is stored here; the network keeps a part for a day.
// Needs: SUPABASE_URL and SUPABASE_ANON_KEY (the public key: the row rules decide which books and files exist for a visitor).
import { logError } from '../lib/report.mjs';
import { PART, Refused, direct, mustBePdf, piece, tag } from '../lib/pdf-source.mjs';

const normUrl = u => { const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(String(u || '')); return m ? `https://${m[1].toLowerCase()}.supabase.co` : String(u || '').trim().replace(/\/+$/, ''); };
const no = (status, error) => new Response(JSON.stringify({ error }), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

// → { link, name, headers }: where the PDF is, what its tag is made from, and the public key when it is one of the library's own files
async function source(id) {
  const base = normUrl(process.env.SUPABASE_URL), key = (process.env.SUPABASE_ANON_KEY || '').trim();
  if (!base || !key) throw new Refused(503, 'The library is not connected yet.');
  const ask = cols => fetch(`${base}/rest/v1/library_books?select=${cols}&id=eq.${encodeURIComponent(id)}&published=is.true&limit=1`, { headers: { apikey: key, Authorization: `Bearer ${key}` }, signal: AbortSignal.timeout(8000) });
  let r; for (const cols of ['url,read_url,file_path', 'url,file_path', 'url']) { r = await ask(cols); if (r.status !== 400) break; }   // a database without the newest migrations has fewer columns
  if (!r.ok) throw new Refused(502, 'The library did not answer. Try again in a minute.');
  const row = (await r.json())[0]; if (!row) throw new Refused(404, 'That book is not in the library.');
  if (row.file_path) return { link: `${base}/storage/v1/object/authenticated/library-files/${row.file_path.split('/').map(encodeURIComponent).join('/')}`, name: row.file_path, headers: { apikey: key, Authorization: `Bearer ${key}` } };
  const link = row.read_url || (/\.pdf($|[?#])/i.test(row.url || '') ? row.url : ''); if (link) return { link: direct(link), name: link, headers: null };
  throw new Refused(409, 'This book has no PDF link yet.');
}

export default async req => {
  try {
    if (req.method !== 'GET') return no(405, 'Use GET');
    const q = new URL(req.url).searchParams, id = q.get('id') || '', part = q.get('part') || '0';
    if (!/^[a-z0-9-]{1,80}$/.test(id) || !/^\d{1,3}$/.test(part)) return no(400, 'Bad request');
    const { link, name, headers } = await source(id), { bytes, size } = await piece(link, +part * PART, { headers });
    if (part === '0') mustBePdf(bytes);
    const keep = q.get('v') === tag(name);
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
