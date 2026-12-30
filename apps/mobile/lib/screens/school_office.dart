import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../class_play.dart';
import '../classroom.dart';
import '../config.dart';
import '../models.dart';
import '../school_office.dart';
import '../schools.dart';
import '../services.dart';
import '../share.dart' show shareUrlFor;
import '../state.dart';
import '../theme.dart' show kInk, kYellow;
import 'looks.dart';
import 'learn.dart' show EmptyNote, ReportSheet, SchoolEventCard;
import 'photos.dart' show pickCover, pictureUrl;
import 'schools.dart' show SchoolBand;
import 'parts.dart';
import 'schools.dart' show SchoolCrest;
import 'sessions.dart' show shortDate;

part 'class_page.dart';
part 'class_play.dart';
part 'gradebook.dart';

/// What the school's pages need.
class SchoolDoors {
  const SchoolDoors({required this.state, required this.office, required this.schoolId, required this.board, required this.openLink, required this.openPublic, required this.openRoll});
  final AppState state;
  final SchoolOffice office;
  final String schoolId;
  final NoticeBoard board;
  final void Function(String link) openLink;
  /// The school's page as everybody sees it.
  final void Function(String slug) openPublic;
  final VoidCallback openRoll;

  bool get admin => state.user?.schoolAdmin ?? false;
  bool get staff => admin || const {'teacher', 'educator'}.contains(state.user?.role);
  bool get student => state.user?.role == 'student';

  Future<void> go(BuildContext context, String place) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page(place)));

  /// The page for a place's name in a link (#my/school/year ...); the hub for one this person has no page for.
  Widget page(String place) => switch (place) {
        'calendar' => CalendarPage(doors: this),
        'year' when staff => TermsPage(doors: this),
        'sections' when staff => SectionsPage(doors: this),
        'reportcards' when staff => CardsPage(doors: this),
        'families' when staff => FamilyCodesPage(doors: this),
        'classes' when staff => ClassesPage(doors: this),
        'join' when admin => JoinPage(doors: this),
        'settings' when admin => SchoolDetailsPage(doors: this),
        'pages' when admin => SitePagesPage(doors: this),
        'site' when admin => SchoolLookPage(doors: this),
        _ => MySchoolPage(doors: this),
      };
}

EdgeInsets _pad = const EdgeInsets.fromLTRB(16, 12, 16, 28);
String _span(DateTime a, DateTime? b) => b == null || dayText(a) == dayText(b) ? shortDate(a) : '${shortDate(a)} – ${shortDate(b)}';

Widget _add(AppState s, String key, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FilledButton.icon(key: Key(key), onPressed: onTap, icon: const Icon(Icons.add), label: Text(s.t(key))));

/// Runs [work], says how it went and reads the page again when it worked.
Future<bool> _do(BuildContext context, AppState s, Future<void> Function() work, {String done = 'soSaved', Future<void> Function()? again}) async {
  try {
    await work();
  } catch (e) {
    if (context.mounted) toast(context, failText(s, e));
    return false;
  }
  if (context.mounted) toast(context, s.t(done));
  again?.call();
  return true;
}

// ---------------------------------------------------------------- the portal
/// One square of the portal: an icon and a word.
typedef PortalTile = ({String key, IconData icon, VoidCallback open, int badge});
PortalTile portalTile(String key, IconData icon, VoidCallback open, {int badge = 0}) => (key: key, icon: icon, open: open, badge: badge);

/// The squares of a portal, three or four beside each other; two when the letters are large.
class PortalGrid extends StatelessWidget {
  const PortalGrid({super.key, required this.state, required this.tiles});
  final AppState state;
  final List<PortalTile> tiles;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cs = Theme.of(context).colorScheme, scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final most = (box.maxWidth / (104 * scale)).floor().clamp(2, 6);
        // no lonely square at the end: the last ones share two rows instead (4 is 2 and 2, 7 is 3, 2 and 2)
        final lonely = most > 2 && tiles.length > most && tiles.length % most == 1, full = tiles.length ~/ most - (lonely ? 1 : 0);
        final rows = [
          for (var r = 0; r < full; r++) most,
          if (lonely) ...[(most + 2) ~/ 2, (most + 1) ~/ 2] else if (tiles.length % most > 0) tiles.length % most,
        ];
        Widget square(PortalTile t, int n) => SizedBox(
              width: (box.maxWidth - 10 * (n - 1)) / n,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('so-${t.key}'),
                  onTap: () { HapticFeedback.selectionClick(); t.open(); },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Badge(isLabelVisible: t.badge > 0, label: Text('${t.badge}'), child: Icon(t.icon, size: 28, color: cs.primary)),
                      const SizedBox(height: 8),
                      Text(state.t(t.key), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.2)),
                    ]),
                  ),
                ),
              ),
            );
        return Column(children: [
          for (final (r, n) in rows.indexed)
            Padding(
              padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
              child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, t) in tiles.skip(rows.take(r).fold(0, (a, b) => a + b)).take(n).indexed) ...[if (i > 0) const SizedBox(width: 10), square(t, lonely && r >= full ? n : most)],
              ])),
            ),
        ]);
      });
}

Widget portalHeading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 2, 10), child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))));

/// The school portal: the school's name, today's numbers for its admins, a square for every part this person has, what is coming and what is new.
class MySchoolPage extends StatelessWidget {
  const MySchoolPage({super.key, required this.doors, this.now, this.embedded = false});
  final SchoolDoors doors;
  final DateTime? now;
  /// As a place of the bottom bar, which has the top bar already.
  final bool embedded;

