"""packages/contracts/db.json: every table, view, column and callable function of the database, as the migrations
build it, and db.d.ts, the same as TypeScript types (for editors and // @ts-check).
The website, the app and the server functions are checked against db.json (tests/contracts/check_calls.mjs).
Also checks that the database follows the shared rules in packages/contracts/rules.json.

    python tools/gen-db-contract.py            write the file
    python tools/gen-db-contract.py --check    fail if the committed file is out of date
    python tools/gen-db-contract.py --db NAME  read a database that is already built (the SQL tests leave one)

Needs psql and a Postgres you can create databases on (the usual PG* variables, as backend/tests/run_sql_tests.sh).
It never touches a hosted project: it only reads and builds databases on the server the PG* variables name."""
import json, os, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BACKEND = ROOT / 'backend'
OUT = ROOT / 'packages' / 'contracts' / 'db.json'
TYPES = ROOT / 'packages' / 'contracts' / 'db.d.ts'
RULES = ROOT / 'packages' / 'contracts' / 'rules.json'
ENV = {**os.environ, 'PGOPTIONS': (os.environ.get('PGOPTIONS', '') + ' -c client_min_messages=warning').strip()}

def psql(*args, db):
    r = subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-q', '-d', db, *args], cwd=BACKEND, env=ENV, capture_output=True, text=True, encoding='utf-8')
    if r.returncode:
        sys.exit(f'psql failed: {r.stderr.strip()[:800]}')
    return r.stdout

def build(db):
    psql('-c', f'drop database if exists {db}', '-c', f'create database {db}', db='postgres')
    base = 'supabase/migrations/20261128120000_brana_stem_base.sql'
    steps = ['tests/sql/mock_supabase.sql', base, 'tests/sql/seed_before_foundation.sql']
    steps += sorted(p.relative_to(BACKEND).as_posix() for p in (BACKEND / 'supabase' / 'migrations').glob('*.sql'))
    for f in steps:
        psql('-f', f, db=db)

# names starting with pg_temp and functions that belong to an extension are not part of the app's contract
TABLES = """
select coalesce(json_object_agg(c.relname, json_build_object(
  'kind', case c.relkind when 'r' then 'table' when 'p' then 'table' when 'v' then 'view' else 'materialized view' end,
  'columns', (select coalesce(json_object_agg(a.attname, format_type(a.atttypid, a.atttypmod) order by a.attnum), '{}'::json)
              from pg_attribute a where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped),
  'notNull', (select coalesce(json_agg(a.attname order by a.attnum), '[]'::json)
              from pg_attribute a where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped and a.attnotnull)) order by c.relname), '{}'::json)
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p', 'v', 'm')
"""
FUNCTIONS = """
with f as (
  select p.proname as name, p.pronargdefaults as defaults, p.prosecdef as definer, p.prorettype = 'trigger'::regtype as is_trigger,
         format_type(p.prorettype, null) as returns,
         case when p.proargmodes is null then coalesce(p.proargnames, '{}'::text[])
              else coalesce((select array_agg(p.proargnames[i] order by i) from generate_subscripts(p.proargmodes, 1) i
                             where p.proargmodes[i] in ('i', 'b', 'v')), '{}'::text[]) end as args,
         p.pronargs as nargs,
         (select coalesce(array_agg(format_type(t, null) order by i), '{}'::text[]) from unnest(p.proargtypes::oid[]) with ordinality x(t, i)) as argtypes
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prokind = 'f'
    and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e'))
select coalesce(json_object_agg(name, overloads order by name), '{}'::json)
from (select name, json_agg(json_build_object('args', args[1:nargs], 'types', argtypes, 'required', nargs - defaults, 'returns', returns,
                                                'definer', definer) order by nargs, args::text, argtypes::text) as overloads
      from f where not is_trigger group by name) x
"""

def read(db):
    q = lambda sql: json.loads(psql('-At', '-c', sql, db=db))
    return {'about': 'Made by tools/gen-db-contract.py from the migrations. Do not edit by hand.',
            'tables': q(TABLES), 'functions': q(FUNCTIONS)}

TS = {'boolean': 'boolean', 'json': 'Json', 'jsonb': 'Json', 'integer': 'number', 'bigint': 'number', 'smallint': 'number',
      'numeric': 'number', 'real': 'number', 'double precision': 'number'}

def ts(pg):
    if pg.endswith('[]'):
        return ts(pg[:-2]) + '[]'
    return TS.get(pg.split('(')[0], 'string')   # text, uuid, dates, times and enums travel as text

