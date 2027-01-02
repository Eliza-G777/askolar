/// The website's labs, packed inside the app (tools/build_mobile_labs.py): every lab opens at once and with no internet. The lab's
/// page has no login in it and uses no network; what it wants kept (time, projects) it asks of the app, which answers here.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'services.dart';

/// The address a packed lab believes it has. It is nobody's (RFC 2606), so nothing the page asks for can reach a server, and nothing
/// the website keeps in the phone's web view can be read from it.
const labHome = 'https://lab.askolar.invalid/';

class LabPack {
  LabPack({Future<String> Function(String path)? read}) : _read = read ?? ((p) => rootBundle.loadString('assets/labs/$p', cache: false));
  final Future<String> Function(String path) _read;
  Map<String, List<String>> _files = const {};

  /// Reads which labs are packed. Without it nothing is, and labs open as they did before.
  Future<void> open() async {
    try {
      _files = (jsonDecode(await _read('labs.json')) as Map).map((k, v) => MapEntry('$k', [for (final f in v as List) '$f']));
    } catch (_) {}
  }

  bool has(String id) => _files.containsKey(id);

  /// The whole page for one lab. [user] is null for a visitor: the lab then runs, and nothing is kept.
  Future<String> page(String id, {required String lang, required bool dark, required String siteUrl, Profile? user, LabTime? sofar, Map<String, String>? games}) async {
    final parts = await Future.wait([for (final f in ['page.html', if (lang != 'en') '$lang.js', ..._files[id]!]) _read(f)]);
    final settings = jsonEncode({
      'id': id, 'lang': lang, 'theme': dark ? 'dark' : 'light', 'site': siteUrl.replaceFirst(RegExp(r'/+$'), ''),
      'games': ?games,
      'user': user == null ? null : {'id': user.id, 'username': user.username, 'full_name': user.fullName, 'role': user.role, 'school_id': user.schoolId},
      'progress': sofar == null ? null : {'lab_id': id, 'seconds': sofar.seconds, 'interactions': sofar.touches, 'completed': sofar.completed},
    }).replaceAll('<', r'\u003c');   // a name can never end the script it stands in
    return parts.first
        .replaceFirst('<!--LAB-->', '<script>window.LAB=$settings;</script>')
        .replaceFirst('<!--FILES-->', [for (final p in parts.skip(1)) '<script>\n$p\n</script>'].join('\n'));
  }
}

/// How long somebody has worked in one lab. The database calls it completed after two minutes with ten touches.
class LabTime {
  const LabTime({this.subject = '', this.seconds = 0, this.touches = 0, this.completed = false});
  final String subject;
  final int seconds, touches;
  final bool completed;
  LabTime add(int s, int t) => LabTime(subject: subject, seconds: seconds + s, touches: touches + t, completed: completed);
}

/// Where lab time and lab projects are kept: the person's own account, or labelled samples.
abstract class LabDesk {
  Future<Map<String, LabTime>> mine(String userId);
  Future<void> track(String lab, String subject, int seconds, int touches);
  /// One question from a lab's page. Only the five about projects are answered.
  Future<Object?> ask(String userId, String call, Object? args);
}

class LiveLabDesk implements LabDesk {
  SupabaseClient get _db => Supabase.instance.client;

