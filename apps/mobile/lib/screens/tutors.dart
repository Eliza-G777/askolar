import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../share.dart';
import '../state.dart';
import '../tutor_calls.dart';
import 'parts.dart' show failText, toast;
import 'sessions.dart';
import 'tutor_calls.dart';

/// Which source applies: the person's own when connected, labelled samples when not.
TutorSource tutorSourceFor(TutorSource live, TutorSource demo) => AppConfig.live ? live : demo;

/// A subject's name in the person's language (an id the list does not know is shown as it is).
String subjectLabel(AppState s, String id) => tutorSubjectIds.contains(id) ? s.t('ts_$id') : id;

String _day(DateTime? d) {
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

const _gold = Color(0xFFE3A72F), _goldInk = Color(0xFF9A6A07), _clay = Color(0xFFB5452F), _green = Color(0xFF1F8A5B);

/// Askers are students and parents: the people the database lets ask for sessions.
bool canAsk(Profile? u) => u != null && (u.role == 'student' || u.role == 'parent');

/// Find a tutor: the checked tutors, a family's requests, and (for a parent) what waits for a yes.
class TutorsTab extends StatefulWidget {
  const TutorsTab({super.key, required this.state, required this.source, required this.onSignIn, required this.openSite, this.changed, this.onWaiting, this.onCourses, this.onPlaces});
  /// The app's own list of tutor courses (of one tutor, when named), and the person's places in them.
  final void Function(String? tutor)? onCourses;
  final VoidCallback? onPlaces;
  final AppState state;
  final TutorSource source;
  final VoidCallback onSignIn;
  final void Function(String route, String title) openSite;

  /// Counts up when the requests may have changed somewhere else (a page opened from a notification).
  final ValueListenable<int>? changed;

  /// A parent: how many of the children's requests wait for their yes (the number on the bar).
  final void Function(int)? onWaiting;
  @override
  State<TutorsTab> createState() => _TutorsTabState();
}

class _TutorsTabState extends State<TutorsTab> {
  List<Tutor> _all = const [];
  List<TutorRequest> _mine = const [], _kids = const [];
  TutorSession? _next;
  /// Requests to all tutors; null until read, or when the database does not have them yet.
  List<TutorCall>? _calls;
  bool _loading = true, _failed = false;
  String _subject = '', _mode = '', _asked = '';
  final _search = TextEditingController();

  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    widget.changed?.addListener(_again);
    _load();
  }

  void _again() {
    final who = _s.user;
    if (canAsk(who)) _loadRequests(who!);
  }

  @override
  void didUpdateWidget(TutorsTab old) {
    super.didUpdateWidget(old);
    // someone else signed in (or out): their own requests, never the last person's
    if (_asked != (_s.user?.id ?? '')) _load();
  }

  @override
  void dispose() {
    widget.changed?.removeListener(_again);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final who = _s.user;
    _asked = who?.id ?? '';
    setState(() { _loading = _all.isEmpty; _failed = false; _mine = const []; _kids = const []; _next = null; _calls = null; });
    try {
      final all = await widget.source.directory();
      if (!mounted) return;
      setState(() { _all = all; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _failed = true; _loading = false; });
      return;
    }
    if (canAsk(who)) await _loadRequests(who!);
  }

  Future<void> _loadRequests(Profile who) async {
    try {
      final mine = await widget.source.mine(who), kids = await widget.source.children(who);
      final calls = await callsOf(() => widget.source.calls.mine(who));
      if (mounted && _s.user?.id == who.id) {
        setState(() { _mine = mine; _kids = kids; _calls = calls; });
        if (who.role == 'parent') widget.onWaiting?.call(_waiting);
      }
    } catch (_) {
      // the list of tutors still shows; the requests page says what went wrong when opened
    }
    try {
      final now = DateTime.now();
      final next = (await widget.source.sessions(who))?.where((x) => !x.asTutor && x.coming(now)).firstOrNull;
      if (mounted && _s.user?.id == who.id) setState(() => _next = next);
    } catch (_) {
      // no card for it
    }
  }

  /// A parent: everything that waits for their yes.
  int get _waiting => _kids.where((r) => r.waitingParent).length + (_calls ?? const []).where((c) => !c.mine && c.waitingParent).length;

  Future<void> _askAll() async {
    if (await askAllTutors(context, _s, widget.source) && mounted) await _openRequests();
  }

  Future<void> _openRequests() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RequestsPage(state: _s, source: widget.source, openSite: widget.openSite)));
    final who = _s.user;
    if (mounted && canAsk(who)) await _loadRequests(who!);
  }

  Future<void> _openTutor(String username) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TutorPage(state: _s, source: widget.source, username: username, onSignIn: widget.onSignIn, openSite: widget.openSite, onCourses: widget.onCourses)));
    final who = _s.user;
    if (mounted && canAsk(who)) await _loadRequests(who!);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, cs = Theme.of(context).colorScheme;
    final waiting = _waiting;
    final subjects = [for (final id in tutorSubjectIds) if (_all.any((t) => t.subjects.contains(id))) id];
    final shown = _all.where((t) => t.matches(_search.text.trim(), _subject, _mode)).toList()
      ..sort((a, b) => (b.availableNow ? 1 : 0) - (a.availableNow ? 1 : 0));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          PageHero(small: canAsk(s.user), icon: Icons.co_present_outlined, name: widget.source.isDemo ? '${s.t('barTutors')} · ${s.t('sample')}' : s.t('barTutors'), title: s.t('phTutors'), text: s.t('phTutorsText'), actions: [
            if (canAsk(s.user)) FilledButton.icon(key: const Key('my-requests'), onPressed: _openRequests, icon: const Icon(Icons.inbox_outlined, size: 20), label: Text(_mine.isEmpty ? s.t('tuMine') : '${s.t('tuMine')} (${_mine.length})')),
            OutlinedButton(
              key: const Key('tutor-courses'), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: () => widget.onCourses == null ? widget.openSite('#tutors/courses', s.t('tuCourses')) : widget.onCourses!(null),
              child: Text(s.t('tuCourses'))),
            if (canAsk(s.user) && widget.onPlaces != null) OutlinedButton(
              key: const Key('my-course-places'), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: widget.onPlaces, child: Text(s.t(s.user!.role == 'parent' ? 'tcMyChildren' : 'tcMine'))),
          ]),
          const SizedBox(height: 14),
          if (waiting > 0)
            Card(
              key: const Key('approve-card'),
              color: _gold.withValues(alpha: .16),
              child: ListTile(
                leading: Icon(Icons.how_to_reg_outlined, color: atNight(cs.brightness, _goldInk)),
                title: Text(waiting == 1 ? s.t('nuApproveOne') : '$waiting ${s.t('nuApproveMany')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openRequests,
              ),
            ),
          if (canAsk(s.user) && _next != null)
            Card(
              key: const Key('next-session'),
              child: ListTile(
                leading: DateBadge(date: _next!.startsAt, color: cs.primary),
                title: Text(s.t('seNext'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([timeRange(_next!), _next!.withName, _next!.childName].where((x) => x.isNotEmpty).join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openRequests,
              ),
            ),
          if (canAsk(s.user) && _calls != null) AskAllCard(state: s, open: _calls!.where((c) => c.mine && c.isOpen).length, onAsk: _askAll),
          if (waiting > 0 || canAsk(s.user) && (_next != null || _calls != null)) const SizedBox(height: 8),
          TextField(
            key: const Key('tutor-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('tuSearch'), isDense: true),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final (id, label) in [('', s.t('tuAny')), ('online', s.t('tuOnline')), ('in_person', s.t('tuInPerson'))])
              ChoiceChip(label: Text(label), selected: _mode == id, onSelected: (_) => setState(() => _mode = id)),
          ]),
          if (subjects.length > 1)
            SizedBox(
              height: 56,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final id in subjects)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                    child: FilterChip(label: Text(subjectLabel(s, id)), selected: _subject == id, onSelected: (on) => setState(() => _subject = on ? id : '')),
                  ),
              ]),
            ),
          const SizedBox(height: 4),
          if (_loading)
            const Loading()
          else if (_failed)
            LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: _load)
          else if (shown.isEmpty)
            Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(s.t('tuNone'), textAlign: TextAlign.center)))
          else
            for (final t in shown) _TutorCard(state: s, tutor: t, onTap: () => _openTutor(t.username)),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.tutor, {this.size = 52});
  final Tutor tutor;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CircleAvatar(radius: size / 2, backgroundColor: Color(tutor.color), child: Text(tutor.initial, style: TextStyle(color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.w700))),
      );
}

