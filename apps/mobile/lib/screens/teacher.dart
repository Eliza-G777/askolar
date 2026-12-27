import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'judge.dart';
import 'photos.dart';
import 'learn.dart' show EmptyNote, percentColor;
import 'roll.dart';
import 'sessions.dart' show shortDate;
import 'school_office.dart' show ClassDoors;

String _when(DateTime? d) => d == null ? '' : shortDate(d);

/// The teacher's dashboard: classes, work waiting for a mark, and how the latest exams went.
/// With [markingOnly] it is the Marking place: just what waits for a mark, and the website for the rest.
class TeacherTab extends StatefulWidget {
  const TeacherTab({super.key, required this.state, required this.live, required this.demo, this.onToMark, this.changed, this.markingOnly = false, this.openSite, this.classes, this.openCourses});
  final AppState state;
  final TeacherSource live;
  final TeacherSource demo;
  final bool markingOnly;

  /// Opens a class, and makes new ones.
  final ClassDoors? classes;

  /// Opens the courses this teacher writes.
  final VoidCallback? openCourses;

  /// Told when a mark was saved, so Classes and Marking both read again.
  final ValueNotifier<int>? changed;

  /// Opens a page of the website inside the app.
  final void Function(String route, String title)? openSite;

  /// Told how many pieces of work wait for a mark, so the bottom bar can show a badge on Classes and Marking.
  final ValueChanged<int>? onToMark;
  @override
  State<TeacherTab> createState() => _TeacherTabState();
}

class _TeacherTabState extends State<TeacherTab> {
  late Future<TeacherData> _data;
  String? _for;
  AppState get s => widget.state;
  TeacherSource get _src => AppConfig.live ? widget.live : widget.demo;

  @override
  void initState() {
    super.initState();
    widget.changed?.addListener(_reload);
  }

  @override
  void dispose() {
    widget.changed?.removeListener(_reload);
    super.dispose();
  }

