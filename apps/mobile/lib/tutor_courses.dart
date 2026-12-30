/// Tutors' own courses: finding one, seeing what it covers, and a student's place in it. The database decides everything
/// (backend/supabase/migrations/*_askolar_tutor_courses.sql); the app asks and shows.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
List<Map<String, dynamic>> _rows(Object? v) => [for (final r in v as List? ?? const []) if (r is Map) r.cast<String, dynamic>()];

/// The card of one course: what the lists show.
class TutorCourse {
  const TutorCourse({required this.info, this.tutorUsername = '', this.tutorName = '', this.meets = '', this.open = true, this.weeks = 0, this.lectures = 0, this.students = 0, this.priceMinor = 0, this.currency = 'ETB', this.instant = false});
  final CourseInfo info;
  final String tutorUsername, tutorName, meets, currency;
  final bool open;
  /// A place is given at once, without waiting for the tutor.
  final bool instant;
  final int weeks, lectures, students, priceMinor;
  String get id => info.id;

  /// "450 ETB", or nothing for a course without a price.
  String get price => priceMinor <= 0 ? '' : '${priceMinor % 100 == 0 ? priceMinor ~/ 100 : (priceMinor / 100).toStringAsFixed(2)} $currency';

  factory TutorCourse.fromJson(Map<String, dynamic> j) {
    final p = j['price'];
    return TutorCourse(info: CourseInfo.fromRow(j), tutorUsername: '${j['tutor_username'] ?? ''}', tutorName: '${j['tutor_name'] ?? ''}', meets: '${j['meets'] ?? ''}', open: j['open'] != false,
        weeks: _int(j['weeks']), lectures: _int(j['lectures']), students: _int(j['students']), priceMinor: p is Map ? _int(p['amount_minor']) : 0, currency: p is Map ? '${p['currency'] ?? 'ETB'}' : 'ETB', instant: j['instant'] == true);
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

/// An id for a new row, made on the phone: a save that is sent twice then changes the same course instead of making a second one.
String newRowId([Random? random]) {
  final r = random ?? Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

// The same shapes of link as the website reads (apps/web/assets/js/space/store-tutors.js).
final _video = RegExp(r'^https?:\/\/(?:www\.|m\.|music\.)?(?:youtube(?:-nocookie)?\.com\/(?:watch\?(?:[^#\s]*&)?v=|embed\/|shorts\/|live\/)|youtu\.be\/)([\w-]{11})(?![\w-])', caseSensitive: false);
final _playlist = RegExp(r'^https?:\/\/(?:www\.|m\.)?(?:youtube\.com|youtu\.be)\/\S*[?&]list=((?:PL|UU|FL|OL)[\w-]{10,60})', caseSensitive: false);
String youtubeVideo(String url) => _video.firstMatch(url.trim())?.group(1) ?? '';
String youtubeList(String url) => _playlist.firstMatch(url.trim())?.group(1) ?? '';

/// What a tutor pasted: videos, each with the title typed beside its link; playlists; and the lines that are neither.
class PastedLinks {
  const PastedLinks(this.videos, this.lists, this.other);
  final List<({String id, String title})> videos;
  final List<String> lists, other;

  factory PastedLinks.read(String text) {
    final videos = <({String id, String title})>[], lists = <String>[], other = <String>[];
    for (final line in text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
      final found = RegExp(r'https?:\/\/\S+', caseSensitive: false).allMatches(line).toList();
      if (found.isEmpty) { other.add(line); continue; }
      for (final m in found) {
        final url = m.group(0)!.replaceFirst(RegExp(r'[),.;]+$'), ''), id = youtubeVideo(url), list = youtubeList(url);
        // a title belongs to a link that has the line to itself
        final beside = found.length > 1 ? '' : '${line.substring(0, m.start)} ${line.substring(m.end)}'.replaceFirst(RegExp(r'^\s*\d+[.)]\s*'), '').replaceAll(RegExp(r'^[\s|:–-]+|[\s|:–-]+$'), '');
        if (id.isNotEmpty) { videos.add((id: id, title: beside.length > 160 ? beside.substring(0, 160) : beside)); }
        else if (list.isNotEmpty) { lists.add(list); }
        else { other.add(url); }
      }
    }
    return PastedLinks(videos, lists, other);
  }
}

/// One video as YouTube names it; [ok] is false when it cannot be shown outside YouTube.
typedef VideoTitle = ({String id, String title, bool ok});
/// The videos asked about, and for a playlist its name and whether it holds more than YouTube tells (the first 15).
typedef VideoTitles = ({List<VideoTitle> videos, String listTitle, bool more});

/// One lesson of a course being made.
class DraftLesson {
  DraftLesson({required this.video, this.title = '', this.minutes = 15, this.ok = true}) : id = newRowId();
  final String id, video;
  String title;
  int minutes;
  final bool ok;
}

/// A course being made from videos. Its id stays the same however often it is sent.
class DraftCourse {
  DraftCourse() : id = newRowId();
  final String id;
  String title = '', subject = '', grade = '', description = '';
  bool publish = false;
  /// What a place costs, in birr (0 is free), how families pay the tutor, and whether they join without waiting for a yes.
  int price = 0;
  String howToPay = '';
  bool instant = true;
  /// Lessons in one week.
  int perWeek = 3;
  final lessons = <DraftLesson>[];
  static const most = 60;

  final _weekIds = <String>[];
  /// What the database's save_course_v2 is asked to save: the same fields as the website's course maker sends.
  Map<String, dynamic> toParams({required String tutorId, required String Function(int n) weekName}) {
    final weeks = (lessons.length / perWeek).ceil();
    while (_weekIds.length < weeks) { _weekIds.add(newRowId()); }
    return {
      'p_course': {'id': id, 'title': title.trim(), 'code': '', 'subject_id': subject, 'grade': grade.trim(), 'description': description.trim(), 'color': '#1f3f99', 'published': publish, 'position': 0, 'meets': '', 'syllabus': <String, dynamic>{}, 'instructor_id': tutorId, 'term_id': null},
      'p_units': [for (var i = 0; i < weeks; i++) {'id': _weekIds[i], 'title': weekName(i + 1), 'summary': '', 'starts_on': null}],
      'p_lessons': [
        for (final (i, l) in lessons.indexed)
          {'id': l.id, 'unit_id': _weekIds[i ~/ perWeek], 'title': l.title.trim(), 'kind': 'lesson', 'minutes': l.minutes, 'body': '', 'video_url': 'https://www.youtube.com/watch?v=${l.video}', 'slides_url': '', 'slides': '', 'transcript': '',
            'takeaways': '', 'resources': '', 'lab_id': '', 'exam_id': null, 'room': '', 'lecturer_id': null, 'scheduled_at': null, 'release_at': null},
      ],
      'p_assignments': <Object>[],
      'p_sections': null,
    };
  }
}

/// The titles could not be read; [list] when it is the playlist YouTube does not show.
class NoTitles implements Exception {
  const NoTitles({this.list = false});
  final bool list;
}

abstract class CourseMarket {
  /// Whether this tutor may publish: only once the Supademy team lists their profile.
  Future<bool> canPublish();
  /// The names of pasted videos, or of a playlist's. Throws [NoTitles].
  Future<VideoTitles> titles(List<String> videos, {String? list});
  /// Saves a course made from videos.
  Future<void> create(DraftCourse c, {required String Function(int n) weekName});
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
  LiveMarket({http.Client? client}) : _http = client;
  final http.Client? _http;

  @override
  Future<bool> canPublish() async {
    final me = _c.auth.currentUser?.id;
    if (me == null) return false;
    final rows = await _c.from('tutor_profiles').select('status').eq('user_id', me);
    return rows.isNotEmpty && rows.first['status'] == 'approved';
  }

  @override
  Future<VideoTitles> titles(List<String> videos, {String? list}) => askTitles(videos, list: list, token: _c.auth.currentSession?.accessToken ?? '', client: _http);

  /// Asks the website's own server, which reads YouTube's public titles (netlify/functions/video-info.mjs).
  static Future<VideoTitles> askTitles(List<String> videos, {String? list, required String token, http.Client? client}) async {
    final c = client ?? http.Client();
    try {
      final r = await c.post(Uri.parse('${AppConfig.siteUrl}/api/video-info'), headers: {'Content-Type': 'application/json', 'x-brana-auth': 'Bearer $token'}, body: jsonEncode({'videos': videos, 'list': list})).timeout(const Duration(seconds: 40));
      Object? out;
      try { out = jsonDecode(utf8.decode(r.bodyBytes)); } catch (_) {}
      if (r.statusCode != 200 || out is! Map) throw NoTitles(list: list != null && (r.statusCode == 404 || r.statusCode == 400));
      final about = out['list'];
      return (
        videos: [for (final v in _rows(out['videos'])) (id: '${v['id']}', title: '${v['title'] ?? ''}', ok: v['ok'] != false)],
        listTitle: about is Map ? '${about['title'] ?? ''}' : '', more: about is Map && about['more'] == true,
      );
    } on TimeoutException {
      throw const NoTitles();
    } on http.ClientException {
      throw const NoTitles();
    } finally {
      if (client == null) c.close();
    }
  }

  @override
  Future<void> create(DraftCourse c, {required String Function(int n) weekName}) =>
      _say(() async {
        await _c.rpc('save_course_v2', params: c.toParams(tutorId: _c.auth.currentUser?.id ?? '', weekName: weekName));
        if (!c.publish) return;
        // the price comes first, so nobody joins at once before it is set; saving again repeats the same steps safely
        if (c.price > 0) await _c.rpc('set_course_price', params: {'p_course': c.id, 'p_amount_minor': c.price * 100, 'p_how_to_pay': c.howToPay.trim()});
        try {
          if (c.instant) await _c.rpc('set_course_instant', params: {'p_course': c.id, 'p_on': true});
        } catch (e) {
          if (!_missing(e)) rethrow;   // before the update, families ask for a place as before
        }
      });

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
  static const _fast = TutorCourse(info: CourseInfo(id: 'demo-c-fast', title: 'Demo: Exam maths in a week', subject: 'math', grade: 'Grade 12', description: 'Seven short videos on the questions that come every year.', color: 0xFF1F3F99),
      tutorUsername: 'mekdes', tutorName: 'Mekdes Alemu', weeks: 1, lectures: 7, students: 9, priceMinor: 30000, instant: true);
  final _places = <CoursePlace>[
    const CoursePlace(course: _chem, userId: 'k1', student: 'Liya Tesfaye', status: 'active', done: 1),
    const CoursePlace(course: _py, userId: 'demo', student: 'Liya', status: 'invited'),
  ];
  String _id(Profile who) => who.role == 'student' ? 'demo' : who.id;

  @override
  bool get isDemo => true;
  @override
  Future<List<TutorCourse>> courses({String? tutor}) async => [for (final c in const [_chem, _py, _fast]) if (tutor == null || c.tutorUsername == tutor) c];
  @override
  Future<TutorCourseDetail?> course(String id) async {
    final c = const [_chem, _py, _fast].where((c) => c.id == id).firstOrNull;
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
  final _made = <OwnCourse>[];
  @override
  Future<bool> canPublish() async => true;
  @override
  Future<VideoTitles> titles(List<String> videos, {String? list}) async {
    if (list != null) throw const NoTitles(list: true);
    return (videos: [for (final v in videos) (id: v, title: '', ok: true)], listTitle: '', more: false);
  }
  @override
  Future<void> create(DraftCourse c, {required String Function(int n) weekName}) async {
    _made.removeWhere((m) => m.course.id == c.id);
    _made.insert(0, OwnCourse(published: c.publish, course: TutorCourse(info: CourseInfo(id: c.id, title: c.title, subject: c.subject, grade: c.grade, description: c.description), lectures: c.lessons.length, weeks: (c.lessons.length / c.perWeek).ceil(), priceMinor: c.publish ? c.price * 100 : 0, instant: c.publish && c.instant)));
  }
  @override
  Future<List<OwnCourse>> own() async => [
        ..._made,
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
    final now = was == 'invited' || (await course(courseId))!.course.instant ? 'active' : 'requested';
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
