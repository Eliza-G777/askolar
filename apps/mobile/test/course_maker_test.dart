import 'dart:convert';

import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/screens/teaching_courses.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _a = 'dQw4w9WgXcQ', _b = 'aaaaaaaaaaa', _c = 'bbbbbbbbbbb';

class Market extends DemoMarket {
  Market({this.may = true, this.failures = 0, this.noTitles = false});
  final bool may, noTitles;
  int failures;
  final sent = <Map<String, dynamic>>[];
  @override
  Future<bool> canPublish() async => may;
  @override
  Future<VideoTitles> titles(List<String> videos, {String? list}) async {
    if (noTitles) throw NoTitles(list: list != null);
    if (list != null) return (videos: const [(id: _a, title: 'One', ok: true), (id: _b, title: 'Two', ok: true)], listTitle: 'Algebra week by week', more: true);
    return (videos: [for (final v in videos) (id: v, title: v == _c ? '' : 'Video $v', ok: v != _c)], listTitle: '', more: false);
  }

  @override
  Future<void> create(DraftCourse c, {required String Function(int n) weekName}) async {
    sent.add(c.toParams(tutorId: 'me', weekName: weekName));
    if (failures-- > 0) throw const ActionFailure('Try again');
    await super.create(c, weekName: weekName);
  }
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
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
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

  test('links are read as on the website', () {
    for (final u in ['https://www.youtube.com/watch?v=$_a', 'https://youtu.be/$_a?si=x', 'https://m.youtube.com/watch?app=desktop&v=$_a', 'https://www.youtube.com/shorts/$_a', 'https://www.youtube.com/live/$_a']) {
      expect(youtubeVideo(u), _a, reason: u);
    }
    for (final u in ['https://example.com/watch?v=$_a', 'https://www.youtube.com/@channel', 'https://youtu.be/short', 'https://youtube.com.evil.com/watch?v=$_a']) {
      expect(youtubeVideo(u), '', reason: u);
    }
    expect(youtubeList('https://www.youtube.com/playlist?list=PLabcdefghij123'), 'PLabcdefghij123');
    final p = PastedLinks.read('1. Motion | https://youtu.be/$_a\n\nhttps://youtu.be/$_b https://youtu.be/$_c\nhello\nhttps://example.com/x\nhttps://www.youtube.com/playlist?list=PLabcdefghij123');
    expect(p.videos, [(id: _a, title: 'Motion'), (id: _b, title: ''), (id: _c, title: '')]);
    expect(p.lists, ['PLabcdefghij123']);
    expect(p.other, ['hello', 'https://example.com/x']);
  });

  test('ids made on the phone are ones the database accepts, and differ', () {
    final ids = {for (var i = 0; i < 200; i++) newRowId()};
    expect(ids.length, 200);
    expect(ids.every(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch), isTrue);
  });

  test('what is sent: weeks in order, each lesson in its own, and the same ids the second time', () {
    final c = DraftCourse()..title = ' Algebra '..perWeek = 2;
    for (final v in [_a, _b, _c]) { c.lessons.add(DraftLesson(video: v, title: 'L $v')); }
    final p = c.toParams(tutorId: 'me', weekName: (n) => 'Week $n'), units = p['p_units'] as List, lessons = p['p_lessons'] as List;
    expect((p['p_course'] as Map)['title'], 'Algebra');
    expect([for (final u in units) u['title']], ['Week 1', 'Week 2']);
    expect([for (final l in lessons) l['unit_id']], [units[0]['id'], units[0]['id'], units[1]['id']]);
    expect(lessons.first['video_url'], 'https://www.youtube.com/watch?v=$_a');
    expect(jsonEncode(c.toParams(tutorId: 'me', weekName: (n) => 'Week $n')), jsonEncode(p));
  });

  test('titles come from the website, and its refusals are told apart', () async {
    late http.Request asked;
    Future<VideoTitles> ask(int status, Object body, {String? list}) => LiveMarket.askTitles(const [_a], list: list, token: 'T', client: MockClient((r) async { asked = r; return http.Response(jsonEncode(body), status); }));
    final ok = await ask(200, {'videos': [{'id': _a, 'title': 'Motion', 'ok': true}, {'id': _b, 'title': '', 'ok': false}], 'list': {'title': 'Physics', 'more': true}});
    expect((ok.videos.first.title, ok.videos.last.ok, ok.listTitle, ok.more), ('Motion', false, 'Physics', true));
    expect(asked.url.path, '/api/video-info');
    expect(asked.headers['x-brana-auth'], 'Bearer T');
    await expectLater(ask(404, {'error': 'x'}, list: 'PLx'), throwsA(isA<NoTitles>().having((e) => e.list, 'list', true)));
    await expectLater(ask(502, {'error': 'x'}), throwsA(isA<NoTitles>().having((e) => e.list, 'list', false)));
  });

