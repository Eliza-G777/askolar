import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'book_pack.dart';
import 'config.dart';
import 'i18n.dart';
import 'kept_work.dart';
import 'lab_pack.dart';
import 'lesson_shelf.dart';
import 'looks.dart' show tongues;
import 'models.dart';
import 'offline.dart';
import 'outbox.dart';
import 'push.dart';
import 'schools.dart';
import 'services.dart';
import 'share.dart';
import 'theme.dart' show LookChoice;

/// Language, theme and who is signed in. The first two are remembered on the phone.
class AppState extends ChangeNotifier {
  AppState(this.auth, this._prefs)
      : lang = Lang.values.firstWhere((l) => l.name == _prefs.getString('lang'), orElse: () => Lang.en),
        themeMode = ThemeMode.values.firstWhere((m) => m.name == _prefs.getString('theme'), orElse: () => ThemeMode.system),
        lowData = _prefs.getBool('lowdata') ?? false,
        skin = _prefs.getString('look_skin') ?? '',
        accent = _prefs.getInt('look_accent'),
        corners = _prefs.getString('look_corners') ?? '',
        tongueColours = {...(_prefs.getStringList('tongues') ?? tongues.keys)},
        user = auth.current,
        saved = {...?_prefs.getStringList('saved')},
        linked = [for (final r in _prefs.getStringList('linked') ?? const <String>[]) ?LinkedAccount.tryParse(r)].take(maxLinked).toList() {
    ActionFailure.language = lang.name;
  }

  final AuthService auth;
  final SharedPreferences _prefs;
  /// What was written without a network and waits to be sent, for the person using the app only.
  late final Outbox outbox = Outbox(_prefs, owner: () => user ?? (AppConfig.live ? null : demoVisitor));
  /// Exam answers not handed in yet, for the person using the app only.
  late final ExamKeeper exams = ExamKeeper(_prefs, owner: () => user ?? (AppConfig.live ? null : demoVisitor));
  /// Notification settings, the saved language and "open on my computer". Connected: the person's own account. Not connected: labelled samples.
  late AccountTools tools = AppConfig.live ? LiveAccountTools() : DemoAccountTools();
  /// The "Next up" list on Home: the person's own when connected, labelled samples when not.
  late NextUpSource nextUp = AppConfig.live ? LiveNextUp() : DemoNextUp();
  late SearchSource search = AppConfig.live ? LiveSearch() : DemoSearch();
  late ShareTool sharer = PlatformShare();
  /// Alerts on the lock screen; null where there are none (the web preview, no Firebase values, not connected).
  PhoneAlerts? alerts;
  /// The labs packed inside the app; null where there is no web view to run them (tests, the web preview).
  LabPack? labPack;
  /// A student's time in the labs. Nobody else's is kept.
  late final LabLog labTime = LabLog(_prefs, AppConfig.live ? LiveLabDesk() : DemoLabDesk(), owner: () => user != null && const {'student', 'pending'}.contains(user!.role) ? user : null);
  /// The books this person reads in the app's own reader; null where there is no web view to read them in (tests, the web preview).
  BookShelf? books;
  /// Puts the books in [files]. Called once, at the start of the app.
  Future<void> openBooks(BookFiles files, {BookDoor? door}) => (books = BookShelf(_prefs, files, owner: () => user, door: door)).check();
  /// Where kept courses are written; memory in tests and the web preview.
  OfflineStore? shelfStore;
  /// Courses kept on this phone, and lessons marked as done without a network.
  late final LessonShelf shelf = LessonShelf(_prefs, shelfStore ?? MemoryStore(), owner: () => user ?? (AppConfig.live ? null : demoVisitor));
  Lang lang;
  ThemeMode themeMode;
  /// Photos wait for a tap, and website pages opened in the app save data too.
  bool lowData;
  /// The person's own look, kept on this phone: '' and null mean "as my school, or Supademy, has it".
  String skin, corners;
  int? accent;
  /// Reads the school's colour and look; a test puts its own here.
  Future<School?> Function(String id) readSchool = AppConfig.live ? LiveSchools().look : (_) async => null;
  /// The languages that show their own colours. Only the admin of Supademy chooses them (Site and branding on the website).
  Set<String> tongueColours;

