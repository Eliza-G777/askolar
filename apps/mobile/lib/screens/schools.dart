import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../schools.dart';
import '../state.dart';

String _day(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// The schools on Askolar: find one by name, town or region.
class SchoolsPage extends StatefulWidget {
  const SchoolsPage({super.key, required this.state, required this.source, required this.openSite, required this.onSignIn, this.embedded = false});
  /// A place of the bottom bar already has the top bar.
  final bool embedded;
  final AppState state;
  final SchoolDirectory source;
  final void Function(String route, String title) openSite;
  final VoidCallback onSignIn;
  @override
  State<SchoolsPage> createState() => _SchoolsPageState();
}

class _SchoolsPageState extends State<SchoolsPage> {
  late Future<List<School>> _data = widget.source.all();
  String _q = '', _region = '';
  AppState get _s => widget.state;

  Future<void> _reload() async {
    final next = widget.source.all();
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  void _open(School x) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SchoolPage(state: _s, source: widget.source, slug: x.slug, openSite: widget.openSite, onSignIn: widget.onSignIn)));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: Text(_s.t('schools'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<School>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            final all = snap.data!, regions = {for (final x in all) if (x.region.isNotEmpty) x.region}.toList()..sort(), shown = all.where((x) => x.matches(_q, _region)).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              TextField(key: const Key('school-search'), onChanged: (v) => setState(() => _q = v), textInputAction: TextInputAction.search,
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: _s.t('scSearch'), isDense: true)),
              if (regions.length > 1) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final r in regions) FilterChip(label: Text(r), selected: _region == r, onSelected: (on) => setState(() => _region = on ? r : '')),
                ]),
              ],
              const SizedBox(height: 12),
              if (shown.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(_s.t(all.isEmpty ? 'scNone' : 'scNoMatch'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
              for (final x in shown)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: Key('school-${x.slug}'),
                    leading: SchoolCrest(x),
                    title: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([if (x.demo) _s.t('scDemo'), if (x.place.isNotEmpty) x.place].join(' · ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(x),
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => widget.openSite('#signup-school', _s.t('scBring')), icon: const Icon(Icons.add_business_outlined), label: Text(_s.t('scBring'))),
            ]);
          },
        ),
      ),
    );
  }
}

/// The school's letter on its own colour.
class SchoolCrest extends StatelessWidget {
  const SchoolCrest(this.school, {super.key, this.size = 44});
  final School school;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Color(school.color), ink = ThemeData.estimateBrightnessForColor(c) == Brightness.dark ? Colors.white : Colors.black87;
    return ExcludeSemantics(
      child: Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
          child: Text(school.name.isEmpty ? '' : school.name.characters.first, textScaler: TextScaler.noScaling, style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: size * .45))),
    );
  }
}

/// One school, as anybody may see it.
class SchoolPage extends StatefulWidget {
  const SchoolPage({super.key, required this.state, required this.source, required this.slug, required this.openSite, required this.onSignIn});
  final AppState state;
  final SchoolDirectory source;
  final String slug;
  final void Function(String route, String title) openSite;
  final VoidCallback onSignIn;
  @override
  State<SchoolPage> createState() => _SchoolPageState();
}

class _SchoolPageState extends State<SchoolPage> {
  late Future<SchoolSite?> _data = widget.source.site(widget.slug);
  AppState get _s => widget.state;

  Future<void> _reload() async {
    final next = widget.source.site(widget.slug);
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  Future<void> _call(Uri u) async {
    try { await launchUrl(u, mode: LaunchMode.externalApplication); } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, bold = tt.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    Widget part(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Semantics(header: true, child: Text(title, style: bold)), const SizedBox(height: 6), ...children]));
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('school'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<SchoolSite?>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            final site = snap.data;
            if (site == null) return ListView(padding: const EdgeInsets.all(32), children: [Text(_s.t('scGone'), textAlign: TextAlign.center)]);
            final x = site.school;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SchoolCrest(x, size: 60),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_s.lang.name == 'am' && x.nameAm.isNotEmpty ? x.nameAm : x.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  if (x.tagline.isNotEmpty) Text(x.tagline, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  Text([if (x.demo) _s.t('scDemo'), if (x.place.isNotEmpty) x.place].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ])),
              ]),
              if (x.about.isNotEmpty) part(_s.t('scAbout'), [Text(plainWriting(x.about), style: tt.bodyMedium?.copyWith(height: 1.45))]),
              for (final p in site.pages)
                Card(
                  margin: const EdgeInsets.only(top: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(shape: const Border(), title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w700)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16), expandedCrossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(p.body, style: const TextStyle(height: 1.45))]),
                ),
              if (site.events.isNotEmpty) part(_s.t('scDates'), [
                for (final e in site.events)
                  ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event_outlined), title: Text(e.title), subtitle: Text([e.endsOn == null || e.endsOn == e.startsOn ? _day(e.startsOn) : '${_day(e.startsOn)} – ${_day(e.endsOn!)}', if (e.details.isNotEmpty) e.details].join('\n'))),
              ]),
              if (site.notices.isNotEmpty) part(_s.t('scNotices'), [
                for (final n in site.notices)
                  Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (n.date != null) Text(_day(n.date!), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (n.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(plainWriting(n.body))),
                  ]))),
              ]),
              part(_s.t('scJoin'), [
                Text(_s.t(x.teacherRequests ? 'scJoinText' : 'scJoinCode'), style: tt.bodyMedium?.copyWith(height: 1.45)),
                if (_s.user == null) Padding(padding: const EdgeInsets.only(top: 10), child: FilledButton(onPressed: widget.onSignIn, child: Text(_s.t('signIn')))),
              ]),
              if ([x.phone, x.email, x.address, x.website].any((v) => v.isNotEmpty)) part(_s.t('scContact'), [
                if (x.phone.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_outlined), title: Text(x.phone), onTap: () => _call(Uri(scheme: 'tel', path: x.phone.replaceAll(RegExp(r'[^0-9+]'), '')))),
                if (x.email.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.mail_outlined), title: Text(x.email), onTap: () => _call(Uri(scheme: 'mailto', path: x.email))),
                if (x.address.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.place_outlined), title: Text(x.address)),
                if (x.website.startsWith('https://')) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.language), title: Text(x.website), onTap: () => _call(Uri.parse(x.website))),
              ]),
              const SizedBox(height: 16),
              OutlinedButton.icon(key: const Key('school-web'), onPressed: () => widget.openSite('#s/${x.slug}', x.name), icon: const Icon(Icons.open_in_browser), label: Text(_s.t('scWeb'))),
            ]);
          },
        ),
      ),
    );
  }
}
