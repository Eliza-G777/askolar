# What Supademy costs per student

**Every number on this page is an estimate.** Prices were read from the vendors' pages on 25 December 2026 (links at the
end) and change often. The amounts people use (photos, visits, traffic) are guesses until there is real use: each month
compare with the Netlify and Supabase invoices and write the real figure here. US dollars, without tax.

## Summary (estimate)

| | 1,000 students | 100,000 students |
|---|---|---|
| Per month, without the AI tutor | about $34 to $55 | about $290 to $1,050 |
| **Per student per month** | **about 3 to 6 US cents** | **about 0.3 to 1 US cent** |
| AI tutor at 20 questions per student a month, extra | about $10 to $16 | about $1,000 |

## 1,000 students (estimate, per month)

| Item | Assumption | Low | High |
|---|---|---|---|
| Supabase Pro plan | daily backups, no sleeping; its $10 compute credit covers the smallest server | $25 | $25 |
| Supabase extras | about 1,600 people sign in (limit 100,000); under 8 GB data, 250 GB traffic, 100 GB files | $0 | $0 |
| Netlify | 5 to 15 MB and 300 to 1,000 requests per student, 10 to 30 live deploys: about 300 to 950 credits | $9 (Personal) | $20 (Pro) |
| Staging project | a free project, or a second one in the paid organisation | $0 | $10 |
| **Total** | | **$34** | **$55** |

The free plans can carry a small trial for $0, but: a free Supabase project sleeps after a week without use and keeps no
backups you can download, and Netlify's 300 free credits are only 20 live deploys, after which **the site is paused**.

## 100,000 students (estimate, per month)

| Item | Assumption | Low | High |
|---|---|---|---|
| Supabase Pro plan | | $25 | $25 |
| People who sign in | 100,000 students, 5,000 staff, 0 to 50,000 parents; $0.00325 each above 100,000 | $16 | $179 |
| Database server | Medium to Large ($60 to $110), minus the $10 credit | $50 | $100 |
| Database size | 20 to 60 GB; $0.125 per GB above 8 | $2 | $7 |
| Traffic out | 0.3 to 1.5 TB; $0.09 per GB above 250 GB | $5 | $113 |
| Files, after one year | 10 to 20 photos of 0.3 MB per student a month; $0.0213 per GB above 100 GB | $75 | $151 |
| Point-in-time recovery | optional: go back to any minute of the last 7 days | $0 | $100 |
| Netlify | Pro $20 plus extra credits ($10 for 1,500) for about 16,000 to 53,000 credits | $110 | $360 |
| Staging project | | $10 | $10 |
| **Total** | | **$293** | **$1,045** |

- **Files keep growing** every year, because hand-in photos are never deleted. Decide how long to keep them.
- **Class recordings are the biggest risk.** One 200 MB recording watched by 30 students is 6 GB of traffic. A thousand
  such recordings a month would add roughly $500. They are deleted after 30 days, so storage stays small.

## The AI tutor (estimate)

One question to the default model (Claude Haiku 5.5: $0.10 per million input tokens, $0.50 per million output tokens),
with about 1,500 tokens in and 400 out, costs about $0.00035. Netlify charges 180 credits per dollar, about $0.0004 per
question, plus about $0.0001 for the few seconds the server function runs while the answer arrives (10 credits per
GB-hour, 5 seconds assumed). At 20 questions per student a month that is the last line of the summary. If **every**
student used all 20 questions **every school day** it would be about $200 a month for 1,000 students and $20,000 for
100,000: keep the daily limit in Admin -> AI tutor, and note that other models cost much more.

## Not monthly, or not counted

- Google Play account: $25 once. Apple developer account: $99 a year. Phone notifications (Firebase): free.
- Not counted: Chapa's share of online payments, a domain name, video hosting, SMS, email, and your own time.

## Sources

- Supabase: <https://supabase.com/pricing>
- Netlify: <https://www.netlify.com/pricing/>,
  [how credits are used](https://docs.netlify.com/manage/accounts-and-billing/billing/billing-for-credit-based-plans/how-credits-work/),
  [AI prices](https://docs.netlify.com/manage/accounts-and-billing/billing/billing-for-credit-based-plans/pricing-for-ai-features/)
- Claude prices: <https://platform.claude.com/docs/en/about-claude/pricing>
- Apple: <https://developer.apple.com/programs/enroll/> · Google Play:
  <https://support.google.com/googleplay/android-developer/answer/6112435> · Firebase: <https://firebase.google.com/pricing>
