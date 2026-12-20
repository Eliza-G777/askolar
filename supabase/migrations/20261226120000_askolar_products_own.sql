-- =====================================================================
-- Askolar 3.2, stage 1: Tutors and Compete are products of their own
--  The products a person chose ("interests") now include "tutors" and "challenges" (Compete),
--  and the order is kept: the first product is the one the person came for (for example the
--  front door they signed up from). Until now the database folded both into "explore" and
--  sorted the list, which lost the order.
-- Safe to run more than once. Changes no rows; nobody's saved choice is rewritten. A choice saved before
-- this update (it contains "explore" and neither new product) is read by the site as "Explore, Tutors and Compete".
-- =====================================================================

create or replace function public.set_interests(p_list text[]) returns text[]
language plpgsql security definer set search_path = public as $$
declare v text[];
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  -- the seven choices, once each, in the order given; the old name "community" means Explore
  select coalesce(array_agg(y order by first_pos), '{}') into v from (
    select y, min(pos) as first_pos from (
      select case when x = 'community' then 'explore' else x end as y, pos
        from unnest(coalesce(p_list, '{}'::text[])) with ordinality as t(x, pos)) a
     where y in ('academy', 'studio', 'create', 'explore', 'school', 'tutors', 'challenges')
     group by y) b;
  update profiles set interests = v where id = auth.uid();
  return v;
end $$;
revoke execute on function public.set_interests(text[]) from public, anon;
grant execute on function public.set_interests(text[]) to authenticated, service_role;
