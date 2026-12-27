import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../classroom.dart';
import '../config.dart';
import '../exam_desk.dart';
import '../services.dart';
import '../site_calls.dart';
import '../state.dart';
import '../words_desk.dart' show deskWords;
import 'learn.dart' show EmptyNote, percentColor;
import 'parts.dart';
import 'sessions.dart' show shortDate;

typedef Subjects = List<({String id, String name})>;
String subjectLabel(AppState s, String id, [Subjects all = const []]) =>
    const {'physics', 'chemistry', 'biology', 'math'}.contains(id) ? s.t('subj_$id') : all.where((x) => x.id == id).firstOrNull?.name ?? id;
/// One of a thing has its own words, where there are any.
String _n(AppState s, String key, Object n) => s.t('$n' == '1' && deskWords.containsKey('${key}1') ? '${key}1' : key).replaceAll('{n}', '$n');

/// What the exam pages need. [openStudent] opens one student's record.
class ExamDoors {
  const ExamDoors({required this.state, required this.desk, required this.classroom, this.openStudent, this.ask = callSite});
  final AppState state;
  final ExamDesk desk;
  final Classroom classroom;
  final void Function(BuildContext context, String id)? openStudent;
  /// The AI, behind the website's server.
  final SiteCall ask;

  Future<T?> _go<T>(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<T>(builder: (_) => page));
  Future<void> edit(BuildContext c, String id) => _go(c, ExamEditPage(doors: this, id: id == 'new' ? '' : id));
  Future<void> results(BuildContext c, String id) => _go(c, ExamResultsPage(doors: this, id: id));

  Future<Subjects> subjects() async {
    try { return await classroom.subjects(); } catch (_) { return const []; }
  }
}

/// A teacher's exams, newest first.
class ExamDeskPage extends StatefulWidget {
  const ExamDeskPage({super.key, required this.doors});
  final ExamDoors doors;
  @override
  State<ExamDeskPage> createState() => _ExamDeskPageState();
}

class _ExamDeskPageState extends State<ExamDeskPage> {
  AppState get s => widget.doors.state;
  String _subject = '';

  Future<(List<DeskExam>, Subjects)> _load() async {
    final subjects = widget.doors.subjects(), all = await widget.doors.desk.exams(), me = s.user;
    // an independent teacher changes only their own; other published exams are not theirs to list
    return ([for (final e in all) if (me?.role != 'educator' || e.owner.isEmpty || e.owner == me!.id) e], await subjects);
  }

