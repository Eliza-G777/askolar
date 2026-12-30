import 'dart:convert';

import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/schools.dart';
import 'package:supademy_mobile/screens/sign_up.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/sign_up.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers what was sent, and answers as told.
class _Service implements SignUpService {
  _Service(this.real);
  final SignUpService real;
  Object? fail;
  final sent = <SignUpDraft>[];
  @override
  Future<SignedUp> create(SignUpDraft d) {
    sent.add(d);
    if (fail != null) return Future.error(fail!);
    return real.create(d);
  }
}

void main() {
  const good = SignUpDraft(kind: 'student', fullName: 'Hana Bekele', username: 'hana.b', password: 'blue-river', again: 'blue-river', code: 'DEMO11');

  group('the form', () {
    test('a username from the name, and only the letters the service keeps', () {
      expect(SignUpDraft.suggest('Liya Tesfaye'), 'liya.t');
      expect(SignUpDraft.suggest('Liya'), 'liya');
      expect(SignUpDraft.suggest('ሊያ ተስፋዬ'), '');
      expect(SignUpDraft.suggest(' '), '');
      expect(SignUpDraft.cleanName('Ab C!9_-.'), 'abc9_-.');
    });
    test('the first thing that is still wrong, for each kind of person', () {
      SignUpDraft d(String kind, {String code = '', bool alone = false, String school = '', String sname = '', String phone = '', String name = 'Hana Bekele', String user = 'hana.b', String pass = 'blue-river', String? again}) =>
          SignUpDraft(kind: kind, code: code, alone: alone, school: school, schoolName: sname, phone: phone, fullName: name, username: user, password: pass, again: again ?? pass);
      expect(good.problem, isNull);
      expect(d('student').problem, 'suNeedCode');
      expect(d('student', alone: true).problem, isNull);
      expect(d('student', alone: true, pass: 'sixsix').problem, isNull);
      expect(d('student', alone: true, pass: 'five5').problem, 'suNeedPass6');
      for (final k in signUpKinds.skip(1)) { expect(d(k, school: 's', sname: 'Tana', phone: '1', pass: 'seven77').problem, 'suNeedPass8', reason: k); }
      expect(d('teacher').problem, 'suNeedSchool');
      expect(d('school', phone: '1').problem, 'suNeedSchoolName');
      expect(d('school', sname: 'Tana').problem, 'suNeedReach');
      expect(d('parent', name: 'H').problem, 'suNeedName');
      expect(d('parent', user: 'ሀና').problem, 'suNeedUser');
      expect(d('parent', again: 'other').problem, 'suNotSame');
    });
    test('what is sent holds only what that kind of person was asked', () {
      expect(good.body, {'as': 'student', 'full_name': 'Hana Bekele', 'username': 'hana.b', 'password': 'blue-river', 'independent': false, 'code': 'DEMO11', 'grade': ''});
      expect(const SignUpDraft(kind: 'student', alone: true, code: 'OLD').body['code'], '');
      expect(const SignUpDraft(kind: 'tutor', code: 'X', school: 'y', subject: 'Maths').body, {'as': 'tutor', 'full_name': '', 'username': '', 'password': '', 'code': '', 'subject': 'Maths'});
      expect(const SignUpDraft(kind: 'teacher', school: 'tana', code: ' T7 ').body, containsPair('school', 'tana'));
      expect((const SignUpDraft(kind: 'school', schoolName: 'Tana', phone: '09').body['school']! as Map)['name'], 'Tana');
    });
  });

  group('the service', () {
    Future<Object?> answer(int status, Object body, {SignUpDraft d = good}) async {
      final s = LiveSignUp(client: MockClient((_) async => http.Response.bytes(utf8.encode(body is String ? body : jsonEncode(body)), status)));
      try { return await s.create(d); } catch (e) { return e; }
    }
    test('asks the website\'s own sign-up service, over https, with nothing in the address', () async {
      late http.Request seen;
      final s = LiveSignUp(client: MockClient((r) async { seen = r; return http.Response(jsonEncode({'ok': true, 'username': 'hana.b', 'role': 'student', 'class_name': 'Physics'}), 200); }));
      expect(await s.create(good), (username: 'hana.b', role: 'student', className: 'Physics'));
      expect('${seen.method} ${seen.url}', 'POST https://supademy.netlify.app/api/signup');
      expect(jsonDecode(seen.body), good.body);
    });
    test('a refusal is known by its reason; one that is not known keeps its words', () async {
      String? word(Object? e) => (e as SignUpRefused).word;
      expect(word(await answer(409, {'error': 'The username “hana.b” is already taken.'})), 'suTaken');
      expect(word(await answer(400, {'error': 'That username is already taken.'})), 'suTaken');
      expect(word(await answer(404, {'error': 'No class has that code. Check it with your teacher.'})), 'suNoClass');
      expect(word(await answer(403, {'error': 'Sign-up is closed.'})), 'suClosed');
      expect(word(await answer(403, {'error': 'Tana adds teachers with its teacher code only. Ask your school admin for it.'})), 'suCodeOnly');
      expect(word(await answer(502, '<html>Bad gateway</html>')), 'suTrouble');
      final other = await answer(500, {'error': 'Could not create the account. Please try again.'}) as SignUpRefused;
      expect((other.word, other.message), (null, 'Could not create the account. Please try again.'));
      for (final w in ['suTaken', 'suNoClass', 'suClosed', 'suCodeOnly', 'suTrouble', 'suBadTeacherCode', 'suSlow']) { expect(hasAllLanguages(w), isTrue, reason: w); }
    });
    test('no connection is told apart from a refusal', () async {
      final s = LiveSignUp(client: MockClient((_) async => throw http.ClientException('no route')));
      await expectLater(s.create(good), throwsA(isA<NoNetwork>()));
    });
  });

  late AppState state;
  late _Service service;
  late List<String> web;
  late int done;
  Future<void> open(WidgetTester t, {String kind = '', Lang lang = Lang.en, Size size = const Size(400, 900), double text = 1}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final prefs = await SharedPreferences.getInstance(), auth = DemoAuth(prefs);
    state = AppState(auth, prefs);
    await state.setLang(lang);
    service = _Service(DemoSignUp(auth));
    web = [];
    done = 0;
    await t.pumpWidget(MaterialApp(
        theme: supademyTheme(Brightness.light),
        home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(
            onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => SignUpPage(state: state, service: service, schools: DemoSchools(), kind: kind, openSite: (r, _) => web.add(r), onDone: () => done++))),
            child: const Text('start')))))));
    await t.tap(find.text('start'));
    await t.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester t, String key) async {
    final f = find.byKey(Key(key));
    // a field above what is on the screen: back to the top first
    if (f.evaluate().isEmpty) { await t.drag(find.byType(Scrollable).first, const Offset(0, 3000)); await t.pumpAndSettle(); }
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, Map<String, String> words) async {
    for (final e in words.entries) {
      final f = find.byKey(Key('su-${e.key}'));
      if (f.evaluate().isEmpty) { await t.drag(find.byType(Scrollable).first, const Offset(0, 3000)); await t.pumpAndSettle(); }
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 160, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(f);
      await t.enterText(f, e.value);
    }
    await t.pumpAndSettle();
  }

  testWidgets('a student with a class code: the username suggests itself, a wrong code says so, and it ends signed in', (t) async {
    await open(t);
    for (final k in signUpKinds) { await t.scrollUntilVisible(find.byKey(Key('kind-$k')), 100, scrollable: find.byType(Scrollable).first); }
    await tapOn(t, 'kind-student');
    await tapOn(t, 'su-send');
    expect(find.text(tr(Lang.en, 'suNeedCode')), findsOneWidget);
    expect(service.sent, isEmpty);
    await type(t, {'code': 'NOPE1', 'name': 'Hana Bekele'});
    expect(t.widget<TextField>(find.byKey(const Key('su-user'))).controller!.text, 'hana.b');
    await type(t, {'pass': 'blue-river', 'again': 'blue-river'});
    await tapOn(t, 'su-send');
    expect(find.text('No class has that code. Check it with your teacher.'), findsOneWidget);
    expect(state.user, isNull);
    await type(t, {'code': 'demo11'});
    await tapOn(t, 'su-send');
    expect(state.user?.username, 'hana.b');
    expect(state.user?.role, 'student');
    expect(done, 1);
    expect(find.textContaining('You joined'), findsOneWidget);
  });

  testWidgets('a username that is taken, and a username the person typed themselves is left alone', (t) async {
    await open(t, kind: 'parent');
    await type(t, {'user': 'Demo.Liya', 'name': 'Hana Bekele', 'pass': 'blue-river', 'again': 'blue-river'});
    expect(t.widget<TextField>(find.byKey(const Key('su-user'))).controller!.text, 'demo.liya');
    await tapOn(t, 'su-send');
    expect(find.text(tr(Lang.en, 'suTaken')), findsOneWidget);
    await type(t, {'user': 'hana.parent'});
    await tapOn(t, 'su-send');
    expect(state.user?.role, 'parent');
  });

  testWidgets('without a connection everything typed stays', (t) async {
    await open(t, kind: 'tutor');
    service.fail = const NoNetwork();
    await type(t, {'name': 'Meron Tadesse', 'subject': 'Maths', 'pass': 'blue-river', 'again': 'blue-river'});
    await tapOn(t, 'su-send');
    expect(find.textContaining('No connection'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('su-name'))).controller!.text, 'Meron Tadesse');
    service.fail = null;
    await tapOn(t, 'su-send');
    expect(state.user?.role, 'tutor');
  });

  testWidgets('a teacher picks the school and waits without its code; a school leaves its number', (t) async {
    await open(t, kind: 'teacher');
    await type(t, {'name': 'Abel Girma', 'pass': 'blue-river', 'again': 'blue-river'});
    await tapOn(t, 'su-send');
    expect(find.text('Choose your school.'), findsOneWidget);
    await tapOn(t, 'su-school');
    await t.tap(find.textContaining('Tana Demo').last);
    await t.pumpAndSettle();
    await tapOn(t, 'su-send');
    expect(service.sent.single.school, isNotEmpty);
    expect(state.user?.role, 'pending');
    expect(find.textContaining('will approve it'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, kind: 'school');
    await type(t, {'sname': 'Blue Nile School', 'name': 'Sara Ali', 'pass': 'blue-river', 'again': 'blue-river'});
    await tapOn(t, 'su-send');
    expect(find.text(tr(Lang.en, 'suNeedReach')), findsOneWidget);
    await type(t, {'phone': '0911 000000'});
    await tapOn(t, 'su-send');
    expect(service.sent.single.schoolName, 'Blue Nile School');
    expect(find.textContaining('will contact you'), findsOneWidget);
  });

  testWidgets('back goes to "who are you?" first, and what is kept about a person can be read before', (t) async {
    await open(t);
    await tapOn(t, 'kind-parent');
    await t.scrollUntilVisible(find.text(tr(Lang.en, 'privacyPage')), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text(tr(Lang.en, 'privacyPage')));
    await t.pumpAndSettle();
    await t.tap(find.text(tr(Lang.en, 'privacyPage')));
    expect(web, ['#privacy']);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('Who are you?'), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      for (final k in ['', ...signUpKinds]) {
        await t.pumpWidget(const SizedBox());
        await open(t, kind: k, lang: lang, size: const Size(320, 640), text: 1.5);
        for (var i = 0; i < 4; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -500), warnIfMissed: false);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$k $i');
        }
      }
    });
  }
}