class _Stars extends StatelessWidget {
  const _Stars(this.state, this.tutor);
  final AppState state;
  final Tutor tutor;
  @override
  Widget build(BuildContext context) => tutor.stars == null
      ? const SizedBox.shrink()
      : Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star, size: 16, color: _gold),
          const SizedBox(width: 3),
          Text('${tutor.stars!.toStringAsFixed(1)} (${tutor.reviews} ${state.t('tuReviews')})', style: Theme.of(context).textTheme.bodySmall),
        ]);
}

class _TutorCard extends StatelessWidget {
  const _TutorCard({required this.state, required this.tutor, required this.onTap});
  final AppState state;
  final Tutor tutor;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, t = tutor;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Avatar(t),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(t.name, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                if (t.verified) Padding(padding: const EdgeInsets.only(left: 6), child: Semantics(label: state.t('tuVerified'), child: Icon(Icons.verified, size: 18, color: atNight(Theme.of(context).brightness, _green)))),
              ]),
              if (t.headline.isNotEmpty) Text(t.headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [if (t.availableNow) SmallChip(state.t('caAvailable'), color: _green), for (final id in t.subjects.take(3)) SmallChip(subjectLabel(state, id), color: cs.primary)]),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _Stars(state, t),
                Text([if (t.online) state.t('tuOnline'), if (t.inPerson) state.t('tuInPerson')].join(' · '), style: tt.bodySmall),
                if (t.rateNote.isNotEmpty) Text(t.rateNote, style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
              ]),
            ])),
          ]),
        ),
      ),
    );
  }
}

/// One tutor: who they are, how they teach, what families say, and the button to ask.
class TutorPage extends StatefulWidget {
  const TutorPage({super.key, required this.state, required this.source, required this.username, required this.onSignIn, required this.openSite, this.onCourses});
  final void Function(String? tutor)? onCourses;
  final AppState state;
  final TutorSource source;
  final String username;
  final VoidCallback onSignIn;
  final void Function(String route, String title) openSite;
  @override
  State<TutorPage> createState() => _TutorPageState();
}

