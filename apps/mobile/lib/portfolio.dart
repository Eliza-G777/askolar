/// A person's own portfolio: a few words, a picture, links, and which projects show on it. Others see it only once it is public;
/// the database shortens a child's name and leaves out their picture for people outside the school.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

typedef PortfolioLink = ({String label, String url});

class Portfolio {
  const Portfolio({this.profession = '', this.headline = '', this.bio = '', this.photo = '', this.skills = const [], this.interests = '', this.links = const [], this.linkedin = '', this.isPublic = false});
  final String profession, headline, bio, photo, interests, linkedin;
  final List<String> skills;
  final List<PortfolioLink> links;
  final bool isPublic;

  factory Portfolio.fromRow(Map<String, dynamic> r) => Portfolio(
        profession: '${r['profession'] ?? ''}', headline: '${r['headline'] ?? ''}', bio: '${r['bio'] ?? ''}', photo: '${r['photo'] ?? ''}', interests: '${r['interests'] ?? ''}', linkedin: '${r['linkedin'] ?? ''}',
        skills: [for (final x in (r['skills'] as List? ?? const [])) '$x'], isPublic: r['is_public'] == true,
        links: [for (final x in (r['links'] is List ? r['links'] as List : const [])) if (x is Map) (label: '${x['label'] ?? ''}', url: '${x['url'] ?? ''}')],
      );

  static List<String> skillsFrom(String text) => {for (final x in text.split(RegExp('[,፣]'))) if (x.trim().isNotEmpty) x.trim()}.take(20).toList();

  /// The first thing that is wrong, as a phrase key.
  String? get problem => linkedin.isNotEmpty && !RegExp(r'^https://([a-z]+\.)?linkedin\.com/', caseSensitive: false).hasMatch(linkedin)
      ? 'poBadLinkedin'
      : links.any((l) => !RegExp(r'^https?://\S+\.\S+', caseSensitive: false).hasMatch(l.url))
          ? 'poBadLink'
          : photo.length > maxPhoto ? 'exCoverBig' : null;
  static const maxPhoto = 300000;

  Map<String, dynamic> get row => {
        'profession': profession, 'headline': headline, 'bio': bio, 'photo': photo, 'skills': skills, 'interests': interests, 'linkedin': linkedin, 'is_public': isPublic,
        'links': [for (final l in links.take(6)) {'label': l.label, 'url': l.url}],
      };
}

class PortfolioProject {
  const PortfolioProject({required this.id, required this.title, this.notes = '', this.at, this.shown = false});
  final String id, title, notes;
  final DateTime? at;
  final bool shown;
}

class MyPortfolio {
  const MyPortfolio({this.portfolio = const Portfolio(), this.projects = const [], this.badges = const [], this.reports = const []});
  final Portfolio portfolio;
  final List<PortfolioProject> projects;
  final List<String> badges;
  final List<({String id, String title, bool shown})> reports;
}

abstract class PortfolioSource {
  Future<MyPortfolio> mine(Profile who);
  Future<void> save(Profile who, Portfolio p);
  Future<void> show(Profile who, String projectId, bool on);
}

class LivePortfolio implements PortfolioSource {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  Future<MyPortfolio> mine(Profile who) async {
    final got = await Future.wait([
      _c.from('cv_profiles').select('profession,headline,bio,photo,skills,interests,links,linkedin,is_public').eq('user_id', who.id).limit(1),
      _c.from('projects').select('id,title,notes,is_public,updated_at').eq('user_id', who.id).order('updated_at', ascending: false).limit(100),
      _c.from('badges').select('name,awarded_at').eq('user_id', who.id).order('awarded_at', ascending: false).limit(60),
      _c.from('lab_reports').select('id,title,shared,updated_at').eq('user_id', who.id).order('updated_at', ascending: false).limit(20),
    ]).timeout(const Duration(seconds: 30));
    return MyPortfolio(
      portfolio: got[0].isEmpty ? const Portfolio() : Portfolio.fromRow(got[0].first),
      projects: [for (final r in got[1]) PortfolioProject(id: '${r['id']}', title: '${r['title'] ?? ''}', notes: '${r['notes'] ?? ''}', shown: r['is_public'] == true, at: DateTime.tryParse('${r['updated_at'] ?? ''}')?.toLocal())],
      badges: [for (final r in got[2]) '${r['name'] ?? ''}'],
      reports: [for (final r in got[3]) (id: '${r['id']}', title: '${r['title'] ?? ''}', shown: r['shared'] == true)],
    );
  }

  @override
  Future<void> save(Profile who, Portfolio p) async {
    try {
      await _c.from('cv_profiles').upsert({...p.row, 'user_id': who.id, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<void> show(Profile who, String projectId, bool on) async {
    try {
      final got = await _c.from('projects').update({'is_public': on}).eq('id', projectId).eq('user_id', who.id).select('id');
      if (got.isEmpty) throw const ActionFailure('You cannot change this');
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

class DemoPortfolio implements PortfolioSource {
  final _saved = <String, Portfolio>{};
  final shown = <String>{'pr1'};
  @override
  Future<MyPortfolio> mine(Profile who) async {
    final student = who.role == 'student', now = DateTime.now();
    return MyPortfolio(
      portfolio: _saved[who.id] ?? (student ? const Portfolio(headline: 'I like building things that move', skills: ['Circuits', 'Python']) : const Portfolio()),
      projects: !student ? const [] : [
        PortfolioProject(id: 'pr1', title: 'Night light that turns itself on', notes: 'A light sensor and one transistor.', at: now.subtract(const Duration(days: 3)), shown: shown.contains('pr1')),
        PortfolioProject(id: 'pr2', title: 'Best launch angle', notes: 'Measured in the projectile lab.', at: now.subtract(const Duration(days: 12)), shown: shown.contains('pr2')),
      ],
      badges: student ? const ['Circuit builder'] : const [],
      reports: student ? const [(id: 'rp1', title: 'Pendulum: what changes the time of one swing', shown: true)] : const [],
    );
  }

  @override
  Future<void> save(Profile who, Portfolio p) async => _saved[who.id] = p;
  @override
  Future<void> show(Profile who, String projectId, bool on) async => on ? shown.add(projectId) : shown.remove(projectId);
}

final _demo = DemoPortfolio();
PortfolioSource portfolioSource() => AppConfig.live ? LivePortfolio() : _demo;
/// Who has one: a parent has none, and a tutor's public page is their tutor profile.
bool hasPortfolio(Profile? u) => const {'student', 'teacher', 'educator', 'admin'}.contains(u?.role);
