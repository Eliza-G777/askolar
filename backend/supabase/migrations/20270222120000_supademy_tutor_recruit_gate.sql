-- Supademy: "Send for checking" also needs the subject check, the sample (or "talk with the team"), and the safety
-- answer -- so the Fayda ID step the team does by hand is never the only check. Safe to run again.
-- Needs 20270220120000_supademy_tutor_recruit.sql and 20270221120000_supademy_tutor_recruit_review.sql.

create or replace function public.submit_tutor_profile() returns void
language plpgsql security definer set search_path = public as $$
declare t tutor_profiles;
begin
  if not is_tutor() then raise exception 'Only tutors can do this'; end if;
  select * into t from tutor_profiles where user_id = auth.uid();
  if t.user_id is null then raise exception 'Write your profile first'; end if;
  if t.status not in ('draft','rejected') then raise exception 'Your profile is already sent'; end if;
  if t.agreed_at is null then raise exception 'Accept the tutor agreement first'; end if;
  if length(trim(t.headline)) < 5 or cardinality(t.subjects) = 0 or length(trim(t.bio)) < 40 or not (t.online or t.in_person) then
    raise exception 'Add a headline, at least one subject, how you teach, and a few sentences about yourself (40 letters or more)';
  end if;
  if not coalesce((t.subject_check->>'passed')::boolean, false) then raise exception 'Pass the subject check first'; end if;
  if t.sample_kind = '' or (t.sample_kind <> 'none' and t.sample_path = '') then raise exception 'Record your sample first, or choose to talk with the team instead'; end if;
  if trim(coalesce(t.safety_answer, '')) = '' then raise exception 'Answer the safety question first'; end if;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set status = 'submitted', submitted_at = now() where user_id = auth.uid();
  perform notify(p.id, 'tutor.submitted', 'A tutor profile is waiting for checking', (select full_name from profiles where id = auth.uid()), '#my/admin/tutors')
    from profiles p where p.role = 'admin';
end $$;
notify pgrst, 'reload schema';
