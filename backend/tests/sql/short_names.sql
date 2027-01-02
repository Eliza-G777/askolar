-- The tests before privacy_test.sql were written when every child was shown as first name and initial. That is a choice now
-- (20270215120000_supademy_privacy.sql), so the people in those tests have made it. privacy_test.sql takes this away again.
insert into privacy_choices (user_id, board) select id, 'short' from profiles where role in ('student', 'pending') on conflict do nothing;
create or replace function public.test_short_name() returns trigger language plpgsql security definer set search_path = public as $$
begin insert into privacy_choices (user_id, board) values (new.id, 'short') on conflict do nothing; return new; end $$;
drop trigger if exists test_short_name on public.profiles;
create trigger test_short_name after insert on public.profiles for each row when (new.role in ('student', 'pending')) execute function public.test_short_name();
