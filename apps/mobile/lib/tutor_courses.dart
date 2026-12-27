/// Tutors' own courses: finding one, seeing what it covers, and a student's place in it. The database decides everything
/// (backend/supabase/migrations/*_askolar_tutor_courses.sql); the app asks and shows.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
List<Map<String, dynamic>> _rows(Object? v) => [for (final r in v as List? ?? const []) if (r is Map) r.cast<String, dynamic>()];

/// The card of one course: what the lists show.
class TutorCourse {
  const TutorCourse({required this.info, this.tutorUsername = '', this.tutorName = '', this.meets = '', this.open = true, this.weeks = 0, this.lectures = 0, this.students = 0, this.priceMinor = 0, this.currency = 'ETB'});
  final CourseInfo info;
  final String tutorUsername, tutorName, meets, currency;
  final bool open;
  final int weeks, lectures, students, priceMinor;
  String get id => info.id;

  /// "450 ETB", or nothing for a course without a price.
  String get price => priceMinor <= 0 ? '' : '${priceMinor % 100 == 0 ? priceMinor ~/ 100 : (priceMinor / 100).toStringAsFixed(2)} $currency';

  factory TutorCourse.fromJson(Map<String, dynamic> j) {
    final p = j['price'];
    return TutorCourse(info: CourseInfo.fromRow(j), tutorUsername: '${j['tutor_username'] ?? ''}', tutorName: '${j['tutor_name'] ?? ''}', meets: '${j['meets'] ?? ''}', open: j['open'] != false,
        weeks: _int(j['weeks']), lectures: _int(j['lectures']), students: _int(j['students']), priceMinor: p is Map ? _int(p['amount_minor']) : 0, currency: p is Map ? '${p['currency'] ?? 'ETB'}' : 'ETB');
  }

  bool matches(String q, String subject) =>
      (subject.isEmpty || info.subject == subject) && (q.isEmpty || '${info.title} $tutorName ${info.description} ${info.grade}'.toLowerCase().contains(q.toLowerCase()));
}

/// Everything a visitor may see of one course before having a place: its aims, and the titles of its weeks and lectures.
class TutorCourseDetail {
  const TutorCourseDetail({required this.course, this.syllabus = const {}, this.weeks = const [], this.places = const {}, this.mine = false});
  final TutorCourse course;
  final Map<String, String> syllabus;
  /// Each week's title, its summary, and its lectures (title, minutes).
  final List<({String title, String summary, List<(String, int)> lectures})> weeks;
  /// The places of this person and of their linked children: person id to state.
  final Map<String, String> places;
  /// The person runs this course.
  final bool mine;

  factory TutorCourseDetail.fromJson(Map<String, dynamic> j) {
    final lessons = _rows(j['lessons']);
    (String, int) line(Map<String, dynamic> l) => ('${l['title'] ?? ''}', _int(l['minutes']));
    final units = _rows(j['units']), known = {for (final u in units) '${u['id']}'};
    final loose = [for (final l in lessons) if (!known.contains('${l['unit_id']}')) line(l)];
    final syl = j['syllabus'];
    return TutorCourseDetail(
      course: TutorCourse.fromJson(j), mine: j['mine'] == true,
      syllabus: {if (syl is Map) for (final e in syl.entries) if ('${e.value ?? ''}'.trim().isNotEmpty) '${e.key}': '${e.value}'.trim()},
      weeks: [
        for (final u in units) (title: '${u['title'] ?? ''}', summary: '${u['summary'] ?? ''}', lectures: [for (final l in lessons) if ('${l['unit_id']}' == '${u['id']}') line(l)]),
        if (loose.isNotEmpty) (title: '', summary: '', lectures: loose),
      ],
      places: {for (final p in _rows(j['places'])) '${p['user_id']}': '${p['status']}'},
    );
  }
}

/// One place in a course: my own, or a linked child's.
class CoursePlace {
  const CoursePlace({required this.course, required this.userId, required this.status, this.student = '', this.done = 0});
  final TutorCourse course;
  final String userId, status, student;
  final int done;
  CoursePlace copyWith(String s) => CoursePlace(course: course, userId: userId, status: s, student: student, done: done);
  factory CoursePlace.fromJson(Map<String, dynamic> j) => CoursePlace(course: TutorCourse.fromJson(j), userId: '${j['user_id']}', status: '${j['status']}', student: '${j['student'] ?? ''}', done: _int(j['done']));
  bool get waiting => status == 'invited' || status == 'requested';
}