class _TutorPageState extends State<TutorPage> {
  Tutor? _t;
  bool _loading = true, _failed = false;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _failed = false; });
    try {
      final t = await widget.source.page(widget.username);
      if (mounted) setState(() { _t = t; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _failed = true; _loading = false; });
    }
  }

  Future<void> _ask(Tutor t) async {
    final who = _s.user;
    if (who == null) return;
    final rules = await widget.source.familyRules();
    if (!mounted) return;
    final status = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AskSheet(state: _s, source: widget.source, tutor: t, who: who, rules: rules),
    );
    if (status == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s.t(status == 'waiting_parent' ? 'tuSentParent' : 'tuSent'))));
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RequestsPage(state: _s, source: widget.source, openSite: widget.openSite)));
  }

  Future<void> _share(Tutor t) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = shareUrlFor('${AppConfig.siteUrl}/#tutor/${t.username}');
    if (url == null) return;
    try {
      await _s.sharer.share('${t.name}\n$url');
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(_s.t('shareFailed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, t = _t, who = s.user;
    return Scaffold(
      appBar: AppBar(
        title: Text(t?.name ?? s.t('barTutors')),
        actions: [if (t != null) IconButton(key: const Key('share-tutor'), tooltip: s.t('shareLabel'), icon: const Icon(Icons.share_outlined), onPressed: () => _share(t))],
      ),
      body: SafeArea(
        child: _loading
            ? const Loading()
            : _failed
                ? LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: _load)
                : t == null
                    // a shared link to a tutor who has since stopped, or a mistyped one
                    ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(s.t('tuNotListed'), textAlign: TextAlign.center)))
                    : _body(context, t),
      ),
      bottomNavigationBar: t == null || (who != null && !canAsk(who))
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  key: const Key('ask-tutor'),
                  icon: Icon(who == null ? Icons.login : Icons.send),
                  label: Text(s.t(who == null ? 'tuSignIn' : 'tuAsk')),
                  onPressed: who == null
                      ? () { Navigator.of(context).popUntil((r) => r.isFirst); widget.onSignIn(); }
                      : () => _ask(t),
                ),
              ),
            ),
    );
  }

  Widget _body(BuildContext context, Tutor t) {
    final s = _s, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    Widget section(String key, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.t(key), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 6), ...children]),
        );
    Widget chips(List<String> list) => Wrap(spacing: 6, runSpacing: 6, children: [for (final x in list) SmallChip(x, color: cs.primary)]);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Avatar(t, size: 68),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, style: tt.headlineSmall),
          if (t.headline.isNotEmpty) Text(t.headline, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (t.verified) SmallChip(s.t('tuVerified'), color: _green, icon: Icons.verified),
            _Stars(s, t),
          ]),
        ])),
      ]),
      if (t.bio.isNotEmpty) section('tuAbout', [Text(t.bio)]),
      if (t.subjects.isNotEmpty) section('tuSubjects', [chips([for (final id in t.subjects) subjectLabel(s, id)])]),
      if (t.grades.isNotEmpty) section('tuGrades', [chips(t.grades)]),
      if (t.languages.isNotEmpty) section('tuLanguages', [chips(t.languages)]),
      section('tuHow', [Text([if (t.online) s.t('tuOnline'), if (t.inPerson) '${s.t('tuInPerson')}${t.areas.isEmpty ? '' : ': ${t.areas}'}'].join('\n'))]),
      if (t.rateNote.isNotEmpty) section('tuPrice', [Text(t.rateNote, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w700)), Text(s.t('tuPriceHint'), style: tt.bodySmall)]),
      if (widget.onCourses != null) Padding(padding: const EdgeInsets.only(top: 14), child: OutlinedButton.icon(key: const Key('tutor-own-courses'), icon: const Icon(Icons.school_outlined), label: Text(s.t('tuCourses')), onPressed: () => widget.onCourses!(t.username))),
      if (t.reviewList.isNotEmpty)
        section('tuReviewList', [
          for (final r in t.reviewList.take(20))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(label: '${r.stars}/5', child: Row(children: [for (var i = 0; i < 5; i++) Icon(i < r.stars ? Icons.star : Icons.star_border, size: 16, color: _gold)])),
                  if (r.comment.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.comment)),
                  Text([r.author, _day(r.at)].where((x) => x.isNotEmpty).join(' · '), style: tt.bodySmall),
                ]),
              ),
            ),
        ]),
    ]);
  }
}

