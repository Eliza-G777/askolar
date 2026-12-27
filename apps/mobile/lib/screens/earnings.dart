import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../earnings.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import '../tutor_courses.dart';
import 'learn.dart' show EmptyNote;
import 'parts.dart';
import 'sessions.dart';

/// What families paid a tutor, and what waits for the tutor's answer.
class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key, required this.state, required this.tutors, required this.market, required this.fees, required this.openCourse, this.changed});
  final AppState state;
  final TutorSource tutors;
  final CourseMarket market;
  final IncomeSource fees;
  final void Function(String courseId) openCourse;
  /// A payment was answered: other places read again.
  final VoidCallback? changed;
  @override
  State<EarningsPage> createState() => _EarningsPageState();
}

class _EarningsPageState extends State<EarningsPage> {
  String _busy = '';
  AppState get s => widget.state;
  Profile get _me => s.user!;

  Future<Earnings> _load() async {
    final sessions = widget.tutors.sessions(_me), own = widget.market.own();
    return Earnings(await sessions ?? const [], await widget.fees.fees(await own));
  }

  Future<void> _session(TutorSession x, String action, Future<void> Function() again) async {
    final tried = await settleSession(context, s, widget.tutors, _me, x, action, busy: (on) { if (mounted) setState(() => _busy = on ? x.id : ''); });
    if (!tried || !mounted) return;
    widget.changed?.call();
    await again();
  }

  Future<void> _fee(ReceivedFee f, bool received, Future<void> Function() again) async {
    setState(() => _busy = f.id);
    try {
      await widget.fees.answer(f.id, received);
      if (mounted) toast(context, s.t(received ? 'eaOpened' : 'eaTold'));
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
    if (!mounted) return;
    setState(() => _busy = '');
    widget.changed?.call();
    await again();
  }

  Widget _row(ReceivedFee f, Future<void> Function() again) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, busy = _busy == f.id;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(f.student, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            Text(money(f.amountMinor), style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          ]),
          Text([f.course, if (f.at != null) shortDate(f.at!)].join(', '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (f.waiting) ...[
              FilledButton(key: Key('fee-yes-${f.id}'), onPressed: busy ? null : () => _fee(f, true, again), child: Text(s.t('seReceived'))),
              OutlinedButton(key: Key('fee-no-${f.id}'), onPressed: busy ? null : () => _fee(f, false, again), child: Text(s.t('seNotReceived'))),
            ] else ...[
              SmallChip(s.t(f.status == 'paid' ? 'sePaid' : 'seReturned'), color: Color(f.status == 'paid' ? 0xFF1F8A5B : 0xFF9A6A07)),
              TextButton(onPressed: () => widget.openCourse(f.courseId), child: Text(s.t('eaCourse'))),
            ],
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    Widget head(String key) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 0, 8), child: Semantics(header: true, child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
    return Scaffold(
      appBar: AppBar(title: Text(s.t('eaTitle'))),
      body: Loaded<Earnings>(
        state: s,
        load: _load,
        builder: (context, e, again) {
          SessionCard card(TutorSession x) => SessionCard(state: s, session: x, busy: _busy == x.id, onMoney: (action) => _session(x, action, again));
          final none = e.waiting == 0 && e.doneSessions.isEmpty && e.doneFees.isEmpty;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            Register([Figure(e.receivedMinor ~/ 100, s.t('eaBirr')), Figure(e.waiting, s.t('eaWaiting'))], columns: 2),
            if (none) EmptyNote(s.t('eaNone')),
            if (e.waiting > 0) ...[head('eaWaiting'), for (final x in e.openSessions) card(x), for (final f in e.openFees) _row(f, again)],
            if (e.doneSessions.isNotEmpty) ...[head('seTitle'), for (final x in e.doneSessions) card(x)],
            if (e.doneFees.isNotEmpty) ...[head('eaCourses'), for (final f in e.doneFees) _row(f, again)],
            const SizedBox(height: 14),
            Text(s.t('eaNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ]);
        },
      ),
    );
  }
}
