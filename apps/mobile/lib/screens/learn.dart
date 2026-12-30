import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../theme.dart';
import '../config.dart';
import '../models.dart';
import '../outbox.dart';
import '../services.dart';
import '../sims.dart';
import '../state.dart';
import 'exams.dart';
import 'lecture_notes.dart';
import 'lab_result.dart';
import 'labs.dart';
import 'photos.dart';
import 'course.dart';
import 'waiting.dart';
import 'writing.dart';
import 'sessions.dart' show clockTime;
import 'school_office.dart' show TestMarks;

/// Opens a page of the Supademy website in the phone's browser (for example to hand in work).
Future<bool> openWebsite(String path) => launchUrl(Uri.parse('${AppConfig.siteUrl}/$path'), mode: LaunchMode.externalApplication);

String dueText(AppState s, DateTime? due, DateTime now) {
  if (due == null) return s.t('noDue');
  final d = daysUntil(due, now);
  if (d < 0) return s.t('overdueBy').replaceAll('{n}', '${-d}');
  if (d == 0) return s.t('dueToday');
  if (d == 1) return s.t('dueTomorrow');
  return s.t('dueIn').replaceAll('{n}', '$d');
}

enum _View { todo, marked, lectures, calendar, attendance, reports, exams, classes, courses }

/// The names of the Learn views a link may ask for (the route table lists the same names).
List<String> get learnViewNames => [for (final v in _View.values) v.name];

/// A link asks the Learn tab to show one of its views (`exams`, `calendar`, ...). Each request is a new object, so asking twice for the same view still counts.
class ViewRequest {
  ViewRequest(this.view, {this.course, this.courseId, this.lessonId, this.otherwise, this.joinCode});
  final String view;
  /// A class link: asks to join the class with this code.
  final String? joinCode;
  /// Opens this course on top of the view.
  final CourseInfo? course;
  /// A link names only the course (and perhaps one lesson of it). It opens here when it is one of the person's own courses, else [otherwise] runs.
  final String? courseId, lessonId;
  final VoidCallback? otherwise;
}

/// The native Learn tab: a student's classes, what is waiting to be done, and marks. Everything is read with the person's own login.
class LearnTab extends StatefulWidget {
  const LearnTab({super.key, required this.state, required this.live, required this.demo, this.now, this.onLogin, this.requests, this.booksTab, this.onWaiting, this.openSite, this.fees, this.loadSims, this.openClass, this.ownPlace});
  /// Opens one of my classes.
  final void Function(String id)? openClass;
  /// Where a person who is not a student does their own work.
  final VoidCallback? ownPlace;
  final AppState state;
  /// Used when the app is connected and a student is signed in.
  final SchoolWorkSource live;
  /// Used when the app is not connected, so the screens still show something real-looking (always labelled).
  final SchoolWorkSource demo;
  final DateTime? now;
  final VoidCallback? onLogin;
  final ValueListenable<ViewRequest?>? requests;

  /// The Books screen, Learn's last top tab.
  final Widget? booksTab;

  /// Told how many pieces of work are waiting, so the bottom bar can show a badge on Learn.
  final ValueChanged<int>? onWaiting;
  /// The "fees to pay" card, shown above the classes (nothing shows when nothing is owed).
  final Widget? fees;
  /// Opens a website page inside the app, for what a course keeps there.
  final void Function(String route, String title)? openSite;
  /// Where the lab catalogue comes from; the app's own bundled copy unless a test says otherwise.
  final Future<String> Function()? loadSims;
  @override
  State<LearnTab> createState() => _LearnTabState();
}

/// The top tabs of Learn.
enum LearnTop { today, classes, exams, books }

const _todayViews = [_View.todo, _View.marked, _View.lectures, _View.calendar];
const _classViews = [_View.classes, _View.courses, _View.attendance, _View.reports];
const _examViews = [_View.exams];

/// Which top tab shows a view.
LearnTop _topOf(_View v) => _todayViews.contains(v) ? LearnTop.today : _classViews.contains(v) ? LearnTop.classes : LearnTop.exams;

class _LearnTabState extends State<LearnTab> with SingleTickerProviderStateMixin {
  Future<SchoolWork>? _load;
  bool _isDemo = false;
  // Each of the first two top tabs remembers its own chip.
  _View _vToday = _View.todo, _vClasses = _View.classes;
  late final TabController _tc = TabController(length: LearnTop.values.length, vsync: this);
  String? _forUser;

  void _setView(_View v) {
    if (_classViews.contains(v)) { _vClasses = v; } else if (_todayViews.contains(v)) { _vToday = v; }
  }

