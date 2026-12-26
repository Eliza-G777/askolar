#!/usr/bin/env python3
"""Backs up the database into a new folder on this computer. It only reads the database.

    set BACKUP_DB_URL to the database address, then:   python tools/ops/backup.py
    --out FOLDER   where to keep backups (default: the folder askolar-backups in your home folder)

The folder holds personal information about students: keep it private. It does NOT hold uploaded files, secrets or
dashboard settings. Read docs/ops/backup-and-restore.md.
"""
import argparse, gzip, json, os, re, subprocess, sys, tempfile
from datetime import datetime, timezone
from pathlib import Path

from dblib import (REPO, Stop, clean, has_table, pg_env, psql, read_address, run_script, server_version, tool,
                   tool_version)

# Every table of ours, plus the parts of Supabase's own tables that hold people and their files.
# One pg_dump run reads them all at the same moment, so the rows agree with each other.
DATA = ['public.*', 'auth.users', 'auth.identities', 'auth.mfa_factors', 'storage.buckets', 'storage.objects',
        'supabase_migrations.schema_migrations']
COPY = re.compile(rb'^COPY (\S+) \(.*\) FROM stdin;\s*$')


def dump(address, options, target, counts=None):
    """pg_dump into a compressed file. With counts, notes how many rows of each table went into it."""
    with tempfile.TemporaryFile() as errors, gzip.open(target, 'wb') as out:
        run = subprocess.Popen([tool('pg_dump'), '-w', '--no-owner', '--encoding=UTF8', *options],
                               env=pg_env(address), stdout=subprocess.PIPE, stderr=errors)
        table = None
        for line in run.stdout:
            if counts is None:
                out.write(line)
                continue
            # rows never hold a raw line break (it is written as \n), so Windows line endings can safely be made plain
            if line.endswith(b'\r\n'):
                line = line[:-2] + b'\n'
            out.write(line)
            if table is None:
                start = COPY.match(line)
                if start:
                    table = start.group(1).decode().replace('"', '')
                    counts[table] = 0
            elif line == b'\\.\n':
                table = None
            else:
                counts[table] += 1
        if run.wait():
            errors.seek(0)
            raise Stop('pg_dump failed:\n' + clean(errors.read().decode('utf-8', 'replace'), address))


def commit():
    try:
        return subprocess.run(['git', '-C', str(REPO), 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
    except OSError:
        return ''


def main():
    ap = argparse.ArgumentParser(description='Back up the database (address in BACKUP_DB_URL).')
    ap.add_argument('--out', default=str(Path.home() / 'askolar-backups'), help='where to keep backups')
    args = ap.parse_args()
    base = Path(args.out).expanduser().resolve()
    if base == REPO or REPO in base.parents:
        raise Stop('Backups hold personal information and must not be inside the repository (it could be committed). '
                   'Choose another folder with --out.')
    address = read_address('BACKUP_DB_URL')
    server, dumper = server_version(address), tool_version('pg_dump')
    if dumper < server:
        raise Stop(f'Your pg_dump is version {dumper} but the database is version {server}. Install the PostgreSQL '
                   f'{server} (or newer) command line tools.')

    folder = base / datetime.now().strftime('%Y-%m-%d_%H%M%S')
    folder.mkdir(parents=True, mode=0o700)
    print(f'Backing up {address.label()} into {folder}')

    counts = {}
    dump(address, ['--data-only', *(f'--table={t}' for t in DATA)], folder / 'data.sql.gz', counts)
    if 'auth.users' not in counts or 'public.profiles' not in counts:
        raise Stop('The sign-in accounts or the profiles are missing from the dump, so this is not a usable backup. '
                   'Use the address of the "postgres" user.')
    # what the database really looks like today, to compare with the migrations if a restore ever fails
    dump(address, ['--schema-only', '--schema=public'], folder / 'structure.sql.gz')

    files = 0
    if has_table(address, 'storage.objects'):
        listing = psql(address, '-f', '-', stdin="copy (select o.bucket_id, o.name, to_jsonb(o) #>> '{metadata,size}' as size, "
                       "to_jsonb(o) #>> '{metadata,mimetype}' as type, o.created_at from storage.objects o order by 1, 2) "
                       'to stdout with (format csv, header true);')
        (folder / 'files.csv').write_text(listing, encoding='utf-8', newline='')
        files = counts.get('storage.objects', 0)

    # written last: a folder without it is a backup that did not finish
    manifest = {'format': 1, 'made_at': datetime.now(timezone.utc).isoformat(timespec='seconds'),
                'source': address.ref or ('this computer' if address.local else 'another server'),
                'server_version': server, 'pg_dump_version': dumper, 'git_commit': commit(),
                'accounts': counts['auth.users'], 'stored_files': files, 'rows': counts}
    (folder / 'manifest.json').write_text(json.dumps(manifest, indent=1), encoding='utf-8')

    size = sum(f.stat().st_size for f in folder.iterdir())
    print(f'\nDone: {sum(counts.values())} rows in {len(counts)} tables, {counts["auth.users"]} accounts, '
          f'{size / 1e6:.1f} MB, in {folder}')
    if files:
        print(f'NOT included: the {files} uploaded files themselves (only their names, in files.csv).\n'
              f'  Copy them too:  python tools/ops/files.py download "{folder}"')
    print('NOT included: secrets and dashboard settings (see docs/ops/backup-and-restore.md).\n'
          'Keep this folder private: it holds personal information and password fingerprints.')


if __name__ == '__main__':
    run_script(main)
