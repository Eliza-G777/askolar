-- Questions of every kind: marking, exams with new kinds, an old app, a teacher's marks, questions in a lesson, practice from a tutor, and strangers.
-- The cases between CASES and END CASES are also read by tests/tools/questions_test.mjs, so that the browser and the database mark alike.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if fragment <> '' and position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;

begin;
-- ---------- the same answers, the same marks ----------
create temp table c(v jsonb);
insert into c select jsonb_array_elements($cases$
[
{"q":{"kind":"choice","options":["a","b"],"answer":1,"points":2},"a":1,"why":"right","got":2},
{"q":{"kind":"choice","options":["a","b"],"answer":1,"points":2},"a":0,"why":"wrong","got":0},
{"q":{"kind":"choice","options":["a","b"],"answer":0,"points":2},"a":null,"why":"none","got":0},
{"q":{"kind":"choice","options":["a","b"],"answer":0,"points":1},"a":"0","why":"right","got":1},
{"q":{"kind":"number","points":3,"spec":{"value":"9.8","margin":"0.1","unit":"m/s²","units":["m/s2","N/kg"]}},"a":{"n":"9,81","u":"m/s^2"},"why":"right","got":3},
{"q":{"kind":"number","points":3,"spec":{"value":"9.8","margin":"0.1","unit":"m/s²","units":["N/kg"]}},"a":{"n":"9.7","u":"N / kg"},"why":"right","got":3},
{"q":{"kind":"number","points":3,"spec":{"value":"9.8","margin":"0.1","unit":"m/s²"}},"a":{"n":"9.8","u":"m/s"},"why":"unit","got":0},
{"q":{"kind":"number","points":3,"spec":{"value":"9.8","margin":"0.1","unit":"m/s²"}},"a":{"n":"9.8"},"why":"unit","got":0},
{"q":{"kind":"number","points":3,"spec":{"value":"9.8","margin":"0.1"}},"a":{"n":"9.95"},"why":"wrong","got":0},
{"q":{"kind":"number","points":1,"spec":{"value":"1500"}},"a":{"n":"1 500"},"why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"1500"}},"a":{"n":"1,500"},"why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"0.75"}},"a":{"n":"3/4"},"why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"-3"}},"a":{"n":"−3"},"why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"2500"}},"a":{"n":"2.5×10^3"},"why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"5"}},"a":{"n":"five"},"why":"none","got":0},
{"q":{"kind":"number","points":1,"spec":{"value":"5"}},"a":"5.0","why":"right","got":1},
{"q":{"kind":"number","points":1,"spec":{"value":"5"}},"a":{"n":"1/0"},"why":"none","got":0},
{"q":{"kind":"number","points":1,"spec":{"value":"4.7","unit":"kΩ"}},"a":{"n":"4.7","u":"k ohm"},"why":"right","got":1},
{"q":{"kind":"lab","points":2,"spec":{"value":"2.01","margin":"0.05","unit":"s","lab_id":"pendulum-energy"}},"a":{"n":"2","u":"s"},"why":"right","got":2},
{"q":{"kind":"short","points":2,"spec":{"accept":["Photosynthesis"],"model":"It is called photosynthesis."}},"a":" photosynthesis. ","why":"right","got":2},
{"q":{"kind":"short","points":2,"spec":{"accept":["Photosynthesis"]}},"a":"Plants use light to make food","why":"teacher","got":0,"pending":true},
{"q":{"kind":"short","points":2,"spec":{"accept":["don't know"]}},"a":"Don’t  know","why":"right","got":2},
{"q":{"kind":"short","points":2,"spec":{"accept":["ፀሐይ"]}},"a":"ፀሐይ","why":"right","got":2},
{"q":{"kind":"short","points":2,"spec":{}},"a":" . ","why":"none","got":0},
{"q":{"kind":"order","points":4,"spec":{"items":["egg","larva","pupa","adult"]}},"a":["egg","larva","pupa","adult"],"why":"right","got":4,"hit":4,"of":4},
{"q":{"kind":"order","points":4,"spec":{"items":["egg","larva","pupa","adult"]}},"a":["egg","larva","adult","pupa"],"why":"part","got":2,"hit":2,"of":4},
{"q":{"kind":"order","points":3,"spec":{"items":["egg","larva","pupa","adult"]}},"a":["egg","pupa","larva","adult"],"why":"part","got":1,"hit":2,"of":4},
{"q":{"kind":"order","points":4,"spec":{"items":["a","b","c"]}},"a":["c","a","b"],"why":"wrong","got":0,"hit":0,"of":3},
{"q":{"kind":"match","points":2,"spec":{"pairs":[["Kenya","Nairobi"],["Ghana","Accra"]],"extra":["Lagos"]}},"a":["Nairobi","Accra"],"why":"right","got":2,"hit":2,"of":2},
{"q":{"kind":"match","points":2,"spec":{"pairs":[["Kenya","Nairobi"],["Ghana","Accra"]]}},"a":["Nairobi",""],"why":"part","got":1,"hit":1,"of":2},
{"q":{"kind":"label","points":2,"spec":{"points":[{"x":10,"y":20,"label":"Root"},{"x":50,"y":5,"label":"Leaf"}]}},"a":["Leaf","Root"],"why":"wrong","got":0,"hit":0,"of":2},
{"q":{"kind":"label","points":2,"spec":{"points":[{"x":10,"y":20,"label":"Root"},{"x":50,"y":5,"label":"Leaf"}]}},"a":["root","leaf"],"why":"right","got":2,"hit":2,"of":2},
{"q":{"kind":"code","points":5,"spec":{"tests":"assert f(2) == 4"}},"a":{"code":"def f(x): return x*x","passed":true},"why":"right","got":5},
{"q":{"kind":"code","points":5,"spec":{"tests":"assert f(2) == 4"}},"a":{"code":"def f(x): return x","passed":false},"why":"wrong","got":0},
{"q":{"kind":"code","points":5,"spec":{"tests":"assert f(2) == 4"}},"a":{"code":"def f(x): return x*x","passed":true},"trust":false,"why":"teacher","got":0,"pending":true},
{"q":{"kind":"code","points":5,"spec":{}},"a":{"code":"print(1)"},"why":"teacher","got":0,"pending":true},
{"q":{"kind":"code","points":5,"spec":{}},"a":{"code":"  "},"why":"none","got":0},
{"fault":{"kind":"choice","question":"Which?","options":["a"],"answer":0},"says":"Give at least 2 options"},
{"fault":{"kind":"choice","question":"Which?","options":["a","b"],"answer":2},"says":"Mark the correct answer"},
{"fault":{"kind":"number","question":"How many?","spec":{"value":"many"}},"says":"Give the correct number"},
{"fault":{"kind":"number","question":"How many?","spec":{"value":"5","margin":"-1"}},"says":"The margin must be a number"},
{"fault":{"kind":"number","question":"How many?","spec":{"value":"5"}},"says":null},
{"fault":{"kind":"lab","question":"Read it","spec":{"value":"5"}},"says":"Choose a lab"},
{"fault":{"kind":"short","question":"Why?","spec":{}},"says":null},
{"fault":{"kind":"order","question":"Order","spec":{"items":["a","b"]}},"says":"Give 3 to 10 things to put in order"},
{"fault":{"kind":"order","question":"Order","spec":{"items":["a","b","A "]}},"says":"Every line must be different"},
{"fault":{"kind":"match","question":"Match","spec":{"pairs":[["a","b"],["c",""]]}},"says":"Fill in both sides of every pair"},
{"fault":{"kind":"label","question":"Label","spec":{"image":"https://example.com/a.png","points":[]}},"says":"Choose a picture"},
{"fault":{"kind":"label","question":"Label","spec":{"image":"data:image/png;base64,AA","points":[{"x":1,"y":2,"label":"a"},{"x":1,"y":2,"label":""}]}},"says":"Give every place its name"},
{"fault":{"kind":"code","question":"Code","spec":{"language":"cobol"}},"says":"Choose Python or JavaScript"},
{"fault":{"kind":"essay","question":"Write"},"says":"This kind of question is not known"},
{"fault":{"kind":"short","question":" "},"says":"Write the question"}
]
$cases$::jsonb);
do $$ declare r record; k jsonb; q jsonb; begin
  for r in select v, row_number() over () n from c loop
    if r.v ? 'fault' then
      if question_fault(r.v->'fault') is distinct from r.v->>'says' then raise exception 'TEST FAILED: case % says "%" instead of "%"', r.n, question_fault(r.v->'fault'), r.v->>'says'; end if;
    else
      q := r.v->'q'; k := mark_question(q->>'kind', coalesce((q->>'answer')::int, 0), coalesce(q->'spec', '{}'), (q->>'points')::int, r.v->'a', coalesce((r.v->>'trust')::boolean, true));
      if k->>'why' is distinct from r.v->>'why' or k->'got' is distinct from r.v->'got' or (k->>'pending')::boolean is distinct from coalesce((r.v->>'pending')::boolean, false)
        or (k->>'ok')::boolean is distinct from (r.v->>'why' = 'right') or k->'hit' is distinct from r.v->'hit' then raise exception 'TEST FAILED: case %, % gives %', r.n, r.v, k; end if;
    end if;
  end loop;
