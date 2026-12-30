import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../state.dart';
import 'looks.dart';

/// Language and theme in one place. The top bar opens them as a sheet from the bottom, and Me shows the same two controls.
Future<void> showPreferences(BuildContext page, AppState state) => showModalBottomSheet<void>(
      context: page,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final heading = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(header: true, child: Text(state.t('language'), style: heading)),
                const SizedBox(height: 6),
                LanguageRows(state: state, onPicked: () => Navigator.of(sheet).pop()),
                const SizedBox(height: 14),
                Semantics(header: true, child: Text(state.t('theme'), style: heading)),
                const SizedBox(height: 8),
                ThemeChoice(state: state),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('open-look'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(state.t('lkTitle')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () { Navigator.of(sheet).pop(); Navigator.of(page).push(MaterialPageRoute<void>(builder: (_) => LookPage(state: state))); },
                ),
                DataSaver(state: state),
              ]),
            ),
          );
        },
      ),
    );

/// The word for a theme choice.
String themeKey(ThemeMode mode) => switch (mode) { ThemeMode.light => 'themeLight', ThemeMode.dark => 'themeDark', ThemeMode.system => 'themeSystem' };

/// One row for each language, written in that language, so it can be found without reading the current one.
class LanguageRows extends StatelessWidget {
  const LanguageRows({super.key, required this.state, this.onPicked});
  final AppState state;
  final VoidCallback? onPicked;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final l in Lang.values)
        ListTile(
          key: Key('lang-${l.name}'),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          selected: l == state.lang,
          selectedTileColor: cs.primaryContainer,
          selectedColor: cs.onPrimaryContainer,
          leading: ExcludeSemantics(
            child: Container(
              width: 38,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: l == state.lang ? cs.primary : cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(8)),
              child: Text(l.code, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: l == state.lang ? cs.onPrimary : cs.onSurfaceVariant)),
            ),
          ),
          title: Text(l.label),
          trailing: l == state.lang ? Icon(Icons.check, color: cs.primary) : null,
          onTap: () {
            state.setLang(l);
            onPicked?.call();
          },
        ),
    ]);
  }
}

/// For phones that pay for each megabyte.
class DataSaver extends StatelessWidget {
  const DataSaver({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        key: const Key('low-data'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        secondary: const Icon(Icons.data_saver_on_outlined),
        title: Text(state.t('lowData')),
        subtitle: Text(state.t('lowDataSub')),
        value: state.lowData,
        onChanged: state.setLowData,
      );
}

/// Light, dark, or follow the phone.
class ThemeChoice extends StatelessWidget {
  const ThemeChoice({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    ButtonSegment<ThemeMode> choice(ThemeMode value, IconData icon, String key) =>
        ButtonSegment(value: value, icon: Icon(icon, size: 18), label: Text(state.t(key), maxLines: 1, overflow: TextOverflow.ellipsis));
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        segments: [
          choice(ThemeMode.light, Icons.light_mode_outlined, 'themeLight'),
          choice(ThemeMode.dark, Icons.dark_mode_outlined, 'themeDark'),
          choice(ThemeMode.system, Icons.brightness_auto_outlined, 'themeSystem'),
        ],
        selected: {state.themeMode},
        onSelectionChanged: (v) => state.setTheme(v.first),
      ),
    );
  }
}
