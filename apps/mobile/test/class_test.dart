import 'package:supademy_mobile/class_play.dart';
import 'package:supademy_mobile/classroom.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/school_office.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _teacher = Profile(id: 'p2', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school');
const _student = Profile(id: 'p3', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', schoolId: 'demo-school');

class _Offline extends DemoClassroom {
  _Offline(super.who);
  @override
  Future<void> comment(String postId, String text) async => throw const NoNetwork();
}

void main() {
  late DemoClassroom src;
  late List<String> opened, reported;
  var changes = 0;

  Future<ClassDoors> show(WidgetTester t, Profile who, {Widget Function(ClassDoors)? page, DemoClassroom? from, Lang lang = Lang.en, Size size = const Size(400, 1300), double text = 1, bool dark = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final prefs = await SharedPreferences.getInstance(), s = AppState(DemoAuth(prefs), prefs)..user = who;
    await s.setLang(lang);
    src = from ?? DemoClassroom(() => who);
    opened = []; reported = []; changes = 0;
    final d = ClassDoors(state: s, source: src, openLink: opened.add, report: (_, c, {String author = '', VoidCallback? onBlocked}) => reported.add('${c.id} $author'), changed: () => changes++);
    await t.pumpWidget(MaterialApp(
        theme: supademyTheme(dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
        home: page?.call(d) ?? ClassPage(doors: d, id: 'c1')));
    await t.pumpAndSettle();
    return d;
  }

  Future<void> tab(WidgetTester t, String name) async {
    await t.ensureVisible(find.text(name).first);
    await t.pumpAndSettle();
    await t.tap(find.text(name).first);
    await t.pumpAndSettle();
  }

  test('a post opens a page of Supademy or a secure address, and nothing else', () {
    expect(const ClassPost(kind: 'exam', ref: 'e1').opens, '#exam-e1');
    expect(const ClassPost(kind: 'lab', ref: 'ohms-law').opens, '#ohms-law');
    expect(const ClassPost(kind: 'material', link: 'https://example.org/a').opens, 'https://example.org/a');
    for (final bad in ['http://example.org', 'javascript:alert(1)', 'file:///x', '']) { expect(ClassPost(kind: 'material', link: bad).opens, '', reason: bad); }
    expect(const ClassPost(kind: 'exam').opens, '');
  });

  test('students see other students as first name and initial; staff and oneself see whole names', () async {
    final c = (await DemoClassroom(() => _student).room('c1'))!;
    expect(c.nameOf('p4', _student), 'Natnael K.');
    expect(c.nameOf('p3', _student), 'Liya Tesfaye');
    expect(c.nameOf('p2', _student), 'Bekele Hailu');
    expect(c.nameOf('p4', _teacher), 'Natnael Kebede');
    expect(c.nameOf('gone', _student, unknown: '?'), '?');
    expect(c.runBy(_student), isFalse);
    expect(firstAndInitial('  Liya   Tesfaye Abebe '), 'Liya T.');
    expect(firstAndInitial('Liya'), 'Liya');
    expect(firstAndInitial('ሊያ ተስፋዬ'), 'ሊያ ተ.');
  });

  testWidgets('a student reads the class, opens work, likes and comments, but cannot run it', (t) async {
    await show(t, _student);
    expect(find.text('Grade 11 physics lab group'), findsOneWidget);
    expect(find.byKey(const Key('class-code')), findsNothing);
    expect(find.byKey(const Key('class-menu')), findsNothing);
    expect(find.byKey(const Key('clAnnounce')), findsNothing);
    expect(find.byKey(const Key('delete-cp1')), findsNothing);
    await t.tap(find.byKey(const Key('open-cp2')));
    expect(opened, ['#pendulum-energy']);
    expect(find.text('Like · 2'), findsOneWidget);
    await t.tap(find.byKey(const Key('like-cp1')));
    await t.pumpAndSettle();
    expect(find.text('Like · 3'), findsOneWidget);
    await t.tap(find.byKey(const Key('comments-cp1')));
    await t.pumpAndSettle();
    expect(find.textContaining('Natnael K.'), findsOneWidget);
    expect(find.textContaining('Natnael Kebede'), findsNothing);
    await t.tap(find.byKey(const Key('flag-cc1')));
    expect(reported, ['cc1 Natnael K.']);   // the writer may be blocked from the same sheet
    expect(find.byKey(const Key('unsay-cc1')), findsNothing);       // somebody else's
    await t.enterText(find.byKey(const Key('comment-text')), 'I have a spare one.');
    await t.tap(find.byKey(const Key('comment-send')));
    await t.pumpAndSettle();
    expect(find.text('I have a spare one.'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Comments · 3'), findsOneWidget);
    await tab(t, 'People');
    expect(find.text('Ruth M.'), findsOneWidget);
    expect(find.textContaining('demo.ruth'), findsNothing);
    expect(find.byKey(const Key('remove-p5')), findsNothing);
    expect(find.byKey(const Key('class-leave')), findsOneWidget);
  });

  testWidgets('a comment that cannot be sent stays in its box', (t) async {
    await show(t, _student, from: _Offline(() => _student), page: (d) => ClassCommentsPage(doors: d, classId: 'c1', postId: 'cp1'));
    await t.enterText(find.byKey(const Key('comment-text')), 'Is it at nine?');
    await t.tap(find.byKey(const Key('comment-send')));
    await t.pumpAndSettle();
    expect(find.text('No connection. Try again when you are online.'), findsOneWidget);
    expect(find.text('Is it at nine?'), findsOneWidget);
  });

  testWidgets('a teacher writes to the class, sets work, removes a post and a student, and changes the code', (t) async {
    await show(t, _teacher);
    expect(find.text('PHYS11'), findsOneWidget);
    await t.tap(find.byKey(const Key('clAnnounce')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Write something first.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-clAnnounceText')), 'No class on Friday.');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('No class on Friday.'), findsOneWidget);
    await t.tap(find.byKey(const Key('delete-cp1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('post-cp1')), findsNothing);

    await tab(t, 'Class work');
    await t.tap(find.byKey(const Key('clAddWork')).last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f-gbTitle')), 'A video');
    await t.enterText(find.byKey(const Key('f-clLink')), 'http://example.org');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('The link must start with https://'), findsOneWidget);
    await t.tap(find.byKey(const Key('f-clKind')));
    await t.pumpAndSettle();
    await t.tap(find.text('Exam').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Choose what the class should do.'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('f-clPick-exam')));
    await t.pumpAndSettle();
    expect(find.text('Forces (Draft)'), findsWidgets);
    await t.tap(find.text('Motion: end of unit').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    final made = (await src.room('c1'))!.posts.first;
    expect((made.kind, made.ref, made.title), ('exam', 'demo-exam', 'Motion: end of unit'));

    await tab(t, 'People');
    expect(find.text('Ruth Mekonnen'), findsOneWidget);
    await t.tap(find.byKey(const Key('remove-p5')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('Ruth Mekonnen'), findsNothing);

    await t.tap(find.byKey(const Key('class-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('New class code').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect((await src.room('c1'))!.code, isNot('PHYS11'));
  });

  testWidgets('a new class takes its grade from its name, and opens', (t) async {
    String? id;
    final d = await show(t, _teacher, page: (d) => Builder(builder: (context) => Scaffold(body: TextButton(onPressed: () async => id = await d.edit(context, null), child: const Text('go')))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Write a name first.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-clName')), 'Grade 10 Physics, Section B');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    final c = (await d.source.room(id!))!;
    expect((c.name, c.grade), ('Grade 10 Physics, Section B', 'Grade 10'));
    expect(changes, 1);
  });

  testWidgets('a class that is not mine says so', (t) async {
    await show(t, _student, page: (d) => ClassPage(doors: d, id: 'nope'));
    expect(find.text('This class is not here, or you are not in it.'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('a class fits a small phone with large text (${lang.name})', (t) async {
      await show(t, _teacher, lang: lang, size: const Size(320, 640), text: 2, dark: true);
      final s = AppState(DemoAuth(await SharedPreferences.getInstance()), await SharedPreferences.getInstance());
      await s.setLang(lang);
      await t.ensureVisible(find.text(s.t('clPeople')).first);
      await t.pumpAndSettle();
      await t.tap(find.text(s.t('clPeople')).first);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('member-p3')), 150, scrollable: find.descendant(of: find.byKey(const PageStorageKey('class-people')), matching: find.byType(Scrollable)).first);
      expect(t.takeException(), isNull);
    });
  }

  test('what counts for a challenge: a pass, else what waits, else the last try', () {
    ChallengeTry x(String id, bool? ok) => ChallengeTry(id: id, challenge: 'c', person: 'a', passed: ok);
    expect(ChallengeBoard(tries: [x('1', false), x('2', true), x('3', false)]).best('c', 'a')!.id, '2');
    expect(ChallengeBoard(tries: [x('1', null), x('2', false)]).best('c', 'a')!.id, '1');
    expect(ChallengeBoard(tries: [x('1', false), x('2', false)]).best('c', 'a')!.id, '2');
    expect(const ChallengeBoard().best('c', 'a'), isNull);
  });

  Future<void> toTab(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  testWidgets('a student answers a challenge: wrong, then right', (t) async {
    await show(t, _student);
    await toTab(t, 'tab-challenges');
    expect(find.byKey(const Key('cpNew')), findsNothing);
    for (final (value, shown) in [('90', 'Not yet: try again'), ('150,5', 'Passed · 10 points')]) {
      await t.tap(find.byKey(const Key('hand-ch1')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('f-cpYourAnswer')), value);
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      expect(find.text(shown), findsWidgets);
    }
    expect(find.byKey(const Key('hand-ch1')), findsNothing);
  });

  testWidgets('a teacher sets a challenge and marks a report', (t) async {
    await show(t, _teacher);
    await toTab(t, 'tab-challenges');
    await t.tap(find.byKey(const Key('to-mark-t2')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f-cpPoints')), '50');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Give a number up to the points of this challenge'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-cpPoints')), '18');
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('to-mark-t2')), findsNothing);
    await t.tap(find.byKey(const Key('cpNew')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f-gbTitle')), 'Measure g');
    await t.enterText(find.byKey(const Key('f-cpAnswer')), '9.8');
    await t.ensureVisible(find.byKey(const Key('form-save')));
    await t.tap(find.byKey(const Key('form-save')));
    await t.pumpAndSettle();
    expect(find.text('Measure g'), findsOneWidget);
  });

  testWidgets('the leaderboard shortens names for students, and a teacher can hide it', (t) async {
    await show(t, _student);
    await toTab(t, 'tab-leaders');
    expect(find.text('Natnael K.'), findsOneWidget);
    expect(find.byKey(const Key('leaders-shown')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await show(t, _teacher);
    await toTab(t, 'tab-leaders');
    expect(find.text('Natnael Kebede'), findsOneWidget);
    await t.tap(find.byKey(const Key('leaders-shown')));
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('leaders-shown'))).value, isFalse);
  });

  for (final lang in Lang.values) {
    testWidgets('challenges and leaderboard fit large letters (${lang.name})', (t) async {
      for (final who in [_student, _teacher]) {
        for (final key in ['tab-challenges', 'tab-leaders']) {
          await show(t, who, lang: lang, size: const Size(320, 2400), text: 1.6);
          await toTab(t, key);
          expect(t.takeException(), isNull, reason: '$key ${who.role}');
          await t.pumpWidget(const SizedBox());
        }
      }
    });
  }
}
