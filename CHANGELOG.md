# Changelog

## Slides, one bar of filters, progress graphs, and a page for people who teach (December 2026)

- **Learn, Tutors, Compete and Schools open with a panel of slides.** It turns by itself every eight seconds, stops at the first press, and does not turn for people who asked for less motion or less data. Tutors starts with a checked tutor as parents see one, then who can help, then a try at "parents decide". Learn has subjects, the inside of a course and the class code. Compete has a question, what closes first and how schools take part. Schools has the school page, a week and marks over a term. Where there is nothing real to show, the slide says "Example".
- **`#tutors/teach` (`/tutors/teach/`) is a new page for people who teach**, with the birr calculator, how to start, what they can offer and common questions. The calculator is no longer on the page for families. The menu, the footer and "I want to tutor" lead there.
- **Filters are one joined bar with choices** in place of rows of buttons, on Compete, Learn and Tutors.
- **Progress graphs.** A student sees marks over time, the average in each subject and the labs they finished (on Marks and on the Journey page; the first one in the school portal too). A parent sees a child's exams and classes, and a teacher sees the average mark of each exam. They show a value on hover, touch and with the arrow keys, and the same numbers as a table. They use only what that person could already read, and with fewer than two marks the box says when the graph starts.
- **One soft accent colour**, teal (`--fresh`), marks what is chosen and what moves. Buttons and links stay navy.
- **The Google button, icon tiles and avatars** are at full strength.
- The demo student has three older results, so the graphs can be seen in demo mode.
- The build now stops when a script inside `index.html` cannot be read.
- The code is `space/slides.js` and `space/graphs.js`, loaded only where they are used. The new words are in Amharic, Afaan Oromoo and Swahili (`lang/fronts-words.js`); please have native speakers check them.
- No database change.

## Pages that answer to a press, and pictures on the labs (December 2026)

- **A tutor's page has "Plan your sessions".** Press the times that suit you, choose the subject and the length, and see what a week costs. The request form opens with all of it filled in. A visitor's plan is kept while they log in. A child's request still goes to a parent first.
- **The list of tutors** shows each tutor's free days, can be filtered by day, and puts up to three tutors side by side.
- **Competitions** are shown on one line of time; press one to see its dates. On a competition's page you choose how you want to take part and see the steps, the warm-up starts when you reach it, and the leaderboard can be searched and says how far the next place is.
- **Learn and Schools** show one answer as the student, the teacher, the parent and the school see it. It is an example class and nothing is saved.
- **Labs have pictures**, the same ones the phone app uses, in light and dark. The coloured stripes on the lab page and in the menu are gone.
- **The menu bar** keeps the mark when it is drawn again after the page (it was lost on a second visit). It marks the page you are on once, under the whole item, and all its items have one shape. The cup's banner is navy instead of purple.
- The code is `space/lively.js`, loaded only on these pages. The new words are in Amharic, Afaan Oromoo and Swahili (`lang/fronts-words.js`, `lang/compete-words.js`); please have native speakers check them.
- No database change.

## The logo's navy, and new log-in and sign-up pages (December 2026)

- **Colours follow the logo.** Its navy (`#101a3a`) is used for words, dark blocks, the footer and night mode; buttons and links are the same shade one step lighter (`#1b2c66`). Pages are white with clearer lines, and pale parts are tinted blue instead of grey.
- A brand colour saved in Admin as `#132f7c` now counts as the default, so the live site takes the new colours without a change in the database. Any other colour chosen there still wins.
- **Log in and Sign up share one layout**: a pale side that says where you are, with short notes that slide past and the logo faint in the corner, and the form beside it. The button is the only strong colour. The kinds of account are a short list. The two password boxes stand side by side on a wide screen and one under the other on a phone. Nothing about how login works has changed.
- No database change.

## One colour pattern on every page (December 2026)

- **One blue** (`#2c4674`, a soft blue-black) for everything you can press, instead of near-black on some pages and bright blue on others. Its pale tint is used for banners, icon tiles and what is chosen; navy for words, dark banners and the footer; white and cool grey for the rest.
- **Subjects, competitions and tutors no longer bring colours of their own.** Each subject has one icon, the same on every page. The colours inside the simulations stay, because they teach something. A competition's colour is still used on the picture people share.
- **Green, amber and red only mean something**: right or done, soon, and late or wrong. They are quieter than before, and set in one place (`--ok`, `--warn`, `--bad` in style.css).
- A school that chose its own colour keeps it. The other looks in Admin still work, and the colours by language too.
- Book covers are shades of the same blue. The packed book reader closes with either kind of address. The key under "My Journey" shows icons.
- White words on pale blocks at night are fixed: buttons and blocks with white words use a blue that stays dark (`--solid`).
- The phone app takes the same colours from `tools/build_skins.py` at its next build.

## Learn, Tutors and Compete you can try at once (December 2026)

**Learn, Tutors and Compete answer to a press (no database change).**
- Learn shows courses anyone may open: eleven short courses made of our own labs, and courses by tutors. Choose a subject or a grade, and look inside a course before starting. Students find them under their school's courses, with what they have finished. A school's own courses stay private to the school.
- Tutors: press a subject, a grade and online or in person, and see at once who matches; the list below follows. Tutors can see what their own price and hours come to. While no tutor is listed, the page says so and invites people to teach.
- Compete: a practice question from the labs is there at once, marked with the reason, and the competition that closes first is next to it. The questions are shared with each competition's own page (practice.js).
- Compete's buttons and chosen tabs are a clear blue instead of near-black. The red line on the Learn page is gone.
- A competition that people may enter alone or in a team says so: "On your own or in a team of up to 3".
- The words Google reads on /learn/ list the same courses.

## A new competition page (December 2026)


**Each competition's page is new.** The countdown and the one thing to do next (join, make a team, start, see your score) are now together on an entry pass: beside the title on a computer, right under it on a phone. It stays in view while you read when it fits the screen.
- **Four tabs** instead of one long page: Overview, Prizes, Rules and Leaderboard. The arrow keys move between them.
- **A line with the dates** shows how far the competition is: open, closed, results.
- **Prizes stand on a podium**, and the judges' criteria show how much each one counts.
- **Warm up first:** three questions from the labs, marked at once with the reason, for science and maths competitions. They are never the competition's own questions. The questions are in English only.
- **Add to calendar** saves the dates in the phone's or computer's calendar. Sharing (link, picture, poster) is folded into one button.
- Your own place shows on your pass, and scores have bars.
- A competition for one school, and a draft, use the same page. The older second page is gone.

**The list of competitions:** the one that closes first is large and comes first, each card shows its day and how much time has passed, and a longer list has a search.

The page's code is fetched when a competition opens, so the first visit is lighter (296.6 to 288.3 KB of scripts). New words in Amharic, Afaan Oromoo and Swahili need a native speaker's check. No database change.

## One site for visitors and for Google (December 2026)

**The separate pages made for Google are gone.** `/about/`, `/labs/`, `/tutors/`, each lab and the other public addresses now open the site's own page, with its menus. The words a search engine needs are in the same page: a visitor can read them before the scripts arrive, then the page of the site takes their place and carries on with what it does not say itself (a lab has them folded under it).
- A visitor who comes back opens these pages from the saved copy, which is faster and leaves the extra words out.
- **Learn is at `/learn/`** instead of `/app/learn`, with its own words, so it can be found in a search too. The older address still opens it. No school can take the name: it was already kept.
- The subjects have addresses too (`/labs/physics/`), and pages opened inside Telegram and similar apps start on the right page.

**Schools and competitions can be found in a search.** A school's address (`/<school>`) and a competition's (`/compete/<id>`) carry their own title, words and preview.
- A school is listed when it chose to be public, is not a demo, and its short line and About text have at least 200 characters together. A competition is listed when it is public, not a draft, not a demo, and its summary and rules have as many.
- No notices, results, winners or names of students are in these pages. They ask the database only for what a visitor may read, with the public key.
- `/sitemap-live.xml` lists them and keeps itself up to date.

**The speed test page** can measure the download again. It had stopped when the addresses changed.

No database change. The phone app's next build also opens `/compete/<id>` links.

## Real addresses, and a clearer list of schools (December 2026)

**No more `#` in the address bar.** On the live site a page now shows a real address: `/labs/ohms-law/`, `/tutors/`, a school's own `/<school>`, and `/app/<page>` for the pages of a person's account. Reloading, Back, Forward, offline use and copied links all work with them.
- Every old `#` link still opens: posters, messages, notifications and the phone app keep working. The address is tidied after the page opens.
- The public pages are the same addresses a search engine already lists. A person's own pages (`/app/…`) carry a "noindex", because they hold school work and marks.
- Inside the phone app, in a frame and on a test computer nothing changes.
- The phone app's next build also opens the new addresses.

**The list of schools** puts your own school first with its everyday links, then the other schools under their region, and the demo schools under a heading of their own. A long region shows eight schools and a button for the rest; a search looks through all of them. With schools in several countries, each region says which.

**An update that stops half way** (the internet drops while a new version is being saved) no longer replaces the version that works: the old one stays until the new one is complete.

**A student's school menu** is one short list again: "Find your school" is no longer in it, because the student already has one.

## The school's timetable (December 2026)

- **Timetable** (`#my/school/timetable`): the school's admins set the days the school is open and the time of each lesson, then press a time of the week to put a lesson there, with its teacher and room. Two lessons of a section can change places.
- **Fill the week** places the lessons by itself from a short list (subject, teacher, room, lessons a week), for one section or all of them. Lessons already placed stay unless the admin lets them move. What does not fit is listed, never forced.
- No teacher, room or section is used twice at the same time. The database checks this, not only the page.
- Teachers see their own week first and can open any section or teacher; students see the week of their section; a linked parent sees the week of the child. The home pages of students and teachers show the next three lessons and skip the school's holidays.
- On a phone the week is shown one day at a time. Any week can be printed.
- In the side menu of teachers, Timetable takes the place of Calendar, which is now under More.
- Database: `20270210120000_supademy_school_timetable.sql` (only adds; needs `20270208120000`). Until it is run, the page says that the database needs an update and the home pages show nothing.

## Marks go up the school (December 2026)

Needs migrations 20270208120000 and 20270209120000, in that order.

- *Marks and reports* (`#my/school/reports`), one page for the whole chain: a teacher hands in the marks of a class for a term; the homeroom teachers of its students see what is in and what is missing; the head of the department approves the marks or sends them back with a reason, one class or all at once; the head sends the department's report; the director reads it. Each person sees only their part, with one button on each line. Heads' own classes, and teachers without a head, are checked by the school's leaders.
- **Waiting for you** on the school's first page lists what each member of staff has to do, and nothing when there is nothing. A late teacher can be reminded with one press, once a day.
- **Set up the term** makes the assignments, quizzes, tests and final exam of a class in one go, and for the teacher's other classes too. In the gradebook a column copied from Excel can be pasted, and the marks handed in from the same page.
- Nothing is locked: a mark changed after it was handed in shows as changed. No existing rule changed.
- The school admin's menu is seven pages again; the rest is under More.

## The school office (December 2026)

Needs migration 20270208120000.

- *Staff and offices* (`#my/school/staff`): director, principal, vice principals, registrar and titles; departments with a head; the school's admins can pause an account and restore it. An office gives a view, never more rights.
- *Whole school* (`#my/school/office`) for the school's admins, director, principal and vice principals: attendance today, marks entered, results published, every teacher and class. A head of department sees the same for their department only.
- *Section portal* (`#my/school/section`): a section's students with their results in every class, one press from the gradebook. A student sees their own section and results.
- *Results with a code* (`#results`): the homeroom teacher or an admin prints a slip for each student; the code on it opens that student's published results for one term without an account. The database keeps only a fingerprint of a code.
- Until the migration is applied, these pages say that the database needs an update; everything else works as before.

## The body from a corner, and labs that fit the window (December 2026)

No database change.

- **The human body stands in an isometric view:** the whole body, seen from a corner above. The new **3D** button brings that view back; Front, Side and Behind are still there.
- **Tap an organ and the camera flies to it** in one glide. **Look inside** goes on into it while the rest of the body fades, and each step to tissue, cell and molecule zooms through the ring. Devices without 3D get the same journey in the flat drawing, and people who ask for less motion get none of it.
- **On a computer the whole picture of a lab fits in the window.** Titles and bars take less room, and the body's project bar stands under the lab.
- **The labs on the home page are whole too:** the phone there no longer cuts the pendulum, the unit circle or the body at the edges, and the body stands in the same isometric view, there and on the Labs page.
- **A lab opens at the top of the window** and stays there while the labs above it load.

## The logo in search results (December 2026)

No database change.

- **A logo Google can show:** the blue mark on a white circle with clear corners, as `favicon.ico` and at 96 and 192 pixels, which is also the icon in the browser tab, and on a full white square of 512. Before, the only picture was 32 pixels, smaller than the 48 Google asks for, and `/favicon.ico` was missing. The icon of the installed app stays blue. `tools/make_icons.py` draws all of them.
- **An open menu stays open** when the top bar is drawn again while the page is still loading, and no longer hides the whole row of menus on narrow screens.

## Clearer menus at the top (December 2026)

No database change.

- **Every drop-down is built the same way:** groups with a heading, side by side, up to eight links. The title band and the advert panels are gone.
- **Compete lists the competitions:** open ones by their last day, then the coming ones, then the latest results, each with its date and the number who joined.
- **The account menu** starts with My Supademy, My profile and your school, then the settings, then Switch account and Log out. The language buttons no longer run over the edge. "Open this page on my computer" is hidden on a computer.
- **The line under each link** is now in Amharic, Afaan Oromoo and Swahili too. **Please have native speakers check them.**

## About Supademy, for everybody (December 2026)

No database change.

- **Both About pages** (`#about` and `/about/`) describe Supademy for any subject and any country, and name no town. The one in the app now shows everything in Supademy as cards, in all four languages. **Please have native speakers check the new mission sentence.**
- **The old record of the first club** (its name, mission and address) is no longer shown. Saving Administration > About Supademy and team once replaces it for good.

## A home page that is there at once (December 2026)

No database change.

- **The home page no longer jumps while it loads.** Until the scripts had arrived, only the top bar and the bottom bar stood there, and then the page pushed the bottom bar away. A visitor reading English now sees the home page at once. Somebody signed in, or reading another language, still waits for the scripts, without the jump. On a slow phone the first words appear after about 2.3 seconds instead of 4.8.
- **Fixed:** on a first visit the page had the wrong colours until the scripts had arrived.
- **Supademy is described for any country and any subject.** The titles, descriptions, shared picture and public pages no longer say "STEM" or "in Ethiopia". What belongs to one country has its own page, beginning with `/books/ethiopia/`; another country is one entry in `COUNTRIES` (`apps/web/pages.mjs`).
- **A sign-up page with an address of its own**, `/signup/`, and clearer names for the links at the bottom of the home page, so that Google can offer them under the result for Supademy. Google decides whether it does.
- **Bing can be told about new pages:** `node tools/tell-search.mjs --send`, after a publish that changes them.

## Being found on Google and Bing, stage 2 (December 2026)

One small database update, which can wait: `20270207120000_supademy_reserved_page_names.sql`, after `20270206120000`. It keeps a new school from taking the address of a page.

- **49 pages have an address of their own**, with all of their words in the file: `/labs/`, one page for each subject and each of the 35 labs (`/labs/ohms-law/`), `/tutors/`, `/compete/`, `/books/`, `/schools/`, `/parents/`, `/how-it-works/`, `/about/`, `/help/` and `/privacy/`. They are in the sitemap and linked from the foot of the home page.
- **A lab's page is made from the lab's own lesson**, so the two always agree. Its button opens the lab.
- **Nothing in the app moved.** Every `#` link opens what it opened before, in all four languages. Without internet, a page's address opens the same page of the app.
- The words are in `apps/web/pages.mjs`. There is no contact page and no terms page yet: they need a real contact and approved terms.

## Being found on Google and Bing, stage 1 (December 2026)

No database change. Findings and the plan: `docs/seo/1-findings.md`.

- **The home page says what Supademy is** in its title and description, names supademy.com as the main address, and a shared link to it now has a picture.
- **`robots.txt` and `sitemap.xml`** are made by the build. The sitemap holds the home page only, until the other pages get addresses of their own.
- **A made-up address answers 404** instead of "OK". A school's address opens as before; written with capital letters it now works too. Schools' pages, share pages and the 404 page are kept out of search results. If the check cannot be made, the address answers as it did before (`netlify/edge-functions/address.mjs`).
- **The name in one place:** `netlify/lib/site.mjs` holds the site's name, address and public pages. The website's build, the preview cards and the share pages read it from there. The phone app, the database's texts and the other functions' messages still have their own.

## Supademy, January 2027 update 2: labs in every language and a first day with content

Needs three small database updates, `20270204120000` to `20270206120000`. The starter content is separate and optional: `backend/supabase/content/supademy_starter.sql`.

- **Labs in Amharic, Afaan Oromoo and Swahili:** the names of controls, choices and readings are translated, on the website and in the phone app. Long explanations, formulas and the titles of outside (PhET) labs are still in English. **Please have native speakers check the words.**
- **Starter content by Supademy itself:** five free courses with 23 lessons and four practice tests, a class with three lab challenges, a club, a competition in three rounds, a maths quiz and two news items. No invented people, scores, reviews or prizes. One file adds it, another takes it out again.
- **Three labs that were missing from the live list** are added: the machine workshop, making electricity, and geometry by hand. A check now makes sure every built-in lab is in the database's list.
- **Fixed:** the home page made everybody download the Amharic font (190 KB), also people who read English.
- **Fixed:** running `ALL_IN_ONE.sql` again would stop as soon as somebody used Swahili, and it put people without a school into the default school.

## Supademy, January 2027 update: Swahili, midnight blue and an iPhone look

Needs one small database update: `20270204120000_supademy_swahili.sql`, after `20270203120000`. Until then everything works, but an account does not remember Swahili on another device and notifications come in English.

- **Swahili** is the fourth language, on the website and in the phone app. Rarely used pages, messages from the database and the words of the book maker are partly still in English. **Please have a native speaker check it.**
- **Midnight blue (`#101A3A`) is the colour of Supademy**, with a new mark: a folded ribbon S.
- **Home page:** an iPhone shows Labs, Learn and Tutors in turn, and the headline and a faint drawing behind it change with it. The Ethiopic letters are back.
- **Colours by language:** Amharic shows green, yellow and red, Afaan Oromoo black, red and white, Swahili a woven pan-African band, on the website and in the phone app. Buttons keep the brand colour, English stays midnight blue. Only the admin turns each one on or off, in **Site and branding**; a school's or a person's own colours come first.
- **On a phone:** a shorter menu behind the three lines and a floating bar. The phone app has large titles, grouped lists and a floating glass bar.
- **While a page is getting its data** it shows moving grey bars instead of a blank page.

## Supademy (December 2026): a new name, a clearer face and more to choose

Askolar is now **Supademy**. The version with the old name is kept on the branch `askolar`. Needs one database update: `20270203120000_supademy_competition_money.sql`, after `20270202120000`; until then the money part of competitions stays hidden.

**The name.** A new mark (a rising S with a spark), one royal blue for everything you can press, and the new name on every page, certificate, message and link. Old links (`askolar://`, the old address inside the app) still open. The phone app has a new id, `com.supademy.app`, so it is installed as a new app.

**Easier to find your way.**
- **The home page** leads to a place in one tap (labs, lessons, books, tutors, competitions, schools) and shows physics, maths and biology labs in a slider.
- **The bar on a phone:** Home, Learn, Labs, Tutors, Me. Competitions are on Home.
- **Dashboards:** shortcuts each person chooses, one panel for a student's work, and the week by day.
- **Labs in order:** the project studios first, then each subject.

**Reading.** Choose a sentence or a paragraph in a book, lesson, lecture note or activity, and a helper opens beside it: explain it simply, give an example, ask me a question, put it in Amharic or Afaan Oromoo, or ask your own question. The library is easier to look through.

**Your own look, and your school's.** Eight looks, any colour, corners, text size and three settings for easier reading (website); looks, colours and corners (app). A school chooses its look and which products it uses, for its people and at its own address, `<school>.supademy.com`: see `docs/ops/school-addresses.md`.