  Future<(School?, List<CalendarDay>, List<SchoolNotice>, SchoolCounts?)> _load() async {
    final at = now ?? DateTime.now();
    // a part that does not load must not hide the rest
    final days = doors.office.calendar(doors.schoolId).catchError((_) => <CalendarDay>[]);
    final notices = doors.board.list(doors.schoolId).catchError((_) => <SchoolNotice>[]);
    final counts = !doors.admin ? Future<SchoolCounts?>.value() : doors.office.counts(doors.schoolId).then<SchoolCounts?>((x) => x).catchError((_) => null);
    final school = await doors.office.school(doors.schoolId);
    return (school, [for (final d in await days) if (!d.past(at)) d], await notices, await counts);
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    void place(String p) => doors.go(context, p);
    void link(String l) => doors.openLink(l);
    final body = Loaded<(School?, List<CalendarDay>, List<SchoolNotice>, SchoolCounts?)>(
      state: s,
      load: _load,
      builder: (context, got, again) {
        final (school, days, notices, n) = got;
        // coming back from a page may have changed what is shown here
        void visit(String p) => doors.go(context, p).then((_) { if (context.mounted) again(); });
        return ListView(padding: _pad, children: [
          if (school != null) HeroCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('so-public'),
                onTap: () => doors.openPublic(school.slug),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SchoolCrest(school, size: 56),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.t(doors.admin ? 'soFor_admin' : doors.staff ? 'soFor_teacher' : 'soFor_student'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(s.lang.name == 'am' && school.nameAm.isNotEmpty ? school.nameAm : school.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(height: 4),
                      Text([if (school.demo) s.t('scDemo'), if (school.place.isNotEmpty) school.place, s.t('soSeePage')].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ])),
                  ]),
                ),
              ),
            ),
          ),
          if (n != null) Padding(padding: const EdgeInsets.only(top: 14), child: Register([
            Figure(n.students, s.t('teachStudents')), Figure(n.teachers, s.t('peopleTeachers')), Figure(n.sections, s.t('soSections')),
            Figure(n.here, s.t('soHereToday')), Figure(n.absent, s.t('soNotHere')), Figure(n.waiting, s.t('soWaiting'), color: n.waiting > 0 ? cs.primary : null),
          ])),
          if (doors.staff) ...[
            portalHeading(context, s.t('soEveryDay')),
            PortalGrid(state: s, tiles: [
              portalTile('soRegister', Icons.fact_check_outlined, doors.openRoll),
              if (!doors.admin) portalTile('barMarking', Icons.rate_review_outlined, () => link('#my/academy/marking')),
              portalTile('gbTitlePage', Icons.table_chart_outlined, () => link('#my/academy/gradebook')),
              portalTile('barNotices', Icons.campaign_outlined, () => link('#my/school/notices')),
              if (doors.admin) portalTile('barPeople', Icons.people_outline, () => link('#my/school/people'), badge: n?.waiting ?? 0),
              portalTile('calendar', Icons.calendar_month_outlined, () => visit('calendar')),
              portalTile('soFamilies', Icons.family_restroom, () => place('families')),
              portalTile('soClubs', Icons.groups_2_outlined, () => link('#my/community/clubs')),
            ]),
            portalHeading(context, s.t('soTheYear')),
            PortalGrid(state: s, tiles: [
              portalTile('soTerms', Icons.date_range_outlined, () => place('year')),
              portalTile('soSections', Icons.groups_outlined, () => visit('sections')),
              portalTile('reportCards', Icons.description_outlined, () => place('reportcards')),
              portalTile('classes', Icons.class_outlined, () => place('classes')),
            ]),
          ] else ...[
            portalHeading(context, s.t('soSchoolWork')),
            PortalGrid(state: s, tiles: [
              portalTile('soTodo', Icons.assignment_outlined, () => link('#my/academy/assignments')),
              portalTile('soLectures', Icons.co_present_outlined, () => link('#lectures')),
              portalTile('soExams', Icons.quiz_outlined, () => link('#exams')),
              portalTile('soMarks', Icons.grading_outlined, () => link('#my/academy/grades')),
              portalTile('reportCards', Icons.description_outlined, () => link('#my/academy/reportcards')),
              portalTile('attendance', Icons.fact_check_outlined, () => link('#my/academy/attendance')),
            ]),
            portalHeading(context, s.t('soMySchoolLife')),
            PortalGrid(state: s, tiles: [
              portalTile('calendar', Icons.calendar_month_outlined, () => place('calendar')),
              portalTile('classes', Icons.class_outlined, () => link('#classes')),
              portalTile('soClubs', Icons.groups_2_outlined, () => link('#my/community/clubs')),
              if (doors.student) portalTile('soLinkFamily', Icons.family_restroom, () => showCodeFor(context, doors, s.user!.id, s.user!.fullName)),
            ]),
          ],
          if (doors.admin) ...[
            portalHeading(context, s.t('soSetUp')),
            PortalGrid(state: s, tiles: [
              portalTile('soJoin', Icons.vpn_key_outlined, () => place('join')),
              portalTile('soDetails', Icons.edit_note, () => visit('settings')),
              portalTile('soPages', Icons.article_outlined, () => place('pages')),
              portalTile('soLook', Icons.palette_outlined, () => place('site')),
            ]),
          ],
          portalHeading(context, s.t('schoolComingUp')),
          if (days.isEmpty) EmptyNote(s.t('schoolNoEvents')),
          for (final d in days.take(3)) SchoolEventCard(state: s, event: d.event),
          if (notices.isNotEmpty) ...[
            portalHeading(context, s.t('schoolNotices')),
            for (final x in notices.take(doors.staff ? 3 : 8)) _NoticeRow(doors: doors, notice: x),
          ],
        ]);
      },
    );
    return embedded ? body : Scaffold(appBar: AppBar(title: Text(s.t('soPortal'))), body: body);
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.doors, required this.notice});
  final SchoolDoors doors;
  final SchoolNotice notice;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: Icon(Icons.campaign_outlined, color: cs.primary),
        title: Text(notice.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: notice.date == null ? null : Text(shortDate(notice.date!)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(notice.body.isEmpty ? notice.title : plainWriting(notice.body)),
          if (notice.link.isNotEmpty) TextButton.icon(onPressed: () => doors.openLink(notice.link), icon: const Icon(Icons.open_in_new), label: Text(doors.state.t('soOpen'))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- forms
/// A form at the foot of the screen that stays open, with what was typed, until it has been saved.
class _Form extends StatefulWidget {
  const _Form({required this.state, required this.title, required this.fields, required this.save, this.check, this.delete});
  final AppState state;
  final String title;
  final List<Widget> Function(BuildContext, StateSetter) fields;
  final Future<void> Function() save;
  /// The key of what is still wrong, or null.
  final String? Function()? check;
  final Future<void> Function()? delete;
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() work, {bool check = true}) async {
    final wrong = check ? widget.check?.call() : null;
    if (wrong != null) return setState(() => _error = widget.state.t(wrong));
    setState(() { _busy = true; _error = null; });
    try {
      await work();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(widget.state, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
            const SizedBox(height: 14),
            for (final f in widget.fields(context, setState)) Padding(padding: const EdgeInsets.only(bottom: 12), child: f),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('form-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)))),
            FilledButton(key: const Key('form-save'), onPressed: _busy ? null : () => _run(widget.save), child: Text(s.t('soSave'))),
            if (widget.delete != null) TextButton.icon(key: const Key('form-delete'), style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                onPressed: _busy ? null : () async { if (await askFirst(context, s, title: widget.title, text: s.t('soDeleteAsk'), yes: s.t('soDelete')) && mounted) await _run(widget.delete!, check: false); },
                icon: const Icon(Icons.delete_outline), label: Text(s.t('soDelete'))),
          ]),
        ),
      ),
    );
  }
}

