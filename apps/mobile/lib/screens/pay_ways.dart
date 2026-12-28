import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../pay_ways.dart';
import '../state.dart';
import 'parts.dart';

String payWayName(AppState s, String way, [String bank = '']) => way == 'cash' ? s.t('pwCash') : way == 'bank' ? (bank.isEmpty ? s.t('pwOtherBank') : bank) : payWayNames[way] ?? way;

/// A family pays: where to send it, then "I have paid" with the payment number.
class PayForm extends StatefulWidget {
  const PayForm({super.key, required this.state, required this.ways, required this.send, this.how = ''});
  final AppState state;
  final List<PayWay> ways;
  /// The tutor's own extra words.
  final String how;
  final Future<void> Function(String way, String ref) send;
  @override
  State<PayForm> createState() => _PayFormState();
}

class _PayFormState extends State<PayForm> {
  late PayWay _way = widget.ways.first;
  final _ref = TextEditingController();
  bool _busy = false;
  String _error = '';
  AppState get s => widget.state;

  @override
  void dispose() { _ref.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.send(_way.id, _way.isCash ? '' : _ref.text.trim());
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, bold = tt.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('pwSend'), style: bold),
      for (final w in widget.ways)
        Semantics(
          inMutuallyExclusiveGroup: true,
          checked: w.id == _way.id,
          child: ListTile(
            key: Key('pw-${w.way}'),
            contentPadding: EdgeInsets.zero,
            onTap: () => setState(() => _way = w),
            leading: Icon(w.id == _way.id ? Icons.radio_button_checked : Icons.radio_button_off, color: w.id == _way.id ? cs.primary : cs.onSurfaceVariant),
            title: Text(payWayName(s, w.way, w.bank), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: w.isCash ? null : Text('${w.accountName}\n${w.accountNo}'),
            isThreeLine: !w.isCash,
            trailing: w.accountNo.isEmpty
                ? null
                : IconButton(key: Key('pw-copy-${w.way}'), tooltip: s.t('pwCopy'), icon: const Icon(Icons.copy), onPressed: () {
                    Clipboard.setData(ClipboardData(text: w.accountNo));
                    setState(() => _way = w);
                    toast(context, s.t('pwCopied'));
                  }),
          ),
        ),
      if (widget.how.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: SelectableText(widget.how)),
      Text(s.t('pwSafe'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 14),
      Text(s.t('pwTell'), style: bold),
      if (!_way.isCash)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextField(key: const Key('pw-ref'), controller: _ref, maxLength: 40, autocorrect: false, textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: s.t('pwRef'), helperText: s.t('pwRefHelp'), helperMaxLines: 2, counterText: '')),
        ),
      if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('pw-error'), style: TextStyle(color: cs.error)))),
      const SizedBox(height: 14),
      FilledButton(key: const Key('pw-paid'), onPressed: _busy ? null : _send, child: Text(s.t('pwPaid'))),
    ]);
  }
}

/// The same on a sheet, for a session's fee. True when the tutor was told.
Future<bool> showPaySheet(BuildContext context, AppState s, {required String amount, required String to, required List<PayWay> ways, required Future<void> Function(String way, String ref) send}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(icon: Icons.account_balance_wallet_outlined, title: amount, subtitle: to),
          const SizedBox(height: 14),
          PayForm(state: s, ways: ways, send: (way, ref) async {
            await send(way, ref);
            if (c.mounted) Navigator.of(c).pop(true);
          }),
        ]),
      ),
    ) ??
    false;

/// A tutor: how families pay me. Nothing is shown while the database does not have it.
class PayWaysCard extends StatelessWidget {
  const PayWaysCard({super.key, required this.state, required this.desk, required this.ways, required this.changed});
  final AppState state;
  final PayDesk desk;
  final List<PayWay> ways;
  final VoidCallback changed;

