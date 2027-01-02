import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../lab_pack.dart';
import '../sims.dart';
import '../state.dart';
import 'lab_page.dart';
import 'sims_more.dart';
import 'sims_native.dart';

const _subjectIcon = {'physics': Icons.bolt, 'chemistry': Icons.science, 'biology': Icons.eco, 'math': Icons.calculate};

/// Opens a lab. Every lab is packed inside the app ([LabPage]). Where there is no pack, eleven have a version written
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

/// Labs and simulations: the website's whole catalogue, with a picture of each lab. One to carry on with first, then one lab of the day,
/// then every lab by subject. Where a lab is not packed in the app its card says it opens on the website.
class LabsTab extends StatefulWidget {
  const LabsTab({super.key, required this.state, required this.openSite, this.load});
  final AppState state;
  final void Function(String route, String title) openSite;
  /// Where the catalogue text comes from; the app's own bundled copy unless a test says otherwise.
  final Future<String> Function()? load;
  @override
  State<LabsTab> createState() => _LabsTabState();
}

/// The labs that make the best first look, one a day.
const _showpieces = ['dissection-lab', 'pendulum-energy', 'heart-detail', 'machines-lab', 'ph-scale', 'nerve-muscle', 'forces-motion', 'breathing-lab', 'electricity-maker', 'titration-lab'];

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
        builder: (context, snap) => LayoutBuilder(builder: (context, room) {
          final all = snap.data ?? const <Sim>[], lang = _s.lang.name;
          final mine = _s.labTime.all, done = all.where((x) => mine[x.id]?.completed ?? false).length;
          final q = _q.trim().toLowerCase();
          final shown = [for (final x in all) if ((_subject.isEmpty || (_subject == 'studio' ? x.studio > 0 : x.subject == _subject)) && x.matches(q, lang)) x];
          final studios = [for (final x in shown) if (x.studio > 0) x]..sort((a, b) => a.studio.compareTo(b.studio));
          final browsing = q.isEmpty && _subject.isEmpty;
          final started = [for (final x in all) if (mine[x.id] != null && !mine[x.id]!.completed) x];
          final day = DateTime.now().difference(DateTime(2026)).inDays, star = all.where((x) => x.id == _showpieces[day % _showpieces.length]).firstOrNull;
          // two cards beside each other on a phone, one where the letters are large, more on a tablet
          final wide = room.maxWidth - 32, letters = MediaQuery.textScalerOf(context).scale(1), across = math.max(1, (wide + 12) ~/ (168 * math.max(1, letters)));
          Widget grid(List<Sim> labs) => Column(children: [
                for (var i = 0; i < labs.length; i += across)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var j = i; j < i + across; j++) ...[
                          if (j > i) const SizedBox(width: 12),
                          Expanded(child: j < labs.length ? _LabCard(state: _s, sim: labs[j], here: _here(labs[j]), time: mine[labs[j].id], subject: q.isNotEmpty, onTap: () => _open(labs[j])) : const SizedBox.shrink()),
                        ],
                      ]),
                    ),
                  ),
              ]);
          Widget heading(String text, {String? count}) => Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 10),
                child: Row(children: [
                  Expanded(child: Semantics(header: true, child: Text(text, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)))),
                  if (count != null) Text(count, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            TextField(
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: _s.t('labsSearch'), isDense: true),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(_s.t('labsAll')), selected: _subject.isEmpty, onSelected: (_) => setState(() => _subject = ''))),
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: const Key('labs-studios'), avatar: Icon(Icons.handyman_outlined, size: 18, color: _subject == 'studio' ? onChosenChip(context) : null), label: Text(_s.t('labsStudios')), selected: _subject == 'studio', onSelected: (_) => setState(() => _subject = 'studio'))),
                for (final k in subjectKeys)
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(avatar: Icon(_subjectIcon[k], size: 18, color: _subject == k ? onChosenChip(context) : null), label: Text(_s.t('subj_$k')), selected: _subject == k, onSelected: (_) => setState(() => _subject = _subject == k ? '' : k))),
              ]),
            ),
            const SizedBox(height: 10),
            if (mine.isNotEmpty && all.isNotEmpty) ...[
              Semantics(label: '$done / ${all.length}', child: LinearProgressIndicator(value: done / all.length, minHeight: 8, borderRadius: BorderRadius.circular(8))),
              const SizedBox(height: 6),
              Text(_s.t('labsDone').replaceFirst('{n}', '$done').replaceFirst('{all}', '${all.length}'), style: tt.labelMedium),
            ] else
              Text(_s.t(all.isNotEmpty && all.every(_here) ? 'labsOffline' : 'labsHint'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            if (snap.connectionState != ConnectionState.done) const Loading(),
            if (snap.connectionState == ConnectionState.done && shown.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(_s.t('noMatch'), textAlign: TextAlign.center))),
            if (browsing && (_s.labPack?.has('mind-games') ?? false)) ...[const SizedBox(height: 12), _GamesCard(state: _s, onTap: () => openLab(context, _s, 'mind-games', _s.t('gamesTitle'), widget.openSite))],
            if (browsing && started.isNotEmpty) ...[heading(_s.t('labsGoOn')), grid(started.take(across).toList())],
            if (browsing && star != null) ...[heading(_s.t('labsDay')), _StarCard(state: _s, sim: star, onTap: () => _open(star)), const SizedBox(height: 4)],
            if (q.isNotEmpty) ...[const SizedBox(height: 14), grid(shown)] else ...[
              if (studios.isNotEmpty) ...[
                heading(_s.t('labsStudios'), count: '${studios.length}'),
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_s.t('labsStudiosHint'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                grid(studios),
              ],
              for (final k in subjectKeys)
                if (_subject != 'studio' && shown.any((x) => x.subject == k && x.studio == 0)) ...[
                  heading(_s.t('subj_$k'), count: '${shown.where((x) => x.subject == k && x.studio == 0).length}'),
                  grid([for (final x in shown) if (x.subject == k && x.studio == 0) x]),
                ],
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => widget.openSite('#labs', _s.t('labsTitle')), icon: const Icon(Icons.open_in_new), label: Text(_s.t('labsAllSite'))),
          ]);
        }),
      ),
    );
  }
}

