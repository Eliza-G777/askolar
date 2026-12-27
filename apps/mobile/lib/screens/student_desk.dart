import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../state.dart';
import '../student_desk.dart';
import '../words_desk.dart' show deskWords;
import 'learn.dart' show EmptyNote, percentColor;
import 'parts.dart';
import 'sessions.dart' show shortDate;

const deskGrades = ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'];
/// One of a thing has its own words, where there are any.
String _n(AppState s, String key, Object n) => s.t('$n' == '1' && deskWords.containsKey('${key}1') ? '${key}1' : key).replaceAll('{n}', '$n');

/// A teacher's students by name, each with where they stand. More are read as the list is asked for them.
class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key, required this.state, required this.desk, this.openResults});
  final AppState state;
  final StudentDesk desk;
  final void Function(BuildContext context, String examId)? openResults;
  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  AppState get s => widget.state;
  final _find = TextEditingController();
  Timer? _later;
  String _grade = '';
  List<StudentRow> _rows = const [];
  bool _busy = true, _more = false;
  Object? _error;
  int _ask = 0;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _later?.cancel(); _find.dispose(); super.dispose(); }

  Future<void> _load({bool add = false}) async {
    final mine = ++_ask;   // a slow answer to an older question is not shown
    setState(() { _busy = true; _error = null; });
    try {
      final got = await widget.desk.students(find: _find.text, grade: _grade, from: add ? _rows.length : 0);
      if (!mounted || mine != _ask) return;
      setState(() { _rows = add ? [..._rows, ...got] : got; _more = got.length == StudentDesk.page; _busy = false; });
    } catch (e) {
      if (mounted && mine == _ask) setState(() { _error = e; _busy = false; });
    }
  }

  Future<void> _add() async {
    final made = await showModalBottomSheet<NewLogins>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _AddSheet(state: s, desk: widget.desk));
    if (made == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LoginsPage(state: s, logins: made)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, school = s.user?.schoolId.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('dkStudents')), actions: [
        // an independent teacher's students join with a class code
        if (school) IconButton(key: const Key('students-add'), tooltip: s.t('dkAddStudents'), onPressed: _add, icon: const Icon(Icons.person_add_alt_1_outlined)),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          TextField(key: const Key('students-find'), controller: _find, decoration: InputDecoration(labelText: s.t('dkFind'), prefixIcon: const Icon(Icons.search)), onChanged: (_) {
            _later?.cancel();
            _later = Timer(const Duration(milliseconds: 400), _load);
          }),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(key: const Key('students-grade'), initialValue: _grade, isExpanded: true, decoration: InputDecoration(labelText: s.t('grade')), onChanged: (v) { _grade = v ?? ''; _load(); },
              items: [DropdownMenuItem(value: '', child: Text(s.t('dkAllGrades'))), for (final g in deskGrades) DropdownMenuItem(value: g, child: Text(g))]),
          const SizedBox(height: 12),
          if (_error != null) LoadError(text: failText(s, _error!), again: s.t('retry'), onRetry: _load)
          else if (_busy && _rows.isEmpty) const Loading()
          else if (_rows.isEmpty) EmptyNote(s.t(_find.text.trim().isEmpty && _grade.isEmpty ? 'dkNoStudents' : 'dkNoMatch'))
          else ...[
            for (final x in _rows) Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
              key: Key('student-${x.id}'),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentPage(state: s, desk: widget.desk, id: x.id, openResults: widget.openResults)));
              },
              title: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([if (x.grade.isNotEmpty) x.grade, _n(s, 'dkLabsN', x.labs), if (x.exams > 0) _n(s, 'dkPassedN', x.passed).replaceAll('{m}', '${x.exams}'), x.last == null ? s.t('dkNever') : s.t('dkLast').replaceAll('{d}', shortDate(x.last!))].join(' · ')),
              trailing: x.average == null ? const Icon(Icons.chevron_right) : Text('${x.average}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: percentColor(cs, x.average!))),
            )),
            if (_more) OutlinedButton(key: const Key('students-more'), onPressed: _busy ? null : () => _load(add: true), child: Text(s.t('dkMore'))),
          ],
        ]),
      ),
    );
  }
}

