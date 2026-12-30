// Books in the app's own reader: the page is whole and closed, a book comes through our server or from the publisher and stays on the phone,
// and the library, the reader's screen and the phone's files agree about it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:supademy_mobile/book_pack.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/screens/books.dart';
import 'package:supademy_mobile/screens/reader_page.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:material_ui/material_ui.dart' show Colors, Icons, MaterialApp, Scaffold;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart' show JavaScriptMessage;
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' show WebViewPlatform;

import 'app_test.dart' show liya, makeState;
import 'labs_test.dart' show LabWeb;
import 'page_test.dart' show ListBooks;

Book book(String id, {String url = '', String read = '', String file = '', String title = ''}) =>
    Book.fromJson({'id': id, 'kind': 'textbook', 'subject': 'physics', 'grade': '9', 'title': title.isEmpty ? 'Book $id' : title, 'url': url, 'read_url': read, 'file_path': file});

/// A made-up PDF of a little more than two parts.
final pdf = Uint8List.fromList([...latin1.encode('%PDF-1.7\n'), ...List.generate(partSize * 2 + 700, (i) => i % 251)]);
Uint8List piece(int n) => Uint8List.sublistView(pdf, n * partSize, ((n + 1) * partSize).clamp(0, pdf.length));

/// The phone's folder, in memory: the clock of a widget test does not wait for real files.
class NoFolder extends BookFiles {
  NoFolder() : super(() async => throw UnsupportedError('no folder'));
  final books = <String, Map<int, BookPart>>{}, own = <String, Uint8List>{};
  @override
  Future<BookPart?> part(String name, int n) async => books[name]?[n];
  @override
  Future<void> put(String name, int n, BookPart p) async => (books[name] ??= {})[n] = p;
  @override
  Future<({int have, int of, int size})> count(String name) async => (have: books[name]?.length ?? 0, of: ((books[name]?.values.first.size ?? 0) / partSize).ceil(), size: books[name]?.values.first.size ?? 0);
  @override
  Future<List<String>> names() async => books.keys.toList();
  @override
  Future<void> drop(String name) async => books.remove(name);
  @override
  Future<int> keepOwn(String id, Stream<List<int>> bytes) async => (own[id] = Uint8List.fromList([await for (final b in bytes) ...b])).length;
  @override
  Future<BookPart?> ownPart(String id, int n) async => own[id] == null ? null : (bytes: own[id]!, size: own[id]!.length);
  @override
  Future<void> dropOwn(String id) async => own.remove(id);
}

/// Our server and one publisher, each of which can be away.
class Net {
  bool relay = true, publisher = true, whole = false;
  int relayStatus = 200;
  String relaySays = '';
  final asked = <String>[];
  Uint8List body = pdf;
  late final client = MockClient((r) async {
    asked.add('${r.method} ${r.url} ${r.headers['Range'] ?? ''}'.trim());
    if (r.url.host == 'site.example') {
      if (!relay) throw http.ClientException('away');
      if (relaySays.isNotEmpty) return http.Response(relaySays, relayStatus);
      final n = int.parse(r.url.queryParameters['part']!);
      return http.Response.bytes(piece(n), 200, headers: {'x-book-size': '${pdf.length}'});
    }
    if (!publisher) throw http.ClientException('away');
    if (whole) return http.Response.bytes(body, 200);
    final from = int.parse(RegExp(r'bytes=(\d+)').firstMatch(r.headers['Range']!)!.group(1)!);
    return http.Response.bytes(piece(from ~/ partSize), 206, headers: {'content-range': 'bytes $from-${from + 1}/${pdf.length}'});
  });
  BookDoor door({bool live = true}) => BookDoor(client: client, live: () => live, site: 'https://site.example');
}

/// The same answers without a network's streams, which never end inside the clock of a widget test.
class NearDoor extends BookDoor {
  NearDoor() : super(client: MockClient((_) async => throw http.ClientException('not used')));
  bool away = false;
  @override
  Future<BookPart> part(Book b, int n, {required Future<void> Function(Uint8List all) whole}) async => away ? throw const NoNetwork() : (bytes: piece(n), size: pdf.length);
}

