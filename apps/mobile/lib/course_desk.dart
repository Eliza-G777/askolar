/// Writing a whole course on the phone: its weeks, lessons, homework and files. A save sends the course as one piece
/// (save_course_v2), so everything the phone does not show is kept as it was read, and what somebody changed meanwhile on a
/// computer is read again and kept too.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'services.dart';
import 'tutor_courses.dart' show newRowId;

/// One row of the database: a course, a week, a lesson or homework.
typedef Piece = Map<String, dynamic>;
List<Piece> _rows(Object? v) => [for (final r in v as List? ?? const []) if (r is Map) r.cast<String, dynamic>()];
bool _same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);
String _id(Piece r) => '${r['id']}';

/// A course in pieces, as the database keeps them. Their order is the order they are shown in.
class CourseParts {
  CourseParts({required this.course, List<Piece>? units, List<Piece>? lessons, List<Piece>? work}) : units = units ?? [], lessons = lessons ?? [], work = work ?? [];
  final Piece course;
  final List<Piece> units, lessons, work;

  String get id => _id(course);
  String get title => '${course['title'] ?? ''}';
  bool get published => course['published'] == true;

  CourseParts copy() {
    List<Piece> all(List<Piece> l) => _rows(jsonDecode(jsonEncode(l)));
    return CourseParts(course: (jsonDecode(jsonEncode(course)) as Map).cast<String, dynamic>(), units: all(units), lessons: all(lessons), work: all(work));
  }

  /// A new course: a draft with one empty week.
  factory CourseParts.fresh({required String owner, required String week}) => CourseParts(course: {
        'id': newRowId(), 'title': '', 'code': '', 'subject_id': '', 'grade': '', 'description': '', 'color': '#1f3f99', 'published': false, 'position': 0, 'meets': '', 'syllabus': <String, dynamic>{}, 'instructor_id': owner.isEmpty ? null : owner, 'term_id': null,
      }, units: [newWeek(week)]);

  static Piece newWeek(String title) => {'id': newRowId(), 'title': title, 'summary': '', 'starts_on': null};
  static Piece newLesson(String? week) => {
        'id': newRowId(), 'unit_id': week, 'title': '', 'kind': 'lesson', 'minutes': 45, 'body': '', 'video_url': '', 'slides_url': '', 'slides': '', 'transcript': '', 'takeaways': '', 'resources': '', 'lab_id': '',
        'exam_id': null, 'room': '', 'lecturer_id': null, 'scheduled_at': null, 'release_at': null,
      };
  static Piece newWork() => {'id': newRowId(), 'title': '', 'instructions': '', 'due_date': null, 'points': 10, 'published': true};

  /// Each week with its lessons; lessons outside any week come last, under null.
  List<({Piece? week, List<Piece> lessons})> get outline {
    final known = {for (final u in units) _id(u)}, loose = [for (final l in lessons) if (!known.contains('${l['unit_id']}')) l];
    return [for (final u in units) (week: u, lessons: [for (final l in lessons) if ('${l['unit_id']}' == _id(u)) l]), if (loose.isNotEmpty) (week: null, lessons: loose)];
  }

  /// One lesson one place up or down; at the edge of a week it goes into the next one.
  void moveLesson(String id, int by) {
    final groups = [for (final g in outline) (week: g.week, lessons: [...g.lessons])];
    final g = groups.indexWhere((x) => x.lessons.any((l) => _id(l) == id));
    if (g < 0) return;
    final i = groups[g].lessons.indexWhere((l) => _id(l) == id), l = groups[g].lessons.removeAt(i), to = i + by;
    if (to >= 0 && to <= groups[g].lessons.length) {
      groups[g].lessons.insert(to, l);
    } else {
      final other = g + by;
      if (other < 0 || other >= groups.length || groups[other].week == null) return;
      l['unit_id'] = _id(groups[other].week!);
      by < 0 ? groups[other].lessons.add(l) : groups[other].lessons.insert(0, l);
    }
    lessons..clear()..addAll([for (final x in groups) ...x.lessons]);
  }

  bool canMoveLesson(String id, int by) {
    final o = outline, g = o.indexWhere((x) => x.lessons.any((l) => _id(l) == id));
    if (g < 0) return false;
    final to = o[g].lessons.indexWhere((l) => _id(l) == id) + by;
    return to >= 0 && to < o[g].lessons.length || g + by >= 0 && g + by < o.length && o[g + by].week != null;
  }

