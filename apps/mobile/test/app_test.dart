import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/main.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/routes.dart';
import 'package:supademy_mobile/screens/explore.dart' show ExplorePage;
import 'package:supademy_mobile/screens/schools.dart' show SchoolsPage;
import 'package:supademy_mobile/screens/sign_up.dart' show SignUpPage;
import 'package:supademy_mobile/share.dart';
import 'package:supademy_mobile/screens/account.dart';
import 'package:supademy_mobile/screens/school_office.dart';
import 'package:supademy_mobile/screens/family.dart';
import 'package:supademy_mobile/screens/family_school.dart';
import 'package:supademy_mobile/screens/photos.dart';
import 'package:supademy_mobile/screens/teacher.dart';
import 'package:supademy_mobile/screens/schedule.dart';
import 'package:supademy_mobile/screens/school_notices.dart';
import 'package:supademy_mobile/screens/school_people.dart';
import 'package:supademy_mobile/screens/tutor_courses.dart' show TutorCoursePage;
import 'package:supademy_mobile/screens/tutors.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show AlertDialog, AppBar, Badge, BottomSheet, ChoiceChip, FilledButton, Icons, ListView, NavigationBar, Scrollable, Image, MaterialApp, Scaffold, SwitchListTile, TabBar, TextField, ThemeMode, Tooltip;
import 'package:supademy_mobile/config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuth implements AuthService {
  Profile? _me;
  @override
  bool hasPassword = true;
  /// What "Change my password" was asked to do.
  final changed = <(String, String)>[];
  @override
  Future<void> changePassword(String now, String next) async {
    if (now != 'demo1234') throw const AuthFailure(AuthProblem.wrongLogin);
    changed.add((now, next));
  }
  @override
  Profile? get current => _me;
  @override
  Future<Profile> signIn(String username, String password) async {
    if (password != 'demo1234') throw const AuthFailure(AuthProblem.wrongLogin);
    return _me = Profile(id: '1', username: username, fullName: 'Liya Tesfaye', role: 'student', grade: '11');
  }

  @override
  Future<void> signOut() async => _me = null;
  @override
  Future<Map<String, Object?>?> handoffSession() async => null;
}

/// Stands in for the person's account: remembers settings and what was sent, and can be made to fail.
class FakeTools implements AccountTools {
  FakeTools({this.failSave = false, this.failSend = false, this.missing = false});
  final bool failSave, failSend, missing;
  final prefs = <String, NotifyPref>{};
  final sent = <String>[], langs = <String>[];
  @override
  bool get isDemo => false;
  @override
  Future<String> myData(Profile who) async => failSend ? throw const NoNetwork() : '{"profile": "${who.username}"}';
  @override
  Future<NotifyPrefs> loadPrefs(Profile who) async => NotifyPrefs(Map.of(prefs), missing);
  @override
  Future<void> savePref(Profile who, String group, NotifyPref value) async {
    if (failSave) throw const ActionFailure('nope');
    prefs[group] = value;
  }

  @override
  Future<void> setLanguage(String lang) async { langs.add(lang); }
  @override
  Future<void> sendToMyComputer(String link) async {
    if (failSend) throw const ActionFailure('nope');
    sent.add(link);
  }

  DateTime? askedAt;
  final notes = <String>[];
  @override
  Future<DateTime?> deletionAskedAt(Profile who) async => askedAt;
  @override
  Future<void> askDeletion(Profile who, String note) async {
    if (failSend) throw const ActionFailure('nope');
    notes.add(note);
    askedAt = DateTime(2026, 12, 25);
  }

  @override
  Future<void> cancelDeletion(Profile who) async { askedAt = null; }
}

/// Stands in for the database's "Next up": gives a fixed list, remembers who asked, and can be made to fail.
class FakeNextUp implements NextUpSource {
  FakeNextUp(this.items, {this.fail = false, this.demo = false});
  List<NextUp> items;
  final bool fail, demo;
  final asked = <String>[];
  @override
  bool get isDemo => demo;
  @override
  Future<List<NextUp>> load(Profile who) async {
    asked.add(who.id);
    if (fail) throw const ActionFailure('nope');
    return items;
  }
}

/// Stands in for the database's search: answers from a list, remembers what was asked, and can be made to fail or to wait.
class FakeSearch implements SearchSource {
  FakeSearch(this.hits, {this.fail = false, this.demo = false});
  List<SearchHit> hits;
  bool fail;
  final bool demo;
  final asked = <String>[];
  final kinds = <String?>[];
  /// When set, each question waits for the matching completer, so a test can answer them out of order.
  final Map<String, Completer<List<SearchHit>>> waits = {};
  @override
  bool get isDemo => demo;
  @override
  Future<List<SearchHit>> search(String query, {String? kind}) async {
    asked.add(query);
    kinds.add(kind);
    if (waits.containsKey(query)) return waits[query]!.future;
    if (fail) throw const ActionFailure('nope');
    return [for (final h in hits) if ((kind == null || h.kind == kind) && '${h.title} ${h.detail}'.toLowerCase().contains(query.toLowerCase())) h];
  }
}

/// Stands in for the phone's share sheet: remembers what was shared, and can be made to fail.
class FakeSharer implements ShareTool {
  FakeSharer({this.fail = false});
  final bool fail;
  final shared = <String>[];
  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async {
    if (fail) throw StateError('no share sheet');
    shared.add(text);
  }

  final texts = <(String, String, Rect?)>[];
  @override
  Future<void> shareText(String text, {required String name, required String type, Rect? origin}) async {
    if (fail) throw StateError('no share sheet');
    texts.add((name, text, origin));
  }

  final files = <String>[];
  @override
  Future<void> shareFile(String path, {required String type, Rect? origin}) async {
    if (fail) throw StateError('no share sheet');
    files.add('$path|$type|${File(path).lengthSync()}');
  }
}

/// A family source with a single linked child (the child page then has nothing to switch to).
class OneChild extends DemoFamily {
  @override
  Future<List<Child>> children() async => [(await super.children()).first];
}

/// A database that does not have the school function yet.
class NoSchoolYet extends DemoFamily {
  @override
  Future<FamilySchool?> school() async => null;
}

/// The real bundled list, read from the app's own asset file.
class FileBooks implements BookSource {
  @override
  Future<List<Book>> load() async => parseBooks(File('assets/books.json').readAsStringSync());
}

/// A server that cannot be reached at the moment of signing out.
class UnreachableAuth extends FakeAuth {
  @override
  Future<void> signOut() async => throw Exception('no network');
}

Future<AppState> makeState({Profile? user}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(FakeAuth(), await SharedPreferences.getInstance())..nextUp = FakeNextUp(const []);   // no "Next up" unless a test asks for one
  if (user != null) s.user = user;
  return s;
}

