import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/levels.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/levels.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NoLine extends DemoLevels {
  bool list = true;
  @override
  Future<List<SubjectLevel>> levels() async => list ? super.levels() : throw const NoNetwork();
  @override
  Future<void> collect() async => throw const NoNetwork();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a row of the database becomes a level, and the way to the next one is counted by the same rules', () {
    final l = SubjectLevel.fromJson({'subject_id': 'physics', 'labs_total': 10, 'labs_opened': 5, 'labs_completed': 1, 'exams_passed': 0, 'avg_best': 0, 'level': 0});
    expect((l.subject, l.labs, l.opened, l.toNext), ('physics', 10, 5, .5));
    expect(const SubjectLevel(subject: 'x', labs: 9, done: 9, passed: 1, level: 1).toNext, 1);
    expect(const SubjectLevel(subject: 'x', labs: 9, passed: 2, best: 85, level: 2).toNext, 1);
    expect(const SubjectLevel(subject: 'x', labs: 9, level: 3).toNext, 1);
    expect(const SubjectLevel(subject: 'x').toNext, 0);
  });

  test('a certificate waits when a reached level has none, not when it was collected', () {
    const l = SubjectLevel(subject: 'physics', labs: 9, level: 2);
    expect(l.waiting(const [Certificate(code: 'a', subjectId: 'physics', level: 1)]), isTrue);
    expect(l.waiting(const [Certificate(code: 'a', subjectId: 'physics', level: 1), Certificate(code: 'b', subjectId: 'physics', level: 2)]), isFalse);
    expect(const SubjectLevel(subject: 'physics', labs: 9).waiting(const []), isFalse);
  });

  Future<AppState> open(WidgetTester t, LevelSource src, [Lang lang = Lang.en]) async {
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance());
    await s.setLang(lang);
    await t.pumpWidget(MaterialApp(home: LevelsPage(state: s, source: src, openLabs: () {}, openExams: () {})));
    await t.pumpAndSettle();
    return s;
  }

  testWidgets('an earned certificate is collected once and then listed', (t) async {
    await open(t, DemoLevels());
    expect(find.text('You earned a new certificate!'), findsOneWidget);
    await t.tap(find.byKey(const Key('collect-certificate')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('collect-certificate')), findsNothing);
    await t.scrollUntilVisible(find.text('BRS-BIOL-1-3A9F0B'), 200, scrollable: find.byType(Scrollable).first);
  });

  testWidgets('without a network collecting says so and offers it again; a list that cannot load has a retry', (t) async {
    final src = NoLine();
    await open(t, src);
    await t.tap(find.byKey(const Key('collect-certificate')));
    await t.pumpAndSettle();
    expect(find.textContaining('needs internet'), findsOneWidget);
    expect(find.byKey(const Key('collect-certificate')), findsOneWidget);
    src.list = false;
    await t.pumpWidget(const SizedBox());
    await open(t, src);
    expect(find.text('Try again'), findsOneWidget);
    src.list = true;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(find.text('Your levels'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, DemoLevels(), lang);
      await t.drag(find.byType(ListView), const Offset(0, -1500));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
