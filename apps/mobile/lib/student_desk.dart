/// The students a teacher may see: a list with where each one stands, one student's record, and their logins.
/// Who sees whom is decided by the database's row rules; who may change a login, by the account server.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'exam_desk.dart' show allRows, asked;
import 'services.dart';
import 'site_calls.dart';

String _text(Object? v) => v == null ? '' : '$v';
DateTime? _day(Object? v) => DateTime.tryParse(_text(v))?.toLocal();
DateTime? _later(DateTime? a, DateTime? b) => a == null ? b : b == null ? a : (a.isAfter(b) ? a : b);

class StudentRow {
  const StudentRow({required this.id, required this.name, this.username = '', this.grade = '', this.labs = 0, this.exams = 0, this.passed = 0, this.average, this.certificates = 0, this.last});
  final String id, name, username, grade;
  final int labs, exams, passed, certificates;
  final int? average;
  final DateTime? last;

  /// [labs] are lab_progress rows, [tries] attempts, both of this student only.
  factory StudentRow.of(Map p, {Iterable<Map> labs = const [], Iterable<Map> tries = const [], int certificates = 0}) {
    final best = <String, num>{}, passed = <String>{};
    DateTime? last;
    for (final t in tries) {
      final e = _text(t['exam_id']), v = num.tryParse('${t['percent']}') ?? 0;
      if (v > (best[e] ?? -1)) best[e] = v;
      if (t['passed'] == true) passed.add(e);
      last = _later(last, _day(t['submitted_at']));
    }
    for (final l in labs) { last = _later(last, _day(l['last_at'])); }
    return StudentRow(
      id: _text(p['id']), name: _text(p['full_name']), username: _text(p['username']), grade: _text(p['grade']), labs: labs.where((l) => l['completed'] == true).length,
      exams: best.length, passed: passed.length, average: best.isEmpty ? null : (best.values.fold<num>(0, (a, b) => a + b) / best.length).round(), certificates: certificates, last: last,
    );
  }
}

typedef LabRow = ({String title, int minutes, bool done, DateTime? last});
typedef ExamRow = ({String id, String title, num percent, bool passed, DateTime? at});

class StudentRecord {
  const StudentRecord({required this.student, this.labs = const [], this.exams = const [], this.certificates = const []});
  final StudentRow student;
  final List<LabRow> labs;
  final List<ExamRow> exams;
  final List<String> certificates;
}

typedef Login = ({String name, String username, String password, String grade});
typedef NewLogins = ({List<Login> made, List<String> failed});

/// "Full name, grade" lines as people; a line without a grade gets [grade].
List<({String name, String grade})> peopleFrom(String text, String grade) => [
      for (final l in text.split('\n'))
        if (l.split(RegExp('[,፣]')).first.trim().isNotEmpty)
          (name: l.split(RegExp('[,፣]')).first.trim(), grade: switch (l.split(RegExp('[,፣]')).skip(1).join(' ').trim()) { '' => grade, final g => g }),
    ];

abstract class StudentDesk {
  static const page = 40;
  /// One page of students by name, from [from] on.
  Future<List<StudentRow>> students({String find = '', String grade = '', int from = 0});
  Future<StudentRecord> record(String id);
  Future<void> rename(String id, {required String name, required String grade});
  /// The new password, shown once.
  Future<Login> newPassword(StudentRow s);
  Future<NewLogins> create(List<({String name, String grade})> people);
}

class LiveStudentDesk implements StudentDesk {
  LiveStudentDesk({this.call = callSite});
  final SiteCall call;
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<List<StudentRow>> students({String find = '', String grade = '', int from = 0}) => asked(() async {
        var ask = _c.from('profiles').select('id,username,full_name,grade').eq('role', 'student');
        if (grade.isNotEmpty) ask = ask.eq('grade', grade);
        // signs that mean something in a filter are left out of what was typed
        final q = find.replaceAll(RegExp(r'[,()%*"\\:]'), ' ').trim();
        if (q.isNotEmpty) ask = ask.or('full_name.ilike."%$q%",username.ilike."%$q%"');
        final people = await ask.order('full_name', ascending: true).order('id', ascending: true).range(from, from + StudentDesk.page - 1);
        if (people.isEmpty) return const <StudentRow>[];
        final ids = [for (final p in people) '${p['id']}'];
        final got = await Future.wait([
          allRows(() => _c.from('lab_progress').select('user_id,completed,last_at').inFilter('user_id', ids).order('user_id', ascending: true).order('lab_id', ascending: true)),
          allRows(() => _c.from('attempts').select('user_id,exam_id,percent,passed,submitted_at').inFilter('user_id', ids).order('id', ascending: true)),
          allRows(() => _c.from('certificates').select('user_id').inFilter('user_id', ids).order('id', ascending: true)),
        ]);
        Iterable<Map> of(int i, Object? id) => got[i].where((r) => r['user_id'] == id);
        return [for (final p in people) StudentRow.of(p, labs: of(0, p['id']), tries: of(1, p['id']), certificates: of(2, p['id']).length)];
      });

