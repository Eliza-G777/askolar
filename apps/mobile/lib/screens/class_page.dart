part of 'school_office.dart';

// ---------------------------------------------------------------- a class
/// What the class pages need.
class ClassDoors {
  const ClassDoors({required this.state, required this.source, required this.openLink, required this.report, this.changed});
  final AppState state;
  final Classroom source;
  /// The challenges and the leaderboard.
  ClassPlay get play => classPlay();
  final void Function(String link) openLink;
  /// Tells the school's teachers about a comment.
  final void Function(BuildContext context, ClassComment c, {String author, VoidCallback? onBlocked}) report;
  /// Told when a class was made, changed or left, so lists of classes read again.
  final VoidCallback? changed;

  Future<void> open(BuildContext c, String id) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => ClassPage(doors: this, id: id)));

  /// A new class, or changes to one. The id once it is saved.
  Future<String?> edit(BuildContext context, ClassRoom? c) async {
    final s = state;
    List<({String id, String name})> subjects;
    try { subjects = await source.subjects(); } catch (_) { subjects = const []; }
    if (!context.mounted) return null;
    String? id;
    final name = TextEditingController(text: c?.name ?? ''), about = TextEditingController(text: c?.about ?? '');
    var subject = c?.subject ?? '', grade = c?.grade ?? '', archived = c?.archived ?? false;
    // a new class takes its grade from its name until one is picked
    var graded = c != null;
    final ok = await _form(context, _Form(
      state: s,
      title: s.t(c == null ? 'clNew' : 'clEdit'),
      fields: (context, set) => [
        TextField(key: const Key('f-clName'), controller: name, maxLength: 80, textCapitalization: TextCapitalization.sentences,
            onChanged: (v) { final g = RegExp(r'\b(9|1[0-2])\b').firstMatch(v)?[1]; if (!graded && g != null && grade != 'Grade $g') set(() => grade = 'Grade $g'); },
            decoration: InputDecoration(labelText: s.t('clName'), helperText: s.t('clNameHint'), helperMaxLines: 3, counterText: '')),
        if (subjects.isNotEmpty) DropdownButtonFormField<String>(key: const Key('f-clSubject'), initialValue: subjects.any((x) => x.id == subject) ? subject : '', isExpanded: true, decoration: InputDecoration(labelText: s.t('clSubject')),
            items: [DropdownMenuItem(value: '', child: Text(s.t('clGeneral'))), for (final x in subjects) DropdownMenuItem(value: x.id, child: Text(_subjectName(s, x.id, x.name)))], onChanged: (v) => set(() => subject = v ?? '')),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final g in ['', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', if (!const {'', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'}.contains(c?.grade ?? '')) c!.grade])
            ChoiceChip(key: Key('grade-$g'), label: Text(g.isEmpty ? s.t('clAnyGrade') : _gradeName(s, g)), selected: grade == g, onSelected: (_) => set(() { grade = g; graded = true; })),
        ]),
        _field(s, 'clAbout', about, max: 400, lines: 2),
        if (c != null) SwitchListTile(key: const Key('f-clArchived'), contentPadding: EdgeInsets.zero, value: archived, onChanged: (v) => set(() => archived = v), title: Text(s.t('clArchived')), subtitle: Text(s.t('clArchivedHint'))),
      ],
      check: () => name.text.trim().isEmpty ? 'soNeedName' : null,
      save: () async => id = await source.saveClass(ClassRoom(id: c?.id ?? '', name: name.text, subject: subject, grade: grade, about: about.text, archived: archived)),
    ));
    if (ok) changed?.call();
    return ok ? id : null;
  }
}

String _gradeName(AppState s, String g) { final n = RegExp(r'\d+').firstMatch(g)?[0]; return n == null ? g : '${s.t('grade')} $n'; }
String _subjectName(AppState s, String id, [String name = '']) => const {'physics', 'chemistry', 'biology', 'math'}.contains(id) ? s.t('subj_$id') : subjectNames[id] ?? (name.isEmpty ? id : name);
IconData _workIcon(String kind) => switch (kind) {
      'course' => Icons.menu_book_outlined, 'lab' => Icons.science_outlined, 'exam' => Icons.quiz_outlined, 'assignment' => Icons.assignment_outlined, 'material' => Icons.description_outlined, _ => Icons.campaign_outlined,
    };

