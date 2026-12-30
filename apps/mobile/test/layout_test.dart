// Every place on every person's bottom bar, and the sheets and pages behind it, on a small phone with large text.
// Nothing may overflow (all three languages, light and dark), and what can be tapped is at least 44 px, has a name a
// screen reader can say, and text stands out from its background. Real fonts are used for Latin letters so the
// widths are close to a phone's.
import 'dart:io';

import 'package:supademy_mobile/i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AppBar, Card, ThemeMode, IconButton, InkWell, NavigationBar, NavigationDestination, Tab, TabBar;

import 'app_test.dart' show boot, liya, makeState, person;

Future<void> loadFonts() async {
  Future<ByteData> bytes(String path) async => ByteData.sublistView(await File(path).readAsBytes());
  final sdk = Platform.environment['FLUTTER_ROOT'];
  final roboto = '$sdk/bin/cache/artifacts/material_fonts';
  if (sdk != null && File('$roboto/Roboto-Regular.ttf').existsSync()) {
    final l = FontLoader('Roboto');
    for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      if (File('$roboto/$f').existsSync()) l.addFont(bytes('$roboto/$f'));
    }
    await l.load();
  }
  final inter = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) { inter.addFont(bytes('assets/fonts/Inter-$w.ttf')); }
  await inter.load();
  await (FontLoader('NotoEthiopic')..addFont(bytes('assets/fonts/NotoEthiopic-Regular.ttf'))..addFont(bytes('assets/fonts/NotoEthiopic-Bold.ttf'))).load();
  await (FontLoader('Bricolage')..addFont(bytes('assets/fonts/Bricolage-ExtraBold.ttf'))).load();
}

/// The contrast rule, for the letters a test can draw. There is no Amharic font in a test run, so Ethiopic
/// letters come out as blank shapes and measure as faint whatever their real colour is. The colours are the
/// same in every language, so English and Afaan Oromoo cover them.
class _Readable extends MinimumTextContrastGuideline {
  const _Readable();
  @override
  bool shouldSkipNode(SemanticsData data) => super.shouldSkipNode(data) || RegExp('[\u1200-\u139F]').hasMatch('${data.label}${data.value}');
}

