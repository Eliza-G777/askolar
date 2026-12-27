# send-push: the push sender (off until you turn it on)

What it does: when someone has a phone registered, has push on for a kind of notification, and a notification is written for them, the database puts a
row in `push_outbox`. This function reads those rows, writes each notification in the person's own language (`render_notification`), and sends it through
Firebase Cloud Messaging. It never runs by itself, and the website and the app never call it.

Three separate switches must all be on before anything is sent. Until then nothing happens and nothing is lost:

1. The database switch: `app_settings.push_enabled` is `false`. While it is false, the trigger writes no outbox rows at all.
2. The function's own secrets (below). Missing, it answers "not configured" and touches nothing.
3. The person's own setting: Settings, Notifications, "On this phone", per kind. Account, payment and safety messages ("system") cannot be turned off.

## What I need from you (only you can do these)

- A Firebase project (first do part 1 of `docs/mobile-release.md`, so that the app can register phones), with the service account key (Project settings, Service accounts, Generate new private key).
- For iPhone: an Apple Developer account, and the APNs key uploaded to Firebase.
- Then, in your terminal, with the Supabase CLI logged in to the project you choose (staging first):

```
supabase secrets set FCM_PROJECT_ID=<your firebase project id>
supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"
supabase secrets set PUSH_SECRET=<a long random string you make up>
supabase functions deploy send-push
```

- Run it on a timer, for example a Supabase cron job every minute that posts to the function with the header `x-push-secret: <the same string>`.
- Last, the database switch (this is the step that affects real people):
  `update public.app_settings set value = 'true'::jsonb where key = 'push_enabled';`

I have not run any of this, and I have not deployed the function anywhere.

## Safety notes

- The platform lets anyone holding the public key call a function, so the function checks its own `PUSH_SECRET` (compared in constant time).
- Only the website's own links (`#assignment-3`, `#my/family`) travel in a push; any other value is dropped.
- A phone that Firebase says no longer exists has its token deleted. A wrong key or project stops the whole run and leaves every row pending.
- A row is tried at most 5 times. Rows for someone with no phone left are marked skipped.
- The title and body show on a locked screen, so they are clipped (80 and 200 characters). Do not add private details to a notification template.
- The rules that need no network are tested with `node tests/tools/push_test.mjs`. The function itself (the network part) is untested: no Firebase project, and Deno is not installed here.
