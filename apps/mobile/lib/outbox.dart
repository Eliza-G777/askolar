/// "Save now, send later". A written answer or an attendance register that cannot reach the server is kept on the phone, under
/// the account that wrote it, and sent when the server answers again. Before every write the server is asked what it holds, so
/// sending twice changes nothing, and newer work is never written over unless the person says so.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'services.dart';

/// The person sample data belongs to while nobody is signed in.
const demoVisitor = Profile(id: 'demo', username: 'demo', fullName: 'Liya', role: 'student');

/// The server holds something newer than what was about to be written.
class NewerOnServer implements Exception {
  const NewerOnServer();
}

/// The account changed, or the person threw the item away, before it could be written.
class _Stopped implements Exception {
  const _Stopped();
}

enum UnsentState {
  /// For a network.
  waiting,
  /// By the server; [Unsent.reason] says why.
  refused,
  /// The server holds something newer.
  newer,
  /// A register saved except for students who have left the class; [Unsent.reason] says how many.
  partly,
}

/// Something written on this phone that the server does not have yet.
sealed class Unsent {
  Unsent({required this.savedAt, required this.stamp, this.state = UnsentState.waiting, this.reason = ''});
  final DateTime savedAt;
  /// Tells one saved version from the next, so that sending an old one never removes a newer one.
  final String stamp;
  UnsentState state;
  String reason;
  String get id;
  /// True when sending it again by itself would not help.
  bool get held => state != UnsentState.waiting;

  Map<String, Object?> toJson() => {'at': savedAt.toIso8601String(), 'stamp': stamp, 'state': state.name, 'reason': reason};

  static Unsent? read(Object? v) {
    try {
      final m = v as Map;
      return m['kind'] == 'roll' ? UnsentRegister._read(m) : UnsentHandIn._read(m);
    } catch (_) {
      return null;
    }
  }
}

/// One version of a hand-in: the text, and the photos already sent that go with it.
typedef HandInText = ({String answer, List<String> files});

Map<String, Object?>? _textJson(HandInText? t) => t == null ? null : {'answer': t.answer, 'files': t.files};
HandInText? _readText(Object? v) => v is Map ? (answer: '${v['answer']}', files: photoPaths(v['files'])) : null;
bool _sameText(HandInText? a, HandInText b) => a != null && a.answer == b.answer && listEquals(a.files, b.files);

class UnsentHandIn extends Unsent {
  UnsentHandIn({required super.savedAt, required super.stamp, super.state, super.reason, required this.assignmentId, required this.title,
      this.course = '', required this.answer, this.keep = const [], this.base, this.earlier = const [], this.theirs});
  final String assignmentId, title, course, answer;
  /// The photos already sent that stay with this answer.
  final List<String> keep;
  /// What was handed in when this was first written (null: nothing).
  final HandInText? base;
  /// What this phone tried to send before: one may have arrived although no reply did.
  final List<HandInText> earlier;
  /// The newer version found on the server.
  HandInText? theirs;

  @override
  String get id => 'hand:$assignmentId';

  @override
  Map<String, Object?> toJson() => {
        ...super.toJson(), 'kind': 'hand', 'assignment': assignmentId, 'title': title, 'course': course, 'answer': answer, 'keep': keep,
        'base': _textJson(base), 'earlier': [for (final t in earlier) _textJson(t)], 'theirs': _textJson(theirs),
      };

  static UnsentHandIn _read(Map m) => UnsentHandIn(
      savedAt: DateTime.parse('${m['at']}'), stamp: '${m['stamp']}', state: UnsentState.values.byName('${m['state']}'), reason: '${m['reason']}',
      assignmentId: m['assignment'] as String, title: '${m['title']}', course: '${m['course']}', answer: m['answer'] as String, keep: photoPaths(m['keep']),
      base: _readText(m['base']), earlier: [for (final t in m['earlier'] as List) _readText(t)!], theirs: _readText(m['theirs']));
}

class UnsentRegister extends Unsent {
  UnsentRegister({required super.savedAt, required super.stamp, super.state, super.reason, required this.sectionId, required this.section,
      required this.day, required this.rows, this.base, this.earlier = const [], this.theirs});
  final String sectionId, section, day;
  final List<RollEntry> rows;
  /// Each student's mark on the server when this was first taken here; null when that could not be read.
  final Map<String, String>? base;
  final List<Map<String, String>> earlier;
  /// The newer marks found on the server.
  Map<String, String>? theirs;

  Map<String, String> get marks => {for (final r in rows) r.userId: r.status};

  @override
  String get id => 'roll:$sectionId:$day';

