-- =====================================================================
-- Security tests for the BranaSpace foundation (Phase 1).
-- Each check signs in as one person and tries something. A check that should be refused
-- fails the whole run if it is allowed. Run by backend/tests/run_sql_tests.sh.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
-- setup steps below run as the server (service role)
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);

-- helpers (temporary, only for this run)
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.count_is(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute 'with x as (' || q || ') select count(*) from x' into got;
  if got <> n then raise exception 'TEST FAILED: % (expected %, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;

-- a parent account (the role exists from this migration on)
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('66666666-6666-4666-8666-666666666666', 'parent@test.local', '{"username":"parent1","full_name":"Almaz Bekele"}', '{"brana":true}')
on conflict do nothing;
update public.profiles set role = 'parent' where id = '66666666-6666-4666-8666-666666666666';

-- ---------- Existing accounts keep their roles and get matching memberships ----------
select pg_temp.is_true($$ select (select role from profiles where username = 'elizabeth') = 'admin' $$, 'first account is still admin');
select pg_temp.is_true($$ select (select role from profiles where username = 'teacher') = 'teacher' $$, 'teacher is still teacher');
select pg_temp.is_true($$ select (select role from profiles where username = 'abebe') = 'student' $$, 'student is still student');
select pg_temp.is_true($$ select (select role from profiles where username = 'gmailer') = 'pending' $$, 'Google sign-up is still pending');
select pg_temp.count_is($$ select 1 from memberships m join profiles p on p.id = m.user_id where p.username = 'elizabeth' and m.role in ('platform_admin','school_admin') $$, 1, 'the admin is a platform admin, in no school');
select pg_temp.count_is($$ select 1 from memberships m join profiles p on p.id = m.user_id where p.username = 'abebe' and m.role = 'student' and m.school_id = default_school() $$, 1, 'student belongs to school 1');
select pg_temp.count_is($$ select 1 from memberships m join profiles p on p.id = m.user_id where p.username = 'gmailer' $$, 0, 'pending account has no membership');
select pg_temp.count_is($$ select 1 from memberships m join profiles p on p.id = m.user_id where p.username = 'parent1' and m.role = 'parent' and m.school_id is null $$, 1, 'parent role gives a platform parent membership');

-- ---------- Existing content belongs to school 1 ----------
select pg_temp.count_is($$ select 1 from classes where school_id is distinct from default_school() $$, 0, 'every class is in school 1');
select pg_temp.count_is($$ select 1 from courses where school_id is distinct from default_school() $$, 0, 'every course is in school 1');
select pg_temp.count_is($$ select 1 from news where school_id is distinct from default_school() $$, 0, 'every notice is in school 1');
select pg_temp.count_is($$ select 1 from schools where slug = 'dangila-gss' $$, 1, 'Dangila GSS is school 1');
select pg_temp.count_is($$ select 1 from communities where slug = 'brana-stem-club' and school_id = default_school() $$, 1, 'Brana STEM Club is community 1');
select pg_temp.count_is($$ select 1 from community_members where community_id = default_community() and role = 'leader' $$, 1, 'the admin leads the club');

-- ---------- Visitors (not logged in) ----------
set role anon; select pg_temp.login(null);
select pg_temp.count_is($$ select 1 from schools $$, 1, 'visitors see the active school');
select pg_temp.count_is($$ select 1 from communities $$, 1, 'visitors see the public club');
select pg_temp.count_is($$ select 1 from memberships $$, 0, 'visitors see no memberships');
select pg_temp.count_is($$ select 1 from audit_log $$, 0, 'visitors see no audit log');
select pg_temp.count_is($$ select 1 from reports $$, 0, 'visitors see no reports');
select pg_temp.count_is($$ select 1 from notifications $$, 0, 'visitors see no notifications');
select pg_temp.count_is($$ select 1 from app_settings where key = 'products' $$, 1, 'visitors can read the product switches');
select pg_temp.count_is($$ select 1 from app_settings where key = 'teacher_code' $$, 0, 'visitors cannot read the teacher code');
select pg_temp.refused($$ insert into reports (target_type, target_id, reason) values ('other', 'x', 'spam') $$, 'visitor sends a report');
select pg_temp.refused($$ insert into schools (slug, name) values ('fake-school', 'Fake school') $$, 'visitor creates a school');
-- a child's full name is not shown to visitors on public pages
select pg_temp.is_true($$ select (blog_list(null)->0->>'author_name') = 'Abebe K.' $$, 'visitor sees a student''s first name and initial on the blog');
select pg_temp.is_true($$ select (public_cv('abebe')->>'full_name') = 'Abebe K.' $$, 'visitor sees a student''s first name and initial on the shared profile');
select pg_temp.is_true($$ select display_name('22222222-2222-4222-8222-222222222222') = 'Tigist Alemu' $$, 'visitor sees a teacher''s full name');
reset role;

-- ---------- A student ----------
set role authenticated; select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from memberships $$, 1, 'student sees only their own membership');
select pg_temp.refused($$ insert into memberships (user_id, school_id, role) values ('33333333-3333-4333-8333-333333333333', default_school(), 'school_admin') $$, 'student makes themself school admin');
select pg_temp.refused($$ insert into memberships (user_id, role) values ('33333333-3333-4333-8333-333333333333', 'platform_admin') $$, 'student makes themself platform admin');
select pg_temp.count_is($$ update memberships set role = 'teacher' where user_id = auth.uid() returning 1 $$, 0, 'student cannot change their membership');
select pg_temp.count_is($$ update profiles set role = 'admin' where id = auth.uid() returning 1 $$, 0, 'student changes their own role');
select pg_temp.count_is($$ update schools set name = 'Hacked' returning 1 $$, 0, 'student cannot rename the school');
select pg_temp.count_is($$ update communities set name = 'Hacked' returning 1 $$, 0, 'student cannot rename the club');
select pg_temp.refused($$ insert into community_members (community_id, user_id, role) values (default_community(), auth.uid(), 'leader') $$, 'student makes themself club leader');
select pg_temp.refused($$ insert into guardianships (guardian_id, student_id, status) values ('66666666-6666-4666-8666-666666666666', auth.uid(), 'active') $$, 'student creates a guardian link');
select pg_temp.count_is($$ select 1 from audit_log $$, 0, 'student cannot read the audit log');
select pg_temp.refused($$ insert into audit_log (action) values ('fake.entry') $$, 'student writes to the audit log');
select pg_temp.refused($$ select audit('fake.entry') $$, 'student calls the audit function');
select pg_temp.refused($$ select notify('44444444-4444-4444-8444-444444444444', 'fake.kind', 'Fake message') $$, 'student sends a notification to someone');
select pg_temp.refused($$ insert into notifications (user_id, kind, title) values (auth.uid(), 'fake.kind', 'x') $$, 'student creates a notification directly');
select pg_temp.refused($$ select sync_role_memberships(auth.uid()) $$, 'student calls the membership sync');
select pg_temp.refused($$ select set_age_band('44444444-4444-4444-8444-444444444444', 'adult') $$, 'student sets another student''s age band');
select pg_temp.refused($$ select set_age_band(auth.uid(), 'adult') $$, 'student marks themself as an adult');
-- reports: a student can report, only as themself, and cannot close it
insert into reports (target_type, target_id, target_label, reason, details) values ('blog_post', 'a1111111-1111-4111-8111-111111111111', 'My circuit', 'spam', 'test');
select pg_temp.refused($$ insert into reports (reporter_id, target_type, target_id, reason) values ('44444444-4444-4444-8444-444444444444', 'other', 'x', 'spam') $$, 'student reports in someone else''s name');
select pg_temp.refused($$ insert into reports (target_type, target_id, reason, status) values ('other', 'x', 'spam', 'resolved') $$, 'student files a report already closed');
select pg_temp.refused($$ update reports set status = 'dismissed' $$, 'student closes a report directly');
select pg_temp.refused($$ select resolve_report((select id from reports limit 1), 'dismissed', 'no') $$, 'student closes a report through the function');
select pg_temp.count_is($$ select 1 from reports $$, 1, 'student sees their own report');
reset role;

