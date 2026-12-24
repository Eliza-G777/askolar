import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/models.dart';
import 'package:askolar_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';

Book b(String id, {String kind = 'textbook', String subject = 'physics', String grade = '11', String country = 'ET', String url = 'https://x.org/a', String title = 'T', String note = ''}) =>
    Book(id: id, kind: kind, subject: subject, grade: grade, title: title, url: url, country: country, note: note);

void main() {
  schoolWorkTests();
  noticeTests();
  lectureTests();
  calendarTests();
  competeTests();
  test('a username becomes name@domain like the website', () {
    expect(emailFor('  Liya ', 'askolar.app'), 'liya@askolar.app');
    expect(emailFor('liya@school.org', 'askolar.app'), 'liya@school.org');
    expect(emailFor('liya', ''), 'liya');
  });

  test('grades: all, one grade and ranges', () {
    expect(gradeFits('all', '9'), isTrue);
    expect(gradeFits('9', '9'), isTrue);
    expect(gradeFits('9', '10'), isFalse);
    expect(gradeFits('9-12', '11'), isTrue);
    expect(gradeFits('9-12', '8'), isFalse);
    expect(gradeFits('9-12', ''), isTrue);
  });

  final all = [
    b('1', subject: 'physics', grade: '11', title: 'Physics, Grade 11'),
    b('2', subject: 'chemistry', grade: '11', title: 'Chemistry, Grade 11'),
    b('3', subject: 'physics', grade: '9-12', kind: 'guide', title: 'Khan Academy', country: 'ALL'),
    b('4', country: 'KE', title: 'Other country'),
    b('5', url: 'http://insecure.example', title: 'Insecure'),
    b('6', subject: 'all', kind: 'exam', grade: '12', title: 'Grade 12 national exam'),
  ];

  test('filtering follows the website: a country plus free guides, https links only, subjects in STEM order', () {
    // physics (the 9-12 guide sorts by its first grade, so before Grade 11), chemistry, then books for every subject
    expect(filterBooks(all).map((x) => x.id).toList(), ['3', '1', '2', '6']);
    expect(filterBooks(all, country: '').map((x) => x.id), contains('4'));
    expect(filterBooks(all, country: 'KE').map((x) => x.id).toList(), ['3', '4']);
  });

  test('filtering by subject, grade, kind and a search word', () {
    expect(filterBooks(all, subject: 'physics', grade: '11').map((x) => x.id).toList(), ['3', '1']);
    expect(filterBooks(all, subject: 'physics', grade: '12').map((x) => x.id).toList(), ['3', '6'], reason: 'the exam is for every subject and is Grade 12');
    expect(filterBooks(all, kind: 'exam').map((x) => x.id).toList(), ['6']);
    expect(filterBooks(all, query: 'khan').map((x) => x.id).toList(), ['3']);
    expect(filterBooks(all, query: 'zzzz'), isEmpty);
  });

  test('shelves keep the library order and skip empty shelves', () {
    final s = shelves(filterBooks(all));
    expect(s.keys.toList(), ['textbook', 'exam', 'guide']);
  });

  test('every phrase has English, Amharic and Afaan Oromoo, and an unknown key falls back safely', () {
    for (final k in translationKeys) {
      expect(hasAllLanguages(k), isTrue, reason: 'missing a language for $k');
    }
    expect(tr(Lang.am, 'no-such-key'), 'no-such-key');
  });

  test('the bundled book list parses and every entry opens over https', () async {
    final list = await BundledBooks(() async => '[{"id":"a","kind":"textbook","subject":"physics","grade":"10","title":"X","url":"https://a.org"}]').load();
    expect(list.single.openable, isTrue);
    expect(list.single.gradeNo, 10);
  });
}

