// The site's name, its address and its public pages: the one place to change them.
// tools/build-web.mjs puts them in the page's title, tags, sitemap.xml, robots.txt and the install file; the preview cards
// (netlify/functions/card.mjs) and tools/make_share.py read them too. A new name also needs the share pictures drawn again:
//   python3 tools/make_share.py --png
// Not covered: the phone app, the database's own texts, and the messages of the other functions.
export const BRAND = 'Supademy';
export const SITE = 'https://supademy.com';
// Public on purpose: Bing reads it back at /indexnow.txt to see that a message about new pages (tools/tell-search.mjs) comes from this site.
export const INDEXNOW = 'aa20ab35d3346742b97f455edb1b24ff';
// The code from Google Search Console's "HTML tag" (the part inside content="..."). Empty: no tag. It proves who owns the site, so keep it once set.
export const GOOGLE_CODE = '';

// What a search engine may list. A page belongs here only if it has its own address, real text, and nobody's personal data.
// title: under 60 characters. description: under 160. picture: 1200x630, in apps/web. route: the same page inside the app, which
// takes its place when there is no internet. The words of each page are in apps/web/pages.mjs, which also makes the pages of the
// labs and their subjects (/labs/ohms-law/, /labs/physics/).
// These pages speak to every country and every subject. What belongs to one country (its textbooks, its national exams) has a page of
// its own: COUNTRIES in apps/web/pages.mjs, one entry for each.
// A one-word address must also be on the list of names no school may take (packages/contracts/rules.json and the database).
const share = (picture, about) => ({ picture: `assets/share/${picture}.png`, pictureText: `${BRAND}: ${about}` });
export const PAGES = [
  {
    path: '/',
    title: `${BRAND}: classes, tutors, labs and books in one place`,
    description: 'Learn, teach and practise any subject in one place: courses, classes, exams, tutors, virtual labs, books and competitions for students, parents and schools.',
    picture: 'assets/share/home.png',
    pictureText: `${BRAND}: learn, teach and practise in one place`,
  },
  { path: '/signup/', route: 'signup', title: `Sign up free · ${BRAND}`,
    description: 'Make a free account as a student, parent, teacher, tutor or school. See what each kind of account can do, what you need to join, and what stays private.', ...share('home', 'sign up') },
  { path: '/labs/', route: 'labs', title: `Free virtual labs for science and maths · ${BRAND}`,
    description: 'Free physics, chemistry, biology and maths labs that run in the browser. Take readings, change one thing at a time and see why. No account needed.', ...share('studio', 'Labs') },
  { path: '/learn/', route: 'learn', title: `Courses, homework and exams in one place · ${BRAND}`,
    description: 'Join a class with a code or follow a course on your own. Lessons, lectures, assignments, quizzes, exams and marks for any subject, on a phone or a computer.', ...share('academy', 'Learn') },
  { path: '/tutors/', route: 'tutors', title: `Find a tutor, online or at home · ${BRAND}`,
    description: 'Find a tutor by subject, grade, language and price. Every tutor’s ID and a reference are checked first, and a parent agrees before a child is taught.', ...share('tutors', 'Tutors') },
  { path: '/tutors/teach/', route: 'tutors/teach', title: `Teach online or in person · ${BRAND}`,
    description: 'Teach any subject at the times and the price you choose. See what your lessons could come to, how tutors are checked, and how to sell a course of your own.', ...share('tutors', 'Tutors') },
  { path: '/compete/', route: 'competitions', title: `Student quizzes and hackathons · ${BRAND}`,
    description: 'Enter quizzes that are marked at once and hackathons judged by people. Compete alone, in a team or for your school, and earn a certificate.', ...share('challenges', 'Compete') },
  { path: '/books/', route: 'books', title: `Free textbooks, guides and exam help · ${BRAND}`,
    description: 'Find free textbooks, teacher guides and exam information by country, subject and grade, with links to the official pages and to open books for any country.', ...share('home', 'books') },
  { path: '/schools/', route: 'schools', title: `Classes, exams and marks for schools · ${BRAND}`,
    description: 'Give your school one place for classes, assignments, exams, attendance, report cards, notices and parents, in English, Amharic, Afaan Oromoo and Swahili.', ...share('school', 'Schools') },
  { path: '/parents/', route: 'home', title: `For parents: marks, attendance, tutors · ${BRAND}`,
    description: 'Link your child’s account to see marks, attendance and report cards on your phone, and decide about tutors before anybody contacts your child.', ...share('home', 'for parents') },
  { path: '/how-it-works/', route: 'home', title: `How ${BRAND} works, and what is free`,
    description: 'How students, teachers, parents and schools use the site: what is free, what needs an account, how it works offline, and the languages it speaks.', ...share('home', 'how it works') },
  { path: '/about/', route: 'about', title: `About ${BRAND}: learning by doing`,
    description: 'Why this learning space exists, what is in it, and what it promises: free labs for everyone, and children’s names and details kept private.', ...share('home', 'about') },
  { path: '/help/', route: 'help', title: `Help: accounts, classes, parents · ${BRAND}`,
    description: 'Answers about passwords, joining a school or a class, using the labs without internet, seeing a child’s marks, safety and your data.', ...share('home', 'help') },
  { path: '/privacy/', route: 'privacy', title: `Privacy: what is kept, who sees it · ${BRAND}`,
    description: 'What is kept about you, who can see it, which services help to run the site, and how to download your data or have your account deleted.', ...share('home', 'privacy') },
];