-- another student cannot see that report
set role authenticated; select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.count_is($$ select 1 from reports $$, 0, 'a student cannot see another student''s reports');
select pg_temp.is_true($$ select display_name('33333333-3333-4333-8333-333333333333') = 'Abebe K.' $$, 'a schoolmate sees the name as it was chosen, never more');
reset role;

-- a pending (Google) account outside the school sees only the initial
set role authenticated; select pg_temp.login('55555555-5555-4555-8555-555555555555');
select pg_temp.is_true($$ select display_name('33333333-3333-4333-8333-333333333333') = 'Abebe K.' $$, 'someone outside the school sees only the initial');
reset role;

-- a parent with no link to the child sees only the initial and no school data
set role authenticated; select pg_temp.login('66666666-6666-4666-8666-666666666666');
select pg_temp.is_true($$ select display_name('33333333-3333-4333-8333-333333333333') = 'Abebe K.' $$, 'an unlinked parent sees only the initial');
select pg_temp.count_is($$ select 1 from classes $$, 0, 'a parent sees no classes');
select pg_temp.count_is($$ select 1 from reports $$, 0, 'a parent sees no reports');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
-- once linked (by an admin for now), the parent sees the child's full name
insert into guardianships (guardian_id, student_id, status) values ('66666666-6666-4666-8666-666666666666', '33333333-3333-4333-8333-333333333333', 'active') on conflict do nothing;
set role authenticated; select pg_temp.login('66666666-6666-4666-8666-666666666666');
select pg_temp.is_true($$ select display_name('33333333-3333-4333-8333-333333333333') = 'Abebe Kebede' $$, 'a linked guardian sees the full name');
select pg_temp.count_is($$ select 1 from guardianships $$, 1, 'a guardian sees their own link');
reset role;

