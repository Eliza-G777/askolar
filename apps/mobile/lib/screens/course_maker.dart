import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart' show tutorSubjectIds;
import '../pay_ways.dart';
import '../services.dart';
import '../state.dart';
import '../tutor_courses.dart';
import 'tutors.dart' show subjectLabel;

/// A tutor's course from YouTube videos: name it, paste the links, put the lessons in order, save.
/// Closes with the sentence to show, or with nothing when it was left.
class CourseMakerPage extends StatefulWidget {
  const CourseMakerPage({super.key, required this.state, required this.market, this.desk});
  final PayDesk? desk;
  final AppState state;
  final CourseMarket market;
  @override
  State<CourseMakerPage> createState() => _CourseMakerPageState();
}

class _CourseMakerPageState extends State<CourseMakerPage> {
  final _c = DraftCourse(), _title = TextEditingController(), _grade = TextEditingController(), _about = TextEditingController(), _links = TextEditingController(), _price = TextEditingController(), _how = TextEditingController();
  /// One title field for each lesson, kept with it when the order changes.
  final _names = <String, TextEditingController>{};
  bool _reading = false, _saving = false, _mayPublish = false, _left = false;
  String _note = '', _error = '';
  /// Ways to be paid saved once count for every course; then nothing has to be written here.
  bool _hasWays = false;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    widget.market.canPublish().then((v) { if (mounted) setState(() => _mayPublish = v); }).catchError((_) {});
    (widget.desk ?? payDesk()).mine().then((l) { if (mounted) setState(() => _hasWays = (l ?? const []).isNotEmpty); }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_title, _grade, _about, _links, _price, _how, ..._names.values]) { c.dispose(); }
    super.dispose();
  }

  bool get _started => _c.lessons.isNotEmpty || [_title, _about, _links].any((c) => c.text.trim().isNotEmpty);

  void _put(DraftLesson l) {
    _c.lessons.add(l);
    _names[l.id] = TextEditingController(text: l.title);
  }

  Future<void> _read() async {
    final p = PastedLinks.read(_links.text), only = p.videos.isEmpty && p.lists.length == 1 ? p.lists.first : null;
    if (p.videos.isEmpty && only == null) {
      setState(() => _note = _s.t(p.lists.length > 1 ? 'cmListAlone' : 'cmPaste'));
      return;
    }
    setState(() { _reading = true; _note = _s.t('cmReading'); });
    VideoTitles? got;
    var trouble = '';
    try {
      got = await widget.market.titles([for (final v in p.videos) v.id], list: only);
    } on NoTitles catch (e) {
      trouble = _s.t(e.list ? 'cmNoList' : 'cmNoTitles');
    } catch (_) {
      trouble = _s.t('cmNoTitles');
    }
    if (!mounted) return;
    final known = {for (final v in got?.videos ?? const <VideoTitle>[]) v.id: v}, have = {for (final l in _c.lessons) l.video};
    var added = 0, full = false;
    final wanted = only != null ? [for (final v in got?.videos ?? const <VideoTitle>[]) (id: v.id, title: v.title)] : p.videos;
    for (final v in wanted) {
      if (have.contains(v.id)) continue;
      if (_c.lessons.length >= DraftCourse.most) { full = true; break; }
      have.add(v.id);
      _put(DraftLesson(video: v.id, title: v.title.isNotEmpty ? v.title : known[v.id]?.title ?? '', ok: known[v.id]?.ok ?? true));
      added++;
    }
    setState(() {
      _reading = false;
      if (only != null && added > 0 && _title.text.trim().isEmpty) _title.text = got!.listTitle;
      // what was not used stays in the box
      if (added > 0 || only == null) _links.text = [...p.other, if (only == null) for (final l in p.lists) 'https://www.youtube.com/playlist?list=$l'].join('\n');
      _note = [
        if (added > 0) _s.t('cmAdded').replaceFirst('{n}', '$added') else if (trouble.isEmpty && !full) _s.t('cmTwice'),
        if (full) _s.t('cmFull').replaceFirst('{n}', '${DraftCourse.most}'),
        if (got?.more ?? false) _s.t('cmMore'),
        if (only == null && p.lists.isNotEmpty) _s.t('cmListAlone'),
        if (p.other.isNotEmpty) _s.t('cmOther'),
        trouble,
      ].where((x) => x.isNotEmpty).join(' ');
    });
  }

  void _move(int i, int by) => setState(() => _c.lessons.insert(i + by, _c.lessons.removeAt(i)));

  void _remove(int i) => setState(() {
        final gone = _names.remove(_c.lessons.removeAt(i).id);
        WidgetsBinding.instance.addPostFrameCallback((_) => gone?.dispose());
      });

  Future<void> _save() async {
    for (final l in _c.lessons) { l.title = _names[l.id]!.text; }
    final bare = _c.lessons.indexWhere((l) => l.title.trim().isEmpty);
    final price = int.tryParse(_price.text.trim()) ?? 0, open = _c.publish && _mayPublish;
    final wrong = open && price > 0 && !_hasWays && _how.text.trim().isEmpty ? _s.t('caNeedHow') : _title.text.trim().isEmpty ? _s.t('cmNeedName') : _c.lessons.isEmpty ? _s.t('cmNeedLesson') : bare >= 0 ? _s.t('cmNeedTitle').replaceFirst('{n}', '${bare + 1}') : '';
    if (wrong.isNotEmpty) { setState(() => _error = wrong); return; }
    _c..title = _title.text..grade = _grade.text..description = _about.text..publish = open..price = open ? price : 0..howToPay = _how.text;
    setState(() { _saving = true; _error = ''; });
    try {
      await widget.market.create(_c, weekName: (n) => _s.t('cmWeekN').replaceFirst('{n}', '$n'));
      if (!mounted) return;
      _left = true;
      Navigator.of(context).pop(_s.t(_c.publish ? 'cmOpen' : 'cmSaved'));
    } catch (e) {
      if (mounted) setState(() { _saving = false; _error = e is ActionFailure ? e.message : _s.t(isNetworkProblem(e) ? 'certNoNet' : 'loadError'); });
    }
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(_s.t('cmLeave')), actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(_s.t('tuNotYet'))),
          FilledButton(key: const Key('leave-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(_s.t('cmLeaveYes'))),
        ]));
    if (ok == true && mounted) { setState(() => _left = true); nav.pop(); }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, bold = tt.titleMedium?.copyWith(fontWeight: FontWeight.w700), soft = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final busy = _reading || _saving, n = _c.lessons.length;
    const gap = SizedBox(height: 12);
    Widget lesson(int i, DraftLesson l) => Card(
          key: ValueKey(l.id),
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (i % _c.perWeek == 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_s.t('cmWeekN').replaceFirst('{n}', '${i ~/ _c.perWeek + 1}'), style: tt.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w700))),
              Padding(padding: const EdgeInsets.only(right: 6), child: TextField(key: Key('lesson-$i'), controller: _names[l.id], maxLength: 160, minLines: 1, maxLines: 3, textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: _s.t('cmLessonN').replaceFirst('{n}', '${i + 1}'), counterText: ''))),
              if (!l.ok) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_s.t('cmHidden'), style: tt.bodySmall?.copyWith(color: cs.error))),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                SizedBox(width: 104, child: TextFormField(key: Key('minutes-${l.id}'), initialValue: '${l.minutes}', keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    decoration: InputDecoration(labelText: _s.t('cmMinutes'), isDense: true), onChanged: (v) => l.minutes = (int.tryParse(v) ?? 15).clamp(1, 600))),
                IconButton(key: Key('up-$i'), tooltip: _s.t('cmUp'), onPressed: busy || i == 0 ? null : () => _move(i, -1), icon: const Icon(Icons.arrow_upward)),
                IconButton(key: Key('down-$i'), tooltip: _s.t('cmDown'), onPressed: busy || i == n - 1 ? null : () => _move(i, 1), icon: const Icon(Icons.arrow_downward)),
                IconButton(key: Key('drop-$i'), tooltip: _s.t('cmDrop'), onPressed: busy ? null : () => _remove(i), icon: const Icon(Icons.close)),
              ]),
            ]),
          ),
        );
    return PopScope(
      canPop: _left || (!_started && !_saving),
      onPopInvokedWithResult: (gone, _) { if (!gone && !_saving) _leave(); },
      child: Scaffold(
        appBar: AppBar(title: Text(_s.t('cmMake'))),
        // a plain column, so a field scrolled out of sight keeps what was typed
        body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_s.t('cmCourse'), style: bold),
          gap,
          TextField(key: const Key('cm-title'), controller: _title, maxLength: 160, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('cmName'), counterText: '')),
          gap,
          DropdownButtonFormField<String>(key: const Key('cm-subject'), isExpanded: true, initialValue: _c.subject, decoration: InputDecoration(labelText: _s.t('cmSubject')),
              items: [DropdownMenuItem(value: '', child: Text(_s.t('cmGeneral'))), for (final id in tutorSubjectIds) DropdownMenuItem(value: id, child: Text(subjectLabel(_s, id), overflow: TextOverflow.ellipsis))], onChanged: (v) => _c.subject = v ?? ''),
          gap,
          TextField(key: const Key('cm-grade'), controller: _grade, maxLength: 30, decoration: InputDecoration(labelText: _s.t('cmGrade'), counterText: '')),
          gap,
          TextField(key: const Key('cm-about'), controller: _about, maxLength: 2000, minLines: 2, maxLines: 5, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('cmAbout'), helperText: _s.t('cmAboutHelp'), helperMaxLines: 3, counterText: '')),
          const SizedBox(height: 24),
          Text(_s.t('cmLessons'), style: bold),
          gap,
          TextField(key: const Key('cm-links'), controller: _links, minLines: 3, maxLines: 8, keyboardType: TextInputType.multiline, autocorrect: false, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _s.t('cmLinks'), helperText: _s.t('cmLinksHelp'), helperMaxLines: 4, alignLabelWithHint: true)),
          gap,
          FilledButton.tonalIcon(key: const Key('cm-add'), onPressed: busy ? null : _read, icon: const Icon(Icons.add), label: Text(_s.t('cmAdd'))),
          if (_note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_note, key: const Key('cm-note')))),
          if (n > 0) ...[
            gap,
            DropdownButtonFormField<int>(key: const Key('cm-week'), isExpanded: true, initialValue: _c.perWeek, decoration: InputDecoration(labelText: _s.t('cmPerWeek')), items: [for (var i = 1; i <= 10; i++) DropdownMenuItem(value: i, child: Text('$i'))], onChanged: (v) => setState(() => _c.perWeek = v ?? 3)),
            gap,
            for (final (i, l) in _c.lessons.indexed) lesson(i, l),
          ],
          const SizedBox(height: 12),
          if (_mayPublish) SwitchListTile(key: const Key('cm-publish'), contentPadding: EdgeInsets.zero, title: Text(_s.t('cmPublish')), value: _c.publish, onChanged: busy ? null : (v) => setState(() => _c.publish = v))
          else Text(_s.t('cmDraftNote'), style: soft),
          if (_mayPublish && _c.publish) ...[
            gap,
            TextField(key: const Key('cm-price'), controller: _price, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: InputDecoration(labelText: _s.t('caCourseprice'))),
            if (!_hasWays) gap,
            if (!_hasWays) TextField(key: const Key('cm-how'), controller: _how, maxLength: 500, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: _s.t('caHow'), hintText: _s.t('caHowHint'), counterText: '')),
            SwitchListTile(key: const Key('cm-instant'), contentPadding: EdgeInsets.zero, title: Text(_s.t('caInstant')), value: _c.instant, onChanged: busy ? null : (v) => setState(() => _c.instant = v)),
          ],
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('cm-error'), style: TextStyle(color: cs.error)))),
          const SizedBox(height: 8),
          FilledButton(key: const Key('cm-save'), onPressed: busy ? null : _save, child: Text(_s.t(_saving ? 'cmSaving' : 'cmSave'))),
          gap,
          Text(_s.t('cmLater'), style: soft),
        ]))),
      ),
    );
  }
}
