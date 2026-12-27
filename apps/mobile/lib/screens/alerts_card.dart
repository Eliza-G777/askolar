import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../page_tools.dart';
import '../push.dart';
import '../state.dart';

/// "Alerts on this phone": off with a button, on with a way back, or blocked with a way to the phone's settings.
/// It shows nothing while alerts cannot work here. With [hint] (the notifications page) it is only an offer: gone once answered.
class AlertsCard extends StatefulWidget {
  const AlertsCard({super.key, required this.state, this.hint = false});
  final AppState state;
  final bool hint;
  @override
  State<AlertsCard> createState() => _AlertsCardState();
}

class _AlertsCardState extends State<AlertsCard> with WidgetsBindingObserver {
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings: the answer there may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState phase) {
    if (phase == AppLifecycleState.resumed && !_busy) s.alerts?.refresh();
  }

  Future<void> _do(Future<bool> Function() work) async {
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    final ok = await work();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('alFailed'))));
  }

  @override
  Widget build(BuildContext context) {
    final a = s.alerts;
    if (a == null || s.user == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) {
        final st = a.state;
        if (st == AlertState.unavailable || (widget.hint && (st != AlertState.off || a.later))) return const SizedBox.shrink();
        final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
        return Card(
          key: const Key('alerts-card'),
          margin: const EdgeInsets.only(bottom: 10),
          color: st == AlertState.off ? cs.primaryContainer : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(switch (st) { AlertState.on => Icons.notifications_active, AlertState.blocked => Icons.notifications_off_outlined, _ => Icons.notifications_none }, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(s.t('alTitle'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 6),
              Text(s.t(switch (st) { AlertState.on => 'alOn', AlertState.blocked => 'alBlocked', _ => 'alOff' }), style: tt.bodyMedium),
              const SizedBox(height: 4),
              OverflowBar(spacing: 8, overflowAlignment: OverflowBarAlignment.start, children: [
                if (st == AlertState.off) FilledButton(key: const Key('alerts-on'), onPressed: _busy ? null : () => _do(a.turnOn), child: Text(s.t('alTurnOn'))),
                if (st == AlertState.off && widget.hint) TextButton(key: const Key('alerts-later'), onPressed: _busy ? null : a.notNow, child: Text(s.t('alLater'))),
                if (st == AlertState.on) OutlinedButton(key: const Key('alerts-off'), onPressed: _busy ? null : () => _do(() async { await a.turnOff(); return true; }), child: Text(s.t('alTurnOff'))),
                if (st == AlertState.blocked) FilledButton.tonal(key: const Key('alerts-settings'), onPressed: Phone.openSettings, child: Text(s.t('alSettings'))),
              ]),
              const SizedBox(height: 4),
            ]),
          ),
        );
      },
    );
  }
}
