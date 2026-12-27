import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../kept_work.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show percentColor;

/// A row in the exam list: the title, the rules, my best score and a clear "start" or "no tries left".
class ExamTile extends StatelessWidget {
  const ExamTile({super.key, required this.state, required this.exam, required this.onTap});
  final AppState state;
  final ExamInfo exam;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, s = state;
    final best = exam.bestPercent;
    final tries = exam.unlimited ? s.t('examUnlimited') : exam.canStart ? '${s.t('examTries')}: ${exam.attemptsLeft}' : s.t('examNoTries');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: (exam.everPassed ? cs.primary : cs.secondary).withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
              child: Icon(exam.everPassed ? Icons.verified_outlined : Icons.quiz_outlined, color: exam.everPassed ? cs.primary : cs.secondary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(exam.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                const SizedBox(height: 3),
                Text('${exam.minutes == 0 ? s.t('examNoLimit') : '${exam.minutes} min'} · ${s.t('examPass')} ${exam.passMark}% · $tries',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
              ]),
            ),
            if (best != null)
              Column(children: [
                Text('${best.round()}%', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: percentColor(cs, best))),
                Text(s.t('examBest'), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
              ])
            else
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

enum _Phase { intro, loading, taking, submitting, result }

/// Takes one exam: the rules, then one question at a time with a timer, then the result and a review.
/// The database sends the paper without answers and grades the hand-in, so nothing here can reveal or change a grade.
class ExamPage extends StatefulWidget {
  const ExamPage({super.key, required this.state, required this.source, required this.exam, required this.onFinished});
  final AppState state;
  final SchoolWorkSource source;
  final ExamInfo exam;
  /// Called after an exam is handed in, so the list can show the new best score and tries.
  final VoidCallback onFinished;
  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  _Phase _phase = _Phase.intro;
  ExamPaper? _paper;
  ExamResult? _result;
  final Map<String, int> _answers = {};
  int _i = 0;
  DateTime _started = DateTime.now();
  Timer? _timer;
  int _left = 0;
  String? _error;
  bool _timeUp = false;
  /// The last hand-in got no reply: it may have arrived all the same.
  bool _unsure = false;
  KeptExam? _kept;
  /// The answers kept here had arrived already; only the reply was lost.
  bool _arrived = false;

  AppState get s => widget.state;
  ExamInfo get _info => _paper?.exam ?? widget.exam;

  @override
  void initState() {
    super.initState();
    final k = s.exams.read(widget.exam.id);
    if (k != null && widget.exam.attemptsUsed > k.used) {
      _arrived = true;
      s.exams.drop(widget.exam.id);
    } else if (k != null && !(k.answers.isEmpty && k.over(widget.exam.minutes))) {
      _kept = k;   // nothing answered in time: a fresh start
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() { _phase = _Phase.loading; _error = null; });
    try {
      final p = await widget.source.examPaper(widget.exam.id);
      if (!mounted) return;
      final kept = _kept;
      if (kept != null && p.attemptsUsed > kept.used) { await _received(); return; }   // it did arrive; only the reply was lost
      _started = kept?.started ?? DateTime.now();
      _unsure = false;
      final ids = {for (final q in p.questions) q.id};
      setState(() {
        _paper = p; _i = 0; _phase = _Phase.taking;
        _answers..clear()..addAll({for (final a in (kept?.answers ?? const <String, int>{}).entries) if (ids.contains(a.key)) a.key: a.value});
        _left = _secondsLeft();
      });
      await _keep();
      if (mounted) _runClock();
    } on ActionFailure catch (e) {
      if (mounted) setState(() { _phase = _Phase.intro; _error = e.message; });
    } catch (_) {
      if (mounted) setState(() { _phase = _Phase.intro; _error = s.t('loadError'); });
    }
  }

  int _secondsLeft() => (_info.minutes * 60 - DateTime.now().difference(_started).inSeconds).clamp(0, 1 << 30);

  Future<void> _keep() => s.exams.keep(widget.exam.id, KeptExam(started: _started, answers: Map.of(_answers), used: _paper!.attemptsUsed));

