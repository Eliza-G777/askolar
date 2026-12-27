import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote, SchoolEventCard;
import 'sessions.dart' show shortDate;

/// The school board for its staff (a teacher's School place, a school admin's Notices place): what is on it, a new notice from
/// the phone, taking one down, and what is coming up. The database decides who may; the website has the rest.
class NoticesTab extends StatefulWidget {
  const NoticesTab({super.key, required this.state, required this.live, required this.demo, required this.openLink});
  final AppState state;
  final NoticeBoard live;
  final NoticeBoard demo;
  final void Function(String link) openLink;
  @override
  State<NoticesTab> createState() => _NoticesTabState();
}

class _NoticesTabState extends State<NoticesTab> {
  late Future<(List<SchoolNotice>, List<SchoolEvent>)> _data;
  Map<String, NoticeReads> _reads = const {};
  String? _for;
  AppState get s => widget.state;
  NoticeBoard get _src => AppConfig.live ? widget.live : widget.demo;
  String get _school => s.user?.schoolId ?? '';

  void _plan() {
    final key = '${s.user?.id}|$_school';
    if (key == _for) return;
    _for = key;
    _data = _load();
  }

  Future<(List<SchoolNotice>, List<SchoolEvent>)> _load() async {
    final notices = await _src.list(_school);
    _reads = const {};
    try {
      _reads = await _src.reads(_school);
    } catch (_) {}
    var events = <SchoolEvent>[];
    try {
      events = await _src.events(_school);
    } catch (_) {} // the calendar is a bonus: the notices still show without it
    return (notices, events);
  }

  void _reload() => setState(() {
        _data = _load();
      });

  void _say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _new() async {
    HapticFeedback.selectionClick();
    final posted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NoticeForm(state: s, source: _src, school: _school),
    );
    if (posted == true && mounted) {
      _say(s.t('noticePosted'));
      _reload();
    }
  }

  Future<void> _remove(SchoolNotice n) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s.t('noticeRemove')),
        content: Text(n.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('cancel'))),
          TextButton(key: const Key('confirm-remove'), onPressed: () => Navigator.pop(d, true), child: Text(s.t('noticeRemoveYes'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await _src.remove(n.id);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _say(e is ActionFailure ? e.message : s.t('rollSaveError'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final noSchool = !_src.isDemo && _school.isEmpty;
    if (!noSchool) _plan();
    return RefreshIndicator(
      onRefresh: () async {
        if (!noSchool) _reload();
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(s.t('schoolNotices'), style: tt.headlineSmall),
        const SizedBox(height: 4),
        Text(s.t('noticeHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 12),
        if (noSchool)
          EmptyNote(s.t('noticeNoSchool'))
        else ...[
          SizedBox(width: double.infinity, child: FilledButton.icon(key: const Key('new-notice'), onPressed: _new, icon: const Icon(Icons.add), label: Text(s.t('newNotice')))),
          const SizedBox(height: 12),
          FutureBuilder<(List<SchoolNotice>, List<SchoolEvent>)>(
            future: _data,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Loading();
              if (snap.hasError) return Column(children: [EmptyNote(s.t('noticeLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
              final (list, events) = snap.data!;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (list.isEmpty) EmptyNote(s.t('noticeNone')),
                for (final n in list)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(Icons.campaign_outlined, color: cs.primary),
                      title: Text(n.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          [if (n.date != null) shortDate(n.date!), if (n.body.isNotEmpty) n.body].join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if ((_reads[n.id]?.students ?? 0) > 0) Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            [
                              s.t('readByStudents').replaceFirst('{n}', '${_reads[n.id]!.studentsRead}').replaceFirst('{m}', '${_reads[n.id]!.students}'),
                              if (_reads[n.id]!.families > 0) s.t('readByFamilies').replaceFirst('{n}', '${_reads[n.id]!.familiesRead}').replaceFirst('{m}', '${_reads[n.id]!.families}'),
                            ].join(' · '),
                            key: Key('notice-reads-${n.id}'),
                            style: tt.bodySmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ]),
                      trailing: IconButton(key: Key('delete-notice-${n.id}'), tooltip: s.t('noticeRemoveYes'), icon: const Icon(Icons.delete_outline), onPressed: () => _remove(n)),
                    ),
                  ),
                if (events.isNotEmpty) ...[
                  Padding(padding: const EdgeInsets.only(top: 16, bottom: 8), child: Text(s.t('schoolComingUp'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                  for (final e in events) SchoolEventCard(state: s, event: e),
                ],
              ]);
            },
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('notices-calendar'),
          onPressed: () => widget.openLink('#my/school/calendar'),
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(s.t('soWholeCalendar')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('notices-school'),
          onPressed: () => widget.openLink('#my/school'),
          icon: const Icon(Icons.account_balance_outlined),
          label: Text(s.t('soMine')),
        ),
      ]),
    );
  }
}

/// The new notice form. It stays open, with what was typed, until the database has accepted the notice.
class NoticeForm extends StatefulWidget {
  const NoticeForm({super.key, required this.state, required this.source, required this.school});
  final AppState state;
  final NoticeBoard source;
  final String school;
  @override
  State<NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends State<NoticeForm> {
  final _title = TextEditingController(), _body = TextEditingController(), _link = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final s = widget.state, title = _title.text.trim(), link = _link.text.trim();
    final problem = title.isEmpty ? 'noticeNeedsTitle' : (link.isNotEmpty && !link.startsWith('https://') ? 'noticeBadLink' : null);
    if (problem != null) {
      setState(() => _error = s.t(problem));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.source.post(widget.school, title: title, body: _body.text.trim(), link: link);
      if (mounted) {
        HapticFeedback.mediumImpact();
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ActionFailure ? e.message : s.t('rollSaveError');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t('newNotice'), style: tt.titleLarge),
          const SizedBox(height: 12),
          TextField(key: const Key('notice-title'), controller: _title, maxLength: 120, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('noticeTitle'))),
          TextField(key: const Key('notice-body'), controller: _body, maxLength: 2000, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('noticeBody'))),
          TextField(key: const Key('notice-link'), controller: _link, maxLength: 300, keyboardType: TextInputType.url, autocorrect: false, decoration: InputDecoration(labelText: s.t('noticeLink'), counterText: '')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_error!, style: TextStyle(color: cs.error))),
          const SizedBox(height: 12),
          FilledButton.icon(key: const Key('post-notice'), onPressed: _busy ? null : _post, icon: const Icon(Icons.send), label: Text(s.t('noticePost'))),
        ]),
      ),
    );
  }
}