/// The request form. It returns the new request's state, or nothing when closed.
class AskSheet extends StatefulWidget {
  const AskSheet({super.key, required this.state, required this.source, required this.tutor, required this.who, required this.rules});
  final AppState state;
  final TutorSource source;
  final Tutor tutor;
  final Profile who;
  final String rules;
  @override
  State<AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<AskSheet> {
  late String _subject = widget.tutor.subjects.isEmpty ? '' : widget.tutor.subjects.first;
  late String _mode = widget.tutor.online ? 'online' : (_parent && widget.tutor.inPerson ? 'in_person' : '');
  late final _name = TextEditingController(text: _parent ? '' : widget.who.firstName);
  final _area = TextEditingController(), _times = TextEditingController(), _message = TextEditingController();
  late String _grade = _parent ? '' : _gradeFor(widget.who.grade);
  bool _agree = false, _busy = false;
  String _error = '';

  bool get _parent => widget.who.role == 'parent';
  static const _grades = ['KG', 'Grade 1-4', 'Grade 5-8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University'];
  static String _gradeFor(String g) => _grades.firstWhere((x) => x == g || x == 'Grade $g', orElse: () => '');

  @override
  void dispose() {
    for (final c in [_name, _area, _times, _message]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final s = widget.state;
    final problem = _subject.isEmpty ? 'tuNeedSubject' : (_parent && _name.text.trim().isEmpty ? 'tuNeedName' : (!_agree ? 'tuNeedAgree' : ''));
    if (problem.isNotEmpty || _mode.isEmpty) {
      setState(() => _error = s.t(problem.isEmpty ? 'tuParentMode' : problem));
      return;
    }
    setState(() { _busy = true; _error = ''; });
    try {
      final status = await widget.source.ask(widget.who, RequestDraft(
          tutorId: widget.tutor.id, subject: subjectLabel(s, _subject), mode: _mode, area: _area.text.trim(), learnerName: _name.text.trim(), learnerGrade: _grade, times: _times.text.trim(), message: _message.text.trim(), agree: _agree));
      if (mounted) Navigator.of(context).pop(status);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is ActionFailure ? e.message : s.t('tuLoadError'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, t = widget.tutor, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .92,
        maxChildSize: .95,
        builder: (context, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          SheetHeader(icon: Icons.person_search, title: '${s.t('tuAsk')}: ${t.name}'),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            key: const Key('ask-subject'),
            initialValue: _subject.isEmpty ? null : _subject,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('tuSubject')),
            items: [for (final id in t.subjects) DropdownMenuItem(value: id, child: Text(subjectLabel(s, id)))],
            onChanged: (v) => setState(() => _subject = v ?? ''),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            if (t.online) ChoiceChip(label: Text(s.t('tuOnline')), selected: _mode == 'online', onSelected: (_) => setState(() => _mode = 'online')),
            if (t.inPerson) ChoiceChip(label: Text(s.t('tuInPerson')), selected: _mode == 'in_person', onSelected: _parent ? (_) => setState(() => _mode = 'in_person') : null),
          ]),
          if (t.inPerson && !_parent) Text(s.t('tuParentMode'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          if (_mode == 'in_person') ...[
            const SizedBox(height: 10),
            TextField(controller: _area, maxLength: 120, decoration: InputDecoration(labelText: s.t('tuArea'), counterText: '')),
          ],
          const SizedBox(height: 10),
          TextField(key: const Key('ask-name'), controller: _name, maxLength: 40, decoration: InputDecoration(labelText: s.t(_parent ? 'tuChildName' : 'tuMyName'), counterText: '')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _grade.isEmpty ? null : _grade,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('tuGrade')),
            items: [for (final g in _grades) DropdownMenuItem(value: g, child: Text(g))],
            onChanged: (v) => setState(() => _grade = v ?? ''),
          ),
          const SizedBox(height: 10),
          TextField(controller: _times, maxLength: 300, decoration: InputDecoration(labelText: s.t('tuTimes'), counterText: '')),
          const SizedBox(height: 10),
          TextField(controller: _message, maxLength: 1000, minLines: 2, maxLines: 5, decoration: InputDecoration(labelText: s.t('tuHelp'), counterText: '')),
          const SizedBox(height: 6),
          InfoBox(title: s.t('tuRules'), icon: Icons.shield_outlined, child: Text(widget.rules, style: tt.bodySmall)),
          CheckboxListTile(
            key: const Key('ask-agree'),
            value: _agree,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(s.t('tuAgree')),
            onChanged: (v) => setState(() => _agree = v ?? false),
          ),
          if (widget.who.role == 'student') Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('tuChildNote'), style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700))),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: cs.error)))),
          FilledButton(key: const Key('ask-send'), onPressed: _busy ? null : _send, child: Text(s.t('tuSendAsk'))),
        ]),
      ),
    );
  }
}

String _statusText(AppState s, String status, {bool parent = false}) => switch (status) {
      'waiting_parent' => s.t('tuWaitingParent'),
      'requested' => s.t('tuWaiting'),
      'accepted' => s.t('tuAccepted'),
      'declined' => s.t('tuDeclined'),
      'cancelled' => s.t('tuCancelled'),
      'completed' => s.t('tuFinished'),
      'parent_declined' => s.t(parent ? 'tuYouSaidNo' : 'tuParentSaidNo'),
      _ => status,
    };

Color? _statusColor(String status) => switch (status) {
      'waiting_parent' || 'requested' => _goldInk,
      'accepted' => _green,
      'declined' || 'parent_declined' => _clay,
      _ => null,
    };

