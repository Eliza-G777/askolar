/// Clubs, what they post, and the stories people write. The database decides who may read, join and answer (community_access and the
/// rules on each table) and how a person's name is shown; the app only asks and shows.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

DateTime? _at(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
int _n(Object? v) => (v as num?)?.toInt() ?? 0;
String _s(Object? v) => '${v ?? ''}'.trim();

class Club {
  const Club({required this.id, required this.slug, required this.name, this.nameAm = '', this.description = '', this.schoolId = '', this.joinRule = 'ask',
      this.members = 0, this.access = 0, this.role = '', this.asked = false, this.canJoin = false});
  final String id, slug, name, nameAm, description, schoolId;
  /// open (at once), ask (a leader answers) or closed (only a leader adds people).
  final String joinRule;
  final int members;
  /// 0 only what is public, 1 announcements and events, 2 a member, 3 a leader.
  final int access;
  /// Empty, member or leader.
  final String role;
  final bool asked, canJoin;

  factory Club.fromRow(Map<String, dynamic> r, [Map<String, dynamic>? status]) => Club(
      id: _s(r['id']), slug: _s(r['slug']), name: _s(r['name']), nameAm: _s(r['name_am']), description: _s(r['description']), schoolId: _s(r['school_id']),
      joinRule: _s(r['join_rule']).isEmpty ? 'ask' : _s(r['join_rule']), members: _n(status?['members']), access: _n(status?['access']), role: _s(status?['role']),
      asked: status?['asked'] == true, canJoin: status?['can_join'] == true);
}

class ClubPost {
  const ClubPost({required this.id, required this.kind, this.clubId = '', this.club = '', this.slug = '', this.title = '', this.body = '', this.startsAt, this.endsAt, this.place = '',
      this.pinned = false, this.locked = false, this.hidden = false, this.createdAt, this.author = '', this.byStaff = false, this.mine = false, this.likes = 0, this.liked = false, this.replies = 0, this.access = 0});
  /// post, question, announcement or event.
  final String kind;
  final String id, clubId, club, slug, title, body, place, author;
  final DateTime? startsAt, endsAt, createdAt;
  final bool pinned, locked, hidden, byStaff, mine, liked;
  final int likes, replies, access;

  factory ClubPost.fromRow(Map<String, dynamic> r) => ClubPost(
      id: _s(r['id']), kind: _s(r['kind']), clubId: _s(r['community_id']), club: _s(r['club']), slug: _s(r['slug']), title: _s(r['title']), body: _s(r['body']), place: _s(r['place']),
      startsAt: _at(r['starts_at']), endsAt: _at(r['ends_at']), createdAt: _at(r['created_at']), pinned: r['pinned'] == true, locked: r['locked'] == true, hidden: r['hidden'] == true,
      author: _s(r['author']), byStaff: r['author_staff'] == true, mine: r['mine'] == true, likes: _n(r['likes']), liked: r['liked'] == true, replies: _n(r['comments']), access: _n(r['access']));

  bool get isEvent => kind == 'event';
  bool over(DateTime now) => isEvent && (endsAt ?? startsAt?.add(const Duration(hours: 3)))?.isBefore(now) == true;
  /// Members answer; when a leader has closed the replies only leaders do.
  bool get canReply => !hidden && (access == 3 || (access == 2 && !locked));

  ClubPost withLike(bool on) => on == liked ? this : ClubPost(id: id, kind: kind, clubId: clubId, club: club, slug: slug, title: title, body: body, startsAt: startsAt, endsAt: endsAt, place: place,
      pinned: pinned, locked: locked, hidden: hidden, createdAt: createdAt, author: author, byStaff: byStaff, mine: mine, likes: likes + (on ? 1 : -1), liked: on, replies: replies, access: access);
}

/// What someone writes in a club. Announcements and events are for its leaders, and only those two can be shown to visitors.
class PostDraft {
  const PostDraft({required this.kind, this.title = '', this.body = '', this.startsAt, this.endsAt, this.place = '', this.public = false});
  final String kind, title, body, place;
  final DateTime? startsAt, endsAt;
  final bool public;

  static const kinds = ['question', 'post', 'announcement', 'event'];
  static bool forLeaders(String kind) => kind == 'announcement' || kind == 'event';

  /// The key of what is still missing, or null.
  String? get problem => title.trim().isEmpty && body.trim().isEmpty
      ? 'exNeedText'
      : kind != 'event' ? null : title.trim().isEmpty ? 'exNeedTitle' : startsAt == null ? 'exNeedWhen' : endsAt != null && endsAt!.isBefore(startsAt!) ? 'exEndsFirst' : null;

  Map<String, Object?> get row => {
        'kind': kind, 'title': title.trim(), 'body': body.trim(), 'place': kind == 'event' ? place.trim() : '',
        'starts_at': kind == 'event' ? startsAt?.toUtc().toIso8601String() : null, 'ends_at': kind == 'event' ? endsAt?.toUtc().toIso8601String() : null, 'is_public': public && forLeaders(kind),
      };
}

/// An answer to a post or a story.
class Reply {
  const Reply({required this.id, required this.body, required this.author, this.at, this.byStaff = false, this.mine = false, this.hidden = false});
  final String id, body, author;
  final DateTime? at;
  final bool byStaff, mine, hidden;

  factory Reply.fromRow(Map<String, dynamic> r, {String me = ''}) => Reply(id: _s(r['id']), body: _s(r['body']), author: _s(r['author'] ?? r['author_name']), at: _at(r['created_at']),
      byStaff: r['author_staff'] == true, mine: r['mine'] == true || (me.isNotEmpty && r['user_id'] == me), hidden: r['hidden'] == true);
}

class Story {
  const Story({required this.id, required this.title, this.excerpt = '', this.body = '', this.cover = '', this.tags = const [], this.at, this.author = '', this.username = '', this.likes = 0, this.liked = false,
      this.published = true, this.mine = false, this.replyCount = 0, this.replies = const []});
  final String id, title, excerpt, body, cover, author, username;
  final List<String> tags;
  final DateTime? at;
  final int likes, replyCount;
  final bool liked, published, mine;
  final List<Reply> replies;

  factory Story.fromRow(Map<String, dynamic> r, {String me = ''}) {
    final c = r['comments'], replies = c is List ? [for (final x in c) Reply.fromRow(Map<String, dynamic>.from(x as Map), me: me)] : const <Reply>[];
    return Story(id: _s(r['id']), title: _s(r['title']), excerpt: _s(r['excerpt']), body: _s(r['body']), cover: _s(r['cover']), tags: [for (final t in (r['tags'] as List? ?? const [])) '$t'],
        at: _at(r['created_at']), author: _s(r['author_name']), username: _s(r['author_username']), likes: _n(r['likes']), liked: r['liked'] == true, published: r['published'] != false,
        mine: me.isNotEmpty && r['user_id'] == me, replyCount: c is num ? c.toInt() : replies.length, replies: replies);
  }

  /// The cover when it came inside the answer (that is how the website stores one); nothing is fetched from another address.
  Uint8List? get coverBytes => pictureBytes(cover);
  static Uint8List? pictureBytes(String cover) {
    final m = RegExp(r'^data:image/(?:png|jpe?g|webp|gif);base64,').firstMatch(cover);
    if (m == null) return null;
    try { return base64Decode(cover.substring(m.end)); } catch (_) { return null; }
  }

  bool matches(String q, String tag) => (tag.isEmpty || tags.contains(tag)) && (q.trim().isEmpty || '$title $excerpt $author'.toLowerCase().contains(q.trim().toLowerCase()));
}

/// A story being written or changed. The limits are the database's.
class StoryDraft {
  const StoryDraft({this.id = '', required this.title, this.body = '', this.cover = '', this.tags = '', this.published = true});
  /// Empty for a new story.
  final String id;
  final String title, body, cover, tags;
  final bool published;
  static const maxCover = 300000;

  /// The first thing that is still wrong, as a phrase key.
  String? get problem => title.trim().isEmpty ? 'exNeedStoryTitle' : published && body.trim().isEmpty ? 'exNeedStoryBody' : cover.length > maxCover ? 'exCoverBig' : null;
  /// Up to eight, small letters, without the # some people type.
  List<String> get tagList => {for (final t in tags.split(RegExp('[,፣]'))) t.trim().toLowerCase().replaceFirst(RegExp('^#+'), '')}.where((t) => t.isNotEmpty).take(8).toList();
  Map<String, dynamic> get row => {'title': title.trim(), 'body': body.trim(), 'cover': cover, 'tags': tagList, 'published': published};
}

/// Something a person tells the teachers about.
class ReportAbout {
  const ReportAbout({required this.type, required this.id, required this.label, required this.link});
  /// community_post, community_comment, blog_post or blog_comment.
  final String type;
  final String id, label, link;
}
const reportReasons = ['unsafe', 'bullying', 'inappropriate', 'spam', 'privacy', 'other'];

abstract class ExploreSource {
  Future<List<Club>> clubs();
  /// Null when there is no such club, or the person may not see it.
  Future<Club?> club(String slug);
  /// Posts of my clubs and my school's clubs, or of one club. [before] asks for older ones.
  Future<List<ClubPost>> feed({String? clubId, DateTime? before});
  /// What a club shows to everybody (no names).
  Future<List<ClubPost>> shared(String clubId);
  Future<ClubPost?> post(String id);
  Future<List<Reply>> replies(String postId);
  /// 'member' at once, or 'asked' when a leader answers first.
  Future<String> join(String clubId);
  Future<void> leave(String clubId);
  Future<void> like(String postId, bool on);
  Future<void> reply(String postId, String body);
  Future<void> removeReply(String id);
  Future<void> write(String clubId, PostDraft post);
  /// My own post, or any post of a club I lead.
  Future<void> removePost(String id);

  Future<List<Story>> stories();
  Future<Story?> story(String id);
  Future<void> likeStory(String id, bool on);
  Future<void> replyToStory(String id, String body);
  Future<void> removeStoryReply(String id);
  Future<void> saveStory(StoryDraft d);
  Future<void> removeStory(String id);

  Future<void> report(ReportAbout what, String reason, String details);
}

/// How many posts one page of the feed brings.
const feedPage = 30;

final _uuid = RegExp(r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$');

class LiveExplore implements ExploreSource {
  SupabaseClient get _c => Supabase.instance.client;
  String get _me => _c.auth.currentUser?.id ?? '';
  static const _card = 'id,slug,name,name_am,description,school_id,join_rule';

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

  List<Map<String, dynamic>> _rows(Object? v) => [for (final r in (v as List? ?? const [])) Map<String, dynamic>.from(r as Map)];

  @override
  Future<List<Club>> clubs() => _try(() async {
        final got = await Future.wait<Object?>([
          _c.from('communities').select(_card).eq('status', 'active').order('name', ascending: true).limit(500),
          _c.rpc('community_status'),
        ]);
        final status = {for (final r in _rows(got[1])) r['id']: r};
        return [for (final r in _rows(got[0])) Club.fromRow(r, status[r['id']])];
      });

  @override
  Future<Club?> club(String slug) => _try(() async {
        final r = await _c.from('communities').select(_card).eq('slug', slug).eq('status', 'active').maybeSingle();
        if (r == null) return null;
        return Club.fromRow(r, _rows(await _c.rpc('community_status', params: {'p_ids': [r['id']]})).firstOrNull);
      });

  @override
  Future<List<ClubPost>> feed({String? clubId, DateTime? before}) => _try(() async => [
        for (final r in _rows(await _c.rpc('community_feed', params: {'p_community': clubId, 'p_before': before?.toUtc().toIso8601String(), 'p_limit': feedPage}))) ClubPost.fromRow(r),
      ]);

  @override
  Future<List<ClubPost>> shared(String clubId) => _try(() async => [for (final r in _rows(await _c.rpc('community_public', params: {'p_community': clubId}))) ClubPost.fromRow(r)]);

  @override
  Future<ClubPost?> post(String id) async {
    if (!_uuid.hasMatch(id)) return null;
    final r = await _try(() async => _rows(await _c.rpc('community_feed', params: {'p_post': id})).firstOrNull);
    return r == null ? null : ClubPost.fromRow(r);
  }

  @override
  Future<List<Reply>> replies(String postId) => _try(() async => [for (final r in _rows(await _c.rpc('community_thread', params: {'p_post': postId}))) Reply.fromRow(r)]);

  @override
  Future<String> join(String clubId) => _try(() async => '${await _c.rpc('join_community', params: {'p_community': clubId})}');
  @override
  Future<void> leave(String clubId) => _try(() async => await _c.rpc('leave_community', params: {'p_community': clubId}));

  Future<void> _like(String table, String postId, bool on) => _try(() async {
        if (on) {
          await _c.from(table).upsert({'post_id': postId, 'user_id': _me}, onConflict: 'post_id,user_id', ignoreDuplicates: true);
        } else {
          await _c.from(table).delete().eq('post_id', postId).eq('user_id', _me);
        }
      });
  @override
  Future<void> like(String postId, bool on) => _like('community_likes', postId, on);
  @override
  Future<void> write(String clubId, PostDraft post) => _try(() async => await _c.from('community_posts').insert({...post.row, 'community_id': clubId}));
  @override
  Future<void> removePost(String id) => _try(() async {
        // the database removes nothing, without complaint, for someone who may not
        if ((await _c.from('community_posts').delete().eq('id', id).select('id')).isEmpty) throw const ActionFailure('Not allowed');
      });
  @override
  Future<void> reply(String postId, String body) => _try(() async => await _c.from('community_comments').insert({'post_id': postId, 'body': body.trim()}));
  @override
  Future<void> removeReply(String id) => _try(() async => await _c.from('community_comments').delete().eq('id', id));

  @override
  Future<List<Story>> stories() => _try(() async => [for (final r in _rows(await _c.rpc('blog_list'))) Story.fromRow(r, me: _me)]);
  @override
  Future<Story?> story(String id) async {
    if (!_uuid.hasMatch(id)) return null;
    final r = await _try(() async => await _c.rpc('blog_get', params: {'p_id': id}));
    return r is Map ? Story.fromRow(Map<String, dynamic>.from(r), me: _me) : null;
  }

  @override
  Future<void> likeStory(String id, bool on) => _like('blog_likes', id, on);
  @override
  Future<void> replyToStory(String id, String body) => _try(() async => await _c.from('blog_comments').insert({'post_id': id, 'body': body.trim()}));
  @override
  Future<void> removeStoryReply(String id) => _try(() async => await _c.from('blog_comments').delete().eq('id', id));
  @override
  Future<void> saveStory(StoryDraft d) => _try(() async {
        if (d.id.isEmpty) return await _c.from('blog_posts').insert(d.row);
        final got = await _c.from('blog_posts').update({...d.row, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', d.id).select('id');
        if (got.isEmpty) throw const ActionFailure('Not allowed');
      });
  @override
  Future<void> removeStory(String id) => _try(() async => await _c.from('blog_posts').delete().eq('id', id));

  @override
  Future<void> report(ReportAbout what, String reason, String details) => _try(() async => await _c.from('reports').insert({
        'reporter_id': _me, 'target_type': what.type, 'target_id': what.id, 'target_label': what.label.length > 200 ? what.label.substring(0, 200) : what.label,
        'target_link': what.link, 'reason': reason, 'details': details.trim(),
      }));
}

/// Sample clubs and stories, kept while the app is open. The rules here follow the database's.
class DemoExplore implements ExploreSource {
  DemoExplore(this.who);
  final Profile? Function() who;

  static const _robotics = Club(id: 'club-robotics', slug: 'robotics-club', name: 'Robotics Club', nameAm: 'የሮቦቲክስ ክበብ', description: 'We build small robots and learn to program them.', schoolId: 'demo-school', joinRule: 'open');
  static const _science = Club(id: 'club-science', slug: 'science-club', name: 'Science Club', nameAm: 'የሳይንስ ክበብ', description: 'Experiments after class, every Wednesday.', schoolId: 'demo-school');
  final _members = <String, Set<String>>{'club-robotics': {'demo-student', 'demo-teacher', 'x1', 'x2', 'x3'}, 'club-science': {'demo-teacher', 'x1', 'x4'}};
  final _asked = <String>{}, _liked = <String>{};
  final _said = <String, List<(Reply, String)>>{
    'post-question': [(Reply(id: 'r1', body: 'Check the battery first, then turn the motor by hand. If it is stiff, the gear is too tight.', author: 'Bekele Hailu', byStaff: true, at: DateTime.now().subtract(const Duration(hours: 20))), 'demo-teacher')],
    'story-1': [(Reply(id: 'r2', body: 'Clear photos! What did you use for the wheels?', author: 'Natnael K.', at: DateTime.now().subtract(const Duration(days: 1))), 'x1')],
  };
  int _made = 0;

  Profile _need() => who() ?? (throw const ActionFailure('Please log in first'));
  bool _teaches(Profile p) => p.role == 'teacher';
  bool _may(Profile? p) => p != null && const {'student', 'teacher', 'pending'}.contains(p.role);
  int _access(Club c) {
    final p = who();
    if (p == null) return 0;
    if (_members[c.id]!.contains(p.id)) return _teaches(p) ? 3 : 2;
    return _may(p) ? 1 : 0;
  }

  Club _with(Club c) {
    final p = who(), a = _access(c);
    return Club(id: c.id, slug: c.slug, name: c.name, nameAm: c.nameAm, description: c.description, schoolId: c.schoolId, joinRule: c.joinRule, members: _members[c.id]!.length, access: a,
        role: a == 3 ? 'leader' : a == 2 ? 'member' : '', asked: _asked.contains('${p?.id} ${c.id}'), canJoin: _may(p) && a < 2);
  }

  late final List<ClubPost> _posts = () {
    final now = DateTime.now(), day = now.add(const Duration(days: 6));
    ClubPost p(Club c, String id, String kind, String title, String body, Duration ago, String author, {bool staff = false, bool pinned = false, DateTime? at, String place = ''}) =>
        ClubPost(id: id, kind: kind, clubId: c.id, club: c.name, slug: c.slug, title: title, body: body, createdAt: now.subtract(ago), author: author, byStaff: staff, pinned: pinned, startsAt: at, endsAt: at?.add(const Duration(hours: 2)), place: place, likes: id.length % 4);
    return [
      p(_robotics, 'post-event', 'event', 'Robot build afternoon', 'Bring a bottle cap and a small battery if you have one.', const Duration(hours: 5), 'Bekele Hailu', staff: true, at: DateTime(day.year, day.month, day.day, 15), place: 'Physics lab'),
      p(_robotics, 'post-question', 'question', 'My line follower stops on corners', 'It follows a straight line well, then stops at the first corner. What should I try?', const Duration(days: 1), 'Natnael K.'),
      p(_robotics, 'post-plan', 'announcement', 'What we build this term', 'First a line follower, then a small arm. Everyone can join, no experience needed.', const Duration(days: 4), 'Bekele Hailu', staff: true, pinned: true),
      p(_science, 'post-science', 'announcement', 'Wednesday: how soap works', 'We mix oil and water, then find out what soap changes.', const Duration(days: 2), 'Bekele Hailu', staff: true),
    ];
  }();

  ClubPost _seen(ClubPost p) {
    final c = [_robotics, _science].firstWhere((x) => x.id == p.clubId), on = _liked.contains('${who()?.id} ${p.id}');
    return ClubPost(id: p.id, kind: p.kind, clubId: p.clubId, club: p.club, slug: p.slug, title: p.title, body: p.body, startsAt: p.startsAt, endsAt: p.endsAt, place: p.place, pinned: p.pinned, createdAt: p.createdAt,
        author: p.author, byStaff: p.byStaff, mine: _wrote[p.id] == who()?.id && who() != null, likes: p.likes + (on ? 1 : 0), liked: on, replies: _access(c) >= 2 ? (_said[p.id]?.length ?? 0) : 0, access: _access(c));
  }

  final _wrote = <String, String>{};   // post id -> who wrote it here
  static final _contact = RegExp(r'[\w.+-]+@[\w-]+\.\w+|(?:\+?\d[\s-]?){9,}');

  @override
  Future<void> write(String clubId, PostDraft post) async {
    final p = _need(), c = [_robotics, _science].firstWhere((x) => x.id == clubId), a = _access(c);
    if (a < 2) throw const ActionFailure('Join the club to post in it');
    if (a < 3 && PostDraft.forLeaders(post.kind)) throw const ActionFailure('Only the club\'s leaders can post announcements and events');
    if (_contact.hasMatch('${post.title} ${post.body} ${post.place}')) throw const ActionFailure('Please do not share phone numbers or email addresses here');
    final id = 'wrote-${_wrote.length}';
    _wrote[id] = p.id;
    _posts.add(ClubPost(id: id, kind: post.kind, clubId: c.id, club: c.name, slug: c.slug, title: post.title.trim(), body: post.body.trim(), startsAt: post.startsAt, endsAt: post.endsAt, place: post.place.trim(), createdAt: DateTime.now(),
        author: p.fullName, byStaff: p.role == 'teacher'));
  }

  @override
  Future<void> removePost(String id) async {
    final p = (await post(id)) ?? (throw const ActionFailure('Not allowed'));
    if (!p.mine && p.access < 3) throw const ActionFailure('Not allowed');
    _posts.removeWhere((x) => x.id == id);
  }

  bool _reads(ClubPost p) => p.access >= 2 || (p.access == 1 && const {'announcement', 'event'}.contains(p.kind));

  @override
  Future<List<Club>> clubs() async => [_with(_robotics), _with(_science)];
  @override
  Future<Club?> club(String slug) async => (await clubs()).where((c) => c.slug == slug).firstOrNull;
  @override
  Future<List<ClubPost>> feed({String? clubId, DateTime? before}) async {
    final out = [for (final p in _posts.map(_seen)) if ((clubId == null || p.clubId == clubId) && _reads(p) && (before == null || p.createdAt!.isBefore(before))) p];
    return out..sort((a, b) => clubId != null && a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.createdAt!.compareTo(a.createdAt!));
  }

  @override
  Future<List<ClubPost>> shared(String clubId) async => [
        for (final p in _posts) if (p.clubId == clubId && const {'announcement', 'event'}.contains(p.kind)) ClubPost(id: p.id, kind: p.kind, title: p.title, body: p.body, startsAt: p.startsAt, endsAt: p.endsAt, place: p.place, createdAt: p.createdAt),
      ];
  @override
  Future<ClubPost?> post(String id) async => _posts.map(_seen).where((p) => p.id == id && _reads(p)).firstOrNull;

  List<Reply> _heard(String id) => [for (final (r, by) in _said[id] ?? const <(Reply, String)>[]) Reply(id: r.id, body: r.body, author: r.author, at: r.at, byStaff: r.byStaff, mine: by == who()?.id)];
  @override
  Future<List<Reply>> replies(String postId) async => ((await post(postId))?.access ?? 0) < 2 ? [] : _heard(postId);

  @override
  Future<String> join(String clubId) async {
    final p = _need();
    if (!_may(p)) throw const ActionFailure('This club is only for people of its school');
    if (clubId == _robotics.id) { _members[clubId]!.add(p.id); return 'member'; }
    _asked.add('${p.id} $clubId');
    return 'asked';
  }

  @override
  Future<void> leave(String clubId) async {
    final p = _need();
    if (_teaches(p) && _members[clubId]!.contains(p.id)) throw const ActionFailure('A club needs a leader. Make someone else a leader first.');
    _members[clubId]!.remove(p.id);
    _asked.remove('${p.id} $clubId');
  }

  @override
  Future<void> like(String postId, bool on) async { final k = '${_need().id} $postId'; on ? _liked.add(k) : _liked.remove(k); }

  void _say(String id, String body) {
    final p = _need(), t = body.trim();
    if (RegExp(r'[\w.+-]+@[\w-]+\.\w+|(?:\+?\d[\s-]?){9,}').hasMatch(t)) throw const ActionFailure('Please do not share phone numbers or email addresses here');
    final parts = p.fullName.split(' ');
    (_said[id] ??= []).add((Reply(id: 'said-${_made++}', body: t, author: _teaches(p) || parts.length < 2 ? p.fullName : '${parts.first} ${parts.last[0]}.', byStaff: _teaches(p), at: DateTime.now()), p.id));
  }

  void _unsay(String id) { final me = _need().id; for (final l in _said.values) { l.removeWhere((x) => x.$1.id == id && x.$2 == me); } }

  @override
  Future<void> reply(String postId, String body) async {
    if ((await post(postId))?.canReply != true) throw const ActionFailure('You cannot change this');
    _say(postId, body);
  }

  @override
  Future<void> removeReply(String id) async => _unsay(id);

  Story _told(Story s, {bool whole = false}) {
    final on = _liked.contains('${who()?.id} ${s.id}'), r = _heard(s.id);
    return Story(id: s.id, title: s.title, excerpt: s.excerpt, body: whole ? s.body : '', cover: s.cover, published: s.published, mine: _isMine(s), tags: s.tags, at: s.at, author: s.author, username: s.username, likes: s.likes + (on ? 1 : 0), liked: on, replyCount: r.length, replies: whole ? r : const []);
  }

  late final List<Story> _stories = [
    Story(id: 'story-1', title: 'My first line follower', excerpt: 'I built a small robot that follows a black line on paper.', tags: const ['robotics', 'project'], at: DateTime.now().subtract(const Duration(days: 2)), author: 'Liya T.', username: 'demo.liya', likes: 4,
        body: 'I built a small robot that follows a black line on paper.\n\n## What I used\n- two motors\n- one light sensor\n- a battery\n\nThe hard part was the **corners**: it kept losing the line until I made it slower.'),
    Story(id: 'story-2', title: 'Why does a pendulum keep its time?', excerpt: 'I changed the weight, the length and the push. Only one of them mattered.', tags: const ['physics'], at: DateTime.now().subtract(const Duration(days: 6)), author: 'Natnael K.', username: 'demo.natnael', likes: 2,
        body: 'I changed the weight, the length and the push. Only one of them mattered: the length.\n\nTry it in the pendulum lab and see.'),
  ];
  bool _isMine(Story s) => who() != null && s.username == who()!.username;
  @override
  Future<List<Story>> stories() async => [for (final s in _stories) if (s.published || _isMine(s)) _told(s)];
  @override
  Future<Story?> story(String id) async => [for (final s in _stories) if (s.id == id && (s.published || _isMine(s))) _told(s, whole: true)].firstOrNull;
  @override
  Future<void> saveStory(StoryDraft d) async {
    _need();
    final me = who()!, i = _stories.indexWhere((s) => s.id == d.id), old = i < 0 ? null : _stories[i];
    if (old != null && !_isMine(old)) throw const ActionFailure('Not allowed');
    final flat = d.body.trim().replaceAll(RegExp(r'\s+'), ' ');
    final now = Story(id: old?.id ?? 'story-${_stories.length + 1}-${DateTime.now().microsecondsSinceEpoch}', title: d.title.trim(), body: d.body.trim(), excerpt: flat.length > 220 ? flat.substring(0, 220) : flat,
        cover: d.cover, tags: d.tagList, published: d.published, at: old?.at ?? DateTime.now(), author: old?.author ?? me.fullName, username: me.username, likes: old?.likes ?? 0);
    old == null ? _stories.insert(0, now) : _stories[i] = now;
  }
  @override
  Future<void> removeStory(String id) async {
    _need();
    _stories.removeWhere((s) => s.id == id && _isMine(s));
  }
  @override
  Future<void> likeStory(String id, bool on) => like(id, on);
  @override
  Future<void> replyToStory(String id, String body) async => _say(id, body);
  @override
  Future<void> removeStoryReply(String id) async => _unsay(id);

  /// What was reported, so a test can see it.
  final reported = <(ReportAbout, String, String)>[];
  @override
  Future<void> report(ReportAbout what, String reason, String details) async { _need(); reported.add((what, reason, details)); }
}

DemoExplore? _demo;
/// One sample world while the app is open, so a club stays joined when its page is opened again.
ExploreSource exploreSource(Profile? Function() who) => AppConfig.live ? LiveExplore() : (_demo ??= DemoExplore(who));
