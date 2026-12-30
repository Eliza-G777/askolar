/// A teacher's exams: writing them, copying them, and what the students made of them. The database decides whose exams a teacher
/// may change (save_exam and the row rules); a student never reads anything here.
library;

import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

int _int(Object? v, [int or = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? or;
String _text(Object? v) => v == null ? '' : '$v';

/// One question as its writer sees it, with the right answer.
class DeskQuestion {
  DeskQuestion({this.id = '', this.text = '', List<String>? options, this.answer = 0, this.points = 1}) : options = options ?? ['', '', '', ''];
  final String id;
  String text;
  final List<String> options;
  int answer, points;

  factory DeskQuestion.fromRow(Map r) => DeskQuestion(
      id: _text(r['id']), text: _text(r['question']), options: [for (final o in r['options'] as List? ?? const []) '$o'], answer: _int(r['answer']), points: _int(r['points'], 1));
  Map<String, dynamic> get row => {'question': text, 'options': options, 'answer': answer, 'points': points};

  void removeOption(int j) {
    options.removeAt(j);
    if (answer == j) { answer = 0; } else if (answer > j) { answer--; }
  }

  /// Without the empty options; the tick stays with the option it was put on, and is -1 when that one was empty.
  DeskQuestion get clean {
    final o = [for (final x in options) x.trim()];
    final ticked = answer >= 0 && answer < o.length && o[answer].isNotEmpty;
    return DeskQuestion(text: text.trim(), options: [for (final x in o) if (x.isNotEmpty) x], answer: ticked ? o.take(answer).where((x) => x.isNotEmpty).length : -1, points: points);
  }

  /// Questions pasted as text: one block each, a blank line between them, and a * at the right option. The same rules as the website.
  static List<DeskQuestion> parse(String text) {
    final mark = RegExp(r'^([a-f][.)]|•)\s*', caseSensitive: false), out = <DeskQuestion>[];
    for (final block in text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'))) {
      final lines = [for (final l in block.split('\n')) if (l.trim().isNotEmpty) l.trim()];
      if (lines.length < 3) continue;
      final opts = [for (final l in lines.skip(1)) l.replaceFirst(mark, '')];
      final right = opts.indexWhere((o) => o.startsWith('*') || o.endsWith('*'));
      out.add(DeskQuestion(
          text: lines.first.replaceFirst(RegExp(r'^\d+[.)]\s*'), ''), answer: right < 0 ? 0 : right,
          options: [for (final o in opts) o.replaceAll(RegExp(r'^\*\s*|\s*\*$'), '')]));
    }
    return out;
  }
}

class DeskExam {
  DeskExam({this.id = '', this.title = '', this.subject = '', this.grade = '', this.about = '', this.minutes = 20, this.passMark = 60, this.tries = 1, this.published = false, this.questions = 0, this.attempts = 0, this.owner = ''});
  String id, title, subject, grade, about;
  int minutes, passMark, tries;
  bool published;
  final int questions, attempts;
  /// Who wrote it.
  final String owner;

  factory DeskExam.fromRow(Map r, {int questions = 0, int attempts = 0}) => DeskExam(
      id: _text(r['id']), title: _text(r['title']), subject: _text(r['subject_id']), grade: _text(r['grade']), about: _text(r['description']), minutes: _int(r['time_limit'], 20),
      passMark: _int(r['pass_mark'], 60), tries: _int(r['max_attempts'], 1), published: r['published'] == true, owner: _text(r['created_by']), questions: questions, attempts: attempts);
  Map<String, dynamic> get row => {
        'id': id.isEmpty ? null : id, 'title': title.trim(), 'subject_id': subject, 'grade': grade.trim(), 'description': about.trim(), 'time_limit': minutes.clamp(0, 300),
        'pass_mark': passMark.clamp(0, 100), 'max_attempts': tries.clamp(0, 20), 'published': published,
      };
}

/// One try at an exam.
class DeskTry {
  const DeskTry({required this.student, required this.percent, this.score = 0, this.outOf = 0, this.passed = false, this.at, this.right = const {}});
  final String student;
  final num percent, score, outOf;
  final bool passed;
  final DateTime? at;
  /// Question id: answered rightly or not.
  final Map<String, bool> right;

  factory DeskTry.fromRow(Map r) => DeskTry(
        student: _text(r['user_id']), percent: num.tryParse('${r['percent']}') ?? 0, score: num.tryParse('${r['score']}') ?? 0, outOf: num.tryParse('${r['max_score']}') ?? 0,
        passed: r['passed'] == true, at: DateTime.tryParse(_text(r['submitted_at']))?.toLocal(),
        right: {for (final d in r['detail'] is List ? r['detail'] as List : const []) if (d is Map) _text(d['id']): d['correct'] == true},
      );
}

class ResultRow {
  const ResultRow({required this.id, required this.name, required this.grade, required this.username, required this.best, required this.tries});
  final String id, name, grade, username;
  final DeskTry best;
  final int tries;
}

class ExamResults {
  ExamResults({required this.exam, required this.questions, required this.tries, required Map<String, ({String name, String grade, String username})> people}) {
    final byStudent = <String, List<DeskTry>>{};
    for (final t in tries) { (byStudent[t.student] ??= []).add(t); }
    rows = [
      for (final e in byStudent.entries)
        ResultRow(id: e.key, name: people[e.key]?.name ?? '', grade: people[e.key]?.grade ?? '', username: people[e.key]?.username ?? '', tries: e.value.length, best: e.value.reduce((a, b) => b.percent > a.percent ? b : a)),
    ]..sort((a, b) => b.best.percent.compareTo(a.best.percent));
  }
  final DeskExam exam;
  final List<DeskQuestion> questions;
  final List<DeskTry> tries;
  late final List<ResultRow> rows;

  int? get average => rows.isEmpty ? null : (rows.fold<num>(0, (t, r) => t + r.best.percent) / rows.length).round();
  int? get passRate => rows.isEmpty ? null : (100 * rows.where((r) => r.best.passed).length / rows.length).round();

  /// Of every try that has this question: the share that got it right. Null when none has it (the question was written later).
  int? rightShare(DeskQuestion q) {
    final seen = [for (final t in tries) if (t.right[q.id] != null) t.right[q.id]!];
    return seen.isEmpty ? null : (100 * seen.where((x) => x).length / seen.length).round();
  }

  String get csv => csvText([
        ['Student', 'Username', 'Grade', 'Score', 'Max', 'Percent', 'Passed', 'Attempts', 'Date'],
        for (final r in rows) [r.name, r.username, r.grade, r.best.score, r.best.outOf, r.best.percent, r.best.passed ? 'yes' : 'no', r.tries, r.best.at == null ? '' : r.best.at!.toIso8601String().substring(0, 10)],
      ]);
}

/// A table for a spreadsheet. A cell that would be read as a formula is written as text.
String csvText(List<List<Object?>> rows) => '\uFEFF${[
      for (final r in rows)
        [
          for (final c in r) switch ('${c ?? ''}') {
                final v when c is! num && RegExp(r'^[=+\-@\t\r]').hasMatch(v) => '"\'${v.replaceAll('"', '""')}"',
                final v => '"${v.replaceAll('"', '""')}"',
              }
        ].join(',')
    ].join('\r\n')}';

