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
  const Profile({required this.id, required this.username, required this.fullName, required this.role, this.grade = ''});
  final String id, username, fullName, role, grade;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: '${j['id']}', username: '${j['username'] ?? ''}', fullName: '${j['full_name'] ?? ''}',
        role: '${j['role'] ?? 'student'}', grade: '${j['grade'] ?? ''}');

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
      this.submitted = false, this.grade, this.feedback = ''});
  final String id, title, course, instructions, feedback;
  final DateTime? due;
  final int points;
  final bool submitted;
  final int? grade;

  factory Work.fromRows(Map<String, dynamic> a, Map<String, dynamic>? s) {
    final course = a['courses'];
    return Work(
      id: '${a['id']}', title: '${a['title'] ?? ''}', course: course is Map ? '${course['title'] ?? ''}' : '',
      due: DateTime.tryParse('${a['due_date'] ?? ''}'), points: (a['points'] as num?)?.toInt() ?? 0, instructions: '${a['instructions'] ?? ''}',
      submitted: s != null, grade: (s?['grade'] as num?)?.toInt(), feedback: '${s?['feedback'] ?? ''}');
  }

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

class SchoolWork {
  const SchoolWork({this.classes = const [], this.work = const []});
  final List<ClassInfo> classes;
  final List<Work> work;

  /// Not handed in yet, the soonest due date first and no date last.
  List<Work> todo(DateTime now) => work.where((w) => !w.submitted).toList()
    ..sort((a, b) => (a.due ?? DateTime(9999)).compareTo(b.due ?? DateTime(9999)));
  /// Marked work, in title order so the list stays steady.
  List<Work> marked() => work.where((w) => w.grade != null).toList()..sort((a, b) => a.title.compareTo(b.title));
  List<Work> waiting() => work.where((w) => w.submitted && w.grade == null).toList();
}