void schoolWorkTests() {
  group('school work', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    test('days until a due date count calendar days, not 24-hour blocks', () {
      expect(daysUntil(DateTime(2026, 12, 24, 1), now), 0);
      expect(daysUntil(DateTime(2026, 12, 25), now), 1);
      expect(daysUntil(DateTime(2026, 12, 23), now), -1);
      expect(daysUntil(DateTime(2027, 1, 3), now), 10);
    });

    test('a piece of work is overdue, due soon, open, handed in or marked', () {
      Work w({DateTime? due, bool submitted = false, int? grade}) => Work(id: 'a', title: 't', course: 'c', due: due, submitted: submitted, grade: grade);
      expect(w(due: DateTime(2026, 12, 23)).state(now), WorkState.overdue);
      expect(w(due: DateTime(2026, 12, 26)).state(now), WorkState.dueSoon);
      expect(w(due: DateTime(2027, 1, 3)).state(now), WorkState.open);
      expect(w().state(now), WorkState.open);
      expect(w(due: DateTime(2026, 12, 20), submitted: true).state(now), WorkState.submitted);
      expect(w(submitted: true, grade: 8).state(now), WorkState.marked);
    });

    test('rows from the database become work with the person\'s own hand-in only', () {
      final a = {'id': 'x1', 'title': 'Lab report', 'instructions': 'Write it up', 'due_date': '2027-01-04', 'points': 30, 'courses': {'title': 'Physics'}};
      final plain = Work.fromRows(a, null);
      expect(plain.course, 'Physics');
      expect(plain.points, 30);
      expect(plain.submitted, isFalse);
      final marked = Work.fromRows(a, {'grade': 27, 'feedback': 'Good'});
      expect(marked.grade, 27);
      expect(marked.feedback, 'Good');
      expect(Work.fromRows({'id': 'x2', 'title': 'No course'}, null).course, '');
    });

    test('the to-do list is soonest first with undated work last, and handed-in work moves out of it', () {
      final w = SchoolWork(work: [
        Work(id: '1', title: 'late', course: '', due: DateTime(2027, 2, 1)),
        Work(id: '2', title: 'undated', course: ''),
        Work(id: '3', title: 'soon', course: '', due: DateTime(2026, 12, 25)),
        Work(id: '4', title: 'done', course: '', submitted: true),
        Work(id: '5', title: 'marked', course: '', submitted: true, grade: 7),
      ]);
      expect(w.todo(now).map((x) => x.title), ['soon', 'late', 'undated']);
      expect(w.waiting().map((x) => x.title), ['done']);
      expect(w.marked().map((x) => x.title), ['marked']);
    });

    test('the sample data always has something to do, something waiting and something marked', () async {
      final w = await DemoSchoolWork(now).load(const Profile(id: 'd', username: 'd', fullName: 'D', role: 'student'));
      expect(w.todo(now), isNotEmpty);
      expect(w.waiting(), isNotEmpty);
      expect(w.marked(), isNotEmpty);
      expect(w.classes, isNotEmpty);
    });
  });
}