end $$;
select pg_temp.yes((select count(*) >= 45 from c), 'the cases were read');

-- what is sent out never holds the key
select pg_temp.yes(question_public('number', '{"value":"5","margin":"1","unit":"s","steps":"Read it"}', 'x') = '{"needs_unit": true, "steps": "Read it"}', 'a number question does not give its number');
select pg_temp.yes(question_public('short', '{"accept":["x"],"model":"x"}', 'x') = '{}', 'a short question does not give its answer');
select pg_temp.yes(bool_and(question_public('order', '{"items":["a","b","c"]}', s::text)->'mixed' <> '["a","b","c"]'), 'things to order never arrive in the right order') from generate_series(1, 40) s;
select pg_temp.yes(question_public('match', '{"pairs":[["a","1"],["b","2"]],"extra":["3"]}', 'x')->'right' @> '["1","2","3"]' and not question_public('match', '{"pairs":[["a","1"],["b","2"]]}', 'x') ? 'pairs', 'pairs arrive apart');
select pg_temp.yes(question_public('label', '{"image":"i","points":[{"x":1,"y":2,"label":"Leaf"},{"x":3,"y":4,"label":"Root"}]}', 'x')->'points' = '[{"x":1,"y":2},{"x":3,"y":4}]', 'places arrive without their names');
select pg_temp.yes(not question_public('code', '{"tests":"t","solution":"s"}', 'x') ?| array['tests', 'solution'] and not question_public('code', '{"tests":"t","solution":"s"}', 'x', true) ? 'solution', 'code arrives without its solution');

