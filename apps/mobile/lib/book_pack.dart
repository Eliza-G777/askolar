/// Books in the app: the website's reader, packed (tools/build_mobile_reader.py), and what it needs from the phone. The reader's page has
/// no login in it and uses no network: the parts of a book, the AI help and where somebody stopped reading are asked of the app here.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

/// The address the packed reader believes it has. It is nobody's (RFC 2606): see [labHome] in lab_pack.dart.
const readHome = 'https://read.askolar.invalid/';

/// A book travels and is kept in parts of this size, as on the website (netlify/lib/pdf-source.mjs, PART).
const partSize = 524288;
const _biggest = 300 * 1024 * 1024, _biggestAtOnce = 60 * 1024 * 1024;

/// Where a book's PDF comes from, by the website's rule: a file in our storage, the link the team gave, or a link straight to a PDF.
String bookSource(Book b) => b.filePath.isNotEmpty ? b.filePath : b.readUrl.isNotEmpty ? b.readUrl : (b.readable ? b.url : '');

/// The same short tag as the website's (reader.js, pdf-source.mjs): a changed link is another book on the phone.
String bookTag(String s) {
  var h = 5381;
  for (final c in s.runes) {
    h = ((h * 33) ^ c) & 0xFFFFFFFF;
  }
  return h.toRadixString(36);
}

/// The name of a book's folder on the phone, and of the reader's store for it.
String bookName(Book b) => 'askolar-book-${b.id}-${bookTag(bookSource(b))}';
final _name = RegExp(r'^askolar-book-[a-z0-9-]{1,80}$');

/// A link people copy from a file service opens a page about the file; this is the address of the file itself (pdf-source.mjs, direct).
Uri directLink(String link) {
  final u = Uri.parse(link);
  if (const {'drive.google.com', 'docs.google.com'}.contains(u.host)) {
    final id = RegExp(r'/file/d/([\w-]{10,})').firstMatch(u.path)?.group(1) ?? u.queryParameters['id'];
    if (id != null) return Uri.https('drive.usercontent.google.com', '/download', {'id': id, 'export': 'download', 'confirm': 't'});
  }
  if (u.host == 'dropbox.com' || u.host.endsWith('.dropbox.com')) return u.replace(queryParameters: {...u.queryParameters, 'dl': '1'}..remove('raw'));
  return u;
}

/// The reader's page, packed inside the app.
class ReaderPack {
  ReaderPack({Future<String> Function(String path)? read}) : _read = read ?? ((p) => rootBundle.loadString('assets/reader/$p', cache: false));
  final Future<String> Function(String path) _read;

  /// The whole page for one book. [voice]: the phone reads aloud for the page (Android's web view has no voice of its own).
  Future<String> page(Book b, {required String lang, required bool dark, required String memory, required bool voice, Profile? user}) async {
    final parts = await Future.wait([_read('page.html'), if (lang != 'en') _read('$lang.js')]);
    final settings = jsonEncode({
      'book': {'id': b.id, 'title': b.title, 'subject': b.subject, 'url': b.url, 'read_url': b.readUrl, 'file_path': b.filePath, 'lang': b.lang, 'status': 'approved'},
      'lang': lang, 'dark': dark, 'memory': memory, 'voice': voice,
      'user': user == null ? null : {'id': user.id, 'username': user.username, 'full_name': user.fullName, 'role': user.role},
    }).replaceAll('<', r'\u003c');   // a title can never end the script it stands in
    return parts.first
        .replaceFirst('<!--READ-->', '<script>window.READ=$settings;</script>')
        .replaceFirst('<!--WORDS-->', parts.length > 1 ? '<script>\n${parts[1]}\n</script>' : '');
  }
}

/// A book that will not come, with words the reader's page can show and translate.
class BookRefused implements Exception {
  const BookRefused(this.text, [this.status = 502]);
  final String text;
  final int status;
  @override
  String toString() => text;
}

typedef BookPart = ({Uint8List bytes, int size});

const _slow = 'The book could not be fetched. Try again in a minute.', _notPdf = 'The link opens a web page, not a PDF. Use the address of the PDF file itself.';

