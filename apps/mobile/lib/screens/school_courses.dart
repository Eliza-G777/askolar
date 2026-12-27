import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../course_desk.dart';
import '../state.dart';
import 'course_edit.dart';
import 'learn.dart' show EmptyNote;

/// A teacher's courses: their own first, then the others of the school. Each opens to be written in.
class SchoolCoursesPage extends StatefulWidget {
  const SchoolCoursesPage({super.key, required this.state, this.desk, this.openSite});
  final AppState state;
  final CourseDesk? desk;
  final void Function(String route, String title)? openSite;
  @override
  State<SchoolCoursesPage> createState() => _SchoolCoursesPageState();
}

class _SchoolCoursesPageState extends State<SchoolCoursesPage> {
  late final CourseDesk _desk = widget.desk ?? courseDesk();
  late Future<List<CourseLine>> _data = _read();
  AppState get _s => widget.state;
  Future<List<CourseLine>> _read() => _desk.list(schoolId: _s.user?.schoolId ?? '');

  Future<void> _reload() async {
    final next = _read();
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  Future<void> _write() async {
    await writeCourse(context, _s, _desk, widget.openSite);
    if (mounted) await _reload();
  }

  Future<void> _open(CourseLine c) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CourseEditPage(state: _s, id: c.id, desk: _desk, openSite: widget.openSite)));
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final bold = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    Widget line(CourseLine c) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: Key('sc-${c.id}'),
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([if (!c.published) _s.t('tcDraft'), c.grade].where((x) => x.isNotEmpty).join(' · ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(c),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('courses'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<CourseLine>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('ceListError'), again: _s.t('retry'), onRetry: _reload)]);
            final mine = [for (final c in snap.data!) if (c.mine) c], others = [for (final c in snap.data!) if (!c.mine) c];
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              FilledButton.icon(key: const Key('write-course'), onPressed: _write, icon: const Icon(Icons.edit_note), label: Text(_s.t('ceNew'), textAlign: TextAlign.center)),
              const SizedBox(height: 16),
              Text(_s.t('tcOwn'), style: bold),
              const SizedBox(height: 8),
              if (mine.isEmpty) EmptyNote(_s.t('ceNoneYet')),
              for (final c in mine) line(c),
              if (others.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(_s.t('ceOthers'), style: bold),
                const SizedBox(height: 8),
                for (final c in others) line(c),
              ],
            ]);
          },
        ),
      ),
    );
  }
}