-- ---------- people ----------
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'qs_', '')) || ' Person'), '{"brana":true}'
from unnest(array['qs_teach', 'qs_other', 'qs_tutor', 'qs_child', 'qs_pupil', 'qs_far', 'qs_parent']) n;
insert into schools (name, slug) values ('QS School', 'qs-school'), ('QS Elsewhere', 'qs-elsewhere');
set session_replication_role = replica;
update profiles set role = 'teacher', school_id = (select id from schools where slug = 'qs-school') where username = 'qs_teach';
update profiles set role = 'teacher', school_id = (select id from schools where slug = 'qs-elsewhere') where username = 'qs_other';
update profiles set role = 'tutor' where username = 'qs_tutor';
update profiles set role = 'student', school_id = (select id from schools where slug = 'qs-school') where username in ('qs_child', 'qs_pupil');
update profiles set role = 'student', school_id = (select id from schools where slug = 'qs-elsewhere') where username = 'qs_far';
update profiles set role = 'parent' where username = 'qs_parent';
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
values (pg_temp.uid('qs_tutor'), 'Tutor', 'A test tutor who teaches grades 9 to 12 every week.', array['math'], array['9'], true, false, 'approved', true, true, true);
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('qs_parent'), pg_temp.uid('qs_child'), 'parent', 'active');
insert into tutor_requests (id, tutor_id, requester_id, subject, mode, status, agreed_at, needs_parent, parent_ok) values
  ('95000000-0000-4000-8000-000000000001', pg_temp.uid('qs_tutor'), pg_temp.uid('qs_child'), 'Maths', 'online', 'accepted', now(), true, true),
  ('95000000-0000-4000-8000-000000000002', pg_temp.uid('qs_tutor'), pg_temp.uid('qs_pupil'), 'Maths', 'online', 'requested', now(), true, true);
set session_replication_role = origin;

