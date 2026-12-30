import 'dart:convert';
import 'dart:typed_data';

import 'package:supademy_mobile/explore_data.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/offline.dart';
import 'package:supademy_mobile/classroom.dart';
import 'package:supademy_mobile/screens/account.dart';
import 'package:supademy_mobile/screens/blocked.dart';
import 'package:supademy_mobile/screens/explore.dart';
import 'package:supademy_mobile/screens/photos.dart' show pickCover;
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _liya = Profile(id: 'demo-student', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student');
const _tigist = Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');

/// The sample world, with one thing that can be made to fail.
class _Flaky extends DemoExplore {
  _Flaky(super.who);
  bool down = false;
  @override
  Future<void> reply(String postId, String body) => down ? throw const NoNetwork() : super.reply(postId, body);
  @override
  Future<void> like(String postId, bool on) => down ? throw const NoNetwork() : super.like(postId, on);
}

void main() {
  test('a post row: who may answer, when an event is over, and a like that counts once', () {
    ClubPost p(Map<String, dynamic> r) => ClubPost.fromRow({'id': '1', 'kind': 'question', 'access': 2, ...r});
    expect(p({}).canReply, isTrue);
    expect(p({'locked': true}).canReply, isFalse);
    expect(p({'locked': true, 'access': 3}).canReply, isTrue);
    expect(p({'access': 1}).canReply, isFalse);
    expect(p({'hidden': true, 'access': 3}).canReply, isFalse);
    final now = DateTime(2027, 1, 10, 12);
    expect(p({'kind': 'event', 'starts_at': '2027-01-10T08:00:00'}).over(now), isTrue);
    expect(p({'kind': 'event', 'starts_at': '2027-01-10T08:00:00', 'ends_at': '2027-01-10T18:00:00'}).over(now), isFalse);
    expect(p({'likes': 2}).withLike(true).withLike(true).likes, 3);
  });

  test('a story row: answers as a list or a number, mine is mine, and only a picture inside the answer is shown', () {
    final s = Story.fromRow({'id': '1', 'title': 'T', 'cover': 'data:image/png;base64,AAEC', 'comments': [{'id': 'c', 'body': 'b', 'author_name': 'Liya T.', 'user_id': 'me'}]}, me: 'me');
    expect((s.replyCount, s.replies.single.mine), (1, true));
    expect(s.coverBytes, [0, 1, 2]);
    expect(Story.fromRow({'id': '1', 'title': 'T', 'comments': 4}).replyCount, 4);
    for (final bad in ['https://example.com/a.png', 'data:image/svg+xml;base64,AAEC', 'data:image/png;base64,***']) { expect(Story.fromRow({'cover': bad}).coverBytes, isNull, reason: bad); }
  });

  test('reading clubs and stories may be kept for offline; joining and leaving never is', () {
    expect(readOnlyCalls, containsAll(['community_feed', 'community_status', 'community_thread', 'community_public', 'blog_list', 'blog_get']));
    expect(readOnlyCalls.intersection({'join_community', 'leave_community'}), isEmpty);
  });

  test('the sample world follows the rules: a visitor sees no names, a parent cannot join, a phone number is refused', () async {
    Profile? me;
    final d = DemoExplore(() => me);
    expect((await d.feed()), isEmpty);
    expect((await d.shared('club-robotics')).every((p) => p.author.isEmpty), isTrue);
    me = _tigist;
    expect((await d.clubs()).any((c) => c.canJoin), isFalse);
    await expectLater(d.join('club-robotics'), throwsA(isA<ActionFailure>()));
    me = _liya;
    await expectLater(d.reply('post-question', 'Call me on 0911 234 567'), throwsA(isA<ActionFailure>()));
    expect((await d.post('post-science'))!.access, 1);
    expect(await d.replies('post-science'), isEmpty);
  });

  late AppState state;
  late _Flaky source;
  late List<String> web;

  ExploreDoors doors() => ExploreDoors(state: state, source: source, openSite: (r, _) => web.add(r), onSignIn: () => web.add('sign-in'));

  Future<void> open(WidgetTester t, {bool signedIn = true, Lang lang = Lang.en, Widget Function()? page, Profile? who}) async {
    if (t.view.devicePixelRatio == 3) {   // the page opens with a heading; on a long screen the list below it is all there
      t.view.physicalSize = const Size(800, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
    }
    SharedPreferences.setMockInitialValues(signedIn ? {'demoUser': 'demo.liya'} : {});
    final prefs = await SharedPreferences.getInstance();
    state = AppState(DemoAuth(prefs), prefs);
    if (who != null) state.user = who;
    source = _Flaky(() => state.user);
    web = [];
    await state.setLang(lang);
    await t.pumpWidget(MaterialApp(home: page?.call() ?? ExplorePage(doors: doors())));
    await t.pumpAndSettle();
  }

  testWidgets('a student reads the posts, answers a question, and takes the answer back', (t) async {
    await open(t);
    expect(find.text('Robot build afternoon'), findsOneWidget);
    await t.tap(find.text('My line follower stops on corners'));
    await t.pumpAndSettle();
    expect(find.textContaining('Check the battery first'), findsOneWidget);
    await t.enterText(find.byKey(const Key('answer-text')), 'Try it slower.');
    source.down = true;
    await t.ensureVisible(find.byKey(const Key('answer-send')));
    await t.tap(find.byKey(const Key('answer-send')));
    await t.pumpAndSettle();
    expect(find.textContaining('No connection'), findsOneWidget);
    expect(find.text('Try it slower.'), findsOneWidget, reason: 'what was written stays');
    source.down = false;
    await t.ensureVisible(find.byKey(const Key('answer-send')));
    await t.tap(find.byKey(const Key('answer-send')));
    await t.pumpAndSettle();
    expect(find.textContaining('Liya T.'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('remove-said-0')));
    await t.tap(find.byKey(const Key('remove-said-0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sure')));
    await t.pumpAndSettle();
    expect(find.text('Try it slower.'), findsNothing);
  });

  testWidgets('"I am going" counts at once and goes back when it could not be sent', (t) async {
    await open(t);
    final going = find.descendant(of: find.byKey(const Key('like-post-event')), matching: find.textContaining('You are going'));
    source.down = true;
    await t.tap(find.byKey(const Key('like-post-event')));
    await t.pumpAndSettle();
    expect(going, findsNothing);
    source.down = false;
    await t.tap(find.byKey(const Key('like-post-event')));
    await t.pumpAndSettle();
    expect(going, findsOneWidget);
  });

  testWidgets('ask to join a club, take it back, and leave one', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('explore-clubs')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-science-club')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-join')));
    await t.pumpAndSettle();
    expect(find.text('You asked to join'), findsOneWidget);
    await t.tap(find.byKey(const Key('club-unask')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('club-join')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-robotics-club')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('club-leave')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-leave')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sure')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('club-join')), findsOneWidget);
    expect(find.text('My line follower stops on corners'), findsNothing, reason: 'questions are for members');
  });

  test('what a post still needs, and what is sent', () {
    final at = DateTime(2027, 3, 1, 15);
    expect(const PostDraft(kind: 'question').problem, 'exNeedText');
    expect(const PostDraft(kind: 'question', body: 'Why?').problem, isNull);
    expect(const PostDraft(kind: 'event', body: 'Come').problem, 'exNeedTitle');
    expect(const PostDraft(kind: 'event', title: 'Fair').problem, 'exNeedWhen');
    expect(PostDraft(kind: 'event', title: 'Fair', startsAt: at, endsAt: at.subtract(const Duration(hours: 1))).problem, 'exEndsFirst');
    expect(PostDraft(kind: 'event', title: 'Fair', startsAt: at).problem, isNull);
    // only an announcement or an event can be shown to everybody, and only an event has a time and a place
    final q = PostDraft(kind: 'question', body: ' Why? ', startsAt: at, place: 'Hall', public: true).row;
    expect((q['is_public'], q['starts_at'], q['place'], q['body']), (false, null, '', 'Why?'));
    expect(PostDraft(kind: 'event', title: 'Fair', startsAt: at, public: true).row, containsPair('is_public', true));
  });

  testWidgets('a member writes a question in their club and deletes it again; announcements are the leaders\'', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('explore-clubs')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-robotics-club')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('club-write')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-write')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('write-question')), findsOneWidget);
    for (final k in ['write-announcement', 'write-event']) { expect(find.byKey(Key(k)), findsNothing, reason: k); }
    Future<void> send() async {
      await t.ensureVisible(find.byKey(const Key('write-send')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('write-send')));
      await t.pumpAndSettle();
    }
    await send();
    expect(find.text('Write something first.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('write-title')), 'Which motor?');
    await t.enterText(find.byKey(const Key('write-body')), 'Call me on 0911 223 344');
    await send();
    expect(find.textContaining('phone numbers'), findsWidgets);
    expect(find.byKey(const Key('write-error')), findsOneWidget);
    await t.enterText(find.byKey(const Key('write-body')), 'The small one or the big one?');
    await send();
    expect(web, isEmpty);
    await t.scrollUntilVisible(find.text('Which motor?'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Which motor?'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('post-remove')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('post-remove')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('Which motor?'), findsNothing);
    // somebody else's post has no such button
    await t.scrollUntilVisible(find.text('My line follower stops on corners'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('My line follower stops on corners'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('post-remove')), findsNothing);
  });

  testWidgets('a student writes a story with a picture, keeps it as a draft, posts it, and deletes it', (t) async {
    final real = pickCover;
    addTearDown(() => pickCover = real);
    // the smallest picture there is
    final dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    pickCover = ({double width = 900, double height = 900}) async => HandInPhoto(Uint8List(240000), 'png');
    Future<void> tap(String key) async {
      final f = find.byKey(Key(key));
      FocusManager.instance.primaryFocus?.unfocus();   // a field being typed in keeps itself on the screen
      await t.pumpAndSettle();
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }
    Finder error(String text) => find.descendant(of: find.byType(StoryForm), matching: find.text(text));
    await open(t);
    await tap('explore-stories');
    await tap('story-write');
    expect(find.byType(StoryForm), findsOneWidget);
    await tap('story-cover');
    expect(error('This picture is too large. Choose a smaller one.'), findsOneWidget);
    pickCover = ({double width = 900, double height = 900}) async => HandInPhoto(dot, 'png');
    await tap('story-cover');
    expect(find.byKey(const Key('story-error')), findsNothing);
    expect(find.byKey(const Key('story-nocover')), findsOneWidget);
    await tap('story-save');
    expect(error('Give your story a title.'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('story-title')));
    await t.enterText(find.byKey(const Key('story-title')), 'A rain gauge from a bottle');
    await tap('story-save');
    expect(error('Write your story first.'), findsOneWidget);
    // going back asks first, and staying keeps the words
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.byType(StoryForm), findsOneWidget);
    await t.enterText(find.byKey(const Key('story-tags')), 'Weather, #Project , weather');
    await tap('story-public');
    await tap('story-save');   // a draft may still be empty
    expect(find.byType(StoryForm), findsNothing);
    final card = find.text('A rain gauge from a bottle');
    expect(card, findsOneWidget);
    expect(find.textContaining('Draft'), findsOneWidget);
    await t.tap(card);
    await t.pumpAndSettle();
    await tap('story-edit');
    await t.enterText(find.byKey(const Key('story-body')), 'I cut a bottle and marked it with a ruler.');
    await tap('story-public');
    await tap('story-save');
    expect(find.text('I cut a bottle and marked it with a ruler.'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('Draft'), findsNothing);   // the list read again
    final mine = (await source.stories()).firstWhere((x) => x.title == 'A rain gauge from a bottle');
    expect([mine.mine, mine.published, mine.tags], [true, true, ['weather', 'project']]);
    await t.tap(card);
    await t.pumpAndSettle();
    await tap('story-remove');
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(card, findsNothing);
    // nobody changes somebody else's story
    final other = (await source.stories()).firstWhere((x) => !x.mine);
    await expectLater(source.saveStory(StoryDraft(id: other.id, title: 'Mine now', body: 'x')), throwsA(isA<ActionFailure>()));
    expect(web, isEmpty);
  });

  testWidgets('a leader says yes to a request, makes a member a leader, and changes the club\'s name', (t) async {
    await open(t, page: () => ClubPage(doors: doors(), slug: 'robotics-club'), who: DemoAuth.find('demo.bekele'));
    await t.tap(find.byKey(const Key('club-run')));
    await t.pumpAndSettle();
    expect(web, isEmpty);
    expect(find.text('Asked to join (1)'), findsOneWidget);
    await t.tap(find.byKey(const Key('accept-x5')));
    await t.pumpAndSettle();
    expect(find.text('Nobody is waiting.'), findsOneWidget);
    Future<void> choose(String who, String what) async {
      await t.ensureVisible(find.byKey(Key('person-$who')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('person-$who')));
      await t.pumpAndSettle();
      await t.tap(find.text(what));
      await t.pumpAndSettle();
    }
    await choose('demo-teacher', 'Stop leading');   // the only leader cannot stop
    expect(find.text('A club needs a leader. Make someone else a leader first.'), findsOneWidget);
    await choose('x5', 'Make a leader');
    expect((await source.people('club-robotics')).where((p) => p.leads).map((p) => p.id), containsAll(['x5', 'demo-teacher']));
    await choose('x5', 'Remove from the club');
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect((await source.people('club-robotics')).any((p) => p.id == 'x5'), isFalse);
    await t.ensureVisible(find.byKey(const Key('club-settings')));
    await t.tap(find.byKey(const Key('club-settings')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('cr-name')), ' ');
    await t.ensureVisible(find.byKey(const Key('cr-save')));
    await t.tap(find.byKey(const Key('cr-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cr-error')), findsOneWidget);
    await t.enterText(find.byKey(const Key('cr-name')), 'Robot Makers');
    await t.ensureVisible(find.byKey(const Key('cr-save')));
    await t.tap(find.byKey(const Key('cr-save')));
    await t.pumpAndSettle();
    expect(find.text('Robot Makers'), findsWidgets);   // back on the club's page, with its new name
  });

  testWidgets('a leader pins a post, hides it with a reason, and hides a reply; a member then sees neither', (t) async {
    final teacher = DemoAuth.find('demo.bekele');
    await open(t, page: () => ClubPage(doors: doors(), slug: 'robotics-club'), who: teacher);
    Future<void> choose(String what) async {
      final menu = find.byKey(const Key('lead-post-question'));
      await t.ensureVisible(menu);
      await t.pumpAndSettle();
      await t.tap(menu);
      await t.pumpAndSettle();
      await t.tap(find.text(what));
      await t.pumpAndSettle();
    }
    await choose('Pin to the top');
    expect((await source.post('post-question'))!.pinned, isTrue);
    await source.hide('community_comment', 'r1', true, '');
    await choose('Hide');
    await t.enterText(find.byKey(const Key('hide-why')), 'Please ask kindly.');
    await t.tap(find.byKey(const Key('hide-yes')));
    await t.pumpAndSettle();
    expect((await source.post('post-question'))!.hidden, isTrue);
    state.user = _liya;
    expect(await source.post('post-question'), isNull);
    state.user = teacher;
    await choose('Show again');
    state.user = _liya;
    expect(await source.replies('post-question'), isEmpty);
    expect((await source.post('post-question'))!.access, 2);
    await expectLater(source.setPost('post-question', pinned: false), throwsA(isA<ActionFailure>()));
    expect(await source.people('club-robotics'), isEmpty);
  });

  testWidgets('a school admin makes a club and leads it; its address is made from its name', (t) async {
    expect(ClubDraft.slug('  Green Earth! Club '), matches(r'^green-earth-club-[a-z0-9]{4}$'));
    expect(ClubDraft.slug('የሳይንስ ክበብ'), matches(r'^club-[a-z0-9]{4}$'));
    await open(t, who: DemoAuth.find('demo.almaz'));
    await t.tap(find.text('Clubs'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('club-new')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('cr-name')), 'Green Earth');
    await t.ensureVisible(find.byKey(const Key('cr-save')));
    await t.tap(find.byKey(const Key('cr-save')));
    await t.pumpAndSettle();
    expect(find.text('Green Earth'), findsWidgets);
    expect(find.byKey(const Key('club-run')), findsOneWidget);
  });

  testWidgets('something wrong is reported to the teachers', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('report-post-event')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('report-send'))).onPressed, isNull, reason: 'a reason first');
    await t.tap(find.byKey(const Key('reason-spam')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('report-send')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('report-send')));
    await t.pumpAndSettle();
    expect((source.reported.single.$1.type, source.reported.single.$1.link, source.reported.single.$2), ('community_post', '#community/robotics-club/post-event', 'spam'));
    expect(find.textContaining('A teacher will look at it'), findsOneWidget);
  });

  testWidgets('blocking somebody hides what they write from me alone, and can be undone', (t) async {
    addTearDown(DemoExplore.blocks.clear);
    await open(t);
    const theirs = 'My line follower stops on corners';
    expect(find.text(theirs), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('report-post-question')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('report-post-question')));
    await t.pumpAndSettle();
    await t.dragUntilVisible(find.byKey(const Key('block-person')), find.byType(ListView).last, const Offset(0, -80));
    await t.pumpAndSettle();
    expect(find.text('Block Natnael K.'), findsOneWidget);
    await t.tap(find.byKey(const Key('block-person')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text(theirs), findsNothing);
    expect(find.text('Robot build afternoon'), findsOneWidget);
    expect(find.text('You no longer see what Natnael K. writes.'), findsOneWidget);
    // under class posts too, and nobody else misses anything
    expect((await DemoClassroom(() => _liya).room('c1'))!.comments.map((c) => c.id), ['cc2']);
    expect((await DemoClassroom(() => _tigist).room('c1'))!.comments.length, 2);
    // the way back
    final prefs = await SharedPreferences.getInstance(), s = AppState(DemoAuth(prefs), prefs)..user = _liya;
    await t.pumpWidget(MaterialApp(home: BlockedPage(state: s, source: source)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unblock-Natnael K.')));
    await t.pumpAndSettle();
    expect(find.text('You have not blocked anyone.'), findsOneWidget);
    expect((await source.feed()).map((p) => p.title), contains(theirs));
  });

  test('what cannot be blocked: a school\'s announcements stay, and there is no door where a group is looked after', () async {
    addTearDown(DemoExplore.blocks.clear);
    final x = DemoExplore(() => _liya);
    await x.block(const ReportAbout(type: 'community_post', id: 'post-plan', label: '', link: '', author: 'Bekele Hailu'));
    expect((await x.feed()).map((p) => p.id), containsAll(['post-plan', 'post-event']));
    expect((await x.replies('post-question')), isEmpty);
    expect(() => x.block(const ReportAbout(type: 'blog_post', id: 'story-1', label: '', link: '')), throwsA(isA<ActionFailure>()));
  });

  testWidgets('a visitor finds clubs and stories, sees no names in a club, and is asked to sign in', (t) async {
    await open(t, signedIn: false);
    expect(find.byKey(const Key('explore-feed')), findsNothing);
    await t.tap(find.byKey(const Key('club-robotics-club')));
    await t.pumpAndSettle();
    expect(find.text('What we build this term'), findsOneWidget);
    expect(find.textContaining('Bekele'), findsNothing);
    await t.tap(find.text('Sign in to join'));
    expect(web, ['sign-in']);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('explore-stories')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('story-search')), 'pendulum');
    await t.pumpAndSettle();
    expect(find.text('My first line follower'), findsNothing);
    await t.tap(find.byKey(const Key('story-story-2')));
    await t.pumpAndSettle();
    expect(find.textContaining('pendulum lab'), findsOneWidget);
    expect(find.byKey(const Key('answer-text')), findsNothing);
  });

  testWidgets('a club, a post or a story that is gone says so', (t) async {
    await open(t, page: () => ClubPage(doors: doors(), slug: 'nothing'));
    expect(find.textContaining('This club is not here'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, page: () => PostPage(doors: doors(), id: 'nothing'));
    expect(find.textContaining('This post is not here'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, page: () => StoryPage(doors: doors(), id: 'nothing'));
    expect(find.textContaining('This story is not here'), findsOneWidget);
  });

  testWidgets('signing in: a new person finds the sign-up page, and a forgotten password says who to ask', (t) async {
    await open(t, signedIn: false, page: () => Scaffold(body: AccountTab(state: state, openSite: (r, _) => web.add(r))));
    await t.ensureVisible(find.byKey(const Key('sign-up')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sign-up')));
    expect(web, ['#signup']);
    await t.tap(find.byKey(const Key('forgot')));
    await t.pumpAndSettle();
    expect(find.textContaining('ask your teacher to reset it'), findsOneWidget);
  });

  for (final lang in Lang.values) {
    testWidgets('fits a small phone with large letters: ${lang.name}', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final pages = <Widget Function()>[
        for (final tab in ['feed', 'clubs', 'stories']) () => ExplorePage(doors: doors(), tab: tab),
        () => ClubPage(doors: doors(), slug: 'robotics-club'),
        () => PostPage(doors: doors(), id: 'post-question'),
        () => StoryPage(doors: doors(), id: 'story-1'),
        () => Scaffold(body: AccountTab(state: state, openSite: (_, _) {})),
      ];
      for (final p in pages) {
        await t.pumpWidget(const SizedBox());
        await open(t, lang: lang, page: p, signedIn: p != pages.last);
        for (var i = 0; i < 3; i++) {
          await t.drag(find.byType(Scrollable).last, const Offset(0, -700), warnIfMissed: false);
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
      await open(t, lang: lang);
      await t.scrollUntilVisible(find.byKey(const Key('report-post-event')), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      await t.ensureVisible(find.byKey(const Key('report-post-event')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('report-post-event')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
