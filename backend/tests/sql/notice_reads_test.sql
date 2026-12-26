-- Askolar 3.4: notice read counts. A person marks only what reaches them, sees only their own marks, and staff get numbers.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
insert into schools (id, slug, name) values ('5c410000-0000-4000-8000-000000000001', 'nr-a', 'Read School A'), ('5c410000-0000-4000-8000-000000000002', 'nr-b', 'Read School B');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['nr_kid1', 'nr_kid2', 'nr_kid3', 'nr_kidb', 'nr_mum', 'nr_dad', 'nr_pending', 'nr_young', 'nr_teach', 'nr_teachb']) n;
update profiles set role = 'student', school_id = '5c410000-0000-4000-8000-000000000001' where username in ('nr_kid1', 'nr_kid2', 'nr_kid3');
update profiles set role = 'student', school_id = '5c410000-0000-4000-8000-000000000002' where username = 'nr_kidb';
update profiles set role = 'parent' where username in ('nr_mum', 'nr_dad', 'nr_pending', 'nr_young');
update profiles set role = 'teacher', school_id = '5c410000-0000-4000-8000-000000000001' where username = 'nr_teach';
update profiles set role = 'teacher', school_id = '5c410000-0000-4000-8000-000000000002' where username = 'nr_teachb';
update profiles set age_band = '13to17' where username = 'nr_young';
insert into guardianships (guardian_id, student_id, relation, status)
select g.id, k.id, 'parent', case g.username when 'nr_pending' then 'pending' else 'active' end
from (values ('nr_mum', 'nr_kid1'), ('nr_mum', 'nr_kid2'), ('nr_dad', 'nr_kid1'), ('nr_pending', 'nr_kid3'), ('nr_young', 'nr_kid3')) v(g, k)
join profiles g on g.username = v.g join profiles k on k.username = v.k;
insert into news (id, title, school_id) values
  ('0e000000-0000-4000-8000-000000000001', 'Exam week', '5c410000-0000-4000-8000-000000000001'),
  ('0e000000-0000-4000-8000-000000000002', 'Other school', '5c410000-0000-4000-8000-000000000002');

set role authenticated;
select pg_temp.login('nr_kid1');
do $$ begin
  assert mark_notices_read(array['0e000000-0000-4000-8000-000000000001', '0e000000-0000-4000-8000-000000000002']::uuid[]) = 1, 'a student marks their own school''s notice only';
  assert mark_notices_read(array['0e000000-0000-4000-8000-000000000001']::uuid[]) = 0, 'once';
  assert (select count(*) from notice_reads) = 1, 'their own mark is visible to them';
  assert my_data()->'notifications'->'school_notices_opened'->0->>'notice' = 'Exam week', 'and in their data download';
  assert notice_read_counts('5c410000-0000-4000-8000-000000000001') = '[]'::jsonb, 'a student gets no counts';
  begin
    insert into notice_reads (news_id, user_id) select '0e000000-0000-4000-8000-000000000002', auth.uid();
    assert false, 'no direct writes';
  exception when insufficient_privilege then null; end;
end $$;
select pg_temp.login('nr_mum');
do $$ begin
  assert mark_notices_read(array['0e000000-0000-4000-8000-000000000001', '0e000000-0000-4000-8000-000000000002']::uuid[]) = 1, 'a parent marks a child''s school notice only';
  assert (select count(*) from notice_reads) = 1, 'and sees nobody else''s mark';
end $$;
select pg_temp.login('nr_pending');
do $$ begin assert mark_notices_read(array['0e000000-0000-4000-8000-000000000001']::uuid[]) = 0, 'an unconfirmed parent is not counted'; end $$;
select pg_temp.login('nr_young');
do $$ begin assert mark_notices_read(array['0e000000-0000-4000-8000-000000000001']::uuid[]) = 0, 'a minor is not counted as a parent'; end $$;
select pg_temp.login('nr_teach');
do $$ declare c jsonb; begin
  c := notice_read_counts('5c410000-0000-4000-8000-000000000001');
  assert jsonb_array_length(c) = 1, 'one notice';
  assert (c->0->>'students')::int = 3 and (c->0->>'students_read')::int = 1, 'students ' || c::text;
  assert (c->0->>'families')::int = 2 and (c->0->>'families_read')::int = 2, 'families: both children of the parent who read ' || c::text;
  assert (select count(*) from notice_reads) = 0, 'staff see numbers, not who';
  assert notice_read_counts('5c410000-0000-4000-8000-000000000002') = '[]'::jsonb, 'not another school''s';
end $$;
select pg_temp.login('nr_teachb');
do $$ begin assert notice_read_counts('5c410000-0000-4000-8000-000000000001') = '[]'::jsonb, 'another school''s teacher gets nothing'; end $$;
reset role;
set role anon;
do $$ begin
  begin perform mark_notices_read(array[]::uuid[]); assert false, 'visitors cannot mark'; exception when insufficient_privilege then null; end;
  begin perform notice_read_counts('5c410000-0000-4000-8000-000000000001'); assert false, 'visitors get no counts'; exception when insufficient_privilege then null; end;
end $$;
reset role;
delete from guardianships where guardian_id in (select id from profiles where username like 'nr\_%');
delete from news where id in ('0e000000-0000-4000-8000-000000000001', '0e000000-0000-4000-8000-000000000002');
delete from auth.users where email like 'nr\_%@test.local';
delete from schools where slug in ('nr-a', 'nr-b');
select 'notice read counts: ok';
