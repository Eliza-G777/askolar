/// A class: what its teacher posts and sets, its comments, and who is in it. The database's row rules decide who may read and change each
/// part (members read; the class's teachers and the school's staff write); the app asks and shows.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'explore_data.dart' show DemoExplore;
import 'models.dart';
import 'school_office.dart' show dayText, schoolOf;
import 'services.dart';

const workKinds = ['course', 'lab', 'exam', 'assignment', 'material'];

String _t(Object? v) => '${v ?? ''}'.trim();

/// Something a teacher put in the class: an announcement, or a piece of class work.
class ClassPost {
  const ClassPost({this.id = '', this.kind = 'announcement', this.title = '', this.body = '', this.ref = '', this.link = '', this.author = '', this.due, this.at});
  final String id, kind, title, body, ref, link, author;
  final DateTime? due, at;
  factory ClassPost.fromRow(Map<String, dynamic> r) => ClassPost(
      id: _t(r['id']), kind: _t(r['kind']), title: _t(r['title']), body: _t(r['body']), ref: _t(r['ref_id']), link: _t(r['link']), author: _t(r['author_id']),
      due: DateTime.tryParse('${r['due_date'] ?? ''}'), at: DateTime.tryParse('${r['created_at'] ?? ''}'));
  bool get isWork => kind != 'announcement';

  /// Where it opens: a page of Supademy, a secure web address, or nothing.
  String get opens => switch (kind) {
        'course' when ref.isNotEmpty => '#course-$ref',
        'exam' when ref.isNotEmpty => '#exam-$ref',
        'assignment' when ref.isNotEmpty => '#assignment-$ref',
        'lab' when ref.isNotEmpty => '#$ref',
        _ => link.toLowerCase().startsWith('https://') ? link : '',
      };
  Map<String, dynamic> get row => {'kind': kind, 'title': title.trim(), 'body': body.trim(), 'ref_id': ref, 'link': link.trim(), 'due_date': due == null ? null : dayText(due!)};
}

class ClassComment {
  const ClassComment({required this.id, required this.post, required this.author, required this.body, this.at});
  final String id, post, author, body;
  final DateTime? at;
}

class ClassPerson {
  const ClassPerson({required this.id, required this.name, this.username = '', this.grade = '', this.teacher = false});
  final String id, name, username, grade;
  final bool teacher;
}

/// Liya Tesfaye becomes Liya T.: how a student sees another student.
String firstAndInitial(String name) {
  final w = name.trim().split(RegExp(r'\s+'));
  return w.length < 2 ? name.trim() : '${w.first} ${String.fromCharCode(w[1].runes.first)}.';
}

class ClassRoom {
  const ClassRoom({this.id = '', required this.name, this.subject = '', this.grade = '', this.about = '', this.code = '', this.owner = '', this.school = '', this.archived = false,
      this.people = const [], this.posts = const [], this.comments = const [], this.likes = const {}});
  final String id, name, subject, grade, about, code, owner, school;
  final bool archived;
  final List<ClassPerson> people;
  final List<ClassPost> posts;
  final List<ClassComment> comments;
  /// Who liked each post.
  final Map<String, Set<String>> likes;

  /// The class's teachers and the school's admins and teachers run it, as in the database (staff_of_class).
  bool runBy(Profile? u) => u != null && const {'teacher', 'educator', 'admin'}.contains(u.role) && (owner == u.id || (schoolOf(u).isNotEmpty && schoolOf(u) == school) || school == 'demo-school' || people.any((p) => p.id == u.id && p.teacher));

  /// A person's name for [me]: whole for the class's staff, for oneself and for teachers; short for another student.
  String nameOf(String id, Profile? me, {String unknown = ''}) {
    final p = people.where((p) => p.id == id).firstOrNull;
    if (p == null) return unknown;
    return p.teacher || p.id == me?.id || runBy(me) ? p.name : firstAndInitial(p.name);
  }
}

/// Something that can be put in the class: a course, an exam, an assignment or a lab.
typedef WorkChoice = ({String id, String title, String note});

