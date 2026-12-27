import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../config.dart';
import '../explore_data.dart' show ReportAbout, Story;
import '../public_pages.dart';
import '../state.dart';
import '../theme.dart';
import 'explore.dart' show ExploreDoors, showReport;
import 'learn.dart' show EmptyNote;
import 'parts.dart';
import '../models.dart' show pictureBytes;
import 'sessions.dart' show shortDate;
import 'writing.dart';

/// What these pages need. [openLink] opens any address of ours; [openSite] always the website's page of it.
class PublicDoors {
  const PublicDoors({required this.state, required this.source, required this.explore, required this.openLink, required this.openSite});
  final AppState state;
  final PublicPages source;
  final ExploreDoors explore;
  final void Function(String link, String title) openLink, openSite;
}

Widget _heading(BuildContext c, String text) => Padding(padding: const EdgeInsets.fromLTRB(0, 24, 0, 8), child: Semantics(header: true, child: Text(text, style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))));

Widget _share(AppState s, String route, String title) => Builder(builder: (at) => IconButton(
      key: const Key('page-share'), tooltip: s.t('shareLabel'), icon: const Icon(Icons.ios_share),
      onPressed: () async {
        final box = at.findRenderObject() as RenderBox?;
        try {
          await s.sharer.share('$title\n${AppConfig.siteUrl}/#$route', subject: title, origin: box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size);
        } catch (e) {
          if (at.mounted) toast(at, failText(s, e));
        }
      }));

Widget _picture(String url, {String? label}) {
  final bytes = pictureBytes(url);
  return bytes == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 10), child: ClipRRect(borderRadius: BorderRadius.circular(kRoundSmall), child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true, semanticLabel: label, errorBuilder: (_, _, _) => const SizedBox.shrink())));
}

/// A page that is loaded, or says that it is not there for this person.
class _Page<T extends Object> extends StatelessWidget {
  const _Page({required this.state, required this.title, required this.load, required this.missing, required this.build_, this.actions});
  final AppState state;
  final String title, missing;
  final Future<T?> Function() load;
  final List<Widget> Function(BuildContext, T, Future<void> Function() again) build_;
  final List<Widget> Function(BuildContext, T)? actions;
  @override
  Widget build(BuildContext context) => Loaded<T?>(
        state: state, load: load,
        frame: (w) => Scaffold(appBar: AppBar(title: Text(state.t(title))), body: w),
        builder: (context, x, again) => Scaffold(
          appBar: AppBar(title: Text(state.t(title)), actions: x == null ? null : actions?.call(context, x)),
          body: RefreshIndicator(onRefresh: again, child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: x == null ? [EmptyNote(state.t(missing))] : build_(context, x, again))),
        ),
      );
}