  Future<void> _edit(BuildContext context, [PayWay? w]) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true,
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9), builder: (_) => _WayForm(state: state, desk: desk, way: w));
    if (saved == true) changed();
  }

  Future<void> _remove(BuildContext context, PayWay w) async {
    final sure = await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(state.t('pwRemoveAsk')), actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(state.t('tuNotYet'))),
          FilledButton(key: const Key('pw-remove-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(state.t('pwRemove'))),
        ]));
    if (sure != true) return;
    try { await desk.remove(w.id); changed(); } catch (e) { if (context.mounted) toast(context, failText(state, e)); }
  }

  @override
  Widget build(BuildContext context) {
    final s = state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Card(
      key: const Key('pay-ways'),
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('caHow'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          for (final w in ways)
            ListTile(
              key: Key('my-${w.way}'),
              contentPadding: EdgeInsets.zero,
              title: Text(payWayName(s, w.way, w.bank)),
              subtitle: w.isCash ? null : Text('${w.accountName}\n${w.accountNo}'),
              isThreeLine: !w.isCash,
              onTap: w.isCash ? null : () => _edit(context, w),
              trailing: IconButton(key: Key('drop-${w.way}'), tooltip: s.t('pwRemove'), icon: const Icon(Icons.close), onPressed: () => _remove(context, w)),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(0, 4, 8, 8), child: Text(s.t(ways.isEmpty ? 'pwAddOnce' : 'pwWhoSees'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
          if (ways.isEmpty)
            FilledButton.icon(key: const Key('pw-add'), onPressed: () => _edit(context), icon: const Icon(Icons.add), label: Text(s.t('pwAdd')))
          else
            OutlinedButton.icon(key: const Key('pw-add'), onPressed: () => _edit(context), icon: const Icon(Icons.add), label: Text(s.t('pwAdd'))),
        ]),
      ),
    );
  }
}

class _WayForm extends StatefulWidget {
  const _WayForm({required this.state, required this.desk, this.way});
  final AppState state;
  final PayDesk desk;
  final PayWay? way;
  @override
  State<_WayForm> createState() => _WayFormState();
}

class _WayFormState extends State<_WayForm> {
  late String _way = widget.way?.way ?? 'telebirr';
  late final _bank = TextEditingController(text: widget.way?.bank ?? ''), _name = TextEditingController(text: widget.way?.accountName ?? widget.state.user?.fullName ?? ''), _no = TextEditingController(text: widget.way?.accountNo ?? '');
  bool _busy = false;
  String _error = '';
  AppState get s => widget.state;

  @override
  void dispose() { for (final c in [_bank, _name, _no]) { c.dispose(); } super.dispose(); }

  Future<void> _save() async {
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.desk.save(PayWay(id: widget.way?.id ?? '', way: _way, bank: _bank.text, accountName: _name.text, accountNo: _no.text));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, phone = payByPhone.contains(_way);
    const gap = SizedBox(height: 12);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.payments_outlined, title: s.t('caHow')),
        gap,
        DropdownButtonFormField<String>(
          key: const Key('pw-way'), initialValue: _way, isExpanded: true, decoration: InputDecoration(labelText: s.t('pwWith')),
          items: [for (final k in payWayNames.keys) DropdownMenuItem(value: k, child: Text(payWayName(s, k)))],
          onChanged: (v) => setState(() => _way = v ?? _way),
        ),
        if (_way == 'bank') ...[gap, TextField(key: const Key('pw-bank'), controller: _bank, maxLength: 60, decoration: InputDecoration(labelText: s.t('pwBank'), counterText: ''))],
        if (_way != 'cash') ...[
          gap,
          TextField(key: const Key('pw-name'), controller: _name, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: s.t('pwName'), counterText: '')),
          gap,
          TextField(key: const Key('pw-no'), controller: _no, maxLength: 30, keyboardType: phone ? TextInputType.phone : TextInputType.number, decoration: InputDecoration(labelText: s.t(phone ? 'pwPhone' : 'pwAccount'), hintText: phone ? '09…' : null, counterText: '')),
        ],
        gap,
        Text(s.t('pwNoPin'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('pw-error'), style: TextStyle(color: cs.error)))),
        gap,
        FilledButton(key: const Key('pw-save'), onPressed: _busy ? null : _save, child: Text(s.t('pwSave'))),
      ]),
    );
  }
}
