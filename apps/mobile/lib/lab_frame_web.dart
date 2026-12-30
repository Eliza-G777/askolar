import 'dart:js_interop';
import 'dart:ui' show Color;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart' show HtmlElementView, Widget;
import 'package:web/web.dart' as web;

/// The browser preview: the lab runs in a frame that may run its scripts and nothing else (`sandbox`). It has no address of its own, so
/// it can read nothing of the app's, and the app listens only to this frame.
class LabFrame {
  LabFrame(this._told) {
    ui_web.platformViewRegistry.registerViewFactory(_name, (int _) => _frame);
    web.window.addEventListener('message', _heard);
  }
  static var _count = 0;
  final void Function(String message) _told;
  final _name = 'askolar-lab-${_count++}';
  final _frame = (web.document.createElement('iframe') as web.HTMLIFrameElement)
    ..setAttribute('sandbox', 'allow-scripts')
    ..title = 'Lab'
    ..style.border = '0'
    ..style.width = '100%'
    ..style.height = '100%';
  late final Widget view = HtmlElementView(viewType: _name);
  late final JSFunction _heard = ((web.MessageEvent e) {
    final data = e.data;
    if (e.source.strictEquals(_frame.contentWindow).toDart && data.isA<JSString>()) _told((data as JSString).toDart);
  }).toJS;

  /// Stands in for what the phone's web view gives the page: a line to the app, and a place to keep things while the lab is open.
  static const _line = '<script>(()=>{const keep=()=>{const m={};return{getItem:k=>k in m?m[k]:null,setItem:(k,v)=>{m[k]=String(v)},removeItem:k=>{delete m[k]}}};'
      "for(const n of['localStorage','sessionStorage']){try{window[n].length}catch(e){Object.defineProperty(window,n,{value:keep()})}}"
      "window.SupademyLab={postMessage:m=>parent.postMessage(m,'*')};addEventListener('message',e=>{if(e.source===parent&&typeof e.data==='string')(0,eval)(e.data)})})()</script>";

  void background(Color c) => _frame.style.backgroundColor = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  Future<void> load(String html) async => _frame.srcdoc = html.replaceFirst('<head>', '<head>$_line').toJS;
  Future<void> run(String script) async => _frame.contentWindow?.postMessage(script.toJS, '*'.toJS);
  void dispose() => web.window.removeEventListener('message', _heard);
}
