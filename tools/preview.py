#!/usr/bin/env python3
"""Run Supademy on this computer with no editor open.

Serves the website (apps/web) on http://localhost:8834/ and the phone app's web preview
(apps/mobile/build/web) on http://localhost:8833/. A phone on the same Wi-Fi can open both.
Both run on sample data: this server never gives them a database to connect to.

    python tools/preview.py              start, and open both in the browser
    python tools/preview.py --no-open    start without opening the browser
"""
import functools
import ipaddress
import json
import os
import re
import socket
import sys
import threading
import time
import urllib.parse
import urllib.request
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SITE = os.path.join(ROOT, 'apps', 'web')
APP = os.path.join(ROOT, 'apps', 'mobile', 'build', 'web')
SITE_PORT, APP_PORT = 8834, 8833


PART = 524288   # the same as in netlify/functions/book.mjs


def book_part(query):
    """A part of a library book's PDF from its publisher, as netlify/functions/book.mjs does on the live site.
    Only the books listed in tools/library/books.json with a direct PDF link: returns (bytes, whole size), or None."""
    q = urllib.parse.parse_qs(query)
    name, part = q.get('id', [''])[0], q.get('part', ['0'])[0]
    with open(os.path.join(ROOT, 'tools', 'library', 'books.json'), encoding='utf-8') as f:
        link = next((b['url'] for b in json.load(f)['books'] if b['id'] == name), '')
    if not re.search(r'\.pdf$', link, re.I) or not re.fullmatch(r'[0-9]{1,3}', part):
        return None
    start = int(part) * PART
    ask = urllib.request.Request(link, headers={'Range': 'bytes=%d-%d' % (start, start + PART - 1)})
    with urllib.request.urlopen(ask, timeout=30) as r:
        size = re.search(r'/(\d+)$', r.headers.get('Content-Range') or '')
        return (r.read(PART), int(size.group(1))) if size else None


def is_lan(host):
    """True for another computer's way in on the local network, such as 192.168.1.20."""
    try:
        ip = ipaddress.IPv4Address(host)
    except ValueError:
        return False
    return ip.is_private and not ip.is_loopback and not ip.is_link_local


def lan_addresses():
    try:
        found = {a[4][0] for a in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)}
    except OSError:
        return []
    return sorted(ip for ip in found if is_lan(ip))


class Files(SimpleHTTPRequestHandler):
    # Windows can report .js as plain text, which browsers refuse to run.
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css',
                      '.json': 'application/json', '.wasm': 'application/wasm', '.svg': 'image/svg+xml',
                      '.woff2': 'font/woff2', '.webmanifest': 'application/manifest+json'}

    def send_head(self):
        path = self.path.split('?', 1)[0]
        if path.startswith('/tests/') or '/.' in path:
            self.send_error(404)
            return None
        # Always send the newest copy: a preview that shows yesterday's screen is worse than a slower one.
        del self.headers['If-Modified-Since']
        return super().send_head()

    def end_headers(self):
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def log_message(self, *args):
        pass


class Website(Files):
    """The website from its source folder, always on sample data."""

    def do_GET(self):
        path = self.path.split('?', 1)[0]
        if path == '/api/config':
            # No database, even if this browser saved settings from somewhere else.
            return self.reply(b'{"supabaseUrl":"","supabaseAnonKey":""}', 'application/json')
        if path == '/api/book':
            try:
                got = book_part(self.path.partition('?')[2])
            except (OSError, ValueError):
                got = None
            if not got:
                return self.send_error(404)
            return self.reply(got[0], 'application/octet-stream', {'X-Book-Size': str(got[1])})
        host = (self.headers.get('Host') or '').rsplit(':', 1)[0]
        if path == '/assets/js/config.js' and is_lan(host):
            # The website shows sample data on this computer only; this lets a phone on the Wi-Fi see it too.
            with open(os.path.join(SITE, 'assets', 'js', 'config.js'), 'rb') as f:
                text = f.read()
            added = ("demoHosts: ['%s', " % host).encode()
            return self.reply(re.sub(rb'demoHosts:\s*\[', lambda m: added, text, count=1), 'text/javascript')
        return super().do_GET()

    def reply(self, body, kind, more=None):
        self.send_response(200)
        self.send_header('Content-Type', kind if more else kind + '; charset=utf-8')
        for name, value in (more or {}).items():
            self.send_header(name, value)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class Server(ThreadingHTTPServer):
    # On Windows "reuse address" would let a second copy take a port that is already being served.
    allow_reuse_address = os.name != 'nt'
    request_queue_size = 128   # a page asks for about a hundred files at once; the usual queue of 5 turns some away


def main():
    wanted = [('Website', Website, SITE, SITE_PORT)]
    if os.path.isfile(os.path.join(APP, 'index.html')):
        wanted.append(('Phone app preview', Files, APP, APP_PORT))
    else:
        print('The phone app preview is not built yet. To build it (needs Flutter):\n'
              '    cd apps/mobile\n    flutter build web\n')

    running = []
    for name, handler, folder, port in wanted:
        try:
            server = Server(('0.0.0.0', port), functools.partial(handler, directory=folder))
        except OSError:
            print('Port %d is in use, so the %s did not start. Is Supademy already open in another window?'
                  % (port, name.lower()))
            continue
        threading.Thread(target=server.serve_forever, daemon=True).start()
        running.append((name, port))
    if not running:
        return 1

    print('\nSupademy is running. Keep this window open; close it to stop.\n')
    for name, port in running:
        print('  %-19s http://localhost:%d/' % (name, port))
        for ip in lan_addresses():
            print('  %-19s http://%s:%d/   (phone on the same Wi-Fi)' % ('', ip, port))
    print('\nSample data only. Sign in with demo.liya, password demo1234.')
    print('In the phone app preview you can also add ?as=student, teacher, parent, tutor or schooladmin.')
    sys.stdout.flush()

    if '--no-open' not in sys.argv:
        for name, port in running:
            webbrowser.open('http://localhost:%d/' % port)
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        return 0


if __name__ == '__main__':
    sys.exit(main())
