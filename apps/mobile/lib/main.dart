import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'book_pack.dart';
import 'config.dart';
import 'lab_pack.dart';
import 'offline.dart';
import 'push.dart';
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
    if (rc != null) AppConfig.apply(url: rc.supabaseUrl, anonKey: rc.supabaseAnonKey, domain: rc.loginDomain, pushKeys: rc.push);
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
  if (kIsWeb && !AppConfig.live) auth = DemoAuth(prefs);   // the preview: the demo people can sign in
  final state = AppState(auth, prefs);
  state.offlineNow = reading?.offline;
  // Kept courses live with the app's own files, which the phone does not empty by itself (the cache folder it may).
  if (!kIsWeb) state.shelfStore = FolderStore(folder: getApplicationSupportDirectory);
  await (state.labPack = LabPack()).open();
  // Books can be large. On Android they live with the app's own files (never backed up, see AndroidManifest.xml); on an iPhone in the cache
  // folder, which is not copied to iCloud but which the phone may empty when it is full: BookShelf.check then says so.
  if (!kIsWeb) await state.openBooks(BookFiles(defaultTargetPlatform == TargetPlatform.iOS ? getApplicationCacheDirectory : getApplicationSupportDirectory));
  reading?.onRead = () { state.outbox.flush(); state.labTime.flush(); };   // the server is answering again: send what waits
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
  // Alerts on the phone, only when the website publishes the Firebase values for this kind of phone. Not waited for: the app opens without it.
  final phone = !kIsWeb && AppConfig.live ? PushKeys.fromText(AppConfig.push, ios: defaultTargetPlatform == TargetPlatform.iOS) : null;
  if (phone != null) {
    state.alerts = PhoneAlerts(prefs, FirebaseLine(phone), LivePushDesk())..start(state.user?.id);
  }
  // Web preview only, and only when the app is not connected (so there is no real data): ?as=parent or ?as=teacher open straight as that person.
  final as = kIsWeb && !AppConfig.live ? Uri.base.queryParameters['as'] : null;
  const asPeople = {'student': 'demo.liya', 'parent': 'demo.tigist', 'teacher': 'demo.bekele', 'tutor': 'demo.tutor', 'schooladmin': 'demo.almaz'};
  if (asPeople[as] != null) state.user = DemoAuth.find(asPeople[as]!);
  // The shared route table (the website checks the same file). If it cannot be read the app still works: every link then shows the website page.
  RouteTable routes = RouteTable.empty;
  try {
    routes = RouteTable.parse(await rootBundle.loadString('assets/routes.json'), siteUrl: AppConfig.siteUrl);
  } catch (_) {}
  // Links from outside the app (askolar://..., and later https links the phone hands over). Not on the web preview.
  final links = kIsWeb ? null : AppLinks();
  // The preview with sample data can open on a screen: ?as=teacher&go=class-c1. Never in an app that is connected.
  final go = kIsWeb && !AppConfig.live ? Uri.base.queryParameters['go'] : null;
  runApp(SupademyApp(state: state, books: LiveBooks(BundledBooks()), routes: routes, linkStream: links?.uriLinkStream, initialLink: go == null ? links?.getInitialLink : () async => Uri.tryParse('${AppConfig.siteUrl}/#$go')));
}

class SupademyApp extends StatelessWidget {
  const SupademyApp({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork, this.liveNotices, this.demoNotices, this.liveFamily, this.demoFamily, this.liveFees, this.demoFees, this.liveTeacher, this.demoTeacher, this.liveTutors, this.demoTutors, this.loadSims, this.requestBadge, this.routes, this.linkStream, this.initialLink});
  final AppState state;
  final BookSource books;
  final SiteBuilder siteBuilder;
  final SchoolWorkSource? liveWork, demoWork;
  final NoticeSource? liveNotices, demoNotices;
  final FamilySource? liveFamily, demoFamily;
  final FeeSource? liveFees, demoFees;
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
          // the keyboard goes away when the person scrolls or taps beside the field
          scrollBehavior: const MaterialScrollBehavior().copyWith(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag),
          builder: (_, child) => GestureDetector(
            excludeFromSemantics: true,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: child,
          ),
          title: 'Supademy',
          debugShowCheckedModeBanner: false,
          theme: supademyTheme(Brightness.light, state.look),
          darkTheme: supademyTheme(Brightness.dark, state.look),
          themeMode: state.themeMode,
          home: Shell(state: state, books: books, siteBuilder: siteBuilder, liveWork: liveWork, demoWork: demoWork, liveNotices: liveNotices, demoNotices: demoNotices, liveFamily: liveFamily, demoFamily: demoFamily, liveFees: liveFees, demoFees: demoFees, liveTeacher: liveTeacher, demoTeacher: demoTeacher, liveTutors: liveTutors, demoTutors: demoTutors, loadSims: loadSims, requestBadge: requestBadge, routes: routes, linkStream: linkStream, initialLink: initialLink),
        ),
      );
}
