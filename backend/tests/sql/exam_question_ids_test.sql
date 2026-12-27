-- A question keeps its id when its exam is edited, so the answers already given still count on the results page.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
begin;
-- any teacher of the seeded school; the function itself checks who may save
create temp table t as select id as teacher from public.profiles where role = 'teacher' limit 1;
select pg_temp.yes((select count(*) = 1 from t), 'there is a teacher to test with');
select null from set_config('request.jwt.claims', json_build_object('sub', (select teacher from t), 'role', 'authenticated')::text, true);

create temp table e as select public.save_exam('{"title":"Keep my ids","published":true}',
  '[{"question":"A?","options":["1","2"],"answer":0,"points":1},{"question":"B?","options":["1","2"],"answer":1,"points":2},{"question":"C?","options":["1","2"],"answer":0,"points":1}]') as id;
create temp table was as select q.id, q.question from public.exam_questions q, e where q.exam_id = e.id;
select pg_temp.yes((select count(*) = 3 from was), 'three questions are saved');
create temp table one as select public.submit_exam(e.id, (select jsonb_object_agg(w.id, 0) from was w), now()) as r from e;

-- B is reworded and moved first, A stays, C is taken out, D is new
select null from public.save_exam((select jsonb_build_object('id', id, 'title', 'Keep my ids', 'published', true) from e),
  (select jsonb_build_array(
     jsonb_build_object('id', (select id from was where question = 'B?'), 'question', 'B, better?', 'options', '["1","2","3"]'::jsonb, 'answer', 2, 'points', 5),
     jsonb_build_object('id', (select id from was where question = 'A?'), 'question', 'A?', 'options', '["1","2"]'::jsonb, 'answer', 0, 'points', 1),
     jsonb_build_object('question', 'D?', 'options', '["1","2"]'::jsonb, 'answer', 1, 'points', 1))));
select pg_temp.yes((select q.question = 'B, better?' and q.position = 0 and q.answer = 2 and q.points = 5 and jsonb_array_length(q.options) = 3 from public.exam_questions q where q.id = (select id from was where question = 'B?')), 'a reworded question keeps its id');
select pg_temp.yes((select q.position = 1 from public.exam_questions q where q.id = (select id from was where question = 'A?')), 'a moved question keeps its id');
select pg_temp.yes((select count(*) = 3 and bool_and(q.id <> (select id from was where question = 'C?')) from public.exam_questions q, e where q.exam_id = e.id), 'a question taken out is gone, a new one is added');
select pg_temp.yes((select count(*) = 2 from public.attempts a, e, jsonb_array_elements(a.detail) d where a.exam_id = e.id and (d->>'id')::uuid in (select q.id from public.exam_questions q where q.exam_id = e.id)), 'the attempt''s answers still belong to the exam''s questions');

-- an older website or app sends no ids: the same words are the same question, twice the same words are two questions
create temp table mid as select q.id, q.question from public.exam_questions q, e where q.exam_id = e.id;
select null from public.save_exam((select jsonb_build_object('id', id, 'title', 'Keep my ids', 'published', true) from e),
  '[{"question":"A?","options":["1","2"],"answer":1,"points":1},{"question":"A?","options":["9","8"],"answer":0,"points":1},{"question":"D?","options":["1","2"],"answer":1,"points":1}]');
select pg_temp.yes((select q.options = '["1", "2"]'::jsonb and q.answer = 1 from public.exam_questions q where q.id = (select id from mid where question = 'A?')), 'without ids a question is found by its words');
select pg_temp.yes((select count(*) = 3 from public.exam_questions q, e where q.exam_id = e.id), 'two questions with the same words stay two');

-- a copy made with the original's ids gets questions of its own, and the original is left alone
create temp table c as select public.save_exam('{"title":"A copy"}', (select jsonb_agg(to_jsonb(q) order by q.position) from public.exam_questions q, e where q.exam_id = e.id)) as id;
select pg_temp.yes((select count(*) = 3 from public.exam_questions q, c where q.exam_id = c.id) and (select count(*) = 3 from public.exam_questions q, e where q.exam_id = e.id), 'a copy does not take the original''s questions');
-- an odd id is a new question, not an error
select null from public.save_exam((select jsonb_build_object('id', id, 'title', 'A copy') from c), '[{"id":"new-1","question":"Z?","options":["1","2"],"answer":0}]');
select pg_temp.yes((select count(*) = 1 and min(question) = 'Z?' from public.exam_questions q, c where q.exam_id = c.id), 'an id that is not one of ours is a new question');

-- a student still cannot save an exam
select null from set_config('request.jwt.claims', json_build_object('sub', (select id from public.profiles where role = 'student' limit 1), 'role', 'authenticated')::text, true);
do $$ begin perform public.save_exam('{"title":"No"}', '[]'); raise exception 'TEST FAILED: a student saved an exam'; exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end $$;
rollback;
select 'exam question ids: all passed';
