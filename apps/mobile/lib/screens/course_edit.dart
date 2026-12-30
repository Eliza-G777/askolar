import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../course_desk.dart';
import '../models.dart' show tutorSubjectIds;
import '../services.dart' show ActionFailure, isNetworkProblem;
import '../sims.dart';
import '../state.dart';
import 'parts.dart' show toast;
import 'sessions.dart' show clockTime, shortDate;
import 'tutors.dart' show subjectLabel;

const _gap = SizedBox(height: 12);

/// A yes-or-no question before something goes.
Future<bool> _sure(BuildContext context, AppState s, String ask, String yes) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(ask), actions: [
      TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('tuNotYet'))),
      FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
    ])) ?? false;

/// Why something was not saved, in the person's language.
String saveFailed(AppState s, Object e) => switch (e) { ActionFailure() => e.message, _ when isNetworkProblem(e) => s.t('exNoNet'), _ => s.t('ceNotSaved') };

/// Changes the course and saves it. Gives back what went wrong, or nothing.
typedef Change = Future<String> Function(void Function(CourseParts c) change);

/// A tutor's course is found by families; a school's is seen by its students.
bool _forFamilies(AppState s) => !const {'teacher', 'educator', 'admin'}.contains(s.user?.role);

/// A new course: its name first, then its lessons.
Future<void> writeCourse(BuildContext context, AppState s, CourseDesk desk, void Function(String route, String title)? openSite) async {
  final nav = Navigator.of(context), fresh = CourseParts.fresh(owner: s.user?.id ?? '', week: s.t('cmWeekN').replaceFirst('{n}', '1'));
  CourseParts? made;
  await nav.push(MaterialPageRoute<void>(builder: (_) => CourseAboutPage(state: s, desk: desk, course: fresh, fresh: true, save: (change) async {
        final c = fresh.copy();
        change(c);
        try {
          made = await desk.save(fresh, c);
          return '';
        } catch (e) {
          return saveFailed(s, e);
        }
      })));
  final c = made;
  if (c == null || !nav.mounted) return;
  await nav.push(MaterialPageRoute<void>(builder: (_) => CourseEditPage(state: s, id: c.id, desk: desk, start: c, openSite: openSite)));
}

/// One course to write in: its weeks and lessons, its homework, and what everybody reads about it.
class CourseEditPage extends StatefulWidget {
  const CourseEditPage({super.key, required this.state, required this.id, this.desk, this.start, this.openSite, this.loadSims});
  final AppState state;
  final String id;
  final CourseDesk? desk;
  /// A course that was just made, so it is not read again.
  final CourseParts? start;
  final void Function(String route, String title)? openSite;
  final Future<String> Function()? loadSims;
  @override
  State<CourseEditPage> createState() => _CourseEditPageState();
}