Future<bool> _form(BuildContext context, _Form form) async => await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => form) == true;

Widget _field(AppState s, String key, TextEditingController c, {int max = 60, int lines = 1, TextInputType? type, String? hint}) => TextField(
    key: Key('f-$key'), controller: c, maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : lines + 5, keyboardType: type ?? (lines > 1 ? TextInputType.multiline : null),
    textCapitalization: type == null ? TextCapitalization.sentences : TextCapitalization.none, decoration: InputDecoration(labelText: s.t(key), helperText: hint, helperMaxLines: 3, counterText: ''));

Widget _dayButton(BuildContext context, AppState s, String key, DateTime? day, ValueChanged<DateTime> pick, {DateTime? from}) => OutlinedButton.icon(
    key: Key('f-$key'),
    style: OutlinedButton.styleFrom(alignment: AlignmentDirectional.centerStart, minimumSize: const Size.fromHeight(48)),
    onPressed: () async {
      final today = DateTime.now(), first = from ?? DateTime(today.year - 3), start = day ?? from ?? today;
      final d = await showDatePicker(context: context, initialDate: start.isBefore(first) ? first : start, firstDate: first, lastDate: DateTime(today.year + 4));
      if (d != null) pick(d);
    },
    icon: const Icon(Icons.event_outlined), label: Text('${s.t(key)}: ${day == null ? s.t('soPickDay') : shortDate(day)}'));

// ---------------------------------------------------------------- terms
class TermsPage extends StatelessWidget {
  const TermsPage({super.key, required this.doors});
  final SchoolDoors doors;

