/// Asking every matching tutor at once: the first to accept gets it. And a tutor being available now. The database decides everything
/// (backend/supabase/migrations/*_askolar_tutor_match.sql); the app asks and shows. Before that update the answers are null, and the
/// screens leave this part out.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'services.dart';

/// One request to all tutors: a family's own, a linked child's, or (without a name) one a tutor may take.
class TutorCall {
  const TutorCall({required this.id, required this.subject, required this.status, this.subjectId = '', this.mode = 'online', this.area = '', this.grade = '', this.times = '', this.message = '', this.budget,
      this.mine = true, this.child = '', this.tutorName = '', this.requestStatus = '', this.createdAt});
  final String id, subject, subjectId, mode, area, grade, times, message, status, child, tutorName, requestStatus;
  /// Birr per hour the family has in mind.
  final int? budget;
  final bool mine;
  final DateTime? createdAt;

  bool get waitingParent => status == 'waiting_parent';
  bool get isOpen => status == 'open' || waitingParent;
  /// What a family still has something to do with. A taken one of their own shows as an ordinary request.
  bool get shows => isOpen || (!mine && status == 'taken' && requestStatus == 'accepted') || ((status == 'expired' || status == 'parent_declined') && createdAt != null && DateTime.now().difference(createdAt!).inDays < 7);

  TutorCall copyWith({String? status}) => TutorCall(id: id, subject: subject, status: status ?? this.status, subjectId: subjectId, mode: mode, area: area, grade: grade, times: times, message: message, budget: budget,
      mine: mine, child: child, tutorName: tutorName, requestStatus: requestStatus, createdAt: createdAt);

  factory TutorCall.fromJson(Map<String, dynamic> j) => TutorCall(id: '${j['id']}', subject: '${j['subject'] ?? ''}', subjectId: '${j['subject_id'] ?? ''}', status: '${j['status'] ?? 'open'}', mode: '${j['mode'] ?? 'online'}',
      area: '${j['area'] ?? ''}', grade: '${j['learner_grade'] ?? ''}', times: '${j['times'] ?? ''}', message: '${j['message'] ?? ''}', budget: (j['budget'] as num?)?.toInt(), mine: j['mine'] != false, child: '${j['child'] ?? ''}',
      tutorName: j['tutor'] is Map ? '${(j['tutor'] as Map)['name'] ?? ''}' : '', requestStatus: '${j['request_status'] ?? ''}', createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal());
}

/// What a family writes when asking all tutors.
class CallDraft {
  const CallDraft({required this.subjectId, required this.subject, required this.mode, this.area = '', this.learnerName = '', this.learnerGrade = '', this.times = '', this.message = '', this.budget, this.agree = false});
  final String subjectId, subject, mode, area, learnerName, learnerGrade, times, message;
  final int? budget;
  final bool agree;
}

/// Whether a tutor is listed, and until when they said they are available.
typedef TutorNow = ({bool listed, DateTime? until});

abstract class CallDesk {
  /// The person's own and their linked children's, newest first.
  Future<List<TutorCall>?> mine(Profile who);
  /// The ones this tutor may take.
  Future<List<TutorCall>?> open(Profile who);
  /// Gives back "open", or "waiting_parent" for a child.
  Future<String> ask(Profile who, CallDraft d);
  Future<void> answerChild(Profile who, String id, bool yes);
  Future<void> take(Profile who, String id);
  Future<void> cancel(Profile who, String id);
  Future<TutorNow?> available(Profile who);
  /// Available for some hours; 0 ends it.
  Future<void> setAvailable(Profile who, int hours);
}

class LiveCalls implements CallDesk {
  SupabaseClient get _c => Supabase.instance.client;

