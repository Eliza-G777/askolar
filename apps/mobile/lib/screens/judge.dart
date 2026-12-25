import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;

/// The entries of one competition I judge. No names: the database sends a code for each, and refuses my own school's.
class JudgePage extends StatefulWidget {
  const JudgePage({super.key, required this.state, required this.source, required this.comp});
  final AppState state;
  final TeacherSource source;
  final JudgingComp comp;
  @override
  State<JudgePage> createState() => _JudgePageState();
}

class _JudgePageState extends State<JudgePage> {
  late Future<(List<Criterion>, List<JudgeEntry>)> _data = widget.source.judgeQueue(widget.comp.id);
  AppState get s => widget.state;

  void _reload() => setState(() {
        _data = widget.source.judgeQueue(widget.comp.id);
      });

  Future<void> _mark(List<Criterion> rubric, JudgeEntry e) async {
    HapticFeedback.selectionClick();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ScoreSheet(state: s, source: widget.source, rubric: rubric, entry: e),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('judgeSaved'))));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.comp.title)),
      body: FutureBuilder<(List<Criterion>, List<JudgeEntry>)>(
        future: _data,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(s.t('teachLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]));
          }
          final (rubric, entries) = snap.data!;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Text(s.t('judgeHint'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            if (rubric.isEmpty) EmptyNote(s.t('judgeNoRubric')) else if (entries.isEmpty) EmptyNote(s.t('judgeNone')),
            if (rubric.isNotEmpty)
              for (final e in entries)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${s.t('judgeEntry').replaceFirst('{r}', e.ref)}${e.team ? ' · ${s.t('judgeTeam')}' : ''}', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                        if (e.myTotal != null) Text(s.t('judgeMine').replaceFirst('{n}', _n(e.myTotal!)), style: tt.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
                      ]),
                      if (e.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(e.note, style: tt.bodyMedium)),
                      if (e.link.startsWith('https://'))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => launchUrl(Uri.parse(e.link), mode: LaunchMode.externalApplication),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: Text(s.t('judgeLink')),
                          ),
                        ),
                      const SizedBox(height: 6),
                      if (e.blocked.isNotEmpty)
                        Text(e.blocked, style: tt.bodySmall?.copyWith(color: cs.error))
                      else
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.tonal(key: Key('judge-${e.ref}'), onPressed: () => _mark(rubric, e), child: Text(s.t('judgeMark'))),
                        ),
                    ]),
                  ),
                ),
          ]);
        },
      ),
    );
  }
}

String _n(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Marks for each part of the rubric, and a comment. The database checks them again and averages the judges.
class _ScoreSheet extends StatefulWidget {
  const _ScoreSheet({required this.state, required this.source, required this.rubric, required this.entry});
  final AppState state;
  final TeacherSource source;
  final List<Criterion> rubric;
  final JudgeEntry entry;
  @override
  State<_ScoreSheet> createState() => _ScoreSheetState();
}

class _ScoreSheetState extends State<_ScoreSheet> {
  late final _marks = {for (final c in widget.rubric) c.id: TextEditingController()};
  final _comment = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    for (final c in _marks.values) {
      c.dispose();
    }
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.state;
    final scores = <String, num>{};
    for (final c in widget.rubric) {
      final v = num.tryParse(_marks[c.id]!.text.trim().replaceAll(',', '.'));
      if (v == null || v < 0 || v > c.points) return setState(() => _error = s.t('judgeBad'));
      scores[c.id] = v;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.source.judge(widget.entry.id, scores, _comment.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('loadError'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('judgeEntry').replaceFirst('{r}', widget.entry.ref), style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            for (final c in widget.rubric)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  key: Key('score-${c.id}'),
                  controller: _marks[c.id],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${c.name} (0–${c.points})', helperText: c.details.isEmpty ? null : c.details, helperMaxLines: 3, border: const OutlineInputBorder()),
                ),
              ),
            TextField(controller: _comment, maxLength: 1000, maxLines: 3, minLines: 1, decoration: InputDecoration(labelText: s.t('judgeComment'), border: const OutlineInputBorder())),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: tt.bodySmall?.copyWith(color: cs.error))),
            SizedBox(width: double.infinity, child: FilledButton(key: const Key('judge-save'), onPressed: _busy ? null : _save, child: Text(s.t('judgeSave')))),
          ]),
        ),
      ),
    );
  }
}
