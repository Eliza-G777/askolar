import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../pay_ways.dart';
import '../services.dart';
import '../state.dart';
import 'parts.dart' show failText, toast;
import 'pay_ways.dart';

// Tutoring sessions: the card both sides see, the question before cancelling, and the tutor's form for setting one.

const _clay = Color(0xFFB5452F), _green = Color(0xFF1F8A5B), _gold = Color(0xFF9A6A07);
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String clockTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// A date as the whole app writes it: "26 Dec", with the year only when it is not this year.
String shortDate(DateTime d) => d.year == DateTime.now().year ? dayMonth(d) : '${dayMonth(d)} ${d.year}';
String timeRange(TutorSession x) => '${clockTime(x.startsAt)}–${clockTime(x.endsAt)}';
/// "27 Dec, 15:00–16:00"
String sessionWhen(TutorSession x) => '${dayMonth(x.startsAt)}, ${timeRange(x)}';

/// One session, with what can be done with it.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.state, required this.session, this.busy = false, this.onDone, this.onCancel, this.onMoney, this.onPayOnline});
  final AppState state;
  final TutorSession session;
  final bool busy;
  final VoidCallback? onDone, onCancel;

  /// The fee: a family's "paid", a tutor's "received", "missing" or "gaveback". Without it, only the state is shown.
  final void Function(String)? onMoney;
  /// Online checkout happens on the website.
  final VoidCallback? onPayOnline;

  @override
  Widget build(BuildContext context) {
    final s = state, x = session, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final color = switch (x.status) { 'done' => atNight(cs.brightness, _green), 'cancelled' => atNight(cs.brightness, _clay), _ => cs.primary };
    return Card(
      key: Key('session-card-${x.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DateBadge(date: x.startsAt, color: color),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.withName.isEmpty ? x.subject : x.withName, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text('${timeRange(x)} · ${s.t('compMinutes').replaceFirst('{n}', '${x.minutes}')}', style: tt.bodyMedium),
              Text([x.subject, s.t(x.mode == 'in_person' ? 'tuInPerson' : 'tuOnline'), if (x.childName.isNotEmpty) x.childName].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              if (x.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('“${x.note}”', style: tt.bodySmall?.copyWith(fontStyle: FontStyle.italic))),
            ])),
            if (x.feeMinor > 0 || !x.scheduled) ...[
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (x.feeMinor > 0) Text(x.fee, style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                if (!x.scheduled) Padding(padding: const EdgeInsets.only(top: 4), child: SmallChip(s.t(x.status == 'done' ? 'seDone' : 'tuCancelled'), color: color)),
              ]),
            ],
          ]),
          ..._money(context),
          if (onDone != null || onCancel != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (onDone != null) FilledButton.tonalIcon(key: Key('done-${x.id}'), onPressed: busy ? null : onDone, icon: const Icon(Icons.check), label: Text(s.t('seMarkDone'))),
                if (onCancel != null) TextButton(key: Key('drop-${x.id}'), onPressed: busy ? null : onCancel, child: Text(s.t('seCancel'))),
              ]),
            ),
        ]),
      ),
    );
  }

  /// Where the fee stands, and what this side can do about it.
  List<Widget> _money(BuildContext context) {
    final s = state, x = session, tt = Theme.of(context).textTheme;
    if (x.feeMinor <= 0) return const [];
    Widget line(String key, Color color) => Text(s.t(key), style: tt.bodySmall?.copyWith(color: atNight(Theme.of(context).brightness, color), fontWeight: FontWeight.w700));
    Widget button(String action, String label, {bool main = false}) {
      final key = Key('$action-${x.id}'), tap = busy ? null : () => onMoney!(action);
      return main ? FilledButton.tonal(key: key, onPressed: tap, child: Text(s.t(label))) : OutlinedButton(key: key, onPressed: tap, child: Text(s.t(label)));
    }

    Widget? note;
    var buttons = <Widget>[];
    if (x.toReturn) {
      note = line(x.asTutor ? 'seReturnTutor' : 'seReturnFamily', _clay);
      // money paid online is returned by the Supademy team, not by the tutor
      if (x.asTutor && x.payProvider == 'manual' && onMoney != null) buttons = [button('gaveback', 'seGaveBack')];
    } else if (x.paid) {
      note = SmallChip(s.t('sePaid'), color: _green);
    } else if (x.payStatus == 'refunded') {
      note = SmallChip(s.t('seReturned'), color: _gold);
    } else if (x.waitingForTutor) {
      if (x.asTutor) {
        final how = [if (x.payWay.isNotEmpty) payWayName(s, x.payWay), x.payRef].where((v) => v.isNotEmpty).join(' · ');
        note = how.isEmpty ? line('seSaysPaid', _gold) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [line('seSaysPaid', _gold), Text(how, style: tt.bodySmall)]);
        if (onMoney != null) buttons = [button('received', 'seReceived', main: true), button('missing', 'seNotReceived')];
      } else {
        note = SmallChip(s.t('sePayWaiting'), color: _gold);
      }
    } else if (x.status != 'cancelled') {
      if (x.asTutor) {
        // before the time there is nothing to chase
        if (!x.scheduled || x.started(DateTime.now())) note = line('seNotPaid', _gold);
      } else {
        if (x.payStatus == 'failed') note = line('sePayMissing', _clay);
        if (x.payStatus == 'pending') note = line('sePayUnfinished', _gold);
        if (onMoney != null) buttons = [button('paid', 'pwPayTutor', main: true)];
        if (x.online && onPayOnline != null) buttons.add(TextButton(key: Key('online-${x.id}'), onPressed: busy ? null : onPayOnline, child: Text(s.t('sePayOnline'))));
      }
    }
    return [
      if (note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: AlignmentDirectional.centerStart, child: note)),
      if (buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, runSpacing: 4, children: buttons)),
    ];
  }
}

