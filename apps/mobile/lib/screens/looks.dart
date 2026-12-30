import 'package:material_ui/material_ui.dart';

import '../looks.dart';
import '../state.dart';
import '../theme.dart';
import 'preferences.dart' show ThemeChoice;

/// The colours anybody can choose for what can be pressed, the same as on the website.
const lookColours = [0xFF2546D2, 0xFF0B6E75, 0xFF2F6B1F, 0xFFB3380A, 0xFFBE185D, 0xFF5B3FC4, 0xFF7A4523, 0xFF334155];

String lookName(AppState s, Look l) => s.t('look_${l.id}');

/// The looks as small pictures, with "as before" first.
class LookPicker extends StatelessWidget {
  const LookPicker({super.key, required this.state, required this.value, required this.first, required this.onPick});
  final AppState state;
  final String value;
  /// The words for "none of my own".
  final String first;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, dark = Theme.of(context).brightness == Brightness.dark;
    Widget one(String id, String name, Look? l) {
      final on = value == id, t = l == null ? null : dark ? l.night : l.day;
      return Semantics(
        button: true, selected: on, label: name, excludeSemantics: true, onTap: () => onPick(id),
        child: InkWell(
          key: Key('look-pick-${id.isEmpty ? 'none' : id}'),
          borderRadius: BorderRadius.circular(kRound),
          onTap: () => onPick(id),
          child: Container(
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(kRound), border: Border.all(color: on ? cs.primary : cs.outlineVariant, width: on ? 3 : 1)),
            child: Column(children: [
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: t?.page ?? cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(8), border: Border.all(color: t?.line ?? cs.outlineVariant)),
                child: t == null
                    ? Center(child: Icon(Icons.auto_awesome_outlined, size: 20, color: cs.onSurfaceVariant))
                    : Row(children: [
                        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(height: 5, color: t.ink),
                          const SizedBox(height: 5),
                          FractionallySizedBox(widthFactor: .6, child: Container(height: 5, color: t.quiet)),
                        ])),
                        const SizedBox(width: 8),
                        Container(width: 26, height: 18, decoration: BoxDecoration(color: t.brand, borderRadius: BorderRadius.circular(5))),
                      ]),
              ),
              const SizedBox(height: 6),
              Text(name, textAlign: TextAlign.center, style: tt.labelMedium?.copyWith(fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
            ]),
          ),
        ),
      );
    }

    final all = [one('', first, null), for (final l in looks) one(l.id, lookName(state, l), l)];
    return LayoutBuilder(builder: (context, room) {
      final n = (room.maxWidth / (112 * MediaQuery.textScalerOf(context).scale(1))).floor().clamp(2, 6);
      return Column(children: [
        for (var i = 0; i < all.length; i += n)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var j = i; j < i + n; j++) ...[if (j > i) const SizedBox(width: 10), Expanded(child: j < all.length ? all[j] : const SizedBox.shrink())],
            ]),
          ),
      ]);
    });
  }
}

/// Straight, as the look has them, or round.
class CornerChoice extends StatelessWidget {
  const CornerChoice({super.key, required this.state, required this.value, required this.onPick});
  final AppState state;
  final String value;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (v, k) in const [('square', 'lkSquare'), ('', 'lkAsLook'), ('round', 'lkRound')])
          ChoiceChip(key: Key('corners-${v.isEmpty ? 'look' : v}'), label: Text(state.t(k)), selected: value == v, onSelected: (_) => onPick(v)),
      ]);
}

/// A person's own look: everything shows at once, and it is kept on this phone only.
class LookPage extends StatelessWidget {
  const LookPage({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final s = state, tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
          Widget head(String k) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Semantics(header: true, child: Text(s.t(k), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))));
          return Scaffold(
            appBar: AppBar(title: Text(s.t('lkTitle'))),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              head('lkDay'),
              ThemeChoice(state: s),
              head('lkLook'),
              LookPicker(state: s, value: s.skin, first: s.t(s.schoolLook == null ? 'lkSite' : 'lkSchool'), onPick: (v) => s.setLook(skin: v)),
              head('lkColour'),
              Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                ChoiceChip(key: const Key('accent-none'), label: Text(s.t('lkFrom')), selected: s.accent == null, onSelected: (_) => s.setLook(accent: 0)),
                for (final (i, c) in lookColours.indexed)
                  Semantics(
                    button: true, selected: s.accent == c, label: s.t('lkColourN').replaceFirst('{n}', '${i + 1}'), excludeSemantics: true, onTap: () => s.setLook(accent: c),
                    child: InkWell(
                      key: Key('accent-$i'), customBorder: const CircleBorder(), onTap: () => s.setLook(accent: c),
                      child: Container(width: 48, height: 48, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: s.accent == c ? cs.onSurface : cs.outlineVariant, width: s.accent == c ? 3 : 1)),
                          child: s.accent == c ? const Icon(Icons.check, color: Colors.white) : null),
                    ),
                  ),
              ]),
              head('lkCorners'),
              CornerChoice(state: s, value: s.corners, onPick: (v) => s.setLook(corners: v)),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('lkTry'), style: tt.titleLarge),
                    const SizedBox(height: 6),
                    Text(s.t('lkTryText')),
                    const SizedBox(height: 14),
                    Wrap(spacing: 10, runSpacing: 8, children: [FilledButton(onPressed: () {}, child: Text(s.t('lkMain'))), OutlinedButton(onPressed: () {}, child: Text(s.t('lkOther')))]),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(key: const Key('look-reset'), onPressed: s.resetLook, child: Text(s.t('lkBack'))),
              const SizedBox(height: 8),
              Text(s.t('lkKept'), textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          );
        },
      );
}
