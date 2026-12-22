-- Askolar 3.2, stage 4 (part 1): visitors cannot call account-only functions; everyone else still can; public tables still read.
\set ON_ERROR_STOP on
reset role;
do $$
declare f text; oid_ regprocedure;
begin
  foreach f in array array['claim_certificates()', 'complete_code_lab(text)', 'finish_signup(text)', 'get_exam_paper(uuid)', 'join_class(text)',
    'mark_notifications_read(uuid[])', 'mark_submission(uuid,numeric,boolean,text)', 'rate(text,text,integer,text)', 'rating_details(text,text)',
    'rating_summary(text,text[])', 'reset_class_code(uuid)', 'resolve_report(uuid,text,text)', 'save_course(jsonb,jsonb,jsonb)', 'save_exam(jsonb,jsonb)',
    'set_age_band(uuid,text)', 'submit_challenge(uuid,text,uuid,text)', 'submit_exam(uuid,jsonb,timestamptz)', 'track_lab(text,text,text,integer,integer)',
    'class_leaderboard(uuid)', 'class_people(uuid)', 'certificate_status(uuid)', 'my_role()',
    'guard_course_lecture()', 'guard_course_section()', 'guard_lecture_question()', 'guard_lesson_lecture()', 'notify_course_announcement()', 'notify_lecture_answer()', 'stamp_announcement()']
  loop
    oid_ := to_regprocedure('public.' || f);
    if oid_ is null then raise exception 'TEST FAILED: % does not exist', f; end if;
    if has_function_privilege('anon', oid_, 'execute') then raise exception 'TEST FAILED: a visitor can still run %', f; end if;
    if f !~ '^(guard_|notify_|stamp_)' and not has_function_privilege('authenticated', oid_, 'execute') then raise exception 'TEST FAILED: signed-in people lost %', f; end if;
  end loop;
  -- what public pages need stays open to visitors
  foreach f in array array['verify_certificate(text)', 'tutor_directory()', 'tutor_page(text)', 'tutor_courses(text)', 'tutor_course_page(uuid)', 'tutor_front(text)',
    'can_view_file(text)', 'competition_public(uuid)', 'competition_list()', 'community_public(uuid)', 'school_stats(uuid)', 'public_cv(text)', 'blog_list(text)']
  loop
    if not has_function_privilege('anon', to_regprocedure('public.' || f), 'execute') then raise exception 'TEST FAILED: visitors lost %', f; end if;
  end loop;
end $$;
-- a visitor can still read the public tables and call a public page function
set role anon;
select count(*) from public.schools; select count(*) from public.news; select count(*) from public.communities; select count(*) from public.competitions; select count(*) from public.school_events;
select public.verify_certificate('NOPE');
reset role;
-- and a visitor is refused when calling an account-only function
set role anon;
do $$ begin
  begin perform public.rating_summary('lab', null); raise exception 'TEST FAILED: visitor ran rating_summary'; exception when insufficient_privilege then null; end;
end $$;
reset role;
-- part 2: no rule calls auth.uid() once per row, and no foreign key lacks an index
do $$ declare n int; begin
  select count(*) into n from pg_policies where schemaname = 'public'
    and replace(coalesce(qual, '') || coalesce(with_check, ''), '( SELECT auth.uid() AS uid)', '') like '%auth.uid()%';
  if n > 0 then raise exception 'TEST FAILED: % rules still call auth.uid() per row (write (select auth.uid()))', n; end if;
  select count(*) into n from pg_policies where schemaname = 'public' and (coalesce(qual, '') || coalesce(with_check, '')) like '%SELECT auth.uid() AS uid%';
  if n < 50 then raise exception 'TEST FAILED: only % rules use (select auth.uid()), the rewrite did not run', n; end if;
  select count(*) into n from pg_constraint c join pg_class t on t.oid = c.conrelid join pg_namespace s on s.oid = t.relnamespace
   where c.contype = 'f' and s.nspname = 'public' and t.relkind = 'r'
     and not exists (select 1 from pg_index i where i.indrelid = c.conrelid and i.indisvalid and i.indpred is null
                     and (string_to_array(i.indkey::text, ' ')::int2[])[1:cardinality(c.conkey)] = c.conkey);
  if n > 0 then raise exception 'TEST FAILED: % foreign keys have no index', n; end if;
end $$;
select 'Hardening tests passed' as result;
