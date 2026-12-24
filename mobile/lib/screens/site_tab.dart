import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../state.dart';

Widget defaultSiteBuilder(String url, AppState state) => SiteTab(url: url, state: state);

/// An Askolar page (labs, classes) inside the app. Links to other websites open in the phone's browser,
/// so the in-app page can only show Askolar. The website asks for the login itself, as it does in a browser.
class SiteTab extends StatefulWidget {
  const SiteTab({super.key, required this.url, required this.state});
  final String url;
  final AppState state;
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
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Stack(children: [
      if (!_failed) WebViewWidget(controller: _c),
      if (_loading && !_failed) const LinearProgressIndicator(),
      if (_failed)
        Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('noConnection'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: () { setState(() { _failed = false; _loading = true; }); _c.loadRequest(Uri.parse(widget.url)); }, child: Text(s.t('retry'))),
        ]))),
    ]);
  }
}
