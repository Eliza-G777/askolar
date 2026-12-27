import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../config.dart';
import '../handoff.dart';
import '../page_tools.dart';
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
///
/// A phone gives a page inside an app much less than a browser does, and most of what is missing fails without a word: questions
/// (`confirm`, `prompt`), file buttons and the microphone on Android, saving a file and printing. All of them are answered here.
class SiteTab extends StatefulWidget {
  const SiteTab({super.key, required this.url, required this.state, required this.back, this.load, this.openOutside});
  final String url;
  final AppState state;
  final SiteBack back;
  /// How the page is loaded; the test on a real phone puts a small page of its own here, so it never visits the live site.
  final Future<void> Function(WebViewController c)? load;
  /// Opens an address in the phone's other apps; tests watch it.
  final Future<void> Function(Uri u)? openOutside;
  @override
  State<SiteTab> createState() => _SiteTabState();
}

class _SiteTabState extends State<SiteTab> with WidgetsBindingObserver {
  late final WebViewController _c;
  bool _failed = false, _loading = true;
  /// The address the phone last said it is showing.
  Uri? _now;
  bool get _ours => _now != null && isOurPage(_now!, AppConfig.siteHost);
  Timer? _renew;
  String _reloaded = '';

  /// One sign-in: gives this page the person's login when it is one of ours (handoff.dart). The page is reloaded at most once per
  /// address, and only when the login was not there in time for the page's own start-up.
  Future<void> _giveLogin(String pageUrl, {bool reload = false}) async {
    if (!AppConfig.live) return;
    try {
      final session = await widget.state.auth.handoffSession();
      if (session == null) return;
      final js = handoffScript(Uri.parse(pageUrl), siteHost: AppConfig.siteHost, supabaseUrl: AppConfig.supabaseUrl, session: session, nowSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000);
      if (js == null) return;
      final changed = (await _c.runJavaScriptReturningResult(js)).toString().contains('changed');
      if (changed && reload && _reloaded != pageUrl) {
        _reloaded = pageUrl;
        await _c.reload();
      }
    } catch (_) {}
  }

  /// The page follows the app's language, theme and data saving. Once it has them, a choice made on the page itself stays, until the
  /// app's own choice changes.
  String _look = '';
  void _giveLook(String url, {bool done = false}) {
    final s = widget.state, look = '${s.lang.name} ${s.themeMode.name} ${s.lowData}', page = Uri.tryParse(url);
    if (look == _look || page == null) return;
    final js = lookScript(page, siteHost: AppConfig.siteHost, lang: s.lang.name, theme: s.themeMode == ThemeMode.system ? 'auto' : s.themeMode.name, lowData: s.lowData);
    if (js == null) return;
    if (done) _look = look;
    _c.runJavaScript(js).catchError((_) {});
  }

  /// Notes which page is showing, and teaches one of our own to hand its files to the app. Sent twice (start and end of loading); the second time it does nothing.
  void _help(String url) {
    _now = Uri.tryParse(url);
    if (_ours) _c.runJavaScript(pageHelperScript).catchError((_) {});
  }

  Future<void> _load() => widget.load?.call(_c) ?? _c.loadRequest(Uri.parse(widget.url));

  Future<void> _outside(Uri u) async {
    final open = widget.openOutside;
    if (open != null) return open(u);
    var ok = false;
    try { ok = await launchUrl(u, mode: LaunchMode.externalApplication); } catch (_) {}
    if (!ok) _say('cannotOpen');   // a phone with no mail app, for example
  }