  Future<bool> _edit(BuildContext context, Term? t) {
    final s = doors.state, name = TextEditingController(text: t?.name ?? '');
    var from = t?.from, to = t?.to, current = t?.current ?? false;
    return _form(context, _Form(
      state: s,
      title: s.t(t == null ? 'soAddTerm' : 'soTerm'),
      fields: (context, set) => [
        _field(s, 'soName', name),
        _dayButton(context, s, 'soStarts', from, (d) => set(() { from = d; if (to != null && to!.isBefore(d)) to = null; })),
        _dayButton(context, s, 'soEnds', to, (d) => set(() => to = d), from: from),
        SwitchListTile(key: const Key('f-current'), contentPadding: EdgeInsets.zero, value: current, onChanged: (v) => set(() => current = v), title: Text(s.t('soCurrentTerm')), subtitle: Text(s.t('soCurrentHint'))),
      ],
      check: () => name.text.trim().isEmpty ? 'soNeedName' : from == null || to == null ? 'soNeedDays' : null,
      save: () => doors.office.saveTerm(doors.schoolId, Term(id: t?.id ?? '', name: name.text, from: from!, to: to!, current: current)),
      delete: t == null ? null : () => doors.office.deleteTerm(t.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('soTerms'))),
      body: Loaded<List<Term>>(
        state: s,
        load: () => doors.office.terms(doors.schoolId),
        builder: (context, list, again) => ListView(padding: _pad, children: [
          if (doors.admin) _add(s, 'soAddTerm', () async { if (await _edit(context, null)) again(); }),
          if (list.isEmpty) EmptyNote(s.t('soNoTerms')),
          for (final t in list)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: Key('term-${t.id}'),
                leading: Icon(t.current ? Icons.check_circle : Icons.date_range_outlined, color: t.current ? cs.primary : cs.onSurfaceVariant),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([_span(t.from, t.to), if (t.current) s.t('soCurrentTerm')].join(' · ')),
                trailing: doors.admin ? const Icon(Icons.edit_outlined) : null,
                onTap: doors.admin ? () async { if (await _edit(context, t)) again(); } : null,
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- sections
typedef SectionData = ({List<Section> sections, List<SchoolPerson> people});

Future<SectionData> _sectionData(SchoolDoors d) async {
  final people = d.office.people(d.schoolId), sections = d.office.sections(d.schoolId);
  await Future.wait([people, sections]);
  return (sections: await sections, people: await people);
}

class SectionsPage extends StatelessWidget {
  const SectionsPage({super.key, required this.doors});
  final SchoolDoors doors;

  Future<bool> _edit(BuildContext context, Section? x, List<SchoolPerson> people) {
    final s = doors.state, name = TextEditingController(text: x?.name ?? ''), grade = TextEditingController(text: x?.grade ?? '');
    final teachers = [for (final p in people) if (const {'teacher', 'educator', 'admin'}.contains(p.role)) p];
    var teacher = teachers.any((p) => p.id == x?.teacherId) ? x!.teacherId : '', archived = x?.archived ?? false;
    return _form(context, _Form(
      state: s,
      title: s.t(x == null ? 'soAddSection' : 'soSection'),
      fields: (context, set) => [
        _field(s, 'soSectionName', name, max: 30, hint: s.t('soSectionHint')),
        _field(s, 'grade', grade, max: 20),
        DropdownButtonFormField<String>(
          key: const Key('f-homeroom'), initialValue: teacher, isExpanded: true, decoration: InputDecoration(labelText: s.t('soHomeroom')),
          items: [DropdownMenuItem(value: '', child: Text(s.t('soNobody'))), for (final p in teachers) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => set(() => teacher = v ?? ''),
        ),
        if (x != null) SwitchListTile(contentPadding: EdgeInsets.zero, value: archived, onChanged: (v) => set(() => archived = v), title: Text(s.t('soArchived')), subtitle: Text(s.t('soArchivedHint'))),
      ],
      check: () => name.text.trim().isEmpty ? 'soNeedName' : null,
      save: () => doors.office.saveSection(doors.schoolId, Section(id: x?.id ?? '', name: name.text, grade: grade.text, teacherId: teacher, archived: archived, members: x?.members ?? const {})),
      delete: x == null ? null : () => doors.office.deleteSection(x.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('soSections'))),
      body: Loaded<SectionData>(
        state: s,
        load: () => _sectionData(doors),
        builder: (context, d, again) {
          final names = {for (final p in d.people) p.id: p.name};
          final placed = {for (final x in d.sections) ...x.members}, without = d.people.where((p) => p.role == 'student' && !placed.contains(p.id)).length;
          return ListView(padding: _pad, children: [
            if (doors.admin) _add(s, 'soAddSection', () async { if (await _edit(context, null, d.people)) again(); }),
            if (without > 0 && d.sections.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: InfoBox(title: s.t('soWithout').replaceAll('{n}', '$without'), icon: Icons.info_outline, child: Text(s.t('soWithoutHint')))),
            if (d.sections.isEmpty) EmptyNote(s.t('soNoSections')),
            for (final x in d.sections)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: Key('section-${x.id}'),
                  contentPadding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
                  leading: Icon(Icons.groups_outlined, color: x.archived ? cs.onSurfaceVariant : cs.primary),
                  title: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([
                    s.t('soStudentsN').replaceAll('{n}', '${x.members.length}'),
                    ?names[x.teacherId],
                    if (x.archived) s.t('soArchived'),
                  ].join(' · ')),
                  trailing: doors.admin ? IconButton(key: Key('edit-section-${x.id}'), tooltip: s.t('soEdit'), icon: const Icon(Icons.edit_outlined), onPressed: () async { if (await _edit(context, x, d.people)) again(); }) : null,
                  onTap: () async {
                    final changed = await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => SectionStudentsPage(doors: doors, section: x, data: d)));
                    if (changed == true) again();
                  },
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// Who is in a section. An admin ticks the students who belong here; ticking someone from another section moves them.
class SectionStudentsPage extends StatefulWidget {
  const SectionStudentsPage({super.key, required this.doors, required this.section, required this.data});
  final SchoolDoors doors;
  final Section section;
  final SectionData data;
  @override
  State<SectionStudentsPage> createState() => _SectionStudentsPageState();
}

class _SectionStudentsPageState extends State<SectionStudentsPage> {
  late final _in = {...widget.section.members};
  late final Map<String, String> _where = {for (final x in widget.data.sections) if (x.id != widget.section.id) for (final u in x.members) u: x.name};
  late bool _all = widget.section.members.isEmpty;
  String _q = '';
  bool _busy = false;
  AppState get s => widget.doors.state;
  Set<String> get _was => widget.section.members;
  bool get _changed => _in.length != _was.length || !_in.containsAll(_was);

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.doors.office.moveStudents(widget.section.id, into: _in.difference(_was), out: _was.difference(_in));
      if (!mounted) return;
      toast(context, s.t('soSaved'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) { setState(() => _busy = false); toast(context, failText(s, e)); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.doors.admin, q = _q.trim().toLowerCase(), cs = Theme.of(context).colorScheme;
    final list = [
      for (final p in widget.data.people)
        if (p.role == 'student' && (_was.contains(p.id) || _in.contains(p.id) || (admin && _all)) && (q.isEmpty || '${p.name} ${p.username}'.toLowerCase().contains(q))) p,
    ];
    return PopScope(
      canPop: !_changed || _busy,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (await askFirst(context, s, title: widget.section.name, text: s.t('soLeaveUnsaved'), yes: s.t('soLeave'))) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.section.name)),
        bottomNavigationBar: admin && _changed ? SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(key: const Key('section-save'), onPressed: _busy ? null : _save, child: Text('${s.t('soSave')} (${_in.length})')))) : null,
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: TextField(key: const Key('section-search'), onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('soFindStudent'), isDense: true))),
          if (admin) SwitchListTile(key: const Key('section-all'), value: _all, onChanged: (v) => setState(() => _all = v), title: Text(s.t('soEveryStudent')), subtitle: Text(s.t('soEveryStudentHint'))),
          Expanded(
            child: list.isEmpty ? ListView(padding: _pad, children: [EmptyNote(s.t('soNoStudents'))]) : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final p = list[i], other = _where[p.id], sub = [if (p.username.isNotEmpty) '@${p.username}', if (p.grade.isNotEmpty) '${s.t('grade')} ${p.grade}', if (other != null && !_in.contains(p.id)) s.t('soNowIn').replaceAll('{x}', other)].join(' · ');
                if (!admin) return ListTile(leading: Icon(Icons.person_outline, color: cs.primary), title: Text(p.name), subtitle: sub.isEmpty ? null : Text(sub));
                return CheckboxListTile(key: Key('in-${p.id}'), value: _in.contains(p.id), title: Text(p.name), subtitle: sub.isEmpty ? null : Text(sub),
                    onChanged: _busy ? null : (v) => setState(() => v == true ? _in.add(p.id) : _in.remove(p.id)));
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- calendar
class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key, required this.doors, this.now});
  final SchoolDoors doors;
  final DateTime? now;

  Future<bool> _edit(BuildContext context, CalendarDay? d) {
    final s = doors.state, e = d?.event, title = TextEditingController(text: e?.title ?? ''), details = TextEditingController(text: e?.details ?? '');
    var kind = eventKinds.contains(e?.kind) ? e!.kind : 'event', from = e?.startsOn, to = e?.endsOn, public = d?.public ?? true;
    return _form(context, _Form(
      state: s,
      title: s.t(d == null ? 'soAddDay' : 'soDay'),
      fields: (context, set) => [
        _field(s, 'soTitle', title, max: 120),
        Wrap(spacing: 8, runSpacing: 4, children: [for (final k in eventKinds) ChoiceChip(key: Key('kind-$k'), label: Text(s.t('kind_$k')), selected: kind == k, onSelected: (_) => set(() => kind = k))]),
        _dayButton(context, s, 'soFirstDay', from, (x) => set(() { from = x; if (to != null && to!.isBefore(x)) to = null; })),
        _dayButton(context, s, 'soLastDay', to, (x) => set(() => to = x), from: from),
        _field(s, 'soMore', details, max: 500, lines: 2),
        SwitchListTile(key: const Key('f-public'), contentPadding: EdgeInsets.zero, value: public, onChanged: (v) => set(() => public = v), title: Text(s.t('soShowAll')), subtitle: Text(s.t('soShowAllHint'))),
      ],
      check: () => title.text.trim().isEmpty ? 'soNeedName' : from == null ? 'soNeedDay' : null,
      save: () => doors.office.saveDay(doors.schoolId, CalendarDay(SchoolEvent(id: e?.id ?? '', title: title.text, kind: kind, startsOn: from!, endsOn: to, details: details.text), public: public)),
      delete: e == null ? null : () => doors.office.deleteDay(e.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, at = now ?? DateTime.now(), tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('calendar'))),
      body: Loaded<List<CalendarDay>>(
        state: s,
        load: () => doors.office.calendar(doors.schoolId),
        builder: (context, all, again) {
          final next = [for (final d in all) if (!d.past(at)) d], before = [for (final d in all.reversed) if (d.past(at)) d];
          Widget row(CalendarDay d) {
            final card = SchoolEventCard(state: s, event: d.event);
            if (!doors.admin) return card;
            return Semantics(button: true, child: InkWell(key: Key('day-${d.event.id}'), borderRadius: BorderRadius.circular(12), onTap: () async { if (await _edit(context, d)) again(); },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [card, if (!d.public) Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 10), child: SmallChip(s.t('soOnlySchool'), icon: Icons.lock_outline))])));
          }
          return ListView(padding: _pad, children: [
            if (doors.admin) _add(s, 'soAddDay', () async { if (await _edit(context, null)) again(); }),
            if (next.isEmpty) EmptyNote(s.t('schoolNoEvents')),
            for (final d in next) row(d),
            if (before.isNotEmpty) ExpansionTile(shape: const Border(), tilePadding: const EdgeInsets.symmetric(horizontal: 4), title: Text(s.t('soBefore'), style: tt.titleMedium), children: [for (final d in before) row(d)]),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- report cards
typedef _CardData = ({List<Term> terms, List<Section> sections});

/// The report cards of a section in a term: read them, write the comments, and (school admins) publish them to students and parents.
class CardsPage extends StatefulWidget {
  const CardsPage({super.key, required this.doors, this.now});
  final SchoolDoors doors;
  final DateTime? now;
  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  String? _term, _section;
  Future<Map<String, CardDraft>>? _cards;
  bool _busy = false;
  AppState get s => widget.doors.state;
  SchoolOffice get _o => widget.doors.office;

  Future<_CardData> _load() async {
    final terms = _o.terms(widget.doors.schoolId), sections = _o.sections(widget.doors.schoolId);
    await Future.wait([terms, sections]);
    final d = (terms: await terms, sections: [for (final x in await sections) if (!x.archived) x]);
    final me = s.user?.id;
    if (!d.terms.any((t) => t.id == _term)) _term = Term.pick(d.terms, widget.now ?? DateTime.now())?.id;
    if (!d.sections.any((x) => x.id == _section)) _section = (d.sections.where((x) => x.teacherId == me).firstOrNull ?? d.sections.firstOrNull)?.id;
    _read(d);
    return d;
  }

  void _read(_CardData d) {
    final x = d.sections.where((x) => x.id == _section).firstOrNull;
    _cards = _term == null || x == null ? null : _o.cards(_term!, x);
    _cards?.ignore(); // the page shows the failure itself
  }

  Future<void> _publish(_CardData d, bool on, int n) async {
    final section = d.sections.firstWhere((x) => x.id == _section), term = d.terms.firstWhere((t) => t.id == _term);
    if (!await askFirst(context, s, title: '${section.name}, ${term.name}', text: s.t(on ? 'soPublishAsk' : 'soUnpublishAsk').replaceAll('{n}', '$n'), yes: s.t(on ? 'soPublish' : 'soUnpublish')) || !mounted) return;
    setState(() => _busy = true);
    await _do(context, s, () => _o.publish(term.id, section.id, on), done: on ? 'soPublished' : 'soUnpublished');
    if (mounted) setState(() { _busy = false; _read(d); });
  }

  Future<void> _comment(_CardData d, String user, CardDraft c) async {
    final admin = widget.doors.admin, home = TextEditingController(text: c.data.homeroom), head = TextEditingController(text: c.data.principal);
    final saved = await _form(context, _Form(
      state: s, title: c.data.student,
      fields: (_, _) => [
        _field(s, 'soHomeComment', home, max: 1000, lines: 3),
        if (admin) _field(s, 'soHeadComment', head, max: 1000, lines: 2),
      ],
      save: () => _o.comment(widget.doors.schoolId, _term!, user, homeroom: home.text, principal: admin ? head.text : null),
    ));
    if (saved && mounted) setState(() => _read(d));
  }

  void _open(CardDraft c) => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true,
      builder: (_) => ReportSheet(state: s, term: ReportTerm(termId: _term!, name: c.data.term), load: () async => c.data));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget pick(String key, String? value, List<(String, String)> of, _CardData d, void Function(String) set) => DropdownButtonFormField<String>(
        key: Key('pick-$key'), initialValue: value, isExpanded: true, decoration: InputDecoration(labelText: s.t(key), isDense: true),
        items: [for (final (id, name) in of) DropdownMenuItem(value: id, child: Text(name, overflow: TextOverflow.ellipsis))],
        onChanged: (v) { if (v != null) setState(() { set(v); _read(d); }); });
    return Scaffold(
      appBar: AppBar(title: Text(s.t('reportCards'))),
      body: Loaded<_CardData>(
        state: s,
        load: _load,
        builder: (context, d, again) {
          if (d.terms.isEmpty || d.sections.isEmpty) {
            return ListView(padding: _pad, children: [
              EmptyNote(s.t(d.terms.isEmpty ? 'soNoTerms' : 'soNoSections')),
              if (widget.doors.admin) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(
                  onPressed: () async { await widget.doors.go(context, d.terms.isEmpty ? 'year' : 'sections'); if (mounted) again(); }, child: Text(s.t(d.terms.isEmpty ? 'soAddTerm' : 'soAddSection')))),
            ]);
          }
          return ListView(padding: _pad, children: [
            Row(children: [
              Expanded(child: pick('soTerm', _term, [for (final t in d.terms) (t.id, t.name)], d, (v) => _term = v)),
              const SizedBox(width: 12),
              Expanded(child: pick('soSection', _section, [for (final x in d.sections) (x.id, x.name)], d, (v) => _section = v)),
            ]),
            const SizedBox(height: 16),
            FutureBuilder<Map<String, CardDraft>>(
              future: _cards,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Loading(rows: 3);
                if (snap.hasError) return LoadError(text: failText(s, snap.error!), again: s.t('retry'), onRetry: () => setState(() => _read(d)));
                final cards = (snap.data ?? const {}).entries.toList()..sort((a, b) => a.value.data.student.compareTo(b.value.data.student));
                if (cards.isEmpty) return EmptyNote(s.t('soNoStudents'));
                final out = cards.where((c) => c.value.published).length;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.t('soPublishedOf').replaceAll('{n}', '$out').replaceAll('{m}', '${cards.length}'), key: const Key('cards-out'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  for (final c in cards)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        key: Key('card-${c.key}'),
                        contentPadding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
                        leading: Icon(c.value.published ? Icons.check_circle : Icons.description_outlined, color: c.value.published ? cs.primary : cs.onSurfaceVariant),
                        title: Text(c.value.data.student, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          c.value.data.average == null ? s.t('notMarkedYet') : '${s.t('reportAverage')} ${c.value.data.average}%',
                          s.t(c.value.published ? 'published' : 'soNotPublished'),
                          if (c.value.data.homeroom.isEmpty) s.t('soNoComment'),
                        ].join(' · ')),
                        trailing: IconButton(key: Key('comment-${c.key}'), tooltip: s.t('soWriteComment'), icon: const Icon(Icons.edit_note), onPressed: () => _comment(d, c.key, c.value)),
                        onTap: () => _open(c.value),
                      ),
                    ),
                  if (widget.doors.admin) ...[
                    const SizedBox(height: 8),
                    if (out < cards.length) FilledButton.icon(key: const Key('publish'), onPressed: _busy ? null : () => _publish(d, true, cards.length), icon: const Icon(Icons.send_outlined), label: Text(s.t('soPublish'))),
                    if (out > 0) TextButton(key: const Key('unpublish'), onPressed: _busy ? null : () => _publish(d, false, out), child: Text(s.t('soUnpublish'))),
                  ] else Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('soAdminsPublish'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                ]);
              },
            ),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- family codes
/// A one-time code for a parent, with ways to pass it on.
Future<void> showFamilyCode(BuildContext context, SchoolDoors doors, String studentId, String name) async {
  final s = doors.state;
  String code;
  try {
    code = await doors.office.familyCode(studentId);
  } catch (e) {
    if (context.mounted) toast(context, failText(s, e));
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, useSafeArea: true, builder: (sheet) {
    final tt = Theme.of(sheet).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(icon: Icons.family_restroom, title: s.t('soFamilyCode'), subtitle: name),
          const SizedBox(height: 16),
          SelectableText(code, key: const Key('family-code'), textAlign: TextAlign.center, style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 3)),
          const SizedBox(height: 12),
          Text(s.t('soFamilyHow')),
          const SizedBox(height: 16),
          Builder(builder: (btn) => FilledButton.icon(
                key: const Key('family-share'),
                onPressed: () async {
                  // an iPad opens its share sheet beside the button, so it has to know where that is
                  final box = btn.findRenderObject();
                  final origin = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
                  try {
                    await s.sharer.share(s.t('soFamilyShare').replaceAll('{name}', name).replaceAll('{code}', code), subject: s.t('soFamilyCode'), origin: origin);
                  } catch (_) {
                    if (context.mounted) toast(context, s.t('shareFailed'));
                  }
                },
                icon: const Icon(Icons.share_outlined),
                label: Text(s.t('soShare')),
              )),
          TextButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: code)); if (sheet.mounted) Navigator.pop(sheet); if (context.mounted) toast(context, s.t('copied')); }, icon: const Icon(Icons.copy), label: Text(s.t('copyCode'))),
        ]),
      ),
    );
  });
}

/// Asks first, since a new code ends the one before.
Future<void> showCodeFor(BuildContext context, SchoolDoors doors, String studentId, String name) async {
  final s = doors.state;
  if (await askFirst(context, s, title: name, text: s.t('soNewCodeAsk'), yes: s.t('soMakeCode')) && context.mounted) await showFamilyCode(context, doors, studentId, name);
}

class FamilyCodesPage extends StatefulWidget {
  const FamilyCodesPage({super.key, required this.doors});
  final SchoolDoors doors;
  @override
  State<FamilyCodesPage> createState() => _FamilyCodesPageState();
}

class _FamilyCodesPageState extends State<FamilyCodesPage> {
  String _q = '', _section = '';
  bool _busy = false;

  Future<void> _code(SchoolPerson p) async {
    setState(() => _busy = true);
    await showCodeFor(context, widget.doors, p.id, p.name);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.doors.state, q = _q.trim().toLowerCase();
    return Scaffold(
      appBar: AppBar(title: Text(s.t('soFamilies'))),
      body: Loaded<SectionData>(
        state: s,
        load: () => _sectionData(widget.doors),
        builder: (context, d, again) {
          final only = d.sections.where((x) => x.id == _section).firstOrNull;
          final list = [for (final p in d.people) if (p.role == 'student' && (only == null || only.members.contains(p.id)) && (q.isEmpty || '${p.name} ${p.username}'.toLowerCase().contains(q))) p];
          final head = <Widget>[
            Text(s.t('soFamiliesHint')),
            const SizedBox(height: 12),
            TextField(key: const Key('family-search'), onChanged: (v) => setState(() => _q = v), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('soFindStudent'), isDense: true)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [for (final x in d.sections) if (!x.archived) FilterChip(label: Text(x.name), selected: _section == x.id, onSelected: (on) => setState(() => _section = on ? x.id : ''))]),
            const SizedBox(height: 8),
            if (list.isEmpty) EmptyNote(s.t('soNoStudents')),
          ];
          return ListView.builder(
            padding: _pad,
            itemCount: head.length + list.length,
            itemBuilder: (context, i) {
              if (i < head.length) return head[i];
              final p = list[i - head.length];
              return ListTile(key: Key('family-${p.id}'), contentPadding: EdgeInsets.zero, enabled: !_busy, title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text([if (p.username.isNotEmpty) '@${p.username}', if (p.grade.isNotEmpty) '${s.t('grade')} ${p.grade}'].join(' · ')), trailing: const Icon(Icons.key_outlined), onTap: () => _code(p));
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- classes, joining
class ClassesPage extends StatelessWidget {
  const ClassesPage({super.key, required this.doors});
  final SchoolDoors doors;
  @override
  Widget build(BuildContext context) {
    final s = doors.state;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('classes'))),
      body: Loaded<List<SchoolClass>>(
        state: s,
        load: () => doors.office.classes(doors.schoolId),
        builder: (context, list, _) => ListView(padding: _pad, children: [
          Text(s.t('soClassesHint')),
          const SizedBox(height: 12),
          if (list.isEmpty) EmptyNote(s.t('soNoClasses')),
          for (final c in list)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: Key('class-${c.id}'),
                onTap: c.id.isEmpty ? null : () => doors.openLink('#class-${c.id}'),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([if (c.teacher.isNotEmpty) c.teacher, if (c.code.isNotEmpty) '${s.t('soCode')} ${c.code}', if (c.archived) s.t('soArchived')].join(' · ')),
                trailing: c.code.isEmpty ? null : IconButton(tooltip: s.t('copyCode'), icon: const Icon(Icons.copy), onPressed: () async { await Clipboard.setData(ClipboardData(text: c.code)); if (context.mounted) toast(context, s.t('copied')); }),
              ),
            ),
        ]),
      ),
    );
  }
}

class JoinPage extends StatelessWidget {
  const JoinPage({super.key, required this.doors});
  final SchoolDoors doors;
  @override
  Widget build(BuildContext context) {
    final s = doors.state, tt = Theme.of(context).textTheme, o = doors.office, id = doors.schoolId;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('soJoin'))),
      body: Loaded<(School?, String?)>(
        state: s,
        load: () async => (await o.school(id), await o.teacherCode(id)),
        builder: (context, got, again) {
          final (school, code) = got;
          return ListView(padding: _pad, children: [
            InfoBox(title: s.t('teachStudents'), icon: Icons.school_outlined, child: Text(s.t('soJoinStudents'))),
            const SizedBox(height: 12),
            InfoBox(title: s.t('peopleTeachers'), icon: Icons.co_present_outlined, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('teacherCodeHint')),
              const SizedBox(height: 10),
              SelectableText(code ?? '—', key: const Key('teacher-code'), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
              Wrap(spacing: 8, children: [
                if (code != null) TextButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: code)); if (context.mounted) toast(context, s.t('copied')); }, icon: const Icon(Icons.copy), label: Text(s.t('copyCode'))),
                TextButton.icon(key: const Key('new-teacher-code'), onPressed: () async {
                  if (await askFirst(context, s, title: s.t('soNewCode'), text: s.t('soNewTeacherCodeAsk'), yes: s.t('soNewCode')) && context.mounted) await _do(context, s, () => o.newTeacherCode(id), again: again);
                }, icon: const Icon(Icons.refresh), label: Text(s.t('soNewCode'))),
              ]),
            ])),
            if (school != null) SwitchListTile(key: const Key('let-ask'), contentPadding: const EdgeInsets.symmetric(vertical: 8), value: school.teacherRequests, title: Text(s.t('soLetAsk')), subtitle: Text(s.t('soLetAskHint')),
                onChanged: (v) => _do(context, s, () => o.letTeachersAsk(id, v), again: again)),
            const SizedBox(height: 12),
            InfoBox(title: s.t('soParents'), icon: Icons.family_restroom, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('soFamiliesHint')),
              TextButton(onPressed: () => doors.go(context, 'families'), child: Text(s.t('soFamilies'))),
            ])),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- what the school's page says
