import 'dart:io';

import 'package:supademy_mobile/kept_work.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/exams.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One exam on a server that can be out of reach, or can take a hand-in and lose the reply.
class ShakyLine extends DemoSchoolWork {
  bool off = false, loseReply = false;
  int used = 0, sends = 0;
  Map<String, int>? got;
  static const exam = ExamInfo(id: 'x1', title: 'Motion check', minutes: 10, maxAttempts: 2);
  static const qs = [ExamQuestion(id: 'a', text: 'First?', options: ['One', 'Two'], points: 1), ExamQuestion(id: 'b', text: 'Second?', options: ['Three', 'Four'], points: 1)];
  @override
  Future<ExamPaper> examPaper(String examId) async {
    if (off) throw const SocketException('off');
    return ExamPaper(exam: exam, questions: qs, attemptsUsed: used);
  }

  @override
  Future<ExamResult> submitExam(String examId, Map<String, int> answers, DateTime started) async {
    sends++;
    if (off) throw const SocketException('off');
    used++;
    got = answers;
    if (loseReply) throw const SocketException('reply lost');
    return ExamResult.fromJson({'percent': 100, 'score': 2, 'max_score': 2, 'passed': true, 'detail': [], 'answers_key': {}});
  }
}

const liya = Profile(id: 's1', username: 'demo.liya', fullName: 'Liya', role: 'student');
const yared = Profile(id: 's2', username: 'demo.yared', fullName: 'Yared', role: 'student');

void main() {
  late AppState s;
  late ShakyLine line;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    s = AppState(DemoAuth(await SharedPreferences.getInstance()), await SharedPreferences.getInstance())..user = liya;
    line = ShakyLine();
  });

  Future<void> open(WidgetTester t, [ExamInfo exam = ShakyLine.exam]) async {
    await t.pumpWidget(MaterialApp(key: UniqueKey(), home: Builder(builder: (c) => Scaffold(body: TextButton(child: const Text('list'), onPressed: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ExamPage(state: s, source: line, exam: exam, onFinished: () {}))))))));
    await t.tap(find.text('list'));
    await t.pumpAndSettle();
  }

  Future<void> handIn(WidgetTester t) async {
    await t.tap(find.text(s.t('examSubmit')));
    await t.pumpAndSettle();
    await t.tap(find.text(s.t('examSubmit')).last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  testWidgets('a phone that closes the app keeps the answers and the clock, for that student only', (t) async {
    await open(t);
    await t.tap(find.text('Start exam'));
    await t.pumpAndSettle();
    await t.tap(find.text('Two'));
    await t.pump();
    final began = s.exams.read('x1')!.started;
    await t.pumpWidget(const SizedBox());   // closed
    s.user = yared;
    await open(t);
    expect(find.text('Start exam'), findsOneWidget);
    s.user = liya;
    await open(t);
    expect(find.text(s.t('examStillHere')), findsOneWidget);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(s.exams.read('x1')!.answers, {'a': 1});
    expect(s.exams.read('x1')!.started, began);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a hand-in without a network keeps the paper; the next one is marked and clears it', (t) async {
    await open(t);
    await t.tap(find.text('Start exam'));
    await t.pumpAndSettle();
    await t.tap(find.text('Two'));
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pump();
    line.off = true;
    await handIn(t);
    expect(find.text(s.t('examNotSent')), findsOneWidget);
    expect(find.byKey(const Key('examClock')), findsOneWidget);
    expect(s.exams.read('x1')!.answers, {'a': 1});
    line.off = false;
    await handIn(t);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('examPercent')), findsOneWidget);
    expect(line.got, {'a': 1});
    expect(line.used, 1);
    expect(s.exams.read('x1'), isNull);
  });

  testWidgets('a hand-in whose reply was lost never uses a second attempt', (t) async {
    await open(t);
    await t.tap(find.text('Start exam'));
    await t.pumpAndSettle();
    await t.tap(find.text('One'));
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pump();
    line.loseReply = true;
    await handIn(t);
    expect(find.text(s.t('examNotSent')), findsOneWidget);
    await handIn(t);
    await t.pumpAndSettle();
    expect(line.sends, 1);
    expect(find.text(s.t('examReceived')), findsOneWidget);
    expect(find.text('list'), findsOneWidget);
    expect(s.exams.read('x1'), isNull);
  });

  testWidgets('the last attempt arrived, the reply was lost and the app was closed: it says they were received', (t) async {
    await s.exams.keep('x1', KeptExam(started: DateTime.now(), answers: const {'a': 1}, used: 1));
    await open(t, const ExamInfo(id: 'x1', title: 'Motion check', minutes: 10, maxAttempts: 2, attemptsUsed: 2));
    expect(find.text(s.t('examReceived')), findsOneWidget);
    expect(find.text(s.t('examStillHere')), findsNothing);
    expect(s.exams.read('x1'), isNull);
    // the same with an attempt left: a fresh start, not the old answers
    await s.exams.keep('x1', KeptExam(started: DateTime.now(), answers: const {'a': 1}, used: 0));
    await open(t, const ExamInfo(id: 'x1', title: 'Motion check', minutes: 10, maxAttempts: 2, attemptsUsed: 1));
    expect(find.text('Start exam'), findsOneWidget);
  });

  testWidgets('time runs out with a question open on top: the page is never left stuck', (t) async {
    final over = DateTime.now().add(const Duration(seconds: 8));
    await s.exams.keep('x1', KeptExam(started: over.subtract(const Duration(minutes: 10)), answers: const {'a': 1}, used: 0));
    await open(t);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pump();
    line.loseReply = true;
    await handIn(t);
    expect(find.text(s.t('examNotSent')), findsOneWidget);
    // the reply was lost, so the next hand-in asks first; time runs out while "Hand in?" is open
    await t.tap(find.text(s.t('examSubmit')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.runAsync(() => Future<void>.delayed(over.difference(DateTime.now()) + const Duration(milliseconds: 300)));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('list'), findsOneWidget);
    expect(find.text(s.t('examReceived')), findsOneWidget);
    expect(line.sends, 1);
  });

  testWidgets('time ran out while the app was closed: the kept answers are handed in, unchanged', (t) async {
    await s.exams.keep('x1', KeptExam(started: DateTime.now().subtract(const Duration(days: 1)), answers: const {'b': 0}, used: 0));
    line.off = true;
    await open(t);
    expect(find.text(s.t('examOverKept')), findsOneWidget);
    line.off = false;
    await t.tap(find.text('Hand in my answers'));
    await t.pumpAndSettle();
    expect(line.got, {'b': 0});
    expect(find.byKey(const Key('examPercent')), findsOneWidget);
    // begun, nothing answered, long over: a fresh start
    await s.exams.keep('x1', KeptExam(started: DateTime.now().subtract(const Duration(days: 1)), answers: const {}, used: 1));
    await open(t);
    expect(find.text('Start exam'), findsOneWidget);
  });

  test('an answer being typed is still there when the app opens again, and goes at sign-out', () async {
    final prefs = await SharedPreferences.getInstance();
    s.drafts['s1/w1'] = 'half a sentence';
    expect(Drafts(prefs)['s1/w1'], 'half a sentence');
    s.drafts.clear();
    expect(Drafts(prefs), isEmpty);
  });
}
