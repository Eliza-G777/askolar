import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/models.dart';
import 'package:askolar_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';

Book b(String id, {String kind = 'textbook', String subject = 'physics', String grade = '11', String country = 'ET', String url = 'https://x.org/a', String title = 'T', String note = ''}) =>
    Book(id: id, kind: kind, subject: subject, grade: grade, title: title, url: url, country: country, note: note);

void main() {
  schoolWorkTests();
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
