import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;
import 'parts.dart';
import 'school_office.dart';

/// A school admin's People place: who belongs to the school, found by name or username, and the code teachers join with.
/// The menu beside a person makes a family code for a student, or changes what a teacher may do; each asks once more first.
class PeopleTab extends StatefulWidget {
  const PeopleTab({super.key, required this.state, required this.live, required this.demo, required this.school});
  final AppState state;
  final SchoolRoster live;
  final SchoolRoster demo;
  final SchoolDoors school;
  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<PeopleTab> {
  late Future<(List<SchoolPerson>, String?)> _data;
  String? _for;
  String _group = 'all', _query = '';
  final _search = TextEditingController();
  AppState get s => widget.state;
  SchoolRoster get _src => AppConfig.live ? widget.live : widget.demo;
  String get _school => s.user?.schoolId ?? '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<(List<SchoolPerson>, String?)> _load() async => (await widget.school.office.people(_school), await widget.school.office.teacherCode(_school));

  void _plan() {
    final key = '${s.user?.id}|$_school';
    if (key == _for) return;
    _for = key;
    _data = _load();
  }

  void _reload() => setState(() {
        _data = _load();
      });

  /// Lets a waiting teacher in, or turns them away after asking once more.
  Future<void> _decide(SchoolPerson p, bool approve) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(p.name),
        content: Text(s.t(approve ? 'approveAsk' : 'declineAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(s.t('cancel'))),
          FilledButton(key: const Key('decide-yes'), onPressed: () => Navigator.pop(dctx, true), child: Text(s.t(approve ? 'approve' : 'decline'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    var said = s.t(approve ? 'approved' : 'declined');
    try {
      await _src.decide(p.id, approve);
    } catch (e) {
      said = e is ActionFailure ? e.message : s.t('loadError');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
    _reload();
  }

  Future<void> _change(SchoolPerson p, String what) async {
    if (what == 'code') return showCodeFor(context, widget.school, p.id, p.name);
    final ask = {'admin': ('soMakeAdminAsk', 'soMakeAdmin'), 'unadmin': ('soUnadminAsk', 'soUnadmin'), 'remove': (p.role == 'student' ? 'soRemoveAsk' : 'soRemoveTeacherAsk', 'soRemove')}[what]!;
    if (!await askFirst(context, s, title: p.name, text: s.t(ask.$1), yes: s.t(ask.$2)) || !mounted) return;
    try {
      await widget.school.office.changeMember(p.id, what);
      if (mounted) { toast(context, s.t('soSaved')); _reload(); }
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
  }

  /// What can be done with a person; nothing for myself or for an account the Supademy team runs.
  Widget? _menu(SchoolPerson p) {
    final mine = p.id == s.user?.id, teacher = const {'teacher', 'educator'}.contains(p.role);
    final can = [if (p.role == 'student') ('code', 'soMakeCode'), if (teacher && !p.admin && !mine) ('admin', 'soMakeAdmin'), if (teacher && p.admin && !mine) ('unadmin', 'soUnadmin'), if ((teacher || p.role == 'student') && !mine) ('remove', 'soRemove')];
    return can.isEmpty ? null : PopupMenuButton<String>(key: Key('person-${p.id}'), tooltip: '${s.t('soEdit')}: ${p.name}', onSelected: (v) => _change(p, v),
        itemBuilder: (_) => [for (final (v, word) in can) PopupMenuItem(key: Key('do-$v'), value: v, child: Text(s.t(word)))]);
  }

  Widget _waitingCard(SchoolPerson p) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text([if (p.username.isNotEmpty) '@${p.username}', s.t('waitingApproval')].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
            TextButton(key: Key('decline-${p.id}'), onPressed: () => _decide(p, false), child: Text(s.t('decline'))),
            FilledButton.tonal(key: Key('approve-${p.id}'), onPressed: () => _decide(p, true), child: Text(s.t('approve'))),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final noSchool = !_src.isDemo && _school.isEmpty;
    if (!noSchool) _plan();
    final more = Wrap(spacing: 8, runSpacing: 8, children: [
      for (final (place, icon, word) in [('join', Icons.vpn_key_outlined, 'soJoin'), ('families', Icons.family_restroom, 'soFamilies')])
        OutlinedButton.icon(key: Key('people-$place'), onPressed: () => widget.school.go(context, place), icon: Icon(icon), label: Text(s.t(word))),
    ]);

    if (noSchool) return ListView(padding: const EdgeInsets.all(16), children: [EmptyNote(s.t('noticeNoSchool'))]);

    return FutureBuilder<(List<SchoolPerson>, String?)>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Loading();
        if (snap.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [EmptyNote(s.t('peopleLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]));
        }
        final (everyone, code) = snap.data!;
        // whoever waits to be let in has a card at the top, and joins the list and the numbers once approved
        final waiting = [for (final p in everyone) if (p.role == 'pending') p], all = [for (final p in everyone) if (p.role != 'pending') p];
        final q = _query.trim().toLowerCase();
        final shown = [
          for (final p in all)
            if ((_group == 'all' || p.group == _group) && (q.isEmpty || p.name.toLowerCase().contains(q) || p.username.toLowerCase().contains(q))) p,
        ];
        int count(String g) => g == 'all' ? all.length : all.where((p) => p.group == g).length;
        final head = <Widget>[
          for (final p in waiting) _waitingCard(p),
          if (code != null)
            Card(
              child: ListTile(
                leading: Icon(Icons.vpn_key_outlined, color: cs.primary),
                title: Text(code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
                subtitle: Text(s.t('teacherCodeHint')),
                trailing: IconButton(
                  key: const Key('copy-teacher-code'),
                  tooltip: s.t('copyCode'),
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('copied'))));
                  },
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('people-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('peopleSearch'), isDense: true),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final (g, label) in [('all', 'peopleAll'), ('student', 'teachStudents'), ('teacher', 'peopleTeachers'), ('admin', 'peopleAdmins')])
              ChoiceChip(key: Key('people-$g'), label: Text('${s.t(label)} ${count(g)}'), selected: _group == g, onSelected: (_) => setState(() => _group = g)),
          ]),
          const SizedBox(height: 8),
          if (shown.isEmpty) EmptyNote(s.t('peopleNone')),
        ];
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          // built as it scrolls: a school can have well over a thousand people
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: head.length + shown.length + 1,
            itemBuilder: (context, i) {
              if (i < head.length) return head[i];
              final j = i - head.length;
              if (j == shown.length) return Padding(padding: const EdgeInsets.only(top: 8), child: more);
              final p = shown[j];
              final initials = p.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w.substring(0, 1)).join().toUpperCase();
              final role = p.admin ? s.t('peopleAdmin') : (p.group == 'teacher' ? s.t('peopleTeacher') : (p.group == 'student' ? s.t('peopleStudent') : p.role));
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: cs.primary.withValues(alpha: .14), child: Text(initials, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 13))),
                title: Text(p.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                subtitle: Text([if (p.username.isNotEmpty) '@${p.username}', role, if (p.grade.isNotEmpty) '${s.t('grade')} ${p.grade}'].join(' · ')),
                trailing: _menu(p),
              );
            },
          ),
        );
      },
    );
  }
}