/// A family's requests: the children's ones waiting for a yes first, then the person's own.
class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, required this.state, required this.source, required this.openSite});
  final AppState state;
  final TutorSource source;
  final void Function(String route, String title) openSite;
  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  List<TutorRequest> _mine = const [], _kids = const [];
  List<TutorSession> _sessions = const [];
  List<TutorCall> _calls = const [];
  bool _loading = true, _failed = false;
  String _busy = '';
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final who = _s.user;
    if (who == null) return;
    setState(() { _failed = false; });
    try {
      // a copy, so it can be sorted (a source may hand back a list that cannot change)
      final mine = await widget.source.mine(who), kids = [...await widget.source.children(who)];
      if (!mounted) return;
      kids.sort((a, b) => (b.waitingParent ? 1 : 0) - (a.waitingParent ? 1 : 0));
      var sessions = const <TutorSession>[];
      try {
        sessions = [for (final x in await widget.source.sessions(who) ?? const <TutorSession>[]) if (!x.asTutor) x];
      } catch (_) {
        // the requests still show
      }
      if (!mounted) return;
      var reviewed = _reviewed;
      if (mine.any((r) => r.status == 'completed')) {
        try { reviewed = await widget.source.reviewed(who); } catch (_) {} // the button stays; the database refuses a second one
        if (!mounted) return;
      }
      final calls = await callsOf(() => widget.source.calls.mine(who)) ?? const <TutorCall>[];
      if (!mounted) return;
      setState(() { _mine = mine; _kids = kids; _calls = [for (final c in calls) if (c.shows) c]; _sessions = sessions; _reviewed = reviewed; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _failed = true; _loading = false; });
    }
  }

  Future<void> _do(String id, Future<void> Function() run, {String? done}) async {
    setState(() => _busy = id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await run();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ActionFailure ? e.message : _s.t('tuLoadError'))));
    }
    if (!mounted) return;
    setState(() => _busy = '');
    await _load();
  }

  Set<String> _reviewed = const {};
  Future<void> _review(TutorRequest r) async {
    final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => _ReviewForm(state: _s, source: widget.source, request: r));
    if (sent == true && mounted) await _load();
  }

  Future<void> _cancel(TutorRequest r) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(_s.t('tuCancelAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(_s.t('tuKeep'))),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(_s.t('tuCancelYes'))),
        ],
      ),
    );
    if (sure == true) await _do(r.id, () => widget.source.cancel(r.id));
  }

  Future<void> _endCall(TutorCall c) async {
    if (await sureToEnd(context, _s) && mounted) await _do(c.id, () => widget.source.calls.cancel(_s.user!, c.id));
  }

  Future<void> _cancelSession(TutorSession x) async {
    final who = _s.user;
    if (who == null) return;
    final tried = await changeSession(context, _s, widget.source, who, x, 'cancelled', busy: (on) {
      if (mounted) setState(() => _busy = on ? x.id : '');
    });
    if (tried && mounted) await _load();
  }

  Future<void> _money(TutorSession x, String action) async {
    final who = _s.user;
    if (who == null) return;
    final tried = await settleSession(context, _s, widget.source, who, x, action, busy: (on) {
      if (mounted) setState(() => _busy = on ? x.id : '');
    });
    if (tried && mounted) await _load();
  }

  /// Fees still to sort out, the coming sessions, and the last few that happened.
  List<Widget> _sessionPart(BuildContext context) {
    final s = _s, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, now = DateTime.now();
    final coming = _sessions.where((x) => x.coming(now)).toList();
    final money = _sessions.where((x) => !x.coming(now) && (x.toReturn || x.waitingForTutor || (x.payable && (x.status == 'done' || x.started(now))))).toList();
    final done = _sessions.where((x) => x.status == 'done' && !money.contains(x)).toList().reversed.take(5).toList();
    if (coming.isEmpty && done.isEmpty && money.isEmpty) return const [];
    SessionCard card(TutorSession x, {bool drop = false}) => SessionCard(
        state: s, session: x, busy: _busy == x.id, onCancel: drop ? () => _cancelSession(x) : null, onMoney: (action) => _money(x, action),
        onPayOnline: () => widget.openSite('#my/tutors/mine', s.t('tuMine')));
    Widget label(String key) => Padding(padding: const EdgeInsets.fromLTRB(2, 0, 0, 6), child: Text(s.t(key), style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)));
    return [
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('seTitle'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
      if (money.isNotEmpty) ...[label('seMoney'), for (final x in money) card(x)],
      if (money.isNotEmpty && coming.isNotEmpty) label('seComing'),
      for (final x in coming) card(x, drop: true),
      if (coming.any((x) => x.feeMinor > 0) || money.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s.t('sePayNote'), style: tt.bodySmall)),
      EarlierSessions(state: s, sessions: done),
      const SizedBox(height: 14),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('tuMine'))),
      body: SafeArea(
        child: _loading
            ? const Loading()
            : _failed
                ? LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                      for (final c in _calls) FamilyCallCard(state: s, call: c, busy: _busy == c.id, onAnswer: (yes) => _do(c.id, () => widget.source.calls.answerChild(s.user!, c.id, yes), done: s.t(yes ? 'caSentAll' : 'tuNotSent')),
                          onEnd: () => _endCall(c), onAgain: () async { if (await askAllTutors(context, s, widget.source) && mounted) await _load(); }),
                      // what waits for a yes comes first; otherwise the sessions do
                      if (!_kids.any((r) => r.waitingParent)) ..._sessionPart(context),
                      if (_kids.isNotEmpty) ...[
                        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('tuKids'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                        for (final r in _kids) _card(context, r, parent: true),
                        const SizedBox(height: 8),
                      ],
                      if (_kids.any((r) => r.waitingParent)) ..._sessionPart(context),
                      for (final r in _mine) _card(context, r),
                      if (_mine.isEmpty && _kids.isEmpty && _calls.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(s.t('tuNothing'), textAlign: TextAlign.center))),
                    ]),
                  ),
      ),
    );
  }

  Widget _card(BuildContext context, TutorRequest r, {bool parent = false}) {
    final s = _s, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final busy = _busy == r.id;
    Widget line(String label, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 4), child: Text.rich(TextSpan(children: [TextSpan(text: '$label: ', style: TextStyle(color: cs.onSurfaceVariant)), TextSpan(text: value)])));
    return Card(
      key: Key('request-${r.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(r.subject, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            SmallChip(s.t(r.mode == 'in_person' ? 'tuInPerson' : 'tuOnline')),
            SmallChip(_statusText(s, r.status, parent: parent), color: _statusColor(r.status)),
            Text(_day(r.createdAt), style: tt.bodySmall),
          ]),
          line(s.t('tuWithTutor'), r.tutorName),
          if (parent) line(s.t('tuChild'), [r.childName.isEmpty ? r.learnerName : r.childName, r.learnerGrade].where((x) => x.isNotEmpty).join(' · ')),
          line(s.t('tuWhen'), r.times),
          if (r.message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${r.message}”', style: const TextStyle(fontStyle: FontStyle.italic))),
          line(s.t('tuTutorWrote'), r.tutorNote),
          if (parent && r.waitingParent) ...[
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('tuTutorSees'), style: tt.bodySmall)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 6, children: [
              FilledButton(key: Key('yes-${r.id}'), onPressed: busy ? null : () => _do(r.id, () => widget.source.answerChild(r.id, true), done: s.t('tuSentToTutor')), child: Text(s.t('tuYes'))),
              OutlinedButton(key: Key('no-${r.id}'), onPressed: busy ? null : () => _do(r.id, () => widget.source.answerChild(r.id, false), done: s.t('tuNotSent')), child: Text(s.t('tuNo'))),
            ]),
          ],
          if (!parent) ...[
            if (r.waitingParent) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('tuParentFirst'), style: tt.bodySmall)),
            Wrap(spacing: 10, runSpacing: 6, children: [
              if (r.waitingParent) TextButton.icon(key: Key('link-${r.id}'), icon: const Icon(Icons.family_restroom), label: Text(s.t('tuLinkParent')), onPressed: () => widget.openSite('#my/home/family', s.t('tuLinkParent'))),
              if (r.canMessage) TextButton.icon(key: Key('talk-${r.id}'), icon: const Icon(Icons.chat_bubble_outline), label: Text(s.t('tuMessages')),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ThreadPage(state: s, source: widget.source, request: r)))),
              if (r.status == 'completed' && _reviewed.contains(r.id)) SmallChip(s.t('tuReviewed'))
              else if (r.status == 'completed') TextButton.icon(key: Key('review-${r.id}'), icon: const Icon(Icons.star_outline), label: Text(s.t('tuReview')), onPressed: busy ? null : () => _review(r)),
              if (r.canCancel) TextButton(key: Key('cancel-${r.id}'), onPressed: busy ? null : () => _cancel(r), child: Text(s.t('cancel'))),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// One to five stars and a few words for other families, for sessions that are over.
