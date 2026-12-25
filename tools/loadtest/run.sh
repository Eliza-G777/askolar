#!/bin/bash
# Builds a database at the size Plan C designs for and times the queries the apps send, with every security
# policy applied. Only ever a database named askolar_load*, on the server the PG* variables name (a local copy
# or a staging server you own; never a live project).
#   bash tools/loadtest/run.sh                         build askolar_load (1,000 schools, 500,000 students), then measure
#   bash tools/loadtest/run.sh --schools 100 --students 50000      smaller, faster
#   bash tools/loadtest/run.sh --measure-only          measure an askolar_load that is already built
# The size is about 3 GB and takes some minutes to load.
set -euo pipefail
export PGOPTIONS="${PGOPTIONS:-} -c client_min_messages=warning"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DB=askolar_load; SCHOOLS=1000; STUDENTS=500000; BUILD=1; JSON=""
while [ $# -gt 0 ]; do
  case "$1" in
    --db) DB="$2"; shift 2 ;;
    --schools) SCHOOLS="$2"; shift 2 ;;
    --students) STUDENTS="$2"; shift 2 ;;
    --measure-only) BUILD=0; shift ;;
    --json) JSON="$2"; shift 2 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done
case "$DB" in askolar_load*) ;; *) echo "the database name must start with askolar_load" >&2; exit 2 ;; esac
if [ "$BUILD" = 1 ]; then
  cd "$ROOT/backend"
  psql -v ON_ERROR_STOP=1 -q -d postgres -c "drop database if exists $DB" -c "create database $DB"
  run() { psql -v ON_ERROR_STOP=1 -q -d "$DB" -f "$1" > /dev/null; }
  run tests/sql/mock_supabase.sql
  run supabase/migrations/20261128120000_brana_stem_base.sql
  run tests/sql/seed_before_foundation.sql
  for f in supabase/migrations/*.sql; do run "$f"; done
  cd "$ROOT"
  psql -v ON_ERROR_STOP=1 -d "$DB" -v schools="$SCHOOLS" -v students="$STUDENTS" -f tools/loadtest/generate.sql
fi
cd "$ROOT"
python tools/loadtest/measure.py "$DB" --schools "$SCHOOLS" --students "$STUDENTS" ${JSON:+--json "$JSON"}
