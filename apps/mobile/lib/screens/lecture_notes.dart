import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../lesson_record.dart' show lessonRecordings;
import '../models.dart';
import '../state.dart';
import 'parts.dart' show toast;
import 'writing.dart';

/// The rest of a lecture: its slides one at a time, what was said, and notes only their writer can read.
/// Notes are saved while typing. Without a network they stay on the phone and are sent when the lecture is opened again.
class LectureNotes extends StatefulWidget {
  const LectureNotes({super.key, required this.state, required this.lecture, required this.load, required this.save, required this.failText});
  final AppState state;
  final Lecture lecture;
  final Future<LectureMore> Function() load;
  final Future<void> Function(String text) save;
  final String Function(Object e) failText;
  @override
  State<LectureNotes> createState() => _LectureNotesState();
}

class _LectureNotesState extends State<LectureNotes> {
  final _note = TextEditingController();
  LectureMore? _more;
  bool _failed = false;
  int _slide = 0;
  String _status = '', _saved = '';
  Timer? _soon;
  String get _key => 'note/${widget.state.user?.id}/${widget.lecture.id}';
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final m = await widget.load();
      if (!mounted) return;
      final kept = _s.drafts[_key];
      setState(() { _more = m; _saved = m.note; _note.text = kept ?? m.note; });
      if (kept != null) _save();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    // closed before the pause was over: what was typed is already on the phone; try to send it now
    if (_soon?.isActive ?? false) { _soon!.cancel(); _send(_note.text).ignore(); }
    _note.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _s.drafts[_key] = text;
    if (_status != 'lnSaving') setState(() => _status = 'lnSaving');
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _send(String text) async {
    final drafts = _s.drafts, key = _key;
    if (text != _saved) await widget.save(text);
    _saved = text;
    if (drafts[key] == text) drafts.remove(key);   // more may have been typed meanwhile
  }

  Future<void> _save() async {
    try {
      await _send(_note.text);
      if (mounted) setState(() => _status = 'lnSaved');
    } catch (_) {
      if (mounted) setState(() => _status = 'lnKept');
    }
  }

  Future<void> _watch(LectureFile f) async {
    try {
      final u = await lessonRecordings().watch(f.path);
      if (u == null) { if (mounted) toast(context, _s.t('reDemo')); return; }
      // only the part the teacher kept is played
      await launchUrl(f.pdf || (f.from == 0 && f.to == null) ? u : u.replace(fragment: 't=${f.from}${f.to == null ? '' : ',${f.to}'}'), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) toast(context, widget.failText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _more, t = _s.t, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    if (_failed) {
      return Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [Expanded(child: Text(t('lnNoLoad'))), TextButton(onPressed: _load, child: Text(t('retry')))]));
    }
    if (m == null) return const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator());
    final n = m.slides.length, at = _slide.clamp(0, n == 0 ? 0 : n - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final f in m.files) ListTile(
        key: ValueKey('lecture-file-${f.path}'), contentPadding: EdgeInsets.zero,
        leading: Icon(f.pdf ? Icons.picture_as_pdf_outlined : Icons.play_circle_outline, color: cs.primary),
        title: Text(f.title.isEmpty ? t('video') : f.title), subtitle: f.length.isEmpty ? null : Text(f.length), onTap: () => _watch(f),
      ),
      if (n > 0) ...[
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GestureDetector(
              onHorizontalDragEnd: (d) { final v = d.primaryVelocity ?? 0; if (v.abs() > 200) setState(() => _slide = (at + (v < 0 ? 1 : -1)).clamp(0, n - 1)); },
              child: Container(
                key: ValueKey('slide-$at'),
                color: Colors.transparent,
                constraints: const BoxConstraints(minHeight: 170),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Writing(m.slides[at]),
              ),
            ),
            Divider(height: 1, color: cs.outlineVariant),
            Row(children: [
              IconButton(key: const Key('slide-back'), tooltip: t('lnBack'), onPressed: at == 0 ? null : () => setState(() => _slide = at - 1), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text(t('lnSlide').replaceAll('{n}', '${at + 1}').replaceAll('{of}', '$n'), textAlign: TextAlign.center, style: tt.bodyMedium)),
              IconButton(key: const Key('slide-next'), tooltip: t('lnNext'), onPressed: at >= n - 1 ? null : () => setState(() => _slide = at + 1), icon: const Icon(Icons.chevron_right)),
            ]),
          ]),
        ),
      ],
      if (m.transcript.isNotEmpty) ExpansionTile(
        key: const Key('lecture-said'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        shape: const Border(),
        title: Text(t('lnSaid')),
        children: [Writing(m.transcript, style: tt.bodyMedium)],
      ),
      const SizedBox(height: 16),
      TextField(
        key: const Key('my-notes'),
        controller: _note,
        minLines: 3, maxLines: 10, maxLength: LectureMore.maxNote,
        textCapitalization: TextCapitalization.sentences,
        onChanged: _typed,
        decoration: InputDecoration(labelText: t('lnMine'), alignLabelWithHint: true, counterText: '', helperText: t(_status.isEmpty ? 'lnMineHint' : _status), helperMaxLines: 3),
      ),
    ]);
  }
}