class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.state, required this.source, required this.request});
  final AppState state;
  final TutorSource source;
  final TutorRequest request;
  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _words = TextEditingController();
  int _stars = 0;
  bool _busy = false;
  String _error = '';
  AppState get s => widget.state;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_stars == 0) return setState(() => _error = s.t('tuPickStars'));
    setState(() { _busy = true; _error = ''; });
    try {
      await widget.source.review(s.user!, widget.request, _stars, _words.text);
      if (!mounted) return;
      toast(context, s.t('tuThanksReview'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = failText(s, e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(s.t('tuHowWas').replaceAll('{name}', widget.request.tutorName), style: tt.titleLarge)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                key: Key('star-$i'), tooltip: s.t('tuStarsOf').replaceAll('{n}', '$i'), iconSize: 36, isSelected: i <= _stars, color: cs.onSurfaceVariant,
                onPressed: _busy ? null : () { HapticFeedback.selectionClick(); setState(() { _stars = i; _error = ''; }); },
                icon: const Icon(Icons.star_outline), selectedIcon: const Icon(Icons.star, color: _gold),
              ),
          ]),
          const SizedBox(height: 10),
          TextField(key: const Key('review-words'), controller: _words, enabled: !_busy, maxLength: 1000, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: s.t('tuSayMore'), helperText: s.t('exNoContacts'), helperMaxLines: 3, counterText: '')),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('review-error'), style: TextStyle(color: cs.error)))),
          const SizedBox(height: 14),
          FilledButton(key: const Key('review-send'), onPressed: _busy ? null : _send, child: Text(s.t('tuSendReview'))),
        ]),
      ),
    );
  }
}

