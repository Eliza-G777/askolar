import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';

enum _Phase { intro, loading, taking, submitting, result }

/// A competition's quiz, taken in the app with the website's own database functions: the clock starts there, the questions come
/// without the answers, and the hand-in is marked there. In a team only the captain hands in (the database says so too).
class CompQuizPage extends StatefulWidget {
  const CompQuizPage({super.key, required this.state, required this.source, required this.comp, required this.canHandIn});
  final AppState state;
  final CompeteSource source;
  final Competition comp;
  final bool canHandIn;

  /// Answers kept while the app is open, so leaving the quiz and coming back does not lose them. Keyed by person and competition.
  static final kept = <String, Map<String, int>>{};
  @override
  State<CompQuizPage> createState() => _CompQuizPageState();
}

class _CompQuizPageState extends State<CompQuizPage> {
  _Phase _phase = _Phase.intro;
  List<ExamQuestion> _qs = const [];
  QuizResult? _result;
  int _i = 0;
  DateTime? _ends;
  Timer? _timer;
  int _left = 0;
  String? _error;
  bool _timeUp = false;

  AppState get s => widget.state;
  late final Map<String, int> _answers = CompQuizPage.kept.putIfAbsent('${widget.state.user?.id}|${widget.comp.id}', () => {});

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.loading;
      _error = null;
    });
    try {
      final started = await widget.source.startQuiz(widget.comp.id);
      final qs = await widget.source.quizQuestions(widget.comp.id);
      if (!mounted) return;
      if (qs.isEmpty) {
        setState(() {
          _phase = _Phase.intro;
          _error = s.t('quizNoQuestions');
        });
        return;
      }
      // the earlier of: my minutes from when I started, and the competition's own end
      final mine = widget.comp.minutes > 0 ? started.add(Duration(minutes: widget.comp.minutes)) : null;
      final close = widget.comp.endsAt;
      _ends = mine == null ? close : (close != null && close.isBefore(mine) ? close : mine);
      setState(() {
        _qs = qs;
        _i = 0;
        _phase = _Phase.taking;
      });
      _tick();
      if (_ends != null) _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } on ActionFailure catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.intro;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _Phase.intro;
          _error = s.t('loadError');
        });
      }
    }
  }

  void _tick() {
    final end = _ends;
    if (!mounted || end == null) return;
    final left = end.difference(DateTime.now()).inSeconds;
    setState(() => _left = left < 0 ? 0 : left);
    if (left <= 0 && _phase == _Phase.taking) {
      _timer?.cancel();
      _timeUp = true;
      if (widget.canHandIn) _submit();
    }
  }

  Future<void> _submit() async {
    if (_phase != _Phase.taking) return;
    setState(() => _phase = _Phase.submitting);
    try {
      final r = await widget.source.submitQuiz(widget.comp.id, Map.of(_answers));
      if (!mounted) return;
      _timer?.cancel();
      CompQuizPage.kept.remove('${s.user?.id}|${widget.comp.id}');
      HapticFeedback.mediumImpact();
      setState(() {
        _result = r;
        _phase = _Phase.result;
      });
    } on ActionFailure catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.taking;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _Phase.taking;
          _error = s.t('rollSaveError');
        });
      }
    }
  }

  Future<bool> _ask(String title, String body, String no, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
            FilledButton(key: const Key('quiz-confirm'), onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ],
        ),
      ) ==
      true;

  Future<void> _confirmSubmit() async {
    final blank = _qs.where((q) => !_answers.containsKey(q.id)).length;
    final body = blank == 0 ? s.t('examConfirm') : '${s.t('examConfirm')}\n\n$blank ${s.t('examUnanswered')}';
    if (await _ask(s.t('quizHandIn'), body, s.t('cancel'), s.t('quizHandIn'))) _submit();
  }

  Future<void> _confirmLeave() async {
    if (await _ask(s.t('quizLeaveTitle'), s.t('quizLeaveBody'), s.t('examStay'), s.t('examLeave')) && mounted) {
      _timer?.cancel();
      Navigator.pop(context);
    }
  }

  String _clock(int sec) => sec >= 3600 ? '${sec ~/ 3600}:${((sec % 3600) ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}' : '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final taking = _phase == _Phase.taking || _phase == _Phase.submitting;
    // a countdown of days (a quiz without its own minutes) says nothing useful: show it for the last three hours only
    final showClock = _phase == _Phase.taking && _ends != null && (widget.comp.minutes > 0 || _left <= 3 * 3600);
    final urgent = _left <= 60 ? cs.error : cs.primary;
    return PopScope(
      canPop: !taking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _phase == _Phase.taking) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.comp.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (showClock)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: urgent.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.timer_outlined, size: 16, color: urgent),
                      const SizedBox(width: 4),
                      Text(_clock(_left), key: const Key('quiz-clock'), style: TextStyle(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], color: urgent)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: switch (_phase) {
            _Phase.intro => _intro(context),
            _Phase.loading || _Phase.submitting => const Center(child: CircularProgressIndicator()),
            _Phase.taking => _question(context),
            _Phase.result => _resultView(context),
          },
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(18), children: [
      SheetHeader(icon: Icons.quiz_outlined, title: widget.comp.title, subtitle: widget.comp.subject, color: cs.primary),
      const SizedBox(height: 16),
      if (widget.comp.minutes > 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('compMinutes').replaceFirst('{n}', '${widget.comp.minutes}'), style: const TextStyle(fontWeight: FontWeight.w700))),
      Text(s.t('quizRules')),
      if (!widget.canHandIn) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('quizCaptain'), style: TextStyle(color: cs.onSurfaceVariant))),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: cs.error))),
      const SizedBox(height: 18),
      FilledButton.icon(key: const Key('quiz-go'), onPressed: _start, icon: const Icon(Icons.play_arrow), label: Text(s.t('quizStart'))),
    ]);
  }

  Widget _question(BuildContext context) {
    final cs = Theme.of(context).colorScheme, q = _qs[_i], last = _i == _qs.length - 1;
    final picked = _answers[q.id];
    return Column(children: [
      LinearProgressIndicator(value: _qs.where((x) => _answers.containsKey(x.id)).length / _qs.length, minHeight: 4),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(18), children: [
          Text('${s.t('examQuestion')} ${_i + 1} / ${_qs.length}  ·  ${q.points} ${s.t('points')}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(q.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.35)),
          const SizedBox(height: 16),
          for (var o = 0; o < q.options.length; o++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: picked == o ? cs.primary.withValues(alpha: .12) : cs.surfaceContainerHighest.withValues(alpha: .5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: picked == o ? cs.primary : Colors.transparent, width: 1.6)),
                child: InkWell(
                  key: Key('quiz-option-$o'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _answers[q.id] = o);
                  },
                  child: Semantics(
                    selected: picked == o,
                    button: true,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(picked == o ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: picked == o ? cs.primary : cs.onSurfaceVariant),
                        const SizedBox(width: 12),
                        Expanded(child: Text('${String.fromCharCode(65 + o)}. ${q.options[o]}', style: const TextStyle(fontSize: 15.5))),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          if (_timeUp && !widget.canHandIn) Text(s.t('quizCaptain'), style: TextStyle(color: cs.error)),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: TextStyle(color: cs.error))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
        child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: _i == 0 ? null : () => setState(() => _i--), child: Text(s.t('examPrev')))),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: !last
                ? FilledButton(key: const Key('quiz-next'), onPressed: () => setState(() => _i++), child: Text(s.t('examNext')))
                : FilledButton(key: const Key('quiz-hand-in'), onPressed: widget.canHandIn ? _confirmSubmit : null, child: Text(s.t('quizHandIn'))),
          ),
        ]),
      ),
    ]);
  }

  Widget _resultView(BuildContext context) {
    final cs = Theme.of(context).colorScheme, r = _result!;
    final percent = r.max > 0 ? (100 * r.score / r.max).round() : 0;
    String n(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
    return ListView(padding: const EdgeInsets.all(18), children: [
      if (_timeUp) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.t('examTimeUp'), style: TextStyle(color: cs.error, fontWeight: FontWeight.w600))),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(width: 120, height: 120, child: CircularProgressIndicator(value: percent / 100, strokeWidth: 10, color: cs.primary, backgroundColor: cs.primary.withValues(alpha: .15))),
                Text('$percent%', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: cs.primary)),
              ]),
            ),
            const SizedBox(height: 14),
            Text(s.t('quizScore').replaceFirst('{s}', n(r.score)).replaceFirst('{m}', n(r.max)), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            if (r.rank > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('quizRank').replaceFirst('{n}', '${r.rank}'), textAlign: TextAlign.center)),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(key: const Key('quiz-done'), onPressed: () => Navigator.pop(context), child: Text(s.t('quizBack'))),
    ]);
  }
}
