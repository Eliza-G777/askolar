import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/course.dart';
import 'package:supademy_mobile/screens/course_edit.dart';
import 'package:supademy_mobile/screens/school_courses.dart';
import 'package:supademy_mobile/screens/teaching_courses.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/routes.dart';
import 'package:flutter/widgets.dart' show Key, Size;
import 'package:flutter_test/flutter_test.dart';

import 'app_test.dart' show boot, liya, makeState, person;

const _mine = '0b9f6a52-1111-4222-8333-444455556666', _other = '1c9f6a52-1111-4222-8333-444455556666', _lesson = '2d9f6a52-1111-4222-8333-444455556666';

/// A student with one course, whose address looks as it does on the website.
class _Work extends DemoSchoolWork {
  @override
  Future<SchoolWork> load(Profile who) async => const SchoolWork(courses: [CourseInfo(id: _mine, title: 'Optics')], classes: [], work: [], lectures: [], events: [], attendance: [], reports: [], exams: []);
  @override
  Future<List<CourseWeek>> outline(String courseId) async => const [CourseWeek('Week 1', [Lecture(id: _lesson, courseId: _mine, title: 'Mirrors', course: 'Optics', body: 'Light bounces off a mirror.')])];
}

void main() {
  Future<void> open(WidgetTester t, String link, {Profile who = liya}) async {
    await boot(t, await makeState(user: who), work: _Work(), first: () async => Uri.parse('askolar://$link'));
    await t.pumpAndSettle();
  }

  testWidgets("a link to one of the student's own courses opens the app's course screen", (t) async {
    await open(t, 'course-$_mine');
    expect(find.byType(CoursePage), findsOneWidget);
    expect(find.text('Mirrors'), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('a link to a lesson opens its course with the lesson on top', (t) async {
    await open(t, 'lesson-$_mine-$_lesson');
    expect(find.byType(CoursePage), findsOneWidget);
    expect(find.textContaining('Light bounces off a mirror.', findRichText: true), findsOneWidget);
  });

  testWidgets("another course, another tab and other people get the website's page", (t) async {
    await open(t, 'course-$_other');
    expect(find.textContaining('course-$_other'), findsOneWidget);
    await open(t, 'course-$_mine/assignments');
    expect(find.textContaining('course-$_mine/assignments'), findsOneWidget);
    await open(t, 'course-$_mine', who: person('teacher'));
    expect(find.textContaining('site:'), findsOneWidget);
    expect(find.byType(CoursePage), findsNothing);
  });

  testWidgets('a link to edit a course opens the course editor for whoever teaches, and the website for others', (t) async {
    await open(t, 'course-edit-demo-c-chem', who: person('teacher'));
    expect(find.byType(CourseEditPage), findsOneWidget);
    expect(find.text('Balancing equations'), findsOneWidget);
    await open(t, 'course-edit-new', who: person('teacher'));
    expect(find.byType(SchoolCoursesPage), findsOneWidget);
    await open(t, 'course-edit-new', who: person('tutor'));
    expect(find.byType(TeachingCoursesPage), findsOneWidget);
    await open(t, 'course-edit-$_mine');
    expect(find.textContaining('site:'), findsOneWidget);
  });

  testWidgets('a page made for a wide screen says so on a phone, and the note can be closed', (t) async {
    t.view.physicalSize = const Size(390, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await open(t, 'course-report-abc', who: person('teacher'));
    expect(find.byKey(const Key('big-note')), findsOneWidget);
    await t.tap(find.byKey(const Key('big-note-close')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('big-note')), findsNothing);
    expect(find.textContaining('site:'), findsOneWidget);
    await open(t, 'help');
    expect(find.byKey(const Key('big-note')), findsNothing);
  });

  test('which pages want a wide screen', () {
    for (final r in ['edit-new', 'course-edit-1', 'admin', 'books/desk', 'my/tutors/studio']) { expect(wantsBigScreen('https://x.example/#$r'), isTrue, reason: r); }
    for (final r in ['', 'help', 'blog', 'my/school', 'read/x', 'administration']) { expect(wantsBigScreen('https://x.example/#$r'), isFalse, reason: r); }
  });
}
