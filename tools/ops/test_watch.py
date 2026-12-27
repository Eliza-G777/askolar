"""The hourly watch: when it writes, when it stays quiet, and that it says nothing private. No network needed.

    python tools/ops/test_watch.py
"""
import json
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))

import health   # noqa: E402
import watch    # noqa: E402
from dblib import Stop   # noqa: E402

passed = 0


def check(what, ok):
    global passed
    if not ok:
        sys.exit(f'FAILED: {what}')
    passed += 1


class Fake:
    """GitHub with a list of issues; [org] refuses to give an issue to somebody."""
    def __init__(self, issues=(), org=False):
        self.issues, self.org, self.sent = list(issues), org, []

    def ask(self, method, path, data=None):
        if method == 'GET':
            return self.issues
        if self.org and data.get('assignees'):
            raise Stop('422')
        self.sent.append((method, path, data))


OPEN = {'number': 7}
gh = Fake()
check('writes when something breaks', watch.tell(gh, ['The database does not answer.'], 'owner') == 'told' and len(gh.sent) == 1)
check('the owner gets it', gh.sent[0][2]['assignees'] == ['owner'] and gh.sent[0][2]['labels'] == [watch.LABEL])
gh = Fake([OPEN])
check('does not write every hour', watch.tell(gh, ['x'], 'owner') == 'already told' and not gh.sent)
check('says when it is back, and closes', watch.tell(gh, [], 'owner') == 'told that it is back' and [m for m, _, _ in gh.sent] == ['POST', 'PATCH'] and gh.sent[1][2] == {'state': 'closed'})
gh = Fake()
check('quiet while all is well', watch.tell(gh, [], 'owner') == 'nothing to tell' and not gh.sent)
gh = Fake(org=True)
check('an organisation still gets the message', watch.tell(gh, ['x'], 'org') == 'told' and 'assignees' not in gh.sent[0][2])
gh = Fake([{'number': 8, 'pull_request': {}}])
check('a pull request with the label is not the issue', watch.tell(gh, ['x'], 'o') == 'told')

waits, answers = [], [['x'], []]
check('one lost answer is not an outage', watch.look_twice('s', look=lambda _: answers.pop(0), sleep=waits.append) == [] and waits == [watch.PAUSE])
check('no second look when all is well', watch.look_twice('s', look=lambda _: [], sleep=waits.append) == [] and len(waits) == 1)

SITE, DB, KEY = 'https://site.example', 'https://ref.example', 'sb_publishable_abc'


def world(**changed):
    answers = {SITE + '/': (200, b'<title>x</title>'), SITE + '/api/config': (200, json.dumps({'supabaseUrl': DB, 'supabaseAnonKey': KEY}).encode()),
               DB + '/auth/v1/health': (200, b'{}'), DB + '/rest/v1/subjects?select=id&limit=1': (200, b'[{"id":"physics"}]')}
    answers.update({k: v for k, v in changed.get('put', {}).items()})
    health.get = lambda url, headers=None: (*answers[url][:1], {}, answers[url][1], 0.1)
    return watch.look(SITE)


check('all well', world() == [])
check('a paused site is named', 'paused' in world(put={SITE + '/': (503, b'usage_exceeded')})[0])
check('no answer at all', 'does not open' in world(put={SITE + '/': (0, b'timed out')})[0])
check('functions down', 'server functions' in world(put={SITE + '/api/config': (502, b'')})[0])
check('sign-in and database apart', len(world(put={DB + '/auth/v1/health': (500, b''), DB + '/rest/v1/subjects?select=id&limit=1': (500, b'')})) == 2)
check('an empty subjects list is trouble', len(world(put={DB + '/rest/v1/subjects?select=id&limit=1': (200, b'[]')})) == 1)
for put in [{SITE + '/api/config': (200, json.dumps({'supabaseUrl': DB, 'supabaseAnonKey': 'sb_secret_zzz'}).encode())}, {DB + '/auth/v1/health': (500, KEY.encode())}]:
    said = ' '.join(world(put=put))
    check('says something, and no address or key', said and not any(x in said for x in ('ref.example', 'sb_', 'zzz')))

print(f'OK: {passed} checks passed')
