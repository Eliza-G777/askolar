import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Alerts on the phone: a message on the lock screen when something new arrives, even when Supademy is closed.
///
/// The database decides who gets one and in which language (migration 20270101120000, backend/supabase/functions/send-push). The app has one
/// job: tell the server this phone's address while the person who asked for alerts is signed in here, and take it back when they sign out.
/// Nobody is asked for permission until they press "Turn on". Without Firebase's public values (docs/mobile-release.md) nothing here starts.

/// The public Firebase values of one kind of phone, as the website publishes them in /api/config. They are not secrets: every copy of an app
/// holds its own. Anything that does not look exactly right counts as missing.
class PushKeys {
  const PushKeys({required this.projectId, required this.senderId, required this.appId, required this.apiKey});
  final String projectId, senderId, appId, apiKey;

  static PushKeys? parse(Object? json, {required bool ios}) {
    if (json is! Map) return null;
    final phone = json[ios ? 'ios' : 'android'];
    if (phone is! Map) return null;
    final project = '${json['projectId'] ?? ''}', sender = '${json['senderId'] ?? ''}', app = '${phone['appId'] ?? ''}', key = '${phone['apiKey'] ?? ''}';
    if (!RegExp(r'^[a-z0-9-]{4,40}$').hasMatch(project) || !RegExp(r'^\d{6,20}$').hasMatch(sender)) return null;
    if (!RegExp('^1:$sender:${ios ? 'ios' : 'android'}:[0-9a-f]{8,64}\$').hasMatch(app) || !RegExp(r'^[A-Za-z0-9_-]{20,80}$').hasMatch(key)) return null;
    return PushKeys(projectId: project, senderId: sender, appId: app, apiKey: key);
  }

  static PushKeys? fromText(String? text, {required bool ios}) {
    if (text == null || text.isEmpty) return null;
    try {
      return parse(jsonDecode(text), ios: ios);
    } catch (_) {
      return null;
    }
  }
}

enum AlertState {
  /// This phone or this version cannot get alerts yet.
  unavailable,
  off, on,
  /// The person, or the phone, refused them: only the phone's settings can change that.
  blocked,
}

class PushNote {
  const PushNote({this.title = '', this.link = '', this.shownByPhone = false});
  final String title, link;
  /// The phone already shows it by itself (an iPhone does, also while the app is open).
  final bool shownByPhone;
}

/// The phone's side of alerts (Firebase). Tests put their own here.
abstract class PushLine {
  Future<bool> start();
  Future<AlertState> permission();
  Future<AlertState> ask();
  Future<String?> token();
  Future<void> dropToken();
  Stream<String> get newTokens;
  Stream<PushNote> get arrived;
  Stream<PushNote> get tapped;
  Future<PushNote?> openedWith();
  String get platform;
}

/// The server's side: the phone's address, kept under the signed-in person. Tests put their own here.
abstract class PushDesk {
  Future<void> register(String platform, String token);
  Future<void> unregister(String token);
}

class LivePushDesk implements PushDesk {
  @override
  Future<void> register(String platform, String token) => Supabase.instance.client.rpc<void>('register_device', params: {'p_platform': platform, 'p_token': token});
  @override
  Future<void> unregister(String token) => Supabase.instance.client.rpc<void>('unregister_device', params: {'p_token': token});
}

class PhoneAlerts extends ChangeNotifier {
  PhoneAlerts(this._prefs, this._line, this._desk);
  final SharedPreferences _prefs;
  final PushLine _line;
  final PushDesk _desk;
  final _subs = <StreamSubscription<Object?>>[];
  static const _limit = Duration(seconds: 6);

  AlertState state = AlertState.unavailable;
  bool _started = false;
  String? _user;

  /// The page of an alert the person tapped, until the app's shell has opened it.
  final link = ValueNotifier<String?>(null);
  /// The last alert that came while the app was open.
  final latest = ValueNotifier<PushNote?>(null);

  /// People who turned alerts on, on this phone. Someone who signs out and in again keeps their choice; the next person makes their own.
  Set<String> get _wants => {...?_prefs.getStringList('alertsFor')};
  Future<void> _setWants(Set<String> v) => _prefs.setStringList('alertsFor', v.toList());

  /// "Not now" on the card on the notifications page.
  bool get later => _prefs.getStringList('alertsLater')?.contains(_user) ?? false;
  Future<void> notNow() async {
    if (_user != null) await _prefs.setStringList('alertsLater', {...?_prefs.getStringList('alertsLater'), _user!}.toList());
    notifyListeners();
  }

  /// Once, when the app opens. [user] is who is signed in, null for nobody.
  Future<void> start(String? user) async {
    _user = user;
    try {
      _started = await _line.start();
    } catch (_) {}
    if (!_started) return;
    _subs
      ..add(_line.newTokens.listen((t) { if (state == AlertState.on) _register(t); }, onError: (_) {}))
      ..add(_line.arrived.listen((n) => latest.value = n, onError: (_) {}))
      ..add(_line.tapped.listen(_open, onError: (_) {}));
    // Nobody is signed in, but this phone still has an address with the server: an earlier sign-out had no network. Take it back now.
    // (Asked of _user, not user: someone may have signed in while Firebase was starting.)
    if (_user == null && _prefs.getString('alertsToken') != null) await _forget();
    await refresh();
    try {
      final first = await _line.openedWith();
      if (first != null) _open(first);
    } catch (_) {}
  }

  void _open(PushNote n) {
    if (n.link.isNotEmpty) link.value = n.link;
  }

