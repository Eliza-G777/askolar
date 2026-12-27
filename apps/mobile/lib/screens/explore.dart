import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../explore_data.dart';
import '../models.dart' show pictureBytes;
import '../schools.dart' show plainWriting;
import '../state.dart';
import 'club_run.dart';
import 'parts.dart';
import 'notices.dart' show ago;
import 'photos.dart' show pickCover, pictureUrl;
import 'sessions.dart' show clockTime, shortDate;

String _clock(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
String _when(ClubPost p) {
  final a = p.startsAt, b = p.endsAt;
  if (a == null) return '';
  if (b == null) return '${shortDate(a)}, ${_clock(a)}';
  return shortDate(a) == shortDate(b) ? '${shortDate(a)}, ${_clock(a)}–${_clock(b)}' : '${shortDate(a)} – ${shortDate(b)}';
}

/// What every Explore page needs.
class ExploreDoors {
  const ExploreDoors({required this.state, required this.source, required this.openSite, required this.onSignIn});
  final AppState state;
  final ExploreSource source;
  /// Running a club stays on the website; this opens its page inside the app.
  final void Function(String route, String title) openSite;
  final VoidCallback onSignIn;

  void _push(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));
  void club(BuildContext c, String slug) => _push(c, ClubPage(doors: this, slug: slug));
  /// True when the post was deleted while it was open.
  Future<bool> post(BuildContext c, String id) async => await Navigator.of(c).push(MaterialPageRoute<bool>(builder: (_) => PostPage(doors: this, id: id))) == true;
  /// Ends when the story is closed; true when it was changed or deleted.
  Future<bool> story(BuildContext c, String id) async => await Navigator.of(c).push(MaterialPageRoute<bool>(builder: (_) => StoryPage(doors: this, id: id))) == true;
  /// A new story, or one of mine again. True when it was saved.
  Future<bool> write(BuildContext c, [Story? old]) async => await Navigator.of(c).push(MaterialPageRoute<bool>(fullscreenDialog: true, builder: (_) => StoryForm(doors: this, old: old))) == true;
}

/// Clubs, their posts and events, and stories.
class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key, required this.doors, this.tab = 'feed'});
  final ExploreDoors doors;
  /// feed, clubs or stories.
  final String tab;

  @override
  Widget build(BuildContext context) {
    final s = doors.state, inside = s.user != null;
    final tabs = [if (inside) 'feed', 'clubs', 'stories'];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: tabs.contains(tab) ? tabs.indexOf(tab) : 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('explore')),
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in tabs) Tab(key: Key('explore-$t'), text: s.t('ex_$t'))]),
        ),
        body: TabBarView(children: [
          for (final t in tabs)
            switch (t) { 'feed' => _Feed(doors: doors), 'clubs' => _Clubs(doors: doors, first: !inside), _ => _Stories(doors: doors) },
        ]),
      ),
    );
  }
}

class _Feed extends StatefulWidget {
  const _Feed({required this.doors});
  final ExploreDoors doors;
  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Loaded<List<ClubPost>>(
      state: widget.doors.state,
      load: () => widget.doors.source.feed(),
      builder: (context, posts, again) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
        _hero(widget.doors.state),
        if (posts.isEmpty) ...[
          _Empty(widget.doors.state.t('exNoPosts')),
          Center(child: FilledButton.tonal(onPressed: () => DefaultTabController.of(context).animateTo(1), child: Text(widget.doors.state.t('exFindClub')))),
        ] else
          PostList(key: ValueKey(Object.hashAll(posts)), doors: widget.doors, first: posts, again: again),
      ]),
    );
  }
}

Widget _hero(AppState s) => Padding(padding: const EdgeInsets.only(bottom: 14), child: PageHero(small: true, icon: Icons.groups_2_outlined, name: s.t('explore'), title: s.t('phCommunity'), text: s.t('phCommunityText')));

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)));
}

/// Posts, newest first, with a button for older ones.
class PostList extends StatefulWidget {
  const PostList({super.key, required this.doors, required this.first, this.clubId, this.again});
  final ExploreDoors doors;
  final List<ClubPost> first;
  final String? clubId;
  /// Reads the posts again, after somebody was blocked.
  final VoidCallback? again;
  @override
  State<PostList> createState() => _PostListState();
}

class _PostListState extends State<PostList> {
  late final List<ClubPost> _posts = [...widget.first];
  late bool _more = widget.first.length >= feedPage;
  bool _busy = false;