  @override
  Map<String, Object?> toJson() => {
        ...super.toJson(), 'kind': 'roll', 'section': sectionId, 'name': section, 'day': day,
        'rows': [for (final r in rows) [r.userId, r.name, r.status, r.note]], 'base': base, 'earlier': earlier, 'theirs': theirs,
      };

  static Map<String, String>? _marks(Object? v) => v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'} : null;

  static UnsentRegister _read(Map m) => UnsentRegister(
      savedAt: DateTime.parse('${m['at']}'), stamp: '${m['stamp']}', state: UnsentState.values.byName('${m['state']}'), reason: '${m['reason']}',
      sectionId: m['section'] as String, section: '${m['name']}', day: m['day'] as String,
      rows: [for (final r in m['rows'] as List) RollEntry(userId: '${r[0]}', name: '${r[1]}', status: '${r[2]}', note: '${r[3]}')],
      base: _marks(m['base']), earlier: [for (final x in m['earlier'] as List) _marks(x)!], theirs: _marks(m['theirs']));
}

List<T> _lastFew<T>(List<T> l) => l.length <= 5 ? l : l.sublist(l.length - 5);

/// The things waiting to be sent. Each account has its own list; only the list of the person who is using the app is ever
/// shown or sent.
class Outbox extends ChangeNotifier {
  Outbox(this._prefs, {required this.owner});
  final SharedPreferences _prefs;
  /// Whose work this is now (null: nobody's, so nothing is shown or sent).
  final Profile? Function() owner;
  /// Where to send; the app's shell knows which sources are in use.
  SchoolWorkSource Function()? work;
  TeacherSource Function()? teacher;

  /// Goes up each time something that was waiting reaches the server, so that screens can read again.
  int get delivered => _delivered;
  int _delivered = 0;

  final _lists = <String, List<Unsent>>{};
  final _thrownAway = <String>{};
  /// What this phone has put on the server since the app started. Finding it there later is not "someone else's work", even
  /// for a screen that was read before it was sent.
  final _arrived = <String, List<Unsent>>{};
  /// Being sent for the first time while the person watches: kept on the phone already, but not yet "waiting".
  final _inHand = <String>{};
  int _count = 0;
  Future<void> _turn = Future.value();
  Future<void>? _queued;

  static String _key(String account) => 'unsent.$account';

  List<Unsent> _of(String account) => _lists[account] ??= () {
        try {
          return [for (final v in jsonDecode(_prefs.getString(_key(account)) ?? '[]') as List) ?Unsent.read(v)];
        } catch (_) {
          return <Unsent>[];
        }
      }();

  /// What the person using the app has waiting.
  List<Unsent> get items {
    final who = owner();
    return who == null ? const [] : List.unmodifiable(_of(who.id).where((i) => !_inHand.contains(i.stamp)));
  }

  int get waiting => items.where((i) => !i.held).length;
  int get held => items.where((i) => i.held).length;
  Unsent? _find(String account, String id) => _of(account).where((i) => i.id == id).firstOrNull;
  UnsentHandIn? handInFor(String assignmentId) => items.whereType<UnsentHandIn>().where((i) => i.assignmentId == assignmentId).firstOrNull;
  UnsentRegister? registerFor(String sectionId, String day) => items.whereType<UnsentRegister>().where((i) => i.sectionId == sectionId && i.day == day).firstOrNull;

  /// False when the phone could not store it.
  Future<bool> _write(String account) async {
    var ok = false;
    try {
      final list = _of(account);
      ok = list.isEmpty ? await _prefs.remove(_key(account)) : await _prefs.setString(_key(account), jsonEncode([for (final i in list) i.toJson()]));
    } catch (_) {}
    notifyListeners();
    return ok;
  }

  Future<bool> _put(String account, Unsent item) {
    final list = _of(account), at = list.indexWhere((i) => i.id == item.id);
    at < 0 ? list.add(item) : list[at] = item;
    return _write(account);
  }

  bool _current(String account, Unsent item) => _find(account, item.id)?.stamp == item.stamp;

  /// Removes this version only: a newer one saved meanwhile stays.
  Future<void> _drop(String account, Unsent item) async {
    _of(account).removeWhere((i) => i.id == item.id && i.stamp == item.stamp);
    await _write(account);
  }

  Future<void> _hold(String account, Unsent item, UnsentState state, [String reason = '']) async {
    if (!_current(account, item)) return;
    item..state = state..reason = reason;
    await _write(account);
  }

  String _stamp() => '${DateTime.now().microsecondsSinceEpoch}-${_count++}';