**Competitions that sponsors can pay for.**
- The organizers say how much a competition needs, what for, and which part (30% at most) they keep for their work. Everyone sees it before giving.
- An adult offers an amount; the organizers say yes and where to send it; the sponsor sends it; the organizers confirm and write down what it was used for. Supademy holds no money. Taking part stays free.
- **A playground** for schools: six ready ideas, a live poster, prizes and a goal, in a few taps.
- In the phone app a sponsor can do all of this; the organizers' money page is on the website.

The new words are in Amharic and Afaan Oromoo. **Please have a native speaker check them.**

## Askolar 3.4 (in progress): one connected system on phone and big screen, see `apps/mobile/ROADMAP.md`

Where it stands and what to do next: `docs/restructure/results.md`.

**Paying a tutor with Telebirr and other ways, and a proper earnings page (needs a database update: `20270202120000_askolar_pay_ways.sql`, after `20270201120000`).**
- **A tutor says once how they are paid:** Telebirr, CBE Birr, M-Pesa, Commercial Bank of Ethiopia, Awash, Dashen, Abyssinia, Cooperative Bank of Oromia, another bank, or cash. It counts for every course and every session.
- **A family pays in two steps:** send the money to the number shown (with a Copy button), then "I have paid" with the payment number from the message. The tutor confirms, and a course opens.
- **Who sees the number:** only someone with a fee to pay that tutor right now. For a child's session that is the parent, not the child. The tutor gets a notification whenever these details change.
- **A payment number sent with two payments** is marked for the tutor.
- **Earnings:** birr this month, received in all, waiting for an answer and not paid yet, six months side by side, and every payment with its way and number. The website can download the list as a spreadsheet.
- Askolar still holds no money, moves none and takes no share. Online checkout (Chapa) stays off, as before.
- Until the database update is applied, the older way of paying stays.
- The new words are in Amharic and Afaan Oromoo. **Please have a native speaker check them.**

**Ask all tutors at once, and sell a course (needs a database update: `20270201120000_askolar_tutor_match.sql`, after the three from January 2027).**
- **One request, every tutor.** A family writes what they need once. Every checked tutor of that subject sees it, without a name, and the first to accept gets it. For a child, a parent says yes first. A request ends by itself after 3 days; two may be open at a time.
- **Available now.** A tutor switches it on for 3 hours. Families see it on their card, and they come first in the list.
- **Sell a course.** A tutor sets the price while making the course and says how to be paid. Students can join at any time, without waiting for a yes. A course with a price still opens only when the tutor confirms the payment. Askolar holds no money and takes no share.
- **Teach and earn** on the Tutors page explains the four steps. The checks stay as they were: ID in person, one reference and the safety rules.
- Until the database update is applied, the website and the app leave these parts out.
- The new words are in Amharic and Afaan Oromoo. **Please have a native speaker check them.**

**Simpler to find your way (website and app, no database change).**
- **A short menu:** each part of the website shows at most seven everyday pages; the rest are under More. On a phone there is one menu, with your other products below.
- **The app's Home** shows every place as a picture and a name, without scrolling.
- **Creating an account on a phone** is a short list.

**Last touches on a phone (no database change).**
- **Studios and labs:** two fingers zoom the part in the engineering design studio, the view buttons fit on one line, and messages come at the top instead of over the controls.
- **The app:** Me is two tidy lists, the filters of Books are one sliding row, and the letters behind the blue headings are fainter.
- **A school admin's Home** shows who waits to join the school.

**The studios work like a real workshop, and every lab has one bar (website and app, no database change).**
- **Undo and redo** in all five studios, by button or Ctrl+Z and Ctrl+Y (Ctrl+Shift+Z works too). Up to 60 steps.
- **A tool cabinet** with drawers and a picture on every tool: electronic parts, solids and machine parts, bonds and groups, maths keys. The investigation studio has no cabinet, because it is a form.
- **Start from…** holds the ready-made circuits, machines, molecules and functions. The **⋯ menu** holds what is used now and then: records, parts lists, files and the sound switch. The side panel only shows what belongs to the chosen thing.
- **Every lab:** Investigate, Pause, Pen and the rest, with Projects and Theatre view, in one row at the top.
- The tools have names in Amharic and Afaan Oromoo. **Please have a native speaker check them.**

**The phone app looks like the website, and has its missing pages (no database change).**
- **The look:** the website's letters, cards, gold buttons and page headings on every screen, and a new bottom bar.
- **Teachers write exams on the phone:** questions typed, pasted or suggested by the AI, copies, results by student and by question, and a sheet to share. Also their students, each with a record, and new logins and passwords.
- **Public profiles, projects, lab reports and a person's stories** open in the app.
- **AI Studio** with its seven tools, **help**, and how tutoring works.
- **A class's challenges and leaderboard:** a teacher sets challenges and marks reports; a student answers. Which mission of a lab counts is still chosen on the website.

**Books read like a story in the phone app, and whole courses written on a phone (no database change).**
- **The book reader is inside the app.** One topic at a time, with the main points lit up, the picture a paragraph names beside it, "Your turn" for activities, and "Tell it back" at the end: the website's own reader, packed with the app as the labs are. What was read once opens again without internet.
- **The library in the app:** Go on reading (each book back at its line, with minutes read today), a button that saves a whole book on the phone, a filter for the books on this phone, and reading a PDF of one's own. A lab a topic points to opens over the book and comes back to the same line.
- **Reading aloud in the Android app** uses the phone's own voice, because Android's web view has none. A phone without a voice for the book's language says so.
- A book comes through Askolar's server, and straight from the publisher when that server does not answer.
- The AI help in the reader (simpler words, translate, ask, a story to open a topic) works in the app for a signed-in person, and says it is AI.
- **Write a course on the phone:** weeks, lessons with notes, key points, a video, slides, links, a lab, an opening time and files, and homework, for tutors (My courses) and teachers (Teach). A save puts only what changed on top of the course as it is now, so a phone and a computer working on the same course do not undo each other. Subtitles, sections, fees and the timeline stay on the website and are left as they are.
- **A warning when something breaks** (`tools/ops/watch.py`, off until you switch it on, see `docs/ops/health.md`): once an hour GitHub looks at the site and the database's answer, opens one issue when they are broken and closes it when they are back.

**The labs on the phone (no database change).**
- **The list of labs in the app** has a picture of every lab for day and for night, search, subjects, your progress, "Carry on" and a lab of the day.
- **Inside a lab:** the picture stays on top and the controls below it. Drag the bar between them to give either one more room, or turn the phone sideways. Sliders and buttons are thumb-sized, and the phone gives a small tap when something is reached.
- All 34 labs also run in the browser preview of the app, as on a phone. Before, 23 of them could not open there.
- Fixed: a lab always opened light, also in the app's night mode.
- Fixed on the website too: labels that overlapped in the genetics lab, the cell's inner labels at night, the pH meter's background, and a "Drag this" hint that ran off the edge. The dice and equation-balancing labs now have a picture area that fills the full-screen view.
- The card pictures are made by `tools/build_lab_pictures.py`; run it again after a lab's look changes.

**Block a person, and the last missing pages of the phone app (migration `20270127120000_askolar_person_blocks.sql`, for you to apply).**
- **Block a person:** from Report, under a club post, a club reply or a class comment, in the app and on the website. What they write there is not shown to you any more and sends you no notification, and they are not told. Notices and events by the school's staff still show, and people who look after a club or a class still see everything in it. Undo it in Account settings (website) or under Me (app). Before the migration is applied the button answers with an error and nothing else changes.
- **Lectures in the app:** the written slides one at a time, the videos and PDFs kept with the lecture, what was said, and your own notes, saved while you type.
- **My portfolio in the app:** write it, choose a photo and which projects show, and make it public or not.
- **Earnings in the app:** what families paid a tutor for sessions and courses, and what waits for the tutor's answer.
- **Record a lesson in the app:** up to 5 minutes with the phone's camera. It is private until the teacher shows it to students.
- Fixed: every portfolio on the website named Dangila General Secondary School, whichever school the person was at.

**The first day, and the school in the phone app (no database change).**
- **A course from videos, in the phone app:** a tutor pastes YouTube links or a playlist under My courses, names and orders the lessons, and saves a draft or publishes. It is the same course as one made on the website, and sending it twice does not make two. Notes, labs, own video files and the fee stay on the website.
- **Switch account** on the website, in the account menu and in Settings. The login page then lists the accounts used on this device; a press fills in the username. Only the name is kept, never a password, and only after Switch account: logging out keeps nothing.
- "Open this page on my computer" in the account menu looks like the rows around it (it was an unstyled button).
- A teacher with no class is shown what to do first. The class form follows the class name, the code can be read on every class colour, and **Share** hands out a link (`#join-CODE`): a new student signs up with the code filled in, someone with an account joins at once.
- **Change my password** in Account settings. It asks for the current password, and other devices have to log in again.
- Tutors have a Messages page on the website, as in the app. Their home stops suggesting a first course once there is one.
- Work handed in after its due date is marked Late, for the student and the teacher.
- Fixed: after a new teacher code was made, Copy still copied the old one. The switches in Account settings ran over their words on a phone and a tablet.
- The home page and the Labs page show a lab from physics, chemistry, biology and maths in turn, not only the human body. Product pages are shorter on a phone.
- On a phone a subject is a list of its labs. Each opens as its own screen, nothing is downloaded before that, and Back returns to the same lab. The Physics page was 50 screens long.
- The search sheet closes with Escape and on a page change. One menu is open at a time.
- About 180 more phrases on the public pages are in Amharic and Afaan Oromoo.
- The pages behind the login are in Amharic and Afaan Oromoo too: 375 more phrases (labs for teachers, project briefs, competitions, challenges, school settings, tutor safety) and the titles and descriptions of all 34 Askolar labs. A native speaker should check them. A visitor downloads only their own language's words.
- 407 phrases that had an Amharic version but no Afaan Oromoo one (labs, exams, class pages, reports) now have both.
- In the phone app the labs have their titles, descriptions and grades in the language of the app.
- Administration: the list of labs is folded by subject and can be searched, and the team's home lists only the labs somebody used. On a phone the labs list was 34 screens long.
- The phone app has its own screens for creating an account, the school portal (year, sections, calendar, report cards, family codes, how people join), Explore (feed, clubs, stories), writing a post or a story, reviewing a tutor, moving a lecture and downloading your data.

**The school system inside the phone app (no database change).**
- The School place is a portal for each kind of person: a student, a parent, a teacher and a school admin each see their own tiles, and they open app screens.
- School admins: school year, sections, calendar, families, joining, classes, settings, and the school's own page with its look.
- A class has its own page: posts, class work, people, comments and the class code. Teachers make and change classes there. Students see other students as first name and initial.
- Gradebook: tests with a weight, a score for each student, and the average. Students see their test marks in Learn, under Marked.

**More of Askolar inside the phone app (no database change).**
- Explore: posts, clubs and stories, with writing, comments and reporting. Club leaders accept members, give roles, and pin, lock or hide posts.
- Sign up for every kind of person, change my password, download my data, and check a certificate by its code.
- Compete: lab and project entries, who you compete for, the rules and the prizes. Tutors: write a review. Teachers: change the time of a lecture.
- Links to a class, a club, a story, Explore and a school's old address (`#academy/...`) open the app's own screen.

**Nothing typed is lost (website and phone app, no database change).**
- Exam, quiz, activity and assignment answers are kept on the device until they are handed in, for the person who wrote them only. Before, closing the page lost them, and the next person in the same browser tab could see exam and quiz answers.
- An exam keeps its clock when sending fails. After the time is up the kept answers can still be sent, unchanged. If only the reply was lost, sending again does not use a second attempt.
- Teachers: unsaved work in the exam and course editors comes back after a closed page. If somebody saved in the meantime, the editor asks before it shows your version.
- Fixed: an empty option in the middle of a question could move the right answer to the next option when the exam was saved.
- The number on Learn, Marking and Requests changes as soon as the work is done. A tutor's page shows subjects, price and free times first on a phone.

**Clearer dashboards (website, no database change).**
- Buttons at the top of a page sit side by side again. Faint text on the dashboards can be read, in light and dark; the browser test now also reads text on coloured backgrounds.
- A wrong dashboard address goes to the page it means, or offers search and places to go. Parents land on My family.
- Empty pages say what is true: a student without challenges is no longer told that they tried them all, and the exams page says how to begin.

**The phone app: labs, courses and schools inside the app (no database change).**
- Every built-in lab is packed in the app and opens without internet, in three languages.
- **Keep on this phone** saves a course and its lessons for reading offline. A data-saving switch waits for a tap before it loads photos.
- New screens: my certificates and levels, school pages, tutor courses, and a tutor's own courses with the requests for places.
- A link to a course or lesson opens the app's own screen. Pages made for a wide screen say so.

**Easier to read, in every language (website, no database change).**
- The sign-up heading, the login panel in dark mode and other faint text can be read. A new browser test keeps it so, in light and dark.
- About 830 more phrases are in Amharic and Afaan Oromoo, among them the home page, the subjects, sign-up, help, the tutor safety rules and the book list. A native speaker should check them.
- A lost connection is said in plain words. A book that is slow to arrive offers other ways to read it after 20 seconds.
- Messages no longer stay over the menu on a phone. "Due soon" also lists course assignments. Teachers see hand-ins from the courses they teach.

**Fewer dead ends, and a lighter first visit (website, no database change).**
- Everyday addresses such as `#courses`, `#join`, `#maths` and `#marks` open the page they mean. Any other wrong address offers search, close matches and the main places.
- Search also finds textbooks, tutors, tutor courses, competitions, schools and clubs. Labs, pages and books are found without internet.
- Help has 14 answers in five groups, with a search box and a button to the right page.
- The school, family and Administration pages load when they are opened. The scripts of a first visit went from 299.7 to 283 KB.
- An empty blog suggests three first posts. Panels no longer begin with a wide gap. The menu and the page both say Marks. Parents read their own wording.

**The phone app, ready for the stores (Android and iPhone, no database change).** It waits for your accounts and keys: `docs/mobile-release.md`.
- Website pages inside the app now work as they do in a browser: their questions, file buttons, camera and microphone, and saving a file. Videos, live classes and labs of other sites stay in the page on an iPhone.
- A book with a PDF says **Read here** and opens in the reader inside the app.
- **Alerts on this phone:** a card in the notification settings turns them on or off. Signing out takes the phone off the account. They need a Firebase project.
- Android: Askolar's own icon and start screen, signing for Google Play, and nothing of the app in cloud backups. iPhone: Apple's privacy file, alerts, links and a start screen.
- Shared links can open the app once two values are set in Netlify.
- GitHub now runs the app on an iPhone simulator and an Android emulator, and can make the store builds when you start it by hand.

**Tutors make a course from their videos (website, one new migration: `20270125120000_askolar_tutor_videos.sql`).**
- **My courses > Course from videos:** paste YouTube links or one playlist, or choose video and PDF files, name the lessons, save. A line without a link starts a new week. Titles are fetched on the live site; in demo mode the tutor types them.
- The result is an ordinary tutor course, so notes, labs, fees and places work as before. An unfinished course is kept on the computer. **Lessons** on a course adds more in the same way.
- A tutor can put a YouTube channel and up to 6 videos on their public page. Nothing is loaded from YouTube except the small pictures until a visitor presses one, and with low data not even those.
- Until the migration is applied, the course maker works and the YouTube part of the profile says it comes with the next update.

**Three new labs (website, no database change).**
- **Make electricity:** push a magnet through a coil by hand, give a village 220 V at 50 Hz from a small dam, then send power to a town without losing it.
- **Machine workshop:** lever, pulleys, gears and a four-stroke engine, each moved by hand.
- **Geometry by hand:** the angles of a triangle, Pythagoras, five circle theorems, and measuring a tall object with one angle.
- Each has missions, a guided investigation, readings to record and project ideas.

**The tutor's profile form (website, no database change).**
- The form is laid out in full again: its Save button had shrunk to a thin strip. On a phone, Save now stays above the bottom bar.
- A price of 0 reads "Free" instead of "0 birr/hour".
- Teachers no longer see My progress and My lab reports in the Labs menu; those pages are for people who learn.

**Labs on a phone (website, no database change).**
- No mission is ticked before the student does something. The circuit designer and Math Studio used to complete one as they opened, and a ready-made circuit no longer completes any.
- The circuit designer draws a wide circuit smaller, so it fits the screen. The caption under the titration flask is no longer cut off.
- Small buttons, tabs, filters and switches are at least 44 px to the finger on touch screens. A chosen filter uses the ink colour instead of pink-red.
- The short address `#compete` opens the competitions.

**No more dead ends (website, no database change).**
- Parents, tutors and people waiting for approval can open My progress, My projects, Start a project and Templates in Labs. The page already offered these links but refused them. The database already lets every account save its own projects.
- A student's "The school's site" link opens. "Become a tutor" and "My requests" show only to people who can use them.
- Demo mode hides a course meant for other sections, and its work, from a student, as the real database already did.

**A calmer Labs menu, theatre view and home page (website, no database change).**
- The Labs menu lists the subjects on the left and the labs of the chosen one by topic. It loads after the page.
- The theatre view has one colour, one kind of button and lined-up readings.
- The phone on the home page now shows the current app. The Labs page opens with the 3D body from Explore and dissect.

**Projects in every lab (website, one new migration: `20270124120000_askolar_lab_projects.sql`).**
- Every built-in lab has a **Projects** part, also a tab in the theatre view: ideas to start from, **Save project**, and the projects made in that lab. A project keeps the lab's settings, its readings, a picture and the student's notes; **Open in the lab** puts the settings back.
- Each project remembers its lab. **My projects** shows the lab and can be narrowed to one. The studios (circuits, CAD, molecules, dissection, calculus) join the same lists.
- Two separate choices to share, both off at first: a link for anyone, and **Show it to my school on this lab's page**. A teacher of the student can take a project off the school's list; the student keeps it.
- Privacy fix: the page of a shared project gave a student's full name to anyone with the link. It now gives the first name and an initial, except to the student, their parent and their teachers.
- Until the migration is applied, the live site saves studio projects as before, and says that projects in other labs come with the next update. The privacy fix also needs the migration.

**Theatre view for every lab (website, no database change).** It replaces Focus.
- The picture fills the screen and stays in sight. Beside it, or under it on a phone, one tab at a time: **Controls**, **Missions**, **Investigate** or **Data**, and only the ones that lab has. Missions and Investigate keep the controls below them.
- A slim row under the picture has pause, slow motion, hide the numbers and the pen. The rest of the site is out of the way.
- **Picture only** hides the panel too, for a projector. **Full screen** hides the browser. Escape or Close gives the page back.
- On a phone, a link to one lab opens in this view straight away. Held sideways, the panel sits beside the picture.
- Balancing equations and Two dice have no single picture, so they keep one scrolling page.

**The library desk: many books ready at once (website, one new migration: `20270123120000_askolar_library_desk.sql`).**
- Admins open **Books and exams > Library desk**. A table shows which textbooks open in the reader, by subject and grade; pressing an empty place adds its PDF.
- Paste many links, one on each line, or choose many PDF files. The desk finds the book from the name or the address and says so when it is not sure. Every link and file is checked before it can be saved, and one press saves them all.
- A book can now have an uploaded PDF of up to 50 MB as well as a link. Teachers' own shared PDFs stay at 20 MB.
- **Test every link** finds the books whose publisher has moved or removed the file. The test runs on the site's server (`/api/book-check`, admins only), the same way the reader opens a book.
- An uploaded book reaches the reader in parts, like a linked one: a student downloads only the pages they open, once, and can save the whole book for reading without internet.
- Links can be tested only on the live site, and the desk is in English only. Until the migration is applied, admins cannot save a PDF.

**Nerve signals and muscles, a new lab (website, one new migration: `20270122120000_askolar_nerve_lab.sql`).**
- **Reflex:** carry the hand to a hot coffee pot. The hand pulls away before the brain knows, and both times are shown.
- **Nerve:** follow one signal along the fibre with the sodium and potassium that carry it. Move a marker, record when the signal arrives at two places, and work out its speed.
- **Gap** and **Muscle:** the messenger crosses to the muscle, and single twitches join into a steady pull that lifts a weight.
- Try lost insulation, cold, a dentist's injection, arrow poison and insect killer. Six missions and a guided lesson.
- Fixed in every lab on a phone: the sound button no longer covers the last tab above the picture.
- Usual values for a healthy adult, slowed down to be seen. Until the migration is applied, the live site does not list the lab.

