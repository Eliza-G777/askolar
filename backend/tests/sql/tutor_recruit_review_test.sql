-- Supademy: the subject check exam, and saving the safety answer and (voice only) the AI's review.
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
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['trr_applicant', 'trr_other_tutor', 'trr_admin']) n;
update profiles set role = 'tutor' where username in ('trr_applicant', 'trr_other_tutor');
update profiles set role = 'admin' where username = 'trr_admin';
insert into tutor_profiles (user_id, status) values (pg_temp.uid('trr_applicant'), 'draft'), (pg_temp.uid('trr_other_tutor'), 'draft');

-- ---------- setting up the exam ----------
select pg_temp.login('trr_admin'); set role authenticated;
insert into exams (title, subject_id, pass_mark, published, created_by) values ('TRR physics check', 'physics', 60, true, pg_temp.uid('trr_admin')) returning id as eid \gset
insert into exam_questions (exam_id, kind, question, options, answer, points) values (:'eid', 'choice', 'Unit of force?', '["Joule","Newton","Watt","Volt"]', 1, 1) returning id as q1id \gset
insert into exam_questions (exam_id, kind, question, options, answer, points) values (:'eid', 'choice', 'Unit of energy?', '["Joule","Newton","Watt","Volt"]', 0, 1) returning id as q2id \gset
select pg_temp.login('trr_applicant'); set role authenticated;
do $$ begin perform pg_temp.refused($q$ select recruit_set_subject_check_exam((select id from exams where title = 'TRR physics check'), true) $q$, 'a non-admin setting the subject check exam'); end $$;
select pg_temp.login('trr_admin'); set role authenticated;
select recruit_set_subject_check_exam(:'eid'::uuid, true);
select pg_temp.yes((select tutor_check from exams where id = :'eid'::uuid), 'the exam is marked as a subject check');

insert into exams (title, subject_id, pass_mark, published, created_by) values ('TRR with a short answer', 'physics', 60, true, pg_temp.uid('trr_admin')) returning id as sid \gset
insert into exam_questions (exam_id, kind, question, spec, points) values (:'sid', 'short', 'Explain inertia', '{"model":"an object keeps its motion unless a force acts"}', 1);
do $$ begin perform pg_temp.refused($q$ select recruit_set_subject_check_exam((select id from exams where title = 'TRR with a short answer'), true) $q$, 'a subject check with a short-answer question'); end $$;

select pg_temp.login('trr_applicant'); set role authenticated;
select pg_temp.yes(jsonb_array_length(recruit_subject_check_exams()) = 1, 'one subject check exam is listed');

-- ---------- the applicant takes it, passing ----------
select submit_exam(:'eid'::uuid, jsonb_build_object(:'q1id', 1, :'q2id', 0), now()) as res \gset
select recruit_record_subject_check((select id from attempts where exam_id = :'eid' and user_id = pg_temp.uid('trr_applicant'))) as passed \gset
select null from set_config('askolar.tutor_ok', '', false); -- this call's own allowance must not leak to the rest of this test's one transaction
select pg_temp.yes((:'passed')::boolean, 'a full-marks attempt passes');
select pg_temp.yes((select subject_check->>'passed' = 'true' and subject_check->>'exam_id' = :'eid' from tutor_profiles where user_id = pg_temp.uid('trr_applicant')), 'the subject check is kept, with no answers in it');
select pg_temp.yes(not (select subject_check ? 'answers' from tutor_profiles where user_id = pg_temp.uid('trr_applicant')), 'no answers are kept, only pass or fail');

-- ---------- another tutor cannot record it from somebody else's attempt, or their own exam for somebody else ----------
select pg_temp.login('trr_other_tutor'); set role authenticated;
do $$ begin perform pg_temp.refused($q$ select recruit_record_subject_check((select id from attempts where user_id = (select id from public.profiles where username = 'trr_applicant'))) $q$, 'reading a stranger''s attempt'); end $$;
update tutor_profiles set subject_check = '{"passed":true,"forged":true}'::jsonb where user_id = auth.uid();
select pg_temp.yes(not (select subject_check ? 'forged' from tutor_profiles where user_id = pg_temp.uid('trr_other_tutor')), 'a direct write to the subject check column is put back');

-- ---------- the safety answer and the AI's review ----------
select recruit_save_review('I would tell a parent and the Supademy team at once.', '{"transcript":"...","points":[{"item":"Said they would tell the Supademy team","quote":"I would tell ... the Supademy team at once."}]}'::jsonb);
select null from set_config('askolar.tutor_ok', '', false);
select pg_temp.yes((select safety_answer <> '' and sample_transcript ? 'points' from tutor_profiles where user_id = pg_temp.uid('trr_other_tutor')), 'the safety answer and the AI''s review are kept');
update tutor_profiles set sample_transcript = '{"points":[{"item":"fake"}]}'::jsonb where user_id = auth.uid();
select pg_temp.yes(not (select sample_transcript->'points'->0->>'item' = 'fake' from tutor_profiles where user_id = pg_temp.uid('trr_other_tutor')), 'a direct write to the AI review column is put back');

-- ---------- once a decision is made, nothing more can be saved ----------
select pg_temp.login('trr_admin'); set role authenticated;
select recruit_decide(pg_temp.uid('trr_other_tutor'), 'approved', '');
select pg_temp.login('trr_other_tutor'); set role authenticated;
do $$ begin perform pg_temp.refused($q$ select recruit_save_review('a new answer') $q$, 'saving a review after the decision'); end $$;

rollback;
select 'tutor_recruit_review: all checks passed' as result;