-- ---------- A teacher ----------
set role authenticated; select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.count_is($$ select 1 from reports $$, 1, 'a teacher sees the school''s reports');
select resolve_report((select id from reports limit 1), 'resolved', 'Talked to the author');
select pg_temp.count_is($$ select 1 from audit_log $$, 0, 'a teacher cannot read the audit log');
select set_age_band('33333333-3333-4333-8333-333333333333', '13to17');
select pg_temp.refused($$ select set_age_band('11111111-1111-4111-8111-111111111111', 'under13') $$, 'a teacher changes the admin''s age band');
select pg_temp.count_is($$ update schools set name = 'Hacked' returning 1 $$, 0, 'a teacher cannot rename the school');
select pg_temp.count_is($$ select 1 from memberships where user_id <> auth.uid() $$, 0, 'a teacher cannot list other people''s memberships');
-- marking an assignment tells the student
update submissions set grade = 9, feedback = 'Good' where id = 'f1111111-1111-4111-8111-111111111111';
-- a class post tells the class's students
insert into class_posts (class_id, kind, title, body) values ('c1111111-1111-4111-8111-111111111111', 'announcement', 'Lab on Saturday', 'Bring your notebook');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.count_is($$ select 1 from notifications where user_id = '33333333-3333-4333-8333-333333333333' and kind = 'assignment.marked' $$, 1, 'marking an assignment notifies the student');
select pg_temp.count_is($$ select 1 from notifications where kind = 'class.post' $$, 2, 'a class post notifies both students');
select pg_temp.count_is($$ select 1 from notifications where user_id = '33333333-3333-4333-8333-333333333333' and kind = 'report.closed' $$, 1, 'closing a report thanks the reporter');

-- ---------- A student reads and clears only their own notifications ----------
set role authenticated; select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from notifications $$, 3, 'student sees their 3 notifications');
select pg_temp.is_true($$ select mark_notifications_read(null) = 3 $$, 'student marks their notifications read');
select pg_temp.refused($$ update notifications set title = 'changed' $$, 'student rewrites a notification');
reset role;
select pg_temp.count_is($$ select 1 from notifications where user_id = '44444444-4444-4444-8444-444444444444' and read_at is not null $$, 0, 'one student''s "mark read" does not touch another''s');

-- ---------- The admin ----------
set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$ select count(*) >= 2 from audit_log $$, 'the admin reads the audit log (report closed, age band set)');
select pg_temp.count_is($$ select 1 from audit_log where action = 'report.resolved' $$, 1, 'closing a report is logged');
select pg_temp.count_is($$ select 1 from audit_log where action = 'user.age_band' $$, 1, 'an age band change is logged');
select pg_temp.refused($$ update audit_log set action = 'changed.entry' $$, 'admin rewrites the audit log');
select pg_temp.refused($$ delete from audit_log $$, 'admin deletes the audit log');
update app_settings set value = '{"studio":"on","tutors":"off","projects":"on","academy":"on","challenges":"on","community":"on"}' where key = 'products';
select pg_temp.refused($$ update app_settings set value = '{"studio":"maybe"}' where key = 'products' $$, 'a product switch with an unknown value');
select pg_temp.refused($$ update app_settings set value = '{"shop":"on"}' where key = 'products' $$, 'a product switch for an unknown product');
select pg_temp.count_is($$ select 1 from audit_log where action = 'settings.update' and target_id = 'products' $$, 1, 'changing product switches is logged');
update profiles set role = 'teacher' where id = '55555555-5555-4555-8555-555555555555';
select pg_temp.count_is($$ select 1 from memberships where user_id = '55555555-5555-4555-8555-555555555555' and role = 'teacher' $$, 1, 'approving a teacher gives a teacher membership');
select pg_temp.count_is($$ select 1 from audit_log where action = 'user.role' and target_id = '55555555-5555-4555-8555-555555555555' $$, 1, 'the approval is logged');
update schools set city = 'Dangila town' where id = default_school();
reset role;
select pg_temp.count_is($$ select 1 from notifications where user_id = '55555555-5555-4555-8555-555555555555' and kind = 'account.approved' $$, 1, 'an approved teacher is told');
select pg_temp.count_is($$ select 1 from audit_log where action = 'schools.update' $$, 1, 'editing the school is logged');

-- a school admin who is not a platform admin cannot change the school's status
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into memberships (user_id, school_id, role, status) values ('22222222-2222-4222-8222-222222222222', default_school(), 'school_admin', 'active') on conflict do nothing;
set role authenticated; select pg_temp.login('22222222-2222-4222-8222-222222222222');
update schools set about = 'Edited by the school admin' where id = default_school();
select pg_temp.refused($$ update schools set status = 'suspended' where id = default_school() $$, 'a school admin changes the school''s status');
reset role;
select pg_temp.is_true($$ select about = 'Edited by the school admin' from schools where id = default_school() $$, 'a school admin edits their school''s page');

select 'All foundation security tests passed' as result;
