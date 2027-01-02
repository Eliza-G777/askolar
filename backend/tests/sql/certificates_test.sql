-- Supademy 1.1: certificates. New codes start with SUP-, old codes still check, the fair rule (ten labs with saved work),
-- a course and a project certificate, the public check shows a child's first name only, nobody loses a certificate.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.says(q text, words text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if sqlerrm not like '%' || words || '%' then raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end if;
    return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.id(p text) returns uuid language sql security definer as $$ select id from public.profiles where username = p $$;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', f), '{"brana":true}'
  from (values ('ce_kid', 'Zawadi Mwangi'), ('ce_adult', 'Ahmed Hassan'), ('ce_teach', 'Tigist Bekele'), ('ce_other', 'Olu Adeyemi')) v(n, f);
update profiles set role = 'student', age_band = 'under13' where username = 'ce_kid';
update profiles set role = 'student', age_band = 'adult' where username in ('ce_adult', 'ce_other');
update profiles set role = 'teacher' where username = 'ce_teach';

-- a subject with twelve labs
insert into subjects (id, name, color, description, position, published) values ('cert-test', 'Cert test', '#336699', 'x', 999, true) on conflict (id) do update set published = true;
insert into labs (id, subject_id, kind, title, level, blurb, position, published)
select 'ce-lab-' || g, 'cert-test', 'builtin', 'Lab ' || g, 'Grade 9', 'x', g, true from generate_series(1, 12) g on conflict (id) do nothing;
-- the kid worked on 10 of them for a minute or more, the adult on 6
insert into lab_progress (user_id, lab_id, seconds, completed) select pg_temp.id('ce_kid'), 'ce-lab-' || g, 120, false from generate_series(1, 10) g;
insert into lab_progress (user_id, lab_id, seconds, completed) select pg_temp.id('ce_adult'), 'ce-lab-' || g, 120, false from generate_series(1, 6) g;
insert into lab_progress (user_id, lab_id, seconds, completed) values (pg_temp.id('ce_adult'), 'ce-lab-7', 10, false);   -- a few seconds is not saved work

select pg_temp.login('ce_kid');
do $$ declare st jsonb; x jsonb; r record; n int; begin
  st := certificate_status();
  select e into x from jsonb_array_elements(st) e where e->>'subject_id' = 'cert-test';
  assert (x->>'labs_need')::int = 10 and (x->>'labs_saved')::int = 10 and (x->>'level')::int = 1, 'ten labs with saved work earn Explorer: ' || x::text;
  perform claim_certificates();
  select * into r from certificates where user_id = auth.uid() and subject_id = 'cert-test' and level = 1;
  assert r.code like 'SUP-CERT-1-%' or r.code like 'SUP-CERT-%', 'the new code starts with SUP-: ' || r.code;
  assert r.kind = 'level', 'kind level';
end $$;
select pg_temp.login('ce_adult');
do $$ declare x jsonb; begin
  select e into x from jsonb_array_elements(certificate_status()) e where e->>'subject_id' = 'cert-test';
  assert (x->>'labs_saved')::int = 6 and (x->>'level')::int = 0, 'six labs are not enough, and seconds do not count: ' || x::text;
  perform claim_certificates();
  assert not exists (select 1 from certificates where user_id = auth.uid() and subject_id = 'cert-test'), 'no certificate yet';
end $$;

-- an old code still checks, and a new code the same
select pg_temp.login(null);
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into certificates (user_id, subject_id, level, code) values (pg_temp.id('ce_adult'), 'cert-test', 1, 'BRS-CERT-1-OLD123');
do $$ declare v jsonb; begin
  v := verify_certificate('sup-cert-1-old123');
  assert (v->>'valid')::boolean and v->>'full_name' = 'Ahmed Hassan' and v->>'kind' = 'level', 'the code was made new by the trigger and an adult shows the full name: ' || v::text;
  assert v->>'lab_id' = 'ce-lab-1', 'the check names a lab to try';
  insert into certificates (user_id, subject_id, level, code, issued_at) values (pg_temp.id('ce_other'), 'cert-test', 1, 'BRS-CERT-1-OLD999', '2026-01-01');
  update certificates set code = 'BRS-CERT-1-LEGACY' where code = 'SUP-CERT-1-OLD999';   -- an older row that was made before this update
  assert (verify_certificate('brs-cert-1-legacy')->>'valid')::boolean, 'an old BRS- code still checks';
  v := verify_certificate((select code from certificates where user_id = pg_temp.id('ce_kid') and subject_id = 'cert-test' limit 1));
  assert v->>'full_name' = 'Zawadi', 'a child shows the first name only: ' || (v->>'full_name');
  assert not (verify_certificate('nonsense')->>'valid')::boolean, 'an unknown code is not valid';
