/// Pages a person shows to others: the public profile, one project, one lab report. The database decides who may see each
/// (public_cv, public_project, public_report), and shortens a child's name for people outside the school.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'exam_desk.dart' show asked;
import 'portfolio.dart' show PortfolioLink;

String _t(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime? _d(Object? v) => DateTime.tryParse(_t(v))?.toLocal();
List<Map> _maps(Object? v) => [for (final x in v is List ? v : const []) if (x is Map) x];
bool _web(String u) => RegExp(r'^https?://\S+\.\S+', caseSensitive: false).hasMatch(u);

typedef PageRef = ({String id, String title, String note, DateTime? at});
typedef ShownCertificate = ({String code, String subject, int level, DateTime? at});

class PublicProfile {
  const PublicProfile({required this.username, required this.name, this.role = '', this.grade = '', this.profession = '', this.headline = '', this.bio = '', this.photo = '', this.interests = '', this.isPublic = true,
      this.skills = const [], this.badges = const [], this.links = const [], this.projects = const [], this.reports = const [], this.certificates = const [], this.labs = 0, this.exams = 0, this.stories = 0});
  final String username, name, role, grade, profession, headline, bio, photo, interests;
  final bool isPublic;
  final List<String> skills, badges;
  final List<PortfolioLink> links;
  final List<PageRef> projects, reports;
  final List<ShownCertificate> certificates;
  final int labs, exams, stories;

  factory PublicProfile.fromJson(Map r) => PublicProfile(
        username: _t(r['username']), name: _t(r['full_name']), role: _t(r['role']), grade: _t(r['grade']), profession: _t(r['profession']), headline: _t(r['headline']), bio: _t(r['bio']), photo: _t(r['photo']),
        interests: _t(r['interests']), isPublic: r['is_public'] == true, labs: _i(r['labs_completed']), exams: _i(r['exams_passed']), stories: _i(r['blog']),
        skills: [for (final x in r['skills'] is List ? r['skills'] as List : const []) '$x'], badges: [for (final b in _maps(r['badges'])) _t(b['name'])],
        links: [
          if (_web(_t(r['linkedin']))) (label: 'LinkedIn', url: _t(r['linkedin'])),
          for (final l in _maps(r['links'])) if (_web(_t(l['url']))) (label: _t(l['label']).isEmpty ? _t(l['url']) : _t(l['label']), url: _t(l['url'])),
        ],
        projects: [for (final p in _maps(r['projects'])) (id: _t(p['id']), title: _t(p['title']), note: _t(p['notes']), at: _d(p['updated_at']))],
        reports: [for (final p in _maps(r['reports'])) (id: _t(p['id']), title: _t(p['title']), note: '', at: _d(p['updated_at']))],
        certificates: [for (final c in _maps(r['certificates'])) (code: _t(c['code']), subject: _t(c['subject_id']), level: _i(c['level']), at: _d(c['issued_at']))],
      );
}

class SharedProject {
  const SharedProject({required this.id, required this.title, this.kind = '', this.notes = '', this.labId = '', this.picture = '', this.owner = '', this.username = '', this.at, this.isPublic = false, this.listed = false, this.mine = false, this.canUnlist = false, this.readings = const [], this.steps = const []});
  final String id, title, kind, notes, labId, picture, owner, username;
  final DateTime? at;
  final bool isPublic, listed, mine, canUnlist;
  /// What the lab's instruments showed: name and value.
  final List<(String, String)> readings;
  /// Notes kept with the work: a heading and a text.
  final List<(String, String)> steps;

  factory SharedProject.fromJson(Map r) {
    final d = r['data'] is Map ? r['data'] as Map : const {};
    return SharedProject(
      id: _t(r['id']), title: _t(r['title']), kind: _t(r['kind']), notes: _t(r['notes']), labId: _t(r['lab_id']), picture: _t(d['pic']), owner: _t(r['owner']), username: _t(r['username']), at: _d(r['updated_at']),
      isPublic: r['is_public'] == true, listed: r['listed'] == true, mine: r['mine'] == true, canUnlist: r['can_unlist'] == true,
      readings: [for (final x in (d['read'] is List ? d['read'] as List : const []).take(8)) if (x is List && x.length > 1) (_t(x[0]), _t(x[1]))],
      steps: [
        for (final x in _maps(d['pins'])) (_t(x['title']), [_t(x['eq']), _t(x['note'])].where((s) => s.isNotEmpty).join('\n')),
        if (d['notes'] is Map) for (final e in (d['notes'] as Map).entries) if (_t(e.value).isNotEmpty) (_t(e.key), _t(e.value)),
        if (_t(d['fx']).isNotEmpty) ('f(x)', _t(d['fx'])),
      ],
    );
  }
}

/// One result of a report: a picture with its words, or a table.
class ReportItem {
  const ReportItem({this.picture = '', this.caption = '', this.columns = const [], this.rows = const []});
  final String picture, caption;
  final List<String> columns;
  final List<List<String>> rows;
}

class SharedReport {
  const SharedReport({required this.id, required this.title, this.author = '', this.username = '', this.hypothesis = '', this.method = '', this.conclusion = '', this.at, this.shared = false, this.results = const []});
  final String id, title, author, username, hypothesis, method, conclusion;
  final DateTime? at;
  final bool shared;
  final List<ReportItem> results;

  factory SharedReport.fromJson(Map r) => SharedReport(
        id: _t(r['id']), title: _t(r['title']), author: _t(r['author_name']), username: _t(r['author_username']), hypothesis: _t(r['hypothesis']), method: _t(r['method']), conclusion: _t(r['conclusion']), at: _d(r['updated_at']), shared: r['shared'] == true,
        results: [
          for (final x in _maps(r['results']))
            if (x['type'] == 'image') ReportItem(picture: _t(x['src']), caption: _t(x['caption']))
            else if (x['cols'] is List && (x['cols'] as List).isNotEmpty) ReportItem(columns: [for (final c in x['cols'] as List) _t(c)], rows: [for (final l in x['rows'] is List ? x['rows'] as List : const []) if (l is List) [for (var i = 0; i < (x['cols'] as List).length; i++) i < l.length ? _t(l[i]) : '']]),
        ],
      );
}

abstract class PublicPages {
  /// Null when there is none, or this person may not see it.
  Future<PublicProfile?> profile(String username);
  Future<SharedProject?> project(String id);
  Future<SharedReport?> report(String id);
  /// Takes a student's project off the school's list; for the school's staff.
  Future<void> unlist(String id);
}

class LivePublicPages implements PublicPages {
  SupabaseClient get _c => Supabase.instance.client;
  static final _uuid = RegExp(r'^[0-9a-fA-F-]{36}$');
  Future<T?> _get<T>(String f, Map<String, dynamic> p, T Function(Map) read) => asked(() async {
        final r = await _c.rpc(f, params: p);
        return r is Map ? read(r) : null;
      });
  @override
  Future<PublicProfile?> profile(String username) => _get('public_cv', {'p_username': username}, PublicProfile.fromJson);
  @override
  Future<SharedProject?> project(String id) async => _uuid.hasMatch(id) ? _get('public_project', {'p_id': id}, SharedProject.fromJson) : null;
  @override
  Future<SharedReport?> report(String id) async => _uuid.hasMatch(id) ? _get('public_report', {'p_id': id}, SharedReport.fromJson) : null;
  @override
  Future<void> unlist(String id) => asked(() async => await _c.rpc('unlist_project', params: {'p_id': id}));
}

class DemoPublicPages implements PublicPages {
  @override
  Future<PublicProfile?> profile(String username) async => username != 'demo.liya' ? null : PublicProfile(
        username: username, name: 'Liya Tesfaye', role: 'student', grade: 'Grade 11', headline: 'I like building things that move', bio: 'I am in grade 11 in Bahir Dar. After school I repair radios with my uncle.', labs: 6, exams: 2, stories: 1,
        skills: const ['Circuits', 'Python'], badges: const ['Circuit builder'], interests: 'Robotics, football',
        projects: [(id: 'pr1', title: 'Night light that turns itself on', note: 'A light sensor and one transistor.', at: DateTime.now().subtract(const Duration(days: 3)))],
        reports: [(id: 'rp1', title: 'Pendulum: what changes the time of one swing', note: '', at: DateTime.now().subtract(const Duration(days: 9)))],
        certificates: [(code: 'BRS-PHYS-1-7C1D2E', subject: 'physics', level: 1, at: DateTime.now().subtract(const Duration(days: 20)))]);
  @override
  Future<SharedProject?> project(String id) async => !const {'pr1', 'pr2'}.contains(id) ? null : SharedProject(
        id: id, title: id == 'pr1' ? 'Night light that turns itself on' : 'Best launch angle', kind: id == 'pr1' ? 'circuit' : 'lab', labId: id == 'pr1' ? 'circuit-studio' : 'projectile', owner: 'Liya Tesfaye', username: 'demo.liya', isPublic: id == 'pr1', mine: true,
        notes: id == 'pr1' ? 'A light sensor and one transistor. The lamp comes on when the room is **dark**.' : 'Measured in the projectile lab.', at: DateTime.now().subtract(const Duration(days: 3)), readings: const [('Battery', '6 V'), ('Lamp current', '0.21 A')]);
  @override
  Future<SharedReport?> report(String id) async => id != 'rp1' ? null : SharedReport(
        id: id, title: 'Pendulum: what changes the time of one swing', author: 'Liya Tesfaye', username: 'demo.liya', shared: true, at: DateTime.now().subtract(const Duration(days: 9)),
        hypothesis: 'A longer string makes a slower swing. The mass changes nothing.', method: '1. Set the length.\n2. Time ten swings.\n3. Divide by ten.', conclusion: 'Four times the length gave twice the time.',
        results: const [ReportItem(columns: ['#', 'Length (m)', 'Time (s)'], rows: [['1', '0.25', '1.00'], ['2', '0.50', '1.42'], ['3', '1.00', '2.01']])]);
  @override
  Future<void> unlist(String id) async {}
}

PublicPages publicPages() => AppConfig.live ? LivePublicPages() : DemoPublicPages();
