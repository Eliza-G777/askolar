// The app on a real iPhone or Android screen (a simulator or an emulator on GitHub, or your own phone):
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/phone_test.dart
// It checks what the ordinary tests cannot, because they have no real web view: the page's questions, files, frames and links.
// It uses sample data and a small page of its own. It never visits the live website or a database.
import 'dart:io';

import 'package:askolar_mobile/config.dart';
import 'package:askolar_mobile/i18n.dart';
import 'package:askolar_mobile/lab_pack.dart';
import 'package:askolar_mobile/main.dart';
import 'package:askolar_mobile/page_tools.dart';
import 'package:askolar_mobile/routes.dart';
import 'package:askolar_mobile/screens/lab_page.dart';
import 'package:askolar_mobile/screens/shell.dart' show SiteBack;
import 'package:askolar_mobile/screens/site_tab.dart';
import 'package:askolar_mobile/services.dart';
import 'package:askolar_mobile/share.dart';
import 'package:askolar_mobile/state.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, MaterialApp, NavigationBar, Scaffold, TextField;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

const page = '''<!doctype html><html><head><meta name="viewport" content="width=device-width"><title>loading</title></head><body>
<h1>Askolar test page</h1>
<a id="out" href="https://other.example/room">another website</a> <a id="blank" target="_blank" href="https://window.example/">a new window</a>
<script>window.framed = 'no'; addEventListener('message', function(e){ if (e.data === 'frame ran') window.framed = 'yes'; });</script>
<iframe src="data:text/html,<script>parent.postMessage('frame ran','*')</script>"></iframe>
<script>
function ask(){ window.said = String(confirm('Delete this draft?')); }
function write(){ window.said = String(prompt('Write on the whiteboard', 'old')); }
function save(){ var a = document.createElement('a'); a.href = URL.createObjectURL(new Blob(['Liya,9'], { type: 'text/csv' })); a.download = 'marks.csv'; document.body.appendChild(a); a.click(); URL.revokeObjectURL(a.href); a.remove(); }
document.title = 'ready';
</script></body></html>''';

class KeepShared implements ShareTool {
  final files = <String>[];
  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async {}
  @override
  Future<void> shareFile(String path, {required String type, Rect? origin}) async => files.add('${path.split('/').last} $type ${await File(path).readAsString()}');
  @override
  Future<void> shareText(String text, {required String name, required String type, Rect? origin}) async => files.add('$name $type $text');
}

/// What did not happen. The test goes on to the next step all the same, so one run on GitHub shows everything that is wrong.
final missed = <String>[];

/// Lets the real phone work until [ok]; false (and noted) when it never happens.
Future<bool> until(WidgetTester t, String what, Future<bool> Function() ok) async {
  for (var i = 0; i < 100; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (await ok()) return true;
  }
  missed.add(what);
  debugPrint('never happened: $what');
  return false;
}