/// Fetches the parts of a book: through Supademy's own server when the app is connected, and from the publisher when that server does not
/// answer (or the app runs on sample data), so one of the two is enough.
class BookDoor {
  BookDoor({http.Client? client, bool Function()? live, String? site}) : _http = client ?? http.Client(), _live = live ?? (() => AppConfig.live), _site = site ?? AppConfig.siteUrl;
  final http.Client _http;
  final bool Function() _live;
  final String _site;

  /// One part. A publisher who can only send the whole file sends it once: [whole] is then given all of it, to keep.
  Future<BookPart> part(Book b, int n, {required Future<void> Function(Uint8List all) whole}) async {
    final link = b.readUrl.isNotEmpty ? b.readUrl : b.url, can = b.filePath.isEmpty && link.startsWith('https://');
    if (!_live()) return can ? _publisher(link, n, whole) : throw const BookRefused(_slow);
    try {
      return await _relay(b, n);
    } on BookRefused catch (e) {
      if (!can || (e.status >= 400 && e.status < 500)) rethrow;   // the server knows this book and said why
      try { return await _publisher(link, n, whole); } on BookRefused { rethrow; } catch (_) { throw e; }
    } on NoNetwork {
      if (!can) rethrow;
      return _publisher(link, n, whole);
    }
  }

  Future<http.StreamedResponse> _send(http.Request r, Duration wait) async {
    try {
      return await _http.send(r).timeout(wait);
    } catch (e) {
      if (isNetworkProblem(e) || e is TimeoutException) throw const NoNetwork();
      rethrow;
    }
  }

  Future<Uint8List> _all(http.StreamedResponse r, int most) async {
    final out = BytesBuilder(copy: false);
    try {
      await for (final c in r.stream.timeout(const Duration(seconds: 30))) {
        out.add(c);
        if (out.length > most) throw const BookRefused('This book is too large for the reader (more than 300 MB).', 413);
      }
    } on BookRefused {
      rethrow;
    } catch (_) {
      throw const NoNetwork();
    }
    return out.takeBytes();
  }

  Future<BookPart> _relay(Book b, int n) async {
    final r = await _send(http.Request('GET', Uri.parse('$_site/api/book').replace(queryParameters: {'id': b.id, 'part': '$n', 'v': bookTag(bookSource(b))})), const Duration(seconds: 30));
    final size = int.tryParse(r.headers['x-book-size'] ?? '') ?? 0, bytes = await _all(r, partSize + 4096);
    if (r.statusCode == 200 && size > 0) return (bytes: bytes, size: size);
    Object? said;
    try { said = (jsonDecode(utf8.decode(bytes)) as Map)['error']; } catch (_) {}
    // without words of ours the answer is not from our server's own code: a stopped site, a Wi-Fi's login page
    throw said is String ? BookRefused(said, r.statusCode) : const BookRefused(_slow, 503);
  }

  Future<BookPart> _publisher(String link, int n, Future<void> Function(Uint8List) whole) async {
    final from = n * partSize;
    final r = await _send(http.Request('GET', directLink(link))..headers.addAll({'Range': 'bytes=$from-${from + partSize - 1}', 'Accept': 'application/pdf,*/*', 'Accept-Encoding': 'identity'}), const Duration(seconds: 30));
    final at = RegExp(r'^bytes (\d+)-\d+/(\d+)$').firstMatch(r.headers['content-range'] ?? '');
    if (r.statusCode == 206 && at != null && int.parse(at.group(1)!) == from) {
      final size = int.parse(at.group(2)!), bytes = await _all(r, partSize);
      if (size > _biggest) throw const BookRefused('This book is too large for the reader (more than 300 MB).', 413);
      if (n == 0) _mustBePdf(bytes);
      return (bytes: bytes, size: size);
    }
    if (r.statusCode != 200) throw const BookRefused('The publisher’s website did not send the book properly.');
    final all = await _all(r, _biggestAtOnce);
    _mustBePdf(all);
    await whole(all);
    if (from >= all.length) throw const BookRefused('There is no such part of this book.', 416);
    return (bytes: Uint8List.sublistView(all, from, (from + partSize).clamp(0, all.length)), size: all.length);
  }

