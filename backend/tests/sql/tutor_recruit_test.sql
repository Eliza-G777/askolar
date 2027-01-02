-- Supademy: recruiting tutors. A stranger, another tutor and a parent may not read or touch a sample that is not
-- theirs; only a platform admin and the applicant may; the recording is gone once both a decision and a view
-- happened. Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.sees(p text) returns boolean language sql as $$ select exists (select 1 from storage.objects where bucket_id = 'tutor-samples' and name = p) $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['tr_applicant', 'tr_other_tutor', 'tr_stranger', 'tr_parent', 'tr_admin']) n;
update profiles set role = 'tutor' where username in ('tr_applicant', 'tr_other_tutor');
update profiles set role = 'parent' where username = 'tr_parent';
insert into memberships (user_id, role, status) values (pg_temp.uid('tr_admin'), 'platform_admin', 'active');
insert into tutor_profiles (user_id, status) values (pg_temp.uid('tr_applicant'), 'draft'), (pg_temp.uid('tr_other_tutor'), 'draft');

-- ---------- the applicant starts a sample, then uploads its recording ----------
select pg_temp.login('tr_applicant'); set role authenticated;
select pg_temp.yes(length(recruit_start_sample('video', 'Acme Speech')) = 6, 'a spoken code is given');
select null from set_config('askolar.tutor_ok', '', false); -- a single call's own allowance must not leak to the rest of this test's one transaction
select pg_temp.yes((select sample_consent->>'ai_company' = 'Acme Speech' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'the AI company named in the consent is kept');
insert into storage.objects (bucket_id, name) values ('tutor-samples', pg_temp.uid('tr_applicant') || '/sample.webm');
select recruit_sample_done(pg_temp.uid('tr_applicant') || '/sample.webm');
select null from set_config('askolar.tutor_ok', '', false);
select pg_temp.yes((select sample_path <> '' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'the recording is kept once finished');

-- ---------- a stranger, another tutor and a parent: none of them may read or touch it ----------
select pg_temp.login('tr_stranger'); set role authenticated;
select pg_temp.yes(not pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'a stranger cannot see the recording');
do $$ begin perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('tutor-samples', (select id from public.profiles where username = 'tr_applicant') || '/x.webm') $q$, 'a stranger adding to another folder'); end $$;
do $$ begin perform pg_temp.refused($q$ select recruit_mark_seen((select id from public.profiles where username = 'tr_applicant')) $q$, 'a stranger marking it seen'); end $$;
do $$ begin perform pg_temp.refused($q$ select recruit_decide((select id from public.profiles where username = 'tr_applicant'), 'approved', '') $q$, 'a stranger deciding'); end $$;

select pg_temp.login('tr_other_tutor'); set role authenticated;
select pg_temp.yes(not pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'another tutor cannot see the recording');
do $$ begin perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('tutor-samples', (select id from public.profiles where username = 'tr_applicant') || '/x.webm') $q$, 'another tutor adding to another folder'); end $$;
do $$ begin perform pg_temp.refused($q$ select recruit_decide((select id from public.profiles where username = 'tr_applicant'), 'approved', '') $q$, 'another tutor deciding'); end $$;

select pg_temp.login('tr_parent'); set role authenticated;
select pg_temp.yes(not pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'a parent cannot see the recording');
do $$ begin perform pg_temp.refused($q$ select recruit_decide((select id from public.profiles where username = 'tr_applicant'), 'approved', '') $q$, 'a parent deciding'); end $$;

-- ---------- the applicant may read their own, nobody else's ----------
select pg_temp.login('tr_applicant'); set role authenticated;
select pg_temp.yes(pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'the applicant can see their own recording');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into storage.objects (bucket_id, name) values ('tutor-samples', pg_temp.uid('tr_other_tutor') || '/other.webm');
select pg_temp.login('tr_applicant'); set role authenticated;
select pg_temp.yes(not pg_temp.sees(pg_temp.uid('tr_other_tutor') || '/other.webm'), 'the applicant cannot see somebody else''s recording');
do $$ begin perform pg_temp.refused($q$ select recruit_decide(auth.uid(), 'approved', '') $q$, 'an applicant deciding their own case'); end $$;

-- ---------- a platform admin may read it, decide, and a refusal needs a reason ----------
select pg_temp.login('tr_admin'); set role authenticated;
select pg_temp.yes(pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'a platform admin can see the recording');
do $$ begin perform pg_temp.refused($q$ select recruit_decide((select id from public.profiles where username = 'tr_applicant'), 'refused', '') $q$, 'refusing with no reason'); end $$;
select recruit_decide(pg_temp.uid('tr_applicant'), 'refused', 'The teaching sample did not match the topic asked for.');
select pg_temp.yes((select recruit_decision = 'refused' and recruit_decision_note <> '' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'the decision and its reason are kept');
select pg_temp.yes(pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'the recording stays until it has been opened, even after the decision');
select recruit_mark_seen(pg_temp.uid('tr_applicant'));
select pg_temp.yes(not pg_temp.sees(pg_temp.uid('tr_applicant') || '/sample.webm'), 'the recording is gone once it has been opened after the decision');
select pg_temp.yes((select sample_path = '' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'its address is cleared too');

-- ---------- a refused applicant can ask for a second look; the decision itself does not move ----------
select pg_temp.login('tr_applicant'); set role authenticated;
select recruit_appeal('Please look again: I was given a topic I had never taught before.');
select pg_temp.yes((select recruit_appeal <> '' and recruit_decision = 'refused' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'the appeal is kept and the decision is unchanged');
-- a direct write to the decision is silently put back (like id_checked always was), not an error: check the value, not an exception
update tutor_profiles set recruit_decision = 'approved' where user_id = auth.uid();
select pg_temp.yes((select recruit_decision = 'refused' from tutor_profiles where user_id = pg_temp.uid('tr_applicant')), 'an applicant cannot approve themselves by writing the column directly');

-- ---------- a tutor who chooses the no-recording way is not asked to upload anything ----------
select pg_temp.login('tr_other_tutor'); set role authenticated;
select recruit_start_sample('none', '');
select null from set_config('askolar.tutor_ok', '', false);
select pg_temp.yes((select sample_kind = 'none' and sample_code = '' from tutor_profiles where user_id = pg_temp.uid('tr_other_tutor')), 'no code is asked for the talk-with-the-team way');
do $$ begin perform pg_temp.refused($q$ insert into storage.objects (bucket_id, name) values ('tutor-samples', auth.uid() || '/x.webm') $q$, 'uploading after choosing the no-recording way'); end $$;

rollback;
select 'tutor_recruit: all checks passed' as result;
