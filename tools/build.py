"""Builds the generated files. Run after adding or changing a simulation or any site file:
    python3 tools/build.py
1. apps/web/assets/js/sims/index.js: the list of built-in simulations (id, subject, title, level, blurb). The site shows
   lab cards and menus from this list straight away, and downloads a simulation's code only when it is opened.
2. apps/web/sw.js: the offline app's list of files to keep (from apps/web/sw.template.js).
"""
import hashlib, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB = ROOT / 'apps' / 'web'          # the website: the folder Netlify publishes
SIMS = WEB / 'assets' / 'js' / 'sims'
STR = r"""('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"|`(?:[^`\\]|\\.)*`|-?\d+(?:\.\d+)?)"""

def js_value(tok):
    if tok[0] in '\'"`':
        body = tok[1:-1]
        return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), body)
    return float(tok) if '.' in tok else int(tok)

def sims_index():
    items = []
    for f in sorted(SIMS.glob('*.js')):
        if f.name == 'index.js':
            continue
        text = f.read_text(encoding='utf-8')
        for m in re.finditer(r'SIMS\.push\(\{', text):
            head = text[m.end(): m.end() + 3000]
            head = head[: re.search(r'\bmount\s*\(', head).start()] if re.search(r'\bmount\s*\(', head) else head
            meta = {}
            for key in ('id', 'subject', 'position', 'title', 'level', 'blurb'):
                k = re.search(r'(?<![\w.])' + key + r'\s*:\s*' + STR, head)
                if k:
                    meta[key] = js_value(k.group(1))
            if 'id' not in meta or 'subject' not in meta:
                sys.exit(f'{f.name}: could not read the id and subject of a simulation')
            meta['file'] = f.name
            meta['lazy'] = True
            items.append(meta)
    ids = [x['id'] for x in items]
    if len(ids) != len(set(ids)):
        sys.exit('Two simulations have the same id: ' + ', '.join(sorted({i for i in ids if ids.count(i) > 1})))
    out = ('/* Made by tools/build.py from the files in this folder: do not edit by hand.\n'
           '   The list of built-in simulations; each one\'s code loads when it is first opened (STEM.loadSim). */\n'
           'STEM.SIMS.push(...' + json.dumps(items, ensure_ascii=False, indent=1) + ');\n')
    (SIMS / 'index.js').write_text(out, encoding='utf-8', newline='\n')   # LF on every machine, so the hash below is the same on Windows and Linux
    print(f'assets/js/sims/index.js: {len(items)} simulations')

NOT_SAVED = ('assets/icons/icon-512.png', 'assets/icons/search-', 'assets/icons/tab-', 'assets/icons/maskable-512.png', 'assets/share/', 'assets/vendor/')


def service_worker():
    files = ['/', '/index.html', '/manifest.webmanifest', '/404.html', '/assets/fonts/inter-latin.woff2', '/assets/fonts/literata-latin.woff2']   # the two fonts every page uses
    for d in ('assets', 'content'):
        for p in sorted((WEB / d).rglob('*')):
            rel = p.relative_to(WEB).as_posix()
            # not saved in advance: the large install icons (the phone fetches them when installing) the link-preview pictures, or the PDF engine
            if p.is_file() and p.suffix in ('.js', '.css', '.json', '.png', '.svg', '.webp') and not rel.startswith(NOT_SAVED):
                files.append('/' + rel)
    h = hashlib.sha1()
    for f in files[1:]:
        h.update((WEB / f.lstrip('/')).read_bytes())
    version = h.hexdigest()[:10]
    tpl = (WEB / 'sw.template.js').read_text()
    (WEB / 'sw.js').write_text(newline='\n', encoding='utf-8', data=tpl.replace("'__VERSION__'", json.dumps(version)).replace("'__FILES__'", json.dumps(files, indent=1)))
    print('sw.js version', version, 'files', len(files))

if __name__ == '__main__':
    sims_index()
    service_worker()
