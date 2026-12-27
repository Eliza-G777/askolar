import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// An exam begun on this phone and not handed in: when it began, the answers so far, and the attempts already used at that moment.
class KeptExam {
  const KeptExam({required this.started, required this.answers, required this.used});
  final DateTime started;
  final Map<String, int> answers;
  final int used;

  /// Time has run out. An exam without a time limit never does.
  bool over(int minutes) => minutes > 0 && DateTime.now().difference(started).inSeconds >= minutes * 60;
}

/// Exam answers, written to the phone at every tap, for the person who gave them only. A phone that closes the app, an empty
/// battery or a lost network then costs a student nothing; the clock goes on all the same.
class ExamKeeper {
  ExamKeeper(this._prefs, {required this.owner});
  final SharedPreferences _prefs;
  final Profile? Function() owner;

  String? _key(String examId) => owner() == null ? null : 'exam.${owner()!.id}.$examId';

  KeptExam? read(String examId) {
    final k = _key(examId), raw = k == null ? null : _prefs.getString(k);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map;
      return KeptExam(started: DateTime.parse(j['started'] as String), used: j['used'] as int, answers: {for (final e in (j['answers'] as Map).entries) '${e.key}': e.value as int});
    } catch (_) {
      return null;
    }
  }

  Future<void> keep(String examId, KeptExam x) async {
    final k = _key(examId);
    if (k != null) await _prefs.setString(k, jsonEncode({'started': x.started.toUtc().toIso8601String(), 'used': x.used, 'answers': x.answers}));
  }

  Future<void> drop(String examId) async {
    final k = _key(examId);
    if (k != null) await _prefs.remove(k);
  }
}