**The human body: explore and dissect (website, one new migration: `20270120120000_askolar_human_body_lab.sql`).**
- **Human body explorer** and **Virtual dissection** are one lab now. The old address `#body-explorer` opens the merged lab. The migration moves what people already have under the old name (progress, lectures, class work, activities, challenges, reports, saved results, ratings) and hides the old lab; an admin's own title is kept.
- The body is a 3D model you can turn: front, side and behind. The heart beats, the lungs fill, and food moves through. Switch on one system at a time, or zoom from an organ to its tissue, cells and molecules.
- **Ten live vital signs** beside heart and breathing rate: blood pressure, blood oxygen, carbon dioxide, blood pumped, air breathed, temperature, blood sugar, energy used, urine made and the share of blood going to the muscles. They answer to exercise, a meal and the height of the place (sea level, Addis Ababa, Ras Dashen). Each one explains itself and lights up the organs that control it.
- New missions, such as "Be the brain stem": keep carbon dioxide steady by breathing for the body.
- A phone or computer without a graphics chip, or too slow for 3D, gets a drawn body with the same controls. The model is generated in the browser, so there is no large download.
- Fixed in every lab: the picture sat 76 px too low and slid over what was under it. On phones, every button in a lab is now at least 44 px high.
- The heights, rates and amounts are teaching values for a healthy adult, not medical advice.

**Read a school book like a story (website, one new migration: `20270121120000_askolar_book_reader.sql`).**
- A book with a PDF opens in Askolar's own reader (**Read here** in Books and exams). One topic at a time, in the book's own words: the sentence that carries the main point lights up when the student reaches it, and the picture a paragraph talks about stays beside it and changes as the story moves on.
- The main points gather into a thread. At the end of a topic the student tells them back with the key words hidden, then sees what comes next. Activities are set apart as "Your turn"; formulas and photographed pages show as they are printed; **Real page** shows the printed page with the paragraph lit and tied to its picture.
- Help on the way: read aloud, larger letters, day and night, lines to keep, minutes read today, and a lab when the topic matches one. With a signed-in account, AI can open a topic with a short scene, explain a passage simply, translate it, answer a question or explain a picture. It always says that it is AI, and each use counts in the daily AI limit.
- An Askolar admin gives a book its PDF (**Add the PDF** on the book). Students can also open a PDF from their own device; that file stays on the device, except a passage or picture the student asks the AI about.
- Pages already read open again without internet, and a whole book can be saved. The place in each book is kept on the device, not in the account.
- The PDF stays with its publisher. `/api/book` passes it on in parts, only for books in the library. The first visit is no heavier: the reader and PDF.js load when a book is opened.
- The reader's own words are in English, Amharic and Afaan Oromoo; a native speaker should check them. The phone app has no reader screen of its own yet.
- Until the migration is applied, admins cannot save a PDF link; books whose library link is already a PDF open in the reader, and so do PDFs from the device.

**Labs you work with your hands (website, one new migration: `20270119120000_askolar_two_labs.sql`).**
- In 15 labs you take hold of the thing itself: pull the pendulum aside, push the crate, aim the ball, tap the switch, hold the burette tap, carry the bottles over the beaker, warm the thermometer. The sliders and the keyboard still do the same. A finger that misses still scrolls the page.
- **Take a function apart** (new): derivatives and integrals broken down one rule at a time. The student picks each rule and gets a hint when it is the wrong one; every answer is checked against the numbers, and a graph shows the slope or the area.
- **Breathing and gas exchange** (new): pull the diaphragm down to take a breath, look inside one air sac, and compare Addis Ababa, Ras Dashen, asthma and emphysema.
- **Inside the heart** is redrawn: squeezing chambers, valves that open and shut, blood that waits at a closed valve, and one beat's ECG and pressure to drag through.
- **Virtual dissection** is redrawn: cut the skin, muscles and ribs with a scalpel, fold them back, lift the organs out and find what lies behind. The trail Body, organ, tissue, cell, molecule can be seen again (the site's own style had hidden it).
- Pause holds the whole picture still.
- Until the migration is applied, the live site does not list the two new labs.

**Who has read a school notice (website and app, one new migration: `20270118120000_askolar_notice_reads.sql`).** A school's staff see how many of its students, and how many families, have opened the notices screen since a notice was posted. Numbers only, never names; only a student of the school or an active adult parent is counted. Until the migration is applied, no numbers show.

**A lab opens in less than half the time (website, no database change).** On a slow phone and slow 4G, a link to one lab is usable after 4.5 s on a first visit (10.9 s before) and 1.4 s after that (7.7 s before). A lab starts when it comes near the screen instead of all of its subject's labs starting together, a linked lab on a phone opens as its own screen straight away, and the frame of an outside simulation is made when someone presses Start.

**A best straight line in every lab's data notebook.** One press draws the line closest to the readings and gives its gradient with units, where it crosses the axis, and how close the readings are to it (R²). Either side can be shown squared, rooted or as 1 ÷ x, so a curve can be turned into a straight line. The line and gradient go into the student's lab report too. Five labs now ask for it in their steps, so the law is found from the gradient: resistance in Ohm's law, the pendulum's √length, mass from F = ma, 1/f for a lens, and density.

**Lighter for English and Afaan Oromoo readers.** The front page, tutor pages and labs no longer download the 190 KB Amharic font for a few ornamental letters and names; the phone's own font draws them. Choosing Amharic fetches it as before.

**Refusals in your own language (website and app).** When the database says no (a wrong class code, a full team, a fifth photo, no exam attempts left), the 65 refusals people are most likely to meet now show in Amharic or Afaan Oromoo. They are written once in `packages/contracts/refusals.json`; a check fails if a line no longer matches what the database sends. Admin-only refusals are still in English, and a native speaker has not read the new text.

**Labs that teach: an investigation beside every lab (website, no database change).**
- Every built-in lab (29) has a lesson: predict an answer, try three things, then explain what you saw and compare it with what really happens, why, and where it matters outside school.
- A data notebook records the lab's own settings and readouts with one press, draws the graph from them, and downloads as a table. For a student, one press puts it into the lab report they already have (prediction as hypothesis, readings and graph as results, explanation as conclusion); others can print the same report.
- Classroom tools for a projector: pause and slow motion on moving labs, hide the numbers so the class predicts first, and a pen to circle things. "Focus" now opens a lab stage with the guide beside the lab.
- The buttons and headings are in English, Amharic and Afaan Oromoo. The lesson text is in English, like the simulations.
- A notebook is kept in the browser, under the signed-in person's own id; a visitor's is gone when the tab closes. Nothing new is sent to the server.
- The first visit is no heavier: the lessons and their styles load when a lab page opens.
- For teaching a class: count votes for each answer on the screen and then show what happens (not offered to students), and print a worksheet with the question, the steps and an empty table with that lab's own columns.
- On a phone, a link to one lab opens that lab as its own screen, with previous, next and exit, instead of dropping into the middle of a very long subject page.
- Three plainer labs are redrawn so the idea can be seen: pH is a beaker with its hydrogen and hydroxide ions and a dropper, Ohm's law shows the circuit with charge moving above the graph, and forces has a free-body diagram with clear labels and a person pushing.
- The reaction mixer shows the two chemicals before they are mixed, the dice lab shows the two dice, molecules are big enough to count with their symbols, and the pendulum fills its space.
- Fixed: a slider's value was sometimes drawn inside an avatar circle, and the unit circle's step button showed rating stars.

**A clearer Askolar look in Classic blue, and one button for language and theme (website and phone app, no database change).**
- The default look is a soft chalk blue with gentle gold and Bricolage headings, chosen to be easy on the eyes. A thin green, yellow and red thread, the flag's colours, runs under the top bar, along the heading cards and over the footer. Pink is gone: red alerts sit on apricot and demo labels are gold.
- The phone on the home page now plays through all six parts of Askolar: the pendulum swings, a class leaderboard shows first names and initials, a report card arrives. Its bottom bar switches screens, the matching tile below rises with it, and a faint fidel chart sits behind it. It uses no script, stops while you point at it, and stays still for people who ask for less motion.
- The home page says each thing once. The four-number strip, the six product cards and the five-step journey are replaced by "A day with Askolar": six moments from the morning register to evening reading, on a green, yellow and red thread, with Ethiopian clock times in Amharic and Afaan Oromoo. The small name above the headline is gone, "Who it is for" is four plain lists, and tutors are no longer marked "coming soon".
- Every other screen follows: page headings, greeting cards and icon tiles sit on one pale blue instead of a colour for each product, on the website and in the app. Each product page is told apart by a drawing of its subject (a pendulum for Labs, ruled exercise-book paper for Learn, fidel for Tutors, a podium for Compete, a school and flag for Schools, a shelf for Books). Colour is kept for meaning: "Next up" is a thread coloured by when (red is overdue, gold is now, green can wait).
- Counts read like a mark book: one sheet with ruled columns instead of separate coloured boxes, on the website dashboards and on the app's Learn, Teaching and child pages.
- The Labs menu on a computer is laid out in three columns (ask, find, browse), so everything shows without scrolling.
- One "language and theme" button in the top bar, on phones too: a small panel on computers and a sheet from the bottom on phones, with each language written in itself and Light, Dark or Auto. It replaces the separate day and night button; on phones, language was only inside a menu.
- The app has the same sheet on its top bar; Me has one row that opens it. Its icon is now the website's navy "A" (it had Flutter's default icon).
- "Classroom green", Lake Tana and Sunrise can still be chosen in Administration → Site and branding. The separate "Classic blue" choice is gone because it is now the main look; a site that had chosen it gets the main look.
- Also: the home page's main paragraph was not translated into Amharic, and the school admin's home tiles ran off a 360 px screen in Afaan Oromoo; both are fixed.

**Your data, and early warnings (run `supabase/migrations/20270117120000_askolar_my_data.sql` and `20270117130000_askolar_early_warnings.sql`).**
- "Download my data" in account settings saves one file with what Askolar keeps about you. The phone app links to it and shows the data to copy.
- Teachers get an "Early warnings" list of their own students, and school admins get one for their school. Each row says why: attendance under 80% (over at least five days of the last 30), two or more assignments overdue in the last 120 days, or the last three marks at least 15 points below the three before. The database decides who may see what. Both are in English, Amharic and Afaan Oromoo.

**Lesson progress in the app (no database change).** A course shows how many lessons are done, and a lesson can be marked as done or unmarked, the same marks the website uses.

**Easier to read and press (phone app, no database change).**
- Every place on every role's bottom bar, and the sheets behind it, is now checked by a test for contrast, for buttons at least 44 px and for buttons a screen reader can name.
- Found and fixed: the minus and plus buttons of the balancing lab were too small and unnamed; the hidden "back to the top" button in Books could still be reached by a screen reader; on small phones with large text the bottom bar broke words in two and cut the title short.

**Smoother moving around (phone app, no database change).**
- A loading list shows the shape of what is coming instead of a spinner, and every screen that fails to load says so the same way, with "Try again".
- Tapping the place you are already in goes back to its top.
- The keyboard goes away when you scroll or tap beside a field. If you close a piece of work before handing it in, your words are still there when you open it again (until you close the app or log out).
- Dates read the same everywhere (26 Dec, with the year only when it is another year), and a lecture row shows the time beside its date so the course name fits.

**Safe running (tools for the owner, no database change).**
- The owner can back up the database and stored files, restore them into a new project, and build a staging copy from the migrations. Restore and staging refuse the live project and databases with real accounts.
- Added a release and rollback checklist, a read-only health check (run by hand), four ready-made SQL questions for the Supabase editor, and a cost-per-student estimate. See `docs/ops/`.
- Not yet tried against a real Supabase project.

**Telegram notices, switched off (run `supabase/migrations/20270117150000_askolar_telegram.sql`).** The database side and the bot (`backend/supabase/functions/telegram/`): a person links their own private chat with a one-time code from account settings, gets the notices they get on their phone, and can stop it. Nothing is sent until you create a bot and turn it on.

**School addresses (run `supabase/migrations/20270117140000_askolar_reserved_school_names.sql`).**
- No school can take an address Askolar needs itself (`www`, `api`, `admin` and so on). Existing schools keep theirs.
- `<school>.<your domain>` can open a school's site. It is off until you set `SCHOOL_DOMAIN` in Netlify and point the wildcard name at the site. Each subdomain keeps its own sign-in.

**Shared links now show a preview (no database change).**
- A shared tutor or school link now has a card of its own (`/t/<username>`, `/s/<school>`) with the name, a line about them and a picture, as competitions and certificates already had.
- A tutor's published course has one too (`/k/<course>`: the title, the tutor and the description in plain words), with a Share button on the course page. A course a visitor may not see gets a plain card.
- Those cards existed but nothing linked to them. The Share buttons on the website (tutor page, school page, competition) and in the app now hand out the card address, which sends the person straight on to the page. The app also opens a pasted card link.

**Two more quick jobs in the phone app (no database change).**
- Teachers: questions asked on their lectures wait on the Marking tab, oldest first. An answer goes to the student, who is told.
- School admins: people waiting to join are at the top of People, with Approve and Decline (both ask first).

**A privacy page, and asking for an account to be deleted (run `supabase/migrations/20270116120000_askolar_account_deletion.sql`).**
- New page `#privacy`, in English, Amharic and Afaan Oromoo: what is kept, who can see it, which outside services are used. Linked from the footer, the sign-up forms, account settings and the app's Me tab.
- Account settings (website) and Me (phone app) have "Ask to delete my account". It says what will go before anything is sent, can be taken back, and sends the Askolar team one notice a day at most per person. Apple and Google require this to start inside the app.
- The team sees the open requests in Administration → Account requests (who, their school, their note, and whether they are under 18), removes the account in Supabase by hand and marks the request done. Nothing is deleted automatically.
- Before a store submission: add a contact address (`CONTACT` in `apps/web/assets/js/space/account-privacy.js`), say how long a deletion takes (Apple asks for that), and have the privacy text checked by someone who knows the law. The Amharic and Afaan Oromoo text needs a native reader.

**A notice is dated by Ethiopia's day (run `supabase/migrations/20270116130000_askolar_notice_date.sql`).** Between midnight and 3 a.m. in Ethiopia a new notice was dated the day before.

**Public pages opened from a link, and a lighter first visit (website, no database change).**
- A link straight to a public page (schools, tutors, competitions) could open as an empty list: the page asked before the database library had arrived. On the live site that was likely for anyone who had visited before, and on a slow connection the start-up also stopped with an error. Such pages now wait and then show their list, and a failed download of the library is tried again.
- The demo's sample data is no longer downloaded by real visitors. The scripts for a first visit went from 354 to 297 KB (compressed), inside the 300 KB target, which is now the limit the build enforces.

**Paying a tutor course fee in the phone app (run `supabase/migrations/20270115120000_askolar_my_course_fees.sql`).**
- "Fees to pay" shows what a family still owes: to a parent on Family, to a student above their classes. Nothing shows when nothing is owed.
- A fee opens to how to pay the tutor, "I paid the tutor" (the tutor confirms, as on the website) and cancelling. Online checkout, when the Askolar team has switched it on, opens the website's course page.
- Until the migration is applied the card stays hidden.
- The new Amharic and Afaan Oromoo phrases need a native reader.

**A lab result saved to its lecture, website and app (run `supabase/migrations/20270114120000_askolar_lab_results.sql`).**
- A lecture that asks for a lab now takes the result back: open the lab, then save what you found (up to 20 readings and a note), and change it later.
- On the website the readings are filled in from the lab's own readouts. In the app you type them, under "Lab for this lecture" on the lecture.
- The course's teacher sees the class's results on the website's lecture page. A student sees only their own.
- Until the migration is applied, the lecture still opens; saving a result says the school needs a database update.

**A new look, on the website and in the phone app (no database change).**
- **One warm palette, day and night:** off-white paper with white cards, forest green for what you can tap, gold for the main action, clay red only for what needs attention, and a deep green-black night. Headings are a serif (Literata, shipped with the site and the app, so it shows offline); Amharic headings use the Ethiopic font.
- **Calmer surfaces:** the decorative gradients, glows and grid patterns are gone. One woven gold-and-clay band, after the border of Ethiopian cloth, marks the top of the site and the greeting card. Labels are written in sentence case, not capitals.
- **Phones:** the header shows which product you are in, school tabs, course tabs and the library rail no longer overlap, and two front-page buttons no longer touch. The app's Home shows its places as quiet rows and tiles.
- **Night:** fixed colours in the app (sheet icons, attendance, marks, session fees, payments) are lightened so they stay readable on the dark background.
- **The app's pop-up sheets:** their buttons are full width, one per line, and no longer touch. The teacher's four numbers use the look's own colours.
- The other three looks (classic, lake, sunrise) keep their colours; they lose the same gradients.
- Two tests changed on purpose: a subject banner may now be one flat colour, and the app's greeting reads "Good morning", not "GOOD MORNING".

**Tutoring session fees, and sessions on the website (run `supabase/migrations/20270113120000_askolar_session_payments.sql`, after the sessions one).**
- **Paying a fee, in the app and on the website:** the family pays the tutor directly (mobile money, bank or cash) and taps "I paid the tutor"; the tutor answers "I received it" or "Not received". Online checkout appears only once the Askolar team switches it on, and only the server can mark that paid. Askolar holds no money. If a paid session is cancelled, both sides are told and the tutor marks the fee given back.
- **Sessions on the website:** a tutor's Schedule starts with them (set, mark done, cancel), an accepted request offers "Set a session", and a student or parent sees the next one on Find a tutor and the list on their requests page.
- **Fixed, a tutor's "Earnings":** the menu item sent the tutor back to their home page. It now shows what they received and what waits for their answer, sessions and courses together.
- A family's payment history lists session fees beside course fees. The pay functions (Netlify and the new API server) send people back to the right page after an online session payment.
- The new Amharic and Afaan Oromoo phrases need a native reader.

**Tutoring sessions in the phone app (needs the session migration below).** A tutor's Schedule now starts with their sessions: set one (day, time, length, fee, a note; filled in like the last one with that student), say whether it happened, cancel it, and open the earlier ones. An accepted request also offers "Set a session" and shows the next one. A student or parent sees the next session on Tutors and the list on their requests page, where they can cancel; a parent sees a child's. Not connected, sample sessions follow the database's rules; a database without the migration simply shows none of this. The new Amharic and Afaan Oromoo phrases need a native reader.

**Tutor sessions, database part (run `supabase/migrations/20270112120000_askolar_tutor_sessions.sql`).** On an accepted request the tutor can set sessions (time, length, fee), mark them done or cancel; the family sees them, a child's parents too, and may cancel. A tutor cannot have two at once.

**The API server on Supabase, written but not deployed (run `supabase/migrations/20270111120000_askolar_api_queue.sql` before deploying).** Sign-up, accounts, first-time setup, payments, the live classroom and error reports as one Edge Function with one error shape, rate limits and repeat protection, and a second one that does queued work (publishing report cards, issuing certificates) with retries. Nothing uses it yet: the website and app still call the Netlify functions, which are unchanged. The AI tutor is not moved. Steps to deploy: `backend/supabase/functions/api/README.md`.

**Hand in a photo of paper work (run `supabase/migrations/20270110120000_askolar_hand_in_files.sql`).** Up to four photos with a hand-in, taken with the camera or chosen, in the app and on the website; the teacher sees them while marking. They are kept in a private bucket: the student, whoever may already see that hand-in, and a linked parent. Marked work keeps its photos. Typed answers work without the migration.

**A screen asks the database for each thing once (website, no database change).** After sign-in the first screen was drawn twice and each part of it asked for the same lists: the student home made 75 requests, now 30 (Learn 61 to 24, parent home 19 to 11), measured against a local copy of the database. Also fixed: on a slow start a sign-in could be lost, and a saved login arriving late was ignored.

