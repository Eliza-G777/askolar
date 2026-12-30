"""Builds the book library from tools/library/books.json (the one place to edit):
1. assets/js/space/library-data.js: the list the browser demo and the offline fallback use.
2. backend/supabase/migrations/20261231120000_askolar_library_books.sql: the table, its rules and the same rows (rerunnable).
    python3 tools/build_library.py     (then python3 tools/build.py and python3 tools/build_sql.py)
Supademy links to official sources; it does not host the books. Every link must start with https://."""
import json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
src = json.loads((ROOT / 'tools' / 'library' / 'books.json').read_text(encoding='utf-8'))['books']
KINDS = ('textbook', 'teacher_guide', 'exam', 'guide', 'framework')
ids = [b['id'] for b in src]
if len(ids) != len(set(ids)): sys.exit('Two books have the same id')
for b in src:
    if b['kind'] not in KINDS or not re.match(r'^https://\S+$', b['url']) or b['how'] not in ('file', 'portal') or not re.match(r'^[a-z-]+$', b['subject']) or not re.match(r'^[A-Z]{2,3}$', b['country']):
        sys.exit('Bad book: ' + b['id'])
rows = [dict(b, position=i + 1) for i, b in enumerate(src)]
(ROOT / 'apps' / 'web' / 'assets' / 'js' / 'space' / 'library-data.js').write_text(
    '/* Made by tools/build_library.py from tools/library/books.json: do not edit by hand. Links to official sources; Supademy does not host the books. */\nSTEM.BOOKS = '
    + json.dumps(rows, ensure_ascii=False, indent=1) + ';\n', encoding='utf-8', newline='\n')
q = lambda s: "'" + str(s).replace("'", "''") + "'"
vals = ',\n'.join('  (' + ', '.join([q(r['id']), q(r['country']), q(r['kind']), q(r['subject']), q(r['grade']), q(r['title']), q(r['lang']), q(r['source']), q(r['url']), q(r['how']),
                                    q(r['checked']) + '::date' if r['checked'] else 'null', q(r.get('note', '')), str(r['position'])]) + ')' for r in rows)
sql = f"""-- Supademy 3.2: the book library (links to official textbooks, national exam information and free guides).
-- Made by tools/build_library.py from tools/library/books.json. Rerunnable: it keeps everything else and refreshes these rows.
-- Supademy does not host the books: every row is a link to the publisher or the Ministry.
create table if not exists public.library_books (
  id        text primary key check (id ~ '^[a-z0-9-]+$'),
  country   text not null check (country ~ '^[A-Z]{{2,3}}$'),
  kind      text not null check (kind in ('textbook', 'teacher_guide', 'exam', 'guide', 'framework')),
  subject   text not null check (subject ~ '^[a-z-]+$'),
  grade     text not null check (length(grade) between 1 and 12),
  title     text not null check (length(title) between 1 and 200),
  lang      text not null default 'en' check (length(lang) between 2 and 8),
  source    text not null default '' check (length(source) <= 120),
  url       text not null check (url ~ '^https://[^[:space:]]+$' and length(url) <= 500),
  how       text not null default 'portal' check (how in ('file', 'portal')),
  checked   date,
  note      text not null default '' check (length(note) <= 300),
  position  int not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.library_books enable row level security;
-- the rules are only created when missing, so running this file again never undoes a later, stricter rule (20261231130000 replaces "library read")
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'library_books' and policyname = 'library read') then
    create policy "library read" on public.library_books for select using (published or public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'library_books' and policyname = 'library admin write') then
    create policy "library admin write" on public.library_books for all using (public.is_admin()) with check (public.is_admin());
  end if;
end $$;
revoke all on public.library_books from anon, authenticated;
grant select on public.library_books to anon, authenticated;
grant insert, update, delete on public.library_books to authenticated;   -- the policy above lets only a Supademy admin through
insert into public.library_books (id, country, kind, subject, grade, title, lang, source, url, how, checked, note, position) values
{vals}
on conflict (id) do update set country = excluded.country, kind = excluded.kind, subject = excluded.subject, grade = excluded.grade, title = excluded.title,
  lang = excluded.lang, source = excluded.source, url = excluded.url, how = excluded.how, checked = excluded.checked, note = excluded.note, position = excluded.position;
notify pgrst, 'reload schema';
"""
(ROOT / 'backend' / 'supabase' / 'migrations' / '20261231120000_askolar_library_books.sql').write_text(sql, encoding='utf-8', newline='\n')
print(f'{len(rows)} books')