  Future<void> _do(Future<void> Function() again, Future<void> Function() work, String done) async {
    try {
      await work();
      if (mounted) toast(context, s.t(done));
      await again();
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
  }

  Future<void> _copy(DeskExam e) async {
    final o = await widget.doors.desk.open(e.id);
    await widget.doors.desk.save(o.exam..id = ''..title = s.t('dkCopyOf').replaceAll('{t}', o.exam.title)..published = false, o.questions);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(s.t('dkExams'))),
        body: Loaded<(List<DeskExam>, Subjects)>(
          state: s,
          load: _load,
          builder: (context, data, again) {
            final (exams, subjects) = data;
            final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
            final used = {for (final e in exams) if (e.subject.isNotEmpty) e.subject}, shown = _subject.isEmpty ? exams : [for (final e in exams) if (e.subject == _subject) e];
            Future<void> open(Future<void> Function() go) async { await go(); await again(); }
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              FilledButton.icon(key: const Key('exam-new'), onPressed: () => open(() => widget.doors.edit(context, '')), icon: const Icon(Icons.add), label: Text(s.t('dkNew'))),
              if (used.length > 1) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, children: [
                ChoiceChip(label: Text(s.t('allSubjects')), selected: _subject.isEmpty, onSelected: (_) => setState(() => _subject = '')),
                for (final id in used) ChoiceChip(label: Text(subjectLabel(s, id, subjects)), selected: _subject == id, onSelected: (_) => setState(() => _subject = id)),
              ])),
              const SizedBox(height: 12),
              if (exams.isEmpty) EmptyNote(s.t('dkNone')) else if (shown.isEmpty) EmptyNote(s.t('dkNoneSubject')),
              for (final e in shown) Card(
                key: Key('exam-${e.id}'),
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => open(() => widget.doors.edit(context, e.id)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 4, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text([if (e.subject.isNotEmpty) subjectLabel(s, e.subject, subjects), if (e.grade.isNotEmpty) e.grade, _n(s, 'dkQuestionsN', e.questions), _n(s, 'dkAttemptsN', e.attempts)].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ])),
                        PopupMenuButton<String>(
                          key: Key('exam-menu-${e.id}'),
                          onSelected: (v) async {
                            if (v == 'copy') return _do(again, () => _copy(e), 'dkCopied');
                            if (await askFirst(context, s, title: e.title, text: s.t('dkDeleteAsk'), yes: s.t('dkDelete'))) await _do(again, () => widget.doors.desk.delete(e.id), 'dkDeleted');
                          },
                          itemBuilder: (_) => [PopupMenuItem(value: 'copy', child: Text(s.t('dkCopy'))), PopupMenuItem(value: 'delete', child: Text(s.t('dkDelete')))],
                        ),
                      ]),
                      SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        SmallChip(s.t(e.published ? 'dkPublished' : 'dkDraft'), icon: e.published ? Icons.check_circle_outline : Icons.edit_outlined),
                        TextButton(key: Key('exam-results-${e.id}'), onPressed: () => widget.doors.results(context, e.id), child: Text(s.t('dkResults'))),
                      ])),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}

/// Writes one exam. What is typed is kept on the phone until it is saved, so a closed app loses nothing.
class ExamEditPage extends StatelessWidget {
  const ExamEditPage({super.key, required this.doors, required this.id});
  final ExamDoors doors;
  /// Empty for a new exam.
  final String id;

  Future<(DeskExam, List<DeskQuestion>, Subjects)> _load() async {
    final subjects = doors.subjects();
    if (id.isEmpty) return (DeskExam(), <DeskQuestion>[], await subjects);
    final e = await doors.desk.open(id);
    return (e.exam, e.questions, await subjects);
  }

  @override
  Widget build(BuildContext context) => Loaded<(DeskExam, List<DeskQuestion>, Subjects)>(
        state: doors.state,
        load: _load,
        frame: (w) => Scaffold(appBar: AppBar(title: Text(doors.state.t(id.isEmpty ? 'dkNew' : 'dkEdit'))), body: w),
        builder: (context, d, _) => _ExamEditor(doors: doors, exam: d.$1, questions: d.$2, subjects: d.$3),
      );
}

class _ExamEditor extends StatefulWidget {
  const _ExamEditor({required this.doors, required this.exam, required this.questions, required this.subjects});
  final ExamDoors doors;
  final DeskExam exam;
  final List<DeskQuestion> questions;
  final Subjects subjects;
  @override
  State<_ExamEditor> createState() => _ExamEditorState();
}

class _ExamEditorState extends State<_ExamEditor> {
  AppState get s => widget.doors.state;
  late DeskExam _e = widget.exam;
  late List<DeskQuestion> _q = [...widget.questions];
  bool _busy = false, _back = false, _dirty = false;
  /// Goes up when the fields must be built again with other words in them.
  int _round = 0;
  Timer? _later;

  /// Fixed when the page opens: saving gives a new exam its id, and the draft kept before that must still be found.
  late final String _key = '${s.user?.id ?? 'demo'}/exam-edit:${widget.exam.id}';

  @override
  void initState() {
    super.initState();
    if (_e.subject.isEmpty && widget.subjects.isNotEmpty) _e.subject = widget.subjects.first.id;
    final kept = s.drafts[_key];
    if (kept != null) {
      try {
        final j = jsonDecode(kept) as Map;
        _e = DeskExam.fromRow(j['e'] as Map);
        _q = [for (final q in j['q'] as List) DeskQuestion.fromRow(q as Map)];
        _back = _dirty = true;
      } catch (_) { s.drafts.remove(_key); }
    }
    if (_q.isEmpty) _q.add(DeskQuestion());
  }