/// One class, for its students and its teachers: what was posted, the work, and the people.
class ClassPage extends StatefulWidget {
  const ClassPage({super.key, required this.doors, required this.id});
  final ClassDoors doors;
  final String id;
  @override
  State<ClassPage> createState() => _ClassPageState();
}

class _ClassPageState extends State<ClassPage> {
  AppState get s => widget.doors.state;
  Classroom get _src => widget.doors.source;

  Future<bool> _announce(ClassRoom c) {
    final text = TextEditingController();
    return _form(context, _Form(
      state: s, title: s.t('clAnnounce'),
      fields: (context, set) => [_field(s, 'clAnnounceText', text, max: 4000, lines: 4)],
      check: () => text.text.trim().isEmpty ? 'clNeedText' : null,
      save: () => _src.post(c.id, ClassPost(body: text.text)),
    ));
  }

  Future<bool> _work(ClassRoom c) {
    final title = TextEditingController(), body = TextEditingController(), link = TextEditingController();
    var kind = 'material', ref = '';
    DateTime? due;
    List<WorkChoice>? list = const [];
    return _form(context, _Form(
      state: s, title: s.t('clAddWork'),
      fields: (context, set) => [
        DropdownButtonFormField<String>(key: const Key('f-clKind'), initialValue: kind, isExpanded: true, decoration: InputDecoration(labelText: s.t('clKind')),
            items: [for (final k in workKinds) DropdownMenuItem(value: k, child: Text(s.t('clKind_$k')))],
            onChanged: (v) {
              set(() { kind = v ?? kind; ref = ''; list = kind == 'material' ? const [] : null; });
              if (kind == 'material') return;
              final asked = kind;
              _src.choices(asked).catchError((_) => <WorkChoice>[]).then((x) { if (context.mounted && kind == asked) set(() => list = x); });
            }),
        if (kind == 'material') ...[_field(s, 'gbTitle', title, max: 120), _field(s, 'clLink', link, max: 500, type: TextInputType.url, hint: 'https://…')]
        else if (list == null) const LinearProgressIndicator()
        else if (list!.isEmpty) Text(s.t('clNothingToPick'), key: const Key('nothing-to-pick'))
        else DropdownButtonFormField<String>(key: ValueKey('f-clPick-$kind'), initialValue: ref.isEmpty ? null : ref, isExpanded: true, decoration: InputDecoration(labelText: s.t('clPick')),
            items: [for (final x in list!) DropdownMenuItem(value: x.id, child: Text([x.title, if (x.note.isNotEmpty) '(${x.note == 'draft' ? s.t('exDraft') : x.note})'].join(' '), overflow: TextOverflow.ellipsis))], onChanged: (v) => set(() => ref = v ?? '')),
        _field(s, 'clInstructions', body, max: 4000, lines: 3),
        _dayButton(context, s, 'clDue', due, (d) => set(() => due = d)),
      ],
      check: () => kind == 'material'
          ? (title.text.trim().isEmpty ? 'gbNeedTitle' : link.text.trim().isNotEmpty && !link.text.trim().toLowerCase().startsWith('https://') ? 'clNeedHttps' : null)
          : ref.isEmpty ? 'clNeedPick' : null,
      save: () => _src.post(c.id, ClassPost(kind: kind, title: kind == 'material' ? title.text : list!.firstWhere((x) => x.id == ref).title, body: body.text, ref: ref, link: kind == 'material' ? link.text : '', due: due)),
    ));
  }

