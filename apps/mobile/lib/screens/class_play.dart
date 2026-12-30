part of 'school_office.dart';

/// The lab challenges of a class: a teacher sets and marks them, a student answers them.
class _Challenges extends StatelessWidget {
  const _Challenges({required this.page, required this.room, required this.staff});
  final _ClassPageState page;
  final ClassRoom room;
  final bool staff;
  AppState get s => page.s;
  ClassPlay get _play => page.widget.doors.play;
  String get _me => AppConfig.live ? s.user?.id ?? '' : DemoClassPlay.me;

  Future<bool> _edit(BuildContext context, Challenge? c, List<WorkChoice> labs) {
    final title = TextEditingController(text: c?.title ?? ''), about = TextEditingController(text: c?.about ?? ''), unit = TextEditingController(text: c?.unit ?? ''), badge = TextEditingController(text: c?.badge ?? '');
    final answer = TextEditingController(text: c?.answer == null ? '' : '${c!.answer}'), error = TextEditingController(text: c == null || c.tolerance == 0 ? '' : '${c.tolerance}'), points = TextEditingController(text: '${c?.points ?? 10}');
    var lab = c?.lab ?? '', kind = c?.kind ?? 'number', due = c?.due;
    num? n(TextEditingController x) => num.tryParse(x.text.trim().replaceAll(',', '.'));
    const number = TextInputType.numberWithOptions(decimal: true, signed: true);
    return _form(context, _Form(
      state: s, title: s.t(c == null ? 'cpNew' : 'cpEdit'),
      fields: (context, set) => [
        _field(s, 'gbTitle', title, max: 150),
        DropdownButtonFormField<String>(key: const Key('f-cpLab'), initialValue: labs.any((x) => x.id == lab) ? lab : '', isExpanded: true, decoration: InputDecoration(labelText: s.t('cpLab')),
            items: [DropdownMenuItem(value: '', child: Text(s.t('cpAnyLab'))), for (final x in labs) DropdownMenuItem(value: x.id, child: Text(x.title, overflow: TextOverflow.ellipsis))], onChanged: (v) => set(() => lab = v ?? '')),
        // which mission of a lab counts is chosen on the website, where the lab can list them; one made there keeps it
        SegmentedButton<String>(segments: [for (final k in ['number', 'report', if (c?.kind == 'mission') 'mission']) ButtonSegment(value: k, label: Text(s.t('cpKind_$k')))], selected: {kind}, onSelectionChanged: (v) => set(() => kind = v.first)),
        if (kind == 'number') ...[_field(s, 'cpAnswer', answer, max: 20, type: number), _field(s, 'cpError', error, max: 20, type: number, hint: '0.01'), _field(s, 'cpUnit', unit, max: 20)],
        _field(s, 'cpPoints', points, max: 4, type: TextInputType.number),
        _field(s, 'cpBadge', badge),
        _field(s, 'clInstructions', about, max: 3000, lines: 3),
        _dayButton(context, s, 'clDue', due, (d) => set(() => due = d)),
      ],
      check: () => title.text.trim().isEmpty ? 'gbNeedTitle' : kind == 'number' && n(answer) == null ? 'cpNeedAnswer' : null,
      save: () => _play.save(room.id, Challenge(id: c?.id ?? '', title: title.text, lab: lab, kind: kind, about: about.text, unit: kind == 'number' ? unit.text : '', badge: badge.text, target: kind == 'mission' ? c!.target : '', due: due,
          points: (int.tryParse(points.text.trim()) ?? 0).clamp(0, 1000), answer: kind == 'number' ? n(answer) : null, tolerance: (n(error) ?? 0).abs())),
      delete: c == null ? null : () => _play.remove(c.id),
    ));
  }