  @override
  void dispose() {
    if (_later?.isActive ?? false) _keep();
    _later?.cancel();
    super.dispose();
  }

  void _keep() => s.drafts[_key] = jsonEncode({'e': _e.row, 'q': [for (final q in _q) q.row]});
  void _changed([VoidCallback? f]) {
    f?.call();
    _dirty = true;
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 600), _keep);
    if (f != null) setState(() {});
  }

  void _forget() { _later?.cancel(); s.drafts.remove(_key); _dirty = false; }

  void _add(List<DeskQuestion> more) {
    _changed(() {
      if (_q.length == 1 && _q.first.text.trim().isEmpty) _q.clear();
      _q.addAll(more);
      _round++;
    });
    toast(context, _n(s, 'dkAdded', more.length));
  }

  Future<void> _paste() async {
    final got = await showModalBottomSheet<List<DeskQuestion>>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _PasteSheet(state: s));
    if (got != null && mounted) _add(got);
  }

  Future<void> _ai() async {
    final got = await showModalBottomSheet<List<DeskQuestion>>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true,
        builder: (_) => _AiSheet(state: s, ask: widget.doors.ask, subject: _e.subject, grade: _e.grade));
    if (got != null && mounted) _add(got);
  }

  Future<void> _save() async {
    final clean = [for (final q in _q) if (q.text.trim().isNotEmpty) q.clean], bad = clean.indexWhere((q) => q.options.length < 2 || q.answer < 0);
    final wrong = _e.title.trim().isEmpty ? s.t('dkNeedTitle') : clean.isEmpty ? s.t('dkNeedQuestion') : bad >= 0 ? _n(s, 'dkBadQuestion', bad + 1) : null;
    if (wrong != null) return toast(context, wrong);
    setState(() => _busy = true);
    try {
      _e.id = await widget.doors.desk.save(_e, clean);
      _forget();
      if (!mounted) return;
      toast(context, s.t(_e.published ? 'dkSavedPublished' : 'dkSavedDraft'));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _keep();
      setState(() => _busy = false);
      toast(context, failText(s, e));
    }
  }

  Widget _box(String key, String value, ValueChanged<String> on, {int max = 120, int lines = 1, bool number = false}) => TextFormField(
        key: Key('$key-$_round'), initialValue: value, maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : lines + 5, keyboardType: number ? TextInputType.number : lines > 1 ? TextInputType.multiline : null,
        textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t(key), counterText: ''), onChanged: (v) { on(v); _changed(); });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, marks = _q.fold<int>(0, (t, q) => t + q.points), subjects = widget.subjects;
    return Scaffold(
      appBar: AppBar(title: Text(s.t(widget.exam.id.isEmpty ? 'dkNew' : 'dkEdit')), actions: [
        Padding(padding: const EdgeInsets.only(right: 8), child: TextButton(key: const Key('exam-save'), onPressed: _busy ? null : _save, child: Text(s.t('soSave')))),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
        if (_back && _dirty) Padding(padding: const EdgeInsets.only(bottom: 12), child: InfoBox(title: s.t('dkKept'), icon: Icons.history, child: Align(alignment: AlignmentDirectional.centerStart, child: TextButton(
          key: const Key('exam-drop'),
          onPressed: () { _forget(); Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ExamEditPage(doors: widget.doors, id: widget.exam.id))); },
          child: Text(s.t('dkKeptDrop')))))),
        _box('dkTitle', _e.title, (v) => _e.title = v),
        const SizedBox(height: 12),
        if (subjects.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(
          key: const Key('exam-subject'), isExpanded: true, initialValue: subjects.any((x) => x.id == _e.subject) ? _e.subject : null, decoration: InputDecoration(labelText: s.t('dkSubject')),
          items: [for (final x in subjects) DropdownMenuItem(value: x.id, child: Text(subjectLabel(s, x.id, subjects), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => _changed(() => _e.subject = v ?? ''))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _box('dkGrade', _e.grade, (v) => _e.grade = v, max: 30)),
          const SizedBox(width: 12),
          Expanded(child: _box('dkPass', '${_e.passMark}', (v) => _e.passMark = (int.tryParse(v) ?? 0).clamp(0, 100), max: 3, number: true)),
        ]),
        const SizedBox(height: 12),
        _box('dkMinutes', '${_e.minutes}', (v) => _e.minutes = (int.tryParse(v) ?? 0).clamp(0, 300), max: 3, number: true),
        const SizedBox(height: 12),
        _box('dkTries', '${_e.tries}', (v) => _e.tries = (int.tryParse(v) ?? 0).clamp(0, 20), max: 2, number: true),
        const SizedBox(height: 12),
        _box('dkAbout', _e.about, (v) => _e.about = v, max: 600, lines: 2),
        SwitchListTile(key: const Key('exam-published'), contentPadding: EdgeInsets.zero, value: _e.published, onChanged: (v) => _changed(() => _e.published = v), title: Text(s.t('dkPublish')), subtitle: Text(s.t('dkPublishWhat'))),
        const SizedBox(height: 12),
        Semantics(header: true, child: Text('${s.t('dkQuestions')} (${_q.length}, ${_n(s, 'dkMarksN', marks)})', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton.icon(key: const Key('exam-paste'), onPressed: _paste, icon: const Icon(Icons.content_paste), label: Text(s.t('dkPaste'))),
          if (AppConfig.live) OutlinedButton.icon(key: const Key('exam-ai'), onPressed: _ai, icon: const Icon(Icons.auto_awesome_outlined), label: Text(s.t('dkAi'))),
        ]),
        const SizedBox(height: 10),
        for (final (i, q) in _q.indexed) _question(i, q),
        OutlinedButton.icon(key: const Key('exam-add'), onPressed: () => _changed(() => _q.add(DeskQuestion())), icon: const Icon(Icons.add), label: Text(s.t('dkAddQuestion'))),
        const SizedBox(height: 16),
        FilledButton(key: const Key('exam-save-end'), onPressed: _busy ? null : _save, child: Text(s.t('dkSave'))),
      ]),
    );
  }

  Widget _question(int i, DeskQuestion q) {
    void swap(int j) => _changed(() { _q[i] = _q[j]; _q[j] = q; });
    final tt = Theme.of(context).textTheme;
    return Card(
      key: ObjectKey(q),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(_n(s, 'dkQuestionN', i + 1), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            IconButton(tooltip: s.t('dkUp'), onPressed: i == 0 ? null : () => swap(i - 1), icon: const Icon(Icons.arrow_upward)),
            IconButton(tooltip: s.t('dkDown'), onPressed: i == _q.length - 1 ? null : () => swap(i + 1), icon: const Icon(Icons.arrow_downward)),
            IconButton(key: Key('q-drop-$i'), tooltip: s.t('dkDropQuestion'), icon: const Icon(Icons.delete_outline),
                onPressed: () => _changed(() { _q.removeAt(i); if (_q.isEmpty) _q.add(DeskQuestion()); })),
          ]),
          Padding(padding: const EdgeInsets.only(right: 8), child: TextFormField(
              key: Key('q-$i-$_round'), initialValue: q.text, minLines: 1, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('dkQuestions')), onChanged: (v) { q.text = v; _changed(); })),
          const SizedBox(height: 6),
          Text(s.t('dkTick'), style: tt.bodySmall),
          RadioGroup<int>(
            groupValue: q.answer,
            onChanged: (v) => _changed(() => q.answer = v ?? 0),
            child: Column(children: [
              for (var j = 0; j < q.options.length; j++) Row(children: [
                Semantics(label: s.t('dkRight'), child: Radio<int>(key: Key('q-$i-right-$j'), value: j)),
                // the number of options is part of the key: taking one away gives the others their own words again
                Expanded(child: TextFormField(key: Key('q-$i-o-$j-${q.options.length}-$_round'), initialValue: q.options[j], decoration: InputDecoration(labelText: _n(s, 'dkOptionN', j + 1), isDense: true), onChanged: (v) { q.options[j] = v; _changed(); })),
                IconButton(tooltip: _n(s, 'dkDropOption', j + 1), onPressed: q.options.length <= 2 ? null : () => _changed(() => q.removeOption(j)), icon: const Icon(Icons.close)),
              ]),
            ]),
          ),
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
            TextButton.icon(onPressed: q.options.length >= 6 ? null : () => _changed(() => q.options.add('')), icon: const Icon(Icons.add), label: Text(s.t('dkAddOption'))),
            Padding(padding: const EdgeInsets.only(right: 8), child: SizedBox(width: 92, child: TextFormField(initialValue: '${q.points}', keyboardType: TextInputType.number, maxLength: 2, decoration: InputDecoration(labelText: s.t('dkMarks'), counterText: '', isDense: true),
                onChanged: (v) => _changed(() => q.points = (int.tryParse(v) ?? 0).clamp(0, 20))))),
          ]),
        ]),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.how, required this.children});
  final String title, how;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          const SizedBox(height: 6),
          Text(how),
          const SizedBox(height: 12),
          ...children,
        ])),
      );
}

