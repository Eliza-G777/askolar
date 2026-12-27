import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../rules.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote, SchoolEventCard;
import 'school_office.dart' show PortalGrid, portalTile;
import 'sessions.dart' show shortDate;

String _short(DateTime d) => shortDate(d);

/// A parent's School place: the notices and coming events of the linked children's schools.
class SchoolTab extends StatefulWidget {
  const SchoolTab({super.key, required this.state, required this.live, required this.demo, required this.openSite, required this.openLink});
  final AppState state;
  final FamilySource live;
  final FamilySource demo;
  final void Function(String route, String title) openSite;
  final void Function(String link) openLink;
  @override
  State<SchoolTab> createState() => _SchoolTabState();
}

class _SchoolTabState extends State<SchoolTab> {
  late Future<FamilySchool?> _data;
  String? _for;

  AppState get s => widget.state;
  FamilySource get _src => AppConfig.live ? widget.live : widget.demo;

  void _plan() {
    final key = s.user?.id ?? 'demo';
    if (key == _for) return;
    _for = key;
    _data = _read();
  }

  Future<FamilySchool?> _read() async {
    final d = await _src.school();
    // they are on the screen now: the school sees a number, never a name
    if (d != null && d.notices.isNotEmpty) _src.seenNotices([for (final n in d.notices) n.id]).ignore();
    return d;
  }

  Future<void> _reload() async {
    setState(() {
      _data = _read();
    });
    await _data.catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    _plan();
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget head(String key) => Padding(
          padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
          child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        FutureBuilder<FamilySchool?>(
          future: _data,
          builder: (context, snap) {
            final data = snap.hasError || snap.connectionState != ConnectionState.done ? null : snap.data, schools = data?.schools ?? const [];
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('soFor_parent'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                if (schools.isEmpty) Text(s.t('soPortal'), style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
                for (final (i, x) in schools.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Text(x.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
                  if (x.children.isNotEmpty) Text(x.children, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ])),
              const SizedBox(height: 14),
              PortalGrid(state: s, tiles: [
                portalTile('soMyChildren', Icons.family_restroom, () => widget.openLink('#my/family')),
                portalTile('soTutorsShort', Icons.person_search_outlined, () => widget.openLink('#my/tutors')),
                portalTile('soClubs', Icons.groups_2_outlined, () => widget.openLink('#my/community/clubs')),
              ]),
            ]);
          },
        ),
        if (_src.isDemo) ...[const SizedBox(height: 14), InfoBox(title: s.t('sample'), icon: Icons.info_outline, child: Text(s.t('familySample')))],
        FutureBuilder<FamilySchool?>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Loading();
            if (snap.hasError) return Column(children: [EmptyNote(s.t('familyLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
            final data = snap.data;
            if (data == null) {
              return Column(children: [
                EmptyNote(s.t('schoolOnSite')),
                FilledButton.tonalIcon(onPressed: () => widget.openSite('#my/family', s.t('barSchool')), icon: const Icon(Icons.open_in_browser), label: Text(s.t('openSite'))),
              ]);
            }
            if (data.schools.isEmpty) return EmptyNote(s.t('schoolNoChild'));
            final many = data.schools.length > 1;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              head('schoolNotices'),
              if (data.notices.isEmpty) EmptyNote(s.t('schoolNoNotices')),
              for (final n in data.notices)
                _NoticeCard(state: s, notice: n, school: many ? data.schoolName(n.schoolId) : '', onOpen: appLink.hasMatch(n.link) ? () => widget.openLink(n.link) : null),
              head('schoolComingUp'),
              if (data.events.isEmpty) EmptyNote(s.t('schoolNoEvents')),
              for (final e in data.events) SchoolEventCard(state: s, event: e),
            ]);
          },
        ),
      ]),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.state, required this.notice, required this.school, this.onOpen});
  final AppState state;
  final SchoolNotice notice;
  final String school;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final meta = [if (notice.date != null) _short(notice.date!), if (school.isNotEmpty) school].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.campaign_outlined, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(notice.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (meta.isNotEmpty) Text(meta, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (notice.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(notice.body, style: tt.bodyMedium)),
              if (onOpen != null) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: onOpen, child: Text(state.t('openSite')))),
            ]),
          ),
        ]),
      ),
    );
  }
}
