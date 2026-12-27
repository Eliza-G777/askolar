import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../lab_pack.dart';
import '../sims.dart';
import '../state.dart';
import 'lab_page.dart';
import 'sims_more.dart';
import 'sims_native.dart';

const _subjectColor = {'physics': Color(0xFFC98A1B), 'chemistry': Color(0xFFD0583D), 'biology': Color(0xFF3F9B66), 'math': Color(0xFF3D7DCA)};
const _subjectIcon = {'physics': Icons.bolt, 'chemistry': Icons.science, 'biology': Icons.eco, 'math': Icons.calculate};

/// Opens a lab. Every lab is packed inside the app ([LabPage]). Where there is no pack (the web preview), eleven have a version written
/// for the app, and the others open the website's page, when it can be opened.
void openLab(BuildContext context, AppState state, String id, String title, void Function(String route, String title)? openSite) {
  HapticFeedback.selectionClick();
  final pack = state.labPack;
  if (pack != null && pack.has(id)) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabPage(state: state, pack: pack, id: id, title: title, openSite: openSite)));
    return;
  }
  final page = switch (id) {
    'pendulum-energy' => PendulumPage(state: state),
    'projectile-motion' => ProjectilePage(state: state),
    'ohms-law' => OhmPage(state: state),
    'forces-motion' => ForcesPage(state: state),
    'unit-circle' => UnitCirclePage(state: state),
    'dice-probability' => DicePage(state: state),
    'ph-scale' => PhPage(state: state),
    'graph-transformer' => GraphPage(state: state),
    'predator-prey' => PredatorPreyPage(state: state),
    'titration-lab' => TitrationPage(state: state),
    'balance-equations' => BalancePage(state: state),
    _ => null,
  };
  if (page != null) {
    // the guided investigation (predict, test, explain) is part of the website's lab, one press away
    final guide = openSite == null ? null : () => openSite('#$id', title);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabGuide(open: guide, label: state.t('labsGuide'), child: page)));
  } else {
    openSite?.call('#$id', title);
  }
}

/// Labs and simulations: the website's whole catalogue, searchable by subject. The ones marked "Runs in the app" work with no internet;
/// the rest open their lab on the website.
class LabsTab extends StatefulWidget {
  const LabsTab({super.key, required this.state, required this.openSite, this.load});
  final AppState state;
  final void Function(String route, String title) openSite;
  /// Where the catalogue text comes from; the app's own bundled copy unless a test says otherwise.
  final Future<String> Function()? load;
  @override
  State<LabsTab> createState() => _LabsTabState();
}

class _LabsTabState extends State<LabsTab> {
  late final Future<List<Sim>> _sims = (widget.load ?? () => rootBundle.loadString('assets/sims.json'))().then(parseSims);
  String _subject = '', _q = '';
  AppState get _s => widget.state;
  bool _here(Sim x) => x.native || (_s.labPack?.has(x.id) ?? false);

  @override
  void initState() {
    super.initState();
    _s.labTime.refresh();
  }

  void _open(Sim x) => openLab(context, _s, x.id, x.titleIn(_s.lang.name), widget.openSite);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([_s, _s.labTime]),
      builder: (context, _) => FutureBuilder<List<Sim>>(
        future: _sims,
        builder: (context, snap) {
          final all = snap.data ?? const <Sim>[];
          final mine = _s.labTime.all, done = all.where((x) => mine[x.id]?.completed ?? false).length;
          final q = _q.trim().toLowerCase();
          final shown = [for (final x in all) if ((_subject.isEmpty || x.subject == _subject) && x.matches(q, _s.lang.name)) x]
            ..sort((a, b) => (_here(a) ? 0 : 1).compareTo(_here(b) ? 0 : 1));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            Text(_s.t('labsHint'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            if (mine.isNotEmpty && all.isNotEmpty) ...[
              const SizedBox(height: 12),
              Semantics(label: '$done / ${all.length}', child: LinearProgressIndicator(value: done / all.length, minHeight: 8, borderRadius: BorderRadius.circular(8))),
              const SizedBox(height: 6),
              Text(_s.t('labsDone').replaceFirst('{n}', '$done').replaceFirst('{all}', '${all.length}'), style: tt.labelMedium),
            ],
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: _s.t('labsSearch'), isDense: true),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(_s.t('labsAll')), selected: _subject.isEmpty, onSelected: (_) => setState(() => _subject = ''))),
                for (final k in subjectKeys)
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(avatar: Icon(_subjectIcon[k], size: 18), label: Text(_s.t('subj_$k')), selected: _subject == k, onSelected: (_) => setState(() => _subject = _subject == k ? '' : k))),
              ]),
            ),
            const SizedBox(height: 8),
            if (snap.connectionState != ConnectionState.done) const Loading(),
            if (snap.connectionState == ConnectionState.done && shown.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(_s.t('noMatch'), textAlign: TextAlign.center))),
            for (final x in shown) _SimCard(state: _s, sim: x, here: _here(x), time: mine[x.id], onTap: () => _open(x)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => widget.openSite('#labs', _s.t('labsTitle')), icon: const Icon(Icons.open_in_new), label: Text(_s.t('labsAllSite'))),
          ]);
        },
      ),
    );
  }
}

class _SimCard extends StatelessWidget {
  const _SimCard({required this.state, required this.sim, required this.here, required this.onTap, this.time});
  final AppState state;
  final Sim sim;
  /// Runs inside the app, with no internet.
  final bool here;
  final LabTime? time;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, c = _subjectColor[sim.subject] ?? cs.primary;
    final dark = Theme.of(context).brightness == Brightness.dark, ink = Color.lerp(c, dark ? Colors.white : Colors.black, dark ? .35 : .15)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 48, height: 48,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: c.withValues(alpha: .14)),
              child: Icon(_subjectIcon[sim.subject] ?? Icons.science, color: ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sim.titleIn(state.lang.name), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25)),
                const SizedBox(height: 3),
                Text('${state.t('subj_${sim.subject}')}${sim.level.isEmpty ? '' : ' · ${sim.levelIn(state.lang.name)}'}', style: tt.bodySmall?.copyWith(color: ink, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(sim.blurbIn(state.lang.name), maxLines: 3, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.35)),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(here ? Icons.offline_bolt_outlined : Icons.open_in_new, size: 16, color: here ? cs.primary : cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Flexible(child: Text(state.t(here ? 'labsNative' : 'labsOnSite'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.labelMedium?.copyWith(color: here ? cs.primary : cs.onSurfaceVariant, fontWeight: FontWeight.w700))),
                  if (time != null) ...[
                    const SizedBox(width: 10),
                    Icon(time!.completed ? Icons.check_circle : Icons.timelapse, size: 16, color: time!.completed ? Colors.green.shade700 : cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Flexible(child: Text(state.t(time!.completed ? 'labDone' : 'labStarted'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.labelMedium)),
                  ],
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
