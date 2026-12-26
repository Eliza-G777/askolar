import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../theme.dart';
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
                Text(_dayPart(state), style: const TextStyle(color: kYellow, fontWeight: FontWeight.w600, fontSize: 14)),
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
          _Door(word: state.t('labs'), title: state.t('openLabs'), body: state.t('labsDesc'), color: kLabs, onTap: () => go('labs')),
          switch (u?.role) {
            'parent' => _Door(word: state.t('family'), title: state.t('openFamily'), body: state.t('familyDesc'), color: kLabs, onTap: () => go('family')),
            'tutor' => _Door(word: state.t('tutors'), title: state.t('openTutoring'), body: state.t('tutoringDesc'), color: kTutors, onTap: () => go('requests')),
            'teacher' || 'educator' when u!.schoolAdmin => _Door(word: state.t('schools'), title: state.t('openSchoolWork'), body: state.t('schoolWorkDesc'), color: kSchools, onTap: () => go('people')),
            'teacher' || 'educator' => _Door(word: state.t('classes'), title: state.t('openTeach'), body: state.t('teachDesc'), color: kLearn, onTap: () => go('classes')),
            _ => _Door(word: state.t('learn'), title: state.t('openLearn'), body: state.t('learnDesc'), color: kLearn, onTap: () => go('learn')),
          },
          _Pair(
            left: _Tile(title: state.t('tutors'), body: state.t('tutorsDesc'), color: kTutors, onTap: () => open('#my/tutors', state.t('tutors'))),
            right: _Tile(title: state.t('compete'), body: state.t('competeDesc'), color: kCompete, onTap: openCompete),
          ),
          _Pair(
            left: _Tile(title: state.t('schools'), body: state.t('schoolsDesc'), color: kSchools, onTap: () => open('#my/school', state.t('schools'))),
            right: _Tile(title: state.t('explore'), body: state.t('exploreDesc'), color: kBooks, onTap: () => open('#my/community', state.t('explore'))),
          ),
          _Door(word: state.t('books'), title: state.t('openBooks'), body: state.t('booksDesc'), color: kBooks, onTap: () => go('books')),
        ]);
      },
    );
  }
}

/// A main place as one row: its letter tile, its name and a short line about it (the "Next up" rows above keep the chevron).
class _Door extends StatelessWidget {
  const _Door({required this.word, required this.title, required this.body, required this.color, required this.onTap});
  final String word, title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(children: [
            LetterTile(word, color: color, size: 56),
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
  const _Tile({required this.title, required this.body, required this.color, required this.onTap});
  final String title, body;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LetterTile(title, color: color, size: 56),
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
