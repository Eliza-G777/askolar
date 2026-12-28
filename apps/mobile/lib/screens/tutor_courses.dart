import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../share.dart';
import '../state.dart';
import '../tutor_courses.dart';
import 'tutors.dart' show canAsk, subjectLabel;

const _amber = Color(0xFF9A6A07), _green = Color(0xFF1F8A5B);
const _states = {'requested': 'tcAsked', 'invited': 'tcInvited', 'active': 'tcHave', 'declined': 'tcNoPlace', 'left': 'tcLeft', 'removed': 'tcEnded', 'stopped': 'tcStopped'};

Widget placeChip(AppState s, String status) =>
    SmallChip(s.t(_states[status] ?? 'tcNoPlace'), color: status == 'active' ? _green : status == 'invited' || status == 'requested' ? _amber : null);

/// What the course screens need from the app around them.
class CourseDoors {
  const CourseDoors({required this.openCourse, required this.openTutor, required this.openSite, required this.onSignIn, this.rules});
  /// Opens the lessons of a course the student has a place in.
  final void Function(CourseInfo c) openCourse;
  final void Function(String username) openTutor;
  final void Function(String route, String title) openSite;
  final VoidCallback onSignIn;
  final Future<String> Function()? rules;
}

/// The open courses of checked tutors, with search and subjects.
class TutorCoursesPage extends StatefulWidget {
  const TutorCoursesPage({super.key, required this.state, required this.market, required this.doors, this.tutor});
  final AppState state;
  final CourseMarket market;
  final CourseDoors doors;
  /// Only this tutor's courses.
  final String? tutor;
  @override
  State<TutorCoursesPage> createState() => _TutorCoursesPageState();
}

class _TutorCoursesPageState extends State<TutorCoursesPage> {
  late Future<List<TutorCourse>> _all = widget.market.courses(tutor: widget.tutor);
  String _q = '', _subject = '';
  AppState get _s => widget.state;

  Future<void> _reload() async {
    setState(() { _all = widget.market.courses(tutor: widget.tutor); });
    try { await _all; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('tuCourses')), actions: [
        if (canAsk(s.user)) TextButton.icon(key: const Key('my-places'), icon: const Icon(Icons.event_seat_outlined, size: 18), label: Text(s.t('tcMine')),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CoursePlacesPage(state: s, market: widget.market, doors: widget.doors)))),
      ]),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _reload,
          child: FutureBuilder<List<TutorCourse>>(
            future: _all,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return ListView(padding: const EdgeInsets.all(16), children: const [Loading()]);
              if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [LoadError(text: s.t('courseLoadError'), again: s.t('retry'), onRetry: _reload)]);
              final all = snap.data!, subjects = {for (final c in all) if (c.info.subject.isNotEmpty) c.info.subject}.toList()..sort();
              final shown = [for (final c in all) if (c.matches(_q.trim(), _subject)) c];
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                if (widget.market.isDemo) Align(alignment: AlignmentDirectional.centerStart, child: SmallChip(s.t('sample'), color: _amber)),
                Text(s.t('tcSub'), style: tt.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                if (all.length > 3 || _q.isNotEmpty) TextField(key: const Key('course-search'), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('tcSearch'), isDense: true), onChanged: (v) => setState(() => _q = v)),
                if (subjects.length > 1) Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Wrap(spacing: 8, runSpacing: 4, children: [for (final id in subjects) FilterChip(label: Text(subjectLabel(s, id)), selected: _subject == id, onSelected: (on) => setState(() => _subject = on ? id : ''))]),
                ),
                if (shown.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Text(s.t('tcNone'), textAlign: TextAlign.center)),
                for (final c in shown) TutorCourseCard(state: s, course: c, onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TutorCoursePage(state: s, market: widget.market, doors: widget.doors, id: c.id)));
                }),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class TutorCourseCard extends StatelessWidget {
  const TutorCourseCard({super.key, required this.state, required this.course, required this.onTap, this.trailing});
  final AppState state;
  final TutorCourse course;
  final VoidCallback onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final c = course, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, accent = Color(c.info.color);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('tc-${c.id}'),
        onTap: onTap,
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: accent),
          Expanded(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.info.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text([c.tutorName, if (c.info.subject.isNotEmpty) subjectLabel(state, c.info.subject), c.info.grade].where((x) => x.isNotEmpty).join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (c.info.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c.info.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.bodyMedium)),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(state.t('tcLectures').replaceFirst('{n}', '${c.lectures}'), style: tt.bodySmall),
                if (c.meets.isNotEmpty) Text(c.meets, style: tt.bodySmall),
                Text(c.price.isEmpty ? state.t('tcFree') : c.price, style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                ?trailing,
              ]),
            ]),
          )),
        ])),
      ),
    );
  }
}