  AppState get s => widget.state;
  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.requests?.addListener(_onRequest);
    _delivered = widget.state.outbox.delivered;
    widget.state.outbox.addListener(_onOutbox);
  }

  int _delivered = 0;

  /// Something kept on the phone has reached the server: read the work again.
  void _onOutbox() {
    if (!mounted || widget.state.outbox.delivered == _delivered) return;
    _delivered = widget.state.outbox.delivered;
    if (_load != null) _refresh();
  }

  void _onRequest() {
    final r = widget.requests?.value;
    if (r == null) return;
    if (r.joinCode case final code?) { _joinDialog(code); return; }
    if (r.course case final c?) { _openCourse(c); return; }
    if (r.courseId != null) { _openLinked(r); return; }
    if (r.view == 'books') { _tc.index = LearnTop.books.index; return; }
    for (final v in _View.values) {
      if (v.name == r.view) { setState(() => _setView(v)); _tc.index = _topOf(v).index; return; }
    }
  }

  /// Loads the work, and tells the bottom bar how many pieces are waiting.
  Future<SchoolWork> _track(Future<SchoolWork> f) => f.then((w) {
        widget.onWaiting?.call(w.todo(_now).length);
        _st.outbox.flush();   // the read worked, so what waits may go now
        _st.shelf.flush(_source.setLessonDone);
        return w;
      });

  /// Work out which source applies to the current person, and (re)load when they change.
  void _plan() {
    final u = s.user;
    final key = u?.id ?? (AppConfig.live ? 'none' : 'demo');
    if (key == _forUser) return;
    _forUser = key;
    if (!AppConfig.live) {
      _isDemo = true;
      _load = _track(widget.demo.load(u ?? demoVisitor));
    } else if (u != null && u.role == 'student') {
      _isDemo = false;
      _load = _track(widget.live.load(u));
    } else {
      _load = null;
    }
  }

  AppState get _st => widget.state;
  Profile get _who => s.user ?? demoVisitor;
  SchoolWorkSource get _source => _isDemo ? widget.demo : widget.live;

  String _failText(Object e) {
    if (e is NewerOnServer) return _st.t('unsentNewer');
    final m = e is ActionFailure ? e.message : _st.t('loadError');
    return switch (m) { 'photosOff' || 'photoMax' || 'photoGone' || 'photoOffline' || 'unsentNoRoom' => _st.t(m), _ => refusalText(_st, m) };
  }

  void _openExam(ExamInfo e) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamPage(state: s, source: _source, exam: e, onFinished: _refresh)));

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  final _code = TextEditingController();

  @override
  void dispose() {
    widget.requests?.removeListener(_onRequest);
    widget.state.outbox.removeListener(_onOutbox);
    _tc.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _joinDialog([String code = '']) async {
    final c = _code..text = code;
    String? error;
    bool busy = false;
    await showDialog<void>(
      context: context,
      builder: (dctx) => StatefulBuilder(
        builder: (dctx, setD) => AlertDialog(
          title: Text(_st.t('joinClass')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (code.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_st.t('joinFromLink'))),
            TextField(key: const Key('join-code'), controller: c, autofocus: code.isEmpty, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(labelText: _st.t('classCode'), errorText: error)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx), child: Text(_st.t('cancel'))),
            FilledButton(
              onPressed: busy ? null : () async {
                if (c.text.trim().isEmpty) { setD(() => error = _st.t('needCode')); return; }
                setD(() { busy = true; error = null; });
                try {
                  final info = await _source.joinClass(c.text);
                  if (dctx.mounted) Navigator.pop(dctx);
                  if (mounted) { _toast('${_st.t('joined')}: ${info.name}'); await _refresh(); setState(() { _vClasses = _View.classes; _tc.index = LearnTop.classes.index; }); }
                } catch (e) {
                  setD(() { busy = false; error = _failText(e); });
                }
              },
              child: Text(_st.t('join')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    _forUser = null;
    setState(_plan);
    try { await _load; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([s, s.outbox]),
      builder: (context, _) {
        _plan();
        final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
        final u = s.user;
        // The first three tabs need the person's own work: a sign-in prompt, a note for teachers, or the work itself.
        Widget? gate;
        if (AppConfig.live && u == null) {
          gate = _Prompt(icon: Icons.lock_outline, text: s.t('signInToSee'), button: s.t('signIn'), onTap: widget.onLogin);
        } else if (AppConfig.live && u != null && u.role != 'student') {
          gate = _Prompt(icon: Icons.school_outlined, text: s.t('teacherNote'), button: s.t('openSite'), onTap: () => widget.ownPlace == null ? Navigator.of(context).maybePop() : widget.ownPlace!());
        }
        Widget group(List<_View> g, _View cur) => gate ?? FutureBuilder<SchoolWork>(
              future: _load,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Loading();
                if (snap.hasError || snap.data == null) {
                  final sorry = _Prompt(icon: Icons.cloud_off_outlined, text: s.t('loadError'), button: s.t('retry'), onTap: _refresh), kept = s.shelf.courses;
                  if (kept.isEmpty) return sorry;
                  return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                    SizedBox(height: 260, child: sorry),
                    Text(s.t('keptCourses'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    for (final c in kept) CourseCard(state: s, course: c, onTap: () => _openCourse(c)),
                  ]);
                }
                return _content(context, snap.data!, cs, tt, g, cur);
              },
            );
        // Four short names that always fit side by side; joining a class is a button on the Classes tab, and every list pulls down to reload.
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: .07), borderRadius: BorderRadius.circular(LookShape.of(context).control)),
            child: TabBar(
              controller: _tc,
              onTap: (_) => HapticFeedback.selectionClick(),
              labelPadding: const EdgeInsets.symmetric(horizontal: 2),
              indicator: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(LookShape.of(context).control - 3), boxShadow: const [BoxShadow(color: Color(0x1F16224A), blurRadius: 5, offset: Offset(0, 1))]),
              tabs: [for (final t in LearnTop.values) Tab(height: 44, text: s.t(switch (t) { LearnTop.today => 'learnToday', LearnTop.classes => 'classes', LearnTop.exams => 'exams', LearnTop.books => 'books' }))],
            ),
          ),
          if (_isDemo && !AppConfig.live)
            AnimatedBuilder(
              animation: _tc,
              builder: (_, _) => _tc.index > LearnTop.exams.index
                  ? const SizedBox.shrink()
                  : Container(
                      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: cs.secondary.withValues(alpha: .2), borderRadius: BorderRadius.circular(12)),
                      child: Text(s.t('demoNote'), style: tt.bodySmall),
                    ),
            ),
          Expanded(
            child: AnimatedBuilder(
              animation: _tc,
              builder: (_, _) => IndexedStack(index: _tc.index, children: [
                group(_todayViews, _vToday),
                group(_classViews, _vClasses),
                group(_examViews, _View.exams),
                widget.booksTab ?? const SizedBox.shrink(),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _content(BuildContext context, SchoolWork w, ColorScheme cs, TextTheme tt, List<_View> g, _View cur) {
    final now = _now, todo = w.todo(now), marked = w.marked(), waiting = w.waiting();
    final list = switch (cur) {
      _View.todo => [
          if (todo.isEmpty) EmptyNote(s.t('nothingTodo')),
          for (final x in todo) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
          if (waiting.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(s.t('waiting'), style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant))),
            for (final x in waiting) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
          ],
        ],
      _View.marked => [
          TestMarks(state: s),
          if (marked.isEmpty) EmptyNote(s.t('nothingMarked')),
          for (final x in marked) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
        ],
      _View.lectures => [
          if (w.upcoming(now).isEmpty) EmptyNote(s.t('noLectures')),
          for (final l in w.upcoming(now)) _LectureCard(state: s, lecture: l, onTap: () => _lecture(l)),
          if (w.earlier(now).isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(s.t('earlierLectures'), style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant))),
            for (final l in w.earlier(now)) _LectureCard(state: s, lecture: l, onTap: () => _lecture(l)),
          ],
        ],
      _View.calendar => [
          if (w.coming(now).isEmpty) EmptyNote(s.t('noEvents')),
          for (final e in w.coming(now)) SchoolEventCard(state: s, event: e),
        ],
      _View.attendance => [
          if (w.attendance.isEmpty) EmptyNote(s.t('noAttendance')) else ...[
            AttendanceSummaryCard(state: s, summary: w.attendanceSummary),
            const SizedBox(height: 10),
            for (final d in w.attendance) AttendanceRow(state: s, day: d),
          ],
        ],
      _View.reports => [
          if (w.reports.isEmpty) EmptyNote(s.t('noReports')),
          for (final r in w.reports) ReportTile(state: s, term: r, onTap: () => _report(r)),
        ],
      _View.exams => [
          if (w.exams.isEmpty) EmptyNote(s.t('noExams')),
          for (final e in w.exams) ExamTile(state: s, exam: e, onTap: () => _openExam(e)),
        ],
      _View.courses => [
          if (w.courses.isEmpty) EmptyNote(s.t('noCourses')),
          for (final c in w.courses) CourseCard(state: s, course: c, onTap: () => _openCourse(c)),
        ],
      _View.classes => [
          ?widget.fees,
          if (w.classes.isEmpty) EmptyNote(s.t('noClasses')),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: OutlinedButton.icon(onPressed: () => _joinDialog(), icon: const Icon(Icons.group_add_outlined), label: Text(s.t('joinClass')))),
          for (final c in w.classes) _ClassCard(info: c, state: s, onTap: widget.openClass == null ? null : () => widget.openClass!(c.id)),
        ],
    };
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        if (g == _todayViews) ...[
          _LearnHero(state: s, todo: todo.length, done: marked.length + waiting.length),
          const SizedBox(height: 12),
          Register([
            Figure(todo.length, s.t('todo')),
            Figure(marked.length, s.t('marked')),
            Figure(w.classes.length, s.t('classes')),
          ]),
          const SizedBox(height: 12),
        ],
        if (g.length > 1) SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final v in g) Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(s.t(switch (v) { _View.todo => 'todo', _View.marked => 'marked', _View.lectures => 'lectures', _View.calendar => 'calendar', _View.attendance => 'attendance', _View.reports => 'reportCards', _View.exams => 'exams', _View.classes => 'classes', _View.courses => 'courses' })),
                selected: cur == v,
                showCheckmark: false,
                onSelected: (_) { HapticFeedback.selectionClick(); setState(() => _setView(v)); },
              ),
            ),
          ]),
        ),
        if (g.length > 1) const SizedBox(height: 12),
        AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: Column(key: ValueKey(cur), crossAxisAlignment: CrossAxisAlignment.stretch, children: list)),
      ]),
    );
  }

  void _report(ReportTerm r) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ReportSheet(state: s, term: r, load: () => _source.reportCard(_who, r.termId)),
    );
  }

  Future<void> _openLinked(ViewRequest r) async {
    var mine = s.shelf.courses;   // a course kept on the phone opens without a network too
    try { mine = [...?(await _load)?.courses, ...mine]; } catch (_) {}
    if (!mounted) return;
    for (final c in mine) {
      if (c.id == r.courseId) return _openCourse(c, r.lessonId);
    }
    r.otherwise?.call();
  }

  void _openCourse(CourseInfo c, [String? lesson]) {
    HapticFeedback.selectionClick();
    final src = _source;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => CoursePage(
              state: s, course: c, first: lesson, load: () => s.shelf.load(c, () => src.outline(c.id)), loadDone: () => s.shelf.done(c.id, () => src.doneLessons(_who, c.id)),
              saveDone: (l, v) async {
                final who = _who;
                if (!await s.shelf.mark(l, v, (l, v) => src.setLessonDone(who, l, v)) && mounted) _toast(_st.t('unsentKept'));
              },
              onLesson: (l, at, done, setDone) => _lecture(l, at, done, setDone),
              onWeb: widget.openSite == null ? null : () => widget.openSite!(src.isDemo ? '#learn' : '#course-${c.id}', c.title),
            )));
  }

  Future<List<Sim>>? _sims;
  Future<String> _labTitle(String id) async {
    _sims ??= (widget.loadSims ?? () => rootBundle.loadString('assets/sims.json'))().then(parseSims);
    try {
      return (await _sims!).firstWhere((x) => x.id == id).titleIn(s.lang.name);
    } catch (_) {
      return ''; // a lab the app's catalogue does not know yet: the section still opens it
    }
  }

  void _lecture(Lecture l, [BuildContext? at, bool? done, Future<void> Function(bool)? setDone]) {
    HapticFeedback.selectionClick();
    final source = _source, who = _who, title = l.labId.isEmpty ? null : _labTitle(l.labId);
    showModalBottomSheet<void>(
      context: at ?? context,
      isScrollControlled: true,
      showDragHandle: true,
      // a long lecture still leaves a strip above it to tap and close
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      builder: (_) => _LectureSheet(
        state: s, lecture: l, done: done, onDone: setDone,
        more: s.user == null && !_isDemo ? null : () => source.lectureMore(who, l),
        saveNote: (text) => source.saveLectureNote(who, l, text),
        lab: title == null
            ? null
            : LabSection(
                state: s,
                title: title,
                load: () => source.labResult(who, l),
                save: (note, readings) => source.saveLabResult(l, note, readings),
                onOpen: () async {
                  final name = await title;
                  if (mounted) openLab(context, s, l.labId, name.isEmpty ? s.t('labsTitle') : name, widget.openSite);
                },
                failText: (e) => e is ActionFailure && e.message == 'labEmpty' ? _st.t('labEmpty') : _failText(e),
              ),
        onAsk: (text) async {
          await _source.askLecture(l, text);
          if (mounted) _toast(_st.t('questionSent'));
        },
        failText: (e) => e is ActionFailure && e.message == 'empty' ? _st.t('questionEmpty') : _failText(e),
      ),
    );
  }

  void _detail(Work x) {
    HapticFeedback.selectionClick();
    // whoever wrote it owns what is kept, even if the login ends while the sheet is open
    final who = _who;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WorkSheet(
        state: s, work: x, now: _now,
        photo: _source.photo,
        onSubmit: (text, keep, add) async {
          try {
            final sent = await s.outbox.handIn(who, x, text, keep: keep, add: add);
            if (mounted) { _toast(_st.t(sent ? 'answerSaved' : 'unsentKept')); await _refresh(); }
          } on NewerOnServer {
            if (mounted) _refresh();   // so that the list behind shows what the server holds
            rethrow;
          }
        },
        failText: _failText,
      ),
    );
  }
}