class SchoolDetailsPage extends StatelessWidget {
  const SchoolDetailsPage({super.key, required this.doors});
  final SchoolDoors doors;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(doors.state.t('soDetails'))),
        body: Loaded<School?>(
          state: doors.state,
          load: () => doors.office.school(doors.schoolId),
          builder: (context, school, _) => school == null ? ListView(padding: _pad, children: [EmptyNote(doors.state.t('scGone'))]) : _DetailsForm(doors: doors, school: school),
        ),
      );
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.doors, required this.school});
  final SchoolDoors doors;
  final School school;
  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late final Map<String, TextEditingController> _c = {
    for (final (k, v) in [('soSchoolName', widget.school.name), ('soNameAm', widget.school.nameAm), ('soTagline', widget.school.tagline), ('soAbout', widget.school.about), ('soCity', widget.school.city), ('soRegion', widget.school.region),
        ('soPhone', widget.school.phone), ('soEmail', widget.school.email), ('soAddress', widget.school.address), ('soWebsite', widget.school.website)]) k: TextEditingController(text: v),
  };
  bool _busy = false;
  String? _error;
  AppState get s => widget.doors.state;
  String _v(String k) => _c[k]!.text.trim();

  @override
  void dispose() {
    for (final c in _c.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    final site = _v('soWebsite'), wrong = _v('soSchoolName').isEmpty ? 'soNeedName' : site.isNotEmpty && !site.startsWith('https://') ? 'noticeBadLink' : null;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    setState(() { _busy = true; _error = null; });
    final x = widget.school;
    try {
      await widget.doors.office.saveDetails(School(id: x.id, slug: x.slug, name: _v('soSchoolName'), nameAm: _v('soNameAm'), tagline: _v('soTagline'), about: _v('soAbout'), city: _v('soCity'), region: _v('soRegion'),
          phone: _v('soPhone'), email: _v('soEmail'), address: _v('soAddress'), website: site, color: x.color, teacherRequests: x.teacherRequests, demo: x.demo, logo: x.logo, cover: x.cover, look: x.look, hides: x.hides, listed: x.listed));
      if (mounted) toast(context, s.t('soSaved'));
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    Widget f(String k, {int max = 120, int lines = 1, TextInputType? type}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: _field(s, k, _c[k]!, max: max, lines: lines, type: type));
    return ListView(padding: _pad, children: [
      Text(s.t('soDetailsHint')),
      const SizedBox(height: 14),
      f('soSchoolName'), f('soNameAm'), f('soTagline', max: 160), f('soAbout', max: 4000, lines: 3), f('soCity', max: 60), f('soRegion', max: 60),
      f('soPhone', max: 40, type: TextInputType.phone), f('soEmail', type: TextInputType.emailAddress), f('soAddress', max: 200), f('soWebsite', max: 200, type: TextInputType.url),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
      FilledButton(key: const Key('details-save'), onPressed: _busy ? null : _save, child: Text(s.t('soSave'))),
    ]);
  }
}

/// How the school's page looks: its colour, its two pictures, and what visitors find on it.
class SchoolLookPage extends StatelessWidget {
  const SchoolLookPage({super.key, required this.doors});
  final SchoolDoors doors;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(doors.state.t('soLook'))),
        body: Loaded<School?>(
          state: doors.state,
          load: () => doors.office.school(doors.schoolId),
          builder: (context, school, _) => school == null ? ListView(padding: _pad, children: [EmptyNote(doors.state.t('scGone'))]) : _LookForm(doors: doors, school: school),
        ),
      );
}

