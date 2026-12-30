import 'package:material_ui/material_ui.dart';

import '../ai_studio.dart';
import '../brand.dart';
import '../state.dart';
import '../theme.dart';
import 'parts.dart';
import 'writing.dart';

const _icons = <String, IconData>{
  'ask': Icons.forum_outlined, 'simple': Icons.lightbulb_outline, 'solve': Icons.calculate_outlined, 'translate': Icons.translate,
  'flashcards': Icons.style_outlined, 'quiz': Icons.quiz_outlined, 'feedback': Icons.rate_review_outlined,
};

class _Turn {
  _Turn(this.tool, this.text);
  final String tool, text;
  AiAnswer? answer;
  String problem = '';
}

/// Seven learning tools over the AI models the Supademy team switched on.
class AiStudioPage extends StatefulWidget {
  const AiStudioPage({super.key, required this.state, required this.desk});
  final AppState state;
  final AiDesk desk;
  @override
  State<AiStudioPage> createState() => _AiStudioPageState();
}

class _AiStudioPageState extends State<AiStudioPage> {
  final _in = TextEditingController(), _scroll = ScrollController();
  final _turns = <_Turn>[];
  String _tool = 'ask', _model = '';
  bool _busy = false;
  (int, int)? _used;
  AppState get s => widget.state;

  @override
  void dispose() { _in.dispose(); _scroll.dispose(); super.dispose(); }

  Future<void> _send(List<AiModel> models) async {
    final text = _in.text.trim();
    if (text.isEmpty || _busy || models.isEmpty) return;
    final makes = aiTools.firstWhere((t) => t.id == _tool).makes, turn = _Turn(_tool, text);
    final before = [for (final t in _turns) if (t.tool == _tool && (t.answer?.text ?? '').isNotEmpty) (t.text, t.answer!.text)];
    final talk = makes ? const <(String, String)>[] : before.sublist(before.length > 4 ? before.length - 4 : 0);
    setState(() { _busy = true; _turns.add(turn); _in.clear(); });
    _toEnd();
    try {
      final a = await widget.desk.ask(tool: _tool, model: _model.isEmpty ? models.first.key : _model, text: text, lang: s.lang.name, talk: talk);
      if (a.isEmpty) { turn.problem = s.t('aiNothing'); } else { turn.answer = a; }
      if (a.limit > 0) _used = (a.used, a.limit);
    } catch (e) {
      turn.problem = failText(s, e);
      if (_in.text.isEmpty) _in.text = text;   // nothing typed is lost
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _toEnd();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && _scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent); });

  @override
  Widget build(BuildContext context) => Loaded<List<AiModel>>(
        state: s, load: widget.desk.models, frame: (w) => Scaffold(appBar: AppBar(title: Text(s.t('aiTitle'))), body: w),
        builder: (context, models, _) {
          final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, tool = aiTools.firstWhere((t) => t.id == _tool);
          final chosen = models.any((m) => m.key == _model) ? _model : models.isEmpty ? '' : models.first.key;
          return Scaffold(
            appBar: AppBar(title: Text(s.t('aiTitle')), actions: [if (_turns.isNotEmpty) TextButton(key: const Key('ai-clear'), onPressed: _busy ? null : () => setState(_turns.clear), child: Text(s.t('aiClear')))]),
            body: SafeArea(child: Column(children: [
              Expanded(child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
                if (_turns.isEmpty) ...[
                  PageHero(icon: Icons.auto_awesome, name: s.t('aiTool'), title: s.t('ai_$_tool'), text: s.t('ai_${_tool}_d')),
                  const SizedBox(height: 12),
                  if (widget.desk.sample) Padding(padding: const EdgeInsets.only(bottom: 12), child: InfoBox(title: s.t('aiTitle'), icon: Icons.info_outline, child: Text(s.t('aiDemo')))),
                  Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias, child: Column(children: [
                    for (final t in aiTools) ListTile(
                      key: Key('ai-tool-${t.id}'), selected: t.id == _tool, leading: Icon(_icons[t.id]), title: Text(s.t('ai_${t.id}')), subtitle: Text(s.t('ai_${t.id}_d')),
                      trailing: t.id == _tool ? const Icon(Icons.check) : null, onTap: () => setState(() => _tool = t.id)),
                  ])),
                  const SizedBox(height: 12),
                  Text(s.t('aiCare'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
                for (final t in _turns) ...[
                  Align(alignment: AlignmentDirectional.centerEnd, child: Container(
                    margin: const EdgeInsets.only(left: 48, bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(kRound)),
                    child: Text(t.text, style: tt.bodyLarge?.copyWith(color: cs.onPrimaryContainer)))),
                  Card(margin: const EdgeInsets.only(bottom: 18), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text([if ((t.answer?.model ?? '').isNotEmpty) t.answer!.model, s.t('ai_${t.tool}')].join(' · '), style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    if (t.problem.isNotEmpty) Text(t.problem, style: TextStyle(color: cs.error))
                    else if (t.answer == null) const LinearProgressIndicator()
                    else ...[
                      if (t.answer!.text.isNotEmpty) SelectionArea(child: Writing(t.answer!.text)),
                      if (t.answer!.cards.isNotEmpty) FlipCards(state: s, cards: t.answer!.cards),
                      if (t.answer!.questions.isNotEmpty) AiQuiz(state: s, questions: t.answer!.questions),
                    ],
                  ]))),
                ],
              ])),
              DecoratedBox(
                decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, border: Border(top: BorderSide(color: cs.outlineVariant))),
                child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (models.isEmpty) Text(s.t('aiNoModels'))
                  else SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                    if (_turns.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 8), child: MenuAnchor(
                      builder: (_, menu, _) => ActionChip(key: const Key('ai-tool'), avatar: Icon(_icons[_tool], size: 18), label: Text(s.t('ai_$_tool')), onPressed: () => menu.isOpen ? menu.close() : menu.open()),
                      menuChildren: [for (final t in aiTools) MenuItemButton(leadingIcon: Icon(_icons[t.id]), onPressed: () => setState(() => _tool = t.id), child: Text(s.t('ai_${t.id}')))])),
                    for (final m in models) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: Key('ai-model-${m.key}'), label: Text(m.label), selected: m.key == chosen, onSelected: (_) => setState(() => _model = m.key))),
                  ])),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(child: TextField(key: const Key('ai-in'), controller: _in, minLines: 1, maxLines: 5, maxLength: 4000, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: s.t('ai_${_tool}_p'), hintMaxLines: 2, counterText: ''))),
                    const SizedBox(width: 8),
                    IconButton.filled(key: const Key('ai-send'), tooltip: s.t(tool.makes ? 'aiMake' : 'aiSend'), onPressed: _busy || models.isEmpty ? null : () => _send(models), icon: Icon(tool.makes ? Icons.auto_awesome : Icons.send)),
                  ]),
                  if (_used != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('aiLimit').replaceAll('{n}', '${_used!.$1}').replaceAll('{m}', '${_used!.$2}'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                ])),
              ),
            ])),
          );
        },
      );
}