Color stateColor(ColorScheme cs, WorkState st) => switch (st) {
      WorkState.overdue => cs.error,
      WorkState.dueSoon => const Color(0xFFB9831A),
      WorkState.open => cs.onSurfaceVariant,
      WorkState.submitted => cs.primary,
      WorkState.marked => cs.primary,
    };

String stateText(AppState s, Work w, DateTime now) {
  final st = w.state(now);
  if (st == WorkState.marked) return '${w.grade}${w.points > 0 ? ' / ${w.points}' : ''}';
  if (st == WorkState.submitted) return s.t('handedIn');
  return dueText(s, w.due, now);
}

class _WorkCard extends StatelessWidget {
  const _WorkCard({required this.state, required this.work, required this.now, required this.onTap});
  final AppState state;
  final Work work;
  final DateTime now;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, st = work.state(now), c = stateColor(cs, st);
    final unsent = state.outbox.handInFor(work.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              Container(
                width: 42, height: 42,
                decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(13)),
                child: Icon(switch (st) { WorkState.marked => Icons.verified_outlined, WorkState.submitted => Icons.hourglass_bottom, WorkState.overdue => Icons.error_outline, WorkState.dueSoon => Icons.schedule, WorkState.open => Icons.assignment_outlined }, color: c, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(work.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (work.course.isNotEmpty) Text(work.course, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  if (unsent != null) Text(state.t(unsent.held ? 'workNotSent' : 'workWaiting'), style: tt.labelMedium?.copyWith(color: unsent.held ? cs.error : cs.tertiary, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: 8),
              // long wording (some languages, small phones) wraps here instead of pushing the card off the screen
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: Text(stateText(state, work, now), textAlign: TextAlign.end, style: tt.labelMedium?.copyWith(color: c, fontWeight: FontWeight.w700))),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.info, required this.state, this.onTap});
  final ClassInfo info;
  final VoidCallback? onTap;
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final sub = [if (info.subject.isNotEmpty) subjectNames[info.subject] ?? info.subject, if (info.grade.isNotEmpty) '${state.t('grade')} ${info.grade}'].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: Key('my-class-${info.id}'),
        onTap: onTap,
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        leading: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: cs.primary.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
          child: Icon(Icons.groups_outlined, color: cs.primary),
        ),
        title: Text(info.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: sub.isEmpty ? null : Text(sub),
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 12),
      child: Column(children: [
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(color: cs.primary.withValues(alpha: .1), shape: BoxShape.circle),
          child: Icon(Icons.inbox_outlined, color: cs.primary, size: 30),
        ),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

/// The top of Learn: how much is waiting and how far along the work is, in one glance.
class _LearnHero extends StatelessWidget {
  const _LearnHero({required this.state, required this.todo, required this.done});
  final AppState state;
  final int todo, done;
  @override
  Widget build(BuildContext context) {
    final total = todo + done;
    final value = total == 0 ? 1.0 : done / total;
    return HeroCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(todo == 0 ? state.t('learnAllDone') : state.t('learnHeroTodo').replaceFirst('{n}', '$todo'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20, height: 1.2)),
          const SizedBox(height: 4),
          Text(total == 0 ? state.t('learnHeroNone') : state.t('learnHeroSub').replaceFirst('{a}', '$done').replaceFirst('{b}', '$total'),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13.5)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: value, minHeight: 8, backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: .15), valueColor: AlwaysStoppedAnimation(Theme.of(context).colorScheme.primary)),
          ),
        ]),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.icon, required this.text, required this.button, required this.onTap});
  final IconData icon;
  final String text, button;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton(onPressed: onTap, child: Text(button)),
          ]),
        ),
      );
}

