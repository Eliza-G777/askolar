"""The refusals that keep these scripts away from the live project. No database or network needed.

    python tools/ops/test_guards.py
"""
import hashlib
import os
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))

from dblib import LIVE_PROJECTS, Stop, confirm_project, parse_address, read_address, refuse_live   # noqa: E402
from files import local_name       # noqa: E402
from staging import real_accounts  # noqa: E402

OTHER = 'abcdefghijklmnopqrst'
passed = 0


def check(what, ok):
    global passed
    if not ok:
        sys.exit(f'FAILED: {what}')
    passed += 1


def refused(what, action):
    try:
        action()
    except Stop:
        return check(what, True)
    check(what, False)


def direct(ref, rest=':5432/postgres'):
    return f'postgresql://postgres:[YOUR-PASSWORD]@db.{ref}.supabase.co{rest}'


def pooled(ref, port=5432):
    return f'postgresql://postgres.{ref}:[YOUR-PASSWORD]@aws-0-eu-central-1.pooler.supabase.com:{port}/postgres'


# the real live references are only fingerprints, so the refusals are tried with a made-up project added to the list
FAKE_LIVE = 'testliveprojectzzzzz'
LIVE_PROJECTS[hashlib.sha256(FAKE_LIVE.encode()).hexdigest()] = 'a test live project'
check('the two real live projects are listed', len(LIVE_PROJECTS) == 3 and all(len(k) == 64 for k in LIVE_PROJECTS))
for live in [FAKE_LIVE]:
    encoded = f'%{ord(live[0]):02x}{live[1:]}'
    for name, text in [('direct', direct(live)), ('pooler', pooled(live)), ('capitals', pooled(live.upper())),
                       ('percent-encoded', pooled(encoded)), ('project address', f'https://{live}.supabase.co')]:
        refused(f'live project refused ({name})', lambda text=text: refuse_live(text))
refuse_live(pooled(OTHER))
check('another project is accepted', parse_address(pooled(OTHER)).ref == OTHER)
check('direct address gives its project', parse_address(direct(OTHER)).ref == OTHER)

refused('an option that redirects the connection', lambda: parse_address(pooled(OTHER) + '?host=example.com'))
refused('not a database address', lambda: parse_address('mysql://someone@somewhere/db'))

os.environ['TEST_DB_URL'] = pooled(OTHER, 6543)
refused('transaction pooler', lambda: read_address('TEST_DB_URL'))
os.environ['TEST_DB_URL'] = pooled(FAKE_LIVE)
refused('writing to the live project', lambda: read_address('TEST_DB_URL', writes=True))

refused('project not named', lambda: confirm_project(parse_address(pooled(OTHER)), None, 'staging'))
refused('wrong project named', lambda: confirm_project(parse_address(pooled(OTHER)), 'z' * 20, 'staging'))
confirm_project(parse_address(pooled(OTHER)), OTHER, 'staging')

refused('a live sign-in domain listed as test', lambda: real_accounts(None, '@supademy.netlify.app'))

taken = set()
for bucket, name in [('b', '../../etc/x'), ('..', 'x'), ('b', 'C:\\x'), ('b', 'con.txt'), ('b', 'A.jpg'), ('b', 'a.jpg')]:
    path = local_name(bucket, name, taken)
    check(f'file name stays inside files/: {name!r} -> {path}',
          path.startswith('files/') and '..' not in path.split('/') and '\\' not in path and ':' not in path)
check('two names that differ only in capitals do not overwrite each other', len(taken) == 6)

print(f'OK: {passed} checks passed')