  Future<T> _try<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on PostgrestException catch (e) {
      throw isNetworkProblem(e) ? const NoNetwork() : ActionFailure(e.message);
    } catch (e) {
      if (isNetworkProblem(e)) throw const NoNetwork();
      rethrow;
    }
  }

  @override
  Future<Map<String, LabTime>> mine(String userId) => _try(() async {
        final rows = await _db.from('lab_progress').select('lab_id,subject_id,seconds,interactions,completed').eq('user_id', userId);
        return {for (final r in rows) '${r['lab_id']}': LabTime(subject: '${r['subject_id'] ?? ''}', seconds: (r['seconds'] as num?)?.toInt() ?? 0, touches: (r['interactions'] as num?)?.toInt() ?? 0, completed: r['completed'] == true)};
      });

  @override
  Future<void> track(String lab, String subject, int seconds, int touches) => _try(() => _db.rpc('track_lab', params: {'p_lab': lab, 'p_subject': subject, 'p_kind': 'builtin', 'p_seconds': seconds, 'p_interactions': touches}));

  /// Until migration 20270124120000 is applied, projects know neither their lab nor "show it to my school".
  static bool _old(Object e) => e is PostgrestException && RegExp(r'lab_id|listed|lab_projects|projects_kind_check').hasMatch(e.message);

  @override
  Future<Object?> ask(String userId, String call, Object? args) => _try(() async {
        switch (call) {
          case 'listProjects':
            Future<Object?> list(String more) => _db.from('projects').select('id,kind,title,notes,is_public,updated_at,created_at$more').eq('user_id', userId).order('updated_at', ascending: false);
            try { return await list(',lab_id,listed'); } catch (e) { if (!_old(e)) rethrow; return list(''); }
          case 'saveGameDay':
            final g = (args as Map).cast<String, Object?>();
            await _db.rpc('save_game_day', params: {'p_day': '${g['day']}', 'p_score': (g['score'] as num).toInt(), 'p_total': 5});
            return null;
          case 'labProjects':
            try { return await _db.rpc('lab_projects', params: {'p_lab': '$args'}); } catch (e) { if (!_old(e)) rethrow; return const <Object>[]; }
          case 'getProject':
            return _db.rpc('public_project', params: {'p_id': '$args'});
          case 'deleteProject':
            await _db.from('projects').delete().eq('id', '$args');
            return null;
          case 'saveProject':
            final p = (args as Map).cast<String, Object?>(), id = p['id'];
            final row = {for (final k in const ['kind', 'title', 'notes', 'data', 'is_public', 'lab_id', 'listed']) if (p.containsKey(k)) k: p[k], 'updated_at': DateTime.now().toUtc().toIso8601String()};
            Future<Object?> put(Map<String, Object?> r) => id == null ? _db.from('projects').insert(r).select().single() : _db.from('projects').update(r).eq('id', '$id').select().single();
            try {
              return await put(row);
            } catch (e) {
              if (!_old(e) || p['kind'] == 'lab') rethrow;
              return put({...row}..remove('lab_id')..remove('listed'));
            }
        }
        throw const ActionFailure('Not available in the app');
      });
}

/// Not connected: kept only while the app is open.
class DemoLabDesk implements LabDesk {
  final _time = <String, LabTime>{'pendulum-energy': const LabTime(subject: 'physics', seconds: 340, touches: 60, completed: true), 'ph-scale': const LabTime(subject: 'chemistry', seconds: 45, touches: 6)};
  final _projects = <Map<String, Object?>>[];
  var _n = 0;

  @override
  Future<Map<String, LabTime>> mine(String userId) async => {..._time};

  @override
  Future<void> track(String lab, String subject, int seconds, int touches) async {
    final now = (_time[lab] ?? LabTime(subject: subject)).add(seconds, touches);
    _time[lab] = LabTime(subject: subject, seconds: now.seconds, touches: now.touches, completed: now.completed || (now.seconds >= 120 && now.touches >= 10));
  }

  @override
  Future<Object?> ask(String userId, String call, Object? args) async {
    switch (call) {
      case 'listProjects':
        return _projects.reversed.toList();
      case 'saveGameDay':
        return null;
      case 'labProjects':
        return [for (final p in _projects.reversed) if (p['lab_id'] == args) p];
      case 'getProject':
        return _projects.where((p) => p['id'] == args).firstOrNull;
      case 'deleteProject':
        _projects.removeWhere((p) => p['id'] == args);
        return null;
      case 'saveProject':
        final p = (args as Map).cast<String, Object?>(), id = p['id'] ?? 'p${++_n}';
        final row = {'notes': '', 'is_public': false, ...p, 'id': id, 'mine': true, 'updated_at': DateTime.now().toIso8601String()};
        _projects..removeWhere((x) => x['id'] == id)..add(row);
        return row;
    }
    throw const ActionFailure('Not available in the app');
  }
}

