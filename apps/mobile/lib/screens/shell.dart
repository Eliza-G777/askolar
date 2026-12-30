import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bar.dart';
import '../brand.dart';
import '../classroom.dart' show classroom;
import '../config.dart';
import '../fund.dart';
import '../earnings.dart';
import '../exam_desk.dart';
import '../explore_data.dart';
import '../handoff.dart';
import '../ai_studio.dart';
import '../portfolio.dart';
import '../public_pages.dart';
import '../push.dart';
import '../routes.dart';
import '../share.dart';
import '../services.dart';
import '../state.dart';
import '../student_desk.dart';
import '../tutor_courses.dart';
import 'account.dart';
import 'books.dart';
import 'compete.dart';
import 'course_edit.dart';
import 'home.dart';
import 'labs.dart';
import 'family.dart';
import 'fees.dart';
import 'family_school.dart';
import 'learn.dart';
import '../lesson_record.dart';
import '../models.dart' show Book;
import '../levels.dart';
import '../schools.dart';
import 'levels.dart';
import 'looks.dart';
import 'schools.dart';
import 'sponsor.dart';
import 'teaching_courses.dart';
import 'earnings.dart';
import 'exam_desk.dart';
import 'explore.dart';
import 'notices.dart';
import 'ai_studio.dart';
import 'help.dart';
import 'portfolio.dart';
import 'public_pages.dart';
import 'preferences.dart';
import 'school_courses.dart';
import 'school_notices.dart';
import 'school_people.dart';
import 'school_reports.dart';
import 'school_office.dart';
import '../school_office.dart';
import 'reader_page.dart';
import 'record_lesson.dart';
import 'roll.dart';
import 'schedule.dart';
import 'search.dart';
import 'student_desk.dart';
import 'teacher.dart';
import 'waiting.dart';
import 'tutor_courses.dart';
import '../sign_up.dart';
import '../tutor_calls.dart';
import 'sign_up.dart';
import 'tutors.dart';
import 'site_tab.dart';

/// Lets the Back button go back inside an embedded website page before it leaves the tab.
class SiteBack {
  Future<bool> Function()? tryBack;
  /// The address of the page showing now. Set by the embedded page; null where there is none (tests, the web preview).
  Future<String?> Function()? currentUrl;
}