void main() {
  setUpAll(loadFonts);

  final people = {
    'visitor': null,
    'student': liya,
    'parent': person('parent'),
    'teacher': person('teacher', school: 'demo'),
    'tutor': person('tutor'),
    'school admin': person('teacher', admin: true, school: 'demo'),
  };

  // a simulation never stops moving, so wait a fixed while rather than for stillness
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  // lists build their rows as they come into view, so each place is scrolled to its end
  Future<void> scrollThrough(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
      if (list.evaluate().isEmpty) return;
      final position = t.state<ScrollableState>(list.first).position;
      if (position.pixels >= position.maxScrollExtent) return;
      position.jumpTo((position.pixels + 400).clamp(0, position.maxScrollExtent));
      await settle(t);
    }
  }

  NavigatorState root(WidgetTester t) => t.state<NavigatorState>(find.byType(Navigator).first);

  // A row half behind the bottom bar shows its paper and hardly its letters, so it measures as faint. Words that come out faint
  // are scrolled a little and measured again: they are only faint if they still are, or if they went out of sight.
  Future<bool> stillFaint(WidgetTester t, Evaluation first) async {
    Set<String> words(Evaluation e) => {for (final m in RegExp('(?:label|value): "([^"]*)"').allMatches(e.reason ?? '')) m[1]!};
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
    if (words(first).isEmpty || list.evaluate().isEmpty) return true;
    final position = t.state<ScrollableState>(list.first).position, was = position.pixels;
    final to = position.maxScrollExtent - was >= 40 ? was + 80 : was - 80;
    position.jumpTo(to.clamp(position.minScrollExtent, position.maxScrollExtent));
    await settle(t);
    final again = words(await const _Readable().evaluate(t));
    final faint = words(first).any((w) => again.contains(w) || find.text(w).hitTestable().evaluate().isEmpty);
    position.jumpTo(was);
    await settle(t);
    return faint;
  }

  // what is on screen now: big enough to tap, named, and readable
  Future<void> usable(WidgetTester t, Set<String> found, String place) async {
    for (final (name, rule) in [('tap target', iOSTapTargetGuideline), ('unnamed', labeledTapTargetGuideline), ('contrast', const _Readable())]) {
      final r = await rule.evaluate(t);
      if (!r.passed && (name != 'contrast' || await stillFaint(t, r))) found.add('$place: $name: ${r.reason}');
    }
  }

  // the first few things that can be tapped open sheets and pages: each is scrolled through, then closed
  Future<int> openEach(WidgetTester t, Finder taps, void Function(int) name, Future<void> Function() check) async {
    var opened = 0;
    for (var k = 0; k < 5 && k < taps.evaluate().length; k++) {
      name(k);
      await t.tap(taps.at(k), warnIfMissed: false);
      await settle(t);
      if (!root(t).canPop()) continue;
      opened++;
      await check();
      await scrollThrough(t);
      root(t).popUntil((r) => r.isFirst);
      await settle(t);
    }
    return opened;
  }

  Finder inCards() => find.descendant(of: find.byType(Card), matching: find.byWidgetPredicate((w) => w is InkWell && w.onTap != null)).hitTestable();
  Finder onTopBar() => find.descendant(of: find.byType(AppBar), matching: find.byType(IconButton)).hitTestable();

  for (final who in people.entries) {
    testWidgets('${who.key}: every tab fits a small phone with large text, in all three languages', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final found = <String>{};
      var place = '';
      var opened = 0;
      var mode = ThemeMode.light;
      final handle = t.ensureSemantics();
      Future<void> check() => usable(t, found, '${mode.name} $place');
      final before = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        final where = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(text)?.group(0) ?? '';
        found.add('$place: ${d.exceptionAsString().split('\n').first} $where');
      };
      try {
        for (final (lang, theme) in [for (final l in Lang.values) (l, ThemeMode.light), (Lang.en, ThemeMode.dark)]) {
          mode = theme;
          final s = await makeState(user: who.value);
          await s.setLang(lang);
          await s.setTheme(theme);
          await boot(t, s);
          await t.binding.setSurfaceSize(const Size(320, 640));
          await t.pumpAndSettle();
          final places = t.widgetList<NavigationDestination>(find.byType(NavigationDestination)).length;
          expect(places, greaterThanOrEqualTo(4));
          for (var i = 0; i < places; i++) {
            place = '${lang.name} tab $i';
            await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byType(NavigationDestination)).at(i));
            await t.pumpAndSettle();
            place = '${lang.name} tab $i';
            await check();
            opened += await openEach(t, onTopBar(), (k) => place = '${lang.name} tab $i, top button $k', check);
            opened += await openEach(t, inCards(), (k) => place = '${lang.name} tab $i, card $k', check);
            place = '${lang.name} tab $i';
            await scrollThrough(t);
            final tops = find.descendant(of: find.byType(TabBar).hitTestable(), matching: find.byType(Tab));
            for (var j = 0; j < tops.evaluate().length; j++) {
              place = '${lang.name} tab $i.$j';
              await t.tap(tops.at(j));
              await t.pumpAndSettle();
              opened += await openEach(t, inCards(), (k) => place = '${lang.name} tab $i.$j, card $k', check);
              place = '${lang.name} tab $i.$j';
              await scrollThrough(t);
            }
          }
        }
      } finally {
        handle.dispose();
        FlutterError.onError = before;
      }
      expect(found, isEmpty, reason: found.join('\n'));
      expect(opened, greaterThan(0), reason: 'nothing was opened, so sheets and pages went unchecked');
      debugPrint('${who.key}: opened $opened sheets and pages');
    });
  }
}
