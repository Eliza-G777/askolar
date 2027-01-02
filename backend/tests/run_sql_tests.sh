#!/bin/bash
# Runs every database migration on an empty Postgres, then the security tests; then runs the migrations
# a second time (they must be safe to re-run and must not change any data), and finally builds a fresh
# database from ALL_IN_ONE.sql.
# Needs psql and a Postgres you can create databases on. Settings come from PG* variables
# (for example PGHOST=localhost PGUSER=postgres PGPASSWORD=postgres in CI).
set -eo pipefail
export PGOPTIONS="${PGOPTIONS:-} -c client_min_messages=warning"
cd "$(dirname "$0")/.."
DB="${TEST_DB:-branaspace_test}"
psql -v ON_ERROR_STOP=1 -q -d postgres -c "drop database if exists $DB" -c "create database $DB"
run() { psql -v ON_ERROR_STOP=1 -q -d "$DB" -f "$1" > /dev/null; }
run tests/sql/mock_supabase.sql
run supabase/migrations/20261128120000_brana_stem_base.sql
run tests/sql/seed_before_foundation.sql
for f in supabase/migrations/*.sql; do run "$f"; done
run tests/sql/short_names.sql
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/foundation_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/accounts_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/schools_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutors_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_admin_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/platform_admin_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/open_platform_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/activities_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/live_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/lecture_hall_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/pilot_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/community_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/competitions_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_courses_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/payments_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/classroom_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/products_own_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/arena_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/studio_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/hardening_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/library_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/library_shared_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/book_reader_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/notifications_v2_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/next_up_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/search_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/speed_indexes_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/speed_reads_test.sql | grep -v "^$"
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_parent_ok_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/parent_marks_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_news_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/notice_reads_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/two_labs_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/human_body_lab_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/nerve_lab_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/lab_projects_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_videos_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_work_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/hand_in_files_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/api_queue_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_sessions_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/session_payments_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/lab_results_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/my_course_fees_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/account_deletion_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/my_data_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/early_warnings_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/notice_date_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/reserved_school_names_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/telegram_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/person_blocks_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/exam_question_ids_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/project_studios_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_match_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/pay_ways_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/competition_money_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/swahili_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/starter_content_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_members_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_office_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_reports_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/school_timetable_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/code_arena_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/lab_quests_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/project_cup_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/fair_talks_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/prizes_ranks_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/data_challenges_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/arena_reports_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/games_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/questions_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/course_drafts_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_recruit_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_recruit_review_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_favourites_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/tutor_lesson_brief_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/lesson_report_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/first_lesson_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/privacy_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/weekly_goal_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/certificates_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/progress_report_test.sql | grep -v "^$" | tail -1
psql -v ON_ERROR_STOP=1 -q -At -d "$DB" -f tests/sql/today_test.sql | grep -v "^$" | tail -1
# the demo loader must stop when its address belongs to a real school
psql -v ON_ERROR_STOP=1 -q -d "$DB" -c "insert into schools (slug, name) values ('demo-tana-secondary', 'A real school')"
if psql -v ON_ERROR_STOP=1 -q -d "$DB" -f supabase/demo/load_demo_schools.sql > /dev/null 2>&1; then echo "The demo loader overwrote a real school"; exit 1; fi
psql -v ON_ERROR_STOP=1 -q -d "$DB" -c "delete from schools where slug = 'demo-tana-secondary'"
echo "--- second run of every migration (must change nothing) ---"
# one file at a time, the older three-language rule refuses a Swahili reader; ALL_IN_ONE.sql is tested with one below
psql -v ON_ERROR_STOP=1 -q -d "$DB" -c "update profiles set lang = null where lang = 'sw'"
before=$(psql -At -d "$DB" -c "select (select count(*) from memberships) || '/' || (select count(*) from schools) || '/' || (select count(*) from communities) || '/' || (select count(*) from app_settings)")
for f in supabase/migrations/*.sql; do run "$f"; done
after=$(psql -At -d "$DB" -c "select (select count(*) from memberships) || '/' || (select count(*) from schools) || '/' || (select count(*) from communities) || '/' || (select count(*) from app_settings)")
[ "$before" = "$after" ] || { echo "Re-running the migrations changed row counts: $before -> $after"; exit 1; }
echo "Row counts unchanged after re-run: $after"
echo "--- the single-file setup (ALL_IN_ONE.sql) on a fresh database ---"
psql -v ON_ERROR_STOP=1 -q -d postgres -c "drop database if exists ${DB}_aio" -c "create database ${DB}_aio"
psql -v ON_ERROR_STOP=1 -q -d "${DB}_aio" -f tests/sql/mock_supabase.sql > /dev/null
psql -v ON_ERROR_STOP=1 -q -d "${DB}_aio" -At -f supabase/ALL_IN_ONE.sql | tail -1
echo "--- ALL_IN_ONE.sql again, with somebody who reads Swahili ---"
psql -v ON_ERROR_STOP=1 -q -d "${DB}_aio" -c "insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) values ('sw_z@test.local', '{\"username\":\"sw_z\",\"full_name\":\"Person Z\"}', '{\"brana\":true}')" -c "update profiles set lang = 'sw' where username = 'sw_z'"
psql -v ON_ERROR_STOP=1 -q -d "${DB}_aio" -At -f supabase/ALL_IN_ONE.sql | tail -1
[ "$(psql -At -d "${DB}_aio" -c "select lang from profiles where username = 'sw_z'")" = sw ] || { echo "Running ALL_IN_ONE.sql again lost a person's language"; exit 1; }
echo "SQL tests passed"
