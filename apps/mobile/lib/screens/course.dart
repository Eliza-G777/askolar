import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;

/// One course on the phone: its weeks and lessons. A lesson opens the same reader as a lecture. Files, quizzes and the rest
/// of a course stay on the website, one tap away.
class CoursePage extends StatefulWidget {
  const CoursePage({super.key, required this.state, required this.course, required this.load, required this.onLesson, this.onWeb});
  final AppState state;
  final CourseInfo course;
  final Future<List<CourseWeek>> Function() load;
  final void Function(Lecture lesson, BuildContext at) onLesson;
  final VoidCallback? onWeb;
  @override
  State<CoursePage> createState() => _CoursePageState();
}

class _CoursePageState extends State<CoursePage> {
  late Future<List<CourseWeek>> _data = widget.load();

  void _reload() => setState(() {
        _data = widget.load();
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
            if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            if (snap.hasError) return Column(children: [EmptyNote(s.t('courseLoadError')), TextButton(onPressed: _reload, child: Text(s.t('retry')))]);
            final weeks = snap.data!;
            if (weeks.isEmpty) return EmptyNote(s.t('noLessons'));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final w in weeks) ...[
                if (w.title.isNotEmpty) Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  child: Text(w.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: accent)),
                ),
                for (final l in w.lessons)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => widget.onLesson(l, context),
                      leading: CircleAvatar(backgroundColor: accent.withValues(alpha: .14), foregroundColor: accent, child: const Icon(Icons.menu_book_outlined, size: 20)),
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
                  Text(course.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  if (course.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(course.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ]),
              ),
            ),
            Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Icon(Icons.chevron_right, color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}
