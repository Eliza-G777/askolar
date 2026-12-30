"""Shared by the scripts in tools/ops (backup, restore, staging).

A database address holds a password. It comes from an environment variable, is never written to a file and is never
printed: it is split up here and handed to psql and pg_dump through their own environment variables (not on the command
line, where other programs on the computer could read it), and what they say is cleaned before it is shown.
"""
import getpass, hashlib, os, re, shutil, subprocess, sys
from pathlib import Path
from urllib.parse import parse_qsl, quote, unquote

REPO = Path(__file__).resolve().parents[2]
MIGRATIONS = REPO / 'backend' / 'supabase' / 'migrations'
MOCK_SUPABASE = REPO / 'backend' / 'tests' / 'sql' / 'mock_supabase.sql'

# The projects that hold real people, kept as SHA-256 fingerprints of their reference (the 20 letters in the address).
# ADD A LINE when another project becomes the live one, for example after restoring a backup into a new project:
#   python -c "import hashlib; print(hashlib.sha256(b'THE-REFERENCE').hexdigest())"
LIVE_PROJECTS = {
    'f67bff6d5bd0c4c27d2090da8d0ba3edd88908087073585c96db923f65886dd7': 'askolar (the live project)',
    '210bf789b9e7a223b4791ef2972e63cdc51b061a37ec6372f96997429498e372': 'brana-stem (the old live project)',
}
# The sign-in names of real people end in these, so they can never be listed as test addresses.
LIVE_LOGIN_DOMAINS = ('dangila-stem.netlify.app', 'askolar.netlify.app', 'supademy.netlify.app', 'supademy.com')

PLACEHOLDERS = ('', '[YOUR-PASSWORD]', '<password>', '[password]')


class Stop(Exception):
    """A refusal or a failure, with words for the person running the script."""


def run_script(main):
    """Ends a script with a plain message instead of a stack trace."""
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, 'reconfigure'):   # a Windows console cannot show every letter; never crash for that
            stream.reconfigure(errors='replace', line_buffering=True)
    try:
        main()
    except Stop as e:
        print(f'\nSTOPPED: {e}', file=sys.stderr)
        sys.exit(1)
    except KeyboardInterrupt:
        sys.exit(130)


# ---------------------------------------------------------------- the address

class Address:
    def __init__(self, user, password, host, port, dbname, options):
        self.user, self.password, self.host, self.port, self.dbname, self.options = user, password, host, port, dbname, options

    @property
    def local(self):
        return self.host in ('', 'localhost', '127.0.0.1', '::1')

    @property
    def ref(self):
        """The Supabase project reference, from a direct or a pooler address; '' when it cannot be told."""
        direct = re.fullmatch(r'db\.([a-z0-9]{20})\.supabase\.(?:co|com)', self.host)
        if direct:
            return direct.group(1)
        if re.fullmatch(r'[a-z0-9-]+\.pooler\.supabase\.com', self.host):
            pooled = re.fullmatch(r'[A-Za-z0-9_]+\.([a-z0-9]{20})', self.user)
            if pooled:
                return pooled.group(1)
        return ''

    def label(self):
        if self.local:
            return f'the database "{self.dbname}" on this computer'
        return f'Supabase project {self.ref}' if self.ref else f'the database on {self.host}'


def parse_address(text, name='The address'):
    """postgresql://user:password@host:port/database. Forgiving about characters such as @ # / in the password."""
    found = re.match(r'(?is)^postgres(?:ql)?://(.*)$', text.strip().strip('"\'').strip())
    if not found:
        raise Stop(f'{name} must start with postgresql:// (in Supabase press Connect and copy the "Session pooler" address).')
    userinfo, _, rest = found.group(1).rpartition('@')
    user, _, password = userinfo.partition(':')
    hostport, slash, path = rest.partition('/')
    if slash:
        path, _, query = path.partition('?')
    else:
        hostport, _, query = hostport.partition('?')
    if hostport.startswith('['):                                   # [IPv6]:port
        host, _, after = hostport[1:].partition(']')
        port = after[1:] if after.startswith(':') else ''
    else:
        host, _, port = hostport.partition(':')
    user, password, host, dbname = unquote(user), unquote(password), unquote(host).lower(), unquote(path) or 'postgres'
    if (port and not port.isdigit()) or not re.fullmatch(r'[a-z0-9_.:%-]*', host) \
            or not re.fullmatch(r'[A-Za-z0-9_.-]*', user) or not re.fullmatch(r'[A-Za-z0-9_-]+', dbname):
        raise Stop(f'{name} could not be read. Copy it again from Supabase -> Connect (Session pooler).')
    options = dict(parse_qsl(query))
    unknown = sorted(set(options) - {'sslmode', 'connect_timeout', 'application_name', 'sslrootcert'})
    if unknown:                                                    # an option such as host= would change where it connects
        raise Stop(f'{name} has options these scripts do not accept: {", ".join(unknown)}.')
    return Address(user, password, host, port, dbname, options)


