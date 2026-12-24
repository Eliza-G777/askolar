import 'package:flutter/services.dart' show rootBundle;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';

/// "name" becomes name@LOGIN_DOMAIN, the same rule as the website. A full address is kept as typed.
String emailFor(String username, String domain) {
  final raw = username.trim().toLowerCase();
  if (raw.contains('@') || domain.isEmpty) return raw;
  return '$raw@$domain';
}

enum AuthProblem { wrongLogin, noProfile, notConnected, other }

class AuthFailure implements Exception {
  const AuthFailure(this.problem, [this.detail = '']);
  final AuthProblem problem;
  final String detail;
  @override
  String toString() => 'AuthFailure($problem $detail)';
}

abstract class AuthService {
  Profile? get current;
  Future<Profile> signIn(String username, String password);
  Future<void> signOut();
}

/// Used when the app was built without Supabase settings: there is nothing to log in to.
class OfflineAuth implements AuthService {
  @override
  Profile? get current => null;
  @override
  Future<Profile> signIn(String username, String password) async => throw const AuthFailure(AuthProblem.notConnected);
  @override
  Future<void> signOut() async {}
}

class SupabaseAuth implements AuthService {
  SupabaseClient get _c => Supabase.instance.client;
  Profile? _me;
  @override
  Profile? get current => _me;

  /// A signed-in session survives closing the app.
  Future<void> restore() async {
    final s = _c.auth.currentSession;
    if (s == null) return;
    try { _me = await _load(s.user.id); } catch (_) { _me = null; }
  }

  @override
  Future<Profile> signIn(String username, String password) async {
    try {
      final res = await _c.auth.signInWithPassword(email: emailFor(username, AppConfig.loginDomain), password: password);
      final uid = res.user?.id;
      if (uid == null) throw const AuthFailure(AuthProblem.wrongLogin);
      final p = await _load(uid);
      if (p == null) {
        await _c.auth.signOut();
        throw const AuthFailure(AuthProblem.noProfile);
      }
      return _me = p;
    } on AuthException catch (e) {
      throw AuthFailure(RegExp('invalid', caseSensitive: false).hasMatch(e.message) ? AuthProblem.wrongLogin : AuthProblem.other, e.message);
    }
  }

  Future<Profile?> _load(String uid) async {
    final r = await _c.from('profiles').select('id,username,full_name,role,grade').eq('id', uid).maybeSingle();
    return r == null ? null : Profile.fromJson(r);
  }

  @override
  Future<void> signOut() async {
    await _c.auth.signOut();
    _me = null;
  }
}

abstract class BookSource {
  Future<List<Book>> load();
}

/// The list that ships inside the app (a copy of the website's list), so books show with no internet.
class BundledBooks implements BookSource {
  BundledBooks([Future<String> Function()? loader]) : _loader = loader ?? (() => rootBundle.loadString('assets/books.json'));
  final Future<String> Function() _loader;
  @override
  Future<List<Book>> load() async => parseBooks(await _loader());
}

/// The live list from the database (approved books only, including ones teachers shared), falling back to the bundled list
/// when the app is not connected, the phone is offline, or the library migrations have not been applied yet.
class LiveBooks implements BookSource {
  LiveBooks(this.fallback);
  final BookSource fallback;
  @override
  Future<List<Book>> load() async {
    if (!AppConfig.live) return fallback.load();
    try {
      final rows = await Supabase.instance.client.from('library_books').select('id,kind,subject,grade,title,url,note,country,how,source').eq('published', true).eq('status', 'approved');
      final live = [for (final r in rows) Book.fromJson(r)].where((b) => b.openable).toList();
      return live.isEmpty ? await fallback.load() : live;
    } catch (_) {
      return fallback.load();
    }
  }
}