class _CourseEditPageState extends State<CourseEditPage> {
  late final CourseDesk _desk = widget.desk ?? courseDesk();
  /// The course as it was read or last saved, and as it stands here.
  CourseParts? _base, _c;
  String _error = '';
  bool _gone = false, _busy = false, _moved = false;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    final made = widget.start;
    if (made != null) { _base = made; _c = made.copy(); } else { _load(); }
  }

  Future<void> _load() async {
    setState(() { _error = ''; _gone = false; });
    try {
      final c = await _desk.read(widget.id);
      if (mounted) setState(() { _base = c; _c = c?.copy(); _gone = c == null; });
    } catch (e) {
      if (mounted) setState(() => _error = _s.t('loadError'));
    }
  }

  Future<String> _change(void Function(CourseParts c) change) async {
    final mine = _c!.copy();
    change(mine);
    setState(() => _busy = true);
    try {
      final saved = await _desk.save(_base!, mine);
      if (mounted) setState(() { _base = saved; _c = saved.copy(); _busy = _moved = false; });
      return '';
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      return saveFailed(_s, e);
    }
  }

  void _say(String text) => toast(context, text);
  Future<void> _now(void Function(CourseParts c) change) async {
    final wrong = await _change(change);
    if (mounted) _say(wrong.isEmpty ? _s.t('ceSaved') : wrong);
  }

  Future<void> _go(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void _lesson(Piece l, {bool fresh = false}) => _go(LessonEditPage(state: _s, desk: _desk, lesson: l, weeks: _c!.units, fresh: fresh, save: _change, loadSims: widget.loadSims));

  Future<void> _nameWeek([Piece? week]) async {
    final field = TextEditingController(text: '${week?['title'] ?? _s.t('cmWeekN').replaceFirst('{n}', '${_c!.units.length + 1}')}');
    final name = await showDialog<String>(context: context, builder: (c) => AlertDialog(title: Text(_s.t(week == null ? 'ceAddWeek' : 'ceNameWeek')), content: TextField(key: const Key('week-name'), controller: field, autofocus: true, maxLength: 120, decoration: InputDecoration(labelText: _s.t('ceWeekName'))), actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(_s.t('tuNotYet'))),
          FilledButton(key: const Key('week-save'), onPressed: () => Navigator.of(c).pop(field.text.trim()), child: Text(_s.t('ceSave'))),
        ]));
    WidgetsBinding.instance.addPostFrameCallback((_) => Future<void>.delayed(const Duration(milliseconds: 400), field.dispose));
    if (name == null || name.isEmpty || !mounted) return;
    await _now((c) => week == null ? c.units.add(CourseParts.newWeek(name)) : c.units.firstWhere((u) => u['id'] == week['id'])['title'] = name);
  }

  void _shift(void Function(CourseParts c) move) => setState(() { move(_c!); _moved = true; });

  Widget _menu(String key, Map<String, (String, VoidCallback?)> items) => PopupMenuButton<String>(
        key: Key(key),
        enabled: !_busy,
        tooltip: _s.t('ceMore'),
        onSelected: (v) => items[v]!.$2!(),
        itemBuilder: (_) => [for (final e in items.entries) PopupMenuItem(key: Key('$key-${e.key}'), value: e.key, enabled: e.value.$2 != null, child: Text(e.value.$1))],
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, bold = tt.titleMedium?.copyWith(fontWeight: FontWeight.w700), soft = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant), c = _c;
    return PopScope(
      canPop: !_moved && !_busy,
      onPopInvokedWithResult: (gone, _) async {
        if (gone || _busy) return;
        final nav = Navigator.of(context);
        if (await _sure(context, _s, _s.t('ceLeaveOrder'), _s.t('cmLeaveYes')) && mounted) { setState(() => _moved = false); nav.pop(); }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(c == null ? _s.t('ceEdit') : c.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        bottomNavigationBar: !_moved ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: FilledButton(key: const Key('ce-order'), onPressed: _busy ? null : () => _now((_) {}), child: Text(_s.t(_busy ? 'cmSaving' : 'ceSaveOrder'))))),
        body: _error.isNotEmpty ? ListView(children: [LoadError(text: _error, again: _s.t('retry'), onRetry: _load)])
            : _gone ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(_s.t('ceGone'), textAlign: TextAlign.center)))
            : c == null ? const Loading()
            : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
                Card(clipBehavior: Clip.antiAlias, child: ListTile(
                  key: const Key('ce-about'),
                  leading: Icon(c.published ? Icons.public : Icons.edit_note, color: cs.primary),
                  title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_s.t(!c.published ? 'ceIsDraft' : _forFamilies(_s) ? 'cePublished' : 'ceShown')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : () => _go(CourseAboutPage(state: _s, desk: _desk, course: c, save: _change)),
                )),
                const SizedBox(height: 16),
                Text(_s.t('cmLessons'), style: bold),
                for (final (g, x) in c.outline.indexed) ...[
                  Row(children: [
                    Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(x.week == null ? _s.t('ceNoWeek') : '${x.week!['title']}'.isEmpty ? _s.t('cmWeekN').replaceFirst('{n}', '${g + 1}') : '${x.week!['title']}', style: tt.titleSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)))),
                    if (x.week != null) _menu('week-$g', {
                      'name': (_s.t('ceNameWeek'), () => _nameWeek(x.week)),
                      'up': (_s.t('cmUp'), g == 0 ? null : () => _shift((c) => CourseParts.moveRow(c.units, '${x.week!['id']}', -1))),
                      'down': (_s.t('cmDown'), g >= c.units.length - 1 ? null : () => _shift((c) => CourseParts.moveRow(c.units, '${x.week!['id']}', 1))),
                      'drop': (_s.t('ceDropWeek'), () async { if (await _sure(context, _s, _s.t('ceDropWeekAsk'), _s.t('ceDrop')) && mounted) await _now((c) => c.dropWeek('${x.week!['id']}')); }),
                    }),
                  ]),
                  if (x.lessons.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_s.t('ceWeekEmpty'), style: soft)),
                  for (final l in x.lessons) Card(margin: const EdgeInsets.only(bottom: 8), clipBehavior: Clip.antiAlias, child: ListTile(
                    key: Key('les-${l['id']}'),
                    contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                    title: Text('${l['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([_s.t('compMinutes').replaceFirst('{n}', '${l['minutes'] ?? 0}'), ..._holds(l)].join(' · ')),
                    onTap: _busy ? null : () => _lesson(l),
                    trailing: _menu('lm-${l['id']}', {
                      'up': (_s.t('cmUp'), c.canMoveLesson('${l['id']}', -1) ? () => _shift((c) => c.moveLesson('${l['id']}', -1)) : null),
                      'down': (_s.t('cmDown'), c.canMoveLesson('${l['id']}', 1) ? () => _shift((c) => c.moveLesson('${l['id']}', 1)) : null),
                      'drop': (_s.t('cmDrop'), () async { if (await _sure(context, _s, _s.t('ceDropLessonAsk').replaceFirst('{name}', '${l['title']}'), _s.t('ceDrop')) && mounted) await _now((c) => c.lessons.removeWhere((r) => r['id'] == l['id'])); }),
                    }),
                  )),
                ],
                const SizedBox(height: 8),
                FilledButton.icon(key: const Key('ce-lesson'), onPressed: _busy ? null : () => _lesson(CourseParts.newLesson(c.units.isEmpty ? null : '${c.units.last['id']}'), fresh: true), icon: const Icon(Icons.add), label: Text(_s.t('ceAddLesson'))),
                const SizedBox(height: 8),
                OutlinedButton.icon(key: const Key('ce-week'), onPressed: _busy ? null : _nameWeek, icon: const Icon(Icons.calendar_view_week_outlined), label: Text(_s.t('ceAddWeek'))),
                const SizedBox(height: 24),
                Text(_s.t('ceWork'), style: bold),
                const SizedBox(height: 8),
                if (c.work.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_s.t('ceNoWork'), style: soft)),
                for (final a in c.work) Card(margin: const EdgeInsets.only(bottom: 8), clipBehavior: Clip.antiAlias, child: ListTile(
                  key: Key('work-${a['id']}'),
                  title: Text('${a['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text([
                    _s.t('cePointsN').replaceFirst('{n}', '${a['points'] ?? 10}'),
                    if (DateTime.tryParse('${a['due_date']}') case final d?) '${_s.t('ceDue')}: ${shortDate(d)}',
                    if (a['published'] == false) _s.t('ceHidden'),
                  ].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : () => _go(WorkEditPage(state: _s, work: a, save: _change)),
                )),
                OutlinedButton.icon(key: const Key('ce-work'), onPressed: _busy ? null : () => _go(WorkEditPage(state: _s, work: CourseParts.newWork(), fresh: true, save: _change)), icon: const Icon(Icons.add), label: Text(_s.t('ceAddWork'))),
                if (widget.openSite != null) ...[
                  const SizedBox(height: 16),
                  TextButton.icon(onPressed: () => widget.openSite!('#course-edit-${c.id}', c.title), icon: const Icon(Icons.open_in_browser), label: Text(_s.t('ceOnWeb'), textAlign: TextAlign.center)),
                ],
              ]),
      ),
    );
  }

  /// What a lesson holds, in a word each.
  List<String> _holds(Piece l) => [
        if ('${l['video_url'] ?? ''}'.isNotEmpty) _s.t('ceHasVideo'),
        if ('${l['body'] ?? ''}'.trim().isNotEmpty) _s.t('ceHasNotes'),
        if ('${l['slides'] ?? ''}${l['slides_url'] ?? ''}'.trim().isNotEmpty) _s.t('ceHasSlides'),
        if ('${l['lab_id'] ?? ''}'.isNotEmpty) _s.t('ceHasLab'),
        if (DateTime.tryParse('${l['scheduled_at']}') case final d?) '${shortDate(d.toLocal())}, ${clockTime(d.toLocal())}',
      ];
}

