// Asking every matching tutor at once, being available now, and a course that is joined or bought at once.
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/course_maker.dart';
import 'package:supademy_mobile/screens/tutors.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/tutor_calls.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show liya, makeState, person;
import 'tutor_courses_test.dart' show bootAt, press;

/// A parent whose child waits for a yes; a database without the update when [old].
class _Desk extends DemoCalls {
  _Desk({this.old = false}) : super(onTaken: (_, _) {});
  final bool old;
  List<TutorCall> list = [TutorCall(id: 'c1', subject: 'Physics', status: 'waiting_parent', mine: false, child: 'Liya', message: 'Forces', budget: 200, createdAt: DateTime.now())];
  @override
  Future<List<TutorCall>?> mine(Profile who) async => old ? null : list;
  @override
  Future<List<TutorCall>?> open(Profile who) async => old ? null : super.open(who);
  @override
  Future<void> answerChild(Profile who, String id, bool yes) async => list = [for (final c in list) c.copyWith(status: yes ? 'open' : 'parent_declined')];
}

class _Tutors extends DemoTutors {
  _Tutors(this.desk);
  final CallDesk desk;
  @override
  CallDesk get calls => desk;
}

class _Market extends DemoMarket {
  DraftCourse? sent;
  @override
  Future<void> create(DraftCourse c, {required String Function(int n) weekName}) async => sent = c;
}