/// One course before (and after) having a place: what it covers, who teaches it, and the one button that fits.
class TutorCoursePage extends StatefulWidget {
  const TutorCoursePage({super.key, required this.state, required this.market, required this.doors, required this.id});
  final AppState state;
  final CourseMarket market;
  final CourseDoors doors;
  final String id;
  @override
  State<TutorCoursePage> createState() => _TutorCoursePageState();
}

class _TutorCoursePageState extends State<TutorCoursePage> {
  late Future<(TutorCourseDetail?, List<Child>)> _data = _read();
  bool _busy = false;
  AppState get _s => widget.state;
  Profile? get _who => _s.user;

  Future<(TutorCourseDetail?, List<Child>)> _read() async {
    final c = widget.market.course(widget.id);
    var kids = const <Child>[];
    if (_who?.role == 'parent') {
      try { kids = await widget.market.children(); } catch (_) {}
    }
    return (await c, kids);
  }

  void _again() { if (mounted) setState(() { _data = _read(); _busy = false; }); }
  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(persist: false, content: Text(t)));

  Future<void> _ask(TutorCourseDetail d, {List<Child> kids = const [], bool invited = false}) async {
    final rules = await widget.doors.rules?.call() ?? defaultFamilyRules;
    if (!mounted) return;
    final status = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true,
        builder: (_) => _PlaceSheet(state: _s, market: widget.market, course: d.course, who: _who!, rules: rules, kids: kids, invited: invited));
    if (status == null || !mounted) return;
    final pay = status == 'active' && d.course.priceMinor > 0;
    _say(_s.t(pay ? 'caGotPlace' : status == 'active' ? 'tcWelcome' : 'tcSent'));
    _again();
    if (pay) _pay(d.course);
  }

  /// The website's page of the course says how to pay, and takes "I have paid".
  void _pay(TutorCourse c) => widget.doors.openSite('#tutor-course/${c.id}', _s.t('caPay'));

  Future<void> _end(String userId, String status, String question, String said) async {
    final sure = await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(question), actions: [
      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(_s.t('cancel'))),
      FilledButton(key: const Key('place-yes'), onPressed: () => Navigator.pop(c, true), child: Text(_s.t('tcYesEnd'))),
    ]));
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.market.setPlace(widget.id, userId, status);
      if (mounted) _say(said);
    } catch (e) {
      if (mounted) _say(e is ActionFailure ? e.message : _s.t('loadError'));
    }
    _again();
  }

  Future<void> _share(TutorCourse c) async {
    final url = shareUrlFor('${AppConfig.siteUrl}/#tutor-course/${c.id}');
    if (url == null) return;
    try { await _s.sharer.share('${c.info.title}\n$url'); } catch (_) { if (mounted) _say(_s.t('shareFailed')); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(TutorCourseDetail?, List<Child>)>(
        future: _data,
        builder: (context, snap) {
          final s = _s, d = snap.data?.$1, kids = snap.data?.$2 ?? const <Child>[];
          final waiting = snap.connectionState != ConnectionState.done;
          return Scaffold(
            appBar: AppBar(title: Text(d?.course.info.title ?? s.t('tuCourses'), maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
              if (d != null && shareUrlFor('${AppConfig.siteUrl}/#tutor-course/${d.course.id}') != null) IconButton(tooltip: s.t('shareLabel'), icon: const Icon(Icons.share_outlined), onPressed: () => _share(d.course)),
            ]),
            body: SafeArea(child: waiting && d == null ? ListView(padding: const EdgeInsets.all(16), children: const [Loading()])
                : snap.hasError ? LoadError(text: s.t('courseLoadError'), again: s.t('retry'), onRetry: _again)
                : d == null ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(s.t('tcGone'), textAlign: TextAlign.center)))
                : _body(context, d, kids)),
            bottomNavigationBar: d == null || waiting ? null : _action(d, kids),
          );
        },
      );

  Widget? _action(TutorCourseDetail d, List<Child> kids) {
    final s = _s, who = _who, own = who == null ? null : d.places[who.role == 'student' && widget.market.isDemo ? 'demo' : who.id];
    Widget big(String key, String text, IconData icon, VoidCallback on) => FilledButton.icon(key: Key(key), onPressed: _busy ? null : on, icon: Icon(icon), label: Text(text));
    Widget note(String key) => Text(s.t(key), textAlign: TextAlign.center);
    final now = d.course.instant, paid = d.course.priceMinor > 0;
    final free = [for (final k in kids) if (!{'active', if (!now) 'requested', 'removed'}.contains(d.places[k.id])) k];
    final payButton = TextButton.icon(key: const Key('tc-pay'), onPressed: () => _pay(d.course), icon: const Icon(Icons.payments_outlined), label: Text(s.t('caPay')));
    final me = who == null ? '' : widget.market.isDemo && who.role == 'student' ? 'demo' : who.id;
    final List<Widget> w;
    if (who == null) {
      w = [big('tc-login', s.t('tcSignIn'), Icons.login, () { Navigator.of(context).popUntil((r) => r.isFirst); widget.doors.onSignIn(); })];
    } else if (d.mine) {
      w = [big('tc-open', s.t('tcOpen'), Icons.menu_book, () => widget.doors.openSite('#course-${d.course.id}', d.course.info.title))];
    } else if (who.role == 'parent') {
      w = [if (kids.isEmpty) note('tcLinkFirst') else if (free.isNotEmpty) big('tc-ask', s.t(!now ? 'tcAskChild' : paid ? 'caBuyChild' : 'caJoinChild'), now ? Icons.add : Icons.send, () => _ask(d, kids: free)), if (paid && kids.any((k) => d.places[k.id] == 'active')) payButton];
    } else if (who.role != 'student') {
      w = [note('tcOnlyFamilies')];
    } else {
      w = switch (own) {
        'active' => [big('tc-open', s.t('tcOpen'), Icons.menu_book, () => widget.doors.openCourse(d.course.info)), if (paid) payButton, TextButton(key: const Key('tc-leave'), onPressed: _busy ? null : () => _end(me, 'left', s.t('tcLeaveAsk'), s.t('tcLeft')), child: Text(s.t('tcLeave')))],
        'requested' when !now => [note('tcAsked'), TextButton(key: const Key('tc-back'), onPressed: _busy ? null : () => _end(me, 'left', s.t('tcTakeBackAsk'), s.t('tcTakenBack')), child: Text(s.t('tcTakeBack')))],
        'invited' => [big('tc-ask', s.t('tcAccept'), Icons.check, () => _ask(d, invited: true)), TextButton(key: const Key('tc-no'), onPressed: _busy ? null : () => _end(me, 'declined', s.t('tcNoAsk'), s.t('tcNoSaid')), child: Text(s.t('tcNo')))],
        'removed' => [note('tcEndedNote')],
        'stopped' => [note('tcStoppedNote')],
        _ => [if (d.course.open) big('tc-ask', s.t(!now ? 'tcAsk' : paid ? 'caBuy' : 'caJoinNow'), now ? Icons.add : Icons.send, () => _ask(d))],
      };
    }
    if (w.isEmpty) return null;
    return SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: w)));
  }

  Widget _body(BuildContext context, TutorCourseDetail d, List<Child> kids) {
    final s = _s, c = d.course, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, accent = Color(c.info.color);
    Widget part(String title, List<Widget> children) => Padding(padding: const EdgeInsets.only(top: 18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 6), ...children]));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Container(height: 5, width: 60, margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4))),
      Text(c.info.title, style: tt.headlineSmall),
      const SizedBox(height: 4),
      InkWell(key: const Key('tc-tutor'), onTap: () => widget.doors.openTutor(c.tutorUsername), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [Icon(Icons.person_outline, size: 18, color: cs.primary), const SizedBox(width: 6), Flexible(child: Text(c.tutorName, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)))]))),
      Wrap(spacing: 8, runSpacing: 6, children: [
        if (c.info.subject.isNotEmpty) SmallChip(subjectLabel(s, c.info.subject), color: accent),
        if (c.info.grade.isNotEmpty) SmallChip(c.info.grade),
        SmallChip(s.t('tcLectures').replaceFirst('{n}', '${c.lectures}')),
        if (c.meets.isNotEmpty) SmallChip(c.meets, icon: Icons.schedule),
        SmallChip(c.price.isEmpty ? s.t('tcFree') : c.price, color: _green, icon: Icons.payments_outlined),
      ]),
      if (kids.any((k) => d.places.containsKey(k.id))) part(s.t('tcMyChildren'), [
        for (final k in kids) if (d.places[k.id] case final st?) ListTile(
          contentPadding: EdgeInsets.zero, title: Text(k.name), subtitle: Align(alignment: AlignmentDirectional.centerStart, child: placeChip(s, st)),
          trailing: const {'active', 'requested', 'invited'}.contains(st) ? TextButton(key: Key('tc-stop-${k.id}'), onPressed: _busy ? null : () => _end(k.id, 'stopped', s.t('tcStopAsk'), s.t('tcStoppedSaid')), child: Text(s.t('tcStop'))) : null,
        ),
      ]),
      if (c.info.description.isNotEmpty) part(s.t('tcAbout'), [Text(c.info.description)]),
      part(s.t('tcCovers'), [
        if (d.weeks.isEmpty) Text(s.t('noLessons')),
        for (final w in d.weeks) Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (w.title.isNotEmpty) Text(w.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: atNight(cs.brightness, accent))),
          if (w.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(w.summary, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
          for (final (title, minutes) in w.lectures) Padding(padding: const EdgeInsets.only(top: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.play_lesson_outlined, size: 18, color: cs.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text(title)),
            if (minutes > 0) Text(s.t('compMinutes').replaceFirst('{n}', '$minutes'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ])),
        ]))),
      ]),
      for (final (key, words) in const [('objectives', 'tcOutcomes'), ('grading', 'tcGrading'), ('textbook', 'tcMaterials'), ('office_hours', 'tcHours'), ('policies', 'tcPolicy')])
        if (d.syllabus[key] case final text?) part(s.t(words), [Text(text)]),
    ]);
  }
}