/// Calm colours that keep white letters readable; a school's own other colour stays as one more choice.
const schoolColours = [0xFF1D3FA6, 0xFF14532D, 0xFF0F766E, 0xFF7A3B10, 0xFF8A1C2B, 0xFF4A3A8C, 0xFF334155, 0xFF0B5C8A];

class _LookForm extends StatefulWidget {
  const _LookForm({required this.doors, required this.school});
  final SchoolDoors doors;
  final School school;
  @override
  State<_LookForm> createState() => _LookFormState();
}

class _LookFormState extends State<_LookForm> {
  late int _color = widget.school.color;
  late String _logo = widget.school.logo, _cover = widget.school.cover;
  late final Set<String> _hides = {...widget.school.hides};
  late bool _listed = widget.school.listed;
  late SchoolLook _look = widget.school.look;
  bool _busy = false;
  String? _error;
  AppState get s => widget.doors.state;
  School get _now {
    final x = widget.school;
    return School(id: x.id, slug: x.slug, name: x.name, nameAm: x.nameAm, city: x.city, region: x.region, about: x.about, tagline: x.tagline, phone: x.phone, email: x.email, address: x.address, website: x.website,
        teacherRequests: x.teacherRequests, demo: x.demo, color: _color, logo: _logo, cover: _cover, hides: _hides, listed: _listed, look: _look);
  }