  static void _mustBePdf(Uint8List b) {
    if (!latin1.decode(Uint8List.sublistView(b, 0, b.length.clamp(0, 1024))).contains('%PDF-')) throw const BookRefused(_notPdf, 415);
  }

  /// The reader's AI help (mode "read" in netlify/functions/tutor.mjs), for a signed-in person.
  Future<Object?> ai(Map<String, Object?> body, {required String token}) async {
    final r = await _send(http.Request('POST', Uri.parse('$_site/api/tutor'))
      ..headers.addAll({'Content-Type': 'application/json', 'x-brana-auth': token})
      ..body = jsonEncode({...body, 'mode': 'read'}), const Duration(seconds: 45));
    Object? out;
    try { out = jsonDecode(utf8.decode(await _all(r, 1024 * 1024))); } on NoNetwork { rethrow; } catch (_) {}
    if (out is Map && out['error'] is String) throw BookRefused('${out['error']}', r.statusCode);
    if (r.statusCode != 200 || out is! Map) throw const BookRefused('The AI tutor could not be reached. Check your internet connection and try again.');
    return out;
  }
}

/// The files of the books on this phone: one folder for each book, with the parts read so far.
class BookFiles {
  BookFiles(this._folder);
  final Future<Directory> Function() _folder;

  Future<Directory> _dir(String name) async {
    if (!_name.hasMatch(name)) throw ArgumentError(name);
    return Directory('${(await _folder()).path}/books/$name');
  }

  Future<File> _own(String id) async => File('${(await _folder()).path}/books/own-$id.pdf');

  Future<BookPart?> part(String name, int n) async {
    final d = await _dir(name), f = File('${d.path}/$n'), s = File('${d.path}/size');
    if (!await f.exists() || !await s.exists()) return null;
    final size = int.tryParse(await s.readAsString()) ?? 0, bytes = await f.readAsBytes();
    // a part cut short (the phone was full, or switched off while writing) is fetched again
    if (size <= 0 || bytes.length != (size - n * partSize).clamp(0, partSize)) return null;
    return (bytes: bytes, size: size);
  }

  // one at a time: two parts that arrive together must not both start the folder
  Future<void> _last = Future.value();
  Future<void> put(String name, int n, BookPart p) => _last = _last.catchError((Object _) {}).then((_) => _put(name, n, p));

  Future<void> _put(String name, int n, BookPart p) async {
    final d = await (await _dir(name)).create(recursive: true), s = File('${d.path}/size');
    if (await s.exists() && await s.readAsString() != '${p.size}') {   // the publisher put another file at the same address
      await d.delete(recursive: true);
      await d.create(recursive: true);
    }
    if (!await s.exists()) await s.writeAsString('${p.size}', flush: true);
    final t = File('${d.path}/$n.new');
    await t.writeAsBytes(p.bytes, flush: true);
    await t.rename('${d.path}/$n');
  }

  /// How many parts are here, of how many, and the size of the whole book (0 when nothing is known).
  Future<({int have, int of, int size})> count(String name) async {
    final d = await _dir(name), s = File('${d.path}/size');
    if (!await s.exists()) return (have: 0, of: 0, size: 0);
    final size = int.tryParse(await s.readAsString()) ?? 0;
    final have = await d.list().where((e) => e is File && int.tryParse(e.uri.pathSegments.last) != null).length;
    return (have: have, of: (size / partSize).ceil(), size: size);
  }

  Future<List<String>> names() async {
    final d = Directory('${(await _folder()).path}/books');
    if (!await d.exists()) return const [];
    return [await for (final e in d.list()) if (e is Directory && _name.hasMatch(e.path.split(RegExp(r'[/\\]')).last)) e.path.split(RegExp(r'[/\\]')).last];
  }

  Future<void> drop(String name) async {
    final d = await _dir(name);
    if (await d.exists()) await d.delete(recursive: true);
  }

  Future<int> keepOwn(String id, Stream<List<int>> bytes) async {
    final f = await _own(id);
    await f.parent.create(recursive: true);
    final out = f.openWrite();
    try { await out.addStream(bytes); } finally { await out.close(); }
    return f.length();
  }

