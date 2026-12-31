import 'dart:convert';
import 'rules.dart';

/// One line of the shared route table (packages/contracts/routes.json, copied to assets/routes.json).
/// The website checks the same table against its own pages, so a link means the same thing on both sides.
class RouteEntry {
  const RouteEntry({required this.page, required this.pattern, this.params = const [], this.app, this.view, this.sample = ''});

  /// The website page this address opens (for example `competition`).
  final String page;
  final RegExp pattern;

  /// Names for the groups in [pattern], in order.
  final List<String> params;

  /// The screen the app opens itself (`learn`, `compete`, ...). Null means: show the website page.
  final String? app;

  /// For `learn`: which view of that screen (`exams`, `calendar`, ...).
  final String? view;
  final String sample;
}

/// An address that has been read: the route without its `#`, the table line it matched, and the ids in it.
class AppLink {
  const AppLink({required this.route, this.entry, this.args = const {}});
  final String route;
  final RouteEntry? entry;
  final Map<String, String> args;

  String? get app => entry?.app;
  String? get view => entry?.view;

  /// The address as the website writes it.
  String get hash => '#$route';
}

/// The addresses the site has or had: links on posters, in messages and in older notifications keep working.
const siteHosts = {'supademy.com', 'www.supademy.com', 'supademy.netlify.app', 'askolar.netlify.app'};

/// `dangila.supademy.com` belongs to a school; '' for every other address.
String schoolOfHost(String host) {
  final m = RegExp(r'^([a-z0-9][a-z0-9-]{1,40})\.supademy\.com$').firstMatch(host);
  return m == null || m[1] == 'www' ? '' : m[1]!;
}

/// Reads any address the app is given (a notification link, a poster, a message, a `supademy://` link) and says where it goes.
class RouteTable {
  RouteTable(this.entries, {String? siteUrl}) : _siteHost = siteUrl == null ? null : Uri.tryParse(siteUrl)?.host.toLowerCase();

  static final RouteTable empty = RouteTable(const []);

  /// Reads the JSON text of the table. [siteUrl] is our own website: only its address counts as ours.
  factory RouteTable.parse(String jsonText, {String? siteUrl}) {
    final map = jsonDecode(jsonText) as Map<String, dynamic>;
    final list = <RouteEntry>[];
    for (final r in (map['routes'] as List<dynamic>)) {
      final m = r as Map<String, dynamic>;
      list.add(RouteEntry(
        page: m['page'] as String,
        pattern: RegExp(m['pattern'] as String),
        params: [for (final p in (m['params'] as List<dynamic>? ?? const [])) p as String],
        app: m['app'] as String?,
        view: m['view'] as String?,
        sample: m['sample'] as String? ?? '',
      ));
    }
    return RouteTable(list, siteUrl: siteUrl);
  }

  final List<RouteEntry> entries;
  final String? _siteHost;


  /// The route in [input] without any `#`, or null when it is not one of ours or is not safe.
  /// Accepts `#route`, `/#route`, `route`, `https://<our site>/#route`, `supademy://route` and `supademy:///route`
  /// (`askolar:` too, from older messages), the addresses the website shows (`/app/<route>`, `/labs/ohms-law/`, `/tutors/`),
  /// and the address of a school, which opens the school's page.
  /// Anything with another scheme or on another site is refused: such a link must never open inside the app.
  String? normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;
    String route;
    if (s.startsWith('#')) {
      route = s.substring(1);
    } else if (RegExp(r'^(?:supademy|askolar):', caseSensitive: false).hasMatch(s)) {
      // read as text: a web address lower-cases its first word, but a route such as verify-ABC keeps its capitals
      route = s.substring(s.indexOf(':') + 1).replaceFirst(RegExp(r'^/+'), '');
      if (route.startsWith('#')) route = route.substring(1);
    } else {
      final u = Uri.tryParse(s);
      if (u == null) return null;
      if (u.hasScheme) {
        final scheme = u.scheme.toLowerCase();
        if (scheme == 'https' || scheme == 'http') {
          final host = u.host.toLowerCase(), school = schoolOfHost(host);
          if (_siteHost == null || (host != _siteHost && !siteHosts.contains(host) && school.isEmpty)) return null;
          route = u.fragment.isNotEmpty ? u.fragment : _pathRoute(u.pathSegments);
          if (route.isEmpty && school.isNotEmpty) route = 's/$school';
        } else {
          return null;
        }
      } else {
        // no scheme: a bare route, or a path with a #route on the end (/#route)
        route = u.fragment.isNotEmpty ? u.fragment : s;
      }
    }
    route = route.replaceFirst(RegExp(r'^/+'), '');
    if (route.endsWith('/')) route = route.substring(0, route.length - 1);
    if (route.isEmpty) route = 'home';
    return appLink.hasMatch('#$route') ? route : null;
  }

  /// The website's public pages whose address is not the route itself (STEM.at in apps/web/assets/js/core.js); the rest are the same word.
  static const _pages = {'labs': 'labs', 'signup': 'signup', 'learn': 'learn', 'tutors': 'tutors', 'compete': 'competitions', 'books': 'books', 'schools': 'schools', 'about': 'about', 'help': 'help', 'privacy': 'privacy'};

  static String _pathRoute(List<String> segments) {
    final parts = [for (final s in segments) if (s.isNotEmpty) s];
    if (parts.length > 1 && parts[0] == 'app') return parts.skip(1).join('/');
    if (parts.length == 1) {
      final p = parts[0];
      if (_pages[p] != null) return _pages[p]!;
      // one other word is a school's address; these two are pages about Supademy, for visitors
      const about = {'app', 'parents', 'how-it-works'};
      return !about.contains(p) && RegExp(r'^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$').hasMatch(p) ? 's/$p' : '';
    }
    if (parts.length == 2 && parts[0] == 'labs') return const {'physics', 'chemistry', 'biology', 'maths'}.contains(parts[1]) ? 'labs' : parts[1];
    return _cardRoute(parts);
  }

  /// The page behind a shared preview card (/c/…, /t/…, /k/…, /s/…, /v/…), so a link copied from a chat opens the same place.
  static String _cardRoute(List<String> parts) {
    if (parts.length != 2 || parts[1].isEmpty) return '';
    return switch (parts[0]) {
      'c' || 'compete' => 'competition/${parts[1]}',
      't' => 'tutor/${parts[1]}',
      'k' => 'tutor-course/${parts[1]}',
      's' => 's/${parts[1]}',
      'v' => 'verify-${parts[1]}',
      _ => '',
    };
  }

  /// Where [input] goes, or null when it is not a safe address of ours.
  AppLink? resolve(String input) {
    final route = normalize(input);
    if (route == null) return null;
    for (final e in entries) {
      final m = e.pattern.firstMatch(route);
      if (m == null) continue;
      final args = <String, String>{};
      for (var i = 0; i < e.params.length && i < m.groupCount; i++) {
        final v = m.group(i + 1);
        if (v != null) args[e.params[i]] = v;
      }
      return AppLink(route: route, entry: e, args: args);
    }
    return AppLink(route: route);
  }
}

/// Pages made for a keyboard and a wide screen (docs/device-split.md): building exams, courses and videos, school setup, admin tables.
final _big = RegExp(r'^(?:edit-|course-edit-|course-report-|results-|admin$|setup$|ai$|books/desk$|my/admin|my/tutors/studio|my/school/(?:site|setup|timetable|branding))');
bool wantsBigScreen(String url) => _big.hasMatch(Uri.tryParse(url)?.fragment ?? '');