  /// One send at a time.
  Future<T> _next<T>(Future<T> Function() job) {
    final done = _turn.then((_) => job());
    _turn = done.then<void>((_) {}, onError: (_) {});
    return done;
  }

  void _mayWrite(Profile who, Unsent item) {
    if (owner()?.id != who.id || _thrownAway.contains(item.stamp)) throw const _Stopped();
  }

  /// Writes a hand-in if the server allows it and holds nothing newer. With [replace], the newer version the person has seen
  /// may be written over (but not one that appeared since).
  Future<int> _sendHandIn(Profile who, UnsentHandIn item, {bool replace = false, List<HandInPhoto> add = const []}) async {
    final src = work!();
    final now = await src.handInNow(who, item.assignmentId);
    _mayWrite(who, item);
    final there = now.handedIn ? (answer: now.answer, files: now.files) : null;
    final mine = (answer: item.answer, files: item.keep);
    if (add.isEmpty && _sameText(there, mine)) return 0;   // it arrived already
    if (now.marked) throw const ActionFailure('locked');
    if (!now.open) throw const ActionFailure('notOpen');
    final known = [item.base, ...item.earlier, if (replace) item.theirs];
    if (there != null && !known.any((t) => _sameText(t, there))) {
      item.theirs = there;
      throw const NewerOnServer();
    }
    try {
      await src.submit(who, Work(id: item.assignmentId, title: item.title, course: item.course, submitted: now.handedIn, answer: now.answer, files: now.files),
          item.answer, keep: [for (final f in item.keep) if (now.files.contains(f)) f], add: add);
    } on ActionFailure catch (e) {
      // it had no mark a moment ago, so a refusal by the database's row rules means this person may no longer hand it in
      if (e.message == 'locked') throw const ActionFailure('notOpen');
      rethrow;
    }
    return 0;
  }

  /// Writes a register if the server holds nothing newer. Returns how many students are no longer in the class.
  Future<int> _sendRegister(Profile who, UnsentRegister item, {bool replace = false}) async {
    final src = teacher!();
    final now = await src.registerNow(item.sectionId, item.day);
    _mayWrite(who, item);
    String there(RollEntry r) => now[r.userId]?.$1 ?? '';
    bool sameAs(Map<String, String>? m) => m != null && item.rows.every((r) => there(r) == (m[r.userId] ?? ''));
    if (sameAs(item.marks)) return 0;   // it arrived already
    // where the server has marked nobody differently there is nothing to write over
    final noOtherMarks = item.rows.every((r) => !now.containsKey(r.userId) || there(r) == r.status);
    if (!noOtherMarks && ![item.base, ...item.earlier, if (replace) item.theirs].any(sameAs)) {
      item.theirs = {for (final r in item.rows) r.userId: there(r)};
      throw const NewerOnServer();
    }
    // the app does not edit notes, so what the server holds stays
    final saved = await src.saveRoll(item.sectionId, item.day,
        [for (final r in item.rows) RollEntry(userId: r.userId, name: r.name, status: r.status, note: now[r.userId]?.$2 ?? r.note)]);
    return item.rows.length - saved;
  }

  /// One try at [item], which leaves the list only when the server has it. A refusal is noted on the item and passed on.
  Future<int> _try(Profile who, Unsent item, {bool replace = false}) async {
    try {
      final missed = switch (item) {
        UnsentHandIn h => await _sendHandIn(who, h, replace: replace),
        UnsentRegister r => await _sendRegister(who, r, replace: replace),
      };
      (_arrived['${who.id}|${item.id}'] ??= []).add(item);
      await _drop(who.id, item);
      return missed;
    } on NewerOnServer {
      await _hold(who.id, item, UnsentState.newer);
      rethrow;
    } on ActionFailure catch (e) {
      await _hold(who.id, item, UnsentState.refused, e.message);
      rethrow;
    }
  }

  /// The first try, straight after the person saved: stored first, so nothing is lost if the app is closed meanwhile.
  /// True when the server has it, false when it stays on the phone.
  Future<(bool, int)> _first(Profile who, Unsent item) async {
    _inHand.add(item.stamp);
    try {
      final stored = await _put(who.id, item);
      return await _next(() async {
        // a send that was already queued may have taken it
        if (!_current(who.id, item)) return (true, 0);
        if (item.state == UnsentState.partly) return (true, int.parse(item.reason));
        try {
          return (true, await _try(who, item));
        } on ActionFailure {
          rethrow;
        } on NewerOnServer {
          rethrow;
        } catch (e) {
          if (!stored) throw const ActionFailure('unsentNoRoom');
          if (e is _Stopped || isNetworkProblem(e)) return (false, 0);
          rethrow;
        }
      });
    } finally {
      _inHand.remove(item.stamp);
      notifyListeners();
    }
  }

