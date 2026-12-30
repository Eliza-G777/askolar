import 'dart:async' show TimeoutException;
import 'dart:convert' show JsonEncoder;
import 'dart:io' show IOException;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'classroom.dart' show sampleClassesMade;
import 'config.dart';
import 'handoff.dart';
import 'models.dart';
import 'offline.dart' show fromServer;
import 'refusals.dart';
import 'rules.dart';
import 'tutor_calls.dart';

/// "name" becomes name@LOGIN_DOMAIN, the same rule as the website. A full address is kept as typed.
String emailFor(String username, String domain) {
  final raw = username.trim().toLowerCase();
  if (raw.contains('@') || domain.isEmpty) return raw;
  return '$raw@$domain';
}

enum AuthProblem { wrongLogin, noProfile, notConnected, samePassword, other }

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
  /// The login a website page inside the app may hold (see handoff.dart), or null when nobody is signed in or it cannot be renewed.
  Future<Map<String, Object?>?> handoffSession();
  /// False for someone who only signs in through another service (Google): there is no password here to change.
  bool get hasPassword;
  /// Changes the signed-in person's own password. The one they have now is checked first, so a phone left open is not enough to take an
  /// account over; afterwards every other device has to log in again.
  Future<void> changePassword(String now, String next);
}

/// The web preview, which has no server: the website's demo people with the website's demo password. Nothing here is real data.
class DemoAuth implements AuthService {
  DemoAuth(this._prefs);
  static const password = 'demo1234';
  static const people = <Profile>[
    Profile(id: 'demo-student', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', grade: '11'),
    Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent'),
    Profile(id: 'demo-teacher', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school'),
    Profile(id: 'demo-tutor', username: 'demo.tutor', fullName: 'Meseret Alem', role: 'tutor'),
    Profile(id: 'demo-admin', username: 'demo.almaz', fullName: 'Almaz Tadesse', role: 'teacher', schoolId: 'demo-school', schoolAdmin: true),
  ];
  static Profile? find(String username) {
    final u = username.trim().toLowerCase();
    for (final p in people) {
      if (p.username == u) return p;
    }
    return null;
  }

  /// Accounts made on the sample sign-up page, until the preview is closed.
  final _made = <String, (Profile, String)>{};
  /// Passwords changed in the preview, until it is closed.
  final _changed = <String, String>{};
  String _passwordOf(Profile p) => _changed[p.username] ?? _made[p.username]?.$2 ?? DemoAuth.password;
  bool knows(String username) => find(username) != null || _made.containsKey(username);
  void add(Profile p, String password) => _made[p.username] = (p, password);

  final SharedPreferences _prefs;
  @override
  Profile? get current => _made[_prefs.getString('demoUser')]?.$1 ?? find(_prefs.getString('demoUser') ?? '');   // a reload of the page keeps you in
  @override
  Future<Profile> signIn(String username, String password) async {
    final made = _made[username.trim().toLowerCase()], p = made?.$1 ?? find(username);
    if (p == null || password != _passwordOf(p)) throw const AuthFailure(AuthProblem.wrongLogin);
    await _prefs.setString('demoUser', p.username);
    return p;
  }
  @override
  Future<Map<String, Object?>?> handoffSession() async => null;
  @override
  Future<void> signOut() async => _prefs.remove('demoUser');
  @override
  bool get hasPassword => true;
  @override
  Future<void> changePassword(String now, String next) async {
    final p = current;
    if (p == null) throw const AuthFailure(AuthProblem.notConnected);
    if (now != _passwordOf(p)) throw const AuthFailure(AuthProblem.wrongLogin);
    if (next == now) throw const AuthFailure(AuthProblem.samePassword);
    _changed[p.username] = next;
  }
}

/// Used when the app was built without Supabase settings: there is nothing to log in to.
class OfflineAuth implements AuthService {
  @override
  Profile? get current => null;
  @override
  Future<Profile> signIn(String username, String password) async => throw const AuthFailure(AuthProblem.notConnected);
  @override
  Future<Map<String, Object?>?> handoffSession() async => null;
  @override
  Future<void> signOut() async {}
  @override
  bool get hasPassword => false;
  @override
  Future<void> changePassword(String now, String next) async => throw const AuthFailure(AuthProblem.notConnected);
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
    if (r == null) return null;
    final p = Profile.fromJson(r);
    if (p.role != 'teacher' && p.role != 'educator') return p;
    // Whether this teacher also runs their school. The rows are the person's own (the database only shows them their own), and a failed read just means the teacher's bar.
    try {
      final m = await _c.from('memberships').select('id').eq('user_id', uid).eq('role', 'school_admin').eq('status', 'active').limit(1);
      return p.withSchoolAdmin((m as List).isNotEmpty);
    } catch (_) {
      return p;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _c.auth.signOut();
    } finally {
      _me = null;   // the library drops the login before it tells the server, so a failure there still means signed out
    }
  }

  @override
  bool get hasPassword {
    final ways = _c.auth.currentUser?.appMetadata['providers'];
    return ways is! List || ways.contains('email');
  }

  @override
  Future<void> changePassword(String now, String next) async {
    final email = _c.auth.currentUser?.email ?? '';
    if (email.isEmpty) throw const AuthFailure(AuthProblem.notConnected);
    try {
      await _c.auth.signInWithPassword(email: email, password: now);
    } on AuthException catch (e) {
      throw RegExp('invalid', caseSensitive: false).hasMatch(e.message) ? AuthFailure(AuthProblem.wrongLogin, e.message) : e;
    }
    try {
      await _c.auth.updateUser(UserAttributes(password: next));
    } on AuthException catch (e) {
      throw RegExp('different from', caseSensitive: false).hasMatch(e.message) ? AuthFailure(AuthProblem.samePassword, e.message) : e;
    }
    // This phone keeps the login it has just made; the others end. Failing to reach them does not undo the new password.
    try { await _c.auth.signOut(scope: SignOutScope.others); } catch (_) {}
  }

  @override
  Future<Map<String, Object?>?> handoffSession() async {
    var s = _c.auth.currentSession;
    if (s == null || _me == null) return null;
    int now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // Renew first when the token is close to running out, so the page is never given one that is about to expire.
    if ((s.expiresAt ?? 0) - now() < handoffRenewBeforeSeconds) {
      try {
        s = (await _c.auth.refreshSession()).session;
      } catch (_) {
        return null;
      }
      if (s == null) return null;
    }
    final exp = s.expiresAt;
    if (exp == null || exp - now() < 60) return null;
    return sessionForPage(accessToken: s.accessToken, expiresAt: exp, user: s.user.toJson(), nowSeconds: now());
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
      // every column, as the website asks: the ones for the reader (read_url) are there only after migration 20270121120000
      final rows = await Supabase.instance.client.from('library_books').select().eq('published', true).eq('status', 'approved');
      final live = [for (final r in rows) Book.fromJson(r)].where((b) => b.openable || b.readable).toList();
      return live.isEmpty ? await fallback.load() : live;
    } catch (_) {
      return fallback.load();
    }
  }
}

/// Something the person tried that did not work, with a message safe to show (it comes from the database rules or is ours).
class ActionFailure implements Exception {
  const ActionFailure(this.raw);
  /// The words as they were sent, in English.
  final String raw;
  /// The person's language, set by the app: a refusal the database is known to send is shown in it.
  static String language = 'en';
  String get message => nameNow(refusals[language]?[raw] ?? raw);
  @override
  String toString() => message;
}

/// The server could not be reached, or was too busy to take it: what was written is worth keeping and sending later.
class NoNetwork implements Exception {
  const NoNetwork();
  @override
  String toString() => 'No network';
}

bool isNetworkProblem(Object e) =>
    e is NoNetwork || e is IOException || e is TimeoutException || e is http.ClientException || e is AuthRetryableFetchException || (e is PostgrestException && _busy(e));

/// A server that is busy, restarting, waiting for a fresh login or hidden behind a sign-in page: none of these is a refusal.
bool _busy(PostgrestException e) => RegExp(r'^(\d{3}$|PGRST00|PGRST30[13]|08|53|57|40001|40P01)').hasMatch(e.code ?? '');

/// How long one write, or the look at the server before it, may take on a slow line.
const _patience = Duration(seconds: 30);

/// Asks or tells the server: "could not be reached" comes out as [NoNetwork], a refusal as [ActionFailure].
Future<T> _asked<T>(Future<T> Function() ask) async {
  try {
    return await ask();
  } on PostgrestException catch (e) {
    if (_busy(e)) throw const NoNetwork();
    throw ActionFailure(e.message);
  } catch (e) {
    if (isNetworkProblem(e)) throw const NoNetwork();
    rethrow;
  }
}

