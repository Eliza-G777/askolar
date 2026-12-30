import 'dart:convert';

import 'package:flutter/services.dart';

/// The rules for a website page shown inside the app: which addresses stay in it, which files it asks for, and what it hands to the phone.
/// Nothing here draws anything, so every rule has a plain test (test/page_test.dart).

enum PageLink { here, outside, stop }

/// Where an address opens. [mainFrame] is false for a frame inside our page (a lecture video, a live class, a lab of another site) and, on
/// an iPhone, for a link that wants a new window: the phone asks again about that one with [mainFrame] true, before anything opens.
/// Only Supademy itself may take over the whole page. Other websites, mail and phone numbers open in the phone's own apps.
PageLink pageLink(String url, {required bool mainFrame, required String home}) {
  final u = Uri.tryParse(url);
  if (u == null) return PageLink.stop;
  if (!mainFrame) return const {'https', 'about', 'data', 'blob'}.contains(u.scheme) ? PageLink.here : PageLink.stop;
  if (u.scheme == 'https' && u.host == home && u.userInfo.isEmpty) return PageLink.here;
  if ((u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty) return PageLink.outside;
  return const {'mailto', 'tel', 'sms'}.contains(u.scheme) ? PageLink.outside : PageLink.stop;
}

/// May a page open a question box in the app? Ours may, and so may a student's own page in the code lesson, which has no address
/// (about:srcdoc). A frame of another website may not: its words would look like Supademy's.
bool mayAsk(String url, {required String home}) {
  if (url.isEmpty) return true;
  final u = Uri.tryParse(url);
  return u != null && (u.scheme == 'about' || (u.scheme == 'https' && u.host == home));
}

const _imageTypes = {'png', 'jpg', 'jpeg', 'webp', 'gif', 'heic', 'heif', 'bmp'};

/// What a page's file button accepts, from its `accept` list: "image/*", "application/pdf", ".pdf" (or nothing: any file).
class WantedFiles {
  const WantedFiles({required this.photos, required this.files, this.mimeTypes = const [], this.extensions = const []});
  /// Photos fit, so the camera and the gallery are offered.
  final bool photos;
  /// Something other than photos fits, so the phone's files are offered.
  final bool files;
  final List<String> mimeTypes, extensions;

  factory WantedFiles.of(List<String> accept) {
    final all = [for (final a in accept) for (final p in a.split(',')) if (p.trim().isNotEmpty) p.trim().toLowerCase()];
    if (all.isEmpty || all.contains('*/*')) return const WantedFiles(photos: true, files: true);
    bool image(String t) => t.startsWith('image/') || (t.startsWith('.') && _imageTypes.contains(t.substring(1)));
    return WantedFiles(
      photos: all.any(image),
      files: !all.every(image),
      mimeTypes: [for (final t in all) if (t.contains('/')) t],
      extensions: [for (final t in all) if (t.startsWith('.') && t.length > 1) t.substring(1)],
    );
  }
}

/// The name of the line on which our own pages talk to the app.
const pageLine = 'SupademyPhone';

/// The largest file a page may hand over. Certificates and mark sheets are far smaller.
const maxPageFileBytes = 25 * 1024 * 1024;

/// Put into each of our pages. A web view can neither save a file a page makes nor print, and fails silently at both, so the page's files
/// (a mark sheet, a competition picture, "download my data") go to the app, which opens the phone's share sheet, and printing shows a note.
/// The file is taken from the page's own list of what it made, because pages let go of the address right after the tap.
const pageHelperScript = '''
(function(){
  if (window.__askolarPhone) return; window.__askolarPhone = 1;
  var tell = function(m){ try { $pageLine.postMessage(JSON.stringify(m)); } catch (e) {} };
  var made = new Map(), make = URL.createObjectURL, drop = URL.revokeObjectURL;
  URL.createObjectURL = function(b){ var u = make.call(URL, b); if (b instanceof Blob) made.set(u, b); return u; };
  URL.revokeObjectURL = function(u){ made.delete(u); return drop.call(URL, u); };
  var isFile = function(a){ return a && a.hasAttribute('download') && /^(blob|data):/.test(a.href); };
  var send = function(a){
    var name = a.getAttribute('download') || 'supademy', url = a.href, b = made.get(url);
    if (url.indexOf('data:') === 0) return tell({ kind: 'file', name: name, data: url });
    var read = function(x){ if (x.size > $maxPageFileBytes) return tell({ kind: 'fileFailed' });
      var f = new FileReader(); f.onload = function(){ tell({ kind: 'file', name: name, data: f.result }); }; f.onerror = function(){ tell({ kind: 'fileFailed' }); }; f.readAsDataURL(x); };
    if (b) read(b); else fetch(url).then(function(r){ return r.blob(); }).then(read).catch(function(){ tell({ kind: 'fileFailed' }); });
  };
  var click = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function(){ return isFile(this) ? send(this) : click.call(this); };
  document.addEventListener('click', function(e){ var a = e.target && e.target.closest && e.target.closest('a[download]'); if (isFile(a)) { e.preventDefault(); send(a); } }, true);
  window.print = function(){ tell({ kind: 'print' }); };
})();
''';

/// A file a page made, ready to hand to the phone.
class PageFile {
  const PageFile(this.name, this.type, this.bytes);
  final String name, type;
  final Uint8List bytes;
}

sealed class PageMessage {
  const PageMessage();
}

class PageHandsFile extends PageMessage {
  const PageHandsFile(this.file);
  final PageFile file;
}

class PageFileFailed extends PageMessage {
  const PageFileFailed();
}

class PagePrints extends PageMessage {
  const PagePrints();
}

/// Reads one message from a page. Null for anything unexpected: a page can send any text, so nothing in it is trusted.
PageMessage? readPageMessage(String text) {
  if (text.length > maxPageFileBytes * 1.4) return const PageFileFailed();
  try {
    final j = jsonDecode(text);
    if (j is! Map) return null;
    switch (j['kind']) {
      case 'print':
        return const PagePrints();
      case 'fileFailed':
        return const PageFileFailed();
      case 'file':
        final data = UriData.parse('${j['data']}');
        final bytes = data.contentAsBytes();
        if (bytes.isEmpty || bytes.length > maxPageFileBytes) return const PageFileFailed();
        return PageHandsFile(PageFile(safeFileName('${j['name']}'), data.mimeType, bytes));
    }
  } catch (_) {
    return const PageFileFailed();
  }
  return null;
}

/// A file name that cannot leave its folder or hide itself: no folders, no leading dots, at most 80 letters.
String safeFileName(String name) {
  var n = name.split(RegExp(r'[/\\]')).last.replaceAll(RegExp(r'[\x00-\x1f<>:"|?*]'), '').trim().replaceFirst(RegExp(r'^\.+'), '');
  if (n.length > 80) {
    final dot = n.lastIndexOf('.');
    final end = dot > 0 && n.length - dot <= 8 ? n.substring(dot) : '';
    n = n.substring(0, 80 - end.length) + end;
  }
  return n.isEmpty ? 'supademy' : n;
}

/// The two things only the phone itself can do for us (android/app/src/main/kotlin/.../MainActivity.kt).
class Phone {
  const Phone._();
  static const channel = MethodChannel('askolar/phone');

  /// Asks Android for the camera, the microphone or both, for a page that wants them. An iPhone asks by itself.
  static Future<bool> allow({required bool camera, required bool microphone}) async {
    try {
      return await channel.invokeMethod<bool>('allow', {'camera': camera, 'microphone': microphone}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Reads one sentence aloud and answers when it is finished: 'done', 'stopped', 'novoice' (none for this language) or 'none'. Android only.
  static Future<String> say(String text, {required String lang, double rate = 1}) async {
    try {
      return await channel.invokeMethod<String>('say', {'text': text, 'lang': lang, 'rate': rate}) ?? 'none';
    } catch (_) {
      return 'none';
    }
  }

  static Future<void> hush() async {
    try { await channel.invokeMethod<void>('hush'); } catch (_) {}
  }

  /// Opens Supademy's page in the phone's settings.
  static Future<bool> openSettings() async {
    try {
      return await channel.invokeMethod<bool>('settings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