  void _takeRoll() {
    HapticFeedback.selectionClick();
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RollPage(state: s, source: _src)));
  }

  void _plan() {
    final key = s.user?.id ?? 'demo';
    if (key == _for) return;
    _for = key;
    _data = _track(_src.load());
  }

  Future<TeacherData> _track(Future<TeacherData> f) => f.then((d) {
        widget.onToMark?.call(d.toMark.length);
        widget.state.outbox.flush();   // the read worked, so what waits may go now
        return d;
      });

  void _reload() => setState(() {
        _data = _track(_src.load());
      });

  Future<void> _confirmTeam(TeamToConfirm t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(t.team),
        content: Text(s.t('confirmTeamAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(s.t('cancel'))),
          FilledButton(key: const Key('confirm-team-yes'), onPressed: () => Navigator.pop(dctx, true), child: Text(s.t('confirmTeam'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _src.confirmTeam(t.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('teamConfirmed'))));
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ActionFailure ? e.message : s.t('loadError'))));
    }
  }

  Future<void> _open(ToMark w) async {
    HapticFeedback.selectionClick();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => MarkSheet(state: s, source: _src, work: w),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('markSaved'))));
      final changed = widget.changed;
      if (changed == null) { _reload(); } else { changed.value++; }
    }
  }

  Future<void> _answer(LectureQuestion q) async {
    HapticFeedback.selectionClick();
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AnswerSheet(state: s, source: _src, question: q),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('answerSent'))));
      final changed = widget.changed;
      if (changed == null) { _reload(); } else { changed.value++; }
    }
  }

  @override
  Widget build(BuildContext context) {
    _plan();
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        if (!widget.markingOnly) ...[
          Text(s.t('teachTitle'), style: tt.headlineSmall),
          const SizedBox(height: 6),
          Text(s.t('teachHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ],
        if (_src.isDemo) ...[const SizedBox(height: 10), InfoBox(title: s.t('sample'), icon: Icons.info_outline, child: Text(s.t('teachSample')))],
        const SizedBox(height: 14),
        FutureBuilder<TeacherData>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Loading();
            if (snap.hasError) return LoadError(text: s.t('teachLoadError'), again: s.t('retry'), onRetry: _reload);
            final d = snap.data!;
            final waiting = [
              _Title(s.t('toMarkTitle')),
              if (d.toMark.isEmpty)
                EmptyNote(s.t('nothingToMark'))
              else
                for (final w in d.toMark)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => _open(w),
                      leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: cs.error.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.edit_note, color: cs.error)),
                      title: Text(w.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text([if (w.student.isNotEmpty) w.student, _when(w.submittedAt)].where((x) => x.isNotEmpty).join(' · ')),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
              if (d.questions.isNotEmpty) ...[
                _Title(s.t('questionsTitle')),
                for (final q in d.questions)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      key: Key('question-${q.id}'),
                      onTap: () => _answer(q),
                      leading: Icon(Icons.forum_outlined, color: cs.primary),
                      title: Text(q.body, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600), maxLines: 3, overflow: TextOverflow.ellipsis),
                      subtitle: Text([q.lesson, q.student].where((x) => x.isNotEmpty).join(' · ')),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
              ],
              if (d.teams.isNotEmpty) ...[
                _Title(s.t('teamsToConfirm')),
                for (final t in d.teams)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.team, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        Text([t.competition, t.forName].where((x) => x.isNotEmpty).join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(t.members.join(', '), style: tt.bodySmall),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.tonal(key: Key('confirm-team-${t.id}'), onPressed: () => _confirmTeam(t), child: Text(s.t('confirmTeam'))),
                        ),
                      ]),
                    ),
                  ),
              ],
              if (d.judging.isNotEmpty) ...[
                _Title(s.t('judgingTitle')),
                for (final j in d.judging)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      key: Key('judge-comp-${j.id}'),
                      leading: Icon(Icons.gavel, color: cs.primary),
                      title: Text(j.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => JudgePage(state: s, source: _src, comp: j))),
                    ),
                  ),
              ],
            ];
            if (widget.markingOnly) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ...waiting,
                if (widget.openSite != null) Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton.icon(
                    key: const Key('gradebook'),
                    onPressed: () => widget.openSite!('#my/academy/gradebook', s.t('gbTitlePage')),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: Text(s.t('gbTitlePage')),
                  ),
                ),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Register(columns: 2, [
                Figure(d.classes.length, s.t('classes')),
                Figure(d.students, s.t('teachStudents')),
                Figure(d.toMark.length, s.t('teachToMark'), color: d.toMark.isEmpty ? null : cs.error),
                Figure(d.publishedExams, s.t('teachExams')),
              ]),
              if (_src.isDemo || (s.user?.schoolId.isNotEmpty ?? false)) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton.tonalIcon(key: const Key('take-attendance'), onPressed: _takeRoll, icon: const Icon(Icons.checklist), label: Text(s.t('takeRoll')))),
              ],
              if (widget.openSite != null) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(key: const Key('teach-exams'), onPressed: () => widget.openSite!('#exams', s.t('dkExams')), icon: const Icon(Icons.quiz_outlined), label: Text(s.t('dkExams')))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(key: const Key('teach-students'), onPressed: () => widget.openSite!('#students', s.t('dkStudents')), icon: const Icon(Icons.groups_outlined), label: Text(s.t('dkStudents')))),
                ]),
              ],
              if (widget.openCourses != null) ...[
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: OutlinedButton.icon(key: const Key('teach-courses'), onPressed: widget.openCourses, icon: const Icon(Icons.menu_book_outlined), label: Text(s.t('ceWriteCourses')))),
              ],
              ...waiting,
              _Title(s.t('myClasses')),
              if (widget.classes != null) Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton.icon(
                  key: const Key('class-new'), icon: const Icon(Icons.add), label: Text(s.t('clNew')),
                  onPressed: () async { final id = await widget.classes!.edit(context, null); if (id != null && context.mounted) widget.classes!.open(context, id); }),
              ),
              if (d.classes.isEmpty) EmptyNote(s.t('teachNoClasses')) else for (final c in d.classes) _ClassCard(state: s, c: c, onTap: widget.classes == null ? null : () => widget.classes!.open(context, c.id)),
              _Title(s.t('recentExams')),
              if (d.recent.isEmpty)
                EmptyNote(s.t('teachNoAttempts'))
              else
                for (final a in d.recent)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(a.passed ? Icons.check_circle : Icons.timelapse, color: a.passed ? cs.primary : atNight(cs.brightness, const Color(0xFFB07A10))),
                      title: Text(a.exam, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text(_when(a.at)),
                      trailing: Text('${a.percent}%', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: percentColor(cs, a.percent))),
                    ),
                  ),
            ]);
          },
        ),
      ]),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.state, required this.c, this.onTap});
  final VoidCallback? onTap;
  final AppState state;
  final TeachClass c;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(key: Key('teach-class-${c.id}'), onTap: onTap, child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: cs.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.groups_2_outlined, color: cs.primary)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
            Text('${c.students} ${state.t('teachStudents').toLowerCase()}${c.grade.isEmpty ? '' : ' · ${state.t('grade')} ${c.grade}'}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ])),
          if (c.code.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.copy, size: 16),
              label: Text(c.code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
              tooltip: state.t('classCode'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: c.code));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.t('copied'))));
              },
            ),
        ]),
      )),
    );
  }
}

