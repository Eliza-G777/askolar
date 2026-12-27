import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'labs.dart';
import 'parts.dart';

/// Sending something in to a competition: a number from a lab, a few tries of it, or a project, once. Marking is the database's or the judges'.
class CompEntryPage extends StatefulWidget {
  const CompEntryPage({super.key, required this.state, required this.source, required this.comp, required this.openSite, this.now});
  final AppState state;
  final CompeteSource source;
  final Competition comp;
  final void Function(String route, String title) openSite;
  final DateTime? now;
  @override
  State<CompEntryPage> createState() => _CompEntryPageState();
}

class _CompEntryPageState extends State<CompEntryPage> {
  /// Reads the page again; [Loaded] gives it.
  Future<void> Function()? _again;
  final _value = TextEditingController(), _note = TextEditingController(), _link = TextEditingController();
  bool _busy = false;
  String _error = '';
  LabTry? _last;
  /// When a timed lab challenge runs out.
  DateTime? _until;
  AppState get s => widget.state;
  Competition get c => widget.comp;
  bool get _open => c.phase(widget.now ?? DateTime.now()) == CompPhase.open;

  @override
  void dispose() {
    for (final x in [_value, _note, _link]) { x.dispose(); }
    super.dispose();
  }

  Future<(CompInfo, CompEntry?)> _read() async {
    // opening a lab challenge begins it, as on the website: the database takes no number before that
    if (c.kind == 'lab' && _open) {
      final from = await widget.source.startQuiz(c.id);
      if (c.minutes > 0) _until = from.add(Duration(minutes: c.minutes));
    }
    return (widget.source.info(c.id), widget.source.entry(c.id)).wait;
  }

