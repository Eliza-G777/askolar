# Being found on Google and Bing: findings and plan (Stage 0)

Checked on 30 December 2026 against the live site (supademy.com) and the code on `main` (bd58b36).
Nothing was changed. Word counts and headings were read in demo mode; addresses, sizes and speed were read on the live site.

## In short

1. **Google can see about one page.** Labs, tutors, competitions, books, schools, about and privacy all live after a `#`, and Google ignores everything after `#`.
2. **The home page doesn't say what Supademy is.** Its title is only "Supademy", its main heading is "One Space. Many Ways to Learn.", and its text is hidden until the scripts run.
3. **Wrong addresses answer "OK".** `/robots.txt`, `/sitemap.xml` and any made-up one-word address return the home page with status 200.
4. **The old address is lost for now.** `askolar.netlify.app` answers 404. This site's settings can't fix that, and somebody else could take the name.
5. **The page jumps while it loads.** The layout shift score is 0.55; Google asks for under 0.1.
6. **The good news:** the 35 labs already have real descriptions and lessons to build pages from, supademy.com and www already work correctly, and no personal page is open to Google through the hash routes.

## 1. Addresses

| Address | Today | Verdict |
|---|---|---|
| `https://supademy.com` | 200 | The main address |
| `http://supademy.com` | 301 to https | Good |
| `https://www.supademy.com` | 301 to supademy.com, and keeps the page | Good, already done by Netlify |
| `https://supademy.netlify.app` | 200, a full copy of the site | Home sends a header naming supademy.com as the main copy; the share page checked doesn't |
| `https://askolar.netlify.app` | 404 on every address tried, including `/api/config` | **Broken.** Old links, QR posters and old phone apps point here |

`askolar.netlify.app` stopped belonging to this site when the Netlify site was renamed, so a rule in this `netlify.toml` can never catch it. It needs a second, tiny Netlify site named `askolar` that only redirects.

`supademy.netlify.app` can stay open while the phone app needs it. A "main copy" (canonical) tag on every page prevents duplicates without a redirect.

## 2. Real addresses and hash routes

**Real addresses today**

| Address | What it is | Google |
|---|---|---|
| `/` | Home | Should be indexed |
| `/share/academy.html`, `challenges`, `create`, `school`, `studio`, `tutors` | Preview pages for shared links; they forward to the app at once | Shouldn't be indexed: no real content |
| `/c/…`, `/t/…`, `/v/…`, `/s/…`, `/k/…` | Preview cards for one competition, tutor, certificate, school or similar | Already `noindex` |
| `/speedtest.html` | A tool | Already `noindex` |
| `/404.html` | The error page, answers 200 when opened directly | Needs `noindex` |
| `/<school name>` | The same HTML as home; the script then opens the school | Counts as a copy of home |

**Everything else is a hash route**, including every lab, and counts as the home page.

**False "OK" answers.** The rule that gives each school its own address (`/:school`) answers every one-word address with the home page and status 200. `/robots.txt`, `/sitemap.xml`, `/labs` and `/any-nonsense` all do this. An unknown name then opens a school page that was still showing "Loading…" after five seconds. Deeper addresses such as `/labs/ohms-law/` do return a true 404.

**Name clashes.** New addresses share space with school names. `labs`, `learn`, `tutors`, `compete`, `library`, `help`, `privacy` and `terms` are already reserved. `about`, `contact`, `books`, `how-it-works` and `parents` are not, so a school could register one.

## 3. Tags on each page

| | Home | Hash pages | `/share/` pages | Preview cards |
|---|---|---|---|---|
| Title | "Supademy" only | Set by script; every physics lab says "Physics · Supademy" | Yes | Yes |
| Description | One, about 150 characters | Same as home | Yes | Yes |
| Canonical | None in the page | None | To themselves, although they forward elsewhere | Not checked |
| Open Graph / Twitter | None | None | Yes, with 1200x630 pictures | Yes |
| Structured data | None | None | None seen | None seen |

A plain `supademy.com` link shared on Telegram or WhatsApp therefore has no preview picture.

- **robots.txt and sitemap.xml:** neither exists.
- **Language:** `lang="en"` is set. Amharic, Afaan Oromoo and Swahili are swapped in by script, so there are no separate pages and `hreflang` doesn't apply yet.
- **Images:** home has one, marked as decorative. No image without alt text was found on the pages checked.
- **Brand name:** written in about 100 files, not counting language files. Changing it today means editing them all.

## 4. Text and headings

- **Without scripts** the home page shows only its heading and footer. Google does run scripts, but later and less reliably, and many other crawlers don't.
- **Hidden text on home:** the page also carries a notice board and a "Guide for teachers and admins". They are for other screens, but a crawler reads them as part of home.
- **No real links:** the menu and footer links are all `#` links, so a crawler can't follow them to other pages.
- **No main heading (h1)** on subject pages, labs, books, how tutoring works, about, help, blog or privacy.

