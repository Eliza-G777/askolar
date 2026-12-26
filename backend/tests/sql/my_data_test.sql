-- Download my data: each person gets their own rows and nothing of anyone else's (no other names, words or records),
-- never a secret, and a parent gets the link to a child but not the child's records. Everything is rolled back.
-- Markers: MINE-* belong to md_student, OTHER-* to another student, HIDDEN-* are not visible to md_student yet,
-- SECRET* are codes and keys.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false); select null::void;
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.has(doc text, bits text[], label text) returns void language plpgsql as $$
declare b text;
begin foreach b in array bits loop if position(b in doc) = 0 then raise exception 'TEST FAILED: % (missing %)', label, b; end if; end loop; end $$;
create or replace function pg_temp.lacks(doc text, bits text[], label text) returns void language plpgsql as $$
declare b text;
begin foreach b in array bits loop if position(b in doc) > 0 then raise exception 'SECURITY TEST FAILED: % (has %)', label, b; end if; end loop; end $$;

begin;
insert into schools (id, slug, name, status) values ('d0000000-0000-4000-8000-000000000001', 'md-school', 'MD School', 'active');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', v), '{"brana":true}'
from (values ('md_student', 'Selam Mine'), ('md_other', 'Odaa Another'), ('md_teacher', 'Tola Teacher'), ('md_parent', 'Worku Parent'), ('md_tutor', 'Genet Tutor'), ('md_team', 'Team Person')) t(n, v);
set session_replication_role = replica;
update profiles set role = 'student', school_id = 'd0000000-0000-4000-8000-000000000001', grade = 'Grade 10' where username in ('md_student', 'md_other');
update profiles set role = 'teacher', school_id = 'd0000000-0000-4000-8000-000000000001' where username = 'md_teacher';
update profiles set role = 'parent', independent = true where username = 'md_parent';
update profiles set role = 'tutor', independent = true where username = 'md_tutor';
update profiles set role = 'admin' where username = 'md_team';
insert into memberships (user_id, school_id, role, source) values (pg_temp.uid('md_student'), 'd0000000-0000-4000-8000-000000000001', 'student', 'role');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('md_parent'), pg_temp.uid('md_student'), 'parent', 'active');
insert into school_sections (id, school_id, grade, name, homeroom_teacher) values ('d5000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001', 'Grade 10', '10Z', pg_temp.uid('md_teacher'));
insert into section_members (section_id, user_id) values ('d5000000-0000-4000-8000-000000000001', pg_temp.uid('md_student')), ('d5000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'));
insert into attendance (section_id, user_id, day, status, note) values ('d5000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), current_date - 1, 'absent', 'MINE-att-note'),
  ('d5000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), current_date - 1, 'absent', 'OTHER-att-note');
insert into classes (id, name, code, owner_id, school_id) values ('dc000000-0000-4000-8000-000000000001', 'MD Class', 'SECRETCL', pg_temp.uid('md_teacher'), 'd0000000-0000-4000-8000-000000000001');
insert into class_members (class_id, user_id, role) values ('dc000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'student'), ('dc000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), 'student');
insert into class_posts (id, class_id, author_id, kind, title, body) values ('d9000000-0000-4000-8000-000000000001', 'dc000000-0000-4000-8000-000000000001', pg_temp.uid('md_teacher'), 'announcement', '', 'TEACHER-post');
insert into post_comments (post_id, author_id, body) values ('d9000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'MINE-comment'), ('d9000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), 'OTHER-comment');
insert into courses (id, title, school_id, created_by, published) values ('d1000000-0000-4000-8000-000000000001', 'MD Course', 'd0000000-0000-4000-8000-000000000001', pg_temp.uid('md_teacher'), true);
insert into assignments (id, course_id, title, points, published) values ('da000000-0000-4000-8000-000000000001', 'd1000000-0000-4000-8000-000000000001', 'MD Homework', 10, true);
insert into submissions (assignment_id, user_id, answer, grade, feedback, graded_at) values ('da000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'MINE-answer', 7, 'MINE-feedback', now()),
  ('da000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), 'OTHER-answer', 5, 'OTHER-feedback', now());
insert into assessments (id, class_id, title, max_points, published) values ('d4000000-0000-4000-8000-000000000001', 'dc000000-0000-4000-8000-000000000001', 'MD Quiz', 10, true),
  ('d4000000-0000-4000-8000-000000000002', 'dc000000-0000-4000-8000-000000000001', 'HIDDEN-test', 10, false);
insert into assessment_scores (assessment_id, user_id, score, comment) values ('d4000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 8, 'MINE-score-comment'),
  ('d4000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), 9, 'OTHER-score-comment'), ('d4000000-0000-4000-8000-000000000002', pg_temp.uid('md_student'), 2, 'HIDDEN-comment');
insert into school_terms (id, school_id, name, starts_on, ends_on) values ('d7000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001', 'MD Term', current_date - 60, current_date + 30);
insert into report_cards (school_id, term_id, user_id, principal_comment, published) values ('d0000000-0000-4000-8000-000000000001', 'd7000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'HIDDEN-report', false);
insert into tutor_profiles (user_id, headline, status, listed, review_note) values (pg_temp.uid('md_tutor'), 'MD tutor', 'approved', true, 'TUTOR-review-note');
insert into tutor_requests (id, tutor_id, requester_id, learner_name, subject, mode, message, status, agreed_at) values
  ('d6000000-0000-4000-8000-000000000001', pg_temp.uid('md_tutor'), pg_temp.uid('md_student'), 'Selam', 'Physics help', 'online', 'MINE-request', 'accepted', now()),
  ('d6000000-0000-4000-8000-000000000002', pg_temp.uid('md_tutor'), pg_temp.uid('md_other'), 'OTHER-learner', 'Maths help', 'online', 'OTHER-request', 'accepted', now());
insert into tutor_messages (request_id, sender_id, body) values ('d6000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'MINE-chat'),
  ('d6000000-0000-4000-8000-000000000001', pg_temp.uid('md_tutor'), 'TUTOR-chat'), ('d6000000-0000-4000-8000-000000000002', pg_temp.uid('md_other'), 'OTHER-chat');
insert into payments (course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, tx_ref, provider_ref) values
  ('MD paid course', pg_temp.uid('md_tutor'), pg_temp.uid('md_student'), pg_temp.uid('md_parent'), 25000, 'manual', 'paid', 'SECRET-tx', 'SECRET-ref');
insert into device_tokens (user_id, platform, token) values (pg_temp.uid('md_student'), 'android', 'SECRET-device-token-0123456789012345678901234567890123456789');
insert into family_codes (code, student_id) values ('SECRETFA', pg_temp.uid('md_student'));
insert into notification_prefs (user_id, grp, in_app, push) values (pg_temp.uid('md_student'), 'school', true, false);
insert into notifications (user_id, kind, title, body) values (pg_temp.uid('md_student'), 'assignment.marked', 'Your assignment was marked', 'MINE-notice'),
  (pg_temp.uid('md_student'), 'competition.team', 'OTHER-name joined your team', 'OTHER-team-notice'),
  (pg_temp.uid('md_parent'), 'family.mark', 'CHILD-notice', 'CHILD-notice body');
insert into deletion_requests (user_id, note) values (pg_temp.uid('md_student'), 'MINE-reason');
insert into competitions (id, title, created_by) values ('d8000000-0000-4000-8000-000000000001', 'MD Competition', pg_temp.uid('md_teacher'));
insert into competition_teams (id, competition_id, name, code, captain_id) values ('d8100000-0000-4000-8000-000000000001', 'd8000000-0000-4000-8000-000000000001', 'MD Team', 'SECRETTM', pg_temp.uid('md_other'));
insert into competition_entries (competition_id, user_id, team_id, note) values ('d8000000-0000-4000-8000-000000000001', pg_temp.uid('md_student'), 'd8100000-0000-4000-8000-000000000001', 'MINE-entry'),
  ('d8000000-0000-4000-8000-000000000001', pg_temp.uid('md_other'), 'd8100000-0000-4000-8000-000000000001', 'OTHER-entry');
insert into audit_log (actor_id, actor_name, action, target_type, details) values (pg_temp.uid('md_teacher'), 'Tola Teacher', 'accounts.create', 'profiles', '{"name":"OTHER-audit"}');
-- Telegram links arrive with a later migration: a stand-in table where this database does not have it yet (rolled back below)
create table if not exists public.telegram_links (user_id uuid primary key references public.profiles on delete cascade, chat_id bigint not null unique, linked_at timestamptz not null default now());
insert into telegram_links (user_id, chat_id) values (pg_temp.uid('md_student'), 987654321012), (pg_temp.uid('md_other'), 555000111222);
set session_replication_role = origin;

set role anon;
select pg_temp.login(null);
select pg_temp.refused($q$select my_data()$q$, 'a visitor asks for data');
set role authenticated;
select null from set_config('request.jwt.claims', '{"sub":"d0000000-0000-4000-8000-0000000000ff","role":"authenticated"}', false);
select pg_temp.refused($q$select my_data()$q$, 'a sign-in without a profile asks for data');

-- ---------- The student: everything of theirs, nothing of anyone else ----------
select pg_temp.login('md_student');
select null from set_config('md.doc', my_data()::text, false);
select pg_temp.has(current_setting('md.doc'), array['md_student', 'Selam Mine', 'MD School', '10Z', 'MD Class', 'MINE-att-note', 'MINE-comment', 'MINE-answer', 'MINE-feedback',
  'MINE-score-comment', 'MINE-request', 'MINE-chat', 'MINE-notice', 'MINE-reason', 'MINE-entry', 'MD Team', 'MD Competition', 'MD paid course', 'Worku Parent', '"push": false', 'android', '987654321012'], 'the student''s own data');
select pg_temp.lacks(current_setting('md.doc'), array['OTHER', 'md_other', 'Odaa', 'HIDDEN', 'SECRET', 'TUTOR-chat', 'TEACHER-post', 'TUTOR-review-note', 'md_teacher', 'Tola', '555000111222'], 'the student''s file');
select pg_temp.yes((current_setting('md.doc')::jsonb -> 'hand_ins_and_marks' -> 'assignments' -> 0 ->> 'mark')::numeric = 7, 'their mark is there');
select pg_temp.yes(current_setting('md.doc')::jsonb ? 'attendance' and current_setting('md.doc')::jsonb ? 'payments' and current_setting('md.doc')::jsonb ? 'account_deletion_requests', 'plain section names');

-- ---------- A parent: their own data and the link, not the child's records ----------
select pg_temp.login('md_parent');
select null from set_config('md.doc', my_data()::text, false);
select pg_temp.has(current_setting('md.doc'), array['md_parent', 'Selam Mine', 'MD paid course', 'family.mark'], 'the parent''s own data and link');
select pg_temp.lacks(current_setting('md.doc'), array['MINE', 'MD Homework', 'MD Quiz', 'MD Class', '10Z', 'CHILD-notice', 'OTHER', 'SECRET'], 'the parent''s file');

-- ---------- A teacher and a tutor: their own, never their students' words or names ----------
select pg_temp.login('md_teacher');
select null from set_config('md.doc', my_data()::text, false);
select pg_temp.has(current_setting('md.doc'), array['MD Course', 'MD Class', 'TEACHER-post', 'accounts.create', 'MD Competition'], 'what the teacher made');
select pg_temp.lacks(current_setting('md.doc'), array['MINE', 'OTHER', 'Selam Mine', 'md_student', 'Odaa', 'SECRET'], 'the teacher''s file');
select pg_temp.login('md_tutor');
select null from set_config('md.doc', my_data()::text, false);
select pg_temp.has(current_setting('md.doc'), array['TUTOR-chat', 'Physics help', 'TUTOR-review-note', 'MD paid course'], 'the tutor''s own data');
select pg_temp.lacks(current_setting('md.doc'), array['MINE-request', 'MINE-chat', 'OTHER-request', 'OTHER-chat', 'OTHER-learner', 'Selam Mine', 'md_student', 'SECRET'], 'the tutor''s file');

-- ---------- Another student: none of it ----------
select pg_temp.login('md_other');
select null from set_config('md.doc', my_data()::text, false);
select pg_temp.has(current_setting('md.doc'), array['OTHER-answer', 'OTHER-request'], 'their own');
select pg_temp.lacks(current_setting('md.doc'), array['MINE', 'Selam', 'md_student', 'SECRET', 'HIDDEN'], 'the other student''s file');

reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
rollback;
select 'my data tests passed';
