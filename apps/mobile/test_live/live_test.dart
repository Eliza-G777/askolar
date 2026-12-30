// Runs the app's LIVE code against a throwaway local database, served the way Supabase serves it
// (backend/tests/live/serve.py). Demo mode never touches the database client, so only this can catch a wrong column, an
// ambiguous join, a rule that refuses a screen, or a list in the wrong order. It is skipped unless ASKOLAR_LIVE_TEST names
// the file that script writes, and it is outside test/, so `flutter test` and CI never need a server.
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/config.dart';
import 'package:supademy_mobile/course_desk.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/offline.dart';
import 'package:supademy_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The network between the app and the database, which a check can cut.
class _Switch extends http.BaseClient {
  _Switch(this.inner);
  final http.Client inner;
  var down = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => down ? Future.error(http.ClientException('no network (test)')) : inner.send(request);
}

void main() {
  final file = Platform.environment['ASKOLAR_LIVE_TEST'];
  if (file == null || file.isEmpty) {
    test('the app against a real database', () {}, skip: 'Run backend/tests/live/serve.py and set ASKOLAR_LIVE_TEST to the file it writes.');
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // the test binding blocks the network; this server is on this computer
  final cfg = jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;

  late _Switch net;
  late OfflineClient reading;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    AppConfig.apply(url: cfg['url'] as String, anonKey: cfg['anon'] as String, domain: 'live.test'); // so live-only paths run
    net = _Switch(http.Client());
    reading = OfflineClient(net, MemoryStore(), userId: () => Supabase.instance.client.auth.currentUser?.id);
    await Supabase.initialize(url: cfg['url'] as String, publishableKey: cfg['anon'] as String,
        authOptions: const FlutterAuthClientOptions(autoRefreshToken: false, detectSessionInUri: false), httpClient: reading);
  });

  /// Every request the server refused since the last time: the app swallows some errors, so they are checked after each test.
  Future<List<dynamic>> failed() async {
    final http = HttpClient();
    try {
      final res = await (await http.getUrl(Uri.parse('${cfg['url']}/__errors'))).close();
      return jsonDecode(await res.transform(utf8.decoder).join()) as List;
    } finally {
      http.close();
    }
  }

  tearDown(() async => expect(await failed(), isEmpty, reason: 'the server refused a request the app made'));

  /// The app's own sign-in (the stand-in answers it like Supabase Auth does).
  Future<Profile> signIn(String username) async {
    final auth = SupabaseAuth();
    await auth.signOut();
    return auth.signIn(username, 'demo1234');
  }

  String names(Iterable<String> x) => x.take(6).join(', ');

  test('sign-in: the right password opens the profile, a wrong one is refused in words the app knows', () async {
    final admin = await signIn('demo.almaz');
    expect((admin.role, admin.schoolAdmin, admin.schoolId.isNotEmpty), ('teacher', true, true));
    await SupabaseAuth().signOut();
    await expectLater(SupabaseAuth().signIn('demo.almaz', 'not-it'), throwsA(isA<AuthFailure>().having((e) => e.problem, 'problem', AuthProblem.wrongLogin)));
    await failed(); // the refusal is expected here
  });

  test('a student: Learn, Next up, notifications, search and books', () async {
    final me = await signIn('demo.liya');
    final w = await LiveSchoolWork().load(me);
    printOnFailure('classes ${w.classes.length}, work ${w.work.length}, lectures ${w.lectures.length}, events ${w.events.length}, attendance ${w.attendance.length}, reports ${w.reports.length}, exams ${w.exams.length}');
    print('student: classes ${w.classes.length}, work ${w.work.length}, lectures ${w.lectures.length}, events ${w.events.length}, attendance ${w.attendance.length}, reports ${w.reports.length}, exams ${w.exams.length}');
    expect(w.classes, isNotEmpty);
    expect(w.work, isNotEmpty);
    expect(w.courses, isNotEmpty);
    final weeks = await LiveSchoolWork().outline(w.courses.first.id);
    print('student: ${w.courses.length} courses; "${w.courses.first.title}" has ${weeks.fold(0, (n, k) => n + k.lessons.length)} lessons in ${weeks.length} weeks');
    expect(weeks, isNotEmpty);
    final next = await LiveNextUp().load(me);
    final notes = await LiveNotices().load(me);
    final hits = await LiveSearch().search('demo');
    final books = await LiveBooks(_NoBooks()).load();
    print('student: next up ${next.length}, notifications ${notes.length}, search ${hits.length}, books ${books.length}');
    expect(hits, isNotEmpty);
    expect(books, isNotEmpty);
  });

  test('with no internet, what was read before is still shown, and only to the same person', () async {
    final liya = await signIn('demo.liya');
    final first = await LiveSchoolWork().load(liya);
    net.down = true;
    final again = await LiveSchoolWork().load(liya);
    expect(again.work.map((w) => w.title).toList(), first.work.map((w) => w.title).toList());
    expect(again.courses.length, first.courses.length);
    expect(again.classes.length, first.classes.length);
    expect(reading.offline.value, isTrue);
    net.down = false;
    await LiveSchoolWork().load(liya);
    expect(reading.offline.value, isFalse);
    await reading.forget();
    net.down = true;
    await expectLater(LiveSchoolWork().load(liya), throwsA(anything));
    net.down = false;
    print('offline: ${again.work.length} pieces of work and ${again.courses.length} courses read from the phone');
  });

  test('a student: competitions, leaderboard, team and certificates', () async {
    await signIn('demo.liya');
    final c = LiveCompete();
    final list = await c.list();
    final awards = await c.awards();
    final certs = await c.certificates();
    print('compete: ${list.length} competitions (${names(list.map((x) => x.title))}), awards ${awards.length}, certificates ${certs.length}');
    expect(list, isNotEmpty);
    for (final comp in list.take(3)) {
      await c.board(comp.id);
      await c.myTeam(comp.id);
    }
  });

  test('a parent: children, their overview and the school', () async {
    await signIn('demo.tigist');
    final f = LiveFamily();
    final kids = await f.children();
    print('parent: children ${kids.map((k) => '${k.name} (${k.school})').join(', ')}');
    expect(kids, isNotEmpty);
    for (final k in kids) {
      final o = await f.overview(k);
      print('  overview ${k.name}: attendance ${o.attendance.total}, reports ${o.reports.length}');
    }
    final school = await f.school();
    print('parent: school notices ${school?.notices.length}, events ${school?.events.length}');
    expect(school, isNotNull);
  });

  test('a judge: the competition, the entry without a name, and the marks', () async {
    await signIn('demo.bekele');
    final teacher = LiveTeacher();
    final mine = (await teacher.load()).judging.where((c) => c.title == 'Live check: project to judge').toList();
    expect(mine, hasLength(1));
    final (rubric, entries) = await teacher.judgeQueue(mine.first.id);
    expect(rubric.map((r) => r.name).toList(), ['Method', 'Explaining it']);
    expect(entries, hasLength(1));
    expect(entries.first.ref, startsWith('E-'));
    expect(entries.first.blocked, isEmpty);
    await expectLater(teacher.judge(entries.first.id, {for (final r in rubric) r.id: r.points + 1}, ''), throwsA(isA<ActionFailure>()));
    await failed();   // the refusal above is meant
    await teacher.judge(entries.first.id, {for (final r in rubric) r.id: 7}, 'Clear method.');
    final after = (await teacher.judgeQueue(mine.first.id)).$2;
    expect(after.first.myTotal, 14);
    print('judged ${entries.first.ref}: ${after.first.myTotal}');
  });

  test('a parent: what was paid for tutor courses', () async {
    await signIn('demo.tigist');
    final mine = await LiveFamily().payments();
    final live = mine.where((p) => p.course == 'Live check: algebra course').toList();
    expect(live, hasLength(1));
    expect(live.first.amount, 'ETB 600');
    expect(live.first.status, 'paid');
    print('payments: ${mine.length}; ${live.first.student} · ${live.first.amount}');
  });

  test('a student hands in, asks, sits an exam, joins a class and reads the report card', () async {
    final me = await signIn('demo.liya');
    final src = LiveSchoolWork();
    final w = await src.load(me);
    final open = w.work.firstWhere((x) => !x.locked);
    await src.submit(me, open, 'My answer from the phone.');
    expect((await src.load(me)).work.firstWhere((x) => x.id == open.id).submitted, isTrue);
    expect(w.lectures, isNotEmpty);
    await src.askLecture(w.lectures.first, 'Could you explain the last part again?');

    final exam = w.exams.firstWhere((e) => e.title.startsWith('Live check'));
    final paper = await src.examPaper(exam.id);
    expect(paper.questions, hasLength(3));
    final result = await src.submitExam(exam.id, {paper.questions[0].id: 0, paper.questions[1].id: 1, paper.questions[2].id: 2},
        DateTime.now().subtract(const Duration(minutes: 2)));
    expect((result.percent, result.passed), (100, true));

    final joined = await src.joinClass('live42');
    expect(joined.name, 'Live check: science club');
    await expectLater(src.joinClass('NOPE00'), throwsA(isA<ActionFailure>()));
    await failed(); // the wrong code is refused, as expected

    expect(w.reports, isNotEmpty);
    final card = await src.reportCard(me, w.reports.first.termId);
    expect(card, isNotNull);
  });

  test('a teacher marks what came in, and the parent hears about it', () async {
    final me = await signIn('demo.almaz');
    expect(me.id, isNotEmpty);
    final t = LiveTeacher();
    final data = await t.load();
    final mine = data.toMark.where((m) => m.answer == 'My answer from the phone.');
    final teacher = mine.isNotEmpty ? 'demo.almaz' : 'demo.bekele';
    if (mine.isEmpty) await signIn('demo.bekele');
    final work = (await t.load()).toMark.firstWhere((m) => m.answer == 'My answer from the phone.');
    print('marked by $teacher: ${work.title} (${work.points} points)');
    await t.mark(work, work.points, 'Clear and correct.');
    expect((await t.load()).toMark.where((m) => m.id == work.id), isEmpty);

    final parent = await signIn('demo.tigist');
    final notes = await LiveNotices().load(parent);
    expect(notes.map((n) => n.title).join(' | '), contains('marked'));
    final kids = await LiveFamily().children();
    final o = await LiveFamily().overview(kids.first);
    print('parent overview: classes ${o.classes.length}, exams ${o.exams.length}, reports ${o.reports.length}, attendance ${o.attendance.total}');
    final card = await LiveFamily().reportCard(kids.first, o.reports.first.termId);
    expect(card, isNotNull);
  });

  test('a student enters competitions: a quiz taken on the phone, and a team joined by its code', () async {
    await signIn('demo.natnael');
    final c = LiveCompete();
    final now = DateTime.now();
    final list = await c.list();
    print('natnael can see: ${list.map((x) => '${x.title} [${x.kind}, ${x.phase(now).name}, team ${x.teamMax}]').join('; ')}');
    final quizzes = list.where((x) => x.kind == 'quiz' && x.phase(now) == CompPhase.open && x.teamMax == 1).toList();
    if (quizzes.isNotEmpty) {
      final q = quizzes.first;
      await c.enter(q.id);
      await c.startQuiz(q.id);
      final questions = await c.quizQuestions(q.id);
      expect(questions, isNotEmpty);
      final r = await c.submitQuiz(q.id, {for (final x in questions) x.id: 0});
      print('quiz handed in: ${r.score}/${r.max}, rank ${r.rank}');
      await c.board(q.id);
    } else {
      print('no open single-entry quiz for this student');
    }
    final teams = list.where((x) => x.teamMax > 1 && x.phase(now) == CompPhase.open).toList();
    if (teams.isNotEmpty) {
      final comp = teams.first;
      await c.makeTeam(comp.id, 'Live Lions');
      final team = await c.myTeam(comp.id);
      expect(team?.name, 'Live Lions');
      expect(team?.code, isNotEmpty);
      await signIn('demo.liya');
      await c.joinTeam(team!.code);
      expect((await c.myTeam(comp.id))?.members.length, 2);
      print('team: ${team.name}, members now 2');
      if (comp.kind == 'quiz') {
        await signIn('demo.natnael'); // the captain takes it for the team
        await c.startQuiz(comp.id);
        final questions = await c.quizQuestions(comp.id);
        expect(questions, isNotEmpty);
        final r = await c.submitQuiz(comp.id, {for (final x in questions) x.id: 0});
        print('team quiz handed in: ${r.score}/${r.max}, rank ${r.rank}');
        await c.board(comp.id);
      }
    } else {
      print('no open team competition');
    }
    await c.awards();
    await c.certificates();
  });

  test('a student leaves a competition, and a teacher confirms a school team', () async {
    await signIn('demo.yared');
    final c = LiveCompete();
    final now = DateTime.now();
    final open = (await c.list()).where((x) => x.phase(now) == CompPhase.open).toList();
    final solo = open.where((x) => x.teamMax == 1 && !x.joined).toList();
    expect(solo, isNotEmpty, reason: 'the stand-in has no open competition left to join alone');
    await c.enter(solo.first.id);
    expect((await c.list()).firstWhere((x) => x.id == solo.first.id).joined, isTrue);
    await c.leave(solo.first.id);
    expect((await c.list()).firstWhere((x) => x.id == solo.first.id).joined, isFalse);
    print('entered and left: ${solo.first.title}');

    final team = open.where((x) => x.teamMax > 1).toList();
    expect(team, isNotEmpty, reason: 'the stand-in has no open team competition');
    // the app makes teams of one's own; a team for the school is made on the website, so ask the database directly
    await Supabase.instance.client.rpc('make_competition_team', params: {'p_comp': team.first.id, 'p_name': 'Live School Team', 'p_for': 'school', 'p_club': null});
    final code = (await c.myTeam(team.first.id))!.code;
    await signIn('demo.ruth');
    await c.joinTeam(code);
    await signIn('demo.bekele');
    final teacher = LiveTeacher();
    final waiting = (await teacher.load()).teams.where((t) => t.team == 'Live School Team').toList();
    expect(waiting, hasLength(1), reason: 'the teacher does not see the team to confirm');
    print('to confirm: ${waiting.first.team} · ${waiting.first.forName} · ${names(waiting.first.members)}');
    await teacher.confirmTeam(waiting.first.id);
    expect((await teacher.load()).teams.where((t) => t.team == 'Live School Team'), isEmpty);
    await signIn('demo.ruth');
    expect((await c.myTeam(team.first.id))?.confirmed, isTrue);
  });

  test('a parent links a second child with the family code', () async {
    await signIn('demo.kaleb');
    final code = '${await Supabase.instance.client.rpc('make_family_code')}'; // the student makes it on the website
    await signIn('demo.tigist');
    final name = await LiveFamily().link(code);
    expect(name, isNotEmpty);
    expect((await LiveFamily().children()).length, 2);
    await expectLater(LiveFamily().link(code), throwsA(isA<ActionFailure>()));
    await failed(); // a used code is refused, as expected
  });

  test('a teacher answers the question from the lecture, and the student is told', () async {
    final t = LiveTeacher();
    LectureQuestion? question;
    for (final who in ['demo.bekele', 'demo.almaz', 'demo.tutor']) {
      await signIn(who);
      for (final q in (await t.load()).questions) {
        if (q.body == 'Could you explain the last part again?') question = q;
      }
      if (question != null) {
        print('answered by $who: ${question.lesson}, asked by ${question.student}');
        break;
      }
    }
    expect(question, isNotNull, reason: 'the question the student asked waits for a teacher');
    expect(question!.lesson, isNotEmpty);
    await t.answerQuestion(question.id, 'Yes: we go over it on Monday.');
    expect((await t.load()).questions.where((q) => q.id == question!.id), isEmpty);
    final me = await signIn('demo.liya');
    expect((await LiveNotices().load(me)).map((n) => n.title).join(' | '), contains('answered'));
    await expectLater(t.answerQuestion(question.id, 'A student may not answer'), throwsA(isA<ActionFailure>()));
    await failed(); // the refusal is expected here
  });

  test('a school admin: teaching, roll call, notices, people and reports', () async {
    final me = await signIn('demo.almaz');
    expect(me.schoolAdmin, isTrue);
    final t = LiveTeacher();
    final data = await t.load();
    print('teacher: classes ${data.classes.length}, to mark ${data.toMark.length}, published exams ${data.publishedExams}, attempts ${data.attempts}');
    final sections = await t.sections(me);
    print('teacher: sections ${sections.map((s) => '${s.grade} ${s.name}${s.mine ? ' (mine)' : ''}').join(', ')}');
    expect(sections, isNotEmpty);
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    final roll = await t.roll(sections.first.id, today);
    expect(roll, isNotEmpty);
    await t.saveRoll(sections.first.id, today, [for (final r in roll) r.mark('present')]);
    final counts = await t.dayCounts([for (final s in sections) s.id], today);
    expect(counts[sections.first.id]?['present'], roll.length);
    await signIn('demo.tigist'); // the parent of a student in that section sees the day
    final child = (await LiveFamily().children()).firstWhere((k) => k.name.startsWith('Liya'));
    expect((await LiveFamily().overview(child)).attendance.total, greaterThan(0));
    await signIn('demo.almaz');

    final board = LiveNoticeBoard();
    await board.post(me.schoolId, title: 'Sports day on Friday', body: 'Bring water and a hat.');
    final posted = await board.list(me.schoolId);
    expect(posted.first.title, 'Sports day on Friday'); // newest first
    await board.events(me.schoolId);
    await board.remove(posted.first.id);
    expect((await board.list(me.schoolId)).where((n) => n.id == posted.first.id), isEmpty);

    final people = await LiveRoster().people(me.schoolId);
    final code = await LiveRoster().teacherCode(me.schoolId);
    print('admin: people ${names(people.map((p) => p.name))}; teacher code ${code == null ? 'hidden' : 'shown'}');
    expect(people.length, greaterThan(3));
    final ordered = [for (final p in people) p.name.toLowerCase()];
    expect(ordered, [...ordered]..sort(), reason: 'A to Z');
    expect(code, isNotNull);
    final waiting = people.where((p) => p.role == 'pending').toList();
    expect(waiting.map((p) => p.username), ['live.pending']);
    await LiveRoster().decide(waiting.single.id, true);
    expect((await LiveRoster().people(me.schoolId)).singleWhere((p) => p.username == 'live.pending').role, 'teacher');
  });

  test('a child asks a tutor, the parent approves, and they chat (the tutor sees nothing before the yes)', () async {
    final child = await signIn('demo.liya');
    final tutors = LiveTutors();
    final list = await tutors.directory();
    expect(list.map((t) => t.username), contains('demo.tutor'));
    final page = await tutors.page('demo.tutor');
    expect(page, isNotNull);
    final rules = await tutors.familyRules();
    expect(rules, isNotEmpty);
    final state = await tutors.ask(child, RequestDraft(tutorId: page!.id, subject: page.subjects.first, mode: 'online', message: 'Please help with fractions.', agree: true));
    expect(state, 'waiting_parent');

    var tutor = await signIn('demo.tutor');
    expect(await tutors.incoming(tutor), isEmpty, reason: 'nothing before the parent says yes');
    expect(await LiveRequestBadge().waiting(tutor), 0);

    final parent = await signIn('demo.tigist');
    final waiting = (await tutors.children(parent)).where((r) => r.status == 'waiting_parent').toList();
    expect(waiting, hasLength(1));
    await tutors.answerChild(waiting.single.id, true);

    tutor = await signIn('demo.tutor');
    final incoming = await tutors.incoming(tutor);
    expect(incoming.map((r) => r.id), contains(waiting.single.id));
    expect(await LiveRequestBadge().waiting(tutor), 1);
    await tutors.respond(waiting.single.id, 'accepted', note: 'Saturday works.');
    await tutors.send(tutor, waiting.single.id, 'Hello, see you Saturday.');

    await signIn('demo.liya');
    await tutors.send(child, waiting.single.id, 'Thank you!');
    expect((await tutors.mine(child)).single.status, 'accepted');
    final chat = await tutors.messages(waiting.single.id);
    expect(chat.map((m) => m.body), ['Hello, see you Saturday.', 'Thank you!'], reason: 'oldest first');
  });

  test('a tutor: the schedule', () async {
    final me = await signIn('demo.tutor');
    final list = await LiveDiary().mine(me);
    print('tutor: ${list.length} coming lectures: ${names(list.map((l) => l.title))}');
    expect(list, isNotEmpty);
    expect([for (final l in list) l.at!], [for (final l in list) l.at!]..sort());
    expect(list.first.course, isNotEmpty);
  });

  test('a tutor writes a course while it is also changed on a computer: both changes are kept', () async {
    final me = await signIn('demo.tutor'), desk = LiveDesk();
    expect(await desk.canPublish(), isTrue);
    expect(await desk.files(), isEmpty);
    final fresh = CourseParts.fresh(owner: me.id, week: 'Week 1'), first = fresh.copy()..course['title'] = 'Live check: waves';
    final week = '${first.units.single['id']}', soon = DateTime.now().toUtc().add(const Duration(days: 3)).toIso8601String();
    first.lessons.addAll([
      {...CourseParts.newLesson(week), 'title': 'What a wave is', 'body': '# A wave', 'transcript': 'said aloud'},
      {...CourseParts.newLesson(week), 'title': 'Later', 'scheduled_at': soon, 'release_at': soon},
    ]);
    first.work.add({...CourseParts.newWork(), 'title': 'Draw a wave'});
    addTearDown(() async => Supabase.instance.client.from('courses').delete().eq('id', first.id));
    await desk.save(fresh, first);
    await desk.save(fresh, first); // sent twice, as after a lost answer
    final base = (await desk.read(first.id))!;
    expect(base.lessons.map((l) => l['title']), ['What a wave is', 'Later']); // the tutor sees what is not open yet
    expect(DateTime.parse('${base.lessons.last['release_at']}').isAtSameMomentAs(DateTime.parse(soon)), isTrue);

    // the computer
    final there = base.copy();
    there.lessons.first['transcript'] = 'corrected on the computer';
    there.lessons.add({...CourseParts.newLesson(week), 'title': 'Added on the computer'});
    await desk.save(base, there);
    // the phone, which still has the older copy
    final here = base.copy();
    here.lessons.first['body'] = 'written on the phone';
    here.units.add(CourseParts.newWeek('Week 2'));
    here.lessons.last['unit_id'] = here.units.last['id'];
    here.course['published'] = true;
    final saved = await desk.save(base, here), now = (await desk.read(first.id))!;
    expect((now.lessons.first['body'], now.lessons.first['transcript']), ('written on the phone', 'corrected on the computer'));
    expect(now.lessons.map((l) => l['title']).toSet(), {'What a wave is', 'Later', 'Added on the computer'});
    expect(now.units.map((u) => u['title']), ['Week 1', 'Week 2']);
    expect(now.published, isTrue);
    expect(now.work.single['title'], 'Draw a wave');
    expect([for (final l in saved.lessons) l['id']], [for (final l in now.lessons) l['id']]);
  });

  test('a teacher opens a school course and saves it untouched: nothing in it changes', () async {
    final me = await signIn('demo.bekele'), desk = LiveDesk(), list = await desk.list(schoolId: me.schoolId);
    print('courses to write in: ${list.length}, own: ${list.where((c) => c.mine).length}');
    expect(list, isNotEmpty);
    final before = (await desk.read(list.first.id))!;
    expect(before.lessons, isNotEmpty);
    await desk.save(before, before.copy());
    expect(jsonEncode((await desk.read(list.first.id))!.toParams()), jsonEncode(before.toParams()));
  });

  test('notification settings, language and "open on my computer"', () async {
    final me = await signIn('demo.liya');
    final tools = LiveAccountTools();
    expect(await tools.deletionAskedAt(me), isNull);
    await tools.askDeletion(me, 'live check');
    expect(await tools.deletionAskedAt(me), isNotNull);
    await tools.cancelDeletion(me);
    expect(await tools.deletionAskedAt(me), isNull);
    final prefs = await tools.loadPrefs(me);
    expect(prefs.missing, isFalse);
    await tools.savePref(me, notifyGroups.first, const NotifyPref(inApp: true, push: false));
    expect((await tools.loadPrefs(me)).groups[notifyGroups.first]!.push, isFalse);
    await tools.setLanguage('am');
    await tools.sendToMyComputer('#compete');
    await LiveNotices().markRead(me, (await LiveNotices().load(me)).map((n) => n.id).toList());
  });
}

/// The bundled list would hide a failing database read, so the fallback here has nothing.
class _NoBooks implements BookSource {
  @override
  Future<List<Book>> load() async => const [];
}
