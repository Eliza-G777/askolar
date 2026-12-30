import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supademy_mobile/brand.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/looks.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';

/// Colours by language: each language has its own band and accent, and only the admin turns them on or off.
void main() {
  Future<AppState> state([Map<String, Object> kept = const {}]) async {
    SharedPreferences.setMockInitialValues(kept);
    final p = await SharedPreferences.getInstance();
    return AppState(DemoAuth(p), p);
  }

  test('each language brings its colours, English stays plain', () async {
    final s = await state();
    for (final (l, on) in const [(Lang.en, ''), (Lang.am, 'am'), (Lang.om, 'om'), (Lang.sw, 'sw')]) {
      s.lang = l;
      expect(s.look.tongue, on);
    }
  });

  test('the main colour stays, the accent changes, and both are readable', () {
    for (final b in Brightness.values) {
      final plain = supademyTheme(b);
      for (final MapEntry(key: k, value: v) in tongues.entries) {
        final t = supademyTheme(b, LookChoice(tongue: k)), shape = t.extension<LookShape>()!;
        expect(t.colorScheme.primary, plain.colorScheme.primary);
        expect(shape.band, v.$1);
        final x = shape.accent!.computeLuminance(), y = t.colorScheme.surface.computeLuminance();
        expect((x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05), greaterThan(4.5), reason: '$k $b');
      }
    }
  });

  test('another look, or a colour of one\'s own, comes first', () {
    expect(supademyTheme(Brightness.light, const LookChoice(skin: 'lake', tongue: 'am')).extension<LookShape>()!.band, isNull);
    expect(supademyTheme(Brightness.light, const LookChoice(color: Color(0xFF7A4523), tongue: 'am')).extension<LookShape>()!.band, isNull);
  });

  test('the admin\'s choice is read, and kept for when there is no network', () async {
    final s = await state();
    s.lang = Lang.om;
    s.readTongues = () async => ['am', 'sw'];
    await s.loadTongues();
    expect(s.look.tongue, '');
    final p = await SharedPreferences.getInstance(), again = AppState(DemoAuth(p), p)..lang = Lang.om;
    expect(again.look.tongue, '');
    again.readTongues = () async => throw const NoNetwork();
    await again.loadTongues();
    expect(again.look.tongue, '');
    again.readTongues = () async => null;   // never chosen: all of them
    await again.loadTongues();
    expect(again.look.tongue, 'om');
    again.readTongues = () async => [];
    await again.loadTongues();
    expect(again.tongueColours, isEmpty);
  });

  testWidgets('the band is drawn where there is one', (t) async {
    Future<int> count(String k) async {
      await t.pumpWidget(MaterialApp(theme: supademyTheme(Brightness.light, LookChoice(tongue: k)), home: const Scaffold(body: HeroCard(child: Text('x')))));
      await t.pumpAndSettle();
      return find.descendant(of: find.byType(FlagThread), matching: find.byType(ColoredBox)).evaluate().length;
    }

    expect(await count(''), 0);
    expect(await count('am'), 3);
    expect(await count('sw'), 24);
  });
}
