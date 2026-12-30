#!/usr/bin/env python3
"""Is the site working, and its database? Only reads, with the public key that every visitor's browser gets anyway.

    python tools/ops/health.py                       checks https://supademy.netlify.app
    python tools/ops/health.py --site https://...    another copy, for example the staging site
    --supabase-url URL --key PUBLIC_KEY              check the database even while the site is down
                                                     (the anon or "publishable" key, never a secret key)
Ends with exit code 1 when something is wrong. Read docs/ops/health.md.
"""
import argparse, base64, json, os, re, sys, time, urllib.error, urllib.request
from urllib.parse import urljoin

from dblib import Stop, run_script

SLOW = 5.0   # seconds; slower than this is worth a look
# Tables a signed-out visitor must never get a row from.
PRIVATE = ['profiles', 'submissions', 'attempts', 'payments', 'guardianships', 'notifications', 'tutor_messages']
results = []


def report(state, name, detail=''):
    results.append(state)
    print(f'{state:<5} {name:<38} {detail}')
    if state == 'FAIL' and os.environ.get('GITHUB_ACTIONS') == 'true':
        print(f'::error title=Health check::{name}: {detail}')


def get(url, headers=None):
    """(status, headers, body, seconds). Status 0 = no answer at all."""
    request = urllib.request.Request(url, headers={'User-Agent': 'askolar-health-check', **(headers or {})})
    start = time.monotonic()
    try:
        with urllib.request.urlopen(request, timeout=30) as r:
            status, head, body = r.status, r.headers, r.read(3_000_000)
    except urllib.error.HTTPError as e:
        status, head, body = e.code, e.headers, e.read(100_000)
    except (OSError, ValueError) as e:
        status, head, body = 0, {}, str(getattr(e, 'reason', e)).encode()
    seconds = time.monotonic() - start
    if seconds > SLOW:
        report('WARN', 'slow answer', f'{seconds:.1f} s from {url.split("?")[0]}')
    return status, head, body, seconds


def as_json(body):
    try:
        return json.loads(body)
    except ValueError:
        return None


def what_happened(status, body):
    if status == 0:
        return 'no answer: ' + body.decode('utf-8', 'replace')[:150]
    if status == 503 and re.search(rb'usage_exceeded|Site not available|paused', body):
        return 'Netlify has PAUSED the site (usually the monthly credits are used up): Netlify -> Usage and billing'
    return f'answered {status}'


def key_kind(key):
    if key.startswith('sb_publishable_'):
        return 'public'
    if key.startswith('sb_secret_'):
        return 'secret'
    try:
        return 'public' if json.loads(base64.urlsafe_b64decode(key.split('.')[1] + '=='))['role'] == 'anon' else 'secret'
    except (IndexError, ValueError, KeyError):
        return 'unknown'