  Future<void> _older() async {
    // a pinned post stands first whatever its age, so it does not say how far back this page went
    final dates = [for (final p in _posts) if (!p.pinned && p.createdAt != null) p.createdAt!]..sort();
    if (dates.isEmpty) return setState(() => _more = false);
    setState(() => _busy = true);
    try {
      final next = await widget.doors.source.feed(clubId: widget.clubId, before: dates.first), have = {for (final p in _posts) p.id};
      if (mounted) setState(() { _posts.addAll(next.where((p) => !have.contains(p.id))); _more = next.length >= feedPage; });
    } catch (e) {
      if (mounted) toast(context, failText(widget.doors.state, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final p in _posts) PostCard(key: ValueKey('post-${p.id}'), doors: widget.doors, post: p, inClub: widget.clubId != null, onBlocked: widget.again, onGone: () { if (mounted) setState(() => _posts.removeWhere((x) => x.id == p.id)); }),
        if (_more) OutlinedButton(onPressed: _busy ? null : _older, child: Text(widget.doors.state.t('exOlder'))),
      ]);
}

/// One post. [whole] is the post on its own page.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.doors, required this.post, this.whole = false, this.inClub = false, this.onGone, this.onBlocked});
  final ExploreDoors doors;
  final ClubPost post;
  final bool whole, inClub;
  /// The post was deleted on its own page: its list lets it go.
  final VoidCallback? onGone;
  /// Its writer was blocked: whatever shows this card reads again.
  final VoidCallback? onBlocked;
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late ClubPost _p = widget.post;
  bool _busy = false;

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.post, widget.post)) _p = widget.post;
  }

  Future<void> _open() async {
    if (await widget.doors.post(context, _p.id)) widget.onGone?.call();
  }

  /// A leader pins or hides a post, or closes its replies; then the post is read again, as the database has it now.
  Future<void> _lead(String what) async {
    final p = _p, src = widget.doors.source, s = widget.doors.state;
    String? why;
    if (what == 'hide' && !p.hidden) {
      why = await askWhy(context, s);
      if (why == null) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await switch (what) { 'pin' => src.setPost(p.id, pinned: !p.pinned), 'lock' => src.setPost(p.id, locked: !p.locked), _ => src.hide('community_post', p.id, !p.hidden, why ?? '') };
      final now = await src.post(p.id);
      if (mounted) setState(() => _p = now ?? p);
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _like() async {
    if (_busy) return;
    final before = _p;
    HapticFeedback.selectionClick();
    setState(() { _busy = true; _p = before.withLike(!before.liked); });
    try {
      await widget.doors.source.like(before.id, !before.liked);
    } catch (e) {
      if (mounted) { setState(() => _p = before); toast(context, failText(widget.doors.state, e)); }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.doors.state, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, p = _p, quiet = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final now = DateTime.now(), signed = p.access > 0;
    final by = [if (p.author.isNotEmpty) p.author, if (p.byStaff) s.t('roleTeacher'), if (!widget.inClub && p.club.isNotEmpty) p.club, ago(s, p.createdAt, now)].where((x) => x.isNotEmpty).join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.whole || !signed ? null : _open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (p.isEvent && p.startsAt != null) ...[ExcludeSemantics(child: DateBadge(date: p.startsAt, color: cs.primary)), const SizedBox(width: 12)],
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (p.title.isNotEmpty) Text(p.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(by, style: quiet),
                if (p.isEvent) Text([_when(p), if (p.place.isNotEmpty) p.place].join('\n'), style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              ])),
              if (p.access == 3) PopupMenuButton<String>(
                key: Key('lead-${p.id}'), tooltip: s.t('crPostMenu'), enabled: !_busy, onSelected: _lead,
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'pin', child: Text(s.t(p.pinned ? 'crUnpin' : 'crPin'))),
                  PopupMenuItem(value: 'lock', child: Text(s.t(p.locked ? 'crUnlock' : 'crLock'))),
                  PopupMenuItem(value: 'hide', child: Text(s.t(p.hidden ? 'crShow' : 'crHide'))),
                ],
              ),
              if (signed && !p.mine) _ReportButton(doors: widget.doors, what: ReportAbout(type: 'community_post', id: p.id, label: p.title.isEmpty ? p.body : p.title, link: '#community/${p.slug}/${p.id}', author: p.access < 3 ? p.author : ''), onBlocked: widget.onBlocked),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (p.kind != 'post' || p.pinned || p.hidden || p.over(now)) Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    if (p.kind != 'post') SmallChip(s.t('exKind_${p.kind}')),
                    if (p.over(now)) SmallChip(s.t('exOver')),
                    if (p.pinned) SmallChip(s.t('exPinned'), icon: Icons.push_pin_outlined),
                    if (p.hidden) SmallChip(s.t('exHidden'), color: cs.error),
                  ]),
                ),
                if (p.body.isNotEmpty) Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(p.body, maxLines: widget.whole ? null : 6, overflow: widget.whole ? null : TextOverflow.ellipsis, style: tt.bodyMedium?.copyWith(height: 1.45)),
                ),
              ]),
            ),
            if (signed && !p.hidden) Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Semantics(
                toggled: p.liked,
                child: TextButton.icon(
                  key: Key('like-${p.id}'),
                  onPressed: _like,
                  icon: Icon(p.isEvent ? (p.liked ? Icons.check_circle : Icons.check_circle_outline) : (p.liked ? Icons.favorite : Icons.favorite_border), size: 20),
                  label: Text([s.t(p.isEvent ? (p.liked ? 'exGoing' : 'exGo') : (p.liked ? 'exLiked' : 'exLike')), if (p.likes > 0) '${p.likes}'].join(' ')),
                ),
              ),
              if (!widget.whole && p.access >= 2) TextButton.icon(onPressed: _open, icon: const Icon(Icons.chat_bubble_outline, size: 20),
                  label: Text(p.replies == 0 ? s.t('exReply') : s.t('exReplies').replaceAll('{n}', '${p.replies}'))),
            ]) else const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}

