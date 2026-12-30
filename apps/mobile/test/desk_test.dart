import 'dart:convert';

import 'package:supademy_mobile/classroom.dart';
import 'package:supademy_mobile/exam_desk.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/exam_desk.dart';
import 'package:supademy_mobile/screens/student_desk.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/site_calls.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/student_desk.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _teacher = Profile(id: 'demo-teacher', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school');

void main() {
  late AppState s;
  late DemoExamDesk desk;
  late DemoStudentDesk students;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    s = AppState(DemoAuth(prefs), prefs)..user = _teacher;
    desk = DemoExamDesk();
    students = DemoStudentDesk();
  });

  ExamDoors doors() => ExamDoors(state: s, desk: desk, classroom: DemoClassroom(() => _teacher));
  Future<void> show(WidgetTester t, Widget page, {double scale = 1, double height = 2400}) async {
    t.view.physicalSize = Size(360, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: supademyTheme(Brightness.light), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!), home: page));
    await t.pumpAndSettle();
  }

  test('pasted questions follow the rules of the website', () {
    final q = DeskQuestion.parse('1. What is the pH of pure water?\na) 0\nb) *7\nc) 14\n\nOnly one line\n\nWhich gas?\r\nOxygen\r\n*Carbon dioxide');
    expect(q.map((x) => x.text), ['What is the pH of pure water?', 'Which gas?']);
    expect(q.first.options, ['0', '7', '14']);
    expect(q.map((x) => x.answer), [1, 1]);
  });

  test('an empty option is left out and the tick stays with its option', () {
    final q = DeskQuestion(text: ' a ', options: ['', 'x', '', 'y'], answer: 3).clean;
    expect([q.text, q.options, q.answer], ['a', ['x', 'y'], 1]);
    expect(DeskQuestion(options: ['x', ''], answer: 1).clean.answer, -1);
    final r = DeskQuestion(options: ['a', 'b', 'c'], answer: 2)..removeOption(0);
    expect([r.options, r.answer], [['b', 'c'], 1]);
  });

  test('results keep the best attempt of each student and share out each question', () async {
    final r = await desk.results('dx1');
    expect(r.rows.map((x) => (x.name, x.best.percent, x.tries)), [('Liya Tesfaye', 100, 2), ('Dawit Alemu', 75, 1), ('Hana Mekonnen', 25, 1)]);
    expect((r.average, r.passRate), (67, 67));
    expect(r.rightShare(r.questions[1]), 50);
    expect(r.rightShare(DeskQuestion(id: 'new')), isNull);
    expect(csvText([['=1+1', 'a "b"', -2]]), '\uFEFF"\'=1+1","a ""b""","-2"');
  });

  test('a student row counts the best score of each exam once', () {
    final r = StudentRow.of({'id': 'a', 'full_name': 'A'}, labs: [{'completed': true, 'last_at': '2026-01-02T10:00:00Z'}, {'completed': false}], tries: [
      {'exam_id': 'x', 'percent': '40', 'passed': false, 'submitted_at': '2026-01-01T10:00:00Z'}, {'exam_id': 'x', 'percent': 80, 'passed': true}, {'exam_id': 'y', 'percent': 60, 'passed': false},
    ]);
    expect((r.labs, r.exams, r.passed, r.average), (1, 2, 1, 70));
    expect(r.last!.toUtc(), DateTime.utc(2026, 1, 2, 10));
    expect(peopleFrom('Abebe Kebede\n\n Hana , Grade 9\n,x', 'Grade 10'), [(name: 'Abebe Kebede', grade: 'Grade 10'), (name: 'Hana', grade: 'Grade 9')]);
  });

  test('the server gets the login in a header, and its refusal is shown in its words', () async {
    late http.Request sent;
    MockClient says(int code, String body) => MockClient((r) async { sent = r; return http.Response(body, code); });
    expect(await callSite('/api/users', {'action': 'reset'}, client: says(200, '{"password":"x"}'), token: 'tok'), {'password': 'x'});
    expect([sent.headers['X-Brana-Auth'], sent.url.path, sent.url.query, jsonDecode(sent.body)], ['tok', '/api/users', '', {'action': 'reset'}]);
    await expectLater(callSite('/a', {}, client: says(403, '{"error":"No"}'), token: ''), throwsA(isA<ActionFailure>().having((e) => e.raw, 'raw', 'No')));
    await expectLater(callSite('/a', {}, client: says(502, '<html>'), token: ''), throwsA(isA<NoNetwork>()));
  });

  testWidgets('a teacher writes an exam, and it is in the list', (t) async {
    await show(t, ExamDeskPage(doors: doors()));
    expect(find.text('Forces and motion'), findsOneWidget);
    await t.tap(find.byKey(const Key('exam-new')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('exam-save')));
    await t.pump();
    expect(find.text('Give the exam a title'), findsOneWidget);
    await t.enterText(find.byKey(const Key('dkTitle-0')), 'Water');
    await t.tap(find.byKey(const Key('exam-paste')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('paste-text')), 'What is the pH of pure water?\n0\n*7\n14');
    await t.tap(find.byKey(const Key('paste-go')));
    await t.pumpAndSettle();
    expect(find.text('What is the pH of pure water?'), findsOneWidget);
    await t.tap(find.byKey(const Key('exam-published')));
    await t.pump(const Duration(seconds: 1));
    expect(s.drafts['demo-teacher/exam-edit:'], contains('Water'));
    await t.tap(find.byKey(const Key('exam-save')));
    await t.pumpAndSettle();
    expect(find.text('Water'), findsOneWidget);
    expect(s.drafts, isEmpty);
    final saved = await desk.open((await desk.exams()).first.id);
    expect([saved.exam.published, saved.questions.single.options, saved.questions.single.answer], [true, ['0', '7', '14'], 1]);
  });

  testWidgets('what was typed is back after the page closed, and can be dropped', (t) async {
    await show(t, ExamEditPage(doors: doors(), id: 'dx2'));
    await t.enterText(find.byKey(const Key('dkTitle-0')), 'Half written');
    await t.pump(const Duration(seconds: 1));
    await show(t, const SizedBox());
    await show(t, ExamEditPage(doors: doors(), id: 'dx2'));
    expect(find.text('Half written'), findsOneWidget);
    await t.tap(find.byKey(const Key('exam-drop')));
    await t.pumpAndSettle();
    expect(find.text('Half written'), findsNothing);
    expect(find.text('Quadratic equations'), findsOneWidget);
  });

  testWidgets('copy makes a draft; delete asks first', (t) async {
    await show(t, ExamDeskPage(doors: doors()));
    await t.tap(find.byKey(const Key('exam-menu-dx1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Copy'));
    await t.pumpAndSettle();
    expect(find.text('Forces and motion (copy)'), findsOneWidget);
    expect((await desk.exams()).first.published, isFalse);
    await t.tap(find.byKey(const Key('exam-menu-dx1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect((await desk.exams()).length, 3);
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect((await desk.exams()).map((e) => e.id), isNot(contains('dx1')));
  });

  testWidgets('students: find, open, rename, new password, new logins', (t) async {
    await show(t, StudentsPage(state: s, desk: students));
    await t.enterText(find.byKey(const Key('students-find')), 'hana');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await t.tap(find.byKey(const Key('student-st3')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('student-edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sheet-name')), 'Hana M. Bekele');
    await t.tap(find.byKey(const Key('sheet-go')));
    await t.pumpAndSettle();
    expect(find.text('Hana M. Bekele'), findsOneWidget);
    await t.tap(find.byKey(const Key('student-reset')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.textContaining('demo-4821'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await show(t, StudentsPage(key: UniqueKey(), state: s, desk: students));
    await t.tap(find.byKey(const Key('students-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sheet-names')), 'Kebede Alemu, Grade 9');
    await t.tap(find.byKey(const Key('sheet-go')));
    await t.pumpAndSettle();
    expect(find.text('Kebede Alemu'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('the desk fits a small phone with large letters (${lang.name})', (t) async {
      s.lang = lang;
      for (final page in [ExamDeskPage(doors: doors()), ExamEditPage(doors: doors(), id: 'dx1'), ExamResultsPage(doors: doors(), id: 'dx1'), StudentsPage(state: s, desk: students), StudentPage(state: s, desk: students, id: 'st1')]) {
        await show(t, page, scale: 1.6, height: 6000);
        expect(t.takeException(), isNull, reason: '${page.runtimeType}');
        await show(t, const SizedBox());
      }
    });
  }
}