class _PasteSheet extends StatefulWidget {
  const _PasteSheet({required this.state});
  final AppState state;
  @override
  State<_PasteSheet> createState() => _PasteSheetState();
}

class _PasteSheetState extends State<_PasteSheet> {
  final _c = TextEditingController();
  bool _none = false;
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => _Sheet(title: widget.state.t('dkPaste'), how: widget.state.t('dkPasteHow'), children: [
        TextField(key: const Key('paste-text'), controller: _c, minLines: 6, maxLines: 12, decoration: InputDecoration(hintText: 'What is the pH of pure water?\n0\n*7\n14', errorText: _none ? widget.state.t('dkPasteNone') : null, errorMaxLines: 3)),
        const SizedBox(height: 12),
        FilledButton(key: const Key('paste-go'), child: Text(widget.state.t('dkAddQuestion')), onPressed: () {
          final got = DeskQuestion.parse(_c.text);
          if (got.isEmpty) { setState(() => _none = true); } else { Navigator.pop(context, got); }
        }),
      ]);
}

class _AiSheet extends StatefulWidget {
  const _AiSheet({required this.state, required this.ask, required this.subject, required this.grade});
  final AppState state;
  final SiteCall ask;
  final String subject, grade;
  @override
  State<_AiSheet> createState() => _AiSheetState();
}