/* ---------- Clubs ---------- */

class _Clubs extends StatefulWidget {
  const _Clubs({required this.doors, this.first = false});
  /// The first page of Explore opens with its heading.
  final bool first;
  final ExploreDoors doors;
  @override
  State<_Clubs> createState() => _ClubsState();
}

class _ClubsState extends State<_Clubs> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = widget.doors.state, tt = Theme.of(context).textTheme, me = s.user;
    return Loaded<List<Club>>(
      state: s,
      load: widget.doors.source.clubs,
      builder: (context, all, again) {
        final mine = all.where((c) => c.access >= 2 && c.role.isNotEmpty).toList(), rest = all.where((c) => !mine.contains(c)).toList();
        Widget head(String k) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Semantics(header: true, child: Text(s.t(k), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          if (widget.first) _hero(s),
          if (const {'parent', 'tutor'}.contains(me?.role)) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('exClubsFor'), style: tt.bodyMedium)),
          if (all.isEmpty) _Empty(s.t('exNoClubs')),
          if (mine.isNotEmpty) head('exYourClubs'),
          for (final c in mine) _ClubCard(doors: widget.doors, club: c, again: again),
          if (me?.schoolAdmin == true) Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(alignment: AlignmentDirectional.centerStart, child: OutlinedButton.icon(
              key: const Key('club-new'), icon: const Icon(Icons.add), label: Text(s.t('crNew')),
              onPressed: () async {
                final slug = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ClubForm(doors: widget.doors, schoolId: me!.schoolId)));
                if (slug == null) return;
                await again();
                if (context.mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ClubPage(doors: widget.doors, slug: slug)));
              },
            )),
          ),
          if (rest.isNotEmpty) head(mine.isEmpty ? 'ex_clubs' : 'exOtherClubs'),
          for (final c in rest) _ClubCard(doors: widget.doors, club: c, again: again),
        ]);
      },
    );
  }
}

String _clubName(AppState s, Club c) => s.lang.name == 'am' && c.nameAm.isNotEmpty ? c.nameAm : c.name;

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.doors, required this.club, required this.again});
  final ExploreDoors doors;
  final Club club;
  final Future<void> Function() again;
  @override
  Widget build(BuildContext context) {
    final s = doors.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('club-${club.slug}'),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ClubPage(doors: doors, slug: club.slug)));
          if (context.mounted) await again();   // joining or leaving on the club's page shows here
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_clubName(s, club), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (club.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(club.description, maxLines: 3, overflow: TextOverflow.ellipsis)),
            if (club.members > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('exMembers').replaceAll('{n}', '${club.members}'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
          ]),
        ),
      ),
    );
  }
}

/// A club: what it is, joining and leaving, and its posts.
class ClubPage extends StatefulWidget {
  const ClubPage({super.key, required this.doors, required this.slug});
  final ExploreDoors doors;
  final String slug;
  @override
  State<ClubPage> createState() => _ClubPageState();
}

class _ClubPageState extends State<ClubPage> {
  bool _busy = false;
  AppState get _s => widget.doors.state;

  Future<(Club, List<ClubPost>)?> _load() async {
    final src = widget.doors.source, c = await src.club(widget.slug);
    if (c == null) return null;
    return (c, c.access > 0 && _s.user != null ? await src.feed(clubId: c.id) : await src.shared(c.id));
  }

