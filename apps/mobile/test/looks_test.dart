// The looks a person or a school can choose: readable in every look and colour, the right one wins, and what a school leaves out.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/looks.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/routes.dart';
import 'package:supademy_mobile/schools.dart';
import 'package:supademy_mobile/screens/home.dart';
import 'package:supademy_mobile/screens/looks.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

const student = Profile(id: 's1', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', schoolId: 'sch');
const green = School(id: 'sch', slug: 'tana', name: 'Tana', color: 0xFF14532D, look: SchoolLook(on: true, skin: 'lake', corners: 'round', hide: {'tutors', 'challenges'}));

Future<AppState> state({Profile? user, Map<String, Object> kept = const {}}) async {
  SharedPreferences.setMockInitialValues(kept);
  final p = await SharedPreferences.getInstance();
  return AppState(DemoAuth(p), p)..user = user;
}

void main() {
  test('every look, with its own colour and with every colour one can choose, stays readable by day and by night', () {
    for (final l in looks) {
      expect(hasAllLanguages('look_${l.id}'), isTrue, reason: l.id);
      for (final c in <Color?>[null, for (final x in lookColours) Color(x), const Color(0xFFFFFF00), const Color(0xFF000000), const Color(0xFFFFFFFF)]) {
        for (final b in Brightness.values) {
          final cs = supademyTheme(b, LookChoice(skin: l.id, color: c)).colorScheme, why = '${l.id} $c $b';
          expect(contrast(cs.primary, cs.onPrimary), greaterThanOrEqualTo(4.5), reason: 'button $why');
          expect(contrast(cs.onPrimaryContainer, cs.primaryContainer), greaterThanOrEqualTo(4.5), reason: 'chosen place $why');
          expect(contrast(cs.onSurface, cs.surface), greaterThanOrEqualTo(7), reason: 'words $why');
          for (final paper in [cs.surface, cs.surfaceContainerLow, cs.surfaceContainerHigh]) {
            expect(contrast(cs.onSurfaceVariant, paper), greaterThanOrEqualTo(4.5), reason: 'quiet words $why');
          }
        }
      }
    }
  });

  test('the person\'s own choice wins over the school\'s, and the school\'s over Supademy\'s', () async {
    final s = await state(user: student);
    expect(s.look, const LookChoice());
    s.useSchool(green);
    expect(s.look, const LookChoice(skin: 'lake', corners: 'round', color: Color(0xFF14532D)));
    await s.setLook(corners: 'square');
    expect(s.look.corners, 'square');
    await s.setLook(skin: 'coffee');   // a look of one's own brings its own colour
    expect(s.look, const LookChoice(skin: 'coffee', corners: 'square'));
    await s.setLook(accent: lookColours[3]);
    expect(s.look.color, Color(lookColours[3]));
    await s.resetLook();
    expect(s.look.skin, 'lake');
    s.user = null;
    expect(s.look, const LookChoice());   // the school's look goes with the person
    expect(s.leaves('tutors'), isFalse);
  });

  test('a look is remembered, and the school\'s is there without a network', () async {
    final first = await state(user: student);
    await first.setLook(accent: lookColours[2]);
    first.useSchool(green);
    final p = await SharedPreferences.getInstance();
    await Future<void>.delayed(Duration.zero);
    final again = AppState(DemoAuth(p), p)..user = student;
    again.readSchool = (_) async => throw const NoNetwork();
    await again.loadSchoolLook();
    expect(again.accent, lookColours[2]);
    expect(again.look.skin, 'lake');
    expect(again.leaves('challenges'), isTrue);
    again.user = const Profile(id: 'x', username: 'x', fullName: 'X', role: 'student', schoolId: 'other');
    expect(again.schoolLook, isNull);
  });

  test('a school that has not switched its look on changes nothing', () async {
    final s = await state(user: student);
    s.readSchool = (id) async => School(id: id, slug: 't', name: 'T', color: 0xFF14532D, look: const SchoolLook(skin: 'lake', hide: {'tutors'}));
    await s.loadSchoolLook();
    expect(s.look, const LookChoice());
    expect(s.leaves('tutors'), isFalse);
  });

  test('saving a school\'s look keeps what only the website knows', () {
    final home = homeOf({'stats': true, 'banner': 'Welcome', 'look': {'on': false, 'font': 'x'}}, const School(id: 'a', slug: 'a', name: 'A', hides: {'news'}, look: SchoolLook(on: true, skin: 'violet', hide: {'explore'})));
    expect(home['banner'], 'Welcome');
    expect((home['stats'], home['news']), (true, false));
    expect(home['look'], {'on': true, 'font': 'x', 'skin': 'violet', 'corners': '', 'hide': ['explore']});
    expect(SchoolLook.fromHome(home).hide, {'explore'});
    expect(SchoolLook.fromHome({'look': 'nonsense'}).on, isFalse);
  });

  testWidgets('what a school does not use is not on Home', (t) async {
    final s = await state(user: student);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: HomeTab(state: s, go: (_) {}, open: (_, _) {}, openCompete: () {}))));
    await t.pumpAndSettle();
    expect(find.text('Compete'), findsOneWidget);
    s.useSchool(green);
    await t.pumpAndSettle();
    expect(find.text('Compete'), findsNothing);
    expect(find.text('Tutors'), findsNothing);
    expect(find.text('Explore'), findsOneWidget);
  });

  for (final (lang, scale) in const [(Lang.en, 1.0), (Lang.am, 1.6), (Lang.om, 2.0)]) {
    testWidgets('the look page on a small phone, ${lang.name} at $scale: each choice shows at once', (t) async {
      t.view.physicalSize = const Size(340, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await state();
      await s.setLang(lang);
      await t.pumpWidget(ListenableBuilder(listenable: s, builder: (_, _) => MaterialApp(theme: supademyTheme(Brightness.light, s.look), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!), home: LookPage(state: s))));
      await t.pumpAndSettle();
      Future<void> press(String key) async {
        await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(find.byKey(Key(key)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }
      Color button() => Theme.of(t.element(find.byType(Scaffold))).colorScheme.primary;
      final first = button();
      await press('look-pick-coffee');
      expect(s.skin, 'coffee');
      expect(button(), isNot(first));
      await press('accent-1');
      expect(s.accent, lookColours[1]);
      await press('corners-round');
      expect(LookShape.of(t.element(find.byType(ListView))).card, 22);
      await press('look-reset');
      expect(button(), first);
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    });
  }

  test('links of the old and the new name, and a school\'s own address', () {
    final r = RouteTable.parse('{"routes": []}', siteUrl: 'https://supademy.netlify.app');
    for (final a in ['supademy://competition/x1', 'askolar://competition/x1', 'https://supademy.com/#competition/x1', 'https://www.supademy.com/c/x1', 'https://askolar.netlify.app/#competition/x1', 'https://tana.supademy.com/#competition/x1']) {
      expect(r.normalize(a), 'competition/x1', reason: a);
    }
    expect(r.normalize('https://tana.supademy.com/'), 's/tana');
    for (final a in ['https://supademy.com.evil.example/#home', 'https://evil-supademy.com/#home', 'https://a.b.supademy.com/#home', 'https://supademy.org/#home']) {
      expect(r.normalize(a), isNull, reason: a);
    }
  });

  test('messages of the database say the new name', () {
    expect(nameNow('Ask a parent to make an Askolar account'), 'Ask a parent to make a Supademy account');
    expect(const ActionFailure('The Askolar team will answer').message, 'The Supademy team will answer');
  });
}