class _WorkSheet extends StatefulWidget {
  const _WorkSheet({required this.state, required this.work, required this.now, required this.photo, required this.onSubmit, required this.failText});
  final AppState state;
  final Work work;
  final DateTime now;
  final Future<Uint8List> Function(String path) photo;
  final Future<void> Function(String text, List<String> keep, List<HandInPhoto> add) onSubmit;
  final String Function(Object e) failText;
  @override
  State<_WorkSheet> createState() => _WorkSheetState();
}

class _WorkSheetState extends State<_WorkSheet> {
  late final UnsentHandIn? _unsent = widget.state.outbox.handInFor(widget.work.id);
  late final String _draftKey = '${widget.state.user?.id}/${widget.work.id}';
  late final String _saved = _unsent?.answer ?? widget.work.answer;
  // closing the sheet by mistake does not lose what was typed
  late final TextEditingController _answer = TextEditingController(text: widget.work.locked ? _saved : widget.state.drafts[_draftKey] ?? _saved)..addListener(_keepDraft);
  late final List<String> _keep = [..._unsent?.keep ?? widget.work.files];
  final List<HandInPhoto> _add = [];
  bool _busy = false;
  String? _error;

  void _keepDraft() {
    if (_answer.text == _saved) {
      widget.state.drafts.remove(_draftKey);
    } else {
      widget.state.drafts[_draftKey] = _answer.text;
    }
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _pick(bool camera) async {
    try {
      final p = await pickPhoto(camera);
      if (p == null || !mounted) return;
      if (p.bytes.length > maxPhotoBytes) { setState(() => _error = widget.state.t('photoTooBig')); return; }
      setState(() { _add.add(p); _error = null; });
    } catch (_) {
      // the person refused the camera, or the phone has none
      if (mounted) setState(() => _error = widget.state.t('photoNoAccess'));
    }
  }

  /// The note about what is kept on the phone, while there is something.
  Widget _keptNote() => ListenableBuilder(
        listenable: widget.state.outbox,
        builder: (context, _) {
          final item = widget.state.outbox.handInFor(widget.work.id);
          if (item == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UnsentNote(state: widget.state, item: item, onDone: (sent) {
                if (!mounted) return;
                if (sent) { Navigator.pop(context); return; }
                // thrown away: back to what the teacher has
                setState(() { _answer.text = widget.work.answer; _keep..clear()..addAll(widget.work.files); _error = null; });
                widget.state.drafts.remove(_draftKey);
              }),
              // a mark arrived before this was sent: the words are not lost
              if (widget.work.locked) ...[
                const SizedBox(height: 10),
                InfoBox(title: widget.state.t('yourAnswer'), icon: Icons.schedule_send_outlined, color: Theme.of(context).colorScheme.error, child: SelectableText(item.answer)),
              ],
            ]),
          );
        },
      );

  Future<void> _send() async {
    final text = _answer.text.trim();
    if (text.isEmpty && _keep.isEmpty && _add.isEmpty) { setState(() => _error = widget.state.t('answerEmpty')); return; }
    setState(() { _busy = true; _error = null; });
    try {
      await widget.onSubmit(text, _keep, _add);
      widget.state.drafts.remove(_draftKey);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = widget.failText(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state, work = widget.work, now = widget.now;
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, st = work.state(now);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SheetHeader(
            icon: switch (st) { WorkState.marked => Icons.verified_outlined, WorkState.submitted => Icons.hourglass_bottom, WorkState.overdue => Icons.error_outline, WorkState.dueSoon => Icons.schedule, WorkState.open => Icons.assignment_outlined },
            color: stateColor(cs, st), title: work.title, subtitle: work.course,
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Chip(label: Text(stateText(state, work, now)), side: BorderSide(color: stateColor(cs, st))),
            if (work.points > 0) Chip(label: Text('${work.points} ${state.t('points')}')),
          ]),
          if (work.instructions.isNotEmpty) ...[
            const SizedBox(height: 14),
            InfoBox(title: state.t('instructions'), icon: Icons.notes, child: Text(work.instructions, style: tt.bodyMedium)),
          ],
          _keptNote(),
          if (work.grade != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: cs.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(Icons.workspace_premium_outlined, color: cs.primary, size: 28),
                const SizedBox(width: 10),
                Expanded(child: Text('${state.t('yourMark')}: ${work.grade}${work.points > 0 ? ' / ${work.points}' : ''}', style: tt.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700))),
              ]),
            ),
            if (work.feedback.isNotEmpty) ...[
              const SizedBox(height: 10),
              InfoBox(title: state.t('feedback'), icon: Icons.chat_bubble_outline, color: cs.tertiary, child: Text(work.feedback, style: tt.bodyMedium)),
            ],
            if (work.answer.isNotEmpty) ...[
              const SizedBox(height: 10),
              InfoBox(title: state.t('yourAnswer'), icon: Icons.edit_note, color: cs.secondary, child: Text(work.answer, style: tt.bodyMedium)),
            ],
            if (work.files.isNotEmpty) ...[
              const SizedBox(height: 10),
              PhotoStrip(load: widget.photo, tapToLoad: state.lowData ? state.t('photoTap') : null, paths: work.files, gone: state.t('photoGone')),
            ],
          ] else ...[
            const SizedBox(height: 16),
            TextField(
              controller: _answer,
              minLines: 3,
              maxLines: 8,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(labelText: state.t('yourAnswer'), alignLabelWithHint: true, errorText: _error, errorMaxLines: 8),
            ),
            const SizedBox(height: 10),
            if (_keep.isNotEmpty || _add.isNotEmpty) ...[
              PhotoStrip(
                load: widget.photo, paths: _keep, pending: _add, gone: state.t('photoGone'), removeLabel: state.t('photoRemove'),
                onRemovePath: _busy ? null : (f) => setState(() => _keep.remove(f)),
                onRemovePending: _busy ? null : (f) => setState(() => _add.remove(f)),
              ),
              const SizedBox(height: 10),
            ],
            if (_keep.length + _add.length < maxHandInPhotos)
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(onPressed: _busy ? null : () => _pick(true), icon: const Icon(Icons.photo_camera_outlined), label: Text(state.t('photoTake'))),
                OutlinedButton.icon(onPressed: _busy ? null : () => _pick(false), icon: const Icon(Icons.photo_library_outlined), label: Text(state.t('photoChoose'))),
              ])
            else
              Text(state.t('photoMax'), style: tt.bodySmall),
            const SizedBox(height: 6),
            Text(state.t('unsentPhotoOnly'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _send, child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(state.t(work.submitted ? 'updateAnswer' : 'handIn')))),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => openWebsite('#assignment-${work.id}'), icon: const Icon(Icons.attach_file), label: Text(state.t('attachWeb')))),
          ],
        ]),
      ),
    );
  }
}

