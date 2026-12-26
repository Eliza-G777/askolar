#!/usr/bin/env python3
"""Builds a STAGING database (a practice copy with no real people) from the migrations, or brings it up to date.

    set STAGING_DB_URL to the staging project's database address, then:
    python tools/ops/staging.py --project <reference of the staging project>
    --check   only say what would be done; change nothing

It refuses a live project, an address that is not the project named with --project, and a database with accounts that
are not test accounts. Read docs/ops/staging.md.
"""
import argparse, os

from dblib import (LIVE_LOGIN_DOMAINS, Stop, add_stand_in, applied_versions, apply_migrations, confirm_project,
                   has_table, literal, migrations, pending_migrations, read_address, rows, run_script, value)


def real_accounts(address, own):
    """(how many, "3 at gmail.com, ...") for the accounts that are not test accounts.

    A test account: an address that can never receive mail (.test, .example, .invalid, .local, example.com), a demo
    person made by tools/pilot/accounts.mjs, or one the owner listed in STAGING_OWN_ACCOUNTS.
    """
    allowed = [x.strip().lower() for x in own.split(',') if x.strip()]
    for entry in allowed:
        if entry.split('@')[-1] in LIVE_LOGIN_DOMAINS:
            raise Stop(f'Real people sign in with {entry.split("@")[-1]} on the live site: it cannot be listed as a test account.')
    array = lambda items: 'array[' + ', '.join(map(literal, items)) + ']::text[]'
    domains = [e[1:] for e in allowed if e.startswith('@')]
    emails = [e for e in allowed if not e.startswith('@')]
    found = rows(address, f"""
        select x.domain, count(*) from auth.users u,
               lateral (select lower(coalesce(u.email, '')) as email, lower(split_part(coalesce(u.email, ''), '@', 2)) as domain) x
         where coalesce(u.raw_app_meta_data ->> 'askolar_demo', '') = ''
           and x.domain !~ '(^|[.])(test|example|invalid|localhost|local)$'
           and x.domain not in ('example.com', 'example.org', 'example.net')
           and x.email <> all ({array(emails)}) and x.domain <> all ({array(domains)})
         group by 1 order by 2 desc;""")
    return sum(int(n) for _, n in found), ', '.join(f'{n} at {d or "(no email)"}' for d, n in found)


def main():
    ap = argparse.ArgumentParser(description='Build or update the staging database (address in STAGING_DB_URL).')
    ap.add_argument('--project', help='reference of the STAGING Supabase project, to confirm it')
    ap.add_argument('--check', action='store_true', help='only say what would be done')
    args = ap.parse_args()

    address = read_address('STAGING_DB_URL', writes=True)
    confirm_project(address, args.project, 'STAGING')
    plain = not has_table(address, 'auth.users')
    if plain and not address.local:
        raise Stop('This database has no sign-in tables (auth.users), so it is not a Supabase project.')
    if not plain:
        count, where = real_accounts(address, os.environ.get('STAGING_OWN_ACCOUNTS', ''))
        if count:
            raise Stop(f'This database has {count} account(s) that are not test accounts: {where}.\nStaging must never '
                       'hold real people. If every one of them is your own test sign-in, list them in STAGING_OWN_ACCOUNTS '
                       '(separated by commas). If any belongs to a real person, this is not a staging database: stop here.')

    pending = pending_migrations(address)
    print(f'{address.label()}: {len(migrations()) - len(pending)} migrations are already there, {len(pending)} to apply.')
    if args.check:
        for f in pending:
            print('  ' + f.name)
        print('Nothing was changed (--check).')
        return
    if plain:
        add_stand_in(address)
    apply_migrations(address, pending)
    unknown = applied_versions(address) - {f.name.split('_')[0] for f in migrations()}
    if unknown:
        print('Note: the database also has migrations this copy of the repository does not: ' + ', '.join(sorted(unknown)))
    tables = value(address, "select count(*) from pg_tables where schemaname = 'public';")
    print(f'\nDone: {tables} tables. Next: docs/ops/staging.md, step 4 (point the staging site at this project).')


if __name__ == '__main__':
    run_script(main)
