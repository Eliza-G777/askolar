import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import '../tutor_calls.dart';
import 'tutors.dart' show subjectLabel;

const _gold = Color(0xFF9A6A07), _green = Color(0xFF1F8A5B), _clay = Color(0xFFB5452F);

/// Reads something about these requests; null when it could not be read, so the rest of the page still shows.
Future<T?> callsOf<T>(Future<T?> Function() read) async {
  try {
    return await read();
  } catch (_) {
    return null;
  }
}

/// Opens the form and says what happened. True when a request was sent.
Future<bool> askAllTutors(BuildContext context, AppState s, TutorSource source) async {
  final who = s.user, messenger = ScaffoldMessenger.of(context);
  if (who == null) return false;
  final rules = await source.familyRules();
  if (!context.mounted) return false;
  final status = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => AskAllSheet(state: s, desk: source.calls, who: who, rules: rules));
  if (status == null) return false;
  messenger.showSnackBar(SnackBar(content: Text(s.t(status == 'waiting_parent' ? 'caSentParent' : 'caSent'))));
  return true;
}

Future<bool> sureToEnd(BuildContext context, AppState s) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(s.t('caEndAsk')), actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('tuKeep'))),
        FilledButton(key: const Key('end-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(s.t('caEnd'))),
      ]),
    ) ==
    true;

/// The quickest way to a tutor, above the list of them.
class AskAllCard extends StatelessWidget {
  const AskAllCard({super.key, required this.state, required this.open, required this.onAsk});
  final AppState state;
  final int open;
  final VoidCallback onAsk;
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(state.t('caAsk'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(state.t('caAskText'), style: tt.bodyMedium),
          if (open > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text(state.t('caOpenCount').replaceFirst('{n}', '$open'), style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(height: 10),
          FilledButton.icon(key: const Key('ask-all'), onPressed: onAsk, icon: const Icon(Icons.bolt), label: Text(state.t('caNow'))),
        ]),
      ),
    );
  }
}

/// One short form for every tutor of the subject. It gives back the request's state, or nothing when closed.
class AskAllSheet extends StatefulWidget {
  const AskAllSheet({super.key, required this.state, required this.desk, required this.who, required this.rules});
  final AppState state;
  final CallDesk desk;
  final Profile who;
  final String rules;
  @override
  State<AskAllSheet> createState() => _AskAllSheetState();
}

class _AskAllSheetState extends State<AskAllSheet> {
  static const _grades = ['KG', 'Grade 1-4', 'Grade 5-8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University'];
  late final _name = TextEditingController(text: _parent ? '' : widget.who.firstName);
  final _area = TextEditingController(), _times = TextEditingController(), _message = TextEditingController(), _price = TextEditingController();
  late String _grade = _parent ? '' : _grades.firstWhere((x) => x == widget.who.grade || x == 'Grade ${widget.who.grade}', orElse: () => '');
  String _subject = '', _mode = 'online', _error = '';
  bool _agree = false, _busy = false;
  bool get _parent => widget.who.role == 'parent';
  AppState get s => widget.state;

  @override
  void dispose() {
    for (final c in [_name, _area, _times, _message, _price]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final problem = _subject.isEmpty ? 'tuNeedSubject' : _parent && _name.text.trim().isEmpty ? 'tuNeedName' : _message.text.trim().isEmpty ? 'caNeedHelp' : !_agree ? 'tuNeedAgree' : '';
    if (problem.isNotEmpty) return setState(() => _error = s.t(problem));
    setState(() { _busy = true; _error = ''; });
    try {
      final status = await widget.desk.ask(widget.who, CallDraft(subjectId: _subject, subject: subjectLabel(s, _subject), mode: _mode, area: _area.text.trim(), learnerName: _name.text.trim(), learnerGrade: _grade,
          times: _times.text.trim(), message: _message.text.trim(), budget: int.tryParse(_price.text.trim()), agree: _agree));
      if (mounted) Navigator.of(context).pop(status);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('tuLoadError'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    const gap = SizedBox(height: 10);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.bolt, title: s.t('caAsk'), subtitle: s.t('caAskText')),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(key: const Key('call-subject'), isExpanded: true, decoration: InputDecoration(labelText: s.t('tuSubject')),
            items: [for (final id in tutorSubjectIds) DropdownMenuItem(value: id, child: Text(subjectLabel(s, id), overflow: TextOverflow.ellipsis))], onChanged: (v) => _subject = v ?? ''),
        gap,
        DropdownButtonFormField<String>(initialValue: _grade.isEmpty ? null : _grade, isExpanded: true, decoration: InputDecoration(labelText: s.t('tuGrade')),
            items: [for (final g in _grades) DropdownMenuItem(value: g, child: Text(g))], onChanged: (v) => _grade = v ?? ''),
        // only a parent asks for sessions in person
        if (_parent) ...[
          gap,
          Wrap(spacing: 8, children: [
            for (final (id, label) in [('online', 'tuOnline'), ('in_person', 'tuInPerson')]) ChoiceChip(label: Text(s.t(label)), selected: _mode == id, onSelected: (_) => setState(() => _mode = id)),
          ]),
          if (_mode == 'in_person') ...[gap, TextField(controller: _area, maxLength: 120, decoration: InputDecoration(labelText: s.t('tuArea'), counterText: ''))],
          gap,
          TextField(key: const Key('call-name'), controller: _name, maxLength: 40, decoration: InputDecoration(labelText: s.t('tuChildName'), counterText: '')),
        ],
        gap,
        TextField(key: const Key('call-help'), controller: _message, maxLength: 1000, minLines: 2, maxLines: 5, decoration: InputDecoration(labelText: s.t('tuHelp'), counterText: '')),
        gap,
        TextField(controller: _times, maxLength: 300, decoration: InputDecoration(labelText: s.t('tuTimes'), counterText: '')),
        gap,
        TextField(key: const Key('call-price'), controller: _price, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)], decoration: InputDecoration(labelText: s.t('caPrice'))),
        const SizedBox(height: 12),
        Text(s.t('caNoName'), style: tt.bodySmall),
        if (!_parent) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t('tuChildNote'), style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        InfoBox(title: s.t('tuRules'), icon: Icons.shield_outlined, child: Text(widget.rules, style: tt.bodySmall)),
        CheckboxListTile(key: const Key('call-agree'), value: _agree, contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: Text(s.t('tuAgree')), onChanged: (v) => setState(() => _agree = v ?? false)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: cs.error)))),
        FilledButton(key: const Key('call-send'), onPressed: _busy ? null : _send, child: Text(s.t('caNow'))),
      ]),
    );
  }
}

