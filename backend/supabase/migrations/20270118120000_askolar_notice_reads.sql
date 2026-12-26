-- Askolar 3.4 (Parents): a school can see how many of its students and families have read a notice. Safe to run again.
-- Rules: a read mark says only that this account opened the notices screen. A person can see their own marks and nobody
-- else's; the school's staff get numbers, never names. Only a student of the school, or an active grown-up parent or guardian
-- of one, can be counted. Marks are written through mark_notices_read(), never straight into the table.

create table if not exists public.notice_reads (
  news_id uuid not null references public.news on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  read_at timestamptz not null default now(),
  primary key (news_id, user_id)
);
create index if not exists notice_reads_user_idx on public.notice_reads (user_id);
alter table public.notice_reads enable row level security;
drop policy if exists "notice reads own" on public.notice_reads;
create policy "notice reads own" on public.notice_reads for select using (user_id = (select auth.uid()));
revoke insert, update, delete, truncate on public.notice_reads from anon, authenticated;
grant select on public.notice_reads to authenticated;

create or replace function public.mark_notices_read(p_ids uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'Log in first' using errcode = '42501'; end if;
  insert into notice_reads (news_id, user_id)
  select w.id, auth.uid() from news w
  where w.id = any (p_ids[1:50]) and w.school_id is not null and (
    exists (select 1 from profiles p where p.id = auth.uid() and p.school_id = w.school_id and p.role = 'student')
    or (not public.is_minor(auth.uid()) and exists (
      select 1 from guardianships g join profiles s on s.id = g.student_id
      where g.guardian_id = auth.uid() and g.status = 'active' and s.school_id = w.school_id and s.role = 'student')))
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.mark_notices_read(uuid[]) from public, anon;
grant execute on function public.mark_notices_read(uuid[]) to authenticated;

-- For the school's staff: for each of the newest notices, how many students have read it, and for how many students at least
-- one linked parent has. Anyone else gets an empty list.
create or replace function public.notice_read_counts(p_school uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with pupils as (
    select p.id from profiles p where p.school_id = p_school and p.role = 'student' and public.staff_in(p_school)
  ), families as (
    select g.student_id, g.guardian_id from guardianships g join pupils k on k.id = g.student_id
    where g.status = 'active' and not public.is_minor(g.guardian_id)
  ), newest as (
    select n.id, n.date, n.created_at from news n where n.school_id = p_school and public.staff_in(p_school)
    order by n.date desc, n.created_at desc limit 50
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', n.id,
    'students', (select count(*) from pupils),
    'students_read', (select count(*) from notice_reads r join pupils k on k.id = r.user_id where r.news_id = n.id),
    'families', (select count(distinct student_id) from families),
    'families_read', (select count(distinct f.student_id) from families f join notice_reads r on r.user_id = f.guardian_id and r.news_id = n.id)
  ) order by n.date desc, n.created_at desc), '[]'::jsonb)
  from newest n
$$;
revoke execute on function public.notice_read_counts(uuid) from public, anon;
grant execute on function public.notice_read_counts(uuid) to authenticated;

