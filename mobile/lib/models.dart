import 'dart:convert';

/// Subjects in the order the website shows them: STEM first.
const subjectOrder = ['mathematics', 'physics', 'chemistry', 'biology', 'ict', 'technical-drawing', 'general-science', 'english', 'all'];
const subjectNames = {
  'mathematics': 'Mathematics', 'physics': 'Physics', 'chemistry': 'Chemistry', 'biology': 'Biology', 'ict': 'Information technology',
  'technical-drawing': 'Technical drawing', 'general-science': 'General science', 'english': 'English', 'all': 'Every subject',
};
/// Shelves in the order the library shows them.
const kindOrder = ['textbook', 'teacher_guide', 'exam', 'framework', 'guide'];

class Profile {
  const Profile({required this.id, required this.username, required this.fullName, required this.role, this.grade = '', this.schoolId = ''});
  final String id, username, fullName, role, grade, schoolId;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: '${j['id']}', username: '${j['username'] ?? ''}', fullName: '${j['full_name'] ?? ''}',
        role: '${j['role'] ?? 'student'}', grade: '${j['grade'] ?? ''}', schoolId: '${j['school_id'] ?? ''}');

  String get firstName => (fullName.trim().isEmpty ? username : fullName.trim()).split(' ').first;
}

class Book {
  const Book({required this.id, required this.kind, required this.subject, required this.grade, required this.title, required this.url,
      this.note = '', this.country = 'ET', this.how = '', this.source = ''});
  final String id, kind, subject, grade, title, url, note, country, how, source;

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: '${j['id']}', kind: '${j['kind'] ?? 'guide'}', subject: '${j['subject'] ?? 'all'}', grade: '${j['grade'] ?? 'all'}',
        title: '${j['title'] ?? ''}', url: '${j['url'] ?? ''}', note: '${j['note'] ?? ''}', country: '${j['country'] ?? 'ET'}',
        how: '${j['how'] ?? ''}', source: '${j['source'] ?? ''}');

  /// Only https links are ever opened.
  bool get openable => url.startsWith('https://');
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
      b.openable).toList();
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
      this.submitted = false, this.grade, this.feedback = '', this.answer = ''});
  final String id, title, course, instructions, feedback, answer;
  final DateTime? due;
  final int points;
  final bool submitted;
  final int? grade;

  factory Work.fromRows(Map<String, dynamic> a, Map<String, dynamic>? s) {
    final course = a['courses'];
    return Work(
      id: '${a['id']}', title: '${a['title'] ?? ''}', course: course is Map ? '${course['title'] ?? ''}' : '',
      due: DateTime.tryParse('${a['due_date'] ?? ''}'), points: (a['points'] as num?)?.toInt() ?? 0, instructions: '${a['instructions'] ?? ''}',
      submitted: s != null, grade: (s?['grade'] as num?)?.toInt(), feedback: '${s?['feedback'] ?? ''}', answer: '${s?['answer'] ?? ''}');
  }

  /// Work that has a mark can no longer be changed.
  bool get locked => grade != null;

  Work withAnswer(String text) => Work(id: id, title: title, course: course, due: due, points: points, instructions: instructions, submitted: true, grade: grade, feedback: feedback, answer: text);

  WorkState state(DateTime now) {
    if (grade != null) return WorkState.marked;
    if (submitted) return WorkState.submitted;
    final d = due;
    if (d == null) return WorkState.open;
    final days = daysUntil(d, now);
    return days < 0 ? WorkState.overdue : days <= 2 ? WorkState.dueSoon : WorkState.open;
  }
}

/// Whole days from today to the due date: negative when it has passed (calendar days, not 24-hour blocks).
int daysUntil(DateTime due, DateTime now) =>
    DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// One lecture of a course. The database only returns lectures from their release time, so nothing unreleased reaches the phone.
class Lecture {
  const Lecture({required this.id, required this.courseId, required this.title, required this.course, this.at, this.room = '', this.minutes = 0,
      this.body = '', this.takeaways = '', this.slidesUrl = '', this.videoUrl = ''});
  final String id, courseId, title, course, room, body, takeaways, slidesUrl, videoUrl;
  final DateTime? at;
  final int minutes;