void main() {
  Future<void> show(WidgetTester t, Widget page) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await t.pumpAndSettle();
  }

  test('a request is read as the database sends it, for a family and for a tutor', () {
    final c = TutorCall.fromJson({'id': 'a', 'subject': 'Physics', 'subject_id': 'physics', 'mode': 'online', 'learner_grade': 'Grade 10', 'budget': 250, 'status': 'taken', 'mine': false, 'child': 'Liya T.',
      'tutor': {'name': 'Mekdes', 'username': 'mekdes'}, 'request_status': 'accepted', 'created_at': '2026-12-28T10:00:00Z'});
    expect([c.budget, c.tutorName, c.child, c.shows, c.isOpen], [250, 'Mekdes', 'Liya T.', true, false]);
    final open = TutorCall.fromJson({'id': 'b', 'subject': 'Maths', 'budget': null});
    expect([open.status, open.budget, open.shows], ['open', null, true]);
    expect(Tutor.fromJson({'available_until': DateTime.now().add(const Duration(hours: 1)).toUtc().toIso8601String()}).availableNow, isTrue);
    expect(Tutor.fromJson({'available_until': '2020-01-01T00:00:00Z'}).availableNow, isFalse);
    expect(TutorCourse.fromJson({'id': 'c', 'instant': true}).instant, isTrue);
  });

  testWidgets('a student asks all tutors once; a parent has to say yes first', (t) async {
    await show(t, TutorsTab(state: await makeState(user: liya), source: DemoTutors(), onSignIn: () {}, openSite: (_, _) {}));
    await press(t, 'ask-all');
    expect(find.text('In person'), findsOneWidget);   // only the filter behind the form: a student asks for online sessions
    await press(t, 'call-send');
    expect(find.byKey(const Key('call-send')), findsOneWidget);   // nothing chosen yet: the form stays
    await press(t, 'call-subject');
    await t.tap(find.text('Physics').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('call-help')), 'Motion graphs');
    await t.enterText(find.byKey(const Key('call-price')), '250');
    await press(t, 'call-agree');
    await press(t, 'call-send');
    expect(find.text('Waiting for a parent'), findsWidgets);
    expect(find.textContaining('250 birr per hour'), findsOneWidget);
    await press(t, 'call-end-demo-call-2');
    await press(t, 'end-yes');
    expect(find.textContaining('250 birr per hour'), findsNothing);
  });

  testWidgets('a parent says yes before tutors see a child\'s request, and it counts on the bar', (t) async {
    final desk = _Desk(), counts = <int>[];
    await show(t, TutorsTab(state: await makeState(user: person('parent')), source: _Tutors(desk), onSignIn: () {}, openSite: (_, _) {}, onWaiting: counts.add));
    await press(t, 'approve-card');
    final waiting = counts.last;
    await press(t, 'call-yes-c1');
    expect(desk.list.single.status, 'open');
    expect(find.text('Looking for a tutor'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(counts.last, waiting - 1);
  });

  testWidgets('a tutor goes available, takes an open request, and it becomes theirs', (t) async {
    final counts = <int>[];
    await show(t, TutorInboxTab(state: await makeState(user: person('tutor')), source: DemoTutors(), onWaiting: counts.add));
    expect(counts.last, 2);
    await press(t, 'available-now');
    expect(t.widget<SwitchListTile>(find.byKey(const Key('available-now'))).value, isTrue);
    expect(find.textContaining('Until '), findsOneWidget);
    await press(t, 'take-demo-call-1');
    expect(counts.last, 1);
    expect(find.byKey(const Key('incoming-demo-in-demo-call-1')), findsOneWidget);
    expect(find.byKey(const Key('talk-demo-in-demo-call-1')), findsOneWidget);
  });

  test('a request somebody else took is refused, and two may be open', () async {
    final desk = DemoCalls(onTaken: (_, _) {}), tutor = person('tutor'), mum = person('parent');
    await desk.take(tutor, 'demo-call-1');
    await expectLater(desk.take(tutor, 'demo-call-1'), throwsA(isA<ActionFailure>()));
    const d = CallDraft(subjectId: 'math', subject: 'Maths', mode: 'online', learnerName: 'Sami', message: 'x', agree: true);
    expect([await desk.ask(mum, d), await desk.ask(mum, d)], ['open', 'open']);
    await expectLater(desk.ask(mum, d), throwsA(isA<ActionFailure>()));
  });

  testWidgets('before the database update, nothing about it shows', (t) async {
    final src = _Tutors(_Desk(old: true));
    await show(t, TutorsTab(state: await makeState(user: liya), source: src, onSignIn: () {}, openSite: (_, _) {}));
    expect(find.byKey(const Key('ask-all')), findsNothing);
    await show(t, TutorInboxTab(state: await makeState(user: person('tutor')), source: src));
    expect(find.byKey(const Key('available-now')), findsNothing);
    expect(find.byKey(const Key('take-demo-call-1')), findsNothing);
  });

  testWidgets('a course that opens at once is bought without waiting, and the page to pay opens', (t) async {
    await bootAt(t, liya, 'tutors/courses');
    await press(t, 'tc-demo-c-fast');
    expect(find.text('Buy this course'), findsOneWidget);
    await press(t, 'tc-ask');
    expect(find.byKey(const Key('place-note')), findsNothing);
    await press(t, 'place-agree');
    await press(t, 'place-send');
    expect(find.textContaining('#tutor-course/demo-c-fast'), findsOneWidget);
  });

  testWidgets('a tutor sets the price while making a course, and must say how to be paid', (t) async {
    final m = _Market();
    await t.pumpWidget(MaterialApp(home: CourseMakerPage(state: await makeState(user: person('tutor')), market: m)));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('cm-title')), 'Optics');
    await t.enterText(find.byKey(const Key('cm-links')), 'Mirrors https://youtu.be/dQw4w9WgXcQ');
    await press(t, 'cm-add');
    expect(find.byKey(const Key('cm-price')), findsNothing);
    await press(t, 'cm-publish');
    await t.enterText(find.byKey(const Key('cm-price')), '300');
    await press(t, 'cm-save');
    expect(m.sent, isNull);
    expect(find.text('Write how families pay you'), findsOneWidget);
    await t.enterText(find.byKey(const Key('cm-how')), 'Telebirr');
    await press(t, 'cm-save');
    expect([m.sent!.price, m.sent!.howToPay, m.sent!.instant, m.sent!.publish], [300, 'Telebirr', true, true]);
  });
}
