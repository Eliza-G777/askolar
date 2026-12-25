import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../models.dart';
import '../state.dart';

/// Search across what anybody may already see: tutors, tutor courses, competitions, books, schools and clubs. People are not searchable.
/// The database does the finding (`search_all`) and decides what each person may see; this page only asks, waits a moment after the last key,
/// shows what came back, and opens the chosen result through the same door every other link uses.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.state, required this.open});
  final AppState state;

  /// Opens a website link (such as `#tutor/meseret`) through the shell, which picks a native screen or a website page.
  final void Function(String link, String title) open;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

IconData kindIcon(String kind) => switch (kind) {
      'tutor' => Icons.school_outlined,
      'tutor_course' => Icons.play_circle_outline,
      'competition' => Icons.emoji_events_outlined,
      'book' => Icons.menu_book_outlined,
      'school' => Icons.apartment_outlined,
      'club' => Icons.groups_outlined,
      _ => Icons.search,
    };

Color kindColor(String kind) => switch (kind) {
      'tutor' => const Color(0xFF0F5A3D),
      'tutor_course' => const Color(0xFF3F51B5),
      'competition' => const Color(0xFFE3A72F),
      'book' => const Color(0xFF8D6E63),
      'school' => const Color(0xFF00897B),
      'club' => const Color(0xFFB5452F),
      _ => const Color(0xFF0F5A3D),
    };

enum _Phase { idle, short, loading, error, done }

class _SearchPageState extends State<SearchPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _wait;
  int _seq = 0; // a late answer to an older question never replaces a newer one
  String? _kind;
  _Phase _phase = _Phase.idle;
  List<SearchHit> _hits = const [];

  AppState get s => widget.state;

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed(String _) {
    _wait?.cancel();
    final q = cleanQuery(_text.text);
    if (q.isEmpty) {
      _seq++;
      setState(() { _phase = _Phase.idle; _hits = const []; });
      return;
    }
    if (!searchable(q)) {
      _seq++;
      setState(() { _phase = _Phase.short; _hits = const []; });
      return;
    }
    setState(() => _phase = _Phase.loading);
    _wait = Timer(const Duration(milliseconds: 300), _run);
  }

  Future<void> _run() async {
    final q = cleanQuery(_text.text);
    if (!searchable(q)) return;
    final mine = ++_seq;
    setState(() => _phase = _Phase.loading);
    try {
      final hits = await s.search.search(q, kind: _kind);
      if (!mounted || mine != _seq) return;
      setState(() { _hits = hits; _phase = _Phase.done; });
    } catch (_) {
      if (!mounted || mine != _seq) return;
      setState(() { _hits = const []; _phase = _Phase.error; });
    }
  }

  void _pick(String? kind) {
    HapticFeedback.selectionClick();
    setState(() => _kind = kind);
    final q = cleanQuery(_text.text);
    if (searchable(q)) { _wait?.cancel(); _run(); }
  }

  void _choose(SearchHit h) {
    if (!h.hasLink) return;
    HapticFeedback.selectionClick();
    Navigator.of(context).pop();
    widget.open(h.link, h.title);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          key: const Key('search-field'),
          controller: _text,
          focusNode: _focus,
          autofocus: true,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          onChanged: _typed,
          onSubmitted: (_) { _wait?.cancel(); _typed(_text.text); if (searchable(cleanQuery(_text.text))) _run(); },
          decoration: InputDecoration(
            hintText: s.t('searchHint'),
            border: InputBorder.none,
            suffixIcon: _text.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('search-clear'),
                    tooltip: s.t('clearFilters'),
                    icon: const Icon(Icons.close),
                    onPressed: () { _text.clear(); _typed(''); _focus.requestFocus(); },
                  ),
          ),
        ),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 52,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final k in [null, ...searchKinds])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('sk-${k ?? 'all'}'),
                    label: Text(s.t('sk_${k ?? 'all'}')),
                    avatar: k == null ? null : Icon(kindIcon(k), size: 16),
                    selected: _kind == k,
                    showCheckmark: false,
                    onSelected: (_) => _pick(k),
                  ),
                ),
            ]),
          ),
        ),
        if (s.search.isDemo) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(s.t('searchSample'), key: const Key('search-sample'), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant))),
        if (_phase == _Phase.loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: _body(context)),
      ]),
    );
  }

  Widget _message(BuildContext context, IconData icon, String text, {Key? key, Widget? action}) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: cs.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(text, key: key, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          if (action != null) ...[const SizedBox(height: 12), action],
        ]),
      ),
    );
  }

  Widget _body(BuildContext context) {
    switch (_phase) {
      case _Phase.idle:
        return _message(context, Icons.search, s.t('searchPrompt'), key: const Key('search-prompt'));
      case _Phase.short:
        return _message(context, Icons.keyboard_outlined, s.t('searchShort'), key: const Key('search-short'));
      case _Phase.error:
        return _message(context, Icons.cloud_off_outlined, s.t('searchFail'), key: const Key('search-fail'), action: OutlinedButton(onPressed: _run, child: Text(s.t('retry'))));
      case _Phase.loading:
        if (_hits.isEmpty) return const SizedBox.shrink();
        return _list(context);
      case _Phase.done:
        if (_hits.isEmpty) return _message(context, Icons.search_off, s.t('searchNone'), key: const Key('search-none'));
        return _list(context);
    }
  }

  Widget _list(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: _hits.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final h = _hits[i], c = atNight(Theme.of(context).brightness, kindColor(h.kind));
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            key: Key('hit-${h.kind}-${h.ref}'),
            borderRadius: BorderRadius.circular(14),
            onTap: h.hasLink ? () => _choose(h) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
                    child: Icon(kindIcon(h.kind), color: c, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [s.t('sk_${h.kind}'), if (h.detail.isNotEmpty) h.detail].join(' · '),
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.3),
                      ),
                    ]),
                  ),
                  if (h.hasLink) Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
