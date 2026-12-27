import 'package:material_ui/material_ui.dart';

import '../explore_data.dart';
import '../state.dart';
import 'parts.dart';
import 'sessions.dart' show shortDate;

/// Whom I blocked, and the way back. Only short names: the app never learns more about them.
class BlockedPage extends StatelessWidget {
  const BlockedPage({super.key, required this.state, required this.source});
  final AppState state;
  final ExploreSource source;

  @override
  Widget build(BuildContext context) {
    final t = state.t, tt = Theme.of(context).textTheme, quiet = tt.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: Text(t('blTitle'))),
      body: Loaded<List<BlockedPerson>>(
        state: state,
        load: source.blocked,
        builder: (context, people, again) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          Text(t('blAbout'), style: quiet),
          const SizedBox(height: 12),
          if (people.isEmpty) Text(t('blNone'), style: tt.titleMedium),
          for (final p in people)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: tt.titleMedium),
                    if (p.since != null) Text(shortDate(p.since!.toLocal()), style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ])),
                  TextButton(
                    key: Key('unblock-${p.id}'),
                    onPressed: () async {
                      try {
                        await source.unblock(p.id);
                        if (context.mounted) toast(context, t('blUndone').replaceAll('{name}', p.name));
                        await again();
                      } catch (e) {
                        if (context.mounted) toast(context, failText(state, e));
                      }
                    },
                    child: Text(t('blUndo')),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