abstract class ExamDesk {
  Future<List<DeskExam>> exams();
  Future<({DeskExam exam, List<DeskQuestion> questions})> open(String id);
  /// Returns the exam's id.
  Future<String> save(DeskExam exam, List<DeskQuestion> questions);
  Future<void> delete(String id);
  Future<ExamResults> results(String id);
}

/// What the database refuses, in its own words; everything else (no network) as it came.
Future<T> asked<T>(Future<T> Function() work) async {
  try {
    return await work().timeout(const Duration(seconds: 40));
  } on PostgrestException catch (e) {
    if (isNetworkProblem(e)) rethrow;
    throw ActionFailure(e.message);
  }
}

/// Every row of a long list: the server gives at most a thousand at a time.
Future<List<Map<String, dynamic>>> allRows(PostgrestTransformBuilder<List<Map<String, dynamic>>> Function() ask) async {
  const page = 1000;
  final out = <Map<String, dynamic>>[];
  for (var from = 0; ; from += page) {
    final got = await ask().range(from, from + page - 1);
    out.addAll(got);
    if (got.length < page) return out;
  }
}

/// The names behind some ids, a hundred at a time so that the address stays short.
Future<Map<String, ({String name, String grade, String username})>> namesOf(SupabaseClient c, Iterable<String> ids) async {
  final all = ids.toSet().toList(), out = <String, ({String name, String grade, String username})>{};
  for (var i = 0; i < all.length; i += 100) {
    for (final r in await c.from('profiles').select('id,full_name,username,grade').inFilter('id', all.sublist(i, i + 100 > all.length ? all.length : i + 100))) {
      out[_text(r['id'])] = (name: _text(r['full_name']), grade: _text(r['grade']), username: _text(r['username']));
    }
  }
  return out;
}

