/// Running a school from the phone: its year, sections, calendar, report cards, family codes, how people join, and what its page says.
/// The database decides who may read and change each of these (row rules and functions of the school administration); the app asks and shows.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'schools.dart';
import 'services.dart';

/// The school this account belongs to; empty when there is none. The sample accounts of the preview belong to the sample school.
String schoolOf(Profile? u) => u == null
    ? ''
    : u.schoolId.isNotEmpty ? u.schoolId : !AppConfig.live && const {'student', 'teacher'}.contains(u.role) ? 'demo-school' : '';

/// yyyy-mm-dd, the way the database keeps a day.
String dayText(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _day(Object? v) => DateTime.tryParse('${v ?? ''}') ?? DateTime(1970);
String _s(Object? v) => '${v ?? ''}'.trim();

class Term {
  const Term({this.id = '', required this.name, required this.from, required this.to, this.current = false});
  final String id, name;
  final DateTime from, to;
  final bool current;
  factory Term.fromRow(Map<String, dynamic> r) => Term(id: _s(r['id']), name: _s(r['name']), from: _day(r['starts_on']), to: _day(r['ends_on']), current: r['is_current'] == true);

  /// The one to show first: the current term, else the one today is in, else the newest.
  static Term? pick(List<Term> all, DateTime now) {
    final d = dayText(now);
    return all.where((t) => t.current).firstOrNull ?? all.where((t) => dayText(t.from).compareTo(d) <= 0 && dayText(t.to).compareTo(d) >= 0).firstOrNull ?? all.firstOrNull;
  }
}

class Section {
  const Section({this.id = '', required this.name, this.grade = '', this.teacherId = '', this.archived = false, this.members = const {}});
  final String id, name, grade, teacherId;
  final bool archived;
  final Set<String> members;
  factory Section.fromRow(Map<String, dynamic> r, Set<String> members) =>
      Section(id: _s(r['id']), name: _s(r['name']), grade: _s(r['grade']), teacherId: _s(r['homeroom_teacher']), archived: r['archived'] == true, members: members);
}

const eventKinds = ['event', 'holiday', 'exam', 'meeting', 'term'];

/// A day (or some days) of the school calendar, with whether the school's page shows it to everybody.
class CalendarDay {
  const CalendarDay(this.event, {this.public = true});
  final SchoolEvent event;
  final bool public;
  bool past(DateTime now) => dayText(event.endsOn ?? event.startsOn).compareTo(dayText(now)) < 0;
}

/// One student's report card while the school works on it.
class CardDraft {
  const CardDraft(this.data, {this.published = false});
  final ReportCardData data;
  final bool published;
}

/// The numbers at the top of a school admin's portal.
class SchoolCounts {
  const SchoolCounts({this.students = 0, this.teachers = 0, this.sections = 0, this.waiting = 0, this.here = 0, this.absent = 0});
  final int students, teachers, sections, waiting;
  /// Today's register: present or late, and absent.
  final int here, absent;
}

class SchoolClass {
  const SchoolClass({this.id = '', required this.name, required this.code, this.teacher = '', this.archived = false});
  final String id, name, code, teacher;
  final bool archived;
}

/// A page of the school's own site.
class SitePageText {
  const SitePageText({this.id = '', required this.slug, required this.title, this.body = '', this.published = false, this.position = 0});
  final String id, slug, title, body;
  final bool published;
  final int position;
}

/// A page address made from its title, or a plain one when the title has no Latin letters (an Amharic title).
String pageSlug(String title, Iterable<String> taken) {
  var s = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  if (s.length > 36) s = s.substring(0, 36).replaceAll(RegExp(r'-+$'), '');
  if (s.length < 2 || const {'news', 'join', 'login', 'calendar', 'clubs', 'compete'}.contains(s)) s = 'page';
  for (var i = 1;; i++) {
    final x = i == 1 && s != 'page' ? s : '$s-$i';
    if (!taken.contains(x)) return x;
  }
}

abstract class SchoolOffice {
  Future<School?> school(String schoolId);
  Future<List<SchoolPerson>> people(String schoolId);
  /// Only numbers, counted by the database, so it stays quick in a large school.
  Future<SchoolCounts> counts(String schoolId);

  Future<List<Term>> terms(String schoolId);
  Future<void> saveTerm(String schoolId, Term t);
  Future<void> deleteTerm(String id);

  Future<List<Section>> sections(String schoolId);
  Future<void> saveSection(String schoolId, Section s);
  Future<void> deleteSection(String id);
  /// Puts these students in the section (they leave the one they were in) and takes those out of it.
  Future<void> moveStudents(String sectionId, {required Set<String> into, required Set<String> out});

  Future<List<CalendarDay>> calendar(String schoolId);
  Future<void> saveDay(String schoolId, CalendarDay d);
  Future<void> deleteDay(String id);

  /// The report cards of a section by student id.
  Future<Map<String, CardDraft>> cards(String termId, Section s);
  /// [principal] is null when this person may not write it.
  Future<void> comment(String schoolId, String termId, String userId, {required String homeroom, String? principal});
  /// Publishes (or takes back) the section's cards; returns how many.
  Future<int> publish(String termId, String sectionId, bool on);

  /// A one-time code for a parent of this student; it cancels the one before.
  Future<String> familyCode(String studentId);

  Future<String?> teacherCode(String schoolId);
  Future<String> newTeacherCode(String schoolId);
  Future<void> letTeachersAsk(String schoolId, bool on);
  Future<List<SchoolClass>> classes(String schoolId);

  /// admin, unadmin or remove.
  Future<void> changeMember(String userId, String action);

  Future<void> saveDetails(School s);
  /// How the school's page looks: its colour, logo, cover, the parts it shows and whether it is in the list of schools.
  Future<void> saveLook(School s);
  Future<List<SitePageText>> pages(String schoolId);
  Future<void> savePage(String schoolId, SitePageText p);
  Future<void> deletePage(String id);
}

class LiveOffice implements SchoolOffice {
  SupabaseClient get _c => Supabase.instance.client;

  Future<T> _try<T>(Future<T> Function() ask) async {
    try {
      return await ask().timeout(const Duration(seconds: 30));
    } on PostgrestException catch (e) {
      throw isNetworkProblem(e) ? const NoNetwork() : ActionFailure(e.message);
    } catch (e) {
      if (isNetworkProblem(e)) throw const NoNetwork();
      rethrow;
    }
  }

  /// The database changes nothing, without complaint, for someone who may not: ask for what changed.
  Future<void> _changed(Future<List<Map<String, dynamic>>> Function() write) => _try(() async {
        if ((await write()).isEmpty) throw const ActionFailure('Only the school\'s admins can do this');
      });

  @override
  Future<School?> school(String schoolId) => _try(() async {
        final r = await _c.from('schools').select('id,slug,name,name_am,city,region,about,tagline,color,is_demo,phone,email,address,website,teacher_requests,logo,cover,home,listed').eq('id', schoolId).maybeSingle();
        return r == null ? null : School.fromRow(r);
      });
  @override
  Future<List<SchoolPerson>> people(String schoolId) => _try(() => LiveRoster().people(schoolId));
  @override
  Future<SchoolCounts> counts(String schoolId) => _try(() async {
        final today = dayText(DateTime.now());
        Future<int> role(String r) => _c.from('profiles').count(CountOption.exact).eq('school_id', schoolId).eq('role', r);
        final ids = [for (final r in await _c.from('school_sections').select('id').eq('school_id', schoolId).eq('archived', false).limit(500)) '${r['id']}'];
        Future<int> marked(List<String> st) async => ids.isEmpty ? 0 : await _c.from('attendance').count(CountOption.exact).inFilter('section_id', ids).eq('day', today).inFilter('status', st);
        final n = await Future.wait([role('student'), role('teacher'), role('pending'), marked(const ['present', 'late']), marked(const ['absent'])]);
        return SchoolCounts(students: n[0], teachers: n[1], waiting: n[2], sections: ids.length, here: n[3], absent: n[4]);
      });

  @override
  Future<List<Term>> terms(String schoolId) => _try(() async => [
        for (final r in await _c.from('school_terms').select('id,name,starts_on,ends_on,is_current').eq('school_id', schoolId).order('starts_on', ascending: false).limit(60)) Term.fromRow(r),
      ]);
  @override
  Future<void> saveTerm(String schoolId, Term t) {
    final f = {'name': t.name.trim(), 'starts_on': dayText(t.from), 'ends_on': dayText(t.to), 'is_current': t.current};
    return _changed(() => t.id.isEmpty ? _c.from('school_terms').insert({...f, 'school_id': schoolId}).select('id') : _c.from('school_terms').update(f).eq('id', t.id).select('id'));
  }
  @override
  Future<void> deleteTerm(String id) => _changed(() => _c.from('school_terms').delete().eq('id', id).select('id'));

  @override
  Future<List<Section>> sections(String schoolId) => _try(() async {
        final rows = await _c.from('school_sections').select('id,name,grade,homeroom_teacher,archived').eq('school_id', schoolId).order('grade', ascending: true).order('name', ascending: true).limit(500);
        final ids = [for (final r in rows) '${r['id']}'], by = <String, Set<String>>{};
        // the server gives at most 1,000 rows at a time
        for (var from = 0; ids.isNotEmpty; from += 1000) {
          final m = await _c.from('section_members').select('section_id,user_id').inFilter('section_id', ids).order('section_id', ascending: true).order('user_id', ascending: true).range(from, from + 999);
          for (final r in m) { (by['${r['section_id']}'] ??= {}).add('${r['user_id']}'); }
          if (m.length < 1000) break;
        }
        return [for (final r in rows) Section.fromRow(r, by['${r['id']}'] ?? const {})];
      });
  @override
  Future<void> saveSection(String schoolId, Section s) {
    final f = {'name': s.name.trim(), 'grade': s.grade.trim(), 'homeroom_teacher': s.teacherId.isEmpty ? null : s.teacherId, 'archived': s.archived};
    return _changed(() => s.id.isEmpty ? _c.from('school_sections').insert({...f, 'school_id': schoolId}).select('id') : _c.from('school_sections').update(f).eq('id', s.id).select('id'));
  }
  @override
  Future<void> deleteSection(String id) => _changed(() => _c.from('school_sections').delete().eq('id', id).select('id'));
  @override
  Future<void> moveStudents(String sectionId, {required Set<String> into, required Set<String> out}) => _try(() async {
        // a student is in one section only, so putting them here moves them in one step: nobody is ever left without a section
        if (into.isNotEmpty) await _c.from('section_members').upsert([for (final u in into) {'section_id': sectionId, 'user_id': u}], onConflict: 'user_id');
        if (out.isNotEmpty) await _c.from('section_members').delete().eq('section_id', sectionId).inFilter('user_id', out.toList());
      });

  @override
  Future<List<CalendarDay>> calendar(String schoolId) => _try(() async => [
        for (final r in await _c.from('school_events').select('id,title,kind,starts_on,ends_on,details,public').eq('school_id', schoolId).order('starts_on', ascending: false).limit(300)) CalendarDay(SchoolEvent.fromRow(r), public: r['public'] != false),
      ].reversed.toList());
  @override
  Future<void> saveDay(String schoolId, CalendarDay d) {
    final e = d.event, f = {'title': e.title.trim(), 'kind': e.kind, 'starts_on': dayText(e.startsOn), 'ends_on': e.endsOn == null ? null : dayText(e.endsOn!), 'details': e.details.trim(), 'public': d.public};
    return _changed(() => e.id.isEmpty ? _c.from('school_events').insert({...f, 'school_id': schoolId}).select('id') : _c.from('school_events').update(f).eq('id', e.id).select('id'));
  }
  @override
  Future<void> deleteDay(String id) => _changed(() => _c.from('school_events').delete().eq('id', id).select('id'));

  static CardDraft? _card(Object? j) => j is Map ? CardDraft(ReportCardData.fromJson(j.cast<String, dynamic>()), published: j['published'] == true) : null;
  @override
  Future<Map<String, CardDraft>> cards(String termId, Section s) => _try(() async {
        Map<Object?, Object?> got;
        try {
          got = await _c.rpc('report_cards_for', params: {'p_term': termId, 'p_section': s.id}) as Map? ?? const {};
        } on PostgrestException catch (e) {
          if (e.code != 'PGRST202') rethrow;
          // a database without that function yet: one card for each student, a few at a time
          got = {};
          final ids = s.members.toList();
          for (var i = 0; i < ids.length; i += 6) {
            await Future.wait([for (final u in ids.skip(i).take(6)) () async { got[u] = await _c.rpc('report_card', params: {'p_user': u, 'p_term': termId}); }()]);
          }
        }
        return {for (final e in got.entries) '${e.key}': ?_card(e.value)};
      });
  @override
  Future<void> comment(String schoolId, String termId, String userId, {required String homeroom, String? principal}) => _changed(() => _c.from('report_cards').upsert(
      {'school_id': schoolId, 'term_id': termId, 'user_id': userId, 'homeroom_comment': homeroom.trim(), 'principal_comment': ?principal?.trim()}, onConflict: 'term_id,user_id').select('id'));
  @override
  Future<int> publish(String termId, String sectionId, bool on) =>
      _try(() async => ((await _c.rpc('publish_report_cards', params: {'p_term': termId, 'p_section': sectionId, 'p_publish': on})) as num?)?.toInt() ?? 0);

  @override
  Future<String> familyCode(String studentId) => _try(() async => '${await _c.rpc('make_family_code', params: {'p_student': studentId})}');

  @override
  Future<String?> teacherCode(String schoolId) => LiveRoster().teacherCode(schoolId);
  @override
  Future<String> newTeacherCode(String schoolId) => _try(() async => '${await _c.rpc('reset_teacher_code', params: {'p_school': schoolId})}');
  @override
  Future<void> letTeachersAsk(String schoolId, bool on) => _changed(() => _c.from('schools').update({'teacher_requests': on}).eq('id', schoolId).select('id'));
  @override
  Future<List<SchoolClass>> classes(String schoolId) => _try(() async {
        final rows = await _c.from('classes').select('id,name,code,owner_id,archived').eq('school_id', schoolId).order('name', ascending: true).limit(500);
        final names = {for (final p in await people(schoolId)) p.id: p.name};
        return [for (final r in rows) SchoolClass(id: _s(r['id']), name: _s(r['name']), code: _s(r['code']), teacher: names['${r['owner_id']}'] ?? '', archived: r['archived'] == true)];
      });

  @override
  Future<void> changeMember(String userId, String action) => _try(() async => await _c.rpc('set_school_member', params: {'p_user': userId, 'p_action': action}));

  @override
  Future<void> saveLook(School s) async {
    // the page has settings that only the website knows: they are read first and kept
    final now = await _try(() => _c.from('schools').select('home').eq('id', s.id).maybeSingle());
    return _changed(() => _c.from('schools').update({
        'color': '#${(s.color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}', 'logo': s.logo, 'cover': s.cover, 'listed': s.listed,
        'home': homeOf(now?['home'], s),
      }).eq('id', s.id).select('id'));
  }
  @override
  Future<void> saveDetails(School s) => _changed(() => _c.from('schools').update({
        'name': s.name.trim(), 'name_am': s.nameAm.trim(), 'tagline': s.tagline.trim(), 'about': s.about.trim(), 'city': s.city.trim(), 'region': s.region.trim(),
        'phone': s.phone.trim(), 'email': s.email.trim(), 'address': s.address.trim(), 'website': s.website.trim(),
      }).eq('id', s.id).select('id'));
  @override
  Future<List<SitePageText>> pages(String schoolId) => _try(() async => [
        for (final r in await _c.from('school_pages').select('id,slug,title,body,published,position').eq('school_id', schoolId).order('position', ascending: true).order('created_at', ascending: true).limit(60))
          SitePageText(id: _s(r['id']), slug: _s(r['slug']), title: _s(r['title']), body: '${r['body'] ?? ''}', published: r['published'] == true, position: (r['position'] as num?)?.toInt() ?? 0),
      ]);
  @override
  Future<void> savePage(String schoolId, SitePageText p) {
    final f = {'title': p.title.trim(), 'body': p.body, 'published': p.published};
    return _changed(() => p.id.isEmpty ? _c.from('school_pages').insert({...f, 'school_id': schoolId, 'slug': p.slug, 'position': p.position}).select('id') : _c.from('school_pages').update(f).eq('id', p.id).select('id'));
  }
  @override
  Future<void> deletePage(String id) => _changed(() => _c.from('school_pages').delete().eq('id', id).select('id'));
}

/// The sample school, kept while the app is open.
class DemoOffice implements SchoolOffice {
  DemoOffice({DateTime? now, SchoolRoster? roster}) : _now = now ?? DateTime.now(), _roster = roster ?? DemoRoster();
  final DateTime _now;
  int _made = 0;
  String _id() => 'made-${++_made}';
  DateTime _in(int days) { final d = _now.add(Duration(days: days)); return DateTime(d.year, d.month, d.day); }

  final SchoolRoster _roster;
  final _changes = <String, String>{};
  late School _school = const School(id: 'demo-school', slug: 'tana-demo', name: 'Tana Demo Secondary School', city: 'Bahir Dar', region: 'Amhara', color: 0xFF1D3FA6, tagline: 'A sample school',
      about: 'A sample school that shows what a school page looks like.', phone: '+251 900 000 000', address: 'Bahir Dar (sample)', demo: true);
  late final List<Term> _terms = [
    Term(id: 't2', name: 'Semester 2', from: _in(70), to: _in(190)),
    Term(id: 't1', name: 'Semester 1', from: _in(-80), to: _in(60), current: true),
  ];
  late final List<Section> _sections = [
    const Section(id: 's11a', name: '11A', grade: '11', teacherId: 'p2', members: {'p3', 'p4'}),
    const Section(id: 's11b', name: '11B', grade: '11', teacherId: 'p1', members: {'p5'}),
    const Section(id: 's9a', name: '9A', grade: '9'),
  ];
  late final List<CalendarDay> _days = [
    CalendarDay(SchoolEvent(id: 'd0', title: 'First day of school', kind: 'term', startsOn: _in(-80))),
    CalendarDay(SchoolEvent(id: 'd1', title: 'Science fair', kind: 'event', startsOn: _in(9), details: 'Each section shows two projects in the main hall.')),
    CalendarDay(SchoolEvent(id: 'd2', title: 'Class representatives meet', kind: 'meeting', startsOn: _in(12)), public: false),
    CalendarDay(SchoolEvent(id: 'd3', title: 'Mid-term exams', kind: 'exam', startsOn: _in(18), endsOn: _in(22))),
  ];
  final _comments = <String, (String, String)>{'t1 p3': ('Liya works carefully and helps others.', '')};
  final _published = <String>{};
  String _code = 'TANA-T7';
  final List<SitePageText> _pages = [const SitePageText(id: 'g1', slug: 'admissions', title: 'Admissions', body: 'New students join in September.\n- Bring your last report card', published: true)];

  @override
  Future<School?> school(String schoolId) async => _school;
  @override
  Future<List<SchoolPerson>> people(String schoolId) async => [
        for (final p in await _roster.people(schoolId))
          if (_changes[p.id] != 'remove') SchoolPerson(id: p.id, name: p.name, username: p.username, role: p.role, grade: p.grade, admin: _changes[p.id] == 'admin' || (p.admin && _changes[p.id] != 'unadmin')),
      ];
  @override
  Future<SchoolCounts> counts(String schoolId) async {
    final all = await people(schoolId);
    int n(String role) => all.where((p) => p.role == role).length;
    return SchoolCounts(students: n('student'), teachers: n('teacher'), waiting: n('pending'), sections: _sections.where((s) => !s.archived).length, here: 1, absent: 1);
  }
  @override
  Future<List<Term>> terms(String schoolId) async => List.of(_terms)..sort((a, b) => b.from.compareTo(a.from));
  @override
  Future<void> saveTerm(String schoolId, Term t) async {
    if (t.current) {
      for (var i = 0; i < _terms.length; i++) { final x = _terms[i]; _terms[i] = Term(id: x.id, name: x.name, from: x.from, to: x.to); }
    }
    _put(_terms, t.id, (id) => Term(id: id, name: t.name.trim(), from: t.from, to: t.to, current: t.current), (x) => x.id);
  }

  void _put<T>(List<T> list, String id, T Function(String id) make, String Function(T) idOf) {
    final i = id.isEmpty ? -1 : list.indexWhere((x) => idOf(x) == id);
    i < 0 ? list.add(make(_id())) : list[i] = make(id);
  }

  @override
  Future<void> deleteTerm(String id) async => _terms.removeWhere((t) => t.id == id);
  @override
  Future<List<Section>> sections(String schoolId) async => List.of(_sections)..sort((a, b) => a.name.compareTo(b.name));
  @override
  Future<void> saveSection(String schoolId, Section s) async {
    if (_sections.any((x) => x.id != s.id && x.name == s.name.trim())) throw const ActionFailure('duplicate key value violates unique constraint "school_sections_school_id_name_key"');
    _put(_sections, s.id, (id) => Section(id: id, name: s.name.trim(), grade: s.grade.trim(), teacherId: s.teacherId, archived: s.archived, members: s.members), (x) => x.id);
  }
  @override
  Future<void> deleteSection(String id) async => _sections.removeWhere((s) => s.id == id);
  @override
  Future<void> moveStudents(String sectionId, {required Set<String> into, required Set<String> out}) async {
    for (var i = 0; i < _sections.length; i++) {
      final s = _sections[i], here = s.id == sectionId;
      _sections[i] = Section(id: s.id, name: s.name, grade: s.grade, teacherId: s.teacherId, archived: s.archived, members: here ? s.members.union(into).difference(out) : s.members.difference(into));
    }
  }

  @override
  Future<List<CalendarDay>> calendar(String schoolId) async => List.of(_days)..sort((a, b) => a.event.startsOn.compareTo(b.event.startsOn));
  @override
  Future<void> saveDay(String schoolId, CalendarDay d) async {
    final e = d.event;
    _put(_days, e.id, (id) => CalendarDay(SchoolEvent(id: id, title: e.title.trim(), kind: e.kind, startsOn: e.startsOn, endsOn: e.endsOn, details: e.details.trim()), public: d.public), (x) => x.event.id);
  }
  @override
  Future<void> deleteDay(String id) async => _days.removeWhere((d) => d.event.id == id);

  @override
  Future<Map<String, CardDraft>> cards(String termId, Section s) async {
    final names = {for (final p in await people('')) p.id: p.name}, term = _terms.where((t) => t.id == termId).firstOrNull?.name ?? '';
    return {
      for (final (i, u) in s.members.indexed)
        u: CardDraft(
          ReportCardData(student: names[u] ?? '', grade: s.grade, section: s.name, school: _school.name, term: term, present: 40 - i, absent: 2 + i, late: 1,
              subjects: termId == 't1' ? [ReportSubject.fromJson({'class': 'Chemistry', 'percent': 84 - i * 9}), ReportSubject.fromJson({'class': 'Mathematics', 'percent': 78 - i * 5})] : const [],
              homeroom: _comments['$termId $u']?.$1 ?? '', principal: _comments['$termId $u']?.$2 ?? ''),
          published: _published.contains('$termId $u')),
    };
  }

  @override
  Future<void> comment(String schoolId, String termId, String userId, {required String homeroom, String? principal}) async =>
      _comments['$termId $userId'] = (homeroom.trim(), principal?.trim() ?? _comments['$termId $userId']?.$2 ?? '');
  @override
  Future<int> publish(String termId, String sectionId, bool on) async {
    final m = _sections.firstWhere((s) => s.id == sectionId).members;
    for (final u in m) { on ? _published.add('$termId $u') : _published.remove('$termId $u'); }
    return m.length;
  }

  @override
  Future<String> familyCode(String studentId) async => 'DEMO${(2222 + 7 * ++_made).toString()}';
  @override
  Future<String?> teacherCode(String schoolId) async => _code;
  @override
  Future<String> newTeacherCode(String schoolId) async => _code = 'TANA-T${8 + _made++}';
  @override
  Future<void> letTeachersAsk(String schoolId, bool on) async => _school = _copy(_school, ask: on);
  @override
  Future<List<SchoolClass>> classes(String schoolId) async => const [SchoolClass(id: 'c1', name: 'Grade 11 physics lab group', code: 'PHYS11', teacher: 'Bekele Hailu'), SchoolClass(id: 'c2', name: 'Grade 11 mathematics', code: 'MATH11', teacher: 'Bekele Hailu')];
  @override
  Future<void> changeMember(String userId, String action) async {
    if (action != 'admin' && !(await people('')).any((p) => p.admin && p.id != userId)) throw const ActionFailure('A school needs at least one admin. Make someone else an admin first.');
    _changes[userId] = action;
  }

  static School _copy(School s, {bool? ask}) => School(id: s.id, slug: s.slug, name: s.name, nameAm: s.nameAm, city: s.city, region: s.region, about: s.about, tagline: s.tagline, color: s.color,
      phone: s.phone, email: s.email, address: s.address, website: s.website, teacherRequests: ask ?? s.teacherRequests, demo: s.demo, logo: s.logo, cover: s.cover, hides: s.hides, listed: s.listed, look: s.look);
  @override
  Future<void> saveDetails(School s) async => _school = _copy(s);
  @override
  Future<void> saveLook(School s) async => _school = _copy(s);
  @override
  Future<List<SitePageText>> pages(String schoolId) async => List.of(_pages);
  @override
  Future<void> savePage(String schoolId, SitePageText p) async =>
      _put(_pages, p.id, (id) => SitePageText(id: id, slug: p.slug, title: p.title.trim(), body: p.body, published: p.published, position: p.position), (x) => x.id);
  @override
  Future<void> deletePage(String id) async => _pages.removeWhere((p) => p.id == id);
}

// ---------------------------------------------------------------- the gradebook
const testKinds = ['test', 'quiz', 'assignment', 'exam', 'project', 'lab', 'other'];

/// A class whose marks this person may write.
class MarkClass {
  const MarkClass({required this.id, required this.name, this.schoolId = ''});
  final String id, name, schoolId;
}

/// A test or task of a class: what it is out of, and how much it counts beside the others.
class Assessment {
  const Assessment({this.id = '', required this.title, this.kind = 'test', this.outOf = 100, this.weight = 10, this.day, this.termId = '', this.shown = true});
  final String id, title, kind, termId;
  final num outOf, weight;
  final DateTime? day;
  /// Students see their marks for it.
  final bool shown;
  factory Assessment.fromRow(Map<String, dynamic> r) => Assessment(
      id: _s(r['id']), title: _s(r['title']), kind: testKinds.contains(r['kind']) ? '${r['kind']}' : 'other', outOf: r['max_points'] as num? ?? 100, weight: r['weight'] as num? ?? 0,
      day: DateTime.tryParse('${r['due_on'] ?? ''}'), termId: _s(r['term_id']), shown: r['published'] != false);
  Map<String, dynamic> get row => {
        'title': title.trim(), 'kind': kind, 'max_points': outOf, 'weight': weight, 'term_id': termId.isEmpty ? null : termId, 'due_on': day == null ? null : dayText(day!), 'published': shown,
      };
}

/// One class's marks: its students by name, its tests, and the scores as {test: {student: score}}.
class MarkSheet {
  const MarkSheet({this.students = const [], this.tests = const [], this.scores = const {}});
  final List<({String id, String name})> students;
  final List<Assessment> tests;
  final Map<String, Map<String, num>> scores;
}

/// A student's own mark for one test.
class TestMark {
  const TestMark({required this.test, required this.score, this.className = '', this.comment = ''});
  final Assessment test;
  final num score;
  final String className, comment;
}

/// 17.0 is written 17, and 17.5 stays 17.5.
String plainNumber(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

/// What somebody typed as a mark: a number, null for an empty box (not marked), or an error for anything else. A comma is read as a point.
({num? value, bool ok}) readMark(String typed, num outOf) {
  final t = typed.trim().replaceAll(',', '.');
  if (t.isEmpty) return (value: null, ok: true);
  final n = RegExp(r'^\d+(\.\d+)?$').hasMatch(t) ? num.tryParse(t) : null;
  return n == null || n > outOf ? (value: null, ok: false) : (value: n, ok: true);
}

/// The weighted percentage over the marked tests, to one decimal, the way the database works it out for the report card (class_percent):
/// a hidden test and a test without a mark do not count. Null when nothing counts yet.
double? weightedPercent(Iterable<(Assessment, num?)> marks) {
  num weight = 0, sum = 0;
  for (final (t, score) in marks) {
    if (score == null || !t.shown) continue;
    weight += t.weight;
    sum += t.weight * score / t.outOf;
  }
  return weight > 0 ? (1000 * sum / weight).round() / 10 : null;
}

abstract class MarkBook {
  /// My classes; a school admin gets the school's.
  Future<List<MarkClass>> classes(Profile me);
  Future<List<Term>> terms(String schoolId);
  Future<MarkSheet> sheet(String classId);
  Future<void> saveTest(String classId, Assessment a);
  Future<void> deleteTest(String id);
  /// Saves the scores of one test; null takes a mark away.
  Future<void> saveScores(String testId, Map<String, num?> scores);
  /// The signed-in student's marks for the tests their teachers show.
  Future<List<TestMark>> mine();
}

class LiveMarkBook implements MarkBook {
  SupabaseClient get _c => Supabase.instance.client;
  final _office = LiveOffice();

  Future<void> _changed(Future<List<Map<String, dynamic>>> Function() write) => _office._try(() async {
        if ((await write()).isEmpty) throw const ActionFailure('Only the class\'s teachers can do this');
      });

  @override
  Future<List<MarkClass>> classes(Profile me) => _office._try(() async {
        final rows = await _c.from('classes').select('id,name,owner_id,school_id').eq('archived', false).order('name', ascending: true).limit(300);
        return [
          for (final r in rows)
            if (r['owner_id'] == me.id || (me.schoolAdmin && me.schoolId.isNotEmpty && r['school_id'] == me.schoolId)) MarkClass(id: _s(r['id']), name: _s(r['name']), schoolId: _s(r['school_id'])),
        ];
      });
  @override
  Future<List<Term>> terms(String schoolId) async => schoolId.isEmpty ? const [] : _office.terms(schoolId);

  @override
  Future<MarkSheet> sheet(String classId) => _office._try(() async {
        final tests = [
          for (final r in await _c.from('assessments').select('id,title,kind,max_points,weight,due_on,term_id,published').eq('class_id', classId).order('due_on', ascending: true, nullsFirst: false).order('created_at', ascending: true).limit(300)) Assessment.fromRow(r),
        ];
        final ids = [for (final m in await _c.from('class_members').select('user_id').eq('class_id', classId).eq('role', 'student').limit(500)) '${m['user_id']}'];
        final names = <String, String>{};
        for (var i = 0; i < ids.length; i += 100) {
          for (final p in await _c.from('profiles').select('id,full_name').inFilter('id', ids.skip(i).take(100).toList())) { names['${p['id']}'] = _s(p['full_name']); }
        }
        final scores = <String, Map<String, num>>{}, all = [for (final t in tests) t.id];
        // the server gives at most 1,000 rows at a time
        for (var from = 0; all.isNotEmpty; from += 1000) {
          final got = await _c.from('assessment_scores').select('assessment_id,user_id,score').inFilter('assessment_id', all).order('assessment_id', ascending: true).order('user_id', ascending: true).range(from, from + 999);
          for (final r in got) { if (r['score'] case final num n) (scores['${r['assessment_id']}'] ??= {})['${r['user_id']}'] = n; }
          if (got.length < 1000) break;
        }
        final students = [for (final id in ids) (id: id, name: names[id] ?? '')]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return MarkSheet(students: students, tests: tests, scores: scores);
      });

  @override
  Future<void> saveTest(String classId, Assessment a) =>
      _changed(() => a.id.isEmpty ? _c.from('assessments').insert({...a.row, 'class_id': classId}).select('id') : _c.from('assessments').update(a.row).eq('id', a.id).select('id'));
  @override
  Future<void> deleteTest(String id) => _changed(() => _c.from('assessments').delete().eq('id', id).select('id'));

  @override
  Future<void> saveScores(String testId, Map<String, num?> scores) => _office._try(() async {
        final set = [for (final e in scores.entries) if (e.value != null) {'assessment_id': testId, 'user_id': e.key, 'score': e.value}];
        final gone = [for (final e in scores.entries) if (e.value == null) e.key];
        // a comment written on the website stays: only the score is sent
        if (set.isNotEmpty) await _c.from('assessment_scores').upsert(set, onConflict: 'assessment_id,user_id');
        if (gone.isNotEmpty) await _c.from('assessment_scores').delete().eq('assessment_id', testId).inFilter('user_id', gone);
      });

  @override
  Future<List<TestMark>> mine() => _office._try(() async {
        final me = _c.auth.currentUser?.id;
        if (me == null) return const [];
        // a teacher may also read their students' scores, so ask for one's own only
        final rows = await _c.from('assessment_scores').select('assessment_id,score,comment').eq('user_id', me).order('updated_at', ascending: false).limit(200);
        if (rows.isEmpty) return const [];
        final tests = <String, Map<String, dynamic>>{
          for (final r in await _c.from('assessments').select('id,title,kind,max_points,weight,due_on,term_id,published,class_id').inFilter('id', [for (final r in rows) '${r['assessment_id']}'])) '${r['id']}': r,
        };
        final classes = {for (final t in tests.values) '${t['class_id']}'}.toList();
        final names = <String, String>{if (classes.isNotEmpty) for (final r in await _c.from('classes').select('id,name').inFilter('id', classes)) '${r['id']}': _s(r['name'])};
        return [
          for (final r in rows)
            if ((r['score'], tests['${r['assessment_id']}']) case (final num score, final Map<String, dynamic> t))
              TestMark(test: Assessment.fromRow(t), score: score, className: names['${t['class_id']}'] ?? '', comment: _s(r['comment'])),
        ];
      });
}

class DemoMarkBook implements MarkBook {
  DemoMarkBook({DateTime? now}) : _now = now ?? DateTime.now();
  final DateTime _now;
  int _made = 0;
  DateTime _in(int days) { final d = _now.add(Duration(days: days)); return DateTime(d.year, d.month, d.day); }
  late final _tests = <String, List<Assessment>>{
    'c11': [
      Assessment(id: 'a1', title: 'Quiz: the periodic table', kind: 'quiz', outOf: 20, weight: 5, day: _in(-30), termId: 't1'),
      Assessment(id: 'a2', title: 'Chapter 3 test', outOf: 40, weight: 20, day: _in(-12), termId: 't1'),
      Assessment(id: 'a3', title: 'Titration in the lab', kind: 'lab', outOf: 10, weight: 10, day: _in(-2), termId: 't1', shown: false),
    ],
  };
  final _scores = <String, Map<String, num>>{'a1': {'p3': 18, 'p4': 14, 'p5': 16.5}, 'a2': {'p3': 33, 'p4': 27}};

  @override
  Future<List<MarkClass>> classes(Profile me) async => const [MarkClass(id: 'c11', name: 'Grade 11 chemistry', schoolId: 'demo-school'), MarkClass(id: 'c9', name: 'Grade 9 maths', schoolId: 'demo-school')];
  @override
  Future<List<Term>> terms(String schoolId) async => [
        Term(id: 't2', name: 'Semester 2', from: _in(70), to: _in(190)),
        Term(id: 't1', name: 'Semester 1', from: _in(-80), to: _in(60), current: true),
      ];
  @override
  Future<MarkSheet> sheet(String classId) async => MarkSheet(
      students: classId == 'c11' ? const [(id: 'p3', name: 'Liya Tesfaye'), (id: 'p4', name: 'Natnael Kebede'), (id: 'p5', name: 'Ruth Mekonnen')] : const [(id: 'p6', name: 'Yared Tadesse')],
      tests: List.of(_tests[classId] ?? const []), scores: {for (final e in _scores.entries) e.key: Map.of(e.value)});
  @override
  Future<void> saveTest(String classId, Assessment a) async {
    final list = _tests[classId] ??= [], i = list.indexWhere((x) => x.id == a.id);
    final made = Assessment(id: a.id.isEmpty ? 'made-${++_made}' : a.id, title: a.title.trim(), kind: a.kind, outOf: a.outOf, weight: a.weight, day: a.day, termId: a.termId, shown: a.shown);
    i < 0 ? list.add(made) : list[i] = made;
  }
  @override
  Future<void> deleteTest(String id) async {
    for (final l in _tests.values) { l.removeWhere((a) => a.id == id); }
    _scores.remove(id);
  }
  @override
  Future<void> saveScores(String testId, Map<String, num?> scores) async {
    final m = _scores[testId] ??= {};
    scores.forEach((who, v) => v == null ? m.remove(who) : m[who] = v);
  }
  @override
  Future<List<TestMark>> mine() async => [
        for (final a in (_tests['c11'] ?? const <Assessment>[]).reversed)
          if (a.shown && _scores[a.id]?['p3'] != null) TestMark(test: a, score: _scores[a.id]!['p3']!, className: 'Grade 11 chemistry', comment: a.id == 'a2' ? 'Good work. Look at question 7 again.' : ''),
      ];
}

final MarkBook _liveBook = LiveMarkBook(), _demoBook = DemoMarkBook();
/// The gradebook this app reads: the school's, or the sample one of the preview.
MarkBook markBook() => AppConfig.live ? _liveBook : _demoBook;
