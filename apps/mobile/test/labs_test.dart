// The labs packed inside the app: the page is whole and closed, lab time survives without a network, and the lab screen answers its page.
import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/lab_pack.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/lab_page.dart';
import 'package:supademy_mobile/screens/labs.dart';
import 'package:supademy_mobile/screens/sims_native.dart' show LabGuide;
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/sims.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold, TextField;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'app_test.dart' show FakeSharer, liya, makeState;
import 'page_test.dart' show FakeDelegate, FakePage;

LabPack pack() => LabPack(read: (p) async => File('assets/labs/$p').readAsStringSync());

/// A database that can be away, or refuse.
class Desk extends DemoLabDesk {
  bool away = false, refuses = false;
  final sent = <String>[];
  @override
  Future<Map<String, LabTime>> mine(String userId) async => away ? throw const NoNetwork() : {};
  @override
  Future<void> track(String lab, String subject, int seconds, int touches) async {
    if (away) throw const NoNetwork();
    if (refuses) throw const ActionFailure('no');
    sent.add('$lab $subject $seconds $touches');
  }
}

class Page extends FakePage {
  Page(super.params);
  String html = '', base = '';
  @override
  Future<void> loadHtmlString(String h, {String? baseUrl}) async { html = h; base = '$baseUrl'; }
  @override
  Future<void> setBackgroundColor(Color c) async {}
}

class LabWeb extends WebViewPlatform {
  late Page page;
  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams p) => page = Page(p);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams p) => FakeDelegate(p);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams p) => LabView(p);
}

