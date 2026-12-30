# Store listing: text and privacy answers

Ready to paste into the Play Console and App Store Connect. The Amharic and Afaan Oromoo texts need a native reader before they are published.

**Name:** Supademy
**Short line (Apple 30, Google 80 letters):** Labs, school work and books / Interactive science labs, your school work, textbooks and tutors in one app.
**Category:** Education. **Price:** free. **Adverts:** none.
**Keywords (Apple):** school,science,lab,physics,chemistry,biology,math,Ethiopia,textbook,tutor,exam,homework

**Description**

> Supademy puts school in your pocket.
>
> - Science labs you can touch: pull, mix, measure and see what happens.
> - Your school work: what is due, what is marked, your timetable and your results.
> - Textbooks and guides, with a reader that takes you through a book step by step.
> - Tutors and competitions, with a parent's approval for younger students.
> - For parents: attendance, marks and messages from school. For teachers: classes, attendance and marking.
>
> Works in English, Amharic, Afaan Oromoo and Swahili. What you last read stays on the phone when there is no internet.
>
> School features need an account from a school that uses Supademy. Labs and books are open to everyone.

**አማርኛ (short):** የሳይንስ ቤተ ሙከራዎች፣ የትምህርት ቤት ሥራ፣ መጻሕፍት እና አስጠኚዎች በአንድ መተግበሪያ።
**Afaan Oromoo (short):** Laabiraatoorii saayinsii, hojii mana barumsaa, kitaabotaa fi barsiisota dhuunfaa appii tokko keessatti.

**Pictures:** each `Mobile app` run on GitHub keeps pictures of the app with sample people (`iphone-pictures`, `android-pictures`). Choose from those; check the size each store asks for.

## Privacy answers

These must agree with the privacy page (`#privacy`) and, on the iPhone, with `apps/mobile/ios/Runner/PrivacyInfo.xcprivacy`. If one changes, change all three.

| Asked about | Answer | Why |
|---|---|---|
| Tracking across other companies' apps or websites | No | |
| Adverts or selling data | No | |
| Name, username | Collected, linked to the person | the account |
| Email address | Collected, linked | only if the person signs in with email or Google on the website |
| Photos, videos, voice recordings | Collected, linked | only those the person hands in, sends, or records as a lesson |
| Messages, answers and other things they write | Collected, linked | school work, tutoring, questions |
| The phone's address for alerts (Apple: "Device ID") | Collected, linked | only while the person has alerts turned on |
| Location, contacts, browsing history, health | Not collected | |
| Purchases | Say yes if courses can be paid for from the app you submit; then add it to the privacy file too | payment records |
| Is data encrypted on its way | Yes | https only |
| Can people ask for deletion | Yes, in the app: Me, "Ask to delete my account" | |

The purpose for all of them is **App functionality**. If the AI tutor is on, name the AI company in Google's "shared data" answers, as the privacy page does.

**Encryption question (Apple):** only standard https, so exempt. The app already says so.
**Why the app asks for things:** camera (photos of homework, recording a lesson, live classes), microphone (voice notes, recording a lesson, live classes), notifications (alerts). Each is asked for when it is first used.
