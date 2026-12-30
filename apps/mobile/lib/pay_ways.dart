/// How a tutor is paid (Telebirr, CBE Birr, M-Pesa, a bank, cash), "I have paid" with a payment number, and what a tutor earned.
/// The database decides everything (backend/supabase/migrations/*_askolar_pay_ways.sql); the app asks and shows. Before that update the
/// lists are null, and the screens show the older, simpler way. Supademy holds no money.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'earnings.dart';
import 'models.dart';
import 'services.dart';

/// The names people know them by. 'bank' is any other bank, with its own name; 'cash' has no number.
const payWayNames = {
  'telebirr': 'Telebirr', 'cbebirr': 'CBE Birr', 'mpesa': 'M-Pesa', 'cbe': 'Commercial Bank of Ethiopia', 'awash': 'Awash Bank', 'dashen': 'Dashen Bank',
  'abyssinia': 'Bank of Abyssinia', 'coop': 'Cooperative Bank of Oromia', 'bank': '', 'cash': '',
};
const payByPhone = {'telebirr', 'cbebirr', 'mpesa'};

class PayWay {
  const PayWay({this.id = '', required this.way, this.bank = '', this.accountName = '', this.accountNo = ''});
  final String id, way, bank, accountName, accountNo;
  bool get isCash => way == 'cash';
  factory PayWay.fromJson(Map<String, dynamic> j) =>
      PayWay(id: '${j['id'] ?? ''}', way: '${j['way'] ?? ''}', bank: '${j['bank'] ?? ''}', accountName: '${j['account_name'] ?? ''}', accountNo: '${j['account_no'] ?? ''}');
}

/// One payment a tutor was told about or received.
class PaidRow {
  const PaidRow({required this.id, this.title = '', this.student = '', this.amountMinor = 0, this.status = '', this.provider = 'manual', this.way = '', this.ref = '', this.refSeen = false, this.toReturn = false, this.courseId = '', this.sessionId = '', this.at});
  final String id, title, student, status, provider, way, ref, courseId, sessionId;
  final int amountMinor;
  /// The same payment number came with another payment too.
  final bool refSeen;
  /// Paid, then the session was cancelled.
  final bool toReturn;
  final DateTime? at;
  bool get waiting => status == 'pending';

  factory PaidRow.fromJson(Map<String, dynamic> j) => PaidRow(id: '${j['id']}', title: '${j['title'] ?? ''}', student: '${j['student'] ?? ''}', amountMinor: _int(j['amount_minor']), status: '${j['status'] ?? ''}',
      provider: '${j['provider'] ?? ''}', way: '${j['way'] ?? ''}', ref: '${j['ref'] ?? ''}', refSeen: j['ref_seen'] == true, toReturn: j['to_return'] == true, courseId: '${j['course_id'] ?? ''}',
      sessionId: '${j['session_id'] ?? ''}', at: DateTime.tryParse('${j['paid_at'] ?? j['created_at'] ?? ''}')?.toLocal());
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// The earnings page in one answer.
class EarningsReport {
  const EarningsReport({this.receivedMinor = 0, this.monthMinor = 0, this.waitingMinor = 0, this.unpaidMinor = 0, this.onlineMinor = 0, this.months = const [], this.rows = const [], this.whole = true});
  final int receivedMinor, monthMinor, waitingMinor, unpaidMinor, onlineMinor;
  /// The last six months, oldest first.
  final List<({DateTime month, int minor})> months;
  final List<PaidRow> rows;
  /// False when it was added up from the last 60 days of sessions only (an older database).
  final bool whole;

  List<PaidRow> get open => [for (final r in rows) if (r.waiting || r.toReturn) r];
  List<PaidRow> get done => [for (final r in rows) if (!r.toReturn && (r.status == 'paid' || r.status == 'refunded')) r];