/// The conversation of one accepted request.
class ThreadPage extends StatefulWidget {
  const ThreadPage({super.key, required this.state, required this.source, required this.request});
  final AppState state;
  final TutorSource source;
  final TutorRequest request;
  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

class _ThreadPageState extends State<ThreadPage> {
  List<TutorMessage> _all = const [];
  bool _loading = true, _failed = false, _sending = false;
  final _text = TextEditingController();
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await widget.source.messages(widget.request.id);
      if (mounted) setState(() { _all = m; _loading = false; _failed = false; });
    } catch (_) {
      if (mounted) setState(() { _failed = true; _loading = false; });
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim(), who = _s.user;
    if (body.isEmpty || who == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await widget.source.send(who, widget.request.id, body);
      _text.clear();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ActionFailure ? e.message : _s.t('tuLoadError'))));
    }
    if (!mounted) return;
    setState(() => _sending = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, me = s.user?.id;
    // the other person's name: the family for the tutor, the tutor for the family
    final other = widget.request.tutorId == me ? widget.request.requesterName : widget.request.tutorName;
    return Scaffold(
      appBar: AppBar(title: Text(other.isEmpty ? s.t('tuMessages') : other), actions: [
        IconButton(tooltip: s.t('retry'), icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: _loading
                ? const Loading()
                : _failed
                    ? LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: _load)
                    : _all.isEmpty
                        ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(s.t('tuSayHello'), textAlign: TextAlign.center)))
                        : ListView(
                            reverse: true,
                            padding: const EdgeInsets.all(12),
                            children: [
                              for (final m in _all.reversed)
                                Align(
                                  alignment: m.senderId == me ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Container(
                                    constraints: const BoxConstraints(maxWidth: 300),
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(color: m.senderId == me ? cs.primary.withValues(alpha: .16) : cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.body), Text(_day(m.at), style: tt.labelSmall)]),
                                  ),
                                ),
                            ],
                          ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              const Icon(Icons.shield_outlined, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('tuNoAddress'), style: tt.bodySmall)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(child: TextField(key: const Key('message-box'), controller: _text, maxLength: 2000, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: s.t('tuWrite'), counterText: ''))),
              const SizedBox(width: 8),
              IconButton.filled(key: const Key('message-send'), tooltip: s.t('send'), onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A tutor's own list of requests, loaded once per place and again after an answer.
mixin _TutorInbox<T extends StatefulWidget> on State<T> {
  List<TutorRequest> inbox = const [];
  bool loading = true, failed = false;

  AppState get app;
  TutorSource get tutors;
  void loaded() {}

  Future<void> loadInbox() async {
    final who = app.user;
    if (who == null) return;
    try {
      final all = await tutors.incoming(who);
      if (!mounted || app.user?.id != who.id) return;
      setState(() { inbox = all; loading = false; failed = false; });
      loaded();
    } catch (_) {
      if (mounted) setState(() { failed = true; loading = false; });
    }
  }
}

/// A tutor's Requests place: new ones to answer, the students being taught, and the closed ones.
class TutorInboxTab extends StatefulWidget {
  const TutorInboxTab({super.key, required this.state, required this.source, this.changed, this.onWaiting, this.onSessions, this.onCourses});
  /// Opens the tutor's own courses and their students.
  final VoidCallback? onCourses;
  final AppState state;
  final TutorSource source;
  final ValueListenable<int>? changed;

  /// How many new requests wait for an answer (the number on the bar).
  final void Function(int)? onWaiting;

  /// A session was set here: other places read again.
  final VoidCallback? onSessions;
  @override
  State<TutorInboxTab> createState() => _TutorInboxTabState();
}

class _TutorInboxTabState extends State<TutorInboxTab> with _TutorInbox<TutorInboxTab> {
  String _show = 'requested', _busy = '';
  final _notes = <String, TextEditingController>{};
  /// Null until read, or when the database has not had sessions added yet: nothing about them is then shown.
  List<TutorSession>? _sessions;
  /// Requests any matching tutor may take, and whether this one is available now; the same goes for them.
  List<TutorCall> _open = const [];
  TutorNow? _now;

  @override
  AppState get app => widget.state;
  @override
  TutorSource get tutors => widget.source;
  @override
  void loaded() {
    _count();
    _loadSessions();
    _loadCalls();
  }

  void _count() => widget.onWaiting?.call(inbox.where((r) => r.status == 'requested').length + _open.length);

  Future<void> _loadCalls() async {
    final who = app.user;
    if (who == null) return;
    final open = await callsOf(() => widget.source.calls.open(who));
    final now = open == null ? null : await callsOf(() => widget.source.calls.available(who));
    if (!mounted || app.user?.id != who.id) return;
    setState(() { _open = open ?? const []; _now = now; });
    _count();
  }

  Future<void> _call(String id, Future<void> Function(Profile who) run, {String? done, bool taken = false}) async {
    final who = app.user, messenger = ScaffoldMessenger.of(context);
    if (who == null) return;
    setState(() => _busy = id);
    try {
      await run(who);
      if (done != null) sayNow(messenger, done);
      if (taken && mounted) setState(() => _show = 'accepted');
    } catch (e) {
      sayNow(messenger, e is ActionFailure ? e.message : app.t('tuLoadError'));
    }
    if (!mounted) return;
    setState(() => _busy = '');
    await loadInbox();
    if (taken) widget.onSessions?.call();   // the conversations read again
  }

  Future<void> _loadSessions() async {
    final who = app.user;
    if (who == null) return;
    try {
      final all = await widget.source.sessions(who);
      if (mounted && app.user?.id == who.id) setState(() => _sessions = all?.where((x) => x.asTutor).toList());
    } catch (_) {
      // the requests still show; the Schedule place says what went wrong
    }
  }

  TutorSession? _nextFor(String requestId) {
    final now = DateTime.now();
    return _sessions?.where((x) => x.requestId == requestId && x.coming(now)).firstOrNull;
  }

  Future<void> _addSession(TutorRequest r) async {
    final messenger = ScaffoldMessenger.of(context);
    final accepted = inbox.where((x) => x.status == 'accepted').toList();
    if (!await showSessionSheet(context, state: app, source: widget.source, accepted: accepted, requestId: r.id, earlier: _sessions ?? const [])) return;
    sayNow(messenger, app.t('seSaved'));
    if (!mounted) return;
    widget.onSessions != null ? widget.onSessions!() : await _loadSessions();
  }

  @override
  void initState() {
    super.initState();
    widget.changed?.addListener(loadInbox);
    loadInbox();
  }

  @override
  void dispose() {
    widget.changed?.removeListener(loadInbox);
    for (final c in _notes.values) { c.dispose(); }
    super.dispose();
  }

  TextEditingController _note(String id) => _notes.putIfAbsent(id, TextEditingController.new);

  Future<void> _respond(TutorRequest r, String status, {String? done}) async {
    setState(() => _busy = r.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.source.respond(r.id, status, note: _notes[r.id]?.text.trim() ?? '');
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ActionFailure ? e.message : app.t('tuLoadError'))));
    }
    if (!mounted) return;
    setState(() => _busy = '');
    await loadInbox();
  }

  Future<void> _sure(TutorRequest r, String status, String question, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(question), actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(app.t('tuNotYet'))),
        FilledButton(key: const Key('sure-yes'), onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
      ]),
    );
    if (ok == true && mounted) await _respond(r, status);
  }

  @override
  Widget build(BuildContext context) {
    final s = app, tt = Theme.of(context).textTheme;
    bool inGroup(TutorRequest r, String g) => g == 'closed' ? !{'requested', 'accepted'}.contains(r.status) : r.status == g;
    final shown = inbox.where((r) => inGroup(r, _show)).toList();
    return RefreshIndicator(
      onRefresh: loadInbox,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (widget.source.isDemo) Align(alignment: Alignment.centerLeft, child: SmallChip(s.t('sample'), color: _goldInk)),
        if (_now case final now? when now.listed) AvailableSwitch(state: s, now: now, busy: _busy == 'now', onChanged: (on) => _call('now', (who) => widget.source.calls.setAvailable(who, on ? 3 : 0))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (id, label) in [('requested', s.t('tuNew')), ('accepted', s.t('tuActive')), ('closed', s.t('tuClosed'))])
            ChoiceChip(
              key: Key('inbox-$id'),
              label: Text('$label · ${inbox.where((r) => inGroup(r, id)).length + (id == 'requested' ? _open.length : 0)}'),
              selected: _show == id,
              onSelected: (_) => setState(() => _show = id),
            ),
          if (widget.onCourses != null) ActionChip(key: const Key('own-courses'), avatar: const Icon(Icons.school_outlined, size: 18), label: Text(s.t('tcOwn')), onPressed: widget.onCourses),
        ]),
        const SizedBox(height: 10),
        if (_show == 'requested' && !loading && !failed && _open.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('caFirst'), style: tt.bodySmall)),
          for (final c in _open) OpenCallCard(state: s, call: c, busy: _busy == c.id, onTake: () => _call(c.id, (who) => widget.source.calls.take(who, c.id), done: s.t('caTaken'), taken: true)),
        ],
        if (loading)
          const Loading()
        else if (failed)
          LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: loadInbox)
        else if (shown.isEmpty && _show == 'requested' && _open.isNotEmpty)
          const SizedBox.shrink()
        else if (shown.isEmpty)
          Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(s.t(_show == 'requested' ? 'tuNoNew' : _show == 'accepted' ? 'tuNoActive' : 'tuNoClosed'), textAlign: TextAlign.center, style: tt.bodyLarge)))
        else
          for (final r in shown) _card(context, r),
      ]),
    );
  }

  Widget _card(BuildContext context, TutorRequest r) {
    final s = app, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final busy = _busy == r.id;
    Widget line(String label, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 4), child: Text.rich(TextSpan(children: [TextSpan(text: '$label: ', style: TextStyle(color: cs.onSurfaceVariant)), TextSpan(text: value)])));
    final role = r.requesterRole == 'parent' ? s.t('roleParent') : r.requesterRole == 'student' ? s.t('roleStudent') : '';
    return Card(
      key: Key('incoming-${r.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(r.subject, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            SmallChip(s.t(r.mode == 'in_person' ? 'tuInPerson' : 'tuOnline')),
            if (r.status != 'requested') SmallChip(_statusText(s, r.status), color: _statusColor(r.status)),
            Text(_day(r.createdAt), style: tt.bodySmall),
          ]),
          line(s.t('tuFrom'), [r.requesterName, role].where((x) => x.isNotEmpty).join(' · ')),
          line(s.t('tuLearner'), [r.learnerName, r.learnerGrade].where((x) => x.isNotEmpty).join(' · ')),
          if (r.mode == 'in_person') line(s.t('tuPlace'), r.area),
          line(s.t('tuWhen'), r.times),
          if (r.message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${r.message}”', style: const TextStyle(fontStyle: FontStyle.italic))),
          line(s.t('tuYourNote'), r.tutorNote),
          if (r.status == 'requested') ...[
            const SizedBox(height: 10),
            TextField(key: Key('note-${r.id}'), controller: _note(r.id), maxLength: 500, decoration: InputDecoration(labelText: s.t('tuNoteHint'), counterText: '', isDense: true)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 6, children: [
              FilledButton(key: Key('accept-${r.id}'), onPressed: busy ? null : () => _respond(r, 'accepted', done: s.t('tuAcceptedToast')), child: Text(s.t('tuAccept'))),
              OutlinedButton(key: Key('decline-${r.id}'), onPressed: busy ? null : () => _respond(r, 'declined', done: s.t('tuDeclinedToast')), child: Text(s.t('tuDecline'))),
            ]),
          ],
          if (r.status == 'accepted' && _nextFor(r.id) != null) line(s.t('seNext'), sessionWhen(_nextFor(r.id)!)),
          if (r.status == 'accepted')
            Wrap(spacing: 10, runSpacing: 6, children: [
              if (_sessions != null) TextButton.icon(key: Key('session-${r.id}'), icon: const Icon(Icons.event_available_outlined), label: Text(s.t('seSet')), onPressed: () => _addSession(r)),
              TextButton.icon(key: Key('talk-${r.id}'), icon: const Icon(Icons.chat_bubble_outline), label: Text(s.t('tuMessages')),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ThreadPage(state: s, source: widget.source, request: r)))),
              TextButton(key: Key('finish-${r.id}'), onPressed: busy ? null : () => _sure(r, 'completed', s.t('tuFinishAsk'), s.t('tuFinish')), child: Text(s.t('tuFinish'))),
              TextButton(key: Key('stop-${r.id}'), onPressed: busy ? null : () => _sure(r, 'cancelled', s.t('tuStopAsk'), s.t('tuStop')), child: Text(s.t('tuStop'))),
            ]),
        ]),
      ),
    );
  }
}