  Future<void> _do(Future<String> Function() job, Future<void> Function() again) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final said = await job();
      if (mounted && said.isNotEmpty) toast(context, said);
      await again();
    } catch (e) {
      if (mounted) toast(context, failText(_s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave(Club c, Future<void> Function() again) async {
    if (!await _sure(context, _s, _s.t('exLeaveAsk').replaceAll('{club}', _clubName(_s, c)), _s.t('exLeave'))) return;
    await _do(() async { await widget.doors.source.leave(c.id); return _s.t('exLeft'); }, again);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('exClub'))),
      body: Loaded<(Club, List<ClubPost>)?>(
        state: s,
        load: _load,
        builder: (context, got, again) {
          if (got == null) {
            return ListView(padding: const EdgeInsets.all(32), children: [Text(s.t('exClubGone'), textAlign: TextAlign.center)]);
          }
          final (c, posts) = got;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            Text(_clubName(s, c), style: tt.headlineSmall),
            if (c.members > 0) Text(s.t('exMembers').replaceAll('{n}', '${c.members}'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            if (c.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.description, style: tt.bodyMedium?.copyWith(height: 1.45))),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (s.user == null)
                FilledButton(onPressed: widget.doors.onSignIn, child: Text(s.t('exSignInJoin')))
              else if (c.role.isNotEmpty) ...[
                SmallChip(s.t(c.role == 'leader' ? 'exLead' : 'exMember'), icon: Icons.check),
                TextButton(key: const Key('club-leave'), onPressed: _busy ? null : () => _leave(c, again), child: Text(s.t('exLeave'))),
              ] else if (c.asked) ...[
                SmallChip(s.t('exAsked'), icon: Icons.schedule),
                TextButton(key: const Key('club-unask'), onPressed: _busy ? null : () => _do(() async { await widget.doors.source.leave(c.id); return ''; }, again), child: Text(s.t('exTakeBack'))),
              ] else if (c.canJoin)
                FilledButton(key: const Key('club-join'), onPressed: _busy ? null : () => _do(() async => s.t(await widget.doors.source.join(c.id) == 'member' ? 'exWelcome' : 'exWillAnswer'), again),
                    child: Text(s.t(c.joinRule == 'open' ? 'join' : 'exAsk'))),
              if (c.access >= 2) OutlinedButton.icon(key: const Key('club-write'), onPressed: () async { if (await writeInClub(context, widget.doors, c)) again(); }, icon: const Icon(Icons.edit_outlined), label: Text(s.t('exWrite'))),
              if (c.access == 3) TextButton.icon(key: const Key('club-run'), icon: const Icon(Icons.manage_accounts_outlined), label: Text(s.t('exRun')),
                  onPressed: () async { await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ClubRunPage(doors: widget.doors, club: c))); await again(); }),
            ]),
            const SizedBox(height: 16),
            if (posts.isEmpty) _Empty(s.t('exNoClubPosts')) else PostList(key: ValueKey(Object.hashAll(posts)), doors: widget.doors, first: posts, clubId: c.id, again: again),
          ]);
        },
      ),
    );
  }
}

Future<bool> _sure(BuildContext context, AppState s, String ask, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(content: Text(ask), actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('cancel'))),
        FilledButton(key: const Key('sure'), onPressed: () => Navigator.pop(d, true), child: Text(yes)),
      ]),
    ) == true;

/* ---------- Writing ---------- */

/// Opens the form for a new post of this club; true when it was posted.
Future<bool> writeInClub(BuildContext context, ExploreDoors doors, Club club) async =>
    await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _PostForm(doors: doors, club: club)) == true;

class _PostForm extends StatefulWidget {
  const _PostForm({required this.doors, required this.club});
  final ExploreDoors doors;
  final Club club;
  @override
  State<_PostForm> createState() => _PostFormState();
}

class _PostFormState extends State<_PostForm> {
  final _title = TextEditingController(), _body = TextEditingController(), _place = TextEditingController();
  String _kind = 'question';
  DateTime? _from;
  bool _public = false, _busy = false;
  String? _error;
  AppState get s => widget.doors.state;

  @override
  void dispose() {
    for (final c in [_title, _body, _place]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _when() async {
    final now = DateTime.now(), at = _from ?? now;
    final d = await showDatePicker(context: context, initialDate: at, firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 2));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: _from == null ? const TimeOfDay(hour: 15, minute: 0) : TimeOfDay.fromDateTime(at));
    if (t != null && mounted) setState(() => _from = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _post() async {
    final draft = PostDraft(kind: _kind, title: _title.text, body: _body.text, startsAt: _from, place: _place.text, public: _public), wrong = draft.problem;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    setState(() { _busy = true; _error = null; });
    try {
      await widget.doors.source.write(widget.club.id, draft);
      if (mounted) { toast(context, s.t('exPosted')); Navigator.pop(context, true); }
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final leads = widget.club.access == 3, cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(_clubName(s, widget.club), style: Theme.of(context).textTheme.titleLarge)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final k in PostDraft.kinds) if (leads || !PostDraft.forLeaders(k))
              ChoiceChip(key: Key('write-$k'), label: Text(s.t(k == 'post' ? 'exPost' : 'exKind_$k')), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
          ]),
          const SizedBox(height: 12),
          TextField(key: const Key('write-title'), controller: _title, maxLength: 140, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('soTitle'), counterText: '')),
          const SizedBox(height: 12),
          TextField(key: const Key('write-body'), controller: _body, maxLength: 5000, minLines: 4, maxLines: 9, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('exYourWords'), helperText: s.t('exNoContacts'), helperMaxLines: 3, counterText: '')),
          if (_kind == 'event') ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(key: const Key('write-when'), onPressed: _when, icon: const Icon(Icons.event_outlined), label: Text(_from == null ? s.t('exWhen') : _whenText(_from!))),
            const SizedBox(height: 12),
            TextField(controller: _place, maxLength: 120, decoration: InputDecoration(labelText: s.t('exWhere'), counterText: '')),
          ],
          if (PostDraft.forLeaders(_kind)) SwitchListTile(key: const Key('write-public'), contentPadding: EdgeInsets.zero, value: _public, onChanged: (v) => setState(() => _public = v), title: Text(s.t('soShowAll'))),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('write-error'), style: TextStyle(color: cs.error)))),
          const SizedBox(height: 14),
          FilledButton.icon(key: const Key('write-send'), onPressed: _busy ? null : _post, icon: const Icon(Icons.send), label: Text(s.t('exPostIt'))),
        ]),
      ),
    );
  }
}