/// Asking for a place: for whom (a parent), a few words to the tutor, and the safety rules.
class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({required this.state, required this.market, required this.course, required this.who, required this.rules, required this.kids, required this.invited});
  final AppState state;
  final CourseMarket market;
  final TutorCourse course;
  final Profile who;
  final String rules;
  final List<Child> kids;
  final bool invited;
  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  final _note = TextEditingController();
  late String? _child = widget.kids.firstOrNull?.id;
  bool _agree = false, _busy = false;
  String _error = '';

  @override
  void dispose() { _note.dispose(); super.dispose(); }

  Future<void> _send() async {
    final s = widget.state;
    if (!_agree) return setState(() => _error = s.t('tuNeedAgree'));
    setState(() { _busy = true; _error = ''; });
    HapticFeedback.selectionClick();
    try {
      final st = await widget.market.ask(widget.who, widget.course.id, agree: true, note: _note.text.trim(), childId: _child);
      if (mounted) Navigator.pop(context, st);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('loadError'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme, now = widget.invited || widget.course.instant, title = widget.invited ? 'tcAccept' : !now ? 'tcAsk' : widget.course.priceMinor > 0 ? 'caBuy' : 'caJoinNow';
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.event_seat_outlined, title: s.t(title), subtitle: widget.course.info.title),
        if (now && widget.course.priceMinor > 0) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${widget.course.price}. ${s.t('caPayNext')}', style: const TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(height: 12),
        if (widget.kids.isNotEmpty) DropdownButtonFormField<String>(key: const Key('place-child'), initialValue: _child, isExpanded: true, decoration: InputDecoration(labelText: s.t('tcWhich')),
            items: [for (final k in widget.kids) DropdownMenuItem(value: k.id, child: Text(k.name))], onChanged: (v) => setState(() => _child = v)),
        if (!now) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(key: const Key('place-note'), controller: _note, maxLength: 500, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: s.t('tcNote'), counterText: ''))),
        const SizedBox(height: 10),
        Text(s.t(widget.kids.isEmpty ? 'tcSeesMe' : 'tcSeesChild'), style: tt.bodySmall),
        const SizedBox(height: 8),
        InfoBox(title: s.t('tuRules'), icon: Icons.shield_outlined, child: Text(widget.rules, style: tt.bodySmall)),
        CheckboxListTile(key: const Key('place-agree'), value: _agree, contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: Text(s.t('tuAgree')), onChanged: (v) => setState(() => _agree = v ?? false)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
        FilledButton(key: const Key('place-send'), onPressed: _busy ? null : _send, child: Text(s.t(widget.invited ? 'tcJoin' : title))),
      ]),
    );
  }
}

