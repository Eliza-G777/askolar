import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/lecture_notes.dart';
import 'package:supademy_mobile/screens/writing.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _liya = Profile(id: 'demo-student', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student');
const _lecture = Lecture(id: 'l1', courseId: 'k1', title: 'Newton', course: 'Physics');

void main() {
  late AppState s;
  late DemoSchoolWork work;
  var down = false;

  Future<void> show(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: LectureNotes(
        key: UniqueKey(), state: s, lecture: _lecture,
        load: () => work.lectureMore(_liya, _lecture),
        save: (text) => down ? throw const NoNetwork() : work.saveLectureNote(_liya, _lecture, text),
        failText: (e) => '$e',
      ))),
    ));
    await t.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    s = AppState(DemoAuth(prefs), prefs)..user = _liya;
    work = DemoSchoolWork();
    down = false;
  });

  test('slides are cut at lines of dashes, and a list inside a slide stays whole', () {
    expect(LectureMore.split('One\n\n---\n\n- a\n- b\r\n-----\r\nThree'), ['One', '- a\n- b', 'Three']);
    expect(LectureMore.split('  '), isEmpty);
  });

  testWidgets('slides turn one at a time and stop at both ends', (t) async {
    await show(t);
    expect(find.text('Slide 1 of 3'), findsOneWidget);
    expect(find.text('Three things to remember'), findsOneWidget);
    expect(t.widget<IconButton>(find.byKey(const Key('slide-back'))).onPressed, isNull);
    await t.tap(find.byKey(const Key('slide-next')));
    await t.pump();
    await t.tap(find.byKey(const Key('slide-next')));
    await t.pump();
    expect(find.text('Try it'), findsOneWidget);
    expect(t.widget<IconButton>(find.byKey(const Key('slide-next'))).onPressed, isNull);
    await t.tap(find.byKey(const Key('lecture-said')));
    await t.pumpAndSettle();
    expect(find.textContaining('Good morning'), findsOneWidget);
  });

  testWidgets('own notes are saved while typing, and stay on the phone without a network', (t) async {
    await show(t);
    await t.enterText(find.byKey(const Key('my-notes')), 'F = ma');
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.text('Saved'), findsOneWidget);
    expect((await work.lectureMore(_liya, _lecture)).note, 'F = ma');
    expect(s.drafts, isEmpty);

    down = true;
    await t.enterText(find.byKey(const Key('my-notes')), 'F = ma, in newtons');
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.textContaining('Kept on this phone'), findsOneWidget);
    expect((await work.lectureMore(_liya, _lecture)).note, 'F = ma');

    down = false;
    await show(t);
    expect(find.text('F = ma, in newtons'), findsOneWidget);
    expect((await work.lectureMore(_liya, _lecture)).note, 'F = ma, in newtons');
    expect(s.drafts, isEmpty);
  });

  testWidgets('writing shows headings, lists and bold, and opens only secure links', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Writing('## Title\n- one **big** thing\n2. two\n\n[site](https://example.org) [bad](javascript:x) 2 * 3 * 4'))));
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('•'), findsOneWidget);
    expect(find.textContaining('one big thing', findRichText: true), findsOneWidget);
    expect(find.text('site'), findsOneWidget);
    expect(find.textContaining('[bad](javascript:x) 2 * 3 * 4', findRichText: true), findsOneWidget);
  });
}
