import 'package:supademy_mobile/lesson_shelf.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/offline.dart';
import 'package:supademy_mobile/screens/course.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const physics = CourseInfo(id: 'c1', title: 'Physics', description: 'Motion', color: 0xFF123456);
const lesson = Lecture(id: 'l1', courseId: 'c1', title: 'Speed', course: 'Physics', body: 'Speed is distance over time.', minutes: 45);
const weeks = [CourseWeek('Week 1', [lesson, Lecture(id: 'l2', courseId: 'c1', title: 'Forces', course: 'Physics')])];
const liya = Profile(id: 'u1', username: 'liya', fullName: 'Liya', role: 'student');
const abel = Profile(id: 'u2', username: 'abel', fullName: 'Abel', role: 'student');

void main() {
  late SharedPreferences prefs;
  late MemoryStore files;
  Profile? who;
  LessonShelf open() => LessonShelf(prefs, files, owner: () => who);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    files = MemoryStore();
    who = liya;
  });

  test('a kept course is read without a network, also after the app was closed, and only by the person who kept it', () async {
    await open().keep(physics, weeks);
    final again = open();
    expect(again.courses.single.title, 'Physics');
    expect(again.courses.single.color, 0xFF123456);
    final got = await again.load(physics, () async => throw const NoNetwork());
    expect(got.single.title, 'Week 1');
    expect(got.single.lessons.first.body, 'Speed is distance over time.');
    expect(got.single.lessons.first.minutes, 45);
    expect(got.single.lessons.length, 2);
    who = abel;
    expect(again.has('c1'), isFalse);
    expect(again.load(physics, () async => throw const NoNetwork()), throwsA(isA<NoNetwork>()));
  });

  test('a kept copy follows the teacher\'s changes; an empty answer does not wipe it; dropping it removes the text', () async {
    final s = open();
    await s.keep(physics, weeks);
    await s.load(physics, () async => const [CourseWeek('Week 1', [Lecture(id: 'l1', courseId: 'c1', title: 'Speed and velocity', course: 'Physics')])]);
    expect((await s.load(physics, () async => throw const NoNetwork())).single.lessons.single.title, 'Speed and velocity');
    await s.load(physics, () async => const []);
    expect((await s.load(physics, () async => throw const NoNetwork())).single.lessons, hasLength(1));
    await s.drop('c1');
    expect(s.has('c1'), isFalse);
    expect(files.map.values.where((v) => v.contains('Speed')), isEmpty);
  });

  test('a lesson marked without a network counts at once, waits, and is sent once', () async {
    final s = open(), sent = <String>[];
    expect(await s.done('c1', () async => {'l2'}), {'l2'});
    expect(await s.mark(lesson, true, (_, _) async => throw const NoNetwork()), isFalse);
    expect(s.waiting, 1);
    expect(await open().done('c1', () async => throw const NoNetwork()), {'l1', 'l2'});
    Future<void> send(Profile p, Lecture l, bool d) async => sent.add('${p.id} ${l.courseId} ${l.id} $d');
    await Future.wait([s.flush(send), s.flush(send)]);
    await s.flush(send);
    expect(sent, ['u1 c1 l1 true']);
    expect(s.waiting, 0);
  });

  test('taking a mark away again without a network leaves the last choice only', () async {
    final s = open();
    Future<void> none(Lecture _, bool _) async => throw const NoNetwork();
    await s.mark(lesson, true, none);
    await s.mark(lesson, false, none);
    expect(s.waiting, 1);
    expect(await s.done('c1', () async => {'l1'}), isEmpty);
  });

  test('a refusal is told and does not wait; one refused while sending does not hold up the rest', () async {
    final s = open();
    await expectLater(s.mark(lesson, true, (_, _) async => throw const ActionFailure('no')), throwsA(isA<ActionFailure>()));
    expect(s.waiting, 0);
    for (final id in ['l1', 'l2']) {
      await s.mark(Lecture(id: id, courseId: 'c1', title: '', course: ''), true, (_, _) async => throw const NoNetwork());
    }
    final sent = <String>[];
    await s.flush((_, l, _) async => l.id == 'l1' ? throw const ActionFailure('gone') : sent.add(l.id));
    expect(sent, ['l2']);
    expect(s.waiting, 0);
  });

  test('signing out takes the texts away; marks still waiting stay with their account', () async {
    final s = open();
    await s.keep(physics, weeks);
    await s.done('c1', () async => {'l2'});
    await s.mark(lesson, true, (_, _) async => throw const NoNetwork());
    await s.forget();
    expect(files.map, isEmpty);
    expect(s.courses, isEmpty);
    who = abel;
    expect(s.waiting, 0);
    who = liya;
    expect(s.waiting, 1);
  });

  testWidgets('the course page keeps a course and then opens without a network, small phone and large letters', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final state = AppState(OfflineAuth(), prefs);
    var online = true;
    Widget page() => MaterialApp(home: CoursePage(key: UniqueKey(), state: state, course: physics,
        load: () => state.shelf.load(physics, () async => online ? weeks : throw const NoNetwork()),
        loadDone: () => state.shelf.done('c1', () async => online ? {'l2'} : throw const NoNetwork()),
        saveDone: (_, _) async {}, onLesson: (_, _, _, _) {}));
    await t.pumpWidget(page());
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('course-keep')));
    await t.pumpAndSettle();
    expect(state.shelf.has('c1'), isTrue);
    online = false;
    await t.pumpWidget(page());
    await t.pumpAndSettle();
    expect(find.text('1 of 2 lessons done'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Speed'), 100);
    expect(find.text('Speed'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