  Future<BookPart?> ownPart(String id, int n) async {
    final f = await _own(id);
    if (!await f.exists()) return null;
    final r = await f.open();
    try {
      final size = await r.length(), from = n * partSize;
      if (from >= size) return null;
      await r.setPosition(from);
      return (bytes: await r.read(partSize), size: size);
    } finally {
      await r.close();
    }
  }

  Future<void> dropOwn(String id) async {
    final f = await _own(id);
    if (await f.exists()) await f.delete();
  }
}

/// Where somebody stopped in a book.
class BookPlace {
  const BookPlace({required this.id, required this.title, required this.subject, required this.page, required this.pages, required this.at});
  final String id, title, subject;
  final int page, pages, at;
  bool get own => id.startsWith('device-');
  double get share => pages < 1 ? 0 : (page / pages).clamp(0, 1).toDouble();
}

/// The books of the person using the app: where they stopped, which books are saved on the phone, and their own PDFs. The parts of the last
/// few books read stay too (the reader decides, as on the website); a book saved on purpose stays until it is taken off.
class BookShelf extends ChangeNotifier {
  BookShelf(this._prefs, this.files, {required this.owner, BookDoor? door, ReaderPack? pack}) : door = door ?? BookDoor(), pack = pack ?? ReaderPack();
  final SharedPreferences _prefs;
  final BookFiles files;
  final BookDoor door;
  final ReaderPack pack;
  final Profile? Function() owner;

  String get _who => owner()?.id ?? 'guest';
  static const _keptKey = 'books.kept';

  /// Books on their way to the phone, with how much has come (0 to 1).
  final coming = <String, double>{};
  final _stop = <String>{};

  /// The reader's own memory for this person, as it wrote it (reader.js, `askRead:`).
  String get memory => _prefs.getString('books.read.$_who') ?? '{}';

  Map<String, Object?> _memory() {
    try { return (jsonDecode(memory) as Map).cast<String, Object?>(); } catch (_) { return {}; }
  }

  Future<void> remember(String text) async {
    if (text.length > 600000) return;
    try { if (jsonDecode(text) is! Map) return; } catch (_) { return; }
    await _prefs.setString('books.read.$_who', text);
    notifyListeners();
  }

