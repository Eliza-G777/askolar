/// What a tutor was paid: session fees and course fees. Supademy holds no money; families pay the tutor, and the tutor confirms it.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';
import 'tutor_courses.dart';

/// One family's payment for a place in one of my courses.
class ReceivedFee {
  const ReceivedFee({required this.id, required this.courseId, required this.course, this.student = '', this.amountMinor = 0, this.status = 'pending', this.way = 'manual', this.claimed = false, this.at});
  final String id, courseId, course, student, status, way;
  final int amountMinor;
  final bool claimed;
  final DateTime? at;

  /// The family says they paid; I have not answered yet.
  bool get waiting => status == 'pending' && claimed;
  ReceivedFee withStatus(String s) => ReceivedFee(id: id, courseId: courseId, course: course, student: student, amountMinor: amountMinor, status: s, way: way, claimed: claimed, at: at);

  factory ReceivedFee.fromJson(Map<String, dynamic> j, String courseId, String course) => ReceivedFee(
      id: '${j['id']}', courseId: courseId, course: course, student: '${j['student'] ?? ''}', amountMinor: (j['amount_minor'] as num?)?.toInt() ?? 0, status: '${j['status'] ?? ''}',
      way: '${j['provider'] ?? ''}', claimed: j['claimed_at'] != null, at: DateTime.tryParse('${j['paid_at'] ?? j['created_at'] ?? ''}')?.toLocal());
}

/// Everything on the earnings page, worked out in one place. The same sums as on the website.
class Earnings {
  Earnings(List<TutorSession> sessions, List<ReceivedFee> fees)
      : _fees = [for (final x in sessions) if (x.asTutor && x.feeMinor > 0) x],
        _course = [for (final f in fees) if (f.way != 'waived') f];
  final List<TutorSession> _fees;
  final List<ReceivedFee> _course;

  /// "I paid" that waits for my answer, and fees of cancelled sessions that go back.
  List<TutorSession> get openSessions => [for (final x in _fees) if (x.waitingForTutor || x.toReturn) x];
  List<ReceivedFee> get openFees => [for (final f in _course) if (f.waiting) f];
  int get waiting => openSessions.length + openFees.length;

  List<TutorSession> get paidSessions => [for (final x in _fees) if (!x.toReturn && (x.paid || x.payStatus == 'refunded')) x];
  /// Sessions that happened, with no payment said or received yet.
  int get unpaidMinor => _fees.where((x) => x.status == 'done' && !x.paid && !x.waitingForTutor && x.payStatus != 'refunded').fold(0, (n, x) => n + x.feeMinor);
  List<ReceivedFee> get doneFees => [for (final f in _course) if (f.status == 'paid' || f.status == 'refunded') f];

  int get receivedMinor =>
      _fees.where((x) => x.paid && x.status != 'cancelled').fold(0, (n, x) => n + x.feeMinor) + _course.where((f) => f.status == 'paid').fold(0, (n, f) => n + f.amountMinor);
}

abstract class IncomeSource {
  Future<List<ReceivedFee>> fees(List<OwnCourse> courses);
  Future<void> answer(String paymentId, bool received);
}

class LiveIncome implements IncomeSource {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  Future<List<ReceivedFee>> fees(List<OwnCourse> courses) async {
    final got = await Future.wait([for (final o in courses) _c.rpc('course_payments', params: {'p_course': o.course.id})]).timeout(const Duration(seconds: 30));
    return [
      for (final (i, one) in got.indexed)
        if (one is Map) for (final r in (one['rows'] as List? ?? const [])) ReceivedFee.fromJson(Map<String, dynamic>.from(r as Map), courses[i].course.id, courses[i].course.info.title),
    ]..sort((a, b) => (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000)));
  }

  @override
  Future<void> answer(String paymentId, bool received) async {
    try {
      await _c.rpc('answer_manual_payment', params: {'p_payment': paymentId, 'p_received': received});
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }
}

class DemoIncome implements IncomeSource {
  List<ReceivedFee> _all = [
    ReceivedFee(id: 'fee-1', courseId: 'demo-c-chem', course: 'Demo: Chemistry you can see', student: 'Ruth A.', amountMinor: 45000, claimed: true, at: DateTime.now().subtract(const Duration(days: 1))),
    ReceivedFee(id: 'fee-2', courseId: 'demo-c-chem', course: 'Demo: Chemistry you can see', student: 'Samuel T.', amountMinor: 45000, status: 'paid', claimed: true, at: DateTime.now().subtract(const Duration(days: 9))),
  ];
  @override
  Future<List<ReceivedFee>> fees(List<OwnCourse> courses) async => _all;
  @override
  Future<void> answer(String paymentId, bool received) async {
    if (!_all.any((f) => f.id == paymentId && f.waiting)) throw const ActionFailure('Payment not found');
    _all = [for (final f in _all) f.id == paymentId ? f.withStatus(received ? 'paid' : 'failed') : f];
  }
}

final _demoIncome = DemoIncome();
IncomeSource incomeSource() => AppConfig.live ? LiveIncome() : _demoIncome;