  Future<bool> _mark(BuildContext context, Challenge c, ChallengeTry t, String name) {
    final score = TextEditingController(text: '${c.points}'), words = TextEditingController(text: t.feedback);
    var passed = true;
    return _form(context, _Form(
      state: s, title: '$name: ${c.title}',
      fields: (context, set) => [
        if (t.report.isNotEmpty) OutlinedButton.icon(key: const Key('mark-report'), onPressed: () => page.widget.doors.openLink('#report-${t.report}'), icon: const Icon(Icons.description_outlined), label: Text(s.t('cpReadReport'))),
        _field(s, 'cpPoints', score, max: 6, type: TextInputType.number),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: passed, onChanged: (v) => set(() => passed = v), title: Text(s.t('dkPassed'))),
        _field(s, 'cpFeedback', words, max: 2000, lines: 3),
      ],
      check: () { final v = num.tryParse(score.text.trim().replaceAll(',', '.')); return v == null || v < 0 || v > c.points ? 'cpBadScore' : null; },
      save: () => _play.mark(t.id, num.parse(score.text.trim().replaceAll(',', '.')), passed, words.text.trim()),
    ));
  }

  /// A number for a number challenge; one of my lab reports for the other kind.
  Future<void> _hand(BuildContext context, Challenge c, Future<void> Function() again) async {
    var reports = const <({String id, String title})>[], pick = '';
    if (c.kind == 'report') {
      try { reports = await _play.myReports(); } catch (e) { if (context.mounted) toast(context, failText(s, e)); return; }
      if (!context.mounted) return;
      if (reports.isEmpty) return toast(context, s.t('cpNoReports'));
      pick = reports.first.id;
    }
    final value = TextEditingController();
    bool? right;
    final sent = await _form(context, _Form(
      state: s, title: c.title,
      fields: (context, set) => [
        if (c.kind == 'number') _field(s, 'cpYourAnswer', value, max: 40, type: const TextInputType.numberWithOptions(decimal: true, signed: true), hint: c.unit.isEmpty ? null : c.unit)
        else DropdownButtonFormField<String>(key: const Key('f-cpReport'), initialValue: pick, isExpanded: true, decoration: InputDecoration(labelText: s.t('poReport')), items: [for (final r in reports) DropdownMenuItem(value: r.id, child: Text(r.title.isEmpty ? s.t('poReport') : r.title, overflow: TextOverflow.ellipsis))], onChanged: (v) => set(() => pick = v ?? pick)),
      ],
      check: () => c.kind == 'number' && num.tryParse(value.text.trim().replaceAll(',', '.')) == null ? 'cpNeedAnswer' : null,
      save: () async => right = await _play.hand(c.id, value: value.text.trim(), report: pick),
    ));
    if (!sent) return;
    if (context.mounted) toast(context, s.t(right == null ? 'cpHanded' : right! ? 'cpRight' : 'cpTryAgain'));
    await again();
  }

  @override
  Widget build(BuildContext context) => Loaded<(ChallengeBoard, List<WorkChoice>)>(
        state: s,
        load: () async {
          final labs = page._src.choices('lab').catchError((_) => <WorkChoice>[]);
          return (await _play.board(room.id, teacher: staff), await labs);
        },
        builder: (context, got, again) {
          final (board, labs) = got;
          final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, kids = [for (final p in room.people) if (!p.teacher) p];
          String lab(String id) => labs.where((x) => x.id == id).firstOrNull?.title ?? id;
          return page._list(again, 'challenges', [
            if (staff) _add(s, 'cpNew', () async { if (await _edit(context, null, labs)) await again(); }),
            if (board.challenges.isEmpty) EmptyNote(s.t('cpNone')),
            for (final c in board.challenges) Builder(builder: (context) {
              final mine = staff ? null : board.best(c.id, _me), passed = board.passed(c.id, [for (final k in kids) k.id]);
              final waiting = !staff ? const <ChallengeTry>[] : [for (final t in board.tries) if (t.challenge == c.id && t.passed == null && board.best(c.id, t.person)?.id == t.id) t];
              return Card(key: Key('challenge-${c.id}'), margin: const EdgeInsets.only(bottom: 12), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text([if (c.lab.isNotEmpty) lab(c.lab), '${c.points} ${s.t('cpPts')}', if (c.badge.isNotEmpty) c.badge, if (c.due != null) '${s.t('clDue')} ${shortDate(c.due!)}'].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                if (c.about.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.about)),
                if (staff && kids.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: passed / kids.length, minHeight: 8)),
                  const SizedBox(height: 4),
                  Text('$passed / ${kids.length} ${s.t('dkPassed').toLowerCase()}', style: tt.bodySmall),
                ],
                for (final t in waiting) ListTile(key: Key('to-mark-${t.id}'), contentPadding: EdgeInsets.zero, dense: true, leading: const Icon(Icons.rate_review_outlined), title: Text(room.nameOf(t.person, s.user, unknown: s.t('dkGone'))), subtitle: Text(s.t('cpWaits')), trailing: const Icon(Icons.chevron_right),
                    onTap: () async { if (await _mark(context, c, t, room.nameOf(t.person, s.user))) await again(); }),
                if (mine != null) Padding(padding: const EdgeInsets.only(top: 10), child: SmallChip(mine.passed == null ? s.t('cpHanded') : mine.passed! ? '${s.t('dkPassed')} · ${mine.score} ${s.t('cpPts')}' : s.t('cpTryAgain'), icon: mine.passed == true ? Icons.check_circle_outline : Icons.schedule, color: mine.passed == true ? cs.primary : null)),
                if ((mine?.feedback ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: InfoBox(title: s.t('cpFeedback'), icon: Icons.chat_outlined, child: Text(mine!.feedback))),
                if (!staff && c.kind == 'mission') Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('cpMissionHow'), style: tt.bodySmall)),
                Padding(padding: const EdgeInsets.only(top: 12), child: Wrap(spacing: 8, runSpacing: 8, children: [
                  if (!staff && c.kind != 'mission' && mine?.passed != true) FilledButton(key: Key('hand-${c.id}'), onPressed: () => _hand(context, c, again), child: Text(s.t(c.kind == 'number' ? 'cpAnswerIt' : 'cpHandReport'))),
                  if (c.lab.isNotEmpty) OutlinedButton.icon(onPressed: () => page.widget.doors.openLink('#${c.lab}'), icon: const Icon(Icons.science_outlined), label: Text(s.t('cpOpenLab'))),
                  if (staff) OutlinedButton.icon(key: Key('edit-${c.id}'), onPressed: () async { if (await _edit(context, c, labs)) await again(); }, icon: const Icon(Icons.edit_outlined), label: Text(s.t('ppEdit'))),
                ])),
              ])));
            }),
          ]);
        },
      );
}