  Future<void> _pick(bool logo) async {
    try {
      final p = await (logo ? pickCover(width: 320, height: 320) : pickCover(width: 1400, height: 900));
      if (p == null || !mounted) return;
      final url = pictureUrl(p);
      setState(() {
        if (url.length > (logo ? School.maxLogo : School.maxCover)) { _error = s.t('exCoverBig'); return; }
        _error = null;
        logo ? _logo = url : _cover = url;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.t('exCoverFail'));
    }
  }

  Future<void> _save() async {
    setState(() { _busy = true; _error = null; });
    try {
      await widget.doors.office.saveLook(_now);
      s.useSchool(_now);
      if (mounted) toast(context, s.t('soSaved'));
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget label(String k) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Text(s.t(k), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)));
    Widget picture(String key, bool logo, String now, VoidCallback off) => Wrap(spacing: 8, children: [
          OutlinedButton.icon(key: Key('look-$key'), onPressed: _busy ? null : () => _pick(logo), icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(s.t(now.isEmpty ? 'exCover' : 'exCoverChange'))),
          if (now.isNotEmpty) TextButton(key: Key('look-no$key'), onPressed: _busy ? null : () => setState(off), child: Text(s.t('exCoverOff'))),
        ]);
    return SingleChildScrollView(
      padding: _pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SchoolBand(state: s, school: _now),
        label('soColour'),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, c) in {...schoolColours, widget.school.color}.indexed)
            Semantics(
              button: true, selected: _color == c, label: '${s.t('soColour')} ${i + 1}', excludeSemantics: true, onTap: _busy ? null : () => setState(() => _color = c),
              child: InkWell(
                key: Key('look-colour-$i'), customBorder: const CircleBorder(), onTap: _busy ? null : () => setState(() => _color = c),
                child: Container(width: 48, height: 48, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: _color == c ? cs.onSurface : cs.outlineVariant, width: _color == c ? 3 : 1)),
                    child: _color == c ? const Icon(Icons.check, color: Colors.white) : null),
              ),
            ),
        ]),
        label('soLogo'),
        picture('logo', true, _logo, () => _logo = ''),
        label('soCover'),
        picture('cover', false, _cover, () => _cover = ''),
        label('soShows'),
        for (final p in School.parts)
          SwitchListTile(key: Key('look-$p'), contentPadding: EdgeInsets.zero, value: !_hides.contains(p), onChanged: _busy ? null : (on) => setState(() => on ? _hides.remove(p) : _hides.add(p)), title: Text(s.t('soShow_$p'))),
        SwitchListTile(key: const Key('look-listed'), contentPadding: EdgeInsets.zero, value: _listed, onChanged: _busy ? null : (on) => setState(() => _listed = on), title: Text(s.t('soListed')), subtitle: Text(s.t('soListedOff'))),
        SwitchListTile(key: const Key('look-on'), contentPadding: EdgeInsets.zero, value: _look.on, onChanged: _busy ? null : (on) => setState(() => _look = _look.copyWith(on: on)), title: Text(s.t('lkUse')), subtitle: Text(s.t('lkUseText'))),
        if (_look.on) ...[
          label('lkLook'),
          LookPicker(state: s, value: _look.skin, first: s.t('lkSite'), onPick: (v) { if (!_busy) setState(() => _look = _look.copyWith(skin: v)); }),
          label('lkCorners'),
          CornerChoice(state: s, value: _look.corners, onPick: (v) { if (!_busy) setState(() => _look = _look.copyWith(corners: v)); }),
          label('lkWhat'),
          Text(s.t('lkWhatText'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          for (final (id, k) in const [('studio', 'labs'), ('academy', 'learn'), ('tutors', 'tutors'), ('challenges', 'compete'), ('explore', 'explore')])
            SwitchListTile(key: Key('look-use-$id'), contentPadding: EdgeInsets.zero, value: !_look.hide.contains(id), title: Text(s.t(k)),
                onChanged: _busy ? null : (on) => setState(() => _look = _look.copyWith(hide: on ? ({..._look.hide}..remove(id)) : {..._look.hide, id}))),
        ],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('look-error'), style: TextStyle(color: cs.error)))),
        const SizedBox(height: 14),
        FilledButton(key: const Key('look-save'), onPressed: _busy ? null : _save, child: Text(s.t('soSave'))),
      ]),
    );
  }
}

