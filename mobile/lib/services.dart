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
    final r = await _c.from('profiles').select('id,username,full_name,role,grade,school_id').eq('id', uid).maybeSingle();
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

/// Something the person tried that did not work, with a message safe to show (it comes from the database rules or is ours).
class ActionFailure implements Exception {
  const ActionFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class SchoolWorkSource {
  /// True for sample data, so the screen can say so.
  bool get isDemo;
  Future<SchoolWork> load(Profile who);
  /// Hands in (or changes) the person's own answer. Work that already has a mark cannot be changed.
  Future<void> submit(Profile who, Work w, String answer);
  /// Joins a class with the code the teacher gave out.
  Future<ClassInfo> joinClass(String code);
  /// Sends a question about a lecture to the teacher.
  Future<void> askLecture(Lecture l, String question);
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
    final subs = await c.from('submissions').select('assignment_id,grade,feedback,answer').eq('user_id', who.id);
    final byAssignment = {for (final s in subs) '${s['assignment_id']}': s};
    // Lectures are a bonus: if they cannot be read the rest of the screen still works.
    var lectures = <Lecture>[];
    try {
      final now = DateTime.now(), from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7)), to = from.add(const Duration(days: 16));
      final rows = await c.from('lessons').select('id,course_id,title,body,video_url,slides_url,takeaways,scheduled_at,room,minutes,courses(title)')
          .not('scheduled_at', 'is', null).gte('scheduled_at', from.toUtc().toIso8601String()).lte('scheduled_at', to.toUtc().toIso8601String()).order('scheduled_at');
      lectures = [for (final r in rows) Lecture.fromRow(r)];
    } catch (_) {}
    // Calendar and attendance are bonuses too: a failure leaves them empty.
    var events = <SchoolEvent>[];
    var attendance = <AttendanceDay>[];
    try {
      if (who.schoolId.isNotEmpty) {
        final today = DateTime.now().toIso8601String().substring(0, 10);
        final rows = await c.from('school_events').select('id,title,kind,starts_on,ends_on,details').eq('school_id', who.schoolId).or('starts_on.gte.$today,ends_on.gte.$today').order('starts_on');
        events = [for (final r in rows) SchoolEvent.fromRow(r)];
      }
    } catch (_) {}
    try {
      final rows = await c.from('attendance').select('day,status,note').eq('user_id', who.id).order('day', ascending: false).limit(120);
      attendance = [for (final r in rows) AttendanceDay.fromRow(r)];
    } catch (_) {}
    return SchoolWork(classes: classes, work: [for (final a in assigns) Work.fromRows(a, byAssignment['${a['id']}'])], lectures: lectures, events: events, attendance: attendance);
  }

  @override
  Future<void> askLecture(Lecture l, String question) async {
    final text = question.trim();
    if (text.isEmpty) throw const ActionFailure('empty');
    try {
      await Supabase.instance.client.from('lecture_questions').insert({'lesson_id': l.id, 'course_id': l.courseId, 'body': text.length > 2000 ? text.substring(0, 2000) : text});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> submit(Profile who, Work w, String answer) async {
    if (w.locked) throw const ActionFailure('locked');
    try {
      await Supabase.instance.client.from('submissions').upsert({'assignment_id': w.id, 'user_id': who.id, 'answer': answer}, onConflict: 'assignment_id,user_id');
    } on PostgrestException catch (e) {
      throw ActionFailure(RegExp('row-level|policy', caseSensitive: false).hasMatch(e.message) ? 'locked' : e.message);
    }
  }

  @override
  Future<ClassInfo> joinClass(String code) async {
    try {
      final r = await Supabase.instance.client.rpc('join_class', params: {'p_code': code.trim()});
      final m = r is List && r.isNotEmpty ? r.first : r;
      if (m is! Map) throw const ActionFailure('Could not join that class.');
      return ClassInfo(id: '${m['id']}', name: '${m['name'] ?? ''}', subject: '${m['subject_id'] ?? ''}', grade: '${m['grade'] ?? ''}');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Sample school work for a phone that is not connected, so the screens can be seen and tried. Always labelled as demo.
/// Hand-ins and joined classes are kept in memory only (lost when the app closes). The sample class code is DEMO11.
class DemoSchoolWork implements SchoolWorkSource {
  DemoSchoolWork([DateTime? now]) : _now = now ?? DateTime.now() {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).add(Duration(days: days));
    _classes = [
      const ClassInfo(id: 'c1', name: 'Grade 11 physics lab group', subject: 'physics', grade: '11'),
      const ClassInfo(id: 'c2', name: 'Grade 11 mathematics', subject: 'mathematics', grade: '11'),
    ];
    _work = [
      Work(id: 'w1', title: 'Problem set 1: describing motion', course: 'Physics: motion, forces and energy', due: d(-1), points: 20,
          instructions: 'Solve questions 1 to 6. Show every step and include units.'),
      Work(id: 'w2', title: 'Lab report: force and acceleration', course: 'Physics: motion, forces and energy', due: d(10), points: 30,
          instructions: 'Write up the pendulum and trolley labs: aim, method, results and a short conclusion.'),
      Work(id: 'w3', title: 'Quadratics worksheet', course: 'Mathematics: algebra', due: d(2), points: 10, instructions: 'Complete the factorising practice sheet.'),
      Work(id: 'w4', title: 'Vectors quiz', course: 'Mathematics: algebra', due: d(-6), points: 10, submitted: true, grade: 9, answer: 'See my working sheet.', feedback: 'Clear working. Watch the sign in question 4.'),
      Work(id: 'w5', title: 'Energy diagrams', course: 'Physics: motion, forces and energy', due: d(-3), points: 15, submitted: true, answer: 'Diagrams for the roller coaster.'),
    ];
  }
  final DateTime _now;
  late List<ClassInfo> _classes;
  late List<Work> _work;
  @override
  bool get isDemo => true;
  final List<String> questions = [];
  @override
  Future<SchoolWork> load(Profile who) async => SchoolWork(classes: List.of(_classes), work: List.of(_work), lectures: _lectures(), events: _events(), attendance: _attendance());

  List<SchoolEvent> _events() {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).add(Duration(days: days));
    return [
      SchoolEvent(id: 'e1', title: 'Teachers\' planning meeting', kind: 'meeting', startsOn: d(1), details: 'Staff room, 15:30.'),
      SchoolEvent(id: 'e2', title: 'Science fair', kind: 'event', startsOn: d(9), details: 'Each section shows two projects in the main hall. Families are welcome from 14:00.'),
      SchoolEvent(id: 'e3', title: 'Mid-term exams', kind: 'exam', startsOn: d(18), endsOn: d(22), details: 'The timetable is with the homeroom teacher.'),
      SchoolEvent(id: 'e4', title: 'Holiday', kind: 'holiday', startsOn: d(30)),
    ];
  }

  List<AttendanceDay> _attendance() {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).subtract(Duration(days: days));
    const s = ['present', 'present', 'late', 'present', 'absent', 'present', 'present', 'excused', 'present', 'present'];
    return [for (var i = 0; i < s.length; i++) AttendanceDay(day: d(i + 1), status: s[i], note: s[i] == 'absent' ? 'Sick' : '')];
  }

  List<Lecture> _lectures() {
    DateTime at(int days, int hour) => DateTime(_now.year, _now.month, _now.day, hour).add(Duration(days: days));
    return [
      Lecture(id: 'l1', courseId: 'k1', title: 'Newton\'s second law', course: 'Physics: motion, forces and energy', at: at(0, 14), room: 'Lab 2', minutes: 45,
          body: 'Force equals mass times acceleration. We will test it with the trolley and falling mass.', takeaways: 'F = ma\nDoubling the force doubles the acceleration.', slidesUrl: 'https://example.org/slides'),
      Lecture(id: 'l2', courseId: 'k2', title: 'Factorising quadratics', course: 'Mathematics: algebra', at: at(2, 9), room: 'Room 11', minutes: 40,
          body: 'Find two numbers that multiply to c and add to b.'),
      Lecture(id: 'l3', courseId: 'k1', title: 'Describing motion', course: 'Physics: motion, forces and energy', at: at(-3, 10), room: 'Lab 2', minutes: 45,
          body: 'Distance, displacement, speed and velocity.', takeaways: 'Velocity has a direction.', videoUrl: 'https://example.org/video'),
    ];
  }

  @override
  Future<void> askLecture(Lecture l, String question) async {
    if (question.trim().isEmpty) throw const ActionFailure('empty');
    questions.add(question.trim());
  }

  @override
  Future<void> submit(Profile who, Work w, String answer) async {
    final i = _work.indexWhere((x) => x.id == w.id);
    if (i < 0) throw const ActionFailure('Could not find that assignment.');
    if (_work[i].locked) throw const ActionFailure('locked');
    _work[i] = _work[i].withAnswer(answer);
  }

  @override
  Future<ClassInfo> joinClass(String code) async {
    if (code.trim().toUpperCase() != 'DEMO11') throw const ActionFailure('No class has that code. Check it with your teacher.');
    const c = ClassInfo(id: 'c3', name: 'Grade 11 chemistry club', subject: 'chemistry', grade: '11');
    if (!_classes.any((x) => x.id == c.id)) _classes.add(c);
    return c;
  }
}

abstract class NoticeSource {
  bool get isDemo;
  Future<List<AppNotice>> load(Profile who);
  /// Marks the given ids (or everything when null) as read.
  Future<void> markRead(Profile who, [List<String>? ids]);
}

/// The person's own notifications, read with their own login.
class LiveNotices implements NoticeSource {
  @override
  bool get isDemo => false;
  @override
  Future<List<AppNotice>> load(Profile who) async {
    final rows = await Supabase.instance.client.from('notifications').select('id,title,body,link,read_at,created_at').eq('user_id', who.id).order('created_at', ascending: false).limit(50);
    return [for (final r in rows) AppNotice.fromJson(r)];
  }

  @override
  Future<void> markRead(Profile who, [List<String>? ids]) async {
    await Supabase.instance.client.rpc('mark_notifications_read', params: {'p_ids': ids == null || ids.isEmpty ? null : ids});
  }
}

class DemoNotices implements NoticeSource {
  DemoNotices([DateTime? now]) : _now = now ?? DateTime.now() {
    _items = [
      AppNotice(id: 'n1', title: 'Your assignment was marked', body: 'Vectors quiz: 9 / 10', link: '#my/academy/assignments', at: _now.subtract(const Duration(hours: 3))),
      AppNotice(id: 'n2', title: 'New class post', body: 'Bring your calculator on Thursday.', link: '#my/academy', at: _now.subtract(const Duration(days: 1))),
      AppNotice(id: 'n3', title: 'Welcome to Askolar', body: 'Log in to see your own notifications.', read: true, at: _now.subtract(const Duration(days: 5))),
    ];
  }
  final DateTime _now;
  late List<AppNotice> _items;
  @override
  bool get isDemo => true;
  @override
  Future<List<AppNotice>> load(Profile who) async => List.of(_items);
  @override
  Future<void> markRead(Profile who, [List<String>? ids]) async {
    _items = [for (final n in _items) (ids == null || ids.isEmpty || ids.contains(n.id)) ? n.asRead() : n];
  }
}

/// Competitions: the public list, my entries and prizes, and the three ways in. Answers and keys never come here: taking a quiz stays on the website.
abstract class CompeteSource {
  bool get isDemo;
  Future<List<Competition>> list();
  Future<List<CompAward>> awards();
  Future<void> enter(String id);
  Future<void> makeTeam(String id, String name);
  Future<void> joinTeam(String code);
}

String _plain(Object e) {
  final m = '$e';
  final i = m.indexOf('message:');
  if (i < 0) return m.replaceFirst('Exception: ', '');
  final rest = m.substring(i + 8).trim();
  final end = rest.indexOf(', code');
  return (end < 0 ? rest : rest.substring(0, end)).trim();
}

class LiveCompete implements CompeteSource {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;
  @override
  Future<List<Competition>> list() async {
    final rows = await _c.rpc('competition_list') as List;
    var more = <dynamic>[];
    try {
      more = await _c.from('competitions').select('id,team_max') as List;
    } catch (_) {}
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        Competition.fromJson({...r, ...?(more.cast<Map<String, dynamic>>().where((x) => x['id'] == r['id']).firstOrNull)})
    ];
  }

  @override
  Future<List<CompAward>> awards() async {
    final rows = await _c.rpc('my_competition_awards') as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) CompAward.fromJson(r)];
  }

  Future<void> _call(String fn, Map<String, dynamic> p) async {
    try {
      await _c.rpc(fn, params: p);
    } catch (e) {
      throw ActionFailure(_plain(e));
    }
  }

  @override
  Future<void> enter(String id) => _call('enter_competition', {'p_comp': id, 'p_for': 'self', 'p_club': null});
  @override
  Future<void> makeTeam(String id, String name) => _call('make_competition_team', {'p_comp': id, 'p_name': name, 'p_for': 'self', 'p_club': null});
  @override
  Future<void> joinTeam(String code) => _call('join_competition_team', {'p_code': code});
}