Future<BookShelf> makeShelf(BookFiles files, BookDoor door, {Profile? Function()? owner}) async => BookShelf(await SharedPreferences.getInstance(), files, door: door, owner: owner ?? () => liya);
final langs = {for (final l in Lang.values) l.name: l};
final linked = book('phy', url: 'https://books.example/', read: 'https://books.example/p.pdf');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the pack', () {
    final pack = ReaderPack(read: (p) async => File('assets/reader/$p').readAsStringSync());

    test('the page is whole, names no other address to load from, and a title cannot break it', () async {
      final html = await pack.page(book('a', read: 'https://x.et/a.pdf', title: 'A</script><script>bad()'), lang: 'am', dark: true, memory: '{"books":{}}', voice: true, user: liya);
      expect(html, contains(r'A\u003c/script>\u003cscript>bad()'));
      expect(html, isNot(contains('<!--READ-->')));
      expect(html, isNot(contains('<!--WORDS-->')));
      expect(html, contains('የመጽሐፍ ማንበቢያ'));
      expect(RegExp(r'<(script|iframe)[^>]* src=|<link [^>]*href=|@import').hasMatch(html), isFalse);
      expect(html, contains('id="pdfjs-worker"'));
    });

    test('the packed files are the website\'s own', () {
      final page = File('assets/reader/page.html').readAsStringSync().replaceAll('\r\n', '\n');
      for (final f in ['reader-core', 'reader']) {
        final own = File('../web/assets/js/space/$f.js').readAsStringSync().replaceAll('\r\n', '\n');
        expect(page.contains(own), isTrue, reason: '$f.js changed: run tools/build_mobile_assets.py');
      }
    });

    test('names and tags are those of the website', () {
      // the same numbers as reader.js gives: tag('https://books.example/p.pdf')
      expect(bookTag(''), 5381.toRadixString(36));
      expect(bookTag('a'), ((5381 * 33) ^ 97).toRadixString(36));
      expect(RegExp(r'^askolar-book-phy-[0-9a-z]+$').hasMatch(bookName(linked)), isTrue);
      expect(bookSource(book('a', url: 'https://x.et/a.pdf')), 'https://x.et/a.pdf');
      expect(bookSource(book('a', url: 'https://x.et/a.pdf', read: 'https://y.et/b')), 'https://y.et/b');
      expect(bookSource(book('a', url: 'https://x.et/', file: 'u/a.pdf')), 'u/a.pdf');
      expect('${directLink('https://drive.google.com/file/d/1234567890abc/view?usp=sharing')}', 'https://drive.usercontent.google.com/download?id=1234567890abc&export=download&confirm=t');
      expect('${directLink('https://www.dropbox.com/s/x/a.pdf?dl=0')}', contains('dl=1'));
      expect('${directLink('https://x.et/a.pdf')}', 'https://x.et/a.pdf');
    });
  });

  group('a book comes to the phone', () {
    late Directory dir;
    late BookFiles files;
    setUp(() { dir = Directory.systemTemp.createTempSync('askolar_books'); files = BookFiles(() async => dir); });
    tearDown(() => dir.deleteSync(recursive: true));

    test('through our server, once; afterwards from the phone', () async {
      final net = Net(), s = await makeShelf(files, net.door());
      expect((await s.part(linked, 1)).bytes, piece(1));
      expect(net.asked.single, startsWith('GET https://site.example/api/book?id=phy&part=1&v='));
      net.relay = net.publisher = false;
      expect((await s.part(linked, 1)).size, pdf.length);
      expect(net.asked.length, 1);
      await expectLater(s.part(linked, 0), throwsA(isA<NoNetwork>()));
    });

    test('from the publisher when our server is stopped, or on sample data', () async {
      final net = Net()..relaySays = '<html>paused</html>'..relayStatus = 503, s = await makeShelf(files, net.door());
      expect((await s.part(linked, 0)).bytes, piece(0));
      expect(net.asked.last, 'GET https://books.example/p.pdf bytes=0-${partSize - 1}');
      net.asked.clear();
      expect((await net.door(live: false).part(linked, 2, whole: (_) async {})).bytes, piece(2));
      expect(net.asked.single, contains('books.example'));
    });

    test('a refusal by our server is final, and an uploaded book never goes looking elsewhere', () async {
      final net = Net()..relaySays = '{"error":"That book is not in the library."}'..relayStatus = 404;
      await expectLater(net.door().part(linked, 0, whole: (_) async {}), throwsA(isA<BookRefused>().having((e) => e.status, 'status', 404)));
      net..relaySays = ''..relay = false;
      await expectLater(net.door().part(book('up', url: 'https://books.example/x.pdf', file: 'u/a.pdf'), 0, whole: (_) async {}), throwsA(isA<NoNetwork>()));
      expect(net.asked.where((x) => x.contains('books.example')), isEmpty);
    });

    test('a publisher who sends the whole file sends it once; a web page is not a book', () async {
      final net = Net()..whole = true, s = await makeShelf(files, net.door(live: false));
      expect((await s.part(linked, 0)).bytes, piece(0));
      expect((await s.part(linked, 2)).bytes, piece(2));
      expect(net.asked.length, 1);
      net.body = Uint8List.fromList(utf8.encode('<html>choose a book</html>'));
      await expectLater(s.part(book('other', url: 'https://books.example/o.pdf'), 0), throwsA(isA<BookRefused>().having((e) => e.status, 'status', 415)));
    });

    test('saved whole, counted, kept from being tidied, and taken off', () async {
      final net = Net(), s = await makeShelf(files, net.door()), name = bookName(linked), seen = <double>[];
      s.addListener(() => seen.add(s.coming['phy'] ?? -1));
      expect(await s.save(linked), isTrue);
      expect(s.savedSize(linked), pdf.length);
      expect(seen.where((x) => x > 0), isNotEmpty);
      expect((await files.count(name)).have, 3);
      expect(await files.names(), [name]);
      expect(await s.tidy(name), isFalse);
      await s.unsave(linked);
      expect(s.isSaved(linked), isFalse);
      expect(await files.names(), isEmpty);
    });

    test('a saved book whose files are gone is no longer called saved; a part cut short is fetched again', () async {
      final net = Net(), s = await makeShelf(files, net.door()), name = bookName(linked);
      await s.save(linked);
      final f = File('${dir.path}/books/$name/1');
      f.writeAsBytesSync(f.readAsBytesSync().sublist(0, 10));
      net.asked.clear();
      expect((await s.part(linked, 1)).bytes, piece(1));
      expect(net.asked.length, 1);
      f.deleteSync();
      await s.check();
      expect(s.isSaved(linked), isFalse);
    });

    test('a book that stops on the way is not saved, and can be stopped', () async {
      final net = Net(), s = await makeShelf(files, net.door());
      s.addListener(() { if ((s.coming['phy'] ?? 0) > 0) s.stop(linked); });
      expect(await s.save(linked), isFalse);
      expect((s.isSaved(linked), s.coming.isEmpty), (false, true));
    });

    test('no name reaches outside the folder', () async {
      for (final bad in ['../x', 'askolar-book-../../x', 'askolar-book-A', '']) {
        await expectLater(files.drop(bad), throwsArgumentError);
      }
    });

    test('a PDF of one\'s own is copied, read in parts, and only a PDF is taken', () async {
      final s = await makeShelf(files, Net().door());
      final b = await s.addOwn('My notes.pdf', Stream.value(pdf), pdf.length);
      expect((b.title, b.id.startsWith('device-')), ('My notes', true));
      expect((await s.part(b, 2)).bytes, piece(2));
      await expectLater(s.addOwn('x.pdf', Stream.value(utf8.encode('hello')), 5), throwsA(isA<BookRefused>()));
      expect(Directory('${dir.path}/books').listSync().length, 1);
      await s.remember(jsonEncode({'books': {b.id: {'title': 'My notes', 'n': 9, 'on': 3, 'at': 5}}}));
      await s.forget(s.reading.single);
      expect(s.reading, isEmpty);
      expect(Directory('${dir.path}/books').listSync(), isEmpty);
    });
  });

  group('where somebody stopped', () {
    test('is kept for each person, newest first, and nonsense is not kept', () async {
      Profile? who = liya;
      final s = await makeShelf(NoFolder(), Net().door(), owner: () => who);
      await s.remember(jsonEncode({'books': {'a': {'title': 'A', 'n': 10, 'on': 5, 'at': 1}, 'b': {'title': 'B', 'n': 4, 'on': 1, 'at': 2}, 'c': {'kept': []}}}));
      expect([for (final p in s.reading) '${p.id} ${p.page}/${p.pages}'], ['b 1/4', 'a 5/10']);
      for (final bad in ['', '[]', 'null', '{']) { await s.remember(bad); }
      expect(s.reading.length, 2);
      who = null;
      expect(s.reading, isEmpty);
    });
  });

  group('on the screen', () {
    late AppState s;
    late NoFolder files;
    late NearDoor door;
    late LabWeb web;
    setUp(() async {
      WebViewPlatform.instance = web = LabWeb();
      s = await makeState(user: liya);
      files = NoFolder();
      door = NearDoor();
      s.books = BookShelf(await SharedPreferences.getInstance(), files, door: door, pack: ReaderPack(read: (p) async => '<!--READ-->$p<!--WORDS-->'), owner: () => s.user);
    });
    Future<void> tells(WidgetTester t, Object m) async {
      web.page.line.onMessageReceived(JavaScriptMessage(message: m is String ? m : jsonEncode(m)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 10));
    }

    final links = <String>[];
    Future<void> library(WidgetTester t, {Future<Book?> Function(BookShelf)? pick}) async {
      links.clear();
      await t.pumpWidget(MaterialApp(theme: supademyTheme(Brightness.light), home: Scaffold(body: BooksTab(state: s, source: ListBooks([linked, book('two', url: 'https://x.et/')]), open: (_) async => true, read: (r, _) => links.add(r), openLink: (l, [_ = '']) => links.add(l), pick: pick ?? (_) async => null))));
      await t.pumpAndSettle();
    }

    testWidgets('a book opens in the app, tells where it is, and the library goes on from there', (t) async {
      await library(t);
      expect(find.text(s.t('rdStory')), findsOneWidget);
      expect(find.byKey(const Key('save-book-two')), findsNothing);
      await t.ensureVisible(find.text('Book phy'));
      await t.tap(find.text('Book phy'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect((web.page.base, web.page.html.contains('"id":"phy"'), links.length), (readHome, true, 0));
      await tells(t, {'t': 'ready'});
      await tells(t, {'t': 'ask', 'id': 1, 'call': 'part', 'args': {'id': 'phy', 'part': 2, 'v': 'x'}});
      expect(web.page.scripts.last, startsWith('STEM.appReply(1,true,{"size":${pdf.length},"b64":'));
      await tells(t, {'t': 'memory', 'text': jsonEncode({'books': {'phy': {'title': 'Book phy', 'subject': 'physics', 'n': 20, 'on': 5, 'at': 9}}})});
      // Back asks the reader first; the reader closes itself
      await t.binding.handlePopRoute();
      await t.pump();
      expect(web.page.scripts.last, 'STEM.appBack()');
      expect(find.byType(ReaderPage), findsOneWidget);
      await tells(t, {'t': 'close'});
      await t.pumpAndSettle();
      expect(find.byType(ReaderPage), findsNothing);
      expect(find.text('Page 5 of 20'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('go-on-phy')));
      await t.tap(find.byKey(const Key('go-on-phy')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(ReaderPage), findsOneWidget);
      await tells(t, {'t': 'ready'});
      await tells(t, {'t': 'close'});
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('${s.t('rdForget')}: Book phy'));
      await t.pumpAndSettle();
      await t.tap(find.text(s.t('rdForget')));
      await t.pumpAndSettle();
      expect(find.text(s.t('rdStory')), findsOneWidget);
    });

    testWidgets('the reader is given only the open book, and nothing it was not meant to ask', (t) async {
      await t.pumpWidget(MaterialApp(home: ReaderPage(state: s, shelf: s.books!, book: linked, openLink: (l, [_ = '']) => links.add(l))));
      await t.pump();
      await tells(t, {'t': 'ready'});
      links.clear();
      for (final (call, args) in [('part', {'id': 'other', 'part': 0}), ('part', {'id': 'phy', 'part': 9999}), ('part', null), ('delete', 'x'), ('ai', {'task': 'explain'})]) {
        await tells(t, {'t': 'ask', 'id': 7, 'call': call, 'args': args});
        expect(web.page.scripts.last, startsWith('STEM.appReply(7,false,'), reason: call);
      }
      for (final bad in ['', '[]', '{"t":"ask"}', '{"t":"link","url":"http://x.et"}', '{"t":"go","route":"x y<"}']) { await tells(t, bad); }
      expect(links, isEmpty);
      await tells(t, {'t': 'go', 'route': 'login'});
      expect(links, ['#login']);
      door.away = true;
      await tells(t, {'t': 'ask', 'id': 8, 'call': 'part', 'args': {'id': 'phy', 'part': 0}});
      expect(web.page.scripts.last, contains('"offline":true'));
    });

    testWidgets('a book is saved from the library, shown as such, and taken off again', (t) async {
      await library(t);
      final button = find.byKey(const Key('save-book-phy'));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('${s.t('rdSaved')} · 1 MB'), findsOneWidget);
      expect(find.text(s.t('rdSavedNow')), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('on-phone')));
      await t.tap(find.byKey(const Key('on-phone')));
      await t.pumpAndSettle();
      expect((find.text('Book phy').evaluate().length, find.text('Book two').evaluate().length), (1, 0));
      expect(find.text(s.t('booksCountOne')), findsOneWidget);
      expect(t.widget<Icon>(find.descendant(of: find.byKey(const Key('on-phone')), matching: find.byIcon(Icons.offline_pin))).color, Colors.white);   // on the dark chip
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      await t.tap(find.text(s.t('rdUnsave')));
      await t.pumpAndSettle();
      expect(files.books, isEmpty);
      door.away = true;
      await t.tap(find.text(s.t('clearFilters')));
      await t.pumpAndSettle();
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text(s.t('rdNoSave')), findsOneWidget);
      expect(s.books!.isSaved(linked), isFalse);
    });

    testWidgets('a PDF of one\'s own opens; a wrong file says so; a reader that never starts offers the website', (t) async {
      await library(t, pick: (_) async => BookShelf.own('device-1', 'Notes'));
      await t.tap(find.byKey(const Key('own-pdf')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(web.page.html, contains('"title":"Notes"'));
      await tells(t, {'t': 'ready'});
      await tells(t, {'t': 'close'});
      await t.pumpAndSettle();
      await library(t, pick: (_) async => throw const BookRefused('This file is not a PDF the reader can open.', 415));
      await t.tap(find.byKey(const Key('own-pdf')));
      await t.pumpAndSettle();
      expect(find.text(s.t('rdNoFile')), findsOneWidget);
      await t.ensureVisible(find.text('Book phy'));
      await t.tap(find.text('Book phy'));
      await t.pump();
      await t.pump(const Duration(seconds: 26));
      expect(find.text(s.t('rdNoStart')), findsOneWidget);
      await t.tap(find.text(s.t('rdOnSite')));
      await t.pumpAndSettle();
      expect(links, ['#read/phy']);
    });

    testWidgets('fits a small phone in every language with large letters', (t) async {
      t.view..physicalSize = const Size(320, 568)..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await s.books!.remember(jsonEncode({'books': {'phy': {'title': 'A very long title of a physics book for the ninth grade', 'n': 250, 'on': 125, 'at': 9}}, 'days': {}}));
      for (final l in ['en', 'am', 'om']) {
        await t.pumpWidget(const SizedBox());
        await s.setLang(langs[l]!);
        await t.pumpWidget(MaterialApp(home: MediaQuery(data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.5)), child: Scaffold(body: BooksTab(state: s, source: ListBooks([linked]))))));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: l);
      }
    });
  });
}