void noticeTests() {
  group('notifications and hand-ins', () {
    test('only the website\'s own in-app links are opened', () {
      AppNotice n(String link) => AppNotice(id: '1', title: 't', link: link);
      expect(n('#assignment-3').hasLink, isTrue);
      expect(n('#my/academy/assignments').hasLink, isTrue);
      expect(n('').hasLink, isFalse);
      expect(n('https://evil.example/x').hasLink, isFalse);
      expect(n('javascript:alert(1)').hasLink, isFalse);
    });

    test('a notice row becomes read when it has a read time', () {
      expect(AppNotice.fromJson({'id': 'a', 'title': 'x', 'read_at': null}).read, isFalse);
      expect(AppNotice.fromJson({'id': 'a', 'title': 'x', 'read_at': '2026-12-24T10:00:00Z'}).read, isTrue);
    });

    test('marked work is locked, and handing in keeps the answer', () {
      const w = Work(id: '1', title: 't', course: 'c');
      expect(w.locked, isFalse);
      final h = w.withAnswer('my answer');
      expect(h.submitted, isTrue);
      expect(h.answer, 'my answer');
      expect(const Work(id: '2', title: 't', course: 'c', submitted: true, grade: 5).locked, isTrue);
    });

    test('the sample source keeps hand-ins, refuses marked work and wrong class codes', () async {
      const me = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');
      final src = DemoSchoolWork(DateTime(2026, 12, 24));
      var w = await src.load(me);
      final open = w.todo(DateTime(2026, 12, 24)).first;
      await src.submit(me, open, 'done');
      w = await src.load(me);
      expect(w.work.firstWhere((x) => x.id == open.id).answer, 'done');
      expect(w.work.firstWhere((x) => x.id == open.id).submitted, isTrue);
      final marked = w.marked().first;
      expect(() => src.submit(me, marked, 'change'), throwsA(isA<ActionFailure>()));
      expect(() => src.joinClass('WRONG'), throwsA(isA<ActionFailure>()));
      final c = await src.joinClass(' demo11 ');
      expect(c.name, contains('chemistry'));
      expect((await src.load(me)).classes.where((x) => x.id == c.id).length, 1);
      await src.joinClass('DEMO11');
      expect((await src.load(me)).classes.where((x) => x.id == c.id).length, 1);
    });

    test('the sample notifications can be marked read one at a time or all at once', () async {
      const me = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');
      final src = DemoNotices();
      expect((await src.load(me)).where((n) => !n.read).length, 2);
      await src.markRead(me, ['n1']);
      expect((await src.load(me)).where((n) => !n.read).length, 1);
      await src.markRead(me);
      expect((await src.load(me)).where((n) => !n.read).length, 0);
    });
  });
}

void lectureTests() {
  group('lectures', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    Lecture at(String id, DateTime t) => Lecture(id: id, courseId: 'c', title: id, course: 'C', at: t);
    final all = SchoolWork(lectures: [
      at('today-early', DateTime(2026, 12, 24, 8)),
      at('in-3', DateTime(2026, 12, 27, 9)),
      at('in-9', DateTime(2027, 1, 2, 9)),
      at('back-2', DateTime(2026, 12, 22, 9)),
      at('back-9', DateTime(2026, 12, 15, 9)),
      const Lecture(id: 'undated', courseId: 'c', title: 'u', course: 'C'),
    ]);

    test('this week is today and the next seven days, soonest first; today counts even if it already started', () {
      expect(all.upcoming(now).map((l) => l.id), ['today-early', 'in-3']);
    });

    test('earlier is the last seven days, newest first; older and undated lectures are left out', () {
      expect(all.earlier(now).map((l) => l.id), ['back-2']);
    });

    test('a lecture row from the database keeps its course, room and links, and only https links open', () {
      final l = Lecture.fromRow({'id': 'x', 'course_id': 'k', 'title': 'T', 'scheduled_at': '2026-12-24T10:00:00Z', 'room': 'R1', 'minutes': 45,
          'slides_url': 'https://a.org/s', 'video_url': 'http://insecure.org/v', 'courses': {'title': 'Physics'}});
      expect(l.course, 'Physics');
      expect(l.room, 'R1');
      expect(l.minutes, 45);
      expect(Lecture.openable(l.slidesUrl), isTrue);
      expect(Lecture.openable(l.videoUrl), isFalse);
      expect(Lecture.openable('javascript:alert(1)'), isFalse);
    });

    test('the sample source keeps asked questions and refuses an empty one', () async {
      final src = DemoSchoolWork(now);
      final w = await src.load(const Profile(id: 'd', username: 'd', fullName: 'D', role: 'student'));
      await src.askLecture(w.lectures.first, '  Why?  ');
      expect(src.questions, ['Why?']);
      expect(() => src.askLecture(w.lectures.first, '   '), throwsA(isA<ActionFailure>()));
    });
  });
}

