-- =====================================================================
-- Supademy: competitions that sponsors and funders can pay for. Safe to run again.
-- Needs 20270202120000_askolar_pay_ways.sql and everything before it.
--
--  • The organizer (a school or the Supademy team) says how much a public competition needs, what the money is for, and
--    which part of it, at most 30 in 100, the organizers keep for their work. Everyone sees this before anyone gives.
--  • An adult with an account (not a student) offers an amount. The organizer says yes and writes where to send it; only that
--    sponsor and the organizers see those details. The sponsor says "I have sent it", and the organizer says it arrived.
--    Then the sponsor's name goes on the competition's page, unless the sponsor asked to stay unnamed.
--  • The organizer writes down what the money was used for: prizes, costs, their own part. Every sponsor whose money arrived sees
--    that list, and everyone sees the totals. More than what arrived, or more than the organizers' part, cannot be written.
--  • Supademy holds no money and moves none. Entering a competition stays free: nobody pays to take part. A winner under 18 still
--    gets a prize through the school or a parent, as before.
-- =====================================================================

create table if not exists public.competition_funding (
  competition_id uuid primary key references public.competitions on delete cascade,   -- the first round
  is_open        boolean not null default true,
  goal           numeric(12,2) not null check (goal between 100 and 10000000),
  share          int not null default 0 check (share between 0 and 30),               -- the organizers' part, in 100
  note           text not null default '' check (length(note) <= 400),                -- what the money is for
  updated_at     timestamptz not null default now()
);
create table if not exists public.competition_funds (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  funder_id      uuid references public.profiles on delete set null,
  name           text not null check (length(trim(name)) between 2 and 80),
  url            text not null default '' check (url = '' or url ~ '^https://[^\s]{4,255}$'),
  logo_url       text not null default '' check (logo_url = '' or logo_url ~ '^https://[^\s]{4,255}$'),
  amount         numeric(12,2) not null check (amount between 50 and 10000000),
  for_what       text not null default 'any' check (for_what in ('any', 'prizes', 'costs')),
  message        text not null default '' check (length(message) <= 500),
  named          boolean not null default true,                                       -- may the name be shown?
  status         text not null default 'offered' check (status in ('offered', 'accepted', 'declined', 'withdrawn', 'sent', 'received')),
  pay_to         text not null default '' check (length(pay_to) <= 300),              -- where to send it; the sponsor and the organizers only
  answer         text not null default '' check (length(answer) <= 300),
  pay_way        text not null default '' check (length(pay_way) <= 20),
  pay_ref        text not null default '' check (length(pay_ref) <= 40),
  created_at     timestamptz not null default clock_timestamp(),
  answered_at    timestamptz,
  sent_at        timestamptz,
  received_at    timestamptz
);
create index if not exists competition_funds_c on public.competition_funds (competition_id, status);
create index if not exists competition_funds_mine on public.competition_funds (funder_id, created_at desc);
create table if not exists public.competition_spends (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  kind           text not null check (kind in ('prize', 'cost', 'organizer')),
  what           text not null check (length(trim(what)) between 2 and 120),
  amount         numeric(12,2) not null check (amount between 1 and 10000000),
  added_by       uuid references public.profiles on delete set null,
  created_at     timestamptz not null default clock_timestamp()
);
create index if not exists competition_spends_c on public.competition_spends (competition_id, created_at);
create index if not exists competition_spends_by on public.competition_spends (added_by);

alter table public.competition_funding enable row level security;
alter table public.competition_funds   enable row level security;
alter table public.competition_spends  enable row level security;
revoke all on public.competition_funding, public.competition_funds, public.competition_spends from anon, authenticated;   -- read and changed only through the functions below
grant all on public.competition_funding, public.competition_funds, public.competition_spends to service_role;

-- ---------- Small helpers ----------
create or replace function public.competition_received(p_root uuid) returns numeric
language sql stable security definer set search_path = public as $$ select coalesce(sum(amount), 0) from competition_funds where competition_id = p_root and status = 'received' $$;

create or replace function public.tell_organizers(p_comp uuid, p_kind text, p_title text, p_body text, p_link text) returns void
language plpgsql security definer set search_path = public as $$
declare c competitions; who uuid;
begin
  select * into c from competitions where id = p_comp;
  for who in select distinct x from (select c.created_by x union select m.user_id from memberships m where m.school_id = c.school_id and m.status = 'active' and m.role = 'school_admin') q where x is not null and x is distinct from auth.uid() loop
    perform notify(who, p_kind, p_title, p_body, p_link);
  end loop;