/// What already happened, folded away so it does not push the rest down.
class EarlierSessions extends StatelessWidget {
  const EarlierSessions({super.key, required this.state, required this.sessions});
  final AppState state;
  /// Newest first.
  final List<TutorSession> sessions;
  @override
  Widget build(BuildContext context) => sessions.isEmpty
      ? const SizedBox.shrink()
      : ExpansionTile(
          key: const Key('earlier-sessions'),
          tilePadding: const EdgeInsets.symmetric(horizontal: 2),
          childrenPadding: EdgeInsets.zero,
          shape: const Border(),
          collapsedShape: const Border(),
          title: Text('${state.t('seEarlier')} · ${sessions.length}', style: Theme.of(context).textTheme.labelLarge),
          children: [for (final x in sessions) SessionCard(state: state, session: x)],
        );
}

/// A yes or not-yet question about money, naming the sum.
Future<bool> _askMoney(BuildContext context, String question, String yes, String no) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(question), actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(no)),
        FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
      ]),
    ) ==
    true;

/// "I paid", "received", "not received" or "I gave it back" on a session's fee. False when nothing was changed.
Future<bool> settleSession(BuildContext context, AppState s, TutorSource source, Profile who, TutorSession x, String action, {void Function(bool)? busy, PayDesk? desk}) async {
  if (action == 'paid') {
    final d = desk ?? payDesk();
    List<PayWay> ways;
    busy?.call(true);
    try { ways = await d.toPay(who, session: x.id); } catch (e) { busy?.call(false); if (context.mounted) toast(context, failText(s, e)); return false; }
    busy?.call(false);
    if (!context.mounted) return false;
    if (ways.isNotEmpty) {
      final told = await showPaySheet(context, s, amount: x.fee, to: x.withName, ways: ways, send: (way, ref) async {
        await d.sayPaid(session: x.id, way: way, ref: ref);
        if (d.isDemo) await source.paySession(who, x.id);   // the sample sessions keep their own list
      });
      if (told && context.mounted) sayNow(ScaffoldMessenger.of(context), s.t('sePayTold'));
      return told;
    }
  }
  if (!context.mounted) return false;
  if (action == 'paid' && !await _askMoney(context, s.t('seIPaidAsk').replaceFirst('{fee}', x.fee).replaceFirst('{name}', x.withName), s.t('seYesPaid'), s.t('seNotYet'))) return false;
  if (!context.mounted) return false;
  if (action == 'gaveback' && !await _askMoney(context, s.t('seGaveBackAsk').replaceFirst('{fee}', x.fee), s.t('seGaveBack'), s.t('seNotYet'))) return false;
  if (!context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  busy?.call(true);
  String said;
  try {
    switch (action) {
      case 'paid':
        await source.paySession(who, x.id);
        said = s.t('sePayTold');
      case 'received' || 'missing':
        await source.answerPayment(who, x.paymentId, action == 'received');
        said = s.t(action == 'received' ? 'seSaidReceived' : 'seSaidMissing');
      default:
        await source.givenBack(who, x.paymentId);
        said = s.t('seReturned');
    }
  } catch (e) {
    said = e is ActionFailure ? e.message : s.t('tuLoadError');
  }
  sayNow(messenger, said);
  busy?.call(false);
  return true;
}

/// Says it straight away: a confirmation still on screen makes room.
void sayNow(ScaffoldMessengerState messenger, String text) => messenger
  ..removeCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirmCancelSession(BuildContext context, AppState s) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(s.t('seCancelAsk')), actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('tuKeep'))),
        FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(s.t('seCancel'))),
      ]),
    ) ==
    true;