/// A person's public profile: who they are, what they did here, and what they chose to show.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.doors, required this.username});
  final PublicDoors doors;
  final String username;

  @override
  Widget build(BuildContext context) {
    final s = doors.state, mine = s.user?.username == username;
    return _Page<PublicProfile>(
      state: s, title: 'ppProfile', missing: mine ? 'ppNoneMine' : 'ppNone', load: () => doors.source.profile(username),
      actions: (c, p) => [
        if (p.isPublic) _share(s, 'u-${Uri.encodeComponent(p.username)}', p.name),
        if (mine) IconButton(tooltip: s.t('ppEdit'), icon: const Icon(Icons.edit_outlined), onPressed: () => doors.openLink('#profile', s.t('ppProfile')))
        else if (s.user != null) IconButton(key: const Key('profile-report'), tooltip: s.t('exReport'), icon: const Icon(Icons.flag_outlined), onPressed: () => showReport(c, doors.explore, ReportAbout(type: 'profile', id: p.username, label: p.name, link: '#u-${p.username}'))),
      ],
      build_: (context, p, _) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, face = pictureBytes(p.photo);
        Widget row(IconData icon, PageRef x, String link) => Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(leading: Icon(icon), title: Text(x.title), subtitle: Text([if (x.at != null) shortDate(x.at!), if (x.note.isNotEmpty) x.note].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis), trailing: const Icon(Icons.chevron_right), onTap: () => doors.openLink(link, x.title)));
        return [
          HeroCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(radius: 34, backgroundColor: cs.primary, foregroundImage: face == null ? null : MemoryImage(face), child: Text(p.name.isEmpty ? '?' : p.name.characters.first, style: tt.headlineSmall?.copyWith(color: cs.onPrimary))),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: tt.headlineSmall),
              if (p.profession.isNotEmpty) Text(p.profession, style: tt.titleSmall),
              if (p.headline.isNotEmpty) Text(p.headline, style: tt.bodyMedium),
              Text([switch (p.role) { 'student' => s.t('roleStudent'), 'teacher' || 'admin' || 'educator' => s.t('roleTeacher'), _ => '' }, p.grade].where((x) => x.isNotEmpty).join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (mine) Padding(padding: const EdgeInsets.only(top: 6), child: SmallChip(s.t(p.isPublic ? 'ppPublic' : 'ppPrivate'), icon: p.isPublic ? Icons.public : Icons.lock_outline)),
            ])),
          ])),
          const SizedBox(height: 12),
          Register(columns: 2, [Figure(p.labs, s.t('dkLabs')), Figure(p.exams, s.t('dkPassed')), Figure(p.certificates.length, s.t('dkCerts')), Figure(p.projects.length, s.t('ppProjects'))]),
          if (p.bio.isNotEmpty) ...[_heading(context, s.t('poAbout')), Writing(p.bio)],
          if (p.projects.isNotEmpty) ...[_heading(context, s.t('ppProjects')), for (final x in p.projects) row(Icons.handyman_outlined, x, '#project-${x.id}')],
          if (p.reports.isNotEmpty) ...[_heading(context, s.t('poReports')), for (final x in p.reports) row(Icons.description_outlined, x, '#report-${x.id}')],
          if (p.certificates.isNotEmpty) ...[_heading(context, s.t('dkCerts')), for (final c in p.certificates) Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(leading: const Icon(Icons.workspace_premium_outlined), title: Text('${s.t('certLevel${c.level.clamp(1, 3)}')} · ${const {'physics', 'chemistry', 'biology', 'math'}.contains(c.subject) ? s.t('subj_${c.subject}') : c.subject}'), subtitle: Text([if (c.at != null) shortDate(c.at!), c.code].join(' · ')), trailing: const Icon(Icons.chevron_right), onTap: () => doors.openLink('#verify-${c.code}', c.code)))],
          if (p.badges.isNotEmpty) ...[_heading(context, s.t('poBadges')), Wrap(spacing: 8, runSpacing: 8, children: [for (final b in p.badges) SmallChip(b, icon: Icons.military_tech_outlined)])],
          if (p.skills.isNotEmpty) ...[_heading(context, s.t('ppSkills')), Wrap(spacing: 8, runSpacing: 8, children: [for (final b in p.skills) SmallChip(b)])],
          if (p.interests.isNotEmpty) ...[_heading(context, s.t('poInterests')), Text(p.interests)],
          if (p.links.isNotEmpty || p.stories > 0) ...[
            _heading(context, s.t('ppLinks')),
            if (p.stories > 0) ListTile(key: const Key('profile-stories'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.auto_stories_outlined), title: Text('${s.t('ex_stories')} (${p.stories})'), trailing: const Icon(Icons.chevron_right), onTap: () => doors.openLink('#blog-${p.username}', p.name)),
            for (final l in p.links) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.link), title: Text(l.label), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication)),
          ],
        ];
      },
    );
  }
}

/// One project somebody shows: its picture, readings and notes, and the way into its lab.
class ProjectPage extends StatelessWidget {
  const ProjectPage({super.key, required this.doors, required this.id});
  final PublicDoors doors;
  final String id;
  @override
  Widget build(BuildContext context) {
    final s = doors.state;
    return _Page<SharedProject>(
      state: s, title: 'ppProject', missing: 'ppNoProject', load: () => doors.source.project(id), actions: (_, p) => [if (p.isPublic) _share(s, 'project-${p.id}', p.title)],
      build_: (context, p, again) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
        return [
          Text(p.title, style: tt.headlineSmall),
          const SizedBox(height: 4),
          InkWell(
            onTap: p.username.isEmpty || !(p.isPublic || p.mine) ? null : () => doors.openLink('#u-${Uri.encodeComponent(p.username)}', p.owner),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text([p.owner, if (p.at != null) shortDate(p.at!)].where((x) => x.isNotEmpty).join(' · '), style: tt.bodyMedium?.copyWith(color: cs.primary))),
          ),
          if (!p.isPublic) Align(alignment: AlignmentDirectional.centerStart, child: SmallChip(s.t(p.listed ? 'ppSchoolOnly' : 'ppPrivate'), icon: p.listed ? Icons.school_outlined : Icons.lock_outline)),
          const SizedBox(height: 12),
          if (p.picture.isNotEmpty) _picture(p.picture, label: p.title),
          if (p.notes.isNotEmpty) Writing(p.notes),
          if (p.readings.isNotEmpty) ...[
            _heading(context, s.t('ppReadings')),
            Card(margin: EdgeInsets.zero, child: Column(children: [for (final (k, v) in p.readings) ListTile(dense: true, title: Text(k), trailing: Text(v, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)))])),
          ],
          for (final (k, v) in p.steps) Padding(padding: const EdgeInsets.only(top: 14), child: InfoBox(title: k, icon: Icons.notes, child: Text(v))),
          const SizedBox(height: 18),
          FilledButton.icon(key: const Key('project-lab'), onPressed: () => doors.openSite('#project-${p.id}', p.title), icon: const Icon(Icons.science_outlined), label: Text(s.t('ppOpenLab'))),
          if (p.canUnlist) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: () async {
            try {
              await doors.source.unlist(p.id);
              if (context.mounted) toast(context, s.t('ppUnlisted'));
              await again();
            } catch (e) { if (context.mounted) toast(context, failText(s, e)); }
          }, child: Text(s.t('ppUnlist')))),
        ];
      },
    );
  }
}

