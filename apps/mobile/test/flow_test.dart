// The small things that make moving around feel right: a place-holder while a list loads, one clear way out when it
// does not, and a tap on the current place that goes back to its top.
import 'package:supademy_mobile/brand.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, NavigationBar, Scaffold;

import 'app_test.dart' show boot, liya, makeState;

void main() {
  testWidgets('a loading list shows its shape and stands still', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Loading(rows: 3))));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('a failed load says what happened and can be tried again, on a small phone', (t) async {
    var again = 0;
    await t.binding.setSurfaceSize(const Size(320, 480));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: LoadError(text: 'Could not load your classes', again: 'Try again', onRetry: () => again++))));
    await t.tap(find.text('Try again'));
    expect(again, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping the place you are in goes back to its top', (t) async {
    await boot(t, await makeState(user: liya));
    // Home fits a phone without scrolling, so the screen is made short
    await t.binding.setSurfaceSize(const Size(400, 480));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpAndSettle();
    final scroller = find.byType(Scrollable).hitTestable().first;
    double offset() => t.state<ScrollableState>(scroller).position.pixels;
    await t.drag(scroller, const Offset(0, -400));
    await t.pumpAndSettle();
    expect(offset(), greaterThan(0));
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Home')));
    await t.pumpAndSettle();
    expect(offset(), 0);
  });
}