class _AiSheetState extends State<_AiSheet> {
  AppState get s => widget.state;
  final _topic = TextEditingController(), _count = TextEditingController(text: '5');
  late final _grade = TextEditingController(text: widget.grade);
  bool _busy = false;
  String _error = '';
  @override
  void dispose() { for (final c in [_topic, _count, _grade]) { c.dispose(); } super.dispose(); }

  Future<void> _go() async {
    if (_topic.text.trim().isEmpty) return setState(() => _error = s.t('dkTopicNeed'));
    setState(() { _busy = true; _error = ''; });
    try {
      final r = await widget.ask('/api/tutor', {'mode': 'questions', 'lang': s.lang.name, 'subject_id': widget.subject, 'topic': _topic.text.trim(), 'count': (int.tryParse(_count.text) ?? 5).clamp(1, 15), 'grade': _grade.text.trim()});
      final got = [for (final q in r['questions'] as List? ?? const []) if (q is Map) DeskQuestion.fromRow({...q, 'points': 1})];
      if (got.isEmpty) throw ActionFailure(s.t('dkAiNone'));
      if (mounted) Navigator.pop(context, got);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) => _Sheet(title: s.t('dkAi'), how: s.t('dkAiHow'), children: [
        TextField(key: const Key('ai-topic'), controller: _topic, maxLength: 300, decoration: InputDecoration(labelText: s.t('dkTopic'), counterText: '')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _count, maxLength: 2, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('dkHowMany'), counterText: ''))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _grade, maxLength: 30, decoration: InputDecoration(labelText: s.t('dkGrade'), counterText: ''))),
        ]),
        if (_busy || _error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_busy ? s.t('dkAiWait') : _error, style: _busy ? null : TextStyle(color: Theme.of(context).colorScheme.error)))),
        const SizedBox(height: 12),
        FilledButton(key: const Key('ai-go'), onPressed: _busy ? null : _go, child: Text(s.t('dkAiGo'))),
      ]);
}

