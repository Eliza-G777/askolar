import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../earnings.dart';
import '../models.dart';
import '../pay_ways.dart';
import '../services.dart';
import '../state.dart';
import '../tutor_courses.dart';
import 'learn.dart' show EmptyNote;
import 'parts.dart';
import 'pay_ways.dart';
import 'sessions.dart' show dayMonth, shortDate;

/// What families paid a tutor, what waits for the tutor's answer, and how families pay.
class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key, required this.state, required this.tutors, required this.market, required this.fees, required this.openCourse, this.changed, this.desk});
  final AppState state;
  final TutorSource tutors;
  final CourseMarket market;
  final IncomeSource fees;
  final void Function(String courseId) openCourse;
  /// A payment was answered: other places read again.
  final VoidCallback? changed;
  final PayDesk? desk;
  @override
  State<EarningsPage> createState() => _EarningsPageState();
}

class _EarningsPageState extends State<EarningsPage> {
  String _busy = '';
  bool _all = false;
  late final PayDesk _desk = widget.desk ?? payDesk();
  AppState get s => widget.state;
  Profile get _me => s.user!;

  Future<(EarningsReport, List<PayWay>?)> _load() async {
    final ways = _desk.mine();
    ways.ignore();   // read below; a failure of the first question is shown first
    var e = await _desk.earnings();
    if (e == null) {
      final sessions = widget.tutors.sessions(_me), own = widget.market.own();
      own.ignore();
      e = EarningsReport.of(Earnings(await sessions ?? const [], await widget.fees.fees(await own)), whole: _desk.isDemo);
    }
    return (e, await ways);
  }

  /// "I received it", "not received", or "I gave it back".
  Future<void> _answer(PaidRow r, String action, Future<void> Function() again) async {
    if (action == 'back') {
      final sure = await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(s.t('seGaveBackAsk').replaceFirst('{fee}', money(r.amountMinor))), actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('seNotYet'))),
            FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(s.t('seGaveBack'))),
          ]));
      if (sure != true || !mounted) return;
    }
    setState(() => _busy = r.id);
    try {
      if (action == 'back') {
        await widget.tutors.givenBack(_me, r.id);
      } else if (r.sessionId.isNotEmpty) {
        await widget.tutors.answerPayment(_me, r.id, action == 'yes');
      } else {
        await widget.fees.answer(r.id, action == 'yes');
      }
      if (mounted) toast(context, s.t(switch (action) { 'back' => 'seReturned', 'no' => 'eaTold', _ => r.sessionId.isEmpty ? 'eaOpened' : 'seSaidReceived' }));
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
    if (!mounted) return;
    setState(() => _busy = '');
    widget.changed?.call();
    await again();
  }

  Widget _row(PaidRow r, Future<void> Function() again) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, night = Theme.of(context).brightness, busy = _busy == r.id;
    final how = [if (r.way.isNotEmpty) payWayName(s, r.way), r.ref].where((x) => x.isNotEmpty).join(' · ');
    Widget warn(String key, int color) => Text(s.t(key), style: tt.bodySmall?.copyWith(color: atNight(night, Color(color)), fontWeight: FontWeight.w700));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(r.student, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            Text(money(r.amountMinor), style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          ]),
          Text([r.title, if (r.at != null) shortDate(r.at!)].join(', '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          if (how.isNotEmpty) SelectableText(how, style: tt.bodyMedium),
          if (r.waiting && r.refSeen) warn('pwSeen', 0xFF9A6A07),
          if (r.toReturn) warn('seReturnTutor', 0xFFB3412E),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (r.waiting) ...[
              FilledButton(key: Key('fee-yes-${r.id}'), onPressed: busy ? null : () => _answer(r, 'yes', again), child: Text(s.t('seReceived'))),
              OutlinedButton(key: Key('fee-no-${r.id}'), onPressed: busy ? null : () => _answer(r, 'no', again), child: Text(s.t('seNotReceived'))),
            ] else if (r.toReturn) ...[
              // money paid online is returned by the Supademy team, not by the tutor
              if (r.provider == 'manual') FilledButton.tonal(key: Key('fee-back-${r.id}'), onPressed: busy ? null : () => _answer(r, 'back', again), child: Text(s.t('seGaveBack'))),
            ] else ...[
              SmallChip(s.t(r.status == 'paid' ? 'sePaid' : 'seReturned'), color: Color(r.status == 'paid' ? 0xFF1F8A5B : 0xFF9A6A07)),
              if (r.courseId.isNotEmpty) TextButton(onPressed: () => widget.openCourse(r.courseId), child: Text(s.t('eaCourse'))),
            ],
          ]),
        ]),
      ),
    );
  }

  /// Six months, one thin bar each, with the sum written out.
  Widget _months(EarningsReport e) {
    final top = e.months.fold(0, (n, m) => m.minor > n ? m.minor : n), cs = Theme.of(context).colorScheme;
    return Column(children: [
      for (final m in e.months)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 44, child: Text(dayMonth(m.month).split(' ').last)),
              Expanded(child: ExcludeSemantics(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: m.minor / top, minHeight: 8, color: cs.primary, backgroundColor: cs.onSurface.withValues(alpha: .08))))),
              const SizedBox(width: 10),
              Text(money(m.minor), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    Widget head(String key) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 0, 8), child: Semantics(header: true, child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
    return Scaffold(
      appBar: AppBar(title: Text(s.t('eaTitle'))),
      body: Loaded<(EarningsReport, List<PayWay>?)>(
        state: s,
        load: _load,
        builder: (context, got, again) {
          final (e, ways) = got;
          final open = e.open, done = e.done, card = ways == null ? null : PayWaysCard(state: s, desk: _desk, ways: ways, changed: again);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            Register([
              Figure(e.monthMinor ~/ 100, s.t('eaMonth')),
              Figure(e.receivedMinor ~/ 100, s.t('eaBirr')),
              Figure(e.waitingMinor ~/ 100, s.t('eaWaitBirr')),
              Figure(e.unpaidMinor ~/ 100, s.t('eaUnpaid')),
            ], columns: 2),
            if (card != null && ways!.isEmpty) card,
            if (open.isNotEmpty) ...[head('eaWaiting'), for (final r in open) _row(r, again)],
            if (open.isEmpty && done.isEmpty) EmptyNote(s.t('eaNone')),
            if (e.months.any((m) => m.minor > 0)) ...[head('eaMonths'), _months(e)],
            if (done.isNotEmpty) ...[
              head('eaReceived'),
              for (final r in _all ? done : done.take(10)) _row(r, again),
              if (!_all && done.length > 10) TextButton(key: const Key('ea-all'), onPressed: () => setState(() => _all = true), child: Text(s.t('eaAll'))),
            ],
            if (card != null && ways!.isNotEmpty) card,
            const SizedBox(height: 14),
            if (e.onlineMinor > 0) Text(s.t('eaOnline').replaceFirst('{n}', money(e.onlineMinor)), style: tt.bodySmall),
            Text(s.t(e.whole ? 'eaNoteAll' : 'eaNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ]);
        },
      ),
    );
  }
}
