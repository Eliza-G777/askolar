import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'i18n.dart';
import 'models.dart';
import 'services.dart';

/// Language, theme and who is signed in. The first two are remembered on the phone.
class AppState extends ChangeNotifier {
  AppState(this.auth, this._prefs)
      : lang = Lang.values.firstWhere((l) => l.name == _prefs.getString('lang'), orElse: () => Lang.en),
        themeMode = ThemeMode.values.firstWhere((m) => m.name == _prefs.getString('theme'), orElse: () => ThemeMode.system),
        user = auth.current,
        saved = {...?_prefs.getStringList('saved')};

  final AuthService auth;
  final SharedPreferences _prefs;
  /// Notification settings, the saved language and "open on my computer". Connected: the person's own account. Not connected: labelled samples.
  late AccountTools tools = AppConfig.live ? LiveAccountTools() : DemoAccountTools();
  /// The "Next up" list on Home: the person's own when connected, labelled samples when not.
  late NextUpSource nextUp = AppConfig.live ? LiveNextUp() : DemoNextUp();
  Lang lang;
  ThemeMode themeMode;
  Profile? user;
  /// Ids of books the person bookmarked; kept on the phone so they are there offline.
  final Set<String> saved;

  bool isSaved(String id) => saved.contains(id);

  Future<void> toggleSaved(String id) async {
    if (!saved.remove(id)) saved.add(id);
    notifyListeners();
    await _prefs.setStringList('saved', saved.toList());
  }

  String t(String key) => tr(lang, key);

  Future<void> setLang(Lang l) async {
    lang = l;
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

  Future<void> signIn(String username, String password) async {
    user = await auth.signIn(username, password);
    notifyListeners();
    syncLanguage();
  }

  /// Set by the app to clear the login the website pages hold (see handoff.dart); null where there are no web pages (tests, the web preview).
  Future<void> Function()? onSignedOut;

  Future<void> signOut() async {
    await auth.signOut();
    user = null;
    notifyListeners();
    try {
      await onSignedOut?.call();
    } catch (_) {}
  }
}