  testWidgets('a tutor pastes links, puts them in order, publishes, and sees the course', (t) async {
    final m = Market();
    await open(t, m);
    await tapKey(t, 'make-course');
    await type(t, 'cm-title', 'Algebra for grade 10');
    await type(t, 'cm-links', 'https://youtu.be/$_a\nMy own title | https://youtu.be/$_b\nnot a link');
    await tapKey(t, 'cm-add');
    expect(find.textContaining('2 added.'), findsOneWidget);
    expect(find.textContaining('not a YouTube link'), findsOneWidget);
    expect(find.text('not a link'), findsOneWidget);          // stays in the box
    expect(find.text('Video $_a'), findsOneWidget);
    expect(find.text('My own title'), findsOneWidget);
    await tapKey(t, 'down-0');
    await tapKey(t, 'cm-publish');
    await tapKey(t, 'cm-save');
    expect(find.textContaining('Your course is open'), findsOneWidget);
    expect(find.text('Algebra for grade 10'), findsOneWidget);
    expect([for (final l in m.sent.single['p_lessons'] as List) l['title']], ['My own title', 'Video $_a']);
    expect((m.sent.single['p_course'] as Map)['published'], true);
  });

  testWidgets('a playlist names the course, and the same link twice is one lesson', (t) async {
    await open(t, Market());
    await tapKey(t, 'make-course');
    await type(t, 'cm-links', 'https://www.youtube.com/playlist?list=PLabcdefghij123');
    await tapKey(t, 'cm-add');
    expect(find.text('Algebra week by week'), findsOneWidget);
    expect(find.textContaining('first 15 videos'), findsOneWidget);
    await type(t, 'cm-links', 'https://youtu.be/$_a');
    await tapKey(t, 'cm-add');
    expect(find.textContaining('already in the list'), findsOneWidget);
    expect(find.byKey(const Key('lesson-2')), findsNothing);
  });

  testWidgets('no titles, a private video, a missing title: each is said, nothing is lost', (t) async {
    await open(t, Market(noTitles: true));
    await tapKey(t, 'make-course');
    await type(t, 'cm-title', 'Algebra');
    await type(t, 'cm-links', 'https://youtu.be/$_a');
    await tapKey(t, 'cm-add');
    expect(find.textContaining('Type them yourself'), findsOneWidget);
    await tapKey(t, 'cm-save');
    expect(find.text('Give lesson 1 a title.'), findsOneWidget);
    await tapKey(t, 'drop-0');
    await tapKey(t, 'cm-save');
    expect(find.text('Add at least one lesson.'), findsOneWidget);
    await open(t, DemoMarket());
  });

  testWidgets('a private video is marked', (t) async {
    await open(t, Market());
    await tapKey(t, 'make-course');
    await type(t, 'cm-links', 'https://youtu.be/$_c');
    await tapKey(t, 'cm-add');
    expect(find.textContaining('This video is private'), findsOneWidget);
  });

  testWidgets('a save that failed is sent again as the same course; an unlisted tutor saves a draft', (t) async {
    final m = Market(may: false, failures: 1);
    await open(t, m);
    await tapKey(t, 'make-course');
    expect(find.byKey(const Key('cm-publish')), findsNothing);
    await type(t, 'cm-title', 'Algebra');
    await type(t, 'cm-links', 'https://youtu.be/$_a');
    await tapKey(t, 'cm-add');
    await tapKey(t, 'cm-save');
    expect(find.text('Try again'), findsOneWidget);
    await tapKey(t, 'cm-save');
    expect(find.textContaining('saved as a draft'), findsOneWidget);
    expect(m.sent.length, 2);
    expect(jsonEncode(m.sent.first), jsonEncode(m.sent.last));
    expect((m.sent.last['p_course'] as Map)['published'], false);
  });

  testWidgets('leaving a started course asks first', (t) async {
    await open(t, Market());
    await tapKey(t, 'make-course');
    await type(t, 'cm-title', 'Algebra');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('Leave without saving'), findsOneWidget);
    await t.tap(find.text('Not yet'));
    await t.pumpAndSettle();
    expect(find.text('Algebra'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapKey(t, 'leave-yes');
    expect(find.byKey(const Key('make-course')), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, Market(), lang);
      await tapKey(t, 'make-course');
      await type(t, 'cm-links', 'https://youtu.be/$_a\nhttps://youtu.be/$_c');
      await tapKey(t, 'cm-add');
      await t.ensureVisible(find.byKey(const Key('cm-save')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