/// Lab time, kept on the phone the moment it is spent and sent to the account when there is a network. Each account has its own.
class LabLog extends ChangeNotifier {
  LabLog(this._prefs, this.desk, {required this.owner});
  final SharedPreferences _prefs;
  LabDesk desk;
  /// The student using the app; null for anybody whose lab time is not kept (visitors, parents, teachers, tutors).
  final Profile? Function() owner;

  Map<String, LabTime> _server = const {};
  String? _of;
  Future<void>? _sending;

  static String _key(String userId) => 'labtime.$userId';

  Map<String, LabTime> _waiting(String userId) {
    try {
      return (jsonDecode(_prefs.getString(_key(userId)) ?? '{}') as Map).map((k, v) => MapEntry('$k', LabTime(subject: '${(v as List)[0]}', seconds: v[1] as int, touches: v[2] as int)));
    } catch (_) {
      return {};
    }
  }

  Future<void> _keep(String userId, Map<String, LabTime> w) => w.isEmpty ? _prefs.remove(_key(userId)) : _prefs.setString(_key(userId), jsonEncode({for (final e in w.entries) e.key: [e.value.subject, e.value.seconds, e.value.touches]}));

  /// What the account holds and what still waits here, together.
  Map<String, LabTime> get all {
    final who = owner();
    if (who == null) return const {};
    final out = {if (_of == who.id) ..._server};
    _waiting(who.id).forEach((lab, w) {
      final had = out[lab] ?? LabTime(subject: w.subject), sum = had.add(w.seconds, w.touches);
      out[lab] = LabTime(subject: w.subject, seconds: sum.seconds, touches: sum.touches, completed: had.completed || (sum.seconds >= 120 && sum.touches >= 10));
    });
    return out;
  }

  int get waiting => owner() == null ? 0 : _waiting(owner()!.id).length;

  /// Reads the account's lab time again, after sending what waits.
  Future<void> refresh() async {
    final who = owner();
    if (who == null) return;
    await flush();
    try {
      final now = await desk.mine(who.id);
      if (owner()?.id != who.id) return;
      _server = now;
      _of = who.id;
      notifyListeners();
    } catch (_) {}   // the last known times stay
  }

  Future<void> add(String lab, String subject, int seconds, int touches) async {
    final who = owner(), s = seconds.clamp(0, 600), t = touches.clamp(0, 2000);
    if (who == null || (s == 0 && t == 0)) return;
    final w = _waiting(who.id);
    w[lab] = LabTime(subject: subject, seconds: w[lab]?.seconds ?? 0, touches: w[lab]?.touches ?? 0).add(s, t);
    await _keep(who.id, w);
    notifyListeners();
    await flush();
  }

  /// Sends what waits, in the pieces the database takes (a minute and 200 touches at a time). Stops at the first piece that does not
  /// arrive; a piece leaves the phone only after the server has it.
  Future<void> flush() => _sending ??= _send().whenComplete(() => _sending = null);

  Future<void> _send() async {
    await null;   // a screen may ask while it is being built: never tell the listeners in the same breath
    final who = owner();
    if (who == null) return;
    for (final lab in _waiting(who.id).keys.toList()) {
      while (true) {
        final now = _waiting(who.id)[lab];
        if (now == null || owner()?.id != who.id) break;
        final s = now.seconds.clamp(0, 60), t = now.touches.clamp(0, 200);
        try {
          await desk.track(lab, now.subject, s, t);
        } on ActionFailure {
          break;   // refused: another lab may still go
        } catch (_) {
          return;
        }
        final after = _waiting(who.id), left = after[lab];   // more may have been added while it was on its way
        if (left != null) {
          final rest = left.add(-s, -t);
          rest.seconds <= 0 && rest.touches <= 0 ? after.remove(lab) : after[lab] = rest;
          await _keep(who.id, after);
        }
        if (_of == who.id) {
          final had = _server[lab] ?? LabTime(subject: now.subject), sum = had.add(s, t);
          _server = {..._server, lab: LabTime(subject: now.subject, seconds: sum.seconds, touches: sum.touches, completed: had.completed || (sum.seconds >= 120 && sum.touches >= 10))};
        }
      }
    }
    notifyListeners();
  }
}