/// One student: labs, exams and certificates; the name, the grade and a new password.
class StudentPage extends StatelessWidget {
  const StudentPage({super.key, required this.state, required this.desk, required this.id, this.openResults});
  final AppState state;
  final StudentDesk desk;
  final String id;
  final void Function(BuildContext context, String examId)? openResults;

  Future<void> _reset(BuildContext context, StudentRow x) async {
    final s = state;
    if (!await askFirst(context, s, title: s.t('dkReset'), text: _n(s, 'dkResetAsk', x.name), yes: s.t('dkReset')) || !context.mounted) return;
    try {
      final got = await desk.newPassword(x);
      if (context.mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LoginsPage(state: s, logins: (made: [got], failed: const []))));
    } catch (e) {
      if (context.mounted) toast(context, failText(s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('roleStudent'))),
      body: Loaded<StudentRecord>(state: s, load: () => desk.record(id), builder: (context, r, again) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, x = r.student;
        Widget head(String key) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 8), child: Semantics(header: true, child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          Text(x.name, style: tt.titleLarge),
          Text([x.username, if (x.grade.isNotEmpty) x.grade].join(' · '), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          Register(columns: 2, [
            Figure(x.labs, s.t('dkLabs')), Figure(x.passed, s.t('dkPassed')), if (x.average != null) Figure(x.average!, '${s.t('dkAverage')} (%)'), Figure(x.certificates, s.t('dkCerts')),
          ]),
          // a login of the teacher's own school only; the account server checks it again
          if (s.user?.schoolId.isNotEmpty ?? false) Padding(padding: const EdgeInsets.only(top: 12), child: Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(key: const Key('student-edit'), icon: const Icon(Icons.edit_outlined), label: Text(s.t('dkEditStudent')), onPressed: () async {
              final done = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _EditSheet(state: s, desk: desk, student: x));
              if (done == true && context.mounted) { toast(context, s.t('dkSaved')); await again(); }
            }),
            OutlinedButton.icon(key: const Key('student-reset'), icon: const Icon(Icons.key_outlined), label: Text(s.t('dkReset')), onPressed: () => _reset(context, x)),
          ])),
          head('dkExams'),
          if (r.exams.isEmpty) EmptyNote(s.t('dkExamsNone')),
          for (final e in r.exams) ListTile(
            contentPadding: EdgeInsets.zero, title: Text(e.title), subtitle: Text([s.t(e.passed ? 'dkPassed' : 'dkNotPassed'), if (e.at != null) shortDate(e.at!)].join(' · ')),
            trailing: Text('${e.percent.round()}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: percentColor(cs, e.percent))), onTap: openResults == null || e.id.isEmpty ? null : () => openResults!(context, e.id)),
          head('dkLabs'),
          if (r.labs.isEmpty) EmptyNote(s.t('dkLabsNone')),
          for (final l in r.labs) ListTile(contentPadding: EdgeInsets.zero, title: Text(l.title), subtitle: Text([_n(s, 'dkMin', l.minutes), if (l.last != null) shortDate(l.last!)].join(' · ')), trailing: SmallChip(s.t(l.done ? 'dkDone' : 'dkStarted'))),
          if (r.certificates.isNotEmpty) ...[head('dkCerts'), Wrap(spacing: 8, runSpacing: 8, children: [for (final c in r.certificates) SmallChip(c, icon: Icons.workspace_premium_outlined)])],
        ]);
      }),
    );
  }
}

/// A short form in a sheet: the fields, what is wrong, and one button.
class _Form extends StatefulWidget {
  const _Form({required this.state, required this.title, required this.go, required this.save, required this.fields, this.how = ''});
  final AppState state;
  final String title, how, go;
  final List<Widget> fields;
  /// What to say when something is missing; null when it is done and the sheet has closed.
  final Future<String?> Function() save;
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  bool _busy = false;
  String _error = '';
  Future<void> _go() async {
    setState(() { _busy = true; _error = ''; });
    String? wrong;
    try { wrong = await widget.save(); } catch (e) { wrong = failText(widget.state, e); }
    if (mounted) setState(() { _busy = false; _error = wrong ?? ''; });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
          if (widget.how.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.how)),
          for (final f in widget.fields) Padding(padding: const EdgeInsets.only(top: 12), child: f),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
          const SizedBox(height: 14),
          FilledButton(key: const Key('sheet-go'), onPressed: _busy ? null : _go, child: Text(widget.go)),
        ])),
      );
}

