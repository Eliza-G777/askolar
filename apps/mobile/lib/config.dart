/// Where the app gets its public settings, in this order:
///   1. the build command, never the code, so no key is stored in the repository:
///        flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///                    --dart-define=SUPABASE_ANON_KEY=... --dart-define=LOGIN_DOMAIN=...
///   2. otherwise the website's own `/api/config` (the same public settings the website reads), fetched at start-up and kept
///      on the phone for the next start. Turn that off with --dart-define=REMOTE_CONFIG=false.
/// SUPABASE_ANON_KEY is the public (anon or publishable) key, never the service key.
/// Without any of them the app still opens: Labs, Books and the language and theme settings work, sign-in says it is not connected.
class AppConfig {
  const AppConfig._();
  static String supabaseUrl = const String.fromEnvironment('SUPABASE_URL');
  static String supabaseAnonKey = const String.fromEnvironment('SUPABASE_ANON_KEY');
  /// Usernames become name@LOGIN_DOMAIN, the same rule as the website (same value as LOGIN_DOMAIN in Netlify).
  static String loginDomain = const String.fromEnvironment('LOGIN_DOMAIN');
  /// Firebase's public values for phone alerts (JSON text), empty for none: see push.dart and docs/mobile-release.md.
  static String push = const String.fromEnvironment('FIREBASE_APP');
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://supademy.netlify.app');
  static const useRemoteConfig = bool.fromEnvironment('REMOTE_CONFIG', defaultValue: true);
  static bool get live => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  /// The only address whose pages may be given the person's login (see handoff.dart).
  static String get siteHost => Uri.parse(siteUrl).host;

  /// Takes the settings the website published (see remote_config.dart).
  static void apply({required String url, required String anonKey, required String domain, String pushKeys = ''}) {
    supabaseUrl = url;
    supabaseAnonKey = anonKey;
    loginDomain = domain;
    if (pushKeys.isNotEmpty) push = pushKeys;
  }
}
