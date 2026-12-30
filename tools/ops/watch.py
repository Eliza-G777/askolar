#!/usr/bin/env python3
"""Tells you once when Supademy stops answering, and once when it answers again.

GitHub runs this every hour (.github/workflows/health-watch.yml), and only after you switch it on: docs/ops/health.md.
It asks for the home page, the public settings, the sign-in service and one row of the public subjects list, with the
public key every visitor's browser gets. The message is an issue of the repository, which GitHub also sends you by email;
the issue is closed again when the site is back. While something stays broken there is one issue, not one every hour.

    python tools/ops/watch.py --dry-run          only says what it found; writes nothing
"""
import argparse, json, os, re, time, urllib.error, urllib.request

import health
from dblib import Stop, run_script

LABEL = 'site-down'
PAUSE = 90   # seconds before looking a second time: one lost answer is not an outage


def look(site):
    """What is wrong, in plain words. Never names tables, keys or addresses: the repository is public."""
    status, _, body, _ = health.get(site + '/')
    if status != 200 or b'<title>' not in body:
        paused = 'PAUSED' in health.what_happened(status, body)
        return ['Netlify has paused the site, usually because the monthly credits are used up. Open Netlify, then Usage and billing.'
                if paused else 'The website does not open. Open Netlify and look at the latest deploy.']
    wrong = []
    status, _, body, _ = health.get(site + '/api/config')
    settings = health.as_json(body) if status == 200 else None
    if not isinstance(settings, dict) or not settings.get('supabaseUrl') or not settings.get('supabaseAnonKey'):
        return ['The website opens, but its server functions do not answer. Open Netlify, then Logs, then Functions.']
    url, key = settings['supabaseUrl'].rstrip('/'), settings['supabaseAnonKey']
    if health.key_kind(key) != 'public':
        return ['The public settings need your attention now. Run the full health check on your own computer: python tools/ops/health.py']
    headers = {'apikey': key, **({} if key.startswith('sb_') else {'Authorization': 'Bearer ' + key})}
    if health.get(url + '/auth/v1/health', headers)[0] != 200:
        wrong.append('People cannot sign in: the sign-in service does not answer. Open Supabase and see whether the project is paused.')
    status, _, body, _ = health.get(url + '/rest/v1/subjects?select=id&limit=1', headers)
    if status != 200 or not health.as_json(body):
        wrong.append('The database does not answer. Open Supabase, then see https://status.supabase.com.')
    return wrong


def look_twice(site, look=look, sleep=time.sleep):
    """Only trouble that is still there after a short wait counts."""
    first = look(site)
    if not first:
        return []
    sleep(PAUSE)
    return look(site)


class GitHub:
    def __init__(self, repo, token):
        if not re.fullmatch(r'[\w.-]+/[\w.-]+', repo or '') or not token:
            raise Stop('This runs on GitHub, which gives it the repository and a token. On your computer use --dry-run.')
        self.repo, self.token = repo, token

    def ask(self, method, path, data=None):
        request = urllib.request.Request(f'https://api.github.com/repos/{self.repo}{path}', method=method,
                                         data=None if data is None else json.dumps(data).encode(),
                                         headers={'Authorization': f'Bearer {self.token}', 'Accept': 'application/vnd.github+json', 'User-Agent': 'askolar-watch'})
        try:
            with urllib.request.urlopen(request, timeout=30) as r:
                return json.loads(r.read() or b'null')
        except urllib.error.HTTPError as e:
            raise Stop(f'GitHub answered {e.code} to {method} {path.split("?")[0]}')
        except OSError as e:
            raise Stop(f'GitHub could not be reached: {e}')


def tell(gh, wrong, owner, run_url=''):
    """Opens, leaves alone or closes the one issue. Returns what was done."""
    found = [i for i in gh.ask('GET', f'/issues?state=open&labels={LABEL}&per_page=20') if 'pull_request' not in i]
    if wrong:
        if found:
            return 'already told'
        text = '\n'.join(['The hourly check found this twice, a short time apart:', '', *(f'- {w}' for w in wrong), '',
                          'What to do is in `docs/ops/health.md` and `docs/runbook.md`. This closes by itself when everything answers again.',
                          *(['', f'Check: {run_url}'] if run_url else [])])
        issue = {'title': 'Supademy is not answering as it should', 'body': text, 'labels': [LABEL]}
        try:
            gh.ask('POST', '/issues', {**issue, 'assignees': [owner]} if owner else issue)
        except Stop:
            if not owner:
                raise
            gh.ask('POST', '/issues', issue)   # an organisation cannot be given an issue
        return 'told'
    for i in found:
        gh.ask('POST', f"/issues/{i['number']}/comments", {'body': 'Everything answers again.'})
        gh.ask('PATCH', f"/issues/{i['number']}", {'state': 'closed'})
    return 'told that it is back' if found else 'nothing to tell'


def main():
    ap = argparse.ArgumentParser(description='Hourly watch: one message when Supademy breaks, one when it is back.')
    ap.add_argument('--site', default='https://supademy.netlify.app')
    ap.add_argument('--dry-run', action='store_true')
    args = ap.parse_args()
    site = args.site.rstrip('/')
    if not re.match(r'https://|http://(localhost|127\.0\.0\.1)', site):
        raise Stop('--site must start with https://')
    wrong = look_twice(site)
    print('\n'.join(wrong) if wrong else 'Everything answers.')
    if args.dry_run:
        return
    env = os.environ
    repo = env.get('GITHUB_REPOSITORY', '')
    run_url = f"{env.get('GITHUB_SERVER_URL', 'https://github.com')}/{repo}/actions/runs/{env['GITHUB_RUN_ID']}" if env.get('GITHUB_RUN_ID') else ''
    print(tell(GitHub(repo, env.get('GITHUB_TOKEN', '')), wrong, repo.split('/')[0], run_url))


if __name__ == '__main__':
    run_script(main)
