# Supademy: what belongs on a phone and what belongs on a big screen

Starting point: the split in the brief, corrected from the code. **Phone-native** = a full screen in the app. **Phone quick job** = a small part of a bigger product, done in a few taps. **Big screen** = the website (or a tablet), opened from the app with the sign-in carried over (Phase 1).
"Today" says what exists now: **A** = native in the Flutter app, **W** = website only, **A+W** = the app shows the website page.

## Phone-native

| Product / page | Today | Why on the phone |
|---|---|---|
| Tutors for students and parents: search, filters, profile, intro video, reviews, request, chat | W (`#tutors`, `#tutor/<id>`, `#my/tutors/*`) | Parents and students look for a tutor on the move; a profile and a chat are short, vertical screens. The database already has `tutor_directory`, `tutor_card`, `tutor_page`, `tutor_reviews`, `tutor_messages`, `request_tutor`. |
| Parents: link a child, attendance, marks, report cards, school notices | A (children, attendance, report cards, exams) | Parents check these in short visits. Approvals, fees and notices are still missing (Phase 3). |
| Compete: enter, teams, quiz rounds, leaderboards, results, certificates | A (list, enter, teams, leaderboards); quizzes open the website | Entering and checking a result are quick; quiz questions fit a phone. |
| Student day: to do, hand in, lectures, calendar, attendance, report cards | A | Daily, short, and the reason most students own only a phone. |
| Student day, still to build: multiple-choice exams, marks, **hand in a photo of paper work**, lecture progress and notes | exams A (built, not yet committed); the rest W | Photos of paper work are what a phone does best. |
| Books and exams library (offline), and the book reader | A | Reading and downloading; works with no signal. The website's reader is packed in the app. |
| Notifications, "Next up", search, sharing | A bell (in-app list only) | The phone is where a reminder reaches a person. |
| Labs that already work well on a phone | A (all 34, packed inside the app; a tablet is easier for CAD, circuits and the body explorer) | One slider-and-readout screen; no keyboard or big canvas needed. The other 18 stay "best on a big screen". |

## Phone quick jobs

| Job | Today | Why it fits |
|---|---|---|
| Teacher: attendance for a class | W; function `save_attendance` exists | Two taps per class at the classroom door. |
| Teacher: mark a hand-in (mark + comment) | A (Teach tab), W | One answer and one number. Long reports stay easier on a big screen. |
| Teacher: post a notice; answer a lecture question | W | Short text. |
| Tutor: accept or decline a request, chat, timetable, earnings, record a short lesson | W (`set_tutor_request`, `tutor_messages`; no timetable or earnings page exists) | Replies must be fast; a short lesson is a camera job. |
| School admin: approve people, send a notice, today's attendance | W (`approve_school_request`) | Approvals and a daily number. Setup stays big-screen. |
| Competition judge: score an entry | W (judging tables exist from the arena migration) | A score and a comment for a short entry. Long project reports: big screen (a flag on the entry). |

## Big screen, opened from the app

| Product / page | Why |
|---|---|
| Labs not marked phone-friendly (cell explorer, circuit builder, CAD, calculus, optics, body explorer and others) | They need a large canvas, drag and drop, or a keyboard. The app keeps the lab list, saved results and a "best on a tablet or computer" note. |
| Tutor Studio: editing video, subtitles, sections and fees | Timelines and wide tables. The phone writes the course itself: weeks, lessons, files and homework. |
| Lecture Hall writing | Long text with slides and resources. The phone reads and asks. |
| Exam and quiz building | Many questions, options and an answer key. |
| School setup, terms and sections, timetables, report-card printing | Wide tables and print. |
| Running competitions (Arena admin) | Rounds, rubrics, results. |
| The Supademy team pages | Admin tables. |
| Live teaching with the board | A shared screen, camera and microphone. |

## Added by me, not in the brief

- **Explore** (clubs, community posts, stories): reading and posting short text is phone-native; creating and managing clubs and events is big screen. The privacy rule stays: other students show as first name and initial.
- **Schools, public pages** (`#s/<school>`): phone-native view; QR posters open here.
- **Certificates**: phone-native view and share; verifying a code is a public page.

## How "open on a big screen" works (Phase 1)

1. The app shows a clear "Best on a tablet or computer" note on the page.
2. **Open on a computer** sends a link to the person's own notifications (and by email only if you provide an email service); they open it on the computer and sign in as themselves.
3. On a big-screen page, a QR code opens the same page on the phone.
4. **Not proposed:** signing a computer in by scanning a QR code with the phone. If you want it, I write the security design first (expiry, one use, approval on the phone, who can see the code) and stop for your review.
