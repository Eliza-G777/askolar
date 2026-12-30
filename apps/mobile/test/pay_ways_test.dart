import 'package:supademy_mobile/earnings.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/pay_ways.dart';
import 'package:supademy_mobile/screens/course_maker.dart';
import 'package:supademy_mobile/screens/earnings.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A desk that answers with a report, as a database with my_earnings() does.
class _Desk extends DemoPayDesk {
  _Desk(this.report);
  final EarningsReport report;
  @override
  bool get isDemo => false;
  @override
  Future<EarningsReport?> earnings() async => report;
}

/// An older database: no ways to pay, no report.
class _Old extends DemoPayDesk {
  @override
  bool get isDemo => false;
  @override
  Future<List<PayWay>?> mine() async => null;
}

void main() {
  late AppState s;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    s = AppState(DemoAuth(prefs), prefs)..user = const Profile(id: 'demo-tutor', username: 'demo.tutor', fullName: 'Hanna Girma', role: 'tutor');
  });
  Future<void> open(WidgetTester t, PayDesk desk) async {
    t.view.physicalSize = const Size(1080, 12000); t.view.devicePixelRatio = 3; addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: EarningsPage(state: s, tutors: DemoTutors(), market: DemoMarket(), fees: DemoIncome(), openCourse: (_) {}, desk: desk)));
    await t.pumpAndSettle();
  }
  Future<void> press(WidgetTester t, String k) async { await t.ensureVisible(find.byKey(Key(k))); await t.tap(find.byKey(Key(k))); await t.pumpAndSettle(); }

  test('numbers are tidied and checked as the database does it', () async {
    final d = DemoPayDesk();
    await d.save(const PayWay(way: 'telebirr', accountName: 'Hanna Girma', accountNo: '+251 911-22 33 44'));
    expect((await d.mine())!.single.accountNo, '0911223344');
    Future<void> no(PayWay w, String why) => expectLater(d.save(w), throwsA(isA<ActionFailure>().having((e) => e.message, 'why', contains(why))));
    await no(const PayWay(way: 'telebirr', accountName: 'Hanna Girma', accountNo: '0911223344'), 'already');
    await no(const PayWay(way: 'mpesa', accountName: 'Hanna Girma', accountNo: '12345'), 'phone number');
    await no(const PayWay(way: 'cbe', accountName: 'Hanna Girma', accountNo: '12x'), 'account number');
    await no(const PayWay(way: 'cbe', accountNo: '1000123456789'), 'name on the account');
    await no(const PayWay(way: 'bank', accountName: 'Hanna Girma', accountNo: '1000123456789'), 'name of the bank');
    await d.save(const PayWay(way: 'cash'));
    expect((await d.mine())!.length, 2);
  });

  test('the report of the database is read as it is', () {
    final e = EarningsReport.fromJson({
      'received_minor': 65000, 'month_minor': 45000, 'waiting_minor': 20000, 'unpaid_minor': 0, 'online_minor': 100,
      'months': [{'month': '2026-11', 'amount_minor': 20000}, {'month': '2026-12', 'amount_minor': 45000}],
      'rows': [
        {'id': '1', 'status': 'pending', 'ref': 'CKR8', 'way': 'telebirr', 'ref_seen': true, 'amount_minor': 20000, 'session_id': 's1', 'course_id': null},
        {'id': '2', 'status': 'paid', 'amount_minor': 45000, 'course_id': 'c1'}, {'id': '3', 'status': 'paid', 'to_return': true, 'amount_minor': 100},
      ],
    });
    expect([e.receivedMinor, e.months.last.month.month, e.open.map((r) => r.id).join(), e.done.single.id, e.rows.first.courseId], [65000, 12, '13', '2', '']);
  });

  test('without it the sums come from the sessions and fees already read', () {
    TutorSession x(String id, String pay, {String status = 'done', String at = '2026-12-20T08:00:00Z'}) =>
        TutorSession.fromJson({'id': id, 'starts_at': at, 'fee_minor': 20000, 'status': status, 'as_tutor': true, 'payment': {'id': 'p-$id', 'status': pay, 'provider': 'manual', 'claimed_at': '2026-12-21T08:00:00Z', 'way': 'cbe', 'ref': 'FT1234'}})!;
    final e = EarningsReport.of(Earnings([x('a', 'paid'), x('b', 'paid', at: '2026-10-02T08:00:00Z'), x('c', 'pending'), x('d', 'paid', status: 'cancelled'), x('f', '')], const []), whole: false, now: DateTime(2026, 12, 28));
    expect([e.receivedMinor, e.monthMinor, e.waitingMinor, e.unpaidMinor], [40000, 20000, 20000, 20000]);
    expect(e.months.map((m) => m.minor), [0, 0, 0, 20000, 0, 20000]);
    expect(e.open.map((r) => r.sessionId).toSet(), {'c', 'd'});
    expect(e.open.first.ref, 'FT1234');
  });

  testWidgets('a tutor says how families pay, once, and changes it', (t) async {
    final d = DemoPayDesk();
    await open(t, d);
    await press(t, 'pw-add');
    expect(find.text('Telebirr'), findsWidgets);
    await t.enterText(find.byKey(const Key('pw-no')), '123');
    await press(t, 'pw-save');
    expect(find.textContaining('Check the phone number'), findsOneWidget);
    await t.enterText(find.byKey(const Key('pw-no')), '0911223344');
    await press(t, 'pw-save');
    expect(find.textContaining('0911223344'), findsOneWidget);
    await press(t, 'pw-add');
    await press(t, 'pw-way');
    await t.tap(find.text('Cash').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pw-no')), findsNothing);
    await press(t, 'pw-save');
    expect((await d.mine())!.map((w) => w.way), ['telebirr', 'cash']);
    await press(t, 'drop-cash');
    await press(t, 'pw-remove-yes');
    expect((await d.mine())!.map((w) => w.way), ['telebirr']);
  });

  testWidgets('the earnings page shows the way, the payment number and a number used twice', (t) async {
    await open(t, _Desk(EarningsReport(monthMinor: 45000, receivedMinor: 65000, waitingMinor: 20000, months: [(month: DateTime(2026, 11), minor: 20000), (month: DateTime(2026, 12), minor: 45000)], rows: [
      const PaidRow(id: '1', title: 'Maths', student: 'Hana B.', amountMinor: 20000, status: 'pending', way: 'telebirr', ref: 'CKR8A1B2C3', refSeen: true, sessionId: 's1'),
      for (var i = 0; i < 12; i++) PaidRow(id: 'd$i', title: 'Algebra', student: 'Student $i', amountMinor: 1000, status: 'paid', way: 'cbe', courseId: 'c'),
    ])));
    expect(find.text('Telebirr · CKR8A1B2C3'), findsOneWidget);
    expect(find.textContaining('sent with another payment too'), findsOneWidget);
    expect([find.text('450'), find.text('650'), find.text('200')].map((f) => f.evaluate().length), [1, 1, 1]);
    expect(find.text('Student 11'), findsNothing);
    await press(t, 'ea-all');
    expect(find.text('Student 11'), findsOneWidget);
  });

  testWidgets('with an older database the page still works, and leaves out what is not there', (t) async {
    await open(t, _Old());
    expect(find.byKey(const Key('pay-ways')), findsNothing);
    expect(find.byKey(const Key('fee-yes-fee-1')), findsOneWidget);
    expect(find.textContaining('last 60 days'), findsOneWidget);
  });

  testWidgets('a tutor with a saved way does not write it again for a course', (t) async {
    final d = DemoPayDesk();
    await d.save(const PayWay(way: 'cash'));
    t.view.physicalSize = const Size(1080, 12000); t.view.devicePixelRatio = 3; addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: CourseMakerPage(state: s, market: DemoMarket(), desk: d)));
    await t.pumpAndSettle();
    if (find.byKey(const Key('cm-publish')).evaluate().isNotEmpty) await press(t, 'cm-publish');
    expect(find.byKey(const Key('cm-price')), findsOneWidget);
    expect(find.byKey(const Key('cm-how')), findsNothing);
  });
}