void main() {
  final phone = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var drawn = false;

  Future<void> picture(WidgetTester t, String name) async {
    // Android gives the screen back after every test, so each test asks for it again.
    if (Platform.isAndroid && !drawn) { await phone.convertFlutterSurfaceToImage(); drawn = true; addTearDown(() => drawn = false); }
    await t.pump(const Duration(milliseconds: 400));
    await phone.takeScreenshot(name);
  }

  Future<AppState> state(String who) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return AppState(DemoAuth(prefs), prefs)..user = DemoAuth.find(who);
  }

  setUpAll(() => expect(AppConfig.live, isFalse, reason: 'this test must never be connected'));

  testWidgets('a page inside the app: questions, frames, files and links', (t) async {
    final s = await state('demo.liya'), shared = KeepShared(), outside = <String>[];
    s.sharer = shared;
    late WebViewController web;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SafeArea(child: SiteTab(
      url: '${AppConfig.siteUrl}/', state: s, back: SiteBack(),
      openOutside: (u) async => outside.add('$u'),
      load: (c) { web = c; return c.loadHtmlString(page, baseUrl: '${AppConfig.siteUrl}/'); },
    )))));
    Future<String> read(String js) async { try { return '${await web.runJavaScriptReturningResult(js).timeout(const Duration(seconds: 3))}'; } catch (_) { return ''; } }
    await until(t, 'the page loads', () async => (await read('document.title')).contains('ready'));
    await until(t, 'a frame inside the page runs', () async => (await read('String(window.framed)')).contains('yes'));
    await until(t, 'the page learns to hand over files', () async => (await read('String(window.__askolarPhone)')).contains('1'));

    // The page waits for each answer, so it is started without waiting for it here.
    web.runJavaScript('setTimeout(ask, 50)').ignore();
    if (await until(t, 'confirm() asks', () async => find.text('Delete this draft?').evaluate().isNotEmpty)) {
      await picture(t, 'page-question');
      await t.tap(find.byType(FilledButton));
    }
    await until(t, 'confirm() gets its answer', () async => (await read('String(window.said)')).contains('true'));

    web.runJavaScript('setTimeout(write, 50)').ignore();
    if (await until(t, 'prompt() asks', () async => find.text('Write on the whiteboard').evaluate().isNotEmpty)) {
      await t.pump(const Duration(milliseconds: 500));
      await t.enterText(find.byType(TextField), 'F = ma');
      await t.tap(find.byType(FilledButton));
    }
    await until(t, 'prompt() gets its answer', () async => (await read('String(window.said)')).contains('F = ma'));

    await web.runJavaScript('save()');
    await until(t, 'a file the page made reaches the share sheet', () async => shared.files.isNotEmpty);
    expect(shared.files.join(), anyOf('', 'marks.csv text/csv Liya,9'));

    await web.runJavaScript('print()');
    await until(t, 'print() says where printing works', () async => find.text(s.t('pageNoPrint')).evaluate().isNotEmpty);

    await web.runJavaScript("document.getElementById('out').click()");
    await until(t, 'a link to another website opens outside', () async => outside.contains('https://other.example/room'));
    await web.runJavaScript("document.getElementById('blank').click()");
    await until(t, 'a link that wants a new window opens outside', () async => outside.contains('https://window.example/'));
    expect(await read('document.title'), contains('ready'), reason: 'our page is still there');

    if (Platform.isAndroid) expect(await Phone.allow(camera: false, microphone: false), isTrue, reason: 'the Android side answers');
    await t.pumpWidget(const SizedBox());
    expect(missed, isEmpty);
  });

  testWidgets('the labs inside the app start, with nothing from the network', (t) async {
    final s = await state('demo.liya'), pack = LabPack();
    await pack.open();
    for (final (id, lang) in [('pendulum-energy', Lang.en), ('dissection-lab', Lang.en), ('cad-studio', Lang.om), ('titration-lab', Lang.am)]) {
      s.lang = lang;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: LabPage(key: ValueKey(id), state: s, pack: pack, id: id, title: id)));
      if (await until(t, 'the lab $id starts', () async => find.byKey(const Key('lab-picture')).evaluate().isNotEmpty)) {
        for (var n = 0; n < 6; n++) { await t.pump(const Duration(milliseconds: 250)); }
        await picture(t, 'lab-$id');
      }
    }
    await t.pumpWidget(const SizedBox());
    expect(missed, isEmpty);
  });

  testWidgets('the whole app opens for each kind of person, and every place on the bar works', (t) async {
    final routes = RouteTable.parse(await rootBundle.loadString('assets/routes.json'), siteUrl: AppConfig.siteUrl);
    for (final who in ['demo.liya', 'demo.tigist', 'demo.bekele']) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(AskolarApp(state: await state(who), books: BundledBooks(), routes: routes, siteBuilder: (url, _, _) => Text('site:$url')));
      await until(t, 'the bar shows for $who', () async => find.byType(NavigationBar).evaluate().isNotEmpty);
      final places = t.widget<NavigationBar>(find.byType(NavigationBar)).destinations.length;
      for (var i = 0; i < places; i++) {
        final bar = t.getRect(find.byType(NavigationBar));
        await t.tapAt(Offset(bar.left + bar.width * (i + .5) / places, bar.top + 30));
        for (var n = 0; n < 6; n++) { await t.pump(const Duration(milliseconds: 250)); }
        expect(t.takeException(), isNull);
        await picture(t, '${who.split('.').last}-${i + 1}');
      }
    }
    expect(missed, isEmpty);
  });
}