  @override
  Future<StudentRecord> record(String id) => asked(() async {
        final p = await _c.from('profiles').select('id,username,full_name,grade,role').eq('id', id).maybeSingle();
        if (p == null || p['role'] != 'student') throw const ActionFailure('Student not found');
        final got = await Future.wait([
          _c.from('lab_progress').select('lab_id,seconds,completed,last_at').eq('user_id', id).order('last_at', ascending: false).limit(200),
          _c.from('attempts').select('exam_id,percent,passed,submitted_at,exams(title)').eq('user_id', id).order('submitted_at', ascending: false).limit(200),
          _c.from('certificates').select('title,subject_id,level').eq('user_id', id).order('issued_at', ascending: false).limit(60),
        ]);
        final labIds = {for (final l in got[0]) '${l['lab_id']}'}.toList(), titles = <String, String>{};
        if (labIds.isNotEmpty) {
          for (final l in await _c.from('labs').select('id,title').inFilter('id', labIds)) { titles['${l['id']}'] = '${l['title']}'; }
        }
        return StudentRecord(
          student: StudentRow.of(p, labs: got[0], tries: got[1], certificates: got[2].length),
          labs: [for (final l in got[0]) (title: titles['${l['lab_id']}'] ?? '${l['lab_id']}', minutes: ((l['seconds'] as num? ?? 0) / 60).round(), done: l['completed'] == true, last: _day(l['last_at']))],
          exams: [for (final a in got[1]) (id: _text(a['exam_id']), title: a['exams'] is Map ? _text((a['exams'] as Map)['title']) : '', percent: num.tryParse('${a['percent']}') ?? 0, passed: a['passed'] == true, at: _day(a['submitted_at']))],
          certificates: [for (final c in got[2]) _text(c['title']).isNotEmpty ? _text(c['title']) : '${_text(c['subject_id'])} ${_text(c['level'])}'.trim()],
        );
      });

  @override
  Future<void> rename(String id, {required String name, required String grade}) async => call('/api/users', {'action': 'update', 'user_id': id, 'full_name': name.trim(), 'grade': grade});

  @override
  Future<Login> newPassword(StudentRow s) async {
    final r = await call('/api/users', {'action': 'reset', 'user_id': s.id});
    return (name: s.name, username: '${r['username'] ?? s.username}', password: '${r['password'] ?? ''}', grade: s.grade);
  }

  @override
  Future<NewLogins> create(List<({String name, String grade})> people) async {
    final r = await call('/api/users', {'action': 'create', 'users': [for (final p in people) {'full_name': p.name, 'grade': p.grade, 'role': 'student'}]});
    return (
      made: [for (final u in r['created'] as List? ?? const []) (name: _text(u['full_name']), username: _text(u['username']), password: _text(u['password']), grade: _text(u['grade']))],
      failed: [for (final u in r['failed'] as List? ?? const []) '${_text(u['full_name'])} (${_text(u['error'])})'],
    );
  }
}

class DemoStudentDesk implements StudentDesk {
  static DemoStudentDesk shared = DemoStudentDesk();
  final _all = <StudentRow>[
    for (final (i, (n, g)) in const [('Abel Girma', 'Grade 9'), ('Dawit Alemu', 'Grade 11'), ('Hana Mekonnen', 'Grade 11'), ('Liya Tesfaye', 'Grade 11'), ('Saron Bekele', 'Grade 10')].indexed)
      StudentRow(id: 'st${const [4, 2, 3, 1, 5][i]}', name: n, grade: g, username: 'demo.${n.split(' ').first.toLowerCase()}', labs: const [0, 3, 2, 6, 1][i], exams: const [0, 1, 1, 1, 0][i], passed: const [0, 1, 0, 1, 0][i], average: const [null, 75, 25, 100, null][i],
          certificates: i == 3 ? 1 : 0, last: i == 0 ? null : DateTime.now().subtract(Duration(days: i))),
  ];

  @override
  Future<List<StudentRow>> students({String find = '', String grade = '', int from = 0}) async {
    final q = find.trim().toLowerCase();
    return [for (final s in _all) if ((grade.isEmpty || s.grade == grade) && '${s.name} ${s.username}'.toLowerCase().contains(q)) s].skip(from).take(StudentDesk.page).toList();
  }

  @override
  Future<StudentRecord> record(String id) async {
    final s = _all.where((x) => x.id == id).firstOrNull;
    if (s == null) throw const ActionFailure('Student not found');
    return StudentRecord(
      student: s,
      labs: [for (final (i, t) in const ['Pendulum', 'Projectile motion', 'Circuit builder', 'Acids and bases', 'Lenses', 'Waves'].take(s.labs).indexed) (title: t, minutes: 12 + i * 5, done: true, last: s.last)],
      exams: [if (s.exams > 0) (id: 'dx1', title: 'Forces and motion', percent: s.average ?? 0, passed: s.passed > 0, at: s.last)],
      certificates: [if (s.certificates > 0) 'Physics, level 1'],
    );
  }

  @override
  Future<void> rename(String id, {required String name, required String grade}) async {
    final i = _all.indexWhere((x) => x.id == id), s = _all[i];
    _all[i] = StudentRow(id: s.id, name: name.trim(), username: s.username, grade: grade, labs: s.labs, exams: s.exams, passed: s.passed, average: s.average, certificates: s.certificates, last: s.last);
  }

  @override
  Future<Login> newPassword(StudentRow s) async => (name: s.name, username: s.username, password: 'demo-4821', grade: s.grade);
  @override
  Future<NewLogins> create(List<({String name, String grade})> people) async {
    final made = <Login>[];
    for (final p in people) {
      final u = '${p.name.split(' ').first.toLowerCase()}${_all.length + 1}';
      _all.add(StudentRow(id: 'new-$u', name: p.name, grade: p.grade, username: u));
      made.add((name: p.name, username: u, password: 'demo-${1000 + _all.length}', grade: p.grade));
    }
    _all.sort((a, b) => a.name.compareTo(b.name));
    return (made: made, failed: const <String>[]);
  }
}

StudentDesk studentDesk() => AppConfig.live ? LiveStudentDesk() : DemoStudentDesk.shared;
