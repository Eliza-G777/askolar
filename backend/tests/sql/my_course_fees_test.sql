-- The list of course fees still to pay: a student sees their own, a linked parent their child's, nobody else anything.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'mf_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['mf_tutor', 'mf_child', 'mf_parent', 'mf_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor', independent = true where username = 'mf_tutor';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('mf_child', 'mf_other');
update profiles set role = 'parent', independent = true where username = 'mf_parent';
set session_replication_role = origin;
insert into guardianships (guardian_id, student_id, status) values (pg_temp.uid('mf_parent'), pg_temp.uid('mf_child'), 'active');
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  values (pg_temp.uid('mf_tutor'), 'Physics', 'x', array['physics'], 'approved', true, true, now(), true);

set role authenticated;
select pg_temp.login('mf_tutor');
select null from save_course_v2('{"id":"7ef00000-0000-4000-8000-000000000001","title":"Fee Physics","subject_id":"physics","published":true}', '[]',
  '[{"id":"7ef10000-0000-4000-8000-000000000001","title":"Motion","kind":"lecture","body":"NOTES"}]', '[]', null);
select null from save_course_v2('{"id":"7ef00000-0000-4000-8000-000000000002","title":"Free Physics","subject_id":"physics","published":true}', '[]',
  '[{"id":"7ef10000-0000-4000-8000-000000000002","title":"Motion","kind":"lecture","body":"NOTES"}]', '[]', null);
-- the fee is set before anyone has a place (a fee set later is waived for those already in)
select null from set_course_price('7ef00000-0000-4000-8000-000000000001', 30000, 'Telebirr 09xx');
select pg_temp.login('mf_child');
select null from ask_tutor_course('7ef00000-0000-4000-8000-000000000001', true);
select null from ask_tutor_course('7ef00000-0000-4000-8000-000000000002', true);
select pg_temp.login('mf_tutor');
select null from set_course_place('7ef00000-0000-4000-8000-000000000001', pg_temp.uid('mf_child'), 'active');
select null from set_course_place('7ef00000-0000-4000-8000-000000000002', pg_temp.uid('mf_child'), 'active');

-- the student sees the one course with a fee, and not the free one
select pg_temp.login('mf_child');
select pg_temp.yes(jsonb_array_length(my_course_fees()) = 1, 'the student sees one fee');
select pg_temp.yes((my_course_fees()->0->>'title') = 'Fee Physics' and (my_course_fees()->0->>'mine')::boolean and (my_course_fees()->0->>'amount_minor')::int = 30000
  and (my_course_fees()->0->>'how_to_pay') = 'Telebirr 09xx' and (my_course_fees()->0->'payment') = 'null'::jsonb, 'the fee row has what paying needs');
-- a linked parent sees the child's, an unrelated student sees nothing, a visitor may not ask at all
select pg_temp.login('mf_parent');
select pg_temp.yes(jsonb_array_length(my_course_fees()) = 1 and not (my_course_fees()->0->>'mine')::boolean
  and (my_course_fees()->0->>'student_id') = pg_temp.uid('mf_child')::text and (my_course_fees()->0->>'student') <> '', 'a parent sees the child''s fee');
select pg_temp.login('mf_other');
select pg_temp.yes(my_course_fees() = '[]'::jsonb, 'somebody else sees nothing');
select pg_temp.login('mf_tutor');
select pg_temp.yes(my_course_fees() = '[]'::jsonb, 'the tutor owes nothing');
reset role; select pg_temp.login(null); set role anon;
select pg_temp.refused($$ select my_course_fees() $$, 'a visitor asks for fees');
reset role;

-- paying: waiting, then claimed, then gone once the tutor says it arrived
set role authenticated;
select pg_temp.login('mf_parent');
select null from start_course_payment('7ef00000-0000-4000-8000-000000000001', pg_temp.uid('mf_child'), 'manual');
select pg_temp.yes((my_course_fees()->0->'payment'->>'status') = 'pending' and (my_course_fees()->0->'payment'->>'claimed_at') is null, 'a started payment shows as waiting');
select null from claim_manual_payment((my_course_fees()->0->'payment'->>'id')::uuid);
select pg_temp.yes((my_course_fees()->0->'payment'->>'claimed_at') is not null, 'the claim shows');
select pg_temp.login('mf_tutor');
select null from answer_manual_payment((select id from payments where user_id = pg_temp.uid('mf_child') and status = 'pending'), true);
select pg_temp.login('mf_child');
select pg_temp.yes(my_course_fees() = '[]'::jsonb, 'a paid fee leaves the list');
select pg_temp.login('mf_parent');
select pg_temp.yes(my_course_fees() = '[]'::jsonb, 'and leaves the parent''s list');
reset role;
rollback;
select 'my course fees tests passed';
