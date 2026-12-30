import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../book_pack.dart';
import '../config.dart';
import '../models.dart';
import '../page_tools.dart';
import '../rules.dart';
import '../services.dart';
import '../state.dart';
import 'lab_page.dart';
import 'parts.dart';

/// Opens a book in the app's own reader. False when there is none (the web preview): the caller then opens the website's page.
bool openReader(BuildContext context, AppState state, Book book, {void Function(String route, String title)? openSite, void Function(String link, [String title])? openLink}) {
  final shelf = state.books;
  if (shelf == null) return false;
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReaderPage(state: state, shelf: shelf, book: book, openSite: openSite, openLink: openLink)));
  return true;
}

/// Lets somebody choose a PDF on the phone and copies it into the app. Null when they chose nothing.
Future<Book?> pickOwnBook(BookShelf shelf) async {
  const pdf = XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf']);
  final f = await openFile(acceptedTypeGroups: const [pdf]);
  return f == null ? null : shelf.addOwn(f.name, f.openRead(), await f.length());
}

/// One book, read as a story: the website's reader, running inside the app. The parts of the book, the AI help, the voice and the place
/// somebody stopped at are asked of the app and answered here.
class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key, required this.state, required this.shelf, required this.book, this.openSite, this.openLink, this.pick = pickOwnBook});
  final AppState state;
  final BookShelf shelf;
  final Book book;
  final void Function(String route, String title)? openSite;
  final void Function(String link, [String title])? openLink;
  final Future<Book?> Function(BookShelf shelf) pick;
  @override
  State<ReaderPage> createState() => ReaderPageState();
}