  void _say(String key, {bool settings = false}) {
    if (!mounted) return;
    final s = widget.state;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      persist: false,
      content: Text(s.t(key)),
      action: settings ? SnackBarAction(label: s.t('alSettings'), onPressed: Phone.openSettings) : null,
    ));
  }

  // The page's own questions. The page waits for the answer, so there always is one, even when the screen is gone.
  // The page itself may always ask, because only our own pages are ever shown; a frame inside it only when mayAsk says so.
  Future<bool> _mayAsk(String url) async {
    if (!mounted) return false;
    if (mayAsk(url, home: AppConfig.siteHost)) return true;
    final now = await _c.currentUrl();
    // A page the app wrote itself has no address on Android: the phone calls it about:blank, and no website can get there (pageLink stops it).
    if ((now == url || now == 'about:blank') && mounted) return true;
    debugPrint('A question was not shown: asked by ${url.split('?').first}, page ${now?.split('?').first}');
    return false;
  }

  Future<void> _alert(JavaScriptAlertDialogRequest r) async {
    if (!await _mayAsk(r.url) || !mounted) return;
    await showDialog<void>(context: context, builder: (c) => AlertDialog(
      content: SingleChildScrollView(child: Text(r.message)),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(widget.state.t('okay')))],
    ));
  }

  Future<bool> _confirm(JavaScriptConfirmDialogRequest r) async {
    if (!await _mayAsk(r.url) || !mounted) return false;
    return await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      content: SingleChildScrollView(child: Text(r.message)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(widget.state.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(widget.state.t('okay'))),
      ],
    )) ?? false;
  }

  Future<String> _prompt(JavaScriptTextInputDialogRequest r) async {
    if (!await _mayAsk(r.url) || !mounted) return '';
    return await showDialog<String>(context: context, builder: (_) => _PageQuestion(text: r.message, start: r.defaultText ?? '', state: widget.state)) ?? '';
  }

  /// A page wants the camera or the microphone (a voice note, a live class). Android asks the person once; an iPhone asks by itself.
  /// Only while the page is one of ours: a frame inside it can ask only when our page lets it.
  Future<void> _media(WebViewPermissionRequest r) async {
    var yes = false;
    try {
      final camera = r.types.contains(WebViewPermissionResourceType.camera), mic = r.types.contains(WebViewPermissionResourceType.microphone);
      final known = r.types.length == (camera ? 1 : 0) + (mic ? 1 : 0);
      if (_ours && known && (camera || mic)) {
        yes = await Phone.allow(camera: camera, microphone: mic);
        if (!yes) _say('pageNoMedia', settings: true);
      }
    } catch (_) {}
    await (yes ? r.grant() : r.deny());
  }

  /// A page's file button on Android (an iPhone has its own menu). Answers with the addresses of the files, none when the person changed their mind.
  Future<List<String>> _files(FileSelectorParams p) async {
    final want = WantedFiles.of(p.acceptTypes), many = p.mode == FileSelectorMode.openMultiple;
    final from = p.isCaptureEnabled && want.photos ? 'camera' : (want.photos ? await _askWhere(want) : 'files');
    try {
      final got = switch (from) {
        'camera' => [?await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2000, maxHeight: 2000, imageQuality: 80)],
        'photos' => many ? await ImagePicker().pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 80)
            : [?await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 80)],
        'files' => await _pickFiles(want, many),
        _ => const <XFile>[],
      };
      return [for (final f in got) File(f.path).uri.toString()];
    } catch (_) {
      _say(from == 'files' ? 'cannotOpen' : 'photoNoAccess');
      return const [];
    }
  }

  Future<List<XFile>> _pickFiles(WantedFiles want, bool many) async {
    final groups = [if (want.mimeTypes.isNotEmpty || want.extensions.isNotEmpty) XTypeGroup(mimeTypes: want.mimeTypes, extensions: want.extensions)];
    return many ? openFiles(acceptedTypeGroups: groups) : [?await openFile(acceptedTypeGroups: groups)];
  }

  Future<String?> _askWhere(WantedFiles want) async {
    if (!mounted) return null;
    final s = widget.state;
    return showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(s.t('photoTake')), onTap: () => Navigator.pop(c, 'camera')),
      ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(s.t('photoChoose')), onTap: () => Navigator.pop(c, 'photos')),
      if (want.files) ListTile(leading: const Icon(Icons.folder_outlined), title: Text(s.t('fileChoose')), onTap: () => Navigator.pop(c, 'files')),
      const SizedBox(height: 8),
    ])));
  }

  /// A page made a file, or wants to print.
  Future<void> _fromPage(JavaScriptMessage m) async {
    if (!_ours || !mounted) return;
    switch (readPageMessage(m.message)) {
      case PagePrints():
        _say('pageNoPrint');
      case PageFileFailed():
        _say('pageFileFailed');
      case PageHandsFile(:final file):
        await handOverFile(context, widget.state, file);
      case null:
        break;
    }
  }

  Future<void> _renewLogin() async {
    final u = await _c.currentUrl();
    if (u != null) await _giveLogin(u);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _renewLogin();
  }

  @override
  void dispose() {
    _renew?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _renew = Timer.periodic(handoffCheckEvery, (_) => _renewLogin());
    final home = AppConfig.siteHost, android = defaultTargetPlatform == TargetPlatform.android;
    // On an iPhone a video plays in its place in the lesson instead of taking over the screen.
    final how = WebViewPlatform.instance is WebKitWebViewPlatform ? WebKitWebViewControllerCreationParams(allowsInlineMediaPlayback: true) : const PlatformWebViewControllerCreationParams();
    _c = WebViewController.fromPlatformCreationParams(how, onPermissionRequest: android ? _media : null)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setOnJavaScriptAlertDialog(_alert)
      ..setOnJavaScriptConfirmDialog(_confirm)
      ..setOnJavaScriptTextInputDialog(_prompt)
      ..addJavaScriptChannel(pageLine, onMessageReceived: _fromPage)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          switch (pageLink(r.url, mainFrame: r.isMainFrame, home: home)) {
            case PageLink.here:
              return NavigationDecision.navigate;
            case PageLink.outside:
              _outside(Uri.parse(r.url));
            case PageLink.stop:
          }
          return NavigationDecision.prevent;
        },
        onPageStarted: (url) { if (!mounted) return; setState(() { _loading = true; _failed = false; }); _giveLook(url); _help(url); _giveLogin(url); },
        onPageFinished: (url) { if (!mounted) return; setState(() => _loading = false); _giveLook(url, done: true); _help(url); _giveLogin(url, reload: true); },
        onWebResourceError: (e) { if (mounted && (e.isForMainFrame ?? true)) setState(() { _failed = true; _loading = false; }); },
      ));
    final p = _c.platform;
    if (p is AndroidWebViewController) p.setOnShowFileSelector(_files);
    if (p is WebKitWebViewController) p.setAllowsBackForwardNavigationGestures(true);   // a swipe from the edge goes back, as in Safari
    _load();
    widget.back.currentUrl = () => _c.currentUrl();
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
          FilledButton(onPressed: () { setState(() { _failed = false; _loading = true; }); _load(); }, child: Text(s.t('retry'))),
        ]))),
    ]);
  }
}

