"""Copies the book list the website uses into the mobile app, so the app shows books with no internet.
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