abstract class Classroom {
  /// Null when there is no such class, or it is not this person's.
  Future<ClassRoom?> room(String id);
  Future<String> saveClass(ClassRoom c);
  Future<String> newCode(String classId);
  Future<void> post(String classId, ClassPost p);
  Future<void> removePost(String id);
  Future<void> comment(String postId, String text);
  Future<void> removeComment(String id);
  Future<void> like(String postId, bool on);
  Future<void> removePerson(String classId, String userId);
  Future<void> leave(String classId);
  /// What a teacher can set: published courses, exams and assignments first, drafts marked.
  Future<List<WorkChoice>> choices(String kind);
  Future<List<({String id, String name})>> subjects();
}

class LiveClassroom implements Classroom {
  SupabaseClient get _c => Supabase.instance.client;
  String get _me => _c.auth.currentUser?.id ?? '';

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
  Future<List<Map<String, dynamic>>> _changed(Future<List<Map<String, dynamic>>> Function() write) => _try(() async {
        final r = await write();
        if (r.isEmpty) throw const ActionFailure('Only the class\'s teachers can do this');
        return r;
      });

  @override
  Future<ClassRoom?> room(String id) => _try(() async {
        if (!RegExp(r'^[0-9a-f-]{36}$', caseSensitive: false).hasMatch(id)) return null;
        final c = await _c.from('classes').select('id,name,subject_id,grade,description,code,owner_id,school_id,archived').eq('id', id).maybeSingle();
        if (c == null) return null;
        final got = await Future.wait<dynamic>([
          _c.rpc('class_people', params: {'p_class': id}),
          _c.from('class_posts').select('id,kind,title,body,ref_id,link,author_id,due_date,created_at').eq('class_id', id).order('created_at', ascending: false).limit(100),
        ]);
        final posts = [for (final r in got[1] as List) ClassPost.fromRow((r as Map).cast<String, dynamic>())], ids = [for (final p in posts) p.id];
        final comments = <ClassComment>[], likes = <String, Set<String>>{};
        if (ids.isNotEmpty) {
          for (final r in await _c.from('post_comments').select('id,post_id,author_id,body,created_at').inFilter('post_id', ids).order('created_at', ascending: false).limit(500)) {
            comments.insert(0, ClassComment(id: _t(r['id']), post: _t(r['post_id']), author: _t(r['author_id']), body: _t(r['body']), at: DateTime.tryParse('${r['created_at'] ?? ''}')));
          }
          try {
            for (final r in await _c.from('post_likes').select('post_id,user_id').inFilter('post_id', ids).limit(1000)) { (likes['${r['post_id']}'] ??= {}).add('${r['user_id']}'); }
          } catch (_) {/* the hearts are a nicety */}
        }
        return ClassRoom(
          id: id, name: _t(c['name']), subject: _t(c['subject_id']), grade: _t(c['grade']), about: _t(c['description']), code: _t(c['code']), owner: _t(c['owner_id']), school: _t(c['school_id']), archived: c['archived'] == true,
          posts: posts, comments: comments, likes: likes,
          people: [for (final p in got[0] as List? ?? const []) if (p is Map) ClassPerson(id: _t(p['user_id']), name: _t(p['full_name']), username: _t(p['username']), grade: _t(p['grade']), teacher: p['role'] == 'teacher')]);
      });

  @override
  Future<String> saveClass(ClassRoom c) async {
    final f = {'name': c.name.trim(), 'subject_id': c.subject, 'grade': c.grade.trim(), 'description': c.about.trim(), if (c.id.isNotEmpty) 'archived': c.archived};
    final r = await _changed(() => c.id.isEmpty ? _c.from('classes').insert(f).select('id') : _c.from('classes').update(f).eq('id', c.id).select('id'));
    return _t(r.first['id']);
  }

