# telegram: notices on Telegram (off until you turn it on)

What it does: a person presses "Connect Telegram" in their notification settings, which opens your bot with a one-time code. From then on, the notices
they would get on their phone also arrive in that chat, in their own language. `/stop` in the chat, or "Disconnect" in settings, ends it.

Privacy: only a private chat can be linked (never a group). A notice can contain a child's first name (for example "absent today" to a parent), and
it then passes through Telegram. Say so on your privacy page before you turn it on.

## What I need from you (only you can do these)

1. In Telegram, talk to **@BotFather**, send `/newbot`, and keep the token it gives you.
2. Apply the migration `20270117150000_askolar_telegram.sql`.
3. In your terminal, with the Supabase CLI logged in to the project you choose (staging first):

```
supabase secrets set TELEGRAM_BOT_TOKEN=<the token from BotFather>
supabase secrets set TELEGRAM_WEBHOOK_SECRET=<a long random string, letters and numbers>
supabase secrets set TELEGRAM_SEND_SECRET=<another long random string>
supabase secrets set SITE_URL=https://askolar.netlify.app
supabase functions deploy telegram --no-verify-jwt
```

4. Tell Telegram where to send messages (once), with your project's address:

```
curl "https://api.telegram.org/bot<token>/setWebhook" \
  -d "url=https://<project>.supabase.co/functions/v1/telegram" \
  -d "secret_token=<TELEGRAM_WEBHOOK_SECRET>"
```

5. Run it on a timer, for example a Supabase cron job every minute that posts to the function with the header `x-push-secret: <TELEGRAM_SEND_SECRET>`.
6. Last, the database switch (this is the step that affects real people):

```
update public.app_settings set value = '"<your bot name, without @>"' where key = 'telegram_bot';
update public.app_settings set value = 'true'::jsonb where key = 'telegram_enabled';
```

I have not run any of this against Telegram or your project, and I have not deployed the function anywhere.
