import 'dart:ui' show Color;

import 'package:flutter/widgets.dart' show Widget;
import 'package:webview_flutter/webview_flutter.dart';

import 'lab_pack.dart' show labHome;

class LabFrame {
  LabFrame(void Function(String message) told) {
    _c
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('SupademyLab', onMessageReceived: (m) => told(m.message))
      // The page is inside the app. Anything else it could open is a link, and links are opened by the app.
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) => r.url.startsWith(labHome) || r.url.startsWith('about:') || r.url.startsWith('data:') ? NavigationDecision.navigate : NavigationDecision.prevent));
  }
  final _c = WebViewController();
  late final Widget view = WebViewWidget(controller: _c);
  void background(Color c) => _c.setBackgroundColor(c).ignore();
  Future<void> load(String html) => _c.loadHtmlString(html, baseUrl: labHome);
  Future<void> run(String script) => _c.runJavaScript(script);
  void dispose() {}
}
