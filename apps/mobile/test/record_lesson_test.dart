import 'dart:math';

import 'package:supademy_mobile/lesson_record.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/record_lesson.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoNet extends DemoLessonRecordings {
  bool down = true;
  @override
  Future<({String id, String path})> keep(Profile who, Recording r, {required String title, String? lesson}) =>
      down ? throw const NoNetwork() : super.keep(who, r, title: title, lesson: lesson);
}

void main() {
  late AppState s;
  late _NoNet kept;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    s = AppState(DemoAuth(prefs), prefs)..user = const Profile(id: 'demo-tutor', username: 'demo.tutor', fullName: 'Hanna Girma', role: 'tutor');
    kept = _NoNet()..down = false;
  });
  Future<void> open(WidgetTester t, {LessonCamera? camera, int length = maxLessonSeconds}) async {
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => RecordLessonPage(state: s, recordings: kept, camera: camera ?? PretendCamera(), length: length))), child: const Text('go')))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
  }
  Future<void> tap(WidgetTester t, String k) async { await t.ensureVisible(find.byKey(Key(k))); await t.tap(find.byKey(Key(k))); await t.pumpAndSettle(); }

  test('a file name is a version 4 id, as the database asks', () {
    expect(newFileId(Random(1)), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('students and parents do not record lessons', () {
    Profile p(String r) => Profile(id: r, username: r, fullName: r, role: r);
    expect([for (final r in ['student', 'parent', 'tutor', 'teacher']) canRecordLessons(p(r))], [false, false, true, true]);
  });

  testWidgets('record, name it, keep it privately, then show it to students', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('rec-go')));
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('0:03 of 5:00'), findsOneWidget);
    await tap(t, 'rec-go');
    await tap(t, 'rec-keep');
    expect(kept.kept, isEmpty, reason: 'it needs a name first');
    await t.enterText(find.byKey(const Key('rec-title')), 'Why ice floats');
    await tap(t, 'rec-lesson');
    await t.tap(find.textContaining('Why ice floats (').last);
    await t.pumpAndSettle();
    await tap(t, 'rec-keep');
    expect(kept.kept.values.single, (title: 'Why ice floats', lesson: 'dl1', seconds: 3, shown: false));
    await tap(t, 'rec-show');
    expect(kept.kept.values.single.shown, isTrue);
  });

  testWidgets('it stops by itself at the longest length', (t) async {
    await open(t, length: 2);
    await t.tap(find.byKey(const Key('rec-go')));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rec-title')), findsOneWidget);
  });

  testWidgets('without a network the recording stays and can be sent again; leaving asks first', (t) async {
    kept.down = true;
    await open(t);
    await t.tap(find.byKey(const Key('rec-go')));
    await t.pump(const Duration(seconds: 1));
    await tap(t, 'rec-go');
    await t.enterText(find.byKey(const Key('rec-title')), 'Acids');
    await tap(t, 'rec-keep');
    expect(find.textContaining('still here'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ask-yes')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    kept.down = false;
    await tap(t, 'rec-keep');
    expect(kept.kept.length, 1);
  });

  testWidgets('a refused camera says what to do, and trying again works', (t) async {
    final cam = PretendCamera(refuse: true);
    await open(t, camera: cam);
    expect(find.textContaining('phone’s settings'), findsOneWidget);
    cam.refuse = false;
    await tap(t, 'rec-retry');
    expect(find.byKey(const Key('rec-go')), findsOneWidget);
  });
}
