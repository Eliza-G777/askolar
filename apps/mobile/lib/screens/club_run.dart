import 'package:material_ui/material_ui.dart';

import '../explore_data.dart';
import '../state.dart';
import 'explore.dart';
import 'parts.dart';

/// Running a club: who asked to join, who is in it, and its name and rules. For its leaders, and its school's teachers and admins.
class ClubRunPage extends StatelessWidget {
  const ClubRunPage({super.key, required this.doors, required this.club});
  final ExploreDoors doors;
  final Club club;
  AppState get s => doors.state;

  Future<void> _do(BuildContext context, ClubPerson p, String action, Future<void> Function() again) async {
    if (action == 'remove' && !await askFirst(context, s, title: p.name, text: s.t('crRemoveAsk'), yes: s.t('exRemove'))) return;
    try {
      await doors.source.setPerson(club.id, p.id, action);
      await again();
    } catch (e) {
      if (context.mounted) toast(context, failText(s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget head(String word, [int n = 0]) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 4),
          child: Semantics(header: true, child: Text([s.t(word), if (n > 0) '($n)'].join(' '), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        );
    Widget who(ClubPerson p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(p.leads ? s.t('crLeader') : p.account == 'student' ? (p.grade.isEmpty ? s.t('roleStudent') : p.grade) : s.t('roleTeacher'), style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
        ]);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('exRun'))),
      body: Loaded<List<ClubPerson>>(
        state: s,
        load: () => doors.source.people(club.id),
        builder: (context, people, again) {
          final asked = [for (final p in people) if (p.asked) p], members = [for (final p in people) if (!p.asked) p];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const Key('club-settings'), icon: const Icon(Icons.tune), label: Text(s.t('crSettings')),
                onPressed: () async {
                  final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ClubForm(doors: doors, club: club)));
                  if (done != null && context.mounted) Navigator.of(context).pop(true);   // back on the club's page, which reads its new name
                },
              ),
            ),
            head('crAsked', asked.length),
            if (asked.isEmpty) Text(s.t('crNobody'), style: TextStyle(color: cs.onSurfaceVariant)),
            for (final p in asked) Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, children: [
                who(p),
                Wrap(spacing: 8, children: [
                  OutlinedButton(key: Key('decline-${p.id}'), onPressed: () => _do(context, p, 'decline', again), child: Text(s.t('crDecline'))),
                  FilledButton(key: Key('accept-${p.id}'), onPressed: () => _do(context, p, 'accept', again), child: Text(s.t('crAccept'))),
                ]),
              ]),
            ),
            head('crMembers', members.length),
            for (final p in members) Row(children: [
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: who(p))),
              PopupMenuButton<String>(
                key: Key('person-${p.id}'), tooltip: '${s.t('crFor')} ${p.name}',
                onSelected: (a) => _do(context, p, a, again),
                itemBuilder: (_) => [
                  PopupMenuItem(value: p.leads ? 'member' : 'leader', child: Text(s.t(p.leads ? 'crStopLead' : 'crMakeLead'))),
                  PopupMenuItem(value: 'remove', child: Text(s.t('crRemove'))),
                ],
              ),
            ]),
            const SizedBox(height: 12),
            Text(s.t('crOnlyYou'), style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          ]);
        },
      ),
    );
  }
}

/// A club's name, what it does, who finds it and how people join. Gives back the club's address when it is saved.
class ClubForm extends StatefulWidget {
  const ClubForm({super.key, required this.doors, this.club, this.schoolId = ''});
  final ExploreDoors doors;
  /// Null makes a new club for [schoolId].
  final Club? club;
  final String schoolId;
  @override
  State<ClubForm> createState() => _ClubFormState();
}

class _ClubFormState extends State<ClubForm> {
  late final _name = TextEditingController(text: widget.club?.name), _am = TextEditingController(text: widget.club?.nameAm), _about = TextEditingController(text: widget.club?.description);
  late String _seen = widget.club?.visibility ?? 'school', _join = widget.club?.joinRule ?? 'ask';
  bool _busy = false;
  String _error = '';
  AppState get s => widget.doors.state;

  @override
  void dispose() {
    for (final c in [_name, _am, _about]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) return setState(() => _error = s.t('crNeedName'));
    setState(() { _busy = true; _error = ''; });
    try {
      final slug = await widget.doors.source.saveClub(ClubDraft(id: widget.club?.id ?? '', schoolId: widget.schoolId, name: _name.text, nameAm: _am.text, description: _about.text, visibility: _seen, joinRule: _join));
      if (!mounted) return;
      toast(context, s.t('soSaved'));
      Navigator.of(context).pop(slug);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    Widget pick(String key, String word, String now, List<String> all, ValueChanged<String> set) => DropdownButtonFormField<String>(
          key: Key(key), isExpanded: true, initialValue: now, decoration: InputDecoration(labelText: s.t(word)),
          items: [for (final x in all) DropdownMenuItem(value: x, child: Text(s.t('${key}_$x'), overflow: TextOverflow.ellipsis))],
          onChanged: _busy ? null : (v) => setState(() => set(v ?? now)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t(widget.club == null ? 'crNew' : 'crSettings'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(key: const Key('cr-name'), controller: _name, enabled: !_busy, maxLength: 120, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('crName'), counterText: '')),
          gap,
          TextField(key: const Key('cr-am'), controller: _am, enabled: !_busy, maxLength: 120, decoration: InputDecoration(labelText: s.t('crNameAm'), counterText: '')),
          gap,
          TextField(key: const Key('cr-about'), controller: _about, enabled: !_busy, maxLength: 2000, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('crAbout'), alignLabelWithHint: true, counterText: '')),
          gap,
          pick('crSeen', 'crSeen', _seen, const ['public', 'school', 'members'], (v) => _seen = v),
          gap,
          pick('crJoin', 'crJoin', _join, const ['open', 'ask', 'closed'], (v) => _join = v),
          gap,
          Text(s.t('crVisitors'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.4)),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('cr-error'), style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)))),
          const SizedBox(height: 16),
          FilledButton(key: const Key('cr-save'), onPressed: _busy ? null : _save, child: Text(s.t('soSave'))),
        ]),
      ),
    );
  }
}

/// Asks why something is hidden, because its writer is told. Null when the leader thinks again.
Future<String?> askWhy(BuildContext context, AppState s) {
  final why = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(s.t('crHide')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('crHideWhy')),
        const SizedBox(height: 12),
        TextField(key: const Key('hide-why'), controller: why, maxLength: 300, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: s.t('crReason'), counterText: '')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(s.t('cancel'))),
        FilledButton(key: const Key('hide-yes'), onPressed: () => Navigator.pop(d, why.text.trim()), child: Text(s.t('crHide'))),
      ],
    ),
  );
}