/// The lab itself, as it looks when it runs (tools/build_lab_pictures.py). Decoration only: the lab's name is always written with it.
class LabPicture extends StatelessWidget {
  const LabPicture(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.5,
        child: Image.asset(
          'assets/lab_pics/$id-${Theme.of(context).brightness == Brightness.dark ? 'dark' : 'light'}.webp',
          fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => ColoredBox(color: cs.surfaceContainerHighest, child: Icon(Icons.science_outlined, size: 36, color: cs.onSurfaceVariant)),
        ),
      ),
    );
  }
}

class _LabCard extends StatelessWidget {
  const _LabCard({required this.state, required this.sim, required this.here, required this.subject, required this.onTap, this.time});
  final AppState state;
  final Sim sim;
  /// Runs inside the app, with no internet.
  final bool here;
  /// Names the subject too: search results stand under no heading.
  final bool subject;
  final LabTime? time;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, lang = state.lang.name, soft = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final done = time?.completed ?? false;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LabPicture(sim.id),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sim.titleIn(lang), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25)),
              const SizedBox(height: 4),
              Text([if (subject) state.t('subj_${sim.subject}'), if (sim.level.isNotEmpty) sim.levelIn(lang)].join(', '), style: soft),
              if (time != null || !here) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Icon(!here ? Icons.open_in_new : done ? Icons.check_circle : Icons.timelapse, size: 16, color: done ? atNight(Theme.of(context).brightness, Colors.green.shade700) : cs.onSurfaceVariant),
                  const SizedBox(width: 5),
                  Flexible(child: Text(state.t(!here ? 'labsOnSite' : done ? 'labDone' : 'labStarted'), style: tt.labelMedium)),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One lab across the whole width, with what it lets you do.
class _StarCard extends StatelessWidget {
  const _StarCard({required this.state, required this.sim, required this.onTap});
  final AppState state;
  final Sim sim;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, lang = state.lang.name;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('lab-of-the-day'),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(constraints: const BoxConstraints(maxHeight: 280), child: LabPicture(sim.id)),
          const FlagThread(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sim.titleIn(lang), style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
              const SizedBox(height: 6),
              Text(sim.blurbIn(lang), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant, height: 1.4)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The door to the mind games (packed like a lab, see lab_pack.dart).
class _GamesCard extends StatelessWidget {
  const _GamesCard({required this.state, required this.onTap});
  final AppState state;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        key: const Key('mind-games'),
        onTap: onTap,
        leading: Icon(Icons.extension, color: cs.primary),
        title: Text(state.t('gamesTitle'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        subtitle: Text(state.t('gamesSub')),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