end $$;

-- ---------- The organizer: what is needed ----------
create or replace function public.set_competition_funding(p_comp uuid, p_open boolean, p_goal numeric, p_share int default 0, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); c competitions; was competition_funding;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from competitions where id = root;
  if c.id is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  if c.visibility <> 'public' then raise exception 'Only a public competition can look for sponsors'; end if;
  if p_goal is null or p_goal < 100 or p_goal > 10000000 then raise exception 'Write how much is needed, from 100 birr'; end if;
  if coalesce(p_share, 0) not between 0 and 30 then raise exception 'The organizers can keep at most 30 in 100'; end if;
  select * into was from competition_funding where competition_id = root for update;
  if was.competition_id is not null and coalesce(p_share, 0) > was.share and exists (select 1 from competition_funds where competition_id = root and status in ('accepted', 'sent', 'received')) then
    raise exception 'Sponsors have already agreed, so the organizers'' part cannot go up'; end if;
  insert into competition_funding (competition_id, is_open, goal, share, note) values (root, coalesce(p_open, true), p_goal, coalesce(p_share, 0), left(trim(coalesce(p_note, '')), 400))
    on conflict (competition_id) do update set is_open = excluded.is_open, goal = excluded.goal, share = excluded.share, note = excluded.note, updated_at = now();
  perform audit('competition.funding', 'competition', root::text, jsonb_build_object('goal', p_goal, 'share', coalesce(p_share, 0), 'open', coalesce(p_open, true)), c.school_id);
end $$;

-- ---------- The sponsor: offer, take back, sent ----------
create or replace function public.offer_competition_fund(p_comp uuid, p_name text, p_amount numeric, p_for text default 'any', p_message text default '', p_url text default '', p_logo text default '', p_named boolean default true) returns uuid
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); c competitions; me profiles; nm text := left(trim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), 80); got uuid;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into me from profiles where id = auth.uid();
  if me.id is null or me.role in ('student', 'pending') or public.is_minor(me.id) then raise exception 'Only an adult with their own account can sponsor a competition'; end if;
  select * into c from competitions where id = root;
  if c.id is null or c.status <> 'published' or c.visibility <> 'public' then raise exception 'This competition is not open'; end if;
  if not exists (select 1 from competition_funding where competition_id = root and is_open) then raise exception 'This competition is not looking for sponsors now'; end if;
  if c.created_by = auth.uid() or (c.school_id is not null and public.has_school_role(c.school_id, array['school_admin']) and me.school_id = c.school_id) then raise exception 'You run this competition, so you cannot sponsor it here'; end if;
  if length(nm) < 2 then raise exception 'Write the name of the sponsor'; end if;
  if p_amount is null or p_amount < 50 or p_amount > 10000000 then raise exception 'Write an amount from 50 birr'; end if;
  perform pg_advisory_xact_lock(hashtext('fund-' || auth.uid()::text));
  if exists (select 1 from competition_funds where competition_id = root and funder_id = auth.uid() and status = 'offered') then raise exception 'Your offer is waiting for the organizers'' answer'; end if;
  if (select count(*) from competition_funds where funder_id = auth.uid() and created_at > now() - interval '1 day') >= 10 then raise exception 'That is many offers in one day. Try again tomorrow.'; end if;
  insert into competition_funds (competition_id, funder_id, name, url, logo_url, amount, for_what, message, named)
    values (root, auth.uid(), nm, trim(coalesce(p_url, '')), trim(coalesce(p_logo, '')), p_amount, coalesce(nullif(p_for, ''), 'any'), left(trim(coalesce(p_message, '')), 500), coalesce(p_named, true)) returning id into got;
  perform tell_organizers(root, 'competition.fund', 'A sponsor offers money for your competition', c.title, '#my/challenges/organize/' || root || '/money');
  return got;
end $$;

