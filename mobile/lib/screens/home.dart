import 'package:material_ui/material_ui.dart';

import '../state.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.state, required this.go});
  final AppState state;
  final void Function(int tab) go;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final u = state.user, cs = Theme.of(context).colorScheme;
        return ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u == null ? state.t('welcome') : '${state.t('hello')}, ${u.firstName}!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(state.t('tagline'), style: TextStyle(color: cs.onPrimary.withValues(alpha: .85))),
              if (u == null) ...[
                const SizedBox(height: 14),
                FilledButton(onPressed: () => go(4), child: Text(state.t('signIn'))),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          _Door(icon: Icons.science, title: state.t('openLabs'), color: const Color(0xFF1B6F8F), onTap: () => go(1)),
          _Door(icon: Icons.school, title: state.t('openLearn'), color: const Color(0xFF3F51A0), onTap: () => go(2)),
          _Door(icon: Icons.menu_book, title: state.t('openBooks'), color: const Color(0xFF8A5A12), onTap: () => go(3)),
        ]);
      },
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({required this.icon, required this.title, required this.color, required this.onTap});
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          minVerticalPadding: 16,
          leading: CircleAvatar(backgroundColor: color.withValues(alpha: .16), child: Icon(icon, color: color)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.arrow_forward),
          onTap: onTap,
        ),
      );
}
