/// Sponsors of competitions: what a competition needs, an adult's offers, and what the money was used for. The database decides
/// everything (backend/supabase/migrations/*_supademy_competition_money.sql); the app asks and shows. Before that update the answers
/// are null, and the screens leave this part out. Supademy holds no money. Running a competition's money is done on the website.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
String _str(Object? v) => '${v ?? ''}'.trim();

/// The totals everybody sees, in birr.
class FundTotals {
  const FundTotals({required this.id, this.open = false, this.goal = 0, this.share = 0, this.note = '', this.received = 0, this.promised = 0, this.used = const {}});
  /// The competition (its first round).
  final String id, note;
  final bool open;
  final double goal, received, promised;
  /// The part, in 100, the organizers keep for their work.
  final int share;
  /// By 'prize', 'cost' and 'organizer'.
  final Map<String, double> used;

  factory FundTotals.fromJson(Map<String, dynamic> j) => FundTotals(
      id: _str(j['id']), open: j['open'] == true, goal: _num(j['goal']), share: (j['share'] as num?)?.toInt() ?? 0, note: _str(j['note']), received: _num(j['received']), promised: _num(j['promised']),
      used: {for (final e in (j['used'] is Map ? j['used'] as Map : const {}).entries) if (_num(e.value) > 0) '${e.key}': _num(e.value)});
}

/// A competition that looks for sponsors.
class FundCall {
  const FundCall({required this.title, required this.host, required this.totals, this.entrants = 0});
  final String title, host;
  final FundTotals totals;
  final int entrants;
  factory FundCall.fromJson(Map<String, dynamic> j) => FundCall(title: _str(j['title']), host: _str(j['host']), entrants: (j['entrants'] as num?)?.toInt() ?? 0, totals: FundTotals.fromJson({...j, 'open': true}));
}

/// One offer of mine, from "offered" to "the money arrived".
class FundOffer {
  const FundOffer({required this.id, required this.competition, required this.title, required this.host, required this.name, required this.amount, required this.status, this.payTo = '', this.answer = '', this.entrants = 0, this.spends = const []});
  final String id, competition, title, host, name, status, payTo, answer;
  final double amount;
  final int entrants;
  final List<({String kind, String what, double amount})> spends;

  factory FundOffer.fromJson(Map<String, dynamic> j) => FundOffer(
      id: _str(j['id']), competition: _str(j['competition_id']), title: _str(j['title']), host: _str(j['host']), name: _str(j['name']), amount: _num(j['amount']), status: _str(j['status']), payTo: _str(j['pay_to']), answer: _str(j['answer']),
      entrants: (j['entrants'] as num?)?.toInt() ?? 0, spends: [for (final s in (j['spends'] as List? ?? const [])) if (s is Map) (kind: _str(s['kind']), what: _str(s['what']), amount: _num(s['amount']))]);
}

/// Who may offer: an adult with an account of their own. The database checks it again (a teacher of 17 is refused there).
bool canSponsor(Profile? u) => u != null && !const {'student', 'pending'}.contains(u.role);

abstract class FundDesk {
  bool get isDemo => false;
  Future<FundTotals?> totals(String competition);
  Future<List<FundCall>> calls();
  Future<List<FundOffer>> mine();
  Future<void> offer(String competition, {required String name, required double amount, String what = 'any', String message = '', bool named = true});
  Future<void> sent(String id, String way, String ref);
  Future<void> takeBack(String id);
}

class LiveFund extends FundDesk {
  SupabaseClient get _c => Supabase.instance.client;

  Future<void> _say(Future<Object?> Function() run) async {
    try { await run(); } on PostgrestException catch (e) { throw ActionFailure(e.message); }
  }

  /// Null while the database does not have this part yet.
  Future<Object?> _ask(Future<Object?> Function() run) async {
    try { return await run(); } on PostgrestException catch (e) { if (e.code == 'PGRST202') return null; throw ActionFailure(e.message); }
  }

  List<Map<String, dynamic>> _rows(Object? l) => [for (final r in (l as List? ?? const [])) if (r is Map) r.cast<String, dynamic>()];