String _when(DateTime? at) {
  if (at == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hh = at.hour.toString().padLeft(2, '0'), mm = at.minute.toString().padLeft(2, '0');
  return '${at.day} ${m[at.month - 1]} · $hh:$mm';
}

class _LectureCard extends StatelessWidget {
  const _LectureCard({required this.state, required this.lecture, required this.onTap});
  final AppState state;
  final Lecture lecture;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final sub = [if (lecture.course.isNotEmpty) lecture.course, if (lecture.room.isNotEmpty) '${state.t('room')} ${lecture.room}'].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              DateBadge(date: lecture.at, color: cs.tertiary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(lecture.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
              const SizedBox(width: 8),
              if (lecture.at != null) Text(clockTime(lecture.at!), style: tt.labelMedium?.copyWith(color: cs.tertiary, fontWeight: FontWeight.w700)),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ]),
          ),
        ),
      ),
    );
  }
}

class _LectureSheet extends StatefulWidget {
  const _LectureSheet({required this.state, required this.lecture, required this.onAsk, required this.failText, this.lab, this.done, this.onDone, this.more, this.saveNote});
  /// Slides, transcript and own notes; null for somebody not signed in.
  final Future<LectureMore> Function()? more;
  final Future<void> Function(String text)? saveNote;
  final AppState state;
  final Lecture lecture;
  /// The lecture's lab, when it has one.
  final Widget? lab;
  /// Whether this lesson is marked as done; null when that is not offered here.
  final bool? done;
  final Future<void> Function(bool done)? onDone;
  final Future<void> Function(String text) onAsk;
  final String Function(Object e) failText;
  @override
  State<_LectureSheet> createState() => _LectureSheetState();
}

