import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../book_pack.dart';
import '../brand.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'book_shelf.dart';
import 'reader_page.dart';

/// Opens a book's link in the phone's browser. Only https links reach this point; false means the phone could not open it.
Future<bool> openBook(Book b) async {
  final uri = Uri.tryParse(b.url);
  if (uri == null || !b.openable) return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

String gradeText(AppState s, String g) {
  if (g == 'all') return s.t('allGradesTag');
  final r = RegExp(r'^(\d+)-(\d+)$').firstMatch(g);
  return r == null ? '${s.t('grade')} $g' : '${s.t('grades')} ${r.group(1)} ${s.t('to')} ${r.group(2)}';
}

class BooksTab extends StatefulWidget {
  const BooksTab({super.key, required this.state, required this.source, this.open = openBook, this.read, this.openLink, this.pick = pickOwnBook});
  final AppState state;
  final BookSource source;
  final Future<bool> Function(Book) open;
  /// Opens a book in Supademy's reader, inside the app. Without it every book opens outside.
  final void Function(String route, String title)? read;
  final void Function(String link, [String title])? openLink;
  /// Lets somebody choose a PDF of their own.
  final Future<Book?> Function(BookShelf shelf) pick;
  @override
  State<BooksTab> createState() => _BooksTabState();
}

class _BooksTabState extends State<BooksTab> {
  late Future<List<Book>> _load = widget.source.load();
  final _scroll = ScrollController();
  final _showTop = ValueNotifier<bool>(false);
  final _shelfKeys = <String, GlobalKey>{};
  String _kind = '', _subject = '', _grade = '', _q = '';
  bool _savedOnly = false, _phoneOnly = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _showTop.value = _scroll.hasClients && _scroll.offset > 700);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _showTop.dispose();
    super.dispose();
  }

  bool get _filtered => _kind.isNotEmpty || _subject.isNotEmpty || _grade.isNotEmpty || _q.isNotEmpty || _savedOnly || _phoneOnly;

  void _clear() => setState(() { _kind = _subject = _grade = _q = ''; _savedOnly = _phoneOnly = false; _search.clear(); });
  final _search = TextEditingController();

  Future<void> _open(Book b) async {
    HapticFeedback.selectionClick();
    if ((b.readable || b.id.startsWith('device-')) && openReader(context, widget.state, b, openSite: widget.read, openLink: widget.openLink)) return;
    if (b.readable && widget.read != null) return widget.read!(b.readRoute, b.title);
    var ok = false;
    try { ok = await widget.open(b); } catch (_) { ok = false; }
    if (!ok && mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(widget.state.t('cannotOpen'))));
  }

  void _jump(String kind) {
    HapticFeedback.selectionClick();
    final ctx = _shelfKeys[kind]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic, alignment: .02);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final phone = s.books;
    return ListenableBuilder(
      listenable: Listenable.merge([s, phone]),
      builder: (context, _) => FutureBuilder<List<Book>>(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Loading();
          if (snap.hasError) return LoadError(text: s.t('loadError'), again: s.t('retry'), onRetry: () => setState(() { _load = widget.source.load(); }));
          final all = snap.data ?? const <Book>[];
          final grades = {for (final b in all) if (RegExp(r'^\d+$').hasMatch(b.grade)) b.grade}.toList()..sort((a, b) => int.parse(a).compareTo(int.parse(b)));
          var list = filterBooks(all, kind: _kind, subject: _subject, grade: _grade, query: _q);
          if (_savedOnly) list = list.where((b) => s.isSaved(b.id)).toList();
          final kept = phone == null ? 0 : all.where(phone.isSaved).length;
          if (_phoneOnly && phone != null) list = list.where(phone.isSaved).toList();
          final shelf = shelves(list);
          final cs = Theme.of(context).colorScheme;
          return Stack(children: [
            SingleChildScrollView(controller: _scroll, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('openBooks'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(s.t('hostNote'), style: Theme.of(context).textTheme.bodySmall),
                    if (phone != null && !_filtered) GoOnReading(state: s, shelf: phone, books: all, pick: widget.pick, open: _open),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchHint'), isDense: true,
                          suffixIcon: _q.isEmpty ? null : IconButton(tooltip: s.t('clearFilters'), icon: const Icon(Icons.close), onPressed: () => setState(() { _q = ''; _search.clear(); }))),
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    const SizedBox(height: 10),
                    // one line that slides, so that the first book is near; what clears the filters stands below it, always in sight
                    SingleChildScrollView(key: const Key('book-filters'), scrollDirection: Axis.horizontal, child: Row(spacing: 8, children: [
                      _Pick(label: s.t('allKinds'), value: _kind, items: {for (final k in kindOrder) k: s.t('shelf_$k')}, onChanged: (v) => setState(() => _kind = v)),
                      _Pick(label: s.t('allSubjects'), value: _subject, items: {for (final k in subjectOrder.where((x) => x != 'all')) k: subjectNames[k]!}, onChanged: (v) => setState(() => _subject = v)),
                      _Pick(label: s.t('allGrades'), value: _grade, items: {for (final g in grades) g: '${s.t('grade')} $g'}, onChanged: (v) => setState(() => _grade = v)),
                      FilterChip(
                        avatar: Icon(_savedOnly ? Icons.bookmark : Icons.bookmark_border, size: 18, color: _savedOnly ? onChosenChip(context) : null),
                        label: Text('${s.t('saved')} (${s.saved.length})'),
                        selected: _savedOnly,
                        onSelected: (v) { HapticFeedback.selectionClick(); setState(() => _savedOnly = v); },
                      ),
                      if (kept > 0 || _phoneOnly) FilterChip(
                        key: const Key('on-phone'),
                        avatar: Icon(_phoneOnly ? Icons.offline_pin : Icons.offline_pin_outlined, size: 18, color: _phoneOnly ? onChosenChip(context) : null),
                        label: Text('${s.t('rdSaved')} ($kept)'),
                        selected: _phoneOnly,
                        onSelected: (v) { HapticFeedback.selectionClick(); setState(() => _phoneOnly = v); },
                      ),
                    ])),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(list.length == 1 ? s.t('booksCountOne') : '${list.length} ${s.t('booksCount')}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant))),
                      if (_filtered) TextButton.icon(onPressed: _clear, icon: const Icon(Icons.filter_alt_off, size: 18), label: Text(s.t('clearFilters'))),
                    ]),
                    if (shelf.length > 1) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                        for (final e in shelf.entries) Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(key: Key('jump_${e.key}'), label: Text('${s.t('shelf_${e.key}')} · ${e.value.length}'), onPressed: () => _jump(e.key)),
                        ),
                      ])),
                    ],
                  ]),
              ),
              if (list.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(s.t('noMatch'), textAlign: TextAlign.center))),
              for (final e in shelf.entries) ...[
                Padding(
                  key: _shelfKeys.putIfAbsent(e.key, GlobalKey.new),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: Row(children: [
                    Icon(_kindIcon[e.key] ?? Icons.collections_bookmark, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 8),
                    Flexible(child: Text(s.t('shelf_${e.key}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                    const SizedBox(width: 8),
                    Chip(label: Text('${e.value.length}'), visualDensity: VisualDensity.compact),
                  ]),
                ),
                // The whole list is built at once (about 70 cards), so "jump to a shelf" always has somewhere to scroll to.
                for (final b in e.value) _BookTile(book: b, state: s, open: _open, here: b.readable && (widget.read != null || phone != null)),
              ],
              const SizedBox(height: 88),
            ])),
            Positioned(
              right: 16,
              bottom: 16,
              child: ValueListenableBuilder<bool>(
                valueListenable: _showTop,
                builder: (context, show, _) => AnimatedScale(
                  scale: show ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  // While it is scaled away it must also be gone for a screen reader and for touch.
                  child: Visibility(
                    visible: show,
                    maintainState: true,
                    maintainAnimation: true,
                    maintainSize: true,
                    child: FloatingActionButton.small(
                      tooltip: s.t('toTop'),
                      onPressed: () => _scroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic),
                      child: const Icon(Icons.keyboard_arrow_up),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.value, required this.items, required this.onChanged});
  final String label, value;
  final Map<String, String> items;
  final void Function(String) onChanged;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: label,
        onSelected: (v) { HapticFeedback.selectionClick(); onChanged(v); },
        itemBuilder: (_) => [PopupMenuItem(value: '', child: Text(label)), for (final e in items.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
        child: Chip(label: Text(value.isEmpty ? label : (items[value] ?? label)), avatar: const Icon(Icons.arrow_drop_down), backgroundColor: value.isEmpty ? null : Theme.of(context).colorScheme.primary.withValues(alpha: .16)),
      );
}

const _spine = {
  'mathematics': Color(0xFF3D7DCA), 'physics': Color(0xFFC98A1B), 'chemistry': Color(0xFFD0583D), 'biology': Color(0xFF3F9B66),
  'ict': Color(0xFF2A8FB0), 'technical-drawing': Color(0xFF8F7A63), 'general-science': Color(0xFFD08A3A), 'english': Color(0xFF9A62B3),
};

const _subjectIcon = {
  'mathematics': Icons.calculate, 'physics': Icons.bolt, 'chemistry': Icons.science, 'biology': Icons.eco,
  'ict': Icons.computer, 'technical-drawing': Icons.architecture, 'general-science': Icons.public, 'english': Icons.translate,
};

const _kindIcon = {'textbook': Icons.menu_book, 'teacher_guide': Icons.cast_for_education, 'exam': Icons.quiz, 'framework': Icons.account_tree, 'guide': Icons.tips_and_updates};

/// The little book cover on a tile: the subject's colour as a soft gradient, its icon, and the grade in a corner.
class _Cover extends StatelessWidget {
  const _Cover({required this.color, required this.icon, required this.grade});
  final Color color;
  final IconData icon;
  final String grade;
  @override
  Widget build(BuildContext context) => Container(
        width: 52, height: 68,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(6), bottomLeft: Radius.circular(6), topRight: Radius.circular(12), bottomRight: Radius.circular(12)),
          color: Color.lerp(color, Colors.black, .18),
        ),
        child: Stack(children: [
          Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 5, decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: const BorderRadius.only(topLeft: Radius.circular(6), bottomLeft: Radius.circular(6))))),
          Center(child: Icon(icon, color: Colors.white, size: 26)),
          if (grade.isNotEmpty && grade.length <= 2) Positioned(right: 5, bottom: 3, child: Text(grade, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12))),
        ]),
      );
}

