import 'dart:async';
import 'dart:io';

import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/main.dart';
import 'package:askolar_mobile/models.dart';
import 'package:askolar_mobile/routes.dart';
import 'package:askolar_mobile/services.dart';
import 'package:askolar_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show AlertDialog, AppBar, Badge, BottomSheet, FilledButton, Icons, ListView, NavigationBar, TabBar, TextField, Tooltip;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuth implements AuthService {
  Profile? _me;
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

/// The real bundled list, read from the app's own asset file.
class FileBooks implements BookSource {
  @override
  Future<List<Book>> load() async => parseBooks(File('assets/books.json').readAsStringSync());
}

Future<AppState> makeState({Profile? user}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(FakeAuth(), await SharedPreferences.getInstance());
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
RouteTable realRoutes() => RouteTable.parse(File('assets/routes.json').readAsStringSync(), siteUrl: 'https://askolar.netlify.app');

/// [links] stands in for links that reach the app while it runs; [first] for the link that started it.
Future<void> boot(WidgetTester t, AppState s, {Stream<Uri>? links, Future<Uri?> Function()? first}) async {
  await t.binding.setSurfaceSize(const Size(390, 800));
  // A fresh tree each time, as when the app starts (a test may start it more than once).
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(AskolarApp(state: s, books: FileBooks(), siteBuilder: (url, _, _) => Text('site:$url'), loadSims: () async => File('assets/sims.json').readAsStringSync(), routes: realRoutes(), linkStream: links, initialLink: first));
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

void main() {
  testWidgets('the app opens on Home with the three doors and five places', (t) async {
    await boot(t, await makeState());
    expect(find.text('Welcome to Askolar'), findsOneWidget);
    expect(find.text('Try a lab'), findsOneWidget);
    expect(barLabels(t), ['Home', 'Tutors', 'Compete', 'Labs', 'Sign in']);
  });

  testWidgets('the Labs tab lists the simulations; a lab that is not in the app opens its website page', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    expect(find.text('Runs in the app'), findsWidgets);
    await t.enterText(find.byType(TextField), 'dissection');
    await t.pumpAndSettle();
    expect(find.text('Opens on the website'), findsOneWidget);
    expect(find.text('Ohm\u2019s law lab'), findsNothing);
    await t.tap(find.textContaining('Virtual dissection'));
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
    await t.tap(find.byTooltip('+').at(0));
    await t.tap(find.byTooltip('+').at(2));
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
    await t.tapAt(const Offset(195, 40));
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
    await t.tap(find.text('Hand in'));
    await t.pumpAndSettle();
    expect(find.text('Write your answer first.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'x = 2 or x = 3');
    await t.tap(find.text('Hand in'));
    await t.pumpAndSettle();
    expect(find.text('Handed in. Your teacher can see it now.'), findsOneWidget);
    // it left the to-do list and now waits for marks, and its answer is kept for editing
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Waiting for marks'), findsOneWidget);
    await tapVisible(t, find.text('Quadratics worksheet'));
    expect(find.text('Update my answer'), findsOneWidget);
    expect(find.text('x = 2 or x = 3'), findsOneWidget);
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

  testWidgets('every product has a door on Home and opens its website page with a Back button', (t) async {
    await boot(t, await makeState());
    for (final name in ['Tutors', 'Schools', 'Explore']) {
      await t.scrollUntilVisible(find.text(name).first, 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text(name).first);
      await t.pumpAndSettle();
      expect(find.textContaining('site:https://askolar.netlify.app/#my/'), findsOneWidget, reason: name);
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Back'), findsNothing, reason: name);
      expect(find.textContaining('site:'), findsNothing, reason: name);
    }
  });

  testWidgets('Compete opens natively: open now, coming soon, results and mine; entering a competition works', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    expect(find.textContaining('site:'), findsNothing);
    expect(find.text('Demo Askolar Schools Cup 2026'), findsOneWidget);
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
    await t.tap(find.text('Demo Askolar Schools Cup 2026'));
    await t.pumpAndSettle();
    expect(find.text('Enter'), findsOneWidget);
    await t.tap(find.text('Enter'));
    await t.pumpAndSettle();
    expect(find.text('You are in.'), findsOneWidget);
    await t.ensureVisible(find.text('Mine'));
    await t.tap(find.text('Mine'));
    await t.pumpAndSettle();
    expect(find.text('Demo Askolar Schools Cup 2026'), findsOneWidget);
    expect(find.textContaining('Certificate of merit'), findsOneWidget);
  });

  testWidgets('a competition shows its leaderboard with people, teams and schools', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Askolar Schools Cup 2026'));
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

  testWidgets('a team competition asks for a team name, and the team code joins a team', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Demo Physics Lab Round'));
    await t.pumpAndSettle();
    expect(find.text('Enter'), findsNothing);
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'A');
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    expect(find.text('Give the team a name of 2 to 40 letters'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Pendulum Pals');
    await t.tap(find.text('Make a team').last);
    await t.pumpAndSettle();
    expect(find.text('You are in.'), findsOneWidget);
    await t.tap(find.byTooltip('Join a team with its code'));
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
    expect(find.text('Welcome to Askolar'), findsOneWidget);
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
    await boot(t, await makeState(), first: () async => Uri.parse('https://askolar.netlify.app/#competitions/soon'));
    expect(find.text('Demo Chemistry Sprint'), findsOneWidget);
    expect(find.text('Demo Askolar Schools Cup 2026'), findsNothing);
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
    await t.tap(find.text('Ask a question'));
    await t.pumpAndSettle();
    expect(find.text('Type your question first.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Why does the trolley speed up?');
    await t.tap(find.text('Ask a question'));
    await t.pumpAndSettle();
    expect(find.text('Sent. Your teacher will answer in the lecture hall.'), findsOneWidget);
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
    await t.tap(find.text('Attendance').last);
    await t.pumpAndSettle();
    expect(find.text('Attendance rate: 89%'), findsOneWidget);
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
    expect(find.textContaining('not connected to Askolar yet'), findsOneWidget);
  });

  testWidgets('switching to Amharic changes the labels and is remembered', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.tap(find.text('አማርኛ'));
    await t.pumpAndSettle();
    expect(find.text('ቤት'), findsWidgets);
    expect((await SharedPreferences.getInstance()).getString('lang'), 'am');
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
    expect(find.text('1 books and guides'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    await tapVisible(t, find.text('Clear'));
    expect(find.text('1 books and guides'), findsNothing);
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
    await t.tap(find.text('Link a child'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'wrong');
    await t.tap(find.text('Link'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('family code is not right'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.tap(find.text('Link a child'));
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
    await t.tap(find.text('Problem set 1: describing motion'));
    await t.pumpAndSettle();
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
    expect(find.textContaining('GOOD '), findsOneWidget);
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
    expect(find.text('site:https://askolar.netlify.app/#my/tutors/requests'), findsOneWidget);
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    expect(find.text('My school'), findsOneWidget);
    expect(find.text('My teaching'), findsNothing);
    expect(find.text('School admin'), findsOneWidget);
    await t.tap(find.text('My school'));
    await t.pumpAndSettle();
    expect(find.text('site:https://askolar.netlify.app/#my/school/people'), findsOneWidget);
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
    expect(find.text('Welcome to Askolar'), findsOneWidget);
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
      'visitor': (null, ['Home', 'Tutors', 'Compete', 'Labs', 'Sign in']),
      'student': (liya, ['Home', 'Learn', 'Tutors', 'Compete', 'Me']),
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
    await t.tap(find.text('Compete').last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    // the top bar says where you are
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Compete')), findsOneWidget);
  });

  testWidgets('Learn has Today, Classes, Exams, Labs and Books as top tabs', (t) async {
    await boot(t, await makeState(user: liya));
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    for (final name in ['Today', 'Classes', 'Exams', 'Labs', 'Books']) {
      expect(find.descendant(of: find.byType(TabBar), matching: find.text(name)), findsOneWidget, reason: name);
    }
    await topTab(t, 'Labs');
    expect(find.text('Runs in the app'), findsWidgets);
    await topTab(t, 'Books');
    expect(find.text('Textbooks'), findsWidgets);
    await topTab(t, 'Exams');
    expect(find.text('Motion and forces: quick check'), findsOneWidget);
    await topTab(t, 'Classes');
    expect(find.text('Grade 11 physics lab group'), findsOneWidget);
  });

  testWidgets('waiting work shows as a badge: Learn for a student, Classes and Marking for a teacher', (t) async {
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
    expect(barTip('Requests, 1 waiting'), findsOneWidget);
    await boot(t, await makeState(user: person('parent')));
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.byType(Badge)), findsNothing);
  });

  testWidgets('a place that is not built yet opens its page of the website inside the app', (t) async {
    await boot(t, await makeState(user: person('tutor')));
    expect(find.textContaining('site:'), findsNothing);
    await t.tap(find.text('Requests').last);
    await t.pumpAndSettle();
    expect(find.text('site:https://askolar.netlify.app/#my/tutors/requests'), findsOneWidget);
    await t.tap(find.text('Schedule').last);
    await t.pumpAndSettle();
    expect(find.text('site:https://askolar.netlify.app/#lectures'), findsOneWidget);
    await boot(t, await makeState(user: person('teacher', admin: true, school: 's1')));
    await t.tap(find.text('People').last);
    await t.pumpAndSettle();
    expect(find.text('site:https://askolar.netlify.app/#my/school/people'), findsOneWidget);
    await boot(t, await makeState());
    await t.tap(find.text('Tutors').last);
    await t.pumpAndSettle();
    expect(find.text('site:https://askolar.netlify.app/#tutors'), findsOneWidget);
  });

  testWidgets('signing in swaps the visitor bar for the person\'s own, starting at Home', (t) async {
    await boot(t, await makeState());
    expect(barLabels(t), ['Home', 'Tutors', 'Compete', 'Labs', 'Sign in']);
    await t.tap(find.text('Sign in').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(barLabels(t), ['Home', 'Learn', 'Tutors', 'Compete', 'Me']);
    expect(find.text('Hello, Liya!'), findsOneWidget);
  });

  testWidgets('a link to Labs or Books goes where this person has them: a tab, inside Learn, or a page of its own', (t) async {
    final c = StreamController<Uri>();
    await boot(t, await makeState(), links: c.stream);
    c.add(Uri.parse('askolar://labs'));
    await t.pumpAndSettle();
    expect(find.text('Runs in the app'), findsWidgets); // the visitor's Labs tab
    final s = StreamController<Uri>();
    await boot(t, await makeState(user: liya), links: s.stream);
    s.add(Uri.parse('askolar://books'));
    await t.pumpAndSettle();
    expect(find.text('Textbooks'), findsWidgets); // a student's Books, inside Learn
    final p = StreamController<Uri>();
    await boot(t, await makeState(user: person('parent')), links: p.stream);
    p.add(Uri.parse('askolar://labs'));
    await t.pumpAndSettle();
    expect(find.text('Runs in the app'), findsWidgets); // a parent has no Labs place, so it opens as a page
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Labs')), findsOneWidget);
  });
}
