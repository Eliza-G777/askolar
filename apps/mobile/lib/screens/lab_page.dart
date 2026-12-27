import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../lab_pack.dart';
import '../page_tools.dart';
import '../services.dart';
import '../state.dart';
import 'site_tab.dart' show handOverFile;

/// One lab from the pack: the website's own lab, running inside the app with no internet. Time spent goes to the student's account
/// ([LabLog]); projects, tables to download and links are answered here.
class LabPage extends StatefulWidget {
  const LabPage({super.key, required this.state, required this.pack, required this.id, required this.title, this.openSite});
  final AppState state;
  final LabPack pack;
  final String id, title;
  final void Function(String route, String title)? openSite;
  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  late final WebViewController _c;
  bool _ready = false, _failed = false, _onlyPicture = false, _dark = false, _started = false;
  Timer? _patience;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('AskolarLab', onMessageReceived: (m) => _told(m.message))
      // The page is inside the app. Anything else it could open is a link, and links are opened by the app.
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) => r.url.startsWith(labHome) || r.url.startsWith('about:') || r.url.startsWith('data:') ? NavigationDecision.navigate : NavigationDecision.prevent));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _dark = Theme.of(context).brightness == Brightness.dark;
    _c.setBackgroundColor(Theme.of(context).colorScheme.surface).ignore();
    _load();
  }

  Future<void> _load() async {
    _patience?.cancel();
    _patience = Timer(const Duration(seconds: 20), () { if (mounted && !_ready) setState(() => _failed = true); });
    try {
      final html = await widget.pack.page(widget.id, lang: _s.lang.name, dark: _dark, siteUrl: AppConfig.siteUrl, user: _s.user, sofar: _s.labTime.all[widget.id]);
      if (mounted) await _c.loadHtmlString(html, baseUrl: labHome);
    } catch (e) {
      debugPrint('The lab ${widget.id} did not open: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(persist: false, content: Text(text)));
  }

  /// A message from the lab. Nothing in it is trusted: a wrong shape is ignored.
  Future<void> _told(String text) async {
    try {
      final m = (jsonDecode(text) as Map).cast<String, Object?>();
      switch (m['t']) {
        case 'progress' when m['lab'] == widget.id:
          await _s.labTime.add(widget.id, '${m['subject']}', (m['seconds'] as num).round(), (m['interactions'] as num).round());
        case _ when !mounted:
          return;
        case 'ready':
          _patience?.cancel();
          setState(() { _ready = true; _failed = false; });
        case 'error':
          debugPrint('Lab ${widget.id}: ${m['text']}');
          if (!_ready) setState(() => _failed = true);
        case 'ask':
          await _answer((m['id'] as num).toInt(), '${m['call']}', m['args']);
        case 'copy':
          await Clipboard.setData(ClipboardData(text: '${m['text']}'));
          _say(_s.t('copied'));
        case 'file':
          final bytes = utf8.encode('${m['text']}');
          if (bytes.length > maxPageFileBytes) return _say(_s.t('pageFileFailed'));
          await handOverFile(context, _s, PageFile(safeFileName('${m['name']}'), '${m['type']}'.split(';').first, bytes));
        case 'site':
          final route = '${m['route']}';
          if (RegExp(r'^[A-Za-z0-9/_-]{1,80}$').hasMatch(route)) widget.openSite?.call('#$route', widget.title);
        case 'link':
          final u = Uri.tryParse('${m['url']}');
          if (u != null && u.scheme == 'https') await launchUrl(u, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Lab ${widget.id} said something unexpected: $e');
    }
  }

  Future<void> _answer(int id, String call, Object? args) async {
    var ok = true;
    Object? value;
    try {
      final who = _s.user;
      if (who == null) throw ActionFailure(_s.t('labSignIn'));
      value = await _s.labTime.desk.ask(who.id, call, args);
    } catch (e) {
      ok = false;
      value = e is NoNetwork ? _s.t('noConnection') : e is ActionFailure ? e.message : _s.t('loadError');
    }
    if (mounted) await _c.runJavaScript('STEM.appReply($id,$ok,${jsonEncode(value)})');
  }

  Future<void> _leave() async {
    // the seconds since the lab last reported are handed over before its page goes
    try {
      await _c.runJavaScript('window.STEM&&STEM.appStop&&STEM.appStop()').timeout(const Duration(milliseconds: 400));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _patience?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final site = widget.openSite;
    return PopScope(
      canPop: _failed || !_ready,
      onPopInvokedWithResult: (gone, _) { if (!gone) _leave(); },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (_ready) IconButton(
              key: const Key('lab-picture'), isSelected: _onlyPicture, tooltip: _s.t('labPicture'),
              icon: const Icon(Icons.fullscreen), selectedIcon: const Icon(Icons.fullscreen_exit),
              onPressed: () { setState(() => _onlyPicture = !_onlyPicture); _c.runJavaScript("document.body.classList.toggle('labpic',$_onlyPicture);dispatchEvent(new Event('resize'))"); },
            ),
            if (site != null) IconButton(key: const Key('lab-site'), tooltip: _s.t('labOnSite'), icon: const Icon(Icons.public), onPressed: () => site('#${widget.id}', widget.title)),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Stack(children: [
            if (!_failed) WebViewWidget(controller: _c),
            if (!_ready && !_failed) const Center(child: CircularProgressIndicator()),
            if (_failed) Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_s.t('labNoStart'), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () { setState(() { _failed = _ready = false; }); _load(); }, child: Text(_s.t('retry'))),
            ]))),
          ]),
        ),
      ),
    );
  }
}
