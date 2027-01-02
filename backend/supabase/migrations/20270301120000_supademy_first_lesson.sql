-- Supademy: first lesson. A tutor can write what they offer a new family trying them for the first time (a
-- short, cheaper or free first lesson); it shows wherever the tutor's card and page already show (to_jsonb
-- picks up the new column with no change there). After the first request ever made between a family and a
-- tutor is marked finished, the family is asked once: "Go on with this tutor?" Safe to run again.

alter table public.tutor_profiles add column if not exists trial_offer text not null default '';
alter table public.tutor_profiles drop constraint if exists tutor_profiles_trial_offer_check;
alter table public.tutor_profiles add constraint tutor_profiles_trial_offer_check check (length(trial_offer) <= 160);

alter table public.tutor_requests add column if not exists first_lesson boolean not null default false;
alter table public.tutor_requests add column if not exists continue_choice text;
alter table public.tutor_requests drop constraint if exists tutor_requests_continue_choice_check;
alter table public.tutor_requests add constraint tutor_requests_continue_choice_check check (continue_choice is null or continue_choice in ('yes', 'no'));

create or replace function public.tutor_request_mark_first() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.first_lesson := not exists (select 1 from tutor_requests where tutor_id = new.tutor_id and requester_id = new.requester_id);
  return new;
end $$;
drop trigger if exists tutor_requests_mark_first on public.tutor_requests;
create trigger tutor_requests_mark_first before insert on public.tutor_requests for each row execute function public.tutor_request_mark_first();

create or replace function public.set_continue_choice(p_id uuid, p_choice text) returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_choice not in ('yes', 'no') then raise exception 'Choose yes or no'; end if;
  select * into r from tutor_requests where id = p_id for update;
  if r.id is null then raise exception 'Request not found'; end if;
  if not (r.requester_id = (select auth.uid()) or (public.is_guardian_of(r.requester_id) and not public.is_minor((select auth.uid())))) then
    raise exception 'Request not found';
  end if;
  if not r.first_lesson or r.status <> 'completed' then raise exception 'Not available for this request'; end if;
  if r.continue_choice is not null then raise exception 'You already answered this'; end if;
  update tutor_requests set continue_choice = p_choice where id = p_id;
end $$;
revoke execute on function public.set_continue_choice(uuid, text) from public, anon;
grant execute on function public.set_continue_choice(uuid, text) to authenticated;

notify pgrst, 'reload schema';
