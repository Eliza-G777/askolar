import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../course_desk.dart';
import '../services.dart';
import '../state.dart';
import '../tutor_courses.dart';
import 'course_edit.dart';
import 'course_maker.dart';

/// A tutor's own courses: who asked for a place, and who studies there. A course can be written here, or made from
/// YouTube links; its fee is set on the website.
class TeachingCoursesPage extends StatefulWidget {
  const TeachingCoursesPage({super.key, required this.state, required this.market, required this.openSite, this.desk});
  final AppState state;
  final CourseMarket market;
  final CourseDesk? desk;
  final void Function(String route, String title) openSite;
  @override
  State<TeachingCoursesPage> createState() => _TeachingCoursesPageState();
}

class _TeachingCoursesPageState extends State<TeachingCoursesPage> {
  late Future<List<OwnCourse>> _data = widget.market.own();
  AppState get _s => widget.state;

  Future<void> _reload() async {
    final next = widget.market.own();
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  Future<void> _open(OwnCourse c) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CoursePeoplePage(state: _s, market: widget.market, course: c, openSite: widget.openSite, desk: _desk)));
    if (mounted) await _reload();
  }

  Future<void> _make() async {
    final said = await Navigator.of(context).push(MaterialPageRoute<String>(builder: (_) => CourseMakerPage(state: _s, market: widget.market)));
    if (said == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
    await _reload();
  }

  late final CourseDesk _desk = widget.desk ?? courseDesk();

  Future<void> _write() async {
    await writeCourse(context, _s, _desk, widget.openSite);
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('tcOwn'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<OwnCourse>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              if (snap.data!.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(_s.t('tcOwnNone'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
              for (final c in snap.data!)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: Key('own-${c.course.id}'),
                    leading: Icon(Icons.school_outlined, color: Color(c.course.info.color)),
                    title: Text(c.course.info.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([
                      if (!c.published) _s.t('tcDraft'),
                      if (c.waiting > 0) _s.t('tcWaitingN').replaceFirst('{n}', '${c.waiting}'),
                      if (c.toConfirm > 0) _s.t('tcConfirmN').replaceFirst('{n}', '${c.toConfirm}'),
                      _s.t('tcStudentsN').replaceFirst('{n}', '${c.course.students}'),
                    ].join(' · '), style: c.waiting + c.toConfirm > 0 ? TextStyle(color: cs.primary, fontWeight: FontWeight.w600) : null),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(c),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(key: const Key('make-course'), onPressed: _make, icon: const Icon(Icons.video_library_outlined), label: Text(_s.t('cmMake'), textAlign: TextAlign.center)),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(key: const Key('write-course'), onPressed: _write, icon: const Icon(Icons.edit_note), label: Text(_s.t('ceNew'), textAlign: TextAlign.center)),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => widget.openSite('#my/tutors/courses', _s.t('tcOwn')), icon: const Icon(Icons.open_in_browser), label: Text(_s.t('tcBuild'), textAlign: TextAlign.center)),
            ]);
          },
        ),
      ),
    );
  }
}

/// The people of one course: answer who asked, see who studies there, end a place.
class CoursePeoplePage extends StatefulWidget {
  const CoursePeoplePage({super.key, required this.state, required this.market, required this.course, required this.openSite, this.desk});
  final AppState state;
  final CourseMarket market;
  final CourseDesk? desk;
  final OwnCourse course;
  final void Function(String route, String title) openSite;
  @override
  State<CoursePeoplePage> createState() => _CoursePeoplePageState();
}

class _CoursePeoplePageState extends State<CoursePeoplePage> {
  late Future<List<CoursePerson>> _data = widget.market.people(widget.course.course.id);
  String _busy = '';
  AppState get _s => widget.state;

  Future<void> _reload() async {
    final next = widget.market.people(widget.course.course.id);
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  Future<void> _set(CoursePerson p, String status, String said, {String? ask}) async {
    if (ask != null) {
      final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(content: Text(ask), actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(_s.t('tuNotYet'))),
            FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(_s.t('tcYesEnd'))),
          ]));
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = p.userId);
    var text = said;
    try {
      await widget.market.setPlace(widget.course.course.id, p.userId, status);
    } catch (e) {
      text = e is ActionFailure ? e.message : _s.t(isNetworkProblem(e) ? 'certNoNet' : 'loadError');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    setState(() => _busy = '');
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, bold = tt.titleMedium?.copyWith(fontWeight: FontWeight.w700), c = widget.course.course;
    Widget person(CoursePerson p, {String? line, List<Widget> buttons = const []}) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text([p.name, if (p.grade.isNotEmpty) p.grade].join(' · '), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (p.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('“${p.note}”')),
              if (line != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(line, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
              if (buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, runSpacing: 4, children: buttons)),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(c.info.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<CoursePerson>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            final all = snap.data!, asked = all.where((p) => p.status == 'requested').toList(), active = all.where((p) => p.status == 'active').toList(), invited = all.where((p) => p.status == 'invited').toList();
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              FilledButton.tonalIcon(key: const Key('edit-course'), onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CourseEditPage(state: _s, id: c.id, desk: widget.desk, openSite: widget.openSite))), icon: const Icon(Icons.edit_outlined), label: Text(_s.t('ceEdit'), textAlign: TextAlign.center)),
              const SizedBox(height: 16),
              Text(_s.t('tcWantPlace'), style: bold),
              const SizedBox(height: 8),
              if (asked.isEmpty) Text(_s.t('tcNobodyWaits'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              for (final p in asked)
                person(p, buttons: [
                  FilledButton(key: Key('give-${p.userId}'), onPressed: _busy.isNotEmpty ? null : () => _set(p, 'active', _s.t('tcGiven')), child: Text(_s.t('tcGive'))),
                  OutlinedButton(key: Key('no-${p.userId}'), onPressed: _busy.isNotEmpty ? null : () => _set(p, 'declined', _s.t('tcToldNo'), ask: _s.t('tcSayNoAsk').replaceFirst('{name}', p.name)), child: Text(_s.t('tcNoGive'))),
                ]),
              const SizedBox(height: 16),
              Text('${_s.t('tcStudents')} (${active.length})', style: bold),
              const SizedBox(height: 8),
              if (active.isEmpty) Text(_s.t('tcNoStudents'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              for (final p in active)
                person(p, line: [_s.t('lessonsDone').replaceFirst('{n}', '${p.done}').replaceFirst('{m}', '${c.lectures}'), if (!p.feeMet) _s.t('tcFeeOpen')].join(' · '), buttons: [
                  TextButton(key: Key('end-${p.userId}'), onPressed: _busy.isNotEmpty ? null : () => _set(p, 'removed', _s.t('tcStoppedSaid'), ask: _s.t('tcEndAsk').replaceFirst('{name}', p.name)), child: Text(_s.t('tcEndPlace'))),
                ]),
              if (invited.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(_s.t('tcInvitedBy'), style: bold),
                const SizedBox(height: 8),
                for (final p in invited) person(p, buttons: [TextButton(onPressed: _busy.isNotEmpty ? null : () => _set(p, 'declined', _s.t('tcInviteBack')), child: Text(_s.t('tcTakeInvite')))]),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: () => widget.openSite('#my/tutors/courses/${c.id}', c.info.title), icon: const Icon(Icons.open_in_browser), label: Text(_s.t('tcMoreWeb'), textAlign: TextAlign.center)),
            ]);
          },
        ),
      ),
    );
  }
}