/// A tutor's Messages place: one conversation for each accepted or finished request.
class TutorChatsTab extends StatefulWidget {
  const TutorChatsTab({super.key, required this.state, required this.source, this.changed});
  final AppState state;
  final TutorSource source;
  final ValueListenable<int>? changed;
  @override
  State<TutorChatsTab> createState() => _TutorChatsTabState();
}

class _TutorChatsTabState extends State<TutorChatsTab> with _TutorInbox<TutorChatsTab> {
  @override
  AppState get app => widget.state;
  @override
  TutorSource get tutors => widget.source;

  @override
  void initState() {
    super.initState();
    widget.changed?.addListener(loadInbox);
    loadInbox();
  }

  @override
  void dispose() {
    widget.changed?.removeListener(loadInbox);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = app, tt = Theme.of(context).textTheme;
    final chats = inbox.where((r) => r.canMessage).toList();
    return RefreshIndicator(
      onRefresh: loadInbox,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (widget.source.isDemo) Align(alignment: Alignment.centerLeft, child: SmallChip(s.t('sample'), color: _goldInk)),
        const SizedBox(height: 8),
        if (loading)
          const Loading()
        else if (failed)
          LoadError(text: s.t('tuLoadError'), again: s.t('retry'), onRetry: loadInbox)
        else if (chats.isEmpty)
          Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(s.t('tuMsgNone'), textAlign: TextAlign.center, style: tt.bodyLarge)))
        else
          for (final r in chats)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                key: Key('chat-${r.id}'),
                leading: CircleAvatar(child: Text(r.requesterName.isEmpty ? '?' : r.requesterName.substring(0, 1).toUpperCase())),
                title: Text(r.requesterName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([r.subject, r.learnerName].where((x) => x.isNotEmpty).join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ThreadPage(state: s, source: widget.source, request: r))),
              ),
            ),
      ]),
    );
  }
}