  static void moveRow(List<Piece> l, String id, int by) {
    final i = l.indexWhere((r) => _id(r) == id), to = i + by;
    if (i >= 0 && to >= 0 && to < l.length) l.insert(to, l.removeAt(i));
  }

  /// A week goes; its lessons stay, outside any week.
  void dropWeek(String id) {
    units.removeWhere((u) => _id(u) == id);
    for (final l in lessons) { if ('${l['unit_id']}' == id) l['unit_id'] = null; }
  }

  /// What was changed here ([mine] against [base], the course as it was read), put on top of [now], the course as it is.
  static CourseParts merge(CourseParts base, CourseParts mine, CourseParts now) {
    final out = CourseParts(course: _onTop(base.course, mine.course, now.course), units: mergeRows(base.units, mine.units, now.units), lessons: mergeRows(base.lessons, mine.lessons, now.lessons), work: mergeRows(base.work, mine.work, now.work));
    final weeks = {for (final u in out.units) _id(u)};
    for (final l in out.lessons) { if (l['unit_id'] != null && !weeks.contains('${l['unit_id']}')) l['unit_id'] = null; }
    return out;
  }

  static Piece _onTop(Piece base, Piece mine, Piece now) => {...now, for (final e in mine.entries) if (!_same(base[e.key], e.value)) e.key: e.value};

  /// The same for a list: rows added, changed, moved or taken away on either side.
  static List<Piece> mergeRows(List<Piece> base, List<Piece> mine, List<Piece> now) {
    final was = {for (final r in base) _id(r): r}, here = {for (final r in mine) _id(r): r}, there = {for (final r in now) _id(r): r};
    final out = <String, Piece>{};
    for (final m in mine) {
      final id = _id(m), b = was[id], n = there[id];
      if (n != null) {
        out[id] = b == null ? {...n, ...m} : _onTop(b, m, n);
      } else if (b == null || !_same({...b, 'position': 0}, {...m, 'position': 0})) {
        out[id] = m;   // new here, or changed here after it was taken away there
      }
    }
    for (final n in now) { if (!was.containsKey(_id(n)) && !here.containsKey(_id(n))) out[_id(n)] = n; }
    // whoever changed the order decides it; the other side's new rows stand after the row they were put after
    final mineOrder = [for (final r in mine) if (was.containsKey(_id(r))) _id(r)], baseOrder = [for (final r in base) if (here.containsKey(_id(r))) _id(r)];
    final moved = !_same(mineOrder, baseOrder), first = moved ? mine : now, second = moved ? now : mine;
    final order = [for (final r in first) _id(r)];
    for (var i = 0; i < second.length; i++) {
      final id = _id(second[i]);
      if (!order.contains(id)) order.insert(i == 0 ? 0 : order.indexOf(_id(second[i - 1])) + 1, id);
    }
    return [for (final id in order) ?out[id]];
  }

  Map<String, dynamic> toParams() => {'p_course': course, 'p_units': units, 'p_lessons': lessons, 'p_assignments': work, 'p_sections': null};
}

/// A line of "Readings and resources": a title with a link, or words alone.
typedef Reading = ({String title, String url});
List<Reading> readings(String text) => [
      for (final line in text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty))
        line.contains('|') ? (title: line.split('|').first.trim(), url: line.split('|')[1].trim()) : line.startsWith(RegExp('https?://', caseSensitive: false)) ? (title: '', url: line) : (title: line, url: ''),
    ];
String readingsText(List<Reading> all) => [for (final r in all) r.url.isEmpty ? r.title : r.title.isEmpty ? r.url : '${r.title.replaceAll('|', '/')} | ${r.url}'].join('\n');

/// A recording or a PDF in the tutor's private folder.
class DeskFile {
  const DeskFile({required this.id, required this.title, this.kind = 'video', this.path = '', this.size = 0, this.shown = false, this.lesson});
  final String id, title, kind, path;
  final int size;
  final bool shown;
  final String? lesson;
  bool get pdf => kind == 'pdf';
  /// A class recording stays with its class, and an introduction with the profile.
  bool get movable => kind != 'class' && kind != 'intro';
  factory DeskFile.fromJson(Piece j) => DeskFile(id: _id(j), title: '${j['title'] ?? ''}', kind: '${j['kind'] ?? 'video'}', path: '${j['path'] ?? ''}', size: (j['size_bytes'] as num?)?.toInt() ?? 0, shown: j['published'] == true, lesson: j['lesson_id'] as String?);
  DeskFile with_({bool? shown, String? lesson, bool loose = false}) => DeskFile(id: id, title: title, kind: kind, path: path, size: size, shown: shown ?? this.shown, lesson: loose ? null : lesson ?? this.lesson);
}