  Future<void> _menu(ClassRoom c, String what, Future<void> Function() again) async {
    if (what == 'edit') {
      if (await widget.doors.edit(context, c) != null) again();
      return;
    }
    if (!await askFirst(context, s, title: s.t('clNewCode'), text: s.t('clNewCodeAsk'), yes: s.t('clNewCode')) || !mounted) return;
    await _do(context, s, () => _src.newCode(c.id), done: 'clCodeMade', again: again);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 5,
        child: Loaded<ClassRoom?>(
          state: s,
          load: () => _src.room(widget.id),
          frame: (body) => Scaffold(appBar: AppBar(title: Text(s.t('gbClass'))), body: body),
          builder: (context, c, again) {
            if (c == null) return Scaffold(appBar: AppBar(title: Text(s.t('gbClass'))), body: ListView(padding: _pad, children: [EmptyNote(s.t('clGone'))]));
            final staff = c.runBy(s.user), work = [for (final p in c.posts) if (p.isWork) p];
            return Scaffold(
              appBar: AppBar(
                title: Text(c.name),
                actions: [
                  if (staff) PopupMenuButton<String>(key: const Key('class-menu'), onSelected: (v) => _menu(c, v, again), itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(s.t('clEdit'))), PopupMenuItem(value: 'code', child: Text(s.t('clNewCode'))),
                  ]),
                ],
                bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: s.t('clPosts')), Tab(text: s.t('clWork')), Tab(key: const Key('tab-challenges'), text: s.t('cpTitle')), Tab(text: s.t('clPeople')), Tab(key: const Key('tab-leaders'), text: s.t('cpLeaders'))]),
              ),
              body: TabBarView(children: [
                _list(again, 'posts', [
                  if (staff && c.code.isNotEmpty) _CodeCard(state: s, room: c),
                  if (staff) _add(s, 'clAnnounce', () async { if (await _announce(c)) again(); }),
                  if (c.posts.isEmpty) EmptyNote(s.t('clNoPosts')),
                  for (final p in c.posts) _PostTile(page: this, room: c, post: p, staff: staff, again: again),
                ]),
                _list(again, 'work', [
                  if (staff) _add(s, 'clAddWork', () async { if (await _work(c)) again(); }),
                  if (work.isEmpty) EmptyNote(s.t('clNoWork')),
                  for (final p in work) _PostTile(page: this, room: c, post: p, staff: staff, again: again),
                ]),
                _Challenges(page: this, room: c, staff: staff),
                _list(again, 'people', _people(c, staff, again)),
                _Leaders(page: this, room: c, staff: staff),
              ]),
            );
          },
        ),
      );

  Widget _list(Future<void> Function() again, String key, List<Widget> children) => RefreshIndicator(onRefresh: again, child: ListView(key: PageStorageKey('class-$key'), padding: _pad, children: children));

  List<Widget> _people(ClassRoom c, bool staff, Future<void> Function() again) {
    final teachers = [for (final p in c.people) if (p.teacher) p], kids = [for (final p in c.people) if (!p.teacher) p];
    return [
      portalHeading(context, s.t('peopleTeachers')),
      for (final p in teachers) ListTile(leading: const Icon(Icons.person_outline), title: Text(p.name)),
      if (teachers.isEmpty) EmptyNote(s.t('soNobody')),
      portalHeading(context, '${s.t('teachStudents')} (${kids.length})'),
      if (kids.isEmpty) EmptyNote(staff ? s.t('gbNoStudents') : s.t('soNobody')),
      for (final p in kids)
        ListTile(
          key: Key('member-${p.id}'),
          leading: const Icon(Icons.face_outlined),
          title: Text(c.nameOf(p.id, s.user)),
          subtitle: !staff ? null : Text([if (p.username.isNotEmpty) '@${p.username}', if (p.grade.isNotEmpty) _gradeName(s, p.grade)].join(' · ')),
          trailing: !staff ? null : IconButton(
            key: Key('remove-${p.id}'), tooltip: s.t('clRemove'), icon: const Icon(Icons.person_remove_outlined),
            onPressed: () async {
              if (await askFirst(context, s, title: p.name, text: s.t('clRemoveAsk'), yes: s.t('clRemove')) && mounted) await _do(context, s, () => _src.removePerson(c.id, p.id), done: 'clRemoved', again: again);
            }),
        ),
      if (c.people.any((p) => !p.teacher && (p.id == s.user?.id || (!AppConfig.live && s.user?.role == 'student' && p.id == 'p3')))) Padding(
        padding: const EdgeInsets.only(top: 18),
        child: OutlinedButton(
          key: const Key('class-leave'),
          onPressed: () async {
            if (!await askFirst(context, s, title: c.name, text: s.t('clLeaveAsk'), yes: s.t('clLeave')) || !mounted) return;
            final nav = Navigator.of(context);
            if (await _do(context, s, () => _src.leave(c.id), done: 'clLeft')) { widget.doors.changed?.call(); nav.pop(); }
          },
          child: Text(s.t('clLeave')),
        ),
      ),
    ];
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.state, required this.room});
  final AppState state;
  final ClassRoom room;
  @override
  Widget build(BuildContext context) {
    final s = state, tt = Theme.of(context).textTheme, link = shareUrlFor('${AppConfig.siteUrl}/#join-${room.code}');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('clCodeHow')),
          SelectableText(room.code, key: const Key('class-code'), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (link != null) Builder(builder: (at) => FilledButton.tonalIcon(
                key: const Key('class-share'), icon: const Icon(Icons.ios_share), label: Text(s.t('shareLabel')),
                onPressed: () {
                  final box = at.findRenderObject() as RenderBox?;
                  s.sharer.share('${room.name}\n${s.t('classCode')}: ${room.code}\n$link', subject: room.name, origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
                })),
            OutlinedButton.icon(key: const Key('class-copy'), icon: const Icon(Icons.copy), label: Text(s.t('clCopy')),
                onPressed: () async { await Clipboard.setData(ClipboardData(text: room.code)); if (context.mounted) toast(context, s.t('copied')); }),
          ]),
        ]),
      ),
    );
  }
}

