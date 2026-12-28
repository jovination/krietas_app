import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'flows/helpers.dart';
import 'shots/shots_test.dart' show screens;

/// No page can be dragged past its last item, on any screen.
void main() {
  setUpAll(loadFonts);
  for (final MapEntry(key: name, value: (role, route)) in screens.entries) {
    testWidgets('$name stops at its end', (t) async {
      final r = Robot(t);
      await r.open(role, route);
      final pages = t
          .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
          .where(
            (s) =>
                s.position.axis == Axis.vertical &&
                s.position.viewportDimension > 300,
          );
      if (pages.isNotEmpty) {
        final page = pages.first.position;
        for (var i = 0; i < 3; i++) {
          page.jumpTo(page.maxScrollExtent);
          await r.settle();
        }
        final box = pages.first.context.findRenderObject()! as RenderBox;
        final middle = box.localToGlobal(box.size.center(Offset.zero));
        final finger = await t.startGesture(middle);
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(0, -50));
          await t.pump(const Duration(milliseconds: 16));
          expect(page.pixels, lessThanOrEqualTo(page.maxScrollExtent + .5));
        }
        await finger.up();
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 40));
          expect(page.pixels, lessThanOrEqualTo(page.maxScrollExtent + .5));
        }
        // Only a page that refreshes can be pulled down past its top.
        page.jumpTo(0);
        await r.settle();
        if (find.byType(PullRefresh, skipOffstage: false).evaluate().isEmpty) {
          final pull = await t.startGesture(middle);
          for (var i = 0; i < 4; i++) {
            await pull.moveBy(const Offset(0, 50));
            await t.pump(const Duration(milliseconds: 16));
            expect(page.pixels, greaterThanOrEqualTo(-.5));
          }
          await pull.up();
        }
      }
      await r.settle();
      await r.close();
    });
  }
}
