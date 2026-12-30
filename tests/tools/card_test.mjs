// The preview cards for shared links: what they carry, what they never carry, and that they still lead somewhere.   node tests/tools/card_test.mjs
import card from '../../netlify/functions/card.mjs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const asked = [];
let answer = null, broken = false;
globalThis.fetch = async (url, init = {}) => {
  asked.push({ url: String(url), init });
  if (broken) throw new Error('no network');
  return new Response(JSON.stringify(answer), { status: 200 });
};
const get = async path => { const r = await card(new Request('https://askolar.example' + path)); return { status: r.status, type: r.headers.get('content-type'), html: await r.text() }; };
const id = '123e4567-e89b-12d3-a456-426614174000';

delete process.env.SUPABASE_URL; delete process.env.SUPABASE_ANON_KEY;
let r = await get('/c/' + id);
check(r.status === 200 && r.type.startsWith('text/html') && asked.length === 0, 'with no settings: a plain card, and nothing is asked');
check(r.html.includes(`href="/#competition/${id}"`), 'it still leads to the competition');

process.env.SUPABASE_URL = 'https://abc.supabase.co/'; process.env.SUPABASE_ANON_KEY = 'public-key';
answer = [{ title: 'Schools Cup <2026> "final"', summary: 'Build something.\n  Share a link.', banner_url: '/assets/img/arena-cup.svg' }];
r = await get('/c/' + id);
check(asked.length === 1 && asked[0].url === `https://abc.supabase.co/rest/v1/competitions?select=title,summary,banner_url&limit=1&id=eq.${id}`, 'it asks for three public columns of that one competition');
check(asked[0].init.headers.apikey === 'public-key' && asked[0].init.headers.Authorization === 'Bearer public-key', 'with the public key only');
check(r.html.includes('og:title" content="Schools Cup &lt;2026&gt; &quot;final&quot;"'), 'the title is escaped');
check(r.html.includes('content="Build something. Share a link."'), 'the summary is one line');
check(r.html.includes('og:image" content="https://askolar.example/assets/icons/icon-512.png"'), 'an SVG banner is replaced by the icon');

answer = []; r = await get('/c/' + id);
check(r.html.includes('A competition on Supademy'), 'a draft or a school-only competition shows nothing about itself');

asked.length = 0;
for (const bad of ['/c/%E0%A4%A', '/c/nonsense', '/c/' + id + '%22%3E%3Cscript%3E', '/c/', '/v/a', '/v/%3Cscript%3E']) {
  const x = await get(bad);
  check(x.status === 200 && !x.html.includes('<script>alert') && !/href="[^"]*[<>]/.test(x.html), 'a bad address gives a plain card: ' + bad);
}
check(asked.length === 0, 'and asks the database nothing');

answer = { valid: true, full_name: 'Liya Tesfaye', subject_name: 'Physics', title: 'Demo Maths Open', code: 'BRS-DEMO-1' };
r = await get('/v/BRS-DEMO-1');
check(asked.at(-1).url === 'https://abc.supabase.co/rest/v1/rpc/verify_certificate' && JSON.parse(asked.at(-1).init.body).p_code === 'BRS-DEMO-1', 'a certificate is checked through the public function');
check(r.html.includes('Certificate: Demo Maths Open') && !r.html.includes('Liya') && !r.html.includes('Tesfaye'), 'its card never carries the holder\'s name');
check(r.html.includes('href="/#verify-BRS-DEMO-1"'), 'it leads to the check page');

answer = { valid: false }; r = await get('/v/BRS-NOPE-99');
check(r.html.includes('Supademy certificate') && !r.html.includes('A real'), 'an unknown code claims nothing');

// a tutor: only what the public profile shows
asked.length = 0; answer = { full_name: 'Meseret Alemu', headline: 'Maths, grades 9 to 12', photo: 'data:image/png;base64,AAAA' };
r = await get('/t/meseret');
check(asked.length === 1 && asked[0].url === 'https://abc.supabase.co/rest/v1/rpc/tutor_page' && JSON.parse(asked[0].init.body).p_username === 'meseret', 'a tutor is asked for through the public function');
check(r.html.includes('og:title" content="Meseret Alemu, tutor on Supademy"') && r.html.includes('content="Maths, grades 9 to 12"') && r.html.includes('href="/#tutor/meseret"'), 'its card has the name and headline, and leads to the profile');
check(r.html.includes('/assets/icons/icon-512.png') && !r.html.includes('data:image'), 'a stored picture that chat apps cannot fetch is left out');
answer = null; r = await get('/t/nobody');
check(r.html.includes('A tutor on Supademy') && r.html.includes('href="/#tutor/nobody"'), 'an unlisted tutor shows nothing about themselves');

// a school: name, tagline and picture only
asked.length = 0; answer = [{ name: 'Tana Demo Secondary School', tagline: 'Learning by the lake', logo: 'https://example.org/logo.png', cover: '' }];
r = await get('/s/tana-demo');
check(asked[0].url === 'https://abc.supabase.co/rest/v1/schools?select=name,tagline,logo,cover&limit=1&status=eq.active&slug=eq.tana-demo', 'it asks for four public columns of that one open school');
check(r.html.includes('content="Learning by the lake"') && r.html.includes('og:image" content="https://example.org/logo.png"') && r.html.includes('href="/#s/tana-demo"'), 'its card has the tagline and picture, and leads to the school');

// a course: the title, the tutor's name and the description in plain words
asked.length = 0; answer = { id, title: 'Algebra from the start', tutor_name: 'Meseret Alemu', description: '## What you learn\n- **Equations** and [graphs](https://example.org/x)' };
r = await get('/k/' + id);
check(asked.length === 1 && asked[0].url === 'https://abc.supabase.co/rest/v1/rpc/tutor_course_page' && JSON.parse(asked[0].init.body).p_course === id, 'a course is asked for through the public function');
check(r.html.includes('og:title" content="Algebra from the start"') && r.html.includes('content="A course with Meseret Alemu. What you learn Equations and graphs"') && r.html.includes(`href="/#tutor-course/${id}"`), 'its card has the title, the tutor and plain words, and leads to the course');
answer = null; r = await get('/k/' + id);
check(r.html.includes('A course on Supademy') && r.html.includes(`href="/#tutor-course/${id}"`), 'a course a visitor may not see shows nothing about itself');

asked.length = 0;
for (const bad of ['/t/A', '/t/%3Cscript%3E', '/s/ab', '/s/Tana%20Demo', '/s/x--%22', '/k/12345', '/k/%3Cscript%3E']) {
  const x = await get(bad);
  check(x.status === 200 && !/href="[^"]*[<>]/.test(x.html) && !x.html.includes('<script>alert'), 'a bad address gives a plain card: ' + bad);
}
check(asked.length === 0, 'and asks the database nothing');

broken = true;
const quiet = console.error; console.error = () => {};
r = await get('/c/' + id);
console.error = quiet;
check(r.status === 200 && r.html.includes(`href="/#competition/${id}"`), 'if the database does not answer, the link still works');

console.log(failed ? `${failed} failed` : 'all passed');
process.exit(failed ? 1 : 0);