  /// Hands in [answer] for [who]: true when it is on the server, false when it is kept on this phone to be sent later.
  /// Photos in [add] are never kept: they go now or not at all.
  Future<bool> handIn(Profile who, Work w, String answer, {List<String>? keep, List<HandInPhoto> add = const []}) async {
    final old = _find(who.id, 'hand:${w.id}') as UnsentHandIn?;
    final before = (_arrived['${who.id}|hand:${w.id}'] ?? const <Unsent>[]).cast<UnsentHandIn>();
    final item = UnsentHandIn(
        savedAt: DateTime.now(), stamp: _stamp(), assignmentId: w.id, title: w.title, course: w.course, answer: answer, keep: [...keep ?? w.files],
        base: old != null ? old.base : (w.submitted ? (answer: w.answer, files: w.files) : null),
        earlier: _lastFew([for (final x in before) (answer: x.answer, files: x.keep), if (old != null) ...[...old.earlier, (answer: old.answer, files: old.keep)]]));
    if (add.isEmpty) return (await _first(who, item)).$1;
    return _next(() async {
      try {
        await _sendHandIn(who, item, add: add);
      } on ActionFailure catch (e) {
        // the text is still worth keeping when the whole hand-in was refused
        if (answer.isNotEmpty && (e.message == 'locked' || e.message == 'notOpen')) {
          await _put(who.id, item..state = UnsentState.refused..reason = e.message);
        }
        rethrow;
      } catch (e) {
        if (e is _Stopped || isNetworkProblem(e)) throw const ActionFailure('photoOffline');
        rethrow;
      }
      _of(who.id).removeWhere((i) => i.id == item.id);
      await _write(who.id);
      return true;
    });
  }

  /// Saves a register for [who]. Returns how many students it could not be saved for, or null when it is kept on this phone.
  /// [loaded] is what the server said when the page was opened (null when that could not be read).
  Future<int?> takeRoll(Profile who, RollSection section, String day, List<RollEntry> rows, Map<String, String>? loaded) async {
    final old = _find(who.id, 'roll:${section.id}:$day') as UnsentRegister?;
    final before = (_arrived['${who.id}|roll:${section.id}:$day'] ?? const <Unsent>[]).cast<UnsentRegister>();
    final item = UnsentRegister(
        savedAt: DateTime.now(), stamp: _stamp(), sectionId: section.id, section: section.name, day: day, rows: List.of(rows),
        base: old != null ? old.base : loaded, earlier: _lastFew([for (final x in before) x.marks, if (old != null) ...[...old.earlier, old.marks]]));
    final (sent, missed) = await _first(who, item);
    return sent ? missed : null;
  }

  bool _anythingToSend(bool again) => items.any((i) => !i.held || (again && i.state != UnsentState.partly));

  /// Sends what waits. [again] also retries what the server refused or holds something newer than.
  Future<void> flush({bool again = false}) {
    if (!_anythingToSend(again)) return Future.value();
    if (!again && _queued != null) return _queued!;
    final run = _next(() async {
      if (!again) _queued = null;
      final who = owner();
      if (who == null || work == null || teacher == null) return;
      for (final item in [..._of(who.id)]) {
        if (owner()?.id != who.id) return;
        if (!_current(who.id, item) || item.state == UnsentState.partly || (item.held && !again)) continue;
        try {
          await _partly(who, item, await _try(who, item));
        } catch (_) {/* noted on the item, or still waiting for a network */}
      }
    });
    if (!again) _queued = run;
    return run;
  }

  /// Writes [item] over the newer version on the server, which the person has been shown. Throws when it could not.
  Future<void> replaceWithMine(Unsent item) async {
    final who = owner();
    if (who == null) return;
    await _next(() async {
      if (!_current(who.id, item)) return;
      await _partly(who, item, await _try(who, item, replace: true));
    });
  }

  /// After a later send: the marks of students who have left stay on view until the person has seen them.
  Future<void> _partly(Profile who, Unsent item, int missed) async {
    if (missed > 0 && _find(who.id, item.id) == null) await _put(who.id, item..state = UnsentState.partly..reason = '$missed');
    _delivered++;
    notifyListeners();
  }

  /// Removes it from the phone, at the person's word.
  Future<void> discard(Unsent item) async {
    final who = owner();
    if (who == null) return;
    _thrownAway.add(item.stamp);
    await _drop(who.id, item);
  }
}