class _LectureSheetState extends State<_LectureSheet> {
  final _q = TextEditingController();
  bool _busy = false;
  String? _error;
  late bool? _done = widget.done;
  bool _marking = false;

  Future<void> _toggle() async {
    final next = !_done!;
    setState(() => _marking = true);
    try {
      await widget.onDone!(next);
      if (mounted) setState(() { _done = next; _marking = false; });
    } catch (e) {
      if (mounted) setState(() { _marking = false; _error = widget.failText(e); });
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() { _busy = true; _error = null; });
    try {
      await widget.onAsk(_q.text);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = widget.failText(e); });
    }
  }

  Future<void> _open(String url) async {
    if (!Lecture.openable(url)) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, l = widget.lecture, tt = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SheetHeader(icon: Icons.menu_book_outlined, title: l.title, subtitle: l.course),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (l.at != null) Chip(label: Text(_when(l.at))),
            if (l.room.isNotEmpty) Chip(label: Text('${s.t('room')} ${l.room}')),
            if (l.minutes > 0) Chip(label: Text('${l.minutes} min')),
          ]),
          if (l.body.isNotEmpty) ...[const SizedBox(height: 12), Writing(l.body)],
          if (l.takeaways.isNotEmpty) ...[
            const SizedBox(height: 14),
            InfoBox(title: s.t('takeaways'), icon: Icons.lightbulb_outline, color: const Color(0xFFB07A10), child: Writing(l.takeaways, style: tt.bodyMedium)),
          ],
          if (Lecture.openable(l.slidesUrl) || Lecture.openable(l.videoUrl)) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              if (Lecture.openable(l.slidesUrl)) OutlinedButton.icon(onPressed: () => _open(l.slidesUrl), icon: const Icon(Icons.slideshow), label: Text(s.t('slides'))),
              if (Lecture.openable(l.videoUrl)) OutlinedButton.icon(onPressed: () => _open(l.videoUrl), icon: const Icon(Icons.play_circle_outline), label: Text(s.t('video'))),
            ]),
          ],
          if (widget.more != null) LectureNotes(state: s, lecture: l, load: widget.more!, save: widget.saveNote!, failText: widget.failText),
          if (widget.lab != null) ...[const SizedBox(height: 14), widget.lab!],
          if (_done != null && widget.onDone != null) Padding(
            padding: const EdgeInsets.only(top: 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(key: const Key('lesson-done'), onPressed: _marking ? null : _toggle,
                  icon: Icon(_done! ? Icons.check_circle : Icons.radio_button_unchecked), label: Text(s.t(_done! ? 'lessonDone' : 'markDone'))),
            ),
          ),
          const SizedBox(height: 18),
          TextField(key: const Key('lecture-question'), controller: _q, minLines: 2, maxLines: 5, maxLength: 2000, decoration: InputDecoration(labelText: s.t('yourQuestion'), alignLabelWithHint: true, errorText: _error)),
          const SizedBox(height: 4),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _send, child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t('askQuestion')))),
        ]),
      ),
    );
  }
}