  factory Lecture.fromRow(Map<String, dynamic> r) {
    final course = r['courses'];
    return Lecture(
      id: '${r['id']}', courseId: '${r['course_id']}', title: '${r['title'] ?? ''}', course: course is Map ? '${course['title'] ?? ''}' : '',
      at: DateTime.tryParse('${r['scheduled_at'] ?? ''}')?.toLocal(), room: '${r['room'] ?? ''}', minutes: (r['minutes'] as num?)?.toInt() ?? 0,
      body: '${r['body'] ?? ''}', takeaways: '${r['takeaways'] ?? ''}', slidesUrl: '${r['slides_url'] ?? ''}', videoUrl: '${r['video_url'] ?? ''}');
  }

  /// Only https links are ever opened.
  static bool openable(String url) => url.startsWith('https://');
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
  /// Present and late both count as there; excused days are left out of the rate.
  int get ratePercent {
    final counted = total - excused;
    return counted <= 0 ? 0 : (((present + late) * 100) / counted).round();
  }

  factory AttendanceSummary.of(List<AttendanceDay> days) => AttendanceSummary(
        present: days.where((d) => d.status == 'present').length, absent: days.where((d) => d.status == 'absent').length,
        late: days.where((d) => d.status == 'late').length, excused: days.where((d) => d.status == 'excused').length);
}

class SchoolWork {
  const SchoolWork({this.classes = const [], this.work = const [], this.lectures = const [], this.events = const [], this.attendance = const []});
  final List<ClassInfo> classes;
  final List<Work> work;
  final List<Lecture> lectures;
  final List<SchoolEvent> events;
  final List<AttendanceDay> attendance;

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
  bool get hasLink => RegExp(r'^#[A-Za-z0-9/_.-]{1,200}$').hasMatch(link);
}

/// Where a competition is in time, as the website's Compete page shows it.
enum CompPhase { open, soon, past }

/// One competition, from the public list (`competition_list`).
class Competition {
  const Competition({required this.id, required this.title, this.subject = '', this.kind = 'quiz', this.summary = '', this.prize = '', this.startsAt, this.endsAt,
      this.status = 'published', this.entrants = 0, this.mine, this.teamMax = 1, this.minutes = 0, this.schoolName = ''});
  final String id, title, subject, kind, summary, prize, status, schoolName;
  final DateTime? startsAt, endsAt;
  final int entrants, teamMax, minutes;

  /// My entry's status, or null when I have not joined.
  final String? mine;

  factory Competition.fromJson(Map<String, dynamic> j) => Competition(
        id: '${j['id']}', title: '${j['title'] ?? ''}', subject: '${j['subject'] ?? ''}', kind: '${j['kind'] ?? 'quiz'}', summary: '${j['summary'] ?? ''}',
        prize: '${j['prize'] ?? ''}', startsAt: DateTime.tryParse('${j['starts_at'] ?? ''}')?.toLocal(), endsAt: DateTime.tryParse('${j['ends_at'] ?? ''}')?.toLocal(),
        status: '${j['status'] ?? 'published'}', entrants: (j['entrants'] as num?)?.toInt() ?? 0, mine: j['mine'] == null ? null : '${j['mine']}',
        teamMax: (j['team_max'] as num?)?.toInt() ?? 1, minutes: (j['minutes'] as num?)?.toInt() ?? 0, schoolName: '${j['school_name'] ?? ''}');

  CompPhase phase(DateTime now) {
    if (status == 'closed' || (endsAt != null && !endsAt!.isAfter(now))) return CompPhase.past;
    if (startsAt != null && startsAt!.isAfter(now)) return CompPhase.soon;
    return CompPhase.open;
  }

  bool get isTeam => teamMax > 1;
  bool get joined => mine != null;

  Competition withMine(String m) => Competition(id: id, title: title, subject: subject, kind: kind, summary: summary, prize: prize, startsAt: startsAt, endsAt: endsAt,
      status: status, entrants: joined ? entrants : entrants + 1, mine: m, teamMax: teamMax, minutes: minutes, schoolName: schoolName);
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