  void _runClock() {
    _timer?.cancel();
    if (_info.minutes == 0) return;
    void tick() {
      if (!mounted) return;
      setState(() => _left = _secondsLeft());
      if (_left <= 0) { _timer?.cancel(); _timeUp = true; _closeQuestions(); _submit(); }
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    if (_secondsLeft() <= 0) tick();
  }

  /// Closes "Hand in?" or "Leave?" if one is open over this page.
  void _closeQuestions() {
    final me = ModalRoute.of(context);
    if (me != null && me.isActive && !me.isCurrent) Navigator.of(context).popUntil((r) => r == me);
  }

  /// The answers were already in: say so and go back to the list.
  Future<void> _received() async {
    await s.exams.drop(widget.exam.id);
    if (!mounted) return;
    widget.onFinished();
    _closeQuestions();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('examReceived'))));
    Navigator.of(context).pop();
  }

  Future<void> _submit() async {
    if (_phase != _Phase.taking) return;
    _timer?.cancel();
    setState(() { _phase = _Phase.submitting; _error = null; });
    try {
      // the last one got no reply: ask first whether it arrived, so that no second attempt is used
      if (_unsure && (await widget.source.examPaper(widget.exam.id)).attemptsUsed > _paper!.attemptsUsed) { await _received(); return; }
      final r = await widget.source.submitExam(widget.exam.id, Map.of(_answers), _started);
      await s.exams.drop(widget.exam.id);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() { _result = r; _phase = _Phase.result; });
      widget.onFinished();
    } on ActionFailure catch (e) {
      _notSent(e.message);
    } catch (_) {
      _unsure = true;
      _notSent(s.t('examNotSent'));
    }
  }

  /// Not handed in: the answers stay, and so does the clock.
  void _notSent(String why) {
    if (!mounted) return;
    setState(() { _phase = _Phase.taking; _error = why; });
    if (!_timeUp) _runClock();
  }

  Future<void> _confirmSubmit() async {
    final p = _paper!;
    final blank = p.questions.where((q) => !_answers.containsKey(q.id)).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('examSubmit')),
        content: Text(blank == 0 ? s.t('examConfirm') : '${s.t('examConfirm')}\n\n$blank ${s.t('examUnanswered')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(s.t('examSubmit'))),
        ],
      ),
    );
    if (ok == true) _submit();
  }

  Future<void> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('examLeaveTitle')),
        content: Text(s.t('examLeaveBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('examStay'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(s.t('examLeave'))),
        ],
      ),
    );
    if (ok == true && mounted) { _timer?.cancel(); Navigator.pop(context); }
  }

  String _clock(int sec) => '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final taking = _phase == _Phase.taking || _phase == _Phase.submitting;
    return PopScope(
      canPop: !taking,
      onPopInvokedWithResult: (didPop, _) { if (!didPop && _phase == _Phase.taking) _confirmLeave(); },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.exam.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (_phase == _Phase.taking && _info.minutes > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Center(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: (_left <= 60 ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary).withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.timer_outlined, size: 16, color: _left <= 60 ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 4),
                    Text(_clock(_left), key: const Key('examClock'), style: TextStyle(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], color: _left <= 60 ? Theme.of(context).colorScheme.error : null)),
                  ]),
                )),
              ),
          ],
        ),
        body: SafeArea(child: switch (_phase) {
          _Phase.intro => _intro(context),
          _Phase.loading || _Phase.submitting => const Loading(),
          _Phase.taking => _question(context),
          _Phase.result => _resultView(context),
        }),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final cs = Theme.of(context).colorScheme, e = widget.exam;
    final over = _kept != null && _kept!.over(e.minutes);
    final tries = e.unlimited ? s.t('examUnlimited') : e.canStart ? '${e.attemptsLeft}' : s.t('examNoTries');
    Widget fact(IconData i, String k, String v) => Expanded(child: Column(children: [
          Icon(i, color: cs.primary), const SizedBox(height: 4),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), textAlign: TextAlign.center),
          Text(k, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant), textAlign: TextAlign.center),
        ]));
    return ListView(padding: const EdgeInsets.all(18), children: [
      SheetHeader(icon: Icons.quiz_outlined, title: e.title, subtitle: [if (e.subject.isNotEmpty) e.subject, if (e.grade.isNotEmpty) '${s.t('grade')} ${e.grade}'].join(' · '), color: cs.primary),
      if (e.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(e.description)),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        fact(Icons.timer_outlined, s.t('examTime'), e.minutes == 0 ? '∞' : '${e.minutes} min'),
        fact(Icons.flag_outlined, s.t('examPass'), '${e.passMark}%'),
        fact(Icons.repeat, s.t('examTries'), tries),
      ]))),
      if (e.bestPercent != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${s.t('examBest')}: ${e.bestPercent!.round()}%', style: TextStyle(fontWeight: FontWeight.w700, color: percentColor(cs, e.bestPercent!)))),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: cs.error))),
      if (_kept != null) Padding(padding: const EdgeInsets.only(top: 14), child: InfoBox(title: s.t(over ? 'examOverKept' : 'examStillHere'), icon: Icons.save_outlined, child: const SizedBox.shrink())),
      if (_arrived) Padding(padding: const EdgeInsets.only(top: 14), child: InfoBox(title: s.t('examReceived'), icon: Icons.check_circle_outline, child: const SizedBox.shrink())),
      const SizedBox(height: 18),
      FilledButton.icon(onPressed: e.canStart ? _start : null, icon: const Icon(Icons.play_arrow), label: Text(s.t(_kept == null ? 'examStart' : over ? 'examHandKept' : 'examContinue'))),
    ]);
  }

  Widget _question(BuildContext context) {
    final cs = Theme.of(context).colorScheme, p = _paper!, q = p.questions[_i], last = _i == p.questions.length - 1;
    final picked = _answers[q.id];
    return Column(children: [
      LinearProgressIndicator(value: (_i + 1) / p.questions.length, minHeight: 4),
      Expanded(child: ListView(padding: const EdgeInsets.all(18), children: [
        Text('${s.t('examQuestion')} ${_i + 1} / ${p.questions.length}  ·  ${q.points} ${s.t('points')}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(q.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.35)),
        const SizedBox(height: 16),
        for (var o = 0; o < q.options.length; o++) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: picked == o ? cs.primary.withValues(alpha: .12) : cs.surfaceContainerHighest.withValues(alpha: .5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: picked == o ? cs.primary : Colors.transparent, width: 1.6)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _timeUp ? null : () { HapticFeedback.selectionClick(); setState(() => _answers[q.id] = o); _keep(); },
              child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: picked == o ? cs.primary : cs.surface, border: Border.all(color: picked == o ? cs.primary : cs.outline)),
                    child: Text(String.fromCharCode(65 + o), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: picked == o ? cs.onPrimary : cs.onSurface))),
                const SizedBox(width: 12),
                Expanded(child: Text(q.options[o], style: const TextStyle(fontSize: 15.5))),
              ])),
            ),
          ),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: TextStyle(color: cs.error))),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(18, 6, 18, 14), child: Row(children: [
        Expanded(child: OutlinedButton(onPressed: _i == 0 ? null : () => setState(() => _i--), child: Text(s.t('examPrev')))),
        const SizedBox(width: 12),
        Expanded(flex: 2, child: last || _timeUp ? FilledButton(onPressed: _timeUp ? _submit : _confirmSubmit, child: Text(s.t('examSubmit'))) : FilledButton(onPressed: () => setState(() => _i++), child: Text(s.t('examNext')))),
      ])),
    ]);
  }

  Widget _resultView(BuildContext context) {
    final cs = Theme.of(context).colorScheme, r = _result!, p = _paper!, col = r.passed ? cs.primary : cs.error;
    return ListView(padding: const EdgeInsets.all(18), children: [
      if (_timeUp) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.t('examTimeUp'), style: TextStyle(color: cs.error, fontWeight: FontWeight.w600))),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        Text(s.t('examResult'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        SizedBox(width: 120, height: 120, child: Stack(alignment: Alignment.center, children: [
          SizedBox(width: 120, height: 120, child: CircularProgressIndicator(value: r.percent / 100, strokeWidth: 10, color: col, backgroundColor: col.withValues(alpha: .15))),
          Text('${r.percent.round()}%', key: const Key('examPercent'), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: col)),
        ])),
        const SizedBox(height: 12),
        Chip(avatar: Icon(r.passed ? Icons.check_circle : Icons.cancel, color: col, size: 18), label: Text(r.passed ? s.t('passed') : s.t('notPassed'))),
        const SizedBox(height: 4),
        Text('${r.score} / ${r.max} ${s.t('points')} · ${r.rightCount} / ${p.questions.length}', style: TextStyle(color: cs.onSurfaceVariant)),
      ]))),
      const SizedBox(height: 14),
      Text(s.t('examReview'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      if (!r.showsAnswers) Padding(padding: const EdgeInsets.only(top: 6), child: InfoBox(title: s.t('examReview'), icon: Icons.lock_outline, child: Text(s.t('examAnswersLater')))),
      const SizedBox(height: 8),
      for (var i = 0; i < p.questions.length; i++) _reviewTile(context, i, p.questions[i], r),
      const SizedBox(height: 12),
      FilledButton(onPressed: () => Navigator.pop(context), child: Text(s.t('examBackToList'))),
    ]);
  }

  Widget _reviewTile(BuildContext context, int i, ExamQuestion q, ExamResult r) {
    final cs = Theme.of(context).colorScheme;
    final chosen = r.chosen[q.id], ok = r.correct[q.id] == true, key = r.key[q.id];
    String opt(int? o) => o == null || o < 0 || o >= q.options.length ? s.t('examNotPicked') : q.options[o];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(ok ? Icons.check_circle : Icons.cancel, size: 20, color: ok ? cs.primary : cs.error),
          const SizedBox(width: 8),
          Expanded(child: Text('${i + 1}. ${q.text}', style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        Text('${s.t('examYourPick')}: ${opt(chosen)}', style: TextStyle(color: ok ? cs.primary : cs.error)),
        if (!ok && key != null) Text('${s.t('examRight')}: ${opt(key)}', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
      ])),
    );
  }
}
