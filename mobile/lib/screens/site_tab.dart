import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../state.dart';
import 'shell.dart' show SiteBack;

Widget defaultSiteBuilder(String url, AppState state, SiteBack back) =>
    kIsWeb ? BrowserCard(url: url, state: state) : SiteTab(url: url, state: state, back: back);

/// On the web preview there is no embedded browser, so the page opens in a new browser tab instead.
class BrowserCard extends StatelessWidget {
  const BrowserCard({super.key, required this.url, required this.state});
  final String url;
  final AppState state;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.science_outlined, size: 44, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(state.t('labsDesc'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: () => launchUrl(Uri.parse(url)), icon: const Icon(Icons.open_in_new), label: Text(state.t('openSite'))),
          ]),
        ),
      );
}

/// An Askolar page (labs, classes) inside the app. Links to other websites open in the phone's browser,
/// so the in-app page can only show Askolar. The website asks for the login itself, as it does in a browser.
class SiteTab extends StatefulWidget {
  const SiteTab({super.key, required this.url, required this.state, required this.back});
  final String url;
  final AppState state;
  final SiteBack back;
  @override
  State<SiteTab> createState() => _SiteTabState();
}

class _SiteTabState extends State<SiteTab> {
  late final WebViewController _c;
  bool _failed = false, _loading = true;

  @override
  void initState() {
    super.initState();
    final home = Uri.parse(AppConfig.siteUrl).host;
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u != null && u.scheme == 'https' && u.host == home) return NavigationDecision.navigate;
          if (u != null && u.scheme == 'https') launchUrl(u, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
        onPageStarted: (_) => setState(() { _loading = true; _failed = false; }),
        onPageFinished: (_) => setState(() => _loading = false),
        onWebResourceError: (e) { if (e.isForMainFrame ?? true) setState(() { _failed = true; _loading = false; }); },
      ))
      ..loadRequest(Uri.parse(widget.url));
    widget.back.tryBack = () async {
      if (await _c.canGoBack()) {
        await _c.goBack();
        return true;
      }
      return false;
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Stack(children: [
      if (!_failed) WebViewWidget(controller: _c),
      if (_loading && !_failed) const LinearProgressIndicator(),
      if (!_failed) Positioned(right: 8, bottom: 8, child: IconButton.filledTonal(tooltip: s.t('reload'), icon: const Icon(Icons.refresh), onPressed: () { HapticFeedback.selectionClick(); _c.reload(); })),
      if (_failed)
        Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('noConnection'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: () { setState(() { _failed = false; _loading = true; }); _c.loadRequest(Uri.parse(widget.url)); }, child: Text(s.t('retry'))),
        ]))),
    ]);
  }
}