class ReaderPageState extends State<ReaderPage> {
  late final WebViewController _c;
  bool _ready = false, _failed = false, _dark = false, _started = false;
  Timer? _patience;
  AppState get _s => widget.state;
  BookShelf get _shelf => widget.shelf;
  bool get _phoneSpeaks => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('SupademyReader', onMessageReceived: (m) => told(m.message))
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) => r.url.startsWith(readHome) || r.url.startsWith('about:') || r.url.startsWith('data:') || r.url.startsWith('blob:') ? NavigationDecision.navigate : NavigationDecision.prevent));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _dark = Theme.of(context).brightness == Brightness.dark;
    _c.setBackgroundColor(_paper).ignore();
    _load();
  }

  /// The reader's own paper, day or night, so nothing flashes while it opens.
  Color get _paper => _dark ? const Color(0xFF14171F) : const Color(0xFFFFFDF8);

  Future<void> _load() async {
    _patience?.cancel();
    _patience = Timer(const Duration(seconds: 25), () { if (mounted && !_ready) setState(() => _failed = true); });
    try {
      final html = await _shelf.pack.page(widget.book, lang: _s.lang.name, dark: _dark, memory: _shelf.memory, voice: _phoneSpeaks, user: _s.user);
      if (mounted) await _c.loadHtmlString(html, baseUrl: readHome);
    } catch (e) {
      debugPrint('The reader did not open: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  /// A message from the reader. Nothing in it is trusted: a wrong shape is ignored.
  @visibleForTesting
  Future<void> told(String text) async {
    try {
      final m = (jsonDecode(text) as Map).cast<String, Object?>();
      switch (m['t']) {
        case 'memory':
          await _shelf.remember('${m['text']}');
        case _ when !mounted:
          return;
        case 'ready':
          _patience?.cancel();
          setState(() { _ready = true; _failed = false; });
        case 'error':
          debugPrint('Reader: ${m['text']}');
          if (!_ready) setState(() => _failed = true);
        case 'ask':
          await _answer((m['id'] as num).toInt(), '${m['call']}', m['args']);
        case 'hush':
          await Phone.hush();
        case 'close':
          Navigator.of(context).pop();
        case 'own':
          await _own();
        case 'link':
          final u = Uri.tryParse('${m['url']}');
          if (u != null && u.scheme == 'https') await launchUrl(u, mode: LaunchMode.externalApplication);
        case 'go':
          final link = '#${m['route']}', id = '${m['route']}', pack = _s.labPack;
          if (pack != null && pack.has(id)) {
            // the lab lies over the book: closing it comes back to the same line
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabPage(state: _s, pack: pack, id: id, title: widget.book.title, openSite: widget.openSite)));
          } else if (appLink.hasMatch(link)) {
            widget.openLink?.call(link);
          }
      }
    } catch (e) {
      debugPrint('The reader said something unexpected: $e');
    }
  }

  Future<void> _own() async {
    try {
      final b = await widget.pick(_shelf);
      if (b == null || !mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ReaderPage(state: _s, shelf: _shelf, book: b, openSite: widget.openSite, openLink: widget.openLink, pick: widget.pick)));
    } catch (e) {
      debugPrint('The PDF did not open: $e');
      if (mounted) toast(context, _s.t('rdNoFile'));
    }
  }

  Future<void> _answer(int id, String call, Object? args) async {
    var ok = true;
    Object? value;
    try {
      value = await answer(call, args);
    } catch (e) {
      ok = false;
      value = switch (e) {
        NoNetwork() => {'text': call == 'ai' ? 'You are offline. Connect to the internet and try again.' : 'No internet. The parts of this book you have already read open without it.', 'offline': true},
        BookRefused(:final text, :final status) => {'text': text, 'status': status},
        ActionFailure() => {'text': e.message, 'status': 400},
        _ => {'text': 'The book could not be fetched. Try again in a minute.', 'status': 502},
      };
    }
    if (mounted) await _c.runJavaScript('STEM.appReply($id,$ok,${jsonEncode(value)})');
  }

  /// What the reader may ask, and nothing else.
  @visibleForTesting
  Future<Object?> answer(String call, Object? args) async {
    switch (call) {
      case 'part':
        final a = args as Map, n = a['part'] as int;
        // only the book that is open, whatever the page asks for
        if (a['id'] != widget.book.id || n < 0 || n > 700) throw const BookRefused('Bad request', 400);
        final p = await _shelf.part(widget.book, n);
        return {'size': p.size, 'b64': base64Encode(p.bytes)};
      case 'count':
        return _shelf.counted('$args', widget.book);
      case 'names':
        return _shelf.files.names();
      case 'drop':
        return _shelf.tidy('$args');
      case 'ai':
        if (!AppConfig.live) throw BookRefused(_s.t('rdAiDemo'), 503);
        final token = Supabase.instance.client.auth.currentSession?.accessToken;
        if (token == null) throw const BookRefused('Log in to use the AI help. Everything else in the reader works without an account.', 401);
        return _shelf.door.ai((args as Map).cast<String, Object?>(), token: token);
      case 'say':
        final a = args as Map;
        final said = await Phone.say('${a['text']}', lang: '${a['lang']}', rate: (a['rate'] as num? ?? 1).toDouble());
        if (said == 'novoice') throw BookRefused(_s.t('rdNoVoice'), 404);
        if (said == 'none') throw const BookRefused('This device cannot read aloud.', 404);
        return said;
    }
    throw const BookRefused('Not available in the app', 400);
  }

  Future<void> _back() async {
    try {
      await _c.runJavaScript('STEM.appBack()').timeout(const Duration(milliseconds: 600));
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _patience?.cancel();
    if (_phoneSpeaks) Phone.hush().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _failed || !_ready,
        onPopInvokedWithResult: (gone, _) { if (!gone) _back(); },
        child: Scaffold(
          backgroundColor: _failed ? null : _paper,
          // the reader has its own bar, with the button that closes the book
          appBar: _failed ? AppBar(title: Text(widget.book.title, maxLines: 1, overflow: TextOverflow.ellipsis)) : null,
          body: SafeArea(
            child: Stack(children: [
              if (!_failed) WebViewWidget(controller: _c),
              if (!_ready && !_failed) const Center(child: CircularProgressIndicator()),
              if (_failed) Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_s.t('rdNoStart'), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: () { setState(() { _failed = _ready = false; }); _load(); }, child: Text(_s.t('retry'))),
                if (widget.openSite != null && !widget.book.id.startsWith('device-')) TextButton(onPressed: () { final go = widget.openSite!; Navigator.of(context).pop(); go(widget.book.readRoute, widget.book.title); }, child: Text(_s.t('rdOnSite'))),
              ]))),
            ]),
          ),
        ),
      );
}
