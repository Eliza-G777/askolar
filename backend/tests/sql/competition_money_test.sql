-- Supademy: sponsors and funders of a competition: who may offer, who sees what, the money's steps, and what it was used for.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if fragment <> '' and position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.fund(u text) returns uuid language sql security definer as $$ select id from public.competition_funds where funder_id = pg_temp.uid(u) order by created_at desc limit 1 $$;
create or replace function pg_temp.told(u text) returns bigint language sql security definer as $$ select count(*) from public.notifications where user_id = pg_temp.uid(u) and kind = 'competition.fund' $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'cm_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['cm_head', 'cm_teacher', 'cm_funder', 'cm_funder2', 'cm_child', 'cm_grown', 'cm_young', 'cm_other']) n;
set session_replication_role = replica;
insert into schools (id, name, slug) values ('00000000-0000-4000-8000-0000000000a7', 'Money Test School', 'money-test-school');
update profiles set role = 'teacher', school_id = '00000000-0000-4000-8000-0000000000a7' where username in ('cm_head', 'cm_teacher');
insert into memberships (user_id, school_id, role, status) values (pg_temp.uid('cm_head'), '00000000-0000-4000-8000-0000000000a7', 'school_admin', 'active'), (pg_temp.uid('cm_teacher'), '00000000-0000-4000-8000-0000000000a7', 'teacher', 'active');
update profiles set role = 'parent' where username in ('cm_funder', 'cm_funder2', 'cm_other');
update profiles set role = 'student', age_band = null where username = 'cm_child';
update profiles set role = 'student', age_band = 'adult' where username = 'cm_grown';
insert into competitions (id, title, kind, visibility, school_id, status, starts_at, ends_at, created_by) values
  ('00000000-0000-4000-8000-0000000000c1', 'Science Cup', 'quiz', 'public', '00000000-0000-4000-8000-0000000000a7', 'published', now() - interval '1 day', now() + interval '9 days', pg_temp.uid('cm_head')),
  ('00000000-0000-4000-8000-0000000000c2', 'Class Cup', 'quiz', 'school', '00000000-0000-4000-8000-0000000000a7', 'published', now() - interval '1 day', now() + interval '9 days', pg_temp.uid('cm_teacher'));
insert into competitions (id, title, kind, visibility, school_id, status, starts_at, ends_at, created_by, previous_id) values
  ('00000000-0000-4000-8000-0000000000c3', 'Science Cup final', 'project', 'public', '00000000-0000-4000-8000-0000000000a7', 'published', now() + interval '10 days', now() + interval '19 days', pg_temp.uid('cm_head'), '00000000-0000-4000-8000-0000000000c1');
set session_replication_role = origin;
set role authenticated;

-- ---------- what is needed ----------
select pg_temp.login('cm_funder');
select pg_temp.refused($$select set_competition_funding('00000000-0000-4000-8000-0000000000c1', true, 20000)$$, 'Only the organizers', 'someone else cannot ask for money in the name of a competition');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Abay Books', 5000)$$, 'not looking for sponsors', 'no offer before the organizers ask');
select pg_temp.login('cm_teacher');
select pg_temp.refused($$select set_competition_funding('00000000-0000-4000-8000-0000000000c2', true, 20000)$$, 'Only a public competition', 'a competition inside one school does not look for sponsors');
select pg_temp.refused($$select set_competition_funding('00000000-0000-4000-8000-0000000000c1', true, 20000)$$, 'Only the organizers', 'a teacher who does not run it cannot either');
select pg_temp.login('cm_head');
select pg_temp.refused($$select set_competition_funding('00000000-0000-4000-8000-0000000000c1', true, 20000, 31)$$, 'at most 30', 'the organizers cannot keep more than 30 in 100');
select set_competition_funding('00000000-0000-4000-8000-0000000000c3', true, 20000, 10, 'Laptops for the winners, and the hall.');   -- asked on the final, kept on the first round
select pg_temp.yes((competition_money('00000000-0000-4000-8000-0000000000c1')->>'goal')::numeric = 20000, 'the goal belongs to the whole competition');