Widget _gradeBox(AppState s, String value, ValueChanged<String> on) => DropdownButtonFormField<String>(
      isExpanded: true,
    key: const Key('sheet-grade'), initialValue: value, decoration: InputDecoration(labelText: s.t('grade')), onChanged: (v) => on(v ?? ''),
    items: [const DropdownMenuItem(value: '', child: Text('–')), for (final g in [...deskGrades, if (value.isNotEmpty && !deskGrades.contains(value)) value]) DropdownMenuItem(value: g, child: Text(g))]);

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.state, required this.desk, required this.student});
  final AppState state;
  final StudentDesk desk;
  final StudentRow student;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _name = TextEditingController(text: widget.student.name);
  late String _grade = widget.student.grade;
  @override
  void dispose() { _name.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => _Form(
        state: widget.state, title: widget.state.t('dkEditStudent'), go: widget.state.t('soSave'),
        fields: [TextField(key: const Key('sheet-name'), controller: _name, maxLength: 80, decoration: InputDecoration(labelText: widget.state.t('dkFullName'), counterText: '')), _gradeBox(widget.state, _grade, (v) => _grade = v)],
        save: () async {
          if (_name.text.trim().isEmpty) return widget.state.t('dkNeedName');
          await widget.desk.rename(widget.student.id, name: _name.text, grade: _grade);
          if (context.mounted) Navigator.pop(context, true);
          return null;
        });
}

class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.state, required this.desk});
  final AppState state;
  final StudentDesk desk;
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _names = TextEditingController();
  String _grade = '';
  @override
  void dispose() { _names.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => _Form(
        state: widget.state, title: widget.state.t('dkAddStudents'), how: widget.state.t('dkAddHow'), go: widget.state.t('dkCreate'),
        fields: [_gradeBox(widget.state, _grade, (v) => _grade = v), TextField(key: const Key('sheet-names'), controller: _names, minLines: 5, maxLines: 10, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: widget.state.t('dkNames'), hintText: 'Abebe Kebede\nHana Mekonnen, Grade 9', alignLabelWithHint: true))],
        save: () async {
          final people = peopleFrom(_names.text, _grade);
          if (people.isEmpty) return widget.state.t('dkNeedName');
          final made = await widget.desk.create(people);
          if (context.mounted) Navigator.pop(context, made);
          return null;
        });
}

/// New logins, shown once: to copy, or to send to the students.
class LoginsPage extends StatelessWidget {
  const LoginsPage({super.key, required this.state, required this.logins});
  final AppState state;
  final NewLogins logins;

  String get _text => [
        for (final l in logins.made) '${l.name}\n${state.t('username')}: ${l.username}\n${state.t('password')}: ${l.password}',
        AppConfig.siteUrl,
      ].join('\n\n');

  @override
  Widget build(BuildContext context) {
    final s = state, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('dkLogins'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
        Text(s.t('dkLoginsKeep')),
        if (logins.failed.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_n(s, 'dkNotMade', logins.failed.join(', ')), style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Builder(builder: (c) => FilledButton.icon(key: const Key('logins-send'), icon: const Icon(Icons.ios_share), label: Text(s.t('dkSend')), onPressed: () async {
                final box = c.findRenderObject() as RenderBox?;
                try {
                  await s.sharer.share(_text, subject: s.t('dkLogins'), origin: box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size);
                } catch (e) { if (c.mounted) toast(c, failText(s, e)); }
              })),
          OutlinedButton.icon(key: const Key('logins-copy'), icon: const Icon(Icons.copy), label: Text(s.t('dkCopy')), onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _text));
            if (context.mounted) toast(context, s.t('copied'));
          }),
        ]),
        const SizedBox(height: 12),
        for (final l in logins.made) Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          SelectableText('${s.t('username')}: ${l.username}\n${s.t('password')}: ${l.password}', style: const TextStyle(fontFamily: 'monospace')),
        ]))),
      ]),
    );
  }
}
