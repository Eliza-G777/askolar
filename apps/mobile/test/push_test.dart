// Alerts on the phone: whose they are, when the phone is asked, and that nothing is left behind after signing out.
import 'dart:async';
import 'dart:convert';

import 'package:supademy_mobile/page_tools.dart';
import 'package:supademy_mobile/push.dart';
import 'package:supademy_mobile/remote_config.dart';
import 'package:supademy_mobile/screens/alerts_card.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ListView, MaterialApp, Scaffold;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_test.dart' show FakeAuth, boot, liya, makeState;

class FakeLine implements PushLine {
  FakeLine({this.now = AlertState.off, this.afterAsking = AlertState.on, this.works = true});
  AlertState now, afterAsking;
  bool works, offline = false;
  String? address = 'token-1';
  int asked = 0;
  final log = <String>[];
  final fresh = StreamController<String>.broadcast(), came = StreamController<PushNote>.broadcast(), taps = StreamController<PushNote>.broadcast();
  PushNote? first;
  @override
  String get platform => 'android';
  @override
  Future<bool> start() async => works;
  @override
  Future<AlertState> permission() async => now;
  @override
  Future<AlertState> ask() async { asked++; return now = afterAsking; }
  @override
  Future<String?> token() async => address;
  @override
  Future<void> dropToken() async { if (offline) throw StateError('no network'); log.add('drop'); }
  @override
  Stream<String> get newTokens => fresh.stream;
  @override
  Stream<PushNote> get arrived => came.stream;
  @override
  Stream<PushNote> get tapped => taps.stream;
  @override
  Future<PushNote?> openedWith() async => first;
}

class FakeDesk implements PushDesk {
  final log = <String>[];
  bool offline = false;
  @override
  Future<void> register(String platform, String token) async { if (offline) throw StateError('no network'); log.add('+$platform:$token'); }
  @override
  Future<void> unregister(String token) async { if (offline) throw StateError('no network'); log.add('-$token'); }
}

const keys = {
  'projectId': 'askolar-app', 'senderId': '123456789012',
  'android': {'appId': '1:123456789012:android:abcdef0123456789', 'apiKey': 'AIzaSyA-1234567890_abcdefghij'},
  'ios': {'appId': '1:123456789012:ios:abcdef0123456789', 'apiKey': 'AIzaSyB-1234567890_abcdefghij'},
};