-- ---------- an exam with new kinds ----------
select pg_temp.login('qs_teach'); set role authenticated;
create temp table x as select save_exam('{"title":"All kinds","published":true,"max_attempts":2,"pass_mark":50}', '[
  {"question":"Pick","options":["1","2"],"answer":1,"points":1},
  {"kind":"number","question":"g?","points":2,"spec":{"value":"9.8","margin":"0.1","unit":"m/s²"},"explanation":"Weight divided by mass"},
  {"kind":"short","question":"Why?","points":4,"spec":{"model":"Because","accept":["because"]}},
  {"kind":"order","question":"Order","points":3,"spec":{"items":["a","b","c"]}},
  {"kind":"code","question":"Square","points":5,"spec":{"tests":"assert f(2) == 4","solution":"def f(x): return x*x"}}]') as id;
select pg_temp.refused($q$select save_exam('{"title":"Bad"}', '[{"kind":"order","question":"Order","spec":{"items":["a"]}}]')$q$, '3 to 10', 'an exam with an incomplete question is not saved');
reset role; grant select on x to authenticated, anon;
select pg_temp.login('qs_child'); set role authenticated;
create temp table paper as select exam_paper(x.id) v from x;
select pg_temp.yes((select v::text !~ '9\.8|ecause|f\(2\)|x\*x|divided' from paper), 'the paper holds no answers');
select pg_temp.yes((select jsonb_agg(q->>'kind') = '["choice","number","short","order","code"]' from paper, jsonb_array_elements(v->'questions') q), 'the paper says the kinds in order');
select pg_temp.refused('select get_exam_paper((select id from x))', 'website', 'an old app is sent to the website');
select pg_temp.yes((select count(*) = 0 from exam_questions q, x where q.exam_id = x.id), 'a pupil cannot read the questions table');
create temp table sent as select submit_exam(x.id, (select jsonb_object_agg(q->>'id', case q->>'kind' when 'choice' then '1'::jsonb when 'number' then '{"n":"9.8","u":"N"}'::jsonb when 'short' then '"I think so"'::jsonb
  when 'order' then '["a","c","b"]'::jsonb else '{"code":"def f(x): return x*x","passed":true}'::jsonb end) from paper, jsonb_array_elements(v->'questions') q), now()) r from x;
select pg_temp.yes((select (r->>'score')::int = 2 and (r->>'max_score')::int = 15 and (r->>'waiting')::int = 2 and r->'answers_key' = '{}' and r->'rights' = '{}' from sent), 'rules mark at once, two answers wait, no key while a try is left');
select pg_temp.yes((select string_agg(d->>'why', ',') = 'unit,teacher,part,teacher' from sent, jsonb_array_elements(r->'detail') d where d ? 'why'), 'every answer says why');
select pg_temp.refused('select mark_attempt((select (r->>''id'')::uuid from sent), (select (d->>''id'')::uuid from sent, jsonb_array_elements(r->''detail'') d where d->>''why'' = ''teacher'' limit 1), 4)', 'own exams', 'a pupil cannot mark');
reset role; grant select on sent, paper to authenticated, anon;
create temp table ids as select d->>'kind' k, (d->>'id')::uuid q from sent, jsonb_array_elements(r->'detail') d; grant select on ids to authenticated;
select pg_temp.login('qs_other'); set role authenticated;
select pg_temp.refused('select mark_attempt((select (r->>''id'')::uuid from sent), (select q from ids where k = ''short''), 4)', 'own exams', 'a teacher of another school cannot mark');
reset role; select pg_temp.login('qs_teach'); set role authenticated;
select pg_temp.refused('select mark_attempt((select (r->>''id'')::uuid from sent), (select q from ids where k = ''short''), 5)', 'from 0 to 4', 'not more marks than the question has');
select pg_temp.yes((select (m->>'score')::int = 5 and (m->>'waiting')::int = 1 from (select mark_attempt((r->>'id')::uuid, (select q from ids where k = 'short'), 3, 'Say more') m from sent) z), 'a mark counts at once');
select pg_temp.yes((select (m->>'score')::int = 10 and (m->>'waiting')::int = 0 and (m->>'passed')::boolean from (select mark_attempt((r->>'id')::uuid, (select q from ids where k = 'code'), 5) m from sent) z), 'the last mark finishes the exam');
select pg_temp.yes((select (m->>'score')::int = 11 from (select mark_attempt((r->>'id')::uuid, (select q from ids where k = 'order'), 2) m from sent) z), 'a teacher can correct the rule');
reset role;
select pg_temp.yes((select count(*) = 1 from notifications where user_id = pg_temp.uid('qs_child') and kind = 'exam.marked'), 'the pupil is told once');
select pg_temp.login('qs_child'); set role authenticated;
select pg_temp.yes((select (r->'rights')::text like '%divided by mass%' and r->'rights'->(select q::text from ids where k = 'number')->'right'->>'n' = '9.8' from (select submit_exam(x.id, '{}', now()) r from x) z), 'after the last try the answers and reasons are shown');
reset role;
-- a school's exam is only for that school
select pg_temp.login('qs_far'); set role authenticated;
select pg_temp.refused('select exam_paper((select id from x))', 'not available', 'a pupil of another school cannot open the exam');
select pg_temp.refused('select submit_exam((select id from x), ''{}'', now())', 'not available', 'nor sit it');
reset role; select pg_temp.login('qs_other'); set role authenticated;
select pg_temp.refused('select exam_paper((select id from x))', 'not available', 'nor a teacher of another school');
reset role;
-- an older website saves the same exam without knowing the kinds: nothing is lost
select pg_temp.login('qs_teach'); set role authenticated;
select null from save_exam((select jsonb_build_object('id', id, 'title', 'All kinds', 'published', true) from x), (select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options, 'answer', q.answer, 'points', q.points) order by position) from exam_questions q, x where q.exam_id = x.id));
select pg_temp.yes((select string_agg(kind, ',' order by position) = 'choice,number,short,order,code' and bool_or(spec->>'value' = '9.8') and bool_or(explanation <> '') from exam_questions q, x where q.exam_id = x.id), 'an older website keeps kinds, keys and reasons');