/// Study cards: a tap turns one over.
class FlipCards extends StatefulWidget {
  const FlipCards({super.key, required this.state, required this.cards});
  final AppState state;
  final List<AiCard> cards;
  @override
  State<FlipCards> createState() => _FlipCardsState();
}

class _FlipCardsState extends State<FlipCards> {
  int _i = 0;
  bool _back = false;
  void _to(int i) => setState(() { _i = i; _back = false; });
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, c = widget.cards[_i], s = widget.state;
    return Column(children: [
      Material(
        color: _back ? cs.primaryContainer : cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(kRound), clipBehavior: Clip.antiAlias,
        child: InkWell(key: const Key('flip-card'), onTap: () => setState(() => _back = !_back), child: Container(
          constraints: const BoxConstraints(minHeight: 150), width: double.infinity, alignment: Alignment.center, padding: const EdgeInsets.all(18),
          child: Text(_back ? c.back : c.front, textAlign: TextAlign.center, style: _back ? tt.bodyLarge : tt.titleLarge))),
      ),
      const SizedBox(height: 8),
      Row(children: [
        IconButton(tooltip: s.t('aiPrev'), onPressed: _i == 0 ? null : () => _to(_i - 1), icon: const Icon(Icons.chevron_left)),
        Expanded(child: TextButton(onPressed: () => setState(() => _back = !_back), child: Text('${s.t('aiFlip')}  ${_i + 1} / ${widget.cards.length}'))),
        IconButton(tooltip: s.t('aiNext'), onPressed: _i == widget.cards.length - 1 ? null : () => _to(_i + 1), icon: const Icon(Icons.chevron_right)),
      ]),
    ]);
  }
}

/// A practice quiz, marked at each tap. It counts nowhere.
class AiQuiz extends StatefulWidget {
  const AiQuiz({super.key, required this.state, required this.questions});
  final AppState state;
  final List<AiQuestion> questions;
  @override
  State<AiQuiz> createState() => _AiQuizState();
}

class _AiQuizState extends State<AiQuiz> {
  final _said = <int, int>{};
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, s = widget.state, qs = widget.questions;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, q) in qs.indexed) Padding(padding: const EdgeInsets.only(bottom: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${i + 1}. ${q.question}', style: tt.titleSmall),
        const SizedBox(height: 6),
        for (final (j, o) in q.options.indexed) Padding(padding: const EdgeInsets.only(bottom: 6), child: OutlinedButton(
          key: Key('quiz-$i-$j'), style: OutlinedButton.styleFrom(alignment: AlignmentDirectional.centerStart, backgroundColor: _said[i] != j ? null : j == q.answer ? cs.primaryContainer : cs.errorContainer),
          onPressed: () => setState(() => _said[i] = j), child: Text(o))),
        if (_said[i] != null) Text('${_said[i] == q.answer ? s.t('aiRight') : s.t('aiWrong').replaceAll('{n}', q.options[q.answer])} ${q.why}'.trim(), style: tt.bodyMedium),
      ])),
      if (_said.isNotEmpty) Text(s.t('aiScore').replaceAll('{n}', '${[for (final e in _said.entries) if (qs[e.key].answer == e.value) 1].length}').replaceAll('{m}', '${qs.length}'), style: tt.titleMedium),
    ]);
  }
}
