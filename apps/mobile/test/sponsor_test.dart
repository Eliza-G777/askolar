// Sponsors of competitions: the page, an offer, saying it was sent, taking it back, and who cannot offer.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supademy_mobile/fund.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/sponsor.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';

const parent = Profile(id: 'p1', username: 'demo.parent', fullName: 'Almaz Bekele', role: 'parent');
const student = Profile(id: 's1', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student');

/// The database before the update, and for a competition that asks for nothing.
class NoFund extends DemoFund {
  @override
  Future<FundTotals?> totals(String competition) async => null;
}

void main() {
  Future<AppState> show(WidgetTester t, Widget Function(AppState) page, {Profile? user, Lang lang = Lang.en, double scale = 1, Size size = const Size(390, 1600)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance(), s = AppState(DemoAuth(p), p)..user = user;
    await s.setLang(lang);
    await t.pumpWidget(MaterialApp(theme: supademyTheme(Brightness.light), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!), home: page(s)));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> press(WidgetTester t, String key) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('a parent offers money, and the offer waits for an answer', (t) async {
    final desk = DemoFund();
    await show(t, (s) => SponsorPage(state: s, desk: desk, openCompetition: (_) {}), user: parent);
    expect(find.text('6,500 birr arrived'), findsOneWidget);
    await press(t, 'sp-give-demo-filter');
    expect(find.text('Almaz Bekele'), findsOneWidget);
    await t.enterText(find.byKey(const Key('sp-amount')), '20');
    await press(t, 'sp-send');
    expect(find.byKey(const Key('sp-error')), findsOneWidget);   // from 50 birr
    await t.enterText(find.byKey(const Key('sp-amount')), '5000');
    await press(t, 'sp-send');
    expect((await desk.mine()).first.amount, 5000);
    expect(find.text('5,000 birr'), findsOneWidget);
    expect(find.text('Waiting for an answer'), findsOneWidget);
  });

  testWidgets('an accepted offer: where to send it, a wrong payment number, sent', (t) async {
    final desk = DemoFund();
    await show(t, (s) => SponsorPage(state: s, desk: desk, openCompetition: (_) {}), user: parent);
    expect(find.textContaining('0900 00 00 00'), findsOneWidget);
    await t.enterText(find.byKey(const Key('sp-ref')), '??');
    await press(t, 'sp-sent');
    expect(find.textContaining('Check the payment number'), findsOneWidget);
    await t.enterText(find.byKey(const Key('sp-ref')), 'ABC12345');
    await press(t, 'sp-sent');
    expect(find.text('Sent: waiting for a yes'), findsOneWidget);
    expect(find.byKey(const Key('sp-back-demo-f-1')), findsNothing);   // sent money is not taken back
  });

  testWidgets('an offer is taken back only after asking', (t) async {
    final desk = DemoFund();
    await show(t, (s) => SponsorPage(state: s, desk: desk, openCompetition: (_) {}), user: parent);
    await press(t, 'sp-back-demo-f-1');
    await press(t, 'ask-yes');
    expect((await desk.mine()).single.status, 'withdrawn');
    expect(find.text('You took it back'), findsOneWidget);
  });

  testWidgets('a student sees the competitions but cannot offer money', (t) async {
    await show(t, (s) => SponsorPage(state: s, desk: DemoFund(), openCompetition: (_) {}), user: student);
    expect(find.text('Tana Science Cup'), findsOneWidget);
    expect(find.byKey(const Key('sp-give-demo-cup')), findsNothing);
    expect(find.textContaining('An adult with their own account'), findsNWidgets(2));
    expect(canSponsor(null), isFalse);
  });

  testWidgets('the box on a competition: what is needed and what the organizers keep; nothing where nothing is asked', (t) async {
    await show(t, (s) => Scaffold(body: FundBox(state: s, desk: DemoFund(), competition: 'c', title: 'Cup', organizer: false)), user: parent);
    expect(find.text('Help make it happen'), findsOneWidget);
    expect(find.textContaining('10%'), findsOneWidget);
    await show(t, (s) => Scaffold(body: FundBox(key: const Key('none'), state: s, desk: NoFund(), competition: 'c', title: 'Cup', organizer: false)), user: parent);
    expect(find.text('Help make it happen'), findsNothing);
  });

  for (final lang in Lang.values) {
    testWidgets('it fits a small phone with large letters, ${lang.name}', (t) async {
      await show(t, (s) => SponsorPage(state: s, desk: DemoFund(), openCompetition: (_) {}), user: parent, lang: lang, scale: 1.6, size: const Size(320, 640));
      await press(t, 'sp-give-demo-filter');
      await press(t, 'sp-send');
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    });
  }

  test('the answers of the database are read', () {
    final f = FundOffer.fromJson({'id': 'f', 'competition_id': 'c', 'title': 'Cup', 'host': 'S', 'name': 'N', 'amount': 1500.5, 'status': 'received', 'entrants': 3, 'spends': [{'kind': 'prize', 'what': 'Medals', 'amount': 700}]});
    expect((f.amount, f.spends.single.what), (1500.5, 'Medals'));
    final m = FundTotals.fromJson({'id': 'c', 'open': true, 'goal': 20000, 'share': 10, 'received': 5, 'promised': null, 'used': {'prize': 0, 'cost': 3}});
    expect(m.used, {'cost': 3.0});
    expect(FundCall.fromJson({'id': 'c', 'title': 'Cup', 'host': 'S', 'goal': 100}).totals.open, isTrue);
  });
}