/// The frame of a form: it asks before typed words are left behind, and stays open when a save did not work.
class _Form extends StatefulWidget {
  const _Form({required this.state, required this.title, required this.changed, required this.save, required this.children, this.busy = false});
  final AppState state;
  final String title;
  final bool changed, busy;
  /// Gives back what is wrong, or nothing: then the form closes.
  final Future<String> Function() save;
  final List<Widget> children;
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  bool _saving = false, _done = false;
  String _error = '';
  AppState get _s => widget.state;

  Future<void> _save() async {
    setState(() { _saving = true; _error = ''; });
    final wrong = await widget.save();
    if (!mounted) return;
    if (wrong.isNotEmpty) { setState(() { _saving = false; _error = wrong; }); return; }
    setState(() => _done = true);
    toast(context, _s.t('ceSaved'));
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.of(context).pop(); });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _done || (!widget.changed && !_saving),
        onPopInvokedWithResult: (gone, _) async {
          if (gone || _saving) return;
          final nav = Navigator.of(context);
          if (await _sure(context, _s, _s.t('ceLeave'), _s.t('cmLeaveYes')) && mounted) {
            setState(() => _done = true);
            WidgetsBinding.instance.addPostFrameCallback((_) => nav.pop());
          }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          bottomNavigationBar: SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('form-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)))),
            FilledButton(key: const Key('form-save'), onPressed: _saving || widget.busy ? null : _save, child: Text(_s.t(_saving ? 'cmSaving' : 'ceSave'))),
          ]))),
          body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children))),
        ),
      );
}

/// The course itself: its name, whom it is for, what everybody reads about it, and whether it is open. Also a new course.
class CourseAboutPage extends StatefulWidget {
  const CourseAboutPage({super.key, required this.state, required this.desk, required this.course, required this.save, this.fresh = false});
  final AppState state;
  final CourseDesk desk;
  final CourseParts course;
  final Change save;
  final bool fresh;
  @override
  State<CourseAboutPage> createState() => _CourseAboutPageState();
}

