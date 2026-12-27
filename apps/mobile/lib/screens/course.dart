import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;

/// One course on the phone: its weeks and lessons. A lesson opens the same reader as a lecture. Files, quizzes and the rest
/// of a course stay on the website, one tap away.
class CoursePage extends StatefulWidget {
  const CoursePage({super.key, required this.state, required this.course, required this.load, required this.loadDone, required this.saveDone, required this.onLesson, this.onWeb, this.first});
  final AppState state;
  final CourseInfo course;
  final Future<List<CourseWeek>> Function() load;
  final Future<Set<String>> Function() loadDone;
  final Future<void> Function(Lecture lesson, bool done) saveDone;
  /// Opens the lesson's reader. [done] is null while the marks could not be read.
  final void Function(Lecture lesson, BuildContext at, bool? done, Future<void> Function(bool) setDone) onLesson;
  final VoidCallback? onWeb;
  /// The lesson a link asked for: its reader opens by itself, once.
  final String? first;
  @override
  State<CoursePage> createState() => _CoursePageState();
}

class _CoursePageState extends State<CoursePage> {
  late Future<List<CourseWeek>> _data = widget.load();
  /// Null until read, and stays null when it could not be read: then nothing about progress is claimed.
  Set<String>? _done;

  @override
  void initState() {
    super.initState();
    final done = _readDone();
    if (widget.first != null) _openFirst(done);
  }

  Future<void> _openFirst(Future<void> done) async {
    final List<CourseWeek> weeks;
    try { weeks = await _data; } catch (_) { return; }   // the page itself says that it could not load
    await done;
    if (!mounted) return;
    for (final l in [for (final w in weeks) ...w.lessons]) {
      if (l.id == widget.first) return widget.onLesson(l, context, _done?.contains(l.id), (v) => _mark(l, v));
    }
  }

  Future<void> _readDone() async {
    try {
      final d = await widget.loadDone();
      if (mounted) setState(() => _done = d);
    } catch (_) {}
  }

  bool _keeping = false;
  Future<void> _keep(List<CourseWeek> weeks, bool on) async {
    if (_keeping) return;
    setState(() => _keeping = true);
    final shelf = widget.state.shelf;
    try {
      on ? await shelf.keep(widget.course, weeks) : await shelf.drop(widget.course.id);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.state.t('keepFailed'))));
    }
    if (mounted) setState(() => _keeping = false);
  }

  Future<void> _mark(Lecture l, bool done) async {
    await widget.saveDone(l, done);
    if (mounted) setState(() => done ? _done?.add(l.id) : _done?.remove(l.id));
  }

  void _reload() => setState(() {
        _data = widget.load();
        _readDone();
      });

  @override
  Widget build(BuildContext context) {
    final s = widget.state, c = widget.course;
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final accent = Color(c.color);
    return Scaffold(
      appBar: AppBar(title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        if (c.description.isNotEmpty) Text(c.description, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 12),
        FutureBuilder<List<CourseWeek>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Loading();
            if (snap.hasError) return LoadError(text: s.t('courseLoadError'), again: s.t('retry'), onRetry: _reload);
            final weeks = snap.data!;
            if (weeks.isEmpty) return EmptyNote(s.t('noLessons'));
            final all = [for (final w in weeks) ...w.lessons], done = _done;
            final read = done == null ? 0 : all.where((l) => done.contains(l.id)).length;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (done != null && all.isNotEmpty) Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('lessonsDone').replaceFirst('{n}', '$read').replaceFirst('{m}', '${all.length}'), key: const Key('course-progress'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: read / all.length, minHeight: 8, borderRadius: BorderRadius.circular(4), color: accent, backgroundColor: accent.withValues(alpha: .16)),
                ]),
              ),
              SwitchListTile(
                key: const Key('course-keep'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                secondary: Icon(s.shelf.has(c.id) ? Icons.offline_pin : Icons.download_for_offline_outlined, color: accent),
                title: Text(s.t('keepCourse')),
                subtitle: Text(s.t('keepCourseSub')),
                value: s.shelf.has(c.id),
                onChanged: _keeping ? null : (v) => _keep(weeks, v),
              ),
              for (final w in weeks) ...[
                if (w.title.isNotEmpty) Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  child: Text(w.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: accent)),
                ),
                for (final l in w.lessons)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => widget.onLesson(l, context, done?.contains(l.id), (v) => _mark(l, v)),
                      leading: done?.contains(l.id) == true
                          ? CircleAvatar(backgroundColor: cs.primary, foregroundColor: cs.onPrimary, child: Icon(Icons.check, size: 20, semanticLabel: s.t('lessonDone')))
                          : CircleAvatar(backgroundColor: accent.withValues(alpha: .14), foregroundColor: accent, child: const Icon(Icons.menu_book_outlined, size: 20)),
                      title: Text(l.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: l.minutes > 0 ? Text(s.t('compMinutes').replaceFirst('{n}', '${l.minutes}')) : null,
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
              ],
            ]);
          },
        ),
        if (widget.onWeb != null) Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OutlinedButton.icon(key: const Key('course-web'), onPressed: widget.onWeb, icon: const Icon(Icons.open_in_browser), label: Text(s.t('courseOnWeb'))),
        ),
      ]),
    );
  }
}

/// A course in the Learn tab's list.
class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.state, required this.course, required this.onTap});
  final AppState state;
  final CourseInfo course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final accent = Color(course.color);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('course-${course.id}'),
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 6, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(course.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (course.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(course.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ]),
              ),
            ),
            if (state.shelf.has(course.id)) Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Icon(Icons.offline_pin, size: 20, color: accent, semanticLabel: state.t('keptHere'))),
            Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Icon(Icons.chevron_right, color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}
