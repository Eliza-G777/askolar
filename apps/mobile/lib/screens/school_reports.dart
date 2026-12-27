import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;
import 'roll.dart';

/// A school admin's Reports place: today's register, section by section, at a glance. Tapping a section opens it to take or
/// change the register. The report cards, sections and terms are one tap away.
class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key, required this.state, required this.live, required this.demo, required this.openLink, this.now});
  final AppState state;
  final TeacherSource live;
  final TeacherSource demo;
  final void Function(String link) openLink;

  /// The clock, for tests.
  final DateTime? now;
  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  late Future<(List<RollSection>, Map<String, Map<String, int>>)> _data;
  String? _for;
  AppState get s => widget.state;
  TeacherSource get _src => AppConfig.live ? widget.live : widget.demo;
  String get _today => dayKey((widget.now ?? DateTime.now()).toUtc());

  Future<(List<RollSection>, Map<String, Map<String, int>>)> _load() async {
    final me = s.user ?? const Profile(id: '', username: '', fullName: '', role: 'teacher');
    final sections = await _src.sections(me);
    final counts = sections.isEmpty ? <String, Map<String, int>>{} : await _src.dayCounts([for (final x in sections) x.id], _today);
    return (sections, counts);
  }

  void _plan() {
    final key = '${s.user?.id}|$_today';
    if (key == _for) return;
    _for = key;
    _data = _load();
  }

  void _reload() => setState(() {
        _data = _load();
      });

  Future<void> _openRoll(RollSection sec) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RollPage(state: s, source: _src, initialSection: sec.id, now: widget.now)));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final noSchool = !_src.isDemo && (s.user?.schoolId.isEmpty ?? true);
    if (!noSchool) _plan();
    return RefreshIndicator(
      onRefresh: () async {
        if (!noSchool) _reload();
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(s.t('reportsToday'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 12),
        if (noSchool)
          EmptyNote(s.t('noticeNoSchool'))
        else
          FutureBuilder<(List<RollSection>, Map<String, Map<String, int>>)>(
            future: _data,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Loading();
              if (snap.hasError) return Column(children: [EmptyNote(s.t('rollLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
              final (sections, counts) = snap.data!;
              if (sections.isEmpty) return EmptyNote(s.t('rollNoSections'));
              var here = 0, marked = 0, taken = 0;
              for (final sec in sections) {
                final c = counts[sec.id];
                if (c == null || c.isEmpty) continue;
                taken++;
                here += (c['present'] ?? 0) + (c['late'] ?? 0);
                marked += c.values.fold(0, (a, b) => a + b);
              }
              final rate = marked == 0 ? null : (100 * here / marked).round();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  key: const Key('reports-rate'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: cs.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(rate == null ? '—' : '$rate%', style: tt.headlineMedium?.copyWith(color: cs.primary)),
                    Text(s.t('reportsTaken').replaceFirst('{n}', '$taken').replaceFirst('{m}', '${sections.length}'), style: tt.bodySmall),
                  ]),
                ),
                const SizedBox(height: 10),
                for (final sec in sections)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      key: Key('report-section-${sec.id}'),
                      onTap: () => _openRoll(sec),
                      leading: Icon((counts[sec.id]?.isNotEmpty ?? false) ? Icons.check_circle : Icons.radio_button_unchecked, color: (counts[sec.id]?.isNotEmpty ?? false) ? cs.primary : cs.onSurfaceVariant),
                      title: Text(sec.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text((counts[sec.id]?.isNotEmpty ?? false)
                          ? [for (final st in rollStatuses) if ((counts[sec.id]![st] ?? 0) > 0) '${s.t(st)} ${counts[sec.id]![st]}'].join(' · ')
                          : s.t('rollNotTaken')),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
              ]);
            },
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('reports-cards'),
          onPressed: () => widget.openLink('#my/school/reportcards'),
          icon: const Icon(Icons.description_outlined),
          label: Text(s.t('reportCards')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('reports-sections'),
          onPressed: () => widget.openLink('#my/school/sections'),
          icon: const Icon(Icons.groups_outlined),
          label: Text(s.t('soSections')),
        ),
      ]),
    );
  }
}
