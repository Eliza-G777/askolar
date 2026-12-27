/// Courses a person keeps on the phone to read without a network, and the lessons they mark as done while there is none.
/// The texts go when they sign out; marks that wait stay under the account that made them until the server has them.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'offline.dart';
import 'services.dart';

class LessonShelf extends ChangeNotifier {
  LessonShelf(this._prefs, this.store, {required this.owner});
  final SharedPreferences _prefs;
  final OfflineStore store;
  final Profile? Function() owner;

  String _list(String who) => 'shelf.$who';
  String _wait(String who) => 'lessonmarks.$who';
  String _seen(String who, String course) => 'lessondone.$who.$course';
  static String _file(String who, String course) => 'course_${base64Url.encode(utf8.encode('$who|$course'))}.json';

  List _json(String key) {
    try {
      return jsonDecode(_prefs.getString(key) ?? '[]') as List;
    } catch (_) {
      return const [];
    }
  }

  /// The courses kept for the person using the app, the newest first.
  List<CourseInfo> get courses {
    final who = owner();
    return who == null ? const [] : [
      for (final c in _json(_list(who.id)).whereType<Map>())
        CourseInfo(id: '${c['id']}', title: '${c['title']}', subject: '${c['subject']}', grade: '${c['grade']}', description: '${c['description']}', color: (c['color'] as num).toInt()),
    ];
  }

  bool has(String courseId) => courses.any((c) => c.id == courseId);

  Future<void> _saveList(String who, List<CourseInfo> l) => _prefs.setString(_list(who),
      jsonEncode([for (final c in l) {'id': c.id, 'title': c.title, 'subject': c.subject, 'grade': c.grade, 'description': c.description, 'color': c.color}]));

  Future<void> keep(CourseInfo course, List<CourseWeek> weeks) async {
    final who = owner();
    if (who == null) return;
    await store.write(_file(who.id, course.id), jsonEncode([
      for (final w in weeks) {
        'title': w.title,
        'lessons': [for (final l in w.lessons) {
          'id': l.id, 'course_id': l.courseId, 'title': l.title, 'courses': {'title': l.course}, 'scheduled_at': l.at?.toUtc().toIso8601String(), 'room': l.room,
          'minutes': l.minutes, 'body': l.body, 'takeaways': l.takeaways, 'slides_url': l.slidesUrl, 'video_url': l.videoUrl, 'lab_id': l.labId,
        }],
      },
    ]));
    if (owner()?.id != who.id) return;   // signed out while it was being written: nothing is listed for the next person
    await _saveList(who.id, [course, ...courses.where((c) => c.id != course.id)]);
    notifyListeners();
  }

  Future<void> drop(String courseId) async {
    final who = owner();
    if (who == null) return;
    await _saveList(who.id, courses.where((c) => c.id != courseId).toList());
    await store.write(_file(who.id, courseId), '[]');
    notifyListeners();
  }

  Future<List<CourseWeek>?> _read(String who, String courseId) async {
    try {
      final rows = jsonDecode(await store.read(_file(who, courseId)) ?? '[]') as List;
      final weeks = [
        for (final w in rows.cast<Map>())
          CourseWeek('${w['title']}', [for (final l in w['lessons'] as List) Lecture.fromRow((l as Map).cast<String, dynamic>())]),
      ];
      return weeks.isEmpty ? null : weeks;
    } catch (_) {
      return null;
    }
  }

  /// The course from the server; a kept copy follows what the teacher changed. Without a network: the kept copy.
  Future<List<CourseWeek>> load(CourseInfo course, Future<List<CourseWeek>> Function() ask) async {
    final who = owner();
    if (who == null || !has(course.id)) return ask();
    try {
      final now = await ask();
      if (owner()?.id == who.id && now.isNotEmpty) {
        try {
          await keep(course, now);
        } catch (_) {}   // a full phone must not stop the reading
      }
      return now;
    } catch (_) {
      final kept = await _read(who.id, course.id);
      if (kept == null) rethrow;
      return kept;
    }
  }

  // ---------- lessons marked as done ----------

  /// Marks not sent yet: lesson id to (course, done).
  Map<String, (String, bool)> _marks(String who) => {
        for (final m in _json(_wait(who)).whereType<List>())
          if (m.length == 3) '${m[0]}': ('${m[1]}', m[2] == true),
      };

  Future<void> _saveMarks(String who, Map<String, (String, bool)> m) =>
      m.isEmpty ? _prefs.remove(_wait(who)) : _prefs.setString(_wait(who), jsonEncode([for (final e in m.entries) [e.key, e.value.$1, e.value.$2]]));

  int get waiting => owner() == null ? 0 : _marks(owner()!.id).length;

  /// What the account says, with the marks still waiting here on top. Without a network: what the account said last.
  Future<Set<String>> done(String courseId, Future<Set<String>> Function() ask) async {
    final who = owner();
    if (who == null) return ask();
    Set<String> now;
    try {
      now = {...await ask()};
      await _prefs.setStringList(_seen(who.id, courseId), now.toList());
    } catch (_) {
      final last = _prefs.getStringList(_seen(who.id, courseId));
      if (last == null) rethrow;
      now = last.toSet();
    }
    for (final e in _marks(who.id).entries) {
      if (e.value.$1 == courseId) e.value.$2 ? now.add(e.key) : now.remove(e.key);
    }
    return now;
  }

  /// Marks a lesson. True when the account has it, false when it waits on the phone. A refusal by the server is thrown.
  Future<bool> mark(Lecture l, bool isDone, Future<void> Function(Lecture, bool) send) async {
    final who = owner();
    if (who == null) {
      await send(l, isDone);
      return true;
    }
    await _saveMarks(who.id, _marks(who.id)..[l.id] = (l.courseId, isDone));
    try {
      await send(l, isDone);
    } catch (e) {
      if (!isNetworkProblem(e)) {
        await _sent(who.id, l.id, isDone);
        rethrow;
      }
      notifyListeners();
      return false;
    }
    await _sent(who.id, l.id, isDone);
    return true;
  }

  Future<void> _sent(String who, String lesson, bool isDone) async {
    final m = _marks(who);
    if (m[lesson]?.$2 == isDone) await _saveMarks(who, m..remove(lesson));   // changed again meanwhile: the newer one still waits
  }

  Future<void>? _sending;

  /// Sends the marks that wait. Stops at the first that finds no network; one the server refuses is dropped (the lesson is gone).
  Future<void> flush(Future<void> Function(Profile, Lecture, bool) send) => _sending ??= _flush(send).whenComplete(() => _sending = null);

  Future<void> _flush(Future<void> Function(Profile, Lecture, bool) send) async {
    await null;
    final who = owner();
    if (who == null) return;
    final m = _marks(who.id);
    if (m.isEmpty) return;
    for (final e in m.entries) {
      if (owner()?.id != who.id) return;
      try {
        await send(who, Lecture(id: e.key, courseId: e.value.$1, title: '', course: ''), e.value.$2);
      } catch (x) {
        if (isNetworkProblem(x)) return;
      }
      await _sent(who.id, e.key, e.value.$2);
    }
    notifyListeners();
  }

  /// On sign-out: the texts and what was known about progress go; marks still waiting stay for the account that made them.
  Future<void> forget() async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith('shelf.') || k.startsWith('lessondone.')).toList()) {
      await _prefs.remove(k);
    }
    await store.clear();
    notifyListeners();
  }
}
