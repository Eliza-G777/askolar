# Askolar connected journeys: today and what is missing

How to read: each step names where it happens (**A** = native in the Flutter app, **A+W** = the app showing a website page, **W** = website), the table or function behind it, the notification that goes out, and what is missing today. "Verified" means I read it in the code or a migration; "to check" means I did not find it and will confirm in the phase that needs it. Nothing here has been run against a live project.

Facts that shape every journey (verified):
- **Notifications** are one table (`notifications`: user, kind, title, body, link, read_at). The link must be a website `#...` route. Text is stored in one language at insert time; the profile has no language setting. `notify()` can only be called by the database itself. There is no push, no per-kind settings, no read receipts. Kinds that exist: assignment marked, class post, challenge marked, account approved, lecture answer, course announcement, community post, `tutor.*` (request, accepted/declined, message, submitted), `tutor.course.*`, `payment.*`, `competition.*`, `report.published`, `school.ready`.
- `tell_guardians(student, kind, title, body)` already tells a child's linked parents, but only the tutor-course code uses it.
- **Tutor requests** (`tutor_requests`): a student may request an *online* session straight to the tutor with no parent step; an *in-person* session can only be asked by a parent. There is no timetable or session table (`times` is free text) and no per-session fee. Payments exist for tutor *courses* only (`payments`: providers manual, chapa, waived; currency ETB).
- Under-18 is knowable: `profiles.age_band`.
- **Hand-ins** are text only (`submissions.answer`); there is no attachment column or bucket for them.
- **Labs** save `lab_progress` (seconds, interactions, completed) only, not a result. A lecture is a `lessons` row, and `lessons` already has `lab_id` and `exam_id`. The course editor has a Lab and a Quiz choice for each lecture, and the student's lecture page shows both. So the lab link **exists**; what is missing is a saved lab result (below).
- **School notices** are rows in `public.news` (column `school_id`; read is open to everyone, write is `staff_in(school_id)`). **No trigger notifies anyone** when a notice is posted. Class posts and course announcements do; school-wide notices do not.
- The app asks for the login again inside website pages; its Home shows no "Next up".

## 1. Student stuck, then a tutor, then a better mark

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Student | A (exam result, Learn marks) | `submit_exam` → `attempts`; `submissions.grade` | marked: student only | Nothing marks a result as "weak". |
| 2 | System | A and W | new `weak_spots()`; new `suggest_tutors(subject, grade)` over `tutor_directory` | none | Both new. A parent sees only their linked child's weak spots (`is_guardian_of`). |
| 3 | Student or parent | A (Phase 2), today W `#tutors`, `#tutor/<id>` | `tutor_page`, `tutor_reviews`, `set_tutor_intro` | none | No native tutor screens. |
| 4 | Under-18 student asks a parent; an adult continues | A | new status `awaiting_guardian` in `request_tutor`; `tell_guardians` | parent: new kind `tutor.request.guardian` | Today an under-18 student's online request goes straight to the tutor. Needs your decision (D2). |
| 5 | Parent approves or declines | A | new `decide_tutor_request(request, approve)`; `is_guardian_of` | student and tutor | New. |
| 6 | Tutor accepts or declines | A quick job / W | `set_tutor_request` (exists) | requester gets `tutor.request.accepted` (exists) | Guardians are not told. |
| 7 | Chat and schedule | A | `tutor_messages` (exists); new `tutor_sessions` | `tutor.message` (exists); reminders new | No sessions table, no reminder scheduler. |
| 8 | Parent or adult pays | A opens W, comes back | `pay.mjs`, `payments` | `payment.paid` (exists) | Only course fees exist, not session fees (D7). The app must reopen at the right screen with the result. |
| 9 | Next mark reaches student, parent, tutor | A / W | `attempts`, `submissions` | marked: student only | A tutor must **not** see a learner's marks by default. Proposal: opt-in per tutor and subject (new `tutor_mark_shares`), off by default. |