class DemoCompete implements CompeteSource {
  DemoCompete([DateTime? now]) : _now = now ?? DateTime.now() {
    DateTime d(int days) => _now.add(Duration(days: days));
    _all = [
      Competition(id: 'c1', title: 'Demo Askolar Schools Cup 2026', subject: 'Mixed STEM', kind: 'quiz', prize: 'Certificates', summary: 'A sample cup for trying the app. It is labelled as a demo.', startsAt: d(-3), endsAt: d(12), entrants: 41, minutes: 30),
      Competition(id: 'c2', title: 'Demo Physics Lab Round', subject: 'Physics', kind: 'project', prize: 'Certificates', summary: 'Swing a pendulum for 2.0 seconds and send in your result.', startsAt: d(-1), endsAt: d(6), entrants: 12, teamMax: 3),
      Competition(id: 'c3', title: 'Demo Chemistry Sprint', subject: 'Chemistry', prize: 'Certificates', summary: 'A short quiz that opens next week.', startsAt: d(5), endsAt: d(9), entrants: 0, minutes: 20),
      Competition(id: 'c4', title: 'Demo Maths Open 2025', subject: 'Mathematics', prize: 'Certificates', summary: 'Last year\'s open round.', startsAt: d(-90), endsAt: d(-80), entrants: 120, mine: 'submitted'),
    ];
  }
  final DateTime _now;
  late List<Competition> _all;
  final _awards = [const CompAward(id: 'a1', competition: 'Demo Maths Open 2025', prize: 'Certificate of merit', place: 4, status: 'issued')];
  @override
  bool get isDemo => true;
  @override
  Future<List<Competition>> list() async => List.of(_all);
  @override
  Future<List<CompAward>> awards() async => List.of(_awards);
  void _set(String id, String m) => _all = [for (final c in _all) c.id == id ? c.withMine(m) : c];
  @override
  Future<void> enter(String id) async {
    final c = _all.firstWhere((x) => x.id == id);
    if (c.isTeam) throw const ActionFailure('This competition is for teams: make a team, or join one with its code');
    if (!c.joined) _set(id, 'joined');
  }

  @override
  Future<void> makeTeam(String id, String name) async {
    final nm = name.trim();
    if (nm.length < 2 || nm.length > 40) throw const ActionFailure('Give the team a name of 2 to 40 letters');
    _set(id, 'joined');
  }

  @override
  Future<void> joinTeam(String code) async {
    final c = code.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (c != 'TEAM42') throw const ActionFailure('No team has this code');
    _set('c2', 'joined');
  }
}