/// A course in a teacher's list.
class CourseLine {
  const CourseLine({required this.id, required this.title, this.grade = '', this.published = false, this.mine = true});
  final String id, title, grade;
  final bool published;
  /// This person made it, or teaches it.
  final bool mine;
}

abstract class CourseDesk {
  /// The most a phone sends as one file: it is read into memory first.
  static const maxBytes = 50 * 1024 * 1024;
  static const mimes = {'pdf': 'application/pdf', 'mp4': 'video/mp4', 'webm': 'video/webm'};

  bool get isDemo;
  /// Null when the course is gone.
  Future<CourseParts?> read(String id);
  Future<void> write(CourseParts p);
  /// The courses a teacher may write in: their own, and their school's.
  Future<List<CourseLine>> list({String schoolId = ''});
  /// Whether this person may publish a course.
  Future<bool> canPublish();
  Future<List<DeskFile>> files();
  Future<void> addFile({required String name, required String type, required Uint8List bytes, required String lesson});
  /// Puts a file in a lesson, or takes it out of one.
  Future<void> placeFile(String id, String? lesson);
  Future<void> showFile(String id, bool on);
  Future<void> removeFile(DeskFile f);

  /// Saves what was changed since [base] was read, on top of the course as it is now, and gives back what is saved.
  /// Sending the same change twice does no harm.
  Future<CourseParts> save(CourseParts base, CourseParts mine) async {
    final now = await read(mine.id), out = now == null ? mine.copy() : CourseParts.merge(base, mine, now);
    await write(out);
    return out;
  }
}

class LiveDesk extends CourseDesk {
  static const _bucket = 'studio-files', _wait = Duration(seconds: 40);
  SupabaseClient get _c => Supabase.instance.client;
  String get _me => _c.auth.currentUser?.id ?? '';
  @override
  bool get isDemo => false;

  Future<T> _say<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<CourseParts?> read(String id) async {
    final course = await _c.from('courses').select().eq('id', id).maybeSingle().timeout(_wait);
    if (course == null) return null;
    final got = await Future.wait([
      _c.from('course_units').select().eq('course_id', id).order('position', ascending: true),
      _c.from('lessons').select().eq('course_id', id).order('position', ascending: true),
      _c.from('assignments').select().eq('course_id', id).order('position', ascending: true),
    ]).timeout(_wait);
    return CourseParts(course: course, units: _rows(got[0]), lessons: _rows(got[1]), work: _rows(got[2]));
  }

  @override
  Future<List<CourseLine>> list({String schoolId = ''}) async {
    final rows = await _c.from('courses').select('id,title,grade,published,created_by,instructor_id').filter('tutor_id', 'is', null)
        .or(['created_by.eq.$_me', 'instructor_id.eq.$_me', if (schoolId.isNotEmpty) 'school_id.eq.$schoolId'].join(',')).order('title', ascending: true).limit(200).timeout(_wait);
    return [for (final r in rows) CourseLine(id: _id(r), title: '${r['title'] ?? ''}', grade: '${r['grade'] ?? ''}', published: r['published'] == true, mine: r['created_by'] == _me || r['instructor_id'] == _me)];
  }

  @override
  Future<void> write(CourseParts p) => _say(() => _c.rpc('save_course_v2', params: p.toParams()).timeout(_wait));

  @override
  Future<bool> canPublish() async {
    final rows = await _c.from('tutor_profiles').select('status').eq('user_id', _me).timeout(_wait);
    // somebody without a tutor profile is a teacher of a school, who publishes there
    return rows.isEmpty || rows.first['status'] == 'approved';
  }

  @override
  Future<List<DeskFile>> files() async => [for (final r in _rows(await _c.rpc('my_files').timeout(_wait))) DeskFile.fromJson(r)];