  @override
  Future<String> newCode(String classId) => _try(() async => '${await _c.rpc('reset_class_code', params: {'p_class': classId})}');
  @override
  Future<void> post(String classId, ClassPost p) => _changed(() => _c.from('class_posts').insert({...p.row, 'class_id': classId}).select('id'));
  @override
  Future<void> removePost(String id) => _changed(() => _c.from('class_posts').delete().eq('id', id).select('id'));
  @override
  Future<void> comment(String postId, String text) => _try(() async {
        final t = text.trim();
        await _c.from('post_comments').insert({'post_id': postId, 'author_id': _me, 'body': t.length > 2000 ? t.substring(0, 2000) : t});
      });
  @override
  Future<void> removeComment(String id) => _changed(() => _c.from('post_comments').delete().eq('id', id).select('id'));
  @override
  Future<void> like(String postId, bool on) => _try(() async => on
      ? await _c.from('post_likes').upsert({'post_id': postId, 'user_id': _me}, onConflict: 'post_id,user_id', ignoreDuplicates: true)
      : await _c.from('post_likes').delete().eq('post_id', postId).eq('user_id', _me));
  @override
  Future<void> removePerson(String classId, String userId) => _changed(() => _c.from('class_members').delete().eq('class_id', classId).eq('user_id', userId).select('user_id'));
  @override
  Future<void> leave(String classId) => _changed(() => _c.from('class_members').delete().eq('class_id', classId).eq('user_id', _me).select('user_id'));

  @override
  Future<List<WorkChoice>> choices(String kind) => _try(() async => switch (kind) {
        'course' => [for (final r in await _c.from('courses').select('id,title,published').order('title', ascending: true).limit(300)) (id: _t(r['id']), title: _t(r['title']), note: r['published'] == false ? 'draft' : '')],
        'exam' => [for (final r in await _c.from('exams').select('id,title,published').order('title', ascending: true).limit(300)) (id: _t(r['id']), title: _t(r['title']), note: r['published'] == false ? 'draft' : '')],
        'assignment' => [
            for (final r in await _c.from('assignments').select('id,title,published,courses(title)').order('created_at', ascending: false).limit(300))
              (id: _t(r['id']), title: _t(r['title']), note: r['published'] == false ? 'draft' : _t((r['courses'] as Map?)?['title'])),
          ],
        'lab' => [for (final r in await _c.from('labs').select('id,title,subject_id').eq('published', true).order('title', ascending: true).limit(300)) (id: _t(r['id']), title: _t(r['title']), note: '')],
        _ => const <WorkChoice>[],
      });
  @override
  Future<List<({String id, String name})>> subjects() => _try(() async => [for (final r in await _c.from('subjects').select('id,name').order('position', ascending: true).limit(60)) (id: _t(r['id']), name: _t(r['name']))]);
}

class DemoClassroom implements Classroom {
  DemoClassroom(this.who, {DateTime? now}) : _now = now ?? DateTime.now();
  final Profile? Function() who;
  final DateTime _now;
  int _made = 0;
  DateTime _ago(int days) => _now.subtract(Duration(days: days));
  String get _me => who()?.role == 'student' ? 'p3' : who()?.id ?? '';

  static const _people = [
    ClassPerson(id: 'p2', name: 'Bekele Hailu', username: 'demo.bekele', teacher: true),
    ClassPerson(id: 'p3', name: 'Liya Tesfaye', username: 'demo.liya', grade: 'Grade 11'),
    ClassPerson(id: 'p4', name: 'Natnael Kebede', username: 'demo.natnael', grade: 'Grade 11'),
    ClassPerson(id: 'p5', name: 'Ruth Mekonnen', username: 'demo.ruth', grade: 'Grade 11'),
  ];
  late final _rooms = <String, ClassRoom>{
    for (final (id, name, subject, code) in const [('c1', 'Grade 11 physics lab group', 'physics', 'PHYS11'), ('c2', 'Grade 11 mathematics', 'math', 'MATH11')])
      id: ClassRoom(id: id, name: name, subject: subject, grade: 'Grade 11', code: code, owner: 'p2', school: 'demo-school', people: _people),
  };
  late final _posts = <String, List<ClassPost>>{
    'c1': [
      ClassPost(id: 'cp1', body: 'Bring your lab notebook on Thursday. We measure the swing of a pendulum.', author: 'p2', at: _ago(1)),
      ClassPost(id: 'cp2', kind: 'lab', title: 'Pendulum and energy', ref: 'pendulum-energy', body: 'Find what changes the time of one swing.', author: 'p2', at: _ago(2), due: _now.add(const Duration(days: 4))),
      ClassPost(id: 'cp3', kind: 'material', title: 'Reading: simple harmonic motion', body: 'Read pages 40 to 44 of the textbook.', author: 'p2', at: _ago(6)),
    ],
  };
  late final _comments = [ClassComment(id: 'cc1', post: 'cp1', author: 'p4', body: 'Do we need a ruler too?', at: _ago(1)), ClassComment(id: 'cc2', post: 'cp1', author: 'p2', body: 'Yes, 30 cm is enough.', at: _ago(0))];
  final _likes = <String, Set<String>>{'cp1': {'p4', 'p5'}};

