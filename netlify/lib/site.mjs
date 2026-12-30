// The site's name, its address and its public pages: the one place to change them.
// tools/build-web.mjs puts them in the page's title, tags, sitemap.xml, robots.txt and the install file; the preview cards
// (netlify/functions/card.mjs) and tools/make_share.py read them too. A new name also needs the share pictures drawn again:
//   python3 tools/make_share.py --png
// Not covered: the phone app, the database's own texts, and the messages of the other functions.
export const BRAND = 'Supademy';
export const SITE = 'https://supademy.com';

// What a search engine may list. A page belongs here only if it has its own address, real text, and nobody's personal data.
// title: under 60 characters. description: under 160. picture: 1200x630, in apps/web.
export const PAGES = [
  {
    path: '/',
    title: `${BRAND}: virtual STEM labs, classes and tutors in Ethiopia`,
    description: 'Virtual science and maths labs, school classes, tutors, competitions and textbooks in one place, for students, teachers, parents and schools in Ethiopia.',
    picture: 'assets/share/home.png',
    pictureText: `${BRAND}: science labs, classes and tutors in one place`,
  },
];