  @override
  Future<void> addFile({required String name, required String type, required Uint8List bytes, required String lesson}) async {
    final mime = CourseDesk.mimes[type]!, path = '$_me/${newRowId()}.$type';
    await _c.storage.from(_bucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
    try {
      await _say(() => _c.rpc('register_file', params: {
            'p_kind': type == 'pdf' ? 'pdf' : 'video', 'p_path': path, 'p_mime': mime, 'p_size': bytes.length, 'p_seconds': null, 'p_title': name, 'p_lesson': lesson, 'p_trim_start': 0, 'p_trim_end': null,
          }));
    } catch (_) {
      try { await _c.storage.from(_bucket).remove([path]); } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> placeFile(String id, String? lesson) => _say(() async => _c.rpc('attach_file_to_lesson', params: {'p_id': id, 'p_lesson': lesson}));
  @override
  Future<void> showFile(String id, bool on) => _say(() async => _c.rpc('set_file_published', params: {'p_id': id, 'p_published': on}));
  @override
  Future<void> removeFile(DeskFile f) async {
    await _say(() async => _c.rpc('delete_file', params: {'p_id': f.id}));
    try { await _c.storage.from(_bucket).remove([f.path]); } catch (_) {}
  }
}

/// Labelled samples, kept in memory only.
class DemoDesk extends CourseDesk {
  final courses = <String, CourseParts>{};
  final kept = <DeskFile>[const DeskFile(id: 'df1', title: 'Safety in the lab', kind: 'pdf', size: 240000)];

  /// The sample courses of [DemoMarket], written out.
  static CourseParts _sample(String id) {
    final chem = id == 'demo-c-chem', w = ['$id-w1', '$id-w2'];
    Piece lesson(int n, String week, String title, {String body = '', String lab = ''}) => {...CourseParts.newLesson(week), 'id': '$id-l$n', 'title': title, 'body': body, 'lab_id': lab};
    return CourseParts(
      course: {...CourseParts.fresh(owner: 'demo', week: '').course, 'id': id, 'title': chem ? 'Demo: Chemistry you can see' : 'Demo: Python from zero', 'subject_id': chem ? 'chemistry' : 'coding', 'grade': chem ? 'Grade 10' : 'Grade 9', 'published': chem, 'meets': chem ? 'Saturdays, 10:00' : 'Wednesdays, 17:00',
        'description': chem ? 'Every topic starts with a lab you do yourself, then the theory behind it.' : 'Write your first programs, with no computer experience needed.'},
      units: [{'id': w[0], 'title': chem ? 'Week 1: Reactions' : 'Week 1', 'summary': '', 'starts_on': null}, if (chem) {'id': w[1], 'title': 'Week 2: Acids and bases', 'summary': '', 'starts_on': null}],
      lessons: chem
          ? [lesson(1, w[0], 'Atoms are kept', body: 'Count the atoms on both sides.'), lesson(2, w[0], 'Balancing equations', lab: 'balance-equations'), lesson(3, w[1], 'The pH scale', lab: 'ph-scale'), lesson(4, w[1], 'Titration', lab: 'titration-lab')]
          : [lesson(1, w[0], 'Hello, computer'), lesson(2, w[0], 'Boxes for numbers'), lesson(3, w[0], 'Doing it again')],
      work: [if (chem) {...CourseParts.newWork(), 'id': '$id-a1', 'title': 'Five equations to balance'}],
    );
  }

  @override
  bool get isDemo => true;
  @override
  Future<CourseParts?> read(String id) async => (courses[id] ?? _known(id))?.copy();
  @override
  Future<List<CourseLine>> list({String schoolId = ''}) async => [
        for (final id in {...courses.keys, 'demo-c-chem', 'demo-c-py'})
          if (await read(id) case final c?) CourseLine(id: id, title: c.title, grade: '${c.course['grade'] ?? ''}', published: c.published, mine: id != 'demo-c-py'),
      ];
  CourseParts? _known(String id) => const ['demo-c-chem', 'demo-c-py'].contains(id) ? _sample(id) : null;
  @override
  Future<void> write(CourseParts p) async => courses[p.id] = p.copy();
  @override
  Future<bool> canPublish() async => true;
  @override
  Future<List<DeskFile>> files() async => [...kept];
  @override
  Future<void> addFile({required String name, required String type, required Uint8List bytes, required String lesson}) async =>
      kept.add(DeskFile(id: newRowId(), title: name, kind: type == 'pdf' ? 'pdf' : 'video', size: bytes.length, lesson: lesson));
  void _put(String id, DeskFile Function(DeskFile) f) { final i = kept.indexWhere((x) => x.id == id); if (i >= 0) kept[i] = f(kept[i]); }
  @override
  Future<void> placeFile(String id, String? lesson) async => _put(id, (f) => f.with_(lesson: lesson, loose: lesson == null));
  @override
  Future<void> showFile(String id, bool on) async => _put(id, (f) => f.with_(shown: on));
  @override
  Future<void> removeFile(DeskFile f) async => kept.removeWhere((x) => x.id == f.id);
}

final _demo = DemoDesk();
/// The person's own when connected, samples when not.
CourseDesk courseDesk() => AppConfig.live ? LiveDesk() : _demo;