class _BookTile extends StatelessWidget {
  const _BookTile({required this.book, required this.state, required this.open, required this.here});
  final Book book;
  final AppState state;
  final Future<void> Function(Book) open;
  final bool here;
  @override
  Widget build(BuildContext context) {
    final c = _spine[book.subject] ?? const Color(0xFF7A8A7F), saved = state.isSaved(book.id), phone = here ? state.books : null, line = phone == null ? null : savedLine(state, phone, book);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => open(book),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                child: _Cover(color: c, icon: _subjectIcon[book.subject] ?? Icons.menu_book, grade: book.grade),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${gradeText(state, book.grade)} · ${subjectNames[book.subject] ?? book.subject}', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Color.lerp(c, Theme.of(context).colorScheme.onSurface, .35), fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(book.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (book.source.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(book.source, style: Theme.of(context).textTheme.bodySmall)),
                    if (here) Padding(padding: const EdgeInsets.only(top: 6), child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(line == null ? Icons.auto_stories : Icons.offline_pin, size: 16, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 6),
                      Flexible(child: Text(line ?? state.t('readHere'), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700))),
                    ])),
                  ]),
                ),
              ),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                  tooltip: state.t(saved ? 'unsave' : 'save'),
                  icon: AnimatedSwitcher(duration: const Duration(milliseconds: 160), child: Icon(saved ? Icons.bookmark : Icons.bookmark_border, key: ValueKey(saved), color: saved ? Theme.of(context).colorScheme.tertiary : null)),
                  onPressed: () { HapticFeedback.selectionClick(); state.toggleSaved(book.id); },
                ),
                if (phone != null) SaveBookButton(state: state, shelf: phone, book: book) else
                Semantics(label: '${state.t(here ? 'readHere' : 'openSite')}: ${book.title}', button: true, child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Icon(here ? Icons.chevron_right : Icons.open_in_new, size: here ? 24 : 20))),
              ]),
              const SizedBox(width: 6),
            ]),
          ),
        ),
      ),
    );
  }
}
