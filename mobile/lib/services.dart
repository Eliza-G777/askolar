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

abstract class SchoolWorkSource {
  /// True for sample data, so the screen can say so.
  bool get isDemo;
  Future<SchoolWork> load(Profile who);
}

/// The person's own classes, assignments and hand-ins, read with their own login: the database rules decide what a student may see,
/// so a student only gets published work and only their own marks.
class LiveSchoolWork implements SchoolWorkSource {
  @override
  bool get isDemo => false;
  @override
  Future<SchoolWork> load(Profile who) async {
    final c = Supabase.instance.client;
    final members = await c.from('class_members').select('classes(id,name,subject_id,grade)').eq('user_id', who.id);
    final classes = <ClassInfo>[
      for (final m in members)
        if (m['classes'] is Map)
          ClassInfo(id: '${m['classes']['id']}', name: '${m['classes']['name'] ?? ''}', subject: '${m['classes']['subject_id'] ?? ''}', grade: '${m['classes']['grade'] ?? ''}'),
    ];
    final assigns = await c.from('assignments').select('id,title,instructions,due_date,points,courses(title)').eq('published', true).order('due_date');
    final subs = await c.from('submissions').select('assignment_id,grade,feedback').eq('user_id', who.id);
    final byAssignment = {for (final s in subs) '${s['assignment_id']}': s};
    return SchoolWork(classes: classes, work: [for (final a in assigns) Work.fromRows(a, byAssignment['${a['id']}'])]);
  }
}

/// Sample school work for a phone that is not connected, so the screens can be seen and tried. Always labelled as demo.
class DemoSchoolWork implements SchoolWorkSource {
  DemoSchoolWork([DateTime? now]) : _now = now ?? DateTime.now();
  final DateTime _now;
  @override
  bool get isDemo => true;
  @override
  Future<SchoolWork> load(Profile who) async {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).add(Duration(days: days));
    return SchoolWork(
      classes: const [
        ClassInfo(id: 'c1', name: 'Grade 11 physics lab group', subject: 'physics', grade: '11'),
        ClassInfo(id: 'c2', name: 'Grade 11 mathematics', subject: 'mathematics', grade: '11'),
      ],
      work: [
        Work(id: 'w1', title: 'Problem set 1: describing motion', course: 'Physics: motion, forces and energy', due: d(-1), points: 20,
            instructions: 'Solve questions 1 to 6. Show every step and include units.'),
        Work(id: 'w2', title: 'Lab report: force and acceleration', course: 'Physics: motion, forces and energy', due: d(10), points: 30,
            instructions: 'Write up the pendulum and trolley labs: aim, method, results and a short conclusion.'),
        Work(id: 'w3', title: 'Quadratics worksheet', course: 'Mathematics: algebra', due: d(2), points: 10, instructions: 'Complete the factorising practice sheet.'),
        Work(id: 'w4', title: 'Vectors quiz', course: 'Mathematics: algebra', due: d(-6), points: 10, submitted: true, grade: 9, feedback: 'Clear working. Watch the sign in question 4.'),
        Work(id: 'w5', title: 'Energy diagrams', course: 'Physics: motion, forces and energy', due: d(-3), points: 15, submitted: true),
      ],
    );
  }
}
