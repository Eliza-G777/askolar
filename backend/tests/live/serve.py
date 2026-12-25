#!/usr/bin/env python3
"""A throwaway, local stand-in for a Supabase project, so the phone app's live code can run against a real database.

It builds a new database on a LOCAL Postgres (the Supabase stand-in, every migration, then the demo schools and the demo
tutor), serves it with PostgREST (the same API server Supabase uses, with the row rules applied), and writes a file with a
test token for each demo person. Then it keeps serving until you stop it.

    python backend/tests/live/serve.py --postgrest /path/to/postgrest --out /tmp/askolar-live.json

Postgres settings come from the usual PG* variables. It refuses any host that is not this computer, so it can never touch a
real project. The database it creates (default: askolar_app_live) is dropped and rebuilt on every run.
"""
import argparse, base64, hashlib, hmac, http.client, json, os, re, secrets, signal, subprocess, sys, tempfile, time, uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[2]
LOCAL_HOSTS = {'', 'localhost', '127.0.0.1', '::1'}


def psql(db, *args, text=None):
    cmd = ['psql', '-v', 'ON_ERROR_STOP=1', '-q', '-d', db, *args]
    r = subprocess.run(cmd, input=text, capture_output=True, text=True, encoding='utf-8')
    if r.returncode:
        sys.exit(f'psql failed ({" ".join(args)[:80]}):\n{r.stderr[-2000:]}')
    return r.stdout


def lit(value):
    """A safe SQL string literal."""
    return "'" + str(value).replace("'", "''") + "'"


def demo_people():
    """The people in the demo schools file: the accounts tools/pilot/accounts.mjs would make on a real project."""
    sql = (BACKEND / 'supabase/demo/load_demo_schools.sql').read_text(encoding='utf-8')
    doc = json.loads(sql.split('$pilot$')[1])
    return [p for school in doc for p in school['people']]


def add_user(db, uid, username, name, grade, ref=''):
    meta = {'username': username, 'full_name': name, 'grade': grade}
    app = {'brana': True, **({'askolar_demo': ref} if ref else {})}
    psql(db, '-c', 'insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values '
         f"({lit(uid)}, {lit(username + '@live.test')}, {lit(json.dumps(app))}::jsonb, {lit(json.dumps(meta))}::jsonb)")


# Screens the demo schools leave empty, filled in on this throwaway copy only.
EXTRAS = """
with e as (insert into public.exams (title, subject_id, grade, time_limit, pass_mark, max_attempts, published)
           values ('Live check: motion basics', 'physics', 'Grade 11', 20, 50, 2, true) returning id)
insert into public.exam_questions (exam_id, position, question, options, answer, points)
  select e.id, v.pos, v.q, v.opts::jsonb, v.ans, 1 from e,
    (values (1, 'Which is a unit of speed?', '["m/s","kg","N"]', 0), (2, 'Which is a unit of force?', '["J","N","W"]', 1),
            (3, 'Which is a unit of energy?', '["W","Pa","J"]', 2)) v(pos, q, opts, ans);
insert into public.report_cards (school_id, term_id, user_id, homeroom_comment, published, published_at)
  select t.school_id, t.id, p.id, 'Good work this term.', true, now() from public.school_terms t
    join public.profiles p on p.username = 'demo.liya' and p.school_id = t.school_id where t.is_current;
insert into public.classes (name, subject_id, grade, code, owner_id)
  select 'Live check: science club', 'physics', 'Grade 11', 'LIVE42', id from public.profiles where username = 'demo.bekele';
-- one open competition for a single person (the demo cups are all for teams)
insert into public.competitions (title, subject, kind, summary, starts_at, ends_at, status, visibility, team_min, team_max, created_by)
  select 'Live check: solo project', 'Physics', 'project', 'One person, one project.', now() - interval '1 day', now() + interval '5 days', 'published', 'public', 1, 1, id
  from public.profiles where username = 'demo.platform';
-- a project competition with a marking list, a judge from Tana, and one handed-in entry from Entoto
with c as (insert into public.competitions (title, subject, kind, summary, starts_at, ends_at, status, visibility, team_min, team_max, created_by)
           select 'Live check: project to judge', 'Physics', 'project', 'Judged by a teacher.', now() - interval '3 days', now() + interval '2 days', 'published', 'public', 1, 1, id
           from public.profiles where username = 'demo.platform' returning id),
     k as (insert into public.competition_criteria (competition_id, position, name, points) select id, v.pos, v.n, 10 from c, (values (1, 'Method'), (2, 'Explaining it')) v(pos, n)),
     j as (insert into public.competition_judges (competition_id, user_id) select c.id, p.id from c, public.profiles p where p.username = 'demo.bekele')
insert into public.competition_entries (competition_id, user_id, school_id, link, note, status, submitted_at)
  select c.id, p.id, p.school_id, 'https://example.org/ramp', 'We timed a trolley on a ramp.', 'submitted', now() from c, public.profiles p where p.username = 'demo.bethel';
-- one tutor course place that was paid for, so a parent has a payment to read
insert into public.payments (course_title, user_id, payer_id, amount_minor, provider, status, paid_at)
  select 'Live check: algebra course', c.id, g.id, 60000, 'manual', 'paid', now()
  from public.profiles c, public.profiles g where c.username = 'demo.liya' and g.username = 'demo.tigist';
"""


