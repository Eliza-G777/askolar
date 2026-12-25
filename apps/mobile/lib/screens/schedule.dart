import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;

/// A tutor's Schedule place: the lectures they are due to give, soonest first. Planning and editing them is on the website.
class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key, required this.state, required this.live, required this.demo, required this.openSite});
  final AppState state;
  final Diary live;
  final Diary demo;
  final void Function(String route, String title) openSite;
  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late Future<List<Lecture>> _data;
  String? _for;
  AppState get s => widget.state;
  Diary get _src => AppConfig.live ? widget.live : widget.demo;
  Profile get _me => s.user ?? const Profile(id: '', username: '', fullName: '', role: 'tutor');

  void _plan() {
    final key = _me.id;
    if (key == _for) return;
    _for = key;
    _data = _src.mine(_me);
  }

  void _reload() => setState(() {
        _data = _src.mine(_me);
      });

  String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    _plan();
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(s.t('barSchedule'), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(s.t('scheduleHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 12),
        FutureBuilder<List<Lecture>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            if (snap.hasError) return Column(children: [EmptyNote(s.t('scheduleLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
            final list = snap.data!;
            if (list.isEmpty) return EmptyNote(s.t('scheduleNone'));
            return Column(children: [
              for (final l in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => widget.openSite(_src.isDemo ? '#lectures' : '#tutor-course/${l.courseId}', l.course),
                    leading: Container(
                      width: 48,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(color: cs.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${l.at?.day ?? ''}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
                        Text(l.at == null ? '' : '/${l.at!.month}', style: tt.labelSmall?.copyWith(color: cs.primary)),
                      ]),
                    ),
                    title: Text(l.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      if (l.at != null) '${_two(l.at!.hour)}:${_two(l.at!.minute)}',
                      if (l.minutes > 0) s.t('compMinutes').replaceFirst('{n}', '${l.minutes}'),
                      if (l.room.isNotEmpty) l.room,
                      l.course,
                    ].where((x) => x.isNotEmpty).join(' · ')),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(key: const Key('schedule-web'), onPressed: () => widget.openSite('#lectures', s.t('barSchedule')), icon: const Icon(Icons.open_in_browser), label: Text(s.t('scheduleOnWeb'))),
      ]),
    );
  }
}
