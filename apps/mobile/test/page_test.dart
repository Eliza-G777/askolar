// The website pages shown inside the app: which addresses stay in it, the page's questions, files, camera and printing.
// A stand-in takes the place of the real web view here; integration_test/phone_test.dart does the same on a real iPhone and Android screen.
import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/page_tools.dart';
import 'package:supademy_mobile/screens/books.dart';
import 'package:supademy_mobile/screens/shell.dart' show SiteBack;
import 'package:supademy_mobile/screens/site_tab.dart';
import 'package:supademy_mobile/services.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AlertDialog, MaterialApp, Scaffold;
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'app_test.dart' show FakeSharer, liya, makeState;

const site = 'https://supademy.netlify.app';

class FakeDelegate extends PlatformNavigationDelegate {
  FakeDelegate(super.params) : super.implementation();
  NavigationRequestCallback? onNavigation;
  PageEventCallback? started, finished;
  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback f) async => onNavigation = f;
  @override
  Future<void> setOnPageStarted(PageEventCallback f) async => started = f;
  @override
  Future<void> setOnPageFinished(PageEventCallback f) async => finished = f;
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback f) async {}
}

class FakePage extends PlatformWebViewController {
  FakePage(super.params) : super.implementation();
  late FakeDelegate delegate;
  final loaded = <String>[], scripts = <String>[];
  String at = '$site/#labs';
  late Future<void> Function(JavaScriptAlertDialogRequest) alert;
  late Future<bool> Function(JavaScriptConfirmDialogRequest) confirm;
  late Future<String> Function(JavaScriptTextInputDialogRequest) prompt;
  void Function(PlatformWebViewPermissionRequest)? media;
  late JavaScriptChannelParams line;
  @override
  Future<void> loadRequest(LoadRequestParams p) async => loaded.add('${p.uri}');
  @override
  Future<String?> currentUrl() async => at;
  @override
  Future<bool> canGoBack() async => false;
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate d) async => delegate = d as FakeDelegate;
  @override
  Future<void> runJavaScript(String s) async => scripts.add(s);
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams p) async => line = p;
  @override
  Future<void> setJavaScriptMode(JavaScriptMode m) async {}
  @override
  Future<void> setOnPlatformPermissionRequest(void Function(PlatformWebViewPermissionRequest) f) async => media = f;
  @override
  Future<void> setOnJavaScriptAlertDialog(Future<void> Function(JavaScriptAlertDialogRequest) f) async => alert = f;
  @override
  Future<void> setOnJavaScriptConfirmDialog(Future<bool> Function(JavaScriptConfirmDialogRequest) f) async => confirm = f;
  @override
  Future<void> setOnJavaScriptTextInputDialog(Future<String> Function(JavaScriptTextInputDialogRequest) f) async => prompt = f;
}

class FakeView extends PlatformWebViewWidget {
  FakeView(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class FakeWeb extends WebViewPlatform {
  late FakePage page;
  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams p) => page = FakePage(p);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams p) => FakeDelegate(p);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams p) => FakeView(p);
}

class FakeAsk extends PlatformWebViewPermissionRequest {
  FakeAsk(Set<WebViewPermissionResourceType> types) : super(types: types);
  final _said = <String>[];
  String get answer => _said.join();
  @override
  Future<void> grant() async => _said.add('yes');
  @override
  Future<void> deny() async => _said.add('no');
}

class ListBooks implements BookSource {
  ListBooks(this.list);
  final List<Book> list;
  @override
  Future<List<Book>> load() async => list;
}

