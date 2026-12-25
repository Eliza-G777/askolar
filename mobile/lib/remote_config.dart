import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The public settings the website publishes at /api/config (the anon key is public by design: row-level security protects the data).
/// Only a Supabase project address (`https://<ref>.supabase.co`) is accepted, so a wrong or tampered answer cannot point the app anywhere else.
class RemoteConfig {
  const RemoteConfig({required this.supabaseUrl, required this.supabaseAnonKey, required this.loginDomain});
  final String supabaseUrl, supabaseAnonKey, loginDomain;

  static final _project = RegExp(r'^https://[a-z0-9-]+\.supabase\.co$');
  static final _domain = RegExp(r'^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$', caseSensitive: false);

  static RemoteConfig? parse(String body) {
    try {
      final j = jsonDecode(body);
      if (j is! Map) return null;
      final url = '${j['supabaseUrl'] ?? ''}'.trim();
      final key = '${j['supabaseAnonKey'] ?? ''}'.trim();
      final domain = '${j['loginDomain'] ?? ''}'.trim();
      if (!_project.hasMatch(url)) return null;
      if (key.isEmpty || key.length > 1200 || RegExp(r'\s').hasMatch(key)) return null;
      if (!_domain.hasMatch(domain)) return null;
      return RemoteConfig(supabaseUrl: url, supabaseAnonKey: key, loginDomain: domain);
    } catch (_) {
      return null;
    }
  }

  String toJson() => jsonEncode({'supabaseUrl': supabaseUrl, 'supabaseAnonKey': supabaseAnonKey, 'loginDomain': loginDomain});
}

typedef ConfigFetch = Future<String> Function(Uri url);

Future<String> _httpFetch(Uri url) async {
  final r = await http.get(url).timeout(const Duration(seconds: 5));
  if (r.statusCode != 200) throw StateError('config ${r.statusCode}');
  return r.body;
}

const _cacheKey = 'remoteConfig';

/// Asks the website for its settings; if it cannot be reached (offline, a slow network) the settings kept from the last start are used.
/// Returns null when there is neither, and the app then opens not connected.
Future<RemoteConfig?> loadRemoteConfig(SharedPreferences prefs, {required String siteUrl, ConfigFetch fetch = _httpFetch}) async {
  final site = Uri.parse(siteUrl);
  if (site.scheme == 'https') {
    try {
      final fresh = RemoteConfig.parse(await fetch(Uri(scheme: site.scheme, host: site.host, port: site.hasPort ? site.port : null, path: '/api/config')));
      if (fresh != null) {
        await prefs.setString(_cacheKey, fresh.toJson());
        return fresh;
      }
    } catch (_) {}
  }
  final kept = prefs.getString(_cacheKey);
  return kept == null ? null : RemoteConfig.parse(kept);
}
