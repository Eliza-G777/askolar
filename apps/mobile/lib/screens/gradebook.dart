part of 'school_office.dart';

// ---------------------------------------------------------------- the gradebook
typedef _Marks = ({List<MarkClass> classes, MarkClass? cls, List<Term> terms, MarkSheet sheet});

/// A teacher's gradebook: the tests of one class with how many are marked and the average, and each student's result so far.
class GradebookPage extends StatefulWidget {
  const GradebookPage({super.key, required this.state, required this.book});
  final AppState state;
  final MarkBook book;
  @override
  State<GradebookPage> createState() => _GradebookPageState();
}

class _GradebookPageState extends State<GradebookPage> {
  String _cls = '', _term = '';   // '' is the first choice of the list; 'all' is every term
  AppState get s => widget.state;

  Future<_Marks> _load() async {
    final classes = await widget.book.classes(s.user!), cls = classes.where((c) => c.id == _cls).firstOrNull ?? classes.firstOrNull;
    if (cls == null) return (classes: classes, cls: null, terms: const <Term>[], sheet: const MarkSheet());
    // a class whose terms do not load still shows its marks
    final terms = widget.book.terms(cls.schoolId).catchError((_) => <Term>[]);
    final sheet = await widget.book.sheet(cls.id);
    return (classes: classes, cls: cls, terms: await terms, sheet: sheet);
  }

