"""Runs every browser test against the site in demo mode.
    python3 apps/web/tests/e2e/run_all.py            (starts a local server on port 8770 if none is running)
Needs Python Playwright with Chromium:  pip install playwright && python -m playwright install chromium
A test fails if it exits with an error, or prints a page error or an unexpected console error.
SITE_DIR serves another copy of the site, such as the built one (node tools/build-web.mjs, then SITE_DIR=apps/web/dist)."""
import os, pathlib, re, subprocess, sys, time, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
HERE = pathlib.Path(__file__).resolve().parent
URL = os.environ.get('BRANA_URL', 'http://localhost:8770/')
SITE = pathlib.Path(os.environ.get('SITE_DIR') or ROOT).resolve()

def up():
    try: urllib.request.urlopen(URL + 'index.html', timeout=2); return True
    except Exception: return False

server = None
if not up():
    port = re.search(r':(\d+)/', URL).group(1)
    server = subprocess.Popen([sys.executable, '-m', 'http.server', port, '--bind', '127.0.0.1'], cwd=SITE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(40):
        if up(): break
        time.sleep(0.25)

# The local server has no Netlify functions, so /api/config answers 404: that one is expected in demo mode.
ALLOWED = ['/api/config', 'ERR_TUNNEL', 'fonts.g', 'status of 404 (File not found)', 'net::ERR_']
failed = []
try:
    for t in sorted(HERE.glob('test_*.py')) + sorted(HERE.glob('regression_*.py')):
        start = time.time()
        r = subprocess.run([sys.executable, str(t)], cwd=HERE, capture_output=True, text=True, encoding='utf-8', errors='replace', env={**os.environ, 'BRANA_URL': URL, 'PYTHONIOENCODING': 'utf-8'}, timeout=600)   # utf-8: Amharic in a test's output stops Windows otherwise
        out = r.stdout + r.stderr
        bad = [l for l in out.splitlines() if re.search(r'PAGEERR|Traceback|^FAIL|SECURITY TEST FAILED', l)]
        for l in out.splitlines():
            m = re.match(r'(?:ERRORS|\[)\s*(\[.*\])?', l)
            if l.startswith('ERRORS ') and l.strip() != 'ERRORS []':
                items = re.findall(r"'([^']*)'", l)
                if any(not any(a in i for a in ALLOWED) for i in items): bad.append(l)
        ok = r.returncode == 0 and not bad
        print(f"{'pass' if ok else 'FAIL'}  {t.name}  ({time.time() - start:.0f} s)")
        if not ok:
            failed.append(t.name)
            print('\n'.join('      ' + l for l in dict.fromkeys(bad + [x for x in out.splitlines() if HERE.name in x or x.startswith('ok ')][-4:] + out.splitlines()[-9:])))   # where it stopped, and why
finally:
    if server: server.terminate()
print('All browser tests passed' if not failed else 'Failed: ' + ', '.join(failed))
sys.exit(1 if failed else 0)