  Future<void> _run(Future<void> Function() go) async {
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = ''; });
    try {
      await go();
      HapticFeedback.mediumImpact();
      await _again?.call();
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _check() {
    final v = num.tryParse(_value.text.trim().replaceAll(',', '.'));
    if (v == null) return setState(() => _error = s.t('entNeedNumber'));
    _run(() async => _last = await widget.source.submitLab(c.id, v, _note.text.trim()));
  }

  Future<void> _send() async {
    if (!RegExp(r'^https://\S{4,}$', caseSensitive: false).hasMatch(_link.text.trim())) return setState(() => _error = s.t('entNeedLink'));
    if (!await askFirst(context, s, title: s.t('entSendAsk'), text: s.t('entOnce'), yes: s.t('quizHandIn'))) return;
    if (mounted) await _run(() => widget.source.submitProject(c.id, _link.text.trim(), _note.text.trim()));
  }

  String _n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(c.title)),
        body: Loaded<(CompInfo, CompEntry?)>(
          state: s,
          load: _read,
          builder: (context, both, again) {
            _again = again;
            final entry = both.$2 ?? const CompEntry();
            return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
              if (c.kind == 'lab') ..._lab(context, both.$1.lab, entry) else ..._project(context, entry),
            ]);
          },
        ),
      );

  Widget _head(BuildContext context, String word) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Semantics(header: true, child: Text(s.t(word), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
      );
  Widget get _wrong => _error.isEmpty
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(bottom: 12), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('entry-error'), style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600))));
  Widget _button(String word, VoidCallback go) =>
      FilledButton(key: const Key('entry-send'), onPressed: _busy ? null : go, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t(word)));

  List<Widget> _lab(BuildContext context, CompLab? lab, CompEntry e) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    if (lab == null) return [Text(s.t('entNoLab'))];
    final left = (lab.tries - e.used).clamp(0, lab.tries), last = _last;
    return [
      _head(context, 'entGoal'),
      Text(lab.goal.isEmpty ? s.t('entGoalPlain') : lab.goal, style: tt.bodyLarge?.copyWith(height: 1.45)),
      const SizedBox(height: 12),
      if (_until case final until? when _open) _TimeLeft(state: s, until: until),
      OutlinedButton.icon(key: const Key('entry-lab'), onPressed: () => openLab(context, s, lab.labId, c.title, widget.openSite), icon: const Icon(Icons.science_outlined), label: Text(s.t('openLab'))),
      const SizedBox(height: 24),
      if (last != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            liveRegion: true,
            child: InfoBox(
              key: const Key('entry-result'), icon: last.hit ? Icons.check_circle_outline : Icons.science_outlined,
              title: s.t(last.hit ? 'entHit' : 'entMiss').replaceFirst('{n}', _n(last.score)),
              child: Text(s.t(last.hit ? 'entIsIn' : left > 0 ? 'entAgain' : 'entLastTry')),
            ),
          ),
        ),
      if (_open && left > 0) ...[
        _head(context, 'entNumber'),
        const SizedBox(height: 4),
        TextField(
          key: const Key('entry-value'), controller: _value, enabled: !_busy, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(labelText: s.t('entResult'), suffixText: lab.unit),
        ),
        const SizedBox(height: 12),
        TextField(key: const Key('entry-note'), controller: _note, enabled: !_busy, maxLength: 300, decoration: InputDecoration(labelText: s.t('entChanged'), counterText: '')),
        const SizedBox(height: 14),
        _wrong,
        _button('entCheck', _check),
        const SizedBox(height: 12),
      ] else
        _wrong,
      Text([
        s.t('entTries').replaceFirst('{n}', '$left').replaceFirst('{m}', '${lab.tries}'),
        if (e.sent && e.score != null) s.t('entBest').replaceFirst('{n}', _n(e.score!)),
      ].join(' '), key: const Key('entry-tries'), style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
    ];
  }

  List<Widget> _project(BuildContext context, CompEntry e) {
    final cs = Theme.of(context).colorScheme;
    if (e.sent) {
      final judged = e.status == 'judged' && e.score != null;
      return [
        InfoBox(
          key: const Key('entry-result'), icon: judged ? Icons.gavel : Icons.check_circle_outline,
          title: judged ? s.t('quizScore').replaceFirst('{s}', _n(e.score!)).replaceFirst('{m}', _n(e.max ?? 0)) : s.t('quizHandedIn'),
          child: Text(judged ? (e.feedback.isEmpty ? '' : e.feedback) : s.t('entWaits')),
        ),
        if (e.link.isNotEmpty) ...[const SizedBox(height: 18), _head(context, 'entYours'), SelectableText(e.link)],
        if (e.note.isNotEmpty) ...[const SizedBox(height: 8), Text(e.note, style: TextStyle(color: cs.onSurfaceVariant, height: 1.45))],
      ];
    }
    if (!_open) return [Text(s.t('entClosed'))];
    return [
      _head(context, 'entSendProject'),
      const SizedBox(height: 4),
      TextField(key: const Key('entry-link'), controller: _link, enabled: !_busy, keyboardType: TextInputType.url, autocorrect: false, maxLength: 300,
          decoration: InputDecoration(labelText: s.t('entLink'), hintText: 'https://', helperText: s.t('entLinkHelp'), helperMaxLines: 4, counterText: '')),
      const SizedBox(height: 14),
      TextField(key: const Key('entry-note'), controller: _note, enabled: !_busy, minLines: 3, maxLines: 8, maxLength: 2000, textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: s.t('entTell'), alignLabelWithHint: true)),
      const SizedBox(height: 8),
      _wrong,
      _button('quizHandIn', _send),
    ];
  }
}

/// The time that is left, by the minute, and by the second in the last one.
class _TimeLeft extends StatefulWidget {
  const _TimeLeft({required this.state, required this.until});
  final AppState state;
  final DateTime until;
  @override
  State<_TimeLeft> createState() => _TimeLeftState();
}