def build(db):
    psql('postgres', '-c', f'drop database if exists {db}', '-c', f'create database {db}')
    psql(db, '-f', str(BACKEND / 'tests/sql/mock_supabase.sql'))
    for f in sorted((BACKEND / 'supabase/migrations').glob('*.sql')):
        psql(db, '-f', str(f))
    # The first account on an empty project is the Askolar team, so it is made first.
    add_user(db, str(uuid.uuid5(uuid.NAMESPACE_DNS, 'demo.platform')), 'demo.platform', 'Platform Demo', '')  # first: the team
    people = demo_people()
    for p in people:
        add_user(db, p['id'], p['username'], p['name'], p.get('grade', ''), p['ref'])
    tutor = str(uuid.uuid5(uuid.NAMESPACE_DNS, 'demo.tutor'))
    add_user(db, tutor, 'demo.tutor', 'Meseret Demo-Alemu', '')
    admin = str(uuid.uuid5(uuid.NAMESPACE_DNS, 'demo.platform'))
    # Only the Askolar team may change a role, so the change is made as that account.
    psql(db, '-c', f"select set_config('request.jwt.claims', {lit(json.dumps({'sub': admin}))}, false)",
         '-c', f"update public.profiles set role = 'tutor' where id = {lit(tutor)}")
    psql(db, '-f', str(BACKEND / 'supabase/demo/load_demo_schools.sql'))
    psql(db, '-f', str(BACKEND / 'supabase/demo/load_demo_tutor_and_cup.sql'))
    # a teacher who asked to join Tana and waits to be let in
    waiting = str(uuid.uuid5(uuid.NAMESPACE_DNS, 'live.pending'))
    add_user(db, waiting, 'live.pending', 'Selam Waiting', '')
    psql(db, '-c', f"select set_config('request.jwt.claims', {lit(json.dumps({'sub': admin}))}, false)",
         '-c', f"update public.profiles set role = 'pending', school_id = (select school_id from public.profiles where username = 'demo.almaz') where id = {lit(waiting)}")
    # The demo tutor's lessons have no date; give them some, so a timetable has something to show.
    psql(db, '-c', "update public.lessons l set scheduled_at = date_trunc('day', now()) + make_interval(days => l.position * 2, hours => 14) "
                   f"from public.courses c where c.id = l.course_id and c.tutor_id = {lit(tutor)}")
    admin_of_school = next(p['id'] for p in people if p['username'] == 'demo.almaz')  # some rows only a school admin may publish
    psql(db, '-f', '-', text=f"select set_config('request.jwt.claims', {lit(json.dumps({'sub': admin_of_school}))}, false);\n" + EXTRAS)
    rows = psql(db, '-At', '-F', '\t', '-c', "select p.username, p.id, p.role, coalesce(p.school_id::text, '') from public.profiles p order by 1")
    return [dict(zip(('username', 'id', 'role', 'school'), line.split('\t'))) for line in rows.splitlines() if line]


