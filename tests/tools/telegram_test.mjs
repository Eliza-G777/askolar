// The Telegram bot's rules that need no network: what a message asks for, who may be linked, what is sent, and what each answer means.
//   node tests/tools/telegram_test.mjs
import { readUpdate, reply, messageText, classify, outcome } from '../../backend/supabase/functions/telegram/telegram.js';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const code = 'a'.repeat(32);
const upd = (text, type = 'private', lang = 'en') => ({ message: { text, chat: { id: 7, type }, from: { language_code: lang } } });

check(readUpdate(upd('/start ' + code)).what === 'link' && readUpdate(upd('/start ' + code)).code === code, 'Start with a code asks to link');
check(readUpdate(upd('/start')).what === 'hello', 'Start without a code explains');
check(readUpdate(upd('/start short')).what === 'hello', 'a short word is not a code');
check(readUpdate(upd('/stop')).what === 'stop' && readUpdate(upd('/stop@askolar_bot')).what === 'stop', '/stop ends the notices');
check(readUpdate(upd('hello', 'private', 'am-ET')).lang === 'am' && readUpdate(upd('hi', 'private', 'om')).lang === 'om', 'the reply follows the phone\'s language');
for (const type of ['group', 'supergroup', 'channel']) {
  const g = readUpdate(upd('/start ' + code, type));
  check(g.what === 'group' && g.code === '', `a ${type} is never linked`);
  check(readUpdate(upd('hello', type)) === null, `chatter in a ${type} is ignored`);
}
for (const bad of [null, {}, { message: {} }, { message: { chat: { id: '7', type: 'private' }, text: '/start' } }, { edited_message: upd('/stop').message }]) {
  check(readUpdate(bad) === null, 'nothing to answer: ' + JSON.stringify(bad));
}
for (const kind of ['linked', 'badCode', 'stopped', 'hello', 'group']) {
  check(['en', 'am', 'om'].every(l => reply(kind, l).length > 10) && reply(kind, 'am') !== reply(kind, 'en') && reply(kind, 'om') !== reply(kind, 'en'), `the "${kind}" reply is in all three languages`);
}

const text = messageText({ title: 'Marked', body: 'Your Algebra was marked', link: '#assignment-3' }, 'https://supademy.netlify.app/');
check(text === 'Marked\n\nYour Algebra was marked\n\nhttps://supademy.netlify.app/#assignment-3', 'title, body and the page\'s address');
check(!messageText({ title: 'T', body: 'B', link: 'https://evil.example' }, 'https://supademy.netlify.app').includes('evil'), 'only our own pages are linked');
check(messageText({ title: 'T', body: 'B', link: '#x' }, '') === 'T\n\nB', 'no site address, no link');
check(messageText({ title: 'T', body: 'x'.repeat(2000), link: '' }, '').length < 900, 'a long body is cut');

check(classify(200, { ok: true }) === 'sent', 'accepted');
check(classify(403, { description: 'Forbidden: bot was blocked by the user' }) === 'dead', 'a blocked bot unlinks');
check(classify(400, { description: 'Bad Request: chat not found' }) === 'dead', 'a gone chat unlinks');
check(classify(429, null) === 'retry' && classify(502, null) === 'retry', 'too fast or down: try again');
check(classify(401, null) === 'stop', 'a wrong token stops the run');
check(classify(400, { description: 'Bad Request: message is too long' }) === 'bad', 'a bad message is not retried');
check(outcome('retry', 0).status === 'pending' && outcome('retry', 4).status === 'failed', 'gives up after five tries');
check(outcome('dead', 0).status === 'skipped' && outcome('bad', 0).status === 'failed' && outcome('sent', 0).status === 'sent', 'the rest are final');

console.log(failed ? `${failed} failed` : 'all passed');
process.exit(failed ? 1 : 0);