create or replace function public.withdraw_competition_fund(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds;
begin
  select * into f from competition_funds where id = p_id and funder_id = auth.uid() for update;
  if f.id is null then raise exception 'This offer was not found'; end if;
  if f.status not in ('offered', 'accepted') then raise exception 'This offer can no longer be taken back'; end if;
  update competition_funds set status = 'withdrawn', pay_to = '' where id = p_id;
  perform tell_organizers(f.competition_id, 'competition.fund', 'A sponsor took an offer back', f.name, '#my/challenges/organize/' || f.competition_id || '/money');
end $$;

create or replace function public.sent_competition_fund(p_id uuid, p_way text default '', p_ref text default '') returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; ref text := upper(regexp_replace(coalesce(p_ref, ''), '\s', '', 'g'));
begin
  select * into f from competition_funds where id = p_id and funder_id = auth.uid() for update;
  if f.id is null then raise exception 'This offer was not found'; end if;
  if f.status <> 'accepted' then raise exception 'The organizers have to say yes first'; end if;
  if ref <> '' and ref !~ '^[A-Z0-9/-]{4,40}$' then raise exception 'Check the payment number. It has only letters and digits.'; end if;
  if coalesce(p_way, '') not in ('', 'telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash') then raise exception 'Choose how you sent it'; end if;
  update competition_funds set status = 'sent', pay_way = coalesce(p_way, ''), pay_ref = ref, sent_at = now() where id = p_id;
  perform tell_organizers(f.competition_id, 'competition.fund', 'A sponsor says the money is sent', f.name, '#my/challenges/organize/' || f.competition_id || '/money');
end $$;

-- ---------- The organizer: yes or no, and did it arrive ----------
create or replace function public.answer_competition_fund(p_id uuid, p_yes boolean, p_pay_to text default '', p_answer text default '') returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; c competitions;
begin
  select * into f from competition_funds where id = p_id for update;
  if f.id is null or not public.organizes_competition(f.competition_id) then raise exception 'Only the organizers can do this'; end if;
  if f.funder_id = auth.uid() then raise exception 'You cannot answer your own offer'; end if;
  if f.status <> 'offered' then raise exception 'This offer already has an answer'; end if;
  if p_yes and length(trim(coalesce(p_pay_to, ''))) < 5 then raise exception 'Write where the sponsor should send the money'; end if;
  select * into c from competitions where id = f.competition_id;
  update competition_funds set status = case when p_yes then 'accepted' else 'declined' end, pay_to = case when p_yes then left(trim(p_pay_to), 300) else '' end, answer = left(trim(coalesce(p_answer, '')), 300), answered_at = now() where id = p_id;
  if f.funder_id is not null then perform notify(f.funder_id, 'competition.fund', case when p_yes then 'The organizers said yes to your offer' else 'The organizers said no to your offer' end, c.title, '#my/challenges/sponsor'); end if;
  perform audit('competition.fund.answer', 'competition', f.competition_id::text, jsonb_build_object('yes', p_yes, 'amount', f.amount), c.school_id);
end $$;

create or replace function public.receive_competition_fund(p_id uuid, p_arrived boolean default true) returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; c competitions;
begin
  select * into f from competition_funds where id = p_id for update;
  if f.id is null or not public.organizes_competition(f.competition_id) then raise exception 'Only the organizers can do this'; end if;
  if f.funder_id = auth.uid() then raise exception 'You cannot answer your own offer'; end if;
  if f.status <> 'sent' and not (f.status = 'accepted' and p_arrived) then raise exception 'The sponsor has not sent this money yet'; end if;
  select * into c from competitions where id = f.competition_id;
  if p_arrived then
    update competition_funds set status = 'received', received_at = now(), pay_to = '' where id = p_id;   -- the account number is no longer needed
    if f.named and not exists (select 1 from competition_sponsors s where s.competition_id = f.competition_id and lower(s.name) = lower(f.name)) then
      insert into competition_sponsors (competition_id, position, name, url, logo_url) values (f.competition_id, coalesce((select max(position) + 1 from competition_sponsors where competition_id = f.competition_id), 0), f.name, f.url, f.logo_url);
    end if;
  else update competition_funds set status = 'accepted', pay_ref = '', sent_at = null where id = p_id; end if;
  if f.funder_id is not null then perform notify(f.funder_id, 'competition.fund', case when p_arrived then 'Your money arrived. Thank you!' else 'The organizers did not find your payment' end, c.title, '#my/challenges/sponsor'); end if;
  perform audit('competition.fund.received', 'competition', f.competition_id::text, jsonb_build_object('arrived', p_arrived, 'amount', f.amount), c.school_id);
end $$;

-- ---------- What the money was used for ----------
create or replace function public.add_competition_spend(p_comp uuid, p_kind text, p_what text, p_amount numeric) returns uuid
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); got uuid; inn numeric; used numeric; own numeric; part int;
begin
  if auth.uid() is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  if coalesce(p_kind, '') not in ('prize', 'cost', 'organizer') then raise exception 'Choose what the money was used for'; end if;
  if length(trim(coalesce(p_what, ''))) < 2 then raise exception 'Write what the money was used for'; end if;
  if p_amount is null or p_amount < 1 then raise exception 'Write the amount in birr'; end if;
  perform pg_advisory_xact_lock(hashtext('spend-' || root::text));
  inn := public.competition_received(root);
  select coalesce(sum(amount), 0), coalesce(sum(amount) filter (where kind = 'organizer'), 0) into used, own from competition_spends where competition_id = root;
  if used + p_amount > inn then raise exception 'That is more than the money that arrived'; end if;
  select share into part from competition_funding where competition_id = root;
  if p_kind = 'organizer' and own + p_amount > inn * coalesce(part, 0) / 100 then raise exception 'That is more than the part the organizers said they keep'; end if;
  insert into competition_spends (competition_id, kind, what, amount, added_by) values (root, p_kind, left(trim(p_what), 120), p_amount, auth.uid()) returning id into got;
  perform audit('competition.spend', 'competition', root::text, jsonb_build_object('kind', p_kind, 'amount', p_amount), (select school_id from competitions where id = root));
  return got;
