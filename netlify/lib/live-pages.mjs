// The public pages whose words come from the database: a school (/<school>) and a competition (/compete/<id>).
// Everything is asked for with the public key, so the database's own rules decide what a visitor may read. On top of that, these pages never
// hold a person's name: no notices, no entrants, no winners. A demo, a school that is not on the list of schools, and a page with next to
// nothing written on it are not offered to search engines; they still open for people.
import { BRAND, SITE } from './site.mjs';
import { esc, frame } from './shell.mjs';
export const SCHOOL = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/;   // the database's rule for a school's address (also in functions/card.mjs)
export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ENOUGH = 200;   // characters somebody wrote themselves; under that a page says nothing a search could be about

// get: reads one setting. -> ask(path, body): the rows, or an error
export const asker = get => {
  const m = /^(https?:\/\/[^/\s]+)/i.exec(get('SUPABASE_URL')), key = get('SUPABASE_ANON_KEY');
  return m && key ? async (path, body) => {
    const res = await fetch(`${m[1]}/rest/v1/${path}`, { method: body ? 'POST' : 'GET', body: body ? JSON.stringify(body) : undefined, headers: { apikey: key, Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' }, signal: AbortSignal.timeout(2500) });
    if (!res.ok) throw new Error('the database answered ' + res.status);
    return res.json();
  } : null;
};

const words = s => String(s ?? '').replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/[*_`~]{1,3}(?=\S)|(?<=\S)[*_`~]{1,3}/g, '').replace(/[ \t]+/g, ' ').trim();   // light Markdown, as plain words
const lines = s => String(s ?? '').split(/\r?\n/).map(x => words(x.replace(/^\s*(#{1,6}|>|[-*+]|\d+[.)])\s+/, ''))).filter(Boolean);
const paras = s => lines(s).map(x => `<p>${esc(x)}</p>`).join('');
const short = (s, max) => { const t = String(s ?? '').replace(/\s+/g, ' ').trim(); return t.length > max ? t.slice(0, max - 1).replace(/\s+\S*$/, '').replace(/[\s,;:.]+$/, '') + '…' : t; };
const titled = (name, more = '') => { const end = ` · ${BRAND}`, room = 59 - end.length; return (more && (name + more).length <= room ? name + more : short(name, room)) + end; };
const facts = items => `<dl>${items.filter(x => x[1]).map(([b, t]) => `<dt>${b}</dt><dd>${t}</dd>`).join('')}</dl>`;
const long = (...parts) => parts.map(words).join(' ').trim().length >= ENOUGH;

/* ---------- A school ---------- */
export const SCHOOL_FIELDS = 'slug,name,name_am,tagline,about,city,region,country,address,phone,email,website,home,listed,is_demo,pages:school_pages(title,position)';
export const schoolCounts = s => !!s && s.listed !== false && !s.is_demo && long(s.tagline, s.about);
export const schoolPage = s => {
  const place = [...new Set([s.city, s.region, s.country].map(x => String(x || '').trim()).filter(Boolean))].join(', '), name = words(s.name);
  const says = short([words(s.tagline), ...lines(s.about)].filter(Boolean).join(' '), 157), pages = (s.pages || []).sort((a, b) => a.position - b.position).map(p => words(p.title)).filter(Boolean);
  const site = /^https:\/\/[^\s"'<>]+$/.test(s.website || '') ? s.website : '', joins = (s.home || {}).join !== false;
  const contact = [['Address', esc(s.address)], ['Phone', esc(s.phone)], ['Email', esc(s.email)], ['Website', site && `<a href="${esc(site)}" rel="nofollow noopener">${esc(site.replace(/^https:\/\//, ''))}</a>`]];
  return { path: '/' + s.slug, page: 's/' + s.slug, words: '', hidden: !schoolCounts(s), title: titled(name, s.city ? ', ' + words(s.city) : ''),
    description: says || short(`The page of ${name}${place ? ` in ${place}` : ''}: about the school, its calendar and how to join.`, 157), picture: 'assets/share/school.png', pictureText: `${BRAND}: Schools`,
    data: [{ '@type': 'EducationalOrganization', name, url: `${SITE}/${s.slug}`, ...(says ? { description: says } : {}), ...(place ? { address: { '@type': 'PostalAddress', ...(s.city ? { addressLocality: words(s.city) } : {}), ...(s.region ? { addressRegion: words(s.region) } : {}), ...(s.country ? { addressCountry: words(s.country) } : {}) } } : {}), ...(site ? { sameAs: site } : {}) }],
    body: frame(`<h1>${esc(name)}</h1>${s.name_am ? `<p lang="am">${esc(s.name_am)}</p>` : ''}${s.tagline ? `<p>${esc(words(s.tagline))}</p>` : ''}${place ? `<p>${esc(place)}</p>` : ''}`,
      `<h2>About the school</h2>${paras(s.about) || '<p>The school has not written about itself yet.</p>'}${pages.length ? `<h2>More from the school</h2><ul>${pages.map(t => `<li>${esc(t)}</li>`).join('')}</ul>` : ''}
${joins ? `<h2>How to join</h2><p>Students join with a class code from their teacher. Teachers ask to join the school.</p>` : ''}${contact.some(x => x[1]) ? `<h2>Contact</h2>${facts(contact)}` : ''}
<p><a href="/schools/">All schools on ${BRAND}</a></p>`) };
};

/* ---------- A competition ---------- */
const KIND = { quiz: 'Quiz, marked at once', project: 'Hackathon: you hand in a project and judges score it', lab: 'Lab challenge, done in a virtual lab' };
const day = t => { const d = new Date(t || NaN); return isNaN(d) ? '' : `${d.getUTCDate()} ${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][d.getUTCMonth()]} ${d.getUTCFullYear()}`; };
export const competitionCounts = (c, demo) => !!c && !demo && long(c.summary, c.rules ?? c.details);
// c: what the database's competition_public() answers a visitor. Its winners and boards are not used here.
export const competitionPage = (c, demo) => {
  const title = words(c.title), own = c.host && c.host.slug, host = own ? words(c.host.name) : BRAND, says = short(words(c.summary) || lines(c.rules).join(' '), 157);
  const from = day(c.starts_at), to = day(c.ends_at), teams = +c.team_max > 1, path = '/compete/' + c.id;
  const prizes = (c.prizes || []).map(z => [z.title, z.details].map(words).filter(Boolean).join(': ')).filter(Boolean);
  return { path, page: 'competition/' + c.id, words: '', hidden: !competitionCounts(c, demo), title: titled(title),
    description: says || short(`${title}: a competition${c.subject ? ' in ' + words(c.subject) : ''} on ${BRAND}${from ? `, from ${from} to ${to}` : ''}.`, 157), picture: 'assets/share/challenges.png', pictureText: `${BRAND}: Compete`,
    data: [{ '@type': 'Event', name: title, ...(says ? { description: says } : {}), url: SITE + path, startDate: c.starts_at, endDate: c.ends_at, eventAttendanceMode: 'https://schema.org/OnlineEventAttendanceMode', eventStatus: 'https://schema.org/EventScheduled', location: { '@type': 'VirtualLocation', url: SITE + path }, organizer: { '@type': 'Organization', name: host, url: SITE + (own ? '/' + c.host.slug : '/') } }],
    body: frame(`<h1>${esc(title)}</h1>${c.summary ? `<p>${esc(words(c.summary))}</p>` : ''}`,
      `<h2>About the competition</h2>${facts([['Subject', esc(words(c.subject)) || 'Any subject'], ['Kind', KIND[c.kind] || ''], ['Starts', from], ['Ends', to], ['Time to answer', +c.minutes ? `${+c.minutes} minutes` : ''], ['Teams', teams ? (+c.team_min === +c.team_max ? `${+c.team_max} people` : `${+c.team_min} to ${+c.team_max} people`) : 'You enter alone'], ['Who can enter', esc(words(c.eligibility))], ['Hosted by', own && SCHOOL.test(c.host.slug) ? `<a href="/${c.host.slug}">${esc(host)}</a>` : esc(host)]])}
${prizes.length || c.prize ? `<h2>Prizes</h2>${prizes.length ? `<ol>${prizes.map(x => `<li>${esc(x)}</li>`).join('')}</ol>` : `<p>${esc(words(c.prize))}</p>`}` : ''}${lines(c.rules).length ? `<h2>Rules</h2>${paras(c.rules)}` : ''}
${(c.rubric || []).length ? `<h2>How the judges mark it</h2><ul>${c.rubric.map(k => `<li>${esc(words(k.name))}: ${+k.points} points${k.details ? `. ${esc(words(k.details))}` : ''}</li>`).join('')}</ul>` : ''}
<h2>How to enter</h2><p>Make a free account or log in, then join from this page. Everybody enters once.</p><p><a href="/compete/">All competitions</a></p>`) };
};