  /// Reads the admin's choice (null: none was made); a test puts its own here.
  Future<List<String>?> Function() readTongues = AppConfig.live ? liveTongues : () async => null;
  Profile? user;
  /// Ids of books the person bookmarked; kept on the phone so they are there offline.
  final Set<String> saved;

  /// Accounts that signed in on this phone, the newest first (at most five). Only a username, a name and a role: no password, no token.
  static const maxLinked = 5;
  final List<LinkedAccount> linked;

  /// Words typed into a hand-in and not yet sent, by person and piece of work. Written to the phone as they are typed; signing out clears them.
  late final Drafts drafts = Drafts(_prefs);

  /// A username to put in the sign-in form after "Switch": read once by the form.
  String? prefillUser;
  String? takePrefill() {
    final v = prefillUser;
    prefillUser = null;
    return v;
  }

  Future<void> _remember(Profile p) async {
    linked.removeWhere((a) => a.username == p.username);
    linked.insert(0, LinkedAccount(username: p.username, name: p.fullName, role: p.role));
    if (linked.length > maxLinked) linked.removeRange(maxLinked, linked.length);
    await _saveLinked();
  }

  Future<void> _saveLinked() => _prefs.setStringList('linked', [for (final a in linked) a.toStored()]);

  /// Takes one account off this phone's list (the account itself is untouched).
  Future<void> forgetAccount(String username) async {
    linked.removeWhere((a) => a.username == username);
    notifyListeners();
    await _saveLinked();
  }

  /// Signs out and opens the sign-in form for another account: with [to] its username is filled in, without it the form is empty (add an account).
  Future<void> switchAccount([LinkedAccount? to]) async {
    await signOut();
    prefillUser = to?.username ?? '';
    notifyListeners();
  }

  bool isSaved(String id) => saved.contains(id);

  Future<void> toggleSaved(String id) async {
    if (!saved.remove(id)) saved.add(id);
    notifyListeners();
    await _prefs.setStringList('saved', saved.toList());
  }

  String t(String key) => tr(lang, key);

  Future<void> setLang(Lang l) async {
    lang = l;
    ActionFailure.language = l.name;
    notifyListeners();
    await _prefs.setString('lang', l.name);
    syncLanguage();
  }

  /// Keeps the language with the account (when signed in), so notifications are written in it. Never blocks and never fails the screen.
  Future<void> syncLanguage() async {
    if (user == null || !AppConfig.live) return;
    try {
      await tools.setLanguage(lang.name);
    } catch (_) {}
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    await _prefs.setString('theme', m.name);
  }

  /// Changes only what is named; an [accent] of 0 takes the person's own colour away.
  Future<void> setLook({String? skin, int? accent, String? corners}) async {
    this.skin = skin ?? this.skin;
    this.corners = corners ?? this.corners;
    if (accent != null) this.accent = accent == 0 ? null : accent;
    notifyListeners();
    await _prefs.setString('look_skin', this.skin);
    await _prefs.setString('look_corners', this.corners);
    this.accent == null ? await _prefs.remove('look_accent') : await _prefs.setInt('look_accent', this.accent!);
  }

  Future<void> resetLook() async {
    themeMode = ThemeMode.system;
    await _prefs.remove('theme');
    await setLook(skin: '', accent: 0, corners: '');
  }

  School? _school;
  bool _schoolRead = false;

  /// The school whose look counts for this person: their own, when it switched that on.
  School? get _schoolNow {
    final u = user;
    if (u == null || u.schoolId.isEmpty) return null;
    if (!_schoolRead) {
      _schoolRead = true;
      try {
        final kept = _prefs.getString('look_school');
        if (kept != null) _school = School.fromRow((jsonDecode(kept) as Map).cast<String, dynamic>());
      } catch (_) {}   // unreadable: it is read from the server again
    }
    return _school?.id == u.schoolId ? _school : null;
  }