/// One lab report, in the order it is read: idea, method, results, conclusion.
class ReportPage extends StatelessWidget {
  const ReportPage({super.key, required this.doors, required this.id});
  final PublicDoors doors;
  final String id;
  @override
  Widget build(BuildContext context) {
    final s = doors.state;
    return _Page<SharedReport>(
      state: s, title: 'poReport', missing: 'ppNoReport', load: () => doors.source.report(id), actions: (_, r) => [if (r.shared) _share(s, 'report-${r.id}', r.title)],
      build_: (context, r, _) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
        List<Widget> part(String key, String text) => [_heading(context, s.t(key)), text.trim().isEmpty ? Text('–', style: tt.bodyLarge) : Writing(text)];
        return [
          Text(r.title.isEmpty ? s.t('poReport') : r.title, style: tt.headlineSmall),
          const SizedBox(height: 4),
          Text([r.author, if (r.at != null) shortDate(r.at!)].where((x) => x.isNotEmpty).join(' · '), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          ...part('ppIdea', r.hypothesis),
          if (r.method.isNotEmpty) ...part('ppMethod', r.method),
          _heading(context, s.t('ppResults')),
          if (r.results.isEmpty) Text(s.t('ppNoResults'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          for (final x in r.results)
            if (x.picture.isNotEmpty) ...[_picture(x.picture, label: x.caption), if (x.caption.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(x.caption, style: tt.bodySmall))]
            else Card(margin: const EdgeInsets.only(bottom: 12), clipBehavior: Clip.antiAlias, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
                  headingRowHeight: 44, dataRowMinHeight: 40, dataRowMaxHeight: 56, columnSpacing: 28,
                  columns: [for (final c in x.columns) DataColumn(label: Text(c, style: const TextStyle(fontWeight: FontWeight.w700)))],
                  rows: [for (final l in x.rows) DataRow(cells: [for (final v in l) DataCell(Text(v))])]))),
          ...part('ppConclusion', r.conclusion),
        ];
      },
    );
  }
}

/// The stories of one person.
class PersonStoriesPage extends StatelessWidget {
  const PersonStoriesPage({super.key, required this.doors, required this.username});
  final PublicDoors doors;
  final String username;
  @override
  Widget build(BuildContext context) => _Page<List<Story>>(
        state: doors.state, title: 'ex_stories', missing: 'exNoStories',
        load: () async { final got = [for (final x in await doors.explore.source.stories()) if (x.username == username) x]; return got.isEmpty ? null : got; },
        build_: (context, all, again) => [
          Text(all.first.author, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final x in all) Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
            key: Key('story-${x.id}'), title: Text(x.title), subtitle: Text([if (x.at != null) shortDate(x.at!), x.excerpt].join(' · '), maxLines: 3, overflow: TextOverflow.ellipsis), trailing: const Icon(Icons.chevron_right),
            onTap: () async { if (await doors.explore.story(context, x.id)) await again(); })),
        ],
      );
}

/// Opens the form for a story by its address: one of mine again, or a new one.
class StoryByLink extends StatelessWidget {
  const StoryByLink({super.key, required this.doors, required this.id});
  final PublicDoors doors;
  final String id;
  @override
  Widget build(BuildContext context) => _Page<Story>(
        state: doors.state, title: 'ex_stories', missing: 'exNoStories', load: () async { final x = await doors.explore.source.story(id); return x == null || !x.mine ? null : x; },
        build_: (context, x, again) => [
          Text(x.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () async { if (await doors.explore.write(context, x)) await again(); }, icon: const Icon(Icons.edit_outlined), label: Text(doors.state.t('ppEdit'))),
        ],
      );
}