  /// Reads the phone's permission again, for example when the person comes back from the phone's settings.
  Future<void> refresh() async {
    if (!_started) return;
    var next = AlertState.off;
    try {
      final p = await _line.permission();
      final wants = _user != null && _wants.contains(_user);
      next = p == AlertState.blocked ? AlertState.blocked : (p == AlertState.on && wants ? AlertState.on : AlertState.off);
      if (next == AlertState.on && !await _registerNow()) next = state == AlertState.on ? AlertState.on : AlertState.off;
    } catch (_) {}
    _set(next);
  }

  void _set(AlertState s) {
    if (state == s) return;
    state = s;
    notifyListeners();
  }

  Future<bool> _registerNow() async {
    final t = await _line.token().timeout(const Duration(seconds: 15));
    return t != null && t.isNotEmpty && await _register(t);
  }

  Future<bool> _register(String token) async {
    if (_user == null) return false;
    try {
      await _desk.register(_line.platform, token).timeout(_limit);
      await _prefs.setString('alertsToken', token);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// "Turn on": asks the phone, then tells the server. True when alerts work from now on (or the phone refused, which [state] says);
  /// false when something failed and trying again may help.
  Future<bool> turnOn() async {
    if (!_started || _user == null) return false;
    try {
      final p = await _line.ask();
      if (p == AlertState.blocked) { _set(AlertState.blocked); return true; }
      if (p != AlertState.on) return true;   // the person closed the question: still off, nothing is wrong
      if (!await _registerNow()) return false;
      await _setWants(_wants..add(_user!));
      _set(AlertState.on);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> turnOff() async {
    if (_user != null) await _setWants(_wants..remove(_user));
    _set(AlertState.off);
    await _forget(tellServer: true);
  }

  Future<void> signedIn(String user) async {
    _user = user;
    if (!_started) return;
    _set(AlertState.off);   // the last person's answer never shows for the next one
    await refresh();
  }

  /// Before the login is dropped, because only its owner may take a phone's address off the server.
  Future<void> signingOut() async {
    if (_user == null) return;
    _user = null;
    final had = _prefs.getString('alertsToken') != null;
    _set(_started ? AlertState.off : AlertState.unavailable);
    if (_started && had) await _forget(tellServer: true);
  }

  /// Takes this phone's address back: from the server, and at Firebase, which makes the old address useless even if the server could not
  /// be told. If neither can be reached the address stays noted, and the next start tries again.
  Future<void> _forget({bool tellServer = false}) async {
    final t = _prefs.getString('alertsToken');
    if (t == null) return;
    var done = false;
    if (tellServer) {
      try { await _desk.unregister(t).timeout(_limit); done = true; } catch (_) {}
    }
    try { await _line.dropToken().timeout(_limit); done = true; } catch (_) {}
    if (done) await _prefs.remove('alertsToken');
  }

  @override
  void dispose() {
    for (final s in _subs) { s.cancel(); }
    link.dispose();
    latest.dispose();
    super.dispose();
  }
}

/// Firebase Cloud Messaging. Started from [keys] in code, so no Firebase file is ever part of the project or the app.
class FirebaseLine implements PushLine {
  FirebaseLine(this.keys);
  final PushKeys keys;
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  FirebaseMessaging get _m => FirebaseMessaging.instance;

  @override
  String get platform => _ios ? 'ios' : 'android';

  @override
  Future<bool> start() async {
    await Firebase.initializeApp(options: FirebaseOptions(
      apiKey: keys.apiKey, appId: keys.appId, messagingSenderId: keys.senderId, projectId: keys.projectId, iosBundleId: _ios ? 'et.askolar.askolarMobile' : null));
    if (!await _m.isSupported()) return false;
    // An iPhone shows an alert itself while the app is open; Android gives it to the app.
    if (_ios) await _m.setForegroundNotificationPresentationOptions(alert: true, badge: false, sound: true);
    return true;
  }

  /// "Denied" on Android can mean that the phone may still ask again, so before asking it counts as off; right after asking it is a refusal.
  AlertState _read(NotificationSettings s, {required bool asked}) => switch (s.authorizationStatus) {
        AuthorizationStatus.authorized || AuthorizationStatus.provisional => AlertState.on,
        AuthorizationStatus.deniedPermanently => AlertState.blocked,
        AuthorizationStatus.denied => _ios || asked ? AlertState.blocked : AlertState.off,
        _ => AlertState.off,
      };

  @override
  Future<AlertState> permission() async => _read(await _m.getNotificationSettings(), asked: false);

  @override
  Future<AlertState> ask() async => _read(await _m.requestPermission(alert: true, badge: false, sound: true), asked: true);

  // Firebase is moving from "registration tokens" to "installation IDs" (register, onRegistered). Both work and tokens have no end date;
  // our sender (backend/supabase/functions/send-push) addresses phones by token. To move: these three members, two settings
  // (AndroidManifest.xml, Info.plist) and the word `token` in the sender's message change together.

  @override
  Future<String?> token() async {
    if (_ios) {
      // Apple's own address comes a moment after the permission; Firebase cannot make one of its own without it.
      for (var i = 0; i < 20 && await _m.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (await _m.getAPNSToken() == null) return null;
    }
    // ignore: deprecated_member_use
    return _m.getToken();
  }

  @override
  // ignore: deprecated_member_use
  Future<void> dropToken() => _m.deleteToken();
  @override
  // ignore: deprecated_member_use
  Stream<String> get newTokens => _m.onTokenRefresh;

  PushNote _note(RemoteMessage m) => PushNote(title: m.notification?.title ?? '', link: '${m.data['link'] ?? ''}', shownByPhone: _ios);
  @override
  Stream<PushNote> get arrived => FirebaseMessaging.onMessage.map(_note);
  @override
  Stream<PushNote> get tapped => FirebaseMessaging.onMessageOpenedApp.map(_note);
  @override
  Future<PushNote?> openedWith() async {
    final m = await _m.getInitialMessage();
    return m == null ? null : _note(m);
  }
}