-- ---------- who may offer ----------
select pg_temp.login('cm_child');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Me', 100)$$, 'Only an adult', 'a child cannot offer money');
select pg_temp.login('cm_grown');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Me', 100)$$, 'Only an adult', 'a student account cannot either');
select pg_temp.login('cm_head');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Me', 100)$$, 'You run this', 'the organizer cannot sponsor their own');
select pg_temp.login('cm_funder');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Abay Books', 10)$$, 'from 50 birr', 'a very small amount is refused');
select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Abay Books', 5000, 'prizes', 'For the winners', 'https://abay.example');
select pg_temp.refused($$select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Abay Books', 5000)$$, 'waiting for the organizers', 'one open offer at a time');
select pg_temp.yes(pg_temp.told('cm_head') = 1, 'the organizer is told once');
select pg_temp.refused($$select sent_competition_fund(pg_temp.fund('cm_funder'))$$, 'say yes first', 'nothing is sent before the organizers agree');
select pg_temp.refused($$select answer_competition_fund(pg_temp.fund('cm_funder'), true, 'Telebirr 0911000000')$$, 'Only the organizers', 'a sponsor cannot say yes to themselves');

-- ---------- yes, sent, arrived ----------
select pg_temp.login('cm_teacher');
select pg_temp.refused($$select competition_money_desk('00000000-0000-4000-8000-0000000000c1')$$, 'Only the organizers', 'a teacher who does not run it cannot see the offers');
select pg_temp.login('cm_head');
select pg_temp.refused($$select answer_competition_fund(pg_temp.fund('cm_funder'), true, '')$$, 'where the sponsor should send', 'a yes says where to send the money');
select answer_competition_fund(pg_temp.fund('cm_funder'), true, 'Telebirr 0911000000, Hirut Alemu');
select pg_temp.refused($$select answer_competition_fund(pg_temp.fund('cm_funder'), false)$$, 'already has an answer', 'one answer only');
select pg_temp.refused($$select set_competition_funding('00000000-0000-4000-8000-0000000000c1', true, 20000, 20)$$, 'cannot go up', 'the organizers'' part cannot go up after a yes');
select pg_temp.refused($$select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'prize', 'Laptop', 100)$$, 'more than the money that arrived', 'nothing can be used before it arrives');
select pg_temp.login('cm_other');
select pg_temp.yes(jsonb_array_length(my_competition_funds()) = 0, 'another person sees no offer');
select pg_temp.refused($$select sent_competition_fund(pg_temp.fund('cm_funder'))$$, 'not found', 'and cannot act on it');
select pg_temp.refused($$select * from competition_funds$$, 'permission denied', 'the table itself is closed');
select pg_temp.refused($$select * from competition_spends$$, 'permission denied', 'so is the list of what was used');
select pg_temp.refused($$insert into competition_funding (competition_id, goal) values ('00000000-0000-4000-8000-0000000000c1', 100)$$, 'permission denied', 'and the goal');
select pg_temp.login('cm_funder');
select pg_temp.yes(my_competition_funds()->0->>'pay_to' like 'Telebirr%', 'the sponsor sees where to send it');
select pg_temp.refused($$select sent_competition_fund(pg_temp.fund('cm_funder'), 'telebirr', 'x!')$$, 'only letters and digits', 'a wrong payment number is refused');
select sent_competition_fund(pg_temp.fund('cm_funder'), 'telebirr', 'cx 12ab34');
select pg_temp.refused($$select withdraw_competition_fund(pg_temp.fund('cm_funder'))$$, 'no longer be taken back', 'money that was sent cannot be taken back here');
select pg_temp.refused($$select receive_competition_fund(pg_temp.fund('cm_funder'))$$, 'Only the organizers', 'the sponsor cannot say it arrived');
select pg_temp.login('cm_head');
select pg_temp.yes(competition_money_desk('00000000-0000-4000-8000-0000000000c1')->'funds'->0->>'ref' = 'CX12AB34', 'the organizer sees the payment number');
select receive_competition_fund(pg_temp.fund('cm_funder'), false);
select pg_temp.login('cm_funder'); select pg_temp.yes(my_competition_funds()->0->>'status' = 'accepted', 'when it did not arrive, the sponsor can send it again');
select sent_competition_fund(pg_temp.fund('cm_funder'), 'telebirr', 'CX12AB35');
select pg_temp.login('cm_head'); select receive_competition_fund(pg_temp.fund('cm_funder'));
select pg_temp.yes(competition_money_desk('00000000-0000-4000-8000-0000000000c1')->'funds'->0->>'pay_to' = '', 'the account number is forgotten once the money arrived');

