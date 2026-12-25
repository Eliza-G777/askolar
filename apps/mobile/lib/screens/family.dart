import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show AttendanceRow, AttendanceSummaryCard, EmptyNote, ReportSheet, ReportTile, percentColor;

String _short(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// The parent's dashboard: the children, and for each child attendance, report cards, classes and exams.
class FamilyTab extends StatefulWidget {
  const FamilyTab({super.key, required this.state, required this.live, required this.demo});
  final AppState state;
  final FamilySource live;
  final FamilySource demo;
  @override
  State<FamilyTab> createState() => _FamilyTabState();
}

class _FamilyTabState extends State<FamilyTab> {
  late Future<List<Child>> _kids;
  String? _for;
  /// The children last shown, handed to the child page so it can switch between them.
  List<Child> _known = const [];

  AppState get s => widget.state;
  FamilySource get _src => AppConfig.live ? widget.live : widget.demo;

  void _plan() {
    final key = s.user?.id ?? 'demo';
    if (key == _for) return;
    _for = key;
    _kids = _src.children();
  }

  void _reload() => setState(() {
        _kids = _src.children();
      });

  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    _code.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('linkChild')),
        content: TextField(controller: _code, autofocus: true, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(labelText: s.t('familyCode'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('linkNow'))),
        ],
      ),
    );
    final text = _code.text;
    if (ok != true || text.trim().isEmpty || !mounted) return;
    try {
      final name = await _src.link(text);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('linkedOk').replaceAll('{n}', name))));
      _reload();
    } on ActionFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    _plan();
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(s.t('myFamily'), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(s.t('familyHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        if (_src.isDemo) ...[const SizedBox(height: 10), InfoBox(title: s.t('sample'), icon: Icons.info_outline, child: Text(s.t('familySample')))],
        const SizedBox(height: 14),
        FutureBuilder<List<Child>>(
          future: _kids,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            if (snap.hasError) {
              return Column(children: [EmptyNote(s.t('familyLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
            }
            final kids = snap.data ?? const [];
            _known = kids;
            if (kids.isEmpty) return EmptyNote(s.t('noChildren'));
            return Column(children: [for (final k in kids) _ChildCard(state: s, child: k, onTap: () => _open(k))]);
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _link, icon: const Icon(Icons.person_add_alt_1_outlined), label: Text(s.t('linkChild'))),
        const SizedBox(height: 4),
        TextButton.icon(
          key: const Key('family-payments'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentsPage(state: s, source: _src))),
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(s.t('payments')),
        ),
      ]),
    );
  }

  void _open(Child k) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChildPage(state: s, source: _src, child: k, siblings: _known)));
  }
}

