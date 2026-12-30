// Tutors' own courses in the app: finding one, what each kind of person may do, and a student's or a child's place.
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/course.dart' show CoursePage;
import 'package:supademy_mobile/screens/shell.dart' show SitePage;
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_test.dart' show boot, liya, makeState, person;

Future<void> press(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Opens a link as a tapped notification would.
Future<void> bootAt(WidgetTester t, Profile? who, String link) async {
  await boot(t, await makeState(user: who), first: () async => Uri.parse('askolar://$link'));
  await t.pumpAndSettle();
}

void main() {
  test('a course is read with its weeks, loose lectures, price and places, and odd answers do not break it', () {
    final d = TutorCourseDetail.fromJson({
      'id': 'c1', 'title': 'Optics', 'tutor_name': 'Hana', 'tutor_username': 'hana', 'lectures': 3, 'price': {'amount_minor': 45050, 'currency': 'ETB'},
      'syllabus': {'objectives': ' See light bend ', 'grading': ''},
      'units': [{'id': 'u1', 'title': 'Week 1', 'summary': null}],
      'lessons': [{'unit_id': 'u1', 'title': 'Mirrors', 'minutes': 40}, {'unit_id': null, 'title': 'Welcome', 'minutes': null}],
      'places': [{'user_id': 'k1', 'status': 'active'}],
    });
    expect(d.course.price, '450.50 ETB');
    expect(d.syllabus, {'objectives': 'See light bend'});
    expect(d.weeks.map((w) => (w.title, w.lectures.length)), [('Week 1', 1), ('', 1)]);
    expect(d.places['k1'], 'active');
    final empty = TutorCourseDetail.fromJson({'id': 'c2'});
    expect([empty.course.price.isEmpty, empty.weeks.isEmpty, empty.places.isEmpty, empty.mine], [true, true, true, false]);
  });

  test('a course matches words in its title, its tutor and its grade, and one subject', () {
    final c = TutorCourse.fromJson({'id': 'c', 'title': 'Optics', 'tutor_name': 'Hana Bekele', 'grade': 'Grade 10', 'subject_id': 'physics'});
    expect([c.matches('opt', ''), c.matches('HANA', 'physics'), c.matches('grade 10', ''), c.matches('', 'chemistry'), c.matches('biology', '')], [true, true, true, false, false]);
  });

  testWidgets('a visitor sees what a course covers and is asked to sign in', (t) async {
    await bootAt(t, null, 'tutors/courses');
    expect(find.text('Demo: Python from zero'), findsOneWidget);
    await press(t, 'tc-demo-c-chem');
    expect(find.textContaining('Titration'), findsOneWidget);
    expect(find.text('450 ETB'), findsOneWidget);
    expect(find.byKey(const Key('tc-ask')), findsNothing);
    await press(t, 'tc-login');
    expect(find.byKey(const Key('tc-login')), findsNothing);
  });

  testWidgets('a student asks for a place, must accept the rules, and can take it back', (t) async {
    await bootAt(t, liya, 'tutors/courses');
    await press(t, 'tc-demo-c-chem');
    await press(t, 'tc-ask');
    await press(t, 'place-send');
    expect(find.text('Waiting for the tutor'), findsNothing);
    await press(t, 'place-agree');
    await press(t, 'place-send');
    expect(find.text('Waiting for the tutor'), findsOneWidget);
    await press(t, 'tc-back');
    await press(t, 'place-yes');
    expect(find.byKey(const Key('tc-ask')), findsOneWidget);
  });

  testWidgets('a student accepts an invitation from their places and opens the course in the app', (t) async {
    await bootAt(t, liya, 'my/tutors/places');
    expect(find.text('You are invited'), findsOneWidget);
    await press(t, 'tc-demo-c-py');
    await press(t, 'tc-ask');
    await press(t, 'place-agree');
    await press(t, 'place-send');
    await press(t, 'tc-open');
    expect(find.byType(CoursePage), findsOneWidget);
    expect(find.text('Demo: Python from zero'), findsWidgets);
  });

  testWidgets('a parent asks for the child who has no place, and can end a place', (t) async {
    await bootAt(t, person('parent'), 'my/tutors/places');
    await press(t, 'tc-demo-c-chem');
    expect(find.text('Has a place'), findsOneWidget);
    await press(t, 'tc-ask');
    expect(find.text('Yared Abebe'), findsOneWidget);   // the only one who may be asked for
    await press(t, 'place-agree');
    await press(t, 'place-send');
    expect(find.byKey(const Key('tc-ask')), findsNothing);
    await press(t, 'tc-stop-k1');
    await press(t, 'place-yes');
    expect(find.text('Ended by a parent'), findsOneWidget);
  });

  testWidgets('a teacher can look but not ask, and their places link stays a page of the website', (t) async {
    await bootAt(t, person('teacher'), 'tutors/courses');
    await press(t, 'tc-demo-c-chem');
    expect(find.byKey(const Key('tc-ask')), findsNothing);
    expect(find.text('Students and parents can ask for a place.'), findsOneWidget);
    await bootAt(t, person('teacher'), 'my/tutors/places');
    expect(find.byType(SitePage), findsOneWidget);
  });

  test('the samples keep the database\'s rules', () async {
    final m = DemoMarket();
    await expectLater(m.ask(liya, 'demo-c-chem', agree: false), throwsA(isA<ActionFailure>()));
    expect(await m.ask(liya, 'demo-c-chem', agree: true), 'requested');
    await expectLater(m.ask(liya, 'demo-c-chem', agree: true), throwsA(isA<ActionFailure>()));
    expect(await m.ask(liya, 'demo-c-py', agree: true), 'active');
  });
}
