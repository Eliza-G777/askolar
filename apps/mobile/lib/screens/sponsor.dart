import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../fund.dart';
import '../pay_ways.dart' show payWayNames;
import '../state.dart';
import '../theme.dart';
import 'learn.dart' show EmptyNote;
import 'parts.dart';
import 'pay_ways.dart' show payWayName;

String _birr(AppState s, double n) {
  final whole = n == n.roundToDouble(), t = n.toStringAsFixed(whole ? 0 : 2), parts = t.split('.');
  final grouped = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  return '${[grouped, ...parts.skip(1)].join('.')} ${s.t('spBirr')}';
}

/// How much arrived, how much is promised and how much is needed: a bar, and the same in words.
class FundBar extends StatelessWidget {
  const FundBar({super.key, required this.state, required this.totals});
  final AppState state;
  final FundTotals totals;
  @override
  Widget build(BuildContext context) {
    final s = state, t = totals, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final goal = t.goal <= 0 ? 1.0 : t.goal, got = (t.received / goal).clamp(0, 1).toDouble(), said = ((t.received + t.promised) / goal).clamp(0, 1).toDouble();
    final words = [
      '${_birr(s, t.received)} ${s.t('spArrived')}',
      if (t.promised > 0) '${_birr(s, t.promised)} ${s.t('spPromised')}',
      '${_birr(s, t.goal)} ${s.t('spNeeded')}',
    ];
    return MergeSemantics(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              height: 12,
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: cs.outlineVariant),
                FractionallySizedBox(alignment: AlignmentDirectional.centerStart, widthFactor: said, child: ColoredBox(color: Color.lerp(cs.outlineVariant, cs.primary, .4)!)),
                FractionallySizedBox(alignment: AlignmentDirectional.centerStart, widthFactor: got, child: ColoredBox(color: cs.primary)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(words.first, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        Text(words.skip(1).join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

/// The box on a competition's page. Nothing shows when it asks for no money, or while the database does not have this part.
class FundBox extends StatefulWidget {
  const FundBox({super.key, required this.state, required this.desk, required this.competition, required this.title, required this.organizer, this.onSponsor});
  final AppState state;
  final FundDesk desk;
  final String competition, title;
  final bool organizer;
  /// Opens the sponsor's page once an offer was sent.
  final VoidCallback? onSponsor;
  @override
  State<FundBox> createState() => _FundBoxState();
}

class _FundBoxState extends State<FundBox> {
  late final Future<FundTotals?> _data = widget.desk.totals(widget.competition).catchError((_) => null);
  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme;
    return FutureBuilder<FundTotals?>(
      future: _data,
      builder: (context, snap) {
        final t = snap.data;
        if (t == null || (!t.open && t.received <= 0)) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: InfoBox(
            title: s.t(t.open ? 'spHelp' : 'spPaid'),
            icon: Icons.volunteer_activism_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FundBar(state: s, totals: t),
              if (t.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.note)),
              for (final k in const ['prize', 'cost', 'organizer']) if (t.used[k] != null) Text('${_used(s, k)}: ${_birr(s, t.used[k]!)}', style: tt.bodyMedium),
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.share > 0 ? '${s.t('spKeep')} ${t.share}% ${s.t('spKeep2')}' : s.t('spKeepNone'), style: tt.bodySmall)),
              if (t.open && !widget.organizer) Padding(padding: const EdgeInsets.only(top: 10), child: _Give(state: s, desk: widget.desk, id: t.id, title: widget.title, onSent: widget.onSponsor ?? () {})),
            ]),
          ),
        );
      },
    );
  }
}

String _used(AppState s, String kind) => s.t(switch (kind) { 'prize' => 'spForPrizes', 'cost' => 'spForCosts', _ => 'spOrg' });

/// "Support this competition", or who can.
class _Give extends StatelessWidget {
  const _Give({required this.state, required this.desk, required this.id, required this.title, required this.onSent});
  final AppState state;
  final FundDesk desk;
  final String id, title;
  final VoidCallback onSent;
  @override
  Widget build(BuildContext context) {
    final u = state.user, may = canSponsor(u) || (u == null && desk.isDemo);
    if (!may) return Text(state.t(u == null ? 'spLogin' : 'spAdult'), style: Theme.of(context).textTheme.bodySmall);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: Key('sp-give-$id'),
        icon: const Icon(Icons.volunteer_activism_outlined, size: 20),
        label: Text(state.t('spGive')),
        onPressed: () async {
          final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
              builder: (_) => _OfferForm(state: state, desk: desk, id: id, title: title));
          if (sent != true) return;
          if (context.mounted) toast(context, state.t('spTold'));
          onSent();
        },
      ),
    );
  }
}