/// Read what a student handed in, then give a mark and a comment.
/// One question from a lecture, and the box for the answer. The student is told when it is sent.
class AnswerSheet extends StatefulWidget {
  const AnswerSheet({super.key, required this.state, required this.source, required this.question});
  final AppState state;
  final TeacherSource source;
  final LectureQuestion question;
  @override
  State<AnswerSheet> createState() => _AnswerSheetState();
}

class _AnswerSheetState extends State<AnswerSheet> {
  final _answer = TextEditingController();
  String? _error;
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_answer.text.trim().isEmpty) {
      setState(() => _error = s.t('writeAnswer'));
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await widget.source.answerQuestion(widget.question.id, _answer.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ActionFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = s.t('loadError');
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SheetHeader(icon: Icons.forum_outlined, title: q.lesson, subtitle: [q.student, _when(q.askedAt)].where((x) => x.isNotEmpty).join(' · ')),
          const SizedBox(height: 12),
          Text(q.body),
          const SizedBox(height: 14),
          TextField(key: const Key('answer-text'), controller: _answer, minLines: 3, maxLines: 8, maxLength: 4000, decoration: InputDecoration(labelText: s.t('answerLabel'), alignLabelWithHint: true, border: const OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(key: const Key('answer-send'), onPressed: _busy ? null : _send, child: Text(s.t('answerSend')))),
        ]),
      ),
    );
  }
}

class MarkSheet extends StatefulWidget {
  const MarkSheet({super.key, required this.state, required this.source, required this.work});
  final AppState state;
  final TeacherSource source;
  final ToMark work;
  @override
  State<MarkSheet> createState() => _MarkSheetState();
}

class _MarkSheetState extends State<MarkSheet> {
  final _mark = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void dispose() {
    _mark.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final g = int.tryParse(_mark.text.trim());
    if (g == null || g < 0 || g > widget.work.points) {
      setState(() => _error = s.t('markRange').replaceAll('{n}', '${widget.work.points}'));
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await widget.source.mark(widget.work, g, _note.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ActionFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.work;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SheetHeader(icon: Icons.edit_note, title: w.title, subtitle: [if (w.student.isNotEmpty) w.student, _when(w.submittedAt)].where((x) => x.isNotEmpty).join(' · ')),
          const SizedBox(height: 12),
          InfoBox(title: s.t('studentAnswer'), icon: Icons.notes, child: Text(w.answer.isEmpty ? '–' : w.answer)),
          if (w.files.isNotEmpty) ...[
            const SizedBox(height: 10),
            PhotoStrip(load: widget.source.photo, tapToLoad: s.lowData ? s.t('photoTap') : null, paths: w.files, gone: s.t('photoGone')),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _mark,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: s.t('markLabel').replaceAll('{n}', '${w.points}'), border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          TextField(controller: _note, maxLines: 3, decoration: InputDecoration(labelText: s.t('markComment'), border: const OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _save, child: Text(s.t('markSave')))),
        ]),
      ),
    );
  }
}
