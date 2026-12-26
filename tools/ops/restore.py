#!/usr/bin/env python3
"""Puts a backup into an EMPTY database: a new Supabase project, or a new database on this computer.

    set RESTORE_DB_URL to the new, empty database, then:
    python tools/ops/restore.py <backup folder> --project <reference of the new project>
    python tools/ops/restore.py <backup folder>                      (a database on this computer)

It builds the tables from the migrations in this repository, loads the backed-up rows (all of them or none), then counts
every table and compares with the backup. It refuses a database that already has accounts, and a live project.
Uploaded files are put back separately: tools/ops/files.py. Read docs/ops/backup-and-restore.md.
"""
import argparse, gzip, json, re, subprocess, sys, tempfile
from pathlib import Path

from dblib import (Stop, add_stand_in, applied_versions, apply_migrations, clean, confirm_project, has_table,
                   literal, pending_migrations, pg_env, psql, read_address, rows, run_script, server_version, tool,
                   tool_version, value)

# Never loaded: the files table (the upload makes its rows), buckets and the migration history (the migrations do).
NOT_LOADED = ('storage.', 'supabase_migrations.')
COPY = re.compile(rb'^COPY (\S+) \((.*)\) FROM stdin;\s*$')


def quoted(table):
    """schema.table, safe to put in SQL."""
    return '.'.join('"' + part.replace('"', '""') + '"' for part in table.split('.', 1))


def lines_with_table(data_file):
    """Each line of the backup with the table whose rows it belongs to (None for ordinary SQL), and the column names."""
    table = None
    with gzip.open(data_file, 'rb') as f:
        for line in f:
            if table is None:
                start = COPY.match(line)
                if start:
                    table = start.group(1).decode().replace('"', '')
                    yield line, table, [c.strip().strip('"') for c in start.group(2).decode().split(',')]
                    continue
                yield line, None, None
            else:
                yield line, table, None
                if line == b'\\.\n':
                    table = None


def check_empty(address):
    """True when this is a plain Postgres (no Supabase sign-in tables). Stops unless the database is empty."""
    plain = not has_table(address, 'auth.users')
    accounts = 0 if plain else int(value(address, 'select count(*) from auth.users;'))
    if has_table(address, 'public.profiles'):
        accounts += int(value(address, 'select count(*) from public.profiles;'))
    if accounts:
        raise Stop(f'{address.label()} already has accounts. A restore only goes into an empty database: make a new '
                   'Supabase project (or a new local database).')
    if int(value(address, "select count(*) from pg_tables where schemaname = 'public';")) and not applied_versions(address):
        raise Stop(f'{address.label()} already has tables that these scripts did not make. Use an empty database.')
    return plain


def widen_sign_in_tables(address, columns):
    """On a plain Postgres the stand-in has only a few columns; add the rest of the backup's, as text, to hold them."""
    sql = []
    for table, names in columns.items():
        if table.startswith('auth.'):
            sql.append(f'create table if not exists {quoted(table)} ();')
            sql += [f'alter table {quoted(table)} add column if not exists "{n}" text;' for n in names]
    if sql:
        psql(address, '-f', '-', stdin='\n'.join(sql))


def load(address, data_file, tables, old_server):
    """One transaction: empty our tables of the rows the migrations seed, then put the backed-up rows in."""
    # replica: triggers and foreign keys do not run while loading (the rows were already checked when first written)
    start = 'set session_replication_role = replica;\n' + ''.join(
        f'delete from {quoted(t)};\n' for t in tables if t.startswith('public.'))
    with tempfile.TemporaryFile() as errors:
        run = subprocess.Popen([tool('psql'), '-X', '-w', '-q', '-1', '-v', 'ON_ERROR_STOP=1', '-f', '-'],
                               env=pg_env(address), stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=errors)
        try:
            run.stdin.write(start.encode())
            for line, table, _ in lines_with_table(data_file):
                if table is not None:
                    if table not in tables:
                        continue
                elif line.startswith(b"SELECT pg_catalog.setval(") and not line.startswith(b"SELECT pg_catalog.setval('public."):
                    continue
                elif old_server and line.startswith(b'SET transaction_timeout'):
                    continue
                run.stdin.write(line)
            run.stdin.close()
        except OSError:
            pass   # psql stopped early; its message says why
        if run.wait():
            errors.seek(0)
            message = clean(errors.read().decode('utf-8', 'replace'), address)
            if 'restrict' in message:
                message += '\n(Your psql is older than the pg_dump that made this backup: install the newest version.)'
            raise Stop('Loading the rows failed, so none were loaded:\n' + message)