class _CourseAboutPageState extends State<CourseAboutPage> {
  Piece get _r => widget.course.course;
  Map<String, dynamic> get _syl => _r['syllabus'] is Map ? (_r['syllabus'] as Map).cast<String, dynamic>() : {};
  late final _f = {for (final k in const ['title', 'grade', 'meets', 'description']) k: TextEditingController(text: '${_r[k] ?? ''}'), 'objectives': TextEditingController(text: '${_syl['objectives'] ?? ''}')};
  late final _was = {for (final e in _f.entries) e.key: e.value.text};
  late String _subject = '${_r['subject_id'] ?? ''}';
  late bool _open = widget.course.published;
  bool _may = false;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    widget.desk.canPublish().then((v) { if (mounted) setState(() => _may = v); }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in _f.values) { c.dispose(); }
    super.dispose();
  }

  bool get _changed => _f.entries.any((e) => e.value.text != _was[e.key]) || _subject != '${_r['subject_id'] ?? ''}' || _open != widget.course.published;

  Future<String> _save() async {
    if (_f['title']!.text.trim().isEmpty) return _s.t('cmNeedName');
    return widget.save((c) {
      for (final k in const ['title', 'grade', 'meets', 'description']) { if (widget.fresh || _f[k]!.text != _was[k]) c.course[k] = _f[k]!.text.trim(); }
      c.course['subject_id'] = _subject;
      c.course['published'] = _open;
      if (_f['objectives']!.text != _was['objectives']) c.course['syllabus'] = {..._syl}..remove('objectives')..addAll({if (_f['objectives']!.text.trim().isNotEmpty) 'objectives': _f['objectives']!.text.trim()});
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, empty = widget.course.lessons.isEmpty;
    Widget field(String k, String label, int max, {int lines = 1, String? help}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(key: Key('ca-$k'), controller: _f[k], maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : lines + 4, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t(label), helperText: help == null ? null : _s.t(help), helperMaxLines: 3, counterText: '', alignLabelWithHint: lines > 1)));
    return _Form(state: _s, title: _s.t(widget.fresh ? 'ceNew' : 'cmCourse'), changed: _changed, save: _save, children: [
      field('title', 'cmName', 160),
      DropdownButtonFormField<String>(key: const Key('ca-subject'), isExpanded: true, initialValue: _subject, decoration: InputDecoration(labelText: _s.t('cmSubject')),
          items: [DropdownMenuItem(value: '', child: Text(_s.t('cmGeneral'))), for (final id in {...tutorSubjectIds, if (_subject.isNotEmpty) _subject}) DropdownMenuItem(value: id, child: Text(subjectLabel(_s, id), overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => _subject = v ?? '')),
      _gap,
      field('grade', 'cmGrade', 30),
      field('meets', 'ceMeets', 160, help: 'ceMeetsHelp'),
      field('description', 'cmAbout', 2000, lines: 3, help: 'cmAboutHelp'),
      field('objectives', 'ceLearn', 4000, lines: 3, help: 'ceLearnHelp'),
      if (widget.fresh) Text(_s.t('ceDraftFirst'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))
      else if (_may || _open) SwitchListTile(key: const Key('ca-open'), contentPadding: EdgeInsets.zero, title: Text(_s.t(_forFamilies(_s) ? 'ceOpen' : 'ceShown')), subtitle: empty ? Text(_s.t('ceOpenEmpty')) : null, value: _open, onChanged: empty && !_open ? null : (v) => setState(() => _open = v))
      else Text(_s.t('cmDraftNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
    ]);
  }
}

/// Homework: what to do, by when, for how many points.
class WorkEditPage extends StatefulWidget {
  const WorkEditPage({super.key, required this.state, required this.work, required this.save, this.fresh = false});
  final AppState state;
  final Piece work;
  final Change save;
  final bool fresh;
  @override
  State<WorkEditPage> createState() => _WorkEditPageState();
}

class _WorkEditPageState extends State<WorkEditPage> {
  Piece get _a => widget.work;
  late final _title = TextEditingController(text: '${_a['title'] ?? ''}'), _text = TextEditingController(text: '${_a['instructions'] ?? ''}'), _points = TextEditingController(text: '${_a['points'] ?? 10}');
  late DateTime? _due = DateTime.tryParse('${_a['due_date']}');
  late bool _seen = _a['published'] != false;
  late final _was = _now;
  AppState get _s => widget.state;
  Piece get _now => {'title': _title.text.trim(), 'instructions': _text.text.trim(), 'points': (int.tryParse(_points.text) ?? 10).clamp(1, 100), 'published': _seen,
    'due_date': _due == null ? null : '${_due!.year}-${'${_due!.month}'.padLeft(2, '0')}-${'${_due!.day}'.padLeft(2, '0')}'};

  @override
  void initState() { super.initState(); _was; }
  @override
  void dispose() { for (final c in [_title, _text, _points]) { c.dispose(); } super.dispose(); }

  Future<String> _save() async {
    final now = _now;
    if ('${now['title']}'.isEmpty) return _s.t('ceNeedTitle');
    return widget.save((c) {
      final i = c.work.indexWhere((r) => r['id'] == _a['id']);
      final changed = {for (final e in now.entries) if (widget.fresh || e.value != _was[e.key]) e.key: e.value};
      i < 0 ? c.work.add({..._a, ...now}) : c.work[i].addAll(changed);
    });
  }

  Future<void> _drop() async {
    final nav = Navigator.of(context);
    if (!await _sure(context, _s, _s.t('ceDropWorkAsk'), _s.t('ceDrop')) || !mounted) return;
    final wrong = await widget.save((c) => c.work.removeWhere((r) => r['id'] == _a['id']));
    if (!mounted) return;
    toast(context, wrong.isEmpty ? _s.t('ceSaved') : wrong);
    if (wrong.isEmpty) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    return _Form(state: _s, title: _s.t('ceWork1'), changed: now.entries.any((e) => e.value != _was[e.key]), save: _save, children: [
      TextField(key: const Key('wk-title'), controller: _title, maxLength: 160, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('ceTitle'), counterText: '')),
      _gap,
      TextField(key: const Key('wk-text'), controller: _text, minLines: 4, maxLines: 12, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('ceWhatToDo'), alignLabelWithHint: true)),
      _gap,
      TextField(key: const Key('wk-points'), controller: _points, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)], onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('cePoints'))),
      _gap,
      _WhenTile(state: _s, name: 'wk-due', label: _s.t('ceDue'), value: _due, time: false, onChanged: (d) => setState(() => _due = d)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(_s.t('ceWorkSeen')), value: _seen, onChanged: (v) => setState(() => _seen = v)),
      if (!widget.fresh) TextButton.icon(key: const Key('wk-drop'), onPressed: _drop, icon: const Icon(Icons.delete_outline), label: Text(_s.t('ceDrop'))),
    ]);
  }
}