  ClassRoom _with(ClassRoom c, {List<ClassPerson>? people, String? code}) => ClassRoom(
      id: c.id, name: c.name, subject: c.subject, grade: c.grade, about: c.about, code: code ?? c.code, owner: c.owner, school: c.school, archived: c.archived, people: people ?? c.people,
      posts: List.of(_posts[c.id] ?? const []), comments: [for (final x in _comments) if (c.runBy(who()) || !DemoExplore.isBlocked(who(), c.nameOf(x.author, who()))) x], likes: {for (final e in _likes.entries) e.key: {...e.value}});

  /// The sample classes' names, for the list of them.
  List<ClassRoom> get all => [for (final c in _rooms.values) if (!c.archived) c];
  @override
  Future<ClassRoom?> room(String id) async => _rooms[id] == null ? null : _with(_rooms[id]!);
  @override
  Future<String> saveClass(ClassRoom c) async {
    final id = c.id.isEmpty ? 'made-${++_made}' : c.id, old = _rooms[id];
    _rooms[id] = ClassRoom(id: id, name: c.name.trim(), subject: c.subject, grade: c.grade.trim(), about: c.about.trim(), archived: c.archived,
        code: old?.code ?? 'CLASS${10 + _made}', owner: old?.owner ?? _me, school: old?.school ?? 'demo-school', people: old?.people ?? [ClassPerson(id: _me, name: who()?.fullName ?? '', teacher: true)]);
    return id;
  }
  @override
  Future<String> newCode(String classId) async {
    final code = 'NEW${100 + ++_made}';
    _rooms[classId] = _with(_rooms[classId]!, code: code);
    return code;
  }
  @override
  Future<void> post(String classId, ClassPost p) async => (_posts[classId] ??= [])
      .insert(0, ClassPost(id: 'made-${++_made}', kind: p.kind, title: p.title.trim(), body: p.body.trim(), ref: p.ref, link: p.link.trim(), author: _me, due: p.due, at: _now));
  @override
  Future<void> removePost(String id) async { for (final l in _posts.values) { l.removeWhere((p) => p.id == id); } }
  @override
  Future<void> comment(String postId, String text) async => _comments.add(ClassComment(id: 'made-${++_made}', post: postId, author: _me, body: text.trim(), at: _now));
  @override
  Future<void> removeComment(String id) async => _comments.removeWhere((c) => c.id == id);
  @override
  Future<void> like(String postId, bool on) async => on ? (_likes[postId] ??= {}).add(_me) : _likes[postId]?.remove(_me);
  @override
  Future<void> removePerson(String classId, String userId) async => _rooms[classId] = _with(_rooms[classId]!, people: [for (final p in _rooms[classId]!.people) if (p.id != userId) p]);
  @override
  Future<void> leave(String classId) => removePerson(classId, _me);
  @override
  Future<List<WorkChoice>> choices(String kind) async => switch (kind) {
        'lab' => const [(id: 'pendulum-energy', title: 'Pendulum and energy', note: ''), (id: 'ohms-law', title: 'Ohm’s law lab', note: '')],
        'exam' => const [(id: 'demo-exam', title: 'Motion: end of unit', note: ''), (id: 'demo-exam-2', title: 'Forces', note: 'draft')],
        'course' => const [(id: 'demo-course', title: 'Mechanics I', note: '')],
        _ => const [],
      };
  @override
  Future<List<({String id, String name})>> subjects() async => const [(id: 'physics', name: 'Physics'), (id: 'chemistry', name: 'Chemistry'), (id: 'biology', name: 'Biology'), (id: 'math', name: 'Mathematics')];
}

DemoClassroom? _demo;
/// The classes somebody made in the preview, for its list of classes.
List<ClassRoom> sampleClassesMade() => [for (final c in _demo?.all ?? const <ClassRoom>[]) if (c.id.startsWith('made-')) c];
Classroom classroom(Profile? Function() who) => AppConfig.live ? LiveClassroom() : (_demo ??= DemoClassroom(who));
