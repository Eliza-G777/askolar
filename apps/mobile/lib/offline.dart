import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Where saved answers live: files on the phone, memory in tests.
abstract class OfflineStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> clear();
}

class MemoryStore implements OfflineStore {
  final map = <String, String>{};
  @override
  Future<String?> read(String name) async => map[name];
  @override
  Future<void> write(String name, String value) async => map[name] = value;
  @override
  Future<void> clear() async => map.clear();
}

/// One file per saved answer, in the app's cache folder; the oldest go when there are too many. The cache folder, not the app's
/// documents: phones do not back it up to a cloud account, and may empty it when space runs out.
class FolderStore implements OfflineStore {
  FolderStore({Future<Directory> Function()? folder, this.most = 200}) : _folder = folder ?? getApplicationCacheDirectory;
  final Future<Directory> Function() _folder;
  final int most;

  Future<Directory> _dir() async => Directory('${(await _folder()).path}/saved_answers').create(recursive: true);

  @override
  Future<String?> read(String name) async {
    final f = File('${(await _dir()).path}/$name');
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String name, String value) async {
    final dir = await _dir();
    await File('${dir.path}/$name').writeAsString(value, flush: true);
    final files = await dir.list().where((e) => e is File).cast<File>().toList();
    if (files.length <= most) return;
    final aged = [for (final f in files) (f, await f.lastModified())]..sort((a, b) => a.$2.compareTo(b.$2));
    for (final old in aged.take(files.length - most)) {
      await old.$1.delete();
    }
  }

  @override
  Future<void> clear() async {
    final dir = await _dir();
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

/// Database functions that only read, so their answers may be kept. Exam and quiz papers are left out on purpose.
const readOnlyCalls = {
  'class_people',
  'blog_get', 'blog_list', 'community_feed', 'community_people', 'community_public', 'community_status', 'community_thread',
  'certificate_status', 'my_tutor_courses', 'tutor_course_people',
  'child_overview', 'competition_boards', 'competition_public', 'my_competition_clubs', 'competition_judge_queue', 'competition_list', 'competition_teams_to_confirm', 'family_school', 'my_competition_awards',
  'my_competition_team', 'my_course_fees', 'my_judging', 'my_family', 'my_notifications', 'my_payments', 'my_sessions', 'my_ungraded', 'next_up', 'notice_read_counts', 'my_course_places', 'report_card', 'report_cards_for', 'school_stats', 'search_all', 'tutor_course_page', 'tutor_courses', 'tutor_directory',
  'tutor_page', 'tutor_request_people',
};

/// Tables whose rows are never kept on the phone.
const _neverKept = {'exam_questions', 'competition_questions', 'competition_lab_keys'};

const _onlyServer = #askolarOnlyServer;

/// Runs [read] so that the server answers it or nobody does, never the saved copy: for seeing what the server holds before
/// writing to it.
Future<T> fromServer<T>(Future<T> Function() read) => runZoned(read, zoneValues: {_onlyServer: true});

/// Keeps the last answer to each read, and gives it back when the network does not answer. Writes, sign-in and files pass through
/// untouched. Answers are kept per signed-in person and thrown away on sign-out.
class OfflineClient extends http.BaseClient {
  OfflineClient(this._inner, this.store, {required this.userId, this.wait = const Duration(seconds: 20)});
  final http.Client _inner;
  final OfflineStore store;
  final String? Function() userId;
  final Duration wait;

  /// True while the last read came from the phone because the network did not answer.
  final offline = ValueNotifier<bool>(false);

  /// Told each time the server has just answered a read: a good moment to send what waits.
  void Function()? onRead;

  /// Raised on sign-out, so an answer still on its way for the last person is not written back.
  var _gen = 0;

  bool _keeps(http.BaseRequest r) {
    final path = r.url.path;
    final at = path.indexOf('/rest/v1/');
    if (at < 0 || r is! http.Request) return false;
    final rest = path.substring(at + '/rest/v1/'.length);
    if (rest.startsWith('rpc/')) return (r.method == 'POST' || r.method == 'GET') && readOnlyCalls.contains(rest.substring(4));
    return r.method == 'GET' && !_neverKept.contains(rest);
  }

  /// A short file name for a request. The whole request is stored inside and compared, so a clash only means a miss.
  static String _name(String key) => '${sha1.convert(utf8.encode(key))}.json';

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!_keeps(request)) return _inner.send(request);
    final checking = Zone.current[_onlyServer] == true;
    final body = (request as http.Request).body;
    // these headers change the shape of an answer (one row or a list, which rows, whether it is counted)
    final shape = [for (final h in ['accept', 'range', 'prefer']) request.headers[h] ?? ''].join('\n');
    final key = '${userId() ?? ''}\n${request.method}\n${request.url}\n$shape\n$body';
    final gen = _gen;
    try {
      final res = await _inner.send(request).timeout(wait);
      final bytes = await res.stream.toBytes().timeout(wait);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        offline.value = false;
        if (gen == _gen && !checking) {
          try {
            await store.write(_name(key), jsonEncode({'k': key, 's': res.statusCode, 't': res.headers['content-type'], 'r': res.headers['content-range'], 'b': base64Encode(bytes)}));
          } catch (_) {/* a full phone must not stop the app from reading */}
        }
        if (!checking) onRead?.call();
      }
      return http.StreamedResponse(Stream.value(bytes), res.statusCode, contentLength: bytes.length, request: request, headers: res.headers, reasonPhrase: res.reasonPhrase);
    } catch (e) {
      if (checking || (e is! SocketException && e is! TimeoutException && e is! http.ClientException)) rethrow;
      final saved = await _saved(key);
      if (saved == null) rethrow;
      offline.value = true;
      final bytes = base64Decode('${saved['b']}');
      return http.StreamedResponse(Stream.value(bytes), saved['s'] as int, contentLength: bytes.length, request: request,
          headers: {if (saved['t'] != null) 'content-type': '${saved['t']}', if (saved['r'] != null) 'content-range': '${saved['r']}'});
    }
  }

  Future<Map<String, dynamic>?> _saved(String key) async {
    try {
      final text = await store.read(_name(key));
      if (text == null) return null;
      final m = jsonDecode(text) as Map<String, dynamic>;
      return m['k'] == key ? m : null;
    } catch (_) {
      return null;
    }
  }

  /// On sign-out: nothing of the last person stays on the phone.
  Future<void> forget() async {
    _gen++;
    offline.value = false;
    await store.clear();
  }

  @override
  void close() => _inner.close();
}