class LiveExamDesk implements ExamDesk {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<List<DeskExam>> exams() => asked(() async {
        // the newest 500: a school's list is far shorter, and the page is read on a phone
        final exams = await _c.from('exams').select('id,title,subject_id,grade,description,time_limit,pass_mark,max_attempts,published,created_by').order('created_at', ascending: false).order('id', ascending: true).limit(500);
        final ids = [for (final r in exams) '${r['id']}'], asks0 = <Map<String, dynamic>>[], tries0 = <Map<String, dynamic>>[];
        await Future.wait([
          for (var i = 0; i < ids.length; i += 100) ...[
            allRows(() => _c.from('exam_questions').select('exam_id').inFilter('exam_id', ids.skip(i).take(100).toList()).order('id', ascending: true)).then(asks0.addAll),
            allRows(() => _c.from('attempts').select('exam_id').inFilter('exam_id', ids.skip(i).take(100).toList()).order('id', ascending: true)).then(tries0.addAll),
          ],
        ]);
        Map<String, int> count(List<Map<String, dynamic>> rows) {
          final n = <String, int>{};
          for (final r in rows) { n.update(_text(r['exam_id']), (x) => x + 1, ifAbsent: () => 1); }
          return n;
        }

        final asks = count(asks0), tries = count(tries0);
        return [for (final r in exams) DeskExam.fromRow(r, questions: asks[r['id']] ?? 0, attempts: tries[r['id']] ?? 0)];
      });

  @override
  Future<({DeskExam exam, List<DeskQuestion> questions})> open(String id) => asked(() async {
        final e = await _c.from('exams').select().eq('id', id).maybeSingle();
        if (e == null) throw const ActionFailure('This exam is not available');
        final q = await _c.from('exam_questions').select().eq('exam_id', id).order('position', ascending: true);
        return (exam: DeskExam.fromRow(e, questions: q.length), questions: [for (final r in q) DeskQuestion.fromRow(r)]);
      });

  @override
  Future<String> save(DeskExam exam, List<DeskQuestion> questions) => asked(() async => '${await _c.rpc('save_exam', params: {'p_exam': exam.row, 'p_questions': [for (final q in questions) q.row]})}');

  @override
  Future<void> delete(String id) => asked(() async {
        final gone = await _c.from('exams').delete().eq('id', id).select('id');
        if (gone.isEmpty) throw const ActionFailure('You can only change your own exams');
      });

  @override
  Future<ExamResults> results(String id) async {
    final e = await open(id);
    return asked(() async {
      final tries = [for (final r in await allRows(() => _c.from('attempts').select('user_id,percent,score,max_score,passed,submitted_at,detail').eq('exam_id', id).order('submitted_at', ascending: false).order('id', ascending: true))) DeskTry.fromRow(r)];
      return ExamResults(exam: e.exam, questions: e.questions, tries: tries, people: await namesOf(_c, tries.map((t) => t.student)));
    });
  }
}