  /// Books somebody is reading, the newest first.
  List<BookPlace> get reading {
    final all = _memory()['books'];
    if (all is! Map) return const [];
    final out = <BookPlace>[];
    for (final e in all.entries) {
      final b = e.value;
      if (b is! Map || b['n'] is! num || b['at'] is! num) continue;
      out.add(BookPlace(id: '${e.key}', title: '${b['title'] ?? ''}', subject: '${b['subject'] ?? 'all'}', page: (b['on'] as num? ?? 1).toInt(), pages: (b['n'] as num).toInt(), at: (b['at'] as num).toInt()));
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  /// Minutes read today: the reader counts them (its goal is ten).
  int get minutesToday {
    final d = DateTime.now(), days = _memory()['days'], key = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    return days is Map && days[key] is num ? (days[key] as num) ~/ 60 : 0;
  }

  /// Saved books and their size in bytes, by folder name.
  Map<String, int> get _kept {
    try { return (jsonDecode(_prefs.getString(_keptKey) ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())); } catch (_) { return {}; }
  }

  int? savedSize(Book b) => _kept[bookName(b)];
  bool isSaved(Book b) => _kept.containsKey(bookName(b));
  Future<void> _markKept(String name, int? size) async {
    final m = _kept;
    size == null ? m.remove(name) : m[name] = size;
    await _prefs.setString(_keptKey, jsonEncode(m));
    notifyListeners();
  }

  /// After a start: a saved book whose files the phone took away is no longer called saved.
  Future<void> check() async {
    for (final name in _kept.keys) {
      try {
        final c = await files.count(name);
        if (c.of == 0 || c.have < c.of) await _markKept(name, null);
      } catch (_) {}
    }
  }

  /// One part of a book: from the phone when it is here, otherwise from the internet, and then kept.
  Future<BookPart> part(Book b, int n) async {
    if (b.id.startsWith('device-')) return await files.ownPart(b.id, n) ?? (throw const BookRefused('This file is no longer on the phone. Choose it again.', 404));
    final name = bookName(b);
    try { final had = await files.part(name, n); if (had != null) return had; } catch (_) {}
    // a full phone must not stop somebody from reading
    final got = await door.part(b, n, whole: (all) async {
      try {
        for (var i = 0; i * partSize < all.length; i++) {
          await files.put(name, i, (bytes: Uint8List.sublistView(all, i * partSize, ((i + 1) * partSize).clamp(0, all.length)), size: all.length));
        }
      } catch (_) {}
    });
    try { await files.put(name, n, got); } catch (_) {}
    return got;
  }

  /// Brings the whole book to the phone. False when it was stopped on the way.
  Future<bool> save(Book b) async {
    if (coming.containsKey(b.id)) return false;
    final name = bookName(b);
    _stop.remove(b.id);
    coming[b.id] = 0;
    notifyListeners();
    try {
      final first = await part(b, 0), of = (first.size / partSize).ceil();
      coming[b.id] = 1 / of;
      notifyListeners();
      // three at a time: quick, and kind to a weak connection
      var next = 1;
      Future<void> line() async {
        while (next < of && !_stop.contains(b.id)) {
          await part(b, next++);
          coming[b.id] = ((coming[b.id] ?? 0) + 1 / of).clamp(0, 1).toDouble();
          notifyListeners();
        }
      }
      await Future.wait([for (var i = 0; i < 3; i++) line()]);
      if (_stop.contains(b.id)) return false;
      final c = await files.count(name);
      if (c.have < c.of || c.of == 0) throw const BookRefused('There is not enough space on this device.', 507);
      await _markKept(name, c.size);
      return true;
    } finally {
      coming.remove(b.id);
      _stop.remove(b.id);
      notifyListeners();
    }
  }

  void stop(Book b) => _stop.add(b.id);

  Future<void> unsave(Book b) async {
    await _markKept(bookName(b), null);
    await files.drop(bookName(b));
  }

  /// The reader's page asks for a book's parts to go, to make room. One saved on purpose stays.
  Future<bool> tidy(String name) async {
    if (_kept.containsKey(name)) return false;
    await files.drop(name);
    return true;
  }

  /// The reader's own "Save the whole book" button fetched every part: from now on it is a saved book here too.
  Future<int> counted(String name, Book open) async {
    final c = await files.count(name);
    if (name == bookName(open) && c.of > 0 && c.have >= c.of && !_kept.containsKey(name)) await _markKept(name, c.size);
    return c.have;
  }

  /// A PDF of the person's own, copied into the app so it opens again.
  Future<Book> addOwn(String fileName, Stream<List<int>> bytes, int size) async {
    if (size > _biggest) throw const BookRefused('This book is too large for the reader (more than 300 MB).', 413);
    final title = fileName.replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '').trim(), id = 'device-${bookTag('$title$size')}';
    try {
      await files.keepOwn(id, bytes);
    } on FileSystemException {
      await files.dropOwn(id);
      throw const BookRefused('There is not enough space on this device.', 507);
    }
    final p = await files.ownPart(id, 0);
    if (p == null || !latin1.decode(Uint8List.sublistView(p.bytes, 0, p.bytes.length.clamp(0, 1024))).contains('%PDF-')) {
      await files.dropOwn(id);
      throw const BookRefused('This file is not a PDF the reader can open.', 415);
    }
    return own(id, title.isEmpty ? 'My PDF' : title);
  }

  static Book own(String id, String title) => Book(id: id, kind: 'guide', subject: 'all', grade: 'all', title: title, url: '', readUrl: 'device');

  /// Takes a book out of "Go on reading"; a PDF of the person's own leaves the phone with it.
  Future<void> forget(BookPlace p) async {
    final m = _memory(), all = m['books'];
    if (all is Map) all.remove(p.id);
    await _prefs.setString('books.read.$_who', jsonEncode(m));
    if (p.own) await files.dropOwn(p.id);
    notifyListeners();
  }
}
