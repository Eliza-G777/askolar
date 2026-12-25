-- =====================================================================
-- Askolar 2.0: tutors show a price per hour (in birr), so families can compare tutors.
-- Information only: families and tutors agree the price; Askolar takes no payments yet.
-- Safe to run more than once.
-- =====================================================================
alter table public.tutor_profiles add column if not exists hour_rate int;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_hour_rate') then
    alter table public.tutor_profiles add constraint tutor_profiles_hour_rate check (hour_rate is null or hour_rate between 0 and 100000);
  end if;
end $$;
notify pgrst, 'reload schema';
