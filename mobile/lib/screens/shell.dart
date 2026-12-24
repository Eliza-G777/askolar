import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../services.dart';
import '../state.dart';
import 'account.dart';
import 'books.dart';
import 'home.dart';
import 'learn.dart';
import 'site_tab.dart';

/// Lets the Back button go back inside an embedded website page before it leaves the tab.
class SiteBack {
  Future<bool> Function()? tryBack;
}

/// Builds the embedded website pages. Tests replace it, because a real web view needs a phone.
typedef SiteBuilder = Widget Function(String url, AppState state, SiteBack back);

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder, this.liveWork, this.demoWork});
  final AppState state;
  final BookSource books;
  final SchoolWorkSource? liveWork, demoWork;
  final SiteBuilder siteBuilder;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _tab = 0;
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
    final site = AppConfig.siteUrl;
    // IndexedStack keeps each tab alive, so a lab you opened is still there when you come back.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _onBack(); },
      child: Scaffold(
        body: SafeArea(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
            child: IndexedStack(index: _tab, children: [
              HomeTab(state: s, go: _go),
              widget.siteBuilder('$site/#labs', s, _back[1]!),
              LearnTab(state: s, live: widget.liveWork ?? LiveSchoolWork(), demo: widget.demoWork ?? DemoSchoolWork(), onLogin: () => _go(4)),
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
            NavigationDestination(icon: const Icon(Icons.school_outlined), selectedIcon: const Icon(Icons.school), label: s.t('learn')),
            NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: s.t('books')),
            NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s.t('account')),
          ],
        ),
      ),
    );
  }
}