  factory EarningsReport.fromJson(Map<String, dynamic> j) => EarningsReport(receivedMinor: _int(j['received_minor']), monthMinor: _int(j['month_minor']), waitingMinor: _int(j['waiting_minor']), unpaidMinor: _int(j['unpaid_minor']),
      onlineMinor: _int(j['online_minor']), rows: [for (final r in (j['rows'] as List? ?? const [])) PaidRow.fromJson((r as Map).cast<String, dynamic>())], months: [
        for (final m in (j['months'] as List? ?? const []))
          if (DateTime.tryParse('${(m as Map)['month']}-01') case final DateTime at) (month: at, minor: _int(m['amount_minor'])),
      ]);

  /// The same sums from the sessions and course fees already read: for the sample version and for a database without `my_earnings`.
  factory EarningsReport.of(Earnings e, {required bool whole, DateTime? now}) {
    final today = now ?? DateTime.now();
    final rows = [
      for (final x in [...e.openSessions, ...e.paidSessions])
        PaidRow(id: x.paymentId, title: x.subject, student: x.withName, amountMinor: x.feeMinor, status: x.payStatus, provider: x.payProvider, way: x.payWay, ref: x.payRef, toReturn: x.toReturn, sessionId: x.id, at: x.startsAt),
      for (final f in [...e.openFees, ...e.doneFees]) PaidRow(id: f.id, title: f.course, student: f.student, amountMinor: f.amountMinor, status: f.status, provider: f.way, courseId: f.courseId, at: f.at),
    ]..sort((a, b) => (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000)));
    int sum(Iterable<PaidRow> l) => l.fold(0, (n, r) => n + r.amountMinor);
    final got = [for (final r in rows) if (r.status == 'paid' && !r.toReturn) r];
    int inMonth(DateTime m) => sum(got.where((r) => r.at != null && r.at!.year == m.year && r.at!.month == m.month));
    return EarningsReport(whole: whole, rows: rows, receivedMinor: sum(got), monthMinor: inMonth(today), waitingMinor: sum(rows.where((r) => r.waiting)), unpaidMinor: e.unpaidMinor,
        months: [for (var b = 5; b >= 0; b--) (month: DateTime(today.year, today.month - b), minor: inMonth(DateTime(today.year, today.month - b)))]);
  }
}

abstract class PayDesk {
  bool get isDemo;
  /// A tutor's own ways to be paid; null when the database does not have them yet.
  Future<List<PayWay>?> mine();
  Future<void> save(PayWay w);
  Future<void> remove(String id);
  /// Where to send one fee: empty when the tutor saved nothing, or when this person does not pay it.
  Future<List<PayWay>> toPay(Profile who, {String? course, String? student, String? session});
  /// "I have paid", with the way used and the payment number.
  Future<void> sayPaid({String? course, String? student, String? session, String way = '', String ref = ''});
  /// Null when the database cannot add it up yet.
  Future<EarningsReport?> earnings();
}

class LivePayDesk implements PayDesk {
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  Future<T> _say<T>(Future<T> Function() ask) async {
    try { return await ask(); } on PostgrestException catch (e) { throw ActionFailure(e.message); }
  }

  Future<T?> _orNull<T>(Future<T> Function() ask) async {
    try { return await ask(); } on PostgrestException catch (e) { if (e.code == 'PGRST202') return null; rethrow; }
  }

  List<PayWay> _ways(Object? l) => [for (final w in (l as List? ?? const [])) PayWay.fromJson((w as Map).cast<String, dynamic>())];

