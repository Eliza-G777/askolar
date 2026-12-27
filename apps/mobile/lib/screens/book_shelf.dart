import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../book_pack.dart';
import '../models.dart';
import '../state.dart';
import 'parts.dart';

String _fill(String text, Map<String, Object> with_) => with_.entries.fold(text, (t, e) => t.replaceAll('{${e.key}}', '${e.value}'));

/// The head of the library: the books somebody is reading, each back at its line, and a PDF of their own. Somebody who has not started
/// a book reads what the reader does.
class GoOnReading extends StatefulWidget {
  const GoOnReading({super.key, required this.state, required this.shelf, required this.books, required this.open, required this.pick});
  final AppState state;
  final BookShelf shelf;
  final List<Book> books;
  final void Function(Book book) open;
  final Future<Book?> Function(BookShelf shelf) pick;
  @override
  State<GoOnReading> createState() => _GoOnReadingState();
}

class _GoOnReadingState extends State<GoOnReading> {
  bool _busy = false;
  AppState get _s => widget.state;

  Future<void> _own() async {
    setState(() => _busy = true);
    try {
      final b = await widget.pick(widget.shelf);
      if (b != null && mounted) widget.open(b);
    } catch (e) {
      debugPrint('The PDF did not open: $e');
      if (mounted) toast(context, _s.t('rdNoFile'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _forget(BookPlace p) async {
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      content: Text(_fill(_s.t(p.own ? 'rdForgetOwn' : 'rdForgetAsk'), {'t': p.title})),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(_s.t('cancel'))), FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(_s.t('rdForget')))],
    ));
    if (yes == true) await widget.shelf.forget(p);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.shelf, builder: (context, _) {
        final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, minutes = widget.shelf.minutesToday;
        // a book that left the library, or lost its PDF, cannot be opened: it waits, unseen, until it is back
        final on = [for (final p in widget.shelf.reading) if (p.own) (p, BookShelf.own(p.id, p.title)) else for (final b in widget.books) if (b.id == p.id && b.readable) (p, b)].take(4).toList();
        return Card(
          margin: const EdgeInsets.only(top: 14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Expanded(child: Text(_s.t(on.isEmpty ? 'rdStory' : 'rdGo'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                if (minutes > 0) Text(_fill(_s.t('rdToday'), {'n': minutes}), style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
              ]),
              if (on.isEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_s.t('rdStoryNote'), style: tt.bodySmall)),
              for (final (p, b) in on) InkWell(
                key: Key('go-on-${p.id}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () { HapticFeedback.selectionClick(); widget.open(b); },
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(_fill(_s.t('rdPage'), {'n': p.page, 'm': p.pages}), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 6),
                      ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: p.share, minHeight: 5, backgroundColor: cs.outlineVariant)),
                    ])),
                    IconButton(tooltip: '${_s.t('rdForget')}: ${p.title}', icon: const Icon(Icons.close, size: 20), onPressed: () => _forget(p)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(key: const Key('own-pdf'), onPressed: _busy ? null : _own, icon: const Icon(Icons.upload_file, size: 18), label: Text(_s.t('rdOwn'))),
            ]),
          ),
        );
      });
}

/// Saves one book on the phone, shows how far it is, and takes it off again.
class SaveBookButton extends StatelessWidget {
  const SaveBookButton({super.key, required this.state, required this.shelf, required this.book});
  final AppState state;
  final BookShelf shelf;
  final Book book;

  Future<void> _tap(BuildContext context) async {
    HapticFeedback.selectionClick();
    if (shelf.coming.containsKey(book.id)) return shelf.stop(book);
    if (shelf.isSaved(book)) {
      final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        content: Text(_fill(state.t('rdUnsaveAsk'), {'t': book.title})),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(state.t('cancel'))), FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(state.t('rdUnsave')))],
      ));
      if (yes == true) await shelf.unsave(book);
      return;
    }
    final m = ScaffoldMessenger.maybeOf(context);
    void say(String text) => m?..clearSnackBars()..showSnackBar(SnackBar(persist: false, content: Text(text)));
    try {
      if (await shelf.save(book)) say(state.t('rdSavedNow'));
    } catch (e) {
      debugPrint('${book.id} was not saved: $e');
      say(state.t('rdNoSave'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = shelf.coming[book.id], saved = shelf.isSaved(book), cs = Theme.of(context).colorScheme;
    return IconButton(
      key: Key('save-book-${book.id}'),
      tooltip: '${state.t(now != null ? 'rdStop' : saved ? 'rdUnsave' : 'rdSave')}: ${book.title}',
      icon: now != null
          ? SizedBox.square(dimension: 22, child: Stack(alignment: Alignment.center, children: [CircularProgressIndicator(value: now == 0 ? null : now, strokeWidth: 2.5), const Icon(Icons.stop, size: 12)]))
          : Icon(saved ? Icons.offline_pin : Icons.download_outlined, color: saved ? cs.primary : null),
      onPressed: () => _tap(context),
    );
  }
}

/// "On this phone · 12 MB", or how far a book has come. Null when there is nothing to say.
String? savedLine(AppState s, BookShelf shelf, Book b) {
  final now = shelf.coming[b.id], size = shelf.savedSize(b);
  if (now != null) return _fill(s.t('rdSaving'), {'n': (now * 100).round()});
  return size == null ? null : '${s.t('rdSaved')} · ${(size / 1048576).clamp(.1, 999).toStringAsFixed(size < 1048576 ? 1 : 0)} MB';
}