/// Builds the embedded website pages. Tests replace it, because a real web view needs a phone.
typedef SiteBuilder = Widget Function(String url, AppState state, SiteBack back);

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork, this.liveNotices, this.demoNotices, this.liveCompete, this.liveFamily, this.demoFamily, this.liveFees, this.demoFees, this.liveTeacher, this.demoTeacher, this.demoCompete, this.liveTutors, this.demoTutors, this.loadSims, this.requestBadge, this.routes, this.linkStream, this.initialLink});
  final AppState state;
  final BookSource books;
  final SchoolWorkSource? liveWork, demoWork;
  final NoticeSource? liveNotices, demoNotices;
  final CompeteSource? liveCompete, demoCompete;
  final FamilySource? liveFamily, demoFamily;
  final FeeSource? liveFees, demoFees;
  final TeacherSource? liveTeacher, demoTeacher;
  final TutorSource? liveTutors, demoTutors;
  final Future<String> Function()? loadSims;
  final RequestBadge? requestBadge;
  final SiteBuilder siteBuilder;

  /// The shared route table: it says where a link opens. Without it every link shows the website page.
  final RouteTable? routes;

  /// Links that reach the app from outside (a `supademy://` link, a tap on a notification): ones that arrive while it runs, and the one that started it.
  final Stream<Uri>? linkStream;
  final Future<Uri?> Function()? initialLink;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _tab = 0;
  late List<BarItem> _items = barFor(widget.state.user);
  // Website places are only built when first opened, because each one is a whole embedded browser.
  final _visited = <int>{0};
  final _badges = ValueNotifier<Map<String, int>>(const {});
  late final FamilySource _liveFamily = widget.liveFamily ?? LiveFamily();
  late final FamilySource _demoFamily = widget.demoFamily ?? DemoFamily();
  late final FeeSource _liveFees = widget.liveFees ?? LiveFees();
  late final FeeSource _demoFees = widget.demoFees ?? DemoFees();
  Widget _fees() => FeesPanel(state: widget.state, source: AppConfig.live ? _liveFees : _demoFees, openSite: _openPage);
  late final TeacherSource _liveTeacher = widget.liveTeacher ?? LiveTeacher();
  late final TeacherSource _demoTeacher = widget.demoTeacher ?? DemoTeacher();
  late final NoticeBoard _liveBoard = LiveNoticeBoard();
  late final NoticeBoard _demoBoard = DemoNoticeBoard();
  late final SchoolRoster _liveRoster = LiveRoster();
  late final SchoolRoster _demoRoster = DemoRoster();
  late final SchoolOffice _office = AppConfig.live ? LiveOffice() : DemoOffice(roster: _demoRoster);
  late final Diary _liveDiary = LiveDiary();
  late final Diary _demoDiary = DemoDiary();
  late final SchoolWorkSource _liveWork = widget.liveWork ?? LiveSchoolWork();
  late final SchoolWorkSource _demoWork = widget.demoWork ?? DemoSchoolWork();
  late final CompeteSource _liveCompete = widget.liveCompete ?? LiveCompete();
  late final CompeteSource _demoCompete = widget.demoCompete ?? DemoCompete();
  late final TutorSource _liveTutors = widget.liveTutors ?? LiveTutors();
  late final TutorSource _demoTutors = widget.demoTutors ?? DemoTutors();
  /// Counts up when requests may have changed on a page opened over the Tutors place, so it reads them again.
  final _tutorsChanged = ValueNotifier<int>(0);
  final _teachingChanged = ValueNotifier<int>(0);   // a mark was saved: Classes and Marking both read again
  TutorSource get _tutorSource => tutorSourceFor(_liveTutors, _demoTutors);
  final _back = <String, SiteBack>{};
  final _learnRequests = ValueNotifier<ViewRequest?>(null);
  late final RouteTable _routes = widget.routes ?? RouteTable.empty;
  StreamSubscription<Uri>? _links;
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onState);
    // What was written without a network is sent when the app starts, and each time it comes back to the front.
    widget.state.outbox
      ..work = (() => AppConfig.live ? _liveWork : _demoWork)
      ..teacher = (() => AppConfig.live ? _liveTeacher : _demoTeacher);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) widget.state.outbox.flush(); });
    _loadBadges();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _readLook(); });
    _links = widget.linkStream?.listen((u) => _openLink(u.toString()), onError: (_) {});
    // A tapped alert opens its page; one that comes while the app is open is shown here when the phone does not show it itself.
    _alerts = widget.state.alerts;
    _alerts?.link.addListener(_onAlertTap);
    _alerts?.latest.addListener(_onAlert);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAlertTap());
    final first = widget.initialLink;
    if (first != null) {
      first().then((u) {
        if (u != null && mounted) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _openLink(u.toString()); });
      }).catchError((_) {});
    }
  }

  String? _lookFor;

  /// The look of the person's school is read once for each person.
  void _readLook() {
    final id = widget.state.user?.id;
    if (id == _lookFor) return;
    _lookFor = id;
    widget.state.loadSchoolLook();
    widget.state.loadTongues();
  }

  PhoneAlerts? _alerts;

  void _onAlertTap() {
    final l = _alerts?.link.value;
    if (l == null || !mounted) return;
    _alerts!.link.value = null;
    _openLink(l);
  }

  void _onAlert() {
    final n = _alerts?.latest.value;
    if (n == null || !mounted || n.shownByPhone || n.title.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      persist: false,   // it goes away by itself: the bell keeps it
      content: Text(n.title),
      action: n.link.isEmpty ? null : SnackBarAction(label: widget.state.t('openSite'), onPressed: () { if (mounted) _openLink(n.link, n.title); }),
    ));
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _alerts?.link.removeListener(_onAlertTap);
    _alerts?.latest.removeListener(_onAlert);
    WidgetsBinding.instance.removeObserver(this);
    _links?.cancel();
    _learnRequests.dispose();
    _tutorsChanged.dispose();
    _teachingChanged.dispose();
    _badges.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState phase) {
    if (phase == AppLifecycleState.resumed) widget.state.outbox.flush();
  }

  /// A different person (signing in or out) gets their own set of five places, starting at Home, with no badges from the last person.
  void _onState() {
    if (!mounted) return;
    widget.state.outbox.flush();   // signing in sends what that account left unsent
    _readLook();
    final next = barFor(widget.state.user);
    if (barSignature(next) != barSignature(_items)) {
      setState(() {
        _items = next;
        _tab = 0;
        _visited..clear()..add(0);
        _back.clear();
        _badges.value = const {};
      });
      _loadBadges();
    }
    // "Switch account" signs out and wants the sign-in form: go there, not Home.
    if (widget.state.prefillUser != null && widget.state.user == null) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      _goKey('account');
    }
  }

  /// A tutor's Requests place shows how many requests wait; a parent's Tutors place, how many of their children's requests wait
  /// for a yes. (Learn and Classes get theirs from their own screens as they load.)
  void _loadBadges() {
    final u = widget.state.user;
    if (u == null) return;
    // an answer that arrives after someone else signed in is dropped
    void put(String key, int n) { if (widget.state.user?.id == u.id) _badge(key, n); }
    // requests to all tutors count too
    Future<int> calls(Future<List<TutorCall>?> Function() read, [bool Function(TutorCall)? which]) async {
      try { return (await read() ?? const <TutorCall>[]).where(which ?? (_) => true).length; } catch (_) { return 0; }
    }
    if (u.role == 'parent') {
      _tutorSource.children(u).then((k) async => put('tutors', k.where((r) => r.waitingParent).length + await calls(() => _tutorSource.calls.mine(u), (c) => !c.mine && c.waitingParent))).catchError((_) {});
      return;
    }
    if (u.role != 'tutor') return;
    final src = widget.requestBadge ?? (AppConfig.live ? LiveRequestBadge() : DemoRequestBadge());
    src.waiting(u).then((n) async => put('requests', n + await calls(() => _tutorSource.calls.open(u)))).catchError((_) {});
  }

  void _badge(String key, int n) {
    if (!mounted || _badges.value[key] == n) return;
    _badges.value = {..._badges.value, key: n};
  }

  void _go(int i) {
    if (i == _tab) return _toTop(i);
    HapticFeedback.selectionClick();
    setState(() { _tab = i; _visited.add(i); });
    _fade.forward(from: 0);
  }

  final _places = <String, GlobalKey>{};

  /// Tapping the place you are already in goes back to its top, as phone apps do.
  void _toTop(int i) {
    void visit(Element e) {
      if (e case StatefulElement(state: final ScrollableState sc) when sc.position.axis == Axis.vertical && sc.position.hasPixels && sc.position.pixels > 0) {
        sc.position.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      e.visitChildElements(visit);
    }

    (_places[_items[i].key]?.currentContext as Element?)?.visitChildElements(visit);
  }

  int _indexOf(String key) => _items.indexWhere((b) => b.key == key || (key == 'account' && b.kind == BarKind.account));

  /// Goes to a place by name. A place this person's bar does not have opens as a full screen page instead
  /// (Labs and Books for a person who is not a student, Learn for someone who has Family or Classes).
  void _goKey(String key) {
    final i = _indexOf(key);
    if (i >= 0) return _go(i);
    final s = widget.state;
    switch (key) {
      case 'labs':
        _pushPage(s.t('labs'), _labsTab);
      case 'books':
        // Inside Learn, for a student.
        final l = _indexOf('learn');
        if (l >= 0) { _go(l); _learnRequests.value = ViewRequest(key); return; }
        _pushPage(s.t('books'), _booksTab);
      case 'learn':
        _pushPage(s.t('learn'), _learnTab());
      default:
        _go(0);
    }
  }

  void _pushPage(String title, Widget body) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: SafeArea(child: body))));
  }

  Widget get _labsTab => LabsTab(state: widget.state, openSite: _openPage, load: widget.loadSims);
  Widget get _booksTab => BooksTab(state: widget.state, source: widget.books, read: _openPage, openLink: _openLink);
  Widget _learnTab() => LearnTab(
        state: widget.state, live: _liveWork, demo: _demoWork, onLogin: () => _goKey('account'), requests: _learnRequests,
        booksTab: _booksTab, onWaiting: (n) => _badge('learn', n), openSite: _openPage, loadSims: widget.loadSims, fees: _fees(),
        openClass: (id) => _openLink('#class-$id'), ownPlace: _ownPlace);

  /// A tutor's courses, a school admin's or a teacher's school, a parent's family.
  void _ownPlace() => switch (widget.state.user?.role) {
        'tutor' => _openTeaching(),
        'parent' => _goKey('family'),
        _ when _indexOf('classes') >= 0 => _goKey('classes'),
        _ => _openLink('#my/school'),
      };

  late final NoticeSource _live = widget.liveNotices ?? LiveNotices(), _demo = widget.demoNotices ?? DemoNotices();

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void _openSponsor() => _push(SponsorPage(state: widget.state, desk: fundDesk(), openCompetition: (id) => _openCompete(id: id)));

  void _openCompete({String? id, String? tab}) {
    HapticFeedback.selectionClick();
    final src = competeSourceFor(_liveCompete, _demoCompete);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CompetePage(state: widget.state, source: src, openSite: _openPage, onSponsor: _openSponsor, initialId: id, initialTab: tab)));
  }

  /// A page opened over the Tutors place (from a link or a notification), then the place reads the requests again.
  void _recordLesson() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RecordLessonPage(state: widget.state, recordings: lessonRecordings(), camera: lessonCamera())));

  Future<void> _pushTutors(Widget page) async {
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    _tutorsChanged.value++;
    _loadBadges();
  }

  late final CourseMarket _liveMarket = LiveMarket(), _demoMarket = DemoMarket();
  CourseMarket get _market => marketFor(_liveMarket, _demoMarket);
  late final _courseDoors = CourseDoors(
    openCourse: (c) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      _goKey('learn');
      // Learn may be opening for the first time: it starts listening when it is built
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _learnRequests.value = ViewRequest('courses', course: c); });
    },
    openTutor: (u) => _pushTutors(TutorPage(state: widget.state, source: _tutorSource, username: u, onSignIn: () => _goKey('account'), openSite: _openPage, onCourses: _openCourses)),
    // a tutor's own course is run from the app's list of the courses they teach
    openSite: (r, t) => r.startsWith('#course-') && widget.state.user?.role == 'tutor' ? _openTeaching() : _openPage(r, t), onSignIn: () => _goKey('account'), rules: () => _tutorSource.familyRules(),
  );
  void _openSchoolCourses() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SchoolCoursesPage(state: widget.state, openSite: _openPage)));
  void _openTeaching() => _pushTutors(TeachingCoursesPage(state: widget.state, market: _market, openSite: _openPage));

  ClassDoors get _classes => ClassDoors(state: widget.state, source: classroom(() => widget.state.user), openLink: _openLink, changed: () => _teachingChanged.value++,
      report: (c, x, {String author = '', VoidCallback? onBlocked}) => showReport(c, _exploreDoors, ReportAbout(type: 'post_comment', id: x.id, label: x.body, link: '#classes', author: author), onBlocked: onBlocked));
  SchoolDoors get _school => SchoolDoors(state: widget.state, office: _office, schoolId: schoolOf(widget.state.user), board: AppConfig.live ? _liveBoard : _demoBoard,
      openLink: _openLink, openPublic: _openSchools,
      openRoll: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RollPage(state: widget.state, source: AppConfig.live ? _liveTeacher : _demoTeacher))));

  /// My school, or one of its pages. A parent's school place is their own; whoever is in no school gets the list of schools.
  void _openMySchool([String place = '']) {
    if (widget.state.user?.role == 'parent' && _indexOf('school') >= 0) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      return _goKey('school');
    }
    if (_school.schoolId.isEmpty) return _openSchools();
    _school.go(context, place);
  }

  void _openSchools([String? slug]) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => slug == null
        ? SchoolsPage(state: widget.state, source: schoolDirectory(), page: _schoolPage, onBring: () => _openSignUp(kind: 'school'))
        : _schoolPage(slug)));
  }

  /// A school's whole public page, with its clubs and, for its own people, the door to their portal.
  Widget _schoolPage(String slug) => SchoolPage(
        state: widget.state, source: schoolDirectory(), slug: slug,
        onSignIn: () { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('account'); },
        clubs: (id) async => [for (final c in await _exploreDoors.source.clubs()) if (c.schoolId == id) c],
        openClub: (context, club) => _exploreDoors.club(context, club),
        openPortal: () => _openMySchool(),
      );

  ExploreDoors get _exploreDoors => ExploreDoors(state: widget.state, source: exploreSource(() => widget.state.user), openSite: _openPage,
      onSignIn: () { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('account'); });
  void _openExplore([String tab = 'feed']) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ExplorePage(doors: _exploreDoors, tab: tab)));

  void _openLevels() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LevelsPage(state: widget.state, source: levelSource(),
      openLabs: () { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('labs'); },
      openExams: () { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('learn'); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _learnRequests.value = ViewRequest('exams'); }); })));
  void _openCourses(String? tutor) => _pushTutors(TutorCoursesPage(state: widget.state, market: _market, doors: _courseDoors, tutor: tutor));
  void _openPlaces() => _pushTutors(CoursePlacesPage(state: widget.state, market: _market, doors: _courseDoors));

  /// A new account. Somebody who has one already goes to it instead.
  void _openSignUp({String kind = '', String school = '', String code = ''}) {
    final s = widget.state, auth = s.auth;
    if (s.user != null) { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('account'); return; }
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SignUpPage(
        state: s, service: auth is DemoAuth ? DemoSignUp(auth) : LiveSignUp(), schools: schoolDirectory(), kind: kind, school: school, code: code, openSite: _openPage,
        onDone: () { _joinCode = ''; Navigator.of(context).popUntil((r) => r.isFirst); _go(0); })));
  }

  /// Teachers and school admins give marks.
  bool get _marks { final u = widget.state.user; return u != null && (u.schoolAdmin || const {'teacher', 'educator'}.contains(u.role)); }

  /// The class of a link that a visitor followed, kept until they have logged in.
  String _joinCode = '';

  /// A class link (`join-CODE`). A student is asked to join it here; a visitor first chooses between a new account and their own; a teacher,
  /// a tutor or a parent is told who can join.
  Future<void> _joinClass(String code, String title) async {
    final s = widget.state, u = s.user;
    if (u != null && u.role != 'student') {
      // only a student is in a class; whoever else followed the link is told what it is for
      return showDialog<void>(context: context, builder: (d) => AlertDialog(
          title: Text(s.t('joinClass')), content: Text(s.t('joinOnlyStudents').replaceFirst('{code}', code)), actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(s.t('close')))]));
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (u != null) {
      _goKey('learn');
      _learnRequests.value = ViewRequest('classes', joinCode: code);
      return;
    }
    HapticFeedback.selectionClick();
    final made = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true,
      builder: (d) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(s.t('joinClass'), style: Theme.of(d).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          const SizedBox(height: 6),
          Text(s.t('joinFromLink')),
          const SizedBox(height: 14),
          Text(s.t('classCode'), style: TextStyle(color: Theme.of(d).colorScheme.onSurfaceVariant)),
          SelectableText(code, key: const Key('join-shown'), style: Theme.of(d).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
          const SizedBox(height: 18),
          FilledButton(key: const Key('join-new'), onPressed: () => Navigator.pop(d, true), child: Text(s.t('joinNewStudent'))),
          const SizedBox(height: 8),
          OutlinedButton(key: const Key('join-login'), onPressed: () => Navigator.pop(d, false), child: Text(s.t('joinHaveAccount'))),
        ]),
      ),
    );
    if (made == null || !mounted) return;
    _joinCode = code;
    if (made) return _openSignUp(kind: 'student', code: code);
    _goKey('account');
  }

  /// Logged in: home, or the class whose link brought them here.
  void _signedIn() {
    _go(0);
    final code = _joinCode;
    _joinCode = '';
    if (code.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && widget.state.user != null) _joinClass(code, ''); });
  }

  /// Search: what a result opens goes through the same door as every other link.
  void _openSearch() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchPage(state: widget.state, open: _openLink)));
  }

  Future<void> _openNotices() async {
    final src = noticeSourceFor(widget.state, _live, _demo);
    if (src == null) return;
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoticesPage(state: widget.state, source: src, openLink: _openLink)));
  }

  /// A product page of the website, full screen with its own Back button (Tutors, Compete, Schools, Explore).
  void _openPage(String route, String title) {
    // these are the app's own, whoever asks for them
    if (route.startsWith('#signup') || route == '#my/home/family' || route == '#verify' || route == '#help') return _openLink(route, title);
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SitePage(state: widget.state, url: '${AppConfig.siteUrl}/$route', title: title, builder: widget.siteBuilder)));
  }

  /// A link to one book. Without the app's own reader, or for a book this list does not have, the website's page opens.
  Future<void> _readBook(String id, String hash, String title) async {
    final shelf = widget.state.books;
    if (id == 'device') { Navigator.of(context).popUntil((r) => r.isFirst); _goKey('books'); return; }
    Book? b;
    if (shelf != null) {
      try { b = (await widget.books.load()).where((x) => x.id == id && x.readable).firstOrNull; } catch (_) {}
    }
    if (!mounted) return;
    b == null ? _openPage(hash, title.isEmpty ? widget.state.t('openBooks') : title) : openReader(context, widget.state, b, openSite: _openPage, openLink: _openLink);
  }

  /// Opens any address: a notification link, a poster, a message. The shared route table says whether the app has its own screen for it;
  /// if not, the website page opens inside the app. An address that is not one of ours (another site, another scheme) opens nothing.
  void _openLink(String link, [String title = '']) {
    final l = _routes.resolve(link);
    if (l == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.state.t('linkUnknown'))));
      return;
    }
    void toRoot() => Navigator.of(context).popUntil((r) => r.isFirst);
    switch (l.app) {
      case 'home': toRoot(); _go(0);
      case 'labs': toRoot(); _goKey('labs');
      case 'learn' when widget.state.user?.role == 'student' && RegExp(r'^my/(home/)?family').hasMatch(l.route):
        // on a student's own account this page is the code that links a parent
        showCodeFor(context, _school, widget.state.user!.id, widget.state.user!.fullName);
      case 'learn' when l.view == 'exams' && writesExams(widget.state.user):
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ExamDeskPage(doors: _examDoors)));
      case 'learn':
        toRoot();
        // A parent's or a teacher's own place stands where Learn would be.
        final role = widget.state.user?.role;
        if (_indexOf('learn') >= 0) {
          _goKey('learn');
          if (l.view != null) _learnRequests.value = ViewRequest(l.view!);
        } else if (l.view == 'lectures' && _indexOf('schedule') >= 0) {
          _goKey('schedule');
        } else if (role == 'parent') {
          _goKey('family');
        } else if (_indexOf('classes') >= 0) {
          _goKey('classes');
        } else {
          // Learn opens as a page of its own; it starts listening when it appears, so the view is asked for after it is built.
          _goKey('learn');
          final v = l.view;
          if (v != null) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _learnRequests.value = ViewRequest(v); });
        }
      case 'books': toRoot(); _goKey('books');
      case 'read': _readBook(l.args['id'] ?? '', l.hash, title);
      case 'account': toRoot(); _goKey('account');
      case 'sign-up': _openSignUp(kind: l.args['kind'] ?? '');
      case 'join-class': _joinClass((l.args['code'] ?? '').toUpperCase(), title);
      case 'tutors' || 'tutor-requests':
        if (_indexOf('tutors') < 0) {
          // Someone without a Tutors place in the bar: a tutor's own work is their Requests; the list of tutors is a page of its own.
          if (l.app == 'tutor-requests') return _openPage(l.hash, title.isEmpty ? widget.state.t('barTutors') : title);
          _pushTutors(Scaffold(appBar: AppBar(title: Text(widget.state.t('barTutors'))), body: SafeArea(child: TutorsTab(state: widget.state, source: _tutorSource, onSignIn: () => _goKey('account'), openSite: _openPage, onCourses: _openCourses))));
          return;
        }
        toRoot();
        _goKey('tutors');
        if (l.app == 'tutor-requests' && canAsk(widget.state.user)) _pushTutors(RequestsPage(state: widget.state, source: _tutorSource, openSite: _openPage));
      case 'family-school':
        // a parent's own place; anyone else's My school
        _openMySchool();
      case 'my-school': _openMySchool(l.args['place'] ?? '');
      case 'class-room':
        // members and the school's staff; a visitor logs in first
        if (widget.state.user == null && AppConfig.live) { toRoot(); _goKey('account'); return; }
        _classes.open(context, l.args['id'] ?? '');
      case 'portfolio':
        // a parent or a tutor has none: their own page of the app
        if (!hasPortfolio(widget.state.user)) { toRoot(); _goKey('account'); return; }
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PortfolioPage(state: widget.state, source: portfolioSource(), openLink: _openLink)));
      case 'earnings':
        // what a tutor earned; a family's own payments are the website's page
        if (widget.state.user?.role != 'tutor') return _openPage(l.hash, title.isEmpty ? widget.state.t('barTutors') : title);
        _pushTutors(EarningsPage(state: widget.state, tutors: _tutorSource, market: _market, fees: incomeSource(), openCourse: (id) => _openLink('#tutor-course/$id'), changed: () => _tutorsChanged.value++));
      case 'gradebook':
        if (!_marks) return _openPage(l.hash, title.isEmpty ? widget.state.t('gbTitlePage') : title);
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GradebookPage(state: widget.state, book: markBook())));
      case 'certificate-check':
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CertificateCheckPage(state: widget.state, source: levelSource(), code: l.args['code'] ?? '')));
      case 'marking':
        // A teacher has a Marking place in the bar; a school's admin, who may mark too, gets it as a page; anyone else the website's.
        if (_indexOf('marking') < 0 || _items[_indexOf('marking')].kind != BarKind.marking) {
          if (!_marks) return _openPage(l.hash, title.isEmpty ? widget.state.t('barMarking') : title);
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
              appBar: AppBar(title: Text(widget.state.t('barMarking'))),
              body: SafeArea(child: TeacherTab(state: widget.state, live: _liveTeacher, demo: _demoTeacher, markingOnly: true, openSite: _openLink, changed: _teachingChanged)))));
          return;
        }
        toRoot();
        _goKey('marking');
        _teachingChanged.value++;
      case 'school-reports':
        _openMySchool('reportcards');
      case 'school-people':
        final roster = _items.indexWhere((b) => b.kind == BarKind.roster);
        if (roster < 0) return _openMySchool();
        toRoot();
        _go(roster);
      case 'school-notices':
        // A school's staff have the board to write on; its students read the notices on My school.
        final board = _items.indexWhere((b) => b.kind == BarKind.board);
        if (board < 0) {
          if (!_school.staff || _school.schoolId.isEmpty) return _openMySchool();
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
              appBar: AppBar(title: Text(widget.state.t('barNotices'))), body: NoticesTab(state: widget.state, live: _liveBoard, demo: _demoBoard, openLink: _openLink))));
          return;
        }
        toRoot();
        _go(board);
      case 'tutor-inbox':
        // Only a tutor has the app's own requests screen; anyone else gets the website's page.
        if (_indexOf('requests') < 0) return _openPage(l.hash, title.isEmpty ? widget.state.t('barRequests') : title);
        toRoot();
        _goKey('requests');
        _tutorsChanged.value++;
      case 'tutor-chats':
        // A tutor has a place for messages; a family's are inside its requests.
        if (_indexOf('messages') >= 0) { toRoot(); _goKey('messages'); break; }
        if (!canAsk(widget.state.user)) return _openPage(l.hash, title.isEmpty ? widget.state.t('barMessages') : title);
        toRoot();
        _goKey('tutors');
        _pushTutors(RequestsPage(state: widget.state, source: _tutorSource, openSite: _openPage));
      case 'tutor':
        _pushTutors(TutorPage(state: widget.state, source: _tutorSource, username: l.args['username'] ?? '', onSignIn: () => _goKey('account'), openSite: _openPage, onCourses: _openCourses));
      case 'tutor-courses': _openCourses(null);
      case 'tutor-course': _pushTutors(TutorCoursePage(state: widget.state, market: _market, doors: _courseDoors, id: l.args['id'] ?? ''));
      case 'course-places':
        // Families only; a tutor or a teacher has no places of their own.
        if (!canAsk(widget.state.user)) return _openPage(l.hash, title.isEmpty ? widget.state.t('barTutors') : title);
        _openPlaces();
      case 'course':
        // The app shows a student's own courses with their lessons. Another tab of the course, and other people, get the website's page.
        final id = l.args['id'] ?? l.args['course'], tab = l.args['tab'];
        void web() => _openPage(l.hash, title.isEmpty ? widget.state.t('courses') : title);
        if (widget.state.user?.role != 'student' || !const {null, '', 'lectures'}.contains(tab)) return web();
        toRoot(); _goKey('learn');
        WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _learnRequests.value = ViewRequest('courses', courseId: id, lessonId: l.args['lesson'], otherwise: web); });
      case 'course-edit':
        // whoever may write a course; the database refuses the others
        final id = l.args['id'] ?? '', role = widget.state.user?.role;
        if (role != 'tutor' && !_marks) return _openPage(l.hash, title.isEmpty ? widget.state.t('courses') : title);
        if (id == 'new') return role == 'tutor' ? _openTeaching() : _openSchoolCourses();
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CourseEditPage(state: widget.state, id: id, openSite: _openPage)));
      case 'teaching-courses':
        if (widget.state.user?.role != 'tutor') return _openPage(l.hash, title.isEmpty ? widget.state.t('barTutors') : title);
        _openTeaching();
      case 'schools': _openSchools();
      case 'explore': _openExplore(l.route == 'blog' ? 'stories' : l.args['tab'] == 'clubs' ? 'clubs' : 'feed');
      case 'club': (l.args['post'] ?? '').isEmpty ? _exploreDoors.club(context, l.args['slug'] ?? '') : _exploreDoors.post(context, l.args['post']!);
      case 'story': _exploreDoors.story(context, l.args['id'] ?? '');
      case 'school-site':
        // its own pages, club pages and the like are the website's
        if (!const {null, '', 'news', 'join'}.contains(l.args['sub'])) return _openPage(l.hash, title.isEmpty ? widget.state.t('school') : title);
        _openSchools(l.args['slug']);
      case 'certificates':
        // A learner's own; a visitor signs in first, and anyone else has the website's page.
        if (!const {'student', 'pending'}.contains(widget.state.user?.role)) return _openPage(l.hash, title.isEmpty ? widget.state.t('compCerts') : title);
        _openLevels();
      case 'compete': _openCompete(tab: l.args['tab']);
      case 'competition': _openCompete(id: l.args['id']);
      case 'notifications': _openNotices();
      case 'exam-edit' || 'exam-results' || 'students' || 'student':
        // Teachers have these in the app. The Supademy team works on every school at once, on the website.
        if (!writesExams(widget.state.user)) return _openPage(l.hash, title.isEmpty ? widget.state.t('dkExams') : title);
        final id = l.args['id'] ?? '';
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => switch (l.app) {
              'exam-edit' => ExamEditPage(doors: _examDoors, id: id == 'new' ? '' : id),
              'exam-results' => ExamResultsPage(doors: _examDoors, id: id),
              'student' => _studentPage(id),
              _ => StudentsPage(state: widget.state, desk: studentDesk(), openResults: _examDoors.results),
            }));
      case 'public-profile' || 'project' || 'lab-report' || 'person-stories' || 'story-form':
        final id = Uri.decodeComponent(l.args['id'] ?? l.args['user'] ?? '');
        if (l.app == 'story-form' && !const {'student', 'teacher', 'admin', 'educator'}.contains(widget.state.user?.role)) return _openExplore('stories');
        if (l.app == 'story-form' && id.isEmpty) { _exploreDoors.write(context); return; }
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => switch (l.app) {
              'public-profile' => ProfilePage(doors: _publicDoors, username: id),
              'project' => ProjectPage(doors: _publicDoors, id: id),
              'lab-report' => ReportPage(doors: _publicDoors, id: id),
              'person-stories' => PersonStoriesPage(doors: _publicDoors, username: id),
              _ => StoryByLink(doors: _publicDoors, id: id),
            }));
      case 'ai-studio':
        if (widget.state.user == null) { toRoot(); _goKey('account'); return; }
        if (!aiRoles.contains(widget.state.user!.role)) return _openPage(l.hash, title.isEmpty ? widget.state.t('aiTitle') : title);
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AiStudioPage(state: widget.state, desk: aiDesk(() => widget.state.t('aiDemo')))));
      case 'look': _push(LookPage(state: widget.state));
      case 'sponsor': _openSponsor();
      case 'help': Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HelpPage(state: widget.state, openLink: _openLink)));
      case 'tutoring-steps': Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TutoringStepsPage(state: widget.state, onFind: () => _openLink('#tutors'))));
      default: _openPage(l.hash, title.isEmpty ? l.route : title);
    }
  }

  PublicDoors get _publicDoors => PublicDoors(state: widget.state, source: publicPages(), explore: _exploreDoors, openLink: _openLink, openSite: _openPage);
  late final ExamDoors _examDoors = ExamDoors(state: widget.state, desk: examDesk(), classroom: classroom(() => widget.state.user),
      openStudent: (c, id) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => _studentPage(id))));
  Widget _studentPage(String id) => StudentPage(state: widget.state, desk: studentDesk(), id: id, openResults: _examDoors.results);

  /// Back goes: back inside a website page, then to Home, then out of the app.
  Future<void> _onBack() async {
    final b = _back[_items[_tab].key]?.tryBack;
    if (b != null && await b()) return;
    if (_tab != 0) return _go(0);
    await SystemNavigator.pop();
  }

  /// The screen for one place of the bar.
  Widget _body(BarItem b, int i) {
    final s = widget.state;
    switch (b.kind) {
      case BarKind.home:
        return HomeTab(state: s, go: _goKey, open: _openLink, openCompete: _openCompete);
      case BarKind.learn:
        return _learnTab();
      case BarKind.family:
        return FamilyTab(state: s, live: _liveFamily, demo: _demoFamily, fees: _fees());
      case BarKind.school:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return SchoolTab(state: s, live: _liveFamily, demo: _demoFamily, openSite: _openPage, openLink: _openLink);
      case BarKind.classes:
        return TeacherTab(state: s, live: _liveTeacher, demo: _demoTeacher, classes: _classes, openSite: _openLink, openCourses: _openSchoolCourses, changed: _teachingChanged, onToMark: (n) { _badge('classes', n); _badge('marking', n); });
      case BarKind.marking:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return TeacherTab(state: s, live: _liveTeacher, demo: _demoTeacher, markingOnly: true, openSite: _openLink, changed: _teachingChanged, onToMark: (n) { _badge('classes', n); _badge('marking', n); });
      case BarKind.reports:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return ReportsTab(state: s, live: _liveTeacher, demo: _demoTeacher, openLink: _openLink);
      case BarKind.schedule:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return ScheduleTab(openEarnings: () => _openLink('#my/tutors/payments'), openRecord: _recordLesson, state: s, live: _liveDiary, demo: _demoDiary, tutors: _tutorSource, openSite: _openPage, openCourse: (id) => _pushTutors(TutorCoursePage(state: widget.state, market: _market, doors: _courseDoors, id: id)), changed: _tutorsChanged, onSessions: () => _tutorsChanged.value++);
      case BarKind.roster:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return PeopleTab(state: s, live: _liveRoster, demo: _demoRoster, school: _school);
      case BarKind.board:
        if (!_visited.contains(i)) return const SizedBox.shrink();   // read when first opened
        return NoticesTab(state: s, live: _liveBoard, demo: _demoBoard, openLink: _openLink);
      case BarKind.tutors:
        // Read only when first opened: the list is a call to the server, and many visits never look for a tutor.
        if (!_visited.contains(i)) return const SizedBox.shrink();
        return TutorsTab(state: s, source: _tutorSource, onSignIn: () => _goKey('account'), openSite: _openPage, changed: _tutorsChanged, onWaiting: (n) => _badge('tutors', n), onCourses: _openCourses, onPlaces: _openPlaces);
      case BarKind.inbox:
        if (!_visited.contains(i)) return const SizedBox.shrink();
        return TutorInboxTab(state: s, source: _tutorSource, changed: _tutorsChanged, onWaiting: (n) => _badge('requests', n), onSessions: () => _tutorsChanged.value++, onCourses: _openTeaching);
      case BarKind.chats:
        if (!_visited.contains(i)) return const SizedBox.shrink();
        return TutorChatsTab(state: s, source: _tutorSource, changed: _tutorsChanged);
      case BarKind.labs:
        return _labsTab;
      case BarKind.account:
        return AccountTab(onRecord: _recordLesson, state: s, people: _exploreDoors.source, onSignedIn: _signedIn, openSite: _openPage, openLink: _openLink);
      case BarKind.portal:
        return MySchoolPage(key: ValueKey('portal-${s.user?.id}'), doors: _school, embedded: true);
      case BarKind.schools:
        return SchoolsPage(state: s, source: schoolDirectory(), page: _schoolPage, onBring: () => _openSignUp(kind: 'school'), embedded: true);
      case BarKind.site:
        if (!_visited.contains(i)) return const SizedBox.shrink();
        final back = _back.putIfAbsent(b.key, SiteBack.new);
        return widget.siteBuilder('${AppConfig.siteUrl}/${b.route}', s, back);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final item = _items[_tab];
    // IndexedStack keeps each place alive, so a lab you opened is still there when you come back.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _onBack(); },
      child: Scaffold(
        appBar: _TopBar(
          home: item.kind == BarKind.home,
          title: item.kind == BarKind.home ? 'Supademy' : s.t(item.label),
          state: s,
          notices: noticeSourceFor(s, _live, _demo),
          openNotices: _openNotices,
          openSearch: _openSearch,
          onShare: const {BarKind.site, BarKind.tutors, BarKind.schools}.contains(item.kind) && shareUrlFor('${AppConfig.siteUrl}/${item.route}') != null
              ? (bc) => _sharePage(button: bc, state: s, pageUrl: '${AppConfig.siteUrl}/${item.route}', back: _back.putIfAbsent(item.key, SiteBack.new), title: s.t(item.label))
              : null,
        ),
        body: SafeArea(
          child: Column(children: [
            if (s.offlineNow != null) ValueListenableBuilder<bool>(
              valueListenable: s.offlineNow!,
              builder: (context, offline, _) => offline ? _OfflineBanner(text: s.t('offlineBanner')) : const SizedBox.shrink(),
            ),
            UnsentBanner(state: s),
            Expanded(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
                child: IndexedStack(index: _tab, children: [for (var i = 0; i < _items.length; i++) KeyedSubtree(key: _places.putIfAbsent(_items[i].key, GlobalKey.new), child: _body(_items[i], i))]),
              ),
            ),
          ]),
        ),
        bottomNavigationBar: ValueListenableBuilder<Map<String, int>>(
          valueListenable: _badges,
          // Five words share the width of the phone. Very large text would break them in the middle, so the bar's
          // words grow only as far as they still fit; everything above the bar grows in full.
          builder: (context, badges, _) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: MediaQuery.sizeOf(context).width < 360 ? 1.0 : 1.15,
            child: BottomBar(selected: _tab, count: _items.length, child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _go,
              destinations: [for (final b in _items) _destination(s, b, badges[b.key] ?? 0)],
            )),
          ),
        ),
      ),
    );
  }

  NavigationDestination _destination(AppState s, BarItem b, int waiting) {
    Widget icon(IconData d) => waiting > 0
        ? Badge(label: Text(waiting > 99 ? '99+' : '$waiting'), child: Icon(d))
        : Icon(d);
    final label = s.t(b.label);
    return NavigationDestination(
      icon: icon(b.icon),
      selectedIcon: icon(b.selectedIcon),
      label: label,
      tooltip: waiting > 0 ? '$label, $waiting ${s.t('barWaiting')}' : label,
    );
  }
}

