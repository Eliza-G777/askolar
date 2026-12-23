-- Askolar 3.2: the book library (links to official textbooks, national exam information and free guides).
-- Made by tools/build_library.py from tools/library/books.json. Rerunnable: it keeps everything else and refreshes these rows.
-- Askolar does not host the books: every row is a link to the publisher or the Ministry.
create table if not exists public.library_books (
  id        text primary key check (id ~ '^[a-z0-9-]+$'),
  country   text not null check (country ~ '^[A-Z]{2,3}$'),
  kind      text not null check (kind in ('textbook', 'teacher_guide', 'exam', 'guide', 'framework')),
  subject   text not null check (subject ~ '^[a-z-]+$'),
  grade     text not null check (length(grade) between 1 and 12),
  title     text not null check (length(title) between 1 and 200),
  lang      text not null default 'en' check (length(lang) between 2 and 8),
  source    text not null default '' check (length(source) <= 120),
  url       text not null check (url ~ '^https://[^[:space:]]+$' and length(url) <= 500),
  how       text not null default 'portal' check (how in ('file', 'portal')),
  checked   date,
  note      text not null default '' check (length(note) <= 300),
  position  int not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.library_books enable row level security;
drop policy if exists "library read" on public.library_books;
create policy "library read" on public.library_books for select using (published or public.is_admin());
drop policy if exists "library admin write" on public.library_books;
create policy "library admin write" on public.library_books for all using (public.is_admin()) with check (public.is_admin());
revoke all on public.library_books from anon, authenticated;
grant select on public.library_books to anon, authenticated;
grant insert, update, delete on public.library_books to authenticated;   -- the policy above lets only an Askolar admin through
insert into public.library_books (id, country, kind, subject, grade, title, lang, source, url, how, checked, note, position) values
  ('et-mathematics-g9-student', 'ET', 'textbook', 'mathematics', '9', 'Mathematics, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 1),
  ('et-mathematics-g10-student', 'ET', 'textbook', 'mathematics', '10', 'Mathematics, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 2),
  ('et-mathematics-g11-student', 'ET', 'textbook', 'mathematics', '11', 'Mathematics, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 3),
  ('et-mathematics-g12-student', 'ET', 'textbook', 'mathematics', '12', 'Mathematics, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 4),
  ('et-mathematics-teacher', 'ET', 'teacher_guide', 'mathematics', '9-12', 'Mathematics: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 5),
  ('et-physics-g9-student', 'ET', 'textbook', 'physics', '9', 'Physics, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 6),
  ('et-physics-g10-student', 'ET', 'textbook', 'physics', '10', 'Physics, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 7),
  ('et-physics-g11-student', 'ET', 'textbook', 'physics', '11', 'Physics, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 8),
  ('et-physics-g12-student', 'ET', 'textbook', 'physics', '12', 'Physics, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 9),
  ('et-physics-teacher', 'ET', 'teacher_guide', 'physics', '9-12', 'Physics: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 10),
  ('et-chemistry-g9-student', 'ET', 'textbook', 'chemistry', '9', 'Chemistry, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 11),
  ('et-chemistry-g10-student', 'ET', 'textbook', 'chemistry', '10', 'Chemistry, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 12),
  ('et-chemistry-g11-student', 'ET', 'textbook', 'chemistry', '11', 'Chemistry, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 13),
  ('et-chemistry-g12-student', 'ET', 'textbook', 'chemistry', '12', 'Chemistry, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 14),
  ('et-chemistry-teacher', 'ET', 'teacher_guide', 'chemistry', '9-12', 'Chemistry: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 15),
  ('et-biology-g9-student', 'ET', 'textbook', 'biology', '9', 'Biology, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 16),
  ('et-biology-g10-student', 'ET', 'textbook', 'biology', '10', 'Biology, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 17),
  ('et-biology-g11-student', 'ET', 'textbook', 'biology', '11', 'Biology, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 18),
  ('et-biology-g12-student', 'ET', 'textbook', 'biology', '12', 'Biology, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 19),
  ('et-biology-teacher', 'ET', 'teacher_guide', 'biology', '9-12', 'Biology: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 20),
  ('et-ict-g9-student', 'ET', 'textbook', 'ict', '9', 'Information technology, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 21),
  ('et-ict-g10-student', 'ET', 'textbook', 'ict', '10', 'Information technology, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 22),
  ('et-ict-g11-student', 'ET', 'textbook', 'ict', '11', 'Information technology, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 23),
  ('et-ict-g12-student', 'ET', 'textbook', 'ict', '12', 'Information technology, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 24),
  ('et-ict-teacher', 'ET', 'teacher_guide', 'ict', '9-12', 'Information technology: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 25),
  ('et-technical-drawing-g9-student', 'ET', 'textbook', 'technical-drawing', '9', 'Technical drawing, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 26),
  ('et-technical-drawing-g10-student', 'ET', 'textbook', 'technical-drawing', '10', 'Technical drawing, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 27),
  ('et-technical-drawing-g11-student', 'ET', 'textbook', 'technical-drawing', '11', 'Technical drawing, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 28),
  ('et-technical-drawing-g12-student', 'ET', 'textbook', 'technical-drawing', '12', 'Technical drawing, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 29),
  ('et-technical-drawing-teacher', 'ET', 'teacher_guide', 'technical-drawing', '9-12', 'Technical drawing: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 30),
  ('et-mathematics-g7-student', 'ET', 'textbook', 'mathematics', '7', 'Mathematics, Grade 7: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 31),
  ('et-mathematics-g8-student', 'ET', 'textbook', 'mathematics', '8', 'Mathematics, Grade 8: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 32),
  ('et-general-science-g7-student', 'ET', 'textbook', 'general-science', '7', 'General science, Grade 7: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 33),
  ('et-general-science-g8-student', 'ET', 'textbook', 'general-science', '8', 'General science, Grade 8: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 34),
  ('et-english-g9-student', 'ET', 'textbook', 'english', '9', 'English, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://learn-english.moe.gov.et/storage/English%20Textbook/15.%20English%20Grade%209%20TextbookFinal_June%2030.pdf', 'file', '2026-12-23'::date, 'A PDF file from the Ministry English portal.', 35),
  ('et-english-portal', 'ET', 'guide', 'english', 'all', 'Ministry English learning portal', 'en', 'Ministry of Education, Ethiopia', 'https://learn-english.moe.gov.et/', 'portal', '2026-12-23'::date, 'English textbooks and learning material from the Ministry.', 36),
  ('et-framework', 'ET', 'framework', 'all', 'all', 'Curriculum framework for Ethiopian education (KG to Grade 12)', 'en', 'Ministry of Education, Ethiopia', 'https://moe.gov.et/storage/Books/Curriculum%20Framework%20for%20Ethiopian%20Education%20(KG%20%E2%80%93%20Grade%2012).pdf', 'file', '2026-12-23'::date, 'What each stage of school is meant to teach, from the Ministry.', 37),
  ('et-exam-info', 'ET', 'exam', 'all', '12', 'Grade 12 national exam: official information desk', 'en', 'Ministry of Education, Ethiopia', 'https://examinfo.moe.gov.et/', 'portal', '2026-12-23'::date, 'Subjects, dates, structure and notices for the Grade 12 national exam (Ethiopian Secondary School Leaving Certificate Examination).', 38),
  ('et-exam-about', 'ET', 'exam', 'all', '12', 'About the Grade 12 national exam', 'en', 'Ministry of Education, Ethiopia', 'https://examinfo.moe.gov.et/about', 'portal', '2026-12-23'::date, 'How the exam is run and who runs it.', 39),
  ('et-moe', 'ET', 'guide', 'all', 'all', 'Ministry of Education, Ethiopia: books and documents', 'en', 'Ministry of Education, Ethiopia', 'https://moe.gov.et/', 'portal', '2026-12-23'::date, 'The Ministry website. Official papers and notices are published here.', 40),
  ('ext-khan', 'ALL', 'guide', 'all', 'all', 'Khan Academy: free lessons in maths, physics, chemistry and biology', 'en', 'Khan Academy', 'https://www.khanacademy.org/', 'portal', '2026-12-23'::date, 'Free videos and practice.', 41),
  ('ext-openstax', 'ALL', 'guide', 'all', '11-12', 'OpenStax: free open textbooks for science and maths', 'en', 'OpenStax, Rice University', 'https://openstax.org/', 'portal', '2026-12-23'::date, 'Free textbooks under an open licence. Written for other countries, so use them beside the Ethiopian books.', 42),
  ('ext-libretexts', 'ALL', 'guide', 'all', '11-12', 'LibreTexts: free open textbooks', 'en', 'LibreTexts', 'https://libretexts.org/', 'portal', '2026-12-23'::date, 'Free chemistry, physics, biology and maths texts.', 43),
  ('ext-phet', 'ALL', 'guide', 'all', 'all', 'PhET: free science and maths simulations', 'en', 'University of Colorado Boulder', 'https://phet.colorado.edu/', 'portal', '2026-12-23'::date, 'Simulations to try beside the Askolar labs.', 44)
on conflict (id) do update set country = excluded.country, kind = excluded.kind, subject = excluded.subject, grade = excluded.grade, title = excluded.title,
  lang = excluded.lang, source = excluded.source, url = excluded.url, how = excluded.how, checked = excluded.checked, note = excluded.note, position = excluded.position;
notify pgrst, 'reload schema';