  @override
  Future<FundTotals?> totals(String competition) async {
    final r = await _ask(() => _c.rpc('competition_money', params: {'p_comp': competition}));
    return r is Map ? FundTotals.fromJson(r.cast<String, dynamic>()) : null;
  }

  @override
  Future<List<FundCall>> calls() async => [for (final r in _rows(await _ask(() => _c.rpc('competitions_to_fund', params: {'p_limit': 30})))) FundCall.fromJson(r)];
  @override
  Future<List<FundOffer>> mine() async => [for (final r in _rows(await _ask(() => _c.rpc('my_competition_funds')))) FundOffer.fromJson(r)];
  @override
  Future<void> offer(String competition, {required String name, required double amount, String what = 'any', String message = '', bool named = true}) =>
      _say(() => _c.rpc('offer_competition_fund', params: {'p_comp': competition, 'p_name': name, 'p_amount': amount, 'p_for': what, 'p_message': message, 'p_named': named}));
  @override
  Future<void> sent(String id, String way, String ref) => _say(() => _c.rpc('sent_competition_fund', params: {'p_id': id, 'p_way': way, 'p_ref': ref}));
  @override
  Future<void> takeBack(String id) => _say(() => _c.rpc('withdraw_competition_fund', params: {'p_id': id}));
}

/// Samples, kept in memory only.
class DemoFund extends FundDesk {
  static const _calls = [
    FundCall(title: 'Tana Science Cup', host: 'Tana Demo Secondary School', entrants: 48, totals: FundTotals(id: 'demo-cup', open: true, goal: 20000, share: 10, note: 'Prizes for the first three, and travel for the finalists.', received: 6500, promised: 2000)),
    FundCall(title: 'Build a water filter', host: 'Entoto Demo Academy', entrants: 21, totals: FundTotals(id: 'demo-filter', open: true, goal: 8000, received: 1000)),
  ];
  final _mine = <FundOffer>[
    const FundOffer(id: 'demo-f-1', competition: 'demo-cup', title: 'Tana Science Cup', host: 'Tana Demo Secondary School', name: 'Lake Side Books (sample)', amount: 2000, status: 'accepted', payTo: 'Telebirr 0900 00 00 00 (sample, send nothing)', answer: 'Thank you!'),
  ];
  var _n = 1;
  @override
  bool get isDemo => true;
  @override
  Future<FundTotals?> totals(String competition) async => _calls.first.totals;
  @override
  Future<List<FundCall>> calls() async => _calls;
  @override
  Future<List<FundOffer>> mine() async => List.of(_mine);
  @override
  Future<void> offer(String competition, {required String name, required double amount, String what = 'any', String message = '', bool named = true}) async {
    if (name.trim().length < 2) throw const ActionFailure('Write the name of the sponsor');
    if (amount < 50) throw const ActionFailure('Write an amount from 50 birr');
    if (_mine.any((f) => f.competition == competition && f.status == 'offered')) throw const ActionFailure("Your offer is waiting for the organizers' answer");
    final c = _calls.firstWhere((c) => c.totals.id == competition, orElse: () => _calls.first);
    _mine.insert(0, FundOffer(id: 'demo-f-${++_n}', competition: competition, title: c.title, host: c.host, name: name.trim(), amount: amount, status: 'offered'));
  }

  void _set(String id, String status) {
    final i = _mine.indexWhere((f) => f.id == id), f = _mine[i];
    _mine[i] = FundOffer(id: f.id, competition: f.competition, title: f.title, host: f.host, name: f.name, amount: f.amount, status: status, answer: f.answer, payTo: status == 'withdrawn' ? '' : f.payTo);
  }

  @override
  Future<void> sent(String id, String way, String ref) async {
    if (ref.isNotEmpty && !RegExp(r'^[A-Z0-9/-]{4,40}$').hasMatch(ref.replaceAll(' ', '').toUpperCase())) throw const ActionFailure('Check the payment number. It has only letters and digits.');
    _set(id, 'sent');
  }

  @override
  Future<void> takeBack(String id) async => _set(id, 'withdrawn');
}

final FundDesk _live = LiveFund(), _demo = DemoFund();
FundDesk fundDesk() => AppConfig.live ? _live : _demo;
