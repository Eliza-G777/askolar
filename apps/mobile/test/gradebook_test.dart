import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/levels.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/school_office.dart';
import 'package:supademy_mobile/screens/levels.dart';
import 'package:supademy_mobile/screens/school_office.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _teacher = Profile(id: 'p2', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school');

class _Offline extends DemoMarkBook {
  @override
  Future<void> saveScores(String testId, Map<String, num?> scores) async => throw const NoNetwork();
}

class _NoClasses extends DemoMarkBook {
  @override
  Future<List<MarkClass>> classes(Profile me) async => const [];
}

void main() {
  Future<AppState> show(WidgetTester t, Widget Function(AppState) page, {Lang lang = Lang.en, Size size = const Size(400, 1400), double text = 1, bool dark = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final prefs = await SharedPreferences.getInstance(), s = AppState(DemoAuth(prefs), prefs)..user = _teacher;
    await s.setLang(lang);
    await t.pumpWidget(MaterialApp(
        theme: supademyTheme(dark ? Brightness.dark : Brightness.light),
        home: Builder(builder: (context) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: page(s)))));
    await t.pumpAndSettle();
    return s;
  }

  test('a typed mark is read, and anything else is refused', () {
    expect(readMark(' 17,5 ', 20), (value: 17.5, ok: true));
    expect(readMark('', 20), (value: null, ok: true));
    expect(readMark('20', 20), (value: 20, ok: true));
    for (final bad in ['21', '-1', 'abc', '1.2.3', 'NaN', 'Infinity']) { expect(readMark(bad, 20).ok, isFalse, reason: bad); }
    expect(plainNumber(17.0), '17');
    expect(plainNumber(16.5), '16.5');
  });

  test('the result is weighted, and leaves out hidden and unmarked tests, like the report card', () {
    const quiz = Assessment(title: 'q', outOf: 20, weight: 5), test1 = Assessment(title: 't', outOf: 40, weight: 20), hidden = Assessment(title: 'h', outOf: 10, weight: 50, shown: false);
    expect(weightedPercent([(quiz, 18), (test1, 33)]), 84);           // (5 × 0.9 + 20 × 0.825) / 25
    expect(weightedPercent([(quiz, 18), (test1, null), (hidden, 0)]), 90);
    expect(weightedPercent([(hidden, 10)]), isNull);
    expect(weightedPercent(const []), isNull);
    expect(weightedPercent([(const Assessment(title: 'free', outOf: 10, weight: 0), 10)]), isNull);
  });

  testWidgets('a teacher writes marks, and the average and the results follow', (t) async {
    final book = DemoMarkBook();
    await show(t, (s) => GradebookPage(state: s, book: book));
    expect(find.textContaining('2 of 3 marked'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);                          // Liya
    await t.tap(find.byKey(const Key('test-a2')));
    await t.pumpAndSettle();
    final save = find.byKey(const Key('scores-save'));
    expect(t.widget<FilledButton>(save).onPressed, isNull);            // nothing changed yet
    await t.enterText(find.byKey(const Key('score-p5')), '41');
    await t.pumpAndSettle();
    expect(find.text('A number from 0 to 40'), findsOneWidget);
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    await t.enterText(find.byKey(const Key('score-p5')), '36,5');
    await t.enterText(find.byKey(const Key('score-p4')), '');          // takes the mark away
    await t.pumpAndSettle();
    expect(find.text('Save (2)'), findsOneWidget);
    await t.tap(save);
    await t.pumpAndSettle();
    final got = (await book.sheet('c11')).scores['a2']!;
    expect(got, {'p3': 33, 'p5': 36.5});
    expect(find.text('Marks saved'), findsOneWidget);
    expect(find.textContaining('2 of 3 marked'), findsOneWidget);
  });

  testWidgets('without a network the marks stay in their boxes, and leaving asks first', (t) async {
    await show(t, (s) => GradebookPage(state: s, book: _Offline()));
    await t.tap(find.byKey(const Key('test-a2')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('score-p5')), '30');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('scores-save')));
    await t.pumpAndSettle();
    expect(find.text('No connection. Try again when you are online.'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('score-p5'))).controller!.text, '30');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Your changes are not saved.'), findsOneWidget);
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gb-class')), findsOneWidget);
  });

  testWidgets('a test is added, checked, changed and deleted', (t) async {
    final book = DemoMarkBook();
    await show(t, (s) => GradebookPage(state: s, book: book));
    await t.tap(find.byKey(const Key('gbAdd')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Give it a title.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-gbTitle')), 'Chapter 4 test');
    await t.enterText(find.byKey(const Key('f-gbOutOf')), '0');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('The points must be between 1 and 1000.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-gbOutOf')), '25');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Chapter 4 test'), findsOneWidget);
    final made = (await book.sheet('c11')).tests.last;
    expect((made.outOf, made.weight, made.termId, made.shown), (25, 10, 't1', true));   // in the term that was open
    await t.tap(find.byKey(Key('edit-${made.id}')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('Chapter 4 test'), findsNothing);
  });

  testWidgets('another class and term show their own tests; no classes says what to do', (t) async {
    await show(t, (s) => GradebookPage(state: s, book: DemoMarkBook()));
    await t.tap(find.byKey(const Key('gb-term')));
    await t.pumpAndSettle();
    await t.tap(find.text('Semester 2').last);
    await t.pumpAndSettle();
    expect(find.text('Chapter 3 test'), findsNothing);
    await t.tap(find.byKey(const Key('gb-class')));
    await t.pumpAndSettle();
    await t.tap(find.text('Grade 9 maths').last);
    await t.pumpAndSettle();
    expect(find.textContaining('No tests or tasks here yet'), findsOneWidget);
    await show(t, (s) => GradebookPage(key: UniqueKey(), state: s, book: _NoClasses()));
    expect(find.textContaining('You have no classes yet'), findsOneWidget);
  });

  testWidgets('a student sees their own marks, never a hidden test', (t) async {
    await show(t, (s) => Scaffold(body: ListView(children: [TestMarks(state: s, book: DemoMarkBook())])));
    expect(find.text('Result so far: 84%'), findsOneWidget);
    await t.tap(find.text('Grade 11 chemistry'));
    await t.pumpAndSettle();
    expect(find.text('33 / 40'), findsOneWidget);
    expect(find.textContaining('Look at question 7 again'), findsOneWidget);
    expect(find.text('Titration in the lab'), findsNothing);
  });

  testWidgets('a certificate is checked by its code', (t) async {
    await show(t, (s) => CertificateCheckPage(state: s, source: DemoLevels()));
    await t.enterText(find.byKey(const Key('cc-code')), 'NO-SUCH-CODE');
    await t.tap(find.byKey(const Key('cc-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cc-none')), findsOneWidget);
    await t.enterText(find.byKey(const Key('cc-code')), 'brs-phys-1-7c1d2e ');
    await t.tap(find.byKey(const Key('cc-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cc-none')), findsNothing);
    expect(find.text('Liya Tesfaye'), findsOneWidget);
    await show(t, (s) => CertificateCheckPage(key: UniqueKey(), state: s, source: DemoLevels(), code: 'BRS-PHYS-1-7C1D2E'));   // from a link
    expect(find.byKey(const Key('cc-found')), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('the gradebook fits a small phone with large text (${lang.name})', (t) async {
      await show(t, (s) => GradebookPage(state: s, book: DemoMarkBook()), lang: lang, size: const Size(320, 640), text: 2, dark: true);
      await t.scrollUntilVisible(find.byKey(const Key('test-a2')), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(const Key('test-a2')));
      await t.pumpAndSettle();
      await t.tap(find.text('Chapter 3 test'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('scores-save')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