-- ---------- what everyone sees ----------
reset role; set role anon; select pg_temp.login(null);
select pg_temp.yes((competition_money('00000000-0000-4000-8000-0000000000c3')->>'received')::numeric = 5000, 'a visitor sees what arrived');
select pg_temp.yes(competition_money('00000000-0000-4000-8000-0000000000c1')::text !~ '0911|CX12|Alemu', 'and no name of a person, number or payment');
select pg_temp.yes(competition_money('00000000-0000-4000-8000-0000000000c2') is null, 'nothing about a competition inside a school');
select pg_temp.yes(exists (select 1 from jsonb_array_elements(competitions_to_fund()) x where x->>'title' = 'Science Cup'), 'the competition is on the sponsors'' page');
select pg_temp.yes(competition_public('00000000-0000-4000-8000-0000000000c1')->'sponsors'->0->>'name' = 'Abay Books', 'the sponsor is named on the competition''s page');
select pg_temp.refused($$select my_competition_funds()$$, 'permission denied', 'a visitor has no offers');
reset role; set role authenticated;

-- a sponsor who stays unnamed, and one who changes their mind
select pg_temp.login('cm_funder2');
select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Quiet friend', 1000, 'any', '', '', '', false);
select withdraw_competition_fund(pg_temp.fund('cm_funder2'));
select offer_competition_fund('00000000-0000-4000-8000-0000000000c1', 'Quiet friend', 1000, 'any', '', '', '', false);
select pg_temp.login('cm_head');
select answer_competition_fund(pg_temp.fund('cm_funder2'), true, 'Cash at the school office');
select receive_competition_fund(pg_temp.fund('cm_funder2'));   -- cash in the hand: no "sent" needed
select pg_temp.yes(competition_public('00000000-0000-4000-8000-0000000000c1')::text !~ 'Quiet friend', 'an unnamed sponsor stays unnamed');

-- ---------- what it was used for ----------
select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'prize', 'Tablet for first place', 4000);
select pg_temp.refused($$select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'organizer', 'Our work', 700)$$, 'more than the part', 'the organizers keep no more than they said (10 in 100 of 6000)');
select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'organizer', 'Our work', 600);
select pg_temp.refused($$select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'cost', 'Hall', 1401)$$, 'more than the money that arrived', 'nor use more than arrived');
select pg_temp.login('cm_funder');
select pg_temp.yes(jsonb_array_length(my_competition_funds()->0->'spends') = 2, 'the sponsor sees each thing the money was used for');
select pg_temp.refused($$select add_competition_spend('00000000-0000-4000-8000-0000000000c1', 'prize', 'x x', 1)$$, 'Only the organizers', 'and cannot write in it');
select pg_temp.yes(my_data()->'competitions'->'money_you_offered'->0->>'name' = 'Abay Books', 'the sponsor''s download holds the offer');
reset role;
rollback;
select 'ok: sponsors and funders of competitions';