/// The bar across the top: the Supademy mark, where you are, the notification bell for a signed-in person, and the language.
/// Shown while what is on screen is the saved copy, because the network did not answer.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: const Key('offline-banner'),
      width: double.infinity,
      color: cs.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Icon(Icons.cloud_off, size: 18, color: cs.onSecondaryContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSecondaryContainer))),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget implements PreferredSizeWidget {
  const _TopBar({required this.title, required this.state, required this.notices, required this.openNotices, required this.openSearch, this.onShare, this.home = false});
  /// Home shows Supademy's mark and name.
  final bool home;
  final String title;
  final AppState state;

  /// Where the bell reads from; null hides the bell (connected but not signed in).
  final NoticeSource? notices;
  final Future<void> Function() openNotices;

  /// Opens search across tutors, courses, competitions, books, schools and clubs.
  final VoidCallback openSearch;

  /// Shares the page this place shows when anybody can open it; null (no button) for a person's own pages and for native screens.
  final void Function(BuildContext button)? onShare;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return AppBar(
      toolbarHeight: 56,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 16,
      title: Row(children: [
        // the mark stands beside Supademy's own name; every other place has its name alone, large
        if (home) ...[const SupademyMark(size: 32), const SizedBox(width: 9)],
        Expanded(
          child: Semantics(
            header: true,
            child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: home ? const SupademyName() : Text(title, maxLines: 1, style: tt.headlineMedium)),
          ),
        ),
      ]),
      actions: [IconButtonTheme(data: IconButtonThemeData(style: IconButton.styleFrom(backgroundColor: cs.surfaceContainerLow, fixedSize: const Size.square(40), iconSize: 21)), child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (onShare != null)
          Builder(builder: (bc) => IconButton(key: const Key('share-page'), tooltip: state.t('shareLabel'), icon: const Icon(Icons.ios_share), onPressed: () => onShare!(bc))),
        IconButton(key: const Key('open-search'), tooltip: state.t('search'), icon: const Icon(Icons.search), onPressed: openSearch),
        if (notices != null) NoticeBell(key: ValueKey('bell-${state.user?.id}'), state: state, source: notices!, onOpen: openNotices),
        IconButton(key: const Key('open-preferences'), tooltip: state.t('langTheme'), icon: const Icon(Icons.language), onPressed: () => showPreferences(context, state)),
        const SizedBox(width: 8),
      ]))],
    );
  }
}