abstract class SchoolWorkSource {
  /// True for sample data, so the screen can say so.
  bool get isDemo;
  Future<SchoolWork> load(Profile who);
  /// Hands in (or changes) the person's own answer. Work that already has a mark cannot be changed.
  /// [keep] are the photos already sent that stay (all of them when not given); [add] are new ones.
  Future<void> submit(Profile who, Work w, String answer, {List<String>? keep, List<HandInPhoto> add = const []});
  /// What the server holds for one hand-in right now, never a copy saved on the phone. Throws [NoNetwork].
  Future<HandInState> handInNow(Profile who, String assignmentId);
  /// The picture at a path from [Work.files].
  Future<Uint8List> photo(String path);
  /// Joins a class with the code the teacher gave out.
  Future<ClassInfo> joinClass(String code);
  /// A course's weeks and lessons (only what the database releases to this person).
  Future<List<CourseWeek>> outline(String courseId);
  /// The lessons of a course this person has marked as done.
  Future<Set<String>> doneLessons(Profile who, String courseId);
  /// Marks a lesson as done, or takes the mark away.
  Future<void> setLessonDone(Profile who, Lecture lesson, bool done);
  /// Sends a question about a lecture to the teacher.
  Future<void> askLecture(Lecture l, String question);
  /// Slides typed in Supademy, the transcript, and this person's own notes.
  Future<LectureMore> lectureMore(Profile who, Lecture l);
  /// Own notes under a lecture. Only their writer can read them.
  Future<void> saveLectureNote(Profile who, Lecture l, String text);
  /// This person's saved result for a lecture's lab (null when there is none yet).
  Future<LabResult?> labResult(Profile who, Lecture l);
  /// Saves, or changes, what they found in the lecture's lab.
  Future<void> saveLabResult(Lecture l, String note, List<LabReading> readings);
  /// One published report card (null when it is not available to this person).
  Future<ReportCardData?> reportCard(Profile who, String termId);
  /// The exam paper without its answers (the database refuses when the exam is not published or not for this person).
  Future<ExamPaper> examPaper(String examId);
  /// Hands in the answers (question id to the chosen option number). The database grades it and decides what to reveal.
  Future<ExamResult> submitExam(String examId, Map<String, int> answers, DateTime started);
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
    final assigns = await c.from('assignments').select('id,title,instructions,due_date,points,courses(title)').eq('published', true).order('due_date', ascending: true);
    final subs = await c.from('submissions').select('*').eq('user_id', who.id);
    final byAssignment = {for (final s in subs) '${s['assignment_id']}': s};
    // Lectures are a bonus: if they cannot be read the rest of the screen still works.
    var lectures = <Lecture>[];
    try {
      final now = DateTime.now(), from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7)), to = from.add(const Duration(days: 16));
      final rows = await c.from('lessons').select('id,course_id,title,body,video_url,slides_url,takeaways,scheduled_at,room,minutes,lab_id,courses(title)')
          .not('scheduled_at', 'is', null).gte('scheduled_at', from.toUtc().toIso8601String()).lte('scheduled_at', to.toUtc().toIso8601String()).order('scheduled_at', ascending: true);
      lectures = [for (final r in rows) Lecture.fromRow(r)];
    } catch (_) {}
    // Calendar and attendance are bonuses too: a failure leaves them empty.
    var events = <SchoolEvent>[];
    var attendance = <AttendanceDay>[];
    try {
      if (who.schoolId.isNotEmpty) {
        final today = DateTime.now().toIso8601String().substring(0, 10);
        final rows = await c.from('school_events').select('id,title,kind,starts_on,ends_on,details').eq('school_id', who.schoolId).or('starts_on.gte.$today,ends_on.gte.$today').order('starts_on', ascending: true);
        events = [for (final r in rows) SchoolEvent.fromRow(r)];
      }
    } catch (_) {}
    try {
      final rows = await c.from('attendance').select('day,status,note').eq('user_id', who.id).order('day', ascending: false).limit(120);
      attendance = [for (final r in rows) AttendanceDay.fromRow(r)];
    } catch (_) {}
    var reports = <ReportTerm>[];
    try {
      final rc = await c.from('report_cards').select('term_id,published_at').eq('user_id', who.id).eq('published', true);
      if (rc.isNotEmpty) {
        final terms = await c.from('school_terms').select('id,name,starts_on').inFilter('id', [for (final r in rc) r['term_id']]);
        reports = [
          for (final r in rc)
            for (final t in terms.where((t) => '${t['id']}' == '${r['term_id']}'))
              ReportTerm(termId: '${r['term_id']}', name: '${t['name']}', startsOn: DateTime.tryParse('${t['starts_on'] ?? ''}'), publishedAt: DateTime.tryParse('${r['published_at'] ?? ''}')?.toLocal())
        ]..sort((a, b) => (b.startsOn ?? DateTime(2000)).compareTo(a.startsOn ?? DateTime(2000)));
      }
    } catch (_) {}
    var exams = <ExamInfo>[];
    try {
      final rows = List<Map<String, dynamic>>.from(await c.from('exams').select('id,title,subject_id,grade,description,time_limit,pass_mark,max_attempts').eq('published', true).order('created_at', ascending: false));
      final tries = List<Map<String, dynamic>>.from(await c.from('attempts').select('exam_id,percent,passed').eq('user_id', who.id));
      exams = [for (final e in rows) ExamInfo.fromRows(e, [for (final a in tries) if ('${a['exam_id']}' == '${e['id']}') a])];
    } catch (_) {}
    var courses = <CourseInfo>[];
    try {
      final rows = await c.from('courses').select('id,title,subject_id,grade,description,color').eq('published', true).order('title', ascending: true).limit(60);
      courses = [for (final r in rows) CourseInfo.fromRow(r)];
    } catch (_) {}
    return SchoolWork(classes: classes, work: [for (final a in assigns) Work.fromRows(a, byAssignment['${a['id']}'])], lectures: lectures, events: events, attendance: attendance, reports: reports, exams: exams, courses: courses);
  }

  @override
  Future<HandInState> handInNow(Profile who, String assignmentId) => _asked(() => fromServer(() async {
        final a = await Supabase.instance.client.from('assignments').select('id,submissions(*)').eq('id', assignmentId).eq('submissions.user_id', who.id)
            .maybeSingle().retry(enabled: false, requestTimeout: _patience);
        if (a == null) return const HandInState(open: false);
        final mine = a['submissions'];
        final s = mine is List ? mine.firstOrNull : mine;
        if (s is! Map) return const HandInState();
        return HandInState(handedIn: true, marked: s['grade'] != null, answer: '${s['answer'] ?? ''}', files: photoPaths(s['files']));
      }));

  @override
  Future<List<CourseWeek>> outline(String courseId) async {
    final rows = await Supabase.instance.client.from('lessons')
        .select('id,course_id,title,body,video_url,slides_url,takeaways,scheduled_at,room,minutes,lab_id,position,courses(title),course_units(position,title)')
        .eq('course_id', courseId).order('position', ascending: true).limit(200);
    return CourseWeek.fromRows(List<Map<String, dynamic>>.from(rows));
  }

  @override
  Future<Set<String>> doneLessons(Profile who, String courseId) => _asked(() => fromServer(() async {
        final rows = await Supabase.instance.client.from('lesson_progress').select('lesson_id').eq('user_id', who.id).eq('course_id', courseId).limit(500);
        return {for (final r in rows) '${r['lesson_id']}'};
      }));

  @override
  Future<void> setLessonDone(Profile who, Lecture lesson, bool done) async {
    final t = Supabase.instance.client.from('lesson_progress');
    if (done) {
      await t.upsert({'user_id': who.id, 'lesson_id': lesson.id, 'course_id': lesson.courseId}, onConflict: 'user_id,lesson_id', ignoreDuplicates: true);
    } else {
      await t.delete().eq('user_id', who.id).eq('lesson_id', lesson.id);
    }
  }

  @override
  Future<ExamPaper> examPaper(String examId) async {
    try {
      final r = await Supabase.instance.client.rpc('get_exam_paper', params: {'p_exam': examId}).timeout(_patience);
      return ExamPaper.fromJson(Map<String, dynamic>.from(r as Map));
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<ExamResult> submitExam(String examId, Map<String, int> answers, DateTime started) async {
    try {
      final r = await Supabase.instance.client.rpc('submit_exam', params: {'p_exam': examId, 'p_answers': answers, 'p_started': started.toUtc().toIso8601String()}).timeout(_patience);
      return ExamResult.fromJson(Map<String, dynamic>.from(r as Map));
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<LectureMore> lectureMore(Profile who, Lecture l) async {
    final c = Supabase.instance.client;
    final got = await Future.wait<Map<String, dynamic>?>([
      c.from('lessons').select('slides,transcript').eq('id', l.id).maybeSingle(),
      c.from('lecture_notes').select('body').eq('lesson_id', l.id).eq('user_id', who.id).maybeSingle(),
    ]).timeout(const Duration(seconds: 20));
    var files = const <LectureFile>[];
    try {
      files = [for (final r in (await c.rpc('lesson_files', params: {'p_lesson': l.id}).timeout(const Duration(seconds: 20))) as List) LectureFile.fromJson(Map<String, dynamic>.from(r as Map))];
    } catch (_) {/* the slides and the notes still open */}
    return LectureMore(files: files, slides: LectureMore.split('${got[0]?['slides'] ?? ''}'), transcript: '${got[0]?['transcript'] ?? ''}'.trim(), note: '${got[1]?['body'] ?? ''}');
  }

  @override
  Future<void> saveLectureNote(Profile who, Lecture l, String text) async {
    try {
      await Supabase.instance.client.from('lecture_notes').upsert(
          {'user_id': who.id, 'lesson_id': l.id, 'body': text.length > LectureMore.maxNote ? text.substring(0, LectureMore.maxNote) : text, 'updated_at': DateTime.now().toUtc().toIso8601String()}, onConflict: 'user_id,lesson_id');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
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
  Future<LabResult?> labResult(Profile who, Lecture l) async {
    final rows = await Supabase.instance.client.from('lab_results').select('note,readings,saved_at').eq('lesson_id', l.id).eq('user_id', who.id).limit(1);
    return rows.isEmpty ? null : LabResult.fromRow(rows.first);
  }

  @override
  Future<void> saveLabResult(Lecture l, String note, List<LabReading> readings) async {
    try {
      await Supabase.instance.client.rpc('save_lab_result', params: {
        'p_lesson': l.id,
        'p_note': note.trim(),
        'p_readings': [for (final r in LabReading.clean(readings)) {'label': r.label, 'value': r.value}],
      });
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<Uint8List> photo(String path) => Supabase.instance.client.storage.from('hand-ins').download(path);

  @override
  Future<void> submit(Profile who, Work w, String answer, {List<String>? keep, List<HandInPhoto> add = const []}) async {
    if (w.locked) throw const ActionFailure('locked');
    final files = [...keep ?? w.files];
    if (files.length + add.length > maxHandInPhotos) throw const ActionFailure('photoMax');
    try {
      final bucket = Supabase.instance.client.storage.from('hand-ins');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      for (final (i, p) in add.indexed) {
        final path = '${who.id}/${w.id}/$stamp-$i.${p.type}';
        await bucket.uploadBinary(path, p.bytes, fileOptions: FileOptions(contentType: p.type == 'jpg' ? 'image/jpeg' : 'image/${p.type}'));
        files.add(path);
      }
    } on StorageException catch (e) {
      // no answer, or a server error: the photo can be sent another time
      if ((int.tryParse(e.statusCode ?? '') ?? 500) >= 500) throw const NoNetwork();
      // no bucket yet: the database update for photos has not been applied
      throw ActionFailure(RegExp('not found', caseSensitive: false).hasMatch(e.message) ? 'photosOff' : e.message);
    } catch (e) {
      if (isNetworkProblem(e)) throw const NoNetwork();
      rethrow;
    }
    try {
      // the files column is only named when there is something to say about it, so typed answers work without the update
      await Supabase.instance.client.from('submissions').upsert(
          {'assignment_id': w.id, 'user_id': who.id, 'answer': answer, if (files.isNotEmpty || w.files.isNotEmpty) 'files': files}, onConflict: 'assignment_id,user_id')
          .retry(enabled: false, requestTimeout: _patience);
      final gone = [for (final f in w.files) if (!files.contains(f)) f];
      if (gone.isNotEmpty) await Supabase.instance.client.storage.from('hand-ins').remove(gone).timeout(_patience).catchError((_) => <FileObject>[]);
    } on PostgrestException catch (e) {
      if (_busy(e)) throw const NoNetwork();
      throw ActionFailure(RegExp('row-level|policy', caseSensitive: false).hasMatch(e.message) ? 'locked' : e.message);
    } catch (e) {
      if (isNetworkProblem(e)) throw const NoNetwork();
      rethrow;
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
  @override
  Future<ReportCardData?> reportCard(Profile who, String termId) async {
    final r = await Supabase.instance.client.rpc('report_card', params: {'p_user': who.id, 'p_term': termId});
    return r == null ? null : ReportCardData.fromJson((r as Map).cast<String, dynamic>());
  }
}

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
  /// For trying "send later" on sample data: pretend there is no network, or that some work is no longer open to this person.
  bool offline = false;
  final closed = <String>{};
  late List<Work> _work;
  @override
  bool get isDemo => true;
  final List<String> questions = [];
  @override
  Future<List<CourseWeek>> outline(String courseId) async {
    final mine = _lectures().where((l) => l.courseId == courseId).toList()..sort((a, b) => a.at!.compareTo(b.at!));
    return mine.isEmpty ? const [] : [CourseWeek('Week 1', mine)];
  }

  final _done = <String, Set<String>>{};

  @override
  Future<Set<String>> doneLessons(Profile who, String courseId) async => {...?_done['${who.id}|$courseId']};

  @override
  Future<void> setLessonDone(Profile who, Lecture lesson, bool done) async {
    final mine = _done.putIfAbsent('${who.id}|${lesson.courseId}', () => <String>{});
    done ? mine.add(lesson.id) : mine.remove(lesson.id);
  }

  @override
  Future<SchoolWork> load(Profile who) async => SchoolWork(courses: const [
        CourseInfo(id: 'k1', title: 'Physics: motion, forces and energy', subject: 'physics', grade: '11', color: 0xFF1F3F99,
            description: 'How things move and why: speed, forces, energy and work.'),
        CourseInfo(id: 'k2', title: 'Mathematics: algebra', subject: 'mathematics', grade: '11', color: 0xFF059669,
            description: 'Equations, factorising and functions.'),
      ], classes: List.of(_classes), work: List.of(_work), lectures: _lectures(), events: _events(), attendance: _attendance(), reports: _reports(), exams: _examList());

  // Sample exams. The sample answers stay in this class, as the real ones stay in the database.
  static const _sample = {
    'e1': (title: 'Motion and forces: quick check', minutes: 10, pass: 60, tries: 2, qs: [
      ('What is the unit of force?', ['Joule', 'Newton', 'Watt', 'Pascal'], 1, 2),
      ('A car speeds up from rest. Its acceleration is...', ['zero', 'constant speed', 'change in speed per second', 'distance per hour'], 2, 2),
      ('Which is a vector?', ['Mass', 'Speed', 'Velocity', 'Time'], 2, 1),
    ]),
    'e2': (title: 'Algebra practice (unlimited)', minutes: 0, pass: 50, tries: 0, qs: [
      ('Solve 2x + 3 = 11. x =', ['3', '4', '5', '7'], 1, 1),
      ('Factorise x² − 9', ['(x − 3)(x + 3)', '(x − 9)(x + 1)', '(x − 3)²', 'x(x − 9)'], 0, 1),
    ]),
  };
  final Map<String, List<Map<String, dynamic>>> _tries = {};
  List<ExamInfo> _examList() => [
        for (final e in _sample.entries)
          ExamInfo.fromRows({'id': e.key, 'title': e.value.title, 'time_limit': e.value.minutes, 'pass_mark': e.value.pass, 'max_attempts': e.value.tries, 'description': 'Sample exam. Nothing here is saved to a real account.'}, _tries[e.key] ?? const [])
      ];

  @override
  Future<ExamPaper> examPaper(String examId) async {
    final e = _sample[examId];
    if (e == null) throw const ActionFailure('This exam is not available');
    final info = _examList().firstWhere((x) => x.id == examId);
    return ExamPaper(exam: info, attemptsUsed: info.attemptsUsed, questions: [for (var i = 0; i < e.qs.length; i++) ExamQuestion(id: 'q$i', text: e.qs[i].$1, options: e.qs[i].$2, points: e.qs[i].$4)]);
  }

  @override
  Future<ExamResult> submitExam(String examId, Map<String, int> answers, DateTime started) async {
    final e = _sample[examId];
    final info = _examList().where((x) => x.id == examId).firstOrNull;
    if (e == null || info == null) throw const ActionFailure('This exam is not available');
    if (!info.canStart) throw const ActionFailure('You have no attempts left for this exam');
    final reveal = info.unlimited || info.attemptsUsed + 1 >= info.maxAttempts;
    var s = 0, m = 0;
    final chosen = <String, int?>{}, correct = <String, bool>{}, key = <String, int>{};
    for (var i = 0; i < e.qs.length; i++) {
      final q = e.qs[i], id = 'q$i', a = answers[id];
      final ok = a != null && a == q.$3;
      m += q.$4;
      if (ok) s += q.$4;
      chosen[id] = a;
      correct[id] = ok;
      if (reveal) key[id] = q.$3;
    }
    final pct = m == 0 ? 0.0 : (1000.0 * s / m).round() / 10;
    (_tries[examId] ??= []).add({'percent': pct, 'passed': pct >= e.pass});
    return ExamResult(score: s, max: m, percent: pct, passed: pct >= e.pass, chosen: chosen, correct: correct, key: key);
  }

  List<ReportTerm> _reports() => [
        ReportTerm(termId: 't2', name: 'Term 2', startsOn: DateTime(_now.year, _now.month, 1).subtract(const Duration(days: 20)), publishedAt: _now.subtract(const Duration(days: 3))),
        ReportTerm(termId: 't1', name: 'Term 1', startsOn: DateTime(_now.year, _now.month, 1).subtract(const Duration(days: 140)), publishedAt: _now.subtract(const Duration(days: 100))),
      ];

  @override
  Future<ReportCardData?> reportCard(Profile who, String termId) async => ReportCardData(
        student: who.fullName.isEmpty ? 'Liya Tesfaye' : who.fullName, grade: '11', section: '11A', school: 'Tana Demo Secondary School', term: termId == 't2' ? 'Term 2' : 'Term 1',
        subjects: const [
          ReportSubject(name: 'Physics: motion, forces and energy', teacher: 'Dr. Bekele', percent: 88, marked: 4, total: 4),
          ReportSubject(name: 'Mathematics: algebra', teacher: 'Ms. Almaz', percent: 76, marked: 3, total: 4),
          ReportSubject(name: 'Chemistry', teacher: 'Mr. Dawit', percent: null, marked: 0, total: 2),
        ],
        present: 52, late: 3, absent: 2, excused: 1,
        homeroom: 'Liya works carefully and helps her classmates.', principal: 'A strong term. Keep it up.');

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
          body: '## Newton\'s second law\nForce equals **mass times acceleration**. We will test it with the trolley and a falling mass.\n\n- Bring your lab notebook\n- Work in teams of three', takeaways: 'F = ma\nDoubling the force doubles the acceleration.', slidesUrl: 'https://example.org/slides', labId: 'forces-motion'),
      Lecture(id: 'l2', courseId: 'k2', title: 'Factorising quadratics', course: 'Mathematics: algebra', at: at(2, 9), room: 'Room 11', minutes: 40,
          body: 'Find two numbers that multiply to c and add to b.'),
      Lecture(id: 'l3', courseId: 'k1', title: 'Describing motion', course: 'Physics: motion, forces and energy', at: at(-3, 10), room: 'Lab 2', minutes: 45,
          body: 'Distance, displacement, speed and velocity.', takeaways: 'Velocity has a direction.', videoUrl: 'https://example.org/video', labId: 'projectile-motion'),
    ];
  }

  /// Own notes, by person and lecture.
  final lectureNotes = <String, String>{};
  @override
  Future<LectureMore> lectureMore(Profile who, Lecture l) async => LectureMore(
        files: l.id != 'l1' ? const [] : const [LectureFile(path: 'demo/newton.mp4', title: 'Newton’s second law in three minutes', seconds: 182)],
        slides: l.id != 'l1' ? const [] : LectureMore.split('## Three things to remember\n- **Force** is a push or a pull, in newtons\n- **Mass** is how much matter there is, in kilograms\n- **Acceleration** is how fast the speed changes\n\n---\n\n## One rule\n**F = m × a**\n\nTwice the force gives twice the acceleration. Twice the mass gives half of it.\n\n---\n\n## Try it\n1. A trolley of 2 kg is pulled with 6 N.\n2. How fast does it speed up?'),
        transcript: l.id != 'l1' ? '' : 'Good morning. Today we pull a trolley with a falling mass. Before we start, write down what you think will happen when I double the mass on the string.',
        note: lectureNotes['${who.id} ${l.id}'] ?? '');
  @override
  Future<void> saveLectureNote(Profile who, Lecture l, String text) async => lectureNotes['${who.id} ${l.id}'] = text;

  @override
  Future<void> askLecture(Lecture l, String question) async {
    if (question.trim().isEmpty) throw const ActionFailure('empty');
    questions.add(question.trim());
  }

  /// Sample lab results, by lecture: one is already saved so the screen has something to show.
  late final Map<String, LabResult> labResults = {
    'l3': LabResult(note: 'At 45° the ball went the farthest.', readings: const [LabReading('Launch speed', '20 m/s'), LabReading('Range at 45°', '40.8 m')],
        savedAt: DateTime(_now.year, _now.month, _now.day, 16).subtract(const Duration(days: 2))),
  };

  @override
  Future<LabResult?> labResult(Profile who, Lecture l) async => labResults[l.id];

  @override
  Future<void> saveLabResult(Lecture l, String note, List<LabReading> readings) async {
    final clean = LabReading.clean(readings), text = note.trim();
    if (l.labId.isEmpty || (text.isEmpty && clean.isEmpty)) throw const ActionFailure('labEmpty');
    labResults[l.id] = LabResult(note: text, readings: clean, savedAt: DateTime.now());
  }

  /// Photos handed in while looking around: kept in memory only.
  static final Map<String, Uint8List> demoPhotos = {};

  @override
  Future<Uint8List> photo(String path) async => demoPhotos[path] ?? (throw const ActionFailure('photoGone'));

  @override
  Future<void> submit(Profile who, Work w, String answer, {List<String>? keep, List<HandInPhoto> add = const []}) async {
    if (offline) throw const NoNetwork();
    if (closed.contains(w.id)) throw const ActionFailure('notOpen');
    final i = _work.indexWhere((x) => x.id == w.id);
    if (i < 0) throw const ActionFailure('Could not find that assignment.');
    if (_work[i].locked) throw const ActionFailure('locked');
    final files = [...keep ?? _work[i].files];
    if (files.length + add.length > maxHandInPhotos) throw const ActionFailure('photoMax');
    for (final p in add) {
      final path = 'demo/${w.id}/${demoPhotos.length}.${p.type}';
      demoPhotos[path] = p.bytes;
      files.add(path);
    }
    _work[i] = _work[i].withAnswer(answer, files);
  }

  @override
  Future<HandInState> handInNow(Profile who, String assignmentId) async {
    if (offline) throw const NoNetwork();
    final w = closed.contains(assignmentId) ? null : _work.where((x) => x.id == assignmentId).firstOrNull;
    if (w == null) return const HandInState(open: false);
    return HandInState(handedIn: w.submitted, marked: w.locked, answer: w.answer, files: w.files);
  }

  @override
  Future<ClassInfo> joinClass(String code) async {
    if (code.trim().toUpperCase() != 'DEMO11') throw const ActionFailure('No class has that code. Check it with your teacher.');
    const c = ClassInfo(id: 'c3', name: 'Grade 11 chemistry club', subject: 'chemistry', grade: '11');
    if (!_classes.any((x) => x.id == c.id)) _classes.add(c);
    return c;
  }
}

/// "Next up": the few things this person should do next (`next_up()` in the database), the same list the website's home shows.
abstract class NextUpSource {
  bool get isDemo;
  Future<List<NextUp>> load(Profile who);
}

class LiveNextUp implements NextUpSource {
  @override
  bool get isDemo => false;
  @override
  Future<List<NextUp>> load(Profile who) async {
    final got = await Future.wait([_mine(), _joining(who)]);
    return [...got[1], ...got[0]];
  }

  Future<List<NextUp>> _mine() async {
    try {
      final rows = await Supabase.instance.client.rpc('next_up', params: {'p_limit': 6});
      return [for (final r in rows as List) NextUp.fromJson(Map<String, dynamic>.from(r as Map))];
    } on PostgrestException {
      return const []; // the database is not updated yet: Home simply has no list
    }
  }

  /// A school admin: how many people wait to be let into their school (one line, with the number).
  Future<List<NextUp>> _joining(Profile who) async {
    if (!who.schoolAdmin || who.schoolId.isEmpty) return const [];
    try {
      final n = await Supabase.instance.client.from('profiles').count(CountOption.exact).eq('school_id', who.schoolId).eq('role', 'pending');
      return [if (n > 0) NextUp(kind: 'join', n: n, link: '#my/school/people', weight: 8)];
    } on PostgrestException {
      return const [];
    }
  }
}

/// Searches what anybody may already see: tutors, tutor courses, competitions, books, schools and clubs. Never people.
abstract class SearchSource {
  bool get isDemo;

  /// [kind] limits the search to one kind (one of [searchKinds]). Too short or too long a query gives an empty list without asking anyone.
  Future<List<SearchHit>> search(String query, {String? kind});
}

class LiveSearch implements SearchSource {
  @override
  bool get isDemo => false;
  @override
  Future<List<SearchHit>> search(String query, {String? kind}) async {
    final q = cleanQuery(query);
    if (!searchable(q)) return const [];
    try {
      final rows = await Supabase.instance.client.rpc('search_all', params: {'p_query': q, 'p_kinds': kind == null ? null : [kind], 'p_limit': 20});
      return [for (final r in rows as List) SearchHit.fromJson(Map<String, dynamic>.from(r as Map))];
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Not connected: a few labelled samples, filtered by the typed words, so the screen can be seen. Never real data.
class DemoSearch implements SearchSource {
  static const _all = [
    SearchHit(kind: 'tutor', ref: 'demo.tutor', title: 'Meseret Alemu', detail: 'Exam-ready algebra · mathematics', link: '#tutor/demo.tutor', rank: 1),
    SearchHit(kind: 'tutor', ref: 'demo.tutor.hanna', title: 'Hanna Tesfaye', detail: 'Chemistry you can see · chemistry', link: '#tutor/demo.tutor.hanna', rank: 1),
    SearchHit(kind: 'tutor_course', ref: 'c1', title: 'Demo: Python from zero', detail: 'Yonas Bekele · grade 10', link: '#tutor-course/00000000-0000-4000-8000-000000000001', rank: 1),
    SearchHit(kind: 'competition', ref: 'k1', title: 'Demo Supademy Schools Cup 2026', detail: 'quiz · physics', link: '#competition/demo-cup-2026', rank: 1),
    SearchHit(kind: 'book', ref: 'b1', title: 'Physics Student Textbook Grade 9', detail: 'textbook · physics · grade 9', link: '#library', rank: 1),
    SearchHit(kind: 'book', ref: 'b2', title: 'Chemistry Grade 10 national exam', detail: 'exam · chemistry · grade 10', link: '#library', rank: 1),
    SearchHit(kind: 'school', ref: 's1', title: 'Tana Demo Secondary School', detail: 'Bahir Dar · Amhara', link: '#s/demo-tana-secondary', rank: 1),
    SearchHit(kind: 'club', ref: 'g1', title: 'Robotics club', detail: 'club', link: '#community/robotics', rank: 1),
  ];
  @override
  bool get isDemo => true;
  @override
  Future<List<SearchHit>> search(String query, {String? kind}) async {
    final q = cleanQuery(query).toLowerCase();
    if (!searchable(q)) return const [];
    return [
      for (final h in _all)
        if ((kind == null || h.kind == kind) && ('${h.title} ${h.detail}'.toLowerCase().contains(q))) h
    ];
  }
}

/// Not connected: labelled samples for the person's role, so the screen can be seen. Never real data.
class DemoNextUp implements NextUpSource {
  DemoNextUp([DateTime? now]) : _now = now ?? DateTime.now();
  final DateTime _now;
  @override
  bool get isDemo => true;
  @override
  Future<List<NextUp>> load(Profile who) async {
    final day = DateTime(_now.year, _now.month, _now.day);
    if (who.schoolAdmin) return const [NextUp(kind: 'join', link: '#my/school/people', weight: 8)];
    return switch (who.role) {
      'student' => [
          NextUp(kind: 'handin', ref: 'a1', title: 'Vectors problem set', detail: 'Physics 11', due: day.subtract(const Duration(days: 1)), link: '#assignment-a1', weight: 10),
          NextUp(kind: 'handin', ref: 'a2', title: 'Lab report: pendulum', detail: 'Physics 11', due: day.add(const Duration(days: 2)), link: '#assignment-a2', weight: 20),
          NextUp(kind: 'lecture', ref: 'l1', title: 'Forces and motion', detail: 'Physics 11', due: day.add(const Duration(days: 1, hours: 9)), link: '#lectures', weight: 30),
        ],
      'teacher' || 'educator' => [NextUp(kind: 'mark', n: 3, due: day, link: '#my/academy/assignments', weight: 15)],
      'tutor' => [NextUp(kind: 'request', n: 1, due: day, link: '#my/tutors/requests', weight: 12)],
      'parent' => [NextUp(kind: 'approve', n: 1, due: day, link: '#my/tutors/mine', weight: 9), NextUp(kind: 'absent', ref: 'k1', title: 'Liya Tesfaye', due: day, link: '#my/family', weight: 11)],
      _ => const [],
    };
  }
}

/// Notification settings, the saved language, and "open on my computer": the person's own account, with their own login.
abstract class AccountTools {
  bool get isDemo;
  Future<NotifyPrefs> loadPrefs(Profile who);
  Future<void> savePref(Profile who, String group, NotifyPref value);
  /// Keeps the person's language with their account, so notifications arrive in it. Quiet when the database is not updated yet.
  Future<void> setLanguage(String lang);
  /// Puts a note in the person's own notifications that opens [link] ("#my/learn/work") on their computer.
  Future<void> sendToMyComputer(String link);
  /// When the person asked for their account to be deleted; null when they have not.
  Future<DateTime?> deletionAskedAt(Profile who);
  /// Asks the Supademy team to delete the account. Nothing is deleted at once; the team does it by hand.
  Future<void> askDeletion(Profile who, String note);
  Future<void> cancelDeletion(Profile who);
  /// Everything the database holds about this person, as readable text for a file.
  Future<String> myData(Profile who);
}

class LiveAccountTools implements AccountTools {
  @override
  Future<String> myData(Profile who) async {
    try {
      return const JsonEncoder.withIndent('  ').convert(await Supabase.instance.client.rpc('my_data'));
    } on PostgrestException catch (e) {
      if (_busy(e)) rethrow;
      throw ActionFailure(e.message);
    }
  }

  @override
  bool get isDemo => false;

  @override
  Future<NotifyPrefs> loadPrefs(Profile who) async {
    try {
      final rows = await Supabase.instance.client.from('notification_prefs').select('grp,in_app,push').eq('user_id', who.id);
      return NotifyPrefs({for (final r in rows) '${r['grp']}': NotifyPref(inApp: r['in_app'] != false, push: r['push'] != false)});
    } on PostgrestException {
      return NotifyPrefs(null, true);
    }
  }

  @override
  Future<void> savePref(Profile who, String group, NotifyPref v) async {
    if (!notifyGroups.contains(group)) throw const ActionFailure('Unknown kind of notification');
    try {
      await Supabase.instance.client.from('notification_prefs').upsert({'user_id': who.id, 'grp': group, 'in_app': v.inApp, 'push': v.push}, onConflict: 'user_id,grp');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> setLanguage(String lang) async {
    try {
      await Supabase.instance.client.rpc('set_my_language', params: {'p_lang': lang});
    } on PostgrestException {
      // the database is not updated yet, or the phone is offline: the app keeps working in the chosen language
    }
  }

  @override
  Future<void> sendToMyComputer(String link) async {
    if (!appLink.hasMatch(link)) throw const ActionFailure('That is not a page of Supademy');
    try {
      await Supabase.instance.client.rpc('send_to_my_computer', params: {'p_link': link});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<DateTime?> deletionAskedAt(Profile who) async {
    try {
      final r = await Supabase.instance.client.rpc('my_deletion_request');
      return r is Map ? DateTime.tryParse('${r['created_at']}') : null;
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> askDeletion(Profile who, String note) async {
    try {
      await Supabase.instance.client.rpc('request_account_deletion', params: {'p_note': note});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> cancelDeletion(Profile who) async {
    try {
      await Supabase.instance.client.rpc('cancel_account_deletion');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Not connected: settings live in memory only, and sending a page just records that it was asked.
class DemoAccountTools implements AccountTools {
  final Map<String, NotifyPref> _prefs = {};
  final List<String> sent = [];
  @override
  bool get isDemo => true;
  @override
  Future<NotifyPrefs> loadPrefs(Profile who) async => NotifyPrefs(Map.of(_prefs));
  @override
  Future<void> savePref(Profile who, String group, NotifyPref value) async { _prefs[group] = value; }
  @override
  Future<void> setLanguage(String lang) async {}
  @override
  Future<void> sendToMyComputer(String link) async { sent.add(link); }
  final Map<String, DateTime> _asked = {};
  @override
  Future<DateTime?> deletionAskedAt(Profile who) async => _asked[who.id];
  @override
  Future<void> askDeletion(Profile who, String note) async { _asked.putIfAbsent(who.id, DateTime.now); }
  @override
  Future<void> cancelDeletion(Profile who) async { _asked.remove(who.id); }
  @override
  Future<String> myData(Profile who) async => const JsonEncoder.withIndent('  ').convert({'about_this_file': 'Sample account: nothing is kept about it.', 'profile': {'username': who.username, 'full_name': who.fullName, 'role': who.role}});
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
    // The text comes in the person's language (my_notifications). Before the database is updated the plain table still works.
    try {
      final rows = await Supabase.instance.client.rpc('my_notifications', params: {'p_limit': 50});
      return [for (final r in rows as List) AppNotice.fromJson(Map<String, dynamic>.from(r as Map))];
    } on PostgrestException catch (e) {
      if (!RegExp(r'my_notifications|PGRST202|schema cache|could not find', caseSensitive: false).hasMatch('${e.code} ${e.message}')) rethrow;
    }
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
      AppNotice(id: 'n3', title: 'Welcome to Supademy', body: 'Log in to see your own notifications.', read: true, at: _now.subtract(const Duration(days: 5))),
    ];
    // A parent's notices are about their child, by first name, and open the Family place.
    _family = [
      AppNotice(id: 'p1', title: 'Liya: an assignment was marked', body: 'Vectors quiz', link: '#my/family', at: _now.subtract(const Duration(hours: 3))),
      AppNotice(id: 'p2', title: 'New notice from Tana Demo Secondary School', body: 'Semester 1 courses are open', link: '#my/family/school', at: _now.subtract(const Duration(days: 1))),
      AppNotice(id: 'p3', title: 'Welcome to Supademy', body: 'Log in to see your own notifications.', read: true, at: _now.subtract(const Duration(days: 5))),
    ];
  }
  final DateTime _now;
  late List<AppNotice> _items, _family;
  @override
  bool get isDemo => true;
  @override
  Future<List<AppNotice>> load(Profile who) async => List.of(who.role == 'parent' ? _family : _items);
  @override
  Future<void> markRead(Profile who, [List<String>? ids]) async {
    List<AppNotice> read(List<AppNotice> all) => [for (final n in all) (ids == null || ids.isEmpty || ids.contains(n.id)) ? n.asRead() : n];
    if (who.role == 'parent') {
      _family = read(_family);
    } else {
      _items = read(_items);
    }
  }
}

/// Competitions: the public list, my entries and prizes, and the three ways in. Answers and keys never come here: taking a quiz stays on the website.
abstract class CompeteSource {
  bool get isDemo;
  Future<List<Competition>> list();
  Future<List<CompAward>> awards();
  Future<CompBoard> board(String id);
  /// My team in this competition, or null when I am in none.
  Future<CompTeam?> myTeam(String id);
  /// Starts my quiz, or finds it already started: when the clock began. The database refuses with its own reason.
  Future<DateTime> startQuiz(String id);
  /// The questions in my own order, without the answers.
  Future<List<ExamQuestion>> quizQuestions(String id);
  /// Hands in {question id: chosen option}; the database marks it.
  Future<QuizResult> submitQuiz(String id, Map<String, int> answers);
  Future<List<Certificate>> certificates();
  /// The rest of a competition's page: rules, prizes, how it is judged, its lab.
  Future<CompInfo> info(String id);
  /// What I have sent in, or null when I am not in it.
  Future<CompEntry?> entry(String id);
  /// The number I got in the lab. The database keeps the target secret, marks the try, and counts the best one.
  Future<LabTry> submitLab(String id, num value, String note);
  /// Hands in a project once: a link to it, and a word to the judges.
  Future<void> submitProject(String id, String link, String note);
  /// The clubs I may compete for; [allowed] is false while the club's school has not switched competitions on.
  Future<List<({String id, String name, bool allowed})>> clubs();
  Future<void> enter(String id, [CompSide side = const CompSide.self()]);
  /// Leaves a competition I have not started; the database refuses once I have.
  Future<void> leave(String id);
  Future<void> makeTeam(String id, String name, [CompSide side = const CompSide.self()]);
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

  @override
  Future<CompBoard> board(String id) async {
    final r = await _c.rpc('competition_boards', params: {'p_comp': id});
    return CompBoard.fromJson((r as Map).cast<String, dynamic>());
  }

  @override
  Future<DateTime> startQuiz(String id) async {
    try {
      final r = await _c.rpc('start_competition', params: {'p_comp': id});
      return DateTime.tryParse('$r')?.toLocal() ?? DateTime.now();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<List<ExamQuestion>> quizQuestions(String id) async {
    final r = await _c.rpc('competition_my_questions', params: {'p_comp': id});
    return [
      for (final q in (r as List? ?? const []))
        ExamQuestion(id: '${(q as Map)['id']}', text: '${q['prompt'] ?? ''}', options: [for (final o in (q['options'] as List? ?? const [])) '$o'], points: (q['points'] as num?)?.toInt() ?? 1),
    ];
  }

  @override
  Future<QuizResult> submitQuiz(String id, Map<String, int> answers) async {
    try {
      // the website sends the choices as text; the database reads them the same either way
      final r = await _c.rpc('submit_competition', params: {'p_comp': id, 'p_answers': {for (final e in answers.entries) e.key: '${e.value}'}});
      final m = (r as Map).cast<String, dynamic>();
      return QuizResult(score: (m['score'] as num?) ?? 0, max: (m['max_score'] as num?) ?? 0, rank: (m['rank'] as num?)?.toInt() ?? 0);
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<CompTeam?> myTeam(String id) async {
    final r = await _c.rpc('my_competition_team', params: {'p_comp': id});
    return r == null ? null : CompTeam.fromJson((r as Map).cast<String, dynamic>());
  }

  @override
  Future<List<Certificate>> certificates() async {
    final me = _c.auth.currentUser?.id;
    if (me == null) return const [];
    // teachers and school admins may also read their students' certificates, so ask for one's own only
    final rows = await _c.from('certificates').select('code,subject_id,level,issued_at,title,place,team').eq('user_id', me).order('issued_at', ascending: false).limit(50) as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) Certificate.fromJson(r)];
  }

  Future<void> _call(String fn, Map<String, dynamic> p) async {
    try {
      await _c.rpc(fn, params: p);
    } catch (e) {
      throw ActionFailure(_plain(e));
    }
  }

  @override
  Future<CompInfo> info(String id) async {
    final r = await _c.rpc('competition_public', params: {'p_comp': id});
    if (r is Map) return CompInfo.fromJson(r.cast<String, dynamic>());
    // a school's own competition has no public page: its people read its row
    final row = await _c.from('competitions').select('details,eligibility,kind,lab_id,lab_goal,lab_unit,lab_tries').eq('id', id).maybeSingle();
    return CompInfo.fromJson(row ?? const {});
  }

  @override
  Future<CompEntry?> entry(String id) async {
    final me = _c.auth.currentUser?.id;
    if (me == null) return null;
    final row = await _c.from('competition_entries').select('status,score,max_score,feedback,link,note,answers').eq('competition_id', id).eq('user_id', me).maybeSingle();
    return row == null ? null : CompEntry.fromJson(row);
  }

  @override
  Future<LabTry> submitLab(String id, num value, String note) async {
    try {
      final r = await _c.rpc('submit_lab_result', params: {'p_comp': id, 'p_value': value, 'p_note': note});
      final m = (r as Map).cast<String, dynamic>();
      return LabTry(score: (m['score'] as num?) ?? 0, best: (m['best'] as num?) ?? 0, hit: m['hit'] == true, left: (m['tries_left'] as num?)?.toInt() ?? 0);
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> submitProject(String id, String link, String note) => _call('submit_competition', {'p_comp': id, 'p_answers': <String, String>{}, 'p_link': link, 'p_note': note});

  @override
  Future<List<({String id, String name, bool allowed})>> clubs() async {
    final r = await _c.rpc('my_competition_clubs');
    return [for (final x in (r as List? ?? const [])) (id: '${(x as Map)['id']}', name: '${x['name'] ?? ''}', allowed: x['allowed'] != false)];
  }

  @override
  Future<void> enter(String id, [CompSide side = const CompSide.self()]) => _call('enter_competition', {'p_comp': id, 'p_for': side.who, 'p_club': side.club});
  @override
  Future<void> leave(String id) => _call('leave_competition', {'p_comp': id});
  @override
  Future<void> makeTeam(String id, String name, [CompSide side = const CompSide.self()]) => _call('make_competition_team', {'p_comp': id, 'p_name': name, 'p_for': side.who, 'p_club': side.club});
  @override
  Future<void> joinTeam(String code) => _call('join_competition_team', {'p_code': code});
}

class DemoCompete implements CompeteSource {
  DemoCompete([DateTime? now]) : _now = now ?? DateTime.now() {
    DateTime d(int days) => _now.add(Duration(days: days));
    _all = [
      Competition(id: 'demo-cup-2026', title: 'Demo Supademy Schools Cup 2026', subject: 'Mixed STEM', kind: 'quiz', prize: 'Certificates', summary: 'A sample cup for trying the app. It is labelled as a demo.', startsAt: d(-3), endsAt: d(12), entrants: 41, minutes: 30),
      Competition(id: 'demo-lab-round', title: 'Demo Physics Lab Round', subject: 'Physics', kind: 'lab', prize: 'Certificates', summary: 'Swing a pendulum for 2.0 seconds and send in your result.', startsAt: d(-1), endsAt: d(6), entrants: 12, teamMax: 3, forSchools: true),
      Competition(id: 'demo-build-day', title: 'Demo Build Day', subject: 'Engineering', kind: 'project', prize: 'Certificates', summary: 'Build something useful from what you have at home, and show it.', startsAt: d(-2), endsAt: d(9), entrants: 7),
      Competition(id: 'demo-chem-sprint', title: 'Demo Chemistry Sprint', subject: 'Chemistry', prize: 'Certificates', summary: 'A short quiz that opens next week.', startsAt: d(5), endsAt: d(9), entrants: 0, minutes: 20),
      Competition(id: 'demo-maths-open', title: 'Demo Maths Open 2025', subject: 'Mathematics', prize: 'Certificates', summary: 'Last year\'s open round.', startsAt: d(-90), endsAt: d(-80), entrants: 120, mine: 'submitted'),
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
  @override
  Future<CompBoard> board(String id) async {
    if (id == 'demo-chem-sprint') return const CompBoard();
    return const CompBoard(
      people: [
        BoardRow(rank: 1, name: 'Hanna T.', sub: 'Entoto Demo Academy', score: 48, maxScore: 50),
        BoardRow(rank: 2, name: 'Liya T.', sub: 'Tana Demo Secondary School', score: 45, maxScore: 50, isMe: true),
        BoardRow(rank: 3, name: 'Natnael B.', sub: 'Tana Demo Secondary School', score: 44, maxScore: 50),
        BoardRow(rank: 4, name: 'Bethel A.', sub: 'Entoto Demo Academy', score: 40, maxScore: 50),
      ],
      teams: [BoardRow(rank: 1, name: 'Pendulum Pals', sub: 'Tana Demo Secondary School', score: 9, maxScore: 10), BoardRow(rank: 2, name: 'Swing Kings', sub: 'Entoto Demo Academy', score: 8, maxScore: 10)],
      schools: [BoardRow(rank: 1, name: 'Tana Demo Secondary School', score: 134), BoardRow(rank: 2, name: 'Entoto Demo Academy', score: 128)],
    );
  }

  void _set(String id, String m) => _all = [for (final c in _all) c.id == id ? c.withMine(m) : c];
  /// The teams made or joined in this session, by competition: the team's name and whether I made it.
  final _teams = <String, ({String name, bool mine})>{};

  static const _quiz = [
    ExamQuestion(id: 'q1', text: 'A pendulum takes 2 seconds for one swing. How many swings in 10 seconds?', options: ['2', '5', '10', '20']),
    ExamQuestion(id: 'q2', text: 'What is 12 × 12?', options: ['124', '144', '154', '164']),
    ExamQuestion(id: 'q3', text: 'Which gas do green plants take in to make food?', options: ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Helium']),
  ];
  static const _right = {'q1': 1, 'q2': 1, 'q3': 2};
  final _started = <String, DateTime>{};

  @override
  Future<DateTime> startQuiz(String id) async {
    final c = _all.firstWhere((x) => x.id == id);
    if (!c.joined) throw const ActionFailure('Join the competition first');
    return _started.putIfAbsent(id, DateTime.now);
  }

  @override
  Future<List<ExamQuestion>> quizQuestions(String id) async => _quiz;

  @override
  Future<QuizResult> submitQuiz(String id, Map<String, int> answers) async {
    if (_all.firstWhere((x) => x.id == id).mine != 'joined') throw const ActionFailure('You have already handed in');
    final score = _quiz.where((q) => answers[q.id] == _right[q.id]).length;
    _set(id, 'submitted');
    return QuizResult(score: score, max: _quiz.length, rank: score == _quiz.length ? 1 : 3);
  }

  @override
  Future<CompTeam?> myTeam(String id) async {
    final t = _teams[id];
    if (t == null) return null;
    return CompTeam(name: t.name, code: 'TEAM42', max: 3, needsConfirming: true, members: [
      if (!t.mine) (name: 'Natnael B.', captain: true, me: false),
      (name: 'Liya T.', captain: t.mine, me: true),
    ]);
  }

  @override
  Future<List<Certificate>> certificates() async => [
        Certificate(code: 'BRS-DEMO-4F2A1C', subjectId: 'competition:demo-maths-open', title: 'Demo Maths Open 2025', place: 4, issuedAt: _now.subtract(const Duration(days: 75))),
        Certificate(code: 'BRS-PHYS-1-7C1D2E', subjectId: 'physics', level: 1, issuedAt: _now.subtract(const Duration(days: 20))),
      ];
  @override
  Future<CompInfo> info(String id) async => switch (id) {
        'demo-lab-round' => const CompInfo(
            rules: 'Set the lab up yourself. Your best try counts.', eligibility: 'Grades 9 to 12',
            prizes: [(place: 1, title: 'Gold certificate', more: ''), (place: 2, title: 'Silver certificate', more: '')],
            lab: CompLab(labId: 'pendulum-energy', goal: 'Set up the pendulum so that one full swing takes 2.0 seconds. Type the period you measure.', unit: 's')),
        'demo-build-day' => const CompInfo(
            rules: 'Your own work, from things you already have. Show it in a short video or photos.', eligibility: 'Every student',
            prizes: [(place: 1, title: 'Gold certificate', more: 'and a place on the wall of builds')],
            judged: [(name: 'It works', more: 'It does what you say it does.', points: 10), (name: 'Your idea', more: '', points: 10), (name: 'How you explain it', more: '', points: 5)]),
        _ => const CompInfo(rules: 'Answer by yourself. The clock starts when you open the questions.', eligibility: 'Every student', prizes: [(place: 1, title: 'Gold certificate', more: '')]),
      };
  final _entries = <String, CompEntry>{};
  @override
  Future<CompEntry?> entry(String id) async => _all.firstWhere((x) => x.id == id).joined ? _entries[id] ?? const CompEntry() : null;
  @override
  Future<LabTry> submitLab(String id, num value, String note) async {
    final was = _entries[id] ?? const CompEntry();
    if (!_all.firstWhere((x) => x.id == id).joined) throw const ActionFailure('Join the competition first');
    if (was.used >= 3) throw const ActionFailure('You have used all 3 tries');
    // the same marks as the database gives: full inside the tolerance, none at five times it
    const target = 2.0, slack = .05;
    final miss = ((value - target).abs() - slack).clamp(0, double.infinity), score = (1000 * (1 - miss / (4 * slack))).round().clamp(0, 1000) / 10;
    final best = [was.score ?? 0, score].reduce((a, b) => a > b ? a : b);
    _entries[id] = CompEntry(status: 'submitted', score: best, max: 100, note: note, used: was.used + 1);
    _set(id, 'submitted');
    return LabTry(score: score, best: best, hit: (value - target).abs() <= slack, left: 2 - was.used);
  }

  @override
  Future<void> submitProject(String id, String link, String note) async {
    if (_all.firstWhere((x) => x.id == id).mine != 'joined') throw const ActionFailure('You have already handed in');
    if (!RegExp(r'^https://\S{4,}$', caseSensitive: false).hasMatch(link.trim())) throw const ActionFailure('Add a link to your project (it starts with https://)');
    _entries[id] = CompEntry(status: 'submitted', link: link.trim(), note: note);
    _set(id, 'submitted');
  }

  @override
  Future<List<({String id, String name, bool allowed})>> clubs() async => const [(id: 'demo-club-robotics', name: 'Robotics club', allowed: true)];
  @override
  Future<void> enter(String id, [CompSide side = const CompSide.self()]) async {
    final c = _all.firstWhere((x) => x.id == id);
    if (c.isTeam) throw const ActionFailure('This competition is for teams: make a team, or join one with its code');
    if (!c.joined) _set(id, 'joined');
  }

  @override
  Future<void> leave(String id) async {
    final c = _all.firstWhere((x) => x.id == id);
    if (!c.joined) return;
    if (c.mine != 'joined' || _started.containsKey(id)) throw const ActionFailure('You have started, so you can no longer leave');
    _teams.remove(id);
    _all = [for (final x in _all) x.id == id ? x.left() : x];
  }

  @override
  Future<void> makeTeam(String id, String name, [CompSide side = const CompSide.self()]) async {
    final nm = name.trim();
    if (nm.length < 2 || nm.length > 40) throw const ActionFailure('Give the team a name of 2 to 40 letters');
    _teams[id] = (name: nm, mine: true);
    _set(id, 'joined');
  }

  @override
  Future<void> joinTeam(String code) async {
    final c = code.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (c != 'TEAM42') throw const ActionFailure('No team has this code');
    _teams['demo-lab-round'] = (name: 'Swing Kings', mine: false);
    _set('demo-lab-round', 'joined');
  }
}

// ------------------------------------------------------------------ tutor course fees

/// Fees still to pay for places in tutor courses: the student's own, or a linked parent's children's. The database decides who
/// owes what and who may say "paid" (`my_course_fees`, `start_course_payment`, `claim_manual_payment`); Supademy holds no money.
abstract class FeeSource {
  bool get isDemo;
  Future<List<CourseFee>> fees(Profile who);
  /// "I have paid the tutor": starts the payment when there is none yet, then tells the tutor.
  Future<void> paidTutor(CourseFee f);
  Future<void> cancel(CourseFee f);
}

class LiveFees implements FeeSource {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  @override
  Future<List<CourseFee>> fees(Profile who) async {
    try {
      final rows = await _c.rpc('my_course_fees') as List? ?? const [];
      return [for (final r in rows) CourseFee.fromJson((r as Map).cast<String, dynamic>())];
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];   // the database does not have the function yet
      rethrow;
    }
  }

  @override
  Future<void> paidTutor(CourseFee f) async {
    try {
      var id = f.manualWaiting ? f.paymentId : '';
      if (id.isEmpty) {
        final r = await _c.rpc('start_course_payment', params: {'p_course': f.courseId, 'p_student': f.mine ? null : f.studentId, 'p_provider': 'manual'});
        id = '${(r as Map)['id'] ?? ''}';
      }
      await _c.rpc('claim_manual_payment', params: {'p_payment': id});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> cancel(CourseFee f) async {
    try {
      await _c.rpc('cancel_course_payment', params: {'p_payment': f.paymentId});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Labelled sample fees, kept in memory only: one for a student, one for a parent's child.
class DemoFees implements FeeSource {
  final _student = <CourseFee>[
    const CourseFee(courseId: 'demo-c-chem', studentId: 'demo', title: 'Demo: Chemistry you can see', mine: true, amountMinor: 45000, howToPay: 'Telebirr 09xx xxx xxx (demo, send nothing)'),
  ];
  final _parent = <CourseFee>[
    const CourseFee(courseId: 'demo-c-py', studentId: 'k2', title: 'Demo: Python from zero', student: 'Yared A.', amountMinor: 50000, howToPay: 'Telebirr 09xx xxx xxx (demo, send nothing)'),
  ];

  List<CourseFee> _of(Profile who) => who.role == 'parent' ? _parent : who.role == 'student' ? _student : <CourseFee>[];

  void _change(CourseFee f, CourseFee Function(CourseFee) to) {
    for (final list in [_student, _parent]) {
      final i = list.indexWhere((x) => x.courseId == f.courseId && x.studentId == f.studentId);
      if (i >= 0) list[i] = to(list[i]);
    }
  }

  @override
  bool get isDemo => true;
  @override
  Future<List<CourseFee>> fees(Profile who) async => List.of(_of(who));
  @override
  Future<void> paidTutor(CourseFee f) async => _change(f, (x) => x.copyWith(paymentId: 'demo-fee', payStatus: 'pending', payProvider: 'manual', claimed: true));
  @override
  Future<void> cancel(CourseFee f) async => _change(f, (x) => x.copyWith(paymentId: '', payStatus: '', payProvider: '', claimed: false));
}

// ------------------------------------------------------------------ family (parents)

/// A parent's view of their children. The database decides who may see which child (`my_family`, `child_overview`, `report_card` all check the link).
abstract class FamilySource {
  bool get isDemo;
  Future<List<Child>> children();
  Future<ChildOverview> overview(Child c);
  Future<ReportCardData?> reportCard(Child c, String termId);
  /// Links a child with a family code the child (or their school) made. Returns the child's name.
  Future<String> link(String code);
  /// The children's schools' notices and events; null while the database cannot answer yet.
  Future<FamilySchool?> school();
  /// Says that these notices have been on this parent's screen.
  Future<void> seenNotices(List<String> ids);
  /// What was paid for tutor course places: by me, or for a child of mine. Read only; paying is on the website.
  Future<List<Payment>> payments();
}

class LiveFamily implements FamilySource {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  Future<List<Payment>> payments() async {
    final rows = await _c.rpc('my_payments') as List? ?? const [];
    return [for (final r in rows) Payment.fromRow((r as Map).cast<String, dynamic>())];
  }

  @override
  bool get isDemo => false;

  @override
  Future<List<Child>> children() async {
    final r = await _c.rpc('my_family');
    final list = (r as Map?)?['children'] as List? ?? const [];
    return [for (final x in list) Child.fromJson((x as Map).cast<String, dynamic>())];
  }

  @override
  Future<ChildOverview> overview(Child c) async {
    final r = await _c.rpc('child_overview', params: {'p_student': c.id});
    return ChildOverview.fromJson((r as Map).cast<String, dynamic>());
  }

  @override
  Future<ReportCardData?> reportCard(Child c, String termId) async {
    final r = await _c.rpc('report_card', params: {'p_user': c.id, 'p_term': termId});
    return r == null ? null : ReportCardData.fromJson((r as Map).cast<String, dynamic>());
  }

  @override
  Future<String> link(String code) async {
    try {
      final r = await _c.rpc('use_family_code', params: {'p_code': code.trim()});
      return '${(r as Map)['full_name'] ?? ''}';
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> seenNotices(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await _c.rpc('mark_notices_read', params: {'p_ids': ids.take(50).toList()});
    } catch (_) {} // a read mark is never worth an error on screen
  }

  @override
  Future<FamilySchool?> school() async {
    try {
      final r = await _c.rpc('family_school', params: {'p_limit': 10});
      return FamilySchool.fromJson((r as Map).cast<String, dynamic>());
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return null;   // the database does not have the function yet
      rethrow;
    }
  }
}

/// Labelled sample data, kept in memory only, for the app when it is not connected.
class DemoFamily implements FamilySource {
  DemoFamily([DateTime? now]) : _now = now ?? DateTime.now();
  final DateTime _now;
  final List<Child> _kids = [
    const Child(id: 'k1', name: 'Liya Tesfaye', grade: '11', school: 'Tana Demo Secondary School', section: '11A'),
    const Child(id: 'k2', name: 'Yared Alemu', grade: '9', school: 'Tana Demo Secondary School', section: '9A'),
  ];
  @override
  Future<List<Payment>> payments() async => [
        Payment(id: 'p1', course: 'Demo: Exam-ready algebra', student: 'Liya T.', amountMinor: 60000, way: 'manual', status: 'paid', at: DateTime.now().subtract(const Duration(days: 6))),
        Payment(id: 'p2', course: 'Demo: Chemistry you can see', student: 'Natnael K.', amountMinor: 45000, way: 'manual', status: 'pending', at: DateTime.now().subtract(const Duration(days: 1))),
      ];

  @override
  bool get isDemo => true;
  @override
  Future<List<Child>> children() async => List.of(_kids);

  final seen = <String>[];

  @override
  Future<void> seenNotices(List<String> ids) async => seen.addAll(ids);

  @override
  Future<FamilySchool?> school() async {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).add(Duration(days: days));
    return FamilySchool(
      schools: const [(id: 'demo-school', name: 'Tana Demo Secondary School', children: 'Liya, Yared')],
      notices: [
        SchoolNotice(id: 'sn1', title: 'Semester 1 courses are open', body: 'Every course has its syllabus and first assignment online. Read the syllabus before the first class.', date: d(-1), schoolId: 'demo-school'),
        SchoolNotice(id: 'sn2', title: 'Parents day next week', body: 'Come and meet the homeroom teachers.', date: d(-4), schoolId: 'demo-school'),
      ],
      events: [
        SchoolEvent(id: 'se1', title: 'Science fair', kind: 'event', startsOn: d(14), details: 'Families are welcome from 14:00.'),
        SchoolEvent(id: 'se2', title: 'Mid-term exams', kind: 'exam', startsOn: d(24), endsOn: d(28)),
      ],
    );
  }

  @override
  Future<ChildOverview> overview(Child c) async {
    DateTime d(int days) => DateTime(_now.year, _now.month, _now.day).subtract(Duration(days: days));
    final liya = c.id == 'k1';
    return ChildOverview(
      attendance: liya ? const AttendanceSummary(present: 19, late: 1, absent: 1, excused: 1) : const AttendanceSummary(present: 15, late: 3, absent: 4, excused: 0),
      absences: liya
          ? [AttendanceDay(day: d(4), status: 'absent', note: 'Sick'), AttendanceDay(day: d(12), status: 'excused', note: 'Clinic visit'), AttendanceDay(day: d(15), status: 'late')]
          : [AttendanceDay(day: d(2), status: 'absent'), AttendanceDay(day: d(3), status: 'absent'), AttendanceDay(day: d(9), status: 'late', note: 'Bus was late')],
      reports: liya
          ? [ReportTerm(termId: 't2', name: 'Term 2', publishedAt: _now.subtract(const Duration(days: 3))), ReportTerm(termId: 't1', name: 'Term 1', publishedAt: _now.subtract(const Duration(days: 100)))]
          : const [],
      classes: liya
          ? const [ChildClass(name: 'Physics: motion, forces and energy', percent: 88), ChildClass(name: 'Mathematics: algebra', percent: 76), ChildClass(name: 'Chemistry')]
          : const [ChildClass(name: 'Mathematics: number and shape', percent: 54), ChildClass(name: 'General science', percent: 63)],
      exams: liya
          ? [ChildExam(title: 'Mid-term mathematics', percent: 81, passed: true, at: d(20)), ChildExam(title: 'Physics unit test', percent: 92, passed: true, at: d(34))]
          : [ChildExam(title: 'Science quiz', percent: 41, passed: false, at: d(10))],
      labs: liya ? 14 : 5,
      certificates: liya ? 2 : 0,
    );
  }

  @override
  Future<ReportCardData?> reportCard(Child c, String termId) async => ReportCardData(
        student: c.name, grade: c.grade, section: c.section, school: c.school, term: termId == 't2' ? 'Term 2' : 'Term 1',
        subjects: const [
          ReportSubject(name: 'Physics: motion, forces and energy', teacher: 'Dr. Bekele', percent: 88, marked: 4, total: 4),
          ReportSubject(name: 'Mathematics: algebra', teacher: 'Ms. Almaz', percent: 76, marked: 3, total: 4),
          ReportSubject(name: 'Chemistry', teacher: 'Mr. Dawit', percent: null, marked: 0, total: 2),
        ],
        present: 52, late: 3, absent: 2, excused: 1,
        homeroom: 'Works carefully and helps classmates.', principal: 'A strong term. Keep it up.');

  @override
  Future<String> link(String code) async {
    if (code.trim().toUpperCase() != 'FAM123') throw const ActionFailure('That family code is not right, or it was already used. Ask for a new one.');
    if (_kids.any((k) => k.id == 'k3')) return _kids.firstWhere((k) => k.id == 'k3').name;
    _kids.add(const Child(id: 'k3', name: 'Hana Bekele', grade: '7', school: 'Entoto Demo Academy', section: '7A'));
    return 'Hana Bekele';
  }
}

// ------------------------------------------------------------------ teacher dashboard

/// A teacher's own classes and marking. Row-level security decides what a teacher can read and mark; the app only asks.
abstract class TeacherSource {
  /// The picture at a path from [ToMark.files].
  Future<Uint8List> photo(String path);
  bool get isDemo;
  Future<TeacherData> load();
  /// Saves a mark (0 up to the work's points) and a comment.
  Future<void> mark(ToMark work, int grade, String feedback);
  /// Answers a question asked under one of my lectures; the database checks I teach the course, and tells the student.
  Future<void> answerQuestion(String id, String answer);
  /// Confirms a school or club team and makes me its coach; the database checks who may.
  Future<void> confirmTeam(String teamId);
  /// The marking list and the entries (without names) of a competition I judge.
  Future<(List<Criterion>, List<JudgeEntry>)> judgeQueue(String compId);
  /// Saves my marks, {criterion id: points}; the database checks them and averages the judges.
  Future<void> judge(String entryId, Map<String, num> scores, String feedback);
  /// The sections of the teacher's school, their own homeroom first. Empty for a teacher without a school.
  Future<List<RollSection>> sections(Profile me);
  /// The students of one section, by name, with what the register already says for [day] (yyyy-mm-dd).
  Future<List<RollEntry>> roll(String sectionId, String day);
  /// Saves the register through the database's function, which checks who may and which days; returns how many were saved.
  Future<int> saveRoll(String sectionId, String day, List<RollEntry> rows);
  /// What the server's register holds right now for [day]: each marked student's status and note. Never a copy saved on the
  /// phone. Throws [NoNetwork].
  Future<Map<String, (String, String)>> registerNow(String sectionId, String day);
  /// For each section whose register is taken on [day]: how many are present, late, absent and excused.
  Future<Map<String, Map<String, int>>> dayCounts(List<String> sectionIds, String day);
}

class LiveTeacher implements TeacherSource {
  @override
  Future<Uint8List> photo(String path) => Supabase.instance.client.storage.from('hand-ins').download(path);

  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  List<Map<String, dynamic>> _rows(Object? r) => [for (final x in (r as List? ?? const [])) (x as Map).cast<String, dynamic>()];

  @override
  Future<TeacherData> load() async {
    final classes = _rows(await _c.from('classes').select('id,name,subject_id,grade,code').eq('archived', false).order('created_at', ascending: false));
    final members = classes.isEmpty ? <Map<String, dynamic>>[] : _rows(await _c.from('class_members').select('class_id,role').inFilter('class_id', [for (final c in classes) c['id']]));
    List<Map<String, dynamic>> subs;
    try {
      subs = _rows(await _c.rpc('my_ungraded', params: {'p_limit': 40}));   // from my own courses only
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;   // a database without this update
      subs = _rows(await _c.from('submissions').select('*').isFilter('grade', null).order('submitted_at', ascending: false).limit(40));
    }
    final asg = subs.isEmpty ? <Map<String, dynamic>>[] : _rows(await _c.from('assignments').select('id,title,points').inFilter('id', {for (final s in subs) s['assignment_id']}.toList()));
    Map<String, dynamic> names = {};
    try {
      final p = subs.isEmpty ? <Map<String, dynamic>>[] : _rows(await _c.from('profiles').select('id,full_name').inFilter('id', {for (final s in subs) s['user_id']}.toList()));
      names = {for (final x in p) '${x['id']}': x['full_name']};
    } catch (_) {/* the names are a nicety; marking still works without them */}
    final exams = _rows(await _c.from('exams').select('id,title,published'));
    final attempts = _rows(await _c.from('attempts').select('exam_id,percent,passed,submitted_at').order('submitted_at', ascending: false).limit(100));
    var teams = <TeamToConfirm>[];
    try {
      teams = [for (final r in _rows(await _c.rpc('competition_teams_to_confirm'))) if (r['confirmed'] != true) TeamToConfirm.fromRow(r)];
    } catch (_) {/* a database without the competitions has none */}
    var judging = <JudgingComp>[];
    try {
      judging = [for (final r in _rows(await _c.rpc('my_judging'))) if (r['results_at'] == null) JudgingComp(id: '${r['id']}', title: '${r['title'] ?? ''}')];
    } catch (_) {}
    var questions = <LectureQuestion>[];
    try {
      questions = await _questions();
    } catch (_) {/* a database without this update: the list is simply not shown */}
    return TeacherData(
      teams: teams,
      questions: questions,
      judging: judging,
      classes: [
        for (final c in classes)
          TeachClass(
            id: '${c['id']}', name: '${c['name'] ?? ''}', subject: '${c['subject_id'] ?? ''}', grade: '${c['grade'] ?? ''}', code: '${c['code'] ?? ''}',
            students: members.where((m) => m['class_id'] == c['id'] && m['role'] == 'student').length),
      ],
      toMark: [
        for (final s in subs)
          ToMark(
            id: '${s['id']}',
            title: '${asg.firstWhere((a) => a['id'] == s['assignment_id'], orElse: () => const {'title': ''})['title']}',
            points: (asg.firstWhere((a) => a['id'] == s['assignment_id'], orElse: () => const {'points': 10})['points'] as num?)?.toInt() ?? 10,
            student: '${names['${s['user_id']}'] ?? ''}',
            answer: '${s['answer'] ?? ''}',
            files: photoPaths(s['files']),
            submittedAt: DateTime.tryParse('${s['submitted_at'] ?? ''}')),
      ],
      publishedExams: exams.where((e) => e['published'] == true).length,
      attempts: attempts.length,
      recent: [
        for (final a in attempts.take(6))
          ExamAttemptRow(
            exam: '${exams.firstWhere((e) => e['id'] == a['exam_id'], orElse: () => const {'title': ''})['title']}',
            percent: (a['percent'] as num?)?.round() ?? 0, passed: a['passed'] == true, at: DateTime.tryParse('${a['submitted_at'] ?? ''}')),
      ],
    );
  }

  /// Unanswered questions under the lectures of the courses I teach, the oldest first.
  Future<List<LectureQuestion>> _questions() async {
    final mine = [for (final x in (await _c.rpc('my_staff_course_ids') as List? ?? const [])) '$x'].take(100).toList();
    if (mine.isEmpty) return const [];
    final qs = _rows(await _c.from('lecture_questions').select('id,lesson_id,author_id,body,created_at').inFilter('course_id', mine).eq('answer', '').eq('hidden', false)
        .order('created_at', ascending: true).limit(30));
    if (qs.isEmpty) return const [];
    final lessons = _rows(await _c.from('lessons').select('id,title').inFilter('id', {for (final q in qs) q['lesson_id']}.toList()));
    final titles = {for (final l in lessons) '${l['id']}': '${l['title'] ?? ''}'};
    var names = <String, String>{};
    try {
      final p = _rows(await _c.from('profiles').select('id,full_name').inFilter('id', {for (final q in qs) q['author_id']}.toList()));
      names = {for (final x in p) '${x['id']}': '${x['full_name'] ?? ''}'};
    } catch (_) {/* the questions can be answered without the names */}
    return [
      for (final q in qs)
        LectureQuestion(id: '${q['id']}', body: '${q['body'] ?? ''}', lesson: titles['${q['lesson_id']}'] ?? '', student: names['${q['author_id']}'] ?? '',
            askedAt: DateTime.tryParse('${q['created_at'] ?? ''}')),
    ];
  }

  @override
  Future<void> answerQuestion(String id, String answer) async {
    final text = answer.trim();
    try {
      // the row is read back: a refusal by the database's rules changes nothing and says nothing
      final r = await _c.from('lecture_questions').update({'answer': text.length > 4000 ? text.substring(0, 4000) : text}).eq('id', id).select('id');
      if ((r as List).isEmpty) throw const ActionFailure('That question is not there any more');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<(List<Criterion>, List<JudgeEntry>)> judgeQueue(String compId) async {
    final rubric = _rows(await _c.from('competition_criteria').select('id,name,details,points').eq('competition_id', compId).order('position', ascending: true));
    final entries = _rows(await _c.rpc('competition_judge_queue', params: {'p_comp': compId}));
    return ([for (final r in rubric) Criterion.fromRow(r)], [for (final r in entries) JudgeEntry.fromRow(r)]);
  }

  @override
  Future<void> judge(String entryId, Map<String, num> scores, String feedback) async {
    try {
      await _c.rpc('judge_competition_rubric', params: {'p_entry': entryId, 'p_scores': scores, 'p_feedback': feedback});
    } catch (e) {
      throw ActionFailure(_plain(e));
    }
  }

  @override
  Future<void> confirmTeam(String teamId) async {
    try {
      await _c.rpc('confirm_competition_team', params: {'p_team': teamId, 'p_coach': null});
    } catch (e) {
      throw ActionFailure(_plain(e));
    }
  }

  @override
  Future<void> mark(ToMark work, int grade, String feedback) async {
    try {
      await _c.from('submissions').update({'grade': grade, 'feedback': feedback.trim()}).eq('id', work.id);
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<List<RollSection>> sections(Profile me) async {
    if (me.schoolId.isEmpty) return const [];
    final rows = _rows(await _c.from('school_sections').select('id,name,grade,homeroom_teacher').eq('school_id', me.schoolId).eq('archived', false).order('grade', ascending: true).order('name', ascending: true).limit(200));
    final all = [for (final r in rows) RollSection(id: '${r['id']}', name: '${r['name'] ?? ''}', grade: '${r['grade'] ?? ''}', mine: '${r['homeroom_teacher']}' == me.id)];
    return [...all.where((s) => s.mine), ...all.where((s) => !s.mine)];
  }

  @override
  Future<List<RollEntry>> roll(String sectionId, String day) async {
    final members = _rows(await _c.from('section_members').select('user_id').eq('section_id', sectionId).limit(300));
    if (members.isEmpty) return const [];
    final ids = [for (final m in members) '${m['user_id']}'];
    final people = _rows(await _c.from('profiles').select('id,full_name').inFilter('id', ids));
    final names = {for (final p in people) '${p['id']}': '${p['full_name'] ?? ''}'};
    // Without a network the class list still opens (from the copy on the phone), with the marks left unchecked.
    Map<String, Map<String, dynamic>>? said;
    try {
      final taken = _rows(await _c.from('attendance').select('user_id,status,note').eq('section_id', sectionId).eq('day', day).retry(count: 1));
      said = {for (final t in taken) '${t['user_id']}': t};
    } catch (e) {
      if (!isNetworkProblem(e)) rethrow;
    }
    final out = [
      for (final id in ids)
        if (names.containsKey(id))
          RollEntry(userId: id, name: names[id]!, status: '${said?[id]?['status'] ?? ''}', note: '${said?[id]?['note'] ?? ''}', unchecked: said == null),
    ];
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  @override
  Future<int> saveRoll(String sectionId, String day, List<RollEntry> rows) => _asked(() async {
        final n = await _c.rpc('save_attendance', params: {
          'p_section': sectionId,
          'p_day': day,
          'p_rows': [for (final r in rows) {'user_id': r.userId, 'status': r.status.isEmpty ? 'present' : r.status, 'note': r.note}],
        }).retry(enabled: false, requestTimeout: _patience);
        return (n as num?)?.toInt() ?? 0;
      });

  @override
  Future<Map<String, (String, String)>> registerNow(String sectionId, String day) => _asked(() => fromServer(() async {
        final rows = await _c.from('attendance').select('user_id,status,note').eq('section_id', sectionId).eq('day', day).limit(300)
            .retry(enabled: false, requestTimeout: _patience);
        return {for (final r in rows) '${r['user_id']}': ('${r['status'] ?? ''}', '${r['note'] ?? ''}')};
      }));

  @override
  Future<Map<String, Map<String, int>>> dayCounts(List<String> sectionIds, String day) async {
    // the database sends at most 1,000 rows at a time, and a school can have more pupils than that
    final out = <String, Map<String, int>>{};
    for (var from = 0; sectionIds.isNotEmpty && from < 20000; from += 1000) {
      final rows = _rows(await _c.from('attendance').select('section_id,status').inFilter('section_id', sectionIds).eq('day', day).order('section_id', ascending: true).order('user_id', ascending: true).range(from, from + 999));
      for (final r in rows) {
        final c = out.putIfAbsent('${r['section_id']}', () => <String, int>{});
        c['${r['status']}'] = (c['${r['status']}'] ?? 0) + 1;
      }
      if (rows.length < 1000) break;
    }
    return out;
  }
}

/// Labelled sample data, kept in memory only.
class DemoTeacher implements TeacherSource {
  @override
  Future<Uint8List> photo(String path) async => DemoSchoolWork.demoPhotos[path] ?? (throw const ActionFailure('photoGone'));

  DemoTeacher([DateTime? now]) : _now = now ?? DateTime.now() {
    // one section has been taken today, so the reports have something to show
    _register['sec11b|${_now.toUtc().toIso8601String().substring(0, 10)}'] = {'u5': ('present', ''), 'u6': ('absent', '')};
    _todo = [
      ToMark(id: 's1', title: 'Problem set 1: describing motion', points: 20, student: 'Natnael K.', answer: 'Q1: 12 m/s east. Q2: 4 m/s². Working shown on the sheet.', submittedAt: _now.subtract(const Duration(hours: 5))),
      ToMark(id: 's2', title: 'Quadratics worksheet', points: 10, student: 'Ruth M.', answer: 'I factorised each one and checked by expanding.', submittedAt: _now.subtract(const Duration(days: 1))),
      ToMark(id: 's3', title: 'Lab report: force and acceleration', points: 30, student: 'Liya T.', answer: 'Aim: to find how force changes acceleration. Method: trolley with masses...', submittedAt: _now.subtract(const Duration(days: 2))),
    ];
  }
  final DateTime _now;
  late List<ToMark> _todo;
  @override
  bool get isDemo => true;

  late final List<LectureQuestion> _questions = [
    LectureQuestion(id: 'q1', lesson: 'Describing motion', student: 'Liya T.', body: 'Why is the average velocity zero after one full lap?', askedAt: _now.subtract(const Duration(hours: 3))),
    LectureQuestion(id: 'q2', lesson: 'Quadratic equations', student: 'Natnael K.', body: 'When is the formula better than factorising?', askedAt: _now.subtract(const Duration(days: 1))),
  ];

  @override
  Future<void> answerQuestion(String id, String answer) async => _questions.removeWhere((q) => q.id == id);

  @override
  Future<TeacherData> load() async => TeacherData(
        teams: _teams,
        questions: List.of(_questions),
        judging: const [JudgingComp(id: 'demo-judging', title: 'Demo Physics Lab Round')],
        classes: [
          for (final c in sampleClassesMade()) TeachClass(id: c.id, name: c.name, subject: c.subject, grade: c.grade.replaceAll('Grade ', ''), code: c.code),
          const TeachClass(id: 'c1', name: 'Grade 11 physics lab group', subject: 'physics', grade: '11', code: 'PHYS11', students: 28),
          const TeachClass(id: 'c2', name: 'Grade 11 mathematics', subject: 'mathematics', grade: '11', code: 'MATH11', students: 31),
        ],
        toMark: List.of(_todo),
        publishedExams: 3,
        attempts: 54,
        recent: [
          ExamAttemptRow(exam: 'Mid-term mathematics', percent: 81, passed: true, at: _now.subtract(const Duration(hours: 20))),
          ExamAttemptRow(exam: 'Physics unit test', percent: 44, passed: false, at: _now.subtract(const Duration(days: 2))),
        ],
      );

  /// A sample team waiting for a coach.
  var _teams = const [TeamToConfirm(id: 'demo-team-1', competition: 'Demo Physics Lab Round', team: 'Pendulum Pals', forName: 'Tana Demo Secondary School', members: ['Liya T.', 'Natnael B.'], min: 2, max: 3)];

  @override
  Future<void> confirmTeam(String teamId) async => _teams = [for (final t in _teams) if (t.id != teamId) t];

  final _judged = <String, num>{'d2': 16};

  @override
  Future<(List<Criterion>, List<JudgeEntry>)> judgeQueue(String compId) async => (
        const [Criterion(id: 'c1', name: 'Method', details: 'Is it clear how it was done?', points: 10), Criterion(id: 'c2', name: 'Explaining it', points: 10)],
        [
          JudgeEntry(id: 'd1', ref: 'E-4F2A1', note: 'We timed ten swings for three lengths of string and drew a graph.', link: 'https://example.org/pendulum', myTotal: _judged['d1']),
          JudgeEntry(id: 'd2', ref: 'E-9C07B', note: 'Our ramp and a phone timer.', team: true, myTotal: _judged['d2']),
        ],
      );

  @override
  Future<void> judge(String entryId, Map<String, num> scores, String feedback) async => _judged[entryId] = scores.values.fold<num>(0, (a, b) => a + b);

  @override
  Future<void> mark(ToMark work, int grade, String feedback) async {
    if (grade < 0 || grade > work.points) throw ActionFailure('Marks must be between 0 and ${work.points}.');
    _todo = [for (final t in _todo) if (t.id != work.id) t];
  }

  static const _sections = [RollSection(id: 'sec11a', name: '11A', grade: '11', mine: true), RollSection(id: 'sec11b', name: '11B', grade: '11')];
  static const _students = {
    'sec11a': [('u1', 'Dawit Haile'), ('u2', 'Liya Tesfaye'), ('u3', 'Meklit Assefa'), ('u4', 'Natnael Kebede')],
    'sec11b': [('u5', 'Ruth Mekonnen'), ('u6', 'Yonas Bekele')],
  };
  /// What has been saved: section and day to each student's mark and note.
  final Map<String, Map<String, (String, String)>> _register = {};
  /// For trying "send later" on sample data: pretend there is no network, or that some students have left their class.
  bool offline = false;
  final gone = <String>{};

  @override
  Future<List<RollSection>> sections(Profile me) async => _sections;

  @override
  Future<List<RollEntry>> roll(String sectionId, String day) async {
    final said = offline ? const <String, (String, String)>{} : _register['$sectionId|$day'] ?? const <String, (String, String)>{};
    return [
      for (final (id, name) in _students[sectionId] ?? const <(String, String)>[])
        RollEntry(userId: id, name: name, status: said[id]?.$1 ?? '', note: said[id]?.$2 ?? '', unchecked: offline)
    ];
  }

  @override
  Future<Map<String, (String, String)>> registerNow(String sectionId, String day) async {
    if (offline) throw const NoNetwork();
    return {...?_register['$sectionId|$day']};
  }

  @override
  Future<int> saveRoll(String sectionId, String day, List<RollEntry> rows) async {
    if (offline) throw const NoNetwork();
    final d = DateTime.tryParse(day), today = DateTime.now().toUtc();
    final t = DateTime(today.year, today.month, today.day);
    if (d == null || d.isAfter(t)) throw const ActionFailure('You cannot take attendance for a day in the future');
    if (t.difference(d).inDays > 60) throw const ActionFailure('That day is too long ago to change');
    final here = [for (final r in rows) if (!gone.contains(r.userId)) r];
    _register['$sectionId|$day'] = {...?_register['$sectionId|$day'], for (final r in here) r.userId: (r.status.isEmpty ? 'present' : r.status, r.note)};
    return here.length;
  }

  @override
  Future<Map<String, Map<String, int>>> dayCounts(List<String> sectionIds, String day) async {
    final out = <String, Map<String, int>>{};
    for (final id in sectionIds) {
      for (final (status, _) in (_register['$id|$day'] ?? const <String, (String, String)>{}).values) {
        final c = out.putIfAbsent(id, () => <String, int>{});
        c[status] = (c[status] ?? 0) + 1;
      }
    }
    return out;
  }
}

// ------------------------------------------------------------------ a school's notices, for its admins

/// A school's notice board. The database lets the school's teachers post and remove; everyone else can only read.
abstract class NoticeBoard {
  bool get isDemo;
  Future<List<SchoolNotice>> list(String schoolId);
  /// Read counts by notice id; empty when they cannot be had.
  Future<Map<String, NoticeReads>> reads(String schoolId);
  /// The school calendar from today on.
  Future<List<SchoolEvent>> events(String schoolId);
  Future<void> post(String schoolId, {required String title, required String body, String link = ''});
  Future<void> remove(String id);
}

class LiveNoticeBoard implements NoticeBoard {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  Future<Map<String, NoticeReads>> reads(String schoolId) async {
    try {
      final rows = await _c.rpc('notice_read_counts', params: {'p_school': schoolId});
      return {for (final r in rows as List) '${(r as Map)['id']}': NoticeReads.fromJson(r.cast<String, dynamic>())};
    } catch (_) {
      return const {}; // before the database has the function: the board simply shows no numbers
    }
  }

  @override
  bool get isDemo => false;

  @override
  Future<List<SchoolNotice>> list(String schoolId) async {
    final rows = await _c.from('news').select('id,title,body,link,date,school_id').eq('school_id', schoolId).order('date', ascending: false).order('created_at', ascending: false).limit(50);
    return [for (final r in rows as List) SchoolNotice.fromJson((r as Map).cast<String, dynamic>())];
  }

  @override
  Future<List<SchoolEvent>> events(String schoolId) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await _c.from('school_events').select('id,title,kind,starts_on,ends_on,details').eq('school_id', schoolId).or('starts_on.gte.$today,ends_on.gte.$today').order('starts_on', ascending: true).limit(10);
    return [for (final r in rows as List) SchoolEvent.fromRow((r as Map).cast<String, dynamic>())];
  }

  @override
  Future<void> post(String schoolId, {required String title, required String body, String link = ''}) async {
    try {
      await _c.from('news').insert({'school_id': schoolId, 'title': title, 'body': body, 'link': link, 'link_text': link.isEmpty ? '' : 'Read more'});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> remove(String id) async {
    try {
      // the database removes nothing, without complaint, for someone who may not: ask for what went
      final gone = await _c.from('news').delete().eq('id', id).select('id');
      if ((gone as List).isEmpty) throw const ActionFailure('You cannot remove this notice');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Labelled sample notices, kept in memory only.
class DemoNoticeBoard implements NoticeBoard {
  DemoNoticeBoard([DateTime? now]) : _now = now ?? DateTime.now();
  final DateTime _now;
  late final List<SchoolNotice> _list = [
    SchoolNotice(id: 'n1', title: 'Parents meeting on Friday', body: 'Friday 3 pm in the main hall. Report cards are handed out after it.', date: _now.subtract(const Duration(days: 1))),
    SchoolNotice(id: 'n2', title: 'Science week', body: 'Bring your project boards on Monday.', date: _now.subtract(const Duration(days: 6))),
  ];
  int _made = 0;

  @override
  bool get isDemo => true;

  @override
  Future<List<SchoolNotice>> list(String schoolId) async => List.of(_list);

  @override
  Future<Map<String, NoticeReads>> reads(String schoolId) async => const {
        'n1': NoticeReads(students: 34, studentsRead: 19, families: 27, familiesRead: 12),
        'n2': NoticeReads(students: 34, studentsRead: 31, families: 27, familiesRead: 20),
      };

  @override
  Future<List<SchoolEvent>> events(String schoolId) async => [
        SchoolEvent(id: 'e1', title: 'Science fair', kind: 'event', startsOn: _now.add(const Duration(days: 9)), details: 'Each section shows two projects in the main hall.'),
        SchoolEvent(id: 'e2', title: 'Mid-term exams', kind: 'exam', startsOn: _now.add(const Duration(days: 18)), endsOn: _now.add(const Duration(days: 22))),
      ];

  @override
  Future<void> post(String schoolId, {required String title, required String body, String link = ''}) async {
    _list.insert(0, SchoolNotice(id: 'new${++_made}', title: title, body: body, link: link, date: _now));
  }

  @override
  Future<void> remove(String id) async => _list.removeWhere((n) => n.id == id);
}

// ------------------------------------------------------------------ a school's people, for its admins

/// Who belongs to a school. The database shows a school's people to its staff, and the teacher code to its admins only.
abstract class SchoolRoster {
  bool get isDemo;
  Future<List<SchoolPerson>> people(String schoolId);
  /// The code teachers join with, or null when this person may not see it.
  Future<String?> teacherCode(String schoolId);
  /// Lets a waiting teacher in, or turns them away; the database checks that I run this school.
  Future<void> decide(String userId, bool approve);
}

class LiveRoster implements SchoolRoster {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  @override
  Future<List<SchoolPerson>> people(String schoolId) async {
    final rows = await _c.from('profiles').select('id,username,full_name,role,grade').eq('school_id', schoolId).order('full_name', ascending: true).limit(1000);
    var admins = <String>{};
    try {
      final m = await _c.from('memberships').select('user_id').eq('school_id', schoolId).eq('role', 'school_admin').eq('status', 'active').limit(100);
      admins = {for (final r in m as List) '${(r as Map)['user_id']}'};
    } catch (_) {} // without the marks everyone is still listed
    return [
      for (final r in rows as List)
        SchoolPerson(
          id: '${(r as Map)['id']}',
          name: '${r['full_name'] ?? ''}',
          username: '${r['username'] ?? ''}',
          role: '${r['role'] ?? ''}',
          grade: '${r['grade'] ?? ''}',
          admin: admins.contains('${r['id']}') || r['role'] == 'admin',
        ),
    ];
  }

  @override
  Future<String?> teacherCode(String schoolId) async {
    try {
      final r = await _c.from('school_secrets').select('teacher_code').eq('school_id', schoolId).limit(1);
      final rows = r as List;
      return rows.isEmpty ? null : '${(rows.first as Map)['teacher_code']}';
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> decide(String userId, bool approve) async {
    try {
      await _c.rpc('set_school_member', params: {'p_user': userId, 'p_action': approve ? 'approve' : 'decline'});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

/// Labelled sample people.
class DemoRoster implements SchoolRoster {
  @override
  bool get isDemo => true;

  final _waiting = <String, String>{'p7': 'pending'};   // one sample teacher waits to be let in

  @override
  Future<void> decide(String userId, bool approve) async => _waiting[userId] = approve ? 'teacher' : 'gone';

  @override
  Future<List<SchoolPerson>> people(String schoolId) async => [
        if (_waiting['p7'] != 'gone') SchoolPerson(id: 'p7', name: 'Selam Abebe', username: 'demo.selam', role: _waiting['p7']!),
        const SchoolPerson(id: 'p1', name: 'Almaz Girma', username: 'demo.almaz', role: 'teacher', admin: true),
        const SchoolPerson(id: 'p2', name: 'Bekele Hailu', username: 'demo.bekele', role: 'teacher'),
        const SchoolPerson(id: 'p3', name: 'Liya Tesfaye', username: 'demo.liya', role: 'student', grade: '11'),
        const SchoolPerson(id: 'p4', name: 'Natnael Kebede', username: 'demo.natnael', role: 'student', grade: '11'),
        const SchoolPerson(id: 'p5', name: 'Ruth Mekonnen', username: 'demo.ruth', role: 'student', grade: '11'),
        const SchoolPerson(id: 'p6', name: 'Yared Tadesse', username: 'demo.yared', role: 'student', grade: '9'),
      ];

  @override
  Future<String?> teacherCode(String schoolId) async => 'TANA-T7';
}

/// How many tutor requests wait for an answer: the number on a tutor's Requests place at the bottom of the phone.
abstract class RequestBadge {
  Future<int> waiting(Profile tutor);
}

class LiveRequestBadge implements RequestBadge {
  @override
  Future<int> waiting(Profile tutor) async {
    // Only the tutor's own requests: the database shows a tutor nothing else.
    final r = await Supabase.instance.client.from('tutor_requests').select('id').eq('tutor_id', tutor.id).eq('status', 'requested');
    return (r as List).length;
  }
}

class DemoRequestBadge implements RequestBadge {
  @override
  Future<int> waiting(Profile tutor) async => 1;
}

/// The rules a family reads before asking (the website shows the same text; the team can change it on the website).
const defaultFamilyRules = '1. Students can ask for online sessions. In-person sessions are asked for by a parent.\n'
    '2. Write only your area (town or sub-city) here, never your home address. Agree on in-person details with the tutor by phone.\n'
    '3. For a session with a child, a parent or another adult is at home, or you meet in a public place.\n'
    '4. Tell the Supademy team at once about anything that worries you (use Report).\n'
    '5. The Supademy team can read messages to keep children safe.';

/// A tutor's coming lectures, for the Schedule place. Planning and editing them stays on the website.
abstract class Diary {
  bool get isDemo;
  /// From the start of today, soonest first.
  Future<List<Lecture>> mine(Profile me);
  /// A new time and length for a lecture I give.
  Future<void> move(Lecture l, DateTime at, int minutes);
}

class LiveDiary implements Diary {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  @override
  Future<List<Lecture>> mine(Profile me) async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final rows = await _c.from('lessons').select('id,course_id,title,scheduled_at,room,minutes,courses!inner(title,tutor_id)')
        .eq('courses.tutor_id', me.id).not('scheduled_at', 'is', null).gte('scheduled_at', today.toUtc().toIso8601String())
        .order('scheduled_at', ascending: true).limit(50);
    return [for (final r in rows as List) Lecture.fromRow((r as Map).cast<String, dynamic>())];
  }

  @override
  Future<void> move(Lecture l, DateTime at, int minutes) async {
    try {
      final now = await _c.from('lessons').select('scheduled_at,release_at').eq('id', l.id).maybeSingle();
      final to = at.toUtc().toIso8601String();
      // a lecture that opens when it is given keeps doing so at the new time
      final opens = now != null && now['release_at'] != null && now['release_at'] == now['scheduled_at'];
      final got = await _c.from('lessons').update({'scheduled_at': to, 'minutes': minutes, if (opens) 'release_at': to}).eq('id', l.id).select('id');
      if (got.isEmpty) throw const ActionFailure('Not allowed');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

class DemoDiary implements Diary {
  final _moved = <String, (DateTime, int)>{};
  @override
  Future<void> move(Lecture l, DateTime at, int minutes) async => _moved[l.id] = (at, minutes);

  @override
  bool get isDemo => true;

  @override
  Future<List<Lecture>> mine(Profile me) async {
    final now = DateTime.now();
    DateTime at(int days, int hour, [int minute = 0]) => DateTime(now.year, now.month, now.day + days, hour, minute);
    Lecture l(String id, String title, DateTime when) =>
        Lecture(id: id, courseId: 'tc1', title: title, course: 'Demo: Exam-ready algebra', at: _moved[id]?.$1 ?? when, room: 'Online', minutes: _moved[id]?.$2 ?? 60);
    return [
      l('d1', 'Linear equations and their graphs', at(0, 17)),
      l('d2', 'Quadratics: factorising and the formula', at(2, 17)),
      l('d3', 'Past paper practice: algebra', at(6, 9, 30)),
    ]..sort((a, b) => a.at!.compareTo(b.at!));
  }
}

/// Tutors: the public list and pages, a family's requests and the conversation once a tutor accepts. The database decides who sees what;
/// a child's request waits for a parent there, not only on these screens.
abstract class TutorSource {
  bool get isDemo;
  /// Requests to every matching tutor at once, and being available now.
  CallDesk get calls;
  Future<List<Tutor>> directory();
  Future<Tutor?> page(String username);
  Future<String> familyRules();
  /// The person's own requests, newest first.
  Future<List<TutorRequest>> mine(Profile who);
  /// A parent's children's requests that needed a parent's yes.
  Future<List<TutorRequest>> children(Profile who);
  /// Asks a tutor and returns the new request's state ("requested", or "waiting_parent" for a child).
  Future<String> ask(Profile who, RequestDraft d);
  Future<void> cancel(String requestId);
  Future<void> answerChild(String requestId, bool yes);
  Future<List<TutorMessage>> messages(String requestId);
  Future<void> send(Profile who, String requestId, String body);
  /// A tutor: the requests sent to them (never one still waiting for a parent: the database hides those).
  Future<List<TutorRequest>> incoming(Profile who);
  /// A tutor: accept or decline a new request, finish or cancel an accepted one, with an optional note to the family.
  Future<void> respond(String requestId, String status, {String note = ''});
  /// The person's tutoring sessions (as the tutor, as the one who asked, or as a child's parent), soonest first, from 60 days ago.
  /// Null when the database has not had sessions added yet.
  Future<List<TutorSession>?> sessions(Profile who);
  /// A tutor: sets a session on an accepted request.
  Future<void> schedule(SessionDraft d);
  /// "done" (the tutor, once it has started) or "cancelled" (either side).
  Future<void> setSession(Profile who, String sessionId, String status);
  /// A family: "I paid the tutor" for a session's fee. The tutor is asked whether it arrived.
  Future<void> paySession(Profile who, String sessionId);
  /// A tutor: the reported payment arrived, or it did not.
  Future<void> answerPayment(Profile who, String paymentId, bool received);
  /// A tutor: the fee of a cancelled session was given back.
  Future<void> givenBack(Profile who, String paymentId);
  /// The finished requests this person has already reviewed.
  Future<Set<String>> reviewed(Profile who);
  /// One review for a finished request: 1 to 5 stars and a few words for other families.
  Future<void> review(Profile who, TutorRequest r, int stars, String comment);
}

class LiveTutors implements TutorSource {
  @override
  final CallDesk calls = LiveCalls();
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  Future<T> _say<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<List<Tutor>> directory() => _say(() async {
        final r = await _c.rpc('tutor_directory') as List? ?? const [];
        return [for (final x in r) Tutor.fromJson((x as Map).cast<String, dynamic>())];
      });

  @override
  Future<Tutor?> page(String username) => _say(() async {
        final r = await _c.rpc('tutor_page', params: {'p_username': username});
        return r == null ? null : Tutor.fromJson((r as Map).cast<String, dynamic>());
      });

  @override
  Future<String> familyRules() async {
    try {
      final r = await _c.from('app_settings').select('value').eq('key', 'tutors').maybeSingle();
      final text = '${(r?['value'] as Map?)?['family_rules'] ?? ''}';
      return text.trim().isEmpty ? defaultFamilyRules : text;
    } catch (_) {
      return defaultFamilyRules;
    }
  }

  /// Both sides' names (a child's name arrives shortened for others; the database decides).
  Future<List<TutorRequest>> _named(List<dynamic> rows) async {
    final list = [for (final x in rows) TutorRequest.fromJson((x as Map).cast<String, dynamic>())];
    if (list.isEmpty) return list;
    try {
      final people = (await _c.rpc('tutor_request_people', params: {'p_ids': {for (final r in list) ...[r.tutorId, r.requesterId]}.toList()}) as List).cast<Map<String, dynamic>>();
      final names = {for (final p in people) '${p['id']}': '${p['name'] ?? ''}'};
      final roles = {for (final p in people) '${p['id']}': '${p['role'] ?? ''}'};
      return [for (final r in list) r.copyWith(tutorName: names[r.tutorId], requesterName: names[r.requesterId], requesterRole: roles[r.requesterId])];
    } catch (_) {
      return list;
    }
  }

  @override
  Future<List<TutorRequest>> mine(Profile who) => _say(() async => _named(await _c.from('tutor_requests').select('*').eq('requester_id', who.id).order('created_at', ascending: false).limit(100)));

  @override
  Future<List<TutorRequest>> children(Profile who) async {
    if (who.role != 'parent') return const [];
    try {
      final fam = await _c.rpc('my_family');
      final kids = {for (final k in ((fam as Map?)?['children'] as List? ?? const [])) '${(k as Map)['id']}': '${k['full_name'] ?? ''}'};
      if (kids.isEmpty) return const [];
      final rows = await _c.from('tutor_requests').select('*').inFilter('requester_id', kids.keys.toList()).eq('needs_parent', true).order('created_at', ascending: false).limit(100);
      return [for (final r in await _named(rows)) r.copyWith(childName: kids[r.requesterId])];
    } on PostgrestException catch (e) {
      // a database that has not had the parent step added yet has no such column: there is nothing to approve
      if (e.code == '42703' || e.message.contains('needs_parent')) return const [];
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<String> ask(Profile who, RequestDraft d) => _say(() async {
        final id = await _c.rpc('request_tutor', params: {
          'p_tutor': d.tutorId, 'p_subject': d.subject, 'p_mode': d.mode, 'p_area': d.area, 'p_times': d.times, 'p_message': d.message,
          'p_learner_name': d.learnerName, 'p_learner_grade': d.learnerGrade, 'p_agree': d.agree,
        });
        final row = await _c.from('tutor_requests').select('status').eq('id', '$id').maybeSingle();
        return '${row?['status'] ?? 'requested'}';
      });

  @override
  Future<void> cancel(String requestId) => _say(() async => _c.rpc('set_tutor_request', params: {'p_id': requestId, 'p_status': 'cancelled', 'p_note': ''}));
  @override
  Future<void> answerChild(String requestId, bool yes) => _say(() async => _c.rpc('answer_child_tutor_request', params: {'p_id': requestId, 'p_ok': yes}));

  @override
  Future<List<TutorMessage>> messages(String requestId) => _say(() async {
        final rows = await _c.from('tutor_messages').select('id,sender_id,body,created_at').eq('request_id', requestId).order('created_at', ascending: true).limit(500);
        return [for (final m in rows) TutorMessage(id: '${m['id']}', senderId: '${m['sender_id']}', body: '${m['body'] ?? ''}', at: DateTime.tryParse('${m['created_at'] ?? ''}')?.toLocal())];
      });

  @override
  Future<void> send(Profile who, String requestId, String body) => _say(() async => _c.from('tutor_messages').insert({'request_id': requestId, 'body': body}));
  @override
  Future<List<TutorRequest>> incoming(Profile who) => _say(() async => _named(await _c.from('tutor_requests').select('*').eq('tutor_id', who.id).order('created_at', ascending: false).limit(100)));
  @override
  Future<void> respond(String requestId, String status, {String note = ''}) =>
      _say(() async => _c.rpc('set_tutor_request', params: {'p_id': requestId, 'p_status': status, 'p_note': note}));

  @override
  Future<List<TutorSession>?> sessions(Profile who) async {
    try {
      final rows = await _c.rpc('my_sessions') as List? ?? const [];
      return [for (final x in rows) ?TutorSession.fromJson((x as Map).cast<String, dynamic>())];
    } on PostgrestException catch (e) {
      // a database that has not had sessions added yet has no such function
      if (e.code == 'PGRST202') return null;
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> schedule(SessionDraft d) => _say(() async => _c.rpc('schedule_session', params: {
        'p_request': d.requestId, 'p_starts': d.start.toUtc().toIso8601String(), 'p_minutes': d.minutes, 'p_fee_minor': d.feeMinor, 'p_note': d.note,
      }));

  @override
  Future<void> setSession(Profile who, String sessionId, String status) => _say(() async => _c.rpc('set_session', params: {'p_id': sessionId, 'p_status': status}));

  @override
  Future<void> paySession(Profile who, String sessionId) => _say(() async => _c.rpc('pay_session', params: {'p_session': sessionId, 'p_provider': 'manual'}));
  @override
  Future<void> answerPayment(Profile who, String paymentId, bool received) =>
      _say(() async => _c.rpc('answer_manual_payment', params: {'p_payment': paymentId, 'p_received': received}));
  @override
  Future<void> givenBack(Profile who, String paymentId) => _say(() async => _c.rpc('refund_payment', params: {'p_payment': paymentId, 'p_reason': 'Given back by the tutor'}));
  @override
  Future<Set<String>> reviewed(Profile who) => _say(() async => {for (final r in await _c.from('tutor_reviews').select('request_id').eq('author_id', who.id).limit(500)) '${r['request_id']}'});
  @override
  Future<void> review(Profile who, TutorRequest r, int stars, String comment) =>
      _say(() async => await _c.from('tutor_reviews').insert({'request_id': r.id, 'tutor_id': r.tutorId, 'stars': stars, 'comment': comment.trim()}));
}

/// Labelled sample tutors and requests, kept in memory only, for the app when it is not connected. It follows the same rules as the database.
class DemoTutors implements TutorSource {
  DemoTutors([DateTime? now]) : _now = now ?? DateTime.now(), _clock = now == null ? DateTime.now : (() => now) {
    _requests = [
      TutorRequest(id: 'demo-ask-1', tutorId: 't1', requesterId: 'k1', subject: 'Physics', mode: 'online', status: 'waiting_parent', learnerName: 'Liya', learnerGrade: 'Grade 11', times: 'Saturday mornings',
          message: 'I find projectile motion hard.', createdAt: _now.subtract(const Duration(hours: 3)), tutorName: 'Mekdes Alemu', childName: 'Liya Tesfaye'),
      // the sample parent's own request, already accepted, so a conversation can be seen
      TutorRequest(id: 'demo-ask-0', tutorId: 't2', requesterId: 'demo-parent', subject: 'Chemistry', mode: 'online', status: 'accepted', learnerName: 'Liya', learnerGrade: 'Grade 11', times: 'Sunday afternoons',
          createdAt: _now.subtract(const Duration(days: 5)), tutorNote: 'Sunday at 3 works for me.', tutorName: 'Dawit Tesfaye'),
    ];
    _messages['demo-ask-0'] = [TutorMessage(id: 'm0', senderId: 't2', body: 'Hello! Which chapter is Liya working on?', at: _now.subtract(const Duration(days: 4)))];
    DateTime at(int days, int hour) => DateTime(_now.year, _now.month, _now.day + days, hour);
    // the next Sunday at three, as the tutor's note says (today when it is Sunday and not yet three)
    var sunday = (DateTime.sunday - _now.weekday) % 7;
    if (sunday == 0 && _now.hour >= 15) sunday = 7;
    _sessions = [
      TutorSession(id: 'demo-se-0', requestId: 'demo-ask-0', startsAt: at(sunday, 15), feeMinor: 20000, note: 'Bring your chemistry notes.'),
      TutorSession(id: 'demo-se-1', requestId: 'demo-in-2', startsAt: at(2, 10), minutes: 90, feeMinor: 30000),
      // one the family says they paid (so the tutor can answer), and an earlier one already paid
      TutorSession(id: 'demo-se-2', requestId: 'demo-in-2', startsAt: at(-1, 10), feeMinor: 20000, paymentId: 'demo-pay-1', payStatus: 'pending', payProvider: 'manual', claimed: true),
      TutorSession(id: 'demo-se-3', requestId: 'demo-in-2', startsAt: at(-8, 10), feeMinor: 20000, status: 'done', paymentId: 'demo-pay-0', payStatus: 'paid', payProvider: 'manual', claimed: true),
    ];
  }
  final DateTime _now;
  final DateTime Function() _clock;
  @override
  late final CallDesk calls = DemoCalls(onTaken: (who, c) async {
    final all = await incoming(who);
    _inbox = [
      TutorRequest(id: 'demo-in-${c.id}', tutorId: who.id, requesterId: 'k3', requesterName: 'Yonas G.', requesterRole: 'student', subject: c.subject, mode: c.mode, status: 'accepted', learnerName: 'Yonas', learnerGrade: c.grade,
          times: c.times, message: c.message, createdAt: _clock()),
      ...all,
    ];
  });
  /// Only the time, length, fee and state: what each side sees is filled in when it is read.
  late List<TutorSession> _sessions;
  late List<TutorRequest> _requests;
  final Map<String, List<TutorMessage>> _messages = {};
  var _n = 1;

  static const tutors = [
    Tutor(id: 't1', username: 'mekdes', name: 'Mekdes Alemu', headline: 'Maths and physics for grades 9 to 12', bio: 'I studied physics at Bahir Dar University and have helped students prepare for the national exam for five years.',
        subjects: ['math', 'physics'], grades: ['Grade 11', 'Grade 12'], languages: ['Amharic', 'English'], online: true, inPerson: true, areas: 'Bahir Dar', rateNote: 'About 250 birr an hour', verified: true, stars: 4.8, reviews: 6,
        color: 0xFF0F5A3D, reviewList: [TutorReview(stars: 5, comment: 'Very clear and patient.', author: 'Abebe K.')]),
    Tutor(id: 't2', username: 'dawit.t', name: 'Dawit Tesfaye', headline: 'Chemistry and biology, online', bio: 'Chemistry teacher for eight years. I like using Supademy labs in sessions.',
        subjects: ['chemistry', 'biology'], grades: ['Grade 9', 'Grade 10'], languages: ['Amharic', 'Afaan Oromoo'], online: true, inPerson: false, verified: true, stars: 4.6, reviews: 3, color: 0xFFB5452F),
    Tutor(id: 't3', username: 'demo.tutor', name: 'Meseret Alem', headline: 'National exam preparation', bio: 'I help with past papers and study plans.',
        subjects: ['exam-prep', 'english'], grades: ['Grade 12'], languages: ['Amharic', 'English'], online: true, inPerson: true, areas: 'Addis Ababa', verified: true, color: 0xFF7A4A9E),
  ];

  @override
  bool get isDemo => true;
  @override
  Future<List<Tutor>> directory() async => tutors;
  @override
  Future<Tutor?> page(String username) async => tutors.where((t) => t.username == username).firstOrNull;
  @override
  Future<String> familyRules() async => defaultFamilyRules;
  @override
  Future<List<TutorRequest>> mine(Profile who) async => [for (final r in _requests) if (r.requesterId == who.id) r];
  @override
  Future<List<TutorRequest>> children(Profile who) async => who.role != 'parent' ? const [] : [for (final r in _requests) if (r.childName.isNotEmpty) r];

  @override
  Future<String> ask(Profile who, RequestDraft d) async {
    final t = tutors.where((x) => x.id == d.tutorId).firstOrNull;
    if (t == null) throw const ActionFailure('This tutor is not available');
    if (!d.agree) throw const ActionFailure('Read and accept the safety rules first');
    if (d.mode == 'in_person' && who.role != 'parent') throw const ActionFailure('In-person sessions are asked for by a parent. Ask a parent to make a Supademy account, or choose online.');
    if (_requests.any((r) => r.requesterId == who.id && r.tutorId == d.tutorId && openRequestStatuses.contains(r.status))) throw const ActionFailure('You already have an open request with this tutor');
    final status = who.role == 'student' ? 'waiting_parent' : 'requested';
    _requests = [
      TutorRequest(id: 'demo-ask-${++_n}', tutorId: t.id, requesterId: who.id, subject: d.subject, mode: d.mode, status: status, learnerName: d.learnerName, learnerGrade: d.learnerGrade,
          area: d.mode == 'in_person' ? d.area : '', times: d.times, message: d.message, createdAt: _now, tutorName: t.name),
      ..._requests,
    ];
    return status;
  }

  final _reviews = <String, int>{};
  @override
  Future<Set<String>> reviewed(Profile who) async => _reviews.keys.toSet();
  @override
  Future<void> review(Profile who, TutorRequest r, int stars, String comment) async {
    if (r.status != 'completed' || _reviews.containsKey(r.id)) throw const ActionFailure('You already reviewed these sessions');
    _reviews[r.id] = stars;
  }

  void _set(String id, String status) => _requests = [for (final r in _requests) r.id == id ? r.copyWith(status: status) : r];

  /// The sample requests a sample tutor sees: one waiting for an answer and one accepted, with a conversation.
  List<TutorRequest>? _inbox;
  @override
  Future<List<TutorRequest>> incoming(Profile who) async {
    _inbox ??= [
      TutorRequest(id: 'demo-in-1', tutorId: who.id, requesterId: 'p9', requesterName: 'Abebe K.', requesterRole: 'parent', subject: 'Mathematics', mode: 'online', status: 'requested',
          learnerName: 'Hana', learnerGrade: 'Grade 10', times: 'Weekdays after 5', message: 'She needs help with quadratic equations.', createdAt: _now.subtract(const Duration(hours: 5))),
      TutorRequest(id: 'demo-in-2', tutorId: who.id, requesterId: 'k2', requesterName: 'Liya T.', requesterRole: 'student', subject: 'National exam preparation', mode: 'online', status: 'accepted',
          learnerName: 'Liya', learnerGrade: 'Grade 12', times: 'Saturday mornings', createdAt: _now.subtract(const Duration(days: 3)), tutorNote: 'We start this Saturday.'),
    ];
    _messages.putIfAbsent('demo-in-2', () => [TutorMessage(id: 'm0', senderId: 'k2', body: 'Good morning. Can we practise past papers?', at: _now.subtract(const Duration(days: 2)))]);
    return _inbox!;
  }

  @override
  Future<void> respond(String requestId, String status, {String note = ''}) async {
    final r = (_inbox ?? const <TutorRequest>[]).where((x) => x.id == requestId).firstOrNull;
    final ok = r != null && ((r.status == 'requested' && (status == 'accepted' || status == 'declined')) || (r.status == 'accepted' && (status == 'completed' || status == 'cancelled')));
    if (!ok) throw const ActionFailure('That change is not possible now');
    _inbox = [for (final x in _inbox!) x.id == requestId ? x.copyWith(status: status, tutorNote: note.isEmpty ? null : note) : x];
    if (status != 'accepted') _closeSessions(requestId);
  }
  @override
  Future<void> cancel(String requestId) async {
    _set(requestId, 'cancelled');
    _closeSessions(requestId);
  }
  @override
  Future<void> answerChild(String requestId, bool yes) async {
    if (!_requests.any((r) => r.id == requestId && r.waitingParent)) throw const ActionFailure('That request was already answered');
    _set(requestId, yes ? 'requested' : 'parent_declined');
  }

  @override
  Future<List<TutorMessage>> messages(String requestId) async => _messages[requestId] ?? const [];
  @override
  Future<void> send(Profile who, String requestId, String body) async {
    (_messages[requestId] ??= []).add(TutorMessage(id: 'm${_messages[requestId]?.length ?? 0}', senderId: who.id, body: body, at: _now));
  }

  /// A request that ends takes its coming sessions with it, as the database does.
  void _closeSessions(String requestId) =>
      _sessions = [for (final s in _sessions) s.requestId == requestId && s.scheduled && s.startsAt.isAfter(_clock()) ? s.copyWith(status: 'cancelled') : s];

  @override
  Future<List<TutorSession>?> sessions(Profile who) async {
    final tutor = who.role == 'tutor';
    final seen = {
      for (final r in tutor ? await incoming(who) : _requests)
        if (tutor || r.requesterId == who.id || (who.role == 'parent' && r.childName.isNotEmpty)) r.id: r,
    };
    return [
      for (final s in _sessions)
        if (seen[s.requestId] case final r?)
          TutorSession(id: s.id, requestId: s.requestId, startsAt: s.startsAt, minutes: s.minutes, feeMinor: s.feeMinor, status: s.status, note: s.note,
              subject: r.subject, mode: r.mode, asTutor: tutor, withName: tutor ? r.requesterName : r.tutorName, childName: !tutor && r.requesterId != who.id ? r.childName : '',
              paymentId: s.paymentId, payStatus: s.payStatus, payProvider: s.payProvider, claimed: s.claimed),
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<void> schedule(SessionDraft d) async {
    final r = (_inbox ?? const <TutorRequest>[]).where((x) => x.id == d.requestId).firstOrNull;
    if (r == null) throw const ActionFailure('Request not found');
    if (r.status != 'accepted') throw const ActionFailure('Accept the request first');
    if (d.start.isBefore(_clock()) || d.start.isAfter(_clock().add(const Duration(days: sessionMaxDaysAhead)))) throw const ActionFailure('Choose a time in the next six months');
    if (d.minutes < sessionMinMinutes || d.minutes > sessionMaxMinutes) throw const ActionFailure('A session lasts from 15 minutes to 4 hours');
    if (d.feeMinor < 0 || d.feeMinor > sessionMaxFeeMinor) throw const ActionFailure('Check the fee');
    final end = d.start.add(Duration(minutes: d.minutes)), own = {for (final x in _inbox!) x.id};
    if (_sessions.any((s) => own.contains(s.requestId) && s.scheduled && s.startsAt.isBefore(end) && s.endsAt.isAfter(d.start))) {
      throw const ActionFailure('You already have a session at that time');
    }
    final note = d.note.trim();
    _sessions = [
      ..._sessions,
      TutorSession(id: 'demo-se-new-${++_n}', requestId: d.requestId, startsAt: d.start, minutes: d.minutes, feeMinor: d.feeMinor,
          note: note.length > sessionMaxNote ? note.substring(0, sessionMaxNote) : note),
    ];
  }

  @override
  Future<void> setSession(Profile who, String sessionId, String status) async {
    final seen = (await sessions(who))!.where((s) => s.id == sessionId).firstOrNull;
    if (seen == null) throw const ActionFailure('Session not found');
    if (!seen.scheduled || (status != 'done' && status != 'cancelled') || (status == 'done' && !seen.asTutor)) throw const ActionFailure('That change is not possible now');
    if (status == 'done' && !seen.started(_clock())) throw const ActionFailure('The session has not started yet');
    _sessions = [for (final s in _sessions) s.id == sessionId ? s.copyWith(status: status) : s];
  }

  @override
  Future<void> paySession(Profile who, String sessionId) async {
    final seen = (await sessions(who))!.where((s) => s.id == sessionId).firstOrNull;
    if (seen == null || seen.asTutor) throw const ActionFailure('Session not found');
    if (seen.status == 'cancelled') throw const ActionFailure('That session was cancelled');
    if (seen.feeMinor <= 0) throw const ActionFailure('This session has no fee');
    if (seen.paid) throw const ActionFailure('The fee is already paid');
    if (seen.waitingForTutor) return; // told once already
    _sessions = [for (final s in _sessions) s.id == sessionId ? s.copyWith(paymentId: 'demo-pay-${++_n}', payStatus: 'pending', payProvider: 'manual', claimed: true) : s];
  }

  /// A tutor's own sessions that carry this payment.
  Future<TutorSession> _paymentOf(Profile who, String paymentId) async {
    final seen = who.role == 'tutor' ? (await sessions(who))!.where((s) => s.paymentId == paymentId).firstOrNull : null;
    if (seen == null) throw const ActionFailure('Payment not found');
    return seen;
  }

  @override
  Future<void> answerPayment(Profile who, String paymentId, bool received) async {
    if (!(await _paymentOf(who, paymentId)).waitingForTutor) throw const ActionFailure('Payment not found');
    _sessions = [for (final s in _sessions) s.paymentId == paymentId ? s.copyWith(payStatus: received ? 'paid' : 'failed') : s];
  }

  @override
  Future<void> givenBack(Profile who, String paymentId) async {
    if (!(await _paymentOf(who, paymentId)).paid) throw const ActionFailure('Payment not found');
    _sessions = [for (final s in _sessions) s.paymentId == paymentId ? s.copyWith(payStatus: 'refunded') : s];
  }
}
