// The parts of the Telegram bot that need no network, so they can be tested with plain Node:  node tests/tools/telegram_test.mjs
// index.ts (the Supabase Edge Function) uses these and does the talking.

/** Only the website's own pages may be linked ("#assignment-3", "#my/family"). Anything else is left out. */
export const LINK_RE = /^#[A-Za-z0-9/_.-]{1,200}$/;

/**
 * What one Telegram update asks for. Only a private chat counts: in a group, notices meant for one person would reach everyone.
 * { chat, what: 'link' | 'stop' | 'hello' | 'group', code, lang } or null when there is nothing to answer.
 */
export function readUpdate(u) {
  const m = u && u.message;
  if (!m || !m.chat || typeof m.chat.id !== 'number' || typeof m.text !== 'string') return null;
  const said = m.text.trim(), lang = /^am\b/i.test(m.from?.language_code || '') ? 'am' : /^om\b/i.test(m.from?.language_code || '') ? 'om' : 'en';
  if (m.chat.type !== 'private') return said.startsWith('/start') ? { chat: m.chat.id, what: 'group', code: '', lang } : null;
  const start = /^\/start(?:@\w+)?(?:\s+([A-Za-z0-9]{16,64}))?$/.exec(said);
  if (start) return { chat: m.chat.id, what: start[1] ? 'link' : 'hello', code: start[1] || '', lang };
  if (/^\/stop(?:@\w+)?$/.test(said)) return { chat: m.chat.id, what: 'stop', code: '', lang };
  return { chat: m.chat.id, what: 'hello', code: '', lang };
}

const REPLIES = {
  linked: {
    en: 'Connected. Your Askolar notices will come here. Send /stop to end them.',
    am: 'ተገናኝቷል። የAskolar ማሳወቂያዎችዎ እዚህ ይደርሳሉ። ለማቆም /stop ይላኩ።',
    om: 'Walqabateera. Beeksisni Askolar kee asitti si gaha. Dhaabuuf /stop ergi.'
  },
  badCode: {
    en: 'That code has run out. In Askolar, open Settings, Notifications, and press Connect Telegram again.',
    am: 'ኮዱ ጊዜው አልፏል። በAskolar ውስጥ ቅንብሮች፣ ማሳወቂያዎችን ከፍተው «ቴሌግራም አገናኝ» እንደገና ይጫኑ።',
    om: 'Koodiin sun yeroon isaa darbeera. Askolar keessatti Qindaa\'ina, Beeksisa banii "Telegram walqabsiisi" irra deebi\'ii tuqi.'
  },
  stopped: {
    en: 'Disconnected. No more notices will come here.',
    am: 'ግንኙነቱ ተቋርጧል። ከእንግዲህ ማሳወቂያ እዚህ አይደርስም።',
    om: 'Walqabsiisni addaan citeera. Kana booda beeksisni asitti hin dhufu.'
  },
  hello: {
    en: 'This is the Askolar bot. To get your notices here, open Askolar, go to Settings, Notifications, and press Connect Telegram.',
    am: 'ይህ የAskolar ቦት ነው። ማሳወቂያዎችዎን እዚህ ለማግኘት Askolarን ከፍተው ወደ ቅንብሮች፣ ማሳወቂያዎች ይሂዱና «ቴሌግራም አገናኝ» ይጫኑ።',
    om: 'Kun bootii Askolar dha. Beeksisa kee asitti argachuuf, Askolar banii gara Qindaa\'ina, Beeksisaatti deemii "Telegram walqabsiisi" tuqi.'
  },
  group: {
    en: 'Open a private chat with me: notices are only for one person.',
    am: 'ከእኔ ጋር የግል ውይይት ይክፈቱ፤ ማሳወቂያዎች ለአንድ ሰው ብቻ ናቸው።',
    om: 'Haasawa dhuunfaa ana wajjin banaa: beeksisni nama tokko qofaafi.'
  }
};
export const reply = (kind, lang) => (REPLIES[kind] || REPLIES.hello)[lang] || (REPLIES[kind] || REPLIES.hello).en;

const clip = (s, n) => {
  const t = String(s ?? '').replace(/[ \t]+/g, ' ').trim();
  return t.length <= n ? t : t.slice(0, n - 1).trimEnd() + '…';
};

/** The message for one notification: plain text (no formatting to misread), with the page's address when it is one of ours. */
export function messageText(n, site) {
  const link = typeof n.link === 'string' && LINK_RE.test(n.link) ? n.link : '';
  const base = String(site || '').replace(/\/+$/, '');
  return [clip(n.title, 120), clip(n.body, 700), link && /^https:\/\//.test(base) ? `${base}/${link}` : ''].filter(Boolean).join('\n\n');
}

/**
 * What Telegram's answer means:
 *  sent  - it was accepted
 *  dead  - this chat can never be reached (bot blocked, account deleted): unlink it
 *  retry - Telegram or the network had a problem, or we are too fast: try again later
 *  stop  - our bot token is wrong: stop the whole run and keep every row pending
 *  bad   - refused for another reason: do not retry
 */
export function classify(status, body) {
  if (status >= 200 && status < 300 && body?.ok !== false) return 'sent';
  const why = String(body?.description || '');
  if (status === 403 || (status === 400 && /chat not found|user is deactivated/i.test(why))) return 'dead';
  if (status === 401 || status === 404) return 'stop';
  if (status === 429 || status >= 500) return 'retry';
  return 'bad';
}

/** One row's final state. */
export function outcome(verdict, attempts, maxAttempts = 5) {
  if (verdict === 'sent') return { status: 'sent', error: null };
  if (verdict === 'dead') return { status: 'skipped', error: 'the chat cannot be reached' };
  if (verdict === 'retry' && attempts + 1 < maxAttempts) return { status: 'pending', error: 'will try again' };
  return { status: 'failed', error: verdict === 'retry' ? 'gave up after several tries' : 'refused' };
}