class _TimeLeftState extends State<_TimeLeft> {
  late final Timer _tick = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.until.difference(DateTime.now()), over = d.isNegative;
    final text = over ? widget.state.t('entTimeUp') : '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        const Icon(Icons.timer_outlined, size: 20),
        const SizedBox(width: 8),
        Text(text, key: const Key('entry-time'), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }
}

/// The rules, prizes and marks of a competition, read when its sheet opens. A failed read shows nothing: the rest of the sheet still works.
class CompMore extends StatefulWidget {
  const CompMore({super.key, required this.state, required this.source, required this.comp});
  final AppState state;
  final CompeteSource source;
  final Competition comp;
  @override
  State<CompMore> createState() => _CompMoreState();
}

class _CompMoreState extends State<CompMore> {
  late final Future<CompInfo> _info = widget.source.info(widget.comp.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<CompInfo>(
        future: _info,
        builder: (context, snap) {
          final i = snap.data;
          if (i == null) return const SizedBox.shrink();
          final t = widget.state.t, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
          Widget part(String word, List<Widget> rows) => Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(t(word), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                  const SizedBox(height: 4),
                  ...rows,
                ]),
              );
          Widget row(String a, [String b = '', String end = '']) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text.rich(TextSpan(text: a, children: [if (b.isNotEmpty) TextSpan(text: '  $b', style: TextStyle(color: cs.onSurfaceVariant))]), style: const TextStyle(height: 1.4))),
                  if (end.isNotEmpty) Text(end, style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              );
          return Column(key: const Key('comp-more'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (i.eligibility.isNotEmpty) part('compWho', [Text(i.eligibility)]),
            if (i.rules.isNotEmpty) part('compRules', [Text(i.rules, style: const TextStyle(height: 1.45))]),
            if (i.prizes.isNotEmpty) part('compPrizes', [for (final p in i.prizes) row('${p.place}. ${p.title}', p.more)]),
            if (i.judged.isNotEmpty) part('compJudged', [for (final x in i.judged) row(x.name, x.more, t('compPoints').replaceFirst('{n}', '${x.points}'))]),
            if (i.rounds.length > 1) part('compRounds', [for (final x in i.rounds) row(x.title, '', x.ends == null ? '' : MaterialLocalizations.of(context).formatShortMonthDay(x.ends!))]),
            if (i.sponsors.isNotEmpty) part('compSponsors', [Text(i.sponsors.join(', '))]),
          ]);
        },
      );
}

/// Asks who somebody competes for, when there is a choice: themselves, their school, or a club. Null when they close the question.
Future<CompSide?> pickSide(BuildContext context, AppState s, CompeteSource source, Competition c) async {
  if (!c.forSchools) return const CompSide.self();
  final school = (s.user?.schoolId ?? '').isNotEmpty || source.isDemo;
  List<({String id, String name, bool allowed})> clubs;
  try {
    clubs = [for (final x in await source.clubs()) if (x.allowed) x];
  } catch (_) {
    clubs = const [];
  }
  if (!school && clubs.isEmpty) return const CompSide.self();
  if (!context.mounted) return null;
  return showModalBottomSheet<CompSide>(
    context: context, showDragHandle: true, useSafeArea: true, isScrollControlled: true,
    builder: (d) => SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Semantics(header: true, child: Text(s.t('compFor'), style: Theme.of(d).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)))),
        ListTile(key: const Key('side-self'), leading: const Icon(Icons.person_outline), title: Text(s.t('compForMe')), onTap: () => Navigator.pop(d, const CompSide.self())),
        if (school) ListTile(key: const Key('side-school'), leading: const Icon(Icons.school_outlined), title: Text(s.t('compForSchool')), onTap: () => Navigator.pop(d, const CompSide.school())),
        for (final x in clubs) ListTile(key: Key('side-${x.id}'), leading: const Icon(Icons.groups_outlined), title: Text(x.name), onTap: () => Navigator.pop(d, CompSide.club(x.id))),
      ]),
    ),
  );
}
