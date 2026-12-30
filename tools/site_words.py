"""Reads the website's own word lists (apps/web/assets/js/lang/), for the scripts that copy a part of them into the phone app.
Nothing is translated here: a phrase the lists do not have is simply not in the result."""
import pathlib, re

LANG = pathlib.Path(__file__).resolve().parent.parent / 'apps' / 'web' / 'assets' / 'js' / 'lang'
LISTS = {'am': ['am.js', 'am-space.js', 'am-more.js'], 'om': ['om.js', 'om-more.js'], 'sw': ['sw.js', 'sw-more.js']}
STR = r"""(?:'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)")"""


def _plain(a, b):
    return re.sub(r'\\(u[0-9a-fA-F]{4}|.)', lambda m: chr(int(m[1][1:], 16)) if len(m[1]) == 5 else '\n' if m[1] == 'n' else m[1], a or b or '')


def words(lang):
    """English phrase -> phrase in `lang`; the language's own list comes first, then the everyday words, as in assets/js/i18n.js."""
    out = {}
    for name in LISTS[lang]:
        for m in re.finditer(STR + r'\s*:\s*' + STR, (LANG / name).read_text(encoding='utf-8')):
            out[_plain(m[1], m[2])] = _plain(m[3], m[4])
    if lang == 'sw': return out      # Swahili has no column in the everyday words
    at = 3 if lang == 'am' else 5
    for m in re.finditer(r'\[\s*' + r'\s*,\s*'.join([STR] * 3) + r'\s*\]', (LANG / 'site-words.js').read_text(encoding='utf-8')):
        out.setdefault(_plain(m[1], m[2]), _plain(m[at], m[at + 1]))
    return out