/// Opens the phone's share sheet for a file a page made: save it, send it or print it.
Future<void> handOverFile(BuildContext context, AppState state, PageFile file) async {
  try {
    final dir = Directory('${(await getTemporaryDirectory()).path}/page-files');
    if (await dir.exists()) await dir.delete(recursive: true);   // the last one was shared already
    await dir.create(recursive: true);
    final f = File('${dir.path}/${file.name}');
    await f.writeAsBytes(file.bytes);
    if (!context.mounted) return;
    final box = context.findRenderObject();
    await state.sharer.shareFile(f.path, type: file.type, origin: box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & Size(box.size.width, 1) : null);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(persist: false, content: Text(state.t('pageFileFailed'))));
  }
}

/// The box for a page's `prompt`: the question and one line to answer in.
class _PageQuestion extends StatefulWidget {
  const _PageQuestion({required this.text, required this.start, required this.state});
  final String text, start;
  final AppState state;
  @override
  State<_PageQuestion> createState() => _PageQuestionState();
}

class _PageQuestionState extends State<_PageQuestion> {
  late final _answer = TextEditingController(text: widget.start)..selection = TextSelection(baseOffset: 0, extentOffset: widget.start.length);

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.text),
          const SizedBox(height: 12),
          TextField(key: const Key('page-answer'), controller: _answer, autofocus: true, onSubmitted: (v) => Navigator.pop(context, v)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.state.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, _answer.text), child: Text(widget.state.t('okay'))),
        ],
      );
}

/// Called when the person signs out of the app: removes the login the website pages hold (and their saved page data and cookies),
/// so the next person to use the phone does not find it. Not for the web preview, which has no embedded pages.
Future<void> clearSitePageLogin() async {
  if (kIsWeb) return;
  final c = WebViewController();
  await c.clearLocalStorage();
  await c.clearCache();
  await WebViewCookieManager().clearCookies();
}
