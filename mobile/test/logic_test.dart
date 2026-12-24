import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/models.dart';
import 'package:askolar_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';

Book b(String id, {String kind = 'textbook', String subject = 'physics', String grade = '11', String country = 'ET', String url = 'https://x.org/a', String title = 'T', String note = ''}) =>
    Book(id: id, kind: kind, subject: subject, grade: grade, title: title, url: url, country: country, note: note);

void main() {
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
