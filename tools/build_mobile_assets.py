"""Copies the book list, the simulation catalogue and the route table the website uses into the mobile app, so all three work with no internet.
    python3 tools/build_mobile_assets.py
Source of truth: tools/library/books.json (edit that, then run this and tools/build_library.py)."""
import json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
from site_words import words
src = json.loads((ROOT / 'tools' / 'library' / 'books.json').read_text(encoding='utf-8'))['books']
keep = ('id', 'kind', 'subject', 'grade', 'title', 'url', 'note', 'country', 'how', 'source')
out = [{k: b.get(k, '') for k in keep} for b in src]
dst = ROOT / 'apps' / 'mobile' / 'assets' / 'books.json'
dst.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n', encoding='utf-8', newline='\n')
print('apps/mobile/assets/books.json:', len(out), 'books')

# the simulations: tools/build.py writes them into assets/js/sims/index.js as a JSON array inside STEM.SIMS.push(...[ ... ]);
text = (ROOT / 'apps' / 'web' / 'assets' / 'js' / 'sims' / 'index.js').read_text(encoding='utf-8')
body = text[text.index('push(...') + len('push(...'): text.rindex(']);') + 1]
sims = json.loads(body)
keep = ('id', 'subject', 'title', 'level', 'blurb')
out = [{k: x.get(k, '') for k in keep} for x in sims]
# the project studios, in the website's order (STEM.STUDIOS)
conf = (ROOT / 'apps' / 'web' / 'assets' / 'js' / 'config.js').read_text(encoding='utf-8')
studios = re.findall(r"\{ id: '([a-z-]+)'", conf[conf.index('STEM.STUDIOS = ['):conf.index('];', conf.index('STEM.STUDIOS = ['))])
for x in out:
    if x['id'] in studios: x['studio'] = studios.index(x['id']) + 1
# their titles and descriptions in the other languages, from the website's own lists
for lang in ('am', 'om', 'sw'):
    said = words(lang)
    for x in out:
        x[lang] = {k: said[x[k]] for k in ('title', 'blurb') if x[k] in said}
dst = ROOT / 'apps' / 'mobile' / 'assets' / 'sims.json'
dst.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n', encoding='utf-8', newline='\n')
print('apps/mobile/assets/sims.json:', len(out), 'simulations')

# the route table: one list of every website address and the app screen that opens it (packages/contracts/routes.json; apps/web/tests/e2e/regression_routes.py checks it against the website)
routes = (ROOT / 'packages' / 'contracts' / 'routes.json').read_text(encoding='utf-8')
json.loads(routes)
dst = ROOT / 'apps' / 'mobile' / 'assets' / 'routes.json'
dst.write_text(routes if routes.endswith('\n') else routes + '\n', encoding='utf-8', newline='\n')
print('apps/mobile/assets/routes.json:', len(json.loads(routes)['routes']), 'routes')

# the labs themselves (tools/build_mobile_labs.py)
import runpy
runpy.run_path(str(ROOT / 'tools' / 'build_mobile_labs.py'))

# the book reader (tools/build_mobile_reader.py)
runpy.run_path(str(ROOT / 'tools' / 'build_mobile_reader.py'))
