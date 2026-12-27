import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../state.dart';
import 'sessions.dart' show dayMonth;

/// "Next up" on Home: the few things this person should do next, the same list the website's home shows.
/// The database gives a kind and plain values; this card writes the sentence in the reader's language.
/// It shows nothing while loading, when there is nothing to do, or when the database is not updated yet, so Home never gets an empty box.
class NextUpCard extends StatefulWidget {
  const NextUpCard({super.key, required this.state, required this.open});
  final AppState state;

  /// Opens the item's website link (such as `#assignment-3`) through the shell, which decides between a native screen and a website page.
  final void Function(String link, String title) open;

  @override
  State<NextUpCard> createState() => _NextUpCardState();
}

class _NextUpCardState extends State<NextUpCard> with WidgetsBindingObserver {
  List<NextUp> _items = const [];
  String? _who;
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(_onState);
    _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A different person (signing in or out) gets their own list, never the last person's.
  void _onState() {
    final id = widget.state.user?.id;
    if (id != _who) _load();
  }

  /// Coming back to the app is when the list has most likely changed (something handed in, a request answered).
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final u = widget.state.user;
    _who = u?.id;
    final mine = ++_loads;
    if (u == null) {
      if (_items.isNotEmpty && mounted) setState(() => _items = const []);
      return;
    }
    List<NextUp> got;
    try {
      got = await widget.state.nextUp.load(u);
    } catch (_) {
      got = const [];
    }
    // An older answer that arrives after a newer one, or after the person changed, is dropped.
    if (!mounted || mine != _loads || _who != widget.state.user?.id) return;
    setState(() => _items = got);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    if (s.user == null || _items.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        key: const ValueKey('next-up'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.bolt, size: 20, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(child: Semantics(header: true, child: Text(s.t('nextUp'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)))),
              if (s.nextUp.isDemo)
                Padding(padding: const EdgeInsets.only(right: 8), child: Chip(label: Text(s.t('sample')), visualDensity: VisualDensity.compact)),
            ]),
            const SizedBox(height: 4),
            for (var i = 0; i < _items.length; i++) _Row(state: s, item: _items[i], last: i == _items.length - 1, open: widget.open),
          ]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.state, required this.item, required this.last, required this.open});
  final bool last;
  final AppState state;
  final NextUp item;
  final void Function(String link, String title) open;

  /// When it is due, in words: Overdue, Today, Tomorrow, or the date. Dates follow the language where the phone knows it.
  String? _when(DateTime now) {
    final d = item.due;
    if (d == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    if (item.kind == 'handin' && diff < 0) return state.t('nuOverdue');
    if (diff == 0) return state.t('nuToday');
    if (diff == 1) return state.t('nuTomorrow');
    return dayMonth(d);
  }

  ({IconData icon, String title, String sub}) _text() {
    final w = _when(DateTime.now());
    final withWhen = w == null ? '' : (item.kind == 'handin' && w != state.t('nuOverdue') ? '${state.t('nuDue')} $w' : w);
    String join(String a, String b) => [a, b].where((x) => x.isNotEmpty).join(' · ');
    switch (item.kind) {
      case 'handin':
        return (icon: Icons.assignment_outlined, title: item.title, sub: join(item.detail, withWhen));
      case 'lecture':
        return (icon: Icons.slideshow, title: item.title, sub: join(item.detail, withWhen));
      case 'mark':
        return (icon: Icons.fact_check_outlined, title: item.n == 1 ? state.t('nuMarkOne') : '${item.n} ${state.t('nuMarkMany')}', sub: '');
      case 'request':
        return (icon: Icons.inbox_outlined, title: item.n == 1 ? state.t('nuRequestOne') : '${item.n} ${state.t('nuRequestMany')}', sub: '');
      case 'approve':
        return (icon: Icons.how_to_reg_outlined, title: item.n == 1 ? state.t('nuApproveOne') : '${item.n} ${state.t('nuApproveMany')}', sub: '');
      case 'join':
        return (icon: Icons.person_add_alt_outlined, title: item.n == 1 ? state.t('nuJoinOne') : '${item.n} ${state.t('nuJoinMany')}', sub: '');
      case 'absent':
        return (icon: Icons.event_busy_outlined, title: '${item.title.isEmpty ? state.t('nuYourChild') : item.title} ${state.t('nuAbsent')}', sub: '');
      default:
        return (icon: Icons.chevron_right, title: item.title, sub: item.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final x = _text();
    final overdue = item.kind == 'handin' && _when(DateTime.now()) == state.t('nuOverdue');
    // The thread's colour says when: red is late, gold is now, green can wait.
    final late = overdue || item.kind == 'absent';
    final now = !late && (_when(DateTime.now()) == state.t('nuToday') || const {'mark', 'request', 'approve', 'join'}.contains(item.kind));
    final tone = late ? kFlagRed : now ? const Color(0xFFD3A32E) : kFlagGreen;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Color.lerp(tone, Colors.white, .4)! : now ? const Color(0xFF7A5B00) : Color.lerp(tone, Colors.black, .12)!;
    return InkWell(
      key: ValueKey('nu-${item.kind}-${item.ref.isEmpty ? item.n : item.ref}'),
      borderRadius: BorderRadius.circular(12),
      onTap: item.hasLink ? () => open(item.link, x.title) : null,
      child: Stack(children: [
        if (!last) Positioned(left: 19, top: 44, bottom: 0, child: ColoredBox(color: tone.withValues(alpha: .55), child: const SizedBox(width: 2.5))),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: .1), border: Border.all(color: tone, width: 2)),
                child: Icon(x.icon, size: 18, color: ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(x.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                    if (x.sub.isNotEmpty)
                      Text(x.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: overdue ? cs.error : cs.onSurfaceVariant, fontWeight: overdue ? FontWeight.w600 : FontWeight.w400)),
                  ]),
                ),
              ),
            if (item.hasLink) Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            const SizedBox(width: 6),
            ]),
          ),
        ),
      ]),
    );
  }
}