def main():
    ap = argparse.ArgumentParser(description='Restore a backup into an empty database (address in RESTORE_DB_URL).')
    ap.add_argument('folder', help='a folder made by backup.py')
    ap.add_argument('--project', help='reference of the NEW Supabase project, to confirm it')
    ap.add_argument('--skip-unknown-tables', action='store_true',
                    help='leave out tables the migrations do not make (they were added by hand)')
    args = ap.parse_args()

    folder = Path(args.folder)
    if not (folder / 'manifest.json').is_file() or not (folder / 'data.sql.gz').is_file():
        raise Stop(f'{folder} is not a finished backup (manifest.json or data.sql.gz is missing).')
    manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
    address = read_address('RESTORE_DB_URL', writes=True)
    confirm_project(address, args.project, 'NEW, empty')
    if tool_version('psql') < manifest['pg_dump_version']:
        raise Stop(f'This backup needs psql version {manifest["pg_dump_version"]} or newer.')

    plain = check_empty(address)
    columns = {t: c for _, t, c in lines_with_table(folder / 'data.sql.gz') if c}
    print(f'Restoring the backup of {manifest["made_at"]} into {address.label()}')
    if plain:
        add_stand_in(address)
        widen_sign_in_tables(address, columns)
    todo = pending_migrations(address)
    print(f'Building the tables ({len(todo)} migrations):')
    apply_migrations(address, todo)

    have = {r[0] for r in rows(address, "select schemaname || '.' || tablename from pg_tables;")}
    wanted = [t for t in columns if not t.startswith(NOT_LOADED)]
    unknown = [t for t in wanted if t not in have]
    if unknown:
        if not args.skip_unknown_tables:
            raise Stop('The backup has tables the migrations do not make: ' + ', '.join(unknown) + '.\nThey were probably '
                       f'added by hand. Use the repository as it was then (git checkout {manifest.get("git_commit") or "?"}), '
                       'or add --skip-unknown-tables to leave them out.')
        print('Left out (not made by the migrations): ' + ', '.join(unknown))
    tables = [t for t in wanted if t in have]

    print(f'Loading rows into {len(tables)} tables ...')
    load(address, folder / 'data.sql.gz', set(tables), server_version(address) < 17)
    psql(address, '-c', 'analyze')

    print('Counting every table ...')
    got = dict(rows(address, ' union all '.join(f'select {literal(t)}, count(*) from {quoted(t)}' for t in tables) + ';'))
    wrong = [f'  {t}: backup {manifest["rows"][t]}, database {got[t]}' for t in tables if int(got[t]) != manifest['rows'][t]]
    if wrong:
        raise Stop('The row counts do not match the backup:\n' + '\n'.join(wrong))
    print(f'\nDone: {len(tables)} tables match the backup, {sum(manifest["rows"][t] for t in tables)} rows, '
          f'{manifest["rows"].get("auth.users", 0)} accounts.')
    if manifest.get('stored_files'):
        print(f'Still to do: the {manifest["stored_files"]} uploaded files (python tools/ops/files.py upload ...).')
    if not address.local:
        print('Still to do: the dashboard settings and the website settings (docs/ops/backup-and-restore.md, step 4).')


if __name__ == '__main__':
    run_script(main)