class DemoExamDesk implements ExamDesk {
  DemoExamDesk() {
    _put(DeskExam(id: 'dx1', title: 'Forces and motion', subject: 'physics', grade: 'Grade 11', about: 'Show what you know about forces.', minutes: 20, passMark: 60, tries: 2, published: true), [
      DeskQuestion(id: 'dq1', text: 'What is the unit of force?', options: ['Joule', 'Newton', 'Watt', 'Pascal'], answer: 1),
      DeskQuestion(id: 'dq2', text: 'A 2 kg stone has an acceleration of 3 m/s². What force acts on it?', options: ['1.5 N', '5 N', '6 N', '9 N'], answer: 2, points: 2),
      DeskQuestion(id: 'dq3', text: 'A bus moves at a steady speed on a straight road. The total force on it is', options: ['zero', 'forwards', 'backwards'], answer: 0),
    ]);
    _put(DeskExam(id: 'dx2', title: 'Quadratic equations', subject: 'math', grade: 'Grade 11', minutes: 30, passMark: 50), [
      DeskQuestion(id: 'dq4', text: 'x² = 9 has the solutions', options: ['3 only', '3 and -3', '9 and -9'], answer: 1),
    ]);
  }
  static DemoExamDesk shared = DemoExamDesk();
  final _exams = <String, (DeskExam, List<DeskQuestion>)>{};
  final _order = <String>[];
  var _next = 1;

  static const _people = {
    'st1': (name: 'Liya Tesfaye', grade: 'Grade 11', username: 'demo.liya'), 'st2': (name: 'Dawit Alemu', grade: 'Grade 11', username: 'demo.dawit'),
    'st3': (name: 'Hana Mekonnen', grade: 'Grade 11', username: 'demo.hana'),
  };
  List<DeskTry> _tries(String id) {
    if (id != 'dx1') return const [];
    DateTime ago(int d) => DateTime.now().subtract(Duration(days: d));
    return [
      DeskTry(student: 'st1', percent: 50, score: 2, outOf: 4, at: ago(6), right: const {'dq1': true, 'dq2': false, 'dq3': true}),
      DeskTry(student: 'st1', percent: 100, score: 4, outOf: 4, passed: true, at: ago(4), right: const {'dq1': true, 'dq2': true, 'dq3': true}),
      DeskTry(student: 'st2', percent: 75, score: 3, outOf: 4, passed: true, at: ago(4), right: const {'dq1': true, 'dq2': true, 'dq3': false}),
      DeskTry(student: 'st3', percent: 25, score: 1, outOf: 4, at: ago(3), right: const {'dq1': true, 'dq2': false, 'dq3': false}),
    ];
  }

  List<DeskQuestion> _copy(List<DeskQuestion> l) => [for (final q in l) DeskQuestion(id: q.id, text: q.text, options: [...q.options], answer: q.answer, points: q.points)];
  void _put(DeskExam e, List<DeskQuestion> q) {
    if (!_order.contains(e.id)) _order.insert(0, e.id);
    _exams[e.id] = (DeskExam.fromRow(jsonDecode(jsonEncode(e.row)) as Map, questions: q.length, attempts: _tries(e.id).length), _copy(q));
  }

  @override
  Future<List<DeskExam>> exams() async => [for (final id in _order) _exams[id]!.$1];
  @override
  Future<({DeskExam exam, List<DeskQuestion> questions})> open(String id) async {
    final e = _exams[id];
    if (e == null) throw const ActionFailure('This exam is not available');
    return (exam: DeskExam.fromRow(e.$1.row, questions: e.$2.length, attempts: e.$1.attempts), questions: _copy(e.$2));
  }

  @override
  Future<String> save(DeskExam exam, List<DeskQuestion> questions) async {
    final id = exam.id.isEmpty ? 'dxn${_next++}' : exam.id, had = _exams[id]?.$2 ?? const <DeskQuestion>[];
    final e = DeskExam.fromRow({...exam.row, 'id': id});
    _put(e, [for (final (i, q) in questions.indexed) DeskQuestion(id: had.where((x) => x.text == q.text).firstOrNull?.id ?? '$id-$i', text: q.text, options: [...q.options], answer: q.answer, points: q.points)]);
    return id;
  }

  @override
  Future<void> delete(String id) async { _order.remove(id); _exams.remove(id); }
  @override
  Future<ExamResults> results(String id) async {
    final e = await open(id);
    return ExamResults(exam: e.exam, questions: e.questions, tries: _tries(id), people: _people);
  }
}

ExamDesk examDesk() => AppConfig.live ? LiveExamDesk() : DemoExamDesk.shared;

/// Who writes exams in the app. The Supademy team works on every school's exams at once, on the website.
bool writesExams(Profile? u) => const {'teacher', 'educator'}.contains(u?.role);
