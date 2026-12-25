-- Askolar, Plan C Phase 4: the same access rules, asked once per query instead of once per row.
--
-- Most read policies called a function for every row ("is this course mine to see?"), so a screen got slower with
-- every school that joined: at 100 schools a student's course list took 2 s and a teacher's marking badge 17 s.
-- Each helper below answers the question the other way round, once: "which courses (classes, people...) are
-- mine?", and the policy asks whether the row is in that set. Who can see what does not change.
-- (tests/check_rls_equivalence.sh compares every person's rows before and after this file.)
--
-- Only rules that govern reading change (SELECT, and ALL whose USING also filters reads); rules for
-- INSERT/UPDATE/DELETE alone keep their one-row checks. Safe to run again.

-- ---------------------------------------------------------------------------------------------------------------
-- What is mine: each helper returns only what the signed-in person could already find out for themselves.

-- the school I work at (teacher or school admin); null for everyone else (the platform admin is checked separately)
create or replace function public.my_staff_school() returns uuid language sql stable security definer set search_path = public as $$
  select school_id from profiles where id = auth.uid() and role in ('teacher','admin')
$$;

-- the school I administer (for the rules that used school_admin_of)
create or replace function public.my_admin_school() returns uuid language sql stable security definer set search_path = public as $$
  select public.my_school() where public.has_school_role(public.my_school(), array['school_admin'])
$$;

-- courses where staff_of_course() is true
create or replace function public.my_staff_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from courses where (select public.is_admin())
  union all select id from courses where school_id = (select public.my_staff_school())
  union all select id from courses where created_by = (select auth.uid()) and tutor_id is null and (select public.is_teacher_role())
  union all select id from courses where tutor_id = (select auth.uid()) and (select public.tutor_not_paused())
$$;

-- courses where course_visible() is true: the staff ones; published school or open courses (by section when the
-- course is limited to sections); tutor courses I joined, while the tutor is open and the fee is met
create or replace function public.my_visible_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select public.my_staff_course_ids()
  union all
  select c.id from courses c
   where c.school_id is null and c.published and c.tutor_id is null
     and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
          or c.id in (select cs.course_id from course_sections cs join section_members sm on sm.section_id = cs.section_id
                       where sm.user_id = (select auth.uid())))
  union all
  select c.id from courses c
   where c.school_id = (select public.my_school()) and c.published and c.tutor_id is null
     and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
          or c.id in (select cs.course_id from course_sections cs join section_members sm on sm.section_id = cs.section_id
                       where sm.user_id = (select auth.uid())))
  union all
  select c.id from course_members m join courses c on c.id = m.course_id
   where m.user_id = (select auth.uid()) and m.status = 'active' and c.published and c.tutor_id is not null
     and public.tutor_is_open(c.tutor_id) and public.course_fee_met(c.id, (select auth.uid()))
$$;

-- courses I created (owns_course)
create or replace function public.my_owned_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from courses where created_by = (select auth.uid())
$$;

-- assignments of the courses I staff, and of the courses I created
create or replace function public.my_staff_assignment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assignments where course_id in (select public.my_staff_course_ids())
$$;
create or replace function public.my_owned_assignment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assignments where course_id in (select public.my_owned_course_ids())
$$;

-- classes I am a member of; classes where staff_of_class() is true; classes I own
create or replace function public.my_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select class_id from class_members where user_id = (select auth.uid())
$$;
create or replace function public.my_staff_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from classes where (select public.is_admin())
  union all select id from classes where school_id = (select public.my_staff_school())
  union all select id from classes where owner_id = (select auth.uid()) and (select public.is_teacher_role())
$$;
create or replace function public.my_owned_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from classes where owner_id = (select auth.uid())
$$;

-- exams where staff_of_exam() is true; exams I created
create or replace function public.my_staff_exam_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from exams where (select public.is_admin())
  union all select id from exams where school_id = (select public.my_staff_school())
  union all select id from exams where created_by = (select auth.uid()) and (select public.is_teacher_role())
$$;
create or replace function public.my_owned_exam_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from exams where created_by = (select auth.uid())
$$;

