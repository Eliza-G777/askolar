import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../state.dart';

/// The lab a lecture asks for, inside the lecture: open it, and keep what you found.
class LabSection extends StatefulWidget {
  const LabSection({super.key, required this.state, required this.title, required this.load, required this.save, required this.onOpen, required this.failText});
  final AppState state;
  /// The lab's name, when the catalogue knows it.
  final Future<String> title;
  final Future<LabResult?> Function() load;
  final Future<void> Function(String note, List<LabReading> readings) save;
  final VoidCallback onOpen;
  final String Function(Object e) failText;
  @override
  State<LabSection> createState() => _LabSectionState();
}

class _LabSectionState extends State<LabSection> {
  late Future<LabResult?> _result = widget.load();

  Future<void> _edit(LabResult? current) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => LabResultForm(state: widget.state, initial: current, save: widget.save, failText: widget.failText),
    );
    if (saved == true && mounted) {
      setState(() { _result = widget.load(); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.state.t('labSaved'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return InfoBox(
      title: s.t('labForLecture'),
      icon: Icons.science_outlined,
      color: const Color(0xFF2E7D6B),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FutureBuilder<String>(future: widget.title, builder: (_, snap) => Text(snap.data ?? '', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        OutlinedButton.icon(key: const Key('lab-open'), onPressed: widget.onOpen, icon: const Icon(Icons.play_arrow), label: Text(s.t('openLab'))),
        FutureBuilder<LabResult?>(
          future: _result,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
            // Results need a database update: until then only the lab itself is offered.
            if (snap.hasError) return const SizedBox.shrink();
            final r = snap.data;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Divider(height: 20),
              if (r == null) ...[
                Text(s.t('labNone'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 6),
                FilledButton.tonal(key: const Key('lab-add'), onPressed: () => _edit(null), child: Text(s.t('labAdd'))),
              ] else ...[
                Text(s.t('labYours'), style: tt.labelLarge),
                const SizedBox(height: 6),
                if (r.readings.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 6, children: [for (final x in r.readings) Chip(label: Text('${x.label}: ${x.value}'))]),
                if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.note, style: tt.bodyMedium)),
                Align(alignment: Alignment.centerRight, child: TextButton(key: const Key('lab-change'), onPressed: () => _edit(r), child: Text(s.t('labChange')))),
              ],
            ]);
          },
        ),
      ]),
    );
  }
}

/// A short form: what was measured, and what the student found.
class LabResultForm extends StatefulWidget {
  const LabResultForm({super.key, required this.state, required this.save, required this.failText, this.initial});
  final AppState state;
  final LabResult? initial;
  final Future<void> Function(String note, List<LabReading> readings) save;
  final String Function(Object e) failText;
  @override
  State<LabResultForm> createState() => _LabResultFormState();
}

class _LabResultFormState extends State<LabResultForm> {
  late final List<(TextEditingController, TextEditingController)> _rows = [
    for (final r in widget.initial?.readings ?? const <LabReading>[]) (TextEditingController(text: r.label), TextEditingController(text: r.value)),
    if ((widget.initial?.readings ?? const []).isEmpty) (TextEditingController(), TextEditingController()),
  ];
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final (a, b) in _rows) {
      a.dispose();
      b.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final readings = LabReading.clean([for (final (a, b) in _rows) LabReading(a.text, b.text)]);
    if (readings.isEmpty && _note.text.trim().isEmpty) {
      setState(() => _error = widget.state.t('labEmpty'));
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await widget.save(_note.text.trim(), readings);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = widget.failText(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, tt = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('labYours'), style: tt.titleMedium),
          const SizedBox(height: 12),
          for (var i = 0; i < _rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: TextField(key: Key('lab-label-$i'), controller: _rows[i].$1, maxLength: 80, decoration: InputDecoration(labelText: s.t('labReading'), counterText: '', isDense: true))),
                const SizedBox(width: 8),
                Expanded(child: TextField(key: Key('lab-value-$i'), controller: _rows[i].$2, maxLength: 80, decoration: InputDecoration(labelText: s.t('labValue'), counterText: '', isDense: true))),
              ]),
            ),
          if (_rows.length < 20)
            TextButton.icon(onPressed: () => setState(() => _rows.add((TextEditingController(), TextEditingController()))), icon: const Icon(Icons.add), label: Text(s.t('labAddReading'))),
          const SizedBox(height: 8),
          TextField(key: const Key('lab-note'), controller: _note, minLines: 3, maxLines: 6, maxLength: 2000,
              decoration: InputDecoration(labelText: s.t('labNote'), alignLabelWithHint: true, errorText: _error)),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(key: const Key('lab-save'), onPressed: _busy ? null : _save, child: Text(s.t('labSave')))),
        ]),
      ),
    );
  }
}