def jwt(secret, claims):
    b64 = lambda b: base64.urlsafe_b64encode(b).rstrip(b'=').decode()
    head = b64(json.dumps({'alg': 'HS256', 'typ': 'JWT'}).encode())
    body = b64(json.dumps(claims).encode())
    sig = b64(hmac.new(secret.encode(), f'{head}.{body}'.encode(), hashlib.sha256).digest())
    return f'{head}.{body}.{sig}'


class Proxy(BaseHTTPRequestHandler):
    """Supabase serves the database under /rest/v1; PostgREST serves it at the top. This removes the prefix, and answers the
    few sign-in calls the app makes (every demo person's password is demo1234)."""
    upstream = 0
    errors = []  # every refused or failed request, so a test can notice an error the app swallows
    accounts = {}  # email -> the person's id and token
    protocol_version = 'HTTP/1.1'

    def log_message(self, *a):
        pass

    def cors(self):
        """A browser on another port (the website) may call this, as it may call Supabase."""
        origin = self.headers.get('Origin')
        if origin:
            self.send_header('Access-Control-Allow-Origin', origin)
            self.send_header('Access-Control-Expose-Headers', 'Content-Range, Content-Location')

    def do_OPTIONS(self):
        self.send_response(204)
        self.cors()
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PATCH, PUT, DELETE, HEAD, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', self.headers.get('Access-Control-Request-Headers', '*'))
        self.send_header('Content-Length', '0')
        self.end_headers()

    def reply(self, status, obj):
        data = b'' if obj is None else json.dumps(obj).encode()
        self.send_response(status)
        self.cors()
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def auth(self, body):
        """The part of Supabase Auth the app uses: password and refresh sign-in, sign-out, and who am I."""
        path, _, query = self.path[len('/auth/v1/'):].partition('?')
        given = json.loads(body) if body else {}
        if path == 'logout':
            return self.reply(204, None)
        if path == 'token':
            if 'grant_type=password' in query:
                who = Proxy.accounts.get(given.get('email', '').lower()) if given.get('password') == 'demo1234' else None
            else:
                who = next((u for u in Proxy.accounts.values() if f"refresh-{u['id']}" == given.get('refresh_token')), None)
            if who is None:
                return self.reply(400, {'code': 400, 'error_code': 'invalid_credentials', 'msg': 'Invalid login credentials'})
            return self.reply(200, {'access_token': who['token'], 'token_type': 'bearer', 'expires_in': 3600, 'expires_at': int(time.time()) + 3600,
                                    'refresh_token': f"refresh-{who['id']}", 'user': who['user']})
        if path == 'user':
            token = self.headers.get('Authorization', '')[7:]
            who = next((u for u in Proxy.accounts.values() if u['token'] == token), None)
            return self.reply(200, who['user']) if who else self.reply(401, {'msg': 'not signed in'})
        return self.reply(404, {'msg': 'not part of the stand-in'})

    def forward(self):
        if self.path == '/__errors':  # for tests: what failed since the last time they asked
            errors, Proxy.errors = Proxy.errors, []
            return self.reply(200, errors)
        if self.path.startswith('/auth/v1/'):
            length = int(self.headers.get('Content-Length') or 0)
            return self.auth(self.rfile.read(length) if length else None)
        if not self.path.startswith('/rest/v1/'):
            self.send_response(404)
            self.cors()
            self.send_header('Content-Length', '0')
            self.end_headers()
            return
        length = int(self.headers.get('Content-Length') or 0)
        body = self.rfile.read(length) if length else None
        drop = {'host', 'connection', 'content-length', 'accept-encoding'}
        headers = {k: v for k, v in self.headers.items() if k.lower() not in drop}
        c = http.client.HTTPConnection('127.0.0.1', self.upstream, timeout=30)
        try:
            c.request(self.command, self.path[len('/rest/v1'):], body=body, headers=headers)
            r = c.getresponse()
            data = r.read()
            if r.status >= 400:
                Proxy.errors.append({'method': self.command, 'path': self.path, 'status': r.status, 'body': data[:500].decode('utf-8', 'replace')})
            self.send_response(r.status)
            self.cors()
            for k, v in r.getheaders():
                if k.lower() not in {'transfer-encoding', 'connection', 'content-length', 'date', 'server'} and not k.lower().startswith('access-control-'):
                    self.send_header(k, v)
            self.send_header('Content-Length', str(len(data)))
            self.end_headers()
            if self.command != 'HEAD':
                self.wfile.write(data)
        finally:
            c.close()

    do_GET = do_POST = do_PATCH = do_PUT = do_DELETE = do_HEAD = forward


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--postgrest', default=os.environ.get('POSTGREST', 'postgrest'))
    ap.add_argument('--db', default='askolar_app_live')
    ap.add_argument('--port', type=int, default=3056, help='where the app connects')
    ap.add_argument('--rest-port', type=int, default=3055, help='PostgREST itself')
    ap.add_argument('--out', default=str(Path(tempfile.gettempdir()) / 'askolar-live.json'))
    a = ap.parse_args()
    host = os.environ.get('PGHOST', '')
    if host not in LOCAL_HOSTS:
        sys.exit(f'PGHOST is {host!r}. This only runs against a Postgres on this computer.')
    if not re.fullmatch(r'[a-z0-9_]+', a.db) or 'live' not in a.db:
        sys.exit('--db must be a throwaway name containing "live" (it is dropped and rebuilt).')

    print('building the database ...', flush=True)
    users = build(a.db)
    secret = secrets.token_urlsafe(48)
    env = dict(os.environ, PGRST_DB_URI=f"postgres://{os.environ.get('PGUSER', 'postgres')}@127.0.0.1:{os.environ.get('PGPORT', '5432')}/{a.db}",
               PGRST_DB_SCHEMAS='public', PGRST_DB_ANON_ROLE='anon', PGRST_JWT_SECRET=secret,
               PGRST_SERVER_HOST='127.0.0.1', PGRST_SERVER_PORT=str(a.rest_port), PGRST_LOG_LEVEL='error')
    rest = subprocess.Popen([a.postgrest], env=env)
    try:
        for _ in range(100):
            try:
                c = http.client.HTTPConnection('127.0.0.1', a.rest_port, timeout=1)
                c.request('GET', '/schools?select=id&limit=1')
                if c.getresponse().status == 200:
                    break
            except OSError:
                pass
            time.sleep(0.2)
        else:
            sys.exit('PostgREST did not start')
        later = int(time.time()) + 24 * 3600
        out = {'url': f'http://127.0.0.1:{a.port}', 'anon': jwt(secret, {'role': 'anon', 'exp': later}),
               'users': {u['username']: {**u, 'token': jwt(secret, {'role': 'authenticated', 'sub': u['id'], 'aud': 'authenticated', 'exp': later})}
                         for u in users}}
        Proxy.upstream = a.rest_port
        Proxy.accounts = {f"{name}@live.test": {'id': u['id'], 'token': u['token'], 'user': {
            'id': u['id'], 'aud': 'authenticated', 'role': 'authenticated', 'email': f'{name}@live.test', 'app_metadata': {'provider': 'email'},
            'user_metadata': {'username': name}, 'created_at': '2026-01-01T00:00:00Z'}} for name, u in out['users'].items()}
        server = ThreadingHTTPServer(('127.0.0.1', a.port), Proxy)
        Path(a.out).write_text(json.dumps(out, indent=1), encoding='utf-8')
        print(f'ready: {len(users)} demo people; details in {a.out}', flush=True)
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
        server.serve_forever()
    finally:
        rest.terminate()


if __name__ == '__main__':
    main()