| Page | Words now | Ready to become a real page? |
|---|---|---|
| Labs list, subjects | 470 to 3,756 | Yes |
| Each of the 35 labs | About 90 to 260 | Yes, but the shortest need more: reaction mixer, unit circle, maths studio, dice, applied maths, molecule studio |
| Books | 1,045 | Yes |
| Tutors | 673 | Yes, using general text and no tutor's details |
| Competitions, challenges | About 470 each | Yes, using general text; the list itself changes |
| Schools | 361 | Yes |
| Privacy | 356 | Yes |
| About | 179 | Needs more |
| How tutoring works | 116 | Too thin |
| For parents | No page | Must be written |
| Contact | No page: `#contact` opens Help | Needs a real email or phone from the owner |
| Terms | No page: `#terms` shows Privacy | Needs text the owner approves |

## 5. Public and private pages

**Can be indexed, once they have real addresses:** home, about, how it works, labs list, subjects, the 35 built-in labs, tutors (general), compete (general), books, for schools, for parents, help, contact, privacy, terms.

**Must never be indexed**

- **Signed-in pages:** dashboard, classes, courses, lessons, lectures, assignments, exams, results, attendance, students, reports, certificates, profile, everything under `my/`, tutor studio, school setup, admin, taking part in a competition.
- **Public pages with a person's data:** CVs, tutor profiles, tutor courses, projects, reports, blog posts, community posts, certificate checks, join codes.
- **School pages** (`/<school>`): they show school news and figures. Keep them out unless a school asks to be found.
- **Working pages:** login, sign-up, setup, look, welcome and all demo pages.

These are hash routes today, so Google can't index them one by one. The plan keeps it that way: **no real address is created for any page that holds a person's data.**

`robots.txt` can't block a hash route, because the part after `#` is never sent to the server. It also shouldn't block a page that carries `noindex`, or Google never sees the `noindex`.

## 6. Speed

**The "91 script tags" are only in the source.** The source has 99 now, but the build bundles them. The live page has 12 script tags: 8 files and 4 small inline scripts. The page then loads one more file by itself. One file, in the head, blocks the first paint, along with 62 KB of CSS.

First visit: about **506 KB** (scripts 338, fonts 69, CSS 62, picture 28, HTML 9).

Measured on the live site as a 390 px phone at 1.6 Mbps with a processor four times slower:

| Measure | Result | Google's "good" |
|---|---|---|
| First text shown | 1.8 to 1.9 s | under 1.8 s |
| Largest item shown (LCP) | 4.0 to 5.8 s | under 2.5 s |
| Layout shift (CLS) | 0.55 in all four runs | under 0.1 |
| Scripts blocking the page | about 0.8 s | under 0.2 s |

The shift is the footer jumping up and down at about 5 seconds, when the page appears to be drawn again. I haven't found the exact cause. These numbers come from my own script, not Lighthouse, which belongs to Stage 3.

## 7. Offline helper (service worker)

- **Google:** not affected. Its crawler doesn't use service workers.
- **Returning visitors:** the home page is shown from the saved copy first, then updated in the background, so a visitor can see the previous version once.
- **New real pages:** they would come fresh from the network. Offline, any of them would show the home page instead, which Stage 2 must handle.

# The plan

Each stage goes on its own branch, is tested on the built site, and reaches the live site only after a yes.

**Stage 1: foundations**
- One brand constant, used by the build.
- Home: a title and description that say what Supademy is, plus canonical, Open Graph, Twitter card and a 1200x630 picture.
- `robots.txt` and a `sitemap.xml` made by the build. It starts with home alone and grows in Stage 2.
- `noindex` on the 404 and `/share/` pages, and on school addresses.
- True 404s for unknown one-word addresses. This is the delicate part, because the rule also serves real schools: a small function would check the name first and fall back to today's behaviour if the check fails.
- Structured data: Organization and WebSite. I advise against EducationalOrganization, which describes a school or college; Supademy is a platform.

**Stage 2: real pages**
- Built from the existing text: `/labs/`, `/labs/ohms-law/` and the other labs, subjects, `/tutors/`, `/compete/`, `/books/`, `/for-schools/`, `/for-parents/`, `/about/`, `/how-it-works/`, `/privacy/`.
- The full text is in the file, with a button that opens the lab in the app.
- Old `#` links keep working. The phone app, sign-in links and QR posters use them, so only plain public pages forward to a new address, and never inside the app.
- Short labs get a proper description or stay out of the sitemap.

**Stage 3: speed.** Lighthouse first, then the footer jump, then loading only what the first screen needs.

**Stage 4: a list of 20 pages** people search for, for approval before any writing.

**Stage 5: the launch checklist** for Search Console, Bing and weekly checks.

## What only the owner can do

1. **Choose the name** used in page titles.
2. **Save the old address:** create a second Netlify site named `askolar` that redirects to supademy.com. Soon, because the name is free to take.
3. **Decide about `supademy.netlify.app`.** Recommended: keep it open with canonical tags while the phone app uses it, and add the redirect later.
4. **Give a real contact** email or phone, and approve a terms text.
5. **Reserve the new page names** so no school can take them. This is a database change, so it would come as a migration file to apply by hand.

## Not checked

- What Google already holds for supademy.com; Search Console will show it.
- Contact details in the live settings.
- Lighthouse scores.
- Whether a school already uses one of the new page names.
