// Every place on every person's bottom bar, in the three languages, on a small phone with large text: nothing may
// overflow. Real fonts are used for Latin letters so the widths are close to a phone's.
import 'dart:io';

import 'package:askolar_mobile/i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AppBar, Card, IconButton, InkWell, NavigationBar, NavigationDestination, Tab, TabBar;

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
  await (FontLoader('Bricolage')..addFont(bytes('assets/fonts/Bricolage-ExtraBold.ttf'))).load();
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

  // the first few things that can be tapped open sheets and pages: each is scrolled through, then closed
  Future<int> openEach(WidgetTester t, Finder taps, void Function(int) name) async {
    var opened = 0;
    for (var k = 0; k < 5 && k < taps.evaluate().length; k++) {
      name(k);
      await t.tap(taps.at(k), warnIfMissed: false);
      await settle(t);
      if (!root(t).canPop()) continue;
      opened++;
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
      final before = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        final where = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(text)?.group(0) ?? '';
        found.add('$place: ${d.exceptionAsString().split('\n').first} $where');
      };
      try {
        for (final lang in Lang.values) {
          final s = await makeState(user: who.value);
          await s.setLang(lang);
          await boot(t, s);
          await t.binding.setSurfaceSize(const Size(320, 640));
          await t.pumpAndSettle();
          final places = t.widgetList<NavigationDestination>(find.byType(NavigationDestination)).length;
          expect(places, greaterThanOrEqualTo(4));
          for (var i = 0; i < places; i++) {
            place = '${lang.name} tab $i';
            await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byType(NavigationDestination)).at(i));
            await t.pumpAndSettle();
            opened += await openEach(t, onTopBar(), (k) => place = '${lang.name} tab $i, top button $k');
            opened += await openEach(t, inCards(), (k) => place = '${lang.name} tab $i, card $k');
            place = '${lang.name} tab $i';
            await scrollThrough(t);
            final tops = find.descendant(of: find.byType(TabBar).hitTestable(), matching: find.byType(Tab));
            for (var j = 0; j < tops.evaluate().length; j++) {
              place = '${lang.name} tab $i.$j';
              await t.tap(tops.at(j));
              await t.pumpAndSettle();
              opened += await openEach(t, inCards(), (k) => place = '${lang.name} tab $i.$j, card $k');
              place = '${lang.name} tab $i.$j';
              await scrollThrough(t);
            }
          }
        }
      } finally {
        FlutterError.onError = before;
      }
      expect(found, isEmpty, reason: found.join('\n'));
      expect(opened, greaterThan(0), reason: 'nothing was opened, so sheets and pages went unchecked');
      debugPrint('${who.key}: opened $opened sheets and pages');
    });
  }
}