class LabView extends PlatformWebViewWidget {
  LabView(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const Text('the lab');
}

void main() {
  group('the pack', () {
    test('holds every lab in the list', () async {
      final p = pack();
      await p.open();
      for (final s in parseSims(File('assets/sims.json').readAsStringSync())) {
        expect(p.has(s.id), isTrue, reason: s.id);
      }
    });

    test('a page is whole, asks nothing of the network and cannot be broken by a name', () async {
      final p = pack();
      await p.open();
      const odd = Profile(id: 'u', username: 'x', fullName: 'A</script><script>bad()', role: 'student');
      for (final lang in ['en', 'am', 'om']) {
        final h = await p.page('titration-lab', lang: lang, dark: true, siteUrl: 'https://example.org/', user: odd);
        expect(h, isNot(contains('<!--LAB-->')));
        expect(h, isNot(contains('<!--FILES-->')));
        expect(h, isNot(contains('</script><script>bad()')));
        expect(RegExp('<script>').allMatches(h).length, RegExp('</script>').allMatches(h).length);
        expect(RegExp(r'<(script|link|img|iframe)[^>]+(src|href)=').hasMatch(h.split('<body>').first), isFalse);
        expect(h, contains('"lang":"$lang"'));
        expect(h, contains('"theme":"dark"'));
      }
    });
  });

  test('every lab has its picture, for day and for night', () {
    for (final s in parseSims(File('assets/sims.json').readAsStringSync())) {
      for (final look in ['light', 'dark']) {
        expect(File('assets/lab_pics/${s.id}-$look.webp').existsSync(), isTrue, reason: '${s.id} $look: run tools/build_lab_pictures.py ${s.id}');
      }
    }
  });

  group('the list', () {
    Future<AppState> list(WidgetTester t, {double letters = 1, Size size = const Size(390, 844)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await makeState();
      s.user = liya;
      s.labTime.desk = DemoLabDesk();
      await (s.labPack = pack()).open();
      await t.pumpWidget(MaterialApp(home: MediaQuery(data: MediaQueryData(size: size, textScaler: TextScaler.linear(letters)), child: Scaffold(body: LabsTab(key: UniqueKey(), state: s, openSite: (_, _) {}, load: () async => File('assets/sims.json').readAsStringSync())))));
      await t.pumpAndSettle();
      return s;
    }

    testWidgets('starts with the lab to carry on with and the lab of the day, and says nothing about the website', (t) async {
      final s = await list(t);
      expect(find.text(s.t('labsGoOn')), findsOneWidget);   // the sample student began the pH lab
      expect(find.text('pH and indicators'), findsWidgets);
      expect(find.text(s.t('labsDay')), findsOneWidget);
      expect(find.text(s.t('labsOnSite')), findsNothing);
      await t.enterText(find.byType(TextField), 'pendulum');
      await t.pumpAndSettle();
      expect(find.text(s.t('labsDay')), findsNothing);
      expect(find.text('Pendulum and energy'), findsOneWidget);
      expect(find.textContaining('Physics, '), findsWidgets);
    });

    testWidgets('fits a small phone, very large letters and a tablet', (t) async {
      for (final (size, letters) in [(const Size(320, 640), 1.0), (const Size(360, 740), 2.0), (const Size(1024, 1366), 1.0)]) {
        await list(t, letters: letters, size: size);
        await t.drag(find.byType(ListView).first, const Offset(0, -3000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$size x$letters');
      }
    });
  });

  // The lab of the day changes with the date, so the layout test meets these one at a time: here is every one of them.
  testWidgets('each lab written for the app fits a small phone with large text', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState();
    const ids = ['pendulum-energy', 'projectile-motion', 'ohms-law', 'forces-motion', 'unit-circle', 'dice-probability', 'ph-scale', 'graph-transformer', 'predator-prey', 'titration-lab', 'balance-equations'];
    final bad = <String>[];
    for (final lang in Lang.values) {
      s.lang = lang;
      for (final id in ids) {
        await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
          home: Builder(builder: (c) => GestureDetector(onTap: () => openLab(c, s, id, id, null), child: const Text('open'))),
        ));
        await t.tap(find.text('open'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byType(LabGuide), findsOneWidget, reason: id);
        final e = t.takeException();
        if (e != null) bad.add('$id in ${lang.name}: ${'$e'.split('\n').first}');
      }
    }
    await t.pumpWidget(const SizedBox());
    expect(bad, isEmpty);
  });

  test('every lab has a title, a description and a grade in the three languages', () {
    for (final s in parseSims(File('assets/sims.json').readAsStringSync())) {
      for (final l in ['am', 'om']) {
        expect(s.titleIn(l), isNot(s.title), reason: '${s.id} title $l');
        expect(s.blurbIn(l), isNot(s.blurb), reason: '${s.id} blurb $l');
        expect(s.levelIn(l), isNot(contains('Grade')), reason: '${s.id} level $l');
        expect(s.matches(s.titleIn(l).toLowerCase(), l), isTrue);
        expect(s.matches(s.title.toLowerCase(), l), isTrue);
      }
      expect(s.titleIn('en'), s.title);
      expect(s.levelIn('en'), s.level);
    }
    const odd = Sim(id: 'x', subject: 'physics', title: 'New lab', level: 'Everyone');
    expect(odd.titleIn('am'), 'New lab');
    expect(odd.levelIn('om'), 'Everyone');
    expect(const Sim(id: 'x', subject: 'math', title: 'T', level: 'Grade 12+').levelIn('om'), 'Kutaa 12 fi isaa ol');
  });

  group('lab time', () {
    Future<(LabLog, Desk, SharedPreferences)> log({Profile? Function()? who}) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance(), desk = Desk();
      return (LabLog(prefs, desk, owner: who ?? () => liya), desk, prefs);
    }

    test('is kept without a network and sent later, a minute at a time', () async {
      final (l, desk, prefs) = await log();
      desk.away = true;
      await l.add('ohms-law', 'physics', 100, 12);
      await l.add('ohms-law', 'physics', 50, 3);
      expect(desk.sent, isEmpty);
      expect(l.waiting, 1);
      expect(l.all['ohms-law']!.completed, isTrue);
      // the app was closed and opened again
      final again = LabLog(prefs, desk, owner: () => liya);
      desk.away = false;
      await again.flush();
      expect(desk.sent, ['ohms-law physics 60 15', 'ohms-law physics 60 0', 'ohms-law physics 30 0']);
      expect(again.waiting, 0);
    });

    test('two sends at once send it once', () async {
      final (l, desk, _) = await log();
      desk.away = true;
      await l.add('ph-scale', 'chemistry', 20, 2);
      desk.away = false;
      await Future.wait([l.flush(), l.flush(), l.refresh()]);
      expect(desk.sent, ['ph-scale chemistry 20 2']);
    });

    test('a refusal does not go round for ever and does not hold up the others', () async {
      final (l, desk, _) = await log();
      desk.refuses = true;
      await l.add('ph-scale', 'chemistry', 20, 2);
      expect(l.waiting, 1);
      desk.refuses = false;
      await l.add('ohms-law', 'physics', 5, 1);
      expect(desk.sent.length, 2);
    });

    test('belongs to one account, and visitors and teachers have none', () async {
      Profile? who = liya;
      final (l, desk, _) = await log(who: () => who);
      desk.away = true;
      await l.add('ph-scale', 'chemistry', 20, 2);
      who = const Profile(id: 'other', username: 'o', fullName: 'O', role: 'student');
      desk.away = false;
      await l.flush();
      expect(l.all, isEmpty);
      expect(desk.sent, isEmpty);
      who = null;
      await l.add('ph-scale', 'chemistry', 20, 2);
      expect(l.waiting, 0);
      final s = await makeState();
      s.user = const Profile(id: 't', username: 't', fullName: 'T', role: 'teacher');
      expect(s.labTime.owner(), isNull);
      s.user = liya;
      expect(s.labTime.owner()?.id, liya.id);
    });
  });

  group('the lab screen', () {
    late LabWeb platform;
    late AppState s;
    late Desk desk;
    final opened = <String>[];

    Future<void> show(WidgetTester t, {String id = 'titration-lab'}) async {
      platform = LabWeb();
      WebViewPlatform.instance = platform;
      s = await makeState();
      s.user = liya;
      s.sharer = FakeSharer();
      s.labTime.desk = desk = Desk();
      final p = pack();
      await p.open();
      s.labPack = p;
      opened.clear();
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => GestureDetector(onTap: () => openLab(c, s, id, 'Titration', (r, _) => opened.add(r)), child: const Text('open'))))));
      await t.tap(find.text('open'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> tells(WidgetTester t, Object m) async {
      platform.page.line.onMessageReceived(JavaScriptMessage(message: m is String ? m : jsonEncode(m)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
    }

    testWidgets('opens the packed lab at an address that is nobody\'s, and counts the time', (t) async {
      await show(t);
      expect(find.byType(LabPage), findsOneWidget);
      expect(platform.page.base, labHome);
      expect(platform.page.html, contains('"id":"titration-lab"'));
      await tells(t, {'t': 'ready', 'lab': 'titration-lab'});
      await tells(t, {'t': 'progress', 'lab': 'titration-lab', 'subject': 'chemistry', 'seconds': 20, 'interactions': 4});
      expect(desk.sent, ['titration-lab chemistry 20 4']);
      await tells(t, {'t': 'progress', 'lab': 'another-lab', 'subject': 'chemistry', 'seconds': 20, 'interactions': 4});
      expect(desk.sent.length, 1);
      // the page asks for a tap the hand can feel
      final felt = <Object?>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async { if (c.method == 'HapticFeedback.vibrate') felt.add(c.arguments); return null; });
      await tells(t, {'t': 'feel', 'k': 'tick'});
      await tells(t, {'t': 'feel', 'k': 'grab'});
      await tells(t, {'t': 'mission', 'lab': 'titration-lab', 'mission': 'x'});
      expect(felt, ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.lightImpact', 'HapticFeedbackType.mediumImpact']);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      await t.tap(find.byKey(const Key('lab-picture')));
      await t.pump();
      expect(platform.page.scripts.last, contains("'labpic',true"));
      // leaving asks the page for its last seconds first
      await t.pageBack();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      await t.pumpAndSettle();
      expect(platform.page.scripts.any((x) => x.contains('appStop')), isTrue);
      expect(find.byType(LabPage), findsNothing);
    });

    testWidgets('saves, lists and deletes a project, and refuses anything else', (t) async {
      await show(t);
      await tells(t, {'t': 'ready'});
      await tells(t, {'t': 'ask', 'id': 1, 'call': 'saveProject', 'args': {'kind': 'lab', 'title': 'Mine', 'lab_id': 'titration-lab', 'data': {'a': 1}}});
      expect(platform.page.scripts.last, startsWith('STEM.appReply(1,true,'));
      await tells(t, {'t': 'ask', 'id': 2, 'call': 'labProjects', 'args': 'titration-lab'});
      expect(platform.page.scripts.last, contains('"title":"Mine"'));
      await tells(t, {'t': 'ask', 'id': 3, 'call': 'dropEverything', 'args': null});
      expect(platform.page.scripts.last, startsWith('STEM.appReply(3,false,'));
      s.user = null;
      await tells(t, {'t': 'ask', 'id': 4, 'call': 'listProjects', 'args': null});
      expect(platform.page.scripts.last, contains(s.t('labSignIn')));
    });

    testWidgets('a wrong message is ignored, a page of the website opens, a lab that never starts says so', (t) async {
      await show(t);
      for (final bad in ['', '[]', '{"t":"ask"}', '{"t":"progress","lab":"titration-lab"}', '{"t":"site","route":"x y<"}']) {
        await tells(t, bad);
      }
      expect(opened, isEmpty);
      await tells(t, {'t': 'site', 'route': 'project-12'});
      expect(opened, ['#project-12']);
      await t.pump(const Duration(seconds: 21));
      expect(find.text(s.t('labNoStart')), findsOneWidget);
      await t.tap(find.text(s.t('retry')));
      await t.pump();
      await tells(t, {'t': 'ready'});
      expect(find.text('the lab'), findsOneWidget);
    });
  });
}