String _whenText(DateTime d) => '${shortDate(d)}, ${clockTime(d)}';

/* ---------- Answers ---------- */

/// A post on its own, with the answers.
class PostPage extends StatelessWidget {
  const PostPage({super.key, required this.doors, required this.id});
  final ExploreDoors doors;
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = doors.state;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('exPost'))),
      body: Loaded<(ClubPost, List<Reply>)?>(
        state: s,
        load: () async {
          final p = s.user == null ? null : await doors.source.post(id);
          return p == null ? null : (p, p.access >= 2 ? await doors.source.replies(id) : const <Reply>[]);
        },
        builder: (context, got, again) {
          if (got == null) {
            return ListView(padding: const EdgeInsets.all(32), children: [
              Text(s.t(s.user == null ? 'exSignInRead' : 'exPostGone'), textAlign: TextAlign.center),
              if (s.user == null) Padding(padding: const EdgeInsets.only(top: 16), child: Center(child: FilledButton(onPressed: doors.onSignIn, child: Text(s.t('signIn'))))),
            ]);
          }
          final (p, replies) = got;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            PostCard(doors: doors, post: p, whole: true, onBlocked: () => Navigator.pop(context, true)),
            if (p.slug.isNotEmpty) Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: () => doors.club(context, p.slug), icon: const Icon(Icons.groups_outlined), label: Text(p.club))),
            if (p.mine || p.access == 3) Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(
              key: const Key('post-remove'), style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error), icon: const Icon(Icons.delete_outline), label: Text(s.t('exRemovePost')),
              onPressed: () async {
                if (!await askFirst(context, s, title: s.t('exRemovePost'), text: s.t('exRemovePostAsk'), yes: s.t('exRemovePost')) || !context.mounted) return;
                try {
                  await doors.source.removePost(p.id);
                  if (context.mounted) { toast(context, s.t('exRemoved')); Navigator.pop(context, true); }
                } catch (e) {
                  if (context.mounted) toast(context, failText(s, e));
                }
              },
            )),
            if (p.access >= 2) _Answers(
              doors: doors, replies: replies, type: 'community_comment', link: '#community/${p.slug}/${p.id}', again: again, closed: p.locked && p.access < 3 ? s.t('exClosed') : null,
              hide: p.access == 3 ? (r, why) => doors.source.hide('community_comment', r.id, !r.hidden, why) : null,
              send: p.canReply ? (t) => doors.source.reply(p.id, t) : null, remove: doors.source.removeReply, limit: 2000,
            ) else Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('exJoinToReply'))),
          ]);
        },
      ),
    );
  }
}

class _Answers extends StatefulWidget {
  const _Answers({required this.doors, required this.replies, required this.type, required this.link, required this.again, required this.remove, required this.limit, this.send, this.closed, this.hide});
  /// Only for the club's leaders.
  final Future<void> Function(Reply r, String why)? hide;
  final ExploreDoors doors;
  final List<Reply> replies;
  final String type, link;
  final Future<void> Function() again;
  final Future<void> Function(String text)? send;
  final Future<void> Function(String id) remove;
  final String? closed;
  final int limit;
  @override
  State<_Answers> createState() => _AnswersState();
}

class _AnswersState extends State<_Answers> {
  final _text = TextEditingController();
  bool _busy = false;
  String _error = '';
  AppState get _s => widget.doors.state;
  @override
  void dispose() { _text.dispose(); super.dispose(); }

