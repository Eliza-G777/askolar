import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../i18n.dart';
import '../services.dart';
import '../state.dart';
import 'notices.dart';

/// "Good morning", "Good afternoon" or "Good evening" from the phone's clock.
String _dayPart(AppState s) {
  final h = DateTime.now().hour;
  return s.t(h < 12 ? 'goodMorning' : h < 18 ? 'goodAfternoon' : 'goodEvening').toUpperCase();
}

String _roleLabel(AppState s, String role) => switch (role) {
      'parent' => s.t('roleParent'),
      'teacher' => s.t('roleTeacher'),
      'student' => s.t('roleStudent'),
      _ => role.isEmpty ? '' : role[0].toUpperCase() + role.substring(1),
    };

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.state, required this.go, required this.open, this.notices, required this.openNotices, required this.openCompete});
  final AppState state;
  final void Function(int tab) go;
  /// Opens a page of the website full screen: a route like "#my/tutors" and the title for its bar.
  final void Function(String route, String title) open;
  /// Where the bell reads from; null hides the bell (connected but not signed in).
  final NoticeSource? notices;
  final Future<void> Function() openNotices;
  final VoidCallback openCompete;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final u = state.user, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          Row(children: [
            const AskolarMark(size: 38),
            const SizedBox(width: 10),
            Text('Askolar', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
            const Spacer(),
            if (notices != null) NoticeBell(key: ValueKey('bell-${u?.id}'), state: state, source: notices!, onOpen: openNotices),
            PopupMenuButton<Lang>(
              tooltip: state.t('language'),
              icon: const Icon(Icons.translate),
              onSelected: state.setLang,
              itemBuilder: (_) => [for (final l in Lang.values) CheckedPopupMenuItem(value: l, checked: l == state.lang, child: Text(l.label))],
            ),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0F5A3D), Color(0xFF0A3A28)])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(_dayPart(state), style: const TextStyle(color: Color(0xFFF2C65A), fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: .3)),
                      if (u != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(10)),
                          child: Text(_roleLabel(state, u.role), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 6),
                    Text(u == null ? state.t('welcome') : '${state.t('hello')}, ${u.firstName}!', style: tt.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.15)),
                    const SizedBox(height: 8),
                    Text(state.t('tagline'), style: const TextStyle(color: Color(0xE0FFFFFF), fontSize: 15)),
                    if (u == null) ...[
                      const SizedBox(height: 18),
                      FilledButton(onPressed: () => go(4), child: Text(state.t('signIn'))),
                    ],
                  ]),
                ),
                const WeaveStripe(height: 5),
              ]),
            ),
          ),
          const SizedBox(height: 18),
          _Appear(index: 1, child: _Feature(icon: Icons.science, title: state.t('openLabs'), body: state.t('labsDesc'), color: const Color(0xFF1B6F8F), onTap: () => go(1))),
          _Appear(index: 2, child: switch (u?.role) {
            'parent' => _Feature(icon: Icons.family_restroom, title: state.t('openFamily'), body: state.t('familyDesc'), color: const Color(0xFF3F51A0), onTap: () => go(2)),
            'teacher' => _Feature(icon: Icons.fact_check, title: state.t('openTeach'), body: state.t('teachDesc'), color: const Color(0xFF3F51A0), onTap: () => go(2)),
            _ => _Feature(icon: Icons.school, title: state.t('openLearn'), body: state.t('learnDesc'), color: const Color(0xFF3F51A0), onTap: () => go(2)),
          }),
          const SizedBox(height: 4),
          _Appear(index: 3, child: _Pair(
            left: _Tile(icon: Icons.person_search, title: state.t('tutors'), body: state.t('tutorsDesc'), color: const Color(0xFF2E7D4F), onTap: () => open('#my/tutors', state.t('tutors'))),
            right: _Tile(icon: Icons.emoji_events, title: state.t('compete'), body: state.t('competeDesc'), color: const Color(0xFFB5452F), onTap: openCompete),
          )),
          _Appear(index: 4, child: _Pair(
            left: _Tile(icon: Icons.account_balance, title: state.t('schools'), body: state.t('schoolsDesc'), color: const Color(0xFF8A5A12), onTap: () => open('#my/school', state.t('schools'))),
            right: _Tile(icon: Icons.explore, title: state.t('explore'), body: state.t('exploreDesc'), color: const Color(0xFF8E4E86), onTap: () => open('#my/community', state.t('explore'))),
          )),
          _Appear(index: 5, child: _Door(icon: Icons.menu_book, title: state.t('openBooks'), body: state.t('booksDesc'), color: const Color(0xFF0F5A3D), onTap: () => go(3))),
        ]);
      },
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({required this.icon, required this.title, required this.body, required this.color, required this.onTap});
  final IconData icon;
  final String title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // A darker shade of the product colour for the icon on a pale tint, so it stays readable in both themes.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Color.lerp(color, dark ? Colors.white : Colors.black, dark ? .35 : .2)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 6, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: .18), child: Icon(icon, color: ink, size: 26)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
                    const SizedBox(height: 3),
                    Text(body, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35)),
                  ])),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward, color: cs.onSurfaceVariant),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One of the two main doors: a full-width card in the product's own colour, with a large icon and a short line.
class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.body, required this.color, required this.onTap});
  final IconData icon;
  final String title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final deep = Color.lerp(color, Colors.black, .38)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.black, .12)!, deep]),
            boxShadow: [BoxShadow(color: color.withValues(alpha: .28), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
              child: Row(children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18.5)),
                  const SizedBox(height: 3),
                  Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 13.5, height: 1.3)),
                ])),
                const Icon(Icons.arrow_forward, color: Colors.white),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two small tiles side by side, of equal height.
class _Pair extends StatelessWidget {
  const _Pair({required this.left, required this.right});
  final Widget left, right;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: left), const SizedBox(width: 12), Expanded(child: right)])),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.body, required this.color, required this.onTap});
  final IconData icon;
  final String title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Color.lerp(color, dark ? Colors.white : Colors.black, dark ? .35 : .2)!;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: ink, size: 26),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 3),
            Text(body, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35, color: cs.onSurfaceVariant)),
            const Spacer(),
            Align(alignment: Alignment.bottomRight, child: Icon(Icons.arrow_forward, size: 18, color: ink)),
          ]),
        ),
      ),
    );
  }
}

/// A card that slides up and fades in, one after another, when Home opens. It runs once and stays out of the way of tests and
/// of people who turned animations off.
class _Appear extends StatelessWidget {
  const _Appear({required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: c)),
      child: child,
    );
  }
}
