import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../config.dart';
import '../explore_data.dart' show Club;
import '../models.dart' show pictureBytes;
import '../school_office.dart' show schoolOf;
import '../schools.dart';
import '../share.dart' show shareUrlFor;
import '../state.dart';

String _day(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// The schools on Askolar: find one by name, town or region.
class SchoolsPage extends StatefulWidget {
  const SchoolsPage({super.key, required this.state, required this.source, required this.page, required this.onBring, this.embedded = false});
  /// A place of the bottom bar already has the top bar.
  final bool embedded;
  final AppState state;
  final SchoolDirectory source;
  /// One school's page, by its short name.
  final Widget Function(String slug) page;
  /// A school that is not here yet: its admin makes an account.
  final VoidCallback onBring;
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
      builder: (_) => widget.page(x.slug)));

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
              OutlinedButton.icon(onPressed: widget.onBring, icon: const Icon(Icons.add_business_outlined), label: Text(_s.t('scBring'))),
            ]);
          },
        ),
      ),
    );
  }
}

/// The school's letter on its own colour.
class SchoolCrest extends StatelessWidget {
  const SchoolCrest(this.school, {super.key, this.size = 44, this.edge = false});
  /// A light edge, where the crest stands on the school's own colour.
  final bool edge;
  final School school;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Color(school.color), ink = ThemeData.estimateBrightnessForColor(c) == Brightness.dark ? Colors.white : Colors.black87;
    final logo = pictureBytes(school.logo);
    return ExcludeSemantics(
      child: Container(width: size, height: size, alignment: Alignment.center, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: logo == null ? c : Colors.white, borderRadius: BorderRadius.circular(12), border: edge ? Border.all(color: Colors.white70, width: 2) : null),
          child: Text(school.name.isEmpty ? '' : school.name.characters.first, textScaler: TextScaler.noScaling, style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: size * .45))),
    );
  }
}

/// The top of a school's page: its colour or its cover picture, its crest and its names.
class SchoolBand extends StatelessWidget {
  const SchoolBand({super.key, required this.state, required this.school});
  final AppState state;
  final School school;
  @override
  Widget build(BuildContext context) {
    final x = school, tt = Theme.of(context).textTheme, cover = pictureBytes(x.cover), c = Color(x.color);
    // white letters always have a dark enough ground: over a picture through a shade, over a light colour by darkening it
    final ground = ThemeData.estimateBrightnessForColor(c) == Brightness.dark ? c : Color.alphaBlend(const Color(0x99000000), c);
    final am = state.lang.name == 'am' && x.nameAm.isNotEmpty, second = am ? x.name : x.nameAm;
    final small = [if (x.demo) state.t('scDemo'), if (x.place.isNotEmpty) x.place].join(', ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(color: ground, image: cover == null ? null : DecorationImage(image: ResizeImage(MemoryImage(cover), width: 1000, policy: ResizeImagePolicy.fit), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0x99000000), BlendMode.srcOver), onError: (_, _) {})),
        padding: EdgeInsets.fromLTRB(16, cover == null ? 18 : 72, 16, 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SchoolCrest(x, size: 64, edge: true),
          const SizedBox(width: 14),
          Expanded(child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(am ? x.nameAm : x.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: Colors.white))),
            if (second.isNotEmpty) Text(second, style: tt.bodyMedium?.copyWith(color: Colors.white)),
            if (x.tagline.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(x.tagline, style: tt.bodyMedium?.copyWith(color: Colors.white))),
            if (small.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(small, style: tt.bodySmall?.copyWith(color: Colors.white))),
          ]))),
        ]),
      ),
    );
  }
}

/// One school, as anybody may see it: the whole of its site.
class SchoolPage extends StatefulWidget {
  const SchoolPage({super.key, required this.state, required this.source, required this.slug, required this.onSignIn, this.clubs, this.openClub, this.openPortal});
  final AppState state;
  final SchoolDirectory source;
  final String slug;
  final VoidCallback onSignIn;
  /// The clubs of a school, and the way into one.
  final Future<List<Club>> Function(String schoolId)? clubs;
  final void Function(BuildContext context, String slug)? openClub;
  /// For the school's own people.
  final VoidCallback? openPortal;
  @override
  State<SchoolPage> createState() => _SchoolPageState();
}

