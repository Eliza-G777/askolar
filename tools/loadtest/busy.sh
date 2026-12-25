#!/bin/bash
# Many students at once on the generated database (build it first: bash tools/loadtest/run.sh). Each transaction is one
# screen as one student, with every security policy applied. Database work only: no network and no API server.
#   bash tools/loadtest/busy.sh                  20 connections for 60 seconds
#   bash tools/loadtest/busy.sh -c 60 -t 120     more connections, longer
# The mix is what a school day looks like, roughly: the bell is asked far more often than anything else.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
DB=askolar_load; CLIENTS=20; SECONDS_=60; STUDENTS=500000
while [ $# -gt 0 ]; do
  case "$1" in
    --db) DB="$2"; shift 2 ;;
    --students) STUDENTS="$2"; shift 2 ;;
    -c) CLIENTS="$2"; shift 2 ;;
    -t) SECONDS_="$2"; shift 2 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done
case "$DB" in askolar_load*) ;; *) echo "the database name must start with askolar_load" >&2; exit 2 ;; esac
export PGOPTIONS="${PGOPTIONS:-} -c client_min_messages=warning"
pgbench -n -c "$CLIENTS" -j 4 -T "$SECONDS_" -D students="$STUDENTS" \
  -f "$DIR/busy/bell.sql@50" -f "$DIR/busy/home.sql@20" -f "$DIR/busy/learn.sql@15" \
  -f "$DIR/busy/compete.sql@10" -f "$DIR/busy/board.sql@5" -r "$DB"
