import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services.dart';
import '../state.dart';

/// Opens a book's link in the phone's browser. Only https links reach this point.
Future<void> openBook(Book b) async {
  final uri = Uri.tryParse(b.url);
  if (uri != null && b.openable) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

String gradeText(AppState s, String g) {
  if (g == 'all') return s.t('allGradesTag');
  final r = RegExp(r'^(\d+)-(\d+)$').firstMatch(g);
  return r == null ? '${s.t('grade')} $g' : '${s.t('grades')} ${r.group(1)} ${s.t('to')} ${r.group(2)}';
}

class BooksTab extends StatefulWidget {
  const BooksTab({super.key, required this.state, required this.source, this.open = openBook});
  final AppState state;
  final BookSource source;
  final Future<void> Function(Book) open;
  @override
  State<BooksTab> createState() => _BooksTabState();
}

class _BooksTabState extends State<BooksTab> {
  late final Future<List<Book>> _load = widget.source.load();
  String _kind = '', _subject = '', _grade = '', _q = '';

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => FutureBuilder<List<Book>>(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final all = snap.data ?? const <Book>[];
          final grades = {for (final b in all) if (RegExp(r'^\d+$').hasMatch(b.grade)) b.grade}.toList()..sort((a, b) => int.parse(a).compareTo(int.parse(b)));
          final list = filterBooks(all, kind: _kind, subject: _subject, grade: _grade, query: _q);
          final shelf = shelves(list);
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('openBooks'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(s.t('hostNote'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchHint'), isDense: true),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                    _Pick(label: s.t('allKinds'), value: _kind, items: {for (final k in kindOrder) k: s.t('shelf_$k')}, onChanged: (v) => setState(() => _kind = v)),
                    const SizedBox(width: 8),
                    _Pick(label: s.t('allSubjects'), value: _subject, items: {for (final k in subjectOrder.where((x) => x != 'all')) k: subjectNames[k]!}, onChanged: (v) => setState(() => _subject = v)),
                    const SizedBox(width: 8),
                    _Pick(label: s.t('allGrades'), value: _grade, items: {for (final g in grades) g: '${s.t('grade')} $g'}, onChanged: (v) => setState(() => _grade = v)),
                  ])),
                ]),
              ),
            ),
            if (list.isEmpty) SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.t('noMatch'), textAlign: TextAlign.center)))),
            for (final e in shelf.entries) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: Row(children: [
                    Text(s.t('shelf_${e.key}'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Chip(label: Text('${e.value.length}'), visualDensity: VisualDensity.compact),
                  ]),
                ),
              ),
              SliverList.builder(itemCount: e.value.length, itemBuilder: (context, i) => _BookTile(book: e.value[i], state: s, open: widget.open)),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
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
        onSelected: onChanged,
        itemBuilder: (_) => [PopupMenuItem(value: '', child: Text(label)), for (final e in items.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
        child: Chip(label: Text(value.isEmpty ? label : (items[value] ?? label)), avatar: const Icon(Icons.arrow_drop_down), backgroundColor: value.isEmpty ? null : Theme.of(context).colorScheme.primary.withValues(alpha: .16)),
      );
}

const _spine = {
  'mathematics': Color(0xFF3D7DCA), 'physics': Color(0xFFC98A1B), 'chemistry': Color(0xFFD0583D), 'biology': Color(0xFF3F9B66),
  'ict': Color(0xFF2A8FB0), 'technical-drawing': Color(0xFF8F7A63), 'general-science': Color(0xFFD08A3A), 'english': Color(0xFF9A62B3),
};

class _BookTile extends StatelessWidget {
  const _BookTile({required this.book, required this.state, required this.open});
  final Book book;
  final AppState state;
  final Future<void> Function(Book) open;
  @override
  Widget build(BuildContext context) {
    final c = _spine[book.subject] ?? const Color(0xFF7A8A7F);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => open(book),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 6, color: c),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${gradeText(state, book.grade)} · ${subjectNames[book.subject] ?? book.subject}', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: c, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(book.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (book.source.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(book.source, style: Theme.of(context).textTheme.bodySmall)),
                  ]),
                ),
              ),
              Padding(padding: const EdgeInsets.only(right: 12), child: Semantics(label: '${state.t('openSite')}: ${book.title}', button: true, child: const Icon(Icons.open_in_new))),
            ]),
          ),
        ),
      ),
    );
  }
}