String _day(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

class SchoolEventCard extends StatelessWidget {
  const SchoolEventCard({super.key, required this.state, required this.event});
  final AppState state;
  final SchoolEvent event;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final range = event.endsOn != null && event.endsOn != event.startsOn ? '${_day(event.startsOn)} – ${_day(event.endsOn!)}' : _day(event.startsOn);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DateBadge(date: event.startsOn, color: _kindColor(cs, event.kind)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(event.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${state.t('kind_${event.kind}')} · $range', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (event.details.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(event.details, style: tt.bodySmall)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A small calendar tile: the day number over the month, in a colour that tells the kind of event at a glance.
Color _kindColor(ColorScheme cs, String kind) => switch (kind) {
      'holiday' => const Color(0xFF2E7D4F),
      'exam' => const Color(0xFFB5452F),
      'meeting' => kLearn,
      'term' => const Color(0xFFB07A10),
      _ => cs.primary,
    };

Color attColor(ColorScheme cs, String status) => switch (status) {
      'present' => cs.primary,
      'late' => atNight(cs.brightness, const Color(0xFFB9831A)),
      'absent' => cs.error,
      _ => cs.onSurfaceVariant,
    };

class AttendanceSummaryCard extends StatelessWidget {
  const AttendanceSummaryCard({super.key, required this.state, required this.summary});
  final AppState state;
  final AttendanceSummary summary;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget pill(String key, int n) {
      final c = attColor(cs, key);
      return Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text('$n', style: tt.titleLarge?.copyWith(color: c)),
            Text(state.t(key), style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 64, height: 64,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(width: 64, height: 64, child: CircularProgressIndicator(value: (summary.ratePercent ?? 0) / 100, strokeWidth: 7, strokeCap: StrokeCap.round, backgroundColor: cs.primary.withValues(alpha: .14))),
                Icon(Icons.event_available, color: cs.primary),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text('${state.t('attendanceRate')}: ${summary.ratePercent == null ? '—' : '${summary.ratePercent}%'}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            pill('present', summary.present),
            pill('late', summary.late),
            pill('absent', summary.absent),
            pill('excused', summary.excused),
          ]),
        ]),
      ),
    );
  }
}