/// Marks a session done or cancels it (asking first), and says what happened. False when nothing was changed.
Future<bool> changeSession(BuildContext context, AppState s, TutorSource source, Profile who, TutorSession x, String status, {void Function(bool)? busy}) async {
  if (status == 'cancelled' && !await confirmCancelSession(context, s)) return false;
  if (!context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  busy?.call(true);
  String said;
  try {
    await source.setSession(who, x.id, status);
    said = s.t(status == 'done' ? 'seMarked' : 'seCancelledToast');
  } catch (e) {
    said = e is ActionFailure ? e.message : s.t('tuLoadError');
  }
  sayNow(messenger, said);
  busy?.call(false);
  // read again either way: a refusal usually means the other side changed it first
  return true;
}

/// Sets a session on one of the accepted requests. True when one was saved.
Future<bool> showSessionSheet(BuildContext context, {required AppState state, required TutorSource source, required List<TutorRequest> accepted, String requestId = '', List<TutorSession> earlier = const []}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _SessionForm(state: state, source: source, accepted: accepted, requestId: requestId, earlier: earlier),
    ) ==
    true;

class _SessionForm extends StatefulWidget {
  const _SessionForm({required this.state, required this.source, required this.accepted, required this.requestId, required this.earlier});
  final AppState state;
  final TutorSource source;
  final List<TutorRequest> accepted;
  final String requestId;
  /// The tutor's sessions so far: the last one for a student fills in the time, length and fee.
  final List<TutorSession> earlier;
  @override
  State<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends State<_SessionForm> {
  late String _request;
  late DateTime _day;
  late TimeOfDay _time;
  int _minutes = 60;
  final _fee = TextEditingController(), _note = TextEditingController();
  String _error = '';
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    _request = widget.accepted.any((r) => r.id == widget.requestId) ? widget.requestId : widget.accepted.first.id;
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day + 1);
    _likeLast();
  }

  /// What the last session with this student was like, so it is not typed again.
  void _likeLast() {
    final last = widget.earlier.where((x) => x.requestId == _request && x.status != 'cancelled').lastOrNull;
    _time = last == null ? const TimeOfDay(hour: 16, minute: 0) : TimeOfDay.fromDateTime(last.startsAt);
    _minutes = last?.minutes ?? 60;
    _fee.text = last == null || last.feeMinor == 0 ? '' : (last.feeMinor % 100 == 0 ? '${last.feeMinor ~/ 100}' : (last.feeMinor / 100).toStringAsFixed(2));
  }

  @override
  void dispose() {
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  String _name(TutorRequest r) => [r.learnerName.isEmpty ? r.requesterName : r.learnerName, r.subject].where((x) => x.isNotEmpty).join(' · ');

  Future<void> _pickDay() async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: today, lastDate: DateTime(now.year, now.month, now.day + sessionMaxDaysAhead - 1));
    if (d != null && mounted) setState(() => _day = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null && mounted) setState(() => _time = t);
  }

  Future<void> _save() async {
    final text = _fee.text.trim().replaceAll(',', '.');
    final birr = text.isEmpty ? 0.0 : double.tryParse(text);
    if (birr == null || birr.isNaN || birr.isInfinite || birr < 0) {
      setState(() => _error = s.t('seBadFee'));
      return;
    }
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.source.schedule(SessionDraft(
          requestId: _request, start: DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute), minutes: _minutes, feeMinor: (birr * 100).round(), note: _note.text.trim()));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('tuLoadError'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final lengths = {30, 60, 90, 120, _minutes}.toList()..sort();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(icon: Icons.event_available_outlined, title: s.t('seSet'), subtitle: widget.accepted.length == 1 ? _name(widget.accepted.first) : '', color: cs.primary),
          const SizedBox(height: 8),
          if (widget.accepted.length > 1)
            DropdownButtonFormField<String>(
              key: const Key('session-student'),
              initialValue: _request,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.t('tuLearner')),
              items: [for (final r in widget.accepted) DropdownMenuItem(value: r.id, child: Text(_name(r), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() { _request = v ?? _request; _likeLast(); }),
            ),
          ListTile(key: const Key('session-day'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event), title: Text(s.t('seDay')),
              trailing: Text(dayMonth(_day), style: tt.titleMedium), onTap: _pickDay),
          ListTile(key: const Key('session-time'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.schedule), title: Text(s.t('seTime')),
              trailing: Text(clockTime(DateTime(2000, 1, 1, _time.hour, _time.minute)), style: tt.titleMedium), onTap: _pickTime),
          Text(s.t('seLength'), style: tt.labelLarge),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final m in lengths) ChoiceChip(label: Text(s.t('compMinutes').replaceFirst('{n}', '$m')), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m)),
          ]),
          const SizedBox(height: 12),
          TextField(key: const Key('session-fee'), controller: _fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.t('seFee'), isDense: true)),
          const SizedBox(height: 4),
          Text(s.t('sePayNoteTutor'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          TextField(key: const Key('session-note'), controller: _note, maxLength: sessionMaxNote, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: s.t('seNote'), counterText: '', isDense: true)),
          const SizedBox(height: 12),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: cs.error)))),
          FilledButton(key: const Key('session-save'), onPressed: _busy ? null : _save, child: Text(s.t('seSet'))),
        ]),
      ),
    );
  }
}
