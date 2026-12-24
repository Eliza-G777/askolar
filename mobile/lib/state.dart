import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'models.dart';
import 'services.dart';

/// Language, theme and who is signed in. The first two are remembered on the phone.
class AppState extends ChangeNotifier {
  AppState(this.auth, this._prefs)
      : lang = Lang.values.firstWhere((l) => l.name == _prefs.getString('lang'), orElse: () => Lang.en),
        themeMode = ThemeMode.values.firstWhere((m) => m.name == _prefs.getString('theme'), orElse: () => ThemeMode.system),
        user = auth.current;

  final AuthService auth;
  final SharedPreferences _prefs;
  Lang lang;
  ThemeMode themeMode;
  Profile? user;

  String t(String key) => tr(lang, key);

  Future<void> setLang(Lang l) async {
    lang = l;
    notifyListeners();
    await _prefs.setString('lang', l.name);
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    await _prefs.setString('theme', m.name);
  }

  Future<void> signIn(String username, String password) async {
    user = await auth.signIn(username, password);
    notifyListeners();
  }

  Future<void> signOut() async {
    await auth.signOut();
    user = null;
    notifyListeners();
  }
}