  Future<Object?> _say(Future<Object?> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  Future<List<TutorCall>?> _list(Future<Object?> Function() run) async {
    try {
      final rows = await run() as List? ?? const [];
      return [for (final r in rows) TutorCall.fromJson((r as Map).cast<String, dynamic>())];
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return null;   // the database does not have it yet
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<List<TutorCall>?> mine(Profile who) => _list(() => _c.rpc('my_tutor_calls'));
  @override
  Future<List<TutorCall>?> open(Profile who) => _list(() => _c.rpc('open_tutor_calls'));

  @override
  Future<String> ask(Profile who, CallDraft d) async {
    final id = '${await _say(() => _c.rpc('call_tutors', params: {'p_subject_id': d.subjectId, 'p_subject': d.subject, 'p_mode': d.mode, 'p_area': d.area, 'p_times': d.times, 'p_message': d.message, 'p_learner_name': d.learnerName,
      'p_learner_grade': d.learnerGrade, 'p_budget': d.budget, 'p_agree': d.agree}))}';
    try {
      return (await mine(who))?.where((c) => c.id == id).firstOrNull?.status ?? 'open';
    } catch (_) {
      return 'open';   // it was sent; only its state could not be read again
    }
  }

  @override
  Future<void> answerChild(Profile who, String id, bool yes) => _say(() => _c.rpc('answer_child_tutor_call', params: {'p_id': id, 'p_ok': yes}));
  @override
  Future<void> take(Profile who, String id) => _say(() => _c.rpc('take_tutor_call', params: {'p_id': id}));
  @override
  Future<void> cancel(Profile who, String id) => _say(() => _c.rpc('cancel_tutor_call', params: {'p_id': id}));

  @override
  Future<TutorNow?> available(Profile who) async {
    try {
      final r = await _c.from('tutor_profiles').select('status,listed,available_until').eq('user_id', who.id).maybeSingle();
      return r == null ? null : (listed: r['status'] == 'approved' && r['listed'] != false, until: DateTime.tryParse('${r['available_until'] ?? ''}')?.toLocal());
    } on PostgrestException catch (_) {
      return null;
    }
  }

  @override
  Future<void> setAvailable(Profile who, int hours) => _say(() => _c.rpc('set_tutor_available', params: {'p_hours': hours}));
}

/// Labelled samples, in memory only, with the database's main rules. A request a sample tutor takes joins their accepted ones.
class DemoCalls implements CallDesk {
  DemoCalls({required this.onTaken});
  final void Function(Profile tutor, TutorCall call) onTaken;
  final _mine = <String, List<TutorCall>>{};
  List<TutorCall> _open = [
    TutorCall(id: 'demo-call-1', subject: 'Physics', subjectId: 'physics', status: 'open', mine: false, grade: 'Grade 11', times: 'Weekday evenings', message: 'Help with forces before the mid-term exam.', budget: 250,
        createdAt: DateTime.now().subtract(const Duration(minutes: 20))),
  ];
  DateTime? _until;
  var _n = 1;

  @override
  Future<List<TutorCall>?> mine(Profile who) async => [...?_mine[who.id]];
  @override
  Future<List<TutorCall>?> open(Profile who) async => who.role == 'tutor' ? _open : const [];

  @override
  Future<String> ask(Profile who, CallDraft d) async {
    if (!d.agree) throw const ActionFailure('Read and accept the safety rules first');
    if (d.mode == 'in_person' && who.role != 'parent') throw const ActionFailure('In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.');
    final own = _mine[who.id] ??= [];
    if (own.where((c) => c.isOpen).length >= 2) throw const ActionFailure('You already have 2 open requests. Cancel one, or wait for a tutor.');
    final status = who.role == 'student' ? 'waiting_parent' : 'open';
    own.insert(0, TutorCall(id: 'demo-call-${++_n}', subject: d.subject, subjectId: d.subjectId, status: status, mode: d.mode, area: d.mode == 'in_person' ? d.area : '', grade: d.learnerGrade, times: d.times, message: d.message, budget: d.budget, createdAt: DateTime.now()));
    return status;
  }

  @override
  Future<void> answerChild(Profile who, String id, bool yes) async => throw const ActionFailure('Request not found');

  @override
  Future<void> take(Profile who, String id) async {
    final c = _open.where((x) => x.id == id).firstOrNull;
    if (c == null) throw const ActionFailure('Another tutor was faster');
    _open = [for (final x in _open) if (x.id != id) x];
    onTaken(who, c);
  }

  @override
  Future<void> cancel(Profile who, String id) async => _mine[who.id] = [for (final c in _mine[who.id] ?? const <TutorCall>[]) c.id == id ? c.copyWith(status: 'cancelled') : c];
  @override
  Future<TutorNow?> available(Profile who) async => (listed: true, until: _until);
  @override
  Future<void> setAvailable(Profile who, int hours) async => _until = hours > 0 ? DateTime.now().add(Duration(hours: hours)) : null;
}
