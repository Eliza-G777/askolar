-- =====================================================================
-- Askolar 3.5: a question keeps its id when its exam is edited. Run after 20270127120000_askolar_person_blocks.sql. Safe to run again.
-- Before this, saving an exam deleted all of its questions and wrote them again with new ids. An attempt remembers its answers by question id,
-- so after any edit "Question analysis" on the results page forgot everyone who had already taken the exam.
--  • A question sent with its id is changed in place. One sent without an id (an older copy of the website or app) is matched by its words.
--  • An id that is not a question of this exam is treated as a new question, so a copied exam never touches the original.
--  • Questions that are no longer in the list are removed, as before. Who may save an exam does not change (staff_of_exam, as since the schools migration), and no attempt is changed.
-- Answers forgotten before this ran are not brought back.
-- =====================================================================
create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid; v_q uuid; keep uuid[] := '{}'; named uuid[]; r record;
  is_id constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is not null and not staff_of_exam(v_id) then raise exception 'You can only change your own exams'; end if;
  if v_id is null then
    insert into exams (title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by)
    values (p_exam->>'title', coalesce(p_exam->>'subject_id', ''), coalesce(p_exam->>'grade', ''),
            coalesce(p_exam->>'description', ''), coalesce((p_exam->>'time_limit')::int, 20),
            coalesce((p_exam->>'pass_mark')::int, 60), coalesce((p_exam->>'max_attempts')::int, 1),
            coalesce((p_exam->>'published')::boolean, false), auth.uid())
    returning id into v_id;
  else
    update exams set
      title = p_exam->>'title', subject_id = coalesce(p_exam->>'subject_id', ''), grade = coalesce(p_exam->>'grade', ''),
      description = coalesce(p_exam->>'description', ''), time_limit = coalesce((p_exam->>'time_limit')::int, 20),
      pass_mark = coalesce((p_exam->>'pass_mark')::int, 60), max_attempts = coalesce((p_exam->>'max_attempts')::int, 1),
      published = coalesce((p_exam->>'published')::boolean, false), updated_at = now()
    where id = v_id;
  end if;

  -- the questions of this exam that the list names by id: no other question may be matched to them by its words
  select coalesce(array_agg(x.id), '{}') into named from exam_questions x
   where x.exam_id = v_id and x.id::text in (select lower(v->>'id') from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) v);

  for r in
    select (q.ord - 1)::int as pos, lower(coalesce(q.val->>'id', '')) as given, q.val->>'question' as question, coalesce(q.val->'options', '[]'::jsonb) as options,
           coalesce((q.val->>'answer')::int, 0) as answer, greatest(coalesce((q.val->>'points')::int, 1), 0) as points
    from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality as q(val, ord) order by q.ord
  loop
    v_q := null;
    if r.given ~ is_id then
      select x.id into v_q from exam_questions x where x.exam_id = v_id and x.id = r.given::uuid and x.id <> all (keep);
    else
      select x.id into v_q from exam_questions x where x.exam_id = v_id and x.question = r.question and x.id <> all (keep) and x.id <> all (named)
       order by (x.options = r.options) desc, x.position limit 1;
    end if;
    if v_q is null then
      insert into exam_questions (exam_id, position, question, options, answer, points)
      values (v_id, r.pos, r.question, r.options, r.answer, r.points) returning id into v_q;
    else
      update exam_questions set position = r.pos, question = r.question, options = r.options, answer = r.answer, points = r.points where id = v_q;
    end if;
    keep := keep || v_q;
  end loop;
  delete from exam_questions where exam_id = v_id and id <> all (keep);
  return v_id;
end $$;