def live_project(ref):
    """What the live project with this reference is called, or None."""
    return LIVE_PROJECTS.get(hashlib.sha256(ref.lower().encode()).hexdigest())


def refuse_live(text):
    """For scripts that write. Looks at every run of 20 characters in the whole address, so no spelling of it gets a live
    project through."""
    low = unquote(text).lower()
    for i in range(len(low) - 19):
        what = live_project(low[i:i + 20])
        if what:
            raise Stop(f'This address belongs to {what}. This script never writes to a live project.')


def keyboard():
    """Can a person type an answer? (On Windows "no input" also calls itself a terminal, and asking would hang.)"""
    if not sys.stdin or not sys.stdin.isatty():
        return False
    if os.name != 'nt':
        return True
    import ctypes, msvcrt
    from ctypes import wintypes
    get_mode = ctypes.windll.kernel32.GetConsoleMode
    get_mode.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
    return bool(get_mode(msvcrt.get_osfhandle(sys.stdin.fileno()), ctypes.byref(wintypes.DWORD())))


def read_address(variable, writes=False):
    text = os.environ.get(variable, '').strip()
    if not text:
        raise Stop(f'Set the environment variable {variable} to the database address first (see docs/ops/).')
    if writes:
        refuse_live(text)
    address = parse_address(text, variable)
    if address.port == '6543':
        raise Stop(f'{variable} is the "Transaction pooler" (port 6543), which backups and migrations cannot use. In '
                   'Supabase -> Connect copy the "Session pooler" address (port 5432).')
    if address.password in PLACEHOLDERS:
        # "[YOUR-PASSWORD]" left in the address means "ask me". A local database may also need no password at all.
        ask = address.password != '' or not address.local
        address.password = os.environ.get('PGPASSWORD', '')
        if not address.password and ask:
            if not keyboard():
                raise Stop(f'{variable} has no password and there is no keyboard to ask for it. Run this in PowerShell or a '
                           'normal terminal, or set PGPASSWORD.')
            address.password = getpass.getpass(f'Database password for {address.label()} (not shown, not saved): ')
    return address


def confirm_project(address, given, what):
    """The person must say which project they mean, so an address pasted by mistake changes nothing."""
    if address.local:
        return
    if not address.ref:
        raise Stop('This address does not say which Supabase project it is. Use the "Session pooler" or "Direct connection" '
                   'address from Supabase -> Connect.')
    if given != address.ref:
        raise Stop(f'Nothing was changed. Add --project followed by the reference of your {what} project (Supabase -> Project '
                   'Settings -> General -> Reference ID). It has to match the address.')


# ---------------------------------------------------------------- psql and pg_dump

def tool(name):
    """psql or pg_dump: from PG_BIN, the PATH, or the usual Windows folder (the newest version there)."""
    exe = name + ('.exe' if os.name == 'nt' else '')
    if os.environ.get('PG_BIN'):
        path = Path(os.environ['PG_BIN']) / exe
        if path.is_file():
            return str(path)
    found = shutil.which(name)
    if found:
        return found
    if os.name == 'nt':
        base = Path(os.environ.get('ProgramFiles', r'C:\Program Files')) / 'PostgreSQL'
        have = [p for p in base.glob('*/bin/' + exe) if p.parts[-3].isdigit()]
        if have:
            return str(max(have, key=lambda p: int(p.parts[-3])))
    raise Stop(f'{name} was not found. Install the PostgreSQL command line tools, version 17 or newer '
               '(https://www.postgresql.org/download/), or set PG_BIN to the folder that holds them.')