  Future<void> _send() async {
    if (_text.text.trim().isEmpty || _busy) return;
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.send!(_text.text);
      _text.clear();   // only now: what was written stays when it could not be sent
      if (mounted) FocusScope.of(context).unfocus();
      await widget.again();
    } catch (e) {
      if (mounted) setState(() => _error = failText(_s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hide(Reply r) async {
    final why = r.hidden ? '' : await askWhy(context, _s);
    if (why == null) return;
    try {
      await widget.hide!(r, why);
      await widget.again();
    } catch (e) {
      if (mounted) toast(context, failText(_s, e));
    }
  }

  Future<void> _remove(Reply r) async {
    if (!await _sure(context, _s, _s.t('exRemoveAsk'), _s.t('exRemove'))) return;
    try {
      await widget.remove(r.id);
      await widget.again();
    } catch (e) {
      if (mounted) toast(context, failText(_s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, now = DateTime.now();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Semantics(header: true, child: Text(s.t('exAnswers'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)))),
      if (widget.replies.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('exNoAnswers'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
      for (final r in widget.replies)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text([r.author, if (r.byStaff) s.t('roleTeacher'), ago(s, r.at, now), if (r.hidden) s.t('exHidden')].where((x) => x.isNotEmpty).join(', '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              Text(r.body, style: tt.bodyMedium?.copyWith(height: 1.4)),
            ]))),
            if (widget.hide != null) IconButton(key: Key('hide-${r.id}'), tooltip: s.t(r.hidden ? 'crShow' : 'crHide'), onPressed: () => _hide(r), icon: Icon(r.hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
            if (r.mine) IconButton(key: Key('remove-${r.id}'), tooltip: s.t('exRemove'), onPressed: () => _remove(r), icon: const Icon(Icons.delete_outline))
            else if (s.user != null) _ReportButton(doors: widget.doors, what: ReportAbout(type: widget.type, id: r.id, label: r.body, link: widget.link, author: widget.type == 'community_comment' && widget.hide == null ? r.author : ''), onBlocked: widget.again),
          ]),
        ),
      if (widget.closed != null) Text(widget.closed!, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      if (widget.send != null) ...[
        const SizedBox(height: 4),
        TextField(key: const Key('answer-text'), controller: _text, minLines: 1, maxLines: 5, maxLength: widget.limit, textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: s.t('exWriteAnswer'), helperText: s.t('exNoContacts'), helperMaxLines: 3, errorText: _error.isEmpty ? null : _error, errorMaxLines: 4, counterText: '')),
        const SizedBox(height: 8),
        FilledButton(key: const Key('answer-send'), onPressed: _busy ? null : _send, child: Text(s.t('send'))),
      ],
    ]);
  }
}

/* ---------- Telling a teacher ---------- */

class _ReportButton extends StatelessWidget {
  const _ReportButton({required this.doors, required this.what, this.onBlocked});
  final ExploreDoors doors;
  final ReportAbout what;
  final VoidCallback? onBlocked;
  @override
  Widget build(BuildContext context) => IconButton(
        key: Key('report-${what.id}'),
        tooltip: doors.state.t('exReport'),
        icon: const Icon(Icons.flag_outlined, size: 20),
        onPressed: () => showReport(context, doors, what, onBlocked: onBlocked),
      );
}

/// The sheet that tells a teacher what is wrong with something somebody wrote.
void showReport(BuildContext context, ExploreDoors doors, ReportAbout what, {VoidCallback? onBlocked}) => showModalBottomSheet<void>(
    context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true,
    builder: (_) => _ReportSheet(doors: doors, what: what, onSent: () => toast(context, doors.state.t('exReportSent')), onBlocked: (name) {
          toast(context, doors.state.t('blDone').replaceAll('{name}', name));
          onBlocked?.call();
        }));

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.doors, required this.what, required this.onSent, required this.onBlocked});
  final ExploreDoors doors;
  final ReportAbout what;
  final VoidCallback onSent;
  final void Function(String name) onBlocked;
  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _more = TextEditingController();
  String _reason = '', _error = '';
  bool _busy = false;
  @override
  void dispose() { _more.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.doors.source.report(widget.what, _reason, _more.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onSent();
    } catch (e) {
      if (mounted) setState(() { _error = failText(widget.doors.state, e); _busy = false; });
    }
  }

  Future<void> _block() async {
    final s = widget.doors.state;
    if (!await askFirst(context, s, title: _named('blAsk'), text: s.t('blAskWhat'), yes: s.t('blYes')) || !mounted) return;
    setState(() { _busy = true; _error = ''; });
    try {
      final name = await widget.doors.source.block(widget.what);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onBlocked(name.isEmpty ? widget.what.author : name);
    } catch (e) {
      if (mounted) setState(() { _error = failText(s, e); _busy = false; });
    }
  }

  String _named(String key) => widget.doors.state.t(key).replaceAll('{name}', widget.what.author);

  @override
  Widget build(BuildContext context) {
    final s = widget.doors.state, tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Text(s.t('exReport'), style: tt.titleLarge),
        const SizedBox(height: 6),
        Text(s.t('exReportWho')),
        const SizedBox(height: 12),
        Text(s.t('exReportWhat'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final r in reportReasons) ChoiceChip(key: Key('reason-$r'), label: Text(s.t('exWhy_$r')), selected: _reason == r, onSelected: (_) => setState(() => _reason = r)),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _more, minLines: 2, maxLines: 5, maxLength: 2000, decoration: InputDecoration(labelText: s.t('exReportMore'), counterText: '')),
        const SizedBox(height: 10),
        Text(s.t('exDanger'), style: const TextStyle(fontWeight: FontWeight.w600)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 12),
        FilledButton(key: const Key('report-send'), onPressed: _busy || _reason.isEmpty ? null : _send, child: Text(s.t('exReportSend'))),
        if (widget.what.author.isNotEmpty) ...[
          const Divider(height: 32),
          Text(s.t('blHint')),
          const SizedBox(height: 8),
          OutlinedButton.icon(key: const Key('block-person'), onPressed: _busy ? null : _block, icon: const Icon(Icons.block), label: Text(_named('blBlock'))),
        ],
      ]),
    );
  }
}

/* ---------- Stories ---------- */

class _Stories extends StatefulWidget {
  const _Stories({required this.doors});
  final ExploreDoors doors;
  @override
  State<_Stories> createState() => _StoriesState();
}