/// A course the tutor runs, with what waits there for an answer.
class OwnCourse {
  const OwnCourse({required this.course, this.waiting = 0, this.toConfirm = 0, this.published = true});
  final TutorCourse course;
  final int waiting, toConfirm;
  final bool published;
  factory OwnCourse.fromJson(Map<String, dynamic> j) => OwnCourse(course: TutorCourse.fromJson(j), waiting: _int(j['waiting']), toConfirm: _int(j['to_confirm']), published: j['published'] != false);
}

/// One person of a tutor's course, as the tutor may see them: a short name, a grade and their progress here.
class CoursePerson {
  const CoursePerson({required this.userId, required this.name, required this.status, this.grade = '', this.note = '', this.done = 0, this.feeMet = true});
  final String userId, name, status, grade, note;
  final int done;
  final bool feeMet;
  factory CoursePerson.fromJson(Map<String, dynamic> j) => CoursePerson(userId: '${j['user_id']}', name: '${j['name'] ?? ''}', status: '${j['status']}', grade: '${j['grade'] ?? ''}',
      note: '${j['note'] ?? ''}', done: _int(j['done']), feeMet: j['fee_met'] != false);
}

abstract class CourseMarket {
  /// A tutor's own courses.
  Future<List<OwnCourse>> own();
  /// The people of one of the tutor's own courses.
  Future<List<CoursePerson>> people(String courseId);
  bool get isDemo;
  /// The open courses of listed tutors, or of one tutor.
  Future<List<TutorCourse>> courses({String? tutor});
  /// Null when the course is not open to this person.
  Future<TutorCourseDetail?> course(String id);
  /// The linked children of a parent.
  Future<List<Child>> children();
  Future<List<CoursePlace>> places(Profile who);
  /// Asks for a place, or says yes to an invitation: gives back "requested" or "active".
  Future<String> ask(Profile who, String courseId, {required bool agree, String note = '', String? childId});
  /// left, declined (the student), stopped (a parent), active, declined, removed (the tutor).
  Future<void> setPlace(String courseId, String userId, String status);
}

class LiveMarket implements CourseMarket {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  Future<T> _say<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  static bool _missing(Object e) => e is PostgrestException && e.code == 'PGRST202';   // the database does not have it yet

  Future<List<Map<String, dynamic>>> _list(Future<Object?> Function() ask) async {
    try {
      return _rows(await ask());
    } catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  @override
  Future<List<TutorCourse>> courses({String? tutor}) async => [for (final r in await _list(() => _c.rpc('tutor_courses', params: {'p_username': tutor}))) TutorCourse.fromJson(r)];

  @override
  Future<TutorCourseDetail?> course(String id) async {
    try {
      final r = await _c.rpc('tutor_course_page', params: {'p_course': id});
      return r is Map ? TutorCourseDetail.fromJson(r.cast<String, dynamic>()) : null;
    } catch (e) {
      if (_missing(e)) return null;
      rethrow;
    }
  }

  @override
  Future<List<OwnCourse>> own() async => [for (final r in await _list(() => _c.rpc('my_tutor_courses'))) OwnCourse.fromJson(r)];

  @override
  Future<List<CoursePerson>> people(String courseId) async => [for (final r in await _list(() => _c.rpc('tutor_course_people', params: {'p_course': courseId}))) CoursePerson.fromJson(r)];

  @override
  Future<List<Child>> children() => LiveFamily().children();

  @override
  Future<List<CoursePlace>> places(Profile who) async => [for (final r in await _list(() => _c.rpc('my_course_places'))) CoursePlace.fromJson(r)];

  @override
  Future<String> ask(Profile who, String courseId, {required bool agree, String note = '', String? childId}) =>
      _say(() async => '${await _c.rpc('ask_tutor_course', params: {'p_course': courseId, 'p_agree': agree, 'p_note': note, 'p_student': childId})}');

  @override
  Future<void> setPlace(String courseId, String userId, String status) => _say(() => _c.rpc('set_course_place', params: {'p_course': courseId, 'p_user': userId, 'p_status': status}));
}

/// Labelled samples, kept in memory only, with the database's main rules.
class DemoMarket implements CourseMarket {
  static const _chem = TutorCourse(info: CourseInfo(id: 'demo-c-chem', title: 'Demo: Chemistry you can see', subject: 'chemistry', grade: 'Grade 10', description: 'Every topic starts with a lab you do yourself, then the theory behind it.', color: 0xFFD0583D),
      tutorUsername: 'dawit.t', tutorName: 'Dawit Tesfaye', meets: 'Saturdays, 10:00', weeks: 2, lectures: 4, students: 12, priceMinor: 45000);
  static const _py = TutorCourse(info: CourseInfo(id: 'demo-c-py', title: 'Demo: Python from zero', subject: 'coding', grade: 'Grade 9', description: 'Write your first programs, with no computer experience needed.', color: 0xFF3D7DCA),
      tutorUsername: 'mekdes', tutorName: 'Mekdes Alemu', meets: 'Wednesdays, 17:00', weeks: 1, lectures: 3, students: 5);
  final _places = <CoursePlace>[
    const CoursePlace(course: _chem, userId: 'k1', student: 'Liya Tesfaye', status: 'active', done: 1),
    const CoursePlace(course: _py, userId: 'demo', student: 'Liya', status: 'invited'),
  ];
  String _id(Profile who) => who.role == 'student' ? 'demo' : who.id;