def check_site(site):
    """Returns (database address, public key) as the site hands them to browsers, or (None, None)."""
    status, head, body, seconds = get(site + '/')
    if status != 200 or b'<title>' not in body:
        report('FAIL', 'site: home page', what_happened(status, body))
    else:
        report('OK', 'site: home page', f'{seconds:.1f} s')
        missing = [h for h in ['X-Content-Type-Options', *(['Strict-Transport-Security'] if site.startswith('https') else [])]
                   if not head.get(h)]
        report('WARN' if missing else 'OK', 'site: security headers', 'missing ' + ', '.join(missing) if missing else '')
        parts = re.findall(r'(?:src|href)="(?!https?:|//|data:|#)([^"]+\.(?:js|css))"', body.decode('utf-8', 'replace'))
        broken = []
        for part in parts[:40]:
            part_status, part_head, _, _ = get(urljoin(site + '/', part))
            # a missing file can answer with the home page, so the type matters as much as the status
            if part_status != 200 or 'html' in (part_head.get('Content-Type') or ''):
                broken.append(part)
        if broken or not parts:
            report('FAIL', 'site: scripts and styles', 'did not load: ' + ', '.join(broken[:5]) if broken else 'none found')
        else:
            report('OK', 'site: scripts and styles', f'{len(parts)} files')

    status, head, body, _ = get(site + '/sw.js')
    ok = status == 200 and 'javascript' in (head.get('Content-Type') or '')
    report('OK' if ok else 'FAIL', 'site: offline helper (sw.js)', '' if ok else what_happened(status, body))
    status, _, body, _ = get(site + '/health-check-school')
    report('OK' if status == 200 else 'FAIL', 'site: a school address opens the app', '' if status == 200 else what_happened(status, body))
    status, _, _, _ = get(site + '/README.md')
    if status in (200, 404):   # any other answer says nothing about this, and the lines above already show the trouble
        report('OK' if status == 404 else 'WARN', 'site: repository files stay private', '' if status == 404 else 'README.md is published')

    url = key = None
    status, _, body, _ = get(site + '/api/config')
    settings = as_json(body) if status == 200 else None
    if not isinstance(settings, dict) or not settings.get('supabaseUrl') or not settings.get('supabaseAnonKey'):
        report('FAIL', 'site: public settings (/api/config)',
               'no database address or key: check SUPABASE_URL and SUPABASE_ANON_KEY in Netlify' if settings is not None
               else what_happened(status, body))
    elif key_kind(settings['supabaseAnonKey']) == 'secret':
        report('FAIL', 'site: public settings (/api/config)', 'DANGER: it hands out a SECRET key. Replace that key in '
               'Supabase now, and put the public (anon) key in SUPABASE_ANON_KEY.')
    else:
        report('OK', 'site: public settings (/api/config)', 'the key it hands out is the public one')
        url, key = settings['supabaseUrl'].rstrip('/'), settings['supabaseAnonKey']

    # Signed out, the setup check refuses (401) once an admin exists; to know that, the function has to read the database.
    status, _, body, _ = get(site + '/api/setup')
    answer = as_json(body)
    if status == 401 and isinstance(answer, dict) and answer.get('adminOnly'):
        report('OK', 'site: server functions', 'they reach the database')
    elif status == 200 and isinstance(answer, dict) and answer.get('firstRun'):
        report('WARN', 'site: server functions', 'no admin yet, or they cannot read the database (SUPABASE_SERVICE_ROLE_KEY)')
    else:
        report('FAIL', 'site: server functions', what_happened(status, body))
    return url, key


def check_database(url, key):
    headers = {'apikey': key}
    if not key.startswith('sb_'):
        headers['Authorization'] = 'Bearer ' + key
    status, _, body, seconds = get(url + '/auth/v1/health', headers)
    report('OK' if status == 200 else 'FAIL', 'database: sign-in service', f'{seconds:.1f} s' if status == 200 else what_happened(status, body))
    status, _, body, seconds = get(url + '/rest/v1/subjects?select=id&limit=1', headers)
    found = as_json(body) if status == 200 else None
    if found:
        report('OK', 'database: reading', f'{seconds:.1f} s')
    else:
        report('FAIL', 'database: reading', what_happened(status, body) if status != 200 else 'the subjects list is empty')

    open_tables, unknown = [], []
    for table in PRIVATE:
        status, _, body, _ = get(f'{url}/rest/v1/{table}?select=*&limit=1', headers)
        if status == 200 and as_json(body):
            open_tables.append(table)
        elif status not in (200, 401, 403):
            unknown.append(f'{table} ({status})')
    if open_tables:
        report('FAIL', 'database: private tables', 'VISITORS CAN READ: ' + ', '.join(open_tables) + '. See docs/ops/health.md.')
    elif unknown:
        report('WARN', 'database: private tables', 'could not check ' + ', '.join(unknown))
    else:
        report('OK', 'database: private tables', 'visitors get no rows')


def main():
    ap = argparse.ArgumentParser(description='Read-only health check of the site and the database.')
    ap.add_argument('--site', default='https://supademy.netlify.app')
    ap.add_argument('--supabase-url', default='')
    ap.add_argument('--key', default='', help='the PUBLIC key (anon or publishable)')
    args = ap.parse_args()
    if args.key and key_kind(args.key) != 'public':
        raise Stop('--key must be the public key (anon or publishable). This check never needs a secret key.')
    if bool(args.key) != bool(args.supabase_url):
        raise Stop('Give --supabase-url and --key together.')
    site = args.site.rstrip('/')
    if not re.match(r'https://|http://(localhost|127\.0\.0\.1)', site):
        raise Stop('--site must start with https://')

    print(f'Checking {site}')
    url, key = check_site(site)
    url, key = args.supabase_url.rstrip('/') or url, args.key or key
    if url and key:
        check_database(url, key)
    else:
        report('WARN', 'database', 'not checked: the site did not say where it is (use --supabase-url and --key)')
    fails, warns = results.count('FAIL'), results.count('WARN')
    print(f'\n{fails} problem(s), {warns} warning(s), {results.count("OK")} fine.')
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    run_script(main)