/// A date, with its time when asked, that can also be taken away.
class _WhenTile extends StatelessWidget {
  const _WhenTile({required this.state, required this.name, required this.label, required this.value, required this.onChanged, this.time = true});
  final AppState state;
  final String name, label;
  final DateTime? value;
  final bool time;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now(), at = value ?? DateTime(now.year, now.month, now.day + 1, 15);
    final d = await showDatePicker(context: context, initialDate: at, firstDate: DateTime(at.year < now.year ? at.year : now.year - 1), lastDate: DateTime(now.year + 3));
    if (d == null || !context.mounted) return;
    if (!time) return onChanged(d);
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (t != null) onChanged(DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) => ListTile(
        key: Key(name),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_outlined),
        title: Text(label),
        subtitle: Text(value == null ? state.t('ceNoDate') : time ? '${shortDate(value!)}, ${clockTime(value!)}' : shortDate(value!)),
        trailing: value == null ? null : IconButton(key: Key('$name-clear'), tooltip: state.t('ceNoDateSet'), onPressed: () => onChanged(null), icon: const Icon(Icons.close)),
        onTap: () => _pick(context),
      );
}

/// One lesson: its words, video, slides, links, lab, files, and when students can open it.
class LessonEditPage extends StatefulWidget {
  const LessonEditPage({super.key, required this.state, required this.desk, required this.lesson, required this.weeks, required this.save, this.fresh = false, this.loadSims, this.pick});
  final AppState state;
  final CourseDesk desk;
  final Piece lesson;
  final List<Piece> weeks;
  final Change save;
  final bool fresh;
  final Future<String> Function()? loadSims;
  /// Chooses a file on the phone; the tests bring their own.
  final Future<XFile?> Function()? pick;
  @override
  State<LessonEditPage> createState() => _LessonEditPageState();
}

class _LessonEditPageState extends State<LessonEditPage> {
  static const _texts = ['title', 'body', 'takeaways', 'video_url', 'slides', 'slides_url'];
  static const _kinds = ['lesson', 'lecture', 'tutorial', 'lab', 'reading'];
  Piece get _l => widget.lesson;
  late final _f = {for (final k in _texts) k: TextEditingController(text: '${_l[k] ?? ''}'), 'minutes': TextEditingController(text: '${_l['minutes'] ?? 45}')};
  late String? _week = widget.weeks.any((w) => w['id'] == _l['unit_id']) ? '${_l['unit_id']}' : null;
  late String _kind = _kinds.contains(_l['kind']) ? '${_l['kind']}' : 'lesson', _lab = '${_l['lab_id'] ?? ''}';
  late List<Reading> _links = readings('${_l['resources'] ?? ''}');
  late DateTime? _at = DateTime.tryParse('${_l['scheduled_at']}')?.toLocal(), _opens = DateTime.tryParse('${_l['release_at']}')?.toLocal();
  /// now, given (when the lesson is given) or at (a time of its own)
  late String _when = _opens == null ? 'now' : _at != null && _opens!.isAtSameMomentAs(_at!) ? 'given' : 'at';
  late final Piece _was = _now;
  late final Future<List<Sim>> _sims = (widget.loadSims ?? () => rootBundle.loadString('assets/sims.json'))().then(parseSims).catchError((_) => <Sim>[]);
  List<DeskFile>? _files;
  bool _filesFailed = false;
  String _filing = '';
  AppState get _s => widget.state;