-- ---------- questions in a lesson ----------
insert into courses (id, school_id, title, published) values ('95000000-0000-4000-8000-0000000000c1', my_school(), 'QS course', true);
insert into lessons (id, course_id, position, title) values ('95000000-0000-4000-8000-0000000000d1', '95000000-0000-4000-8000-0000000000c1', 1, 'QS lesson');
create temp table st as select save_question_set('{"lesson_id":"95000000-0000-4000-8000-0000000000d1","title":"Try it"}', '[
  {"kind":"number","question":"2 + 3?","points":1,"spec":{"value":"5"},"explanation":"Count on from 2"},{"kind":"short","question":"Say why","points":2,"spec":{"model":"Because it is"}}]') id;
select pg_temp.yes((select save_question_set('{"lesson_id":"95000000-0000-4000-8000-0000000000d1"}', (select jsonb_agg(to_jsonb(q) order by position) from set_questions q)) = id from st), 'a lesson has one set, saving again keeps it');
reset role; grant select on st to authenticated, anon;
select pg_temp.login('qs_child'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from question_sets) and (select count(*) = 0 from set_questions), 'a pupil of the school sees the set, not its keys');
create temp table qs as select question_set('95000000-0000-4000-8000-0000000000d1') v;
select pg_temp.yes((select v::text !~ 'Count on|Because it is' and not (v->>'edit')::boolean from qs), 'the questions arrive without answers');
create temp table qid as select (q->>'id')::uuid id, q->>'kind' k from qs, jsonb_array_elements(v->'questions') q;
select pg_temp.yes((select not a ? 'right' and a->>'why' = 'wrong' and (a->>'tries')::int = 1 from (select answer_question(id, '{"n":"6"}') a from qid where k = 'number') z), 'a first wrong answer does not give the key');
select pg_temp.yes((select a->>'why' = 'none' from (select answer_question(id, '{"n":""}') a from qid where k = 'number') z), 'an empty answer is not a try');
select pg_temp.yes((select a->'right'->>'n' = '5' and a->>'explanation' = 'Count on from 2' from (select answer_question(id, '{"n":"7"}') a from qid where k = 'number') z), 'the second gives the key and the reason');
select pg_temp.yes((select (a->>'ok')::boolean from (select answer_question(id, '{"n":"5"}') a from qid where k = 'number') z), 'the third try is right');
select pg_temp.yes((select ok and not first_ok from set_answers a, qid where a.question_id = qid.id and k = 'number'), 'right in the end, but it was hard at first');
select pg_temp.yes((select (a->>'pending')::boolean from (select answer_question(id, '"It is so"') a from qid where k = 'short') z), 'a short answer waits');
select pg_temp.refused('insert into set_answers (user_id, question_id, ok) select auth.uid(), id, true from qid', 'permission', 'an answer cannot be written past the rules');
select pg_temp.refused('update set_answers set ok = true', 'permission', 'nor changed');
select pg_temp.refused('select save_question_set(''{"lesson_id":"95000000-0000-4000-8000-0000000000d1"}'', ''[]'')', 'own', 'a pupil cannot change the set');
select pg_temp.yes((select count(*) = 0 from question_set_results((select id from st))), 'a pupil does not see the class''s answers');
reset role; grant select on qid to authenticated, anon;
select pg_temp.login('qs_far'); set role authenticated;
select pg_temp.yes(question_set('95000000-0000-4000-8000-0000000000d1') is null and (select count(*) = 0 from question_sets) and (select count(*) = 0 from set_answers), 'a pupil of another school sees nothing');
select pg_temp.refused('select answer_question((select id from qid limit 1), ''{"n":"5"}'')', 'not found', 'and cannot answer');
reset role; select pg_temp.login('qs_other'); set role authenticated;
select pg_temp.yes((select count(*) = 0 from set_questions) and (select count(*) = 0 from set_answers) and (select count(*) = 0 from question_set_results((select id from st))), 'a teacher of another school sees nothing');
select pg_temp.refused('select mark_set_answer(pg_temp.uid(''qs_child''), (select id from qid where k = ''short''), 1)', 'own questions', 'and marks nothing');
reset role; select pg_temp.login('qs_parent'); set role authenticated;
select pg_temp.yes((select count(*) = 2 from set_answers), 'a parent sees what the child answered');
reset role; select pg_temp.login('qs_teach'); set role authenticated;
select pg_temp.yes((select count(*) = 2 and bool_or(pending) from question_set_results((select id from st))), 'the teacher sees the answers');
select mark_set_answer(pg_temp.uid('qs_child'), (select id from qid where k = 'short'), 2, 'Well said');
reset role; select pg_temp.login('qs_child'); set role authenticated;
select pg_temp.yes((select q->'done'->>'note' = 'Well said' and (q->'done'->>'ok')::boolean from (select question_set('95000000-0000-4000-8000-0000000000d1') v) z, jsonb_array_elements(v->'questions') q where q->>'kind' = 'short'), 'the pupil reads the mark and the note');
reset role; select pg_temp.login(null); set role anon;
select pg_temp.refused('select question_set(''95000000-0000-4000-8000-0000000000d1'')', 'permission', 'a visitor cannot ask');
select pg_temp.refused('select * from question_sets', 'permission', 'a visitor cannot read sets');
reset role;

