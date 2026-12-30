import 'dart:convert';
import 'dart:typed_data';
import 'rules.dart';

/// Subjects in the order the website shows them: STEM first.
const subjectOrder = ['mathematics', 'physics', 'chemistry', 'biology', 'ict', 'technical-drawing', 'general-science', 'english', 'all'];
const subjectNames = {
  'mathematics': 'Mathematics', 'physics': 'Physics', 'chemistry': 'Chemistry', 'biology': 'Biology', 'ict': 'Information technology',
  'technical-drawing': 'Technical drawing', 'general-science': 'General science', 'english': 'English', 'all': 'Every subject',
};
/// Shelves in the order the library shows them.
const kindOrder = ['textbook', 'teacher_guide', 'exam', 'framework', 'guide'];

/// An account that has signed in on this phone before: the username and a name and role to show. Never a password and never a token,
/// so switching means typing that account's password again; nothing on the phone can sign in as someone else.
class LinkedAccount {
  const LinkedAccount({required this.username, this.name = '', this.role = ''});
  final String username, name, role;

  String get label => name.trim().isEmpty ? username : name.trim();
  String get initial => label.isEmpty ? '?' : label.substring(0, 1).toUpperCase();
  String toStored() => jsonEncode({'u': username, 'n': name, 'r': role});

  /// Reads one saved entry. Anything that is not a short, plain username is dropped (a damaged or edited entry must not break the screen).
  static LinkedAccount? tryParse(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final u = '${j['u'] ?? ''}', n = '${j['n'] ?? ''}', r = '${j['r'] ?? ''}';
      if (u.isEmpty || u.length > 80 || RegExp(r'[\u0000-\u001f\u007f]').hasMatch(u)) return null;
      return LinkedAccount(username: u, name: n.length > 80 ? n.substring(0, 80) : n, role: r.length > 30 ? '' : r);
    } catch (_) {
      return null;
    }
  }
}

/// The database still says the old name in some of its messages; people see the new one.
String nameNow(String s) => s.replaceAll(RegExp(r'\ban Askolar\b'), 'a Supademy').replaceAll('Askolar', 'Supademy');

class Profile {
  const Profile({required this.id, required this.username, required this.fullName, required this.role, this.grade = '', this.schoolId = '', this.schoolAdmin = false});
  final String id, username, fullName, role, grade, schoolId;

  /// A teacher who also runs their school (an active `school_admin` membership). It decides which bottom bar they get.
  final bool schoolAdmin;

  Profile withSchoolAdmin(bool v) => Profile(id: id, username: username, fullName: fullName, role: role, grade: grade, schoolId: schoolId, schoolAdmin: v);

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: '${j['id']}', username: '${j['username'] ?? ''}', fullName: '${j['full_name'] ?? ''}',
        role: '${j['role'] ?? 'student'}', grade: '${j['grade'] ?? ''}', schoolId: '${j['school_id'] ?? ''}');

  String get firstName => (fullName.trim().isEmpty ? username : fullName.trim()).split(' ').first;
}

class Book {
  const Book({required this.id, required this.kind, required this.subject, required this.grade, required this.title, required this.url,
      this.note = '', this.country = 'ET', this.how = '', this.source = '', this.readUrl = '', this.filePath = '', this.lang = 'en'});
  final String id, kind, subject, grade, title, url, note, country, how, source;
  /// The book's PDF for our reader: an address, or a file in our own storage. Both are empty for a book that is only a link.
  final String readUrl, filePath;
  /// The language the book is written in, for reading aloud.
  final String lang;

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: '${j['id']}', kind: '${j['kind'] ?? 'guide'}', subject: '${j['subject'] ?? 'all'}', grade: '${j['grade'] ?? 'all'}',
        title: '${j['title'] ?? ''}', url: '${j['url'] ?? ''}', note: '${j['note'] ?? ''}', country: '${j['country'] ?? 'ET'}',
        how: '${j['how'] ?? ''}', source: '${j['source'] ?? ''}', readUrl: '${j['read_url'] ?? ''}', filePath: '${j['file_path'] ?? ''}', lang: '${j['lang'] ?? 'en'}');

  /// Only https links are ever opened.
  bool get openable => url.startsWith('https://');

  /// The book opens in Supademy's own reader, by the website's rule (assets/js/space/reader.js, linkOf).
  bool get readable => RegExp(r'^[a-z0-9-]{1,80}$').hasMatch(id) && (filePath.isNotEmpty || readUrl.startsWith('https://') || (openable && RegExp(r'\.pdf($|[?#])', caseSensitive: false).hasMatch(url)));
  String get readRoute => '#read/$id';
  int get gradeNo => int.tryParse(grade.split('-').first) ?? 99;
}

List<Book> parseBooks(String json) => [for (final j in jsonDecode(json) as List<dynamic>) Book.fromJson(j as Map<String, dynamic>)];

/// A book for "all" grades, a single grade ("9") or a range ("9-12") fits a wanted grade ("" means any).
bool gradeFits(String bookGrade, String want) {
  if (want.isEmpty || bookGrade == 'all' || bookGrade == want) return true;
  final range = RegExp(r'^(\d+)-(\d+)$').firstMatch(bookGrade);
  final w = int.tryParse(want);
  if (range == null || w == null) return false;
  return int.parse(range.group(1)!) <= w && w <= int.parse(range.group(2)!);
}

/// The same rule as the website: a country's books plus the free ones for any country (country "ALL").
List<Book> filterBooks(List<Book> all, {String country = 'ET', String kind = '', String subject = '', String grade = '', String query = ''}) {
  final q = query.trim().toLowerCase();
  final out = all.where((b) =>
      (country.isEmpty || b.country == country || b.country == 'ALL') &&
      (kind.isEmpty || b.kind == kind) &&
      (subject.isEmpty || b.subject == subject || b.subject == 'all') &&
      gradeFits(b.grade, grade) &&
      (q.isEmpty || '${b.title} ${b.note}'.toLowerCase().contains(q)) &&
      (b.openable || b.readable)).toList();
  int subj(Book b) { final i = subjectOrder.indexOf(b.subject); return i < 0 ? 99 : i; }
  out.sort((a, b) => subj(a) != subj(b) ? subj(a).compareTo(subj(b)) : a.gradeNo.compareTo(b.gradeNo));
  return out;
}

/// Books grouped by shelf, only shelves that have books.
Map<String, List<Book>> shelves(List<Book> books) => {
      for (final k in kindOrder) if (books.any((b) => b.kind == k)) k: books.where((b) => b.kind == k).toList(),
    };

/// One class the person belongs to.
class ClassInfo {
  const ClassInfo({required this.id, required this.name, this.subject = '', this.grade = '', this.teacher = ''});
  final String id, name, subject, grade, teacher;
}

enum WorkState { overdue, dueSoon, open, submitted, marked }

/// One assignment with the person's own hand-in, if any. Marks and feedback only ever come from the person's own submission.
class Work {
  const Work({required this.id, required this.title, required this.course, this.due, this.points = 0, this.instructions = '',
      this.submitted = false, this.grade, this.feedback = '', this.answer = '', this.files = const []});
  final String id, title, course, instructions, feedback, answer;
  final DateTime? due;
  final int points;
  final bool submitted;
  final int? grade;
  /// Paths of the photos handed in (in the private "hand-ins" bucket).
  final List<String> files;

  factory Work.fromRows(Map<String, dynamic> a, Map<String, dynamic>? s) {
    final course = a['courses'];
    return Work(
      id: '${a['id']}', title: '${a['title'] ?? ''}', course: course is Map ? '${course['title'] ?? ''}' : '',
      due: DateTime.tryParse('${a['due_date'] ?? ''}'), points: (a['points'] as num?)?.toInt() ?? 0, instructions: '${a['instructions'] ?? ''}',
      submitted: s != null, grade: (s?['grade'] as num?)?.toInt(), feedback: '${s?['feedback'] ?? ''}', answer: '${s?['answer'] ?? ''}', files: photoPaths(s?['files']));
  }

  /// Work that has a mark can no longer be changed.
  bool get locked => grade != null;

  Work withAnswer(String text, [List<String>? photos]) => Work(id: id, title: title, course: course, due: due, points: points, instructions: instructions, submitted: true, grade: grade, feedback: feedback, answer: text, files: photos ?? files);

