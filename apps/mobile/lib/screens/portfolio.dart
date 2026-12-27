import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../portfolio.dart';
import '../state.dart';
import 'parts.dart';
import 'photos.dart' show pickCover, pictureUrl;
import 'sessions.dart' show shortDate;

/// My portfolio: what others may see of me, written and chosen by me.
class PortfolioPage extends StatelessWidget {
  const PortfolioPage({super.key, required this.state, required this.source, required this.openLink});
  final AppState state;
  final PortfolioSource source;
  final void Function(String link, String title) openLink;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(state.t('poTitle'))),
        body: Loaded<MyPortfolio>(state: state, load: () => source.mine(state.user!), builder: (context, m, again) => _Editor(state: state, source: source, mine: m, openLink: openLink)),
      );
}

class _Editor extends StatefulWidget {
  const _Editor({required this.state, required this.source, required this.mine, required this.openLink});
  final AppState state;
  final PortfolioSource source;
  final MyPortfolio mine;
  final void Function(String link, String title) openLink;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  AppState get s => widget.state;
  late Portfolio _saved = widget.mine.portfolio;
  late final _profession = TextEditingController(text: _saved.profession), _headline = TextEditingController(text: _saved.headline), _bio = TextEditingController(text: _saved.bio),
      _skills = TextEditingController(text: _saved.skills.join(', ')), _interests = TextEditingController(text: _saved.interests), _linkedin = TextEditingController(text: _saved.linkedin);
  late final _links = [for (final l in _saved.links) (TextEditingController(text: l.label), TextEditingController(text: l.url))];
  late final _shown = {for (final p in widget.mine.projects) if (p.shown) p.id};
  late String _photo = _saved.photo;
  late bool _public = _saved.isPublic;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    for (final c in [_profession, _headline, _bio, _skills, _interests, _linkedin, for (final (a, b) in _links) ...[a, b]]) { c.dispose(); }
    super.dispose();
  }

  Portfolio get _now => Portfolio(
        profession: _profession.text.trim(), headline: _headline.text.trim(), bio: _bio.text.trim(), interests: _interests.text.trim(), linkedin: _linkedin.text.trim(), photo: _photo, isPublic: _public,
        skills: Portfolio.skillsFrom(_skills.text), links: [for (final (a, b) in _links) if (b.text.trim().isNotEmpty) (label: a.text.trim(), url: b.text.trim())]);

  Future<void> _save() async {
    final p = _now, wrong = p.problem;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.source.save(s.user!, p);
      if (!mounted) return;
      setState(() => _saved = p);
      toast(context, s.t(p.isPublic ? 'poSavedPublic' : 'poSaved'));
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    try {
      final got = await pickCover(width: 320, height: 320);
      if (got != null && mounted) setState(() => _photo = pictureUrl(got));
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
  }

  Future<void> _show(PortfolioProject p, bool on) async {
    setState(() => on ? _shown.add(p.id) : _shown.remove(p.id));
    try {
      await widget.source.show(s.user!, p.id, on);
    } catch (e) {
      if (!mounted) return;
      setState(() => on ? _shown.remove(p.id) : _shown.add(p.id));
      toast(context, failText(s, e));
    }
  }

  ImageProvider? get _face {
    final m = RegExp(r'^data:image/(?:jpeg|png|webp);base64,([A-Za-z0-9+/=]+)$').firstMatch(_photo);
    if (m == null) return null;
    try { return MemoryImage(base64Decode(m[1]!)); } catch (_) { return null; }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, m = widget.mine, me = s.user!, link = '#u-${Uri.encodeComponent(me.username)}';
    Widget head(String key) => Padding(padding: const EdgeInsets.fromLTRB(0, 24, 0, 8), child: Semantics(header: true, child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
    Widget field(String key, TextEditingController c, int max, {int lines = 1, String hint = '', TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(key: Key('po-$key'), controller: c, maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : lines + 4, keyboardType: type, textCapitalization: type == null ? TextCapitalization.sentences : TextCapitalization.none,
            decoration: InputDecoration(labelText: s.t(key), helperText: hint.isEmpty ? null : s.t(hint), helperMaxLines: 3, counterText: '', alignLabelWithHint: lines > 1)));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(radius: 36, backgroundColor: cs.primaryContainer, foregroundImage: _face, child: Text(me.fullName.isEmpty ? '' : me.fullName.characters.first, style: tt.headlineSmall?.copyWith(color: cs.onPrimaryContainer))),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(me.fullName, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Wrap(spacing: 8, children: [
              TextButton(key: const Key('po-photo'), onPressed: _pick, child: Text(s.t('poPhoto'))),
              if (_photo.isNotEmpty) TextButton(onPressed: () => setState(() => _photo = ''), child: Text(s.t('poNoPhoto'))),
            ]),
          ])),
        ]),
        const SizedBox(height: 16),
        field('poHeadline', _headline, 120),
        field('poProfession', _profession, 80),
        field('poAbout', _bio, 1500, lines: 4),
        field('poSkills', _skills, 400, hint: 'poSkillsHint'),
        field('poInterests', _interests, 300),
        field('poLinkedin', _linkedin, 200, type: TextInputType.url),
        for (final (i, (a, b)) in _links.indexed) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: TextField(controller: a, maxLength: 40, decoration: InputDecoration(labelText: s.t('poLinkName'), counterText: ''))),
          const SizedBox(width: 8),
          Expanded(flex: 3, child: Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(key: Key('po-link-$i'), controller: b, maxLength: 200, keyboardType: TextInputType.url, decoration: InputDecoration(labelText: s.t('poLinkUrl'), hintText: 'https://', counterText: '')))),
        ]),
        if (_links.length < 6) Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(key: const Key('po-add-link'), onPressed: () => setState(() => _links.add((TextEditingController(), TextEditingController()))), icon: const Icon(Icons.add), label: Text(s.t('poAddLink')))),
        SwitchListTile(key: const Key('po-public'), contentPadding: EdgeInsets.zero, value: _public, onChanged: (on) => setState(() => _public = on), title: Text(s.t('poPublic')), subtitle: Text(s.t(me.role == 'student' ? 'poPublicChild' : 'poPublicWhat'))),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error, style: TextStyle(color: cs.error))),
        const SizedBox(height: 12),
        FilledButton(key: const Key('po-save'), onPressed: _busy ? null : _save, child: Text(s.t('poSave'))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton.icon(key: const Key('po-view'), onPressed: () => widget.openLink(link, s.t('poTitle')), icon: const Icon(Icons.visibility_outlined), label: Text(s.t('poView'))),
          if (_saved.isPublic) Builder(builder: (at) => OutlinedButton.icon(
                key: const Key('po-share'),
                icon: const Icon(Icons.ios_share), label: Text(s.t('shareLabel')),
                onPressed: () async {
                  final box = at.findRenderObject() as RenderBox?;
                  try {
                    await s.sharer.share('${AppConfig.siteUrl}/$link', subject: s.t('poTitle'), origin: box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size);
                  } catch (e) {
                    if (at.mounted) toast(at, failText(s, e));
                  }
                },
              )),
        ]),
        head('poProjects'),
        Text(s.t(m.projects.isEmpty ? 'poNoProjects' : 'poProjectsHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        for (final p in m.projects) SwitchListTile(
          key: Key('po-project-${p.id}'), contentPadding: EdgeInsets.zero, value: _shown.contains(p.id), onChanged: (on) => _show(p, on),
          title: Text(p.title), subtitle: Text([if (p.at != null) shortDate(p.at!), if (p.notes.isNotEmpty) p.notes].join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        if (m.badges.isNotEmpty) ...[head('poBadges'), Wrap(spacing: 8, runSpacing: 8, children: [for (final b in m.badges) SmallChip(b, icon: Icons.workspace_premium_outlined)])],
        if (m.reports.isNotEmpty) ...[
          head('poReports'),
          for (final r in m.reports) ListTile(contentPadding: EdgeInsets.zero, title: Text(r.title.isEmpty ? s.t('poReport') : r.title), subtitle: Text(s.t(r.shown ? 'poOn' : 'poOff')), trailing: const Icon(Icons.chevron_right), onTap: () => widget.openLink('#report-${r.id}', r.title)),
        ],
      ]),
    );
  }
}
