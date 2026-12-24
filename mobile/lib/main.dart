import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/shell.dart';
import 'screens/site_tab.dart';
import 'services.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  AuthService auth = OfflineAuth();
  if (AppConfig.live) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);
    final a = SupabaseAuth();
    await a.restore();
    auth = a;
  }
  runApp(AskolarApp(state: AppState(auth, prefs), books: LiveBooks(BundledBooks())));
}

class AskolarApp extends StatelessWidget {
  const AskolarApp({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork, this.liveNotices, this.demoNotices});
  final AppState state;
  final BookSource books;
  final SiteBuilder siteBuilder;
  final SchoolWorkSource? liveWork, demoWork;
  final NoticeSource? liveNotices, demoNotices;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Askolar',
          debugShowCheckedModeBanner: false,
          theme: askolarTheme(Brightness.light),
          darkTheme: askolarTheme(Brightness.dark),
          themeMode: state.themeMode,
          home: Shell(state: state, books: books, siteBuilder: siteBuilder, liveWork: liveWork, demoWork: demoWork, liveNotices: liveNotices, demoNotices: demoNotices),
        ),
      );
}
