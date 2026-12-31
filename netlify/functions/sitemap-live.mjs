// GET /sitemap-live.xml: the schools and competitions a search engine may list. They come from the database, so they cannot be in sitemap.xml,
// which the build writes. The same rules decide here and on the pages themselves (netlify/lib/live-pages.mjs).
import { SITE } from '../lib/site.mjs';
import { esc } from '../lib/shell.mjs';
import { SCHOOL, UUID, asker, schoolCounts, competitionCounts } from '../lib/live-pages.mjs';
import { logError } from '../lib/report.mjs';

export default async () => {
  try {
    const ask = asker(k => String(process.env[k] || '').trim()); if (!ask) throw new Error('no settings');
    const [schools, comps] = await Promise.all([
      ask('schools?select=slug,tagline,about,listed,is_demo,updated_at&status=eq.active&listed=is.true&is_demo=is.false&order=slug&limit=5000'),
      ask('competitions?select=id,summary,details,school_id,host:schools!school_id(is_demo)&visibility=eq.public&status=neq.draft&order=starts_at.desc&limit=5000')]);
    const urls = [...schools.filter(s => SCHOOL.test(s.slug) && schoolCounts(s)).map(s => ['/' + s.slug, s.updated_at]),
      ...comps.filter(c => UUID.test(c.id) && competitionCounts(c, !!c.school_id && (!c.host || c.host.is_demo))).map(c => ['/compete/' + c.id])];
    return new Response(`<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.map(([p, at]) => `  <url><loc>${esc(SITE + p)}</loc>${/^\d{4}-\d\d-\d\d/.test(at || '') ? `<lastmod>${at.slice(0, 10)}</lastmod>` : ''}</url>\n`).join('')}</urlset>\n`,
      { headers: { 'Content-Type': 'application/xml; charset=utf-8', 'Cache-Control': 'public, max-age=3600' } });
  } catch (e) {   // "try again later": an empty list would tell a search engine that the schools are gone
    logError('sitemap-live', e);
    return new Response('Try again later', { status: 503, headers: { 'Retry-After': '3600', 'Cache-Control': 'no-store' } });
  }
};

export const config = { path: '/sitemap-live.xml' };