class _StoriesState extends State<_Stories> with AutomaticKeepAliveClientMixin {
  String _q = '', _tag = '';
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = widget.doors.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final writes = const {'student', 'teacher', 'admin', 'educator'}.contains(s.user?.role);
    return Loaded<List<Story>>(
      state: s,
      load: widget.doors.source.stories,
      builder: (context, all, again) {
        final tags = {for (final x in all) ...x.tags}.take(12).toList(), shown = all.where((x) => x.matches(_q, _tag)).toList();
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: shown.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (all.isNotEmpty) TextField(key: const Key('story-search'), onChanged: (v) => setState(() => _q = v), textInputAction: TextInputAction.search, decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('exFindStory'), isDense: true)),
                if (tags.length > 1) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, children: [for (final t in tags) FilterChip(label: Text(t), selected: _tag == t, onSelected: (on) => setState(() => _tag = on ? t : ''))])),
                if (writes) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(key: const Key('story-write'), onPressed: () async { if (await widget.doors.write(context)) again(); }, icon: const Icon(Icons.edit_outlined), label: Text(s.t('exWriteStory')))),
                const SizedBox(height: 12),
                if (shown.isEmpty) _Empty(s.t(all.isEmpty ? 'exNoStories' : 'exNoMatch')),
              ]);
            }
            final x = shown[i - 1];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('story-${x.id}'),
                onTap: () async { if (await widget.doors.story(context, x.id)) again(); },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(x.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text([x.author, if (x.at != null) shortDate(x.at!), if (!x.published) s.t('exDraft')].join(', '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    if (x.excerpt.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(plainWriting(x.excerpt), maxLines: 3, overflow: TextOverflow.ellipsis)),
                  ]),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// One story, with its likes and answers.
class StoryPage extends StatefulWidget {
  const StoryPage({super.key, required this.doors, required this.id});
  final ExploreDoors doors;
  final String id;
  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  /// The list this came from reads again when it is closed.
  bool _changed = false;
  ExploreDoors get doors => widget.doors;

  Future<void> _remove(Story x) async {
    final s = doors.state;
    if (!await askFirst(context, s, title: s.t('exRemoveStory'), text: s.t('exRemovePostAsk'), yes: s.t('exRemove'))) return;
    try {
      await doors.source.removeStory(x.id);
      if (mounted) { toast(context, s.t('exRemoved')); Navigator.pop(context, true); }
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return PopScope<bool>(
      canPop: !_changed,
      onPopInvokedWithResult: (gone, _) { if (!gone) Navigator.pop(context, true); },
      child: Scaffold(
      appBar: AppBar(title: Text(s.t('exStory'))),
      body: Loaded<Story?>(
        state: s,
        load: () => doors.source.story(widget.id),
        builder: (context, x, again) {
          if (x == null) return ListView(padding: const EdgeInsets.all(32), children: [Text(s.t('exStoryGone'), textAlign: TextAlign.center)]);
          final cover = x.coverBytes;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
            if (cover != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(cover, cacheWidth: 1000, fit: BoxFit.cover, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink()))),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.title, style: tt.headlineSmall),
                const SizedBox(height: 4),
                Text([x.author, if (x.at != null) shortDate(x.at!), if (!x.published) s.t('exDraft')].join(', '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ])),
              if (x.mine) ...[
                IconButton(key: const Key('story-edit'), tooltip: s.t('exEditStory'), icon: const Icon(Icons.edit_outlined), onPressed: () async {
                  if (await doors.write(context, x) && mounted) { setState(() => _changed = true); again(); }
                }),
                IconButton(key: const Key('story-remove'), tooltip: s.t('exRemoveStory'), icon: const Icon(Icons.delete_outline), onPressed: () => _remove(x)),
              ] else if (s.user != null) _ReportButton(doors: doors, what: ReportAbout(type: 'blog_post', id: x.id, label: x.title, link: '#post-${x.id}')),
            ]),
            const SizedBox(height: 14),
            SelectableText(plainWriting(x.body), style: tt.bodyLarge?.copyWith(height: 1.55)),
            const SizedBox(height: 10),
            if (s.user != null && x.published) Align(alignment: AlignmentDirectional.centerStart, child: _StoryLike(doors: doors, story: x)),
            if (x.published) _Answers(doors: doors, replies: x.replies, type: 'blog_comment', link: '#post-${x.id}', again: again, limit: 1000,
                send: s.user == null ? null : (t) => doors.source.replyToStory(x.id, t), remove: doors.source.removeStoryReply),
            if (s.user == null) Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton.tonal(onPressed: doors.onSignIn, child: Text(s.t('exSignInAnswer')))),
          ]);
        },
      ),
      ),
    );
  }
}

/// Writing a story: a title, a picture if there is one, the words, and whether everybody can read it.
class StoryForm extends StatefulWidget {
  const StoryForm({super.key, required this.doors, this.old});
  final ExploreDoors doors;
  final Story? old;
  @override
  State<StoryForm> createState() => _StoryFormState();
}

