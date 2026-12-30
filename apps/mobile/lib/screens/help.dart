import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../state.dart';
import '../theme.dart';
import '../words_pages.dart';

/// Answers to the questions people ask most, with a search over the words on the screen.
class HelpPage extends StatefulWidget {
  const HelpPage({super.key, required this.state, required this.openLink});
  final AppState state;
  final void Function(String link, String title) openLink;
  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme, role = s.user?.role;
    final words = _q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    bool has(String k) { final t = '${s.t('${k}q')} ${s.t('${k}a')}'.toLowerCase(); return words.every(t.contains); }
    final shown = [for (final (g, list) in helpGroups) if (list.any((x) => has(x.$1))) (g, [for (final x in list) if (has(x.$1)) x])];
    return Scaffold(
      appBar: AppBar(title: Text(s.t('heTitle'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
        PageHero(icon: Icons.help_outline, name: 'Supademy', title: s.t('heTitle'), text: s.t('heText')),
        const SizedBox(height: 14),
        TextField(key: const Key('help-search'), onChanged: (v) => setState(() => _q = v), textInputAction: TextInputAction.search, decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('heSearch'))),
        if (shown.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(s.t('heNone'), textAlign: TextAlign.center)),
        for (final (g, list) in shown) ...[
          Padding(padding: const EdgeInsets.fromLTRB(0, 22, 0, 8), child: Semantics(header: true, child: Text(s.t(g), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)))),
          Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias, child: Column(children: [
            for (final (k, to, who) in list) ExpansionTile(
              key: Key(k), shape: const Border(), collapsedShape: const Border(), title: Text(s.t('${k}q'), style: tt.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('${k}a'), style: tt.bodyMedium),
                if (to.isNotEmpty && (s.user == null || who == null || who.contains(role))) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton(onPressed: () => widget.openLink('#$to', s.t('${k}l')), child: Text(s.t('${k}l')))),
              ],
            ),
          ])),
        ],
      ]),
    );
  }
}

/// How tutoring works, in four steps.
class TutoringStepsPage extends StatelessWidget {
  const TutoringStepsPage({super.key, required this.state, required this.onFind});
  final AppState state;
  final VoidCallback onFind;
  @override
  Widget build(BuildContext context) {
    final s = state, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('hwTitle'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
        PageHero(icon: Icons.person_search_outlined, name: s.t('barTutors'), title: s.t('hwTitle'), text: s.t('hwText')),
        const SizedBox(height: 16),
        for (var i = 1; i <= 4; i++) Padding(padding: const EdgeInsets.only(bottom: 16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(kRoundSmall)), child: Text('$i', style: tt.titleMedium?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.t('hw$i'), style: tt.titleMedium), const SizedBox(height: 2), Text(s.t('hw${i}t'), style: tt.bodyMedium)])),
        ])),
        InfoBox(title: s.t('barTutors'), icon: Icons.verified_user_outlined, child: Text(s.t('hwSafe'))),
        const SizedBox(height: 18),
        FilledButton(onPressed: onFind, child: Text(s.t('barTutors'))),
      ]),
    );
  }
}