void main() {
  group('where an address opens', () {
    PageLink go(String u, {bool main = true}) => pageLink(u, mainFrame: main, home: 'supademy.netlify.app');

    test('only Supademy takes the whole page', () {
      expect(go('$site/#my/learn'), PageLink.here);
      for (final u in ['https://phet.colorado.edu/', 'http://example.org/', 'https://supademy.netlify.app.evil.example/', 'mailto:a@b.et', 'tel:+251911', 'sms:123']) {
        expect(go(u), PageLink.outside, reason: u);
      }
      for (final u in ['javascript:alert(1)', 'file:///etc/hosts', 'intent://x#Intent;end', 'about:blank', 'data:text/html,hi', 'blob:$site/1', 'askolar://home', 'not an address %%']) {
        expect(go(u), PageLink.stop, reason: u);
      }
      expect(go('https://supademy.netlify.app@evil.example/'), PageLink.outside);
      expect(go('https://me:pw@supademy.netlify.app/'), PageLink.outside);
    });

    test('a frame inside our page loads (videos, live classes, labs of other sites), but never a file or a script', () {
      for (final u in ['https://www.youtube-nocookie.com/embed/x', 'about:srcdoc', 'about:blank', 'blob:$site/1', 'data:text/html,hi']) {
        expect(go(u, main: false), PageLink.here, reason: u);
      }
      for (final u in ['http://example.org/', 'file:///etc/hosts', 'javascript:1']) {
        expect(go(u, main: false), PageLink.stop, reason: u);
      }
    });

    test('only our pages and a student\'s own page may ask questions', () {
      bool ask(String u) => mayAsk(u, home: 'supademy.netlify.app');
      expect([ask('$site/'), ask('about:srcdoc'), ask('')], [true, true, true]);
      expect([ask('https://other.example/'), ask('http://supademy.netlify.app/'), ask('https://supademy.netlify.app.evil.example/')], [false, false, false]);
    });
  });

  test('what a file button accepts', () {
    String of(List<String> a) { final w = WantedFiles.of(a); return '${w.photos} ${w.files} ${w.mimeTypes} ${w.extensions}'; }
    expect(of(['image/*']), 'true false [image/*] []');
    expect(of(['image/png,image/jpeg', ' image/webp']), 'true false [image/png, image/jpeg, image/webp] []');
    expect(of(['application/pdf', '.pdf']), 'false true [application/pdf] [pdf]');
    expect(of(['image/*', '.pdf']), 'true true [image/*] [pdf]');
    expect(of(['']), 'true true [] []');
    expect(of([]), 'true true [] []');
    expect(of(['.JPG']), 'true false [] [jpg]');
  });

  test('messages from a page: files, printing, and nothing else', () {
    final ok = readPageMessage(jsonEncode({'kind': 'file', 'name': 'marks.csv', 'data': 'data:text/csv;base64,${base64Encode(utf8.encode('a,b'))}'}));
    expect(ok, isA<PageHandsFile>());
    final f = (ok as PageHandsFile).file;
    expect('${f.name} ${f.type} ${utf8.decode(f.bytes)}', 'marks.csv text/csv a,b');
    expect(readPageMessage('{"kind":"print"}'), isA<PagePrints>());
    expect(readPageMessage('{"kind":"fileFailed"}'), isA<PageFileFailed>());
    expect(readPageMessage('{"kind":"file","name":"x","data":"data:;base64,"}'), isA<PageFileFailed>());
    expect(readPageMessage('{"kind":"file","name":"x","data":"https://evil.example"}'), isA<PageFileFailed>());
    expect(readPageMessage('{"kind":"delete everything"}'), isNull);
    expect(readPageMessage('[1]'), isNull);
    expect(readPageMessage('not json'), isA<PageFileFailed>());
  });

  test('a file name never leaves its folder', () {
    expect(safeFileName('../../etc/passwd'), 'passwd');
    expect(safeFileName(r'C:\Windows\x.csv'), 'x.csv');
    expect(safeFileName('..'), 'supademy');
    expect(safeFileName('.hidden'), 'hidden');
    expect(safeFileName('ውጤት 9A.csv'), 'ውጤት 9A.csv');
    expect(safeFileName('a:b|c?.png'), 'abc.png');
    final long = safeFileName('${'x' * 200}.csv');
    expect('${long.length} ${long.endsWith('.csv')}', '80 true');
  });

  group('the page on screen', () {
    final web = FakeWeb();
    late List<Uri> outside;
    late FakeSharer sharer;
    final asked = <Object?>[];
    var allow = true;

    Future<FakePage> open(WidgetTester t) async {
      WebViewPlatform.instance = web;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, (c) async { asked.add('${c.method} ${c.arguments ?? ''}'.trim()); return allow; });
      outside = [];
      asked.clear();
      allow = true;
      sharer = FakeSharer();
      final s = await makeState(user: liya);
      s.sharer = sharer;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SiteTab(url: '$site/#labs', state: s, back: SiteBack(), openOutside: (u) async => outside.add(u)))));
      await t.pump();
      web.page.delegate.finished!('$site/#labs');
      await t.pump();
      return web.page;
    }

    Future<void> close(WidgetTester t) async => t.pumpWidget(const SizedBox());   // stops the login timer

    testWidgets('loads the page, teaches it to hand over files, and sends other websites out', (t) async {
      final p = await open(t);
      expect(p.loaded, ['$site/#labs']);
      expect(p.scripts, contains(pageHelperScript));
      Future<NavigationDecision> ask(String u, bool main) async => p.delegate.onNavigation!(NavigationRequest(url: u, isMainFrame: main));
      expect(await ask('$site/#books', true), NavigationDecision.navigate);
      expect(await ask('https://meet.example/room', false), NavigationDecision.navigate);
      expect(outside, isEmpty);
      expect(await ask('https://meet.example/room', true), NavigationDecision.prevent);
      expect(await ask('javascript:1', true), NavigationDecision.prevent);
      expect('$outside', '[https://meet.example/room]');
      p.scripts.clear();
      p.delegate.finished!('https://other.example/');
      await t.pump();
      expect(p.scripts, isEmpty, reason: 'another website never gets our script');
      await close(t);
    });

    testWidgets('the page\'s questions are asked, and always answered', (t) async {
      final p = await open(t);
      final yes = p.confirm(const JavaScriptConfirmDialogRequest(message: 'Delete this draft?', url: '$site/'));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 3));
      expect(find.text('Delete this draft?'), findsOneWidget);
      await t.tap(find.text('OK'));
      expect(await yes, true);
      await t.pump(const Duration(seconds: 1));

      final no = p.confirm(const JavaScriptConfirmDialogRequest(message: 'Sure?', url: '$site/'));
      await t.pump(const Duration(seconds: 1));
      await t.tapAt(const Offset(5, 5));   // beside the box
      await t.pump(const Duration(seconds: 1));
      expect(await no, false);

      final words = p.prompt(const JavaScriptTextInputDialogRequest(message: 'Write on the whiteboard', url: '$site/', defaultText: 'old'));
      await t.pump(const Duration(seconds: 1));
      await t.enterText(find.byKey(const Key('page-answer')), 'F = ma');
      await t.tap(find.text('OK'));
      expect(await words, 'F = ma');
      await t.pump(const Duration(seconds: 1));

      final told = p.alert(const JavaScriptAlertDialogRequest(message: 'Saved', url: '$site/'));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('OK'));
      await told;
      await t.pump(const Duration(seconds: 1));

      expect(await p.confirm(const JavaScriptConfirmDialogRequest(message: 'Your Supademy password?', url: 'https://ads.example/')), false);
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(AlertDialog), findsNothing);
      await close(t);
      expect(await p.confirm(const JavaScriptConfirmDialogRequest(message: 'Late', url: '$site/')), false);
    });

    testWidgets('camera and microphone: Android is asked, only for our own page', (t) async {
      final p = await open(t);
      final mic = FakeAsk({WebViewPermissionResourceType.microphone});
      p.media!(mic);
      await t.pump();
      expect('${mic.answer} $asked', 'yes [allow {camera: false, microphone: true}]');

      allow = false;
      final both = FakeAsk({WebViewPermissionResourceType.microphone, WebViewPermissionResourceType.camera});
      p.media!(both);
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 400)); }   // the note slides in
      expect(both.answer, 'no');
      expect(find.textContaining('not allowed'), findsOneWidget);
      await t.tap(find.text('Open settings'));
      await t.pump();
      expect(asked.last, 'settings');

      allow = true;
      asked.clear();
      p.delegate.started!('https://other.example/');
      await t.pump();
      final other = FakeAsk({WebViewPermissionResourceType.camera});
      p.media!(other);
      await t.pump();
      expect('${other.answer} $asked', 'no []');
      await close(t);
    });

    testWidgets('a file the page made goes to the share sheet; printing says where it works', (t) async {
      final dir = Directory.systemTemp.createTempSync('askolar');
      addTearDown(() => dir.deleteSync(recursive: true));
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
      final p = await open(t);
      final msg = jsonEncode({'kind': 'file', 'name': '../marks.csv', 'data': 'data:text/csv;base64,${base64Encode(utf8.encode('Liya,9'))}'});
      await t.runAsync(() async {
        p.line.onMessageReceived(JavaScriptMessage(message: msg));
        for (var i = 0; i < 50 && sharer.files.isEmpty; i++) { await Future<void>.delayed(const Duration(milliseconds: 40)); }
      });
      expect(sharer.files.single, endsWith('page-files/marks.csv|text/csv|6'));
      p.line.onMessageReceived(const JavaScriptMessage(message: '{"kind":"print"}'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.textContaining('Printing works on a computer'), findsOneWidget);
      p.delegate.started!('https://other.example/');
      await t.pump();
      await t.runAsync(() async { p.line.onMessageReceived(JavaScriptMessage(message: msg)); await Future<void>.delayed(const Duration(milliseconds: 200)); });
      expect(sharer.files.length, 1, reason: 'another website cannot hand us files');
      await close(t);
    });
  });

  group('books that open in our reader', () {
    Book b(String id, {String url = '', String read = '', String file = ''}) => Book.fromJson({'id': id, 'kind': 'textbook', 'subject': 'physics', 'grade': '9', 'title': 'Book $id', 'url': url, 'read_url': read, 'file_path': file});

    test('the same rule as the website', () {
      expect(b('a', url: 'https://x.et/book.pdf').readable, true);
      expect(b('a', url: 'https://x.et/book.PDF?v=2').readable, true);
      expect(b('a', url: 'https://x.et/', read: 'https://y.et/file').readable, true);
      expect(b('a', file: 'u1/book.pdf').readable, true);
      expect(b('a', url: 'https://x.et/').readable, false);
      expect(b('a', url: 'http://x.et/book.pdf').readable, false);
      expect(b('a/../b', url: 'https://x.et/book.pdf').readable, false);
      expect(filterBooks([b('a', file: 'u1/book.pdf'), b('b')]).map((x) => x.id), ['a']);
    });

    testWidgets('they open inside the app, the others outside', (t) async {
      final s = await makeState(user: liya), inside = <String>[], out = <String>[];
      await t.pumpWidget(MaterialApp(home: Scaffold(body: BooksTab(state: s, source: ListBooks([b('one', url: 'https://x.et/one.pdf'), b('two', url: 'https://x.et/')]),
          open: (x) async { out.add(x.id); return true; }, read: (r, title) => inside.add('$r $title')))));
      await t.pumpAndSettle();
      expect(find.text('Read here'), findsOneWidget);
      await t.tap(find.text('Book one'));
      await t.tap(find.text('Book two'));
      await t.pump();
      expect('$inside $out', '[#read/one Book one] [two]');
    });
  });
}
