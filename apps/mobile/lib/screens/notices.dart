import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'alerts_card.dart';
import 'notify_settings.dart';

/// Which notification source applies: the person's own when connected and signed in, labelled samples when not connected.
NoticeSource? noticeSourceFor(AppState s, NoticeSource live, NoticeSource demo) {
  if (!AppConfig.live) return demo;
  return s.user == null ? null : live;
}

Profile whoFor(AppState s) => s.user ?? const Profile(id: 'demo', username: 'demo', fullName: 'Liya', role: 'student');

String ago(AppState s, DateTime? at, DateTime now) {
  if (at == null) return '';
  final d = now.difference(at);
  if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes}\u00A0min';
  if (d.inHours < 24) return '${d.inHours}\u00A0h';
  return '${d.inDays}\u00A0d';
}

/// The bell on Home, with the number of unread notifications. It reloads each time the notifications page closes.
class NoticeBell extends StatefulWidget {
  const NoticeBell({super.key, required this.state, required this.source, required this.onOpen});
  final AppState state;
  final NoticeSource source;
  final Future<void> Function() onOpen;
  @override
  State<NoticeBell> createState() => _NoticeBellState();
}

class _NoticeBellState extends State<NoticeBell> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
    widget.state.alerts?.latest.addListener(_load);   // an alert came while the app is open: count again
  }

  @override
  void dispose() {
    widget.state.alerts?.latest.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await widget.source.load(whoFor(widget.state));
      if (mounted) setState(() => _unread = items.where((n) => !n.read).length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: widget.state.t('notifications'),
        onPressed: () async { await widget.onOpen(); await _load(); },
        icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications_outlined)),
      );
}

/// All notifications, newest first. Tapping one marks it read and opens its page on the website when it has one.
class NoticesPage extends StatefulWidget {
  const NoticesPage({super.key, required this.state, required this.source, required this.openLink, this.now});
  final AppState state;
  final NoticeSource source;
  final void Function(String route, String title) openLink;
  final DateTime? now;
  @override
  State<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<NoticesPage> {
  late Future<List<AppNotice>> _items = widget.source.load(whoFor(widget.state));

  AppState get s => widget.state;

  void _reload() => setState(() { _items = widget.source.load(whoFor(s)); });

  Future<void> _readAll() async {
    HapticFeedback.selectionClick();
    await widget.source.markRead(whoFor(s));
    _reload();
  }

  Future<void> _tap(AppNotice n) async {
    if (!n.read) { await widget.source.markRead(whoFor(s), [n.id]); _reload(); }
    if (n.hasLink) widget.openLink(n.link, n.title);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, now = widget.now ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('notifications')),
        actions: [
          IconButton(tooltip: s.t('notifSettings'), onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotifySettingsPage(state: s))), icon: const Icon(Icons.tune)),
          IconButton(tooltip: s.t('markAllRead'), onPressed: _readAll, icon: const Icon(Icons.done_all)),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<AppNotice>>(
          future: _items,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Loading();
            if (snap.hasError) return Center(child: Text(s.t('loadError')));
            final list = snap.data ?? const [];
            final offer = AlertsCard(state: s, hint: true);
            if (list.isEmpty) {
              return Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: offer),
                Expanded(child: Center(child: Text(s.t('noNotifications'), style: tt.bodyLarge))),
              ]);
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: list.length + 1,
              separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 0 : 8),
              itemBuilder: (_, i) {
                if (i == 0) return offer;
                final n = list[i - 1];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    onTap: () => _tap(n),
                    minVerticalPadding: 12,
                    leading: Icon(n.read ? Icons.notifications_none : Icons.notifications_active, color: n.read ? cs.onSurfaceVariant : cs.secondary),
                    title: Text(n.title, style: tt.titleSmall?.copyWith(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
                    subtitle: n.body.isEmpty ? null : Text(n.body),
                    trailing: Text(ago(s, n.at, now), style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