class _SchoolPageState extends State<SchoolPage> {
  late Future<SchoolSite?> _data = _read();
  List<Club> _clubs = const [];
  AppState get _s => widget.state;

  Future<SchoolSite?> _read() async {
    final site = await widget.source.site(widget.slug, pictures: !_s.lowData);
    if (site != null && widget.clubs != null && !site.school.hides.contains('clubs')) {
      try { _clubs = await widget.clubs!(site.school.id); } catch (_) { _clubs = const []; }   // the school's page is whole without them
    }
    return site;
  }

  Future<void> _share(BuildContext button, School x) async {
    final url = shareUrlFor('${AppConfig.siteUrl}/#s/${x.slug}');
    if (url == null) return;
    final box = button.findRenderObject() as RenderBox?;
    try {
      await _s.sharer.share('${x.name}\n$url', subject: x.name, origin: box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s.t('shareFailed'))));
    }
  }

  Future<void> _reload() async {
    final next = _read();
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
      appBar: AppBar(title: Text(_s.t('school')), actions: [
        FutureBuilder<SchoolSite?>(future: _data, builder: (context, snap) => snap.data == null ? const SizedBox.shrink()
            : Builder(builder: (button) => IconButton(key: const Key('school-share'), tooltip: _s.t('shareLabel'), icon: const Icon(Icons.share_outlined), onPressed: () => _share(button, snap.data!.school)))),
      ]),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<SchoolSite?>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            final site = snap.data;
            if (site == null) return ListView(padding: const EdgeInsets.all(32), children: [Text(_s.t('scGone'), textAlign: TextAlign.center)]);
            final x = site.school, own = schoolOf(_s.user) == x.id;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              SchoolBand(state: _s, school: x),
              if (own && widget.openPortal != null) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton.icon(key: const Key('school-portal'), onPressed: widget.openPortal, icon: const Icon(Icons.account_balance), label: Text(_s.t('soPortal')))),
              if (site.students + site.teachers + site.classes > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Register([
                Figure(site.students, _s.t('teachStudents')), Figure(site.teachers, _s.t('peopleTeachers')), Figure(site.classes, _s.t('classes')),
              ])),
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
              if (_clubs.isNotEmpty) part(_s.t('ex_clubs'), [
                for (final c in _clubs)
                  ListTile(key: Key('school-club-${c.slug}'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.groups_outlined), title: Text(_s.lang.name == 'am' && c.nameAm.isNotEmpty ? c.nameAm : c.name), subtitle: c.description.isEmpty ? null : Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: widget.openClub == null ? null : const Icon(Icons.chevron_right), onTap: widget.openClub == null ? null : () => widget.openClub!(context, c.slug)),
              ]),
              if (site.notices.isNotEmpty && !x.hides.contains('news')) part(_s.t('scNotices'), [
                for (final n in site.notices)
                  Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (n.date != null) Text(_day(n.date!), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (n.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(plainWriting(n.body))),
                  ]))),
              ]),
              if (!own && !x.hides.contains('join')) part(_s.t('scJoin'), [
                Text(_s.t(x.teacherRequests ? 'scJoinText' : 'scJoinCode'), style: tt.bodyMedium?.copyWith(height: 1.45)),
                if (_s.user == null) Padding(padding: const EdgeInsets.only(top: 10), child: FilledButton(onPressed: widget.onSignIn, child: Text(_s.t('signIn')))),
              ]),
              if ([x.phone, x.email, x.address, x.website].any((v) => v.isNotEmpty)) part(_s.t('scContact'), [
                if (x.phone.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_outlined), title: Text(x.phone), onTap: () => _call(Uri(scheme: 'tel', path: x.phone.replaceAll(RegExp(r'[^0-9+]'), '')))),
                if (x.email.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.mail_outlined), title: Text(x.email), onTap: () => _call(Uri(scheme: 'mailto', path: x.email))),
                if (x.address.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.place_outlined), title: Text(x.address)),
                if (x.website.startsWith('https://')) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.language), title: Text(x.website), onTap: () => _call(Uri.parse(x.website))),
              ]),
            ]);
          },
        ),
      ),
    );
  }
}