/// Shares a page of the website through the phone's share sheet, only when anybody can open it. The address is read again from the
/// embedded page when it can say (the person may have moved on), and [button] gives the sheet its place on a tablet.
Future<void> _sharePage({required BuildContext button, required AppState state, required String pageUrl, required SiteBack back, required String title}) async {
  final m = ScaffoldMessenger.of(button);
  HapticFeedback.selectionClick();
  Rect? origin;
  final box = button.findRenderObject();
  if (box is RenderBox && box.hasSize) origin = box.localToGlobal(Offset.zero) & box.size;
  String? now;
  try { now = await back.currentUrl?.call(); } catch (_) {}
  final url = shareUrlFor(now ?? pageUrl);
  if (url == null) { m.showSnackBar(SnackBar(content: Text(state.t('shareNone')))); return; }
  try {
    await state.sharer.share('$title\n$url', subject: title, origin: origin);
  } catch (_) {
    m.showSnackBar(SnackBar(content: Text(state.t('shareFailed'))));
  }
}

/// A website page opened from Home. The bar's arrow, and the phone's Back button, first go back inside the page, then leave it.
class SitePage extends StatefulWidget {
  const SitePage({super.key, required this.state, required this.url, required this.title, required this.builder});
  final AppState state;
  final String url, title;
  final SiteBuilder builder;
  @override
  State<SitePage> createState() => _SitePageState();
}

