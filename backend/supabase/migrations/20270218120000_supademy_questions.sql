-- =====================================================================
-- Supademy 1.1: more kinds of questions, in exams, in lessons and as practice from a tutor. Run after 20270210120000_supademy_school_timetable.sql. Safe to run again.
--  • Kinds: choice (as before), number (with a margin and a unit), short (a few words or sentences), order (put in order), match (pairs), label (a picture),
--    lab (read a number from a lab) and code. Everything a rule can mark is marked here, at once, with the reason. A short answer that is not one of the accepted ones,
--    and code in an exam, wait for the teacher, who gives the marks.
--  • Exams that exist do not change: every old question is of the kind "choice" and is marked as before.
--  • A phone app from before this knows only the first kind. It is told to open an exam with other kinds on the website, instead of showing a question nobody can answer.
--  • question_sets: questions inside a lesson, or practice that a tutor sends after a session. Whoever answers never receives the key before answering.
-- The browser marks with the same rules (assets/js/space/questions.js); packages of cases in backend/tests/sql/questions_test.sql keep the two the same.
-- =====================================================================

-- ---------- Reading what a person typed ----------
create or replace function public.q_text(p text) returns text language sql immutable as $$
  select trim(both ' .,;:!?"''' from regexp_replace(lower(translate(coalesce(p, ''), '’‘“”', '''''""')), '\s+', ' ', 'g'))
$$;
create or replace function public.q_unit(p text) returns text language sql immutable as $$
  select replace(replace(regexp_replace(translate(coalesce(p, ''), '²³⁻¹µ·×', '23-1uxx'), '[\s*^]', '', 'g'), 'ohms', 'Ω'), 'ohm', 'Ω')
$$;
-- "1,5", "1 500", "−3", "2.5×10^3", "2e3" and "3/4" are numbers; anything else is null
create or replace function public.q_number(p text) returns numeric language plpgsql immutable as $$
declare t text := regexp_replace(translate(coalesce(p, ''), '−–', '--'), '\s', '', 'g'); m text[];
begin
  if length(t) > 40 then return null; end if;
  t := regexp_replace(t, '[x×*]10\^?', 'e', 'i');
  if t ~ '^[-+]?\d{1,3}(,\d{3})+(\.\d+)?$' then t := replace(t, ',', ''); else t := replace(t, ',', '.'); end if;
  m := regexp_match(t, '^([-+]?\d+(?:\.\d+)?)/(\d+(?:\.\d+)?)$');
  if m is not null then return case when m[2]::numeric = 0 then null else m[1]::numeric / m[2]::numeric end; end if;
  if t ~* '^[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d{1,2})?$' then return t::numeric; end if;
  return null;
end $$;

-- ---------- What a question must hold ----------  null when it is complete, else what is missing (in words a teacher can act on)
create or replace function public.question_fault(q jsonb) returns text language plpgsql immutable as $$
declare k text := coalesce(nullif(q->>'kind', ''), 'choice'); s jsonb := coalesce(q->'spec', '{}'::jsonb); n int;
begin
  if k not in ('choice', 'number', 'short', 'order', 'match', 'label', 'lab', 'code') then return 'This kind of question is not known'; end if;
  if length(trim(coalesce(q->>'question', ''))) < 2 then return 'Write the question'; end if;
  if jsonb_typeof(s) <> 'object' or length(s::text) > 400000 then return 'This question is too large'; end if;
  if k = 'choice' then
    if jsonb_typeof(coalesce(q->'options', '[]')) <> 'array' or jsonb_array_length(coalesce(q->'options', '[]')) < 2 then return 'Give at least 2 options'; end if;
    if coalesce(q->>'answer', '') !~ '^\d+$' or (q->>'answer')::int >= jsonb_array_length(q->'options') then return 'Mark the correct option'; end if;
  elsif k in ('number', 'lab') then
    if q_number(s->>'value') is null then return 'Give the correct number'; end if;
    if coalesce(s->>'margin', '') <> '' and coalesce(q_number(s->>'margin'), -1) < 0 then return 'The margin must be a number'; end if;
    if k = 'lab' and coalesce(s->>'lab_id', '') !~ '^[a-z0-9][a-z0-9-]{1,60}$' then return 'Choose a lab'; end if;
  elsif k = 'order' then
    n := case when jsonb_typeof(s->'items') = 'array' then jsonb_array_length(s->'items') else 0 end;
    if n < 3 or n > 10 then return 'Give 3 to 10 things to put in order'; end if;
    if (select count(distinct q_text(x)) from jsonb_array_elements_text(s->'items') x where q_text(x) <> '') < n then return 'Every line must be different'; end if;
  elsif k = 'match' then
    n := case when jsonb_typeof(s->'pairs') = 'array' then jsonb_array_length(s->'pairs') else 0 end;
    if n < 2 or n > 10 then return 'Give 2 to 10 pairs'; end if;
    if exists (select 1 from jsonb_array_elements(s->'pairs') p where jsonb_typeof(p) <> 'array' or q_text(p->>0) = '' or q_text(p->>1) = '') then return 'Fill in both sides of every pair'; end if;
  elsif k = 'label' then
    n := case when jsonb_typeof(s->'points') = 'array' then jsonb_array_length(s->'points') else 0 end;
    if coalesce(s->>'image', '') !~ '^data:image/(png|jpeg|webp);base64,' then return 'Choose a picture'; end if;
    if n < 2 or n > 12 then return 'Mark 2 to 12 places on the picture'; end if;
    if exists (select 1 from jsonb_array_elements(s->'points') p where q_text(p->>'label') = '' or coalesce(p->>'x', '') !~ '^\d+(\.\d+)?$' or coalesce(p->>'y', '') !~ '^\d+(\.\d+)?$') then return 'Give every place its name'; end if;
  elsif k = 'code' then
    if coalesce(s->>'language', 'python') not in ('python', 'javascript') then return 'Choose Python or JavaScript'; end if;
  end if;
  return null;
end $$;

-- ---------- What the person who answers receives: never the key ----------
create or replace function public.question_public(p_kind text, p_spec jsonb, p_seed text, p_tests boolean default false) returns jsonb language plpgsql immutable as $$
declare s jsonb := coalesce(p_spec, '{}'::jsonb); o jsonb;
begin
  if p_kind in ('number', 'lab') then
    return jsonb_strip_nulls(jsonb_build_object('needs_unit', coalesce(s->>'unit', '') <> '', 'lab_id', s->>'lab_id', 'steps', s->>'steps'));
  elsif p_kind = 'order' then
    select jsonb_agg(x order by md5(p_seed || x)) into o from jsonb_array_elements_text(s->'items') x;
    if o = s->'items' then select jsonb_agg(x order by md5(p_seed || x) desc) into o from jsonb_array_elements_text(s->'items') x; end if;
    return jsonb_build_object('mixed', o);
  elsif p_kind = 'match' then
    return jsonb_build_object('left', (select jsonb_agg(p.v->>0 order by p.i) from jsonb_array_elements(s->'pairs') with ordinality p(v, i)),
      'right', (select jsonb_agg(w order by md5(p_seed || w)) from (select distinct w from (select p->>1 w from jsonb_array_elements(s->'pairs') p
        union all select x from jsonb_array_elements_text(case when jsonb_typeof(s->'extra') = 'array' then s->'extra' else '[]' end) x) z where trim(w) <> '') y));
  elsif p_kind = 'label' then
    return jsonb_build_object('image', s->>'image', 'alt', coalesce(s->>'alt', ''), 'points', (select jsonb_agg(jsonb_build_object('x', p.v->'x', 'y', p.v->'y') order by p.i) from jsonb_array_elements(s->'points') with ordinality p(v, i)),
      'words', (select jsonb_agg(w order by md5(p_seed || w)) from (select distinct w from (select p->>'label' w from jsonb_array_elements(s->'points') p
        union all select x from jsonb_array_elements_text(case when jsonb_typeof(s->'extra') = 'array' then s->'extra' else '[]' end) x) z where trim(w) <> '') y));
  elsif p_kind = 'code' then
    return jsonb_build_object('language', coalesce(s->>'language', 'python'), 'starter', coalesce(s->>'starter', '')) || case when p_tests then jsonb_build_object('tests', coalesce(s->>'tests', '')) else '{}'::jsonb end;
  end if;
  return '{}'::jsonb;
end $$;

-- The right answer, in the shape of an answer
create or replace function public.question_right(p_kind text, p_answer int, p_spec jsonb) returns jsonb language sql immutable as $$
  select case p_kind when 'choice' then to_jsonb(p_answer)
    when 'number' then jsonb_build_object('n', p_spec->>'value', 'u', coalesce(p_spec->>'unit', ''), 'margin', coalesce(p_spec->>'margin', ''))
    when 'lab' then jsonb_build_object('n', p_spec->>'value', 'u', coalesce(p_spec->>'unit', ''), 'margin', coalesce(p_spec->>'margin', ''))
    when 'short' then to_jsonb(coalesce(nullif(p_spec->>'model', ''), p_spec->'accept'->>0, ''))
    when 'order' then p_spec->'items'
    when 'match' then (select jsonb_agg(p.v->>1 order by p.i) from jsonb_array_elements(p_spec->'pairs') with ordinality p(v, i))
    when 'label' then (select jsonb_agg(p.v->>'label' order by p.i) from jsonb_array_elements(p_spec->'points') with ordinality p(v, i))
    when 'code' then to_jsonb(coalesce(p_spec->>'solution', '')) end
$$;

-- ---------- Marking ----------  why: none, right, wrong, unit (the number is right, the unit is not), part, teacher (a person decides)
-- p_trust: code checked by the learner's own browser counts at once (practice); in an exam the teacher runs the checks.
create or replace function public.mark_question(p_kind text, p_answer int, p_spec jsonb, p_points int, p_given jsonb, p_trust boolean default false) returns jsonb language plpgsql immutable as $$
declare s jsonb := coalesce(p_spec, '{}'::jsonb); v numeric; w numeric; d numeric; t text; n int := 0; hit int := 0; r jsonb; got int := 0; ok boolean := false; why text := 'wrong'; pend boolean := false;
begin
  if p_given is null or p_given in ('null'::jsonb, '""'::jsonb, '{}'::jsonb, '[]'::jsonb) then return jsonb_build_object('ok', false, 'got', 0, 'pending', false, 'why', 'none'); end if;
  if p_kind = 'choice' then
    t := p_given #>> '{}'; ok := t ~ '^\d{1,3}$' and t::int = p_answer;
  elsif p_kind in ('number', 'lab') then
    v := q_number(case when jsonb_typeof(p_given) = 'object' then p_given->>'n' else p_given #>> '{}' end);
    if v is null then return jsonb_build_object('ok', false, 'got', 0, 'pending', false, 'why', 'none'); end if;
    w := q_number(s->>'value'); d := coalesce(q_number(s->>'margin'), 0);
    if abs(v - w) <= d + greatest(abs(w), 1) * 0.000000001 then
      ok := true;
      if coalesce(s->>'unit', '') <> '' then
        t := q_unit(case when jsonb_typeof(p_given) = 'object' then p_given->>'u' end);
        ok := t <> '' and (t = q_unit(s->>'unit') or exists (select 1 from jsonb_array_elements_text(case when jsonb_typeof(s->'units') = 'array' then s->'units' else '[]' end) u where q_unit(u) = t));
        if not ok then why := 'unit'; end if;
      end if;
    end if;
  elsif p_kind = 'short' then
    t := q_text(p_given #>> '{}');
    if t = '' then return jsonb_build_object('ok', false, 'got', 0, 'pending', false, 'why', 'none'); end if;
    ok := exists (select 1 from jsonb_array_elements_text(case when jsonb_typeof(s->'accept') = 'array' then s->'accept' else '[]' end) a where q_text(a) = t);
    if not ok then pend := true; why := 'teacher'; end if;
  elsif p_kind in ('order', 'match', 'label') then
    r := question_right(p_kind, p_answer, s); n := jsonb_array_length(r);
    if jsonb_typeof(p_given) = 'array' then select count(*) into hit from generate_series(0, n - 1) i where q_text(p_given->>i) <> '' and q_text(p_given->>i) = q_text(r->>i); end if;
    ok := hit = n; if not ok and hit > 0 then why := 'part'; got := floor(p_points::numeric * hit / n)::int; end if;
  elsif p_kind = 'code' then
    if trim(coalesce(p_given->>'code', '')) = '' then return jsonb_build_object('ok', false, 'got', 0, 'pending', false, 'why', 'none'); end if;
    if p_trust and coalesce(s->>'tests', '') <> '' then ok := p_given->'passed' = 'true'::jsonb; else pend := true; why := 'teacher'; end if;
  end if;
  if ok then why := 'right'; got := p_points; end if;
  return jsonb_build_object('ok', ok, 'got', got, 'pending', pend, 'why', why) || case when n > 0 then jsonb_build_object('hit', hit, 'of', n) else '{}'::jsonb end;
end $$;

-- ---------- Exams ----------
alter table public.exam_questions add column if not exists kind text not null default 'choice';
alter table public.exam_questions add column if not exists spec jsonb not null default '{}';
alter table public.exam_questions add column if not exists explanation text not null default '';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'exam_questions_kind') then
    alter table public.exam_questions add constraint exam_questions_kind check (kind in ('choice', 'number', 'short', 'order', 'match', 'label', 'lab', 'code'));
  end if;
end $$;
alter table public.attempts add column if not exists waiting int not null default 0;   -- answers a teacher still has to mark

-- As in 20270128120000, with the new kinds. A list from an older website or app holds only words, options and answers: what it does not know stays as it was.
create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid; v_q uuid; keep uuid[] := '{}'; named uuid[]; r record; bad text;
  is_id constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is not null and not staff_of_exam(v_id) then raise exception 'You can only change your own exams'; end if;
  for r in select q.val, q.ord from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality q(val, ord) where coalesce(q.val->>'kind', 'choice') <> 'choice' loop
    bad := question_fault(r.val); if bad is not null then raise exception '%', bad using detail = 'question ' || r.ord; end if;
  end loop;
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

  select coalesce(array_agg(x.id), '{}') into named from exam_questions x
   where x.exam_id = v_id and x.id::text in (select lower(v->>'id') from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) v);

  for r in
    select (q.ord - 1)::int as pos, lower(coalesce(q.val->>'id', '')) as given, q.val->>'question' as question, coalesce(q.val->'options', '[]'::jsonb) as options,
           coalesce((q.val->>'answer')::int, 0) as answer, greatest(coalesce((q.val->>'points')::int, 1), 0) as points,
           q.val->>'kind' as kind, coalesce(q.val->'spec', '{}'::jsonb) as spec, left(q.val->>'explanation', 1000) as explanation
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
      insert into exam_questions (exam_id, position, question, options, answer, points, kind, spec, explanation)
      values (v_id, r.pos, r.question, r.options, r.answer, r.points, coalesce(r.kind, 'choice'), case when coalesce(r.kind, 'choice') = 'choice' then '{}' else r.spec end, coalesce(r.explanation, '')) returning id into v_q;
    else
      update exam_questions set position = r.pos, question = r.question, points = r.points,
        options = case when r.kind is null and kind <> 'choice' then options else r.options end, answer = case when r.kind is null and kind <> 'choice' then answer else r.answer end,
        spec = case when r.kind is null then spec when r.kind = 'choice' then '{}' else r.spec end, explanation = coalesce(r.explanation, explanation), kind = coalesce(r.kind, kind)
      where id = v_q;
    end if;
    keep := keep || v_q;
  end loop;
  delete from exam_questions where exam_id = v_id and id <> all (keep);
  return v_id;
end $$;

-- The paper with every kind, for a website or app that can show them
create or replace function public.exam_paper(p_exam uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams; used int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or not (staff_of_exam(e.id) or (e.published and (e.school_id is null or e.school_id = my_school()))) then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  return jsonb_build_object('exam', to_jsonb(e), 'attempts_used', used,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'kind', q.kind, 'question', q.question, 'options', q.options, 'points', q.points,
        'spec', question_public(q.kind, q.spec, q.id::text || auth.uid()::text)) order by q.position)
      from exam_questions q where q.exam_id = p_exam), '[]'::jsonb));
end $$;
-- The paper as older phone apps ask for it
create or replace function public.get_exam_paper(p_exam uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams; used int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or not (staff_of_exam(e.id) or (e.published and (e.school_id is null or e.school_id = my_school()))) then raise exception 'This exam is not available'; end if;
  if exists (select 1 from exam_questions where exam_id = p_exam and kind <> 'choice') then raise exception 'This exam has new kinds of questions. Open it on the website, or update the app.'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  return jsonb_build_object(
    'exam', to_jsonb(e),
    'attempts_used', used,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options, 'points', q.points) order by q.position)
                           from exam_questions q where q.exam_id = p_exam), '[]'::jsonb));
end $$;

-- Marking. Right answers and explanations are shown only when no attempts remain, or for practice exams.
create or replace function public.submit_exam(p_exam uuid, p_answers jsonb, p_started timestamptz) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams; used int; s int := 0; m int := 0; w int := 0; det jsonb := '[]'; reveal jsonb := '{}'; rights jsonb := '{}';
  q record; g jsonb; k jsonb; pct numeric; res attempts; show boolean;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if length(coalesce(p_answers, '{}'::jsonb)::text) > 300000 then raise exception 'These answers are too long'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or not e.published or not (e.school_id is null or e.school_id = my_school() or staff_of_exam(e.id)) then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  if e.max_attempts > 0 and used >= e.max_attempts then raise exception 'You have no attempts left for this exam'; end if;
  show := e.max_attempts = 0 or used + 1 >= e.max_attempts;
  for q in select * from exam_questions where exam_id = p_exam order by position loop
    g := p_answers->(q.id::text); k := mark_question(q.kind, q.answer, q.spec, q.points, g, false);
    m := m + q.points; s := s + (k->>'got')::int; if (k->>'pending')::boolean then w := w + 1; end if;
    det := det || jsonb_build_array(jsonb_build_object('id', q.id, 'chosen', case when q.kind = 'choice' and (g #>> '{}') ~ '^\d{1,3}$' then (g #>> '{}')::int end, 'correct', k->'ok')
      || case when q.kind = 'choice' then '{}'::jsonb else (k - 'ok') || jsonb_build_object('kind', q.kind, 'given', g) end);
    if show then
      if q.kind = 'choice' then reveal := reveal || jsonb_build_object(q.id::text, q.answer); end if;
      rights := rights || jsonb_build_object(q.id::text, jsonb_build_object('right', question_right(q.kind, q.answer, q.spec), 'explanation', q.explanation));
    end if;
  end loop;
  pct := case when m > 0 then round(100.0 * s / m, 1) else 0 end;
  insert into attempts (exam_id, user_id, answers, detail, score, max_score, percent, passed, started_at, waiting)
  values (p_exam, auth.uid(), coalesce(p_answers, '{}'::jsonb), det, s, m, pct, pct >= e.pass_mark, p_started, w)
  returning * into res;
  return to_jsonb(res) || jsonb_build_object('answers_key', reveal, 'rights', rights);
end $$;

-- A teacher gives the marks of one answer: a short answer, code, or a correction of what the rule said
create or replace function public.mark_attempt(p_attempt uuid, p_question uuid, p_got int, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a attempts; q exam_questions; d jsonb; w int; s int; pct numeric; pm int; t text;
begin
  select * into a from attempts where id = p_attempt for update;
  if a.id is null or not staff_of_exam(a.exam_id) then raise exception 'You can only mark your own exams'; end if;
  if a.user_id = auth.uid() then raise exception 'You cannot mark your own answers'; end if;
  select * into q from exam_questions where id = p_question and exam_id = a.exam_id;
  if q.id is null or not exists (select 1 from jsonb_array_elements(a.detail) x where x->>'id' = p_question::text) then raise exception 'Question not found'; end if;
  if p_got is null or p_got < 0 or p_got > q.points then raise exception 'Give from 0 to % marks', q.points; end if;
  select jsonb_agg(case when x.v->>'id' = p_question::text then x.v || jsonb_build_object('got', p_got, 'correct', p_got = q.points, 'pending', false, 'why', case when p_got = q.points then 'right' when p_got > 0 then 'part' else 'wrong' end,
      'by_teacher', true, 'note', left(coalesce(p_note, ''), 600)) else x.v end order by x.i),
    count(*) filter (where x.v->>'id' <> p_question::text and x.v->'pending' = 'true'::jsonb)
    into d, w from jsonb_array_elements(a.detail) with ordinality x(v, i);
  select coalesce(sum(case when x ? 'got' then (x->>'got')::int when x->'correct' = 'true'::jsonb then coalesce(eq.points, 0) else 0 end), 0) into s
    from jsonb_array_elements(d) x left join exam_questions eq on eq.id::text = x->>'id';
  s := least(s, a.max_score); pct := case when a.max_score > 0 then round(100.0 * s / a.max_score, 1) else 0 end;
  select pass_mark, title into pm, t from exams where id = a.exam_id;
  update attempts set detail = d, waiting = w, score = s, percent = pct, passed = pct >= pm where id = a.id;
  if w = 0 and a.waiting > 0 then perform notify_t(a.user_id, 'exam.marked', 'exam_marked', jsonb_build_object('title', coalesce(t, '')), '#exams'); end if;
  return jsonb_build_object('score', s, 'max_score', a.max_score, 'percent', pct, 'passed', pct >= pm, 'waiting', w);
end $$;

insert into public.notification_templates (template, lang, title, body) values
  ('exam_marked', 'en', 'Your exam was marked', '{title}'), ('exam_marked', 'am', 'ፈተናዎ ተመርምሯል', '{title}'), ('exam_marked', 'om', 'Qormaanni kee sirraa''eera', '{title}'), ('exam_marked', 'sw', 'Mtihani wako umesahihishwa', '{title}'),
  ('practice_new', 'en', 'New practice from {name}', '{title}'), ('practice_new', 'am', 'ከ{name} አዲስ መለማመጃ', '{title}'), ('practice_new', 'om', 'Shaakala haaraa {name} irraa', '{title}'), ('practice_new', 'sw', 'Zoezi jipya kutoka kwa {name}', '{title}')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- ---------- Questions in a lesson, and practice from a tutor ----------
create table if not exists public.question_sets (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null references public.profiles on delete cascade,
  lesson_id  uuid unique references public.lessons on delete cascade,
  request_id uuid references public.tutor_requests on delete cascade,
  title      text not null default '' check (length(title) <= 160),
  note       text not null default '' check (length(note) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((lesson_id is null) <> (request_id is null))
);
create index if not exists question_sets_owner on public.question_sets (owner_id);
create index if not exists question_sets_request on public.question_sets (request_id) where request_id is not null;
create table if not exists public.set_questions (
  id          uuid primary key default gen_random_uuid(),
  set_id      uuid not null references public.question_sets on delete cascade,
  position    int  not null default 0,
  kind        text not null default 'choice' check (kind in ('choice', 'number', 'short', 'order', 'match', 'label', 'lab', 'code')),
  question    text not null check (length(question) <= 2000),
  options     jsonb not null default '[]',
  answer      int  not null default 0,
  points      int  not null default 1 check (points between 0 and 100),
  explanation text not null default '' check (length(explanation) <= 1000),
  spec        jsonb not null default '{}'
);
create index if not exists set_questions_set on public.set_questions (set_id, position);
create table if not exists public.set_answers (
  user_id     uuid not null references public.profiles on delete cascade,
  question_id uuid not null references public.set_questions on delete cascade,
  given       jsonb,
  ok          boolean not null default false,
  first_ok    boolean not null default false,   -- right at the first try: what was hard is seen from this
  got         int not null default 0,
  pending     boolean not null default false,
  why         text not null default '',
  note        text not null default '' check (length(note) <= 600),
  tries       int not null default 1,
  answered_at timestamptz not null default now(),
  primary key (user_id, question_id)
);
create index if not exists set_answers_question on public.set_answers (question_id);
alter table public.question_sets enable row level security;
alter table public.set_questions enable row level security;
alter table public.set_answers  enable row level security;

-- who may change a set: the people who may change its lesson, or the tutor of its request
create or replace function public.edits_set(p_set uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from question_sets s where s.id = p_set and (
    (s.lesson_id is not null and staff_of_course(lesson_course(s.lesson_id)))
    or (s.request_id is not null and s.owner_id = auth.uid() and exists (select 1 from tutor_requests r where r.id = s.request_id and r.tutor_id = auth.uid()))))
$$;
create or replace function public.sees_set(p_set uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from question_sets s where s.id = p_set and (
    (s.lesson_id is not null and lesson_open(s.lesson_id)) or (s.request_id is not null and may_see_sessions(s.request_id))))
$$;
drop policy if exists "sets read" on public.question_sets;
create policy "sets read" on public.question_sets for select to authenticated using (public.sees_set(id));
-- the questions hold their answers, so only the people who may change them read the table; everybody else asks question_set()
drop policy if exists "set questions read" on public.set_questions;
create policy "set questions read" on public.set_questions for select to authenticated using (public.edits_set(set_id));
drop policy if exists "set answers read" on public.set_answers;
create policy "set answers read" on public.set_answers for select to authenticated using (user_id = (select auth.uid()) or public.is_guardian_of(user_id)
  or exists (select 1 from public.set_questions q where q.id = question_id and public.edits_set(q.set_id)));
revoke insert, update, delete on public.question_sets, public.set_questions, public.set_answers from anon, authenticated;
revoke select on public.question_sets, public.set_questions, public.set_answers from anon;

-- Saves a set whole. A question sent with its id keeps its answers; a list that is empty takes the set away.
create or replace function public.save_question_set(p_set jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid := nullif(p_set->>'id', '')::uuid; v_lesson uuid := nullif(p_set->>'lesson_id', '')::uuid; v_request uuid := nullif(p_set->>'request_id', '')::uuid;
  keep uuid[] := '{}'; r record; v_q uuid; bad text; rq tutor_requests; fresh boolean := false;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if jsonb_typeof(coalesce(p_questions, '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_questions, '[]'::jsonb)) > 60 then raise exception 'At most 60 questions in one set'; end if;
  if v_id is null and v_lesson is not null then select id into v_id from question_sets where lesson_id = v_lesson; end if;
  if v_id is not null and exists (select 1 from question_sets where id = v_id) then
    if not edits_set(v_id) then raise exception 'You can only change your own questions'; end if;
  elsif v_lesson is not null then
    if not coalesce(staff_of_course(lesson_course(v_lesson)), false) then raise exception 'You can only change your own courses'; end if;
  elsif v_request is not null then
    select * into rq from tutor_requests where id = v_request;
    if rq.id is null or rq.tutor_id is distinct from auth.uid() or rq.status <> 'accepted' then raise exception 'Only the tutor of this student can send practice'; end if;
  else raise exception 'Say which lesson or which student these questions are for'; end if;
  for r in select q.val, q.ord from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality q(val, ord) loop
    bad := question_fault(r.val); if bad is not null then raise exception '%', bad using detail = 'question ' || r.ord; end if;
  end loop;
  if jsonb_array_length(coalesce(p_questions, '[]'::jsonb)) = 0 then delete from question_sets where id = v_id; return null; end if;
  if v_id is null or not exists (select 1 from question_sets where id = v_id) then
    insert into question_sets (id, owner_id, lesson_id, request_id, title, note) values (coalesce(v_id, gen_random_uuid()), auth.uid(), v_lesson, case when v_lesson is null then v_request end, left(coalesce(p_set->>'title', ''), 160), left(coalesce(p_set->>'note', ''), 1000)) returning id into v_id; fresh := true;
  else update question_sets set title = left(coalesce(p_set->>'title', title), 160), note = left(coalesce(p_set->>'note', note), 1000), updated_at = now() where id = v_id; end if;
  for r in select (q.ord - 1)::int pos, q.val v from jsonb_array_elements(p_questions) with ordinality q(val, ord) order by q.ord loop
    v_q := null;
    if coalesce(r.v->>'id', '') ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then select id into v_q from set_questions where set_id = v_id and id = (r.v->>'id')::uuid and id <> all (keep); end if;
    if v_q is null then
      insert into set_questions (set_id, position, kind, question, options, answer, points, explanation, spec)
      values (v_id, r.pos, coalesce(nullif(r.v->>'kind', ''), 'choice'), left(r.v->>'question', 2000), coalesce(r.v->'options', '[]'), coalesce((r.v->>'answer')::int, 0), least(greatest(coalesce((r.v->>'points')::int, 1), 0), 100), left(coalesce(r.v->>'explanation', ''), 1000), coalesce(r.v->'spec', '{}')) returning id into v_q;
    else
      update set_questions set position = r.pos, kind = coalesce(nullif(r.v->>'kind', ''), 'choice'), question = left(r.v->>'question', 2000), options = coalesce(r.v->'options', '[]'), answer = coalesce((r.v->>'answer')::int, 0),
        points = least(greatest(coalesce((r.v->>'points')::int, 1), 0), 100), explanation = left(coalesce(r.v->>'explanation', ''), 1000), spec = coalesce(r.v->'spec', '{}') where id = v_q;
    end if;
    keep := keep || v_q;
  end loop;
  delete from set_questions where set_id = v_id and id <> all (keep);
  if fresh and rq.id is not null then perform notify_t(rq.requester_id, 'tutor.practice', 'practice_new', jsonb_build_object('name', (select full_name from profiles where id = auth.uid()), 'title', coalesce(p_set->>'title', '')), '#my/tutors/practice'); end if;
  return v_id;
end $$;

-- The questions as the person who answers sees them, with their own last answer. The right answer comes only once it was answered right, or after the second try.
create or replace function public.question_set(p_lesson uuid default null, p_set uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s question_sets;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into s from question_sets where (p_set is not null and id = p_set) or (p_set is null and p_lesson is not null and lesson_id = p_lesson);
  if s.id is null or not sees_set(s.id) then return null; end if;
  return jsonb_build_object('id', s.id, 'title', s.title, 'note', s.note, 'lesson_id', s.lesson_id, 'request_id', s.request_id, 'edit', edits_set(s.id), 'created_at', s.created_at,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'kind', q.kind, 'question', q.question, 'options', q.options, 'points', q.points, 'spec', question_public(q.kind, q.spec, q.id::text || auth.uid()::text, true),
        'done', case when a.user_id is not null then jsonb_build_object('given', a.given, 'ok', a.ok, 'got', a.got, 'pending', a.pending, 'why', a.why, 'note', a.note, 'tries', a.tries)
          || case when a.ok or a.tries >= 2 then jsonb_build_object('right', question_right(q.kind, q.answer, q.spec), 'explanation', q.explanation) else '{}'::jsonb end end) order by q.position)
      from set_questions q left join set_answers a on a.question_id = q.id and a.user_id = auth.uid() where q.set_id = s.id), '[]'::jsonb));
end $$;

create or replace function public.answer_question(p_question uuid, p_given jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q set_questions; k jsonb; a set_answers;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into q from set_questions where id = p_question;
  if q.id is null or not sees_set(q.set_id) then raise exception 'Question not found'; end if;
  if length(coalesce(p_given, 'null'::jsonb)::text) > 30000 then raise exception 'This answer is too long'; end if;
  k := mark_question(q.kind, q.answer, q.spec, q.points, p_given, true);
  if k->>'why' = 'none' then return k; end if;   -- nothing was answered: not a try
  insert into set_answers as s (user_id, question_id, given, ok, first_ok, got, pending, why) values (auth.uid(), q.id, p_given, (k->>'ok')::boolean, (k->>'ok')::boolean, (k->>'got')::int, (k->>'pending')::boolean, k->>'why')
  on conflict (user_id, question_id) do update set given = excluded.given, ok = s.ok or excluded.ok, got = greatest(s.got, excluded.got), pending = excluded.pending, why = excluded.why, tries = least(s.tries + 1, 999), answered_at = now()
  returning * into a;
  return k || jsonb_build_object('tries', a.tries) || case when (k->>'ok')::boolean or a.tries >= 2 or (k->>'pending')::boolean then jsonb_build_object('right', question_right(q.kind, q.answer, q.spec), 'explanation', q.explanation) else '{}'::jsonb end;
end $$;

-- The teacher's or tutor's view: who answered what
create or replace function public.question_set_results(p_set uuid) returns table (user_id uuid, name text, question_id uuid, given jsonb, ok boolean, first_ok boolean, got int, pending boolean, note text, tries int, answered_at timestamptz)
language sql stable security definer set search_path = public as $$
  select a.user_id, display_name(a.user_id), a.question_id, a.given, a.ok, a.first_ok, a.got, a.pending, a.note, a.tries, a.answered_at
    from set_answers a join set_questions q on q.id = a.question_id where q.set_id = p_set and edits_set(p_set) order by 2, q.position limit 5000
$$;
create or replace function public.mark_set_answer(p_user uuid, p_question uuid, p_got int, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare q set_questions;
begin
  select * into q from set_questions where id = p_question;
  if q.id is null or not edits_set(q.set_id) then raise exception 'You can only mark your own questions'; end if;
  if p_got is null or p_got < 0 or p_got > q.points then raise exception 'Give from 0 to % marks', q.points; end if;
  update set_answers set got = p_got, ok = p_got = q.points, pending = false, why = case when p_got = q.points then 'right' when p_got > 0 then 'part' else 'wrong' end, note = left(coalesce(p_note, ''), 600) where user_id = p_user and question_id = p_question;
  if not found then raise exception 'Question not found'; end if;
end $$;

revoke execute on function public.exam_paper(uuid), public.mark_attempt(uuid, uuid, int, text), public.edits_set(uuid), public.sees_set(uuid), public.save_question_set(jsonb, jsonb), public.question_set(uuid, uuid), public.answer_question(uuid, jsonb),
  public.question_set_results(uuid), public.mark_set_answer(uuid, uuid, int, text) from public, anon;
grant execute on function public.exam_paper(uuid), public.mark_attempt(uuid, uuid, int, text), public.edits_set(uuid), public.sees_set(uuid), public.save_question_set(jsonb, jsonb), public.question_set(uuid, uuid), public.answer_question(uuid, jsonb),
  public.question_set_results(uuid), public.mark_set_answer(uuid, uuid, int, text) to authenticated, service_role;

notify pgrst, 'reload schema';