  WorkState state(DateTime now) {
    if (grade != null) return WorkState.marked;
    if (submitted) return WorkState.submitted;
    final d = due;
    if (d == null) return WorkState.open;
    final days = daysUntil(d, now);
    return days < 0 ? WorkState.overdue : days <= 2 ? WorkState.dueSoon : WorkState.open;
  }
}

/// What the server holds for one hand-in right now, asked just before writing to it. [open] is false when the person can no
/// longer see the assignment.
class HandInState {
  const HandInState({this.open = true, this.handedIn = false, this.marked = false, this.answer = '', this.files = const []});
  final bool open, handedIn, marked;
  final String answer;
  final List<String> files;
}

/// The most photos one hand-in may carry (the database refuses more).
const maxHandInPhotos = 4;

List<String> photoPaths(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];

/// A photo chosen on this phone that has not been sent yet. [type] is jpg, png or webp.
class HandInPhoto {
  const HandInPhoto(this.bytes, this.type);
  final Uint8List bytes;
  final String type;
}

/// A picture that came inside the answer, which is how the website keeps covers and logos. Null for anything else: the app fetches nothing from another address.
Uint8List? pictureBytes(String url) {
  final m = RegExp(r'^data:image/(?:png|jpe?g|webp|gif);base64,').firstMatch(url);
  if (m == null) return null;
  try { return base64Decode(url.substring(m.end)); } catch (_) { return null; }
}

/// Whole days from today to the due date: negative when it has passed (calendar days, not 24-hour blocks).
int daysUntil(DateTime due, DateTime now) =>
    DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// A course the person may open. Its weeks and lessons are read when it is opened.
class CourseInfo {
  const CourseInfo({required this.id, required this.title, this.subject = '', this.grade = '', this.description = '', this.color = 0xFF059669});
  final String id, title, subject, grade, description;
  final int color;

  factory CourseInfo.fromRow(Map<String, dynamic> r) => CourseInfo(
      id: '${r['id']}', title: '${r['title'] ?? ''}', subject: '${r['subject_id'] ?? ''}', grade: '${r['grade'] ?? ''}',
      description: '${r['description'] ?? ''}', color: _hexColor(r['color']));
}

/// One week (unit) of a course and its lessons, in order. Lessons outside any week are one unnamed week.
class CourseWeek {
  const CourseWeek(this.title, this.lessons);
  final String title;
  final List<Lecture> lessons;

  /// Groups lesson rows (with their week embedded) into weeks, weeks in their order and lessons in theirs.
  static List<CourseWeek> fromRows(List<Map<String, dynamic>> rows) {
    int num_(Object? v) => (v as num?)?.toInt() ?? 0;
    Map<String, dynamic>? week(Map<String, dynamic> r) => r['course_units'] is Map ? (r['course_units'] as Map).cast<String, dynamic>() : null;
    final sorted = [...rows]..sort((a, b) {
        final wa = week(a), wb = week(b);
        final byWeek = (wa == null ? 0 : 1 + num_(wa['position'])).compareTo(wb == null ? 0 : 1 + num_(wb['position']));
        return byWeek != 0 ? byWeek : num_(a['position']).compareTo(num_(b['position']));
      });
    final weeks = <CourseWeek>[];
    for (final r in sorted) {
      final title = '${week(r)?['title'] ?? ''}';
      if (weeks.isEmpty || weeks.last.title != title) weeks.add(CourseWeek(title, []));
      weeks.last.lessons.add(Lecture.fromRow(r));
    }
    return weeks;
  }
}

/// One lecture of a course. The database only returns lectures from their release time, so nothing unreleased reaches the phone.
class Lecture {
  const Lecture({required this.id, required this.courseId, required this.title, required this.course, this.at, this.room = '', this.minutes = 0,
      this.body = '', this.takeaways = '', this.slidesUrl = '', this.videoUrl = '', this.labId = ''});
  final String id, courseId, title, course, room, body, takeaways, slidesUrl, videoUrl;
  /// The lab this lecture asks for, if any (the website's lab id).
  final String labId;
  final DateTime? at;
  final int minutes;

  factory Lecture.fromRow(Map<String, dynamic> r) {
    final course = r['courses'];
    return Lecture(
      id: '${r['id']}', courseId: '${r['course_id']}', title: '${r['title'] ?? ''}', course: course is Map ? '${course['title'] ?? ''}' : '',
      at: DateTime.tryParse('${r['scheduled_at'] ?? ''}')?.toLocal(), room: '${r['room'] ?? ''}', minutes: (r['minutes'] as num?)?.toInt() ?? 0,
      body: '${r['body'] ?? ''}', takeaways: '${r['takeaways'] ?? ''}', slidesUrl: '${r['slides_url'] ?? ''}', videoUrl: '${r['video_url'] ?? ''}', labId: '${r['lab_id'] ?? ''}');
  }

  /// Only https links are ever opened.
  static bool openable(String url) => url.startsWith('https://');
}

/// The long parts of a lecture, read when it is opened: slides typed in Supademy, what was said, and the person's own notes.
/// A video (or a PDF) kept with a lecture. The database lists only what this person may open.
class LectureFile {
  const LectureFile({required this.path, this.title = '', this.seconds = 0, this.from = 0, this.to, this.pdf = false});
  final String path, title;
  final int seconds, from;
  final int? to;
  final bool pdf;
  /// Minutes and seconds of the part that is shown.
  String get length { final n = (to ?? seconds) - from; return pdf || n <= 0 ? '' : '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}'; }
  factory LectureFile.fromJson(Map<String, dynamic> j) => LectureFile(path: '${j['path']}', title: '${j['title'] ?? ''}', seconds: (j['seconds'] as num?)?.toInt() ?? 0,
      from: (j['trim_start'] as num?)?.toInt() ?? 0, to: (j['trim_end'] as num?)?.toInt(), pdf: j['mime'] == 'application/pdf');
}

class LectureMore {
  const LectureMore({this.slides = const [], this.transcript = '', this.note = '', this.files = const []});
  final List<LectureFile> files;
  final List<String> slides;
  final String transcript, note;

  /// Slides are typed as one text, with a line of --- between them.
  static List<String> split(String text) => [for (final x in text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*---+\s*\n'))) if (x.trim().isNotEmpty) x.trim()];
  static const maxNote = 20000;
}

/// One thing a student measured in a lab: what, and its value.
class LabReading {
  const LabReading(this.label, this.value);
  final String label, value;

  /// The same limits as the database: short pairs, at most 20; half-empty ones are dropped.
  static List<LabReading> clean(Iterable<LabReading> list) => [
        for (final r in list)
          if (r.label.trim().isNotEmpty && r.value.trim().isNotEmpty) LabReading(_short(r.label.trim()), _short(r.value.trim()))
      ].take(20).toList();
  static String _short(String s) => s.length > 80 ? s.substring(0, 80) : s;
}

/// What a student found in the lab a lecture asks for.
class LabResult {
  const LabResult({this.note = '', this.readings = const [], this.savedAt});
  final String note;
  final List<LabReading> readings;
  final DateTime? savedAt;

  factory LabResult.fromRow(Map<String, dynamic> r) => LabResult(
      note: '${r['note'] ?? ''}',
      readings: [for (final x in (r['readings'] as List? ?? const [])) if (x is Map) LabReading('${x['label'] ?? ''}', '${x['value'] ?? ''}')],
      savedAt: DateTime.tryParse('${r['saved_at'] ?? ''}')?.toLocal());
}

/// A date on the school calendar (a holiday, an exam week, a meeting).
class SchoolEvent {
  const SchoolEvent({required this.id, required this.title, required this.kind, required this.startsOn, this.endsOn, this.details = ''});
  final String id, title, kind, details;
  final DateTime startsOn;
  final DateTime? endsOn;

  factory SchoolEvent.fromRow(Map<String, dynamic> r) {
    final s = DateTime.tryParse('${r['starts_on'] ?? ''}') ?? DateTime(1970);
    return SchoolEvent(id: '${r['id']}', title: '${r['title'] ?? ''}', kind: '${r['kind'] ?? 'event'}', startsOn: s, endsOn: DateTime.tryParse('${r['ends_on'] ?? ''}'), details: '${r['details'] ?? ''}');
  }

  /// Still on or coming up today (a multi-day event counts until its last day).
  bool isCurrentOrNext(DateTime now) {
    final today = DateTime(now.year, now.month, now.day), last = endsOn ?? startsOn;
    return !DateTime(last.year, last.month, last.day).isBefore(today);
  }
}

/// A notice a school posted (a public news item of one school).
class SchoolNotice {
  const SchoolNotice({required this.id, required this.title, this.body = '', this.link = '', this.date, this.schoolId = ''});
  final String id, title, body, link, schoolId;
  final DateTime? date;

  factory SchoolNotice.fromJson(Map<String, dynamic> j) => SchoolNotice(
        id: '${j['id']}', title: '${j['title'] ?? ''}', body: '${j['body'] ?? ''}', link: '${j['link'] ?? ''}',
        date: DateTime.tryParse('${j['date'] ?? ''}'), schoolId: '${j['school_id'] ?? ''}');
}

/// How many have opened the notices screen since a notice was posted: numbers only, never who.
class NoticeReads {
  const NoticeReads({this.students = 0, this.studentsRead = 0, this.families = 0, this.familiesRead = 0});
  final int students, studentsRead, families, familiesRead;
  factory NoticeReads.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return NoticeReads(students: n('students'), studentsRead: n('students_read'), families: n('families'), familiesRead: n('families_read'));
  }
}

/// A parent's School screen: the schools of the linked children, their newest notices and coming public events.
class FamilySchool {
  const FamilySchool({this.schools = const [], this.notices = const [], this.events = const []});
  final List<({String id, String name, String children})> schools;
  final List<SchoolNotice> notices;
  final List<SchoolEvent> events;

