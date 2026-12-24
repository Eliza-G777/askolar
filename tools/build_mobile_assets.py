"""Copies the book list and the simulation catalogue the website uses into the mobile app, so both show with no internet.
    python3 tools/build_mobile_assets.py
Source of truth: tools/library/books.json (edit that, then run this and tools/build_library.py)."""
import json, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
src = json.loads((ROOT / 'tools' / 'library' / 'books.json').read_text(encoding='utf-8'))['books']
keep = ('id', 'kind', 'subject', 'grade', 'title', 'url', 'note', 'country', 'how', 'source')
out = [{k: b.get(k, '') for k in keep} for b in src]
dst = ROOT / 'mobile' / 'assets' / 'books.json'
dst.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n', encoding='utf-8', newline='\n')
print('mobile/assets/books.json:', len(out), 'books')

# the simulations: tools/build.py writes them into assets/js/sims/index.js as a JSON array inside STEM.SIMS.push(...[ ... ]);
text = (ROOT / 'assets' / 'js' / 'sims' / 'index.js').read_text(encoding='utf-8')
body = text[text.index('push(...') + len('push(...'): text.rindex(']);') + 1]
sims = json.loads(body)
keep = ('id', 'subject', 'title', 'level', 'blurb')
out = [{k: x.get(k, '') for k in keep} for x in sims]
dst = ROOT / 'mobile' / 'assets' / 'sims.json'
dst.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n', encoding='utf-8', newline='\n')
print('mobile/assets/sims.json:', len(out), 'simulations')
