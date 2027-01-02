"""Builds backend/supabase/ALL_IN_ONE.sql from every file in backend/supabase/migrations (in order), for people who set up the
database by pasting one file into the Supabase SQL Editor. Run after adding or changing a migration:
    python3 tools/build_sql.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
MIG = ROOT / 'backend' / 'supabase' / 'migrations'
TABLES = ['profiles', 'subjects', 'labs', 'news', 'lab_progress', 'exams', 'exam_questions', 'attempts', 'certificates',
          'app_settings', 'ai_usage', 'courses', 'lessons', 'assignments', 'submissions', 'classes', 'class_members',
          'class_posts', 'post_comments', 'post_likes', 'ratings', 'team_members', 'projects', 'cv_profiles', 'lab_reports',
          'challenges', 'challenge_keys', 'library_books', 'challenge_submissions', 'badges', 'blog_posts', 'blog_comments', 'blog_likes',
          # Supademy foundation
          'schools', 'memberships', 'guardianships', 'communities', 'community_members', 'audit_log', 'notifications', 'reports',
          # accounts and schools
          'school_requests', 'school_pages', 'school_secrets', 'tutor_profiles', 'tutor_requests', 'tutor_messages', 'tutor_reviews',
          'school_terms', 'school_sections', 'section_members', 'attendance', 'assessments', 'assessment_scores', 'report_cards', 'family_codes', 'school_events',
          # competitions
          'competitions', 'competition_questions', 'competition_keys', 'competition_entries',
          # activities
          'assignment_keys',
          # lecture hall
          'course_units', 'course_sections', 'lecture_notes', 'lecture_questions', 'lecture_question_votes', 'course_announcements', 'course_members', 'course_prices', 'payments', 'lesson_rooms', 'classroom_visits',
          # community feed
          'community_requests', 'community_posts', 'community_comments', 'community_likes',
          # competition teams
          'competition_teams',
          # competition arena
          'competition_lab_keys', 'competition_prizes', 'competition_sponsors', 'competition_criteria', 'competition_judges', 'competition_marks',
          'competition_attempts', 'competition_awards',
          # tutor studio
          'studio_files', 'lesson_boards', 'lesson_items',
          # notifications v2 (languages, settings, phones, push outbox)
          'notification_templates', 'notification_prefs', 'device_tokens', 'push_outbox',
          # api server, tutor sessions
          'jobs', 'rate_limits', 'idempotency_keys', 'tutor_sessions',
          # one request to every matching tutor
          'tutor_calls',
          # how a tutor is paid
          'tutor_pay_ways',
          # sponsors and funders of competitions
          'competition_funding', 'competition_funds', 'competition_spends',
          # 1.1: the arena
          'arena_problems', 'arena_hidden_tests', 'arena_submissions', 'arena_thanks',
          'quest_versions', 'quest_given', 'quest_answers',
          'project_works', 'work_likes', 'work_checks', 'build_gives', 'competition_talks', 'prize_gifts', 'competition_extras', 'data_files', 'data_questions', 'data_tries', 'data_methods', 'arena_reports', 'game_days', 'class_rounds', 'class_round_scores']

files = sorted(MIG.glob('*.sql'))
head = f"""-- ============================================================
-- Supademy: the whole database in one file ({len(files)} migrations, made by tools/build_sql.py).
-- Paste ALL of this into Supabase -> SQL Editor -> New query, then click Run.
-- Safe to run again: it keeps your data. The last result should say tables_found = {len(TABLES)}.
-- (With the Supabase CLI, run `supabase db push` instead; it uses backend/supabase/migrations.)
-- ============================================================
"""
body = '\n'.join(f'-- >>> {f.name}\n' + f.read_text(encoding='utf-8').strip() + '\n' for f in files)
# An older migration allows three languages and a later one adds Swahili. Run one after the other on a database where somebody
# already uses Swahili, the older rule would refuse that person's row and stop the file, so here it allows all four from the start.
OLD_RULE = "check (lang is null or lang in ('en', 'am', 'om'))"
if body.count(OLD_RULE) != 1:
    raise SystemExit('build_sql.py: the old language rule was expected once, found ' + str(body.count(OLD_RULE)))
body = body.replace(OLD_RULE, OLD_RULE.replace("'om')", "'om', 'sw')"))
# The same for the kinds of a competition round: the older rules would refuse a database that already has a code round.
OLD_KINDS = "check (kind in ('quiz', 'project', 'lab'))"
if body.count(OLD_KINDS) != 1:
    raise SystemExit('build_sql.py: the old rule for the kinds of a round was expected once, found ' + str(body.count(OLD_KINDS)))
body = body.replace(OLD_KINDS, "check (kind in ('quiz', 'project', 'lab', 'code', 'quest', 'data'))")
check = "\n-- Check: this should say {n}.\nselect count(*) as tables_found from information_schema.tables\n where table_schema = 'public' and table_name in ({names});\n".format(
    n=len(TABLES), names=', '.join(f"'{t}'" for t in TABLES))
(ROOT / 'backend' / 'supabase' / 'ALL_IN_ONE.sql').write_text(head + body + check, encoding='utf-8', newline='\n')
print(f'backend/supabase/ALL_IN_ONE.sql: {len(files)} migrations, expects {len(TABLES)} tables')
