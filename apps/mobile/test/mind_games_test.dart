// The mind games inside the app: packed like a lab, remembered on the phone, results sent through the person's own login.
import 'dart:convert';

import 'package:supademy_mobile/screens/lab_page.dart';
import 'package:supademy_mobile/screens/labs.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'app_test.dart' show FakeSharer, liya, makeState;
import 'labs_test.dart' show Desk, LabWeb, pack;

void main() {
  late LabWeb platform;
  late AppState s;

  Future<void> show(WidgetTester t, {String? kept}) async {
    platform = LabWeb();
    WebViewPlatform.instance = platform;
    s = await makeState();
    if (kept != null) await (await SharedPreferences.getInstance()).setString('supademy.mindgames', kept);
    s.user = liya;
    s.sharer = FakeSharer();
    s.labTime.desk = Desk();
    final p = pack();
    await p.open();
    s.labPack = p;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => GestureDetector(onTap: () => openLab(c, s, 'mind-games', 'Mind games', null), child: const Text('open'))))));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> tells(WidgetTester t, Object m) async {
    platform.page.line.onMessageReceived(JavaScriptMessage(message: jsonEncode(m)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  test('the pack holds the games page and all six games, and the page reaches for no network', () async {
    final p = pack();
    await p.open();
    expect(p.has('mind-games'), isTrue);
    final html = await p.page('mind-games', lang: 'am', dark: true, siteUrl: 'https://example.org', games: {'supademy.games.level.reach': '2'});
    for (final g in ['reach', 'balance', 'estimate', 'graphs', 'prints', 'grid']) {
      expect(html, contains("STEM.games.define('$g'"), reason: g);
    }
    expect(html, contains('"id":"mind-games"'));
    expect(html, contains('supademy.games.level.reach'));
    expect(RegExp(r'<script[^>]+src=').hasMatch(html), isFalse);
  });

  testWidgets('opens like a lab, keeps what the page says to keep, and hands it back next time', (t) async {
    SharedPreferences.setMockInitialValues({});
    await show(t);
    expect(find.byType(LabPage), findsOneWidget);
    expect(platform.page.html, isNot(contains('supademy.games.day')));
    await tells(t, {'t': 'ready', 'lab': 'mind-games'});
    await tells(t, {'t': 'games', 'state': {'supademy.games.day.2027-01-02': '{"score":4,"total":5}'}});
    final kept = (await SharedPreferences.getInstance()).getString('supademy.mindgames');
    expect(kept, contains('2027-01-02'));
    await t.pageBack();
    await t.pumpAndSettle();
    await show(t, kept: kept);
    expect(platform.page.html, contains('supademy.games.day.2027-01-02'));
  });

  testWidgets('a finished day is sent with the person\'s login and answered', (t) async {
    SharedPreferences.setMockInitialValues({});
    await show(t);
    await tells(t, {'t': 'ready', 'lab': 'mind-games'});
    await tells(t, {'t': 'ask', 'id': 7, 'call': 'saveGameDay', 'args': {'day': '2027-01-02', 'score': 4}});
    expect(platform.page.scripts.last, contains('STEM.appReply(7,true'));
  });
}