  @override
  bool get isDemo => true;
  @override
  Future<List<TutorCourse>> courses({String? tutor}) async => [for (final c in const [_chem, _py]) if (tutor == null || c.tutorUsername == tutor) c];
  @override
  Future<TutorCourseDetail?> course(String id) async {
    final c = const [_chem, _py].where((c) => c.id == id).firstOrNull;
    if (c == null) return null;
    return TutorCourseDetail(course: c, places: {for (final p in _places) if (p.course.id == id) p.userId: p.status},
        syllabus: const {'objectives': 'Balance equations, run a titration, and explain what you see.', 'textbook': 'A notebook. Everything else is in the app.'},
        weeks: const [
          (title: 'Week 1: Reactions', summary: 'What changes, and what never does.', lectures: [('Atoms are kept', 40), ('Balancing equations', 45)]),
          (title: 'Week 2: Acids and bases', summary: '', lectures: [('The pH scale', 40), ('Titration', 50)]),
        ]);
  }

  final _people = <CoursePerson>[
    const CoursePerson(userId: 'p1', name: 'Hana M.', grade: 'Grade 10', status: 'requested', note: 'I want to get better at balancing equations.'),
    const CoursePerson(userId: 'p2', name: 'Samuel T.', grade: 'Grade 10', status: 'active', done: 3),
    const CoursePerson(userId: 'p3', name: 'Ruth A.', grade: 'Grade 9', status: 'active', done: 1, feeMet: false),
  ];
  @override
  Future<List<OwnCourse>> own() async => [
        OwnCourse(course: _chem, waiting: _people.where((p) => p.status == 'requested').length),
        const OwnCourse(course: _py, published: false),
      ];
  @override
  Future<List<CoursePerson>> people(String courseId) async => courseId == _chem.id ? [..._people] : const [];

  @override
  Future<List<Child>> children() async => const [Child(id: 'k1', name: 'Liya Tesfaye', grade: 'Grade 11'), Child(id: 'k2', name: 'Yared Abebe', grade: 'Grade 9')];
  @override
  Future<List<CoursePlace>> places(Profile who) async => [for (final p in _places) if (who.role == 'parent' ? p.userId.startsWith('k') : p.userId == _id(who)) p];

  @override
  Future<String> ask(Profile who, String courseId, {required bool agree, String note = '', String? childId}) async {
    if (!agree) throw const ActionFailure('Read and accept the safety rules first');
    final user = childId ?? _id(who), at = _places.indexWhere((p) => p.course.id == courseId && p.userId == user), was = at < 0 ? '' : _places[at].status;
    if (was == 'active') throw const ActionFailure('This student already has a place');
    if (was == 'requested') throw const ActionFailure('You already asked. Wait for the tutor to answer.');
    final now = was == 'invited' ? 'active' : 'requested';
    final place = CoursePlace(course: (await course(courseId))!.course, userId: user, status: now, student: (await children()).where((k) => k.id == user).firstOrNull?.name ?? who.fullName);
    at < 0 ? _places.insert(0, place) : _places[at] = place;
    return now;
  }

  @override
  Future<void> setPlace(String courseId, String userId, String status) async {
    final i = _people.indexWhere((p) => p.userId == userId);
    if (i >= 0) {
      final p = _people[i];
      _people[i] = CoursePerson(userId: p.userId, name: p.name, grade: p.grade, note: p.note, done: p.done, feeMet: p.feeMet, status: status);
      return;
    }
    final at = _places.indexWhere((p) => p.course.id == courseId && p.userId == userId);
    if (at < 0) throw const ActionFailure('Place not found');
    _places[at] = _places[at].copyWith(status);
  }
}

/// The person's own when connected, labelled samples when not.
CourseMarket marketFor(CourseMarket? live, CourseMarket? demo) => AppConfig.live ? live ?? LiveMarket() : demo ?? DemoMarket();