-- "Download my data" also lists the notices a person opened. The function is as in 20270117120000, with that one section added.
create or replace function public.my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me profiles; tg jsonb;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  -- the Telegram link comes with a later migration, so it is read only where that table exists (its one-time codes never are)
  if to_regclass('public.telegram_links') is not null then
    select jsonb_build_object('linked', l.linked_at, 'chat_number', l.chat_id) into tg from telegram_links l where l.user_id = me.id;
  end if;
  return jsonb_build_object(
    'about_this_file', jsonb_build_object(
      'made_at', now(),
      'what', 'What Askolar keeps about your account. Other people''s names, words and records are left out. Passwords, sign-in keys and codes are never in it.'),

    'profile', jsonb_build_object('username', me.username, 'full_name', me.full_name, 'role', me.role, 'grade', me.grade,
      'age_band', me.age_band, 'language', me.lang, 'independent', me.independent, 'interests', me.interests,
      'account_made', me.created_at, 'signed_up_with', me.via, 'school', (select name from schools where id = me.school_id)),

    'school_and_classes', jsonb_build_object(
      'memberships', coalesce((select jsonb_agg(jsonb_build_object('school', s.name, 'role', m.role, 'status', m.status, 'since', m.created_at) order by m.created_at)
        from memberships m left join schools s on s.id = m.school_id where m.user_id = me.id), '[]'::jsonb),
      'sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade, 'since', sm.added_at))
        from section_members sm join school_sections x on x.id = sm.section_id where sm.user_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from class_members m join classes c on c.id = m.class_id where m.user_id = me.id), '[]'::jsonb),
      'tutor_course_places', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'status', m.status, 'note', m.note, 'since', m.created_at) order by m.created_at)
        from course_members m join courses c on c.id = m.course_id where m.user_id = me.id), '[]'::jsonb),
      'live_classes_you_joined', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'as', v.role, 'at', v.joined_at) order by v.joined_at)
        from classroom_visits v join lessons l on l.id = v.lesson_id where v.user_id = me.id), '[]'::jsonb)),

    'family', jsonb_build_object(
      'your_children', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.student_id where g.guardian_id = me.id), '[]'::jsonb),
      'your_parents', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.guardian_id where g.student_id = me.id), '[]'::jsonb)),

    'hand_ins_and_marks', jsonb_build_object(
      'assignments', coalesce((select jsonb_agg(jsonb_build_object('assignment', a.title, 'course', c.title, 'handed_in', s.submitted_at, 'answer', s.answer, 'photos', s.files,
          'mark', s.grade, 'out_of', a.points, 'feedback', s.feedback, 'marked', s.graded_at, 'auto_score', s.auto_score, 'auto_out_of', s.auto_max, 'steps_done', s.steps_done) order by s.submitted_at)
        from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id where s.user_id = me.id), '[]'::jsonb),
      'gradebook', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'class', c.name, 'kind', a.kind, 'score', s.score, 'out_of', a.max_points, 'comment', s.comment, 'due_on', a.due_on, 'updated', s.updated_at) order by s.updated_at)
        from assessment_scores s join assessments a on a.id = s.assessment_id and a.published join classes c on c.id = a.class_id where s.user_id = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('challenge', h.title, 'value', s.value, 'passed', s.passed, 'score', s.score, 'feedback', s.feedback, 'at', s.created_at) order by s.created_at)
        from challenge_submissions s join challenges h on h.id = s.challenge_id where s.user_id = me.id), '[]'::jsonb),
      'report_cards', coalesce((select jsonb_agg(jsonb_build_object('term', t.name, 'school', sc.name, 'homeroom_comment', r.homeroom_comment, 'principal_comment', r.principal_comment, 'published', r.published_at) order by t.starts_on)
        from report_cards r join school_terms t on t.id = r.term_id join schools sc on sc.id = r.school_id where r.user_id = me.id and r.published), '[]'::jsonb)),

    'exam_results', coalesce((select jsonb_agg(jsonb_build_object('exam', e.title, 'started', a.started_at, 'submitted', a.submitted_at, 'score', a.score, 'out_of', a.max_score,
        'percent', a.percent, 'passed', a.passed, 'your_answers', a.answers, 'question_results', a.detail) order by a.submitted_at)
      from attempts a join exams e on e.id = a.exam_id where a.user_id = me.id), '[]'::jsonb),

    'attendance', coalesce((select jsonb_agg(jsonb_build_object('day', a.day, 'status', a.status, 'note', a.note, 'section', x.name) order by a.day)
      from attendance a join school_sections x on x.id = a.section_id where a.user_id = me.id), '[]'::jsonb),

    'competitions', jsonb_build_object(
      'entries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'team', t.name, 'status', e.status, 'score', e.score, 'out_of', e.max_score, 'feedback', e.feedback,
          'answers', e.answers, 'link', e.link, 'note', e.note, 'started', e.started_at, 'sent', e.submitted_at) order by c.starts_at)
        from competition_entries e join competitions c on c.id = e.competition_id left join competition_teams t on t.id = e.team_id where e.user_id = me.id), '[]'::jsonb),
      'teams_you_lead', coalesce((select jsonb_agg(jsonb_build_object('team', t.name, 'competition', c.title, 'as', case when t.captain_id = me.id then 'captain' else 'coach' end, 'made', t.created_at) order by t.created_at)
        from competition_teams t join competitions c on c.id = t.competition_id where t.captain_id = me.id or t.coach_id = me.id), '[]'::jsonb),
      'practice_and_tries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'kind', a.kind, 'value', a.value, 'score', a.score, 'at', a.at) order by a.at)
        from competition_attempts a join competitions c on c.id = a.competition_id where a.user_id = me.id), '[]'::jsonb),
      'prizes', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'prize', w.prize_title, 'place', w.place, 'status', w.status, 'handed', w.handed_at, 'at', w.created_at) order by w.created_at)
        from competition_awards w join competitions c on c.id = w.competition_id where w.user_id = me.id), '[]'::jsonb),
      'judging', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'since', j.added_at, 'marks_you_gave',
          (select count(*) from competition_marks k join competition_entries e on e.id = k.entry_id where k.judge_id = me.id and e.competition_id = c.id)) order by j.added_at)
        from competition_judges j join competitions c on c.id = j.competition_id where j.user_id = me.id), '[]'::jsonb)),

    'certificates_and_badges', jsonb_build_object(
      'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', z.code, 'subject', s.name, 'level', z.level, 'title', z.title, 'place', z.place, 'team', z.team, 'issued', z.issued_at) order by z.issued_at)
        from certificates z left join subjects s on s.id = z.subject_id where z.user_id = me.id), '[]'::jsonb),
      'badges', coalesce((select jsonb_agg(jsonb_build_object('name', b.name, 'place', b.place, 'awarded', b.awarded_at) order by b.awarded_at)
        from badges b where b.user_id = me.id), '[]'::jsonb)),

    'labs_and_lessons', jsonb_build_object(
      'labs', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(l.title, p.lab_id), 'seconds', p.seconds, 'actions', p.interactions, 'completed', p.completed, 'first', p.first_at, 'last', p.last_at) order by p.first_at)
        from lab_progress p left join labs l on l.id = p.lab_id where p.user_id = me.id), '[]'::jsonb),
      'lessons_finished', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'lesson', l.title, 'at', p.completed_at) order by p.completed_at)
        from lesson_progress p join lessons l on l.id = p.lesson_id join courses c on c.id = p.course_id where p.user_id = me.id), '[]'::jsonb),
      'lab_results', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'lesson', l.title, 'note', r.note, 'readings', r.readings, 'saved', r.saved_at) order by r.saved_at)
        from lab_results r join lessons l on l.id = r.lesson_id left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'lab_reports', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'title', r.title, 'hypothesis', r.hypothesis, 'method', r.method, 'results', r.results,
          'conclusion', r.conclusion, 'shared', r.shared, 'made', r.created_at, 'changed', r.updated_at) order by r.created_at)
        from lab_reports r left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'private_lecture_notes', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'note', n.body, 'changed', n.updated_at) order by n.updated_at)
        from lecture_notes n join lessons l on l.id = n.lesson_id where n.user_id = me.id), '[]'::jsonb),
      'lecture_questions', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'question', q.body, 'answer', q.answer, 'answered', q.answered_at, 'hidden', q.hidden, 'asked', q.created_at) order by q.created_at)
        from lecture_questions q join lessons l on l.id = q.lesson_id where q.author_id = me.id), '[]'::jsonb),
      'questions_you_voted_for', (select count(*) from lecture_question_votes v where v.user_id = me.id)),

    'projects_and_cv', jsonb_build_object(
      'projects', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'title', j.title, 'notes', j.notes, 'content', j.data, 'public', j.is_public, 'made', j.created_at, 'changed', j.updated_at) order by j.created_at)
        from projects j where j.user_id = me.id), '[]'::jsonb),
      'cv', (select jsonb_build_object('headline', v.headline, 'bio', v.bio, 'photo', v.photo, 'profession', v.profession, 'linkedin', v.linkedin, 'skills', v.skills, 'interests', v.interests,
          'links', v.links, 'public', v.is_public, 'changed', v.updated_at) from cv_profiles v where v.user_id = me.id)),

    'posts_and_messages', jsonb_build_object(
      'class_posts', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'link', p.link, 'due', p.due_date, 'at', p.created_at) order by p.created_at)
        from class_posts p join classes c on c.id = p.class_id where p.author_id = me.id), '[]'::jsonb),
      'class_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from post_comments x where x.author_id = me.id), '[]'::jsonb),
      'class_posts_you_liked', (select count(*) from post_likes x where x.user_id = me.id),
      'course_announcements', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'title', a.title, 'text', a.body, 'at', a.created_at) order by a.created_at)
        from course_announcements a join courses c on c.id = a.course_id where a.author_id = me.id), '[]'::jsonb),
      'blog_posts', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'text', b.body, 'tags', b.tags, 'published', b.published, 'made', b.created_at, 'changed', b.updated_at) order by b.created_at)
        from blog_posts b where b.user_id = me.id), '[]'::jsonb),
      'blog_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from blog_comments x where x.user_id = me.id), '[]'::jsonb),
      'blog_posts_you_liked', (select count(*) from blog_likes x where x.user_id = me.id),
      'clubs', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from community_members m join communities k on k.id = m.community_id where m.user_id = me.id), '[]'::jsonb),
      'club_requests', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'at', r.created_at) order by r.created_at)
        from community_requests r join communities k on k.id = r.community_id where r.user_id = me.id), '[]'::jsonb),
      'club_posts', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'hidden', p.hidden, 'at', p.created_at) order by p.created_at)
        from community_posts p join communities k on k.id = p.community_id where p.author_id = me.id), '[]'::jsonb),
      'club_replies', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'text', x.body, 'hidden', x.hidden, 'at', x.created_at) order by x.created_at)
        from community_comments x join community_posts p on p.id = x.post_id join communities k on k.id = p.community_id where x.author_id = me.id), '[]'::jsonb),
      'club_posts_you_liked', (select count(*) from community_likes x where x.user_id = me.id),
      'ratings', coalesce((select jsonb_agg(jsonb_build_object('of', r.target_type, 'stars', r.stars, 'comment', r.comment, 'at', r.created_at) order by r.created_at)
        from ratings r where r.user_id = me.id), '[]'::jsonb),
      'reports_you_made', coalesce((select jsonb_agg(jsonb_build_object('about', r.target_type, 'reason', r.reason, 'details', r.details, 'status', r.status, 'answer', r.resolution, 'at', r.created_at, 'closed', r.handled_at) order by r.created_at)
        from reports r where r.reporter_id = me.id), '[]'::jsonb)),

    'tutoring', jsonb_build_object(
      'your_requests', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(r.tutor_id), 'learner_name', r.learner_name, 'learner_grade', r.learner_grade, 'subject', r.subject, 'mode', r.mode, 'area', r.area,
          'times', r.times, 'your_message', r.message, 'status', r.status, 'tutor_reply', r.tutor_note, 'parent_said_yes', r.parent_ok, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.requester_id = me.id), '[]'::jsonb),
      'requests_to_you', coalesce((select jsonb_agg(jsonb_build_object('subject', r.subject, 'mode', r.mode, 'status', r.status, 'your_reply', r.tutor_note, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true)), '[]'::jsonb),
      'your_answers_as_a_parent', coalesce((select jsonb_agg(jsonb_build_object('you_said_yes', r.parent_ok, 'at', r.parent_answered_at) order by r.parent_answered_at)
        from tutor_requests r where r.parent_id = me.id and r.parent_answered_at is not null), '[]'::jsonb),
      'your_messages', coalesce((select jsonb_agg(jsonb_build_object('text', m.body, 'at', m.created_at) order by m.created_at) from tutor_messages m where m.sender_id = me.id), '[]'::jsonb),
      'sessions', coalesce((select jsonb_agg(jsonb_build_object('your_side', case when r.tutor_id = me.id then 'tutor' else 'family' end, 'subject', r.subject, 'starts', s.starts_at, 'minutes', s.minutes,
          'fee_birr', s.fee_minor / 100.0, 'currency', s.currency, 'status', s.status, 'note', s.note) order by s.starts_at)
        from tutor_sessions s join tutor_requests r on r.id = s.request_id
        where r.requester_id = me.id or (r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true))), '[]'::jsonb),
      'reviews_you_wrote', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(v.tutor_id), 'stars', v.stars, 'comment', v.comment, 'at', v.created_at) order by v.created_at)
        from tutor_reviews v where v.author_id = me.id), '[]'::jsonb),
      'your_tutor_profile', (select to_jsonb(t) - 'user_id' - 'reviewed_by' from tutor_profiles t where t.user_id = me.id)),

    'payments', jsonb_build_object(
      'for_you_or_by_you', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'paid_with', p.provider, 'status', p.status,
          'you_paid', p.payer_id = me.id, 'note', p.note, 'said_paid', p.claimed_at, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.payer_id = me.id or p.user_id = me.id), '[]'::jsonb),
      'paid_to_you_as_a_tutor', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'status', p.status, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.tutor_id = me.id and p.payer_id <> me.id and p.user_id <> me.id), '[]'::jsonb)),

    'notifications', jsonb_build_object(
      'settings', coalesce((select jsonb_agg(jsonb_build_object('group', n.grp, 'in_app', n.in_app, 'push', n.push) order by n.grp) from notification_prefs n where n.user_id = me.id), '[]'::jsonb),
      'phones_and_browsers_that_get_push', coalesce((select jsonb_agg(jsonb_build_object('platform', d.platform, 'last_seen', d.seen_at) order by d.seen_at) from device_tokens d where d.user_id = me.id), '[]'::jsonb),
      'telegram', tg,
      'school_notices_opened', coalesce((select jsonb_agg(jsonb_build_object('notice', w.title, 'at', x.read_at) order by x.read_at)
        from notice_reads x join news w on w.id = x.news_id where x.user_id = me.id), '[]'::jsonb),
      -- the words only for kinds that are about your own work or account: the others may name another person
      'received', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('kind', n.kind, 'at', n.created_at, 'read', n.read_at,
            'title', case when w.words then n.title end, 'text', case when w.words then n.body end)) order by n.created_at)
        from notifications n cross join lateral (select n.kind in ('assignment.marked', 'challenge.marked', 'account.approved', 'report.closed', 'school.ready', 'competition.judged',
            'competition.certificate', 'competition.advanced', 'lecture.answer', 'classroom.started', 'tutor.approved', 'tutor.rejected', 'tutor.suspended', 'community.joined',
            'handoff.computer', 'payment.claimed', 'payment.paid', 'payment.failed', 'payment.refunded', 'payment.return') or (n.kind = 'report.published' and me.role = 'student') as words) w
        where n.user_id = me.id), '[]'::jsonb)),

    'account_deletion_requests', coalesce((select jsonb_agg(jsonb_build_object('your_reason', d.note, 'status', d.status, 'asked', d.created_at, 'closed', d.closed_at) order by d.created_at)
      from deletion_requests d where d.user_id = me.id), '[]'::jsonb),

    'school_requests', coalesce((select jsonb_agg(jsonb_build_object('school_name', r.school_name, 'city', r.city, 'region', r.region, 'country', r.country, 'students', r.students,
        'contact_name', r.contact_name, 'contact_role', r.contact_role, 'phone', r.phone, 'email', r.email, 'message', r.message, 'status', r.status, 'asked', r.created_at) order by r.created_at)
      from school_requests r where r.user_id = me.id), '[]'::jsonb),

    'ai_tutor_use', coalesce((select jsonb_agg(jsonb_build_object('day', u.day, 'questions', u.count) order by u.day) from ai_usage u where u.user_id = me.id), '[]'::jsonb),

    'things_you_made', jsonb_build_object(
      'courses', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'published', c.published, 'made', c.created_at) order by c.created_at) from courses c where c.created_by = me.id or c.tutor_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('name', c.name, 'archived', c.archived, 'made', c.created_at) order by c.created_at) from classes c where c.owner_id = me.id), '[]'::jsonb),
      'homeroom_sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade) order by x.name) from school_sections x where x.homeroom_teacher = me.id), '[]'::jsonb),
      'gradebook_items', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'made', a.created_at) order by a.created_at) from assessments a where a.created_by = me.id), '[]'::jsonb),
      'exams', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'made', e.created_at) order by e.created_at) from exams e where e.created_by = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('title', h.title, 'made', h.created_at) order by h.created_at) from challenges h where h.created_by = me.id), '[]'::jsonb),
      'competitions', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'made', c.created_at) order by c.created_at) from competitions c where c.created_by = me.id), '[]'::jsonb),
      'school_events', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'on', e.starts_on) order by e.starts_on) from school_events e where e.created_by = me.id), '[]'::jsonb),
      'school_pages', coalesce((select jsonb_agg(jsonb_build_object('title', p.title, 'made', p.created_at) order by p.created_at) from school_pages p where p.created_by = me.id), '[]'::jsonb),
      'notices', coalesce((select jsonb_agg(jsonb_build_object('title', n.title, 'on', n.date) order by n.date) from news n where n.created_by = me.id), '[]'::jsonb),
      'studio_files', coalesce((select jsonb_agg(jsonb_build_object('title', f.title, 'kind', f.kind, 'bytes', f.size_bytes, 'made', f.created_at) order by f.created_at) from studio_files f where f.owner_id = me.id), '[]'::jsonb),
      'whiteboards_you_saved', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'saved', b.saved_at) order by b.saved_at) from lesson_boards b join lessons l on l.id = b.lesson_id where b.saved_by = me.id), '[]'::jsonb),
      'library_books', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'kind', b.kind, 'status', b.status, 'added', b.created_at) order by b.created_at) from library_books b where b.added_by = me.id), '[]'::jsonb),
      'background_jobs_you_started', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'status', j.status, 'at', j.created_at) order by j.created_at) from jobs j where j.requested_by = me.id), '[]'::jsonb)),

    'activity_record', coalesce((select jsonb_agg(jsonb_build_object('at', l.at, 'action', l.action, 'on', l.target_type) order by l.at) from audit_log l where l.actor_id = me.id), '[]'::jsonb));
end $$;
revoke execute on function public.my_data() from public, anon;
grant execute on function public.my_data() to authenticated, service_role;

notify pgrst, 'reload schema';