class _PostTile extends StatefulWidget {
  const _PostTile({required this.page, required this.room, required this.post, required this.staff, required this.again});
  final _ClassPageState page;
  final ClassRoom room;
  final ClassPost post;
  final bool staff;
  final Future<void> Function() again;
  @override
  State<_PostTile> createState() => _PostTileState();
}

class _PostTileState extends State<_PostTile> {
  late final _mine = _s.user?.role == 'student' && !AppConfig.live ? 'p3' : _s.user?.id ?? '';
  late bool _liked = widget.room.likes[widget.post.id]?.contains(_mine) ?? false;
  late final _others = {...?widget.room.likes[widget.post.id]}..remove(_mine);
  AppState get _s => widget.page.s;

  Future<void> _like() async {
    setState(() => _liked = !_liked);
    HapticFeedback.selectionClick();
    try {
      await widget.page._src.like(widget.post.id, _liked);
    } catch (e) {
      if (mounted) { setState(() => _liked = !_liked); toast(context, failText(_s, e)); }
    }
  }

  Future<void> _open() async {
    final to = widget.post.opens;
    if (!to.startsWith('https://')) return widget.page.widget.doors.openLink(to);
    // an address of our own opens in the app; another site opens in the phone's browser
    final u = Uri.tryParse(to), own = Uri.parse(AppConfig.siteUrl).host;
    if (u == null) return;
    if (u.host == own) return widget.page.widget.doors.openLink(to);
    try { await launchUrl(u, mode: LaunchMode.externalApplication); } catch (_) { if (mounted) toast(context, _s.t('linkUnknown')); }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, p = widget.post, c = widget.room, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final said = [for (final x in c.comments) if (x.post == p.id) x], likes = _others.length + (_liked ? 1 : 0);
    return Card(
      key: Key('post-${p.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2, right: 12), child: Icon(_workIcon(p.kind), color: cs.primary)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.isWork ? p.title : c.nameOf(p.author, s.user, unknown: s.t('clTeacher')), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text([if (p.isWork) s.t('clKind_${p.kind}'), if (p.at != null) shortDate(p.at!.toLocal())].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (p.due != null) Text('${s.t('clDue')}: ${shortDate(p.due!)}', style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
            ])),
            if (widget.staff) IconButton(
              key: Key('delete-${p.id}'), tooltip: s.t('soDelete'), icon: Icon(Icons.delete_outline, color: cs.onSurfaceVariant),
              onPressed: () async {
                if (await askFirst(context, s, title: s.t('soDelete'), text: s.t('clDeletePostAsk'), yes: s.t('soDelete')) && context.mounted) await _do(context, s, () => widget.page._src.removePost(p.id), done: 'clDeleted', again: widget.again);
              }),
          ]),
          if (p.body.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(0, 8, 10, 0), child: Text(plainWriting(p.body))),
          if (p.opens.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: FilledButton.tonal(key: Key('open-${p.id}'), onPressed: _open, child: Text(s.t('soOpen')))),
          Wrap(children: [
            TextButton.icon(key: Key('like-${p.id}'), onPressed: _like, icon: Icon(_liked ? Icons.favorite : Icons.favorite_border), label: Text(likes == 0 ? s.t('exLike') : '${s.t('exLike')} · $likes')),
            TextButton.icon(
              key: Key('comments-${p.id}'), icon: const Icon(Icons.chat_bubble_outline), label: Text(said.isEmpty ? s.t('clComment') : '${s.t('clComments')} · ${said.length}'),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ClassCommentsPage(doors: widget.page.widget.doors, classId: c.id, postId: p.id)));
                widget.again();
              }),
          ]),
        ]),
      ),
    );
  }
}

