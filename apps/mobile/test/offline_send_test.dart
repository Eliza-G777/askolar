// "Save now, send later": text hand-ins and attendance registers written without a network.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/main.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/offline.dart';
import 'package:supademy_mobile/outbox.dart';
import 'package:supademy_mobile/screens/photos.dart';
import 'package:supademy_mobile/screens/roll.dart' show dayKey;
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show ListView, Scrollable, TextField;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_test.dart' show FakeAuth, FakeNextUp, FileBooks, liya, person, realRoutes, tapVisible;

/// Sample work that counts what it is asked to write, and can lose the reply to a write.
class CountingWork extends DemoSchoolWork {
  int writes = 0;
  bool loseReply = false;
  void Function()? afterLook;

  @override
  Future<void> submit(Profile who, Work w, String answer, {List<String>? keep, List<HandInPhoto> add = const []}) async {
    await super.submit(who, w, answer, keep: keep, add: add);
    writes++;
    if (loseReply) throw const NoNetwork();
  }

  @override
  Future<HandInState> handInNow(Profile who, String assignmentId) async {
    final now = await super.handInNow(who, assignmentId);
    afterLook?.call();
    return now;
  }
}

class CountingTeacher extends DemoTeacher {
  int writes = 0;
  bool loseReply = false;

  @override
  Future<int> saveRoll(String sectionId, String day, List<RollEntry> rows) async {
    final n = await super.saveRoll(sectionId, day, rows);
    writes++;
    if (loseReply) throw const NoNetwork();
    return n;
  }
}

/// One phone: what is stored on it stays when the app starts again.
class Phone {
  Phone._(this.prefs);
  static Future<Phone> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return Phone._(await SharedPreferences.getInstance());
  }

  final SharedPreferences prefs;
  final work = CountingWork();
  final teacher = CountingTeacher();
  Profile? me = liya;
  late Outbox outbox = start();

  Outbox start() => Outbox(prefs, owner: () => me)
    ..work = (() => work)
    ..teacher = (() => teacher);

  /// One assignment as the sample "server" holds it now.
  Future<Work> sheet(String id) async => (await work.load(liya)).work.firstWhere((w) => w.id == id);

  AppState app(Profile user) => AppState(FakeAuth(), prefs)
    ..nextUp = FakeNextUp(const [])
    ..user = user;
}

final teacher = person('teacher', school: 's1');
const elevenA = RollSection(id: 'sec11a', name: '11A'), elevenB = RollSection(id: 'sec11b', name: '11B');
String get today => dayKey(DateTime.now().toUtc());

/// A register as the page would save it: everyone present except those named.
Future<List<RollEntry>> marked(DemoTeacher t, String section, [Map<String, String> changes = const {}]) async =>
    [for (final r in await t.roll(section, today)) r.mark(changes[r.userId] ?? (r.status.isEmpty ? 'present' : r.status))];

Future<String> serverMark(DemoTeacher t, String section, String student) async => (await t.registerNow(section, today))[student]?.$1 ?? '';

Matcher refused(String why) => isA<ActionFailure>().having((e) => e.message, 'message', why);

/// Starts the app (again, when called twice) on the phone's sample data.
Future<void> start(WidgetTester t, AppState s, Phone p, {Size size = const Size(390, 800)}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(SupademyApp(
      state: s, books: FileBooks(), siteBuilder: (url, _, _) => Text('site:$url'), loadSims: () async => File('assets/sims.json').readAsStringSync(),
      routes: realRoutes(), demoWork: p.work, demoTeacher: p.teacher));
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Waits out the short message at the bottom, so that it does not cover what is tapped next.
Future<void> settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 6));
  await t.pumpAndSettle();
}

Future<void> comeBack(WidgetTester t) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpAndSettle();
}

/// Scrolls the list on screen until [f] is there (a list on a small phone builds only what is near).
Future<void> reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 120, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
  await t.pumpAndSettle();
}

/// Writes an answer to the worksheet through the screens, as a student would.
Future<void> handIn(WidgetTester t, String text) async {
  await tap(t, find.text('Learn').last);
  await tapVisible(t, find.text('Quadratics worksheet'));
  await t.enterText(find.byType(TextField), text);
  await tapVisible(t, find.text('Hand in'));
}