-- students in the classes I own (teaches_student), and everyone staff_sees_user() lets me see apart from the
-- platform admin, who is asked about on its own: those students and the people of the school I work at
create or replace function public.my_taught_student_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select m.user_id from class_members m join classes c on c.id = m.class_id
   where c.owner_id = (select auth.uid()) and m.role = 'student' and (select public.is_teacher_role())
$$;
create or replace function public.my_seen_user_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select public.my_taught_student_ids()
  union all select id from profiles where school_id = (select public.my_staff_school())
$$;

-- the children linked to me (is_guardian_of)
create or replace function public.my_ward_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select student_id from guardianships where guardian_id = (select auth.uid()) and status = 'active'
$$;

-- sections of the school I work at, and of the school I administer
create or replace function public.my_staff_section_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from school_sections where school_id = (select public.my_staff_school())
$$;
create or replace function public.my_admin_section_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from school_sections where school_id = (select public.my_admin_school())
$$;

-- assessments of the classes I staff
create or replace function public.my_staff_assessment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assessments where class_id in (select public.my_staff_class_ids())
$$;

do $$
declare f text;
begin
  -- visitors may call what the old helpers let them call (they get nothing of anyone's)
  foreach f in array array['my_staff_school','my_admin_school','my_staff_course_ids','my_visible_course_ids','my_owned_course_ids',
    'my_staff_assignment_ids','my_owned_assignment_ids','my_class_ids','my_staff_class_ids','my_owned_class_ids','my_staff_exam_ids',
    'my_owned_exam_ids','my_taught_student_ids','my_seen_user_ids','my_ward_ids'] loop
    execute format('revoke all on function public.%I() from public', f);
    execute format('grant execute on function public.%I() to anon, authenticated, service_role', f);
  end loop;
  -- section_school() and assessment_class() were never callable by visitors, and these stand in for them
  foreach f in array array['my_staff_section_ids','my_admin_section_ids','my_staff_assessment_ids'] loop
    execute format('revoke all on function public.%I() from public, anon', f);
    execute format('grant execute on function public.%I() to authenticated, service_role', f);
  end loop;
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- People

alter policy "profiles read" on public.profiles
  using (id = (select auth.uid()) or (select public.is_admin()) or id in (select public.my_seen_user_ids()));
alter policy "profiles educator read" on public.profiles
  using ((select public.is_educator()) and id in (select public.my_taught_student_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Courses and what hangs from them

alter policy "courses read" on public.courses
  using ((select auth.uid()) is not null and id in (select public.my_visible_course_ids()));
alter policy "courses staff" on public.courses
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "courses educator" on public.courses
  using ((select public.is_educator()) and created_by = (select auth.uid()))
  with check ((select public.is_educator()) and created_by = (select auth.uid()));
alter policy "courses tutor" on public.courses
  using (tutor_id = (select auth.uid()) and (select public.tutor_not_paused()))
  with check (tutor_id = (select auth.uid()) and (select public.tutor_not_paused()));

alter policy "course sections read" on public.course_sections
  using (course_id in (select public.my_visible_course_ids()));
alter policy "course sections staff" on public.course_sections
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "units read" on public.course_units
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()));
alter policy "units staff" on public.course_units
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "announcements read" on public.course_announcements
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()));
alter policy "announcements staff" on public.course_announcements
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "course members read" on public.course_members
  using (user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()) or course_id in (select public.my_staff_course_ids()));

alter policy "lessons read" on public.lessons
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids())
         and (release_at is null or release_at <= now()));
alter policy "lessons staff" on public.lessons
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));
alter policy "lessons educator" on public.lessons
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()))
  with check ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));

alter policy "lesson progress read" on public.lesson_progress
  using (user_id = (select auth.uid()) or course_id in (select public.my_staff_course_ids())
         or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "lesson progress educator read" on public.lesson_progress
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));

alter policy "assignments read" on public.assignments
  using ((published and (select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()))
         or course_id in (select public.my_staff_course_ids()));
alter policy "assignments staff" on public.assignments
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));
alter policy "assignments educator" on public.assignments
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()))
  with check ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));
