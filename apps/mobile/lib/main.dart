import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'offline.dart';
import 'remote_config.dart';
import 'routes.dart';
import 'screens/shell.dart';
import 'screens/site_tab.dart';
import 'services.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  AuthService auth = OfflineAuth();
  // No settings in the build: ask the website for the same public settings it uses (kept on the phone for offline starts).
  // Not on the web preview, which stays on sample data.
  if (!AppConfig.live && !kIsWeb && AppConfig.useRemoteConfig) {
    final rc = await loadRemoteConfig(prefs, siteUrl: AppConfig.siteUrl);
    if (rc != null) AppConfig.apply(url: rc.supabaseUrl, anonKey: rc.supabaseAnonKey, domain: rc.loginDomain);
  }
  // The phone keeps the last answer to each read, for when there is no network. A web page has no folder to keep them in.
  OfflineClient? reading;
  if (AppConfig.live) {
    if (!kIsWeb) reading = OfflineClient(http.Client(), FolderStore(), userId: () => Supabase.instance.client.auth.currentUser?.id);
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey, httpClient: reading);
    final a = SupabaseAuth();
    await a.restore();
    auth = a;
  }
  final state = AppState(auth, prefs);
  state.offlineNow = reading?.offline;
  // The server can end a login by itself. The screens must not carry on as if signed in, nor keep what was read.
  if (AppConfig.live) {
    final ga = Supabase.instance.client.auth;
    ga.onAuthStateChange.listen((e) {
      if (e.event == AuthChangeEvent.signedOut && e.signOutReason != SignOutReason.userInitiated && ga.currentSession == null) state.sessionEnded();
    }, onError: (_) {});   // no network while renewing the login: stay signed in
  }
  if (!kIsWeb) {
    state.onSignedOut = () async {
      await reading?.forget();   // nothing of the last person stays on the phone
      await clearSitePageLogin();
    };
  }
  // Web preview only, and only when the app is not connected (so there is no real data): ?as=parent or ?as=teacher show the sample dashboards.
  final as = kIsWeb && !AppConfig.live ? Uri.base.queryParameters['as'] : null;
  if (as == 'parent') state.user = const Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');
  if (as == 'teacher') state.user = const Profile(id: 'demo-teacher', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school');
  if (as == 'student') state.user = const Profile(id: 'demo-student', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', grade: '11');
  if (as == 'tutor') state.user = const Profile(id: 'demo-tutor', username: 'demo.tutor', fullName: 'Meseret Alem', role: 'tutor');
  if (as == 'schooladmin') state.user = const Profile(id: 'demo-admin', username: 'demo.almaz', fullName: 'Almaz Tadesse', role: 'teacher', schoolId: 'demo-school', schoolAdmin: true);
  // The shared route table (the website checks the same file). If it cannot be read the app still works: every link then shows the website page.
  RouteTable routes = RouteTable.empty;
  try {
    routes = RouteTable.parse(await rootBundle.loadString('assets/routes.json'), siteUrl: AppConfig.siteUrl);
  } catch (_) {}
  // Links from outside the app (askolar://..., and later https links the phone hands over). Not on the web preview.
  final links = kIsWeb ? null : AppLinks();
  runApp(AskolarApp(state: state, books: LiveBooks(BundledBooks()), routes: routes, linkStream: links?.uriLinkStream, initialLink: links?.getInitialLink));
}

class AskolarApp extends StatelessWidget {
  const AskolarApp({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork, this.liveNotices, this.demoNotices, this.liveFamily, this.demoFamily, this.liveTeacher, this.demoTeacher, this.liveTutors, this.demoTutors, this.loadSims, this.requestBadge, this.routes, this.linkStream, this.initialLink});
  final AppState state;
  final BookSource books;
  final SiteBuilder siteBuilder;
  final SchoolWorkSource? liveWork, demoWork;
  final NoticeSource? liveNotices, demoNotices;
  final FamilySource? liveFamily, demoFamily;
  final TeacherSource? liveTeacher, demoTeacher;
  final TutorSource? liveTutors, demoTutors;
  final Future<String> Function()? loadSims;
  final RequestBadge? requestBadge;
  final RouteTable? routes;
  final Stream<Uri>? linkStream;
  final Future<Uri?> Function()? initialLink;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Askolar',
          debugShowCheckedModeBanner: false,
          theme: askolarTheme(Brightness.light),
          darkTheme: askolarTheme(Brightness.dark),
          themeMode: state.themeMode,
          home: Shell(state: state, books: books, siteBuilder: siteBuilder, liveWork: liveWork, demoWork: demoWork, liveNotices: liveNotices, demoNotices: demoNotices, liveFamily: liveFamily, demoFamily: demoFamily, liveTeacher: liveTeacher, demoTeacher: demoTeacher, liveTutors: liveTutors, demoTutors: demoTutors, loadSims: loadSims, requestBadge: requestBadge, routes: routes, linkStream: linkStream, initialLink: initialLink),
        ),
      );
}