class _OfferForm extends StatefulWidget {
  const _OfferForm({required this.state, required this.desk, required this.id, required this.title});
  final AppState state;
  final FundDesk desk;
  final String id, title;
  @override
  State<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<_OfferForm> {
  late final _name = TextEditingController(text: widget.state.user?.fullName ?? ''), _amount = TextEditingController(text: '1000'), _message = TextEditingController();
  String _what = 'any', _error = '';
  bool _named = true, _busy = false;
  AppState get s => widget.state;

  @override
  void dispose() { _name.dispose(); _amount.dispose(); _message.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.desk.offer(widget.id, name: _name.text.trim(), amount: double.tryParse(_amount.text.replaceAll(RegExp(r'[,\s]'), '')) ?? 0, what: _what, message: _message.text.trim(), named: _named);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.volunteer_activism_outlined, title: s.t('spGive'), subtitle: widget.title),
        const SizedBox(height: 16),
        TextField(key: const Key('sp-name'), controller: _name, maxLength: 80, decoration: InputDecoration(labelText: s.t('spName'), helperText: s.t('spNameHelp').replaceAll(RegExp(r'[()]'), ''), helperMaxLines: 2, counterText: '')),
        const SizedBox(height: 12),
        TextField(key: const Key('sp-amount'), controller: _amount, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s.t('spAmount'))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final n in const ['500', '1000', '5000', '20000']) ChoiceChip(label: Text(n.replaceFirst(RegExp(r'(?=000$)'), ',')), selected: _amount.text == n, onSelected: (_) => setState(() => _amount.text = n))]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('sp-for'), initialValue: _what, isExpanded: true, decoration: InputDecoration(labelText: s.t('spFor')),
          items: [for (final (k, w) in const [('any', 'spForAny'), ('prizes', 'spForPrizes'), ('costs', 'spForCosts')]) DropdownMenuItem(value: k, child: Text(s.t(w)))],
          onChanged: (v) => setState(() => _what = v ?? 'any'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _message, maxLength: 500, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: s.t('spMessage'), counterText: '')),
        SwitchListTile(key: const Key('sp-named'), contentPadding: EdgeInsets.zero, value: _named, onChanged: (v) => setState(() => _named = v), title: Text(s.t('spNamed'))),
        Text(s.t('spSafe'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('sp-error'), style: TextStyle(color: cs.error)))),
        const SizedBox(height: 14),
        FilledButton(key: const Key('sp-send'), onPressed: _busy ? null : _send, child: Text(s.t('spSend'))),
      ]),
    );
  }
}

/// The sponsor's page: my offers, and the competitions that look for sponsors.
class SponsorPage extends StatelessWidget {
  const SponsorPage({super.key, required this.state, required this.desk, required this.openCompetition});
  final AppState state;
  final FundDesk desk;
  final void Function(String id) openCompetition;

  Future<(List<FundOffer>, List<FundCall>)> _load() async {
    final mine = canSponsor(state.user) || (state.user == null && desk.isDemo) ? desk.mine() : Future.value(const <FundOffer>[]), calls = desk.calls();
    return (await mine, await calls);
  }

