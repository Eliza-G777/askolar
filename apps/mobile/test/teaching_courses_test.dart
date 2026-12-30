import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/screens/teaching_courses.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Closed extends DemoMarket {
  @override
  Future<void> setPlace(String courseId, String userId, String status) async => throw const ActionFailure('This course is not open');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester t, CourseMarket m, [Lang lang = Lang.en]) async {
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance());
    await s.setLang(lang);
    await t.pumpWidget(MaterialApp(home: TeachingCoursesPage(state: s, market: m, openSite: (_, _) {})));
    await t.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  test('rows of the database: what waits, a draft, and an unpaid fee', () {
    final c = OwnCourse.fromJson({'id': 'x', 'title': 'Algebra', 'waiting': 2, 'to_confirm': 1, 'published': false});
    expect((c.course.info.title, c.waiting, c.toConfirm, c.published), ('Algebra', 2, 1, false));
    final p = CoursePerson.fromJson({'user_id': 'u', 'name': 'Hana M.', 'status': 'active', 'fee_met': false, 'done': 3, 'note': null});
    expect((p.name, p.done, p.feeMet, p.note), ('Hana M.', 3, false, ''));
  });

  testWidgets('a tutor gives a place, and the number waiting goes', (t) async {
    await open(t, DemoMarket());
    expect(find.textContaining('1 waiting for an answer'), findsOneWidget);
    await tapKey(t, 'own-demo-c-chem');
    expect(find.text('Students (2)'), findsOneWidget);
    await tapKey(t, 'give-p1');
    expect(find.text('Nobody is waiting.'), findsOneWidget);
    expect(find.text('Students (3)'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('waiting for an answer'), findsNothing);
  });

  testWidgets('saying no and ending a place both ask first', (t) async {
    await open(t, DemoMarket());
    await tapKey(t, 'own-demo-c-chem');
    await tapKey(t, 'no-p1');
    await t.tap(find.text('Not yet'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('give-p1')), findsOneWidget);
    await tapKey(t, 'end-p2');
    await tapKey(t, 'sure-yes');
    expect(find.text('Students (1)'), findsOneWidget);
  });

  testWidgets('a refusal by the database is shown, and the request stays', (t) async {
    await open(t, Closed());
    await tapKey(t, 'own-demo-c-chem');
    await tapKey(t, 'give-p1');
    expect(find.textContaining('not open'), findsOneWidget);
    expect(find.byKey(const Key('give-p1')), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, DemoMarket(), lang);
      await tapKey(t, 'own-demo-c-chem');
      await t.drag(find.byType(ListView), const Offset(0, -2500));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