  factory FamilySchool.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> rows(String k) => [for (final x in (j[k] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
    return FamilySchool(
      schools: [for (final s in rows('schools')) (id: '${s['id']}', name: '${s['name'] ?? ''}', children: '${s['children'] ?? ''}')],
      notices: [for (final n in rows('notices')) SchoolNotice.fromJson(n)],
      events: [for (final e in rows('events')) SchoolEvent.fromRow(e)],
    );
  }

  String schoolName(String id) => schools.where((s) => s.id == id).map((s) => s.name).firstOrNull ?? '';
}

/// One day of the person's own attendance record. Only a teacher can write these, through the database's own function.
class AttendanceDay {
  const AttendanceDay({required this.day, required this.status, this.note = ''});
  final DateTime day;
  final String status, note;

  factory AttendanceDay.fromRow(Map<String, dynamic> r) => AttendanceDay(day: DateTime.tryParse('${r['day'] ?? ''}') ?? DateTime(1970), status: '${r['status'] ?? 'present'}', note: '${r['note'] ?? ''}');
}

class AttendanceSummary {
  const AttendanceSummary({this.present = 0, this.absent = 0, this.late = 0, this.excused = 0});
  final int present, absent, late, excused;
  int get total => present + absent + late + excused;
  /// Days there (present or late) out of every day marked, as on the website: an excused day is a day not attended
  /// (packages/contracts/rules.json). Null when nothing is marked.
  int? get ratePercent => total == 0 ? null : (((present + late) * 100) / total).round();

  factory AttendanceSummary.of(List<AttendanceDay> days) => AttendanceSummary(
        present: days.where((d) => d.status == 'present').length, absent: days.where((d) => d.status == 'absent').length,
        late: days.where((d) => d.status == 'late').length, excused: days.where((d) => d.status == 'excused').length);
}

class SchoolWork {
  const SchoolWork({this.classes = const [], this.work = const [], this.lectures = const [], this.events = const [], this.attendance = const [], this.reports = const [], this.exams = const [], this.courses = const []});
  final List<ClassInfo> classes;
  final List<Work> work;
  final List<Lecture> lectures;
  final List<SchoolEvent> events;
  final List<AttendanceDay> attendance;
  final List<ReportTerm> reports;
  final List<ExamInfo> exams;
  final List<CourseInfo> courses;

  List<SchoolEvent> coming(DateTime now) => events.where((e) => e.isCurrentOrNext(now)).toList()..sort((a, b) => a.startsOn.compareTo(b.startsOn));
  AttendanceSummary get attendanceSummary => AttendanceSummary.of(attendance);

  /// Lectures from the last 7 days and the next 7 days, soonest first; the ones still to come before the ones already given.
  List<Lecture> upcoming(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return lectures.where((l) => l.at != null && !l.at!.isBefore(today) && l.at!.isBefore(today.add(const Duration(days: 8)))).toList()
      ..sort((a, b) => a.at!.compareTo(b.at!));
  }

  List<Lecture> earlier(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return lectures.where((l) => l.at != null && l.at!.isBefore(today) && !l.at!.isBefore(today.subtract(const Duration(days: 7)))).toList()
      ..sort((a, b) => b.at!.compareTo(a.at!));
  }

  /// Not handed in yet, the soonest due date first and no date last.
  List<Work> todo(DateTime now) => work.where((w) => !w.submitted).toList()
    ..sort((a, b) => (a.due ?? DateTime(9999)).compareTo(b.due ?? DateTime(9999)));
  /// Marked work, in title order so the list stays steady.
  List<Work> marked() => work.where((w) => w.grade != null).toList()..sort((a, b) => a.title.compareTo(b.title));
  List<Work> waiting() => work.where((w) => w.submitted && w.grade == null).toList();
}

/// One notification for the person (a mark arrived, a class post, and so on).
class AppNotice {
  const AppNotice({required this.id, required this.title, this.body = '', this.link = '', this.read = false, this.at});
  final String id, title, body, link;
  final bool read;
  final DateTime? at;

  factory AppNotice.fromJson(Map<String, dynamic> j) => AppNotice(
        id: '${j['id']}', title: '${j['title'] ?? ''}', body: '${j['body'] ?? ''}', link: '${j['link'] ?? ''}',
        read: j['read_at'] != null, at: DateTime.tryParse('${j['created_at'] ?? ''}'));

  AppNotice asRead() => AppNotice(id: id, title: title, body: body, link: link, read: true, at: at);

  /// Only the website's own in-app links (like "#assignment-3") are opened.
  bool get hasLink => appLink.hasMatch(link);
}

/// One line of "Next up": a thing this person should do next. The database gives a kind and plain values; the app writes the sentence.
class NextUp {
  const NextUp({required this.kind, this.ref = '', this.title = '', this.detail = '', this.due, this.n = 1, this.link = '', this.weight = 50});
  /// `handin`, `lecture`, `mark`, `request`, `approve` (a child's request waiting for a parent) or `absent`.
  final String kind, ref, title, detail, link;
  final DateTime? due;
  final int n, weight;

  factory NextUp.fromJson(Map<String, dynamic> j) => NextUp(
        kind: '${j['kind'] ?? ''}', ref: '${j['ref'] ?? ''}', title: '${j['title'] ?? ''}', detail: '${j['detail'] ?? ''}',
        due: DateTime.tryParse('${j['due'] ?? ''}')?.toLocal(), n: (j['n'] as num?)?.toInt() ?? 1, link: '${j['link'] ?? ''}', weight: (j['weight'] as num?)?.toInt() ?? 50);

  /// Only the website's own in-app links (like "#assignment-3") are opened.
  bool get hasLink => appLink.hasMatch(link);
}

/// What a search can look for, in the order the chips show them. The database knows the same six names.
const searchKinds = ['tutor', 'tutor_course', 'competition', 'book', 'school', 'club'];

/// A search is typed freely but sent trimmed with single spaces; the database also wants 2 to 60 characters, so the app asks only then.
String cleanQuery(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');
bool searchable(String q) => q.length >= 2 && q.length <= 60;

/// One search result: what it is, a title, a short line and the website page it opens. Never a private column; people are not searchable.
class SearchHit {
  const SearchHit({required this.kind, this.ref = '', this.title = '', this.detail = '', this.link = '', this.rank = 2});
  final String kind, ref, title, detail, link;
  final int rank;

  factory SearchHit.fromJson(Map<String, dynamic> j) => SearchHit(
      kind: '${j['kind'] ?? ''}', ref: '${j['ref'] ?? ''}', title: '${j['title'] ?? ''}', detail: '${j['detail'] ?? ''}',
      link: '${j['link'] ?? ''}', rank: (j['rank'] as num?)?.toInt() ?? 2);

  /// Only the website's own in-app links (like "#tutor/meseret") are opened.
  bool get hasLink => appLink.hasMatch(link);
}

/// Which kinds of notification a person wants: in the app and on the phone. Security, payment and account messages cannot be switched off.
const notifyGroups = ['school', 'tutors', 'compete', 'family'];

class NotifyPref {
  const NotifyPref({this.inApp = true, this.push = true});
  final bool inApp, push;
  NotifyPref copyWith({bool? inApp, bool? push}) => NotifyPref(inApp: inApp ?? this.inApp, push: push ?? this.push);
  @override
  bool operator ==(Object other) => other is NotifyPref && other.inApp == inApp && other.push == push;
  @override
  int get hashCode => Object.hash(inApp, push);
}

class NotifyPrefs {
  NotifyPrefs([Map<String, NotifyPref>? groups, this.missing = false]) : groups = {for (final g in notifyGroups) g: groups?[g] ?? const NotifyPref()};
  final Map<String, NotifyPref> groups;
  /// True when the database has no settings table yet, so the page says so and shows nothing to change.
  final bool missing;
}

/// Where a competition is in time, as the website's Compete page shows it.
enum CompPhase { open, soon, past }

/// One competition, from the public list (`competition_list`).
class Competition {
  const Competition({required this.id, required this.title, this.subject = '', this.kind = 'quiz', this.summary = '', this.prize = '', this.startsAt, this.endsAt,
      this.status = 'published', this.entrants = 0, this.mine, this.teamMax = 1, this.minutes = 0, this.schoolName = '', this.forSchools = false, this.organizer = false});
  /// Whether one may enter for a school or a club, and whether I run this competition.
  final bool forSchools, organizer;
  final String id, title, subject, kind, summary, prize, status, schoolName;
  final DateTime? startsAt, endsAt;
  final int entrants, teamMax, minutes;

  /// My entry's status, or null when I have not joined.
  final String? mine;

  factory Competition.fromJson(Map<String, dynamic> j) => Competition(
        id: '${j['id']}', title: '${j['title'] ?? ''}', subject: '${j['subject'] ?? ''}', kind: '${j['kind'] ?? 'quiz'}', summary: '${j['summary'] ?? ''}',
        prize: '${j['prize'] ?? ''}', startsAt: DateTime.tryParse('${j['starts_at'] ?? ''}')?.toLocal(), endsAt: DateTime.tryParse('${j['ends_at'] ?? ''}')?.toLocal(),
        status: '${j['status'] ?? 'published'}', entrants: (j['entrants'] as num?)?.toInt() ?? 0, mine: j['mine'] == null ? null : '${j['mine']}',
        teamMax: (j['team_max'] as num?)?.toInt() ?? 1, minutes: (j['minutes'] as num?)?.toInt() ?? 0, schoolName: '${j['school_name'] ?? ''}',
        forSchools: j['for_schools'] == true, organizer: j['organizer'] == true);

  CompPhase phase(DateTime now) {
    if (status == 'closed' || (endsAt != null && !endsAt!.isAfter(now))) return CompPhase.past;
    if (startsAt != null && startsAt!.isAfter(now)) return CompPhase.soon;
    return CompPhase.open;
  }

  bool get isTeam => teamMax > 1;
  bool get joined => mine != null;

  Competition withMine(String m) => Competition(id: id, title: title, subject: subject, kind: kind, summary: summary, prize: prize, startsAt: startsAt, endsAt: endsAt,
      status: status, entrants: joined ? entrants : entrants + 1, mine: m, teamMax: teamMax, minutes: minutes, schoolName: schoolName, forSchools: forSchools, organizer: organizer);

  /// After leaving: not mine any more, and one entrant fewer.
  Competition left() => Competition(id: id, title: title, subject: subject, kind: kind, summary: summary, prize: prize, startsAt: startsAt, endsAt: endsAt,
      status: status, entrants: joined && entrants > 0 ? entrants - 1 : entrants, teamMax: teamMax, minutes: minutes, schoolName: schoolName, forSchools: forSchools, organizer: organizer);
}

String _t(Object? v) => '${v ?? ''}'.trim();

/// The lab of a lab challenge: what to reach, in which unit, and how many tries. The target number itself never leaves the database.
class CompLab {
  const CompLab({required this.labId, this.goal = '', this.unit = '', this.tries = 3});
  final String labId, goal, unit;
  final int tries;
}

/// The rest of a competition's page: who may enter, its rules and prizes, how it is judged, its rounds and its lab.
class CompInfo {
  const CompInfo({this.rules = '', this.eligibility = '', this.prizes = const [], this.judged = const [], this.rounds = const [], this.sponsors = const [], this.lab});
  final String rules, eligibility;
  final List<({int place, String title, String more})> prizes;
  final List<({String name, String more, int points})> judged;
  final List<({String title, DateTime? starts, DateTime? ends})> rounds;
  final List<String> sponsors;
  final CompLab? lab;

  /// Reads `competition_public`, or a row of `competitions` (a school's own competition has no public page).
  factory CompInfo.fromJson(Map<String, dynamic> j) {
    List<Map> rows(String k) => [for (final x in (j[k] as List? ?? const [])) if (x is Map) x];
    final lab = j['lab'] is Map ? j['lab'] as Map : j['kind'] == 'lab' ? {'lab_id': j['lab_id'], 'goal': j['lab_goal'], 'unit': j['lab_unit'], 'tries': j['lab_tries']} : null;
    DateTime? day(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
    return CompInfo(
      rules: _t(j['rules'] ?? j['details']), eligibility: _t(j['eligibility']),
      prizes: [for (final x in rows('prizes')) (place: (x['place'] as num?)?.toInt() ?? 0, title: _t(x['title']), more: _t(x['details']))],
      judged: [for (final x in rows('rubric')) (name: _t(x['name']), more: _t(x['details']), points: (x['points'] as num?)?.toInt() ?? 0)],
      rounds: [for (final x in rows('rounds')) (title: _t(x['title']), starts: day(x['starts_at']), ends: day(x['ends_at']))],
      sponsors: [for (final x in rows('sponsors')) if (_t(x['name']).isNotEmpty) _t(x['name'])],
      lab: lab == null ? null : CompLab(labId: _t(lab['lab_id']), goal: _t(lab['goal']), unit: _t(lab['unit']), tries: (lab['tries'] as num?)?.toInt() ?? 3),
    );
  }
}

/// What I (or my team) sent in, and what came of it.
class CompEntry {
  const CompEntry({this.status = 'joined', this.score, this.max, this.feedback = '', this.link = '', this.note = '', this.used = 0});
  final String status, feedback, link, note;
  final num? score, max;
  /// Tries of a lab challenge already used.
  final int used;
  bool get sent => status != 'joined';
  factory CompEntry.fromJson(Map<String, dynamic> j) => CompEntry(
        status: '${j['status'] ?? 'joined'}', score: j['score'] as num?, max: j['max_score'] as num?, feedback: _t(j['feedback']), link: _t(j['link']), note: _t(j['note']),
        used: int.tryParse('${(j['answers'] is Map ? j['answers'] as Map : const {})['tries'] ?? 0}') ?? 0);
}

/// One try of a lab challenge, marked by the database.
class LabTry {
  const LabTry({required this.score, required this.best, required this.hit, required this.left});
  final num score, best;
  final bool hit;
  final int left;
}

/// Who somebody competes for: themselves, their school, or a club they belong to.
class CompSide {
  const CompSide.self() : who = 'self', club = null;
  const CompSide.school() : who = 'school', club = null;
  const CompSide.club(String id) : who = 'club', club = id;
  final String who;
  final String? club;
}

/// My team in one competition (`my_competition_team`): its invite code and its members, first name and initial only.
class CompTeam {
  const CompTeam({required this.name, this.code = '', this.school = '', this.club = '', this.confirmed = false, this.needsConfirming = false, this.max = 1, this.members = const []});
  final String name, code, school, club;
  final bool confirmed, needsConfirming;
  final int max;
  final List<({String name, bool captain, bool me})> members;

  factory CompTeam.fromJson(Map<String, dynamic> j) => CompTeam(
        name: '${j['name'] ?? ''}', code: '${j['code'] ?? ''}', school: '${j['school'] ?? ''}', club: '${j['club'] ?? ''}',
        confirmed: j['confirmed'] == true, needsConfirming: j['needs_confirming'] == true, max: (j['max'] as num?)?.toInt() ?? 1,
        members: [for (final m in (j['members'] as List? ?? const [])) (name: '${(m as Map)['name'] ?? ''}', captain: m['captain'] == true, me: m['me'] == true)]);
}

/// A certificate of mine: a subject level earned in the labs and exams, or a competition result. Its code can be checked by anyone on the website.
class Certificate {
  const Certificate({required this.code, this.subjectId = '', this.level = 1, this.title = '', this.place = 0, this.team = '', this.issuedAt});
  final String code, subjectId, title, team;
  final int level, place;
  final DateTime? issuedAt;
  bool get isCompetition => subjectId.startsWith('competition:');

  factory Certificate.fromJson(Map<String, dynamic> j) => Certificate(
        code: '${j['code'] ?? ''}', subjectId: '${j['subject_id'] ?? ''}', level: (j['level'] as num?)?.toInt() ?? 1, title: '${j['title'] ?? ''}',
        place: (j['place'] as num?)?.toInt() ?? 0, team: '${j['team'] ?? ''}', issuedAt: DateTime.tryParse('${j['issued_at'] ?? ''}'));
}

/// A prize or certificate I won (`my_competition_awards`).
class CompAward {
  const CompAward({required this.id, required this.competition, this.prize = '', this.place = 0, this.status = ''});
  final String id, competition, prize, status;
  final int place;
  factory CompAward.fromJson(Map<String, dynamic> j) => CompAward(
        id: '${j['id']}', competition: '${j['competition'] ?? ''}', prize: '${j['prize'] ?? ''}', place: (j['place'] as num?)?.toInt() ?? 0, status: '${j['status'] ?? ''}');
}

/// Sorts the list the way the website does: open first, then coming, then finished; inside a group the nearest end first.
List<Competition> inPhase(List<Competition> all, CompPhase ph, DateTime now) {
  final r = all.where((c) => c.phase(now) == ph).toList();
  r.sort((a, b) => ph == CompPhase.past ? (b.endsAt ?? now).compareTo(a.endsAt ?? now) : (a.endsAt ?? a.startsAt ?? now).compareTo(b.endsAt ?? b.startsAt ?? now));
  return r;
}

/// One line of a public leaderboard. Names arrive already shortened by the database (first name and initial for people).
class BoardRow {
  const BoardRow({required this.rank, required this.name, this.sub = '', this.score, this.maxScore, this.isMe = false});
  final int rank;
  final String name, sub;
  final num? score, maxScore;
  final bool isMe;
  factory BoardRow.fromJson(Map<String, dynamic> j) => BoardRow(
        rank: (j['rank'] as num?)?.toInt() ?? 0, name: '${j['name'] ?? ''}', sub: '${j['school'] ?? j['club'] ?? ''}'.replaceAll('null', ''),
        score: j['score'] as num? ?? j['points'] as num?, maxScore: j['max_score'] as num?, isMe: j['is_me'] == true);
  String get scoreText => score == null ? '' : maxScore == null ? '$score' : '$score / $maxScore';
}

/// The public leaderboards of one competition: people, teams and schools.
class CompBoard {
  const CompBoard({this.people = const [], this.teams = const [], this.schools = const []});
  final List<BoardRow> people, teams, schools;
  bool get isEmpty => people.isEmpty && teams.isEmpty && schools.isEmpty;
  factory CompBoard.fromJson(Map<String, dynamic> j) {
    List<BoardRow> rows(String k) => [for (final r in (j[k] as List? ?? const [])) BoardRow.fromJson((r as Map).cast<String, dynamic>())];
    return CompBoard(people: rows('people'), teams: rows('teams'), schools: rows('schools'));
  }
}

/// A term whose report card has been published to me.
class ReportTerm {
  const ReportTerm({required this.termId, required this.name, this.startsOn, this.publishedAt});
  final String termId, name;
  final DateTime? startsOn, publishedAt;
}

/// One subject line of a report card: the class, its teacher and my percentage (null when nothing is marked yet).
class ReportSubject {
  const ReportSubject({required this.name, this.teacher = '', this.percent, this.marked = 0, this.total = 0});
  final String name, teacher;
  final num? percent;
  final int marked, total;
  factory ReportSubject.fromJson(Map<String, dynamic> j) => ReportSubject(
        name: '${j['class'] ?? ''}', teacher: '${j['teacher'] ?? ''}'.replaceAll('null', ''), percent: j['percent'] as num?,
        marked: (j['marked'] as num?)?.toInt() ?? 0, total: (j['total'] as num?)?.toInt() ?? 0);
}

/// Everything on one report card, as the database's `report_card` function returns it (only once the school has published it).
class ReportCardData {
  const ReportCardData({required this.student, this.grade = '', this.section = '', this.school = '', required this.term, this.subjects = const [], this.present = 0, this.late = 0, this.absent = 0, this.excused = 0, this.homeroom = '', this.principal = ''});
  final String student, grade, section, school, term, homeroom, principal;
  final List<ReportSubject> subjects;
  final int present, late, absent, excused;

  /// The average of the subjects that have a percentage, rounded; null when none has.
  int? get average {
    final p = [for (final s in subjects) if (s.percent != null) s.percent!];
    if (p.isEmpty) return null;
    return (p.reduce((a, b) => a + b) / p.length).round();
  }

  factory ReportCardData.fromJson(Map<String, dynamic> j) {
    final st = (j['student'] as Map?)?.cast<String, dynamic>() ?? const {}, a = (j['attendance'] as Map?)?.cast<String, dynamic>() ?? const {};
    int i(String k) => (a[k] as num?)?.toInt() ?? 0;
    return ReportCardData(
      student: '${st['full_name'] ?? ''}', grade: '${st['grade'] ?? ''}'.replaceAll('null', ''), section: '${st['section'] ?? ''}'.replaceAll('null', ''),
      school: '${(j['school'] as Map?)?['name'] ?? ''}', term: '${(j['term'] as Map?)?['name'] ?? ''}',
      subjects: [for (final r in (j['subjects'] as List? ?? const [])) ReportSubject.fromJson((r as Map).cast<String, dynamic>())],
      present: i('present'), late: i('late'), absent: i('absent'), excused: i('excused'),
      homeroom: '${j['homeroom_comment'] ?? ''}', principal: '${j['principal_comment'] ?? ''}');
  }
}

/// A child linked to a parent account (from `my_family`).
/// "ETB 600", or "ETB 12.50" when there are santim.
String money(int minor, [String currency = 'ETB']) => '$currency ${minor % 100 == 0 ? minor ~/ 100 : (minor / 100).toStringAsFixed(2)}';

/// One payment for a tutor course place: mine, or one for a child of mine.
class Payment {
  const Payment({required this.id, this.course = '', this.student = '', this.amountMinor = 0, this.currency = 'ETB', this.way = 'manual', this.status = 'pending', this.at});
  final String id, course, student, currency, way, status;
  final int amountMinor;
  /// When it was paid, or when it was started if it was not.
  final DateTime? at;

  String get amount => money(amountMinor, currency);

  factory Payment.fromRow(Map<String, dynamic> r) => Payment(
        id: '${r['id'] ?? ''}', course: '${r['course_title'] ?? ''}', student: '${r['student'] ?? ''}', amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
        currency: '${r['currency'] ?? 'ETB'}', way: '${r['provider'] ?? 'manual'}', status: '${r['status'] ?? 'pending'}',
        at: DateTime.tryParse('${r['paid_at'] ?? r['created_at'] ?? ''}')?.toLocal());
}

/// A tutor course fee still to pay: my own, or one for a child of mine.
class CourseFee {
  const CourseFee({required this.courseId, required this.studentId, this.title = '', this.student = '', this.mine = false, this.amountMinor = 0, this.currency = 'ETB',
      this.howToPay = '', this.paymentId = '', this.payStatus = '', this.payProvider = '', this.claimed = false, this.online = false});
  final String courseId, studentId, title, student, currency, howToPay;
  /// The newest payment of this fee: '' when there is none, else pending, failed, cancelled or refunded.
  final String paymentId, payStatus, payProvider;
  final int amountMinor;
  /// Mine (not a child's); the family has said it paid; online checkout is switched on.
  final bool mine, claimed, online;

  String get amount => money(amountMinor, currency);
  /// A payment straight to the tutor is started and the tutor has not answered yet.
  bool get manualWaiting => payStatus == 'pending' && payProvider == 'manual';

  CourseFee copyWith({String? paymentId, String? payStatus, String? payProvider, bool? claimed}) => CourseFee(
      courseId: courseId, studentId: studentId, title: title, student: student, mine: mine, amountMinor: amountMinor, currency: currency, howToPay: howToPay,
      paymentId: paymentId ?? this.paymentId, payStatus: payStatus ?? this.payStatus, payProvider: payProvider ?? this.payProvider, claimed: claimed ?? this.claimed, online: online);

  factory CourseFee.fromJson(Map<String, dynamic> j) {
    final pay = j['payment'] is Map ? j['payment'] as Map : const {};
    final ways = j['providers'] is List ? j['providers'] as List : const [];
    return CourseFee(
        courseId: '${j['course_id'] ?? ''}', studentId: '${j['student_id'] ?? ''}', title: '${j['title'] ?? ''}', student: '${j['student'] ?? ''}', mine: j['mine'] == true,
        amountMinor: (j['amount_minor'] as num?)?.toInt() ?? 0, currency: '${j['currency'] ?? 'ETB'}', howToPay: '${j['how_to_pay'] ?? ''}',
        paymentId: '${pay['id'] ?? ''}', payStatus: '${pay['status'] ?? ''}', payProvider: '${pay['provider'] ?? ''}', claimed: pay['claimed_at'] != null,
        online: ways.contains('chapa'));
  }
}

class Child {
  const Child({required this.id, required this.name, this.grade = '', this.school = '', this.section = ''});
  final String id, name, grade, school, section;

  factory Child.fromJson(Map<String, dynamic> j) => Child(
        id: '${j['id']}', name: '${j['full_name'] ?? ''}', grade: '${j['grade'] ?? ''}', school: '${j['school'] ?? ''}', section: '${j['section'] ?? ''}');

  String get firstName => name.trim().isEmpty ? '' : name.trim().split(' ').first;
  String get initial => name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();
  /// "Grade 11 · 11A · Tana Demo Secondary School" without the empty parts.
  String line(String gradeWord) => [if (grade.isNotEmpty) '$gradeWord $grade', if (section.isNotEmpty) section, if (school.isNotEmpty) school].join(' · ');
}

class ChildClass {
  const ChildClass({required this.name, this.percent});
  final String name;
  final int? percent;
}

class ChildExam {
  const ChildExam({required this.title, this.percent, this.passed = false, this.at});
  final String title;
  final int? percent;
  final bool passed;
  final DateTime? at;
}

/// What a parent sees about one child (from `child_overview`): the last 30 days of attendance, published report cards, classes and recent exams.
class ChildOverview {
  const ChildOverview({
    this.attendance = const AttendanceSummary(),
    this.absences = const [],
    this.reports = const [],
    this.classes = const [],
    this.exams = const [],
    this.labs = 0,
    this.certificates = 0,
  });
  final AttendanceSummary attendance;
  final List<AttendanceDay> absences;
  final List<ReportTerm> reports;
  final List<ChildClass> classes;
  final List<ChildExam> exams;
  final int labs, certificates;

  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
  static int? _pct(Object? v) => v is num ? v.round() : null;

  factory ChildOverview.fromJson(Map<String, dynamic> j) {
    final a = (j['attendance'] as Map?)?.cast<String, dynamic>() ?? const {};
    List<Map<String, dynamic>> rows(String k) => [for (final r in (j[k] as List? ?? const [])) (r as Map).cast<String, dynamic>()];
    return ChildOverview(
      attendance: AttendanceSummary(present: _i(a['present']), late: _i(a['late']), absent: _i(a['absent']), excused: _i(a['excused'])),
      absences: [for (final r in rows('absences')) AttendanceDay.fromRow(r)],
      reports: [
        for (final r in rows('report_cards'))
          ReportTerm(termId: '${r['term_id']}', name: '${r['term'] ?? ''}', publishedAt: DateTime.tryParse('${r['published_at'] ?? ''}'))
      ],
      classes: [for (final r in rows('classes')) ChildClass(name: '${r['name'] ?? ''}', percent: _pct(r['percent']))],
      exams: [
        for (final r in rows('exams'))
          ChildExam(title: '${r['title'] ?? ''}', percent: _pct(r['percent']), passed: r['passed'] == true, at: DateTime.tryParse('${r['at'] ?? ''}'))
      ],
      labs: _i(j['labs_completed']),
      certificates: _i(j['certificates']),
    );
  }
}

// ------------------------------------------------------------------ teacher

class TeachClass {
  const TeachClass({required this.id, required this.name, this.subject = '', this.grade = '', this.code = '', this.students = 0});
  final String id, name, subject, grade, code;
  final int students;
}

/// One piece of handed-in work that still needs a mark.
class ToMark {
  const ToMark({required this.id, required this.title, required this.points, required this.student, required this.answer, this.submittedAt, this.files = const []});
  final String id, title, student, answer;
  final List<String> files;
  final int points;
  final DateTime? submittedAt;
}

class ExamAttemptRow {
  const ExamAttemptRow({required this.exam, required this.percent, required this.passed, this.at});
  final String exam;
  final int percent;
  final bool passed;
  final DateTime? at;
}

/// A school section whose register a teacher can take. [mine] is the teacher's own homeroom.
class RollSection {
  const RollSection({required this.id, required this.name, this.grade = '', this.mine = false});
  final String id, name, grade;
  final bool mine;
}

/// One student on the register for one day. [status] is '' while nobody has marked it; [note] is kept as it was written.
class RollEntry {
  const RollEntry({required this.userId, required this.name, this.status = '', this.note = '', this.unchecked = false});
  final String userId, name, status, note;
  /// The register could not be read (no network), so an empty [status] does not mean nobody marked this student.
  final bool unchecked;
  RollEntry mark(String s) => RollEntry(userId: userId, name: name, status: s, note: note, unchecked: unchecked);
}

/// Someone who belongs to a school, as its admin sees them.
class SchoolPerson {
  const SchoolPerson({required this.id, required this.name, this.username = '', this.role = '', this.grade = '', this.admin = false});
  final String id, name, username, role, grade;
  final bool admin;

  /// The filter this person is under.
  String get group => admin ? 'admin' : (role == 'teacher' || role == 'educator' ? 'teacher' : (role == 'student' ? 'student' : 'other'));
}

/// A school or club team that waits for a teacher to confirm it and coach it. Members are first name and initial.
class TeamToConfirm {
  const TeamToConfirm({required this.id, this.competition = '', this.team = '', this.forName = '', this.members = const [], this.min = 1, this.max = 1});
  final String id, competition, team, forName;
  final List<String> members;
  final int min, max;

  factory TeamToConfirm.fromRow(Map<String, dynamic> r) => TeamToConfirm(
        id: '${r['team_id'] ?? ''}', competition: '${r['competition'] ?? ''}', team: '${r['team'] ?? ''}', forName: '${r['for_name'] ?? ''}',
        members: [for (final m in (r['members'] as List? ?? const [])) '$m'], min: (r['team_min'] as num?)?.toInt() ?? 1, max: (r['team_max'] as num?)?.toInt() ?? 1);
}

/// A project competition I am a judge of.
class JudgingComp {
  const JudgingComp({required this.id, this.title = ''});
  final String id, title;
}

/// One part of a marking list.
class Criterion {
  const Criterion({required this.id, this.name = '', this.details = '', this.points = 10});
  final String id, name, details;
  final int points;

  factory Criterion.fromRow(Map<String, dynamic> r) =>
      Criterion(id: '${r['id'] ?? ''}', name: '${r['name'] ?? ''}', details: '${r['details'] ?? ''}', points: (r['points'] as num?)?.toInt() ?? 10);
}

/// An entry to judge. It has no name: only a code, what they wrote and their link.
class JudgeEntry {
  const JudgeEntry({required this.id, this.ref = '', this.note = '', this.link = '', this.team = false, this.myTotal, this.blocked = ''});
  final String id, ref, note, link, blocked;
  final bool team;
  final num? myTotal;

  factory JudgeEntry.fromRow(Map<String, dynamic> r) => JudgeEntry(
        id: '${r['entry'] ?? ''}', ref: '${r['ref'] ?? ''}', note: '${r['note'] ?? ''}', link: '${r['link'] ?? ''}', team: r['team'] == true,
        myTotal: r['my_total'] as num?, blocked: '${r['blocked'] ?? ''}');
}

/// A question a student asked under a lecture, waiting for the teacher's answer.
class LectureQuestion {
  const LectureQuestion({required this.id, required this.body, this.lesson = '', this.student = '', this.askedAt});
  final String id, body, lesson, student;
  final DateTime? askedAt;
}

class TeacherData {
  const TeacherData({this.classes = const [], this.toMark = const [], this.publishedExams = 0, this.attempts = 0, this.recent = const [], this.teams = const [], this.judging = const [], this.questions = const []});
  final List<LectureQuestion> questions;
  final List<TeamToConfirm> teams;
  final List<JudgingComp> judging;
  final List<TeachClass> classes;
  final List<ToMark> toMark;
  final int publishedExams, attempts;
  final List<ExamAttemptRow> recent;
  int get students => classes.fold(0, (a, c) => a + c.students);
}


/// What the database says after a competition's quiz is handed in: my score, the most there was, and my place just now.
class QuizResult {
  const QuizResult({required this.score, required this.max, this.rank = 0});
  final num score, max;
  final int rank;
}

/// A published exam as the student sees it in the list: the rules, and how many tries are used and the best score so far.
class ExamInfo {
  const ExamInfo({required this.id, required this.title, this.subject = '', this.grade = '', this.description = '', this.minutes = 20, this.passMark = 60, this.maxAttempts = 1, this.attemptsUsed = 0, this.bestPercent, this.lastPassed = false});
  final String id, title, subject, grade, description;
  final int minutes, passMark, maxAttempts, attemptsUsed;
  final double? bestPercent;
  final bool lastPassed;

  /// 0 means unlimited practice.
  bool get unlimited => maxAttempts == 0;
  bool get canStart => unlimited || attemptsUsed < maxAttempts;
  int get attemptsLeft => unlimited ? -1 : (maxAttempts - attemptsUsed).clamp(0, maxAttempts);
  bool get everPassed => bestPercent != null && bestPercent! >= passMark;

  /// Builds the list row from an exam row and the person's own attempts of it.
  static ExamInfo fromRows(Map<String, dynamic> e, List<Map<String, dynamic>> attempts) {
    double? best;
    var passed = false;
    for (final a in attempts) {
      final p = (a['percent'] as num?)?.toDouble();
      if (p != null && (best == null || p > best)) best = p;
      if (a['passed'] == true) passed = true;
    }
    return ExamInfo(
      id: '${e['id']}', title: '${e['title'] ?? ''}', subject: '${e['subject_id'] ?? ''}', grade: '${e['grade'] ?? ''}', description: '${e['description'] ?? ''}',
      minutes: (e['time_limit'] as num?)?.toInt() ?? 20, passMark: (e['pass_mark'] as num?)?.toInt() ?? 60, maxAttempts: (e['max_attempts'] as num?)?.toInt() ?? 1,
      attemptsUsed: attempts.length, bestPercent: best, lastPassed: passed,
    );
  }
}

/// One question on the paper. The database never sends the right answer with the paper.
class ExamQuestion {
  const ExamQuestion({required this.id, required this.text, required this.options, this.points = 1});
  final String id, text;
  final List<String> options;
  final int points;
}

class ExamPaper {
  const ExamPaper({required this.exam, required this.questions, this.attemptsUsed = 0});
  final ExamInfo exam;
  final List<ExamQuestion> questions;
  final int attemptsUsed;
  int get totalPoints => questions.fold(0, (a, q) => a + q.points);

  static ExamPaper fromJson(Map<String, dynamic> j) {
    final e = Map<String, dynamic>.from(j['exam'] as Map);
    final used = (j['attempts_used'] as num?)?.toInt() ?? 0;
    return ExamPaper(
      exam: ExamInfo.fromRows(e, const []).copyWithUsed(used),
      attemptsUsed: used,
      questions: [
        for (final q in (j['questions'] as List? ?? const []))
          ExamQuestion(id: '${q['id']}', text: '${q['question']}', options: [for (final o in (q['options'] as List? ?? const [])) '$o'], points: (q['points'] as num?)?.toInt() ?? 1)
      ],
    );
  }
}

extension on ExamInfo {
  ExamInfo copyWithUsed(int used) => ExamInfo(id: id, title: title, subject: subject, grade: grade, description: description, minutes: minutes, passMark: passMark, maxAttempts: maxAttempts, attemptsUsed: used, bestPercent: bestPercent, lastPassed: lastPassed);
}

/// What the database returns when an exam is handed in. [key] holds the right answers only after the last allowed try (or for practice exams).
class ExamResult {
  const ExamResult({required this.score, required this.max, required this.percent, required this.passed, required this.chosen, required this.correct, this.key = const {}});
  final int score, max;
  final double percent;
  final bool passed;
  final Map<String, int?> chosen;
  final Map<String, bool> correct;
  final Map<String, int> key;
  bool get showsAnswers => key.isNotEmpty;
  int get rightCount => correct.values.where((v) => v).length;

  static ExamResult fromJson(Map<String, dynamic> j) {
    final chosen = <String, int?>{}, correct = <String, bool>{};
    for (final d in (j['detail'] as List? ?? const [])) {
      chosen['${d['id']}'] = (d['chosen'] as num?)?.toInt();
      correct['${d['id']}'] = d['correct'] == true;
    }
    final key = <String, int>{};
    final k = j['answers_key'];
    if (k is Map) k.forEach((a, b) { if (b is num) key['$a'] = b.toInt(); });
    return ExamResult(score: (j['score'] as num?)?.toInt() ?? 0, max: (j['max_score'] as num?)?.toInt() ?? 0, percent: (j['percent'] as num?)?.toDouble() ?? 0, passed: j['passed'] == true, chosen: chosen, correct: correct, key: key);
  }
}

/* ---------- Tutors: what families see (the database's tutor_card). No contact details and none of the team's private checks. ---------- */

/// The subjects a tutor can teach (the website's list); a label exists for each in three languages (`ts_<id>`).
const tutorSubjectIds = ['math', 'physics', 'chemistry', 'biology', 'coding', 'english', 'amharic', 'oromo', 'general-science', 'geography', 'history', 'civics', 'economics', 'ict', 'exam-prep', 'reading'];

int _hexColor(Object? v) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
  return m == null ? 0xFF059669 : 0xFF000000 | int.parse(m.group(1)!, radix: 16);
}

List<String> _strings(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];

class TutorReview {
  const TutorReview({required this.stars, this.comment = '', this.author = '', this.at});
  final int stars;
  final String comment, author;
  final DateTime? at;
}

class Tutor {
  const Tutor({required this.id, required this.username, required this.name, this.headline = '', this.bio = '', this.subjects = const [], this.grades = const [], this.languages = const [],
      this.online = true, this.inPerson = false, this.areas = '', this.rateNote = '', this.verified = false, this.stars, this.reviews = 0, this.color = 0xFF059669, this.reviewList = const [], this.availableUntil});
  final String id, username, name, headline, bio, areas, rateNote;
  final List<String> subjects, grades, languages;
  final bool online, inPerson, verified;
  final double? stars;
  final int reviews, color;
  final List<TutorReview> reviewList;
  final DateTime? availableUntil;
  /// The tutor said they are free to teach at this moment.
  bool get availableNow => availableUntil != null && availableUntil!.isAfter(DateTime.now());

  String get initial => name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

  static Tutor fromJson(Map<String, dynamic> j) => Tutor(
        id: '${j['user_id'] ?? ''}', username: '${j['username'] ?? ''}', name: '${j['full_name'] ?? ''}', headline: '${j['headline'] ?? ''}', bio: '${j['bio'] ?? ''}',
        subjects: _strings(j['subjects']), grades: _strings(j['grades']), languages: _strings(j['languages']), online: j['online'] != false, inPerson: j['in_person'] == true,
        areas: '${j['areas'] ?? ''}', rateNote: '${j['rate_note'] ?? ''}', verified: j['verified'] == true, stars: (j['stars'] as num?)?.toDouble(), reviews: (j['reviews'] as num?)?.toInt() ?? 0,
        color: _hexColor(j['color']), availableUntil: DateTime.tryParse('${j['available_until'] ?? ''}')?.toLocal(),
        reviewList: [for (final r in (j['review_list'] as List? ?? const [])) TutorReview(stars: ((r as Map)['stars'] as num?)?.toInt() ?? 0, comment: '${r['comment'] ?? ''}', author: '${r['author'] ?? ''}', at: DateTime.tryParse('${r['created_at'] ?? ''}')?.toLocal())],
      );

  /// What the search box looks through.
  bool matches(String q, String subject, String mode) =>
      (subject.isEmpty || subjects.contains(subject)) &&
      (mode != 'online' || online) && (mode != 'in_person' || inPerson) &&
      (q.isEmpty || '$name $headline $areas ${subjects.join(' ')}'.toLowerCase().contains(q.toLowerCase()));
}

/// The states a request still waits or runs in (a new one to the same tutor is refused while one is open).
const openRequestStatuses = ['waiting_parent', 'requested', 'accepted'];

class TutorRequest {
  const TutorRequest({required this.id, required this.tutorId, required this.subject, required this.mode, required this.status, this.requesterId = '', this.learnerName = '', this.learnerGrade = '',
      this.area = '', this.times = '', this.message = '', this.tutorNote = '', this.createdAt, this.tutorName = '', this.requesterName = '', this.requesterRole = '', this.childName = ''});
  final String id, tutorId, requesterId, subject, mode, status, learnerName, learnerGrade, area, times, message, tutorNote, tutorName, requesterName, requesterRole, childName;
  final DateTime? createdAt;

  bool get waitingParent => status == 'waiting_parent';
  bool get canCancel => openRequestStatuses.contains(status);
  bool get canMessage => status == 'accepted' || status == 'completed';

  TutorRequest copyWith({String? status, String? tutorName, String? requesterName, String? requesterRole, String? tutorNote, String? childName}) => TutorRequest(
      id: id, tutorId: tutorId, requesterId: requesterId, subject: subject, mode: mode, status: status ?? this.status, learnerName: learnerName, learnerGrade: learnerGrade,
      area: area, times: times, message: message, tutorNote: tutorNote ?? this.tutorNote, createdAt: createdAt, tutorName: tutorName ?? this.tutorName,
      requesterName: requesterName ?? this.requesterName, requesterRole: requesterRole ?? this.requesterRole, childName: childName ?? this.childName);

  static TutorRequest fromJson(Map<String, dynamic> j) => TutorRequest(
      id: '${j['id'] ?? ''}', tutorId: '${j['tutor_id'] ?? ''}', requesterId: '${j['requester_id'] ?? ''}', subject: '${j['subject'] ?? ''}', mode: '${j['mode'] ?? 'online'}',
      status: '${j['status'] ?? ''}', learnerName: '${j['learner_name'] ?? ''}', learnerGrade: '${j['learner_grade'] ?? ''}', area: '${j['area'] ?? ''}', times: '${j['times'] ?? ''}',
      message: '${j['message'] ?? ''}', tutorNote: '${j['tutor_note'] ?? ''}', createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal());
}

class TutorMessage {
  const TutorMessage({required this.id, required this.senderId, required this.body, this.at});
  final String id, senderId, body;
  final DateTime? at;
}

/// What a family writes when asking for sessions (the database checks it all again).
class RequestDraft {
  const RequestDraft({required this.tutorId, required this.subject, required this.mode, this.area = '', this.learnerName = '', this.learnerGrade = '', this.times = '', this.message = '', this.agree = false});
  final String tutorId, subject, mode, area, learnerName, learnerGrade, times, message;
  final bool agree;
}

/// What the database accepts for a session (packages/contracts/rules.json holds the same numbers).
const sessionMinMinutes = 15, sessionMaxMinutes = 240, sessionMaxFeeMinor = 10000000, sessionMaxDaysAhead = 180, sessionMaxNote = 300;

/// One tutoring session on an accepted request (from `my_sessions`). The fee is written when it is set and is never edited:
/// a wrong one is cancelled and set again.
class TutorSession {
  const TutorSession({required this.id, required this.requestId, required this.startsAt, this.minutes = 60, this.feeMinor = 0, this.currency = 'ETB',
      this.status = 'scheduled', this.note = '', this.subject = '', this.mode = 'online', this.asTutor = false, this.withName = '', this.childName = '',
      this.paymentId = '', this.payStatus = '', this.payProvider = '', this.payWay = '', this.payRef = '', this.claimed = false, this.online = false});
  final String id, requestId, currency, status, note, subject, mode;
  /// The fee's newest payment: '' when there is none, else pending, paid, failed, cancelled or refunded.
  final String payStatus, payProvider, paymentId;
  /// How the family says it paid (Telebirr, a bank), and the payment number from their message.
  final String payWay, payRef;
  /// The family said they paid the tutor directly.
  final bool claimed;
  /// The Supademy team switched online checkout on.
  final bool online;
  /// The other side: the learner's family for a tutor, the tutor for a family.
  final String withName;
  /// Filled when a parent looks at a child's session.
  final String childName;
  final DateTime startsAt;
  final int minutes, feeMinor;
  final bool asTutor;

  DateTime get endsAt => startsAt.add(Duration(minutes: minutes));
  bool get scheduled => status == 'scheduled';
  /// Still to happen, or happening now.
  bool coming(DateTime now) => scheduled && endsAt.isAfter(now);
  /// A tutor may mark it done once it has started.
  bool started(DateTime now) => !startsAt.isAfter(now);
  String get fee => money(feeMinor, currency);
  bool get paid => payStatus == 'paid';
  /// The family said they paid; the tutor has not answered yet.
  bool get waitingForTutor => payStatus == 'pending' && payProvider == 'manual' && claimed;
  /// A family can still pay it.
  bool get payable => feeMinor > 0 && status != 'cancelled' && !paid && !waitingForTutor;
  /// Paid, then cancelled: the money goes back.
  bool get toReturn => paid && status == 'cancelled';

  TutorSession copyWith({String? status, String? paymentId, String? payStatus, String? payProvider, bool? claimed}) => TutorSession(id: id, requestId: requestId, startsAt: startsAt,
      minutes: minutes, feeMinor: feeMinor, currency: currency, status: status ?? this.status, note: note, subject: subject, mode: mode, asTutor: asTutor, withName: withName,
      childName: childName, paymentId: paymentId ?? this.paymentId, payStatus: payStatus ?? this.payStatus, payProvider: payProvider ?? this.payProvider,
      payWay: payWay, payRef: payRef, claimed: claimed ?? this.claimed, online: online);

  /// Null when the row has no readable time.
  static TutorSession? fromJson(Map<String, dynamic> j) {
    final at = DateTime.tryParse('${j['starts_at'] ?? ''}')?.toLocal();
    if (at == null) return null;
    // a database without session payments sends neither of these: the session then just shows its fee
    final pay = j['payment'] is Map ? j['payment'] as Map : const {};
    return TutorSession(id: '${j['id'] ?? ''}', requestId: '${j['request_id'] ?? ''}', startsAt: at, minutes: (j['minutes'] as num?)?.toInt() ?? 60,
        feeMinor: (j['fee_minor'] as num?)?.toInt() ?? 0, currency: '${j['currency'] ?? 'ETB'}', status: '${j['status'] ?? 'scheduled'}', note: '${j['note'] ?? ''}',
        subject: '${j['subject'] ?? ''}', mode: '${j['mode'] ?? 'online'}', asTutor: j['as_tutor'] == true, withName: '${j['with'] ?? ''}', childName: '${j['child'] ?? ''}',
        paymentId: '${pay['id'] ?? ''}', payStatus: '${pay['status'] ?? ''}', payProvider: '${pay['provider'] ?? ''}',
        payWay: '${pay['way'] ?? ''}', payRef: '${pay['ref'] ?? ''}', claimed: pay['claimed_at'] != null, online: j['online'] == true);
  }
}

/// What a tutor writes when setting a session (the database checks it all again).
class SessionDraft {
  const SessionDraft({required this.requestId, required this.start, this.minutes = 60, this.feeMinor = 0, this.note = ''});
  final String requestId, note;
  final DateTime start;
  final int minutes, feeMinor;
}