/// The pages of the school's site (Admissions, Clubs ...): their words, and whether visitors see them.
class SitePagesPage extends StatelessWidget {
  const SitePagesPage({super.key, required this.doors});
  final SchoolDoors doors;

  Future<bool> _edit(BuildContext context, SitePageText? p, List<SitePageText> all) {
    final s = doors.state, title = TextEditingController(text: p?.title ?? ''), body = TextEditingController(text: p?.body ?? '');
    var shown = p?.published ?? true;
    return _form(context, _Form(
      state: s,
      title: s.t(p == null ? 'soAddPage' : 'soPage'),
      fields: (context, set) => [
        _field(s, 'soTitle', title, max: 80),
        _field(s, 'soWords', body, max: 20000, lines: 6, hint: s.t('soWordsHint')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: shown, onChanged: (v) => set(() => shown = v), title: Text(s.t('soVisitors'))),
      ],
      check: () => title.text.trim().isEmpty ? 'soNeedName' : null,
      save: () => doors.office.savePage(doors.schoolId, SitePageText(id: p?.id ?? '', slug: p?.slug ?? pageSlug(title.text, all.map((x) => x.slug)), title: title.text, body: body.text, published: shown, position: p?.position ?? all.length)),
      delete: p == null ? null : () => doors.office.deletePage(p.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = doors.state, cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('soPages'))),
      body: Loaded<List<SitePageText>>(
        state: s,
        load: () => doors.office.pages(doors.schoolId),
        builder: (context, list, again) => ListView(padding: _pad, children: [
          _add(s, 'soAddPage', () async { if (await _edit(context, null, list)) again(); }),
          if (list.isEmpty) EmptyNote(s.t('soNoPages')),
          for (final p in list)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ListTile(key: Key('page-${p.id}'), leading: Icon(p.published ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.published ? cs.primary : cs.onSurfaceVariant),
                  title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(s.t(p.published ? 'soVisitors' : 'soHidden')), trailing: const Icon(Icons.edit_outlined),
                  onTap: () async { if (await _edit(context, p, list)) again(); }),
            ),
        ]),
      ),
    );
  }
}
