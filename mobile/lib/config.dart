/// Settings come from the build command, never from the code, so no key is stored in the repository.
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=... --dart-define=LOGIN_DOMAIN=...
/// SUPABASE_ANON_KEY is the public (anon or publishable) key, never the service key.
/// Without them the app still opens: Labs, Books and the language and theme settings work, sign-in says it is not connected.
class AppConfig {
  const AppConfig._();
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  /// Usernames become name@LOGIN_DOMAIN, the same rule as the website (same value as LOGIN_DOMAIN in Netlify).
  static const loginDomain = String.fromEnvironment('LOGIN_DOMAIN');
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://askolar.netlify.app');
  static bool get live => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