/// Sends a table through the phone's share sheet.
Future<void> shareTable(BuildContext context, AppState s, String csv, String name) async {
  final box = context.findRenderObject() as RenderBox?;
  try {
    await s.sharer.shareText(csv, name: '${name.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')}.csv', type: 'text/csv', origin: box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size);
  } catch (e) {
    if (context.mounted) toast(context, failText(s, e));
  }
}

/// How an exam went: who took it, and which questions were hard.
class ExamResultsPage extends StatelessWidget {
  const ExamResultsPage({super.key, required this.doors, required this.id});
  final ExamDoors doors;
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = doors.state;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('dkResults')), actions: [IconButton(key: const Key('results-edit'), tooltip: s.t('dkEdit'), onPressed: () => doors.edit(context, id), icon: const Icon(Icons.edit_outlined))]),
      body: Loaded<ExamResults>(state: s, load: () => doors.desk.results(id), builder: (context, r, _) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
        Widget head(String key) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 8), child: Semantics(header: true, child: Text(s.t(key), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
          Text(r.exam.title, style: tt.titleLarge),
          Text('${s.t('dkPass')}: ${r.exam.passMark}%', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (r.rows.isEmpty) EmptyNote(s.t('dkNobody')) else ...[
            Register(columns: 2, [Figure(r.rows.length, s.t('dkStudents')), Figure(r.tries.length, s.t('dkAttempts')), Figure(r.average!, '${s.t('dkAverage')} (%)'), Figure(r.passRate!, '${s.t('dkPassRate')} (%)')]),
            head('dkBest'),
            for (final x in r.rows) Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
              key: Key('result-${x.id}'),
              onTap: doors.openStudent == null || x.name.isEmpty ? null : () => doors.openStudent!(context, x.id),
              title: Text(x.name.isEmpty ? s.t('dkGone') : x.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([if (x.grade.isNotEmpty) x.grade, s.t(x.best.passed ? 'dkPassed' : 'dkNotPassed'), _n(s, 'dkAttemptsN', x.tries), if (x.best.at != null) shortDate(x.best.at!)].join(' · ')),
              trailing: FittedBox(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${x.best.percent.round()}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: percentColor(cs, x.best.percent))),
                Text('${x.best.score} / ${x.best.outOf}', style: tt.bodySmall),
              ])),
            )),
            Builder(builder: (c) => OutlinedButton.icon(key: const Key('results-csv'), onPressed: () => shareTable(c, s, r.csv, '${r.exam.title}-results'), icon: const Icon(Icons.table_view_outlined), label: Text(s.t('dkSheet')))),
            head('dkByQuestion'),
            Text(s.t('dkByQuestionHow'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            for (final (i, q) in r.questions.indexed) MergeSemantics(child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text('${i + 1}. ${q.text}')),
                const SizedBox(width: 10),
                Text(r.rightShare(q) == null ? '–' : '${r.rightShare(q)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 5),
              LinearProgressIndicator(value: (r.rightShare(q) ?? 0) / 100, minHeight: 7, borderRadius: BorderRadius.circular(4), color: (r.rightShare(q) ?? 100) < 50 ? cs.error : cs.primary),
            ]))),
          ],
        ]);
      }),
    );
  }
}