  Future<bool> _edit(_Marks d, Term? term, Assessment? a) {
    final title = TextEditingController(text: a?.title ?? ''), out = TextEditingController(text: plainNumber(a?.outOf ?? 100)), weight = TextEditingController(text: plainNumber(a?.weight ?? 10));
    var kind = a?.kind ?? 'test', day = a?.day, termId = a?.termId ?? term?.id ?? '', shown = a?.shown ?? true;
    num? number(TextEditingController c) => num.tryParse(c.text.trim().replaceAll(',', '.'));
    return _form(context, _Form(
      state: s,
      title: s.t(a == null ? 'gbAdd' : 'gbTest'),
      fields: (context, set) => [
        _field(s, 'gbTitle', title, max: 120),
        DropdownButtonFormField<String>(key: const Key('f-gbKind'), initialValue: kind, isExpanded: true, decoration: InputDecoration(labelText: s.t('gbKind')),
            items: [for (final k in testKinds) DropdownMenuItem(value: k, child: Text(s.t('gbKind_$k')))], onChanged: (v) => set(() => kind = v ?? kind)),
        _field(s, 'gbOutOf', out, max: 6, type: const TextInputType.numberWithOptions(decimal: true)),
        _field(s, 'gbWeight', weight, max: 5, type: const TextInputType.numberWithOptions(decimal: true), hint: s.t('gbWeightHint')),
        _dayButton(context, s, 'gbDay', day, (v) => set(() => day = v)),
        if (d.terms.isNotEmpty) DropdownButtonFormField<String>(key: const Key('f-gbTerm'), initialValue: d.terms.any((t) => t.id == termId) ? termId : '', isExpanded: true, decoration: InputDecoration(labelText: s.t('soTerm')),
            items: [for (final t in d.terms) DropdownMenuItem(value: t.id, child: Text(t.name)), DropdownMenuItem(value: '', child: Text(s.t('gbNoTerm')))], onChanged: (v) => set(() => termId = v ?? '')),
        SwitchListTile(key: const Key('f-gbShown'), contentPadding: EdgeInsets.zero, value: shown, onChanged: (v) => set(() => shown = v), title: Text(s.t('gbShown')), subtitle: Text(s.t('gbShownHint'))),
      ],
      check: () {
        final o = number(out), w = number(weight);
        return title.text.trim().isEmpty ? 'gbNeedTitle' : o == null || o <= 0 || o > 1000 ? 'gbNeedOutOf' : w == null || w < 0 || w > 100 ? 'gbNeedWeight' : null;
      },
      save: () => widget.book.saveTest(d.cls!.id, Assessment(id: a?.id ?? '', title: title.text, kind: kind, outOf: number(out)!, weight: number(weight)!, day: day, termId: termId, shown: shown)),
      delete: a == null ? null : () => widget.book.deleteTest(a.id),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(s.t('gbTitlePage'))),
        body: Loaded<_Marks>(
          key: ValueKey(_cls),   // another class is another page to load
          state: s,
          load: _load,
          builder: (context, d, again) {
            final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, cls = d.cls;
            if (cls == null) return ListView(padding: _pad, children: [EmptyNote(s.t('gbNoClasses'))]);
            final term = _term == 'all' ? null : d.terms.where((t) => t.id == _term).firstOrNull ?? Term.pick(d.terms, DateTime.now());
            final tests = [for (final a in d.sheet.tests) if (term == null || a.termId == term.id) a], kids = d.sheet.students;
            num? mark(Assessment a, String who) => d.sheet.scores[a.id]?[who];
            return ListView(padding: _pad, children: [
              if (d.classes.length > 1) Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(key: const Key('gb-class'), initialValue: cls.id, isExpanded: true, decoration: InputDecoration(labelText: s.t('gbClass')),
                    items: [for (final c in d.classes) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() { _cls = v ?? ''; _term = ''; })),
              ) else Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(cls.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              if (d.terms.isNotEmpty) Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(key: const Key('gb-term'), initialValue: term?.id ?? 'all', isExpanded: true, decoration: InputDecoration(labelText: s.t('soTerm')),
                    items: [for (final t in d.terms) DropdownMenuItem(value: t.id, child: Text(t.name)), DropdownMenuItem(value: 'all', child: Text(s.t('gbAllTerms')))], onChanged: (v) => setState(() => _term = v ?? '')),
              ),
              _add(s, 'gbAdd', () async { if (await _edit(d, term, null)) again(); }),
              if (kids.isEmpty) EmptyNote(s.t('gbNoStudents')) else if (tests.isEmpty) EmptyNote(s.t('gbNoTests')),
              for (final a in tests) _TestCard(
                  state: s, test: a, marked: kids.where((k) => mark(a, k.id) != null).length, of: kids.length,
                  average: _mean([for (final k in kids) mark(a, k.id)]),
                  onEdit: () async { if (await _edit(d, term, a)) again(); },
                  onOpen: kids.isEmpty ? null : () async {
                    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ScoresPage(state: s, book: widget.book, test: a, students: kids, scores: d.sheet.scores[a.id] ?? const {})));
                    if (saved == true) again();
                  }),
              if (kids.isNotEmpty && tests.isNotEmpty) ...[
                portalHeading(context, s.t('gbResults')),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(children: [
                    for (final (i, k) in kids.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        key: Key('result-${k.id}'),
                        title: Text(k.name),
                        trailing: Text(_percent(weightedPercent([for (final a in tests) (a, mark(a, k.id))])), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 10),
                Text(s.t('gbResultsNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ]);
          },
        ),
      );
}

String _percent(double? p) => p == null ? '–' : '${plainNumber(p)}%';
double? _mean(Iterable<num?> all) {
  final v = all.whereType<num>().toList();
  return v.isEmpty ? null : (10 * v.reduce((a, b) => a + b) / v.length).round() / 10;
}

class _TestCard extends StatelessWidget {
  const _TestCard({required this.state, required this.test, required this.marked, required this.of, required this.average, required this.onEdit, required this.onOpen});
  final AppState state;
  final Assessment test;
  final int marked, of;
  final double? average;
  final VoidCallback onEdit;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final s = state, cs = Theme.of(context).colorScheme, out = plainNumber(test.outOf);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: Key('test-${test.id}'),
        onTap: onOpen,
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        title: Text(test.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          [s.t('gbKind_${test.kind}'), if (test.day != null) shortDate(test.day!), s.t('gbCounts').replaceFirst('{n}', plainNumber(test.weight)), if (!test.shown) s.t('gbHidden')].join(' · '),
          [s.t('gbMarked').replaceFirst('{n}', '$marked').replaceFirst('{m}', '$of'), if (average != null) s.t('gbAverage').replaceFirst('{n}', plainNumber(average!)).replaceFirst('{m}', out)].join(' · '),
        ].join('\n')),
        isThreeLine: true,
        trailing: IconButton(key: Key('edit-${test.id}'), tooltip: s.t('soEdit'), onPressed: onEdit, icon: Icon(Icons.edit_outlined, color: cs.onSurfaceVariant)),
      ),
    );
  }
}

/// The marks of one test: a box for each student. Nothing is sent until "Save", and leaving asks first when something was typed.
class ScoresPage extends StatefulWidget {
  const ScoresPage({super.key, required this.state, required this.book, required this.test, required this.students, required this.scores});
  final AppState state;
  final MarkBook book;
  final Assessment test;
  final List<({String id, String name})> students;
  final Map<String, num> scores;
  @override
  State<ScoresPage> createState() => _ScoresPageState();
}

class _ScoresPageState extends State<ScoresPage> {
  late final _boxes = {for (final k in widget.students) k.id: TextEditingController(text: widget.scores[k.id] == null ? '' : plainNumber(widget.scores[k.id]!))};
  bool _busy = false;
  AppState get s => widget.state;

  @override
  void dispose() {
    for (final c in _boxes.values) { c.dispose(); }
    super.dispose();
  }

  Map<String, num?> get _changes => {
        for (final e in _boxes.entries)
          if (readMark(e.value.text, widget.test.outOf) case (:final value, ok: true) when value != widget.scores[e.key]) e.key: value,
      };
  bool get _wrong => _boxes.values.any((c) => !readMark(c.text, widget.test.outOf).ok);

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.book.saveScores(widget.test.id, _changes);
      if (!mounted) return;
      toast(context, s.t('gbSaved'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) { setState(() => _busy = false); toast(context, failText(s, e)); }   // what was typed stays
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, n = _changes.length, out = plainNumber(widget.test.outOf);
    return PopScope(
      canPop: _busy || (n == 0 && !_wrong),
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (await askFirst(context, s, title: widget.test.title, text: s.t('soLeaveUnsaved'), yes: s.t('soLeave'))) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.test.title)),
        bottomNavigationBar: SafeArea(child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
            child: FilledButton(key: const Key('scores-save'), onPressed: _busy || n == 0 || _wrong ? null : _save, child: Text(n == 0 ? s.t('soSave') : '${s.t('soSave')} ($n)')))),
        body: ListView(padding: _pad, children: [
          Text(s.t('gbHow').replaceFirst('{n}', out), style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          for (final (i, k) in widget.students.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Padding(padding: const EdgeInsets.only(top: 14, right: 12), child: Text(k.name, style: const TextStyle(fontWeight: FontWeight.w600)))),
                SizedBox(
                  width: 132,
                  child: Semantics(label: k.name, child: TextField(
                    key: Key('score-${k.id}'),
                    controller: _boxes[k.id],
                    enabled: !_busy,
                    textAlign: TextAlign.end,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: i == widget.students.length - 1 ? TextInputAction.done : TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        isDense: true, suffixText: ' / $out', errorMaxLines: 3,
                        errorText: readMark(_boxes[k.id]!.text, widget.test.outOf).ok ? null : s.t('gbWrong').replaceFirst('{n}', out)),
                  )),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// A student's marks from their classes' gradebooks, a card for each class with its result so far. Nothing is shown until there is a mark.
class TestMarks extends StatefulWidget {
  const TestMarks({super.key, required this.state, this.book});
  final AppState state;
  final MarkBook? book;
  @override
  State<TestMarks> createState() => _TestMarksState();
}

class _TestMarksState extends State<TestMarks> {
  late final Future<List<TestMark>> _marks = (widget.book ?? markBook()).mine();
  @override
  Widget build(BuildContext context) => FutureBuilder<List<TestMark>>(
        future: _marks,
        builder: (context, snap) {
          final s = widget.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, by = <String, List<TestMark>>{};
          for (final m in snap.data ?? const <TestMark>[]) { (by[m.className] ??= []).add(m); }
          if (snap.hasError) return Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t('gbMineError'), key: const Key('my-tests-error'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)));
          if (by.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 8), child: Text(s.t('gbMine'), style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant))),
            for (final e in by.entries)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: Key('my-tests-${e.key}'),
                  shape: const Border(),
                  title: Text(e.key.isEmpty ? s.t('gbClass') : e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(s.t('gbSoFar').replaceFirst('{n}', _percent(weightedPercent([for (final m in e.value) (m.test, m.score)])))),
                  children: [
                    for (final m in e.value)
                      ListTile(
                        title: Text(m.test.title),
                        subtitle: Text([[s.t('gbKind_${m.test.kind}'), if (m.test.day != null) shortDate(m.test.day!)].join(' · '), if (m.comment.isNotEmpty) m.comment].join('\n')),
                        trailing: Text('${plainNumber(m.score)} / ${plainNumber(m.test.outOf)}', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ]);
        },
      );
}
