import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../push.dart' show AlertState;
import '../state.dart';
import 'alerts_card.dart';
import 'notices.dart' show whoFor;

/// Which notifications the person gets: for each kind (school, tutors, competitions, family) one switch for the app and one for the phone.
/// Account, payment and safety messages always arrive, as the website says. Alerts on this phone are turned on or off in the card at the top;
/// where they cannot work yet the choices are saved all the same.
class NotifySettingsPage extends StatefulWidget {
  const NotifySettingsPage({super.key, required this.state});
  final AppState state;
  @override
  State<NotifySettingsPage> createState() => _NotifySettingsPageState();
}

class _NotifySettingsPageState extends State<NotifySettingsPage> {
  late final Future<NotifyPrefs> _load = widget.state.tools.loadPrefs(whoFor(widget.state));
  NotifyPrefs? _cur;
  final _busy = <String>{};

  AppState get s => widget.state;

  Future<void> _set(String group, NotifyPref next) async {
    final cur = _cur;
    if (cur == null) return;
    final before = cur.groups[group]!;
    HapticFeedback.selectionClick();
    setState(() { cur.groups[group] = next; _busy.add(group); });
    try {
      await s.tools.savePref(whoFor(s), group, next);
    } catch (_) {
      if (!mounted) return;
      setState(() => cur.groups[group] = before);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('notifSaveFailed'))));
    }
    if (mounted) setState(() => _busy.remove(group));
  }

  static const _names = {'school': ('ngSchool', 'ngSchoolD', Icons.school_outlined), 'tutors': ('ngTutors', 'ngTutorsD', Icons.record_voice_over_outlined),
    'compete': ('ngCompete', 'ngCompeteD', Icons.emoji_events_outlined), 'family': ('ngFamily', 'ngFamilyD', Icons.family_restroom_outlined)};

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('notifSettings'))),
      body: SafeArea(
        child: s.user == null && !s.tools.isDemo
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.t('notifSignIn'), textAlign: TextAlign.center, style: tt.bodyLarge)))
            : FutureBuilder<NotifyPrefs>(
                future: _load,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Loading();
                  if (snap.hasError) return Center(child: Text(s.t('loadError')));
                  final prefs = _cur ??= snap.data!;
                  return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                    AlertsCard(state: s),
                    if (prefs.missing) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t('notifMissing'), style: tt.bodyMedium?.copyWith(color: cs.error))),
                    for (final g in notifyGroups)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Icon(_names[g]!.$3, color: cs.primary),
                              const SizedBox(width: 10),
                              Expanded(child: Text(s.t(_names[g]!.$1), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                            ]),
                            const SizedBox(height: 2),
                            Padding(padding: const EdgeInsets.only(left: 34), child: Text(s.t(_names[g]!.$2), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                            SwitchListTile(
                              key: Key('sw-$g-inApp'), contentPadding: EdgeInsets.zero, dense: true,
                              title: Text(s.t('inApp')), value: prefs.groups[g]!.inApp,
                              onChanged: prefs.missing || _busy.contains(g) ? null : (v) => _set(g, prefs.groups[g]!.copyWith(inApp: v)),
                            ),
                            SwitchListTile(
                              key: Key('sw-$g-push'), contentPadding: EdgeInsets.zero, dense: true,
                              title: Text(s.t('onPhone')), value: prefs.groups[g]!.push,
                              onChanged: prefs.missing || _busy.contains(g) ? null : (v) => _set(g, prefs.groups[g]!.copyWith(push: v)),
                            ),
                          ]),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(s.t('notifSystemNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    if ((s.alerts?.state ?? AlertState.unavailable) == AlertState.unavailable) ...[
                      const SizedBox(height: 6),
                      Text(s.t('notifPhoneNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ]);
                },
              ),
      ),
    );
  }
}