/// What both sides read of one request.
class _CallCard extends StatelessWidget {
  const _CallCard({required this.state, required this.call, required this.chip, required this.actions});
  final AppState state;
  final TutorCall call;
  final Widget chip;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final s = state, c = call, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    Widget line(String key, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 4), child: Text.rich(TextSpan(children: [TextSpan(text: '${s.t(key)}: ', style: TextStyle(color: cs.onSurfaceVariant)), TextSpan(text: value)])));
    return Card(
      key: Key('call-${c.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(c.subject, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)), SmallChip(s.t(c.mode == 'in_person' ? 'tuInPerson' : 'tuOnline')), chip]),
          line('tuWithTutor', c.tutorName),
          line('tuChild', c.child),
          line('tuGrade', c.grade),
          line('tuPlace', c.area),
          line('tuWhen', c.times),
          line('caPriceLine', c.budget == null ? '' : s.t('caPerHour').replaceFirst('{n}', '${c.budget}')),
          if (c.message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${c.message}”', style: const TextStyle(fontStyle: FontStyle.italic))),
          if (actions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: actions)),
        ]),
      ),
    );
  }
}

/// A family's request to all tutors: still looking, waiting for a parent's yes, or a child's that a tutor took.
class FamilyCallCard extends StatelessWidget {
  const FamilyCallCard({super.key, required this.state, required this.call, required this.busy, required this.onAnswer, required this.onEnd, required this.onAgain});
  final AppState state;
  final TutorCall call;
  final bool busy;
  final void Function(bool yes) onAnswer;
  final VoidCallback onEnd, onAgain;
  @override
  Widget build(BuildContext context) {
    final s = state, c = call, ask = !c.mine && c.waitingParent;
    final (text, color) = switch (c.status) {
      'waiting_parent' => ('tuWaitingParent', _gold),
      'parent_declined' => (c.mine ? 'tuParentSaidNo' : 'tuYouSaidNo', _clay),
      'taken' => ('tuAccepted', _green),
      'expired' => ('caExpired', null),
      _ => ('caLooking', _gold),
    };
    return _CallCard(state: s, call: c, chip: SmallChip(s.t(text), color: color), actions: [
      if (ask) ...[
        Text(s.t('caTutorsSee'), style: Theme.of(context).textTheme.bodySmall),
        FilledButton(key: Key('call-yes-${c.id}'), onPressed: busy ? null : () => onAnswer(true), child: Text(s.t('caYes'))),
        OutlinedButton(key: Key('call-no-${c.id}'), onPressed: busy ? null : () => onAnswer(false), child: Text(s.t('tuNo'))),
      ] else if (c.isOpen || c.status == 'taken')
        TextButton(key: Key('call-end-${c.id}'), onPressed: busy ? null : onEnd, child: Text(s.t('caEnd')))
      else if (c.status == 'expired' && c.mine)
        FilledButton.tonal(key: Key('call-again-${c.id}'), onPressed: onAgain, child: Text(s.t('caAgain'))),
    ]);
  }
}

/// A request any matching tutor may take.
class OpenCallCard extends StatelessWidget {
  const OpenCallCard({super.key, required this.state, required this.call, required this.busy, required this.onTake});
  final AppState state;
  final TutorCall call;
  final bool busy;
  final VoidCallback onTake;
  @override
  Widget build(BuildContext context) => _CallCard(state: state, call: call, chip: SmallChip(state.t('caOpenToAll'), color: _gold), actions: [
        FilledButton(key: Key('take-${call.id}'), onPressed: busy ? null : onTake, child: Text(state.t('tuAccept'))),
      ]);
}

/// "Available now", for three hours at a time.
class AvailableSwitch extends StatelessWidget {
  const AvailableSwitch({super.key, required this.state, required this.now, required this.busy, required this.onChanged});
  final AppState state;
  final TutorNow now;
  final bool busy;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final on = now.until != null && now.until!.isAfter(DateTime.now());
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        key: const Key('available-now'),
        value: on,
        onChanged: busy ? null : onChanged,
        title: Text(state.t('caAvailable'), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(on ? state.t('caAvailableOn').replaceFirst('{t}', TimeOfDay.fromDateTime(now.until!).format(context)) : state.t('caAvailableOff')),
      ),
    );
  }
}
