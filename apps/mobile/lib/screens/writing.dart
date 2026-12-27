import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shows what a teacher typed on the website: headings, lists, quotes, bold, italic, code and secure links. Anything else stays as it was typed.
class Writing extends StatelessWidget {
  const Writing(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  static final _inline = RegExp(r'\*\*(.+?)\*\*|`([^`\n]+)`|\[([^\]\n]+)\]\((https://[^)\s]+)\)|(?<![\w*])\*(?=\S)([^*\n]+)(?<=\S)\*(?![\w*])');

  static List<InlineSpan> spans(BuildContext context, String line) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in _inline.allMatches(line)) {
      if (m.start > at) out.add(TextSpan(text: line.substring(at, m.start)));
      if (m[1] != null) {
        out.add(TextSpan(text: m[1], style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (m[2] != null) {
        out.add(TextSpan(text: m[2], style: const TextStyle(fontFamily: 'monospace')));
      } else if (m[3] != null) {
        final url = Uri.parse(m[4]!);
        out.add(WidgetSpan(
          alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic,
          child: Semantics(link: true, child: InkWell(
            onTap: () => launchUrl(url, mode: LaunchMode.externalApplication),
            child: Text(m[3]!, style: TextStyle(color: Theme.of(context).colorScheme.primary, decoration: TextDecoration.underline)),
          )),
        ));
      } else {
        out.add(TextSpan(text: m[5], style: const TextStyle(fontStyle: FontStyle.italic)));
      }
      at = m.end;
    }
    if (at < line.length) out.add(TextSpan(text: line.substring(at)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme, base = (style ?? tt.bodyLarge)?.copyWith(height: 1.5);
    final rows = <Widget>[], para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      rows.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text.rich(TextSpan(children: spans(context, para.join('\n'))), style: base)));
      para.clear();
    }

    for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight(), head = RegExp(r'^#{1,4}\s+(.+)').firstMatch(line), item = RegExp(r'^(\s*)([-*•]|\d+[.)])\s+(.+)').firstMatch(line), said = RegExp(r'^>\s?(.*)').firstMatch(line);
      if (line.trim().isEmpty) { flush(); continue; }
      if (head == null && item == null && said == null) { para.add(line); continue; }
      flush();
      if (head != null) {
        rows.add(Padding(padding: EdgeInsets.only(top: rows.isEmpty ? 0 : 6, bottom: 6), child: Semantics(header: true, child: Text.rich(TextSpan(children: spans(context, head[1]!)), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)))));
      } else if (item != null) {
        rows.add(Padding(
          padding: EdgeInsets.only(left: item[1]!.length >= 2 ? 18 : 0, bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ConstrainedBox(constraints: const BoxConstraints(minWidth: 20), child: Text(RegExp(r'\d').hasMatch(item[2]!) ? '${item[2]} ' : '•', style: base)),
            Expanded(child: Text.rich(TextSpan(children: spans(context, item[3]!)), style: base)),
          ]),
        ));
      } else {
        rows.add(Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: cs.outlineVariant, width: 3))),
          child: Text.rich(TextSpan(children: spans(context, said![1]!)), style: base),
        ));
      }
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}