**A student's school work in one read (run `supabase/migrations/20270109120000_askolar_school_work.sql`).** `my_school_work()` returns classes, class posts, courses, assignments and lesson counts under the person's own row rules; the student home drops to 18 requests and Learn to 12, however many courses there are. Without the migration the website asks the old way.

**The phone preview signs in.** The web preview of the app has no server, so it refused every login. It now takes the demo people (`demo.liya`, `demo.tigist`, `demo.bekele`, `demo.tutor`, `demo.almaz`, password `demo1234`), with a button for each, and stays signed in on reload.

**One attendance rate everywhere (no database change).** The phone app left excused days out of the rate, so a parent could see a higher figure than the school (89% against 80% on the sample register). The app now counts as the website does: days there out of every day marked. A school admin whose account is an independent teacher's now gets the admin menu on the website too, as in the app. Rules both sides apply are written with worked examples in `packages/contracts/rules.json`, and tests on each side fail when one drifts.

**Signing out on the website with no network now signs out (no database change).** The page said "Logged out" but kept the login, so a reload was signed in again: on a shared computer, as the person who had just left.

**The phone app signs out properly (no database change).** Signing out with no network used to fail partway: the app stayed "signed in" and kept what it had saved on the phone. A login ended by the server (a new password, an account switched off) was not noticed either. Both now sign the app out and clear the saved data. The server case is not yet tried against a real Supabase project.

**Competition quizzes are played in the phone app (no database change).** After joining a quiz competition, "Start the quiz" opens it: the clock and the questions come from the database (without the answers), one hand-in, marked there, with your score and place. In a team only the captain hands in. Answers are kept while the app is open if you step out. Lab and project rounds still open the website.

**The phone app's live code is now checked against a real database (no database change).** A throwaway local Postgres with every migration and the demo schools is served by PostgREST, the API server Supabase uses, and the app's own screens' code reads and writes it with the row rules on: sign-in, Learn, exams, hand-ins, marking, quizzes, teams, the tutor request with a parent's yes and the chat, notices and roll call. 12 checks pass, and GitHub runs them when the app or the database changes (`backend/tests/live/README.md`).

**Preview cards for shared links (no database change).** `/c/<competition>` and `/v/<certificate code>` give Telegram and WhatsApp a title and a picture, then send the person on to the usual page. They ask only for what a signed-out visitor may read; a certificate's card never carries the holder's name. The share buttons still send the old links until this has been seen working on the live site.

**Judges mark entries from the phone (no database change).** A teacher who is a judge sees those competitions in the Marking place and in Classes. Each entry shows a code, what was written and the link, never a name; marks are given for each part of the marking list, and the database refuses one out of range or an entry from the judge's own school.

**The phone app reads with no internet (no database change).** It keeps the last answer to each read on the phone and shows it when the network does not answer, with a line that says so. Answers are kept per signed-in person and thrown away on sign-out. Sign-in, everything that writes, exam and quiz papers and answer keys are never kept.

**A parent sees what was paid for tutor courses in the phone app (no database change).** Family → Payments lists the course, the child, the amount, how it was paid and where it stands. It only reads; paying and telling the tutor stay on the website.

**Leave a competition, and confirm school teams, in the phone app (no database change).** A competition joined by mistake can be left again from its sheet, after a question; the database still refuses once it has been started. A teacher sees the school teams that wait for them in the Marking place and in Classes, and confirms one to become its coach. Both use the functions the website already uses, and both are checked against a real database (`apps/mobile/test_live/`).

**Courses and lessons in the phone app (no database change).** Learn → Classes → Courses lists the courses the database lets the person see; a course opens with its weeks and lessons, and a lesson opens in the same reader as a lecture, with a question box. Files, quizzes and the rest of a course open on the website.

**A tutor's Schedule is native in the phone app (no database change).** It lists the coming lectures of the tutor's own courses, soonest first; tapping one opens its course on the website, where lectures are planned and edited, and a `#lectures` link opens the Schedule. Every place in each role's bottom bar is now the app's own screen, except the Askolar team's three and the School place of a teacher without a school, which open the website.

**Fix: some lists in the phone app were in the wrong order on a real database (no database change).** The app's database client sorts newest or Z-to-A first unless told otherwise, so tutor chats showed upside down and the school's people list ran Z to A. Every sort now says its direction, and a test fails if one does not. Demo mode never showed it.

**Quick jobs for teachers and school admins in the phone app (no database change).**
- **Take attendance:** from a teacher's Classes, pick the section and the day (today, yesterday or up to 60 days back), mark each student present, late, absent or excused, and save. It saves through the same database function as the website, keeps any note already written, and asks before throwing away marks that were not saved.
- **Marking:** the teacher's Marking place now lists what waits for a mark, natively; a saved mark leaves Classes too. The gradebook stays on the website, one tap away.
- **Reports:** a school admin sees today's register section by section, with the rate so far; tapping a section opens it to take or change. Report cards stay on the website.
- **People:** a school admin finds anyone in the school by name or username, filtered to students, teachers or admins, and copies the teacher code. Adding, changing and removing stay on the website.
- **Notices:** a school admin reads the school's board, posts a notice (title, message, optional https link) and takes one down, from the phone. A teacher's School place is the same board, with the coming events of the school calendar.

**The phone app's Compete shows your team and your certificates (no database change).** In a team competition you have entered, "My team" lists the members (first name and initial), says whether a coach or teacher has confirmed the team when that is needed, and gives the team code to copy or send; making a team opens it straight away. Under Mine, "My certificates" lists what you have earned in competitions and labs, each with a button that shares its public checking page. The new words are in English, Amharic and Afaan Oromoo (the last two need a native reader).

**School notices reach families (database change for you to apply: `20270108120000_askolar_school_news.sql`).** When a school posts a notice, its students and their linked parents are told once each, in their own language, unless they switched the School group off; the writer is not told. A parent's **School** tab in the phone app is now its own screen: the children's schools, their newest notices and coming public events (only events the school marked public, as before). The website's Family page shows the same, and a parent's notice opens at the new address `#my/family/school`. Until the migration is applied, the app offers the website page instead, the website shows no school panel and nobody is told.

**Parents are told when a child's work is marked (database change for you to apply: `20270107120000_askolar_parent_marks.sql`).** Each linked grown-up gets "Hana: an assignment was marked" in their own language, with the child's first name only, and opens the Family page from it. A parent who switched family notices off, a link still waiting to be confirmed and a guardian under 18 are not told, and saving the same mark again tells nobody. The student is told as before. Demo mode does the same.

**Plan C, Stage 0 (documents only; nothing in the site, the app or the database changed).** `docs/restructure/`: a baseline measured on a throttled phone profile (`1-baseline.md`), where every one of the 563 files would go and what breaks when they move (`2-inventory.md`, `file-map.csv`), the design for scale, the api and the queue (`3-design.md`, `openapi.yaml`), and the decisions with the defaults in use (`4-decisions.md`), plus a phone speed test for people in Ethiopia (`latency-test.html`) and a running log (`progress.md`). The order of work is now `docs/restructure`; `mobile/ROADMAP.md` stays as the plan for the Flutter parts.

**Fix: a school's address no longer loops (live since 2026-12-03).** Opening a school's own address (for example `/tana-demo`, the one on its QR poster) or any unknown one-word address returned a redirect to the same address again and again, so the page never opened. The cause was the rule `/:school/` to `/:school` in `netlify.toml`: Netlify ignores a trailing slash when it matches, so the rule also matched the address it was sending people to. The rule is removed; `/:school` now serves the app, and a short script at the top of `index.html` takes `/tana-demo/` to `/tana-demo` before any relative file is asked for. New check `tests/e2e/regression_redirects.py` (no browser): it reads `netlify.toml`, mimics how Netlify matches rules, and fails if any address can loop, if a school address stops serving the app, or if a real file stops being served as a file; it fails on the old rules and passes on the new. This is a website change: it goes live when pushed.

**Plan C, Phase 1: the files moved; nothing else changed.** The website is now in `apps/web/` (`index.html`, `assets/`, `content/`, `share/`, `sw.js`, `manifest.webmanifest`, and the browser tests in `apps/web/tests/e2e/`); the phone app is in `apps/mobile/`, the Capacitor trial in `apps/capacitor/`, the database in `backend/` (`backend/supabase/` holds the migrations, the push function, the demo scripts, `ALL_IN_ONE.sql` and `config.toml`; the SQL tests and their runner are in `backend/tests/`), and the route table in `packages/contracts/routes.json`. 497 files moved, and git records every one as a pure rename (no line changed). Not moved yet, on purpose: the Netlify functions, the root `package.json`, `tests/tools/`, `tools/`, `docs/` and the notes at the root (Phase 5 moves the functions; decisions X1, X4 and X5 in `docs/restructure/4-decisions.md`). Every public address, `#` route, QR poster, share link and the offline helper's file list are unchanged. **What is different for people who run things by hand:** serve the site with `python3 -m http.server 8770 --directory apps/web`; run the database tests with `bash backend/tests/run_sql_tests.sh` and the browser tests with `python3 apps/web/tests/e2e/run_all.py`; run the Supabase command line from `backend/` (`cd backend && supabase db push`); the file to paste into the SQL Editor is `backend/supabase/ALL_IN_ONE.sql` and the demo scripts are in `backend/supabase/demo/`; the phone app is built from `apps/mobile`. **Netlify** now publishes `apps/web` only, so the repository's other folders can no longer be served at all (before, `/netlify/functions/pay.mjs` and `/netlify/lib/report.mjs` could be downloaded); the rules that answered 404 for folders that no longer sit next to the site are gone, and the ones for the root notes, `sw.template.js` and the browser tests stay. `regression_redirects.py` now also fails if the published folder holds anything but website files. The build tools (`tools/build*.py`, `make_share.py`) and the four workflows read and write the new places, and the migrations workflow runs the Supabase command from `backend/`. Two instructions the website showed were corrected on the way: the Setup page and the Account page told you to run `supabase/schema.sql`, which does not exist; they now name `backend/supabase/ALL_IN_ONE.sql`, and so does the Setup function's error message. The move script and the exact old-to-new list are `tools/restructure/phase1_move.py` and `docs/restructure/file-map.csv`.

**Quick wins from the baseline (no database change).**
- **A speed test for real phones:** `/speedtest.html` times the site from the visitor's own phone (page, a download, the database) in three languages and gives a result to copy. The service worker lets its requests through, so an installed phone is timed on the network and not on its cache.
- **Less network on each visit:** the phone's language is written to the account only when it differs from what was last written, not on every load. The Marking and Requests badges are now head-only counts instead of downloading every submission (answer text included) and every request.
- **Migrations workflow:** a push no longer fails when no staging database is set up; a manual run still says so.
- **Two small indexes for you to apply** (`20270104120000_askolar_speed_unread.sql`): unread notifications and unmarked work. The speed-hardening migration already indexes every foreign key, so the other gaps the baseline listed close when you apply that one.
- **Tests:** `regression_speedtest.py`, `regression_langsync.py` and `regression_badges.py` (the badge test also checks the exact live queries against a recording stand-in for supabase-js).

**Plan C, Phase 2: a build step and a lighter first visit (no database change).**
- **Build:** Netlify now runs `node tools/build-web.mjs` and publishes `apps/web/dist`. Each script is shrunk by itself and joined into a few files named by their content; the stylesheets into one. Files under `/b/` are kept by the browser for a year. The source still runs unbuilt, so nothing changes about how you work on it.
- **Fonts** (Inter and Noto Sans Ethiopic, SIL Open Font License) are served by the site, no longer by Google, and only the files a page's letters need are fetched.
- **Languages:** the Amharic and Afaan Oromoo words are fetched only when chosen.
- **Low-data mode:** follows the phone's data saver or a 2G link, or choose Automatic, On or Off on the settings page or in the menu. Lecture recordings and pictures from other addresses wait for a tap, self-refreshing screens refresh three times less often, and the labs are not downloaded in advance.
- **First visit:** the two large install icons and the link-preview pictures are no longer downloaded in advance (about 820 KB less).
- **Budgets:** the checks fail if the first visit's scripts pass 355 KB compressed (the target is 300; it is 344), one script file passes 90 KB, or the stylesheets 52 KB.
- **Tests:** `regression_langpacks.py` and `regression_lowdata.py`; the speed test, redirect and run-all checks can now run on the built site.
- **If something is wrong:** in `netlify.toml` set `publish = "apps/web"` and delete the `command` line; the plain files are served as before.

**Plan C, Phase 3 (first part): one contract that every part is checked against (no database change).**
- **`packages/contracts/db.json` and `db.d.ts`:** every table, column and function, generated from the migrations by `tools/gen-db-contract.py`; CI fails if it is out of date.
- **Every database call is checked** (`tests/contracts/check_calls.mjs`): function names and their parameters, table names, and the columns named in selects, filters and writes, in the website, the app and the server functions (177 calls, 300 table uses, 663 columns; all match). Demo mode never reaches the database, so before this a misspelt name would have shown only on the live site.
- **Shared rules written once** (`packages/contracts/rules.json`): the in-app link rule now has one copy in the website (`STEM.APP_LINK`), one in the app (`rules.dart`) and one in the push function; the notification groups and grouping, and the roles, are compared across the website, the app and the database.

**Plan C, Phase 4 (first part): the database at school scale.** Two migrations for the owner to apply, `20270105120000_askolar_speed_policies.sql` and `20270105130000_askolar_speed_reads.sql` (not run on any live project). Until they are applied the website and the app work as before, with the old queries.
- **Access rules worked out once, not once per row.** Many rules asked a function "may this person see this row?" for every row in a table, so a student's course list took more than 20 seconds with 500,000 students. Helpers now return "what is mine" once per query. Nobody sees anything more or less: `tools/check_rls_equivalence.py` compares 272,194 reads and write attempts for 26 people, before and after, and all match.
- **One call where a screen made many:** a teacher's marking count and list (their own courses only), a section's report cards, and a school's wins. Very large competition boards are worked out once a minute (ten minutes once results are out) instead of on every view, and search no longer counts every competition's entries.
- **Measured** at 1,000 schools and 500,000 students, database time only: a student's courses over 20,000 ms to 14 ms, "next up" 18,472 to 56, classes 6,602 to 10, a teacher's courses from a timeout to 25, a national board 1,167 to 18, search 240 to 15.
- **Live updates:** each signed-in person kept a subscription to changes on 27 tables, which the server checks against every subscriber. Now only an open class page or tutor chat listens, to its own rows; the bell asks every two minutes (up to ten while nothing is new) and redraws the page when it finds something; pages also refresh on tab return and every ten minutes. A new mark or message outside a chat or class page can take up to two minutes to show.
- **Guard:** CI fails on a new list read with no limit and no owner filter (22 accepted ones are listed with reasons).
- **Tools:** `tools/loadtest/` fills a local database at the target size and times the screens' queries; `tests/sql/speed_reads_test.sql` and `regression_rooms.py` cover the new behaviour.

**Plan C, Phase 5 (first part): a child's tutor request waits for a parent.** One migration for the owner to apply, `20270106120000_askolar_tutor_parent_ok.sql` (not run on any live project).
- **The rule, kept by the database:** a request from a student under 18 (or of unknown age) goes to the linked parent first. The tutor sees nothing until a parent says yes: no request, no name, no message, and no notification. A refusal is told to the child only. Adults ask directly, and in-person sessions still need a parent account.
- **Screens:** the parent's requests page shows each child's request with "Yes, send it" or "Say no", and their home and phone app say how many are waiting. The child sees "Waiting for a parent" and, with no parent linked yet, a button to link one. Demo mode follows the same rule.
- **Fixed with it:** the tutor's notification used to carry the child's full name; it now carries the first name and initial.
- **It also moves existing rows:** requests from minors that no tutor has answered yet go back to waiting for a parent, and their parents are asked. Accepted and finished ones stay as they are.
- **One limit to know about:** a parent is linked with a family code made by the child (or a teacher). A child who makes a second account as a "parent" could answer their own request; closing that needs a stronger link check (a teacher or a phone number).
- **Not covered:** asking for a place in a tutor's online course works as before (parents are told and can stop it).
- **Tests:** `tests/sql/tutor_parent_ok_test.sql` (a tutor cannot read, name, answer or message an unapproved request), the tutor browser test walks the whole flow, and a phone app test covers the parent's line. `next_up_test.sql` and `notifications_v2_test.sql` now put the newest function versions back after re-running an older migration.

**Phase 8 (first part): find a tutor, in the phone app's own screens.** Search and filter the checked tutors; a tutor's page with reviews; asking for sessions, with the safety rules; your requests and their state; a parent's "Yes, send it" or "Say no" for a child's request; and the messages of an accepted request. Shared and notification links (`#tutor/<name>`, `#tutors`, `#my/tutors/mine`) open these screens. A parent's Tutors tab shows how many requests wait, in the app and on the website's phone bar. Writing a review and tutor courses still open the website. Without a live project the app shows sample tutors, marked "Sample". Sessions, a timetable and fees are not built yet. A tutor's Requests and Messages tabs are the app's own too: accept or decline with a note to the family, finish or stop sessions (both ask first), and write to the families.

