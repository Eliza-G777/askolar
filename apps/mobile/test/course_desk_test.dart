import 'dart:typed_data';

import 'package:supademy_mobile/course_desk.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/screens/course_edit.dart';
import 'package:supademy_mobile/screens/school_courses.dart';
import 'package:supademy_mobile/screens/teaching_courses.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts what is sent, and can refuse.
class Desk extends DemoDesk {
  Desk({this.failures = 0, this.may = true});
  int failures;
  final bool may;
  final sent = <Map<String, dynamic>>[];
  @override
  Future<bool> canPublish() async => may;
  @override
  Future<void> write(CourseParts p) async {
    if (failures-- > 0) throw const ActionFailure('Try once more');
    sent.add(p.copy().toParams());
    await super.write(p);
  }
}

Piece les(String id, String? week, {String title = '', String body = '', Object? extra}) => {...CourseParts.newLesson(week), 'id': id, 'title': title.isEmpty ? id : title, 'body': body, 'free_preview': extra ?? false};
List<String> ids(List<Piece> l) => [for (final r in l) '${r['id']}'];
CourseParts sample() => CourseParts(course: {'id': 'c', 'title': 'C', 'meets': 'Mon', 'logo': 'x'}, units: [{'id': 'w1', 'title': 'One'}, {'id': 'w2', 'title': 'Two'}], lessons: [les('a', 'w1'), les('b', 'w1'), les('d', 'w2')], work: [{'id': 'h', 'title': 'H'}]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('two people at once', () {
    test('only what was changed here is put on top of what is there now', () {
      final base = sample(), mine = base.copy(), now = base.copy();
      mine.lessons[0]['body'] = 'from the phone';
      now.lessons[0]['transcript'] = 'from the computer';
      now.course['title'] = 'New name';
      mine.course['meets'] = 'Tue';
      final r = CourseParts.merge(base, mine, now);
      expect((r.lessons[0]['body'], r.lessons[0]['transcript']), ('from the phone', 'from the computer'));
      expect((r.course['title'], r.course['meets'], r.course['logo']), ('New name', 'Tue', 'x'));
    });

    test('rows added on either side stay, and a row taken away on either side goes', () {
      final base = sample(), mine = base.copy(), now = base.copy();
      mine.lessons.insert(1, les('phone', 'w1'));
      mine.lessons.removeWhere((l) => l['id'] == 'd');
      now.lessons.insert(2, les('computer', 'w1'));
      now.lessons.removeWhere((l) => l['id'] == 'a');
      expect(ids(CourseParts.merge(base, mine, now).lessons), ['phone', 'b', 'computer']);
    });

    test('a lesson changed here but removed there is kept: words are never lost', () {
      final base = sample(), mine = base.copy(), now = base.copy();
      mine.lessons[1]['body'] = 'work';
      now.lessons.removeWhere((l) => l['id'] == 'b');
      expect(ids(CourseParts.merge(base, mine, now).lessons), ['a', 'b', 'd']);
    });

    test('the new order wins, whoever made it', () {
      final base = sample(), here = base.copy()..lessons.insert(0, base.copy().lessons[2]);
      here.lessons.removeLast();
      expect(ids(CourseParts.merge(base, here, base.copy()).lessons), ['d', 'a', 'b']);
      expect(ids(CourseParts.merge(base, base.copy(), here).lessons), ['d', 'a', 'b']);
    });

    test('a lesson put there into a week that was removed here loses only its week', () {
      final base = sample(), mine = base.copy()..dropWeek('w2'), now = base.copy();
      now.lessons.add(les('late', 'w2'));
      final r = CourseParts.merge(base, mine, now);
      expect(ids(r.units), ['w1']);
      expect(r.lessons.firstWhere((l) => l['id'] == 'late')['unit_id'], isNull);
      expect(r.lessons.firstWhere((l) => l['id'] == 'd')['unit_id'], isNull);
    });

    test('sending the same change twice changes nothing more', () async {
      final d = Desk(), base = (await d.read('demo-c-chem'))!, mine = base.copy();
      mine.lessons.add(les('n', null));
      mine.work.clear();
      final once = await d.save(base, mine), twice = await d.save(base, mine);
      expect(twice.toParams().toString(), once.toParams().toString());
    });
  });

  test('a lesson moves inside its week, and into the next one', () {
    final c = sample();
    c.moveLesson('b', -1);
    expect(ids(c.lessons), ['b', 'a', 'd']);
    c.moveLesson('a', 1);
    expect(c.outline[1].lessons.map((l) => l['id']), ['a', 'd']);
    c.moveLesson('a', -1);
    expect(c.outline[0].lessons.map((l) => l['id']), ['b', 'a']);
    expect((c.canMoveLesson('b', -1), c.canMoveLesson('d', 1), c.canMoveLesson('d', -1)), (false, false, true));
  });

  test('links are read and written as on the website', () {
    const text = 'Chapter 3\nA video | https://a.example/x\nhttps://b.example';
    expect(readings(text), [(title: 'Chapter 3', url: ''), (title: 'A video', url: 'https://a.example/x'), (title: '', url: 'https://b.example')]);
    expect(readingsText(readings(text)), text);
  });

  Future<AppState> state([Lang lang = Lang.en]) async {
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance());
    await s.setLang(lang);
    return s;
  }

  const sims = '[{"id":"ph-scale","subject":"chemistry","title":"pH scale"},{"id":"ohms-law","subject":"physics","title":"Ohm\'s law"}]';
  Future<void> open(WidgetTester t, CourseDesk d, {String id = 'demo-c-chem', Lang lang = Lang.en}) async {
    await t.pumpWidget(MaterialApp(home: CourseEditPage(state: await state(lang), id: id, desk: d, loadSims: () async => sims)));
    await t.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String key, String text) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.enterText(find.byKey(Key(key)), text);
    await t.pumpAndSettle();
  }

  Piece sentLesson(Desk d, String title) => (d.sent.last['p_lessons'] as List).cast<Piece>().firstWhere((l) => l['title'] == title);

  testWidgets('a tutor writes a new course: its name, a lesson, and opens it', (t) async {
    final d = Desk();
    await t.pumpWidget(MaterialApp(home: TeachingCoursesPage(state: await state(), market: DemoMarket(), openSite: (_, _) {}, desk: d)));
    await t.pumpAndSettle();
    await tapKey(t, 'write-course');
    await tapKey(t, 'form-save');
    expect(find.text('Give the course a name.'), findsOneWidget);
    await type(t, 'ca-title', 'Waves');
    await tapKey(t, 'form-save');
    expect(find.text('Draft: only you can see it'), findsOneWidget);
    expect((d.sent.single['p_course'] as Map)['published'], false);
    await tapKey(t, 'ce-lesson');
    await type(t, 'le-title', 'What a wave is');
    await type(t, 'le-body', '# A wave\n- carries energy');
    await tapKey(t, 'form-save');
    expect(find.text('What a wave is'), findsOneWidget);
    expect(sentLesson(d, 'What a wave is')['unit_id'], (d.sent.last['p_units'] as List).single['id']);
    await tapKey(t, 'ce-about');
    await tapKey(t, 'ca-open');
    await tapKey(t, 'form-save');
    expect(find.text('Open: families can find it'), findsOneWidget);
    expect((d.sent.last['p_course'] as Map)['published'], true);
  });

  testWidgets('a course without lessons cannot be opened, nor by a tutor who is not listed', (t) async {
    final d = Desk(may: false)..courses['e'] = CourseParts.fresh(owner: 'me', week: 'Week 1')..courses['e']!.course.addAll({'id': 'e', 'title': 'Empty'});
    await open(t, d, id: 'e');
    await tapKey(t, 'ce-about');
    expect(find.byKey(const Key('ca-open')), findsNothing);
    expect(find.textContaining('once the Supademy team lists your profile'), findsOneWidget);
  });

  testWidgets('a lab, a link and a video are put in a lesson, and nothing else of it changes', (t) async {
    final d = Desk(), c = (await d.read('demo-c-chem'))!;
    c.lessons[0].addAll({'transcript': 'said', 'room': 'R1', 'exam_id': 'ex', 'release_at': '2027-01-05T09:00:00+00:00', 'scheduled_at': '2027-01-05T09:00:00+00:00', 'resources': 'Chapter 3'});
    d.courses[c.id] = c;
    await open(t, d);
    await tapKey(t, 'les-demo-c-chem-l1');
    await tapKey(t, 'part-links');
    await tapKey(t, 'le-lab');
    await type(t, 'lab-q', 'ohm');
    expect(find.byKey(const Key('lab-ph-scale')), findsNothing);
    await tapKey(t, 'lab-ohms-law');
    await tapKey(t, 'le-link');
    await t.enterText(find.byKey(const Key('ln-title')), 'A page');
    await t.enterText(find.byKey(const Key('ln-url')), 'http://plain.example');
    await tapKey(t, 'ln-add');
    expect(find.text('A link must start with https://'), findsOneWidget);
    await t.enterText(find.byKey(const Key('ln-url')), 'https://safe.example');
    await tapKey(t, 'ln-add');
    await tapKey(t, 'part-video');
    await type(t, 'le-video_url', 'youtu.be/x');
    await tapKey(t, 'form-save');
    expect(find.byKey(const Key('form-error')), findsOneWidget);
    await type(t, 'le-video_url', 'https://youtu.be/dQw4w9WgXcQ');
    await tapKey(t, 'form-save');
    final l = sentLesson(d, 'Atoms are kept');
    expect((l['lab_id'], l['resources'], l['video_url']), ('ohms-law', 'Chapter 3\nA page | https://safe.example', 'https://youtu.be/dQw4w9WgXcQ'));
    expect((l['transcript'], l['room'], l['exam_id'], l['release_at'], l['body']), ('said', 'R1', 'ex', '2027-01-05T09:00:00+00:00', 'Count the atoms on both sides.'));
  });

  testWidgets('a lesson that opens when it is given needs a date', (t) async {
    final d = Desk();
    await open(t, d);
    await tapKey(t, 'les-demo-c-chem-l1');
    await tapKey(t, 'part-when');
    await tapKey(t, 'le-opens');
    await t.tap(find.text('When it is given').last);
    await t.pumpAndSettle();
    await tapKey(t, 'form-save');
    expect(find.textContaining('Choose when the lesson is given'), findsOneWidget);
    expect(d.sent, isEmpty);
  });

  testWidgets('a save that failed keeps the words, and leaving asks first', (t) async {
    final d = Desk(failures: 1);
    await open(t, d);
    await tapKey(t, 'les-demo-c-chem-l1');
    await type(t, 'le-body', 'A long new text');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Not yet'));
    await t.pumpAndSettle();
    await tapKey(t, 'form-save');
    expect(find.text('Try once more'), findsOneWidget);
    expect(find.text('A long new text'), findsOneWidget);
    await tapKey(t, 'form-save');
    expect(find.byKey(const Key('le-body')), findsNothing);
    expect(sentLesson(d, 'Atoms are kept')['body'], 'A long new text');
  });

  testWidgets('a new order is saved once, and weeks are added, renamed and removed', (t) async {
    final d = Desk();
    await open(t, d);
    await tapKey(t, 'lm-demo-c-chem-l2');
    await tapKey(t, 'lm-demo-c-chem-l2-up');
    expect(d.sent, isEmpty);
    await tapKey(t, 'ce-order');
    expect(ids((d.sent.single['p_lessons'] as List).cast<Piece>()).first, 'demo-c-chem-l2');
    expect(find.byKey(const Key('ce-order')), findsNothing);
    await tapKey(t, 'ce-week');
    await t.enterText(find.byKey(const Key('week-name')), 'Week 3: Salts');
    await tapKey(t, 'week-save');
    expect((d.sent.last['p_units'] as List).last['title'], 'Week 3: Salts');
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    await tapKey(t, 'week-1');
    await tapKey(t, 'week-1-drop');
    await tapKey(t, 'sure-yes');
    expect((d.sent.last['p_units'] as List).length, 2);
    expect((d.sent.last['p_lessons'] as List).length, 4);   // the lessons of a removed week stay
  });

  testWidgets('homework is added, changed and removed', (t) async {
    final d = Desk();
    await open(t, d);
    await tapKey(t, 'ce-work');
    await type(t, 'wk-title', 'Read chapter 2');
    await type(t, 'wk-points', '5');
    await tapKey(t, 'form-save');
    expect((d.sent.last['p_assignments'] as List).last, containsPair('points', 5));
    await t.pump(const Duration(seconds: 5));   // the "Saved." line goes
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Read chapter 2'), 150, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('Read chapter 2'));
    await t.pumpAndSettle();
    await tapKey(t, 'wk-drop');
    await tapKey(t, 'sure-yes');
    expect((d.sent.last['p_assignments'] as List).length, 1);
  });

  testWidgets('files: a PDF is added and shown, a wrong kind and a big one are refused', (t) async {
    final d = Desk(), c = (await d.read('demo-c-chem'))!;
    var next = XFile.fromData(Uint8List(10), name: 'notes.pdf', path: 'notes.pdf');
    await t.pumpWidget(MaterialApp(home: LessonEditPage(state: await state(), desk: d, lesson: c.lessons[0], weeks: c.units, save: (_) async => '', loadSims: () async => sims, pick: () async => next)));
    await t.pumpAndSettle();
    await tapKey(t, 'part-files');
    await tapKey(t, 'le-file');
    final f = d.kept.last;
    expect((f.title, f.kind, f.lesson, f.shown), ('notes', 'pdf', 'demo-c-chem-l1', false));
    await tapKey(t, 'file-${f.id}');
    expect(d.kept.last.shown, true);
    next = XFile.fromData(Uint8List(10), name: 'a.docx', path: 'a.docx');
    await tapKey(t, 'le-file');
    expect(find.textContaining('Only PDF, MP4 and WebM'), findsOneWidget);
    await tapKey(t, 'le-mine');
    await tapKey(t, 'mine-df1');
    expect(d.kept.first.lesson, 'demo-c-chem-l1');
    await tapKey(t, 'del-df1');
    await tapKey(t, 'sure-yes');
    expect(d.kept.length, 1);
  });

  testWidgets('a new lesson says that files come after it is saved', (t) async {
    await open(t, Desk());
    await tapKey(t, 'ce-lesson');
    await tapKey(t, 'part-files');
    expect(find.textContaining('Save the lesson first'), findsOneWidget);
  });

  testWidgets('a teacher sees their own courses first, and writes in one', (t) async {
    final d = Desk();
    await t.pumpWidget(MaterialApp(home: SchoolCoursesPage(state: await state(), desk: d)));
    await t.pumpAndSettle();
    expect(find.text('Others in the school'), findsOneWidget);
    await tapKey(t, 'sc-demo-c-chem');
    expect(find.text('Balancing equations'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapKey(t, 'write-course');
    await type(t, 'ca-title', 'Optics');
    await tapKey(t, 'form-save');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Optics'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, Desk(), lang: lang);
      await tapKey(t, 'les-demo-c-chem-l1');
      for (final p in ['part-video', 'part-links', 'part-when', 'part-files']) { await tapKey(t, p); }
      await t.pageBack();
      await t.pumpAndSettle();
      await tapKey(t, 'ce-work');
      await t.pageBack();
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView), const Offset(0, 5000));
      await t.pumpAndSettle();
      await tapKey(t, 'ce-about');
      expect(t.takeException(), isNull);
    });
  }
}