def tool_version(name):
    out = subprocess.run([tool(name), '--version'], capture_output=True, text=True).stdout
    found = re.search(r'\(PostgreSQL\)\s+(\d+)', out)
    return int(found.group(1)) if found else 0


def pg_env(address):
    """The environment for psql and pg_dump: nothing inherited from PG* settings can send them somewhere else."""
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith('PG')}
    env.update(PGUSER=address.user or 'postgres', PGDATABASE=address.dbname, PGPORT=address.port or '5432',
               PGCLIENTENCODING='UTF8', PGCONNECT_TIMEOUT=address.options.get('connect_timeout', '20'),
               PGSSLMODE=address.options.get('sslmode') or ('prefer' if address.local else 'require'),
               PGOPTIONS='-c client_min_messages=warning')
    if address.host:
        env['PGHOST'] = address.host
    if address.password:
        env['PGPASSWORD'] = address.password
    if address.options.get('sslrootcert'):
        env['PGSSLROOTCERT'] = address.options['sslrootcert']
    return env


def clean(message, address):
    """What a program said, with the password and any address taken out."""
    for secret in {address.password, quote(address.password, safe='')}:
        if len(secret) >= 3:
            message = message.replace(secret, '***')
    return re.sub(r'postgres(?:ql)?://\S+', '<database address>', message).strip()[-2500:]


def psql(address, *args, stdin=None):
    """Runs psql and returns what it printed. Stops the script, with a cleaned message, when psql reports an error."""
    run = subprocess.run([tool('psql'), '-X', '-w', '-q', '-v', 'ON_ERROR_STOP=1', *args], env=pg_env(address),
                         input=stdin, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if run.returncode:
        raise Stop('The database answered with an error:\n' + clean(run.stderr, address))
    return run.stdout


def rows(address, sql):
    """The rows of one query, as lists of text."""
    out = psql(address, '-A', '-t', '-F', '\t', '-f', '-', stdin=sql)
    return [line.split('\t') for line in out.splitlines() if line]


def value(address, sql):
    return rows(address, sql)[0][0]


def has_table(address, name):
    return value(address, f"select to_regclass('{name}') is not null;") == 't'


def server_version(address):
    return int(value(address, 'show server_version_num;')) // 10000


def literal(text):
    return "'" + str(text).replace("'", "''") + "'"


# ---------------------------------------------------------------- migrations

# The same table, in the same shape, as the Supabase command line keeps, so "supabase db push" (and the GitHub workflow)
# knows what has been applied and only adds what is new.
HISTORY = """
create schema if not exists supabase_migrations;
create table if not exists supabase_migrations.schema_migrations (version text not null primary key);
alter table supabase_migrations.schema_migrations add column if not exists statements text[];
alter table supabase_migrations.schema_migrations add column if not exists name text;
"""


def migrations():
    files = sorted(MIGRATIONS.glob('*.sql'))
    if not files:
        raise Stop(f'No migrations found in {MIGRATIONS}. Run this from a full copy of the repository.')
    return files


def applied_versions(address):
    if not has_table(address, 'supabase_migrations.schema_migrations'):
        return set()
    return {r[0] for r in rows(address, 'select version from supabase_migrations.schema_migrations;')}


def pending_migrations(address):
    done = applied_versions(address)
    return [f for f in migrations() if f.name.split('_')[0] not in done]


def apply_migrations(address, files):
    """Each file in its own transaction, together with its line in the history: it is applied whole or not at all."""
    psql(address, '-1', '-f', '-', stdin=HISTORY)
    for number, f in enumerate(files, 1):
        version, _, name = f.stem.partition('_')
        print(f'  {number}/{len(files)}  {f.name}')
        psql(address, '-1', '-f', str(f), '-c',
             f'insert into supabase_migrations.schema_migrations (version, name) values ({literal(version)}, {literal(name)}) '
             'on conflict (version) do nothing')


def add_stand_in(address):
    """A plain Postgres has no sign-in, storage or realtime tables. For tests and for looking at a backup on this computer."""
    if not address.local:
        raise Stop('This database has no Supabase sign-in tables (auth.users). That is only allowed on this computer.')
    psql(address, '-f', str(MOCK_SUPABASE))
