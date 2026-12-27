import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/schools.dart';
import 'package:askolar_mobile/screens/schools.dart';
import 'package:askolar_mobile/services.dart';
import 'package:askolar_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a school row: a bad colour falls back, the place is said once, and search finds the Amharic name', () {
    final s = School.fromRow({'id': '1', 'slug': 'x', 'name': 'Entoto', 'name_am': 'እንጦጦ', 'city': 'Addis Ababa', 'region': 'Addis Ababa', 'color': 'red;'});
    expect((s.color, s.place, s.teacherRequests), (0xFF3F51A0, 'Addis Ababa', true));
    expect(s.matches('እንጦ', ''), isTrue);
    expect(s.matches('entoto', 'Amhara'), isFalse);
    expect(School.fromRow({'color': '#0f766e'}).color, 0xFF0F766E);
  });

  test('the site\'s simple writing reads as plain text', () {
    expect(plainWriting('## Fees\r\nPay **early**\n- bus\n* food'), 'Fees\nPay early\n• bus\n• food');
  });

  Future<List<String>> open(WidgetTester t, [Lang lang = Lang.en, String? slug]) async {
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance()), web = <String>[];
    await s.setLang(lang);
    await t.pumpWidget(MaterialApp(home: slug == null
        ? SchoolsPage(state: s, source: DemoSchools(), openSite: (r, _) => web.add(r), onSignIn: () {})
        : SchoolPage(state: s, source: DemoSchools(), slug: slug, openSite: (r, _) => web.add(r), onSignIn: () {})));
    await t.pumpAndSettle();
    return web;
  }

  testWidgets('find a school, open it, read its page, and go to its website', (t) async {
    final web = await open(t);
    await t.enterText(find.byKey(const Key('school-search')), 'bahir');
    await t.pumpAndSettle();
    expect(find.text('Entoto Demo Academy'), findsNothing);
    await t.tap(find.byKey(const Key('school-tana-demo')));
    await t.pumpAndSettle();
    expect(find.text('About the school'), findsOneWidget);
    await t.ensureVisible(find.text('Admissions'));
    await t.tap(find.text('Admissions'));
    await t.pumpAndSettle();
    expect(find.textContaining('last report card'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('school-web')), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('school-web')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('school-web')));
    expect(web, ['#s/tana-demo']);
  });

  testWidgets('a school that is gone says so, and a search with no match too', (t) async {
    await open(t, Lang.en, 'nobody');
    expect(find.textContaining('not on Askolar any more'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t);
    await t.enterText(find.byKey(const Key('school-search')), 'zzz');
    await t.pumpAndSettle();
    expect(find.textContaining('No school matches'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final slug in [null, 'tana-demo']) {
        await t.pumpWidget(const SizedBox());
        await open(t, lang, slug);
        await t.drag(find.byType(ListView), const Offset(0, -900));
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView), const Offset(0, -2500));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
}
