import 'package:supademy_mobile/earnings.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/portfolio.dart';
import 'package:supademy_mobile/screens/earnings.dart';
import 'package:supademy_mobile/screens/portfolio.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/tutor_courses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

TutorSession _x(String id, {int fee = 20000, String pay = '', String status = 'done', bool asTutor = true}) =>
    TutorSession.fromJson({'id': id, 'starts_at': '2026-12-20T08:00:00Z', 'minutes': 60, 'fee_minor': fee, 'status': status, 'as_tutor': asTutor, 'payment': {'id': 'p-$id', 'status': pay, 'provider': 'manual'}, 'with': 'Hana B.'})!;

void main() {
  late AppState s;
  Future<AppState> state(String role) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return AppState(DemoAuth(prefs), prefs)..user = Profile(id: 'demo-$role', username: 'demo.$role', fullName: 'Hanna Girma', role: role);
  }

  test('what was received: paid sessions I taught and paid places, not cancelled, waived or a family’s own', () {
    final e = Earnings([
      _x('a', pay: 'paid'), _x('b', pay: 'paid', status: 'cancelled'), _x('c'), _x('d', pay: 'paid', asTutor: false), _x('e', fee: 0, pay: 'paid'),
    ], const [
      ReceivedFee(id: '1', courseId: 'k', course: 'K', amountMinor: 45000, status: 'paid'),
      ReceivedFee(id: '2', courseId: 'k', course: 'K', amountMinor: 45000, status: 'paid', way: 'waived'),
      ReceivedFee(id: '3', courseId: 'k', course: 'K', amountMinor: 45000, claimed: true),
      ReceivedFee(id: '4', courseId: 'k', course: 'K', amountMinor: 45000),
    ]);
    expect(e.receivedMinor, 65000);
    expect(e.openFees.map((f) => f.id), ['3']);
  });

  testWidgets('a tutor confirms a course fee: it counts, and it no longer waits', (t) async {
    s = await state('tutor');
    final fees = DemoIncome();
    await t.pumpWidget(MaterialApp(home: EarningsPage(state: s, tutors: DemoTutors(), market: DemoMarket(), fees: fees, openCourse: (_) {})));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('fee-yes-fee-1')), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('fee-yes-fee-1')));
    await t.pumpAndSettle();   // the list is longer or shorter with the time of day: tap only after it has moved
    await t.tap(find.byKey(const Key('fee-yes-fee-1')));
    await t.pumpAndSettle();
    expect((await fees.fees(const [])).where((f) => f.status == 'paid').length, 2);
    expect(find.byKey(const Key('fee-yes-fee-1')), findsNothing);
    expect(() => fees.answer('fee-1', true), throwsA(isA<ActionFailure>()));
  });

  test('a portfolio is refused for a bad address, and skills are cleaned', () {
    expect(const Portfolio(linkedin: 'https://example.com/me').problem, 'poBadLinkedin');
    expect(const Portfolio(linkedin: 'https://www.linkedin.com/in/me').problem, isNull);
    expect(const Portfolio(links: [(label: 'x', url: 'javascript:alert(1)')]).problem, 'poBadLink');
    expect(Portfolio.skillsFrom(' Python, circuits ,,Python፣ሒሳብ'), ['Python', 'circuits', 'ሒሳብ']);
  });

  testWidgets('a student writes a portfolio, makes it public and chooses a project', (t) async {
    s = await state('student');
    final src = DemoPortfolio();
    await t.pumpWidget(MaterialApp(home: PortfolioPage(state: s, source: src, openLink: (_, _) {})));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('po-share')), findsNothing);
    await t.enterText(find.byKey(const Key('po-poHeadline')), 'I build small robots');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    Future<void> tap(String k) async { await t.ensureVisible(find.byKey(Key(k))); await t.pumpAndSettle(); await t.tap(find.byKey(Key(k))); await t.pumpAndSettle(); }
    await tap('po-public');
    await tap('po-save');
    final p = (await src.mine(s.user!)).portfolio;
    expect((p.headline, p.isPublic), ('I build small robots', true));
    expect(find.byKey(const Key('po-share')), findsOneWidget);
    await tap('po-project-pr2');
    expect(src.shown, contains('pr2'));
  });
}