alter policy "assignment keys staff" on public.assignment_keys
  using (assignment_id in (select public.my_staff_assignment_ids()))
  with check (assignment_id in (select public.my_staff_assignment_ids()));

alter policy "submissions read" on public.submissions
  using (user_id = (select auth.uid()) or assignment_id in (select public.my_staff_assignment_ids()));
alter policy "submissions educator read" on public.submissions
  using ((select public.is_educator()) and assignment_id in (select public.my_owned_assignment_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Classes

alter policy "classes read" on public.classes
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()) or id in (select public.my_class_ids()));
alter policy "classes staff" on public.classes
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "classes educator" on public.classes
  using ((select public.is_educator()) and owner_id = (select auth.uid()))
  with check ((select public.is_educator()) and owner_id = (select auth.uid()));

alter policy "members read" on public.class_members
  using (class_id in (select public.my_staff_class_ids()) or user_id = (select auth.uid()) or class_id in (select public.my_class_ids()));

alter policy "assessments read" on public.assessments
  using (class_id in (select public.my_staff_class_ids()) or (published and class_id in (select public.my_class_ids())));
alter policy "assessments staff" on public.assessments
  using (class_id in (select public.my_staff_class_ids()))
  with check (class_id in (select public.my_staff_class_ids()));
alter policy "scores read" on public.assessment_scores
  using (assessment_id in (select public.my_staff_assessment_ids())
         or (user_id = (select auth.uid()) and exists (select 1 from public.assessments a where a.id = assessment_scores.assessment_id and a.published)));
alter policy "scores staff" on public.assessment_scores
  using (assessment_id in (select public.my_staff_assessment_ids()))
  with check (assessment_id in (select public.my_staff_assessment_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Exams

alter policy "exams read" on public.exams
  using ((published and (select auth.uid()) is not null and (school_id is null or school_id = (select public.my_school())))
         or id in (select public.my_staff_exam_ids()));
alter policy "exams staff" on public.exams
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "exams educator" on public.exams
  using ((select public.is_educator()) and created_by = (select auth.uid()))
  with check ((select public.is_educator()) and created_by = (select auth.uid()));

alter policy "questions staff" on public.exam_questions
  using (exam_id in (select public.my_staff_exam_ids()))
  with check (exam_id in (select public.my_staff_exam_ids()));
alter policy "questions educator" on public.exam_questions
  using ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()))
  with check ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()));

alter policy "attempts read" on public.attempts
  using (user_id = (select auth.uid()) or exam_id in (select public.my_staff_exam_ids())
         or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "attempts educator read" on public.attempts
  using ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- A student's own records, seen by their school and teachers

alter policy "progress read" on public.lab_progress
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "progress educator read" on public.lab_progress
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));

alter policy "certificates read" on public.certificates
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "certificates educator read" on public.certificates
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));

alter policy "badges read" on public.badges
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "badges educator read" on public.badges
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));
alter policy "badges staff" on public.badges
  using (class_id in (select public.my_staff_class_ids()))
  with check (class_id in (select public.my_staff_class_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Sections, attendance and report cards

alter policy "attendance read" on public.attendance
  using ((select public.is_admin()) or section_id in (select public.my_staff_section_ids())
         or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()));
alter policy "section members read" on public.section_members
  using ((select public.is_admin()) or section_id in (select public.my_staff_section_ids())
         or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()));
alter policy "section members admin" on public.section_members
  using ((select public.is_platform_admin()) or section_id in (select public.my_admin_section_ids()))
  with check ((select public.is_platform_admin()) or section_id in (select public.my_admin_section_ids()));
alter policy "report cards read" on public.report_cards
  using ((select public.is_admin()) or school_id = (select public.my_staff_school())
         or (published and (user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()))));
alter policy "report cards staff" on public.report_cards
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));

-- ---------------------------------------------------------------------------------------------------------------
-- Payments

alter policy "payments read" on public.payments
  using (payer_id = (select auth.uid()) or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids())
         or course_id in (select public.my_staff_course_ids()) or (select public.is_platform_admin()));
