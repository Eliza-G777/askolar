/// The schools on Supademy and what each shows to everybody: its text, pages, public dates and notices. The database's own rules decide
/// what a person may read (schools, school_pages, school_events, news); the app only asks and shows.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';

class School {
  const School({required this.id, required this.slug, required this.name, this.nameAm = '', this.city = '', this.region = '', this.about = '', this.tagline = '',
      this.color = 0xFF3F51A0, this.phone = '', this.email = '', this.address = '', this.website = '', this.teacherRequests = true, this.demo = false,
      this.logo = '', this.cover = '', this.hides = const {}, this.listed = true});
  final String id, slug, name, nameAm, city, region, about, tagline, phone, email, address, website;
  /// Pictures as they are kept in the row; read only for one school at a time, never for the list.
  final String logo, cover;
  /// The parts of its page this school has turned off: stats, news, clubs, join.
  final Set<String> hides;
  final bool listed;
  static const parts = ['stats', 'news', 'clubs', 'join'];
  static const maxLogo = 300000, maxCover = 600000;
  final int color;
  final bool teacherRequests, demo;

  factory School.fromRow(Map<String, dynamic> r) {
    String s(String k) => '${r[k] ?? ''}'.trim();
    final c = s('color');
    return School(id: s('id'), slug: s('slug'), name: s('name'), nameAm: s('name_am'), city: s('city'), region: s('region'), about: s('about'), tagline: s('tagline'),
        color: RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c) ? 0xFF000000 | int.parse(c.substring(1), radix: 16) : 0xFF3F51A0,
        phone: s('phone'), email: s('email'), address: s('address'), website: s('website'), teacherRequests: r['teacher_requests'] != false, demo: r['is_demo'] == true,
        logo: s('logo'), cover: s('cover'), listed: r['listed'] != false, hides: {for (final p in parts) if (r['home'] is Map && (r['home'] as Map)[p] == false) p});
  }

  String get place => [city, region].where((x) => x.isNotEmpty).toSet().join(', ');

  bool matches(String q, String inRegion) =>
      (inRegion.isEmpty || region == inRegion) && (q.trim().isEmpty || '$name $nameAm $city $region'.toLowerCase().contains(q.trim().toLowerCase()));
}

/// A school's own page (Admissions, Clubs ...), in the site's simple writing.
class SchoolText {
  const SchoolText(this.title, this.body);
  final String title, body;
}

class SchoolSite {
  const SchoolSite({required this.school, this.pages = const [], this.events = const [], this.notices = const [], this.students = 0, this.teachers = 0, this.classes = 0});
  final School school;
  /// Only numbers, and all 0 when the school does not show them.
  final int students, teachers, classes;
  final List<SchoolText> pages;
  final List<SchoolEvent> events;
  final List<SchoolNotice> notices;
}

/// The site's simple writing as plain lines: headings lose their ##, bold loses its stars, a list keeps a dot.
String plainWriting(String s) => s
    .replaceAll('\r\n', '\n')
    .replaceAll(RegExp(r'^#{1,4}\s+', multiLine: true), '')
    .replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m[1]!)
    .replaceAll(RegExp(r'^[-*]\s+', multiLine: true), '• ')
    .trim();

abstract class SchoolDirectory {
  Future<List<School>> all();
  /// Null when there is no such school (or it is not active).
  /// Without [pictures] the logo and the cover are not read, for people who save data.
  Future<SchoolSite?> site(String slug, {bool pictures = true});
}

class LiveSchools implements SchoolDirectory {
  SupabaseClient get _c => Supabase.instance.client;
  static const _card = 'id,slug,name,name_am,city,region,about,tagline,color,is_demo';

  @override
  Future<List<School>> all() async => [
        for (final r in await _c.from('schools').select(_card).eq('status', 'active').eq('listed', true).order('name', ascending: true).limit(500)) School.fromRow(r),
      ];

  @override
  Future<SchoolSite?> site(String slug, {bool pictures = true}) async {
    final row = await _c.from('schools').select('$_card,phone,email,address,website,teacher_requests,home${pictures ? ',logo,cover' : ''}').eq('slug', slug).maybeSingle();
    if (row == null) return null;
    final s = School.fromRow(row), today = DateTime.now().toIso8601String().substring(0, 10);
    // one part that does not load must not hide the school
    Future<List<Map<String, dynamic>>> part(Future<List<Map<String, dynamic>>> f) => f.catchError((_) => <Map<String, dynamic>>[]);
    final parts = await Future.wait([
      part(_c.from('school_pages').select('title,body,position').eq('school_id', s.id).eq('published', true).order('position', ascending: true).limit(20)),
      part(_c.from('school_events').select('id,title,kind,starts_on,ends_on,details').eq('school_id', s.id).or('starts_on.gte.$today,ends_on.gte.$today').order('starts_on', ascending: true).limit(6)),
      part(_c.from('news').select('id,title,body,link,date,school_id').eq('school_id', s.id).order('date', ascending: false).limit(5)),
      if (!s.hides.contains('stats')) part(_c.rpc('school_stats', params: {'p_school': s.id}).then((r) => [if (r is Map) Map<String, dynamic>.from(r)])),
    ]);
    final n = parts.length > 3 ? parts[3].firstOrNull : null;
    int count(String k) => (n?[k] as num?)?.toInt() ?? 0;
    return SchoolSite(school: s, students: count('students'), teachers: count('teachers'), classes: count('classes'), pages: [for (final p in parts[0]) SchoolText('${p['title'] ?? ''}', plainWriting('${p['body'] ?? ''}'))],
        events: [for (final e in parts[1]) SchoolEvent.fromRow(e)], notices: [for (final n in parts[2]) SchoolNotice.fromJson(n)]);
  }
}

class DemoSchools implements SchoolDirectory {
  static const _all = [
    School(id: 'demo-school', slug: 'tana-demo', name: 'Tana Demo Secondary School', city: 'Bahir Dar', region: 'Amhara', color: 0xFF1D3FA6, tagline: 'A sample school', demo: true,
        about: 'A sample school that shows what a school page looks like.', phone: '+251 900 000 000', address: 'Bahir Dar (sample)'),
    School(id: 'demo-school-2', slug: 'entoto-demo', name: 'Entoto Demo Academy', city: 'Addis Ababa', region: 'Addis Ababa', color: 0xFF0F766E, tagline: 'A second sample school', demo: true, teacherRequests: false),
  ];

  @override
  Future<List<School>> all() async => _all;

  @override
  Future<SchoolSite?> site(String slug, {bool pictures = true}) async {
    final s = _all.where((x) => x.slug == slug).firstOrNull;
    if (s == null) return null;
    final day = DateTime.now().add(const Duration(days: 9));
    return SchoolSite(school: s, students: s.id == 'demo-school' ? 412 : 0, teachers: s.id == 'demo-school' ? 23 : 0, classes: s.id == 'demo-school' ? 18 : 0, pages: s.id == 'demo-school' ? const [SchoolText('Admissions', 'New students join in September.\n• Bring your last report card')] : const [],
        events: [SchoolEvent(id: 'e1', title: 'Parents\' day', kind: 'event', startsOn: DateTime(day.year, day.month, day.day), details: 'In the main hall.')],
        notices: [SchoolNotice(id: 'n1', title: 'Welcome to the new term', body: 'Classes start at 8:00.', date: DateTime.now().subtract(const Duration(days: 3)))]);
  }
}

SchoolDirectory schoolDirectory() => AppConfig.live ? LiveSchools() : DemoSchools();