final banner = find.byKey(const Key('unsent-banner'));
const keptMessage = 'No network. Saved on this phone; it will be sent later.';
const netMessage = 'Waiting for a network. It is sent by itself.';

void main() {
  group('a written answer', () {
    test('is kept without a network, sent once when it is back, and never twice', () async {
      final p = await Phone.fresh();
      final w = await p.sheet('w3');
      p.work.offline = true;
      expect(await p.outbox.handIn(liya, w, 'x = 3'), isFalse);
      expect(p.outbox.items.single, isA<UnsentHandIn>().having((i) => i.answer, 'answer', 'x = 3').having((i) => i.state, 'state', UnsentState.waiting));
      await p.outbox.flush();
      expect(p.outbox.waiting, 1);
      // the app is closed and opened again: the words are still there
      p.outbox = p.start();
      expect(p.outbox.handInFor('w3')!.answer, 'x = 3');
      p.work.offline = false;
      await Future.wait([p.outbox.flush(), p.outbox.flush()]);
      expect(p.outbox.items, isEmpty);
      expect((await p.sheet('w3')).answer, 'x = 3');
      expect(p.work.writes, 1);
      expect(p.outbox.delivered, 1);
      await p.outbox.flush(again: true);
      expect(p.work.writes, 1);
      expect(p.prefs.getString('unsent.s1'), isNull);
    });

    test('while a first send is under way it is stored already, but not yet shown as waiting', () async {
      final p = await Phone.fresh();
      final seen = <(String?, int)>[];
      p.work.afterLook = () => seen.add((p.prefs.getString('unsent.s1'), p.outbox.items.length));
      expect(await p.outbox.handIn(liya, await p.sheet('w3'), 'x = 3'), isTrue);
      expect(seen.single.$1, contains('x = 3'));
      expect(seen.single.$2, 0);
    });

    test('a reply that never came is not a second write: the server is asked first', () async {
      final p = await Phone.fresh();
      p.work.loseReply = true;
      expect(await p.outbox.handIn(liya, await p.sheet('w3'), 'x = 3'), isFalse);
      p.work.loseReply = false;
      await p.outbox.flush();
      expect(p.outbox.items, isEmpty);
      expect(p.work.writes, 1);
    });

    test('writing again while unsent keeps one item, and my own earlier version is not taken for someone else\'s', () async {
      final p = await Phone.fresh();
      final w = await p.sheet('w3');
      p.work.loseReply = true;
      await p.outbox.handIn(liya, w, 'first'); // it arrived, the reply did not
      p.work
        ..loseReply = false
        ..offline = true;
      await p.outbox.handIn(liya, w, 'second');
      expect(p.outbox.items, hasLength(1));
      p.work.offline = false;
      await p.outbox.flush();
      expect(p.outbox.items, isEmpty);
      expect((await p.sheet('w3')).answer, 'second');
    });

    test('newer work on the server is not written over until the person, having seen it, says so', () async {
      final p = await Phone.fresh();
      final w = await p.sheet('w3');
      p.work.offline = true;
      await p.outbox.handIn(liya, w, 'mine');
      p.work.offline = false;
      await p.work.submit(liya, w, 'from the website');
      await p.outbox.flush();
      expect(p.outbox.handInFor('w3')!.state, UnsentState.newer);
      expect(p.outbox.handInFor('w3')!.theirs!.answer, 'from the website');
      await p.outbox.flush(again: true);
      expect((await p.sheet('w3')).answer, 'from the website');
      // it changes again: what has not been seen is not written over either
      await p.work.submit(liya, w, 'later, from the website');
      await expectLater(p.outbox.replaceWithMine(p.outbox.handInFor('w3')!), throwsA(isA<NewerOnServer>()));
      expect((await p.sheet('w3')).answer, 'later, from the website');
      await p.outbox.replaceWithMine(p.outbox.handInFor('w3')!);
      expect((await p.sheet('w3')).answer, 'mine');
      expect(p.outbox.items, isEmpty);
    });

    test('a refusal keeps the words and says why, until the person throws them away', () async {
      final p = await Phone.fresh();
      p.work.offline = true;
      await p.outbox.handIn(liya, await p.sheet('w3'), 'x = 3');
      p.work
        ..offline = false
        ..closed.add('w3');
      await p.outbox.flush();
      expect(p.outbox.items.single.state, UnsentState.refused);
      expect(p.outbox.items.single.reason, 'notOpen');
      // not tried again by itself, and still there after a restart
      p.work.closed.clear();
      await p.outbox.flush();
      p.outbox = p.start();
      expect(p.outbox.handInFor('w3')!.answer, 'x = 3');
      expect(p.work.writes, 0);
      await p.outbox.discard(p.outbox.items.single);
      expect(p.outbox.items, isEmpty);
      expect(p.prefs.getString('unsent.s1'), isNull);
    });

    test('work that was marked meanwhile is refused', () async {
      final p = await Phone.fresh();
      // the sheet was opened before the teacher marked it
      const before = Work(id: 'w4', title: 'Vectors quiz', course: 'Mathematics: algebra', submitted: true, answer: 'See my working sheet.');
      await expectLater(p.outbox.handIn(liya, before, 'changed'), throwsA(refused('locked')));
      expect(p.outbox.items.single.state, UnsentState.refused);
      expect((await p.sheet('w4')).answer, 'See my working sheet.');
      expect(p.work.writes, 0);
    });
  });

  group('a register', () {
    Future<Phone> teachersPhone() async => (await Phone.fresh())..me = teacher;

    test('taken without a network is written once', () async {
      final p = await teachersPhone();
      final rows = await marked(p.teacher, elevenA.id, {'u2': 'absent'});
      p.teacher.offline = true;
      expect(await p.outbox.takeRoll(teacher, elevenA, today, rows, null), isNull);
      expect(p.outbox.waiting, 1);
      p.outbox = p.start();
      p.teacher.offline = false;
      await p.outbox.flush();
      expect(p.outbox.items, isEmpty);
      expect(await serverMark(p.teacher, elevenA.id, 'u2'), 'absent');
      await p.outbox.flush(again: true);
      expect(p.teacher.writes, 1);
    });

    test('whose reply never came is not written again', () async {
      final p = await teachersPhone();
      p.teacher.loseReply = true;
      expect(await p.outbox.takeRoll(teacher, elevenA, today, await marked(p.teacher, elevenA.id), const {}), isNull);
      p.teacher.loseReply = false;
      await p.outbox.flush();
      expect(p.outbox.items, isEmpty);
      expect(p.teacher.writes, 1);
    });

    test('that someone else took meanwhile is not written over without saying so', () async {
      final p = await teachersPhone();
      p.teacher.offline = true;
      final rows = await marked(p.teacher, elevenA.id, {'u2': 'absent'});
      await p.outbox.takeRoll(teacher, elevenA, today, rows, null);
      p.teacher.offline = false;
      await p.teacher.saveRoll(elevenA.id, today, [for (final r in rows) r.mark('late')]); // another phone
      await p.outbox.flush();
      final item = p.outbox.registerFor(elevenA.id, today)!;
      expect(item.state, UnsentState.newer);
      expect(item.theirs!.values.toSet(), {'late'});
      expect(await serverMark(p.teacher, elevenA.id, 'u2'), 'late');
      await p.outbox.replaceWithMine(item);
      expect(await serverMark(p.teacher, elevenA.id, 'u2'), 'absent');
      expect(p.outbox.items, isEmpty);
    });

    test('that the server still holds as it was read is changed, and notes written elsewhere stay', () async {
      final p = await teachersPhone();
      // the sample has 11B taken today: u5 present, u6 absent
      final rows = await marked(p.teacher, elevenB.id, {'u6': 'excused'});
      p.teacher.offline = true;
      await p.outbox.takeRoll(teacher, elevenB, today, rows, const {'u5': 'present', 'u6': 'absent'});
      p.teacher.offline = false;
      await p.teacher.saveRoll(elevenB.id, today, const [RollEntry(userId: 'u6', name: 'Yonas', status: 'absent', note: 'her mother called')]);
      await p.outbox.flush();
      expect(p.outbox.items, isEmpty);
      expect((await p.teacher.registerNow(elevenB.id, today))['u6'], ('excused', 'her mother called'));
    });

    test('says how many have left the class, and keeps their marks on view until thrown away', () async {
      final p = await teachersPhone();
      final rows = await marked(p.teacher, elevenA.id);
      p.teacher.offline = true;
      await p.outbox.takeRoll(teacher, elevenA, today, rows, null);
      p.teacher
        ..offline = false
        ..gone.add('u3');
      await p.outbox.flush();
      expect(p.outbox.items.single.state, UnsentState.partly);
      expect(p.outbox.items.single.reason, '1');
      await p.outbox.flush(again: true);
      expect(p.teacher.writes, 1);
      await p.outbox.discard(p.outbox.items.single);
      expect(p.outbox.items, isEmpty);
      // with a network the number comes straight back, and nothing stays on the phone
      expect(await p.outbox.takeRoll(teacher, elevenA, today, rows, const {}), 1);
      expect(p.outbox.items, isEmpty);
    });

    test('for a day the database no longer accepts is refused in its own words', () async {
      final p = await teachersPhone();
      final old = dayKey(DateTime.now().toUtc().subtract(const Duration(days: 70)));
      final rows = await marked(p.teacher, elevenA.id);
      p.teacher.offline = true;
      await p.outbox.takeRoll(teacher, elevenA, old, rows, null);
      p.teacher.offline = false;
      await p.outbox.flush();
      expect(p.outbox.items.single.state, UnsentState.refused);
      expect(p.outbox.items.single.reason, 'That day is too long ago to change');
    });
  });

  group('shared phones', () {
    test('one account never sees or sends what another wrote', () async {
      final p = await Phone.fresh();
      p.work.offline = true;
      await p.outbox.handIn(liya, await p.sheet('w3'), 'x = 3');
      p.work.offline = false;
      for (final other in [person('student'), null]) {
        p.me = other;
        expect(p.outbox.items, isEmpty);
        await p.outbox.flush(again: true);
        p.outbox = p.start(); // after a restart too
        await p.outbox.flush();
      }
      expect(p.work.writes, 0);
      p.me = liya;
      await p.outbox.flush();
      expect(p.work.writes, 1);
    });

    test('logging out in the middle of a send stops the write', () async {
      final p = await Phone.fresh();
      p.work.offline = true;
      await p.outbox.handIn(liya, await p.sheet('w3'), 'x = 3');
      p.work
        ..offline = false
        ..afterLook = () => p.me = person('student');
      await p.outbox.flush();
      expect(p.work.writes, 0);
      p.me = liya;
      expect(p.outbox.waiting, 1);
    });
  });

  group('telling a bad line from a refusal', () {
    test('no answer, a busy server or a stale login are tried again; a rule of the database is not', () {
      PostgrestException said(String code) => PostgrestException(message: 'x', code: code);
      for (final e in [
        const NoNetwork(), const SocketException('gone'), http.ClientException('reset'), AuthRetryableFetchException(),
        said('502'), said('200'), said('PGRST002'), said('PGRST303'), said('57014'), said('53300'), said('08006'), said('40001'),
      ]) {
        expect(isNetworkProblem(e), isTrue, reason: '$e');
      }
      for (final e in [const ActionFailure('no'), said('42501'), said('P0001'), said('23505'), said('PGRST116'), const FormatException()]) {
        expect(isNetworkProblem(e), isFalse, reason: '$e');
      }
    });

    test('the look before writing is answered by the server or by nobody, never by the copy on the phone', () async {
      var down = false;
      var told = 0;
      final client = OfflineClient(MockClient((r) async => down ? throw const SocketException('gone') : http.Response('[1]', 200)), MemoryStore(), userId: () => 's1')
        ..onRead = () => told++;
      final url = Uri.parse('https://x.example/rest/v1/submissions?select=*');
      expect((await client.get(url)).body, '[1]');
      expect(told, 1);
      await fromServer(() => client.get(url));
      expect(told, 1); // the outbox's own look does not wake the outbox
      down = true;
      expect((await client.get(url)).body, '[1]'); // screens still read the copy
      await expectLater(fromServer(() => client.get(url)), throwsA(isA<SocketException>()));
    });
  });

  // The connected app's own queries against a stand-in for the network: nothing leaves this machine.
  group('the connected app', () {
    final asked = <http.Request>[];
    late Future<http.Response> Function() answer;
    http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
          url: 'http://localhost:1', publishableKey: 'test', debug: false,
          authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage(), detectSessionInUri: false),
          // as in the app: the cache for reading without a network sits between the library and the wire
          httpClient: OfflineClient(MockClient((r) async {
            asked.add(r);
            final a = await answer();
            return http.Response.bytes(a.bodyBytes, a.statusCode, headers: a.headers, request: r);
          }), MemoryStore(), userId: () => 's1'));
    });
    tearDownAll(() => Supabase.instance.dispose());
    setUp(asked.clear);

    const w = Work(id: 'a1', title: 't', course: 'c');

    test('asks what the server holds for one hand-in, and reads the answer', () async {
      answer = () async => json([{'id': 'a1', 'submissions': [{'answer': 'old', 'files': [], 'grade': null}]}]);
      final now = await LiveSchoolWork().handInNow(liya, 'a1');
      expect((now.open, now.handedIn, now.marked, now.answer), (true, true, false, 'old'));
      expect(asked.single.url.path, '/rest/v1/assignments');
      expect(asked.single.url.queryParameters['id'], 'eq.a1');
      expect(asked.single.url.queryParameters['submissions.user_id'], 'eq.s1');
      answer = () async => json([{'id': 'a1', 'submissions': []}]);
      expect((await LiveSchoolWork().handInNow(liya, 'a1')).handedIn, isFalse);
      answer = () async => json([]);
      expect((await LiveSchoolWork().handInNow(liya, 'a1')).open, isFalse);
    });

    test('the look before writing never takes the copy the screens may read', () async {
      Future<Map<String, dynamic>?> read() => Supabase.instance.client.from('assignments').select('id,submissions(*)').eq('id', 'a1').eq('submissions.user_id', 's1').maybeSingle();
      answer = () async => json([{'id': 'a1', 'submissions': []}]);
      await read();
      answer = () async => throw const SocketException('no route');
      expect((await read())?['id'], 'a1'); // the saved copy
      await expectLater(LiveSchoolWork().handInNow(liya, 'a1'), throwsA(isA<NoNetwork>()));
    });

    test('writes one row per person and assignment, asking once', () async {
      answer = () async => json([], 201);
      await LiveSchoolWork().submit(liya, w, 'x');
      expect(asked.single.method, 'POST');
      expect(asked.single.url.queryParameters['on_conflict'], 'assignment_id,user_id');
      expect(jsonDecode(asked.single.body), {'assignment_id': 'a1', 'user_id': 's1', 'answer': 'x'});
    });

    test('tells a refusal from a bad line, for hand-ins and registers', () async {
      const rows = [RollEntry(userId: 'u1', name: 'n', status: 'present')];
      answer = () async => json({'code': '42501', 'message': 'new row violates row-level security policy for table "submissions"'}, 403);
      await expectLater(LiveSchoolWork().submit(liya, w, 'x'), throwsA(refused('locked')));
      answer = () async => json({'code': 'P0001', 'message': 'That day is too long ago to change'}, 400);
      await expectLater(LiveTeacher().saveRoll('s', today, rows), throwsA(refused('That day is too long ago to change')));
      for (final bad in <Future<http.Response> Function()>[
        () async => http.Response('<html>Bad gateway</html>', 502),
        () async => throw const SocketException('no route'),
      ]) {
        answer = bad;
        asked.clear();
        await expectLater(LiveSchoolWork().submit(liya, w, 'x'), throwsA(isA<NoNetwork>()));
        await expectLater(LiveSchoolWork().handInNow(liya, 'a1'), throwsA(isA<NoNetwork>()));
        await expectLater(LiveTeacher().saveRoll('s', today, rows), throwsA(isA<NoNetwork>()));
        await expectLater(LiveTeacher().registerNow('s', today), throwsA(isA<NoNetwork>()));
        expect(asked, hasLength(4)); // once each: the outbox decides when to try again
        await expectLater(LiveSchoolWork().submit(liya, w, 'x', add: [HandInPhoto(Uint8List(8), 'png')]), throwsA(isA<NoNetwork>()));
      }
      answer = () async => json([{'user_id': 'u1', 'status': 'late', 'note': null}]);
      expect(await LiveTeacher().registerNow('s', today), {'u1': ('late', '')});
    });
  });

  group('on the screens', () {
    testWidgets('a hand-in without a network is shown as waiting, and sent when the app comes back to the front', (t) async {
      final p = await Phone.fresh();
      await start(t, p.app(liya), p);
      expect(banner, findsNothing);
      p.work.offline = true;
      await handIn(t, 'x = 2 or x = 3');
      expect(find.text(keptMessage), findsOneWidget);
      expect(find.text('1 waiting to be sent'), findsOneWidget);
      await settle(t);
      expect(find.text('Waiting to send'), findsOneWidget); // on the assignment
      await tapVisible(t, find.text('Quadratics worksheet'));
      expect(find.text('x = 2 or x = 3'), findsOneWidget); // back in the box
      expect(find.text(netMessage), findsOneWidget);
      expect(find.textContaining('Saved on this phone:'), findsOneWidget);
      expect(find.textContaining('Photos are sent only while you are online'), findsOneWidget);
      Navigator.of(t.element(find.byType(TextField))).pop();
      await t.pumpAndSettle();
      await comeBack(t); // still no network: nothing changes
      expect(banner, findsOneWidget);
      p.work.offline = false;
      await comeBack(t);
      expect(banner, findsNothing);
      expect(find.text('Waiting to send'), findsNothing);
      expect(find.text('Waiting for marks'), findsOneWidget);
      expect(p.work.writes, 1);
    });

    testWidgets('what waits is sent after a later read, and when the app starts again', (t) async {
      final p = await Phone.fresh();
      await start(t, p.app(liya), p);
      p.work.offline = true;
      await handIn(t, 'x = 3');
      await settle(t);
      p.work.offline = false;
      await t.fling(find.text('Quadratics worksheet'), const Offset(0, 500), 1000); // pull down to read again
      await t.pumpAndSettle();
      expect(p.work.writes, 1);
      expect(banner, findsNothing);

      p.work.offline = true;
      await tapVisible(t, find.text('Quadratics worksheet'));
      await t.enterText(find.byType(TextField), 'x = 3 or -3');
      await tapVisible(t, find.text('Update my answer'));
      expect(banner, findsOneWidget);
      p.work.offline = false;
      await start(t, p.app(liya), p); // closed and opened again
      expect(p.work.writes, 2);
      expect(banner, findsNothing);
      expect((await p.sheet('w3')).answer, 'x = 3 or -3');
    });

    testWidgets('the waiting page shows what is kept and since when; discarding asks first', (t) async {
      final p = await Phone.fresh();
      await start(t, p.app(liya), p);
      p.work.offline = true;
      await handIn(t, 'x = 3');
      await settle(t);
      await tap(t, banner);
      expect(find.text('Quadratics worksheet'), findsOneWidget);
      expect(find.text('x = 3'), findsOneWidget);
      expect(find.textContaining('Saved on this phone:'), findsOneWidget);
      await tap(t, find.byKey(const Key('unsent-send')));
      expect(find.byKey(const Key('unsent-hand:w3')), findsOneWidget);
      await settle(t);
      await tapVisible(t, find.byKey(const Key('unsent-discard-hand:w3')));
      expect(find.text('Delete this from the phone? It has not been sent.'), findsOneWidget);
      await tap(t, find.text('Cancel'));
      expect(find.text('x = 3'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('unsent-discard-hand:w3')));
      await tap(t, find.byKey(const Key('unsent-discard-yes')));
      expect(find.text('Nothing is waiting to be sent.'), findsOneWidget);
      p.work.offline = false;
      await comeBack(t);
      expect(p.work.writes, 0);
    });

    testWidgets('a refusal or a newer version is shown with its reason, and the person chooses', (t) async {
      final p = await Phone.fresh();
      await start(t, p.app(liya), p);
      p.work.offline = true;
      await handIn(t, 'mine');
      await settle(t);
      p.work
        ..offline = false
        ..closed.add('w3');
      await comeBack(t);
      expect(find.text('1 could not be sent'), findsOneWidget);
      await tap(t, banner);
      expect(find.text('Not sent: This assignment is no longer open to you.'), findsOneWidget);
      expect(find.text('mine'), findsOneWidget);
      p.work.closed.clear();
      await p.work.submit(liya, await p.sheet('w3'), 'from the website');
      await tap(t, find.byKey(const Key('unsent-send')));
      expect(find.text('Not sent: a newer version is already saved.'), findsOneWidget);
      expect(find.text('Saved on the server now:'), findsOneWidget);
      expect(find.text('from the website'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('unsent-replace-hand:w3')));
      expect(find.text('Nothing is waiting to be sent.'), findsOneWidget);
      expect((await p.sheet('w3')).answer, 'mine');
    });

    testWidgets('logging out with something unsent warns first; the next person neither sees nor sends it', (t) async {
      final p = await Phone.fresh();
      final s = p.app(liya);
      await start(t, s, p);
      p.work.offline = true;
      await handIn(t, 'x = 3');
      await settle(t);
      await tap(t, find.text('Me').last);
      await tapVisible(t, find.text('Log out'));
      expect(find.text('Not sent yet'), findsOneWidget);
      expect(find.textContaining('1 waiting to be sent. It stays on this phone'), findsOneWidget);
      await tap(t, find.byKey(const Key('signout-stay')));
      expect(s.user, liya);
      await tapVisible(t, find.text('Log out'));
      await tap(t, find.byKey(const Key('signout-go')));
      expect(s.user, isNull);
      expect(banner, findsNothing);
      p.work.offline = false;
      await s.signIn('demo.other', 'demo1234'); // someone else
      await t.pumpAndSettle();
      expect(banner, findsNothing);
      await comeBack(t);
      expect(p.work.writes, 0);
      await start(t, p.app(liya), p); // its owner is back
      expect(p.work.writes, 1);
    });

    testWidgets('a photo cannot wait for a network: the screen says so, and the words alone can', (t) async {
      final before = pickPhoto;
      addTearDown(() => pickPhoto = before);
      pickPhoto = (camera) async =>
          HandInPhoto(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='), 'png');
      final p = await Phone.fresh();
      final s = p.app(liya);
      await start(t, s, p);
      p.work.offline = true;
      await tap(t, find.text('Learn').last);
      await tapVisible(t, find.text('Quadratics worksheet'));
      await t.enterText(find.byType(TextField), 'see the photo');
      await tapVisible(t, find.text('Choose a photo'));
      await tapVisible(t, find.text('Hand in'));
      expect(find.textContaining('No network, so the photo was not sent.'), findsOneWidget);
      expect(s.outbox.items, isEmpty);
      await tapVisible(t, find.byTooltip('Remove photo'));
      await tapVisible(t, find.text('Hand in'));
      expect(find.text(keptMessage), findsOneWidget);
      expect(s.outbox.items, hasLength(1));
    });

    testWidgets('a register without a network is taken, kept, and sent when the network is back', (t) async {
      final p = await Phone.fresh();
      await start(t, p.app(teacher), p);
      await tap(t, find.text('Classes').last);
      p.teacher.offline = true;
      await tapVisible(t, find.byKey(const Key('take-attendance')));
      expect(find.textContaining('could not check whether this register was already taken'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('roll-u2-absent')));
      await tap(t, find.byKey(const Key('roll-save')));
      expect(find.text(keptMessage), findsOneWidget);
      expect(find.text(netMessage), findsOneWidget);
      await settle(t);
      await t.pageBack(); // nothing left to lose: it just closes
      await t.pumpAndSettle();
      expect(find.text('1 waiting to be sent'), findsOneWidget);
      // opened again, the marks are as the teacher left them
      await tapVisible(t, find.byKey(const Key('take-attendance')));
      expect(find.text('Absent: 1'), findsOneWidget);
      p.teacher.offline = false;
      await comeBack(t);
      expect(p.teacher.writes, 1);
      expect(find.textContaining('Taken for this day'), findsOneWidget);
      expect(find.text(netMessage), findsNothing);
      expect(find.text('Absent: 1'), findsOneWidget);
      expect(await serverMark(p.teacher, elevenA.id, 'u2'), 'absent');
    });
  });

  group('small phones', () {
    for (final lang in [Lang.am, Lang.om]) {
      testWidgets('360 px wide in ${lang.name}: everything about a waiting hand-in fits', (t) async {
        final p = await Phone.fresh();
        final s = p.app(liya);
        await s.setLang(lang);
        await start(t, s, p, size: const Size(360, 640));
        p.work.offline = true;
        await s.outbox.handIn(liya, await p.sheet('w3'), 'x = 3 ' * 40);
        await t.pumpAndSettle();
        await tap(t, find.text(s.t('barLearn')).last);
        await reveal(t, find.text('Quadratics worksheet'));
        await tapVisible(t, find.text('Quadratics worksheet'));
        await t.ensureVisible(find.text(s.t('unsentDiscard')));
        await t.pumpAndSettle();
        Navigator.of(t.element(find.byType(TextField))).pop();
        await t.pumpAndSettle();
        p.work.offline = false;
        await p.work.submit(liya, await p.sheet('w3'), 'y ' * 60);
        await comeBack(t);
        await tap(t, banner);
        expect(find.text(s.t('unsentNewer')), findsOneWidget);
        await tapVisible(t, find.byKey(const Key('unsent-discard-hand:w3')));
        await tap(t, find.text(s.t('cancel')));
        await t.pageBack();
        await t.pumpAndSettle();
        await tap(t, find.text(s.t('barMe')).last);
        await tapVisible(t, find.text(s.t('signOut')));
        expect(find.text(s.t('signOutUnsentTitle')), findsOneWidget);
        await tap(t, find.byKey(const Key('signout-stay')));
      });

      testWidgets('360 px wide in ${lang.name}: everything about a waiting register fits', (t) async {
        final p = await Phone.fresh();
        final s = p.app(teacher);
        await s.setLang(lang);
        await start(t, s, p, size: const Size(360, 640));
        await tap(t, find.text(s.t('barClasses')).last);
        p.teacher.offline = true;
        await tapVisible(t, find.byKey(const Key('take-attendance')));
        await reveal(t, find.byKey(const Key('roll-u2-absent')));
        await tapVisible(t, find.byKey(const Key('roll-u2-absent')));
        await tap(t, find.byKey(const Key('roll-save')));
        await settle(t);
        final rows = await marked(p.teacher, elevenA.id);
        p.teacher.offline = false;
        await p.teacher.saveRoll(elevenA.id, today, [for (final r in rows) r.mark('late')]);
        await comeBack(t);
        await t.pageBack();
        await t.pumpAndSettle();
        await tap(t, banner);
        expect(find.text(s.t('unsentNewer')), findsOneWidget);
        await tapVisible(t, find.byKey(Key('unsent-replace-roll:sec11a:$today')));
        expect(find.text(s.t('unsentNone')), findsOneWidget);
      });
    }

    test('every new phrase has all three languages', () {
      for (final k in [
        'unsentBanner', 'unsentHeld', 'unsentTitle', 'unsentNone', 'unsentSendNow', 'unsentSavedAt', 'unsentNet', 'unsentRefused', 'unsentNewer', 'unsentReplace',
        'unsentDiscard', 'unsentDiscardAsk', 'unsentKept', 'unsentSent', 'unsentServer', 'unsentPart', 'unsentPhotoOnly', 'photoOffline', 'notOpen', 'signOutUnsentTitle',
        'signOutUnsent', 'rollUnchecked', 'rollOpenOnce', 'workWaiting', 'workNotSent', 'unsentRegister', 'unsentNoRoom',
      ]) {
        expect(hasAllLanguages(k), isTrue, reason: k);
      }
    });
  });
}
