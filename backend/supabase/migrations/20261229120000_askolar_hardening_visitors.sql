-- =====================================================================
-- Askolar 3.2, stage 4 (part 1): visitors can no longer call functions that only make sense after login.
-- New file, safe to run again. It only removes the right to run a function from signed-out visitors ("anon");
-- signed-in people (authenticated) and the server (service_role) keep exactly what they had. No data is touched,
-- no row-level rule is changed. Public pages keep working: the functions they need are not in this list.
-- =====================================================================
do $$
declare f text;
begin
  foreach f in array array[
    -- trigger functions (nobody should call them through the API; later migrations had opened them again)
    'guard_course_lecture()', 'guard_course_section()', 'guard_lecture_question()', 'guard_lesson_lecture()',
    'notify_course_announcement()', 'notify_lecture_answer()', 'stamp_announcement()',
    -- actions that need an account
    'claim_certificates()', 'complete_code_lab(text)', 'finish_signup(text)', 'get_exam_paper(uuid)', 'join_class(text)',
    'mark_notifications_read(uuid[])', 'mark_submission(uuid,numeric,boolean,text)', 'rate(text,text,integer,text)',
    'rating_details(text,text)', 'rating_summary(text,text[])', 'reset_class_code(uuid)', 'resolve_report(uuid,text,text)',
    'save_course(jsonb,jsonb,jsonb)', 'save_exam(jsonb,jsonb)', 'set_age_band(uuid,text)',
    'submit_challenge(uuid,text,uuid,text)', 'submit_exam(uuid,jsonb,timestamptz)', 'track_lab(text,text,text,integer,integer)',
    -- reads that need an account
    'class_leaderboard(uuid)', 'class_people(uuid)', 'certificate_status(uuid)', 'my_role()'
  ] loop
    if to_regprocedure('public.' || f) is not null then
      execute format('revoke execute on function public.%s from public, anon', f);
    end if;
  end loop;
end $$;
notify pgrst, 'reload schema';
