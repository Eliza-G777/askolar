import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../pay_ways.dart';
import '../services.dart';
import '../state.dart';
import 'pay_ways.dart';

/// "Fees to pay": the tutor course fees the person still owes. Nothing is shown when there are none, or when they cannot be read.
class FeesPanel extends StatefulWidget {
  const FeesPanel({super.key, required this.state, required this.source, this.openSite, this.desk});
  final AppState state;
  final FeeSource source;
  /// Where the fee is sent; the app's own unless a test gives another.
  final PayDesk? desk;
  /// Opens a website page inside the app (online checkout stays there).
  final void Function(String route, String title)? openSite;
  @override
  State<FeesPanel> createState() => _FeesPanelState();
}

class _FeesPanelState extends State<FeesPanel> {
  late Future<List<CourseFee>> _fees = _read();

  AppState get s => widget.state;
  Profile get _who => s.user ?? const Profile(id: 'demo', username: 'demo', fullName: 'Liya', role: 'student');

  Future<List<CourseFee>> _read() => widget.source.fees(_who);

  @override
  void didUpdateWidget(FeesPanel old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) _fees = _read();
  }

  void _reload() {
    if (mounted) setState(() { _fees = _read(); });
  }

  Future<void> _open(CourseFee f) async {
    HapticFeedback.selectionClick();
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      builder: (_) => _FeeSheet(state: s, source: widget.source, fee: f, who: _who, desk: widget.desk ?? payDesk(), openSite: widget.openSite),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return FutureBuilder<List<CourseFee>>(
      future: _fees,
      builder: (context, snap) {
        final fees = snap.data ?? const <CourseFee>[];
        if (fees.isEmpty) return const SizedBox.shrink();
        return Card(
          key: const Key('fees'),
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Text(s.t('feesToPay'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            for (final f in fees)
              ListTile(
                key: Key('fee-${f.courseId}-${f.studentId}'),
                onTap: () => _open(f),
                title: Text(f.title),
                subtitle: Text([if (!f.mine) f.student, s.t(f.manualWaiting && f.claimed ? 'sePayWaiting' : 'seNotPaid')].where((x) => x.isNotEmpty).join(' · ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(f.amount, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

/// One fee: how to pay the tutor, saying it was paid, and taking that back.
class _FeeSheet extends StatefulWidget {
  const _FeeSheet({required this.state, required this.source, required this.fee, required this.who, required this.desk, this.openSite});
  final Profile who;
  final PayDesk desk;
  final AppState state;
  final FeeSource source;
  final CourseFee fee;
  final void Function(String route, String title)? openSite;
  @override
  State<_FeeSheet> createState() => _FeeSheetState();
}

class _FeeSheetState extends State<_FeeSheet> {
  bool _busy = false;
  String _error = '';
  /// Where to send it (Telebirr, a bank); null while it is being asked.
  List<PayWay>? _ways;
  AppState get s => widget.state;
  CourseFee get f => widget.fee;

  @override
  void initState() {
    super.initState();
    if (f.manualWaiting && f.claimed) { _ways = const []; return; }
    // without an answer the tutor's own words are still shown
    widget.desk.toPay(widget.who, course: f.courseId, student: f.mine ? null : f.studentId).then((l) => l, onError: (_) => const <PayWay>[]).then((l) { if (mounted) setState(() => _ways = l); });
  }

  Future<void> _say(String way, String ref) async {
    final messenger = ScaffoldMessenger.of(context), nav = Navigator.of(context);
    await widget.desk.sayPaid(course: f.courseId, student: f.mine ? null : f.studentId, way: way, ref: ref);
    if (widget.desk.isDemo) await widget.source.paidTutor(f);   // the sample fees keep their own list
    if (!mounted) return;
    nav.pop(true);
    messenger..removeCurrentSnackBar()..showSnackBar(SnackBar(content: Text(s.t('sePayTold'))));
  }

  Future<void> _run(Future<void> Function() action, String said) async {
    setState(() { _busy = true; _error = ''; });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context).pop(true);
      messenger..removeCurrentSnackBar()..showSnackBar(SnackBar(content: Text(said)));
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('loadError'); });
    }
  }

  Future<void> _paid() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(s.t('feeIPaidAsk').replaceFirst('{fee}', f.amount).replaceFirst('{course}', f.title)),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('seNotYet'))),
          FilledButton(key: const Key('fee-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(s.t('seYesPaid'))),
        ],
      ),
    );
    if (sure == true && mounted) await _run(() => widget.source.paidTutor(f), s.t('sePayTold'));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final waiting = f.manualWaiting && f.claimed, ways = _ways ?? const <PayWay>[], asked = _ways != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.account_balance_wallet_outlined, title: f.title, subtitle: f.mine ? '' : f.student),
        const SizedBox(height: 12),
        Text(f.amount, style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (waiting) SmallChip(s.t('sePayWaiting'), color: const Color(0xFFB7791F), icon: Icons.hourglass_bottom),
        if (f.payStatus == 'failed') Text(s.t('sePayMissing'), style: tt.bodyMedium?.copyWith(color: cs.error)),
        if (f.payStatus == 'pending' && f.payProvider != 'manual') Text(s.t('sePayUnfinished'), style: tt.bodyMedium),
        const SizedBox(height: 8),
        if (!asked)
          const Loading(rows: 2)
        else if (ways.isNotEmpty)
          PayForm(state: s, ways: ways, how: f.howToPay, send: _say)
        else if (f.howToPay.isNotEmpty)
          InfoBox(title: s.t('feeHowTo'), icon: Icons.payments_outlined, child: SelectableText(f.howToPay))
        else
          Text(s.t('feeNoHow'), style: tt.bodyMedium),
        const SizedBox(height: 8),
        if (ways.isEmpty) Text(s.t('sePayNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error, style: tt.bodyMedium?.copyWith(color: cs.error))),
        const SizedBox(height: 14),
        if (!waiting && asked && ways.isEmpty && f.howToPay.isNotEmpty)
          FilledButton(key: const Key('fee-paid'), onPressed: _busy ? null : _paid, child: Text(s.t('seIPaid'))),
        if (!waiting && f.online && widget.openSite != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              key: const Key('fee-online'),
              onPressed: _busy ? null : () {
                Navigator.of(context).pop(false);
                widget.openSite!('#tutor-course/${f.courseId}', f.title);
              },
              child: Text(s.t('sePayOnline')),
            ),
          ),
        if (f.payStatus == 'pending')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(key: const Key('fee-cancel'), onPressed: _busy ? null : () => _run(() => widget.source.cancel(f), s.t('feeCancelled')), child: Text(s.t('feeCancel'))),
          ),
      ]),
    );
  }
}