/// The comments under one post, and a box for one's own.
class ClassCommentsPage extends StatefulWidget {
  const ClassCommentsPage({super.key, required this.doors, required this.classId, required this.postId});
  final ClassDoors doors;
  final String classId, postId;
  @override
  State<ClassCommentsPage> createState() => _ClassCommentsPageState();
}

class _ClassCommentsPageState extends State<ClassCommentsPage> {
  final _text = TextEditingController();
  bool _busy = false;
  AppState get s => widget.doors.state;

  @override
  void dispose() { _text.dispose(); super.dispose(); }

  Future<void> _send(Future<void> Function() again) async {
    if (_text.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.doors.source.comment(widget.postId, _text.text);
      _text.clear();
      await again();
    } catch (e) {
      if (mounted) toast(context, failText(s, e));   // what was typed stays in the box
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(s.t('clComments'))),
        body: Loaded<ClassRoom?>(
          state: s,
          load: () => widget.doors.source.room(widget.classId),
          builder: (context, c, again) {
            final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, p = c?.posts.where((p) => p.id == widget.postId).firstOrNull;
            if (c == null || p == null) return ListView(padding: _pad, children: [EmptyNote(s.t('clGone'))]);
            final staff = c.runBy(s.user), me = s.user?.role == 'student' && !AppConfig.live ? 'p3' : s.user?.id, said = [for (final x in c.comments) if (x.post == p.id) x];
            return ListView(padding: _pad, children: [
              Text(p.isWork ? p.title : plainWriting(p.body), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              if (said.isEmpty) EmptyNote(s.t('clNoComments')),
              for (final x in said)
                Padding(
                  key: Key('said-${x.id}'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text([c.nameOf(x.author, s.user, unknown: s.t('clSomeone')), if (x.at != null) shortDate(x.at!.toLocal())].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(x.body),
                    ])),
                    if (x.author != me) IconButton(key: Key('flag-${x.id}'), tooltip: s.t('exReport'), icon: const Icon(Icons.flag_outlined, size: 20), onPressed: () => widget.doors.report(context, x, author: staff ? '' : c.nameOf(x.author, s.user), onBlocked: again)),
                    if (staff || x.author == me) IconButton(
                      key: Key('unsay-${x.id}'), tooltip: s.t('soDelete'), icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () async { if (await askFirst(context, s, title: s.t('soDelete'), text: s.t('clDeleteCommentAsk'), yes: s.t('soDelete')) && context.mounted) await _do(context, s, () => widget.doors.source.removeComment(x.id), done: 'clDeleted', again: again); }),
                  ]),
                ),
              const SizedBox(height: 6),
              TextField(key: const Key('comment-text'), controller: _text, minLines: 1, maxLines: 5, maxLength: 2000, textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: s.t('clComment'), helperText: s.t('exNoContacts'), helperMaxLines: 3, counterText: '')),
              const SizedBox(height: 8),
              FilledButton(key: const Key('comment-send'), onPressed: _busy ? null : () => _send(again), child: Text(s.t('send'))),
            ]);
          },
        ),
      );
}