## 2. Teacher marks, and everyone knows

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Teacher | W marking page; A (Teach tab) | `submissions.update(grade, feedback)` under RLS | trigger `notify_assignment_marked` (student) | |
| 2 | Student | A (Learn, marked) | `submissions` | push when push exists | No push. |
| 3 | Parent | A (child page) | `child_overview` returns class percentages and exams | none today | The marking trigger does not tell guardians (new call to `tell_guardians`, kind `child.marked`). The child page shows no single mark or feedback (new `child_marks(student)`). |
| 4 | Term report card fills itself | A, W | `report_card(user, term)`, published by the admin | `report.published` (exists) | |

## 3. Lecture, then lab, then back

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Teacher links a lab in a lecture | W (course editor, Lab choice) | `lessons.lab_id` (exists) | none | Nothing new: the link already exists. |
| 2 | Student on a phone taps the lab | A | the app's lab list (11 native labs) | none | A `phone` flag on each simulation so the app knows which run on a phone. |
| 3 | A heavy lab: "open on a big screen" | A | new `send_to_my_computer(link)` | a notification to the student themselves | New. Email only if you provide an email service (D5). |
| 4 | Student does the lab on the computer | W | `lab_progress` today | none | Needs a saved result: new `lab_results(user, lab, lecture/course, summary, at)`. |
| 5 | Result shows on the phone and in the teacher's list | A, W | new view for the teacher's class | marked or "lab done" to the teacher | New. |

## 4. School notice, then home

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | School admin posts | W (the Notices page) | `news` (`school_id`) | **none today**: no trigger on `news` | A trigger or function that notifies the school's students and linked parents (Phase 3). |
| 2 | Student and parent read in their language | A | `notifications` | text stored in one language | New `profiles.lang` and `notifications.template` + `params`, so each device shows the reader's language. |
| 3 | Admin sees who read it | W, A | new `notice_reads`, `notice_read_counts(notice)` | | New. |

## 5. Competition, from poster to certificate

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Student scans a QR poster | opens `https://<site>/#...` | route table | | The app registers no web links, so the phone opens the browser. Needs Android App Links and iPhone Universal Links (your signing details). |
| 2 | Teams up with friends from a club or school | A | `make_competition_team`, `join_competition_team` (exist) | `competition.team` (exists) | New `team_suggestions(competition)`: same school or club only, first name and initial. |
| 3 | Quiz rounds | A (today the app opens the website) | `competition_questions`, `submit_competition` | `competition.advanced` (exists) | Native quiz screen. Answers are checked by the database. |
| 4 | Lab rounds | W (big screen), A for the entry | `submit_lab_result` | | |
| 5 | Results live | A | `competition_boards` | | Refreshes only when opened. Poll first, Supabase Realtime later. |
| 6 | Certificate shared to Telegram | A | `competition.certificate` (exists), `verify_certificate` | | Share a link through the phone's share sheet. |
| 7 | School and club pages show the win | W, A | to check | | |

## 6. New family

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Downloads the app, signs up as a parent | A+W | `signup.mjs`, Supabase sign-up | | The app has sign-in only. |
| 2 | Links a child with a code | A | `use_family_code` (exists, in the Family tab) | | |
| 3 | Sees school, classes, today's attendance | A | `my_family`, `child_overview` | | "Today" is part of 30 days; school notices are missing (journey 4). |

## 7. New tutor

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Signs up on a phone | A+W | `signup.mjs`, `accept_tutor_agreement`, `submit_tutor_profile` | | |
| 2 | Intro video from the camera | A | `set_tutor_intro` (stores a link) | | A storage bucket, size and type limits, and an upload from the app. |
| 3 | Askolar team checks | W | `#my/admin/tutors` | `tutor.submitted` (exists) | |
| 4 | First request arrives | A | `tutor.request` (exists) | push | No push. |
| 5 | Course building suggested | W | | via `send_to_my_computer` | New. |

## 8. Teacher morning

| # | Who | Where | Table / function | Notification | Missing today |
|---|---|---|---|---|---|
| 1 | Opens the app: today's classes | A | "Next up" | | A timetable table (to check) and `next_up()`. |
| 2 | Attendance, two taps per class | A | `save_attendance` (exists) | | No phone screen. |
| 3 | Hand-ins waiting | A | Teach tab (done) | | |
| 4 | Answers last night's lecture questions | A | lecture questions and `notify_lecture_answer` | | No phone screen. |