  Piece get _now => {
        for (final k in _texts) k: _f[k]!.text.trim(),
        'minutes': (int.tryParse(_f['minutes']!.text) ?? 45).clamp(1, 600), 'unit_id': _week, 'kind': _kind, 'lab_id': _lab, 'resources': readingsText(_links), 'scheduled_at': _at?.toUtc().toIso8601String(),
        'release_at': switch (_when) { 'now' => null, 'given' => _at, _ => _opens }?.toUtc().toIso8601String(),
      };

  @override
  void initState() {
    super.initState();
    _was;
    if (!widget.fresh) _readFiles();
  }

  @override
  void dispose() {
    for (final c in _f.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _readFiles() async {
    try {
      final all = await widget.desk.files();
      if (mounted) setState(() { _files = all; _filesFailed = false; });
    } catch (_) {
      if (mounted) setState(() => _filesFailed = true);
    }
  }

  Future<String> _save() async {
    final now = _now;
    if ('${now['title']}'.isEmpty) return _s.t('ceNeedTitle');
    for (final k in const ['video_url', 'slides_url']) { if ('${now[k]}'.isNotEmpty && !'${now[k]}'.toLowerCase().startsWith('https://')) return _s.t('ceNeedHttps'); }
    if (_when == 'given' && _at == null) return _s.t('ceNeedGiven');
    if (_when == 'at' && _opens == null) return _s.t('ceNeedOpens');
    return widget.save((c) {
      final i = c.lessons.indexWhere((r) => r['id'] == _l['id']);
      // only what was changed is written, so a text or a date nobody touched stays exactly as it was
      i < 0 ? c.lessons.add({..._l, ...now}) : c.lessons[i].addAll({for (final e in now.entries) if (e.value != _was[e.key]) e.key: e.value});
    });
  }

  void _say(String text) => toast(context, text);

  Future<void> _file(String word, Future<void> Function() act) async {
    setState(() => _filing = word);
    var said = _s.t('ceSaved');
    try { await act(); } catch (e) { said = saveFailed(_s, e); }
    if (!mounted) return;
    setState(() => _filing = '');
    _say(said);
    await _readFiles();
  }

  static Future<XFile?> _choose() => openFile(acceptedTypeGroups: const [XTypeGroup(label: 'PDF, MP4', extensions: ['pdf', 'mp4', 'webm'], mimeTypes: ['application/pdf', 'video/mp4', 'video/webm'], uniformTypeIdentifiers: ['com.adobe.pdf', 'public.mpeg-4'])]);

  Future<void> _addFile() async {
    final XFile? f;
    try { f = await (widget.pick ?? _choose)(); } catch (_) { if (mounted) _say(_s.t('ceCantPick')); return; }
    if (f == null || !mounted) return;
    final name = f.name, dot = name.lastIndexOf('.'), type = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (!CourseDesk.mimes.containsKey(type)) return _say(_s.t('ceFileKind'));
    if (await f.length() > CourseDesk.maxBytes) { if (mounted) _say(_s.t('ceFileBig')); return; }
    final file = f;
    if (mounted) await _file('ceSending', () async => widget.desk.addFile(name: name.substring(0, dot), type: type, bytes: await file.readAsBytes(), lesson: '${_l['id']}'));
  }

  Future<void> _fromMine(List<DeskFile> loose) async {
    final f = await showModalBottomSheet<DeskFile>(context: context, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7), child: ListView(shrinkWrap: true, children: [
          for (final f in loose) ListTile(key: Key('mine-${f.id}'), leading: Icon(f.pdf ? Icons.picture_as_pdf_outlined : Icons.movie_outlined), title: Text(f.title.isEmpty ? _s.t('ceNoName') : f.title), onTap: () => Navigator.pop(c, f)),
        ]))));
    if (f != null && mounted) await _file('cmSaving', () => widget.desk.placeFile(f.id, '${_l['id']}'));
  }

  Future<void> _addLink() async {
    final title = TextEditingController(), url = TextEditingController();
    final got = await showDialog<Reading>(context: context, builder: (c) {
      var wrong = false;
      return StatefulBuilder(builder: (c, set) => AlertDialog(title: Text(_s.t('ceAddLink')), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(key: const Key('ln-title'), controller: title, maxLength: 120, decoration: InputDecoration(labelText: _s.t('ceTitle'), counterText: '')),
            _gap,
            TextField(key: const Key('ln-url'), controller: url, keyboardType: TextInputType.url, autocorrect: false, decoration: InputDecoration(labelText: _s.t('ceLink'), hintText: 'https://', errorText: wrong ? _s.t('ceNeedHttps') : null, errorMaxLines: 3)),
          ])), actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(_s.t('tuNotYet'))),
            FilledButton(key: const Key('ln-add'), onPressed: () => url.text.trim().toLowerCase().startsWith('https://') ? Navigator.of(c).pop((title: title.text.trim(), url: url.text.trim())) : set(() => wrong = true), child: Text(_s.t('ceAdd'))),
          ]));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => Future<void>.delayed(const Duration(milliseconds: 400), () { title.dispose(); url.dispose(); }));
    if (got != null && mounted) setState(() => _links = [..._links, got]);
  }

  Future<void> _pickLab(List<Sim> sims) async {
    final id = await Navigator.of(context).push(MaterialPageRoute<String>(builder: (_) => LabPickPage(state: _s, sims: sims)));
    if (id != null && mounted) setState(() => _lab = id);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, soft = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final now = _now;
    Widget field(String k, String label, {int lines = 1, int? max, String? help, bool url = false}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(key: Key('le-$k'), controller: _f[k], maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : lines + 8,
        keyboardType: url ? TextInputType.url : lines > 1 ? TextInputType.multiline : null, autocorrect: !url, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t(label), helperText: help == null ? null : _s.t(help), helperMaxLines: 5, counterText: '', alignLabelWithHint: lines > 1)));
    Widget part(String key, String title, IconData icon, bool full, List<Widget> children) => Card(margin: const EdgeInsets.only(bottom: 10), clipBehavior: Clip.antiAlias, child: ExpansionTile(
        key: Key(key), leading: Icon(icon, color: full ? cs.primary : null), title: Text(_s.t(title), style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: full ? Text(_s.t('ceHasSome')) : null, maintainState: true, shape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 12), expandedCrossAxisAlignment: CrossAxisAlignment.stretch, children: children));
    final files = [...?_files?.where((f) => f.lesson == _l['id'])], loose = [...?_files?.where((f) => f.lesson == null && f.movable)];
    return _Form(state: _s, title: _s.t(widget.fresh ? 'ceAddLesson' : 'ceLesson'), changed: now.entries.any((e) => e.value != _was[e.key]), busy: _filing.isNotEmpty, save: _save, children: [
      field('title', 'ceTitle', max: 160),
      if (widget.weeks.isNotEmpty) ...[
        DropdownButtonFormField<String?>(key: const Key('le-week'), isExpanded: true, initialValue: _week, decoration: InputDecoration(labelText: _s.t('ceWeek')), items: [
          DropdownMenuItem(value: null, child: Text(_s.t('ceNoWeek'))),
          for (final (i, w) in widget.weeks.indexed) DropdownMenuItem(value: '${w['id']}', child: Text('${w['title']}'.isEmpty ? _s.t('cmWeekN').replaceFirst('{n}', '${i + 1}') : '${w['title']}', overflow: TextOverflow.ellipsis)),
        ], onChanged: (v) => setState(() => _week = v)),
        _gap,
      ],
      field('body', 'ceNotes', lines: 6, help: 'ceNotesHelp'),
      field('takeaways', 'ceKeys', lines: 2, max: 4000, help: 'ceKeysHelp'),
      part('part-video', 'cePartVideo', Icons.ondemand_video_outlined, '${now['video_url']}${now['slides']}${now['slides_url']}'.isNotEmpty, [
        field('video_url', 'ceVideo', url: true, help: 'ceVideoHelp'),
        field('slides', 'ceSlides', lines: 5, max: 60000, help: 'ceSlidesHelp'),
        field('slides_url', 'ceSlidesUrl', url: true),
      ]),
      part('part-links', 'cePartLinks', Icons.science_outlined, _links.isNotEmpty || _lab.isNotEmpty, [
        FutureBuilder<List<Sim>>(future: _sims, builder: (context, snap) {
          final sims = snap.data ?? const <Sim>[], sim = sims.where((x) => x.id == _lab).firstOrNull;
          return ListTile(key: const Key('le-lab'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.science_outlined), title: Text(_s.t('ceLab')), subtitle: Text(_lab.isEmpty ? _s.t('ceNoLab') : sim?.titleIn(_s.lang.name) ?? _lab),
              trailing: _lab.isEmpty ? null : IconButton(key: const Key('le-lab-clear'), tooltip: _s.t('ceDrop'), onPressed: () => setState(() => _lab = ''), icon: const Icon(Icons.close)), onTap: sims.isEmpty ? null : () => _pickLab(sims));
        }),
        for (final (i, r) in _links.indexed) ListTile(contentPadding: EdgeInsets.zero, leading: Icon(r.url.isEmpty ? Icons.menu_book_outlined : Icons.link), title: Text(r.title.isEmpty ? r.url : r.title), subtitle: r.url.isEmpty || r.title.isEmpty ? null : Text(r.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(key: Key('ln-drop-$i'), tooltip: _s.t('ceDrop'), onPressed: () => setState(() => _links = [..._links]..removeAt(i)), icon: const Icon(Icons.close))),
        Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(key: const Key('le-link'), onPressed: _addLink, icon: const Icon(Icons.add_link), label: Text(_s.t('ceAddLink')))),
      ]),
      part('part-when', 'cePartWhen', Icons.schedule, _at != null || _when != 'now', [
        field('minutes', 'cmMinutes'),
        DropdownButtonFormField<String>(key: const Key('le-kind'), isExpanded: true, initialValue: _kind, decoration: InputDecoration(labelText: _s.t('ceKind')), items: [for (final k in _kinds) DropdownMenuItem(value: k, child: Text(_s.t('ceKind_$k')))], onChanged: (v) => setState(() => _kind = v ?? 'lesson')),
        _WhenTile(state: _s, name: 'le-at', label: _s.t('ceGiven'), value: _at, onChanged: (d) => setState(() => _at = d)),
        DropdownButtonFormField<String>(key: const Key('le-opens'), isExpanded: true, initialValue: _when, decoration: InputDecoration(labelText: _s.t('ceOpens')), items: [for (final k in const ['now', 'given', 'at']) DropdownMenuItem(value: k, child: Text(_s.t('ceOpens_$k'), overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => _when = v ?? 'now')),
        if (_when == 'at') _WhenTile(state: _s, name: 'le-open-at', label: _s.t('ceOpensAt'), value: _opens, onChanged: (d) => setState(() => _opens = d)),
      ]),
      part('part-files', 'cePartFiles', Icons.attach_file, files.isNotEmpty, [
        if (widget.fresh) Text(_s.t('ceFilesLater'), style: soft)
        else if (_filesFailed) LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _readFiles)
        else if (_files == null) const Loading(rows: 1)
        else ...[
          Text(_s.t('ceFilesNote'), style: soft),
          for (final f in files) ...[
            SwitchListTile(key: Key('file-${f.id}'), contentPadding: EdgeInsets.zero, secondary: Icon(f.pdf ? Icons.picture_as_pdf_outlined : Icons.movie_outlined), title: Text(f.title.isEmpty ? _s.t('ceNoName') : f.title), subtitle: Text(f.movable ? _s.t(f.shown ? 'ceShown' : 'ceNotShown') : _s.t('ceClassFile')),
                value: f.shown, onChanged: _filing.isNotEmpty || !f.movable ? null : (v) => _file('cmSaving', () => widget.desk.showFile(f.id, v))),
            if (f.movable) Wrap(spacing: 8, children: [
              TextButton(key: Key('out-${f.id}'), onPressed: _filing.isNotEmpty ? null : () => _file('cmSaving', () => widget.desk.placeFile(f.id, null)), child: Text(_s.t('ceTakeOut'))),
              TextButton(key: Key('del-${f.id}'), onPressed: _filing.isNotEmpty ? null : () async { if (await _sure(context, _s, _s.t('ceDeleteAsk'), _s.t('ceDelete')) && mounted) await _file('cmSaving', () => widget.desk.removeFile(f)); }, child: Text(_s.t('ceDelete'))),
            ]),
          ],
          _gap,
          FilledButton.tonalIcon(key: const Key('le-file'), onPressed: _filing.isNotEmpty ? null : _addFile, icon: const Icon(Icons.upload_file), label: Text(_s.t(_filing.isEmpty ? 'ceAddFile' : _filing), textAlign: TextAlign.center)),
          if (loose.isNotEmpty) TextButton(key: const Key('le-mine'), onPressed: _filing.isNotEmpty ? null : () => _fromMine(loose), child: Text(_s.t('ceFromMine'))),
        ],
      ]),
    ]);
  }
}

/// Every lab of Supademy, to choose one for a lesson.
class LabPickPage extends StatefulWidget {
  const LabPickPage({super.key, required this.state, required this.sims});
  final AppState state;
  final List<Sim> sims;
  @override
  State<LabPickPage> createState() => _LabPickPageState();
}

class _LabPickPageState extends State<LabPickPage> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final s = widget.state, lang = s.lang.name, shown = [for (final x in widget.sims) if (x.matches(_q.trim().toLowerCase(), lang)) x];
    return Scaffold(
      appBar: AppBar(title: Text(s.t('cePickLab'))),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: TextField(key: const Key('lab-q'), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('labsSearch'), isDense: true), onChanged: (v) => setState(() => _q = v))),
        Expanded(child: shown.isEmpty ? Center(child: Text(s.t('noMatch'))) : ListView(children: [
          for (final x in shown) ListTile(key: Key('lab-${x.id}'), title: Text(x.titleIn(lang)), subtitle: Text([if (subjectKeys.contains(x.subject)) s.t('subj_${x.subject}'), x.levelIn(lang)].where((t) => t.isNotEmpty).join(' · ')), onTap: () => Navigator.of(context).pop(x.id)),
        ])),
      ]),
    );
  }
}
