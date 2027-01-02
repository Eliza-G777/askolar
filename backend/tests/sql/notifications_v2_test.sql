-- Askolar 3.4 (Phase 1, part c): notifications in the reader's language, per-kind settings, device tokens, the push outbox, send-to-my-computer.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused_with(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}' from unnest(array['nv_a', 'nv_b', 'nv_t']) n;
update profiles set role = 'teacher' where username = 'nv_t';
create temp table ids (k text, v text);
grant all on ids to public;

-- a. the language
select pg_temp.login('nv_a'); set role authenticated;
select public.set_my_language('am');
do $$ begin if (select lang from public.profiles where username = 'nv_a') <> 'am' then raise exception 'TEST FAILED: the language was not saved'; end if; end $$;
select pg_temp.refused_with($q$select public.set_my_language('xx')$q$, 'choose', 'a made-up language');
select pg_temp.refused_with($q$select public.set_my_language(null)$q$, 'choose', 'no language');
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  begin perform public.set_my_language('en'); raise exception 'SECURITY TEST FAILED: a visitor set a language'; exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ begin
  begin update public.profiles set lang = 'fr' where username = 'nv_b'; raise exception 'TEST FAILED: a made-up language was stored';
  exception when check_violation then null; end;
end $$;

-- b. templates: written once, shown in the reader's language
do $$ begin
  if public.render_text('Hello {name}, {n} left', '{"name":"Liya","n":3}') <> 'Hello Liya, 3 left' then raise exception 'TEST FAILED: render_text'; end if;
  if public.render_text('Keep {missing}', '{}') <> 'Keep {missing}' then raise exception 'TEST FAILED: render_text changed an unknown value'; end if;