class _StoryFormState extends State<StoryForm> {
  late final _title = TextEditingController(text: widget.old?.title), _body = TextEditingController(text: widget.old?.body), _tags = TextEditingController(text: widget.old?.tags.join(', '));
  late String _cover = widget.old?.cover ?? '';
  late bool _public = widget.old?.published ?? true;
  bool _busy = false, _saved = false;
  String? _error;
  AppState get s => widget.doors.state;
  StoryDraft get _draft => StoryDraft(id: widget.old?.id ?? '', title: _title.text, body: _body.text, cover: _cover, tags: _tags.text, published: _public);
  bool get _dirty {
    final o = widget.old;
    return !_saved && (_title.text != (o?.title ?? '') || _body.text != (o?.body ?? '') || _tags.text != (o?.tags.join(', ') ?? '') || _cover != (o?.cover ?? '') || _public != (o?.published ?? true) && o != null);
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _body, _tags]) { c.addListener(_typed); }
  }

  /// Back asks first once something was written.
  void _typed() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    for (final c in [_title, _body, _tags]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final p = await pickCover();
      if (p == null || !mounted) return;
      final url = pictureUrl(p);
      setState(() { url.length > StoryDraft.maxCover ? _error = s.t('exCoverBig') : (_cover = url, _error = null); });
    } catch (_) {
      if (mounted) setState(() => _error = s.t('exCoverFail'));
    }
  }

  Future<void> _save() async {
    final d = _draft, wrong = d.problem;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    setState(() { _busy = true; _error = null; });
    try {
      await widget.doors.source.saveStory(d);
      if (!mounted) return;
      toast(context, s.t(d.published ? 'exPosted' : 'exDraftSaved'));
      setState(() => _saved = true);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  Future<void> _leave() async {
    if (await askFirst(context, s, title: s.t('exLeaveStory'), text: s.t('exLeaveStoryText'), yes: s.t('exLeaveNow')) && mounted) {
      setState(() => _saved = true);
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, picture = pictureBytes(_cover);
    return PopScope<bool>(
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (gone, _) { if (!gone && !_busy) _leave(); },
      child: Scaffold(
        appBar: AppBar(title: Text(s.t(widget.old == null ? 'exWriteStory' : 'exEditStory'))),
        body: SafeArea(
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(key: const Key('story-title'), controller: _title, enabled: !_busy, maxLength: 150, textCapitalization: TextCapitalization.sentences, textInputAction: TextInputAction.next, decoration: InputDecoration(labelText: s.t('soTitle'), counterText: '')),
            const SizedBox(height: 12),
            if (picture != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(picture, height: 160, cacheWidth: 900, fit: BoxFit.cover, gaplessPlayback: true, semanticLabel: s.t('exCover'), errorBuilder: (_, _, _) => const SizedBox.shrink()))),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(key: const Key('story-cover'), onPressed: _busy ? null : _pick, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(s.t(_cover.isEmpty ? 'exCover' : 'exCoverChange'))),
              if (_cover.isNotEmpty) TextButton(key: const Key('story-nocover'), onPressed: _busy ? null : () => setState(() => _cover = ''), child: Text(s.t('exCoverOff'))),
            ]),
            const SizedBox(height: 12),
            TextField(key: const Key('story-body'), controller: _body, enabled: !_busy, maxLength: 20000, minLines: 9, maxLines: null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('exYourStory'), alignLabelWithHint: true, helperText: s.t('exStoryHelp'), helperMaxLines: 3, counterText: '')),
            const SizedBox(height: 12),
            TextField(key: const Key('story-tags'), controller: _tags, enabled: !_busy, maxLength: 120, decoration: InputDecoration(labelText: s.t('exTags'), counterText: '')),
            SwitchListTile(key: const Key('story-public'), contentPadding: EdgeInsets.zero, value: _public, onChanged: _busy ? null : (v) => setState(() => _public = v), title: Text(s.t('exPublish')), subtitle: Text(s.t('exPublishOff'))),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('story-error'), style: TextStyle(color: cs.error)))),
            const SizedBox(height: 14),
            FilledButton.icon(key: const Key('story-save'), onPressed: _busy ? null : _save, icon: Icon(_public ? Icons.send : Icons.save_outlined), label: Text(s.t(_public ? 'exPostIt' : 'exSaveDraft'))),
          ])),
        ),
      ),
    );
  }
}

class _StoryLike extends StatefulWidget {
  const _StoryLike({required this.doors, required this.story});
  final ExploreDoors doors;
  final Story story;
  @override
  State<_StoryLike> createState() => _StoryLikeState();
}

class _StoryLikeState extends State<_StoryLike> {
  late bool _on = widget.story.liked;
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.doors.state, n = widget.story.likes + (_on == widget.story.liked ? 0 : _on ? 1 : -1);
    return Semantics(
      toggled: _on,
      child: TextButton.icon(
        key: const Key('story-like'),
        icon: Icon(_on ? Icons.favorite : Icons.favorite_border, size: 20),
        label: Text([s.t(_on ? 'exLiked' : 'exLike'), if (n > 0) '$n'].join(' ')),
        onPressed: () async {
          if (_busy) return;
          HapticFeedback.selectionClick();
          setState(() { _busy = true; _on = !_on; });
          try {
            await widget.doors.source.likeStory(widget.story.id, _on);
          } catch (e) {
            if (context.mounted) { setState(() => _on = !_on); toast(context, failText(s, e)); }
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        },
      ),
    );
  }
}