/// A student's places in tutor courses, or a parent's children's.
class CoursePlacesPage extends StatefulWidget {
  const CoursePlacesPage({super.key, required this.state, required this.market, required this.doors});
  final AppState state;
  final CourseMarket market;
  final CourseDoors doors;
  @override
  State<CoursePlacesPage> createState() => _CoursePlacesPageState();
}

class _CoursePlacesPageState extends State<CoursePlacesPage> {
  late Future<List<CoursePlace>> _places = _read();
  Future<List<CoursePlace>> _read() async => widget.state.user == null ? const [] : await widget.market.places(widget.state.user!);
  Future<void> _reload() async {
    setState(() { _places = _read(); });
    try { await _places; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, parent = s.user?.role == 'parent';
    return Scaffold(
      appBar: AppBar(title: Text(s.t(parent ? 'tcMyChildren' : 'tcMine'))),
      body: SafeArea(child: RefreshIndicator(onRefresh: _reload, child: FutureBuilder<List<CoursePlace>>(
        future: _places,
        builder: (context, snap) {
          final list = snap.data ?? const <CoursePlace>[];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            if (snap.connectionState != ConnectionState.done) const Loading()
            else if (snap.hasError) LoadError(text: s.t('courseLoadError'), again: s.t('retry'), onRetry: _reload)
            else if (list.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Text(s.t('tcNoPlaces'), textAlign: TextAlign.center)),
            for (final p in [...list.where((p) => p.waiting), ...list.where((p) => !p.waiting)]) TutorCourseCard(
              state: s, course: p.course,
              trailing: Wrap(spacing: 8, runSpacing: 4, children: [if (parent && p.student.isNotEmpty) SmallChip(p.student), placeChip(s, p.status), if (p.status == 'active' && p.course.lectures > 0) SmallChip('${p.done} / ${p.course.lectures}', icon: Icons.check)]),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TutorCoursePage(state: s, market: widget.market, doors: widget.doors, id: p.course.id)));
                if (mounted) await _reload();
              },
            ),
          ]);
        },
      ))),
    );
  }
}
