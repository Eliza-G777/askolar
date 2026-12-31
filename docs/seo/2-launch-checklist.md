# After publishing: tell Google and Bing (Stage 5)

These steps need your own accounts. Do them in this order, after the new version is live. The whole list takes under an hour, plus waiting.

## Before you start

Open these four addresses in a browser:

- `https://supademy.com/robots.txt` shows a few lines of text, not the home page.
- `https://supademy.com/sitemap.xml` shows a list of addresses.
- `https://supademy.com/labs/ohms-law/` shows the Ohm's law page.
- `https://supademy.com/not-a-school-xyz` says the school was not found.

If one of them is wrong, stop and ask for it to be fixed first.

## 1. Google Search Console

1. Go to `https://search.google.com/search-console` and sign in with the Google account that should own this for years. A shared Supademy account is better than a personal one.
2. Press **Add property**, choose **Domain** (the left box), and type `supademy.com`.
3. Google shows a line that starts with `google-site-verification=`. Copy it.
4. Open the place where the domain's DNS is managed. If the domain uses Netlify DNS, that is Netlify, then **Domains**, then `supademy.com`, then **Add new record**. Otherwise it is the company where you bought the domain.
5. Add a record: type **TXT**, name `@` (or empty), value: the line you copied. Save. Do not change or delete any other record.
6. Go back to Google and press **Verify**. If it fails, wait an hour and try again. DNS can be slow.
7. Leave the TXT record in place for good. Without it Google forgets that the site is yours.

## 2. Give Google the list of pages

1. In Search Console open **Sitemaps**, type `sitemap.xml` and press **Submit**. Do the same with `sitemap-live.xml`: the schools and competitions, kept up to date by itself.
2. The status should become **Success** within a day or so.

## 3. Ask for the first pages

Paste each address into the search bar at the top of Search Console, wait for the result, and press **Request indexing**. There is a daily limit, so spread them over two days if you must.

1. `https://supademy.com/`
2. `https://supademy.com/labs/`
3. `https://supademy.com/labs/physics/`
4. `https://supademy.com/labs/chemistry/`
5. `https://supademy.com/labs/biology/`
6. `https://supademy.com/labs/maths/`
7. `https://supademy.com/tutors/`
8. `https://supademy.com/books/`
9. `https://supademy.com/schools/`

## 4. Bing

1. Go to `https://www.bing.com/webmasters` and sign in.
2. Choose **Import from Google Search Console**. It copies the site and the sitemap, so there is nothing else to verify.

## 5. The old address

1. In Netlify press **Add new site**, then **Deploy manually**, and drop in the small redirect site (`old-address-site`).
2. In that site's settings change its name to `askolar`, so that it answers at `askolar.netlify.app`.
3. Open `https://askolar.netlify.app/share/tutors.html`. It should end up on supademy.com.

If the name `askolar` is refused, somebody else has taken it. Then change the old links and posters instead.

## 6. Google Business Profile: only with a real office

Make one only if Supademy has a place that people can visit during opening hours. A profile with a made-up address can be suspended. Without an office, skip this step.

## 7. Links from people you know

A new site is trusted faster when real places link to it. Ask each school that uses Supademy to link to it from its own site or Facebook page, and put the address in your Telegram channel's description. Never pay for links.

## 8. Every week, for the first two months

Spend ten minutes in Search Console.

| Look at | What is normal | What to do |
|---|---|---|
| **Pages** | The number of indexed pages grows slowly towards 50 | If a page stays under "Not indexed" for a month, open it and read the reason |
| **Pages**, "Not found (404)" | Some made-up addresses | Nothing, unless a real page is in the list |
| **Pages**, "Excluded by noindex" | School pages, share pages and preview cards | Nothing: this is on purpose |
| **Performance** | First "supademy", then lab names | Note which searches show the site but get few clicks: those titles can be better |
| **Core Web Vitals** | "Not enough data" at first | When it turns red or yellow, ask for a speed check |
| **Security and manual actions** | Empty | If anything appears here, act the same day |

A new site often gets very little in its first weeks. That is not a fault.

## Never

- Buy links or visits, or ask for fake reviews.
- Put a page with a student's, parent's or teacher's data in the sitemap.
- Remove the TXT record.