end $$;

create or replace function public.remove_competition_spend(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare s competition_spends;
begin
  select * into s from competition_spends where id = p_id;
  if s.id is null or not public.organizes_competition(s.competition_id) then raise exception 'Only the organizers can do this'; end if;
  delete from competition_spends where id = p_id;
  perform audit('competition.spend.removed', 'competition', s.competition_id::text, jsonb_build_object('kind', s.kind, 'amount', s.amount), (select school_id from competitions where id = s.competition_id));
end $$;

-- ---------- What each person sees ----------
-- the totals: for everyone who may see the competition
create or replace function public.competition_money(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); g competition_funding; c competitions;
begin
  if not coalesce(public.competition_visible(p_comp), false) then return null; end if;
  select * into g from competition_funding where competition_id = root;
  if g.competition_id is null then return null; end if;
  select * into c from competitions where id = root;
  return jsonb_build_object('id', root, 'open', g.is_open and c.status = 'published' and c.visibility = 'public', 'goal', g.goal, 'share', g.share, 'note', g.note,
    'received', public.competition_received(root), 'promised', (select coalesce(sum(amount), 0) from competition_funds where competition_id = root and status in ('accepted', 'sent')),
    'sponsors', (select count(*) from competition_funds where competition_id = root and status = 'received'),
    'used', (select jsonb_build_object('prize', coalesce(sum(amount) filter (where kind = 'prize'), 0), 'cost', coalesce(sum(amount) filter (where kind = 'cost'), 0), 'organizer', coalesce(sum(amount) filter (where kind = 'organizer'), 0)) from competition_spends where competition_id = root));
end $$;

-- the organizers' desk: every offer and every line of what was used
create or replace function public.competition_money_desk(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp);
begin
  if auth.uid() is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  return jsonb_build_object('money', public.competition_money(root),
    'funds', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'by', coalesce(p.full_name, ''), 'url', f.url, 'amount', f.amount, 'for_what', f.for_what, 'message', f.message, 'named', f.named, 'status', f.status,
        'pay_to', f.pay_to, 'answer', f.answer, 'way', f.pay_way, 'ref', f.pay_ref, 'mine', f.funder_id = auth.uid(), 'created_at', f.created_at, 'sent_at', f.sent_at, 'received_at', f.received_at) order by f.created_at desc)
      from competition_funds f left join profiles p on p.id = f.funder_id where f.competition_id = root and f.status <> 'withdrawn'), '[]'::jsonb),
    'spends', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'kind', s.kind, 'what', s.what, 'amount', s.amount, 'created_at', s.created_at) order by s.created_at) from competition_spends s where s.competition_id = root), '[]'::jsonb));
end $$;

