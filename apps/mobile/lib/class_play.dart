/// A class's lab challenges and its leaderboard. Numbers are checked by the database (submit_challenge), which alone knows the answers;
/// a teacher marks reports.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'exam_desk.dart' show asked;
import 'services.dart' show ActionFailure;

String _t(Object? v) => v == null ? '' : '$v';
num _n(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;

class Challenge {
  const Challenge({this.id = '', required this.title, this.lab = '', this.kind = 'number', this.about = '', this.unit = '', this.points = 10, this.badge = '', this.target = '', this.due, this.answer, this.tolerance = 0});
  /// number, mission or report.
  final String id, title, lab, kind, about, unit, badge, target;
  final int points;
  final DateTime? due;
  /// The key; only the class's teachers are given it.
  final num? answer;
  final num tolerance;
}

class ChallengeTry {
  const ChallengeTry({required this.id, required this.challenge, required this.person, this.passed, this.score = 0, this.report = '', this.feedback = ''});
  final String id, challenge, person, report, feedback;
  /// Null while a report waits for its mark.
  final bool? passed;
  final num score;
}

typedef Leader = ({String id, String name, int labs, int exams, int certificates, int lessons, int points});

class ChallengeBoard {
  const ChallengeBoard({this.challenges = const [], this.tries = const []});
  final List<Challenge> challenges;
  /// Oldest first.
  final List<ChallengeTry> tries;

  /// What counts for one person: a pass, else what waits for a mark, else the last one.
  ChallengeTry? best(String challenge, String person) {
    final all = [for (final t in tries) if (t.challenge == challenge && t.person == person) t];
    return all.where((t) => t.passed == true).firstOrNull ?? all.where((t) => t.passed == null).firstOrNull ?? all.lastOrNull;
  }

  int passed(String challenge, Iterable<String> people) => people.where((p) => best(challenge, p)?.passed == true).length;
}

abstract class ClassPlay {
  Future<ChallengeBoard> board(String classId, {bool teacher = false});
  Future<void> save(String classId, Challenge c);
  Future<void> remove(String id);
  /// True for a right number; null for a report, which a teacher marks.
  Future<bool?> hand(String id, {String value = '', String report = ''});
  Future<void> mark(String tryId, num score, bool passed, String feedback);
  Future<List<({String id, String title})>> myReports();
  Future<({bool shown, List<Leader> rows})> leaders(String classId);
  Future<void> showLeaders(String classId, bool on);
}

class LiveClassPlay implements ClassPlay {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<ChallengeBoard> board(String classId, {bool teacher = false}) => asked(() async {
        final rows = (await _c.from('challenges').select().eq('class_id', classId).order('created_at', ascending: false)).cast<Map>();
        if (rows.isEmpty) return const ChallengeBoard();
        final ids = [for (final r in rows) '${r['id']}'];
        final keys = teacher ? {for (final k in (await _c.from('challenge_keys').select().inFilter('challenge_id', ids)).cast<Map>()) '${k['challenge_id']}': k} : const <String, Map>{};
        final tries = <Map>[];
        for (var from = 0;; from += 1000) {
          final page = (await _c.from('challenge_submissions').select('id,challenge_id,user_id,passed,score,report_id,feedback').inFilter('challenge_id', ids).order('created_at', ascending: true).order('id', ascending: true).range(from, from + 999)).cast<Map>();
          tries.addAll(page);
          if (page.length < 1000) break;
        }
        return ChallengeBoard(
          challenges: [
            for (final r in rows) Challenge(
              id: _t(r['id']), title: _t(r['title']), lab: _t(r['lab_id']), kind: _t(r['kind']), about: _t(r['instructions']), unit: _t(r['unit']), points: _n(r['points']).toInt(), badge: _t(r['badge']), target: _t(r['target']), due: DateTime.tryParse(_t(r['due_date'])),
              answer: keys[r['id']]?['answer'] == null ? null : _n(keys[r['id']]!['answer']), tolerance: _n(keys[r['id']]?['tolerance'])),
          ],
          tries: [for (final r in tries) ChallengeTry(id: _t(r['id']), challenge: _t(r['challenge_id']), person: _t(r['user_id']), passed: r['passed'] as bool?, score: _n(r['score']), report: _t(r['report_id']), feedback: _t(r['feedback']))],
        );
      });

  @override
  Future<void> save(String classId, Challenge c) => asked(() async {
        final f = {'class_id': classId, 'title': c.title.trim(), 'lab_id': c.lab, 'kind': c.kind, 'unit': c.unit.trim(), 'points': c.points, 'badge': c.badge.trim(), 'target': c.target, 'due_date': c.due?.toIso8601String().substring(0, 10), 'instructions': c.about.trim()};
        final row = c.id.isEmpty ? await _c.from('challenges').insert(f).select('id') : await _c.from('challenges').update(f).eq('id', c.id).select('id');
        if (row.isEmpty) throw const ActionFailure('Only the class\'s teachers can do this');
        await _c.from('challenge_keys').upsert({'challenge_id': row.first['id'], 'answer': c.kind == 'number' ? c.answer : null, 'tolerance': c.tolerance, 'mission': c.kind == 'mission' ? c.target : ''});
      });
  @override
  Future<void> remove(String id) => asked(() async { await _c.from('challenges').delete().eq('id', id); });
  @override
  Future<bool?> hand(String id, {String value = '', String report = ''}) => asked(() async =>
      ((await _c.rpc('submit_challenge', params: {'p_challenge': id, 'p_value': value, 'p_report': report.isEmpty ? null : report, 'p_mission': ''})) as Map)['passed'] as bool?);
  @override
  Future<void> mark(String tryId, num score, bool passed, String feedback) => asked(() async { await _c.rpc('mark_submission', params: {'p_id': tryId, 'p_score': score, 'p_passed': passed, 'p_feedback': feedback}); });
  @override
  Future<List<({String id, String title})>> myReports() => asked(() async => [
        for (final r in (await _c.from('lab_reports').select('id,title').eq('user_id', _c.auth.currentUser?.id ?? '').order('updated_at', ascending: false).limit(100)).cast<Map>()) (id: _t(r['id']), title: _t(r['title'])),
      ]);
  @override
  Future<({bool shown, List<Leader> rows})> leaders(String classId) => asked(() async {
        final c = await _c.from('classes').select('leaderboard').eq('id', classId).maybeSingle();
        final rows = (await _c.rpc('class_leaderboard', params: {'p_class': classId}) as List? ?? const []).whereType<Map>();
        int n(Object? v) => _n(v).toInt();
        return (shown: c?['leaderboard'] != false, rows: [for (final r in rows) (id: _t(r['user_id']), name: _t(r['full_name']), labs: n(r['labs']), exams: n(r['exams']), certificates: n(r['certificates']), lessons: n(r['lessons']), points: n(r['points']))]);
      });
  @override
  Future<void> showLeaders(String classId, bool on) => asked(() async {
        if ((await _c.from('classes').update({'leaderboard': on}).eq('id', classId).select('id')).isEmpty) throw const ActionFailure('Only the class\'s teachers can do this');
      });
}

class DemoClassPlay implements ClassPlay {
  static final shared = DemoClassPlay();
  /// The sample student, as in the sample classroom.
  static const me = 'p3';
  bool _shown = true;
  int _made = 0;
  final _all = <String, List<Challenge>>{
    'c1': [
      const Challenge(id: 'ch1', title: 'Build a circuit with 150 Ω total resistance', lab: 'circuit-studio', unit: 'Ω', badge: 'Circuit builder', answer: 150, tolerance: 1.5, about: 'Use resistors in series or in parallel. Measure the battery current and use R = V ÷ I.'),
      const Challenge(id: 'ch2', title: 'Find the concentration of the unknown acid', lab: 'titration-lab', kind: 'report', points: 20, about: 'Titrate the acid and write a lab report with your calculation.'),
    ],
  };
  final _tries = <ChallengeTry>[
    const ChallengeTry(id: 't1', challenge: 'ch1', person: 'p4', passed: true, score: 10),
    const ChallengeTry(id: 't2', challenge: 'ch2', person: 'p5', report: 'rp1'),
  ];
  @override
  Future<ChallengeBoard> board(String classId, {bool teacher = false}) async => ChallengeBoard(challenges: [...?_all[classId]], tries: [..._tries]);
  @override
  Future<void> save(String classId, Challenge c) async {
    final list = _all[classId] ??= [], i = list.indexWhere((x) => x.id == c.id);
    final x = Challenge(id: c.id.isEmpty ? 'n${++_made}' : c.id, title: c.title.trim(), lab: c.lab, kind: c.kind, about: c.about, unit: c.unit, points: c.points, badge: c.badge, target: c.target, due: c.due, answer: c.answer, tolerance: c.tolerance);
    i < 0 ? list.insert(0, x) : list[i] = x;
  }
  @override
  Future<void> remove(String id) async { for (final l in _all.values) { l.removeWhere((c) => c.id == id); } }
  @override
  Future<bool?> hand(String id, {String value = '', String report = ''}) async {
    final c = _all.values.expand((l) => l).firstWhere((c) => c.id == id), v = num.tryParse(value.replaceAll(',', '.'));
    if (c.kind == 'number' && v == null) throw const ActionFailure('Type a number');
    final ok = c.kind == 'report' ? null : (v! - (c.answer ?? 0)).abs() <= c.tolerance;
    _tries.add(ChallengeTry(id: 'n${++_made}', challenge: id, person: me, passed: ok, score: ok == true ? c.points : 0, report: report));
    return ok;
  }
  @override
  Future<void> mark(String tryId, num score, bool passed, String feedback) async {
    final i = _tries.indexWhere((t) => t.id == tryId), t = _tries[i];
    _tries[i] = ChallengeTry(id: t.id, challenge: t.challenge, person: t.person, passed: passed, score: score, report: t.report, feedback: feedback);
  }
  @override
  Future<List<({String id, String title})>> myReports() async => const [(id: 'rp1', title: 'Pendulum: what changes the time of one swing')];
  @override
  Future<({bool shown, List<Leader> rows})> leaders(String classId) async => (shown: _shown, rows: const <Leader>[
        (id: 'p4', name: 'Natnael Kebede', labs: 5, exams: 2, certificates: 1, lessons: 4, points: 140),
        (id: 'p3', name: 'Liya Tesfaye', labs: 6, exams: 1, certificates: 1, lessons: 2, points: 120),
        (id: 'p5', name: 'Ruth Mekonnen', labs: 0, exams: 0, certificates: 0, lessons: 0, points: 0),
      ]);
  @override
  Future<void> showLeaders(String classId, bool on) async => _shown = on;
}

ClassPlay classPlay() => AppConfig.live ? LiveClassPlay() : DemoClassPlay.shared;