class AttendanceRow extends StatelessWidget {
  const AttendanceRow({super.key, required this.state, required this.day});
  final AppState state;
  final AttendanceDay day;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, c = attColor(cs, day.status);
    return ListTile(
      dense: true,
      leading: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(11)),
        child: Icon(switch (day.status) { 'present' => Icons.check, 'late' => Icons.schedule, 'absent' => Icons.close, _ => Icons.info_outline }, size: 18, color: c),
      ),
      title: Text(_day(day.day)),
      subtitle: day.note.isEmpty ? null : Text(day.note),
      trailing: Text(state.t(day.status), style: tt.labelLarge?.copyWith(color: c, fontWeight: FontWeight.w700)),
    );
  }
}

class ReportTile extends StatelessWidget {
  const ReportTile({super.key, required this.state, required this.term, required this.onTap});
  final AppState state;
  final ReportTerm term;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: cs.primary.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
          child: Icon(Icons.description_outlined, color: cs.primary),
        ),
        title: Text(term.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: term.publishedAt == null ? null : Text('${state.t('published')} ${_day(term.publishedAt!)}'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

Color percentColor(ColorScheme cs, num p) => p >= 75 ? cs.primary : p >= 50 ? atNight(cs.brightness, const Color(0xFF8A5A06)) : cs.error;

/// One report card: the subjects with a bar for each percentage, my attendance in the term, and the teachers' comments.
class ReportSheet extends StatelessWidget {
  const ReportSheet({super.key, required this.state, required this.term, required this.load});
  final AppState state;
  final ReportTerm term;
  final Future<ReportCardData?> Function() load;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return SafeArea(
      child: FutureBuilder<ReportCardData?>(
        future: load(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 220, child: Loading(rows: 2));
          final r = snap.data;
          if (snap.hasError || r == null) return SizedBox(height: 200, child: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(state.t('reportError'), textAlign: TextAlign.center))));
          Widget pill(String key, int n) {
            final c = attColor(cs, key);
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
                child: Column(children: [Text('$n', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: c)), Text(state.t(key), style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)]),
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SheetHeader(icon: Icons.description_outlined, title: '${r.term}: ${r.student}', subtitle: [if (r.school.isNotEmpty) r.school, if (r.section.isNotEmpty) r.section else if (r.grade.isNotEmpty) '${state.t('grade')} ${r.grade}'].join(' · ')),
              if (r.average != null) Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Container(
                  width: double.infinity, padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: percentColor(cs, r.average!).withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
                  child: Text('${state.t('reportAverage')}: ${r.average}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: percentColor(cs, r.average!))),
                ),
              ),
              const SizedBox(height: 14),
              for (final sbj in r.subjects)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(sbj.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                      const SizedBox(width: 8),
                      Text(sbj.percent == null ? state.t('notMarkedYet') : '${sbj.percent!.round()}%', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: sbj.percent == null ? cs.onSurfaceVariant : percentColor(cs, sbj.percent!))),
                    ]),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: (sbj.percent ?? 0) / 100, minHeight: 7, borderRadius: BorderRadius.circular(7), color: sbj.percent == null ? cs.outline : percentColor(cs, sbj.percent!), backgroundColor: cs.primary.withValues(alpha: .1)),
                    if (sbj.teacher.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${sbj.teacher} · ${sbj.marked}/${sbj.total}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                  ]),
                ),
              Row(children: [pill('present', r.present), pill('late', r.late), pill('absent', r.absent), pill('excused', r.excused)]),
              if (r.homeroom.isNotEmpty) ...[const SizedBox(height: 14), InfoBox(title: state.t('homeroomComment'), icon: Icons.chat_bubble_outline, color: cs.tertiary, child: Text(r.homeroom, style: tt.bodyMedium))],
              if (r.principal.isNotEmpty) ...[const SizedBox(height: 10), InfoBox(title: state.t('principalComment'), icon: Icons.school_outlined, color: cs.secondary, child: Text(r.principal, style: tt.bodyMedium))],
            ]),
          );
        },
      ),
    );
  }
}