  @override
  Future<List<PayWay>?> mine() => _orNull(() async => _ways(await _c.rpc('my_pay_ways')));
  @override
  Future<void> save(PayWay w) => _say(() async => _c.rpc('save_pay_way', params: {'p_id': w.id.isEmpty ? null : w.id, 'p_way': w.way, 'p_account_name': w.accountName, 'p_account_no': w.accountNo, 'p_bank': w.bank}));
  @override
  Future<void> remove(String id) => _say(() async => _c.rpc('delete_pay_way', params: {'p_id': id}));
  @override
  Future<List<PayWay>> toPay(Profile who, {String? course, String? student, String? session}) async =>
      await _orNull(() async => _ways(await _c.rpc('pay_ways', params: {'p_course': course, 'p_student': student, 'p_session': session}))) ?? const [];
  @override
  Future<void> sayPaid({String? course, String? student, String? session, String way = '', String ref = ''}) =>
      _say(() async => _c.rpc('say_paid', params: {'p_course': course, 'p_student': student, 'p_session': session, 'p_way': way.isEmpty ? null : way, 'p_ref': ref}));
  @override
  Future<EarningsReport?> earnings() => _orNull(() async {
        final r = await _c.rpc('my_earnings');
        return r is Map ? EarningsReport.fromJson(r.cast<String, dynamic>()) : const EarningsReport();
      });
}

/// Sample ways to pay, kept in memory only. The numbers are not anyone's.
class DemoPayDesk implements PayDesk {
  final _mine = <PayWay>[];
  var _n = 0;
  static const sample = [
    PayWay(id: 'demo-w-1', way: 'telebirr', accountName: 'Demo tutor (send nothing)', accountNo: '0900000000'),
    PayWay(id: 'demo-w-2', way: 'cbe', accountName: 'Demo tutor (send nothing)', accountNo: '1000000000000'),
    PayWay(id: 'demo-w-3', way: 'cash'),
  ];
  @override
  bool get isDemo => true;
  @override
  Future<List<PayWay>?> mine() async => List.of(_mine);

  @override
  Future<void> save(PayWay w) async {
    var no = w.accountNo.replaceAll(RegExp(r'[\s().-]'), '');
    final name = w.accountName.trim(), bank = w.way == 'bank' ? w.bank.trim() : '';
    if (w.way == 'bank' && bank.length < 2) throw const ActionFailure('Write the name of the bank');
    if (!w.isCash) {
      if (name.length < 2) throw const ActionFailure('Write the name on the account');
      if (payByPhone.contains(w.way)) {
        no = no.replaceFirstMapped(RegExp(r'^(?:\+?251|0)?([79]\d{8})$'), (m) => '0${m[1]}');
        if (!RegExp(r'^0[79]\d{8}$').hasMatch(no)) throw const ActionFailure('Check the phone number. It looks like 09 or 07 and eight more digits.');
      } else if (!RegExp(r'^\d{6,20}$').hasMatch(no)) {
        throw const ActionFailure('Check the account number. Write its digits only.');
      }
    }
    if (_mine.any((x) => x.way == w.way && x.accountNo == (w.isCash ? '' : no) && x.id != w.id)) throw const ActionFailure('You already added this one');
    final row = PayWay(id: w.id.isEmpty ? 'my-w-${++_n}' : w.id, way: w.way, bank: bank, accountName: w.isCash ? '' : name, accountNo: w.isCash ? '' : no);
    final i = _mine.indexWhere((x) => x.id == w.id);
    if (i >= 0) { _mine[i] = row; return; }
    if (_mine.length >= 6) throw const ActionFailure('You can keep up to 6 ways. Remove one first.');
    _mine.add(row);
  }

  @override
  Future<void> remove(String id) async => _mine.removeWhere((x) => x.id == id);
  @override
  Future<List<PayWay>> toPay(Profile who, {String? course, String? student, String? session}) async => session != null && who.role == 'student' ? const [] : sample;
  @override
  Future<void> sayPaid({String? course, String? student, String? session, String way = '', String ref = ''}) async {
    final r = ref.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (r.isNotEmpty && !RegExp(r'^[A-Z0-9/-]{4,40}$').hasMatch(r)) throw const ActionFailure('Check the payment number. It has only letters and digits.');
  }

  @override
  Future<EarningsReport?> earnings() async => null;
}

final _demo = DemoPayDesk();
PayDesk payDesk() => AppConfig.live ? LivePayDesk() : _demo;