const liya = Profile(id: 's1', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', grade: '11');
Profile person(String role, {bool admin = false, String school = ''}) => Profile(id: role, username: 'demo.$role', fullName: 'Demo $role', role: role, schoolId: school, schoolAdmin: admin);

/// The words on the bottom bar, left to right.
List<String> barLabels(WidgetTester t) => [
      for (final x in t.widgetList<Text>(find.descendant(of: find.byType(NavigationBar), matching: find.byType(Text))))
        if (!RegExp(r'^\d+\+?$').hasMatch(x.data ?? '')) x.data ?? ''
    ];

/// A top tab of Learn (its name also appears elsewhere on the page, so look inside the tab bar).
Future<void> topTab(WidgetTester t, String name) async {
  await t.tap(find.descendant(of: find.byType(TabBar), matching: find.text(name)));
  await t.pumpAndSettle();
}

/// The real route table, read from the app's own asset file (the website checks the same file).
RouteTable realRoutes() => RouteTable.parse(File('assets/routes.json').readAsStringSync(), siteUrl: 'https://supademy.com');

/// [links] stands in for links that reach the app while it runs; [first] for the link that started it.
Future<void> boot(WidgetTester t, AppState s, {Stream<Uri>? links, Future<Uri?> Function()? first, FamilySource? family, TutorSource? tutors, SchoolWorkSource? work}) async {
  await t.binding.setSurfaceSize(Size(390, _high));
  // A fresh tree each time, as when the app starts (a test may start it more than once).
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(SupademyApp(state: s, books: FileBooks(), siteBuilder: (url, _, _) => Text('site:$url'), demoWork: work, loadSims: () async => File('assets/sims.json').readAsStringSync(), routes: realRoutes(), linkStream: links, initialLink: first, demoFamily: family, demoTutors: tutors));
  await t.pumpAndSettle();
}

/// The bar's tooltip for a place, such as "Learn, 3 waiting" (find.byTooltip does not see the bar's own).
Finder barTip(String message) => find.byWidgetPredicate((w) => w is Tooltip && w.message == message, skipOffstage: false);

/// Scrolls a widget into view (it can sit under the bottom bar or off the side of a chip row), then taps it.
Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

bool switchOn(WidgetTester t, String key) => t.widget<SwitchListTile>(find.byKey(Key(key))).value;

/// Scrolls the list inside one screen until the widget is on it.
Future<void> scrollTo(WidgetTester t, Type screen, Finder f) async {
  await t.scrollUntilVisible(f, 160, scrollable: find.descendant(of: find.byType(screen), matching: find.byType(Scrollable)).first);
  await t.pumpAndSettle();
}

Future<void> openNotifySettings(WidgetTester t) async {
  await t.tap(find.text('Me').last);
  await t.pumpAndSettle();
  await tapVisible(t, find.byKey(const Key('open-notify-settings')));
}

/// The sample tutors, with the parent's sessions already over.
class _FinishedTutors extends DemoTutors {
  final sent = <(String, int, String)>[];
  @override
  Future<List<TutorRequest>> mine(Profile who) async => [for (final r in await super.mine(who)) r.copyWith(status: 'completed')];
  @override
  Future<void> review(Profile who, TutorRequest r, int stars, String comment) async {
    await super.review(who, r, stars, comment);
    sent.add((r.id, stars, comment));
  }
}

/// A long screen: the pages open with a heading, and a list below it is only built when it is in view.
var _high = 800.0;
void tall(WidgetTester t) {
  _high = 1600;
  addTearDown(() => _high = 800);
}

void main() {
  test('what a person is, is said in the language in use', () async {
    final s = await makeState();
    String say(String role, {bool admin = false}) => roleLabel(s, Profile(id: 'x', username: 'x', fullName: 'X', role: role, schoolAdmin: admin));
    await s.setLang(Lang.am);
    expect([say('tutor'), say('student'), say('educator'), say('teacher', admin: true)], ['አስጠኚ', 'ተማሪ', 'መምህር', 'የት/ቤት አስተዳዳሪ']);
    await s.setLang(Lang.om);
    expect(say('parent'), 'Maatii');
    expect(say(''), '');
  });

  test('signing out with no network still signs out and clears what the phone kept', () async {
    SharedPreferences.setMockInitialValues({});
    var cleared = 0;
    final s = AppState(UnreachableAuth(), await SharedPreferences.getInstance())..user = liya;
    s.onSignedOut = () async => cleared++;
    await s.signOut();
    expect(s.user, isNull);
    expect(cleared, 1);
  });

  test('a login the server ends signs the app out, once', () async {
    final s = await makeState(user: liya);
    var cleared = 0;
    s.onSignedOut = () async => cleared++;
    await s.sessionEnded();
    expect(s.user, isNull);
    expect(cleared, 1);
    await s.sessionEnded();   // nobody is signed in: nothing to do
    expect(cleared, 1);
  });

  testWidgets('Account opens the notification settings: four kinds, a switch for the app and one for the phone', (t) async {
    final tools = FakeTools();
    final s = await makeState(user: liya)..tools = tools;
    await boot(t, s);
    await openNotifySettings(t);
    expect(find.text('Notification settings'), findsWidgets);
    for (final g in ['School and classes', 'Tutors', 'Competitions', 'Family']) { expect(find.text(g), findsOneWidget); }
    expect(find.byType(SwitchListTile), findsNWidgets(8));
    for (final g in notifyGroups) { expect(switchOn(t, 'sw-$g-inApp') && switchOn(t, 'sw-$g-push'), isTrue); }
    await t.scrollUntilVisible(find.text('Messages about your account, payments and safety always arrive.'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Messages about your account, payments and safety always arrive.'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('sw-school-inApp')), -200, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.byKey(const Key('sw-school-inApp')));
    expect(switchOn(t, 'sw-school-inApp'), isFalse);
    expect(tools.prefs['school'], const NotifyPref(inApp: false));
    await tapVisible(t, find.byKey(const Key('sw-tutors-push')));
    expect(tools.prefs['tutors'], const NotifyPref(push: false));
    expect(switchOn(t, 'sw-school-push'), isTrue);
  });

  testWidgets('a setting that could not be saved goes back and says so', (t) async {
    final s = await makeState(user: liya)..tools = FakeTools(failSave: true);
    await boot(t, s);
    await openNotifySettings(t);
    await tapVisible(t, find.byKey(const Key('sw-compete-inApp')));
    expect(switchOn(t, 'sw-compete-inApp'), isTrue);
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
  });

  testWidgets('before the database is updated the settings page says so and changes nothing', (t) async {
    final s = await makeState(user: liya)..tools = FakeTools(missing: true);
    await boot(t, s);
    await openNotifySettings(t);
    expect(find.textContaining('not available yet'), findsOneWidget);
    expect(t.widget<SwitchListTile>(find.byKey(const Key('sw-school-inApp'))).onChanged, isNull);
  });

  testWidgets('the notifications page has a link to the settings, and the page follows the language', (t) async {
    final s = await makeState(user: liya)..tools = FakeTools();
    await boot(t, s);
    await t.tap(find.byIcon(Icons.notifications_outlined));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.tune));
    await t.pumpAndSettle();
    expect(find.text('School and classes'), findsOneWidget);
    await s.setLang(Lang.am);
    await t.pumpAndSettle();
    expect(find.text('ትምህርት ቤት እና ክፍሎች'), findsOneWidget);
    expect(find.text('በመተግበሪያው ውስጥ'), findsWidgets);
    await s.setLang(Lang.om);
    await t.pumpAndSettle();
    expect(find.text('Appii keessatti'), findsWidgets);
  });

  testWidgets('a website page has "Open on my computer": it sends that page to the person\'s own notifications', (t) async {
    final tools = FakeTools();
    final s = await makeState(user: liya)..tools = tools;
    await boot(t, s);
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'dissection');
    await t.pumpAndSettle();
    await t.tap(find.textContaining('explore and dissect'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('send-to-computer')));
    await t.pumpAndSettle();
    expect(tools.sent, ['#dissection-lab']);
    expect(find.text('Sent. Open Notifications on your computer to continue.'), findsOneWidget);
  });

  testWidgets('when sending fails the person is told, and a visitor is not offered the button', (t) async {
    final s = await makeState(user: liya)..tools = FakeTools(failSend: true);
    await boot(t, s);
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'dissection');
    await t.pumpAndSettle();
    await t.tap(find.textContaining('explore and dissect'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('send-to-computer')));
    await t.pumpAndSettle();
    expect(find.text('Could not send this page. Try again.'), findsOneWidget);
    final v = await makeState()..tools = FakeTools();   // signed out and connected: no account to send to
    v.user = null;
    AppConfig.apply(url: 'https://abc.supabase.co', anonKey: 'k', domain: 'x.test');
    try {
      await boot(t, v);
      await t.tap(find.text('Labs').last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'dissection');
      await t.pumpAndSettle();
      await t.tap(find.textContaining('explore and dissect'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('send-to-computer')), findsNothing);
    } finally {
      AppConfig.apply(url: '', anonKey: '', domain: '');
    }
  });

  testWidgets('the language is kept with the account when signed in and connected, and only then', (t) async {
    final tools = FakeTools();
    final s = await makeState(user: liya)..tools = tools;
    await s.setLang(Lang.am);
    expect(tools.langs, isEmpty);   // not connected: nothing is sent
    AppConfig.apply(url: 'https://abc.supabase.co', anonKey: 'k', domain: 'x.test');
    try {
      await s.setLang(Lang.om);
      expect(tools.langs, ['om']);
      s.user = null;
      await s.setLang(Lang.en);
      expect(tools.langs, ['om']);   // signed out: nothing is sent
      await s.signIn('demo.liya', 'demo1234');
      await t.pump();
      expect(tools.langs, ['om', 'en']);   // signing in sends the language chosen on this phone
    } finally {
      AppConfig.apply(url: '', anonKey: '', domain: '');
    }
  });

  testWidgets('the app opens on Home with the three doors and five places', (t) async {
    await boot(t, await makeState());
    expect(find.text('Welcome to Supademy'), findsOneWidget);
    expect(find.text('Try a lab'), findsOneWidget);
    expect(barLabels(t), ['Home', 'Learn', 'Labs', 'Tutors', 'Sign in']);
  });

  testWidgets('the Labs tab lists the simulations; a lab that is not in the app opens its website page', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    expect(find.text('Lab of the day'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'dissection');
    await t.pumpAndSettle();
    expect(find.text('Opens on the website'), findsOneWidget);
    expect(find.text('Ohm\u2019s law lab'), findsNothing);
    await t.tap(find.textContaining('explore and dissect'));
    await t.pumpAndSettle();
    expect(find.textContaining('/#dissection-lab'), findsOneWidget);
  });

  testWidgets('the pendulum and the projectile labs run in the app', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'pendulum');
    await t.pumpAndSettle();
    await t.tap(find.text('Pendulum and energy'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('One swing'), findsOneWidget);
    expect(find.text('2.46 s'), findsOneWidget);
    await t.tap(find.text('Moon'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('6.05 s'), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'projectile');
    await t.pumpAndSettle();
    await t.tap(find.text('Projectile range: Earth, Moon and Mars'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('40.8 m'), findsOneWidget);
    await t.tap(find.text('Fire'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('My shots'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('nine more labs run in the app: each opens with its controls and readouts', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    Future<void> open(String search, String title) async {
      await t.enterText(find.byType(TextField), search);
      await t.pumpAndSettle();
      await t.tap(find.text(title).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    Future<void> back() async {
      await t.tap(find.byTooltip('Back'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    await open('ohm', 'Ohm\u2019s law lab');
    expect(find.byKey(const Key('lab-guide')), findsOneWidget); // the guided version is one press away
    expect(find.text('0.30 A'), findsOneWidget);
    await back();
    await open('forces', 'Forces and motion: F = m \u00d7 a');
    expect(find.text('9.8 N'), findsOneWidget);
    await back();
    await open('unit circle', 'Unit circle and the sine wave');
    expect(find.text('0.64'), findsOneWidget);
    await back();
    await open('dice', 'Two dice: probability');
    await t.tap(find.textContaining('\u00d7100'));
    await t.pump();
    expect(find.text('100'), findsOneWidget);
    await back();
    await open('ph and', 'pH and indicators');
    expect(find.text('Neutral'), findsOneWidget);
    await back();
    await open('graph', 'Graph transformer');
    expect(find.text('Stretch and flip (a)'), findsOneWidget);
    await back();
    await open('predators', 'Predators and prey');
    expect(find.text('Prey births'), findsWidgets);
    await back();
    await open('titration', 'Acid\u2013base titration');
    expect(find.text('1.0'), findsOneWidget);
    await back();
    await open('balancing', 'Balancing chemical equations');
    expect(find.text('Not balanced yet'), findsOneWidget);
    await t.tap(find.byTooltip(RegExp('^One more')).at(0));
    await t.tap(find.byTooltip(RegExp('^One more')).at(2));
    await t.pump();
    expect(find.text('Balanced!'), findsOneWidget);
    await back();
  });

  testWidgets('Learn is a native screen: sample work is labelled, and the views switch', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('Today')), findsOneWidget);
    expect(find.text('Sample school work. Log in to see your own.'), findsOneWidget);
    expect(find.text('Problem set 1: describing motion'), findsOneWidget);
    expect(find.text('Overdue by 1 d'), findsOneWidget);
    expect(find.text('Due in 10 d'), findsOneWidget);
    expect(find.text('Waiting for marks'), findsOneWidget);
    expect(find.text('Energy diagrams'), findsOneWidget);
    await t.tap(find.text('Marked').last);
    await t.pumpAndSettle();
    expect(find.text('Vectors quiz'), findsOneWidget);
    expect(find.text('9 / 10'), findsOneWidget);
    expect(find.text('Problem set 1: describing motion'), findsNothing);
    await topTab(t, 'Classes');
    expect(find.text('Grade 11 physics lab group'), findsOneWidget);
    expect(find.text('Physics · Grade 11'), findsOneWidget);
  });

  testWidgets('courses: a course lists its lessons, and a lesson opens to read and ask about', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Classes');
    await tapVisible(t, find.text('Courses'));
    await tapVisible(t, find.byKey(const Key('course-k1')));
    expect(find.text('Week 1'), findsOneWidget);
    final older = t.getTopLeft(find.text('Describing motion')).dy;
    expect(older, lessThan(t.getTopLeft(find.text('Newton\'s second law')).dy));   // lessons in their order
    expect(find.textContaining('0 of '), findsOneWidget);
    await t.tap(find.text('Describing motion'));
    await t.pumpAndSettle();
    expect(find.text('Distance, displacement, speed and velocity.'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('lesson-done')));
    expect(find.text('Done'), findsOneWidget);
    await t.tapAt(const Offset(20, 40));   // closes the reader, back to the course
    await t.pumpAndSettle();
    expect(find.textContaining('1 of '), findsOneWidget);   // and the course shows it
    await t.tap(find.byKey(const Key('course-web')));
    await t.pumpAndSettle();
    expect(find.text('site:https://supademy.com/#learn'), findsOneWidget);   // the demo course is not on the live site
  });

  testWidgets('exams: list, rules, answer one at a time, hand in, see the result and the review', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Exams');
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
    expect(find.text('Algebra practice (unlimited)'), findsOneWidget);
    await t.tap(find.text('Motion and forces: quick check'));
    await t.pumpAndSettle();
    expect(find.text('Start exam'), findsOneWidget);
    expect(find.text('10 min'), findsWidgets);
    expect(find.text('60%'), findsOneWidget);
    await t.tap(find.text('Start exam'));
    await t.pumpAndSettle();
    expect(find.text('What is the unit of force?'), findsOneWidget);
    expect(find.text('Question 1 / 3  ·  2 points'), findsOneWidget);
    expect(find.byKey(const Key('examClock')), findsOneWidget);
    await t.tap(find.text('Newton'));
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    await t.tap(find.text('change in speed per second'));
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Hand in exam'), findsOneWidget);
    await t.tap(find.text('Mass'));   // wrong answer on the last question
    await t.pump();
    await t.tap(find.text('Hand in exam'));
    await t.pumpAndSettle();
    expect(find.textContaining('Hand in now?'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, 'Hand in exam')));
    await t.pumpAndSettle();
    expect(find.text('Your result'), findsOneWidget);
    expect(find.byKey(const Key('examPercent')), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    // two tries are allowed, so the right answers are held back until the last one
    expect(find.text('The right answers are shown after your last try.'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Back to exams'), 300);
    await t.tap(find.text('Back to exams'));
    await t.pumpAndSettle();
    expect(find.text('80%'), findsOneWidget);   // best score now on the list row
    expect(find.textContaining('Tries left: 1'), findsOneWidget);
  });

  testWidgets('leaving a running exam asks first, and nothing is handed in', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Exams');
    await t.tap(find.text('Algebra practice (unlimited)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Start exam'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('examClock')), findsNothing);   // 0 minutes: no time limit, no clock
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Leave the exam?'), findsOneWidget);
    await t.tap(find.text('Keep going'));
    await t.pumpAndSettle();
    expect(find.text('Solve 2x + 3 = 11. x ='), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Leave'));
    await t.pumpAndSettle();
    expect(find.text('Algebra practice (unlimited)'), findsOneWidget);
    expect(find.text('Start exam'), findsNothing);
  });

  testWidgets('tapping work opens its details: marks and feedback, or a hand-in button', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Lab report: force and acceleration'));
    await t.pumpAndSettle();
    expect(find.text('Hand in'), findsOneWidget);
    expect(find.text('Attach a file on the website'), findsOneWidget);
    expect(find.textContaining('pendulum and trolley'), findsOneWidget);
    await t.binding.handlePopRoute();   // close the sheet, as the phone's Back does
    await t.pumpAndSettle();
    await t.tap(find.text('Marked').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Vectors quiz'));
    await t.pumpAndSettle();
    expect(find.text('Your mark: 9 / 10'), findsOneWidget);
    expect(find.textContaining('Watch the sign'), findsOneWidget);
    expect(find.text('Hand in'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('handing in work: an empty answer is refused, a real one moves the work to waiting for marks', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Quadratics worksheet'));
    await t.pumpAndSettle();
    await tapVisible(t, find.text('Hand in'));
    expect(find.text('Write your answer or add a photo first.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'x = 2 or x = 3');
    await tapVisible(t, find.text('Hand in'));
    expect(find.text('Handed in. Your teacher can see it now.'), findsOneWidget);
    // it left the to-do list and now waits for marks, and its answer is kept for editing
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Waiting for marks'), findsOneWidget);
    await tapVisible(t, find.text('Quadratics worksheet'));
    expect(find.text('Update my answer'), findsOneWidget);
    expect(find.text('x = 2 or x = 3'), findsOneWidget);
  });

  testWidgets('closing a piece of work keeps the words typed, and logging out forgets them', (t) async {
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Quadratics worksheet'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'half an answer');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tapVisible(t, find.text('Quadratics worksheet'));
    expect(find.text('half an answer'), findsOneWidget);
    expect(s.drafts, hasLength(1));
    await s.signOut();
    expect(s.drafts, isEmpty);
  });

  testWidgets('handing in a photo of paper work: taken, removable, sent on its own, and seen again', (t) async {
    final shots = <bool>[];
    final before = pickPhoto;
    addTearDown(() => pickPhoto = before);
    // a 1x1 PNG
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    pickPhoto = (camera) async {
      shots.add(camera);
      return HandInPhoto(png, 'png');
    };
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Quadratics worksheet'));
    await t.pumpAndSettle();
    await tapVisible(t, find.text('Take a photo'));
    await tapVisible(t, find.text('Choose a photo'));
    expect(shots, [true, false]);
    expect(find.byTooltip('Remove photo'), findsNWidgets(2));
    await tapVisible(t, find.byTooltip('Remove photo').first);
    expect(find.byTooltip('Remove photo'), findsOneWidget);
    await tapVisible(t, find.text('Hand in'));
    expect(find.text('Handed in. Your teacher can see it now.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Waiting for marks'), findsOneWidget);
    await tapVisible(t, find.text('Quadratics worksheet'));
    expect(find.byType(PhotoStrip), findsOneWidget);
    expect(find.byTooltip('Remove photo'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('a teacher sees the photos of a hand-in while marking it', (t) async {
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    DemoSchoolWork.demoPhotos['demo/x/1.png'] = png;
    final st = await makeState();
    await t.binding.setSurfaceSize(const Size(390, 800));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: MarkSheet(state: st, source: DemoTeacher(),
        work: const ToMark(id: 's9', title: 'Sheet', points: 10, student: 'Liya T.', answer: '', files: ['demo/x/1.png', 'demo/x/gone.png'])))));
    await t.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byTooltip('This photo could not be loaded.'), findsOneWidget);
    expect(find.byTooltip('Remove photo'), findsNothing);
  });

  testWidgets('changing the password: the present one is checked, the new one is long enough and typed twice', (t) async {
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.text(s.t('barMe')).last);
    await t.pumpAndSettle();
    final row = find.byKey(const Key('change-password'));
    await t.scrollUntilVisible(row, 200, scrollable: find.descendant(of: find.byType(AccountTab), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    await t.tap(row);
    await t.pumpAndSettle();
    Future<void> save(String now, String next, String again) async {
      await t.enterText(find.byKey(const Key('pw-now')), now);
      await t.enterText(find.byKey(const Key('pw-next')), next);
      await t.enterText(find.byKey(const Key('pw-again')), again);
      await t.tap(find.byKey(const Key('pw-save')));
      await t.pumpAndSettle();
    }
    String said() => t.widget<Text>(find.byKey(const Key('pw-error'))).data!;
    await save('', 'longer1', 'longer1');
    expect(said(), s.t('pwNeedNow'));
    await save('demo1234', 'abc', 'abc');
    expect(said(), s.t('suNeedPass6'));
    await save('demo1234', 'longer1', 'longer2');
    expect(said(), s.t('suNotSame'));
    await save('demo1234', 'demo1234', 'demo1234');
    expect(said(), s.t('pwSame'));
    expect((s.auth as FakeAuth).changed, isEmpty);
    await save('wrong-one', 'longer1', 'longer1');
    expect(said(), s.t('pwWrongNow'));
    await save('demo1234', 'longer1', 'longer1');
    expect((s.auth as FakeAuth).changed, [('demo1234', 'longer1')]);
    expect(find.byKey(const Key('pw-save')), findsNothing);
    expect(find.text(s.t('pwDone')), findsOneWidget);
  });

  testWidgets('no password row for someone who only logs in through Google', (t) async {
    final s = await makeState(user: liya);
    (s.auth as FakeAuth).hasPassword = false;
    await boot(t, s);
    await t.tap(find.text(s.t('barMe')).last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('download-data')), 200, scrollable: find.descendant(of: find.byType(AccountTab), matching: find.byType(Scrollable)).first);
    expect(find.byKey(const Key('change-password')), findsNothing);
  });

  testWidgets('a class link: a visitor gets the code filled in or logs in first, a student is asked to join', (t) async {
    final c = StreamController<Uri>();
    addTearDown(c.close);
    final s = await makeState();
    await boot(t, s, links: c.stream);
    c.add(Uri.parse('askolar://join-demo11'));
    await t.pumpAndSettle();
    expect(find.text('DEMO11'), findsOneWidget);
    await t.tap(find.byKey(const Key('join-new')));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('su-code'))).controller!.text, 'DEMO11');
    await t.pageBack();
    await t.pumpAndSettle();
    c.add(Uri.parse('askolar://join-DEMO11'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('join-login')));
    await t.pumpAndSettle();
    final fields = find.descendant(of: find.byType(SignInForm), matching: find.byType(TextField));
    await t.enterText(fields.first, 'demo.liya');
    await t.enterText(fields.last, 'demo1234');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('join-code'))).controller!.text, 'DEMO11');
    await t.tap(find.text('Join').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('join-code')), findsNothing);
  });

  testWidgets('joining a class: a wrong code says so, the sample code adds the class', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Classes');
    await t.tap(find.text('Join a class'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'nope');
    await t.tap(find.text('Join').last);
    await t.pumpAndSettle();
    expect(find.text('No class has that code. Check it with your teacher.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'demo11');
    await t.tap(find.text('Join').last);
    await t.pumpAndSettle();
    expect(find.text('Grade 11 chemistry club'), findsOneWidget);
  });

  testWidgets('every product has a door on Home: a screen of the app or its website page, each with a way back', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.scrollUntilVisible(find.text('Tutors').first, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Tutors').first);
    await t.pumpAndSettle();
    expect(find.byType(TutorsTab), findsOneWidget);   // the app's own screen
    expect(find.textContaining('site:'), findsNothing);
    await t.tap(find.text('Home').last);
    await t.pumpAndSettle();
    for (final name in ['Schools', 'Explore']) {
      await t.scrollUntilVisible(find.text(name).first, 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text(name).first);
      await t.pumpAndSettle();
      expect(find.textContaining('site:'), findsNothing, reason: name);
      expect(name == 'Schools' ? find.byType(SchoolsPage) : find.byType(ExplorePage), findsOneWidget);
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Back'), findsNothing, reason: name);
      expect(find.textContaining('site:'), findsNothing, reason: name);
    }
  });

  testWidgets('Compete opens natively: open now, coming soon, results and mine; entering a competition works', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    expect(find.textContaining('site:'), findsNothing);
    expect(find.text('Demo Supademy Schools Cup 2026'), findsOneWidget);
    expect(find.text('Demo Chemistry Sprint'), findsNothing);
    await t.ensureVisible(find.text('Coming soon'));
    await t.tap(find.text('Coming soon'));
    await t.pumpAndSettle();
    expect(find.text('Demo Chemistry Sprint'), findsOneWidget);
    await t.ensureVisible(find.text('Results'));
    await t.tap(find.text('Results'));
    await t.pumpAndSettle();
    expect(find.text('Demo Maths Open 2025'), findsOneWidget);
    await t.ensureVisible(find.text('Open now'));
    await t.tap(find.text('Open now'));
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    expect(find.text('Enter'), findsOneWidget);
    await t.tap(find.text('Enter'));
    await t.pumpAndSettle();
    expect(find.text('You are in.'), findsOneWidget);
    await t.ensureVisible(find.text('Mine'));
    await t.tap(find.text('Mine'));
    await t.pumpAndSettle();
    expect(find.text('Demo Supademy Schools Cup 2026'), findsOneWidget);
    expect(find.textContaining('Certificate of merit'), findsOneWidget);
  });

  testWidgets('a competition can be left again, after asking, until it has started', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('leave-competition')), findsNothing);   // not in it yet
    await t.tap(find.text('Enter'));
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('leave-competition')));
    expect(find.text('Leave this competition?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('leave-competition')), findsOneWidget);   // said no: still in
    await tapVisible(t, find.byKey(const Key('leave-competition')));
    await t.tap(find.byKey(const Key('leave-confirm')));
    await t.pumpAndSettle();
    expect(find.text('You have left.'), findsOneWidget);
    await tapVisible(t, find.text('Demo Supademy Schools Cup 2026'));
    expect(find.text('Enter'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a judge marks an entry without names, and a mark out of range is refused', (t) async {
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.tap(find.text('Marking').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('judge-comp-demo-judging')), 200, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.byKey(const Key('judge-comp-demo-judging')));
    expect(find.text('Entry E-4F2A1'), findsOneWidget);
    expect(find.text('You gave 16'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('judge-E-4F2A1')));
    await t.enterText(find.byKey(const Key('score-c1')), '11');
    await t.enterText(find.byKey(const Key('score-c2')), '8');
    await tapVisible(t, find.byKey(const Key('judge-save')));
    expect(find.text('Give every part a mark from 0 to its points.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('score-c1')), '9');
    await tapVisible(t, find.byKey(const Key('judge-save')));
    expect(find.text('Marks saved'), findsOneWidget);
    expect(find.text('You gave 17'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a parent sees what was paid for tutor courses', (t) async {
    await boot(t, await makeState(user: person('parent')));
    await t.tap(find.text('Family').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('family-payments')), 200, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.byKey(const Key('family-payments')));
    expect(find.text('Demo: Exam-ready algebra'), findsOneWidget);
    expect(find.text('ETB 600'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.textContaining('Paid to the tutor directly'), findsNWidgets(2));
  });

  testWidgets('a parent pays a child\'s course fee: how to pay, saying it was paid, and taking it back', (t) async {
    await boot(t, await makeState(user: person('parent')));
    await t.tap(find.text('Family').last);
    await t.pumpAndSettle();
    expect(find.text('Fees to pay'), findsOneWidget);
    expect(find.text('Demo: Python from zero'), findsOneWidget);
    expect(find.text('ETB 500'), findsOneWidget);
    expect(find.text('Yared A. · Not paid yet'), findsOneWidget);
    await t.tap(find.text('Demo: Python from zero'));
    await t.pumpAndSettle();
    expect(find.text('1. Send the money'), findsOneWidget);
    expect(find.text('Telebirr'), findsOneWidget);
    expect(find.textContaining('0900000000'), findsOneWidget);
    expect(find.byKey(const Key('fee-cancel')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('pw-ref')));
    await t.enterText(find.byKey(const Key('pw-ref')), '<b>');
    await tapVisible(t, find.byKey(const Key('pw-paid')));
    expect(find.text('Check the payment number. It has only letters and digits.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('pw-ref')), 'ckr8 a1b2c3');
    await tapVisible(t, find.byKey(const Key('pw-paid')));
    expect(find.text('The tutor has been told.'), findsOneWidget);
    expect(find.text('Yared A. · Waiting for the tutor to confirm'), findsOneWidget);

    // open it again: no second "I paid", and the payment can be cancelled
    await t.tap(find.text('Demo: Python from zero'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pw-paid')), findsNothing);
    await tapVisible(t, find.byKey(const Key('fee-cancel')));
    expect(find.text('Yared A. · Not paid yet'), findsOneWidget);
  });

  testWidgets('a student sees their own course fee above their classes', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Classes');
    expect(find.text('Demo: Chemistry you can see'), findsOneWidget);
    expect(find.text('ETB 450'), findsOneWidget);
    expect(find.text('Not paid yet'), findsOneWidget);
  });

  testWidgets('a teacher confirms a school team from the Marking place', (t) async {
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.tap(find.text('Marking').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('confirm-team-demo-team-1')), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Teams to confirm'), findsOneWidget);
    expect(find.text('Liya T., Natnael B.'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('confirm-team-demo-team-1')));
    await t.tap(find.byKey(const Key('confirm-team-yes')));
    await t.pumpAndSettle();
    expect(find.text('The team is confirmed'), findsOneWidget);
    expect(find.text('Teams to confirm'), findsNothing);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a joined quiz competition is played in the app: the clock, the questions, the hand-in and my score', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('start-quiz')), findsNothing);   // not before joining
    await t.tap(find.text('Enter'));
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('start-quiz')));
    await t.tap(find.byKey(const Key('quiz-go')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('quiz-clock')), findsOneWidget);
    expect(find.textContaining('one swing'), findsOneWidget);
    await t.tap(find.byKey(const Key('quiz-option-1')));         // right
    await t.pump();
    await t.tap(find.byKey(const Key('quiz-next')));
    await t.pump();
    await t.tap(find.byKey(const Key('quiz-option-0')));         // wrong
    await t.pump();
    await t.tap(find.byKey(const Key('quiz-next')));
    await t.pump();
    // the third is left blank; handing in says so
    await t.tap(find.byKey(const Key('quiz-hand-in')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('1 left blank'), findsOneWidget);
    await t.tap(find.byKey(const Key('quiz-confirm')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Your score: 1 of 3'), findsOneWidget);
    await t.tap(find.byKey(const Key('quiz-done')));
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    expect(find.text('Handed in'), findsOneWidget);
    expect(find.byKey(const Key('start-quiz')), findsNothing);   // only once
  });

  testWidgets('a competition shows its leaderboard with people, teams and schools', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Supademy Schools Cup 2026'));
    await t.pumpAndSettle();
    await t.tap(find.text('Leaderboard'));
    await t.pumpAndSettle();
    expect(find.text('Hanna T.'), findsOneWidget);
    expect(find.text('Liya T. (You)'), findsOneWidget);
    expect(find.text('45 / 50'), findsOneWidget);
    await t.tap(find.text('Teams'));
    await t.pumpAndSettle();
    expect(find.text('Pendulum Pals'), findsOneWidget);
    await t.tap(find.text('Schools'));
    await t.pumpAndSettle();
    expect(find.text('Tana Demo Secondary School'), findsOneWidget);
  });

  testWidgets('a lab challenge: the goal, three tries, the best one counts; and it says who one competes for', (t) async {
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.text(s.t('compete')).last);
    await t.pumpAndSettle();
    await tapVisible(t, find.text('Demo Physics Lab Round'));
    expect(find.byKey(const Key('comp-more')), findsOneWidget);
    expect(find.text('Grades 9 to 12'), findsOneWidget);
    expect(find.byKey(const Key('open-entry')), findsNothing);   // not before joining
    await tapVisible(t, find.text(s.t('compMakeTeam')));
    await tapVisible(t, find.byKey(const Key('side-school')));
    await t.enterText(find.byType(TextField).last, 'Swing Set');
    await t.tap(find.text(s.t('compMakeTeam')).last);
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('open-entry')));
    expect(find.textContaining('one full swing takes 2.0 seconds'), findsOneWidget);
    Future<void> tryOne(String v) async {
      await t.enterText(find.byKey(const Key('entry-value')), v);
      await tapVisible(t, find.byKey(const Key('entry-send')));
    }
    await tryOne('two');
    expect(t.widget<Text>(find.byKey(const Key('entry-error'))).data, s.t('entNeedNumber'));
    await tryOne('2,15');   // a comma is a decimal point too
    expect(find.text('Not quite. This try: 50 of 100.'), findsOneWidget);
    await tryOne('2.0');
    expect(find.text('You hit the target! This try: 100 of 100.'), findsOneWidget);
    await tryOne('5');
    expect(find.byKey(const Key('entry-send')), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('entry-tries'))).data, 'Tries left: 0 of 3. Your best one counts. Best so far: 100 of 100.');
  });

  testWidgets('a project is handed in once, with a link, and then waits for the judges', (t) async {
    tall(t);
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.text(s.t('compete')).last);
    await t.pumpAndSettle();
    await tapVisible(t, find.text('Demo Build Day'));
    expect(find.text(s.t('compJudged')), findsOneWidget);
    await tapVisible(t, find.text(s.t('compEnter')));   // not open to schools: nothing to ask
    await tapVisible(t, find.text('Demo Build Day').first);
    await tapVisible(t, find.byKey(const Key('open-entry')));
    await t.enterText(find.byKey(const Key('entry-link')), 'my video');
    await tapVisible(t, find.byKey(const Key('entry-send')));
    expect(t.widget<Text>(find.byKey(const Key('entry-error'))).data, s.t('entNeedLink'));
    await t.enterText(find.byKey(const Key('entry-link')), 'https://example.org/lamp');
    await t.enterText(find.byKey(const Key('entry-note')), 'A lamp from a jar.');
    await tapVisible(t, find.byKey(const Key('entry-send')));
    expect(find.text(s.t('entOnce')), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('ask-yes')));
    expect(find.text(s.t('entWaits')), findsOneWidget);
    expect(find.text('https://example.org/lamp'), findsOneWidget);
    expect(find.byKey(const Key('entry-send')), findsNothing);
  });

  testWidgets('a team competition asks for a team name, and the team code joins a team', (t) async {
    tall(t);
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Physics Lab Round'));
    await t.pumpAndSettle();
    expect(find.text('Enter'), findsNothing);
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('side-self')));   // first: for myself, my school or a club
    await t.enterText(find.byType(TextField), 'A');
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    expect(find.text('Give the team a name of 2 to 40 letters'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Pendulum Pals');
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    expect(find.text('You are in.'), findsOneWidget);
    // the sheet opens again with the new team in it; close it to get back to the list
    expect(find.byKey(const Key('team-box')), findsOneWidget);
    Navigator.pop(t.element(find.byKey(const Key('team-box'))));
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('join-team')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'WRONG');
    await t.tap(find.text('Join').last);
    await t.pumpAndSettle();
    expect(find.text('No team has this code'), findsOneWidget);
  });

  testWidgets('a published report card opens with subjects, average, attendance and comments', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Classes');
    await tapVisible(t, find.text('Report cards'));
    expect(find.text('Term 2'), findsOneWidget);
    expect(find.text('Term 1'), findsOneWidget);
    await t.tap(find.text('Term 2'));
    await t.pumpAndSettle();
    expect(find.text('Average: 82%'), findsOneWidget);
    expect(find.text('Mathematics: algebra'), findsOneWidget);
    expect(find.text('Not marked yet'), findsOneWidget);
    expect(find.text('Liya works carefully and helps her classmates.'), findsOneWidget);
  });

  testWidgets('the bell shows unread notifications, opens them, and mark all as read clears the badge', (t) async {
    await boot(t, await makeState());
    expect(find.text('2'), findsOneWidget);
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    expect(find.text('Your assignment was marked'), findsOneWidget);
    expect(find.text('Welcome to Supademy'), findsOneWidget);
    await t.tap(find.byTooltip('Mark all as read'));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('2'), findsNothing);
  });

  testWidgets('tapping a notification opens the app screen its address names, or the website page when the app has none', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    await t.tap(find.text('Your assignment was marked'));   // #my/academy/assignments: the app's own Learn screen
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('Today')), findsOneWidget);
    expect(find.textContaining('/#my/academy/assignments'), findsNothing);
    expect(find.text('Your assignment was marked'), findsNothing);   // the notifications page was closed
    await t.tap(find.text('Home').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    await t.tap(find.text('New class post'));   // #my/academy: no screen of its own yet, so the website page
    await t.pumpAndSettle();
    expect(find.textContaining('/#my/academy'), findsOneWidget);
  });

  testWidgets('a link that reaches the running app opens one competition; the same link from another site opens nothing', (t) async {
    final c = StreamController<Uri>();
    addTearDown(c.close);
    await boot(t, await makeState(), links: c.stream);
    c.add(Uri.parse('askolar://competition/demo-cup-2026'));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);   // that competition's own sheet
    expect(find.text('Enter'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));   // close the sheet
    await t.pumpAndSettle();
    c.add(Uri.parse('https://evil.example/#competition/demo-cup-2026'));
    await t.pumpAndSettle();
    expect(find.text('This link cannot be opened here.'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the link that started the app opens its screen: exams, and a Coming soon tab', (t) async {
    await boot(t, await makeState(user: liya), first: () async => Uri.parse('askolar://exams'));
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
    await boot(t, await makeState(), first: () async => Uri.parse('https://supademy.com/#competitions/soon'));
    expect(find.text('Demo Chemistry Sprint'), findsOneWidget);
    expect(find.text('Demo Supademy Schools Cup 2026'), findsNothing);
  });

  testWidgets('a tab link closes the pages above it; asking twice for the same Learn view works', (t) async {
    final c = StreamController<Uri>();
    addTearDown(c.close);
    await boot(t, await makeState(user: liya), links: c.stream);
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    expect(find.text('Your assignment was marked'), findsOneWidget);
    c.add(Uri.parse('askolar://library'));
    await t.pumpAndSettle();
    expect(find.text('Your assignment was marked'), findsNothing);
    expect(find.textContaining('books and guides'), findsOneWidget);   // the Books tab
    c.add(Uri.parse('askolar://exams'));
    await t.pumpAndSettle();
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
    await topTab(t, 'Today');
    expect(find.text('Motion and forces: quick check'), findsNothing);
    c.add(Uri.parse('askolar://exams'));   // the same view again
    await t.pumpAndSettle();
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
  });

  testWidgets('lectures this week: upcoming and earlier, a detail sheet with key points, and asking a question', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Lectures').last);
    await t.pumpAndSettle();
    expect(find.text("Newton's second law"), findsOneWidget);
    expect(find.text('Factorising quadratics'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('Describing motion'), findsOneWidget);
    await t.tap(find.text("Newton's second law"));
    await t.pumpAndSettle();
    expect(find.text('Key points'), findsOneWidget);
    expect(find.textContaining('Doubling the force'), findsOneWidget);
    expect(find.text('Open the slides'), findsOneWidget);
    expect(find.text('Watch the recording'), findsNothing);
    await tapVisible(t, find.text('Ask a question'));
    expect(find.text('Type your question first.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('lecture-question')), 'Why does the trolley speed up?');
    await tapVisible(t, find.text('Ask a question'));
    expect(find.text('Sent. Your teacher will answer in the lecture hall.'), findsOneWidget);
  });

  testWidgets('a lecture\'s lab: a saved result shows, a new one is added from the lecture, and the lab opens in the app', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Lectures').last);
    await t.pumpAndSettle();
    // an earlier lecture already has a result
    await tapVisible(t, find.text('Describing motion'));
    expect(find.text('Lab for this lecture'), findsOneWidget);
    expect(find.text('Projectile range: Earth, Moon and Mars'), findsOneWidget);
    expect(find.text('Range at 45°: 40.8 m'), findsOneWidget);
    expect(find.text('At 45° the ball went the farthest.'), findsOneWidget);
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();

    await tapVisible(t, find.text("Newton's second law"));
    await tapVisible(t, find.byKey(const Key('lab-add')));
    await tapVisible(t, find.byKey(const Key('lab-save')));
    expect(find.text('Write what you found, or add a reading'), findsOneWidget);
    await t.enterText(find.byKey(const Key('lab-label-0')), 'Acceleration');
    await t.enterText(find.byKey(const Key('lab-value-0')), '2.0 m/s²');
    await t.enterText(find.byKey(const Key('lab-note')), 'Twice the force, twice the acceleration.');
    await tapVisible(t, find.byKey(const Key('lab-save')));
    expect(find.text('Saved to the lecture'), findsOneWidget);
    expect(find.text('Acceleration: 2.0 m/s²'), findsOneWidget);
    expect(find.text('Twice the force, twice the acceleration.'), findsOneWidget);
    // the lab's animation never stops, so a few frames are pumped instead of waiting for it to settle
    await t.ensureVisible(find.byKey(const Key('lab-open')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lab-open')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Forces and motion'), findsWidgets);
  });

  testWidgets('the school calendar and my attendance show in Learn', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Calendar').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Calendar').last);
    await t.pumpAndSettle();
    expect(find.text('Science fair'), findsOneWidget);
    expect(find.text('Mid-term exams'), findsOneWidget);
    expect(find.textContaining('Exams ·'), findsOneWidget);
    await topTab(t, 'Classes');
    await tapVisible(t, find.text('Attendance').last);
    expect(find.text('Attendance rate: 80%'), findsOneWidget);
    expect(find.text('Sick'), findsOneWidget);
    expect(find.text('Absent'), findsWidgets);
  });

  testWidgets('Learn speaks Amharic too', (t) async {
    final s = await makeState(user: liya);
    await s.setLang(Lang.am);
    await boot(t, s);
    await t.tap(find.text('ተማር').last);
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('ዛሬ')), findsOneWidget);
    expect(find.text('በ1 ቀን ዘግይቷል'), findsOneWidget);
  });

  testWidgets('Books shows shelves from the bundled list and filters by a search word', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Books');
    expect(find.text('Textbooks'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zzzznothing');
    await t.pumpAndSettle();
    expect(find.text('Nothing matches. Try another grade or subject.'), findsOneWidget);
  });

  testWidgets('a wrong password says so, a right one signs in and Home greets by name', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'nope');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(find.text('Wrong username or password.'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(s.user?.fullName, 'Liya Tesfaye');
    await t.tap(find.text('Home').last);
    await t.pumpAndSettle();
    expect(find.text('Hello, Liya!'), findsOneWidget);
  });

  testWidgets('without Supabase settings, logging in says the app is not connected', (t) async {
    SharedPreferences.setMockInitialValues({});
    final s = AppState(OfflineAuth(), await SharedPreferences.getInstance());
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'a');
    await t.enterText(find.byType(TextField).at(1), 'b');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(find.textContaining('not connected to Supademy yet'), findsOneWidget);
  });

  testWidgets('the web preview signs in a demo person with the demo password, typed or from a button, and a reload keeps them in', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s = AppState(DemoAuth(prefs), prefs)..nextUp = FakeNextUp(const []);
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'wrong');
    await t.ensureVisible(find.text('Log in').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(find.textContaining('Wrong username or password'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.ensureVisible(find.text('Log in').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(s.user?.username, 'demo.liya');
    expect(DemoAuth(prefs).current?.username, 'demo.liya');   // what a reload of the page finds
    await s.signOut();
    await t.pumpAndSettle();
    expect(DemoAuth(prefs).current, isNull);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('demo-demo.tigist')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('demo-demo.tigist')));
    await t.pumpAndSettle();
    expect(s.user?.role, 'parent');
  });

  testWidgets('switching to Amharic changes the labels and is remembered', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('me-preferences')), 200, scrollable: find.descendant(of: find.byType(AccountTab), matching: find.byType(Scrollable)).first); // below the sign-in form
    await tapVisible(t, find.byKey(const Key('me-preferences')));
    await t.pumpAndSettle();
    await t.tap(find.text('አማርኛ'));
    await t.pumpAndSettle();
    expect(find.text('ቤት'), findsWidgets);
    expect((await SharedPreferences.getInstance()).getString('lang'), 'am');
  });

  testWidgets('the top bar opens language and theme together, on a small phone', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.byKey(const Key('open-preferences')));
    await t.pumpAndSettle();
    expect(find.text('Afaan Oromoo'), findsOneWidget);
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(s.themeMode, ThemeMode.dark);
    expect((await SharedPreferences.getInstance()).getString('theme'), 'dark');
    await t.tap(find.byKey(const Key('lang-om')));
    await t.pumpAndSettle();
    expect(s.lang, Lang.om);
    expect(find.byKey(const Key('lang-om')), findsNothing, reason: 'choosing a language closes the sheet');
    expect(t.takeException(), isNull);
  });

  testWidgets('a bookmark is saved on the phone, the Saved filter shows only saved books, and Clear resets it', (t) async {
    final s = await makeState(user: liya);
    await boot(t, s);
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Books');
    expect(find.textContaining('Saved ('), findsOneWidget);
    await tapVisible(t, find.byTooltip('Save this book').first);
    expect(s.saved.length, 1);
    expect((await SharedPreferences.getInstance()).getStringList('saved'), s.saved.toList());
    await tapVisible(t, find.textContaining('Saved ('));
    expect(find.text('1 book'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    await tapVisible(t, find.text('Clear'));
    expect(find.text('1 book'), findsNothing);
    expect(find.text('Clear'), findsNothing);
  });

  testWidgets('the shelf chips jump to a shelf', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await topTab(t, 'Books');
    expect(find.byKey(const Key('jump_textbook')), findsOneWidget);
    expect(find.byKey(const Key('jump_exam')), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('jump_exam')));
    expect(find.text('National exam'), findsWidgets);
  });

  testWidgets('a parent gets a Family tab: children, one child at a glance, report card, and linking a child with a code', (t) async {
    final st = await makeState();
    st.user = const Profile(id: 'p1', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');
    await boot(t, st);
    expect(find.text('Family'), findsWidgets);
    expect(find.text('Learn'), findsNothing);
    await t.tap(find.text('Family').last);
    await t.pumpAndSettle();
    expect(find.text('My family'), findsOneWidget);
    expect(find.text('Liya Tesfaye'), findsOneWidget);
    expect(find.text('Yared Alemu'), findsOneWidget);
    await t.tap(find.text('Liya Tesfaye'));
    await t.pumpAndSettle();
    expect(find.textContaining('Last 30 days'), findsOneWidget);
    expect(find.text('Sick'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Term 2'), 300, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('Term 2'));
    await t.pumpAndSettle();
    expect(find.text('Average: 82%'), findsOneWidget);
    expect(find.text('Works carefully and helps classmates.'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Link a child'), 160, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.text('Link a child'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'wrong');
    await t.tap(find.text('Link'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('family code is not right'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.scrollUntilVisible(find.text('Link a child'), 160, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.text('Link a child'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'fam123');
    await t.tap(find.text('Link'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Hana Bekele'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a teacher gets a Classes tab: stats, work waiting for a mark, marking it, classes with their codes', (t) async {
    final st = await makeState();
    st.user = const Profile(id: 't1', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher');
    await boot(t, st);
    expect(find.text('Classes'), findsWidgets);
    expect(find.text('Learn'), findsNothing);
    await t.tap(find.text('Classes').last);
    await t.pumpAndSettle();
    expect(find.text('My teaching'), findsOneWidget);
    expect(find.text('Waiting to be marked'), findsOneWidget);
    expect(find.text('Problem set 1: describing motion'), findsOneWidget);
    expect(find.text('Quadratics worksheet'), findsOneWidget);
    await tapVisible(t, find.text('Problem set 1: describing motion'));
    expect(find.text('Save mark'), findsOneWidget);
    expect(find.textContaining('12 m/s east'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '25');
    await t.tap(find.text('Save mark'));
    await t.pumpAndSettle();
    expect(find.text('Enter a mark from 0 to 20.'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '18');
    await t.enterText(find.byType(TextField).last, 'Good working.');
    await t.tap(find.text('Save mark'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Mark saved'), findsOneWidget);
    expect(find.text('Problem set 1: describing motion'), findsNothing);
    expect(find.text('Quadratics worksheet'), findsOneWidget);
    await t.scrollUntilVisible(find.text('PHYS11'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('PHYS11'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Home follows the role: a day greeting and role badge, and the second big card is Learn, My family or My teaching', (t) async {
    await boot(t, await makeState());
    expect(find.text('My classes and courses'), findsOneWidget);
    expect(find.textContaining('Good '), findsOneWidget);
    expect(find.text('Student'), findsNothing);
    final parent = await makeState();
    parent.user = const Profile(id: 'p1', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');
    await boot(t, parent);
    expect(find.text('My family'), findsWidgets);
    expect(find.text('Parent'), findsOneWidget);
    final teacher = await makeState();
    teacher.user = const Profile(id: 't1', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher');
    await boot(t, teacher);
    expect(find.text('My teaching'), findsWidgets);
    expect(find.text('Teacher'), findsOneWidget);
    // a tutor and a school admin get their own card and badge, and the card opens their own place
    await boot(t, await makeState(user: person('tutor')));
    expect(find.text('My tutoring'), findsOneWidget);
    expect(find.text('My classes and courses'), findsNothing);
    expect(find.text('Tutor'), findsOneWidget);
    await t.tap(find.text('My tutoring'));
    await t.pumpAndSettle();
    expect(find.byType(TutorInboxTab), findsOneWidget);   // the app's own requests screen
    expect(find.textContaining('site:'), findsNothing);
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    expect(find.text('My teaching'), findsNothing);
    expect(find.text('My school'), findsNothing);   // one door, not two: the portal has it all
    expect(find.text('School admin'), findsOneWidget);
    await t.tap(find.byKey(const Key('home-portal')));
    await t.pumpAndSettle();
    expect(find.text('School admin portal'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('so-barPeople')));
    expect(find.byType(PeopleTab), findsOneWidget);   // the app's own list of the school's people
    expect(find.textContaining('site:'), findsNothing);
    // a student's opens too; somebody without a school has no such door
    await boot(t, await makeState(user: person('student', school: 's1')));
    await tapVisible(t, find.byKey(const Key('home-portal')));
    expect(find.text('Student portal'), findsOneWidget);
    await boot(t, await makeState(user: person('tutor')));
    expect(find.byKey(const Key('home-portal')), findsNothing);
    await boot(t, await makeState());
    expect(find.byKey(const Key('home-portal')), findsNothing);
    // a parent's is the School place of the bar
    await boot(t, await makeState(user: person('parent')));
    await tapVisible(t, find.byKey(const Key('home-portal')));
    expect(find.text('Family portal'), findsOneWidget);
    expect(find.byKey(const Key('so-soMyChildren')), findsOneWidget);
  });

  testWidgets('the sign-in card says who it is for', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Parent'), findsOneWidget);
    expect(find.text('Teacher'), findsOneWidget);
  });

  testWidgets('the Back button goes from a tab to Home', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Welcome to Supademy'), findsOneWidget);
  });

  testWidgets('after logging in the app goes Home and says welcome back', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(find.text('Hello, Liya!'), findsOneWidget);
    expect(find.text('Welcome back, Liya!'), findsOneWidget);
  });

  testWidgets('the Account tab says whether the app is connected, in every language', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pumpAndSettle();
    expect(find.text('Not connected: you see sample data'), findsOneWidget);
    for (final l in Lang.values) {
      expect(tr(l, 'connDemo').isNotEmpty && tr(l, 'connLive').isNotEmpty, isTrue);
      if (l != Lang.en) expect(tr(l, 'connLive'), isNot(tr(Lang.en, 'connLive')));
    }
  });

  testWidgets('the password can be shown and hidden', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.visibility), findsOneWidget);
    await t.tap(find.byIcon(Icons.visibility));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);
  });

  testWidgets('each kind of person sees their own five places, with Home first and Me last', (t) async {
    final cases = <String, (Profile?, List<String>)>{
      'visitor': (null, ['Home', 'Learn', 'Labs', 'Tutors', 'Sign in']),
      'student': (liya, ['Home', 'Learn', 'Labs', 'Tutors', 'Me']),
      'parent': (person('parent'), ['Home', 'Family', 'Tutors', 'School', 'Me']),
      'teacher': (person('teacher', school: 's1'), ['Home', 'Classes', 'Marking', 'School', 'Me']),
      'tutor': (person('tutor'), ['Home', 'Requests', 'Schedule', 'Messages', 'Me']),
      'school admin': (person('teacher', admin: true, school: 's1'), ['Home', 'People', 'Notices', 'Reports', 'Me']),
    };
    for (final e in cases.entries) {
      await boot(t, await makeState(user: e.value.$1));
      expect(barLabels(t), e.value.$2, reason: e.key);
    }
  });

  testWidgets('the bell is in the top bar for a signed-in person on every place, and Home has no bell of its own', (t) async {
    await boot(t, await makeState(user: liya));
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.notifications_outlined)), findsOneWidget);
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    // the top bar says where you are
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Labs')), findsOneWidget);
  });

  testWidgets('Learn has Today, Classes, Exams and Books as top tabs; Labs is a place of its own', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    for (final name in ['Today', 'Classes', 'Exams', 'Books']) {
      expect(find.descendant(of: find.byType(TabBar), matching: find.text(name)), findsOneWidget, reason: name);
    }
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('Labs')), findsNothing);
    await topTab(t, 'Books');
    expect(find.text('Textbooks'), findsWidgets);
    await topTab(t, 'Exams');
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
    await topTab(t, 'Classes');
    expect(find.text('Grade 11 physics lab group'), findsOneWidget);
  });

  testWidgets('a teacher takes the register: marks a student absent, is asked before leaving, saves, and finds it again', (t) async {
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.tap(find.text('Classes').last);
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('take-attendance')));
    expect(find.text('Liya Tesfaye'), findsOneWidget);
    expect(find.textContaining('Not taken yet for this day'), findsOneWidget);
    expect(find.text('Present: 4'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('roll-u2-absent')));
    expect(find.text('Present: 3'), findsOneWidget);
    expect(find.text('Absent: 1'), findsOneWidget);
    // leaving with marks that were not saved asks first
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Leave without saving the register?'), findsOneWidget);
    await t.tap(find.text('Stay'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('roll-save')));
    await t.pumpAndSettle();
    expect(find.text('Saved for 4 students'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).last, const Offset(0, 900));   // back to the top, where the day's state is said
    await t.pumpAndSettle();
    expect(find.textContaining('Taken for this day'), findsOneWidget);
    // yesterday is its own register; today is as it was saved
    await tapVisible(t, find.byKey(const Key('roll-yesterday')));
    expect(find.text('Absent: 0'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('roll-today')));
    expect(find.text('Absent: 1'), findsOneWidget);
    await t.drag(find.byType(ListView).last, const Offset(0, 900));
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('roll-section-sec11b')));
    expect(find.text('Ruth Mekonnen'), findsOneWidget);
    expect(find.text('Liya Tesfaye'), findsNothing);
    await t.pageBack();                                          // nothing to lose: it just closes
    await t.pumpAndSettle();
    expect(find.byKey(const Key('take-attendance')), findsOneWidget);
  });

  testWidgets('a teacher\'s Marking place lists only what waits, and a saved mark leaves Classes too', (t) async {
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.tap(find.text('Marking').last);
    await t.pumpAndSettle();
    expect(find.text('Problem set 1: describing motion'), findsOneWidget);
    expect(find.text('My teaching'), findsNothing);
    expect(find.byKey(const Key('gradebook')), findsOneWidget);
    await t.tap(find.text('Problem set 1: describing motion'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '18');
    await t.tap(find.text('Save mark'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Problem set 1: describing motion'), findsNothing);
    expect(barTip('Marking, 2 waiting'), findsOneWidget);
    expect(barTip('Classes, 2 waiting'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await t.tap(find.text('Classes').last);
    await t.pumpAndSettle();
    expect(find.text('Problem set 1: describing motion'), findsNothing);
    expect(find.text('Quadratics worksheet'), findsOneWidget);
  });

  testWidgets('a school admin reads, posts and takes down notices from the app', (t) async {
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    await t.tap(find.text('Notices').last);
    await t.pumpAndSettle();
    expect(find.text('Parents meeting on Friday'), findsOneWidget);
    expect(find.text('Read by 19 of 34 students · 12 of 27 families'), findsOneWidget);   // numbers, never names
    await tapVisible(t, find.byKey(const Key('new-notice')));
    await tapVisible(t, find.byKey(const Key('post-notice')));
    expect(find.text('Give the notice a title'), findsOneWidget);
    await t.enterText(find.byKey(const Key('notice-title')), 'No classes on Monday');
    await t.enterText(find.byKey(const Key('notice-link')), 'http://example.et');
    await tapVisible(t, find.byKey(const Key('post-notice')));
    expect(find.text('The link must start with https://'), findsOneWidget);
    await t.enterText(find.byKey(const Key('notice-link')), '');
    await tapVisible(t, find.byKey(const Key('post-notice')));
    expect(find.byType(NoticeForm), findsNothing);
    expect(find.text('No classes on Monday'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('delete-notice-n1')));
    await t.tap(find.byKey(const Key('confirm-remove')));
    await t.pumpAndSettle();
    expect(find.text('Parents meeting on Friday'), findsNothing);
    expect(find.text('No classes on Monday'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('notices-calendar')), 200, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.byKey(const Key('notices-calendar')));
    expect(find.byType(CalendarPage), findsOneWidget);       // the app's own calendar, not the website
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('a teacher at a school gets the school portal under School, with its notices one tap away', (t) async {
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.tap(find.text('School').last);
    await t.pumpAndSettle();
    expect(find.text('Teacher portal'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);   // a place of the bar, not a page on top
    await tapVisible(t, find.byKey(const Key('so-barNotices')));
    expect(find.text('Science week'), findsOneWidget);
    expect(find.byKey(const Key('new-notice')), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Science fair'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Coming up'), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('a school admin finds people by name and kind, and sees the teacher code', (t) async {
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    expect(find.text('TANA-T7'), findsOneWidget);
    expect(find.text('All 6'), findsOneWidget);
    expect(find.text('Selam Abebe'), findsOneWidget);   // waits to be approved: a card at the top, not a second time in the list
    expect(find.text('Students 4'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('people-teacher')));
    expect(find.text('Bekele Hailu'), findsOneWidget);
    expect(find.text('Liya Tesfaye'), findsNothing);
    await tapVisible(t, find.byKey(const Key('people-all')));
    await t.enterText(find.byKey(const Key('people-search')), 'ruth');
    await t.pumpAndSettle();
    expect(find.text('Ruth Mekonnen'), findsOneWidget);
    expect(find.text('Almaz Girma'), findsNothing);
    await tapVisible(t, find.byKey(const Key('people-families')));
    expect(find.byType(FamilyCodesPage), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('a school admin lets a waiting teacher in, after being asked once more', (t) async {
    final s = await makeState(user: person('teacher', admin: true, school: 's1'));
    await boot(t, s);
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    expect(find.text('@demo.selam · ${s.t('waitingApproval')}'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('approve-p7')));
    await t.tap(find.text(s.t('cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('approve-p7')), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('approve-p7')));
    await t.tap(find.byKey(const Key('decide-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('approve-p7')), findsNothing);
    await tapVisible(t, find.byKey(const Key('people-teacher')));
    expect(find.text('Selam Abebe'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a school admin can turn a waiting teacher down', (t) async {
    final s = await makeState(user: person('teacher', admin: true, school: 's1'));
    await boot(t, s);
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('decline-p7')));
    await t.tap(find.byKey(const Key('decide-yes')));
    await t.pumpAndSettle();
    expect(find.text('Selam Abebe'), findsNothing);
    expect(find.text('All 6'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a teacher answers a question from a lecture, and it leaves the list', (t) async {
    final s = await makeState(user: person('teacher', school: 's1'));
    await boot(t, s);
    await t.tap(find.text('Marking').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('question-q1')), 200, scrollable: find.byType(Scrollable).last);
    await tapVisible(t, find.byKey(const Key('question-q1')));
    await t.tap(find.byKey(const Key('answer-send')));
    await t.pumpAndSettle();
    expect(find.text(s.t('writeAnswer')), findsOneWidget);
    await t.enterText(find.byKey(const Key('answer-text')), 'The start and the finish are the same place.');
    await t.tap(find.byKey(const Key('answer-send')));
    await t.pumpAndSettle();
    expect(find.text(s.t('answerSent')), findsOneWidget);
    expect(find.byKey(const Key('question-q1')), findsNothing);
    expect(find.byKey(const Key('question-q2')), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a school admin sees today\'s register by section, and takes one from its line', (t) async {
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    await t.tap(find.text('Reports').last);
    await t.pumpAndSettle();
    expect(find.text('1 of 2 sections taken'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Present 1 · Absent 1'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('report-section-sec11a')));
    expect(find.text('Liya Tesfaye'), findsOneWidget);                 // opened on the section that was tapped
    await t.tap(find.byKey(const Key('roll-save')));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('2 of 2 sections taken'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('reports-cards')));
    expect(find.byType(CardsPage), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('waiting work shows as a badge: Learn for a student, Classes and Marking for a teacher, Tutors for a parent with a request to approve', (t) async {
    await boot(t, await makeState(user: liya));
    await t.pump(const Duration(seconds: 1));
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.byType(Badge)), findsOneWidget);
    expect(barTip('Learn, 3 waiting'), findsOneWidget);
    await boot(t, await makeState(user: person('teacher', school: 's1')));
    await t.pump(const Duration(seconds: 1));
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.byType(Badge)), findsNWidgets(2));
    expect(barTip('Marking, 3 waiting'), findsOneWidget);
    expect(barTip('Classes, 3 waiting'), findsOneWidget);
    await boot(t, await makeState(user: person('tutor')));
    await t.pump(const Duration(seconds: 1));
    expect(barTip('Requests, 2 waiting'), findsOneWidget);
    await boot(t, await makeState(user: person('parent')));
    await t.pump(const Duration(seconds: 1));
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.byType(Badge)), findsOneWidget);
    expect(barTip('Tutors, 1 waiting'), findsOneWidget);   // a child's request waits for a yes
  });

  testWidgets('a place that is not built yet opens its page of the website inside the app', (t) async {
    await boot(t, await makeState(user: person('admin')));   // the Supademy team's places are still website pages
    expect(find.textContaining('site:'), findsNothing);
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    expect(find.text('site:https://supademy.com/#my/admin/users'), findsOneWidget);
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    expect(find.byType(PeopleTab), findsOneWidget);
    await boot(t, await makeState(user: person('teacher')));   // a teacher without a school: the public list of schools
    await t.tap(find.text('School').last);
    await t.pumpAndSettle();
    expect(find.byType(SchoolsPage), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
  });

  testWidgets('a tutor\'s Schedule is the app\'s own: coming lectures, soonest first, and a lectures link opens it', (t) async {
    final links = StreamController<Uri>();
    await boot(t, await makeState(user: person('tutor')), links: links.stream);
    await t.tap(find.text('Schedule').last);
    await t.pumpAndSettle();
    expect(find.byType(ScheduleTab), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
    await scrollTo(t, ScheduleTab, find.text('Linear equations and their graphs'));
    final first = t.getTopLeft(find.text('Linear equations and their graphs')).dy;
    expect(first, lessThan(t.getTopLeft(find.text('Quadratics: factorising and the formula', skipOffstage: false)).dy));
    await t.tap(find.text('Home').last);
    await t.pumpAndSettle();
    links.add(Uri.parse('askolar://lectures'));
    await t.pumpAndSettle();
    await scrollTo(t, ScheduleTab, find.text('Linear equations and their graphs'));
    // a lecture is moved here, not on the website
    await t.tap(find.text('Linear equations and their graphs'));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('lecture-save'))).onPressed, isNull);   // nothing changed yet
    await t.tap(find.byKey(const Key('lecture-day')));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.chevron_right));   // next month: always still to come
    await t.pumpAndSettle();
    await t.tap(find.text('15'));
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lecture-min-90')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lecture-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('lecture-save')), findsNothing);
    await scrollTo(t, ScheduleTab, find.textContaining('17:00 · 90'));
    expect(t.getTopLeft(find.text('Quadratics: factorising and the formula', skipOffstage: false)).dy, lessThan(t.getTopLeft(find.text('Linear equations and their graphs')).dy));   // it is the later one now
    await t.tap(find.text('Linear equations and their graphs'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lecture-course')));
    await t.pumpAndSettle();
    expect(find.byType(TutorCoursePage), findsOneWidget);
    expect(find.textContaining('site:'), findsNothing);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('signing in swaps the visitor bar for the person\'s own, starting at Home', (t) async {
    await boot(t, await makeState());
    expect(barLabels(t), ['Home', 'Learn', 'Labs', 'Tutors', 'Sign in']);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(barLabels(t), ['Home', 'Learn', 'Labs', 'Tutors', 'Me']);
    expect(find.text('Hello, Liya!'), findsOneWidget);
  });

  testWidgets('a link to Labs or Books goes where this person has them: a tab, inside Learn, or a page of its own', (t) async {
    final c = StreamController<Uri>();
    await boot(t, await makeState(), links: c.stream);
    c.add(Uri.parse('askolar://labs'));
    await t.pumpAndSettle();
    expect(find.text('Lab of the day'), findsOneWidget); // the visitor's Labs tab
    final s = StreamController<Uri>();
    await boot(t, await makeState(user: liya), links: s.stream);
    s.add(Uri.parse('askolar://books'));
    await t.pumpAndSettle();
    expect(find.text('Textbooks'), findsWidgets); // a student's Books, inside Learn
    final p = StreamController<Uri>();
    await boot(t, await makeState(user: person('parent')), links: p.stream);
    p.add(Uri.parse('askolar://labs'));
    await t.pumpAndSettle();
    expect(find.text('Lab of the day'), findsOneWidget); // a parent has no Labs place, so it opens as a page
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Labs')), findsOneWidget);
  });

  group('Next up on Home', () {
    testWidgets('a student sees what to hand in and what is next, with the late one marked, and a tap opens it', (t) async {
      // taken inside the test, not when the file loads: a run that crosses midnight would otherwise see "tomorrow" turn into "today"
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final overdue = DateTime.now().subtract(const Duration(days: 2));
      final src = FakeNextUp([
        NextUp(kind: 'handin', ref: 'a1', title: 'Vectors problem set', detail: 'Physics 11', due: overdue, link: '#assignment-a1'),
        NextUp(kind: 'handin', ref: 'a2', title: 'Lab report: pendulum', detail: 'Physics 11', due: tomorrow, link: '#assignment-a2'),
        NextUp(kind: 'lecture', ref: 'l1', title: 'Forces and motion', detail: 'Physics 11', due: tomorrow, link: '#lectures'),
      ]);
      final s = await makeState(user: liya)..nextUp = src;
      await boot(t, s);
      expect(find.byKey(const Key('next-up')), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);
      expect(find.text('Vectors problem set'), findsOneWidget);
      expect(find.text('Physics 11 · Overdue'), findsOneWidget);
      expect(find.text('Physics 11 · Due Tomorrow'), findsOneWidget);
      expect(find.text('Forces and motion'), findsOneWidget);
      expect(src.asked, ['s1']);
      await t.tap(find.text('Vectors problem set'));
      await t.pumpAndSettle();
      expect(find.byType(TabBar), findsOneWidget);   // the link opened Learn, where the work list is
      expect(find.byKey(const Key('next-up')), findsNothing);
    });

    testWidgets('a teacher, a tutor and a parent each see their own line, with the right singular and plural', (t) async {
      final day = DateTime.now();
      Future<void> check(Profile who, NextUp item, String text) async {
        final s = await makeState(user: who)..nextUp = FakeNextUp([item]);
        await boot(t, s);
        expect(find.text(text), findsOneWidget, reason: '${who.role}: $text');
      }
      await check(person('teacher'), NextUp(kind: 'mark', n: 7, due: day, link: '#my/academy/assignments'), '7 hand-ins to mark');
      await check(person('teacher'), NextUp(kind: 'mark', n: 1, due: day, link: '#my/academy/assignments'), '1 hand-in to mark');
      await check(person('teacher'), NextUp(kind: 'join', n: 1, due: day, link: '#my/school/people'), '1 person waiting to join your school');
      await check(person('teacher'), NextUp(kind: 'join', n: 4, due: day, link: '#my/school/people'), '4 people waiting to join your school');
      await check(person('tutor'), NextUp(kind: 'request', n: 2, due: day, link: '#my/tutors/requests'), '2 new requests');
      await check(person('tutor'), NextUp(kind: 'request', n: 1, due: day, link: '#my/tutors/requests'), '1 new request');
      await check(person('parent'), NextUp(kind: 'approve', n: 1, due: day, link: '#my/tutors/mine'), '1 request to approve');
      await check(person('parent'), NextUp(kind: 'approve', n: 3, due: day, link: '#my/tutors/mine'), '3 requests to approve');
      await check(person('parent'), NextUp(kind: 'absent', ref: 'k', title: 'Liya T.', due: day, link: '#my/family'), 'Liya T. absent today');
      await check(person('parent'), NextUp(kind: 'absent', ref: 'k', due: day, link: '#my/family'), 'Your child absent today');
    });

    testWidgets('nothing to do, a visitor, or a database that is not updated yet: no empty box, and the rest of Home is untouched', (t) async {
      await boot(t, await makeState(user: liya)..nextUp = FakeNextUp(const []));
      expect(find.byKey(const Key('next-up')), findsNothing);
      expect(find.text('Try a lab'), findsOneWidget);
      await boot(t, await makeState(user: liya)..nextUp = FakeNextUp(const [], fail: true));
      expect(find.byKey(const Key('next-up')), findsNothing);
      expect(find.text('Try a lab'), findsOneWidget);
      final v = await makeState()..nextUp = FakeNextUp([NextUp(kind: 'mark', n: 3, link: '#my/academy/assignments')]);
      await boot(t, v);
      expect(find.byKey(const Key('next-up')), findsNothing);
      expect((v.nextUp as FakeNextUp).asked, isEmpty);   // a visitor never asks the database
    });

    testWidgets('a different person signing in gets their own list, never the last person\'s', (t) async {
      final src = FakeNextUp([NextUp(kind: 'mark', n: 4, link: '#my/academy/assignments')]);
      final s = await makeState(user: person('teacher'))..nextUp = src;
      await boot(t, s);
      expect(find.text('4 hand-ins to mark'), findsOneWidget);
      src.items = [NextUp(kind: 'request', n: 2, link: '#my/tutors/requests')];
      s.user = person('tutor');
      s.notifyListeners();
      await t.pumpAndSettle();
      expect(find.text('4 hand-ins to mark'), findsNothing);
      expect(find.text('2 new requests'), findsOneWidget);
      expect(src.asked, ['teacher', 'tutor']);
      s.user = null;
      s.notifyListeners();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('next-up')), findsNothing);
    });

    testWidgets('it is in the reader\'s language, and says Sample when it is not the person\'s real list', (t) async {
      final s = await makeState(user: liya)..nextUp = FakeNextUp([NextUp(kind: 'mark', n: 2, link: '#my/academy/assignments')], demo: true);
      await s.setLang(Lang.am);
      await boot(t, s);
      expect(find.text('ቀጣይ ተግባሮች'), findsOneWidget);
      expect(find.text('2 ሥራዎች ለመመርመር'), findsOneWidget);
      expect(find.text('ናሙና'), findsOneWidget);
      await s.setLang(Lang.om);
      await t.pumpAndSettle();
      expect(find.text('Kan itti aanu'), findsOneWidget);
      expect(find.text('2 hojiiwwan sirreessuuf'), findsOneWidget);
    });

    testWidgets('an item whose link is not one of the website\'s own pages shows but does not open anything', (t) async {
      final s = await makeState(user: liya)..nextUp = FakeNextUp([NextUp(kind: 'handin', ref: 'x', title: 'Odd one', link: 'https://evil.example/steal')]);
      await boot(t, s);
      expect(find.text('Odd one'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
      await t.tap(find.text('Odd one'));
      await t.pumpAndSettle();
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('site:https://evil.example/steal'), findsNothing);
    });
  });

  /// The privacy card sits below the fold of the account page, which is built as it is scrolled.
  Future<void> onMe(WidgetTester t, String key) async {
    await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.descendant(of: find.byType(AccountTab), matching: find.byType(Scrollable)).first);
    await tapVisible(t, find.byKey(Key(key)));
  }

  group('privacy and deleting an account', () {
    Future<void> me(WidgetTester t, AppState s) async {
      await boot(t, s);
      await t.tap(find.text(s.t(s.user == null ? 'barSignIn' : 'barMe')).last);
      await t.pumpAndSettle();
    }

    testWidgets('a visitor can read the privacy page and is not offered to delete anything', (t) async {
      final s = await makeState();
      await me(t, s);
      await t.scrollUntilVisible(find.byKey(const Key('open-privacy')), 200, scrollable: find.descendant(of: find.byType(AccountTab), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('ask-delete')), findsNothing);
      expect(find.byKey(const Key('download-data')), findsNothing);
      await tapVisible(t, find.byKey(const Key('open-privacy')));
      expect(find.textContaining('#privacy'), findsOneWidget);
    });

    testWidgets('a signed-in person gets their data as a file from the phone\'s own sheet, and is told when there is no connection', (t) async {
      final out = FakeSharer(), s = await makeState(user: liya)..tools = FakeTools()..sharer = out;
      await me(t, s);
      await onMe(t, 'download-data');
      expect(out.texts.single.$1, 'supademy-demo.liya.json');
      expect(out.texts.single.$2, contains('demo.liya'));
      expect(out.texts.single.$3, isNotNull);   // where the sheet opens on an iPad
      expect(find.textContaining('site:'), findsNothing);
      s.tools = FakeTools(failSend: true);
      await onMe(t, 'download-data');
      expect(out.texts, hasLength(1));
      expect(find.textContaining('No connection'), findsOneWidget);
    });

    testWidgets('asking says what will happen first; Cancel sends nothing; a sent request can be taken back', (t) async {
      final tools = FakeTools();
      final s = await makeState(user: liya)..tools = tools;
      await me(t, s);
      await onMe(t, 'ask-delete');
      expect(find.text(s.t('deleteWarn')), findsOneWidget);
      await t.tap(find.text(s.t('cancel')));
      await t.pumpAndSettle();
      expect(tools.notes, isEmpty);
      await tapVisible(t, find.byKey(const Key('ask-delete')));
      await t.enterText(find.byKey(const Key('delete-note')), '  we are moving  ');
      await t.tap(find.byKey(const Key('delete-send')));
      await t.pumpAndSettle();
      expect(tools.notes, ['we are moving']);
      expect(find.byKey(const Key('delete-asked')), findsOneWidget);
      expect(find.byKey(const Key('ask-delete')), findsNothing);
      await tapVisible(t, find.byKey(const Key('keep-account')));
      expect(tools.askedAt, isNull);
      expect(find.byKey(const Key('ask-delete')), findsOneWidget);
    });

    testWidgets('when it cannot be sent, the app says so and nothing changes', (t) async {
      final tools = FakeTools(failSend: true);
      final s = await makeState(user: liya)..tools = tools;
      await me(t, s);
      await onMe(t, 'ask-delete');
      await t.tap(find.byKey(const Key('delete-send')));
      await t.pumpAndSettle();
      expect(find.text(s.t('deleteFailed')), findsOneWidget);
      expect(find.byKey(const Key('ask-delete')), findsOneWidget);
    });
  });

  group('switching children and accounts', () {
    const tigist = Profile(id: 'p1', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');

    testWidgets('a parent with two children switches between them on the child page, and the other child\'s details replace the first', (t) async {
      final st = await makeState();
      st.user = tigist;
      await boot(t, st);
      await t.tap(find.text('Family').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Liya Tesfaye'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('child-switch-k1')), findsOneWidget);
      expect(find.byKey(const Key('child-switch-k2')), findsOneWidget);
      expect(find.text('Sick'), findsOneWidget);           // Liya's own absence note
      await tapVisible(t, find.byKey(const Key('child-switch-k2')));
      expect(find.text('Sick'), findsNothing);
      expect(find.text('Bus was late'), findsOneWidget);   // Yared's own note
    });

    testWidgets('one child means no switcher', (t) async {
      final st = await makeState();
      st.user = tigist;
      await boot(t, st, family: OneChild());
      await t.tap(find.text('Family').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Liya Tesfaye'));
      await t.pumpAndSettle();
      expect(find.byType(ChildPage), findsOneWidget);
      expect(find.byKey(const Key('child-switch-k1')), findsNothing);
      expect(find.byKey(const Key('child-switch-k2')), findsNothing);
    });

    testWidgets('an account is remembered by username only after it signs in, newest first and at most five', (t) async {
      final st = await makeState();
      for (final n in ['a', 'b', 'c', 'd', 'e', 'f']) {
        await st.signIn('demo.$n', 'demo1234');
      }
      expect(st.linked.length, AppState.maxLinked);
      expect(st.linked.first.username, 'demo.f');
      expect(st.linked.any((a) => a.username == 'demo.a'), isFalse);
      final raw = (await SharedPreferences.getInstance()).getStringList('linked')!.join();
      expect(raw.contains('demo1234'), isFalse);            // never a password
      expect(raw.toLowerCase().contains('token'), isFalse);
      await st.signIn('demo.c', 'demo1234');                 // signing in again moves it to the front, with no copy
      expect(st.linked.first.username, 'demo.c');
      expect(st.linked.where((a) => a.username == 'demo.c').length, 1);
    });

    testWidgets('Switch signs out and fills the username in; Remove forgets the account; nothing signs in by itself', (t) async {
      final st = await makeState();
      await st.signIn('demo.one', 'demo1234');
      await st.signIn('demo.two', 'demo1234');
      await boot(t, st);
      await t.tap(find.text('Me').last);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('linked-accounts')), findsOneWidget);
      expect(find.byKey(const Key('switch-demo.two')), findsNothing);       // the account in use is not offered
      await tapVisible(t, find.byKey(const Key('forget-demo.one')));
      expect(st.linked.any((a) => a.username == 'demo.one'), isFalse);
      await st.signIn('demo.one', 'demo1234');
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('switch-demo.two')));
      expect(st.user, isNull);                                              // signed out, not signed in as the other account
      await t.pumpAndSettle();
      expect(find.byKey(const Key('signInError')), findsNothing);
      expect(find.widgetWithText(TextField, 'demo.two'), findsOneWidget);
    });

    testWidgets('Add another account opens an empty sign-in form that lists the accounts on this phone', (t) async {
      final st = await makeState();
      await st.signIn('demo.one', 'demo1234');
      await boot(t, st);
      await t.tap(find.text('Me').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('add-account')));
      expect(st.user, isNull);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('recent-demo.one')), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('recent-demo.one')));
      expect(find.widgetWithText(TextField, 'demo.one'), findsOneWidget);
    });

    test('a damaged or oversized saved entry is dropped, and a long name is cut', () {
      expect(LinkedAccount.tryParse('not json'), isNull);
      expect(LinkedAccount.tryParse('[1,2]'), isNull);
      expect(LinkedAccount.tryParse('{"u":"","n":"x"}'), isNull);
      expect(LinkedAccount.tryParse('{"u":"${'a' * 81}"}'), isNull);
      expect(LinkedAccount.tryParse('{"u":"bad\\nname"}'), isNull);
      final ok = LinkedAccount.tryParse('{"u":"demo.x","n":"${'N' * 200}","r":"${'r' * 50}"}')!;
      expect(ok.name.length, 80);
      expect(ok.role, '');
      expect(LinkedAccount.tryParse(const LinkedAccount(username: 'demo.y', name: 'Yared', role: 'student').toStored())!.initial, 'Y');
      expect(const LinkedAccount(username: 'demo.z').label, 'demo.z');
    });

    test('the new phrases are in all three languages', () {
      for (final k in ['accountsHere', 'thisAccount', 'switchTo', 'addAccount', 'forgetAccount', 'accountsNote', 'enterPasswordFor', 'forgotten', 'switchChild']) {
        expect(hasAllLanguages(k), isTrue, reason: 'missing a language for $k');
      }
    });
  });

  group('search', () {
    const tutorHit = SearchHit(kind: 'tutor', ref: 'meseret', title: 'Meseret Alemu', detail: 'Algebra', link: '#tutor/meseret');
    const bookHit = SearchHit(kind: 'book', ref: 'b1', title: 'Algebra textbook', detail: 'textbook · maths', link: '#library');
    const oddHit = SearchHit(kind: 'club', ref: 'x', title: 'Algebra odd club', link: 'https://evil.example/steal');

    Future<FakeSearch> openSearch(WidgetTester t, {List<SearchHit> hits = const [tutorHit, bookHit, oddHit], bool fail = false, bool demo = false}) async {
      final st = await makeState(user: liya);
      final f = FakeSearch(hits, fail: fail, demo: demo);
      st.search = f;
      await boot(t, st);
      await t.tap(find.byKey(const Key('open-search')));
      await t.pumpAndSettle();
      return f;
    }

    Future<void> typeQuery(WidgetTester t, String q) async {
      await t.enterText(find.byKey(const Key('search-field')), q);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
    }

    testWidgets('the top bar has a search button; the page starts with a prompt and the six kinds', (t) async {
      await openSearch(t);
      expect(find.byKey(const Key('search-prompt')), findsOneWidget);
      for (final k in ['all', ...searchKinds]) { expect(find.byKey(Key('sk-$k')), findsOneWidget); }
      expect(find.byKey(const Key('search-sample')), findsNothing);   // real data: no "sample" label
    });

    testWidgets('one letter asks for more and sends nothing; a word waits a moment, then shows the results', (t) async {
      final f = await openSearch(t);
      await typeQuery(t, 'a');
      expect(find.byKey(const Key('search-short')), findsOneWidget);
      expect(f.asked, isEmpty);
      await typeQuery(t, '  algebra   ');
      expect(f.asked, ['algebra']);                          // trimmed, one question only
      expect(find.text('Meseret Alemu'), findsOneWidget);
      expect(find.text('Algebra textbook'), findsOneWidget);
      expect(find.text('Tutors · Algebra'), findsOneWidget);
      expect(find.text('Books · textbook · maths'), findsOneWidget);
    });

    testWidgets('typing fast asks once, after the last key', (t) async {
      final f = await openSearch(t);
      await t.enterText(find.byKey(const Key('search-field')), 'al');
      await t.pump(const Duration(milliseconds: 100));
      await t.enterText(find.byKey(const Key('search-field')), 'alg');
      await t.pump(const Duration(milliseconds: 100));
      await t.enterText(find.byKey(const Key('search-field')), 'alge');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(f.asked, ['alge']);
    });

    testWidgets('the keyboard search key asks at once, and not a second time after the usual wait', (t) async {
      final f = await openSearch(t);
      await t.enterText(find.byKey(const Key('search-field')), 'algebra');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump();
      expect(f.asked, ['algebra']);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(f.asked, ['algebra']);
    });

    test('every competition in the sample search is one the sample list has', () async {
      final ids = {for (final c in await DemoCompete().list()) c.id};
      for (final h in (await DemoSearch().search('Supademy')).where((h) => h.kind == 'competition')) {
        expect(ids, contains(h.link.split('/').last), reason: h.title);
      }
    });

    testWidgets('a kind chip searches only that kind, and All goes back to every kind', (t) async {
      final f = await openSearch(t);
      await typeQuery(t, 'algebra');
      await tapVisible(t, find.byKey(const Key('sk-book')));
      expect(f.kinds.last, 'book');
      expect(find.text('Algebra textbook'), findsOneWidget);
      expect(find.text('Meseret Alemu'), findsNothing);
      await tapVisible(t, find.byKey(const Key('sk-all')));
      expect(f.kinds.last, isNull);
      expect(find.text('Meseret Alemu'), findsOneWidget);
    });

    testWidgets('nothing found, and a failed search with a Try again that works', (t) async {
      final f = await openSearch(t);
      await typeQuery(t, 'zzzz');
      expect(find.byKey(const Key('search-none')), findsOneWidget);
      f.fail = true;
      await typeQuery(t, 'algebra');
      expect(find.byKey(const Key('search-fail')), findsOneWidget);
      f.fail = false;
      await tapVisible(t, find.text('Try again'));
      expect(find.text('Meseret Alemu'), findsOneWidget);
    });

    testWidgets('a slow answer to an older question never replaces the newest one', (t) async {
      final f = await openSearch(t);
      f.waits['alg'] = Completer<List<SearchHit>>();
      f.waits['algeb'] = Completer<List<SearchHit>>();
      await t.enterText(find.byKey(const Key('search-field')), 'alg');
      await t.pump(const Duration(milliseconds: 400));
      await t.enterText(find.byKey(const Key('search-field')), 'algeb');
      await t.pump(const Duration(milliseconds: 400));
      f.waits['algeb']!.complete(const [bookHit]);
      await t.pumpAndSettle();
      f.waits['alg']!.complete(const [tutorHit]);   // the older answer arrives last
      await t.pumpAndSettle();
      expect(find.text('Algebra textbook'), findsOneWidget);
      expect(find.text('Meseret Alemu'), findsNothing);
    });

    testWidgets('a result opens its page and closes the search; one whose link is not the website\'s own opens nothing', (t) async {
      await openSearch(t);
      await typeQuery(t, 'algebra');
      await tapVisible(t, find.byKey(const Key('hit-club-x')));
      expect(find.byKey(const Key('search-field')), findsOneWidget);          // still on the search page
      expect(find.textContaining('evil.example'), findsNothing);
      await tapVisible(t, find.byKey(const Key('hit-tutor-meseret')));
      expect(find.byKey(const Key('search-field')), findsNothing);            // the search closed
      expect(find.byType(TutorPage), findsOneWidget);                         // the tutor's own screen in the app
    });

    testWidgets('a book result opens the app\'s own Books tab', (t) async {
      await openSearch(t);
      await typeQuery(t, 'algebra');
      await tapVisible(t, find.byKey(const Key('hit-book-b1')));
      expect(find.byKey(const Key('search-field')), findsNothing);
      expect(find.text('Books'), findsWidgets);
    });

    testWidgets('clearing the box goes back to the prompt', (t) async {
      await openSearch(t);
      await typeQuery(t, 'algebra');
      await tapVisible(t, find.byKey(const Key('search-clear')));
      expect(find.byKey(const Key('search-prompt')), findsOneWidget);
    });

    testWidgets('not connected, the samples are labelled and the real list stays out of it', (t) async {
      final st = await makeState(user: liya);
      await boot(t, st);                       // the default source is the sample one
      await t.tap(find.byKey(const Key('open-search')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('search-sample')), findsOneWidget);
      await typeQuery(t, 'physics');
      expect(find.text('Physics Student Textbook Grade 9'), findsOneWidget);
      expect(find.text('Demo Supademy Schools Cup 2026'), findsOneWidget);
    });

    test('a query is cleaned to single spaces and must be 2 to 60 characters', () {
      expect(cleanQuery('  a   b  '), 'a b');
      expect(searchable('a'), isFalse);
      expect(searchable('ab'), isTrue);
      expect(searchable('a' * 60), isTrue);
      expect(searchable('a' * 61), isFalse);
      expect(searchable(cleanQuery('   ')), isFalse);
    });

    test('a row from the database reads, a missing rank is 2, and only the website\'s own links open', () {
      final h = SearchHit.fromJson({'kind': 'tutor', 'ref': 'x', 'title': 'T', 'detail': 'D', 'link': '#tutor/x'});
      expect(h.rank, 2);
      expect(h.hasLink, isTrue);
      expect(SearchHit.fromJson({'kind': 'club', 'link': 'javascript:alert(1)'}).hasLink, isFalse);
      expect(SearchHit.fromJson({'kind': 'club', 'link': '//evil.example'}).hasLink, isFalse);
      expect(SearchHit.fromJson({}).title, '');
    });

    test('the sample source filters by kind and words, and asks nobody for a short query', () async {
      final d = DemoSearch();
      expect(await d.search('x'), isEmpty);
      expect((await d.search('physics')).map((h) => h.kind).toSet(), {'book', 'competition'}.intersection({'book', 'competition'}));
      expect((await d.search('physics', kind: 'book')).every((h) => h.kind == 'book'), isTrue);
      expect(await d.search('zzzzzz'), isEmpty);
      expect(d.isDemo, isTrue);
    });

    test('the search phrases are in all three languages', () {
      for (final k in ['searchPrompt', 'searchNone', 'searchShort', 'searchFail', 'searchSample', 'sk_all', for (final x in searchKinds) 'sk_$x']) {
        expect(hasAllLanguages(k), isTrue, reason: 'missing a language for $k');
      }
    });
  });

  group('sharing', () {
    test('only pages anybody can open get a link, always on the website\'s own address', () {
      String? u(String? p) => shareUrlFor(p);
      const site = 'https://supademy.com/';
      // a tutor, a course, a competition and a school have a preview card, so the chat shows a title and a picture
      expect(u('$site#tutor/meseret'), 'https://supademy.com/t/meseret');
      expect(u('$site#tutor-course/7ec00000-0000-4000-8000-000000000001'), 'https://supademy.com/k/7ec00000-0000-4000-8000-000000000001');
      expect(u('$site#competition/demo-cup-2026'), 'https://supademy.com/c/demo-cup-2026');
      expect(u('$site#s/tana-demo'), 'https://supademy.com/s/tana-demo');
      expect(u('$site#s/tana-demo/about'), 'https://supademy.com/#s/tana-demo/about');
      for (final p in ['tutors', 'schools', 'competitions', 'competitions/past', 'library', 'books']) { expect(u('$site#$p'), 'https://supademy.com/#$p', reason: p); }
      expect(u('$site#tutor/meseret?utm=1&x=2'), 'https://supademy.com/t/meseret');   // a query is dropped
      // a person's own pages, a competition they play, and everything else: no link
      for (final p in ['my/tutors/requests', 'my/family', 'dashboard', 'login', 'competition/demo-cup-2026/play', 'competition/demo-cup-2026/enter', 'competition/x', 'tutor/', 'tutor/a', 'assignment-3', 'lectures/2026-01-05', '']) {
        expect(u('$site#$p'), isNull, reason: p);
      }
      // another site, another scheme, a port, a login in the address, rubbish
      expect(u('https://evil.example/#tutor/meseret'), isNull);
      expect(u('http://supademy.com/#tutor/meseret'), isNull);
      expect(u('https://supademy.com:8443/#tutor/meseret'), isNull);
      expect(u('https://user@supademy.com/#tutor/meseret'), isNull);
      expect(u('not a url'), isNull);
      expect(u(null), isNull);
      expect(shareUrlFor('https://askolar.example.org/#tutor/x1', siteUrl: 'https://askolar.example.org/'), 'https://askolar.example.org/t/x1');
      expect(shareUrlForCompetition('demo-cup-2026'), 'https://supademy.com/c/demo-cup-2026');
      expect(shareUrlForCompetition('../x'), isNull);
      expect(shareUrlForCompetition('a b'), isNull);
      // a certificate has a public checking page; a code that is not a code gets no link
      expect(shareUrlForCertificate('BRS-PHYS-1-7C1D2E'), 'https://supademy.com/v/BRS-PHYS-1-7C1D2E');
      for (final bad in ['', 'x', 'a b c d e f', 'BRS/../x', 'BRS-1?x=1']) { expect(shareUrlForCertificate(bad), isNull, reason: bad); }
    });

    testWidgets('a public website page has a Share button that hands the phone\'s share sheet the page\'s address; a private page has none', (t) async {
      tall(t);
      final st = await makeState();
      final sharer = FakeSharer();
      st.sharer = sharer;
      await boot(t, st);                                   // a visitor: Tutors is the public list
      await t.tap(find.text('Tutors').last);
      await t.pumpAndSettle();
      expect(find.byType(TutorsTab), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('share-page')));
      expect(sharer.shared, ['Tutors\nhttps://supademy.com/#tutors']);
      final teacher = await makeState(user: person('teacher'))..sharer = sharer;
      await boot(t, teacher);                             // without a school, a teacher's School place is the public list, a screen of the app
      await t.tap(find.text('School').last);
      await t.pumpAndSettle();
      expect(find.byType(SchoolsPage), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('share-page')));
      expect(sharer.shared.last, 'School\nhttps://supademy.com/#schools');
      await boot(t, await makeState(user: person('tutor')));   // a tutor's Requests place is private
      await t.tap(find.text('Requests').last);
      await t.pumpAndSettle();
      expect(find.byType(TutorInboxTab), findsOneWidget);
      expect(find.byKey(const Key('share-page')), findsNothing);
    });

    testWidgets('a share sheet that cannot open says so', (t) async {
      final st = await makeState();
      st.sharer = FakeSharer(fail: true);
      await boot(t, st);
      await t.tap(find.text('Tutors').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('share-page')));
      expect(find.text('Could not open the share sheet.'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a competition shares its page on the website', (t) async {
      tall(t);
      final st = await makeState();
      final sharer = FakeSharer();
      st.sharer = sharer;
      await boot(t, st);
      await t.tap(find.text('Compete').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Demo Supademy Schools Cup 2026'));
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('share-competition')));
      expect(sharer.shared, ['Demo Supademy Schools Cup 2026\nhttps://supademy.com/c/demo-cup-2026']);
    });

    testWidgets('a new team shows its members and the code to send; a certificate shares its checking page', (t) async {
      tall(t);
      final st = await makeState();
      final sharer = FakeSharer();
      st.sharer = sharer;
      await boot(t, st);
      await t.tap(find.text('Compete').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Demo Physics Lab Round'));
      await t.pumpAndSettle();
      await t.tap(find.text('Make a team').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('side-self')));   // first: for myself, my school or a club
      await t.enterText(find.byType(TextField), 'Swing Set');
      await t.tap(find.text('Make a team').last);
      await t.pumpAndSettle();
      final box = find.byKey(const Key('team-box'));
      expect(box, findsOneWidget);
      expect(find.descendant(of: box, matching: find.textContaining('Swing Set')), findsOneWidget);
      expect(find.descendant(of: box, matching: find.textContaining('TEAM42')), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('invite-team')));
      expect(sharer.shared.single, allOf(contains('Swing Set'), contains('Demo Physics Lab Round'), contains('TEAM42')));
      Navigator.pop(t.element(box));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Mine'));
      await t.tap(find.text('Mine'));
      await t.pumpAndSettle();
      expect(find.text('My certificates'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('share-cert-BRS-PHYS-1-7C1D2E')), 200, scrollable: find.byType(Scrollable).last);
      await tapVisible(t, find.byKey(const Key('share-cert-BRS-PHYS-1-7C1D2E')));
      expect(sharer.shared.last, endsWith('https://supademy.com/v/BRS-PHYS-1-7C1D2E'));
    });

    test('a shared card link opens the same place in the app', () {
      final r = realRoutes();
      const site = 'https://supademy.com';
      expect(r.normalize('$site/c/demo-cup-2026'), 'competition/demo-cup-2026');
      expect(r.normalize('$site/t/meseret'), 'tutor/meseret');
      expect(r.normalize('$site/s/tana-demo'), 's/tana-demo');
      expect(r.normalize('$site/k/7ec00000-0000-4000-8000-000000000001'), 'tutor-course/7ec00000-0000-4000-8000-000000000001');
      expect(r.normalize('$site/v/BRS-PHYS-1-7C1D2E'), 'verify-BRS-PHYS-1-7C1D2E');
      expect(r.resolve('$site/t/meseret')?.route, 'tutor/meseret');
      // another site's card is not ours, and a path that is not a card goes to the front page
      expect(r.normalize('https://evil.example/t/meseret'), isNull);
      expect(r.normalize('$site/x/meseret'), 'home');
      // the addresses the website shows in place of #
      expect(r.normalize('$site/app/my/school/timetable'), 'my/school/timetable');
      expect(r.normalize('$site/app/verify-AbC-1?x=1'), 'verify-AbC-1');
      expect(r.normalize('$site/labs/ohms-law/'), 'ohms-law');
      expect(r.normalize('$site/labs/maths/'), 'labs');
      expect(r.normalize('$site/learn/'), 'learn');
      expect(r.normalize('$site/app/learn'), 'learn');
      expect(r.normalize('$site/labs/physics/'), 'labs');
      expect(r.normalize('$site/compete/123e4567-e89b-12d3-a456-426614174000'), 'competition/123e4567-e89b-12d3-a456-426614174000');
      expect(r.normalize('$site/labs/maths/'), 'labs');
      expect(r.normalize('$site/labs/'), 'labs');
      expect(r.normalize('$site/compete/'), 'competitions');
      expect(r.normalize('$site/tana-demo'), 's/tana-demo');
      for (final p in ['', '/', '/app/', '/parents/', '/index.html', '/app/x%3Cb%3E']) { expect(r.normalize('$site$p') ?? 'home', 'home', reason: p); }
      expect(r.normalize('https://evil.example/app/my/school'), isNull);
      expect(r.normalize('$site/t/meseret/extra'), 'home');
    });

    test('the share phrases are in all three languages', () {
      for (final k in ['shareLabel', 'shareNone', 'shareFailed']) { expect(hasAllLanguages(k), isTrue, reason: 'missing a language for $k'); }
    });
  });

  group('a parent\'s School place', () {
    const tigist = Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');

    testWidgets('shows the children\'s school, its notices and what is coming up, in the app', (t) async {
      final st = await makeState();
      st.user = tigist;
      await boot(t, st);
      await t.tap(find.text('School').last);
      await t.pumpAndSettle();
      expect(find.textContaining('site:'), findsNothing);   // the app's own screen
      expect(find.text('Tana Demo Secondary School'), findsOneWidget);
      expect(find.text('Liya, Yared'), findsOneWidget);
      expect(find.text('Semester 1 courses are open'), findsOneWidget);
      expect((t.widget<SchoolTab>(find.byType(SchoolTab)).demo as DemoFamily).seen, contains('sn1'));   // counted for the school
      await t.scrollUntilVisible(find.text('Science fair'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('Science fair'), findsOneWidget);
    });

    testWidgets('a school notice opens the School place', (t) async {
      final st = await makeState();
      st.user = tigist;
      await boot(t, st);
      await t.tap(find.byTooltip('Notifications'));
      await t.pumpAndSettle();
      await t.tap(find.text('New notice from Tana Demo Secondary School'));
      await t.pumpAndSettle();
      expect(find.byType(SchoolTab), findsOneWidget);
      expect(find.text('Semester 1 courses are open'), findsOneWidget);
    });

    testWidgets('while the database cannot answer yet, the screen offers the website page instead', (t) async {
      final st = await makeState();
      st.user = tigist;
      await boot(t, st, family: NoSchoolYet());
      await t.tap(find.text('School').last);
      await t.pumpAndSettle();
      expect(find.text('School notices open on the website for now.'), findsOneWidget);
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      expect(find.textContaining('/#my/family'), findsOneWidget);
    });
  });

  group('find a tutor', () {
    const tigist = Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');

    Future<void> openTutors(WidgetTester t) async {
      await t.tap(find.text('Tutors').last);
      await t.pumpAndSettle();
    }

    /// Scrolls the request form until the widget is built and visible, then taps it.
    Future<void> tapInForm(WidgetTester t, Key key) async {
      await t.scrollUntilVisible(find.byKey(key), 120, scrollable: find.descendant(of: find.byType(AskSheet), matching: find.byType(Scrollable)).first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(key));
      await t.pumpAndSettle();
    }

    testWidgets('a visitor reads the list, narrows it, and opens one tutor, who asks them to sign in', (t) async {
      tall(t);
      await boot(t, await makeState());
      await openTutors(t);
      expect(find.textContaining('site:'), findsNothing);   // the app's own screen
      expect(find.text('Mekdes Alemu'), findsOneWidget);
      expect(find.text('Dawit Tesfaye'), findsOneWidget);
      expect(find.byKey(const Key('my-requests')), findsNothing);
      await t.enterText(find.byKey(const Key('tutor-search')), 'chem');
      await t.pumpAndSettle();
      expect(find.text('Mekdes Alemu'), findsNothing);
      expect(find.text('Dawit Tesfaye'), findsOneWidget);
      await t.enterText(find.byKey(const Key('tutor-search')), '');
      await t.pumpAndSettle();
      await tapVisible(t, find.widgetWithText(ChoiceChip, 'In person'));
      expect(find.text('Dawit Tesfaye'), findsNothing);   // online only
      await tapVisible(t, find.text('Mekdes Alemu'));
      expect(find.byType(TutorPage), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
      expect(find.text('Sign in to ask'), findsOneWidget);
    });

    testWidgets('a student asks for sessions: the rules first, then it waits for a parent and says so', (t) async {
      await boot(t, await makeState(user: liya));
      await openTutors(t);
      await scrollTo(t, TutorsTab, find.text('Dawit Tesfaye'));
      await tapVisible(t, find.text('Dawit Tesfaye'));
      await t.tap(find.byKey(const Key('ask-tutor')));
      await t.pumpAndSettle();
      await tapInForm(t, const Key('ask-send'));
      expect(find.text('Read and accept the safety rules first'), findsOneWidget);
      await tapInForm(t, const Key('ask-agree'));
      await tapInForm(t, const Key('ask-send'));
      expect(find.byType(RequestsPage), findsOneWidget);
      expect(find.text('Sent to your parent. The tutor sees it after they say yes.'), findsOneWidget);
      expect(find.text('Waiting for a parent'), findsOneWidget);
      expect(find.text('Your parent needs to say yes first. The tutor sees nothing until then.'), findsOneWidget);
      expect(find.text('Link a parent'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a parent sees what waits for a yes, says yes, and the number on the bar goes', (t) async {
      await boot(t, await makeState(user: tigist));
      expect(barTip('Tutors, 1 waiting'), findsOneWidget);
      await openTutors(t);
      expect(find.text('1 request to approve'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('approve-card')));
      expect(find.text('The tutor sees nothing until you say yes.'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('yes-demo-ask-1')));
      expect(find.text('Sent to the tutor'), findsOneWidget);
      expect(find.byKey(const Key('yes-demo-ask-1')), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('approve-card')), findsNothing);
      expect(barTip('Tutors, 1 waiting'), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('an accepted request has its conversation; a message sent appears in it', (t) async {
      await boot(t, await makeState(user: tigist));
      await openTutors(t);
      await tapVisible(t, find.byKey(const Key('my-requests')));
      await scrollTo(t, RequestsPage, find.byKey(const Key('talk-demo-ask-0')));
      await tapVisible(t, find.byKey(const Key('talk-demo-ask-0')));
      expect(find.text('Hello! Which chapter is Liya working on?'), findsOneWidget);
      await t.enterText(find.byKey(const Key('message-box')), 'Chapter 4, please.');
      await t.tap(find.byKey(const Key('message-send')));
      await t.pumpAndSettle();
      expect(find.text('Chapter 4, please.'), findsOneWidget);
    });

    testWidgets('sessions that are over can be reviewed once, with stars and a few words', (t) async {
      final src = _FinishedTutors();
      await boot(t, await makeState(user: tigist), tutors: src);
      await openTutors(t);
      await tapVisible(t, find.byKey(const Key('my-requests')));
      final door = find.byKey(const Key('review-demo-ask-0'));
      await scrollTo(t, RequestsPage, door);
      await tapVisible(t, door);
      expect(find.text('How were the sessions with Dawit Tesfaye?'), findsOneWidget);
      expect(find.textContaining('site:'), findsNothing);
      await tapVisible(t, find.byKey(const Key('review-send')));
      expect(find.byKey(const Key('review-error')), findsOneWidget);   // no stars yet
      expect(src.sent, isEmpty);
      await t.tap(find.byKey(const Key('star-4')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('review-error')), findsNothing);
      await t.enterText(find.byKey(const Key('review-words')), 'Explained every step.');
      await tapVisible(t, find.byKey(const Key('review-send')));
      expect(src.sent, [('demo-ask-0', 4, 'Explained every step.')]);
      expect(door, findsNothing);   // one review for one request
      expect(find.text('Reviewed'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a student waiting for a parent gets the code that links one, in the app', (t) async {
      final src = DemoTutors();
      await src.ask(liya, const RequestDraft(tutorId: 't1', subject: 'Physics', mode: 'online', agree: true));
      await boot(t, await makeState(user: liya), tutors: src);
      await openTutors(t);
      await tapVisible(t, find.byKey(const Key('my-requests')));
      final door = find.text('Link a parent');
      await scrollTo(t, RequestsPage, door);
      await tapVisible(t, door);
      await t.tap(find.text('Make a code'));   // asked first, because a new code ends the old one
      await t.pumpAndSettle();
      expect(find.byKey(const Key('family-share')), findsOneWidget);
      expect(find.textContaining('site:'), findsNothing);
    });

    testWidgets('making an account is a screen of the app, from the sign-in card, a school and a link', (t) async {
      final c = StreamController<Uri>.broadcast();
      addTearDown(c.close);
      await boot(t, await makeState(), links: c.stream);
      await t.tap(find.text('Sign in').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('sign-up')));
      expect(find.byType(SignUpPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      c.add(Uri.parse('https://supademy.com/#signup-tutor'));
      await t.pumpAndSettle();
      expect(t.widget<SignUpPage>(find.byType(SignUpPage)).kind, 'tutor');
      await t.pageBack();
      await t.pumpAndSettle();
      c.add(Uri.parse('https://supademy.com/#schools'));
      await t.pumpAndSettle();
      await scrollTo(t, SchoolsPage, find.text('Bring your school'));
      await tapVisible(t, find.text('Bring your school'));
      expect(t.widget<SignUpPage>(find.byType(SignUpPage)).kind, 'school');
      expect(find.textContaining('site:'), findsNothing);
      // somebody who is signed in has an account: the same link goes to it
      await boot(t, await makeState(user: liya), links: c.stream);
      c.add(Uri.parse('https://supademy.com/#signup'));
      await t.pumpAndSettle();
      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byKey(const Key('open-notify-settings'), skipOffstage: false), findsOneWidget);
    });

    testWidgets('links open the right screen: a parent\'s requests, one tutor, and a teacher gets the website page', (t) async {
      final c = StreamController<Uri>.broadcast();
      addTearDown(c.close);
      await boot(t, await makeState(user: tigist), links: c.stream);
      c.add(Uri.parse('askolar://my/tutors/mine'));
      await t.pumpAndSettle();
      expect(find.byType(RequestsPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      c.add(Uri.parse('https://supademy.com/#tutor/dawit.t'));
      await t.pumpAndSettle();
      expect(find.byType(TutorPage), findsOneWidget);
      expect(find.text('Ask for sessions'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      c.add(Uri.parse('https://supademy.com/#tutor/someone-gone'));
      await t.pumpAndSettle();
      expect(find.text('This tutor is not listed now.'), findsOneWidget);
      await boot(t, await makeState(user: person('teacher')), links: c.stream);
      c.add(Uri.parse('https://supademy.com/#tutors'));
      await t.pumpAndSettle();
      expect(find.byType(TutorsTab), findsOneWidget);   // the same list, as a page of its own
    });

    testWidgets('a tutor answers a new request with a note, and the number on the bar goes', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      expect(barTip('Requests, 2 waiting'), findsOneWidget);   // one to this tutor, one to every tutor
      await t.tap(find.text('Requests').last);
      await t.pumpAndSettle();
      await scrollTo(t, TutorInboxTab, find.byKey(const Key('accept-demo-in-1')));
      expect(find.byKey(const Key('incoming-demo-in-2')), findsNothing);   // under Active
      await t.enterText(find.byKey(const Key('note-demo-in-1')), 'Saturday at 10.');
      await tapVisible(t, find.byKey(const Key('accept-demo-in-1')));
      expect(find.text('Accepted. The family is told.'), findsOneWidget);
      expect(find.byKey(const Key('incoming-demo-in-1')), findsNothing);
      expect(find.byKey(const Key('take-demo-call-1')), findsOneWidget);
      expect(barTip('Requests, 1 waiting'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('inbox-accepted')));
      expect(find.byKey(const Key('incoming-demo-in-1')), findsOneWidget);
      expect(find.text('Your note: Saturday at 10.', findRichText: true), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a tutor finishes sessions after being asked to confirm; messages open from the Messages place', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      await t.tap(find.text('Messages').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('chat-demo-in-2')));
      expect(find.text('Good morning. Can we practise past papers?'), findsOneWidget);
      expect(find.text('Liya T.'), findsWidgets);   // the other person's name in the bar
      await t.enterText(find.byKey(const Key('message-box')), 'Yes, this Saturday.');
      await t.tap(find.byKey(const Key('message-send')));
      await t.pumpAndSettle();
      expect(find.text('Yes, this Saturday.'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Requests').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('inbox-accepted')));
      await tapVisible(t, find.byKey(const Key('finish-demo-in-2')));
      expect(find.text('Mark these sessions as finished? The family can then write a review.'), findsOneWidget);
      await t.tap(find.byKey(const Key('sure-yes')));
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('inbox-closed')));
      expect(find.byKey(const Key('incoming-demo-in-2')), findsOneWidget);
    });

    testWidgets('a tutor\'s Schedule has their sessions: one to confirm and one coming, and both can be changed', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      await t.tap(find.text('Schedule').last);
      await t.pumpAndSettle();
      expect(find.text('Did these happen?'), findsOneWidget);
      expect(find.byKey(const Key('session-card-demo-se-2')), findsOneWidget);
      expect(find.byKey(const Key('session-card-demo-se-0')), findsNothing);   // the parent's own, with another tutor
      expect(find.byKey(const Key('done-demo-se-1')), findsNothing);   // not started yet
      await tapVisible(t, find.byKey(const Key('done-demo-se-2')));
      expect(find.text('Marked as done.'), findsOneWidget);
      expect(find.text('Did these happen?'), findsNothing);
      await tapVisible(t, find.byKey(const Key('drop-demo-se-1')));
      expect(find.text('Cancel this session? The other side is told.'), findsOneWidget);
      await t.tap(find.byKey(const Key('sure-yes')));
      await t.pumpAndSettle();
      expect(find.text('The session is cancelled.'), findsOneWidget);
      expect(find.byKey(const Key('drop-demo-se-1')), findsNothing);
      await tapVisible(t, find.byKey(const Key('earlier-sessions')));
      expect(find.byKey(const Key('session-card-demo-se-2'), skipOffstage: false), findsOneWidget);   // still waiting for an answer on its fee
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a tutor sets a session, filled in like the last one; the same time twice is refused', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      await t.tap(find.text('Schedule').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('set-session')));
      expect(find.widgetWithText(TextField, '300'), findsOneWidget);   // the fee of the last one
      expect(find.text('The family pays you directly and you confirm it here. Supademy holds no money.'), findsOneWidget);   // said to the tutor, not to a family
      await tapVisible(t, find.byKey(const Key('session-save')));
      expect(find.text('The session is set and the family is told.'), findsOneWidget);
      expect(find.byKey(const Key('session-card-demo-se-new-2'), skipOffstage: false), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      await tapVisible(t, find.byKey(const Key('set-session')));
      await tapVisible(t, find.byKey(const Key('session-save')));
      expect(find.text('You already have a session at that time'), findsOneWidget);
    });

    testWidgets('a fee that is not a number is refused before anything is sent', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      await t.tap(find.text('Requests').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const Key('inbox-accepted')));
      await tapVisible(t, find.byKey(const Key('session-demo-in-2')));
      await t.enterText(find.byKey(const Key('session-fee')), 'two hundred');
      await tapVisible(t, find.byKey(const Key('session-save')));
      expect(find.text('Write the fee as a number, or leave it empty.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('session-fee')), '250,50');
      await tapVisible(t, find.byKey(const Key('session-save')));
      expect(find.text('The session is set and the family is told.'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a parent sees the next session on Tutors, with its fee, and can cancel it', (t) async {
      await boot(t, await makeState(user: tigist));
      await openTutors(t);
      await tapVisible(t, find.byKey(const Key('next-session')));
      expect(find.byType(RequestsPage), findsOneWidget);
      await scrollTo(t, RequestsPage, find.byKey(const Key('drop-demo-se-0')));
      expect(find.text('ETB 200'), findsOneWidget);
      expect(find.text('You pay the tutor yourself and the tutor confirms it here. Supademy holds no money.', skipOffstage: false), findsOneWidget);
      expect(find.byKey(const Key('done-demo-se-0'), skipOffstage: false), findsNothing);   // only the tutor says it happened
      await tapVisible(t, find.byKey(const Key('drop-demo-se-0')));
      await t.tap(find.byKey(const Key('sure-yes')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('session-card-demo-se-0'), skipOffstage: false), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('next-session')), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a parent says they paid, after being asked; the tutor is then waited for', (t) async {
      await boot(t, await makeState(user: tigist));
      await openTutors(t);
      await tapVisible(t, find.byKey(const Key('next-session')));
      await scrollTo(t, RequestsPage, find.byKey(const Key('paid-demo-se-0')));
      expect(find.byKey(const Key('online-demo-se-0'), skipOffstage: false), findsNothing);   // online checkout is off
      await tapVisible(t, find.byKey(const Key('paid-demo-se-0')));
      expect(find.text('1. Send the money'), findsOneWidget);
      expect(find.text('ETB 200').hitTestable(), findsOneWidget);
      await t.tapAt(const Offset(10, 10));   // put the sheet away: nothing is said
      await t.pumpAndSettle();
      expect(find.byKey(const Key('paid-demo-se-0'), skipOffstage: false), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('paid-demo-se-0')));
      await tapVisible(t, find.byKey(const Key('pw-cash')));
      expect(find.byKey(const Key('pw-ref')), findsNothing);   // cash has no payment number
      await tapVisible(t, find.byKey(const Key('pw-paid')));
      expect(find.text('The tutor has been told.'), findsOneWidget);
      expect(find.text('Waiting for the tutor to confirm', skipOffstage: false), findsOneWidget);
      expect(find.byKey(const Key('paid-demo-se-0'), skipOffstage: false), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a tutor answers a reported payment: received, and nothing is left to do', (t) async {
      await boot(t, await makeState(user: person('tutor')));
      await t.tap(find.text('Schedule').last);
      await t.pumpAndSettle();
      expect(find.text('They say they paid you'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('received-demo-se-2')));
      expect(find.text('Marked as received.'), findsOneWidget);
      expect(find.byKey(const Key('received-demo-se-2'), skipOffstage: false), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('session-card-demo-se-2')), matching: find.text('Paid')), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('a paid session that is cancelled asks the tutor to give the fee back', (t) async {
      final src = DemoTutors();
      await src.incoming(person('tutor'));
      await src.answerPayment(person('tutor'), 'demo-pay-1', true);
      await src.setSession(person('tutor'), 'demo-se-2', 'cancelled');
      await boot(t, await makeState(user: person('tutor')), tutors: src);
      await t.tap(find.text('Schedule').last);
      await t.pumpAndSettle();
      expect(find.text('Payments to sort out'), findsOneWidget);
      expect(find.text('Give the fee back'), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('gaveback-demo-se-2')));
      expect(find.text('Did you give ETB 200 back to the family?'), findsOneWidget);
      await t.tap(find.byKey(const Key('sure-yes')));
      await t.pumpAndSettle();
      expect(find.text('Payments to sort out'), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    test('the sample payments follow the database rules', () async {
      final now = DateTime(2026, 12, 23, 12), src = DemoTutors(now), tutor = person('tutor');
      final refused = throwsA(isA<ActionFailure>());
      await src.incoming(tutor);
      Future<TutorSession> of(Profile who, String id) async => (await src.sessions(who))!.firstWhere((x) => x.id == id);
      await expectLater(src.paySession(tutor, 'demo-se-1'), refused);   // a tutor does not pay
      await expectLater(src.paySession(tigist, 'demo-se-1'), refused);   // another family's
      await src.paySession(tigist, 'demo-se-0');
      final waiting = await of(tigist, 'demo-se-0');
      expect([waiting.waitingForTutor, waiting.payable], [true, false]);
      await src.paySession(tigist, 'demo-se-0');   // again: the same payment
      expect((await of(tigist, 'demo-se-0')).paymentId, waiting.paymentId);
      await expectLater(src.answerPayment(tigist, waiting.paymentId, true), refused);   // the payer cannot confirm
      await src.answerPayment(tutor, 'demo-pay-1', false);   // not received: the family may try again
      expect((await of(tutor, 'demo-se-2')).payStatus, 'failed');
      expect((await of(tutor, 'demo-se-2')).payable, isTrue);
      await expectLater(src.answerPayment(tutor, 'demo-pay-1', true), refused);   // already answered
      await expectLater(src.givenBack(tutor, 'demo-pay-1'), refused);   // nothing was received
      expect((await of(tutor, 'demo-se-3')).paid, isTrue);
      await expectLater(src.givenBack(tigist, 'demo-pay-0'), refused);
      await src.givenBack(tutor, 'demo-pay-0');
      expect((await of(tutor, 'demo-se-3')).payStatus, 'refunded');
    });

    test('the sample sessions follow the database rules', () async {
      final now = DateTime(2026, 12, 23, 12), src = DemoTutors(now), tutor = person('tutor');
      await src.incoming(tutor);
      SessionDraft at(Duration ahead, {int minutes = 60, int fee = 0, String request = 'demo-in-2'}) => SessionDraft(requestId: request, start: now.add(ahead), minutes: minutes, feeMinor: fee);
      final refused = throwsA(isA<ActionFailure>());
      await expectLater(src.schedule(at(const Duration(hours: -1))), refused);
      await expectLater(src.schedule(at(const Duration(days: sessionMaxDaysAhead + 1))), refused);
      await expectLater(src.schedule(at(const Duration(days: 1), minutes: sessionMinMinutes - 1)), refused);
      await expectLater(src.schedule(at(const Duration(days: 1), fee: sessionMaxFeeMinor + 1)), refused);
      await expectLater(src.schedule(at(const Duration(days: 1), request: 'demo-in-1')), refused);   // not accepted yet
      await src.schedule(at(const Duration(days: 1)));
      await expectLater(src.schedule(at(const Duration(days: 1, minutes: 30))), refused);   // one tutor, one place at a time
      await expectLater(src.setSession(tigist, 'demo-se-0', 'done'), refused);   // only the tutor
      await expectLater(src.setSession(tutor, 'demo-se-1', 'done'), refused);   // not started
      await expectLater(src.setSession(tigist, 'demo-se-1', 'cancelled'), refused);   // another family's
      await src.setSession(tutor, 'demo-se-2', 'done');
      await expectLater(src.setSession(tutor, 'demo-se-2', 'cancelled'), refused);
      expect([for (final x in (await src.sessions(tigist))!) '${x.id} ${x.withName} ${x.asTutor}'], ['demo-se-0 Dawit Tesfaye false']);
      await src.respond('demo-in-2', 'completed');   // a request that ends takes its coming sessions with it
      expect((await src.sessions(tutor))!.where((x) => x.coming(now)), isEmpty);
    });

    test('a session row from the database reads; one with no time is left out', () {
      final x = TutorSession.fromJson({'id': 's', 'request_id': 'r', 'subject': 'Physics', 'mode': 'online', 'starts_at': '2026-12-27T12:00:00+00:00', 'minutes': 90,
        'fee_minor': 12550, 'currency': 'ETB', 'status': 'scheduled', 'note': '', 'as_tutor': false, 'with': 'Dawit Tesfaye', 'child': null})!;
      expect([x.withName, x.childName, x.fee, x.asTutor, x.endsAt.difference(x.startsAt).inMinutes], ['Dawit Tesfaye', '', 'ETB 125.50', false, 90]);
      // without payment details (an older database) it is simply unpaid; with them, the state is read
      expect([x.payStatus, x.payable, x.online], ['', true, false]);
      final p = TutorSession.fromJson({'id': 's', 'request_id': 'r', 'starts_at': '2026-12-27T12:00:00+00:00', 'fee_minor': 100, 'online': true,
        'payment': {'id': 'p1', 'status': 'pending', 'provider': 'manual', 'claimed_at': '2026-12-27T13:00:00+00:00'}})!;
      expect([p.paymentId, p.waitingForTutor, p.payable, p.online], ['p1', true, false, true]);
      expect(x.startsAt.toUtc(), DateTime.utc(2026, 12, 27, 12));
      expect(TutorSession.fromJson({'id': 's'}), isNull);
    });

    test('the sample tutor inbox follows the database rules for changes', () async {
      final src = DemoTutors();
      final tutor = person('tutor');
      final all = await src.incoming(tutor);
      expect(all.where((r) => r.status == 'requested'), hasLength(1));
      await expectLater(src.respond('demo-in-1', 'completed'), throwsA(isA<ActionFailure>()));   // not accepted yet
      await src.respond('demo-in-1', 'declined');
      await expectLater(src.respond('demo-in-1', 'accepted'), throwsA(isA<ActionFailure>()));
      await expectLater(src.respond('nothing', 'accepted'), throwsA(isA<ActionFailure>()));
    });

    test('the subject names are in all three languages', () {
      for (final id in tutorSubjectIds) { expect(hasAllLanguages('ts_$id'), isTrue, reason: 'missing a language for $id'); }
    });

    test('a tutor row from the database reads, with its reviews', () {
      final x = Tutor.fromJson({'user_id': 'u1', 'username': 'mekdes', 'full_name': 'Mekdes Alemu', 'headline': 'H', 'bio': 'B', 'subjects': ['math'], 'grades': ['Grade 11'], 'languages': ['Amharic'],
        'online': true, 'in_person': false, 'areas': '', 'rate_note': '', 'color': '#0f5a3d', 'verified': true, 'stars': 4.5, 'reviews': 2,
        'review_list': [{'stars': 5, 'comment': 'c', 'author': 'A', 'created_at': '2026-12-01T00:00:00Z'}]});
      expect([x.id, x.username, x.initial, x.verified, x.stars, x.reviews, x.color], ['u1', 'mekdes', 'M', true, 4.5, 2, 0xFF0F5A3D]);
      expect(x.reviewList.single.author, 'A');
      expect(x.matches('mekd', 'math', 'online'), isTrue);
      expect(x.matches('', 'math', 'in_person'), isFalse);
      expect(x.matches('chem', '', ''), isFalse);
    });

    test('the sample tutors follow the database rules for children', () async {
      final src = DemoTutors();
      RequestDraft draft(String mode) => RequestDraft(tutorId: 't1', subject: 'Physics', mode: mode, agree: true);
      await expectLater(src.ask(liya, draft('in_person')), throwsA(isA<ActionFailure>()));
      expect(await src.ask(liya, draft('online')), 'waiting_parent');
      await expectLater(src.ask(liya, draft('online')), throwsA(isA<ActionFailure>()));   // one open request per tutor
      expect(await src.ask(person('parent'), draft('in_person')), 'requested');
      await expectLater(src.answerChild('demo-ask-0', true), throwsA(isA<ActionFailure>()));   // not waiting for a yes
    });
  });

  // The newest screens on a small phone, where Amharic, Afaan Oromoo and Swahili words are longer. A row that
  // does not fit fails the test by itself; the test font is wider than real fonts, so this is strict.
  for (final lang in [Lang.am, Lang.om, Lang.sw]) {
    Future<AppState> small(WidgetTester t, {Profile? user}) async {
      final s = await makeState(user: user);
      await s.setLang(lang);
      await boot(t, s);
      await t.binding.setSurfaceSize(const Size(360, 700));
      await t.pumpAndSettle();
      return s;
    }

    Future<void> open(WidgetTester t, AppState s, String place) async {
      await t.tap(find.text(s.t(place)).last);
      await t.pumpAndSettle();
    }

    /// Down the page's own list, past its heading: a row of chips scrolls sideways and is not it.
    Future<void> down(WidgetTester t, Finder f) async {
      await t.scrollUntilVisible(f, 150, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
      await tapVisible(t, f);
    }

    Future<void> reach(WidgetTester t, String key) async {
      await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).last);
      await tapVisible(t, find.byKey(Key(key)));
    }

    testWidgets('small phone, ${lang.name}: a competition, entering it and leaving again', (t) async {
      final s = await small(t);
      await open(t, s, 'compete');
      await down(t, find.text('Demo Supademy Schools Cup 2026'));
      // inside the sheet: in Amharic and Oromo the bar's "Sign in" is the same word as "Enter"
      await tapVisible(t, find.descendant(of: find.byType(BottomSheet), matching: find.text(s.t('compEnter'))));
      await down(t, find.text('Demo Supademy Schools Cup 2026'));
      await tapVisible(t, find.byKey(const Key('leave-competition')));
      expect(find.byKey(const Key('leave-confirm')), findsOneWidget);
    });

    testWidgets('small phone, ${lang.name}: confirming a team and judging an entry', (t) async {
      final s = await small(t, user: person('teacher', school: 's1'));
      await open(t, s, 'barMarking');
      await reach(t, 'confirm-team-demo-team-1');
      expect(find.byKey(const Key('confirm-team-yes')), findsOneWidget);
      await tapVisible(t, find.byKey(const Key('confirm-team-yes')));
      await t.pump(const Duration(seconds: 6));
      await reach(t, 'judge-comp-demo-judging');
      await tapVisible(t, find.byKey(const Key('judge-E-4F2A1')));
      await t.enterText(find.byKey(const Key('score-c1')), '11');
      await tapVisible(t, find.byKey(const Key('judge-save')));   // the refusal has to fit too
    });

    testWidgets('small phone, ${lang.name}: a tutor\'s sessions, and setting one', (t) async {
      final s = await small(t, user: person('tutor'));
      await open(t, s, 'barSchedule');
      await tapVisible(t, find.byKey(const Key('set-session')));
      await tapVisible(t, find.byKey(const Key('session-save')));
      expect(find.text(s.t('seSaved')), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('small phone, ${lang.name}: a parent\'s sessions', (t) async {
      final s = await small(t, user: const Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent'));
      await open(t, s, 'barTutors');
      await down(t, find.byKey(const Key('next-session')));
      await scrollTo(t, RequestsPage, find.byKey(const Key('drop-demo-se-0')));
      await tapVisible(t, find.byKey(const Key('drop-demo-se-0')));
      expect(find.byKey(const Key('sure-yes')), findsOneWidget);
    });

    testWidgets('small phone, ${lang.name}: asking for the account to be deleted', (t) async {
      final s = await small(t, user: liya);
      await open(t, s, 'barMe');
      await onMe(t, 'ask-delete');
      await tapVisible(t, find.byKey(const Key('delete-send')));
      expect(find.byKey(const Key('delete-asked')), findsOneWidget);
    });

    testWidgets('small phone, ${lang.name}: a parent\'s payments', (t) async {
      final s = await small(t, user: person('parent'));
      await open(t, s, 'barFamily');
      await reach(t, 'family-payments');
      expect(find.text('ETB 600'), findsOneWidget);
    });
  }
}
