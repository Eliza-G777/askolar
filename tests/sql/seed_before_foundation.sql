-- People and content as they exist on the live site before BranaSpace (made with the old migration only)
-- (runs as the server, which may change roles)
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'elizabeth@test.local', '{"username":"elizabeth","full_name":"Elizabeth Taye"}', '{"brana":true}'),
  ('22222222-2222-4222-8222-222222222222', 'teacher@test.local',   '{"username":"teacher","full_name":"Tigist Alemu"}',    '{"brana":true}'),
  ('33333333-3333-4333-8333-333333333333', 'abebe@test.local',     '{"username":"abebe","full_name":"Abebe Kebede"}',     '{"brana":true}'),
  ('44444444-4444-4444-8444-444444444444', 'sara@test.local',      '{"username":"sara","full_name":"Sara Haile"}',        '{"brana":true}'),
  ('55555555-5555-4555-8555-555555555555', 'gmailer@test.local',   '{"username":"gmailer","full_name":"Google Person"}',  '{"provider":"google"}')
on conflict do nothing;
update public.profiles set role = 'teacher' where id = '22222222-2222-4222-8222-222222222222';
insert into public.classes (id, name, code, owner_id) values ('c1111111-1111-4111-8111-111111111111', 'Physics 9A', 'PHY9A1', '22222222-2222-4222-8222-222222222222') on conflict do nothing;
insert into public.class_members (class_id, user_id, role) values
  ('c1111111-1111-4111-8111-111111111111', '33333333-3333-4333-8333-333333333333', 'student'),
  ('c1111111-1111-4111-8111-111111111111', '44444444-4444-4444-8444-444444444444', 'student') on conflict do nothing;
insert into public.courses (id, title, published, created_by) values ('d1111111-1111-4111-8111-111111111111', 'Electricity basics', true, '22222222-2222-4222-8222-222222222222') on conflict do nothing;
insert into public.assignments (id, course_id, title) values ('e1111111-1111-4111-8111-111111111111', 'd1111111-1111-4111-8111-111111111111', 'Ohm''s law worksheet') on conflict do nothing;
insert into public.submissions (id, assignment_id, user_id, answer) values ('f1111111-1111-4111-8111-111111111111', 'e1111111-1111-4111-8111-111111111111', '33333333-3333-4333-8333-333333333333', 'V = IR') on conflict do nothing;
insert into public.blog_posts (id, user_id, title, body, published) values ('a1111111-1111-4111-8111-111111111111', '33333333-3333-4333-8333-333333333333', 'My circuit', 'I built a circuit.', true) on conflict do nothing;
insert into public.cv_profiles (user_id, headline, is_public) values ('33333333-3333-4333-8333-333333333333', 'Future engineer', true) on conflict do nothing;
