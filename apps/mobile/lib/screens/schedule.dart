import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;
import 'parts.dart' show failText;
import 'sessions.dart';

/// A tutor's Schedule place: their tutoring sessions, then the lectures they are due to give. A lecture gets its new time here; its slides and notes are written on the website.
class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key, required this.state, required this.live, required this.demo, required this.tutors, required this.openSite, required this.openCourse, this.openEarnings, this.openRecord, this.changed, this.onSessions});
  final AppState state;
  /// The tutor's earnings, and recording a short lesson.
  final VoidCallback? openEarnings, openRecord;
  final Diary live;
  final Diary demo;
  final TutorSource tutors;
  final void Function(String route, String title) openSite;
  /// The course's own page in the app.
  final void Function(String id) openCourse;

  /// Counts up when requests or sessions may have changed somewhere else.
  final ValueListenable<int>? changed;

  /// A session was set, marked done or cancelled here: other places read again.
  final VoidCallback? onSessions;
  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late Future<List<Lecture>> _data;
  String? _for;
  /// Null until read, or when the database has not had sessions added yet: the part is then left out.
  List<TutorSession>? _sessions;
  List<TutorRequest> _accepted = const [];
  bool _sessionsFailed = false;
  String _busy = '';
  AppState get s => widget.state;
  Diary get _src => AppConfig.live ? widget.live : widget.demo;
  Profile get _me => s.user ?? const Profile(id: '', username: '', fullName: '', role: 'tutor');

  @override
  void initState() {
    super.initState();
    widget.changed?.addListener(_loadSessions);
  }

  @override
  void dispose() {
    widget.changed?.removeListener(_loadSessions);
    super.dispose();
  }

  void _plan() {
    final key = _me.id;
    if (key == _for) return;
    _for = key;
    _data = _src.mine(_me);
    _sessions = null;
    _accepted = const [];
    _sessionsFailed = false;
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final who = _me;
    try {
      final all = await widget.tutors.sessions(who);
      final inbox = all == null ? const <TutorRequest>[] : await widget.tutors.incoming(who);
      if (!mounted || _me.id != who.id) return;
      setState(() {
        _sessions = all?.where((x) => x.asTutor).toList();
        _accepted = inbox.where((r) => r.status == 'accepted').toList();
        _sessionsFailed = false;
      });
    } catch (_) {
      if (mounted && _me.id == who.id) setState(() => _sessionsFailed = true);
    }
  }

  /// After a change here: the others read again (which brings this one along), or just this one.
  Future<void> _changed() async => widget.onSessions != null ? widget.onSessions!() : await _loadSessions();

  void _reload() {
    setState(() {
      _data = _src.mine(_me);
    });
    _loadSessions();
  }

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showSessionSheet(context, state: s, source: widget.tutors, accepted: _accepted, earlier: _sessions ?? const [])) return;
    sayNow(messenger, s.t('seSaved'));
    if (mounted) await _changed();
  }

  Future<void> _set(TutorSession x, String status) async {
    final tried = await changeSession(context, s, widget.tutors, _me, x, status, busy: (on) {
      if (mounted) setState(() => _busy = on ? x.id : '');
    });
    if (tried && mounted) await _changed();
  }

  Future<void> _money(TutorSession x, String action) async {
    final tried = await settleSession(context, s, widget.tutors, _me, x, action, busy: (on) {
      if (mounted) setState(() => _busy = on ? x.id : '');
    });
    if (tried && mounted) await _changed();
  }

  Future<void> _lecture(Lecture l) async {
    final messenger = ScaffoldMessenger.of(context);
    final did = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _LectureForm(state: s, source: _src, lecture: l));
    if (!mounted || did == null) return;
    if (did == 'course') return widget.openCourse(l.courseId);
    sayNow(messenger, s.t('leMoved'));
    _reload();
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  List<Widget> _sessionPart(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final all = _sessions;
    final head = Row(children: [
      Expanded(child: Text(s.t('seTitle'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
      if (widget.tutors.isDemo) SmallChip(s.t('sample'), color: const Color(0xFF9A6A07)),
    ]);
    if (_sessionsFailed && all == null) return [head, EmptyNote(s.t('tuLoadError')), Center(child: TextButton(onPressed: _loadSessions, child: Text(s.t('retry')))), const SizedBox(height: 8)];
    if (all == null) return const [];
    final now = DateTime.now();
    final toMark = all.where((x) => x.scheduled && x.started(now)).toList();
    final coming = all.where((x) => x.scheduled && !x.started(now)).toList();
    // a fee to confirm or to give back is not folded away with the rest
    final money = all.where((x) => !x.scheduled && (x.waitingForTutor || x.toReturn)).toList();
    final earlier = all.where((x) => !x.scheduled && !money.contains(x)).toList().reversed.take(10).toList();
    Widget label(String key) => Padding(padding: const EdgeInsets.fromLTRB(2, 6, 0, 6), child: Text(s.t(key), style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)));
    SessionCard card(TutorSession x, {bool done = false, bool drop = false}) => SessionCard(
        state: s, session: x, busy: _busy == x.id, onDone: done ? () => _set(x, 'done') : null, onCancel: drop ? () => _set(x, 'cancelled') : null,
        onMoney: (action) => _money(x, action));
    return [
      head,
      const SizedBox(height: 8),
      FilledButton.icon(key: const Key('set-session'), onPressed: _accepted.isEmpty ? null : _add, icon: const Icon(Icons.add), label: Text(s.t('seSet'))),
      if (_accepted.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('seNeedAccept'), style: tt.bodySmall)),
      if (widget.openEarnings != null || widget.openRecord != null) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 8, children: [
        if (widget.openEarnings != null) TextButton.icon(key: const Key('sc-earnings'), onPressed: widget.openEarnings, icon: const Icon(Icons.payments_outlined), label: Text(s.t('eaTitle'))),
        if (widget.openRecord != null) TextButton.icon(key: const Key('sc-record'), onPressed: widget.openRecord, icon: const Icon(Icons.videocam_outlined), label: Text(s.t('reTitle'))),
      ])),
      const SizedBox(height: 8),
      if (all.isEmpty) EmptyNote(s.t('seNone')),
      if (money.isNotEmpty) ...[label('seMoney'), for (final x in money) card(x)],
      if (toMark.isNotEmpty) ...[label('seToMark'), for (final x in toMark) card(x, done: true, drop: true)],
      if (coming.isNotEmpty) ...[label('seComing'), for (final x in coming) card(x, drop: true)],
      EarlierSessions(state: s, sessions: earlier),
      const SizedBox(height: 12),
      Text(s.t('seLectures'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _plan();
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        ..._sessionPart(context),
        Text(s.t('scheduleHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 12),
        FutureBuilder<List<Lecture>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Loading();
            if (snap.hasError) return Column(children: [EmptyNote(s.t('scheduleLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
            final list = snap.data!;
            if (list.isEmpty) return EmptyNote(s.t('scheduleNone'));
            return Column(children: [
              for (final l in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    key: Key('lecture-${l.id}'),
                    onTap: () => _lecture(l),
                    leading: DateBadge(date: l.at, color: cs.primary),
                    title: Text(l.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      if (l.at != null) '${_two(l.at!.hour)}:${_two(l.at!.minute)}',
                      if (l.minutes > 0) s.t('compMinutes').replaceFirst('{n}', '${l.minutes}'),
                      if (l.room.isNotEmpty) l.room,
                      l.course,
                    ].where((x) => x.isNotEmpty).join(' · ')),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(key: const Key('schedule-web'), onPressed: () => widget.openSite('#lectures', s.t('barSchedule')), icon: const Icon(Icons.open_in_browser), label: Text(s.t('scheduleOnWeb'))),
      ]),
    );
  }
}

/// One coming lecture: give it another day, time or length, or open its course.
class _LectureForm extends StatefulWidget {
  const _LectureForm({required this.state, required this.source, required this.lecture});
  final AppState state;
  final Diary source;
  final Lecture lecture;
  @override
  State<_LectureForm> createState() => _LectureFormState();
}

class _LectureFormState extends State<_LectureForm> {
  late DateTime _at = widget.lecture.at ?? DateTime.now();
  late int _minutes = widget.lecture.minutes > 0 ? widget.lecture.minutes : 45;
  bool _busy = false;
  String _error = '';
  AppState get s => widget.state;
  bool get _same => _at == widget.lecture.at && _minutes == widget.lecture.minutes;

  Future<void> _day() async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(context: context, initialDate: _at.isBefore(today) ? today : _at, firstDate: today, lastDate: DateTime(now.year + 1, now.month, now.day));
    if (d != null && mounted) setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
  }

  Future<void> _time() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t != null && mounted) setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    if (_at.isBefore(DateTime.now())) return setState(() => _error = s.t('lePast'));
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.source.move(widget.lecture, _at, _minutes);
      if (mounted) Navigator.pop(context, 'moved');
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, l = widget.lecture;
    final lengths = {30, 45, 60, 90, _minutes}.toList()..sort();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(icon: Icons.co_present_outlined, title: l.title, subtitle: l.course, color: cs.primary),
        const SizedBox(height: 8),
        ListTile(key: const Key('lecture-day'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event), title: Text(s.t('seDay')), trailing: Text(shortDate(_at), style: tt.titleMedium), onTap: _busy ? null : _day),
        ListTile(key: const Key('lecture-time'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.schedule), title: Text(s.t('seTime')), trailing: Text(clockTime(_at), style: tt.titleMedium), onTap: _busy ? null : _time),
        Text(s.t('seLength'), style: tt.labelLarge),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final m in lengths) ChoiceChip(key: Key('lecture-min-$m'), label: Text(s.t('compMinutes').replaceFirst('{n}', '$m')), selected: _minutes == m, onSelected: _busy ? null : (_) => setState(() => _minutes = m)),
        ]),
        const SizedBox(height: 10),
        Text(s.t('leSeen'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('lecture-error'), style: TextStyle(color: cs.error)))),
        const SizedBox(height: 14),
        FilledButton(key: const Key('lecture-save'), onPressed: _busy || _same ? null : _save, child: Text(s.t('leMove'))),
        const SizedBox(height: 8),
        OutlinedButton(key: const Key('lecture-course'), onPressed: _busy ? null : () => Navigator.pop(context, 'course'), child: Text(s.t('leCourse'))),
      ]),
    );
  }
}
