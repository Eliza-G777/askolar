// The AI review of a tutor applicant's voice sample (netlify/functions/tutor.mjs, mode "recruit") with a pretend Supabase and a pretend Gemini:
// who may ask, that it is always Gemini (the only provider here that reads sound), and that it never sends a score, rank or verdict back.
//   node tests/tools/tutor_recruit_test.mjs
import { register } from 'node:module';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const fake = 'export class GoogleGenAI { models = { generateContent: async o => { globalThis.sent.push(o); return { text: Array.isArray(globalThis.says) ? globalThis.says.shift() : globalThis.says }; } } }';
register('data:text/javascript,' + encodeURIComponent(`export const resolve = (s, c, n) => s === '@google/genai' ? { url: ${JSON.stringify('data:text/javascript,' + encodeURIComponent(fake))}, shortCircuit: true } : n(s, c);`));
Object.assign(process.env, { SUPABASE_URL: 'https://abc.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'test', GEMINI_API_KEY: 'test' });
for (const k of ['ANTHROPIC_API_KEY', 'ANTHROPIC_BASE_URL', 'OPENAI_API_KEY', 'OPENAI_BASE_URL']) delete process.env[k];
globalThis.sent = []; globalThis.says = '{}'; let role = 'tutor', taken = 0, privacy = 404;
globalThis.fetch = async (u, o = {}) => { u = String(u); const say = (x, status = 200) => new Response(JSON.stringify(x), { status, headers: { 'content-type': 'application/json' } });
  if (u.includes('/auth/v1/user')) return say({ id: 'u1' });
  if (u.includes('/rpc/ai_take')) { taken++; return say({ allowed: true, used: taken, limit: 20 }); }
  if (u.includes('/rpc/privacy_of')) { if (JSON.parse(o.body).p_person !== 'u1') return say({}, 500); return typeof privacy === 'number' ? say({ code: 'PGRST202' }, privacy) : say([privacy]); }
  if (u.includes('/ai_usage')) return say([{ count: 1 }]);
  if (u.includes('app_settings?key=eq.ai&')) return say([{ value: { enabled: true, student_daily: 20, teacher_daily: 90 } }]);
  if (u.includes('/profiles')) return say([{ id: 'u1', full_name: 'Secret Name', role, grade: '' }]);
  return say([]); };
const { default: tutor } = await import('../../netlify/functions/tutor.mjs');
const ask = async body => { sent = []; const r = await tutor(new Request('https://x.example/api/tutor', { method: 'POST', headers: { authorization: 'Bearer x' }, body: JSON.stringify(body) })); return { status: r.status, ...await r.json() }; };

const AUDIO = 'data:audio/webm;base64,AAAA';
const POINTS = ['Said the spoken code clearly, at any point', 'Introduced the topic in a way a new student could follow', 'Checked what the learner already knew before teaching',
  'Gave at least one clear, worked example', 'Invited a question, or checked the learner had understood', 'Said they would involve a parent or guardian, where that fits the situation described',
  'Said they would tell the Supademy team about a safety concern', 'Did not suggest meeting a child alone, privately, or outside arrangements a parent agreed to'];
const make = o => ask({ mode: 'recruit', audio: AUDIO, code: '483920', safety: 'I would tell a parent and the Supademy team right away.', ...o });

// who may ask
for (const r of ['tutor', 'admin']) { role = r; says = JSON.stringify({ transcript: 'Hello class.', points: [] }); check((await make()).status === 200, `a ${r} can send a sample for review`); }
for (const r of ['student', 'teacher', 'parent']) { role = r; check((await make()).status === 403 && !sent.length, `a ${r} cannot`); }
role = 'tutor';

// always Gemini: the only one here that reads sound
{ await make(); check(sent.length === 1, 'the call goes to Gemini'); const c = sent[0].contents[0]; check(c.parts.some(p => p.inlineData && p.inlineData.mimeType === 'audio/webm' && p.inlineData.data === 'AAAA'), 'the recording itself is sent, as audio, not as text'); }

// missing pieces are refused before anything is sent
check((await make({ safety: '' })).status === 400 && !sent.length, 'no safety answer: refused, nothing sent');
check((await make({ audio: '' })).status === 400 && !sent.length, 'no recording: refused, nothing sent');
check((await make({ audio: 'data:audio/webm;base64,' })).status === 400 && !sent.length, 'an empty recording: refused');
check((await make({ audio: 'data:image/jpeg;base64,AAAA' })).status === 400 && !sent.length, 'a picture instead of a recording: refused');

// the checklist, the code and the safety answer are in the prompt; never a name or any other instruction to judge a person
{ await make(); const p = sent[0].contents[0].parts.find(x => x.text).text;
  check(p.includes('483920'), 'the spoken code to listen for is given');
  check(POINTS.every(x => p.includes(x)), 'every line of the fixed checklist is given, and only those');
  check(p.includes('I would tell a parent'), 'the written safety answer is given'); }

// the answer back: a transcript and, for each point, whether it was there and the exact words -- never a score or a verdict
says = JSON.stringify({ transcript: 'Today we will learn about speed. The code is four eight three nine two zero.', points: [
  { item: 'Said the spoken code clearly, at any point', quote: 'The code is four eight three nine two zero.' },
  { item: 'Introduced the topic in a way a new student could follow', quote: 'Today we will learn about speed.' },
  { item: 'a made-up point that is not on the list', quote: 'ignored' },
  { item: 'Said the spoken code clearly, at any point', quote: 'This one is a repeat and should still be kept' }
] });
{ const r = await make(); check(r.transcript.includes('speed'), 'the transcript comes back'); check(r.points.length === 3 && r.points.every(p => POINTS.includes(p.item)), 'only real checklist lines come back, repeats and all'); check(!('score' in r) && !('rank' in r) && !('verdict' in r) && !('pass' in r) && !('suspicious' in r), 'no score, rank or verdict of any kind is in the answer'); }

// a point the AI did not find simply is not there; no item is forced to appear
says = JSON.stringify({ transcript: 'A short, quiet sample.', points: [] });
{ const r = await make(); check(Array.isArray(r.points) && r.points.length === 0, 'no points found is a plain empty list, not an error'); }

// an answer that cannot be read is said to be so, and does not count as if it had passed
says = 'not json at all';
check((await make()).status === 502, 'an unreadable answer is said to be so');

console.log(failed ? `${failed} failed` : 'All tutor recruiting AI checks passed');
process.exit(failed ? 1 : 0);