end $$;
insert into public.notification_templates (template, lang, title, body) values ('only_en', 'en', 'English only', 'Body {x}') on conflict (template, lang) do nothing;
select public.notify_t((select id from public.profiles where username = 'nv_a'), 'assignment.marked', 'assignment_marked', '{"title":"Algebra"}', '#assignment-1');
select public.notify_t((select id from public.profiles where username = 'nv_b'), 'assignment.marked', 'assignment_marked', '{"title":"Geometry"}', '');
select public.notify_t((select id from public.profiles where username = 'nv_b'), 'assignment.marked', 'only_en', '{"x":"y"}', '');
do $$ begin
  begin perform public.notify_t((select id from public.profiles where username = 'nv_a'), 'assignment.marked', 'no_such_template', '{}', ''); raise exception 'TEST FAILED: an unknown template was accepted';
  exception when others then if position('no english text' in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: wrong refusal: %', sqlerrm; end if; end;
  -- the text stored for old apps is English
  if (select title from public.notifications where user_id = (select id from public.profiles where username = 'nv_a') and template = 'assignment_marked') <> 'Your assignment was marked' then raise exception 'TEST FAILED: stored title is not English'; end if;
end $$;
-- the reader sees their own language
select pg_temp.login('nv_a'); set role authenticated;
do $$ declare t text; b text; begin
  select title, body into t, b from public.my_notifications(10);
  if t <> 'የክፍል ሥራዎ ተመርምሯል' or b <> 'Algebra' then raise exception 'TEST FAILED: Amharic reader got "%" / "%"', t, b; end if;
  if (select count(*) from public.my_notifications(10)) <> 1 then raise exception 'SECURITY TEST FAILED: my_notifications shows other people''s'; end if;
end $$;
select public.set_my_language('om');
do $$ begin if (select title from public.my_notifications(10)) <> 'Hojiin kee sirraa''eera' then raise exception 'TEST FAILED: Afaan Oromoo reader'; end if; end $$;
select public.set_my_language('en');
do $$ begin if (select title from public.my_notifications(10)) <> 'Your assignment was marked' then raise exception 'TEST FAILED: English reader'; end if; end $$;
reset role; select pg_temp.login('nv_b'); set role authenticated;
-- no Amharic text for this template: fall back to English; nobody set a language: English
do $$ begin
  if not exists (select 1 from public.my_notifications(10) where title = 'English only' and body = 'Body y') then raise exception 'TEST FAILED: no fallback to English'; end if;
  if not exists (select 1 from public.my_notifications(10) where title = 'Your assignment was marked' and body = 'Geometry') then raise exception 'TEST FAILED: a reader with no language did not get English'; end if;
end $$;
select public.set_my_language('am');
do $$ begin if not exists (select 1 from public.my_notifications(10) where title = 'English only') then raise exception 'TEST FAILED: Amharic reader lost a template that has only English'; end if; end $$;
-- the plain functions are not for clients
select pg_temp.refused_with($q$select public.notify_t(auth.uid(), 'x.y', 'assignment_marked', '{}', '')$q$, 'permission', 'a person writing a notification');
select pg_temp.refused_with($q$select * from public.render_notification(gen_random_uuid())$q$, 'permission', 'a person calling the push renderer');
select pg_temp.refused_with($q$insert into public.notifications (user_id, kind, title) values (auth.uid(), 'x.y', 'Hi')$q$, 'permission', 'a person inserting a notification');
select pg_temp.refused_with($q$insert into public.notification_templates (template, lang, title) values ('evil', 'en', 'x')$q$, 'permission', 'a person writing a template');
select pg_temp.refused_with($q$update public.notification_templates set title = 'x'$q$, 'permission', 'a person editing a template');
reset role;
-- the push renderer (service role) returns the reader's language
do $$ declare t text; begin
  select title into t from public.render_notification((select id from public.notifications where user_id = (select id from public.profiles where username = 'nv_a') and template = 'assignment_marked'));
  if t <> 'Your assignment was marked' then raise exception 'TEST FAILED: render_notification (English reader) gave %', t; end if;
  select title into t from public.render_notification((select id from public.notifications where user_id = (select id from public.profiles where username = 'nv_b') and template = 'assignment_marked'));
  if t <> 'የክፍል ሥራዎ ተመርምሯል' then raise exception 'TEST FAILED: render_notification (Amharic reader) gave %', t; end if;
end $$;

-- c. a marked assignment now uses the template
insert into public.courses (title, created_by) values ('NV course', (select id from public.profiles where username = 'nv_t'));
insert into public.assignments (course_id, title) select id, 'NV homework' from public.courses where title = 'NV course';
insert into public.submissions (assignment_id, user_id, answer) select a.id, (select id from public.profiles where username = 'nv_a'), 'x' from public.assignments a where a.title = 'NV homework';
select pg_temp.login('nv_t');   -- only staff can mark (the guard resets the grade otherwise)
update public.submissions set grade = 8 where assignment_id = (select id from public.assignments where title = 'NV homework');
do $$ begin
  if not exists (select 1 from public.notifications n where n.user_id = (select id from public.profiles where username = 'nv_a') and n.template = 'assignment_marked' and n.params->>'title' = 'NV homework' and n.kind = 'assignment.marked') then
    raise exception 'TEST FAILED: marking an assignment did not write a templated notification';
  end if;
end $$;

-- d. settings per kind of notification
do $$ begin
  if public.notification_group('assignment.marked') <> 'school' or public.notification_group('tutor.request') <> 'tutors' or public.notification_group('competition.won') <> 'compete'
     or public.notification_group('family.link') <> 'family' or public.notification_group('payment.paid') <> 'system' or public.notification_group('handoff.computer') <> 'system'
     or public.notification_group('tutor.course.guardian') <> 'system' or public.notification_group('community.joined') <> 'school' or public.notification_group('classroom.started') <> 'school'
     or public.notification_group('account.approved') <> 'system' or public.notification_group('school.ready') <> 'system' or public.notification_group('lecture.answer') <> 'school' then
    raise exception 'TEST FAILED: notification_group';
  end if;
end $$;
select pg_temp.login('nv_a'); set role authenticated;
insert into public.notification_prefs (user_id, grp, in_app, push) values ((select id from public.profiles where username = 'nv_a'), 'school', false, true);
select pg_temp.refused_with($q$insert into public.notification_prefs (user_id, grp) values (auth.uid(), 'system')$q$, 'check', 'turning off the system group');
select pg_temp.refused_with($q$insert into public.notification_prefs (user_id, grp) values ((select id from public.profiles where username = 'nv_b'), 'compete')$q$, 'row-level', 'setting another person''s preferences');
reset role;
do $$ declare n0 int; begin
  select count(*) into n0 from public.notifications where user_id = (select id from public.profiles where username = 'nv_a');
  perform public.notify((select id from public.profiles where username = 'nv_a'), 'assignment.marked', 'Plain school note', '', '');
  perform public.notify_t((select id from public.profiles where username = 'nv_a'), 'assignment.marked', 'assignment_marked', '{"title":"Muted"}', '');
  if (select count(*) from public.notifications where user_id = (select id from public.profiles where username = 'nv_a')) <> n0 then raise exception 'TEST FAILED: a school notification arrived although this person turned them off'; end if;
  perform public.notify((select id from public.profiles where username = 'nv_a'), 'competition.entered', 'A competition note', '', '');
  perform public.notify((select id from public.profiles where username = 'nv_a'), 'payment.paid', 'A payment note', '', '');
  if (select count(*) from public.notifications where user_id = (select id from public.profiles where username = 'nv_a')) <> n0 + 2 then raise exception 'TEST FAILED: other kinds were blocked by the school setting'; end if;
end $$;
select pg_temp.login('nv_b'); set role authenticated;
do $$ begin if exists (select 1 from public.notification_prefs) then raise exception 'SECURITY TEST FAILED: someone sees another person''s notification settings'; end if; end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin if (select count(*) from public.notification_prefs) <> 0 then raise exception 'SECURITY TEST FAILED: a visitor reads notification settings'; end if; end $$;
reset role;

-- e. phones for push
select pg_temp.login('nv_a'); set role authenticated;
select public.register_device('android', 'token-aaaaaaaaaaaaaaaaaaaaaaaa');
do $$ begin if (select count(*) from public.device_tokens) <> 1 then raise exception 'TEST FAILED: the phone was not registered'; end if; end $$;
select pg_temp.refused_with($q$select public.register_device('android', 'short')$q$, 'check', 'a too-short token');
select pg_temp.refused_with($q$select public.register_device('windows', 'token-bbbbbbbbbbbbbbbbbbbbbbbb')$q$, 'check', 'an unknown platform');
select pg_temp.refused_with($q$insert into public.device_tokens (user_id, platform, token) values (auth.uid(), 'ios', 'token-cccccccccccccccccccccccc')$q$, 'permission', 'writing a token directly');
reset role; select pg_temp.login('nv_b'); set role authenticated;
do $$ begin if exists (select 1 from public.device_tokens) then raise exception 'SECURITY TEST FAILED: another person sees a phone token'; end if; end $$;
-- the same phone signs in as someone else: the token moves, the first person can no longer be pushed to
select public.register_device('android', 'token-aaaaaaaaaaaaaaaaaaaaaaaa');
do $$ begin if (select count(*) from public.device_tokens) <> 1 then raise exception 'TEST FAILED: the token did not move to the new person'; end if; end $$;
reset role; select pg_temp.login('nv_a'); set role authenticated;
do $$ begin if exists (select 1 from public.device_tokens) then raise exception 'SECURITY TEST FAILED: the first person still owns the phone'; end if; end $$;
select public.unregister_device('token-aaaaaaaaaaaaaaaaaaaaaaaa');   -- not theirs any more: removes nothing
reset role;
do $$ begin if (select count(*) from public.device_tokens) <> 1 then raise exception 'TEST FAILED: a person removed someone else''s phone'; end if; end $$;
set role anon;
do $$ begin
  begin perform public.register_device('android', 'token-dddddddddddddddddddddddd'); raise exception 'SECURITY TEST FAILED: a visitor registered a phone'; exception when insufficient_privilege then null; end;
end $$;
reset role;

-- f. the push outbox: off by default, nobody can read it
do $$ begin if coalesce((select value from public.app_settings where key = 'push_enabled'), 'null'::jsonb) <> 'false'::jsonb then raise exception 'TEST FAILED: push is not off by default'; end if; end $$;
select public.notify((select id from public.profiles where username = 'nv_b'), 'tutor.request', 'Tutor note while off', '', '');
do $$ begin if exists (select 1 from public.push_outbox) then raise exception 'TEST FAILED: something was queued for push while push is off'; end if; end $$;
update public.app_settings set value = 'true'::jsonb where key = 'push_enabled';
select public.notify((select id from public.profiles where username = 'nv_b'), 'tutor.request', 'Tutor note while on', '', '');   -- nv_b has a phone
select public.notify((select id from public.profiles where username = 'nv_a'), 'competition.entered', 'No phone here', '', '');   -- nv_a has none now
do $$ begin
  if (select count(*) from public.push_outbox where status = 'pending') <> 1 then raise exception 'TEST FAILED: expected exactly one queued push, got %', (select count(*) from public.push_outbox); end if;
  if not exists (select 1 from public.push_outbox o join public.notifications n on n.id = o.notification_id where n.title = 'Tutor note while on' and o.user_id = n.user_id) then raise exception 'TEST FAILED: the wrong notification was queued'; end if;
end $$;
-- turning push off for a kind stops it
insert into public.notification_prefs (user_id, grp, in_app, push) values ((select id from public.profiles where username = 'nv_b'), 'tutors', true, false);
select public.notify((select id from public.profiles where username = 'nv_b'), 'tutor.request', 'Tutor note, push off', '', '');
do $$ begin
  if (select count(*) from public.push_outbox) <> 1 then raise exception 'TEST FAILED: push was queued although this person turned it off for tutors'; end if;
  if not exists (select 1 from public.notifications where title = 'Tutor note, push off') then raise exception 'TEST FAILED: the in-app note should still arrive'; end if;
end $$;
update public.app_settings set value = 'false'::jsonb where key = 'push_enabled';
select pg_temp.login('nv_b'); set role authenticated;
select pg_temp.refused_with($q$select count(*) from public.push_outbox$q$, 'permission', 'a person reading the push outbox');
update public.app_settings set value = 'true'::jsonb where key = 'push_enabled';   -- must change nothing for a non-admin (checked below)
reset role;
do $$ begin if coalesce((select value from public.app_settings where key = 'push_enabled'), 'null'::jsonb) <> 'false'::jsonb then raise exception 'SECURITY TEST FAILED: a person switched push on'; end if; end $$;

-- g. "open on a computer"
select pg_temp.login('nv_a'); set role authenticated;
select public.send_to_my_computer('#learn');
select public.set_my_language('am');
do $$ declare t text; l text; begin
  select title, link into t, l from public.my_notifications(50) where kind = 'handoff.computer';
  if l <> '#learn' then raise exception 'TEST FAILED: the sent page is %', l; end if;
  if t <> 'ይህን በኮምፒውተርዎ ይክፈቱ' then raise exception 'TEST FAILED: the handoff note is not in the reader''s language: %', t; end if;
end $$;
select pg_temp.refused_with($q$select public.send_to_my_computer('javascript:alert(1)')$q$, 'not a page', 'a script link');
select pg_temp.refused_with($q$select public.send_to_my_computer('https://evil.example/')$q$, 'not a page', 'an outside link');
select pg_temp.refused_with($q$select public.send_to_my_computer('#a b')$q$, 'not a page', 'a link with a space');
select pg_temp.refused_with($q$select public.send_to_my_computer('')$q$, 'not a page', 'an empty link');
select pg_temp.refused_with($q$select public.send_to_my_computer(null)$q$, 'not a page', 'no link');
do $$ begin
  for i in 2..20 loop perform public.send_to_my_computer('#learn'); end loop;
  begin perform public.send_to_my_computer('#learn'); raise exception 'TEST FAILED: the 21st page in an hour was allowed';
  exception when others then if position('many pages' in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: wrong refusal: %', sqlerrm; end if; end;
end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  begin perform public.send_to_my_computer('#learn'); raise exception 'SECURITY TEST FAILED: a visitor sent a page'; exception when insufficient_privilege then null; end;
  begin perform public.my_notifications(5); raise exception 'SECURITY TEST FAILED: a visitor read notifications'; exception when insufficient_privilege then null; end;
end $$;
reset role;

-- h. nobody but the owner can read a notification
select pg_temp.login('nv_b'); set role authenticated;
do $$ begin if exists (select 1 from public.my_notifications(200) where kind = 'handoff.computer') then raise exception 'SECURITY TEST FAILED: another person sees a handoff note'; end if; end $$;
reset role;
-- i. running the migration again keeps the texts, the settings and the switch
do $$ begin if (select count(*) from public.notification_templates where template in ('assignment_marked', 'handoff_computer')) <> 8 then raise exception 'TEST FAILED: the seed texts are not 8 (two in four languages)'; end if; end $$;
\i supabase/migrations/20270101120000_askolar_notifications_v2.sql
-- a later migration adds a kind to notification_group: put the newest version back, so later tests see it
\i supabase/migrations/20270106120000_askolar_tutor_parent_ok.sql
\i supabase/migrations/20270107120000_askolar_parent_marks.sql
-- a still later migration adds a third argument to answer_child_tutor_request: put that version back too
\i supabase/migrations/20270226120000_supademy_tutor_lesson_brief.sql
do $$ begin
  if (select count(*) from public.notification_templates where template in ('assignment_marked', 'handoff_computer')) <> 8 then raise exception 'TEST FAILED: running the migration again changed the seed texts'; end if;
  if coalesce((select value from public.app_settings where key = 'push_enabled'), 'null'::jsonb) <> 'false'::jsonb then raise exception 'TEST FAILED: running the migration again changed the push switch'; end if;
  if not exists (select 1 from public.notification_prefs p join public.profiles u on u.id = p.user_id where u.username = 'nv_a' and p.grp = 'school' and not p.in_app) then raise exception 'TEST FAILED: running the migration again lost a setting'; end if;
end $$;
-- clean up: the people and the course made for this test
delete from public.courses where title = 'NV course';
delete from public.notification_templates where template = 'only_en';
delete from auth.users where email like 'nv\_%@test.local';
select 'Notifications v2 tests passed' as result;
