import 'package:supademy_mobile/explore_data.dart' show Club;
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart' show pictureBytes;
import 'package:supademy_mobile/schools.dart';
import 'package:supademy_mobile/screens/schools.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/share.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sharer implements ShareTool {
  _Sharer(this.said);
  final List<String> said;
  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async => said.add(text);
  @override
  Future<void> shareFile(String path, {required String type, Rect? origin}) async {}
  @override
  Future<void> shareText(String text, {required String name, required String type, Rect? origin}) async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a school row: a bad colour falls back, the place is said once, and search finds the Amharic name', () {
    final s = School.fromRow({'id': '1', 'slug': 'x', 'name': 'Entoto', 'name_am': 'እንጦጦ', 'city': 'Addis Ababa', 'region': 'Addis Ababa', 'color': 'red;'});
    expect((s.color, s.place, s.teacherRequests), (0xFF3F51A0, 'Addis Ababa', true));
    expect(s.matches('እንጦ', ''), isTrue);
    expect(s.matches('entoto', 'Amhara'), isFalse);
    expect(School.fromRow({'color': '#0f766e'}).color, 0xFF0F766E);
  });

  test('what a school hides, and its pictures: only one kept in the row is shown', () {
    final s = School.fromRow({'home': {'stats': false, 'news': true}, 'listed': false, 'logo': 'https://example.com/a.png'});
    expect([s.hides, s.listed], [{'stats'}, false]);
    expect(pictureBytes(s.logo), isNull);
    expect(School.fromRow({'name': 'X'}).hides, isEmpty);
  });

  test('the site\'s simple writing reads as plain text', () {
    expect(plainWriting('## Fees\r\nPay **early**\n- bus\n* food'), 'Fees\nPay early\n• bus\n• food');
  });

  Future<List<String>> open(WidgetTester t, [Lang lang = Lang.en, String? slug]) async {
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance()), web = <String>[];
    await s.setLang(lang);
    s.sharer = _Sharer(web);
    Widget page(String slug) => SchoolPage(state: s, source: DemoSchools(), slug: slug, onSignIn: () {}, openClub: (_, c) => web.add('club:$c'),
        clubs: (id) async => id == 'demo-school' ? const [Club(id: 'c', slug: 'robotics-club', name: 'Robotics club')] : const []);
    await t.pumpWidget(MaterialApp(home: slug == null
        ? SchoolsPage(state: s, source: DemoSchools(), page: page, onBring: () => web.add('bring'))
        : page(slug)));
    await t.pumpAndSettle();
    return web;
  }

  testWidgets('find a school, open it, read its whole page, open a club, and share it', (t) async {
    final web = await open(t);
    await t.enterText(find.byKey(const Key('school-search')), 'bahir');
    await t.pumpAndSettle();
    expect(find.text('Entoto Demo Academy'), findsNothing);
    await t.tap(find.byKey(const Key('school-tana-demo')));
    await t.pumpAndSettle();
    expect(find.text('412'), findsOneWidget);   // how many students, as the school shows it
    expect(find.text('About the school'), findsOneWidget);
    await t.ensureVisible(find.text('Admissions'));
    await t.tap(find.text('Admissions'));
    await t.pumpAndSettle();
    expect(find.textContaining('last report card'), findsOneWidget);
    final club = find.byKey(const Key('school-club-robotics-club'));
    await t.scrollUntilVisible(club, 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(club);
    await t.pumpAndSettle();
    await t.tap(club);
    await t.tap(find.byKey(const Key('school-share')));
    await t.pumpAndSettle();
    expect(web, ['club:robotics-club', contains('tana-demo')]);
  });

  testWidgets('a school that is gone says so, and a search with no match too', (t) async {
    await open(t, Lang.en, 'nobody');
    expect(find.textContaining('not on Supademy any more'), findsOneWidget);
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