**A secret key can no longer ship unnoticed.** A new CI step reads everything a browser or a phone receives (the website's files and built copy, the phone app, the Capacitor shell, the shared contracts) and fails on a service or secret key, a private key, a database password or a bot token. The public key is allowed, as it is meant to be public. Today it finds none. Run it with `node tools/check-secrets.mjs`.

**Phase 1, part (c): notifications in your language, with settings, and "open on a computer".** Migration `20270101120000_askolar_notifications_v2.sql` (for the owner to apply; not run on any live project).
- **Written once, shown in the reader's language:** a notification stores a template and its values; `my_notifications()` fills in the text in the language on the person's profile (`profiles.lang`, set from the language switch on the website and in the app), falling back to English, then to the stored text. Older apps still get sensible English text. The first template is "your assignment was marked", plus the "open on your computer" one.
- **Settings per kind:** School and classes, Tutors, Competitions, Family: each with a switch for the app and one for the phone, on the website (Settings, Notifications) and in the app. Account, payment and safety messages cannot be turned off. The rule is enforced in the database, so every sender is covered, not only the screens.
- **Phones for push, off by default:** `device_tokens` (a token belongs to whoever signed in last), a `push_outbox`, and the switch `push_enabled` (false). A function `supabase/functions/send-push` sends through Firebase once you add the keys; it checks its own secret, forgets dead tokens, stops if Firebase refuses our key, and tries a row at most 5 times. `supabase/functions/send-push/README.md` lists what only you can do. The function is not deployed and has not met Firebase.
- **Open on a computer:** "Open this page on my computer" in the website's account menu and on every page the app shows. It puts a notification for yourself on the big screen (own pages only, 20 an hour). No email.
- **Tests:** about 65 database checks (`tests/sql/notifications_v2_test.sql`), 49 browser checks (`tests/e2e/regression_notify.py`, with a fake Supabase for the live store), 10 new Flutter tests, and `tests/tools/push_test.mjs` (50 checks of the push rules).

**Phase 1, part (d), "Next up".** Migration `20270102120000_askolar_next_up.sql` (for the owner to apply).
- **`next_up()`:** the few things you should do next, from your own data and under your own access rules (it gives nobody anything they could not already read): a student's hand-ins and today's and tomorrow's lectures, a teacher's count of work to mark, a tutor's new requests, a parent's child absent today. It returns kinds and values, never sentences, so each screen writes them in your language. Exams and rounds are left out on purpose, so it never lists every published exam.
- **In the app:** a "Next up" card on Home right under the greeting, with the late item in red, a tap that opens the right screen or page, a reload when you come back to the app, and a "Sample" label when it is not your real list. It shows nothing when there is nothing to do or when the database is not updated yet. 10 new Flutter tests.
- **On the website:** the same card at the top of each home (student, teacher, tutor, parent), built from the same function, in demo mode too. A link that is not one of the website's own pages shows but does not open.
- **Still to do:** the badge counts on the bar.

**Phase 1, part (e), switching children and accounts (app).** No database change and no rule changed; the multi-role design note (`docs/multi-role-design.md`) is waiting for your review.
- **Child switcher:** with two or more linked children, the child page has a row of names at the top that switches between them without going back. Each child's own attendance, report cards, classes and exams replace the last child's; nothing of the first stays on screen.
- **Accounts on this phone:** every account that signs in is remembered by username, name and role only (at most five, newest first). No password and no login token is kept, so "Switch" signs out and opens the sign-in form with that username filled in, ready for the password. "Add another account" opens an empty form that lists the accounts on this phone. "Remove" forgets one (the account itself is untouched). A damaged saved entry is dropped instead of breaking the screen.
- **Tests:** 7 new Flutter tests (145 in all); `flutter analyze` is clean. Also fixed: a section title on the Me tab could not wrap and overflowed on narrow screens.

**Phase 1, part (f), search (database and app).** Migration `20270103120000_askolar_search.sql` (for the owner to apply; not run on any live project).
- **`search_all(query, kinds, limit)`:** one search over tutors, tutor courses, competitions, library books, schools and clubs. It is a convenience over doors that already exist: it runs with the caller's own rules (not security definer); tutors and courses come through the Tutors page's own public doors, competitions through the list the Compete page uses (so a school-only competition shows only to that school's people and a draft never shows); books only if published, schools only if active, clubs only if active and public (a club limited to a school or to its members never appears for anybody). People are not searchable. A query must be 2 to 60 characters; `%` and `_` are plain characters; at most 30 rows; it returns only a kind, an id, a title, a short line and a link to a website page.
- **In the app:** a search button in the top bar opens a page with a box (it asks once, 300 ms after the last key), six kind chips and results with a kind icon. A tap opens the page through the same door as every other link; a result whose link is not one of the website's own pages shows but opens nothing. A slow answer to an older question never replaces the newest one. Not connected, it shows labelled samples. Phrases in English, Amharic and Afaan Oromoo.
- **Tests:** 30 database checks (`tests/sql/search_test.sql`: a visitor finds only public things; hidden, draft, pending, archived, unpublished and members-only things never show; a school member also finds the school's own competition; no person is found; the length, wildcard, kind and limit rules; the function runs with the caller's rules), 15 new Flutter tests (159 in all); `flutter analyze` is clean. The website's search page is still to do.

**Phase 1, part (g), sharing (app).** No database change and no rule changed.
- **Share a public page:** a Share button in the top bar (and on a page opened from Home) hands the phone's share sheet the page's address on the website, for example `https://askolar.netlify.app/#tutor/meseret`, so it can go to Telegram or WhatsApp. Only pages anybody can open get the button: a tutor's profile, a tutor course, a competition, a school's public page, and the lists of tutors, competitions, schools and library books. A person's own pages (requests, family, dashboards, sign-in), a competition they are playing, another website, another scheme, a port or a login in the address are refused. The address is read again from the page when the button is tapped, so someone who has moved on to a private page is told it cannot be shared. No query string is passed on.
- **A competition** has its own Share button in its sheet.
- **Plugin:** `share_plus`. The Android debug build compiles with it; the iPhone side is checked by the GitHub iPhone job.
- **Tests:** 5 new Flutter tests (164 in all); `flutter analyze` is clean. Two older tests that built "tomorrow" and "overdue" once, when the file loaded, failed when a run crossed midnight; they now take the date inside the test.
- **Still to do:** the website's own Share buttons, and link previews for shared pages (Phase 6 of the restructure plan).

**Phase 1, part (a): links that open the right place**
- **One route table:** `tools/routes.json` lists every website address (78 lines) with its pattern, a sample, and the app screen that opens it. The website test `tests/e2e/regression_routes.py` checks it against the 68 registered pages, every `#my/...` section it names, and every link shape a notification can carry. `tools/build_mobile_assets.py` copies it to `mobile/assets/routes.json`, and the phone-app check on GitHub fails if the copy is stale.
- **The app reads the same table:** a notification, a message or an `askolar://` link opens the app's own screen when it has one (Learn and its exams, calendar and report cards, a competition, the Coming soon tab, notifications, Labs, Books, Account) and the website page inside the app when it does not. Another site, another scheme or an unsafe address opens nothing.
- **Links from outside:** `askolar://` is registered on Android and iPhone (the `app_links` plugin; Flutter's own link handling is off so nothing runs twice). Web links opening the app need the owner's signing details: see `docs/app-links.md`.
- **Demo competitions** now have ids of 8 or more characters, so a link to one is a valid address.
- **Tests:** 94 Flutter tests (8 new) pass and `flutter analyze` is clean; the website route test passes. No database change.

**Phase 1, the phone bar: five places for each kind of person, in the app and in the browser.** No database change.
- **The set:** Home is always first and Me always last. Visitor: Home, Tutors, Compete, Labs, Sign in. Student: Home, Learn, Tutors, Compete, Me. Parent: Home, Family, Tutors, School, Me. Teacher: Home, Classes, Marking, School, Me. Tutor: Home, Requests, Schedule, Messages, Me. School admin (and the Askolar team): Home, People, Notices, Reports, Me.
- **Notifications are a bell in the top bar** (they were a bar place). In the app the bell and the language button sit in one top bar above every place, so Home no longer carries its own.
- **Labs and Books moved inside Learn** in the app, as top tabs: Today, Classes, Exams, Labs, Books. Each of the first two keeps its own chips (Today: To do, Marked, Lectures, Calendar; Classes: Classes, Attendance, Report cards). A link to Labs or Books opens the right top tab for a student, the Labs tab for a visitor, and a page of its own for anyone else.
- **Badges for waiting work:** Learn (work to do), Marking and Classes (work waiting for a mark), Requests (tutor requests waiting). The number is read out for screen readers ("Learn, 2 waiting"). On the website these come from the same store calls the homes use; in demo mode the demo data has one waiting hand-in per course and one tutor request so every badge shows.
- **Places not built yet open their website page inside the app:** Tutors, Marking, School, Requests, Schedule, Messages, People, Notices, Reports. Messages opens the same page as Requests, because on the website messages live inside each request.
- **Parents:** Home and Family are two places in the app, but on the website both open the family overview (that is the parent's home), so there Home lights first and Family lights on a child's page.
- **One short word per place, in all three languages.** The labels have their own small table (`STEM.tabLabels` on the website, the `bar…` keys in the app); a test compares the two. "Home" is now ቤት and Mana, one word, in the whole site (it was two). Amharic and Afaan Oromoo wording still needs a native reader's review.
- **Who is a school admin:** the app reads the person's own `memberships` row (role `school_admin`, active) when a teacher signs in. If the read fails they get the teacher's bar.
- **Preview:** `?as=student`, `?as=parent`, `?as=teacher`, `?as=tutor` and `?as=schooladmin` show each bar in the web preview when the app is not connected.
- **Tests:** the website's old phone-bar checks were rewritten (family, products, school admin, tutors) and `tests/e2e/regression_tabbar.py` (92 checks) checks all six bars at 380 px (order, labels in three languages, 44 px targets, no sideways scroll, bell, badges, tapping). The app has new tests for the bar, the top bar and bell, Learn's top tabs, badges, website places and links; all 106 Flutter tests pass and `flutter analyze` is clean.

**Phase 1 (b), one sign-in, and the app connected to Supabase.** No database change.
- **The app reads the website's public settings** (`/api/config`) when it starts, keeps the last good answer for offline starts, and accepts only a `https://<ref>.supabase.co` project address. A build with no `--dart-define` settings is therefore connected. `--dart-define` values win; `REMOTE_CONFIG=false` turns it off; the web preview stays on sample data. Account says whether the app is connected.
- **Website pages inside the app know who you are.** The app writes the login into the page's own storage, only for our own https address, never in a link, and **without the refresh token** (two copies of one refresh token can revoke each other and sign the person out everywhere). The app renews the token and pushes a fresh one when a page opens, every 20 minutes, and when the app returns to the front; an expired token is never given. Signing out of the app clears the web view's saved data. Written up in `docs/session-handoff.md`, with option B (a single-use code for the phone's own browser) designed but not built.
- **Tests:** 118 Flutter tests pass (12 new: the page key, only-our-own-address cases, no refresh token, expiry, quoting of odd tokens, the sign-out script, the settings answer and its cache, a non-https site, and the connection line in Account). Not tried on a phone or against a live project.

## Askolar 3.3 (in progress): simpler and calmer, review in `docs/review/`

**Capacitor trial (new folder `capacitor/`, not used by the website).** The website packaged as an Android and iPhone app, to compare with the Flutter app in `mobile/`. Same pages and the same people, one set of tests. `npm run bundle` copies the site into `www/` and adds a small app shim (calls to `/api` go to the real server, demo mode is off so an offline first launch says "cannot reach the server", Back button, status bar) and a bundled copy of the sign-in library. It also feels like an app: haptics on taps and notices, page slide-in, links to other websites in the system browser sheet, the phone's share sheet, a status bar that follows the theme, keyboard handling, an Askolar splash screen and launcher icon, and the website's install prompts hidden. Checks: bundle completeness and no key-shaped secret, and a headless test of the shim with 40 checks (live, offline, cached, never demo, Back, and each native-feel behaviour with faked phone plugins). The Android debug APK builds (about 7 MB; JDK 21, platform 37). Not tested: a real phone, real sign-in, Google sign-in, push, the iPhone build (needs a Mac), icon and store release; see `capacitor/README.md`. New workflow `.github/workflows/capacitor.yml`; `/capacitor/*` is hidden on Netlify.

**Part 3, merges and removals (done).** No database change.
- **One Notices page.** Teachers and school admins get the notice editor at `#my/school/notices`; students get the list. **Old link:** `#my/school/news` redirects there. The menus list "Notices" once.
- **One Clubs page.** The school's own Clubs page is gone because the Clubs page in Community already lists the school's clubs first. **Old link:** `#my/school/clubs` redirects to `#my/community/clubs`; the separate "Clubs" menu item is removed.
- **"Set a challenge"** is no longer repeated in the Labs menu; it lives in Compete (the page `#my/challenges/create` is unchanged).
- **Sign-up switches on the Askolar team's page** (Users): independent teachers, schools, tutors and parents, beside students and teachers. These settings already existed and are read by the sign-up function and the demo; only the screen was missing. No migration.
- Already true, so not changed: `#my/studio` already redirects into Labs (to `#my/labs/projects`).
- Not done on purpose: tutor courses and courses keep two pages (public shop window and member classroom); the visible "Brana" leftovers turned out to be one CAD export label and unused dictionary entries, so I left them for the translation clean-up.
- `tests/e2e/regression_merges3.py` (13 checks).

**Part 2, navigation and homes (done).** No database change.
- The student home has one greeting, four tiles (Learn, Labs, Compete, Tutors; the stale Studio tile and the Explore tile are gone) and a progress card called "Your progress".
- "My Space" is gone: the Home menu is called **Home**, the page of links it opened is removed (everything on it is in the Home menu), and the side footer no longer repeats Home and My Space. **Old link:** `#my/home/space` now opens the person's home (`#dashboard`, `#my/family`, `#my/school`, `#my/tutors` or `#my/admin`). The phone "Me" tab opens account settings.
- Product dropdowns show at most six links, then "More in <product>"; the cut links are still in the side menu. Certificates are listed once for students (Learn) and not repeated in Compete; teachers, parents and tutors still find them in Compete.
- Tutors now see "My profile, My courses, Live classes" in the dropdown; "Students" and "Earnings" are behind "More in Tutors".
- `tests/e2e/regression_navhomes.py` (21 checks); `regression_family` and `regression_products` were changed on purpose to match.

**Part 1, foundations (done).** No database change.
- Every page now has one visible page title. Pages that were written with only a second-level heading get the first heading marked as the level-1 title for screen readers, with no change to how it looks (`ui.pageTitle`, called after each route renders). Before: 2 of 11 checked student pages had one.
- One date, time, number, money and id helper (`STEM.fmt`, `STEM.id`, in `core.js`). Dates follow the chosen language where the browser knows it (Amharic month names appear in Amharic; Afaan Oromoo falls back to English where the browser has no data). Five copies of the id maker and eight date formatters now use it. Dates are still Gregorian.
- Fixed the unreadable "Create a free account" button on tutor course pages (white text on a cream button).
- New test `tests/e2e/regression_foundations.py` (15 checks).
- Not changed: `deleteClass` stays (it is the only way to delete a class); the four stylesheets are not yet merged into layers, buttons are not yet one class, and the design tokens are not yet added. These move to later parts.

### Phone app: native Learn tab and a web preview
- **Learn is native** in `mobile/`: classes, to-do, handed-in and marked work, with detail sheets, pull-to-refresh and three languages. It reads the person's own classes, published assignments and hand-ins with their own login (no new database rules or migrations). Not connected, it shows labelled sample work.
- **Web preview:** `mobile/web/` was added, with `preview.html` (the app in a phone-shaped frame). Build with `flutter build web --release`. The Labs tab opens the website in a new tab on the web.
- **Every product is reachable:** Home has doors for Tutors, Compete, Schools and Explore too (the website page, full screen, with a Back button).
- **Student daily use, native:** hand in or change a written answer (until it is marked), join a class with a code, and a notifications bell with a list, mark-as-read and links. These use rules that already exist (a student's own submissions, `join_class`, `mark_notifications_read`): no migration. Not connected, they work on labelled sample data (class code `DEMO11`).
- **Lectures (native):** a Lectures view in Learn with this week and last week, a detail sheet and asking a question (`lecture_questions`, same fields as the website). Releases are enforced by the database.
- **Calendar and attendance (native):** two more views in Learn. The calendar reads the person's school events, and attendance reads their own record (a teacher writes it through the database's own function). The attendance rate counts present and late as there and leaves excused days out.
- `mobile/ROADMAP.md` lays out every remaining feature in phases.
- **Compete (native, Phase 3 started):** Open now, Coming soon, Results and Mine. A competition's sheet shows dates, prize, entrants and team size. A person can join alone, make a team, or join a team with its code, using the database's own functions (`enter_competition`, `make_competition_team`, `join_competition_team`), so the age, school and team rules and their messages come from the database. My entries and prizes come from `my_competition_awards`. Taking a quiz opens the website. Not connected, it shows labelled sample competitions. No database change.
- **Phone app look, round 2:** Home has two large product cards (Labs, Learn) and a 2x2 grid for Tutors, Compete, Schools and Explore. Compete cards show a phase colour and "Ends in 12 days" style lines. Learn opens with a progress card (how many to do, how far along), tinted stat tiles, state icons on work cards and a friendlier empty state. Account has a green profile header with the role badge and icon section titles. Books show a little book cover per subject (colour, icon, grade) and a kind icon on each shelf. The assignment, lecture and competition sheets open with an icon header; instructions, feedback, answers and takeaways sit in tinted boxes, and a mark is a highlighted card. Lectures and calendar rows start with a date tile (the calendar colours it by kind: holiday, exam, meeting, term). Attendance shows the rate as a ring with four coloured count tiles, and each day has a status icon. English, Amharic and Afaan Oromoo phrases added.
- **Leaderboards (native):** a competition that is open or finished has a Leaderboard button: people, teams and schools, with medals for the first three, your own row highlighted, and scores as "45 / 50". It reads `competition_boards`, which already returns only public fields and shortened names, so no database change.
- **Report cards (native):** Learn has a Report cards view. It lists the published terms; a card shows the average, a bar per subject, attendance counts and the homeroom and principal comments. It reads the same `report_cards` and `report_card` database function the website uses, so a student sees only their own published cards.
- **Labs hub (native):** the Labs tab lists all 29 simulations with search and subject chips. Two run inside the app: Pendulum and energy, and Projectile range (Earth, Moon and Mars). The rest open their website lab. `tools/build_mobile_assets.py` now also writes `mobile/assets/sims.json`, and the phone-app check fails if it is out of date.
- **Family dashboard (native):** a parent gets a Family tab in place of Learn: the linked children, then for each child the last 30 days of attendance, recent days away, published report cards (the same card sheet students see), classes with percentages, recent exams, labs done and certificates. A family code links another child. It uses the database functions `my_family`, `child_overview`, `report_card` and `use_family_code`, which check the parent-child link themselves, so there is no database change.
- **Teacher dashboard (native):** a teacher gets a Teach tab: stat tiles, work waiting for a mark (read the answer, mark out of the work's points, add a comment), classes with their join codes (tap to copy) and recent exam attempts. Reads the same tables as the website's teacher home under the same row-level security; a mark is the same `submissions` update the website makes.
- **Nine more labs run in the app:** Ohm's law, forces and motion, unit circle and sine wave, two dice, pH and indicators, graph transformer, predators and prey, acid-base titration and balancing equations (11 of 29 now). Their models are plain Dart with unit tests (chances add up to 1, friction never pushes backwards, every equation has a solution).
- **Home and sign-in:** Home shows a day greeting ("Good morning") and a role badge, and its second big card is Learn, My family or My teaching by role. The sign-in card has a green branded header that says who it is for.
- **Exams (native):** Learn has an Exams view: the published exams with their rules (time, pass mark, tries left) and my best score; one question at a time with a countdown clock, a confirm step, then the result (percent ring, passed or not) and a review. The database sends the paper without answers, grades the hand-in (`get_exam_paper`, `submit_exam`) and shows the right answers only after the last allowed try or for unlimited practice; the app only shows what it is sent. Leaving a running exam asks first and does not use a try. Sample exams in demo mode. No database change. 86 Flutter tests.
- **Web preview only:** when the app is not connected, `?as=parent` or `?as=teacher` on the preview address shows the sample dashboards.
- 86 Flutter tests (68 new since the phone app's first version) and `flutter analyze` pass.

### Part 4 (started): more elegant type and theme
- Headings now prefer Iowan Old Style / Palatino (Georgia as fallback), at weight 600 with balanced line breaks, and body text has a calmer line height, tabular figures and better paragraph wrapping. No new font is downloaded. Amharic keeps its own font. Made in `tools/build_skins.py`; `assets/css/askolar.css` is regenerated.
- Screen fixes found by looking at every kind of person's main screens (new `tests/e2e/regression_part4.py`, 14 checks):
  - The challenges card ("Ready for the next one?") had lost its side padding to a second `.chero` style meant for the competitions banner. It now has its own classes (`cdhero`, `cdstats`).
  - Leaderboard and list avatars show readable initials again (the Askolar gradient stays on the dashboard greeting circle only).
  - The school badge in the top bar is a rounded square, and it is hidden inside the school product, where the school name is already in the switcher (`body[data-app]` is set by the shell).
  - Calendar rows wrap their badges under the title instead of squeezing the title to "Teac...".
  - Settings: a label and its hint sit on two lines. "All →" in panel headers stays on one line on phones.

## Askolar 3.2 in one page (December 2026)

Four stages, each with its own entry below. **Four migrations are waiting to be applied, none applied anywhere:** `20261226120000_askolar_products_own.sql` (stage 1), `20261227120000_askolar_arena.sql` (stage 2), `20261228120000_askolar_studio.sql` (stage 3), then the two stage 4 files `20261229120000_askolar_hardening_visitors.sql` and `20261230120000_askolar_hardening_speed.sql`. Apply them in that order, staging first (see SETUP.md, "Updating the database safely"). `supabase/ALL_IN_ONE.sql` holds all 24 migrations and expects 88 tables.
1. **Five front doors** (Labs, Learn, Tutors, Compete, Schools) as products of their own. Studio was merged into Labs (see the next entry).
2. **Competition Arena:** public competition pages, teams, rounds, lab challenges, rubric judging, prizes, certificates.
3. **Tutor Studio:** screen recorder, private recordings, whiteboard, "show to class", library, tutor front door.
4. **Hardening:** visitors lose 29 account-only functions, 99 rules use `(select auth.uid())`, every foreign key is indexed, error reporting (off by default), checks with time limits, setup guide.
Not finished or not tried live: see the final report (live Storage and Realtime, Chapa, Jitsi recording, native-reader review of Amharic and Afaan Oromoo, overlapping-rule merge).

## Askolar 3.2: the first version of the mobile app (December 2026)

A Flutter app in the new `mobile/` folder (Android first). No database change and nothing in the website changed. See `mobile/README.md`.
- **Home, Labs, Learn, Books, Account.** Labs and Learn show the Askolar website inside the app (links to other sites open in the phone's browser). Books is a native library with shelves, filters and search that works with no internet, from a copy of the website's book list (`tools/build_mobile_assets.py` refreshes it); when connected it uses the live approved list and falls back to the built-in one. Account has log in (username and password, the same account and the same `name@LOGIN_DOMAIN` rule as the website), language (English, Amharic, Afaan Oromoo) and theme.
- **Settings are never in the code:** `--dart-define=SUPABASE_URL=...`, `SUPABASE_ANON_KEY` (the public key only), `LOGIN_DOMAIN`. Without them the app opens and says logging in is not connected.
- **Interaction:** tabs fade between each other, Home cards slide in (not when the phone has animations off), light haptic buzz on taps, the Back button goes back inside a website page, then to Home, then out. Books: bookmarks kept on the phone with a Saved filter, jump-to-shelf chips, one-tap Clear, back-to-top button and a message when a link cannot open. Log in: show or hide the password and a welcome message that takes you Home.
- **Tests:** `flutter analyze` has no issues and 18 Flutter tests pass (login name rule, book filtering and shelves, all three languages for every phrase, tabs, search, bookmarks and the Saved filter, shelf jumps, Back button, wrong and right login, going Home after login, not-connected message, language switch).
- **Hidden from the live site:** `netlify.toml` now serves `/mobile/*` as a 404, like `supabase/`, `tests/` and `tools/`, so the phone app's source is not published with the website. A new GitHub workflow, `.github/workflows/mobile.yml`, runs the app's analysis and tests and checks its book list on every push that touches `mobile/`.
- **Not done:** native classes, assignments and marks, notifications, offline lessons, teacher-shared PDFs, an Askolar icon and splash screen, and a native-reader review of the Amharic and Afaan Oromoo text. The app has not been run on a phone or an emulator, and the embedded website tabs were tested only with a stand-in.

## Askolar 3.2: the library layout and a cleaner day and night (December 2026)

No database change.
- **Books and exams is arranged like a library.** A shelf index (Textbooks, Teacher guides, National exam, Curriculum, Guides, with counts) sits beside the shelves; on a phone it becomes a row of chips that stays under the header. Textbooks are grouped by subject, STEM first, and each book is a tile with a coloured spine for its subject, a grade badge, the source and one button. The filters, search, sharing and review panels work as before.
- Tiles no longer repeat the same long note; the Ministry portal hint is said once on the Textbooks shelf. On a phone each book is a compact two-line row.
- **Day and night.** The small grey text on book tiles used a colour that did not exist, so at night it fell back to a fixed grey that was too faint; it now follows the theme (contrast checked in both themes). The page banner no longer has a stray indigo line (it follows the accent colour). A bug in `tools/build_skins.py` wrote broken border colours (`--line:D`) in the plain-colour fallback for older phones; fixed and regenerated.
- **Home pages.** The public home and the signed-in home no longer carry the old blue, purple and rose accents: the "learner's journey" steps, the quick tiles, the My Space colour (the left-menu highlight is now green) and the Explore colour use the five product colours plus one plum for Explore. The six product cards on the public home sit in one row. The bell icon was white on the light header and could not be seen in the day theme; it now follows the text colour, and unread notices use the accent instead of a blue tint. Four quick tiles sit in a tidy 2 by 2 grid instead of leaving one on its own.
- Tests: `regression_books.py` now also checks the shelves, the subject groups, the shelf buttons, text contrast in day and night and the 380 px layout.

## Askolar 3.2: choose the look of the site (December 2026)

No database change. The admin picks the look in Admin, Site and branding, "Look of the site", and it is saved with the existing branding setting (`app_settings` key `brand`, field `skin`), so demo mode and the live site work the same way.
- Four looks: **Askolar** (the default, green, gold and clay), **Classic blue** (the look before Askolar), **Lake Tana** (teal and sand) and **Sunrise** (plum and amber). Each has a light and a dark theme.
- Choosing one previews it at once; "Save branding" keeps it for everyone. An unknown or missing value falls back to Askolar. A small script in the page head applies the saved look before the page draws, so there is no flash of the wrong colours.
- `tools/build_skins.py` is the source of truth. It writes `assets/css/askolar.css` and `assets/js/skins.js`; run it, then `tools/build.py`, after any change to a look.
- Tests: new `tests/e2e/regression_skins.py` checks the list of looks, text and button contrast in all four looks in light and dark, that the admin choice previews, saves and survives a reload, that visitors see it, the 380 px layout and the fallback.
- Not changed: the app icon pictures and the share pictures are still the old blue artwork.

## Askolar 3.2: the Askolar look, "warm Ethiopian classroom" (December 2026)

No database change; colours, type, corners and shadows only. New file `assets/css/askolar.css`, loaded last, plus a few colour swaps in the older style sheets.
- Deep green, gold and clay red on warm paper (dark theme: deep green-black), a friendly serif for Latin headings (Amharic keeps its own font), a thin green, gold and clay stripe under the top bar and a woven stripe at the foot of every front-page banner. The logo, theme colour and install colour follow. Product colours are retuned to the palette (Labs lake blue, Learn indigo, Tutors green, Compete clay, Schools ochre).
- The old indigo and purple accents in the style sheets now use the one accent colour, so tiles, charts and links match. Older phones get plain colours (no `light-dark()`), and no new font file is downloaded.
- Layout and behaviour are unchanged. Not changed: the PWA icon pictures and the share pictures in `assets/share/` are still the old blue artwork; they need new images.
- Tests: `regression_products.py` now also accepts the newer OpenCV QR reader (the older one cannot read a few valid codes, such as an address with port 8817); `test_ui.py` expects at least five products in the phone menu.

## Askolar 3.2: more book sources, and teachers can share their own copy (December 2026)

**One more new database migration, not applied anywhere:** `supabase/migrations/20261231130000_askolar_library_shared.sql` (rerunnable; run it after `20261231120000_askolar_library_books.sql`). Together the two library migrations make 7 pending migrations in all.
- **More sources.** 25 more links to Kehulum, a third-party site that copies the Ministry books: the 17 Grade 9 to 12 student textbook pages that have a download file, the four "all books of a grade" pages, and exam practice pages (Grade 12 entrance papers, model and mock exams, Grade 8 exams). They are labelled as third-party. Only pages that had a file were included, so some subjects and the teacher guides are missing there.
- **Sharing.** Teachers, independent teachers, tutors and the Askolar team get "Share a book": a link (https only) or a PDF (up to 20 MB), a short note, and a tick to say they may share it and that it holds no student names or private information. Students, parents and visitors cannot share. A shared book is hidden from everyone but the sharer and the Askolar admins until an admin approves it; a turned-down book stays hidden, with a note to the teacher; the sharer can take it back. At most 10 shares a day per person.
- **Files.** PDFs go in a private storage bucket (`library-files`); a file opens only while its book is approved (or for its owner and admins), through a short-lived link. Everything is enforced in the database, and demo mode follows the same rules (its PDFs stay in this browser).
- **Not tried live:** Supabase Storage uploads and signed links (my test database only imitates Storage). Try one upload on staging before you rely on it.
- Tests: `tests/sql/library_shared_test.sql` (who may share, hidden until approved, files private until approved, take-back, rerun safe) and 22 more checks in `tests/e2e/regression_books.py`.

## Askolar 3.2: the book library, "Books and exams" (December 2026)

**One new database migration, not applied anywhere:** `supabase/migrations/20261231120000_askolar_library_books.sql` (rerunnable). It adds the table `library_books` (everyone reads the published rows; only an Askolar admin writes; links must be https) and fills it with 44 public links. It holds no personal data, but it is seed data, so apply it to staging first.
- New page `#books` in the Learn menu: filter by country, kind, subject and grade, or search. Ethiopia first: Ministry of Education textbooks and teacher guides for Grades 9 to 12 (maths, physics, chemistry, biology, information technology, technical drawing), Grades 7 and 8 maths and general science, the Grade 12 national exam information desk, the curriculum framework, the English learning portal, and free guides (Khan Academy, OpenStax, LibreTexts, PhET).
- **Links only.** Askolar does not host the books. Only the curriculum framework, the Grade 9 English textbook, the exam information pages and the guides were checked by a script on 23 December 2026 (their `checked` date). The Ministry eLearn portal could not be reached from the checking machine, so the textbook rows point to its front page and say to choose the subject and grade; check them from Ethiopia before you rely on them. No official archive of past national exam papers was found, so none is listed.
- To change the list, edit `tools/library/books.json`, run `python3 tools/build_library.py`, `python3 tools/build.py` and `python3 tools/build_sql.py`. Without the migration the site uses the same built-in list.
- Tests: `tests/sql/library_test.sql` (read for everyone, hidden rows stay hidden, writes refused for visitors and non-admins, https only, rerun keeps one copy); `tests/e2e/regression_books.py` (14 checks, including a 380 px phone).

## Askolar 3.2: demo logins listed, new Google and email accounts choose who they are (December 2026)

No database change. The login page (demo mode) lists every demo login with its password (`demo1234`) and one-click buttons; the same list is in `supabase/demo/LOGINS.md`. An account made with Google or an email that has not chosen who it is yet is now sent to "Who are you?" from every signed-in page, and nothing is preselected. Test: `tests/e2e/regression_login_help.py`.

## Askolar 3.2: Studio merged into Labs (December 2026)

**No database change.** Labs is now one product with one menu: the code playground, the project studios (circuit designer, mini CAD, molecule builder), AI studio, My projects, templates, drafts, published and the portfolio moved from the separate Studio product into it. The Tutor Studio (recorder and whiteboard) stays inside Tutors.
- The top bar and the front doors are five: Labs, Learn, Tutors, Compete, Schools (More holds Explore). The Labs menu shows at most eight links, each with its own icon; the rest sit in the side menu.
- Old links keep working: `#studio` opens Labs, `#my/studio` and `#my/studio/...` open the same page under `#my/labs/...`, `#my/projects/...` too, `?from=create` and `share/create.html` open Labs, and a saved "Studio" choice in My products counts as Labs (the database keeps accepting `create`, so nothing is rewritten).
- Test: `tests/e2e/regression_merge.py` (19 checks); `regression_products.py`, `regression_polish.py`, `regression_family.py`, `regression_v2_extras.py`, `regression_tutors.py`, `test_phase1.py` and `test_ui.py` now expect five doors and the merged menu.

## Askolar 3.2, stage 4 (part 1): visitors lose account-only functions (December 2026)

**One new database migration, not applied anywhere:** `supabase/migrations/20261229120000_askolar_hardening_visitors.sql` (rerunnable, changes no data and no row-level rule). It removes the right to run 29 functions from signed-out visitors: 7 trigger functions, 18 actions that need an account (`submit_exam`, `rate`, `join_class` ...) and 4 account-only reads. Signed-in people and the server keep everything. Public-page functions (`verify_certificate`, `tutor_*`, `competition_public` ...) and the helper functions that row-level rules call on public tables stay open on purpose. Test: `tests/sql/hardening_test.sql` (refusals, that signed-in people keep access, that public pages and public tables still read). `ALL_IN_ONE.sql` now holds 23 migrations. 

**Part 2, a second migration, not applied anywhere:** `supabase/migrations/20261230120000_askolar_hardening_speed.sql` (rerunnable, no data changed). It rewrites the 99 row-level rules that called `auth.uid()` so they call `(select auth.uid())`, which is worked out once per query and gives the same answer, so nobody gains or loses access. It also adds an index for every foreign key that had none (100 on a fresh database; it skips any that already exist). Creating an index briefly blocks writes to that table, so run it at a quiet time. Tests added to `hardening_test.sql`: no rule is left with the per-row form, the rewrite ran, no foreign key is unindexed; all older row-level security tests still pass unchanged. `ALL_IN_ONE.sql` now holds 24 migrations. Not done: merging overlapping rules (needs a proof for each; left as it is). **Checks on every pull request:** the `Checks` workflow already ran the SQL suite and the browser suite on every push and pull request; it now also has read-only permissions, a time limit (20 and 60 minutes) and cancels a run that a newer push replaces. Not run here (it only runs on GitHub). **Error reporting, off by default:** nothing changes until you add the Netlify setting `ERROR_REPORTING` = `on` (then redeploy). While it is off, the browser keeps nothing and sends nothing, and the functions log nothing extra. When it is on: the browser sends each different error once (at most 5 a visit) to the new function `/api/report`, and every function's "Server error" branch logs a line; both go only to the Netlify function log (Netlify, Logs, Functions, look for `[askolar-error]`). A report holds the kind of error, a message of at most 200 letters with emails, phone numbers, ids, tokens and web addresses cut out, the script's file name and line, and the first three parts of the page address. It never holds names, student work, messages, request bodies, cookies or IP addresses, and nothing is stored by Askolar or sent to another company. New files: `netlify/lib/report.mjs`, `netlify/functions/report.mjs`, `assets/js/errors.js`; `/api/config` now also says `errorReporting`. Tests: `tests/tools/report_test.mjs` (added to the checks workflow) and `tests/e2e/regression_errors.py`. Not tried on a real Netlify deploy. **SETUP.md:** new section "Updating the database safely" (staging first then production, `supabase migration repair` for hand-pasted updates, leaked-password protection, backups, recording clean-up, error reporting); the table check now says 88.

## Askolar 3.2, stage 3: the Tutor Studio (December 2026)

**One new database migration, not applied anywhere:** `supabase/migrations/20261228120000_askolar_studio.sql` (rerunnable, never deletes data, every new table has row-level security; `supabase/ALL_IN_ONE.sql` now holds 22 migrations and expects 88 tables). It adds `lessons.free_preview`, `courses.shared_for_reuse`, `tutor_profiles.intro_file`, the tables `studio_files`, `lesson_boards` and `lesson_items`, the private Storage bucket `studio-files` with its rules, rules for the Realtime channel `class:<lecture id>`, and the functions `register_file`, `can_view_file`, `set_file_published`, `attach_file_to_lesson`, `delete_file`, `set_tutor_intro`, `set_free_preview`, `lesson_files`, `my_files`, `save_board`, `lesson_board`, `class_channel_role`, `library_search`, `tutor_front` and `purge_expired_files`. Visitors can run only `can_view_file` and `tutor_front` (a listed tutor's introduction and free preview).

**What it adds**
- **Recorder** (`assets/js/space/recorder.js`): screen + microphone + optional face in a corner, 720p at most, about 1 Mbps, 300 MB and 50 minutes at most, pause and resume, and a red **Recording** bar that stays on every page while it runs. On a phone, which cannot share its screen, it records the camera and microphone. After stopping you set where the lesson starts and ends, name it and choose what it is: a class recording, a lesson recorded alone, or your introduction video.
- **Where files go:** the private bucket `studio-files`. Only the owner, or someone the database says may watch, gets a short-lived link. **Class recordings** are only for that course's students and linked parents and are **deleted after 30 days** (`purge_expired_files()`, scheduled daily with pg_cron when the extension is on); only a lesson **recorded alone** can be published.
- **Askolar inside the live room** (`studio-room.js`): "Show to class" opens any lab, simulation, quiz or the lecture's slides on every student's screen. Students can follow the teacher or look around and go back. It uses a private Realtime channel only that class can join; only the teacher can send.
- **Whiteboard:** pen, line, box, circle, text, undo and clear, drawn on a plain canvas (no library), shown to students live and **saved to the lecture when the class ends**.
- **Low-bandwidth mode:** "Audio and slides only" turns the video off for that person; the teacher's slides, lab or whiteboard stay in step.
- **Library picker** in the lecture editor: add Askolar labs, your quizzes, your files and recordings, and your own courses and lectures. Other people's courses and lectures only if the owner ticked "Let other tutors and teachers reuse this course". The database refuses anything else.
- **Tutor's front door:** introduction video, checked badge, reviews, a free preview lesson (one per course) and "Copy the link" and a **QR poster** (`#poster/tutor/<name>`). **My studio** (`#my/tutors/studio`) lists recordings and files.
- Amharic and Afaan Oromoo for the main headings and buttons (`i18n-studio.js`, first version; needs a native reader).
- Browser demo copies the rules: files live in this browser (IndexedDB), the class channel is a BroadcastChannel between windows of this browser.

**Tests:** `tests/sql/studio_test.sql` (in `run_sql_tests.sh`; storage and realtime stand-ins added to `tests/sql/mock_supabase.sql`), `tests/e2e/regression_studio.py`.
**Limits (stated plainly):** trimming stores start and end marks and the player skips the rest; the file itself is not cut, and the review step says so. The video call itself (Jitsi) is not recorded by Askolar: the teacher records the class from their own screen with the recorder. Whiteboard and "Show to class" messages are not stored; a late student catches up from the teacher's page, which repeats its state every 3 seconds. Students can watch a class recording only on a device that can reach the bucket; demo files stay in the browser that made them.

## Askolar 3.2, stage 2: the Competition Arena (December 2026)

**One new database migration, not applied anywhere:** `supabase/migrations/20261227120000_askolar_arena.sql` (rerunnable, never deletes data, all new tables have row-level security; `supabase/ALL_IN_ONE.sql` now holds 21 migrations and expects 85 tables). Apply it to **staging first**; nothing was applied to staging or production. Exact steps are in the stage report.

**What it adds**
- **Public competition page** (`#competition/<id>`, no account needed): banner, subject, who can enter, a live countdown (uses the database clock), prizes and sponsors listed before entry, rules, rounds, the rubric, live leaderboards (People, Teams, Clubs, Schools: people as first name and initial, schools and clubs in full), winners, past winners on `#competitions`, a share link, a share picture (PNG made on the phone, with a QR code) and a printable QR poster (`#poster/competition/<id>`). The data comes from `competition_public()`, a `security definer` function that returns public fields only (never an answer key or a lab target).
- **Join in one step:** "Continue with Google", "Create an account" or "Log in" on the page return straight to the entry form (`#competition/<id>/enter`), also after Google's redirect. Entrants choose to compete for themselves, a club or their school; a school entry needs the school to allow it (school admins: My school → Settings → Competitions; `schools.allow_competitions`).
- **Teams of 3 to 5** with a teacher as coach: a team for a school or club starts only after a teacher of the school (or the club's leader) confirms it (`#my/challenges/entries/confirm`). Rankings for people, teams, clubs and schools.
- **Rounds:** an online quiz qualifier, a **lab challenge** (an Askolar lab with a target number the organizer keeps secret, a tolerance, limited tries spaced 10 seconds apart; the database scores it), then a project or hackathon final judged with a **rubric**. Move entrants on by rank or by the organizer's pick.
- **Fair play (all in the database):** quiz questions in a different order for each entrant; one entry per person; at most 5 attempt starts per 10 minutes; nobody judges entries from their own school or club or a team they coach; judges see entries without names; a judge cannot be an entrant.
- **Prizes and recognition:** certificates (printable, public check code), badges on profiles, "Our wins" on school and club pages. A prize for someone under 18 goes through the school or a linked parent, never straight to the child; adults get it themselves.
- **Organizer tools:** start from a template (quiz contest, lab challenge, hackathon, three-round cup), add sponsors, prizes, a rubric and judges, open and close rounds, **publish results and certificates in one step**, mark prizes handed over, export results as CSV (cells that start with = + - @ are made safe for spreadsheets). Judges have their own page (`#my/challenges/judge`).
- **Browser demo** copies every rule and holds a sample cup ("Askolar Schools Cup 2026": quiz, lab, project final) with entrants from three schools and four people without a school, plus a finished 2025 maths cup.
- Amharic and Afaan Oromoo for the new headings and buttons in `assets/js/space/i18n-arena.js` (first version; needs a native reader).

**Changed behaviour in older tests (on purpose)**
- `tests/sql/competitions_test.sql`: a school team now needs a teacher's confirmation before it starts; in a public competition, judging an entry of your own school is refused (the Askolar admin judges it instead); one more audit action (`competition.team_confirm`).
- `tests/e2e/regression_competitions.py`: teams are on the Teams board; "Publish the results" is one button (`.cpublish`), and on the last round it also gives the certificates.

**Tests:** `tests/sql/arena_test.sql` (in `run_sql_tests.sh`), `tests/e2e/regression_arena.py`.
**Limits:** the share link is the page address (`#competition/<id>`), so a chat app shows the site's own preview, not a per-competition picture; the share picture is saved or shared from the phone. Google sign-in only works on a live site with Google switched on; the demo says so. Judges are teachers or Askolar staff; there is no judge account for people outside Askolar. Prizes are recorded and routed, not paid: Askolar does not move money.

## Askolar 3.2, stage 1: products of their own (December 2026)

**One new database migration, not applied anywhere:** `supabase/migrations/20261226120000_askolar_products_own.sql` replaces the `set_interests` function (rerunnable, no tables). It now keeps the order a person chose, allows all seven product ids (`academy, studio, create, explore, school, tutors, challenges`) and keeps `community` as `explore`. Same rules as before: signed-in people only, `anon` has no execute, fixed search path, a person can only change their own row. Until it is applied, the site keeps the exact list in the browser (`askolarProducts:<id>`), so nothing breaks. Apply it to staging first. Nothing was applied to production.

**Changed behaviour in an older test:** `tests/sql/open_platform_test.sql` expected `set_interests` to fold and sort (`['create','explore','studio']`). It now expects the order kept (`['studio','challenges','create']`).

- **Tutors and Compete are products.** The top bar is `Labs · Learn · Tutors · Compete · Schools · Studio · More`, then Log in and Sign up. Signed in, the person's own products come first and the rest sit under More. Community and clubs live under More.
- **One naming scheme** (`assets/js/space/nav.js`, one table): every dropdown and the left menu use the same groups in the same order (anyone, "My …", role tools), at most 8 links, sentence case, three words or fewer, one name for one page. Visitors see a sign-up link last (Become a tutor, Join a competition, Bring your school). Parents see My children under Schools. The account menu (avatar) holds My profile, My products, Settings, Language, Dark mode, Log out.
- **Front doors** (`assets/js/space/doors.js`): `#labs`, `#learn`, `#tutors`, `#competitions`, `#schools`, `#studio` each have a headline, three things you can do, one main button, Log in, Share this page and Print a poster. Share pages with a picture live in `share/<product>.html` and `assets/share/<product>.png` (made by `tools/make_share.py`; set `ASKOLAR_SITE` if the site is not `https://askolar.netlify.app`). The poster is `#poster/<product>`, with a QR code made by a small plain-JavaScript encoder (`assets/js/qr.js`; checked by decoding it with OpenCV).
- **Sign up from a door** keeps the product (`?from=<id>` or a click) and makes it the first product; the top bar then shows only that product and More.
- **Products work alone:** a tutor with no school, a competitor with no class and a Labs-only visitor see no school pages or join-a-school walls. New public pages the menus need: `#labs/subjects`, `#labs/grade`, `#tutors/courses`, `#tutors/how`, `#competitions/soon`, `#competitions/past`, `#help`, My team, Judging and Publish results.
- **Phones:** the bottom bar is Home · current product · Search · Alerts · Me (visitors: Home · product · Search · Log in · Menu); tapping the product you are in opens its full menu. The drawer lists the person's products first.
- Amharic and Afaan Oromoo for the new names and texts in `assets/js/space/i18n-doors.js` (first version; needs a native reader).
- Tests: `tests/sql/products_own_test.sql`, `tests/e2e/regression_products.py`; older browser tests updated where the navigation names changed on purpose.
- Limits: the AI studio link is hidden for visitors because the page needs an account; "By grade" groups labs by their existing level text; share pictures are plain colour cards, and the QR needs the site's real address (it uses the address of the page that draws it).

## Askolar 3.1.1: polish, a Site Admin hub, and fuller demo data (December 2026)

**No database migration.** Browser, build and test changes, and a larger **hand-run** demo loader (see `supabase/demo/README.md`). Nothing here has been applied to any live database.

**Polish**
- Every product card, mega-menu row, the left rail and the switcher now draw an icon (Studio, Explore and School had none). Tutors uses its own icon, not a magnifier. One icon size and stroke scale for all of them.
- Buttons and banners are readable: amber buttons use dark text (11.5:1), subject banners use white on a deeper colour (5.0:1 or better), menus sit above the page, and a long name in the account button no longer pushes the header out.
- Maths: formulas read `f(x) = −x³ + 3x`, `2sin(x)`, `e^(0.5x) − 1`, with `f′(x)` in the log; no more `-1x³ + 0x²`.
- Loading: a labelled placeholder with a "taking longer than usual" message and **Try again** after 8 seconds, instead of a bare "Loading…".

**Site Admin hub and Tutors admin**
- `#my/admin` opens with a hub of ten cards (people, schools, tutors, courses, competitions, classes, notices, products, brand, setup) and a school chooser that points the school cards at one school. Administration only; the other roles see none of it.
- Tutors admin: a plain starter-text warning, "Starter text" / "Saved by you" labels, Save only when something changed, Undo, an empty text refused, and a question before a changed agreement is saved (tutors must accept it again).

**Demo sample data (browser demo mode; the live file is separate and gated)**
- Two parents (each linked to one student), a class in each demo school, three school-only **Demo** competitions (a quiz cup with two rounds, a team and scored entries; a project challenge with a judged entry), a browser-only demo tutor and a demo Askolar-team account. All say "Demo". Reloading never makes a copy.
- `supabase/demo/load_demo_schools.sql` now also loads the parents, classes and competitions for the two demo schools. It is run by hand and not by CI; the browser-only tutor and Askolar-team account are left out of it.
- Tests: `tests/e2e/regression_polish.py`, and `tests/sql/pilot_test.sql` (extended).

## Askolar 3.1: tutor fees and payments, and the live classroom (December 2026)

**Two database migrations (new, rerunnable):** `20261224120000_askolar_payments.sql` (Phase 14) and `20261225120000_askolar_classroom.sql` (Phase 15). Four new tables with row-level security (`course_prices`, `payments`, `lesson_rooms`, `classroom_visits`; `ALL_IN_ONE.sql` now has 19 migrations and 77 tables). No existing policy was weakened. **Not applied to production**: pushing to `main` runs them on staging; production only by "Database migrations" → Run workflow → production, after approval.

**Phase 14: fees and payments for tutor courses**
- A tutor puts a **fee in birr** on a course (`#my/tutors/courses/<id>`), and says in their own words how families pay them. A student with a place (or a linked parent) pays only after the tutor has given the place; the course opens **only when the fee is met**. The database enforces this in `course_visible`, so lectures, notes, questions, work and the live class all stay closed until then, in the page, the API and the offline copy alike.
- **Pay the tutor directly** (always on): the family pays outside Askolar (mobile money, bank, cash), taps "I have paid", and the tutor confirms "I received it" (or "Not received"). Askolar holds no money and keeps no card, bank or phone details. The tutor's payment instructions are shown only to the student with a place and a linked parent, never on the public page.
- **Online checkout (Chapa), off until the Askolar team switches it on** (Administration → Payments): hosted payment page; a payment becomes paid **only** when the Netlify function `/api/pay` has asked Chapa itself and the amount and currency match (`record_payment_result` is for the service role only). Nothing is sent to Chapa about a family: no name, email or phone. **Not yet tried against Chapa's live service**, and paying the money on to tutors is the Askolar team's job and is **not tracked in the app**.
- A payment is a record that nobody edits or deletes: a mistake is a **refund** (the tutor for payments they took directly; the Askolar team for any), which closes the place again and keeps the history. A tutor can **waive** a fee. Places that were open before a fee was set stay open.
- Families: `#my/tutors/payments` and a "Pay to open" step on the course page. Tutors: "N payments to confirm" on their home and courses. Admin: `#my/admin/payments`.
- Tests: `tests/sql/payments_test.sql`, `tests/tools/pay_classroom_test.mjs`, `tests/e2e/regression_payments_classroom.py`.

**Phase 15: live classroom**
- A teacher or tutor **starts a live class** from any lecture (`#lesson-<course>-<lecture>`); students open it in the page, in a video room by **Jitsi** (open source). The room name is a random secret the database keeps; it is handed out **only while a class is live**, a new one for each start, and only to the course's teacher or tutor (host), the course's students (for a tutor course, a place **with the fee met**), and a **linked parent** of a student with a place, who can watch. A class ends by itself after 4 hours. Attendance is recorded; the video is **not recorded or kept** by Askolar, and the page asks the video server not to record.
- A student sees "Class is live" first on their home page, and a message when the class starts. A child or parent appears in the room with a first name and an initial.
- **Public Jitsi (`meet.jit.si`) is the default and anyone holding the address can enter**, which is why it is given out only while live. For stronger control run your own Jitsi with token login and set `JITSI_DOMAIN`, `JITSI_APP_ID`, `JITSI_APP_SECRET` (see SETUP.md): the function then signs a short token so only the host moderates. **Not yet tried against a real Jitsi server.**
- `netlify.toml`: the `Permissions-Policy` header now lets the video server (and only it) use the camera and microphone inside its frame. If you use your own server, put its address there.
- Tests: `tests/sql/classroom_test.sql`, `tests/tools/pay_classroom_test.mjs`, `tests/e2e/regression_payments_classroom.py`.

Amharic and Afaan Oromoo text for the new screens (first translations; a native speaker should review them). Not built: payouts to tutors, a platform fee, recordings, breakout rooms, a whiteboard, payment by card inside Askolar.

## Askolar 3.0: pilot schools, community, competitions, tutor courses, and a clearer home (December 2026)

**Four database migrations:** `20261220120000_askolar_pilot.sql`, `20261221120000_askolar_community.sql`, `20261222120000_askolar_competitions.sql`, `20261223120000_askolar_tutor_courses.sql` (new, rerunnable, with row-level security and tests in `tests/sql/`). The two demo schools are loaded only by `supabase/demo/load_demo_schools.sql`, never by a migration.
- **Pilot schools** (two labelled demo schools, kept apart from real data), **clubs and a community feed**, **competitions with teams, rounds and certificates**, and **tutor courses** (weeks, lectures and the theatre for a checked tutor's online course; a place is asked for and given, and the database decides who may open it).
- **Interface:** a next action on the home of parents, tutors and the Askolar team; trust badges (Demo, Your school, Checked tutor, Online…); Focus mode in the lecture theatre; Amharic and Afaan Oromoo text for those screens.

## Askolar 2.1: Lecture Hall, school courses that work like university courses (December 2026)

**One database migration:** `20261219120000_askolar_lecture_hall.sql` (6 new tables, new columns on courses and lessons; nothing deleted; in `ALL_IN_ONE.sql`, now 13 migrations and 67 tables).

- **Courses like a university course** (`#course-<id>`): a course code (PHYS 101), an instructor, a term, when and where it meets, and a syllabus (what students will learn, grading, textbook, office hours, rules). Tabs for Overview, Lectures, Assignments, Announcements and Syllabus. The overview shows the next class, this week's lectures and the latest announcement.
- **Weeks and lectures:** a course is organised in weeks (or units). Each lecture, lesson, tutorial, lab session or reading has a lecturer, a time, a room and a length.
- **Lectures open on time:** a lecture opens now, when it is given, or from a time the teacher chooses. Before then, students see only its title, time and room; the database does not send its content, and it cannot be marked as attended.
- **The lecture theatre** (`#lesson-<course>-<lecture>`): slides typed in Askolar (a line of `---` between slides; works offline, with arrow keys, swipe and full screen), a recording (YouTube or any https link), slides kept elsewhere (Google Slides or a PDF), lecture notes, a transcript, key points, readings, the lab and the quiz. Next to it: the course outline and **My notes**, private to each student and saved as they type.
- **Questions and answers under every lecture:** students ask; others press "I have this question too"; the course's teachers answer, pin or hide. Students see other students' first name and initial only. The asker is told when the answer comes.
- **Announcements** to everyone taking the course, as notifications.
- **Courses for some sections:** a school course can be limited to sections (9A, 9B…); without sections it is for the whole school, as before.
- **Lectures this week** (`#lectures`): a timetable of every lecture, tutorial and lab session in your courses, day by day, with the lecture happening now highlighted. In Learn and in My school.
- **Course editor:** course details, syllabus, weeks, and lectures that fold open one at a time.
- Older courses keep working: their lessons are listed without weeks and open in the theatre.
- **Security fixes:** `save_course` ran with full rights and did not check whose course it was, so a teacher of one school could change another school's course, or move a lesson in from another course. Only a course's own teachers can change it now (`save_course` and the new `save_course_v2`).
- **Live-site fix:** competitions (opening one, its questions, saving, deleting, your entry) and saving activity steps called the database the wrong way on the live site (`sb.from` instead of `sb().from`) and would have failed there. Demo mode hid the problem.
- Tests: `tests/sql/lecture_hall_test.sql`, `tests/e2e/regression_lecture_hall.py`.

## Askolar 2.0: coding in four languages, and pages that update themselves (December 2026)

**One small database migration:** `20261216120000_askolar_live.sql` (adds 22 tables to Supabase Realtime; no policy changes, nothing deleted; answer keys, secrets, family codes, the audit log, AI usage, settings and profiles are left out; in `ALL_IN_ONE.sql`).

- **Code playground in four languages** (`#code`, `#code/python`, `#code/javascript`, `#code/web`, `#code/sql`): Python as before; JavaScript in a worker that can be stopped (console.log, prompt() reads the program input, await works, errors name the line); Web page (HTML, CSS and JavaScript) with a preview that updates as you type, scripts only on Run, inside a sandboxed frame that cannot reach the account or storage; SQL with SQLite (sql.js 1.10.3 from jsDelivr), results as tables, a fresh database each run. Each language has its own examples, drafts, saved code and download; the editor indents the way each language expects. The AI tutor is told which language it is reading. "Python playground" is now "Code playground" in every menu.
- **Pages update themselves** (`assets/js/live.js`): when the database reports a change this person may see (Supabase Realtime applies row-level security), the page redraws in place without jumping or blinking. Also on returning to the tab, coming back online and every few minutes as a fallback. Never while typing, with a dialog open or a lab running; if the person changed something on the page, "New updates · Show" appears instead. Labs, code, exams and the AI studio are never redrawn. A pending account switches to the real one by itself when approved.
- **New versions switch on by themselves:** the site checks for an update every 10 minutes and when the tab comes back, and switches over at a safe moment or on the next page change.
- Tests: `tests/e2e/regression_code_live.py` (29 checks) and `tests/sql/live_test.sql`.

## Askolar 2.0: open-source labs, subject pages, product menus, tutor marketplace, one login (December 2026)

**One small database migration:** `20261215130000_askolar_tutor_market.sql` (a price per hour for tutors; in `ALL_IN_ONE.sql`).

- **85 open-source labs inside the subjects.** The simulation library (PhET from the University of Colorado Boulder, CC BY 4.0, and Falstad's circuit simulator) now has 85 simulations, each checked against PhET's own list, and every one appears in its subject under its topic (Electricity, Mechanics, Space, Acids and bases, Algebra…). Each waits behind a cover until a student presses Start, so pages stay fast; each credits its authors and licence. A lab an admin already added by hand is not added twice; an admin can still hide or change any of them. Progress rings count Askolar's own labs.
- **Subject pages with their own feel:** a hero for each subject with its own drawing (orbits for Physics, molecules and bubbles for Chemistry, a cell for Biology, a graph for Mathematics, code for Coding), its numbers (Askolar labs, open-source labs, topics, finished) and topic tabs.
- **A menu for every product in the top bar**, like the Labs menu: Learn, Studio, Explore and School each open on hover (or with the arrow) to show what is inside for this person, with a live card (open competitions in Explore). Parts of Explore switched off in Admin → Products are left out.
- **Tutor marketplace:** tutor cards show Checked, Top tutor (4.5★ or more with 3 reviews) and New tutor badges, the rating, sessions, how they teach and a **price per hour in birr** (a new optional field in the tutor profile; information only, Askolar takes no payments yet). Sort by best rated, lowest price or most sessions.
- **One login for everyone:** username and password (with show password and a Caps Lock warning) or Google; no role choice to log in. The kinds of account (student, teacher, parent, tutor, school) appear only under "New to Askolar?". If Google sign-in is not switched on, the page says so.
- **Google sign-in help:** the Setup check (`#setup`) shows whether Google is on and the exact Site URL and Redirect URL Supabase needs for the site you are on (the site moved to askolar.netlify.app). The Welcome step explains when the database update is missing.
- The account bar and phone menu use the 2.0 names (Home, Learn, Labs, Studio, Explore, School, My Space).
- Tests: `tests/e2e/regression_v2_extras.py`.

## Askolar 2.0b and 2.0c: homes, the Journey, activities and the AI helper (December 2026)

**One new database migration:** `20261215120000_askolar_activities.sql` (also in `ALL_IN_ONE.sql`, now 10 migrations and 61 tables).

- **A home for each role** (`#dashboard`), in a calmer design: soft lavender workspace, white rounded cards, an indigo hero.
  - **Students:** a hero that says where to pick up (the last lab, or the next thing due), the four products with what waits in each, "Continue learning" cards with progress, "Coming up" with due dates, and a side rail with overall progress, this week's activity in bars, and open competitions. School students start here; their school portal is one click away in School.
  - **Teachers and independent teachers:** today's marking and attendance, classes, students who scored under 50% on an exam, the school calendar and what is waiting to be marked. School admins still start in their school's dashboard.
- **My Journey** (My Space): one curved timeline of every step (labs opened and finished, projects, work handed in, exams, certificates, competitions), with skills by subject, next things to do and a countdown to the nearest deadline. Made only from what Askolar already records.
- **Activities with several steps:** on any assignment, a teacher adds steps: a reading, a lab, a Python exercise and a quiz. Students go through them in one flow with a progress line and hand in once. The database marks the quiz from answer keys students never receive, checks lab steps against real lab visits, and students cannot change the automatic mark. The teacher sees the steps done and the quiz score, and fills the grade with one click.
- **The AI helper in context:** "Ask the AI helper" on every activity step tells the tutor what the student is doing; the tutor panel has a new look and a "Check my thinking" prompt. It gives hints, not answers.
- Tests: `tests/sql/activities_test.sql`, `tests/e2e/regression_experience.py`.

## Askolar 2.0a: five products, one app (December 2026)

**No new database migration.** The open-platform migration (`20261211120000_askolar_open_platform.sql`, in `ALL_IN_ONE.sql`) now also accepts the new product names; apply it if you have not yet.

- **Five products with clear names:** **Learn** (classes, courses, assignments, exams; was Academy), **Labs** (simulations and experiments only), **Studio** (projects, project studios, Python playground, AI studio, portfolio; new, from parts of Labs), **Explore** (competitions, tutors, clubs and community in one place) and **School** (the school's own space; the family space for parents). Teacher, parent, tutor and admin stay roles, not products.
- **My Space:** each person's own page: portfolio, certificates, notifications, family, settings and products.
- **One app shell everywhere:** the top bar reads Home, Learn, Labs, Studio, Explore, School. Each product opens its own short side menu. The product switcher lists the five products, with Askolar administration for the Askolar team.
- **On phones:** one bottom bar everywhere: Home, Learn (School for parents, Studio for tutors), Explore, My Space and More. Search moved to the top bar.
- **A simpler setup:** after choosing a role (and a school or class code), Askolar sets up each person's products for their role. There is no product picker at the first login; products change later in My Space → Settings. Choices saved under the old names move to Explore.
- **Design system:** soft white background, deep indigo as the main colour, navy text; each product keeps one accent colour and icon.
- Old addresses still work: `#my/labs/projects` and the other project pages open in Studio (`#my/studio/…`); competitions, tutors and community pages keep their addresses and show inside Explore.
- Tests: `tests/e2e/regression_family.py`; earlier tests updated for the new names.

## A smoother start, products for each person, school websites and open competitions (December 2026)

**One database migration:** `20261211120000_askolar_open_platform.sql` (also in `ALL_IN_ONE.sql`, now 9 migrations and 60 tables). No new Netlify functions or settings. To let people use Google, switch Google on in Supabase (SETUP.md, "Sign in with Google").

- **Sign in with Google, for everyone.** "Continue with Google" sits at the top of the login page and on "Create an account" (it shows as soon as Google is switched on in Supabase). The login page also has a **School** choice, and links to each school's own login page.
- **Welcome.** A person who arrives with Google chooses what they are: student (with a class code, or on their own), teacher at a school (with its teacher code, or asking to join), independent teacher, parent, tutor, or a school. The database applies the same rules and switches as the sign-up form.
- **The right products for each person.** After the first login everyone picks the products they want. The top bar and the product switcher show those; the others wait under **More**. Change it any time in **Account settings → My products**. Sensible starting choices per account: the Askolar team, for example, starts without Academy (classes).
- **Administration in the switcher.** The product switcher has three parts: My products, **Administration** (your school's own dashboard, and Askolar administration for the Askolar team) and More products. A school is not a top-bar link.
- **A real website for every school.** Each school's site (`#s/<school>`) now has Calendar, Clubs and **Competitions** pages, clear "log in" and "join" buttons for visitors, shortcuts for the school's own students and teachers (portal, classes, marks, gradebook, attendance), and the competitions open now.
- **Competitions in any subject, open to everyone.** Competitions are no longer tied to a class or a lab:
  - **Quizzes** (multiple choice, optional time limit, marked by the database at once; the answers are never sent to entrants) and **projects or hackathons** (entrants share a link; organizers judge from 0 to 100 with feedback).
  - Anyone with an account can join a public competition (guests are invited to sign up); students can **compete for their school**. Leaderboards for people (first name and initial only) and for schools (the five best scores of each school).
  - A public page (`#competitions`) with Open now / Coming / Finished, subject filters and how it works; a page for each competition with a countdown, rules, prize and leaderboards; a one-question-at-a-time quiz with a timer and a result screen.
  - **Organize** (Competitions → Organize): school admins and the Askolar team run public competitions; teachers run competitions for their own school. Questions editor, entries list, judging and CSV download.
  - The product is now called **Competitions** ("Compete" in the top bar); class challenges in the labs are still there.
- Tests: `tests/sql/open_platform_test.sql`, `tests/e2e/regression_open.py`.

## The Askolar team belongs to no school (December 2026)

**One database migration:** `20261207120000_askolar_platform_admin.sql` (already applied to the live Supabase project; also in `ALL_IN_ONE.sql`, now 8 migrations).

- A platform admin (the Askolar team) is no longer part of Dangila General Secondary School, or of any school. Their account names no school and has only the platform role. They are not listed among a school's people, and the top bar shows no school for them.
- The database keeps it that way: making someone a platform admin takes them out of their school.
- Platform admins still see and manage everything. **Administration → Schools → Manage** opens any school's own dashboard (terms, sections, people, report cards, calendar, site), with a bar that says which school you are managing and a **Stop managing** button. Opening "My school" without a school takes the Askolar team to the list of schools to manage.
- A school's own admins (teachers of the school with the school admin role) are unchanged.
- The top menu no longer has a separate **Schools** link: schools are part of Academy (its "Schools on Askolar" list and the full list at `#schools`, also linked in the footer). A school's pages mark Academy in the menu.
- Tests: `tests/sql/platform_admin_test.sql`; more checks in `tests/e2e/regression_portal.py`.

## Every school equal, school portals, an interactive Labs menu and page styles (December 2026)

**No database migration.** One Netlify function changed (`signup.mjs`), so redeploy.

- **Every school is equal.** Nothing in Askolar treats one school or one club as special anymore:
  - **About** is now **About Askolar**: the mission, how Askolar works, and the team. Older text about one club is not used there. Edit it in Administration → About Askolar and team.
  - The Brana STEM Club has a normal club page in Community, which links to its school, like every other club.
  - The footer links to **Schools** and About Askolar instead of one club. The Notices page and its join form are for every school and club.
  - Teachers join a school only with **that school's own teacher code**. The old club-wide code is gone from Administration → Users; the switch for teacher sign-up stays.
  - Certificates say "Askolar" instead of one club and school. Home-page notices come from every school.
- **Schools for everyone.** A new **Schools** page (top menu and footer) lists every school, with search and a region filter. Each school keeps its own page at `#s/<school>`.
- **Your school, after you log in.** The top bar shows your school's logo and name; the welcome message names it; the phone menu links to it.
- **The school portal.** A student of a school now lands in **their school's portal**, in the school's logo and colours: greeting, section and current term, what to continue, exams waiting, due soon, school notices, latest marks, lab progress rings, the school calendar, attendance and quick links. Logging in from the school's own page lands there too. Students on their own get the same friendly home at My Askolar.
- **The Labs menu is interactive.**
  - Everyone: search every lab and filter by grade (9–12), right in the menu.
  - After logging in it asks **"What would you like to do today?"** Students: do an experiment, learn a topic, build a project, continue. Teachers: show a lab in class, find a lab, assign to a class, set a challenge. The menu shapes itself to the answer and asks again at the next login.
  - Students see their progress in each subject inside the menu.
- **Menus with categories that open and close.** Each category in the side menus opens and closes like a drop-down; the one with the page you are on is always open, and your choices are remembered. On large screens the menu button makes the side menu narrow (icons only).
- **Page styles.** Work pages (gradebook, attendance, report cards, marking, reports, users, audit log) use the whole width. Every lab has a **Focus** button: one lab as big as the screen, previous and next, full screen, Escape to leave. Good for a projector.
- Tests: `tests/e2e/regression_portal.py` (34 checks); older tests updated for the new pages.

## School administration, families and an admin overview (December 2026)

**One database migration:** `20261206120000_askolar_school_admin.sql` (already applied to the live Supabase project; also in `ALL_IN_ONE.sql`, now 7 migrations and 56 tables). No new Netlify functions or settings.

- **School administration (My school → Academics).**
  - **Academic year:** the school's terms (semesters), one marked as current.
  - **Sections:** homerooms such as 9A, each with a homeroom teacher. Every student is in one section; the admin ticks students in a searchable list.
  - **School calendar:** holidays, exam weeks, meetings and events. Public dates also show on the school's site under "Coming up".
  - **Report cards:** for each term and section, every student's result per class (the weighted gradebook average) and attendance. Homeroom teachers write a comment; the school's admins add the principal's comment and publish. Publishing tells the student and their linked parents. Cards print or save as PDF; the list downloads as CSV.
  - **Families:** the school (or the student) makes a one-time family code, with a printable slip for parents.
  - The overview's set-up checklist now includes the school year's first steps.
- **Teachers (Academy → Marks and records).**
  - **Gradebook:** tests, quizzes and other tasks per class and term, each with points and a weight. Type marks in a grid (Enter moves down); marks above the maximum are flagged. Results and class averages update; download as CSV. Works for independent teachers' classes too.
  - **Attendance:** the register for a section and a day, P / L / A / E with an optional note, "Everyone present", and the last 30 days per student. Days in the future, or more than 60 days ago, are refused.
- **Students (Academy → My results):** class marks in Grades, Report cards, and their own Attendance. **My Askolar → My family** makes a family code and shows linked parents (who can be removed).
- **Parents** now land in **My family**: link a child with the code, then see each child's report cards, absences and late days, class results, recent exams and labs completed. Find a tutor stays one click away.
- **Labs per role.** The labs are open to everyone. Only students keep progress, the "I did this experiment" button, lab reports and certificates. Teachers get class tools on every lab instead (Assign to a class, Set a challenge, Full screen) and no lab report drawer. Visitors, parents and tutors simply use the labs.
- **Administration overview.** The Askolar team lands on "Askolar at a glance": people, schools, active learners, listed tutors, a "Needs attention" queue (schools asking to join, tutor profiles to check, accounts waiting, open safety reports), people by account, recent changes. The menu is grouped into People, Learning content, Communication, Safety and Settings; the "Payments (soon)" item is gone.
- **Menus with categories everywhere.** Academy: Teaching, Content, Marks and records, School (teachers); My learning and My results (students). My school: Academics, People, School site, Settings. Labs: Labs, Teaching with labs (teachers), Projects, Tools.
- Tests: `tests/sql/school_admin_test.sql` and `tests/e2e/regression_school_admin.py` (51 checks).

## Tutors, Labs and simpler navigation (December 2026)

**One database migration:** `20261203130000_askolar_tutors.sql` (already applied to the live Supabase project; also in `ALL_IN_ONE.sql`). Redeploy so the updated `signup.mjs` (tutor and parent sign-up) goes live.

- **Tutors is open.**
  - **Tutors** sign up and write a profile: photo, colour, headline, subjects, grades, languages, online or in person, areas, availability and a price note. A live preview shows how families see it.
  - The tutor accepts the tutor agreement, then sends the profile for checking. The Askolar team sees the tutor's Fayda ID in person and calls one reference (Admin → Tutors). Only then is the tutor listed. ID numbers are never stored.
  - **Families** find tutors by subject, grade and way of learning, and ask for sessions.
    - Students may ask only for online sessions; in-person sessions must come from a parent account. The database enforces this.
    - A request names an area, never a home address.
  - When the tutor accepts, both sides write to each other in Askolar; the Askolar team can read messages for safety.
  - After the sessions, the family leaves a review. Children's names show shortened (Abebe K.).
  - Askolar takes no payments: the price is information only.
  - The agreement and family safety rules are editable in Admin → Tutors. They start as **starter texts to replace with your own**.
- **New accounts: parent and tutor.** The sign-up page groups six account types into "To learn", "To teach" and "For a whole school".
- **Studio is now Labs**, and products are named without "Askolar" (Labs, Tutors, Academy, Challenges, Community). New addresses are `#labs` and `#my/labs`; old Studio links still work. The page path starts with "Home".
- **One layout for every product.** On phones, the tab bar shows the product you are in plus its own main sections (Tutors: Requests, Safety; Labs: Explore, Projects …), always with Search and Menu.
- **Logging in.**
  - The login page asks "Student, Teacher, Tutor or Parent" to show the right help.
  - Each person lands on their own home: teachers in Academy, school admins in My school, tutors and parents in Tutors.
  - Each school has its own login page: `askolar.com/<school>` → Log in.
- **Logo alignment.** The header logo now lines up with the page content on the website, and with the side menu in the apps.
- Tests: `tests/sql/tutors_test.sql` and `tests/e2e/regression_tutors.py` (36 checks).

## Askolar schools (December 2026)

**One database migration:** `20261203120000_askolar_schools.sql` (already applied to the live Supabase project; also in `ALL_IN_ONE.sql`). Redeploy so the updated `signup.mjs` and `users.mjs` go live.

- **Each school is a private space.** Every person belongs to at most one school. School teachers and school admins now see only their own school's people, classes, courses, exams and results; before, every teacher could see the whole platform. Only the platform admin sees everything. All 60 or so rules that used the platform-wide teacher check were rewritten, and the tests check both directions (school 1 cannot see school 2, and the other way round).
- **From request to school in one click.** In Admin → Schools, "Create the school" picks its address (askolar.com/<school>). The person who asked becomes its first school admin, and the school gets its own teacher code. The Askolar team can also suspend a school.
- **Each school's public site** at `askolar.com/<school>` (in the app: `#s/<school>`): its logo, cover picture, colours, short line, About text, numbers, notices, clubs, its own pages, a Join page and contact details. The old `#academy/<school>` addresses open the new site.
- **My school** (for the school's teachers; most of it for school admins):
  - Overview with a set-up checklist and the people waiting for approval.
  - Customize the site, with a live preview.
  - Pages: write, reorder, publish or hide, with starter pages (Admissions, About us, Contact).
  - Notices: all of the school's teachers can post them.
  - Teachers and students: approve or decline, make or stop school admins, remove people, add accounts and print login slips.
  - How people join: the teacher code (copy or make a new one) and each class's code.
  - Classes, school settings (listed or hidden, teacher requests on or off) and the school's activity log.
- **Joining the right school.** A teacher signs up by picking their school, with its teacher code (a teacher at once) or without it (the school's admin approves). A student's class code puts them in that class's school. Nobody can join another school's class.
- **Account tools per school.** Teachers manage only their own school's students; school admins also manage its teachers. Before, any teacher could reset any student's password on the whole platform.
- Tests: `tests/sql/schools_test.sql` (about 50 checks), `tests/e2e/regression_schools.py` (37 checks).

## Askolar accounts and Studio (December 2026)

**One database migration:** `20261129130000_askolar_accounts.sql` (already applied to the live Supabase project; it is also in `ALL_IN_ONE.sql`). After the next deploy, the new sign-up server code (`signup.mjs`, `users.mjs`) goes live.

- **Four ways to join** (`#signup`): a student (with a class code, or on their own), an independent teacher, a teacher at a school on Askolar, and a school asking to join.
- **Independent teachers** (new role `educator`). They make their own classes, courses, exams and challenges, and see only the students who joined one of their classes. They belong to no school. Every rule is enforced in the database (row-level security), not only in the page.
- **Independent students** learn with Studio, Challenges and Community, and can join a teacher's class later with its code.
- **School requests.** A school fills in a short form, and its account waits while the Askolar team follows up. Admins see every request in Admin → Schools and set its status (new, contacted, approved, declined). School spaces at askolar.com/school come next.
- **Studio, redesigned.** Students get a "continue where you left off" card, quick actions, a stats strip, subject tiles with progress rings and the next lab, projects with "New project" and "From a template" next to them, and their next certificate.
- **Studio for teachers.** No personal progress and nothing to submit. Instead: subjects with lab counts, and a new **Use labs in class** page that assigns any lab to a class's classwork.
- **Explore labs** is grouped by subject, then by topic, with search, subject chips and a status filter.
- **11 real project templates.** Each has a goal, steps, and what "done" looks like; the CAD and maths templates include a starting design. "Use this template" saves a draft project and opens it in its studio.
- **Studio menu**: subject tiles with their colour, lab count and topics.
- Tests: `tests/sql/accounts_test.sql`, `tests/e2e/regression_accounts.py`, and new Studio checks in `test_ui.py`.

## Askolar (November 2026)

**No database changes.** Every page, address and feature still works.

- **New name: Askolar** (Amharic አስኮላር). Products: Askolar Studio, Tutors, Academy, Challenges and Community. Settings that still say "BranaSpace", including the one the Phase 1 migration saved, show Askolar on their own, so no migration is needed.
- **Global wording.** The website no longer presents Askolar as made at one school. The footer is Askolar's own; the Brana STEM Club keeps its club page. Dangila General Secondary School stays school 1 in the data.
- **New logo**: a white "A" with a gold crossbar and spark on a blue gradient. New app icons (`assets/icons`), and the manifest and theme colour are updated.
- **Projects are now part of Studio.** Studio's menu has Labs, Projects, and Achievements and tools. Old `#projects` and `#my/projects/...` links open the matching Studio pages.
- **Simpler product colours**: Studio blue, Tutors green, Academy violet, Challenges rose, Community cyan.
- **Afaan Oromoo** (`assets/js/space/i18n-om.js`, first version: please have a native speaker check it). A language menu (English, አማርኛ, Afaan Oromoo) replaces the two-way button.
- **Day and night**: sun and moon icons, plus Light, Dark and Auto in the phone menu and settings.
- **Phones**: a tab bar with Home, Studio, Search, Academy and Menu, and a search sheet (also Ctrl K, or "/"). The menu was redesigned with product tiles, subjects, and language and theme switches. Messages no longer cover the tab bar.
- **Progress by subject**: a ring per subject with completed and in-progress counts, and a "Next lab" or "Continue" link.
- **Tests**: browser tests now block outside websites, so they give the same result on GitHub and offline. This fixes the `regression_core.py` failure, which came from a made-up GeoGebra address answering 410 on GitHub. Tests cover the five products, Oromo, search, the tab bar and the menu.

## UI foundation: the BranaSpace interface (November 2026)

A new look for every page and one app shell for the six products. **No database changes.** Every existing page, address and feature still works.

**Design system** (`assets/css/space.css`)
- Inter for text and Noto Sans Ethiopic for Amharic; deep navy and blue on white and soft grey; thin borders, soft shadows and one quiet accent colour per product.
- Shared building blocks (`STEM.ds` in `assets/js/space/shell.js`): page headers, stat cards, panels, lists, chips, progress bars, empty states and a 24px icon set (`STEM.ico`). Light and dark themes; motion turns off when the device asks for reduced motion.

**App shell** (`assets/js/space/shell.js`)
- Logged-in pages open inside the shell: a product switcher, search across pages, labs and subjects (press `/`), the bell and account in the top bar, a sidebar with the product's sections for your role, and breadcrumbs.
- Switch product without logging in again. The last product you used opens first (`#my`).
- The sidebar only shows what your role uses. Each page and the database still check permissions themselves.
- On phones the sidebar slides in from the ☰ button.
- Every old address (`#physics`, `#classes`, `#exam-…`, `#admin` and so on) opens inside the right product, with the right section marked.

**Dashboards** (`assets/js/space/dash-learn.js`, `assets/js/space/dash-more.js`; addresses `#my/<product>/<section>`)
- My BranaSpace: notifications and account settings.
- Brana Studio: overview, explore labs (search and filters), subjects, my labs, project studios. Lab reports, achievements, coding lab, library and AI Studio are linked.
- Brana Projects: overview, all projects, drafts, published, create (choose a studio) and templates (ideas for each studio).
- Brana Academy for students: overview, assignments, grades, feedback and calendar. For teachers: overview, question bank, marking and reports. For admins: school, teachers and settings.
- Brana Challenges for students: overview with points, open challenges and the class leaderboard; available, in progress, submissions, results, leaderboards and badges. For teachers: set a challenge (opens the class on its Challenges tab) and review submissions.
- Brana Community: a feed of stories and notices, clubs, my posts, notifications, and for staff the reports to review and notices.
- Brana Tutors: an honest preview of what opens in Phase 3. Example screens are labelled.
- Administration: the existing Admin page, one section at a time from the sidebar.

**Website**
- New home page: a hero with an app preview, a stats band from the real lab counts, the six products, a learner's journey, audiences, Studio subjects, certificates and notices.
- Six different product pages (`assets/js/space/landing.js`). Brana Studio runs a real lab in its hero. Tutors shows the safety rules and an example booking screen. Academy lists the real schools. Community shows real stories, clubs and notices. Challenges shows how challenges and leaderboards work.

**Tests**
- New `tests/e2e/test_ui.py`: the shell, switcher, search, menus for each role, every dashboard section for a student, a teacher and an admin, the six product pages, dark mode and the phone layout.

## Phase 1: BranaSpace foundation (November 2026)

**Brand and navigation**
- The platform is now **BranaSpace** ("One Space. Many Ways to Learn."). The club keeps its name, the Brana STEM Club.
- New top menu: Home, Studio, Tutors, Projects, Academy, Challenges, Community. Role-based "My space" menus, a new phone menu and footer.
- New home page and six product pages; a page for Dangila General Secondary School (`#academy/dangila-gss`) and for the Brana STEM Club (`#community/brana-stem-club`, the old About page). Old links keep working.
- Admin → Products switches each product on, to preview, or off. Brana Tutors starts in preview.
- Amharic for the new pages.

**Shared foundation** (database migration `20261128120100_branaspace_foundation.sql`)
- Schools and memberships (several roles per person), guardians, communities, notifications, user reports and moderation, an append-only audit log, product switches.
- Dangila General Secondary School is school 1; every existing class, course, exam, notice and challenge belongs to it. Existing accounts keep their roles.
- Children's privacy: visitors and other schools see a student's first name and initial on the blog and shared profiles. Admin → Users → Age sets age groups.
- The notification bell: marked assignments, new class posts, approved teacher accounts, answers to reports.
- Report links on blog posts, blog comments, class comments and shared profiles; Admin → Reports for teachers and admins; Admin → Audit log.
- The account server function and the setup page write to the audit log.

**Speed**
- Simulations load the first time they are opened: the first download is about 36% smaller (from 60 scripts and 890 KB to 36 scripts and 568 KB on the home page). The offline app still saves every lab.

**Engineering**
- Database changes are Supabase CLI migrations (`supabase/migrations`); `ALL_IN_ONE.sql` is generated from them.
- Security tests for the database (`tests/sql`, about 80 checks, including refused attempts), run on an empty Postgres with the migrations applied twice.
- Browser tests in the repository (`tests/e2e`), including the earlier phases' tests.
- GitHub Actions: checks on every push; database migrations to staging on every push to `main`, and to production after approval.
- Netlify: previews and the staging branch use the staging database.

**Before Phase 1 (production fixes, already in the Brana STEM repository)**
- "Unsupported provider" error: the Google button stays hidden until Google sign-in is switched on in Supabase.
- AI providers that are not switched on are hidden; a chosen model is never swapped silently.
- Smooth day/night switch with no flash; install button in the footer; `#setup` admin-only on the server; demo mode only on local addresses; security headers; repository-only files are not served.