/// What was paid for the children's tutor courses. Paying and telling the tutor stay on the website.
class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key, required this.state, required this.source});
  final AppState state;
  final FamilySource source;
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  late Future<List<Payment>> _list = widget.source.payments();
  AppState get s => widget.state;
  static const _status = {'pending': 'payWaiting', 'paid': 'payPaid', 'failed': 'payFailed', 'cancelled': 'payCancelled', 'refunded': 'payRefunded'};
  static const _way = {'manual': 'payDirect', 'chapa': 'payOnline', 'waived': 'payFree'};

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('payments'))),
      body: FutureBuilder<List<Payment>>(
        future: _list,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('familyLoadError')),
              TextButton(onPressed: () => setState(() { _list = widget.source.payments(); }), child: Text(s.t('retry'))),
            ]));
          }
          final all = snap.data ?? const [];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Text(s.t('paymentsHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            if (all.isEmpty) EmptyNote(s.t('noPayments')),
            for (final p in all)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Text(p.course, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                      const SizedBox(width: 10),
                      Text(p.amount, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 4),
                    Text([p.student, s.t(_way[p.way] ?? 'payDirect'), if (p.at != null) '${p.at!.day}/${p.at!.month}/${p.at!.year}'].where((x) => x.isNotEmpty).join(' · '),
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    Text(s.t(_status[p.status] ?? 'payWaiting'), style: tt.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: p.status == 'paid' ? cs.primary : p.status == 'pending' ? const Color(0xFFB07A10) : cs.error)),
                  ]),
                ),
              ),
            const SizedBox(height: 8),
            Text(s.t('payPrivacy'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ]);
        },
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.state, required this.child, required this.onTap});
  final AppState state;
  final Child child;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 52, height: 52, alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: LinearGradient(colors: [cs.primary, cs.primary.withValues(alpha: .7)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
              child: Text(child.initial, style: tt.titleLarge?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(child.name, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(child.line(state.t('grade')), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
            ])),
            Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// One child: how they are doing at school.
class ChildPage extends StatefulWidget {
  const ChildPage({super.key, required this.state, required this.source, required this.child, this.siblings = const []});
  final AppState state;
  final FamilySource source;
  final Child child;
  /// All the parent's linked children. With two or more, a row of names at the top switches between them without going back.
  final List<Child> siblings;
  @override
  State<ChildPage> createState() => _ChildPageState();
}

class _ChildPageState extends State<ChildPage> {
  late Child _k = widget.child;
  late Future<ChildOverview> _o = widget.source.overview(_k);
  AppState get s => widget.state;

  void _switchTo(Child c) {
    if (c.id == _k.id) return;
    HapticFeedback.selectionClick();
    setState(() {
      _k = c;
      _o = widget.source.overview(c);   // the new child's own page; nothing of the last child stays on screen
    });
  }

  /// Names of the linked children, the one on screen selected. Only with two or more.
  Widget _switcher() {
    if (widget.siblings.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final c in widget.siblings)
          ChoiceChip(
            key: Key('child-switch-${c.id}'),
            avatar: CircleAvatar(child: Text(c.initial, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
            label: Text(c.firstName.isEmpty ? c.name : c.firstName),
            selected: c.id == _k.id,
            showCheckmark: false,
            onSelected: (_) => _switchTo(c),
          ),
      ]),
    );
  }

  void _report(ReportTerm r) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ReportSheet(state: s, term: r, load: () => widget.source.reportCard(_k, r.termId)),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final k = _k;
    return Scaffold(
      appBar: AppBar(title: Text(k.firstName.isEmpty ? s.t('myFamily') : k.firstName)),
      body: FutureBuilder<ChildOverview>(
        future: _o,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('familyLoadError')),
              TextButton(onPressed: () => setState(() {
                _o = widget.source.overview(k);
              }), child: Text(s.t('retry'))),
            ]));
          }
          final o = snap.data!;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            _switcher(),
            SheetHeader(icon: Icons.child_care, title: k.name, subtitle: k.line(s.t('grade'))),
            _title('${s.t('attendance')} · ${s.t('childLast30')}'),
            AttendanceSummaryCard(state: s, summary: o.attendance),
            _title(s.t('childAbsences')),
            if (o.absences.isEmpty) EmptyNote(s.t('childNoAbsences')) else ...[for (final d in o.absences) AttendanceRow(state: s, day: d)],
            _title(s.t('reportCards')),
            if (o.reports.isEmpty) EmptyNote(s.t('noReportsYet')) else ...[for (final r in o.reports) ReportTile(state: s, term: r, onTap: () => _report(r))],
            _title(s.t('classes')),
            if (o.classes.isEmpty) EmptyNote(s.t('childNoClasses')) else ...[for (final c in o.classes) _ClassBar(state: s, c: c)],
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: _Count(icon: Icons.science_outlined, value: o.labs, label: s.t('childLabs'), color: cs.primary)),
              const SizedBox(width: 10),
              Expanded(child: _Count(icon: Icons.workspace_premium_outlined, value: o.certificates, label: s.t('childCerts'), color: const Color(0xFFB07A10))),
            ]),
            _title(s.t('childExams')),
            if (o.exams.isEmpty) EmptyNote(s.t('childNoExams')) else ...[
              for (final e in o.exams)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(e.passed ? Icons.check_circle : Icons.timelapse, color: e.passed ? cs.primary : const Color(0xFFB07A10)),
                    title: Text(e.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text('${e.passed ? s.t('passed') : s.t('notPassed')}${e.at == null ? '' : ' · ${_short(e.at!)}'}'),
                    trailing: e.percent == null ? null : Text('${e.percent}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: percentColor(cs, e.percent!))),
                  ),
                ),
            ],
          ]);
        },
      ),
    );
  }
}

class _ClassBar extends StatelessWidget {
  const _ClassBar({required this.state, required this.c});
  final AppState state;
  final ChildClass c;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final p = c.percent;
    final col = p == null ? cs.outline : percentColor(cs, p);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(c.name, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
          Text(p == null ? state.t('notMarkedYet') : '$p%', style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: col)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (p ?? 0) / 100, minHeight: 8, color: col, backgroundColor: cs.surfaceContainerHighest)),
      ]),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.icon, required this.value, required this.label, required this.color});
  final IconData icon;
  final int value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$value', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: color)),
          Text(label, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ])),
      ]),
    );
  }
}
