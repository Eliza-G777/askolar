import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../services.dart';
import '../state.dart';
import 'account.dart';
import 'books.dart';
import 'compete.dart';
import 'home.dart';
import 'labs.dart';
import 'family.dart';
import 'learn.dart';
import 'notices.dart';
import 'teacher.dart';
import 'site_tab.dart';

/// Lets the Back button go back inside an embedded website page before it leaves the tab.
class SiteBack {
  Future<bool> Function()? tryBack;
}

/// Builds the embedded website pages. Tests replace it, because a real web view needs a phone.
typedef SiteBuilder = Widget Function(String url, AppState state, SiteBack back);

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork, this.liveNotices, this.demoNotices, this.liveCompete, this.liveFamily, this.demoFamily, this.liveTeacher, this.demoTeacher, this.demoCompete, this.loadSims});
  final AppState state;
  final BookSource books;
  final SchoolWorkSource? liveWork, demoWork;
  final NoticeSource? liveNotices, demoNotices;
  final CompeteSource? liveCompete, demoCompete;
  final FamilySource? liveFamily, demoFamily;
  final TeacherSource? liveTeacher, demoTeacher;
  final Future<String> Function()? loadSims;
  final SiteBuilder siteBuilder;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _tab = 0;
  late final FamilySource _liveFamily = widget.liveFamily ?? LiveFamily();
  late final FamilySource _demoFamily = widget.demoFamily ?? DemoFamily();
  late final TeacherSource _liveTeacher = widget.liveTeacher ?? LiveTeacher();
  late final TeacherSource _demoTeacher = widget.demoTeacher ?? DemoTeacher();
  late final SchoolWorkSource _liveWork = widget.liveWork ?? LiveSchoolWork();
  late final SchoolWorkSource _demoWork = widget.demoWork ?? DemoSchoolWork();
  final _back = {1: SiteBack()};
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i == _tab) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = i);
    _fade.forward(from: 0);
  }

  late final NoticeSource _live = widget.liveNotices ?? LiveNotices(), _demo = widget.demoNotices ?? DemoNotices();

  void _openCompete() {
    HapticFeedback.selectionClick();
    final src = competeSourceFor(widget.liveCompete ?? LiveCompete(), widget.demoCompete ?? DemoCompete());
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CompetePage(state: widget.state, source: src, openSite: _openPage)));
  }

  Future<void> _openNotices() async {
    final src = noticeSourceFor(widget.state, _live, _demo);
    if (src == null) return;
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoticesPage(state: widget.state, source: src, openLink: _openPage)));
  }

  /// A product page of the website, full screen with its own Back button (Tutors, Compete, Schools, Explore).
  void _openPage(String route, String title) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SitePage(state: widget.state, url: '${AppConfig.siteUrl}/$route', title: title, builder: widget.siteBuilder)));
  }

  /// Back goes: back inside a website page, then to Home, then out of the app.
  Future<void> _onBack() async {
    final b = _back[_tab]?.tryBack;
    if (b != null && await b()) return;
    if (_tab != 0) return _go(0);
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    // IndexedStack keeps each tab alive, so a lab you opened is still there when you come back.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _onBack(); },
      child: Scaffold(
        body: SafeArea(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
            child: IndexedStack(index: _tab, children: [
              HomeTab(state: s, go: _go, open: _openPage, notices: noticeSourceFor(s, _live, _demo), openNotices: _openNotices, openCompete: _openCompete),
              LabsTab(state: s, openSite: _openPage, load: widget.loadSims),
              if (s.user?.role == 'parent')
                FamilyTab(state: s, live: _liveFamily, demo: _demoFamily)
              else if (s.user?.role == 'teacher')
                TeacherTab(state: s, live: _liveTeacher, demo: _demoTeacher)
              else
                LearnTab(state: s, live: _liveWork, demo: _demoWork, onLogin: () => _go(4)),
              BooksTab(state: s, source: widget.books),
              AccountTab(state: s, onSignedIn: () => _go(0)),
            ]),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s.t('home')),
            NavigationDestination(icon: const Icon(Icons.science_outlined), selectedIcon: const Icon(Icons.science), label: s.t('labs')),
            if (s.user?.role == 'parent')
              NavigationDestination(icon: const Icon(Icons.family_restroom_outlined), selectedIcon: const Icon(Icons.family_restroom), label: s.t('family'))
            else if (s.user?.role == 'teacher')
              NavigationDestination(icon: const Icon(Icons.fact_check_outlined), selectedIcon: const Icon(Icons.fact_check), label: s.t('teach'))
            else
              NavigationDestination(icon: const Icon(Icons.school_outlined), selectedIcon: const Icon(Icons.school), label: s.t('learn')),
            NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: s.t('books')),
            NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s.t('account')),
          ],
        ),
      ),
    );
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
            leading: IconButton(tooltip: widget.state.t('back'), icon: const Icon(Icons.arrow_back), onPressed: _onBack),
            title: Text(widget.title),
          ),
          body: SafeArea(child: widget.builder(widget.url, widget.state, _back)),
        ),
      );
}