class _SitePageState extends State<SitePage> {
  final _back = SiteBack();
  bool _bigNote = true;

  /// "Open on my computer": a note in the person's own notifications that opens this page on a computer (no email, nothing leaves Supademy).
  Future<void> _sendToComputer() async {
    final s = widget.state, m = ScaffoldMessenger.of(context);
    HapticFeedback.selectionClick();
    String? now;
    try { now = await _back.currentUrl?.call(); } catch (_) {}
    try {
      await s.tools.sendToMyComputer(handoffLinkFor(now ?? widget.url));
      m.showSnackBar(SnackBar(content: Text(s.t('sentToComputer'))));
    } catch (_) {
      m.showSnackBar(SnackBar(content: Text(s.t('sendFailed'))));
    }
  }

  /// "Share": the website's address of this page, through the phone's share sheet, only for pages anybody can open.
  Future<void> _share(BuildContext button) =>
      _sharePage(button: button, state: widget.state, pageUrl: widget.url, back: _back, title: widget.title);

  Future<void> _onBack() async {
    final b = _back.tryBack;
    if (b != null && await b()) return;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) { if (!didPop) _onBack(); },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(tooltip: widget.state.t('back'), icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22), onPressed: _onBack),
            title: Text(widget.title),
            actions: [
              if (shareUrlFor(widget.url) != null)
                Builder(builder: (bc) => IconButton(key: const Key('share-page'), tooltip: widget.state.t('shareLabel'), icon: const Icon(Icons.ios_share), onPressed: () => _share(bc))),
              if (widget.state.user != null || widget.state.tools.isDemo)
                IconButton(key: const Key('send-to-computer'), tooltip: widget.state.t('sendToComputer'), icon: const Icon(Icons.computer_outlined), onPressed: _sendToComputer),
            ],
          ),
          body: SafeArea(child: Column(children: [
            if (_bigNote && wantsBigScreen(widget.url) && MediaQuery.sizeOf(context).shortestSide < 600) Material(
              key: const Key('big-note'),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
                child: Row(children: [
                  Expanded(child: Text(widget.state.t('bigNote'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSecondaryContainer))),
                  IconButton(key: const Key('big-note-close'), tooltip: widget.state.t('close'), icon: const Icon(Icons.close, size: 20), onPressed: () => setState(() => _bigNote = false)),
                ]),
              ),
            ),
            Expanded(child: widget.builder(widget.url, widget.state, _back)),
          ])),
        ),
      );
}
