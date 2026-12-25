// Askolar's Telegram bot: a Supabase Edge Function. It does nothing until you turn it on. See backend/supabase/functions/telegram/README.md.
//
// Two callers, each with its own secret:
//   Telegram itself (the webhook): someone pressed Start with their code, or sent /stop.
//   Your timer: send the notices waiting in "telegram_outbox", each in the person's own language.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { sameText } from '../_shared/http.mjs';
import { readUpdate, reply, messageText, classify, outcome } from './telegram.js';

const BATCH = 40;
const MAX_ATTEMPTS = 5;

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  const token = Deno.env.get('TELEGRAM_BOT_TOKEN') ?? '';
  const hookSecret = Deno.env.get('TELEGRAM_WEBHOOK_SECRET') ?? '';
  const sendSecret = Deno.env.get('TELEGRAM_SEND_SECRET') ?? '';
  const fromTelegram = req.headers.get('x-telegram-bot-api-secret-token');
  const fromTimer = req.headers.get('x-push-secret');
  // The platform lets anyone call a function, so every caller has to know one of our own secrets.
  const isHook = !!hookSecret && fromTelegram !== null && sameText(fromTelegram, hookSecret);
  const isTimer = !!sendSecret && fromTimer !== null && sameText(fromTimer, sendSecret);
  if (!isHook && !isTimer) return json({ error: 'not allowed' }, 401);
  if (!token) return json({ configured: false, why: 'TELEGRAM_BOT_TOKEN is not set' }, isTimer ? 503 : 200);

  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false, autoRefreshToken: false } });
  const say = async (chat: number, text: string) => {
    const res = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ chat_id: chat, text, disable_web_page_preview: true }),
    });
    return classify(res.status, await res.json().catch(() => null));
  };

  if (isHook) {
    // Telegram sends again anything that is not answered with 200, so problems are not reported back to it.
    try {
      const u = readUpdate(await req.json());
      if (!u) return json({ ok: true });
      if (u.what === 'link') {
        const { data: lang } = await db.rpc('telegram_link_chat', { p_code: u.code, p_chat: u.chat });
        await say(u.chat, lang ? reply('linked', lang) : reply('badCode', u.lang));
      } else if (u.what === 'stop') {
        await db.rpc('telegram_unlink_chat', { p_chat: u.chat });
        await say(u.chat, reply('stopped', u.lang));
      } else {
        await say(u.chat, reply(u.what === 'group' ? 'group' : 'hello', u.lang));
      }
    } catch {
      return json({ ok: true });
    }
    return json({ ok: true });
  }

  const { data: sw } = await db.from('app_settings').select('value').eq('key', 'telegram_enabled').maybeSingle();
  if (sw?.value !== true) return json({ configured: true, enabled: false, sent: 0 });

  const { data: rows, error } = await db.from('telegram_outbox').select('id, notification_id, user_id, attempts').eq('status', 'pending').lt('attempts', MAX_ATTEMPTS).order('created_at').limit(BATCH);
  if (error) return json({ error: 'could not read the outbox' }, 500);

  const site = Deno.env.get('SITE_URL') ?? '';
  let sent = 0, skipped = 0, failed = 0, retry = 0;
  for (const row of rows ?? []) {
    const { data: n } = await db.rpc('render_notification', { p_id: row.notification_id });
    const note = Array.isArray(n) ? n[0] : n;
    const { data: link } = await db.from('telegram_links').select('chat_id').eq('user_id', row.user_id).maybeSingle();
    let verdict = 'bad';
    if (note && link) {
      try { verdict = await say(link.chat_id, messageText(note, site)); } catch { verdict = 'retry'; }
    } else verdict = 'dead';
    if (verdict === 'stop') return json({ configured: true, enabled: true, sent, error: 'Telegram refused the bot token; nothing else was tried' }, 502);
    if (verdict === 'dead' && link) await db.from('telegram_links').delete().eq('user_id', row.user_id);
    const out = outcome(verdict, row.attempts, MAX_ATTEMPTS);
    await db.from('telegram_outbox').update({ status: out.status, error: out.error, attempts: row.attempts + 1, sent_at: out.status === 'sent' ? new Date().toISOString() : null }).eq('id', row.id);
    if (out.status === 'sent') sent++; else if (out.status === 'skipped') skipped++; else if (out.status === 'failed') failed++; else retry++;
  }
  return json({ configured: true, enabled: true, sent, skipped, failed, retry });
});
