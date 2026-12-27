/// A learner's levels and certificates: Explorer, Investigator and Scientist in each subject. The database counts the labs and exams and
/// gives the certificates (certificate_status, claim_certificates); the app asks and shows.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';

/// Where the person stands in one subject.
class SubjectLevel {
  const SubjectLevel({required this.subject, this.labs = 0, this.opened = 0, this.done = 0, this.passed = 0, this.best = 0, this.level = 0});
  final String subject;
  final int labs, opened, done, passed, level;
  /// The average of the best results in passed exams.
  final double best;

  factory SubjectLevel.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return SubjectLevel(subject: '${j['subject_id'] ?? ''}', labs: n('labs_total'), opened: n('labs_opened'), done: n('labs_completed'), passed: n('exams_passed'),
        best: (j['avg_best'] as num?)?.toDouble() ?? 0, level: n('level'));
  }

  /// How far the next level is, from 0 to 1. The rules are the database's own (certificate_status).
  double get toNext {
    if (level >= 3 || labs == 0) return level >= 3 ? 1 : 0;
    double part(num a, num b) => (a / b).clamp(0, 1).toDouble();
    return switch (level) {
      0 => part(opened, labs),
      1 => (part(done, labs) * labs + part(passed, 1)) / (labs + 1),
      _ => (part(passed, 2) + part(best, 85)) / 2,
    };
  }

  /// Certificates earned here and not collected yet.
  bool waiting(Iterable<Certificate> mine) => [for (var l = 1; l <= level; l++) l].any((l) => !mine.any((c) => c.subjectId == subject && c.level == l));
}

abstract class LevelSource {
  Future<List<SubjectLevel>> levels();
  Future<List<Certificate>> mine();
  /// What the database says about a certificate's code; null when there is none. Anyone may ask, signed in or not.
  Future<CheckedCertificate?> check(String code);
  /// Asks for every certificate that is earned. The database decides, and gives each only once.
  Future<void> collect();
}

/// A certificate somebody checked by its code, and whose it is.
class CheckedCertificate {
  const CheckedCertificate({required this.name, required this.certificate});
  final String name;
  final Certificate certificate;
  static CheckedCertificate? fromJson(Object? j) =>
      j is Map && j['valid'] == true ? CheckedCertificate(name: '${j['full_name'] ?? ''}', certificate: Certificate.fromJson(j.cast<String, dynamic>())) : null;
}

class LiveLevels implements LevelSource {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<List<SubjectLevel>> levels() async => [
        for (final r in (await _c.rpc('certificate_status')) as List? ?? const [])
          if (r is Map && ((r['labs_total'] as num?) ?? 0) > 0) SubjectLevel.fromJson(r.cast<String, dynamic>()),
      ];

  @override
  Future<List<Certificate>> mine() async {
    final me = _c.auth.currentUser?.id;
    if (me == null) return const [];
    final rows = await _c.from('certificates').select('code,subject_id,level,issued_at,title,place,team').eq('user_id', me).order('issued_at', ascending: false).limit(50);
    return [for (final r in rows) Certificate.fromJson(r)];
  }

  @override
  Future<void> collect() async => _c.rpc('claim_certificates');

  @override
  Future<CheckedCertificate?> check(String code) async => CheckedCertificate.fromJson(await _c.rpc('verify_certificate', params: {'p_code': code.trim()}));
}

class DemoLevels implements LevelSource {
  final _mine = <Certificate>[Certificate(code: 'BRS-PHYS-1-7C1D2E', subjectId: 'physics', issuedAt: DateTime(2026, 12, 5))];

  @override
  Future<List<SubjectLevel>> levels() async => const [
        SubjectLevel(subject: 'physics', labs: 9, opened: 9, done: 6, passed: 1, best: 80, level: 1),
        SubjectLevel(subject: 'biology', labs: 7, opened: 7, done: 2, level: 1),
        SubjectLevel(subject: 'chemistry', labs: 5, opened: 2, done: 1),
      ];

  @override
  Future<List<Certificate>> mine() async => [..._mine];

  @override
  Future<CheckedCertificate?> check(String code) async {
    final c = _mine.where((c) => c.code == code.trim().toUpperCase()).firstOrNull;
    return c == null ? null : CheckedCertificate(name: 'Liya Tesfaye', certificate: c);
  }

  @override
  Future<void> collect() async {
    if (!_mine.any((c) => c.subjectId == 'biology')) _mine.insert(0, Certificate(code: 'BRS-BIOL-1-3A9F0B', subjectId: 'biology', issuedAt: DateTime.now()));
  }
}

LevelSource levelSource() => AppConfig.live ? LiveLevels() : DemoLevels();
