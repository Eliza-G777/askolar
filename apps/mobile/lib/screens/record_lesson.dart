import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../lesson_record.dart';
import '../state.dart';
import 'parts.dart';

enum _Step { ready, recording, named, kept }

/// Record one idea with the phone's camera, keep it, watch it, and only then show it to students.
class RecordLessonPage extends StatefulWidget {
  const RecordLessonPage({super.key, required this.state, required this.recordings, required this.camera, this.length = maxLessonSeconds});
  final AppState state;
  final LessonRecordings recordings;
  final LessonCamera camera;
  final int length;
  @override
  State<RecordLessonPage> createState() => _RecordLessonPageState();
}

class _RecordLessonPageState extends State<RecordLessonPage> with WidgetsBindingObserver {
  AppState get s => widget.state;
  LessonCamera get _cam => widget.camera;
  _Step _step = _Step.ready;
  bool _busy = false, _shown = false;
  CameraRefused? _refused;
  int _seconds = 0;
  Timer? _tick;
  Recording? _take;
  String _lesson = '', _error = '';
  ({String id, String path})? _file;
  List<LessonPlace>? _places;
  final _title = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
    _loadPlaces();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    unawaited(_cam.close());
    _title.dispose();
    super.dispose();
  }

  /// A call or another app takes the camera: what was recorded so far is kept, and the camera is let go.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_step == _Step.recording) {
        _stop();
      } else if (_step == _Step.ready && _cam.isOpen) {
        unawaited(_cam.close());
      }
    } else if (state == AppLifecycleState.resumed && _step == _Step.ready && !_cam.isOpen && !_busy) {
      _open();
    }
  }

  Future<void> _loadPlaces() async {
    try {
      final got = await widget.recordings.places(s.user!);
      if (mounted) setState(() => _places = got);
    } catch (_) {
      if (mounted) setState(() => _places = const []);
    }
  }

  Future<void> _open() async {
    setState(() { _busy = true; _refused = null; });
    try {
      await _cam.open();
      if (!mounted) unawaited(_cam.close());
    } on CameraRefused catch (e) {
      _refused = e;
    } catch (_) {
      _refused = const CameraRefused(none: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _flip() async {
    setState(() => _busy = true);
    try {
      await _cam.flip();
    } on CameraRefused catch (e) {
      _refused = e;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await _cam.start();
      if (!mounted) return;
      setState(() { _step = _Step.recording; _seconds = 0; _busy = false; });
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _seconds++);
        if (_seconds >= widget.length) _stop();
      });
    } catch (e) {
      if (mounted) { setState(() => _busy = false); toast(context, s.t('reFailed')); }
    }
  }

  Future<void> _stop() async {
    if (_busy || _step != _Step.recording) return;
    _tick?.cancel();
    setState(() => _busy = true);
    try {
      final got = await _cam.stop();
      if (got.bytes.isEmpty) throw StateError('empty');
      _take = (bytes: got.bytes, mime: got.mime, seconds: _seconds);
      await _cam.close();
      if (mounted) setState(() { _step = _Step.named; _busy = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _step = _Step.ready; _busy = false; });
      toast(context, s.t('reFailed'));
      if (!_cam.isOpen) _open();
    }
  }

  Future<void> _again() async {
    if (!await askFirst(context, s, title: s.t('reAgain'), text: s.t('reAgainAsk'), yes: s.t('reAgain')) || !mounted) return;
    setState(() { _take = null; _seconds = 0; _error = ''; _step = _Step.ready; });
    await _open();
  }

  Future<void> _keep() async {
    final title = _title.text.trim();
    if (title.isEmpty) return setState(() => _error = s.t('reNeedTitle'));
    if (_take!.bytes.length > maxLessonBytes) return setState(() => _error = s.t('reTooBig'));
    setState(() { _busy = true; _error = ''; });
    try {
      final f = await widget.recordings.keep(s.user!, _take!, title: title, lesson: _lesson.isEmpty ? null : _lesson);
      if (mounted) setState(() { _file = f; _take = null; _step = _Step.kept; });
    } catch (e) {
      // the recording stays here: it can be sent again when the network is back
      if (mounted) setState(() => _error = '${failText(s, e)} ${s.t('reStillHere')}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() what) async {
    setState(() => _busy = true);
    try {
      await what();
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _watch() => _run(() async {
        final u = await widget.recordings.watch(_file!.path);
        if (u == null) { if (mounted) toast(context, s.t('reDemo')); return; }
        await launchUrl(u, mode: LaunchMode.externalApplication);
      });

  Future<void> _show(bool on) => _run(() async {
        await widget.recordings.show(_file!.id, on);
        _shown = on;
      });

  Future<void> _delete() async {
    if (!await askFirst(context, s, title: s.t('reDelete'), text: s.t('reDeleteAsk'), yes: s.t('reDelete')) || !mounted) return;
    await _run(() async {
      await widget.recordings.remove(_file!.id);
      if (!mounted) return;
      toast(context, s.t('reDeleted'));
      Navigator.of(context).pop();
    });
  }

  String _clock(int n) => '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    // leaving with a recording that is not kept would lose it
    final risky = _step == _Step.recording || _step == _Step.named;
    return PopScope(
      canPop: !risky,
      onPopInvokedWithResult: (did, _) async {
        if (did || !risky) return;
        final go = await askFirst(context, s, title: s.t('reLeave'), text: s.t('reAgainAsk'), yes: s.t('reLeave'));
        if (go && context.mounted) { setState(() => _step = _Step.ready); WidgetsBinding.instance.addPostFrameCallback((_) { if (context.mounted) Navigator.of(context).pop(); }); }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(s.t('reTitle')), actions: [if (widget.recordings.isDemo) Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: Center(child: SmallChip(s.t('sample'))))]),
        body: switch (_step) { _Step.ready || _Step.recording => _filming(context), _Step.named => _naming(context), _Step.kept => _done(context) },
      ),
    );
  }

  Widget _filming(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, on = _step == _Step.recording, no = _refused;
    if (no != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.videocam_off_outlined, size: 44, color: cs.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(s.t(no.none ? 'reNoCamera' : 'reAllow'), textAlign: TextAlign.center, style: tt.bodyLarge),
        const SizedBox(height: 16),
        FilledButton(key: const Key('rec-retry'), onPressed: _busy ? null : _open, child: Text(s.t('retry'))),
      ])));
    }
    return Column(children: [
      Expanded(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Container(
          color: Colors.black,
          alignment: Alignment.center,
          child: _cam.isOpen ? _cam.preview() : const CircularProgressIndicator(),
        )),
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Semantics(liveRegion: true, child: on
            ? Text(s.t('reLeft').replaceFirst('{t}', _clock(_seconds)).replaceFirst('{m}', _clock(widget.length)), key: const Key('rec-time'), style: tt.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]))
            : Text(s.t('reHint'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
      ),
      SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Row(children: [
          const SizedBox(width: 48),
          Expanded(child: Center(child: FilledButton.icon(
            key: const Key('rec-go'),
            style: on ? FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError) : null,
            onPressed: _busy || !_cam.isOpen ? null : on ? _stop : _start,
            icon: Icon(on ? Icons.stop : Icons.fiber_manual_record), label: Text(s.t(on ? 'reStop' : 'reStart')),
          ))),
          SizedBox(width: 48, child: on || !_cam.canFlip ? null : IconButton(tooltip: s.t('reFlip'), onPressed: _busy ? null : _flip, icon: const Icon(Icons.cameraswitch_outlined))),
        ]),
      )),
    ]);
  }

  Widget _naming(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, places = _places ?? const <LessonPlace>[];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
      Text(s.t('reTook').replaceFirst('{t}', _clock(_take!.seconds)).replaceFirst('{m}', (_take!.bytes.length / 1048576).toStringAsFixed(1)), style: tt.titleMedium),
      const SizedBox(height: 16),
      TextField(key: const Key('rec-title'), controller: _title, maxLength: 120, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('reName'), counterText: '')),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        key: const Key('rec-lesson'), initialValue: _lesson, isExpanded: true,
        decoration: InputDecoration(labelText: s.t('reFor'), helperText: s.t('reForHint'), helperMaxLines: 3),
        items: [
          DropdownMenuItem(value: '', child: Text(s.t('reNoLesson'))),
          for (final p in places) DropdownMenuItem(value: p.id, child: Text('${p.title} (${p.course})', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _busy ? null : (v) => setState(() => _lesson = v ?? ''),
      ),
      if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_error, style: TextStyle(color: cs.error))),
      const SizedBox(height: 20),
      if (_busy) ...[const LinearProgressIndicator(), const SizedBox(height: 8), Text(s.t('reSending'), style: tt.bodySmall), const SizedBox(height: 8)],
      FilledButton(key: const Key('rec-keep'), onPressed: _busy ? null : _keep, child: Text(s.t('reKeep'))),
      TextButton(key: const Key('rec-again'), onPressed: _busy ? null : _again, child: Text(s.t('reAgain'))),
    ]);
  }

  Widget _done(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 28), children: [
      Icon(Icons.check_circle_outline, size: 44, color: cs.primary),
      const SizedBox(height: 8),
      Text(_title.text.trim(), textAlign: TextAlign.center, style: tt.titleLarge),
      const SizedBox(height: 6),
      Text(s.t(_shown ? 'reShown' : 'reKept'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 20),
      OutlinedButton.icon(key: const Key('rec-watch'), onPressed: _busy ? null : _watch, icon: const Icon(Icons.play_arrow), label: Text(s.t('reWatch'))),
      const SizedBox(height: 8),
      if (_lesson.isNotEmpty) SwitchListTile(key: const Key('rec-show'), contentPadding: EdgeInsets.zero, value: _shown, onChanged: _busy ? null : _show, title: Text(s.t('reShow')), subtitle: Text(s.t('reShowWhat'))),
      const SizedBox(height: 8),
      FilledButton(key: const Key('rec-done'), onPressed: _busy ? null : () => Navigator.of(context).pop(), child: Text(s.t('reDone'))),
      TextButton(key: const Key('rec-delete'), onPressed: _busy ? null : _delete, child: Text(s.t('reDelete'))),
    ]);
  }
}
