// Error reporting is off by default and never keeps personal details.   node tests/tools/report_test.mjs
import report from '../../netlify/functions/report.mjs';
import config from '../../netlify/functions/config.mjs';
import { scrub, logError } from '../../netlify/lib/report.mjs';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const logs = []; const orig = console.error; console.error = (...a) => logs.push(a.join(' '));
const post = body => report(new Request('https://x.test/api/report', { method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body) }));
const secret = { kind: 'error', message: 'Bad value for abebe.k@example.com, phone 0911223344, id 123e4567-e89b-12d3-a456-426614174000, key eyJhbGciOiJIUzI1.eyJzdWIiOiIxMjM0NTY3.SflKxwRJSMeKKF2QT4 at https://abc.supabase.co/rest/v1/profiles?id=eq.5&apikey=secretvalue', source: 'https://x.test/assets/js/space/studio-ui.js?v=3', line: 12, route: 'my/tutors/123e4567-e89b-12d3-a456-426614174000/extra/more', v: '1' };

delete process.env.ERROR_REPORTING;
let r = await post(secret);
check(r.status === 204 && logs.length === 0, 'off by default: answers 204 and logs nothing');
logError('pay', new Error('boom abebe@example.com'));
check(logs.length === 0, 'off by default: a function error logs nothing');
let c = await (await config(new Request('https://x.test/api/config'))).json();
check(c.errorReporting === false, 'off by default: /api/config says errorReporting false');

process.env.ERROR_REPORTING = 'on';
c = await (await config(new Request('https://x.test/api/config'))).json();
check(c.errorReporting === true, 'on: /api/config says errorReporting true');
r = await post(secret);
const line = logs.join('\n');
check(r.status === 204 && logs.length === 1 && line.includes('[askolar-error]'), 'on: one line is logged');
for (const bad of ['abebe', 'example.com', '0911223344', '123e4567', 'eyJhbG', 'apikey', 'secretvalue', 'v=3', '/extra', 'supabase.co/rest/v1/profiles?']) check(!line.includes(bad), 'the log never contains: ' + bad);
check(line.includes('studio-ui.js') && line.includes('"line":12') && line.includes('my/tutors'), 'the log keeps the file name, line and first route parts');
logs.length = 0;
await post('{"message":"' + 'a'.repeat(3000) + '"}');
check(logs.length === 0, 'a body over 2000 letters is ignored');
await post('not json'); check(logs.length === 0, 'a bad body logs nothing and does not crash');
r = await report(new Request('https://x.test/api/report', { method: 'GET' })); check(r.status === 204 && logs.length === 0, 'GET is ignored');
logError('pay', new Error('Failed for 0911223344')); check(logs.length === 1 && !logs[0].includes('0911223344') && logs[0].includes('"area":"pay"'), 'on: a function error is logged without the number');
check(scrub('ab '.repeat(300)).length <= 200, 'messages are cut to 200 letters');
console.error = orig;
console.log(failed ? failed + ' FAILED' : 'All error reporting tests passed'); process.exit(failed ? 1 : 0);
