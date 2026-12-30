# The domain, and an address for each school

Written for the owner of the site. The code is ready: when a page opens at `<school>.supademy.com`, it shows that school's name, logo,
colours and chosen products. What is missing is only the domain's settings, below. `supademy.com/<school>` works as soon as step 1 is done,
and keeps working for posters and QR codes.

## 1. Connect supademy.com

Done: on 2026-12-29 `supademy.com` and `www.supademy.com` opened the site over HTTPS, with Netlify's name servers. The steps, for the record:

1. Netlify: open the site, then **Domain management**, then **Add a domain**, and type `supademy.com`.
2. Follow what Netlify shows for the place where you bought the domain. For school addresses, choose **Netlify DNS** (step 3 needs it):
   Netlify gives you four name servers, and you put them in at the shop where you bought the domain. This can take some hours.
3. Make `supademy.com` the **primary domain**. `supademy.netlify.app` keeps working beside it.
4. Wait until Netlify says that the certificate (HTTPS) is active.

## 2. Tell Supabase and Google about it, or signing in fails

1. Supabase: **Authentication, URL Configuration**. Site URL: `https://supademy.com`. Under **Redirect URLs** add
   `https://supademy.com/**`, `https://*.supademy.com/**` and `https://supademy.netlify.app/**`.
2. Google Cloud, only if you use Google sign-in: add `https://supademy.com` under **Authorized JavaScript origins**.
3. If you set the Netlify variable `SITE_URL`, change it to `https://supademy.com`.

**Do not change `LOGIN_DOMAIN`.** It is part of every account made with a username; changing it locks those people out.

## 3. School addresses: choose one way

| Way | Cost | Good for |
|---|---|---|
| **A. `supademy.com/<school>`** | nothing | starting today; nothing to set up |
| **B. Add each school by hand** | nothing extra | the first few schools: Netlify, **Domain management, Add a domain alias**, `dangila.supademy.com` |
| **C. Every school by itself (`*.supademy.com`)** | a paid Netlify plan | many schools |

For C, Netlify's own staff say on their forum that it needs a Pro plan and Netlify DNS (or a wildcard certificate of your own), that the site
must have no domain aliases, and that support may have to switch it on. Ask Netlify before you pay, because this may have changed.

The word before `.supademy.com` is the school's short name in Supademy (**Admin, Schools**). Names such as `www`, `app` and `admin` are kept back.

## 4. The school's own look

A school admin opens **School site, Customize the site** (in the phone app: the school portal, **Colours and pictures of the site**): the main colour, a look, the corners, and which products the school uses. With "Use our look for
everybody in the school" switched on, its students, teachers and parents see it everywhere, on the website and in the phone app. At the
school's own address every visitor sees it. A person can still choose their own look under **Look and colours**.

## 5. Try it

1. Open `https://supademy.com`, sign in, sign out.
2. Open `https://<school>.supademy.com`: the school's name is at the top. An unknown name says "School not found".
3. Sign in there too. A browser keeps a sign-in for one address, so a person who uses both signs in once at each.

## The old address

`askolar.netlify.app` stopped working when the Netlify site was renamed. Links, QR codes and phone apps made before that still use it. To bring
them back, make a second, small Netlify site named `askolar` with one file, `_redirects`:

```
/*  https://supademy.com/:splat  301!
```

Do this soon: while the name is free, somebody else can take it.
