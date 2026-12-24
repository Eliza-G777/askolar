import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../services.dart';
import '../state.dart';
import 'account.dart';
import 'books.dart';
import 'home.dart';
import 'site_tab.dart';

/// Builds the embedded website pages. Tests replace it, because a real web view needs a phone.
typedef SiteBuilder = Widget Function(String url, AppState state);

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state, required this.books, this.siteBuilder = defaultSiteBuilder});
  final AppState state;
  final BookSource books;
  final SiteBuilder siteBuilder;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final site = AppConfig.siteUrl;
    // IndexedStack keeps each tab alive, so a lab you opened is still there when you come back.
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: [
          HomeTab(state: s, go: _go),
          widget.siteBuilder('$site/#labs', s),
          widget.siteBuilder('$site/#my/academy', s),
          BooksTab(state: s, source: widget.books),
          AccountTab(state: s),
        ]),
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
    );
  }
}