void calendarTests() {
  group('calendar and attendance', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    SchoolEvent e(String id, DateTime s, [DateTime? end]) => SchoolEvent(id: id, title: id, kind: 'event', startsOn: s, endsOn: end);

    test('today\'s events, events still running and later ones are coming; finished ones are not, and the list is in date order', () {
      final w = SchoolWork(events: [
        e('later', DateTime(2027, 1, 10)),
        e('finished', DateTime(2026, 12, 20), DateTime(2026, 12, 23)),
        e('running', DateTime(2026, 12, 22), DateTime(2026, 12, 26)),
        e('today', DateTime(2026, 12, 24)),
      ]);
      expect(w.coming(now).map((x) => x.id), ['running', 'today', 'later']);
    });

    test('attendance counts each status, and the rate counts present and late as there and leaves excused days out', () {
      AttendanceDay d(String s) => AttendanceDay(day: DateTime(2026, 12, 1), status: s);
      final sum = AttendanceSummary.of([d('present'), d('present'), d('late'), d('absent'), d('excused')]);
      expect(sum.present, 2);
      expect(sum.late, 1);
      expect(sum.absent, 1);
      expect(sum.excused, 1);
      expect(sum.total, 5);
      expect(sum.ratePercent, 75);
      expect(const AttendanceSummary().ratePercent, 0);
      expect(AttendanceSummary.of([d('excused')]).ratePercent, 0);
    });

    test('rows from the database become events and attendance days, and a profile keeps its school', () {
      final ev = SchoolEvent.fromRow({'id': '1', 'title': 'Fair', 'kind': 'exam', 'starts_on': '2027-01-08', 'ends_on': '2027-01-10', 'details': 'Hall'});
      expect(ev.kind, 'exam');
      expect(ev.endsOn, DateTime(2027, 1, 10));
      final a = AttendanceDay.fromRow({'day': '2026-12-01', 'status': 'late', 'note': 'Bus'});
      expect(a.status, 'late');
      expect(a.note, 'Bus');
      expect(Profile.fromJson({'id': 'u', 'school_id': 's1'}).schoolId, 's1');
      expect(Profile.fromJson({'id': 'u'}).schoolId, '');
    });
  });
}

void competeTests() {
  final now = DateTime(2026, 12, 24, 12);
  Competition c(String id, {int from = -2, int to = 5, String status = 'published', int teamMax = 1, String? mine}) =>
      Competition(id: id, title: id, startsAt: now.add(Duration(days: from)), endsAt: now.add(Duration(days: to)), status: status, teamMax: teamMax, mine: mine);
  test('a competition is open, coming soon or past, like on the website', () {
    expect(c('a').phase(now), CompPhase.open);
    expect(c('b', from: 3, to: 9).phase(now), CompPhase.soon);
    expect(c('c', from: -9, to: -1).phase(now), CompPhase.past);
    expect(c('d', status: 'closed').phase(now), CompPhase.past);
  });
  test('inPhase keeps one phase and puts the soonest end first; results newest first', () {
    final all = [c('late', to: 9), c('soon', to: 2), c('old', from: -30, to: -20), c('older', from: -60, to: -50)];
    expect([for (final x in inPhase(all, CompPhase.open, now)) x.id], ['soon', 'late']);
    expect([for (final x in inPhase(all, CompPhase.past, now)) x.id], ['old', 'older']);
  });
  test('team size and my entry come from the row', () {
    final x = Competition.fromJson({'id': 'x', 'title': 'T', 'team_max': 3, 'mine': 'joined', 'entrants': 4, 'starts_at': '2026-12-20T00:00:00Z', 'ends_at': '2026-12-30T00:00:00Z'});
    expect(x.isTeam, isTrue);
    expect(x.joined, isTrue);
    expect(Competition.fromJson({'id': 'y', 'title': 'U'}).isTeam, isFalse);
    expect(Competition.fromJson({'id': 'y', 'title': 'U'}).joined, isFalse);
  });
  test('the demo source enters once and refuses a wrong team code', () async {
    final src = DemoCompete(now);
    await src.enter('c1');
    expect((await src.list()).firstWhere((x) => x.id == 'c1').joined, isTrue);
    await expectLater(src.joinTeam('NOPE'), throwsA(isA<ActionFailure>()));
    await expectLater(src.enter('c2'), throwsA(isA<ActionFailure>()));
  });
}