def types(d):
    lines = ['// Made by tools/gen-db-contract.py from the migrations. Do not edit by hand.',
             'export type Json = string | number | boolean | null | { [key: string]: Json } | Json[];', '', 'export interface Tables {']
    for name, t in d['tables'].items():
        cols = '; '.join(f"{c}: {ts(k)}{'' if c in t['notNull'] else ' | null'}" for c, k in t['columns'].items())
        lines.append(f'  {name}: {{ {cols} }};')
    lines += ['}', '', '// the parameters of each function; "?" marks one with a default', 'export interface FunctionArgs {']
    for name, overloads in d['functions'].items():
        shapes = ['{ ' + '; '.join(f"{a}{'' if i < o['required'] else '?'}: {ts(o['types'][i])}" for i, a in enumerate(o['args'])) + ' }' if o['args'] else 'Record<string, never>' for o in overloads]
        lines.append(f"  {name}: {' | '.join(shapes)};")
    lines += ['}', '', 'export type TableName = keyof Tables;', 'export type FunctionName = keyof FunctionArgs;', '']
    return '\n'.join(lines)

def quote(text):
    return "'" + text.replace("'", "''") + "'"

def check_rules(db):
    """The database's own copies of packages/contracts/rules.json."""
    rules = json.loads(RULES.read_text(encoding='utf-8'))
    q = lambda sql: psql('-At', '-c', sql, db=db).strip()
    failed = []
    def ok(cond, msg):
        if not cond:
            failed.append(msg)
        print(('ok   ' if cond else 'FAIL ') + msg)
    link = rules['appLink']
    # every check constraint and function that tests for an in-app link
    texts = json.loads(q("""select coalesce(json_agg(t), '[]') from (
        select conrelid::regclass::text || ' (check)' as name, pg_get_constraintdef(oid) as src from pg_constraint
          where contype = 'c' and connamespace = 'public'::regnamespace and pg_get_constraintdef(oid) like '%^#%'
        union all select proname || '()', prosrc from pg_proc where pronamespace = 'public'::regnamespace and prosrc like '%^#%') t"""))
    found = [(t['name'], p) for t in texts for p in re.findall(r"'(\^#[^']*)'", t['src']) if '/' in p]   # colour patterns have no "/"
    wrong = [f'{n}: {p}' for n, p in found if p != link['pattern']]
    ok(len(found) >= 3 and not wrong, f'database: {len(found)} copies of the link pattern, all the same' + (': ' + '; '.join(wrong) if wrong else ''))
    verdicts = q('select ' + ', '.join(f"{quote(x)} ~ {quote(link['pattern'])}" for x in link['good'] + link['bad']))
    ok(verdicts.split('|') == ['t'] * len(link['good']) + ['f'] * len(link['bad']), 'database: the link examples are accepted and refused as written')
    kinds = rules['notificationKinds']
    got = q('select ' + ', '.join(f'public.notification_group({quote(k)})' for k in kinds)).split('|')
    off = [f'{k}: {g} instead of {w}' for (k, w), g in zip(kinds.items(), got) if g != w]
    ok(not off, 'database: notification_group() groups every example kind as written' + (': ' + '; '.join(off) if off else ''))
    values = lambda sql: re.findall(r"'([^']*)'::text", q(sql))
    groups = values("select pg_get_constraintdef(oid) from pg_constraint where conrelid = 'public.notification_prefs'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%grp%'")
    ok(sorted(groups) == sorted(rules['notificationGroups']), f'database: notification settings allow exactly the groups {groups}')
    roles = values("select pg_get_constraintdef(oid) from pg_constraint where conname = 'profiles_role_check'")
    ok(sorted(roles) == sorted(rules['profileRoles']), f'database: the profile roles are {roles}')
    reserved = q('select array_to_string(public.reserved_school_names(), chr(44))').split(',')
    ok(reserved == rules['reservedSchoolNames']['names'], 'database: the addresses no school may take are as written')
    if failed:
        sys.exit(f'{len(failed)} rule(s) in the database differ from packages/contracts/rules.json')

def main():
    args = sys.argv[1:]
    db = args[args.index('--db') + 1] if '--db' in args else 'askolar_contract'
    if '--db' not in args:
        build(db)
    check_rules(db)
    data = read(db)
    text = json.dumps(data, indent=1, ensure_ascii=False, sort_keys=False) + '\n'
    outputs = {OUT: text, TYPES: types(data)}
    if '--check' in args:
        stale = [p.name for p, want in outputs.items() if (p.read_text(encoding='utf-8') if p.exists() else '').replace('\r\n', '\n') != want]
        if stale:
            sys.exit(f"packages/contracts: {', '.join(stale)} out of date: run python tools/gen-db-contract.py and commit")
        print('packages/contracts/db.json and db.d.ts match the migrations')
        return
    for p, want in outputs.items():
        p.write_text(want, encoding='utf-8', newline='\n')
    print(f"wrote packages/contracts/db.json and db.d.ts: {len(data['tables'])} tables and views, {len(data['functions'])} functions")

if __name__ == '__main__':
    main()