  @override
  Widget build(BuildContext context) {
    final s = state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    Widget head(String k) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Semantics(header: true, child: Text(s.t(k), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))));
    return Scaffold(
      appBar: AppBar(title: Text(s.t('spTitle'))),
      body: Loaded<(List<FundOffer>, List<FundCall>)>(
        state: s,
        load: _load,
        builder: (context, data, again) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
          PageHero(icon: Icons.volunteer_activism_outlined, name: desk.isDemo ? '${s.t('compete')} · ${s.t('sample')}' : s.t('compete'), title: s.t('spTitle'), text: s.t('spLead'), small: data.$1.isNotEmpty),
          if (data.$1.isNotEmpty) ...[head('spMine'), for (final f in data.$1) _OfferCard(key: ValueKey('${f.id}-${f.status}'), state: s, desk: desk, offer: f, again: again, open: () => openCompetition(f.competition))],
          if (data.$1.isEmpty) ...[
            const SizedBox(height: 14),
            for (var i = 1; i <= 3; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(kRoundSmall)), child: Text('$i', style: tt.titleMedium?.copyWith(color: cs.onPrimaryContainer))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.t('spHow$i'), style: tt.titleMedium), Text(s.t('spHow${i}t'), style: tt.bodyMedium)])),
            ])),
          ],
          head('spList'),
          if (data.$2.isEmpty) EmptyNote(s.t('spNone')),
          for (final c in data.$2)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  InkWell(onTap: () => openCompetition(c.totals.id), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(c.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)))),
                  Text('${s.t('spHosted')} ${c.host} · ${s.t('compEntrants').replaceFirst('{n}', '${c.entrants}')}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  FundBar(state: s, totals: c.totals),
                  if (c.totals.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.totals.note)),
                  const SizedBox(height: 12),
                  _Give(state: s, desk: desk, id: c.totals.id, title: c.title, onSent: again),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Text(s.t('spHolds'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class _OfferCard extends StatefulWidget {
  const _OfferCard({super.key, required this.state, required this.desk, required this.offer, required this.again, required this.open});
  final AppState state;
  final FundDesk desk;
  final FundOffer offer;
  final Future<void> Function() again;
  final VoidCallback open;
  @override
  State<_OfferCard> createState() => _OfferCardState();
}

class _OfferCardState extends State<_OfferCard> {
  final _ref = TextEditingController();
  String _way = 'telebirr', _error = '';
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void dispose() { _ref.dispose(); super.dispose(); }

  Future<void> _run(Future<void> Function() go, String done) async {
    setState(() { _busy = true; _error = ''; });
    try {
      await go();
      if (!mounted) return;
      if (done.isNotEmpty) toast(context, s.t(done));
      await widget.again();
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.offer, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final status = s.t(switch (f.status) { 'accepted' => 'spAccepted', 'sent' => 'spSent', 'received' => 'spReceived', 'declined' => 'spDeclined', 'withdrawn' => 'spWithdrawn', _ => 'spOffered' });
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: widget.open, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(f.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)))),
          Text(_birr(s, f.amount), style: tt.titleLarge),
          Text(status, key: Key('sp-status-${f.id}'), style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (f.answer.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(f.answer)),
          if (f.status == 'accepted') ...[
            const SizedBox(height: 12),
            Text(s.t('spWhere'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Container(width: double.infinity, margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(kRoundSmall)), child: SelectableText(f.payTo)),
            DropdownButtonFormField<String>(
              key: const Key('sp-way'), initialValue: _way, isExpanded: true, decoration: InputDecoration(labelText: s.t('spWay')),
              items: [for (final k in payWayNames.keys) DropdownMenuItem(value: k, child: Text(payWayName(s, k), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _way = v ?? 'telebirr'),
            ),
            if (_way != 'cash') Padding(padding: const EdgeInsets.only(top: 10), child: TextField(key: const Key('sp-ref'), controller: _ref, maxLength: 40, autocorrect: false, textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: s.t('pwRef'), helperText: s.t('pwRefHelp'), helperMaxLines: 2, counterText: ''))),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton(key: const Key('sp-sent'), onPressed: _busy ? null : () => _run(() => widget.desk.sent(f.id, _way, _way == 'cash' ? '' : _ref.text.trim()), 'spDone2'), child: Text(s.t('spDone')))),
          ],
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: cs.error)))),
          if (f.status == 'offered' || f.status == 'accepted') TextButton(
            key: Key('sp-back-${f.id}'),
            onPressed: _busy ? null : () async { if (await askFirst(context, s, title: s.t('spTake'), text: s.t('spTakeAsk'), yes: s.t('spTakeYes'))) await _run(() => widget.desk.takeBack(f.id), ''); },
            child: Text(s.t('spTake')),
          ),
          if (f.status == 'received') ...[
            const SizedBox(height: 10),
            Text(s.t('spDid'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text('${f.entrants} ${s.t('spPeople')}'),
            if (f.spends.isEmpty) Text(s.t('spNotYet'), style: tt.bodySmall),
            for (final x in f.spends) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${_used(s, x.kind)}: ${x.what} · ${_birr(s, x.amount)}')),
          ],
        ]),
      ),
    );
  }
}