-- ---------- practice from a tutor ----------
select pg_temp.login('qs_tutor'); set role authenticated;
create temp table pr as select save_question_set('{"request_id":"95000000-0000-4000-8000-000000000001","title":"Fractions"}', '[{"kind":"number","question":"1/2 + 1/4?","spec":{"value":"0.75"}}]') id;
select pg_temp.refused('select save_question_set(''{"request_id":"95000000-0000-4000-8000-000000000002"}'', ''[{"kind":"short","question":"Hello?"}]'')', 'tutor of this student', 'no practice before the request is accepted');
select pg_temp.refused('select save_question_set(''{}'', ''[{"kind":"short","question":"Hello?"}]'')', 'which lesson', 'a set belongs to something');
reset role; grant select on pr to authenticated, anon;
select pg_temp.yes((select count(*) = 1 from notifications where user_id = pg_temp.uid('qs_child') and kind = 'tutor.practice' and link = '#my/tutors/practice'), 'the student is told about the practice');
select pg_temp.login('qs_child'); set role authenticated;
select pg_temp.yes((select (answer_question(((question_set(null, id)->'questions'->0)->>'id')::uuid, '{"n":"3/4"}')->>'ok')::boolean from pr), 'the student answers the practice');
reset role; select pg_temp.login('qs_pupil'); set role authenticated;
select pg_temp.yes((select question_set(null, id) is null from pr) and not exists (select 1 from question_sets where request_id is not null), 'another pupil does not see it');
reset role; select pg_temp.login('qs_tutor'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from question_set_results((select id from pr))) and (select count(*) = 0 from question_set_results((select id from st))), 'the tutor sees this practice and no class work');
reset role;
rollback;
select 'questions of every kind: all passed';