void main() {
  late SharedPreferences prefs;
  late FakeLine line;
  late FakeDesk desk;

  Future<PhoneAlerts> make({String? user = 'u1', Map<String, Object> kept = const {}, FakeLine? with_}) async {
    SharedPreferences.setMockInitialValues(kept);
    prefs = await SharedPreferences.getInstance();
    line = with_ ?? FakeLine();
    desk = FakeDesk();
    final a = PhoneAlerts(prefs, line, desk);
    await a.start(user);
    return a;
  }

  group('the public Firebase values', () {
    test('are read for each kind of phone, and anything odd counts as missing', () {
      expect(PushKeys.parse(keys, ios: false)!.appId, contains('android'));
      expect(PushKeys.parse(keys, ios: true)!.apiKey, contains('AIzaSyB'));
      expect(PushKeys.fromText(jsonEncode(keys), ios: true)!.projectId, 'askolar-app');
      Map<String, Object?> bad(String k, Object? v) => {...keys, k: v};
      for (final j in [null, 'x', const <Object>[], bad('projectId', 'A B'), bad('senderId', 'abc'), bad('senderId', '999999999999'), bad('android', null), bad('android', {'appId': '1:123456789012:ios:abcdef0123456789', 'apiKey': 'AIzaSyA-1234567890_abcdefghij'}), bad('android', {'appId': '1:123456789012:android:abcdef0123456789', 'apiKey': 'has space in the key here'})]) {
        expect(PushKeys.parse(j, ios: false), isNull, reason: '$j');
      }
      expect(PushKeys.fromText('', ios: false), isNull);
      expect(PushKeys.fromText('not json', ios: false), isNull);
    });

    test('come with the website\'s settings and are kept with them; the app works without them', () {
      const base = {'supabaseUrl': 'https://abc123.supabase.co', 'supabaseAnonKey': 'k', 'loginDomain': 'x.org'};
      expect(RemoteConfig.parse(jsonEncode(base))!.push, '');
      final c = RemoteConfig.parse(jsonEncode({...base, 'push': keys}))!;
      expect(PushKeys.fromText(RemoteConfig.parse(c.toJson())!.push, ios: false), isNotNull);
      expect(RemoteConfig.parse(jsonEncode({...base, 'push': 'x'}))!.push, '');
      expect(RemoteConfig.parse(jsonEncode({...base, 'push': {'x': 'y' * 3000}}))!.push, '');
    });
  });

  group('turning alerts on and off', () {
    test('nobody is asked until they press the button; then this phone is registered for them', () async {
      final a = await make();
      expect('${a.state} ${line.asked} ${desk.log}', 'AlertState.off 0 []');
      expect(await a.turnOn(), true);
      expect('${a.state} ${line.asked} ${desk.log}', 'AlertState.on 1 [+android:token-1]');
      line.fresh.add('token-2');
      await pumpEventQueue();
      expect(desk.log.last, '+android:token-2');
      await a.turnOff();
      expect('${a.state} ${desk.log.last} ${line.log}', 'AlertState.off -token-2 [drop]');
      line.fresh.add('token-3');
      await pumpEventQueue();
      expect(desk.log.last, '-token-2', reason: 'an address that changes while alerts are off is not sent');
    });

    test('the choice is remembered for the next start, and only for that person', () async {
      final a = await make();
      await a.turnOn();
      final b = PhoneAlerts(prefs, line, desk);
      await b.start('u1');
      expect(b.state, AlertState.on);
      final c = PhoneAlerts(prefs, line, desk);
      await c.start('u2');
      expect(c.state, AlertState.off);
    });

    test('a refusal is shown as blocked; the phone\'s settings can change it', () async {
      final a = await make(with_: FakeLine(afterAsking: AlertState.blocked));
      expect(await a.turnOn(), true);
      expect('${a.state} ${desk.log}', 'AlertState.blocked []');
      line.now = AlertState.on;
      await a.refresh();
      expect(a.state, AlertState.off, reason: 'allowed now, and the person still has to turn them on');
    });

    test('no network, or no address from the phone: not on, and trying again works', () async {
      final a = await make();
      desk.offline = true;
      expect('${await a.turnOn()} ${a.state}', 'false AlertState.off');
      desk.offline = false;
      line.address = null;
      expect('${await a.turnOn()} ${a.state}', 'false AlertState.off');
      line.address = 'token-1';
      expect('${await a.turnOn()} ${a.state}', 'true AlertState.on');
    });

    test('on a phone without Google\'s services, or signed out, there is nothing to turn on', () async {
      final a = await make(with_: FakeLine(works: false));
      expect('${a.state} ${await a.turnOn()}', 'AlertState.unavailable false');
      final b = await make(user: null);
      expect('${b.state} ${await b.turnOn()} ${line.asked}', 'AlertState.off false 0');
    });
  });

  group('signing out', () {
    test('takes the phone\'s address back before the login goes, and the next person gets nothing of it', () async {
      final a = await make();
      await a.turnOn();
      await a.signingOut();
      expect('${a.state} ${desk.log.last} ${line.log} ${prefs.getString('alertsToken')}', 'AlertState.off -token-1 [drop] null');
      await a.signedIn('u2');
      expect('${a.state} ${desk.log.length}', 'AlertState.off 2');
      await a.signingOut();
      await a.signedIn('u1');
      expect('${a.state} ${desk.log.last}', 'AlertState.on +android:token-1', reason: 'their own choice comes back');
    });

    test('with no network at all it is noted, and the next start takes it back', () async {
      final a = await make();
      await a.turnOn();
      desk.offline = line.offline = true;
      await a.signingOut();
      expect(prefs.getString('alertsToken'), 'token-1');
      line.offline = false;
      final b = PhoneAlerts(prefs, line, desk);
      await b.start(null);
      expect('${line.log} ${prefs.getString('alertsToken')}', '[drop] null');
    });

    test('someone who signs in while alerts are still starting keeps this phone\'s address', () async {
      final a = await make();
      await a.turnOn();
      line.log.clear();
      final b = PhoneAlerts(prefs, line, desk);
      final starting = b.start(null);
      await b.signedIn('u1');
      await starting;
      expect('${b.state} ${line.log}', 'AlertState.on []');
    });

    test('the app tells the server first and signs out after, whatever goes wrong', () async {
      final order = <String>[];
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      line = FakeLine();
      final d = _Order(order);
      final s = AppState(_OrderAuth(order), prefs)..alerts = (PhoneAlerts(prefs, line, d));
      await s.alerts!.start(null);
      await s.signIn('demo.liya', 'demo1234');
      await pumpEventQueue();
      await s.alerts!.turnOn();
      await s.signOut();
      expect('$order', '[register, unregister, signOut]');
      expect(s.user, isNull);
    });
  });

  group('tapping an alert', () {
    test('one that opened the app, and one tapped later, both say which page to open', () async {
      final a = await make(with_: FakeLine()..first = const PushNote(title: 'Homework', link: '#my/learn/work'));
      expect(a.link.value, '#my/learn/work');
      a.link.value = null;
      line.taps.add(const PushNote(title: 'x', link: '#books'));
      await pumpEventQueue();
      expect(a.link.value, '#books');
      line.taps.add(const PushNote(title: 'no page'));
      await pumpEventQueue();
      expect(a.link.value, '#books');
    });

    testWidgets('opens the page in the app, and one that comes while it is open is shown', (t) async {
      final a = await make(user: 's1', with_: FakeLine()..first = const PushNote(link: '#books'));
      await boot(t, (await makeState(user: liya))..alerts = a);
      expect(a.link.value, isNull);
      expect(find.textContaining('Books marked "Read here"'), findsOneWidget);
      line.came.add(const PushNote(title: 'New homework in Physics', link: '#labs'));
      await t.pump();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('New homework in Physics'), findsOneWidget);
      line.came.add(const PushNote(title: 'Shown by the iPhone', link: '#labs', shownByPhone: true));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Shown by the iPhone'), findsNothing);
      await t.tap(find.text('Open').last);
      await t.pumpAndSettle();
      expect(find.text('New homework in Physics'), findsNothing);
      // An address that is not a page of ours opens nothing.
      line.taps.add(const PushNote(link: 'https://evil.example/'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('This link cannot be opened here.'), findsOneWidget);
    });
  });

  group('the card', () {
    Future<void> show(WidgetTester t, PhoneAlerts a, {bool hint = false}) async {
      final s = AppState(FakeAuth(), prefs)..user = liya..alerts = a;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [AlertsCard(state: s, hint: hint)]))));
      await t.pump();
    }

    testWidgets('turns alerts on and off', (t) async {
      final a = await make(user: 's1');
      await show(t, a);
      await t.tap(find.byKey(const Key('alerts-on')));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Alerts are on'), findsOneWidget);
      await t.tap(find.byKey(const Key('alerts-off')));
      await t.pump();
      await t.pump();
      expect('${a.state} ${desk.log}', 'AlertState.off [+android:token-1, -token-1]');
    });

    testWidgets('says so when it failed, and leads to the phone\'s settings when blocked', (t) async {
      final a = await make(user: 's1');
      desk.offline = true;
      await show(t, a);
      await t.tap(find.byKey(const Key('alerts-on')));
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 300)); }
      expect(find.textContaining('could not be turned on'), findsOneWidget);
      line.now = AlertState.blocked;
      await a.refresh();
      await t.pump();
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, (c) async { calls.add(c.method); return true; });
      await t.tap(find.byKey(const Key('alerts-settings')));
      expect('$calls', '[settings]');
    });

    testWidgets('on the notifications page it is an offer that can be put away for good', (t) async {
      final a = await make(user: 's1');
      await show(t, a, hint: true);
      await t.tap(find.byKey(const Key('alerts-later')));
      await t.pump();
      expect(find.byKey(const Key('alerts-card')), findsNothing);
      await show(t, a);
      expect(find.byKey(const Key('alerts-card')), findsOneWidget, reason: 'the settings page always has it');
    });
  });
}

class _Order implements PushDesk {
  _Order(this.log);
  final List<String> log;
  @override
  Future<void> register(String platform, String token) async => log.add('register');
  @override
  Future<void> unregister(String token) async => log.add('unregister');
}

class _OrderAuth extends FakeAuth {
  _OrderAuth(this.log);
  final List<String> log;
  @override
  Future<void> signOut() async { log.add('signOut'); throw Exception('no network'); }
}