/// Points for all the work done on Supademy. A teacher can keep it from the students.
class _Leaders extends StatelessWidget {
  const _Leaders({required this.page, required this.room, required this.staff});
  final _ClassPageState page;
  final ClassRoom room;
  final bool staff;
  @override
  Widget build(BuildContext context) {
    final s = page.s, play = page.widget.doors.play, me = AppConfig.live ? s.user?.id : staff ? null : DemoClassPlay.me;
    return Loaded<({bool shown, List<Leader> rows})>(
      state: s, load: () => play.leaders(room.id),
      builder: (context, got, again) {
        final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
        return page._list(again, 'leaders', [
          if (staff) SwitchListTile(key: const Key('leaders-shown'), contentPadding: EdgeInsets.zero, value: got.shown, title: Text(s.t('cpShowLeaders')), onChanged: (v) => _do(context, s, () => play.showLeaders(room.id, v), again: again)),
          if (got.rows.isEmpty) EmptyNote(s.t(got.shown || staff ? 'cpNoLeaders' : 'cpHidden')),
          for (final (i, r) in got.rows.indexed) Card(
            key: Key('leader-${r.id}'), margin: const EdgeInsets.only(bottom: 8), color: r.id == me ? cs.primaryContainer : null,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [
              Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: i < 3 && r.points > 0 ? kYellow : cs.surfaceContainerHighest, shape: BoxShape.circle), child: Text('${i + 1}', style: tt.titleSmall?.copyWith(color: i < 3 && r.points > 0 ? kInk : null))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(room.nameOf(r.id, s.user, unknown: staff ? r.name : firstAndInitial(r.name)), style: tt.titleSmall),
                Text('${s.t('dkLabs')} ${r.labs} · ${s.t('dkExams')} ${r.exams} · ${s.t('dkCerts')} ${r.certificates} · ${s.t('cpLessons')} ${r.lessons}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ])),
              const SizedBox(width: 8),
              Text('${r.points}', style: tt.titleLarge),
            ])),
          ),
          Padding(padding: const EdgeInsets.only(top: 10), child: Text(s.t('cpPointsHow'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
        ]);
      },
    );
  }
}
