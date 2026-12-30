import 'dart:convert';

import 'package:supademy_mobile/screens/photos.dart';
import 'package:supademy_mobile/screens/preferences.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('data saving is switched on in the settings and remembered', (t) async {
    final prefs = await SharedPreferences.getInstance(), s = AppState(OfflineAuth(), prefs);
    expect(s.lowData, isFalse);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showPreferences(c, s), child: const Text('go'))))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('low-data')));
    await t.tap(find.byKey(const Key('low-data')));
    await t.pumpAndSettle();
    expect(AppState(OfflineAuth(), prefs).lowData, isTrue);
  });

  testWidgets('with data saving a sent photo is fetched only after a tap; without it, at once', (t) async {
    var asked = 0;
    Widget strip(String? tap) => MaterialApp(home: Scaffold(body: PhotoStrip(key: UniqueKey(), paths: const ['a.jpg'], tapToLoad: tap, load: (_) async { asked++; return _dot; })));
    await t.pumpWidget(strip('Tap to load the photo'));
    await t.pump();
    expect(asked, 0);
    await t.tap(find.byIcon(Icons.download_outlined));
    await t.pump();
    await t.pump();
    expect(asked, 1);
    expect(find.byType(Image), findsOneWidget);
    await t.pumpWidget(strip(null));
    await t.pump();
    expect(asked, 2);
  });
}
