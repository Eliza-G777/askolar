import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../state.dart';
import 'next_up.dart';

/// "Good morning", "Good afternoon" or "Good evening" from the phone's clock.
String _dayPart(AppState s) {
  final h = DateTime.now().hour;
  return s.t(h < 12 ? 'goodMorning' : h < 18 ? 'goodAfternoon' : 'goodEvening');
}

String _roleLabel(AppState s, Profile u) => switch (u.role) {
      'parent' => s.t('roleParent'),
      'teacher' || 'educator' => u.schoolAdmin ? s.t('roleSchoolAdmin') : s.t('roleTeacher'),
      'student' => s.t('roleStudent'),
      'tutor' => s.t('roleTutor'),
      _ => u.role.isEmpty ? '' : u.role[0].toUpperCase() + u.role.substring(1),
    };

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.state, required this.go, required this.open, required this.openCompete});
  final AppState state;

  /// Goes to a place by name: `labs`, `learn`, `family`, `classes`, `books` or `account`. The shell knows where each lives for this person.
  final void Function(String place) go;
  /// Opens a page of the website full screen: a route like "#my/tutors" and the title for its bar.
  final void Function(String route, String title) open;
  final VoidCallback openCompete;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final u = state.user, tt = Theme.of(context).textTheme;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          HeroCard(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // A Wrap, so a long role name (such as "School admin" in Amharic) drops under the greeting instead of overflowing.
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(_dayPart(state), style: const TextStyle(color: Color(0xFFF2C65A), fontWeight: FontWeight.w600, fontSize: 14)),
                if (u != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
                    child: Text(_roleLabel(state, u), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(u == null ? state.t('welcome') : '${state.t('hello')}, ${u.firstName}!', style: tt.headlineSmall?.copyWith(color: Colors.white, height: 1.2)),
              const SizedBox(height: 6),
              Text(state.t('tagline'), style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 15)),
              if (u == null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: () => go('account'), child: Text(state.t('signIn'))),
              ],
            ]),
          ),
          const SizedBox(height: 16),
          NextUpCard(state: state, open: open),
          _Door(icon: Icons.science, title: state.t('openLabs'), body: state.t('labsDesc'), color: const Color(0xFF1B6F8F), onTap: () => go('labs')),
          switch (u?.role) {
            'parent' => _Door(icon: Icons.family_restroom, title: state.t('openFamily'), body: state.t('familyDesc'), color: const Color(0xFF3F51A0), onTap: () => go('family')),
            'tutor' => _Door(icon: Icons.inbox, title: state.t('openTutoring'), body: state.t('tutoringDesc'), color: const Color(0xFF3F51A0), onTap: () => go('requests')),
            'teacher' || 'educator' when u!.schoolAdmin => _Door(icon: Icons.account_balance, title: state.t('openSchoolWork'), body: state.t('schoolWorkDesc'), color: const Color(0xFF3F51A0), onTap: () => go('people')),
            'teacher' || 'educator' => _Door(icon: Icons.fact_check, title: state.t('openTeach'), body: state.t('teachDesc'), color: const Color(0xFF3F51A0), onTap: () => go('classes')),
            _ => _Door(icon: Icons.school, title: state.t('openLearn'), body: state.t('learnDesc'), color: const Color(0xFF3F51A0), onTap: () => go('learn')),
          },
          _Pair(
            left: _Tile(icon: Icons.person_search, title: state.t('tutors'), body: state.t('tutorsDesc'), color: const Color(0xFF2E7D4F), onTap: () => open('#my/tutors', state.t('tutors'))),
            right: _Tile(icon: Icons.emoji_events, title: state.t('compete'), body: state.t('competeDesc'), color: const Color(0xFFB5452F), onTap: openCompete),
          ),
          _Pair(
            left: _Tile(icon: Icons.account_balance, title: state.t('schools'), body: state.t('schoolsDesc'), color: const Color(0xFF8A5A12), onTap: () => open('#my/school', state.t('schools'))),
            right: _Tile(icon: Icons.explore, title: state.t('explore'), body: state.t('exploreDesc'), color: const Color(0xFF8E4E86), onTap: () => open('#my/community', state.t('explore'))),
          ),
          _Door(icon: Icons.menu_book, title: state.t('openBooks'), body: state.t('booksDesc'), color: const Color(0xFF0F5A3D), onTap: () => go('books')),
        ]);
      },
    );
  }
}

/// A main place as one row: a tinted icon, its name, a short line about it (the "Next up" rows above keep the chevron).
class _Door extends StatelessWidget {
  const _Door({required this.icon, required this.title, required this.body, required this.color, required this.onTap});
  final IconData icon;
  final String title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, dark = Theme.of(context).brightness == Brightness.dark;
    // A darker shade of the product colour for the icon on a pale tint, so it stays readable in both themes.
    final ink = Color.lerp(color, dark ? Colors.white : Colors.black, dark ? .4 : .15)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: ink, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
              const SizedBox(height: 3),
              Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35, color: cs.onSurfaceVariant)),
            ])),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward, size: 20, color: cs.onSurfaceVariant),
          ]),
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
              decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: ink, size: 26),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 3),
            Text(body, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35, color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}