  SchoolLook? get schoolLook => _schoolNow?.look.on ?? false ? _schoolNow!.look : null;

  /// The look in use, as on the website: the person's own choices over their school's, over Supademy's.
  LookChoice get look {
    final l = schoolLook, own = accent != null ? Color(accent!) : null;
    return LookChoice(skin: skin.isNotEmpty ? skin : l?.skin ?? '', corners: corners.isNotEmpty ? corners : l?.corners ?? '', color: own ?? (skin.isEmpty && l != null ? Color(_schoolNow!.color) : null), tongue: tongueColours.contains(lang.name) ? lang.name : '');
  }

  /// A product this person's school does not use: its tile is left out. Nothing is locked by it.
  bool leaves(String product) => user?.role != 'admin' && (schoolLook?.hide.contains(product) ?? false);

  /// The school's look has changed, or was read.
  void useSchool(School s) {
    if (user == null || s.id != user!.schoolId) return;
    _school = s;
    _schoolRead = true;
    notifyListeners();
    final colour = '#${(s.color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    _prefs.setString('look_school', jsonEncode({'id': s.id, 'slug': s.slug, 'name': s.name, 'color': colour, 'home': {'look': s.look.toJson()}}));
  }

  /// Asks the server which languages show their own colours; without a network the last answer stays.
  Future<void> loadTongues() async {
    try {
      final now = {...await readTongues() ?? tongues.keys};
      if (now.length == tongueColours.length && now.containsAll(tongueColours)) return;
      tongueColours = now;
      notifyListeners();
      await _prefs.setStringList('tongues', [...now]);
    } catch (_) {}
  }

  /// Asks the server for the look of the person's school. Trouble is no trouble: the one kept on the phone stays.
  Future<void> loadSchoolLook() async {
    final id = user?.schoolId ?? '';
    if (id.isEmpty) return;
    try {
      final s = await readSchool(id);
      if (s != null) useSchool(s);
    } catch (_) {}
  }

  Future<void> setLowData(bool on) async {
    lowData = on;
    notifyListeners();
    await _prefs.setBool('lowdata', on);
  }

  Future<void> signIn(String username, String password) async {
    user = await auth.signIn(username, password);
    prefillUser = null;
    notifyListeners();
    if (user != null) await _remember(user!);
    syncLanguage();
    if (user != null) alerts?.signedIn(user!.id).catchError((_) {});
  }

  /// Set by the app to clear the login the website pages hold (see handoff.dart); null where there are no web pages (tests, the web preview).
  Future<void> Function()? onSignedOut;

  /// True while what is on screen came from the phone because there is no network; null where nothing is kept.
  ValueListenable<bool>? offlineNow;

  Future<void> signOut() async {
    try {
      await alerts?.signingOut();   // first: only the signed-in person may take this phone's address off the server
    } catch (_) {}
    try {
      await auth.signOut();
    } catch (_) {}   // with no network the server cannot be told; the phone is signed out all the same
    user = null;
    drafts.clear();
    notifyListeners();
    try {
      await shelf.forget();
    } catch (_) {}
    try {
      await onSignedOut?.call();
    } catch (_) {}
  }

  /// The server ended this login by itself (a new password, an account switched off, a login too old to renew).
  Future<void> sessionEnded() async {
    if (user != null) await signOut();
  }
}

/// The word for what a person is, in the language in use.
String roleLabel(AppState s, Profile u) => switch (u.role) {
      'parent' => s.t('roleParent'),
      'teacher' || 'educator' => u.schoolAdmin ? s.t('roleSchoolAdmin') : s.t('roleTeacher'),
      'student' => s.t('roleStudent'),
      'tutor' => s.t('roleTutor'),
      _ => u.role.isEmpty ? '' : u.role[0].toUpperCase() + u.role.substring(1),
    };