end $$;

-- a course: every lesson first, then a certificate signed by the maker
insert into courses (id, title, published, created_by) values ('9a1e0000-0000-4000-8000-0000000000c1', 'Cert course', true, pg_temp.id('ce_teach'));
insert into lessons (id, course_id, position, title) values ('9a1e0000-0000-4000-8000-0000000000d1', '9a1e0000-0000-4000-8000-0000000000c1', 1, 'One'), ('9a1e0000-0000-4000-8000-0000000000d2', '9a1e0000-0000-4000-8000-0000000000c1', 2, 'Two');
insert into lesson_progress (user_id, lesson_id, course_id) values (pg_temp.id('ce_kid'), '9a1e0000-0000-4000-8000-0000000000d1', '9a1e0000-0000-4000-8000-0000000000c1');
select pg_temp.login('ce_kid');
select pg_temp.says($$select claim_course_certificate('9a1e0000-0000-4000-8000-0000000000c1')$$, '1 of 2', 'half a course');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into lesson_progress (user_id, lesson_id, course_id) values (pg_temp.id('ce_kid'), '9a1e0000-0000-4000-8000-0000000000d2', '9a1e0000-0000-4000-8000-0000000000c1');
select pg_temp.login('ce_kid');
do $$ declare r certificates; r2 certificates; begin
  r := claim_course_certificate('9a1e0000-0000-4000-8000-0000000000c1'); r2 := claim_course_certificate('9a1e0000-0000-4000-8000-0000000000c1');
  assert r.kind = 'course' and r.signer = 'Tigist Bekele' and r.code like 'SUP-%' and r.id = r2.id, 'a finished course gives one certificate, signed by its maker';
  assert verify_certificate(r.code)->>'signer' = 'Tigist Bekele' and verify_certificate(r.code)->>'title' = 'Cert course', 'the check says the course and the signer';
end $$;
select pg_temp.login('ce_other');
select pg_temp.says($$select claim_course_certificate('9a1e0000-0000-4000-8000-0000000000c1')$$, 'Finish every lesson', 'somebody who did none');

-- a project: only their own, only when published
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into projects (id, user_id, kind, title, is_public) values ('9a1e0000-0000-4000-8000-0000000000e1', pg_temp.id('ce_kid'), 'circuit', 'My circuit', false);
select pg_temp.login('ce_kid');
select pg_temp.says($$select claim_project_certificate('9a1e0000-0000-4000-8000-0000000000e1')$$, 'Publish', 'a draft project');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update projects set is_public = true where id = '9a1e0000-0000-4000-8000-0000000000e1';
select pg_temp.login('ce_other');
select pg_temp.says($$select claim_project_certificate('9a1e0000-0000-4000-8000-0000000000e1')$$, 'not your project', 'somebody else''s project');
select pg_temp.login('ce_kid');
do $$ declare r certificates; begin r := claim_project_certificate('9a1e0000-0000-4000-8000-0000000000e1'); assert r.kind = 'project' and r.title = 'My circuit', 'a published project'; end $$;
select pg_temp.login(null);
select pg_temp.says($$select claim_course_certificate('9a1e0000-0000-4000-8000-0000000000c1')$$, 'log in', 'a visitor');

reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
set session_replication_role = replica;
delete from auth.users where email like 'ce\_%@test.local';
delete from courses where id = '9a1e0000-0000-4000-8000-0000000000c1'; delete from labs where subject_id = 'cert-test'; delete from subjects where id = 'cert-test';
set session_replication_role = origin;
select 'Certificate tests passed';