-- the sponsor's own page: each offer, where to send it, and what the money was used for once it arrived
create or replace function public.my_competition_funds() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'competition_id', f.competition_id, 'title', c.title, 'host', coalesce(s.name, 'Supademy'), 'name', f.name, 'amount', f.amount, 'for_what', f.for_what, 'status', f.status,
      'pay_to', f.pay_to, 'answer', f.answer, 'way', f.pay_way, 'ref', f.pay_ref, 'created_at', f.created_at, 'received_at', f.received_at, 'results_at', c.results_at,
      'entrants', (select count(*) from competition_entries e where e.competition_id = c.id), 'schools', (select count(distinct e.school_id) from competition_entries e where e.competition_id = c.id),
      'money', case when f.status = 'received' then public.competition_money(c.id) end,
      'spends', case when f.status = 'received' then coalesce((select jsonb_agg(jsonb_build_object('kind', x.kind, 'what', x.what, 'amount', x.amount, 'created_at', x.created_at) order by x.created_at) from competition_spends x where x.competition_id = c.id), '[]'::jsonb) else '[]'::jsonb end)
    order by f.created_at desc), '[]'::jsonb)
  from (select * from competition_funds where funder_id = auth.uid() order by created_at desc limit 200) f join competitions c on c.id = f.competition_id left join schools s on s.id = c.school_id
$$;

-- competitions that look for sponsors, for the "Sponsor a competition" page
create or replace function public.competitions_to_fund(p_limit int default 30) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.j order by x.ends_at), '[]'::jsonb) from (
    select c.ends_at, jsonb_build_object('id', c.id, 'title', c.title, 'subject', c.subject, 'summary', c.summary, 'color', c.color, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'host', coalesce(s.name, 'Supademy'), 'host_slug', coalesce(s.slug, ''),
      'goal', g.goal, 'share', g.share, 'note', g.note, 'received', public.competition_received(c.id), 'entrants', (select count(*) from competition_entries e where e.competition_id = c.id)) j
    from competition_funding g join competitions c on c.id = g.competition_id left join schools s on s.id = c.school_id
    where g.is_open and c.status = 'published' and c.visibility = 'public' and c.results_at is null
    order by c.ends_at limit greatest(1, least(coalesce(p_limit, 30), 60))) x
$$;

revoke execute on function public.competition_received(uuid), public.tell_organizers(uuid, text, text, text, text), public.set_competition_funding(uuid, boolean, numeric, int, text),
  public.offer_competition_fund(uuid, text, numeric, text, text, text, text, boolean), public.withdraw_competition_fund(uuid), public.sent_competition_fund(uuid, text, text), public.answer_competition_fund(uuid, boolean, text, text),
  public.receive_competition_fund(uuid, boolean), public.add_competition_spend(uuid, text, text, numeric), public.remove_competition_spend(uuid), public.competition_money(uuid), public.competition_money_desk(uuid), public.my_competition_funds(), public.competitions_to_fund(int) from public, anon, authenticated;
grant execute on function public.set_competition_funding(uuid, boolean, numeric, int, text), public.offer_competition_fund(uuid, text, numeric, text, text, text, text, boolean), public.withdraw_competition_fund(uuid), public.sent_competition_fund(uuid, text, text),
  public.answer_competition_fund(uuid, boolean, text, text), public.receive_competition_fund(uuid, boolean), public.add_competition_spend(uuid, text, text, numeric), public.remove_competition_spend(uuid), public.competition_money_desk(uuid), public.my_competition_funds() to authenticated;
grant execute on function public.competition_money(uuid), public.competitions_to_fund(int) to anon, authenticated;

-- "Download my data" also holds what a person offered as a sponsor
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''competitions'', jsonb_build_object(';
begin
  if position('money_you_offered' in d) > 0 then return; end if;
  if position(mark in d) = 0 then raise exception 'my_data() has changed: add competition_funds to it by hand'; end if;
  execute replace(d, mark, mark || $new$
      'money_you_offered', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'name', f.name, 'amount', f.amount, 'message', f.message, 'status', f.status, 'way', f.pay_way, 'payment_number', f.pay_ref, 'made', f.created_at) order by f.created_at)
        from competition_funds f join competitions c on c.id = f.competition_id where f.funder_id = me.id), '[]'::jsonb),$new$);
end $patch$;
notify pgrst, 'reload schema';
