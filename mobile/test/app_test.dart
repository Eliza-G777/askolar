import 'dart:io';

import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/main.dart';
import 'package:askolar_mobile/models.dart';
import 'package:askolar_mobile/services.dart';
import 'package:askolar_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons, TextField;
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
}

/// The real bundled list, read from the app's own asset file.
class FileBooks implements BookSource {
  @override
  Future<List<Book>> load() async => parseBooks(File('assets/books.json').readAsStringSync());
}

Future<AppState> makeState() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(FakeAuth(), await SharedPreferences.getInstance());
}

Future<void> boot(WidgetTester t, AppState s) async {
  await t.binding.setSurfaceSize(const Size(390, 800));
  await t.pumpWidget(AskolarApp(state: s, books: FileBooks(), siteBuilder: (url, _, _) => Text('site:$url')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the app opens on Home with the three doors and five tabs', (t) async {
    await boot(t, await makeState());
    expect(find.text('Welcome to Askolar'), findsOneWidget);
    expect(find.text('Try a lab'), findsOneWidget);
    for (final label in ['Home', 'Labs', 'Learn', 'Books', 'Account']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('the Labs tab opens the Askolar website page', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Labs').last);
    await t.pumpAndSettle();
    expect(find.textContaining('/#labs'), findsOneWidget);
  });

  testWidgets('Learn is a native screen: sample work is labelled, and the views switch', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    expect(find.text('My school work'), findsOneWidget);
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
    await t.ensureVisible(find.text('Classes').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Classes').last);
    await t.pumpAndSettle();
    expect(find.text('Grade 11 physics lab group'), findsOneWidget);
    expect(find.text('Physics · Grade 11'), findsOneWidget);
  });

  testWidgets('tapping work opens its details: marks and feedback, or a hand-in button', (t) async {
    await boot(t, await makeState());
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
    await boot(t, await makeState());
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
    await t.tap(find.text('Quadratics worksheet'));
    await t.pumpAndSettle();
    expect(find.text('Update my answer'), findsOneWidget);
    expect(find.text('x = 2 or x = 3'), findsOneWidget);
  });

  testWidgets('joining a class: a wrong code says so, the sample code adds the class', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Join a class'));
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
      await t.scrollUntilVisible(find.text(name), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text(name));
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
    await t.scrollUntilVisible(find.text('Compete'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Compete'));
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

  testWidgets('a team competition asks for a team name, and the team code joins a team', (t) async {
    await boot(t, await makeState());
    await t.scrollUntilVisible(find.text('Compete'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Compete'));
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

  testWidgets('tapping a notification with a link opens that website page', (t) async {
    await boot(t, await makeState());
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    await t.tap(find.text('Your assignment was marked'));
    await t.pumpAndSettle();
    expect(find.textContaining('/#my/academy/assignments'), findsOneWidget);
  });

  testWidgets('lectures this week: upcoming and earlier, a detail sheet with key points, and asking a question', (t) async {
    await boot(t, await makeState());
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
    await boot(t, await makeState());
    await t.tap(find.text('Learn').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Calendar').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Calendar').last);
    await t.pumpAndSettle();
    expect(find.text('Science fair'), findsOneWidget);
    expect(find.text('Mid-term exams'), findsOneWidget);
    expect(find.textContaining('Exams ·'), findsOneWidget);
    await t.ensureVisible(find.text('Attendance').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Attendance').last);
    await t.pumpAndSettle();
    expect(find.text('Attendance rate: 89%'), findsOneWidget);
    expect(find.text('Sick'), findsOneWidget);
    expect(find.text('Absent'), findsWidgets);
  });

  testWidgets('Learn speaks Amharic too', (t) async {
    final s = await makeState();
    await s.setLang(Lang.am);
    await boot(t, s);
    await t.tap(find.text('ይማሩ').last);
    await t.pumpAndSettle();
    expect(find.text('የትምህርት ቤት ስራዬ'), findsOneWidget);
    expect(find.text('በ1 ቀን ዘግይቷል'), findsOneWidget);
  });

  testWidgets('Books shows shelves from the bundled list and filters by a search word', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Books').last);
    await t.pumpAndSettle();
    expect(find.text('Textbooks'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zzzznothing');
    await t.pumpAndSettle();
    expect(find.text('Nothing matches. Try another grade or subject.'), findsOneWidget);
  });

  testWidgets('a wrong password says so, a right one signs in and Home greets by name', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Account').last);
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
    await t.tap(find.text('Account').last);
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
    await t.tap(find.text('Account').last);
    await t.pumpAndSettle();
    await t.tap(find.text('አማርኛ'));
    await t.pumpAndSettle();
    expect(find.text('ዋና ገጽ'), findsWidgets);
    expect((await SharedPreferences.getInstance()).getString('lang'), 'am');
  });

  testWidgets('a bookmark is saved on the phone, the Saved filter shows only saved books, and Clear resets it', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Books').last);
    await t.pumpAndSettle();
    expect(find.textContaining('Saved ('), findsOneWidget);
    await t.tap(find.byTooltip('Save this book').first);
    await t.pumpAndSettle();
    expect(s.saved.length, 1);
    expect((await SharedPreferences.getInstance()).getStringList('saved'), s.saved.toList());
    await t.tap(find.textContaining('Saved ('));
    await t.pumpAndSettle();
    expect(find.text('1 books and guides'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    await t.tap(find.text('Clear'));
    await t.pumpAndSettle();
    expect(find.text('1 books and guides'), findsNothing);
    expect(find.text('Clear'), findsNothing);
  });

  testWidgets('the shelf chips jump to a shelf', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Books').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('jump_textbook')), findsOneWidget);
    expect(find.byKey(const Key('jump_exam')), findsOneWidget);
    await t.tap(find.byKey(const Key('jump_exam')));
    await t.pumpAndSettle();
    expect(find.text('National exam'), findsWidgets);
  });

  testWidgets('the Back button goes from a tab to Home', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Books').last);
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Welcome to Askolar'), findsOneWidget);
  });

  testWidgets('after logging in the app goes Home and says welcome back', (t) async {
    final s = await makeState();
    await boot(t, s);
    await t.tap(find.text('Account').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'demo.liya');
    await t.enterText(find.byType(TextField).at(1), 'demo1234');
    await t.tap(find.text('Log in').last);
    await t.pumpAndSettle();
    expect(find.text('Hello, Liya!'), findsOneWidget);
    expect(find.text('Welcome back, Liya!'), findsOneWidget);
  });

  testWidgets('the password can be shown and hidden', (t) async {
    await boot(t, await makeState());
    await t.tap(find.text('Account').last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.visibility), findsOneWidget);
    await t.tap(find.byIcon(Icons.visibility));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);
  });
}
