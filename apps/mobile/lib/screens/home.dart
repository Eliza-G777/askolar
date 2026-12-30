import 'package:material_ui/material_ui.dart';

import '../ai_studio.dart' show aiRoles;
import '../brand.dart';
import '../school_office.dart';
import '../state.dart';
import '../theme.dart' show kRound;
import 'next_up.dart';

/// "Good morning", "Good afternoon" or "Good evening" from the phone's clock.
String _dayPart(AppState s) {
  final h = DateTime.now().hour;
  return s.t(h < 12 ? 'goodMorning' : h < 18 ? 'goodAfternoon' : 'goodEvening');
}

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
                Text(_dayPart(state), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600, fontSize: 14)),
                if (u != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(10)),
                    child: Text(roleLabel(state, u), style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(u == null ? state.t('welcome') : '${state.t('hello')}, ${u.firstName}!', style: tt.headlineSmall?.copyWith(height: 1.2)),
              const SizedBox(height: 6),
              Text(state.t('tagline'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 15)),
              if (u == null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: () => go('account'), child: Text(state.t('signIn'))),
              ],
            ]),
          ),
          const SizedBox(height: 16),
          NextUpCard(state: state, open: open),
          // every place at once, without scrolling: a picture and a name
          _Places([
            switch (u?.role) {
              'parent' => _Place(icon: Icons.family_restroom_outlined, title: state.t('openFamily'), onTap: () => go('family')),
              'tutor' => _Place(icon: Icons.inbox_outlined, title: state.t('openTutoring'), onTap: () => go('requests')),
              // a school admin's work is the portal, next to this
              'teacher' || 'educator' when u!.schoolAdmin && schoolOf(u).isNotEmpty => null,
              'teacher' || 'educator' when u!.schoolAdmin => _Place(icon: Icons.account_balance_outlined, title: state.t('openSchoolWork'), onTap: () => go('people')),
              'teacher' || 'educator' => _Place(icon: Icons.fact_check_outlined, title: state.t('openTeach'), onTap: () => go('classes')),
              _ when state.leaves('academy') => null,
              _ => _Place(icon: Icons.school_outlined, title: state.t('openLearn'), onTap: () => go('learn')),
            },
            // a parent's portal is their children's school place
            if (u?.role == 'parent' || schoolOf(u).isNotEmpty) _Place(key: const Key('home-portal'), icon: Icons.account_balance_outlined, title: state.t('soPortal'), onTap: () => open('#my/school', state.t('soPortal'))),
            if (!state.leaves('studio')) _Place(icon: Icons.science_outlined, title: state.t('openLabs'), onTap: () => go('labs')),
            _Place(icon: Icons.auto_stories_outlined, title: state.t('openBooks'), onTap: () => go('books')),
            if (!state.leaves('tutors')) _Place(icon: Icons.person_search_outlined, title: state.t('tutors'), onTap: () => open('#my/tutors', state.t('tutors'))),
            if (!state.leaves('challenges')) _Place(icon: Icons.emoji_events_outlined, title: state.t('compete'), onTap: openCompete),
            _Place(icon: Icons.holiday_village_outlined, title: state.t('schools'), onTap: () => open('#schools', state.t('schools'))),
            if (!state.leaves('explore')) _Place(icon: Icons.explore_outlined, title: state.t('explore'), onTap: () => open('#my/community', state.t('explore'))),
            if (aiRoles.contains(u?.role)) _Place(key: const Key('home-ai'), icon: Icons.auto_awesome_outlined, title: state.t('aiTitle'), onTap: () => open('#ai', state.t('aiTitle'))),
          ].nonNulls.toList()),
        ]);
      },
    );
  }
}

/// The places on one card, four in a row like the apps on a phone; two when the phone's letters are large, more on a tablet.
class _Places extends StatelessWidget {
  const _Places(this.places);
  final List<_Place> places;
  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
          child: LayoutBuilder(builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final n = scale > 1.35 ? 2 : box.maxWidth > 640 ? 6 : box.maxWidth < 320 || scale > 1.1 ? 3 : 4;
            return Column(children: [
              for (var i = 0; i < places.length; i += n)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var k = i; k < i + n; k++) Expanded(child: k < places.length ? places[k] : const SizedBox.shrink()),
                ]),
            ]);
          }),
        ),
      );
}

class _Place extends StatelessWidget {
  const _Place({super.key, required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(kRound),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(3, 8, 3, 8),
          child: Column(children: [
            IconTile(icon, size: 56),
            const SizedBox(height: 7),
            Text(title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.25)),
          ]),
        ),
      );
}
