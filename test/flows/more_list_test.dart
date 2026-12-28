import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final (role, route) in [
    (Role.creator, '/c'),
    (Role.creator, '/c/discover'),
    (Role.creator, '/c/campaigns'),
    (Role.creator, '/c/work'),
    (Role.creator, '/c/notifications'),
    (Role.creator, '/c/transactions'),
    (Role.brand, '/b'),
    (Role.brand, '/b/discover'),
    (Role.brand, '/b/campaigns'),
    (Role.brand, '/b/deliverables'),
    (Role.admin, '/a/users'),
    (Role.admin, '/a/transactions'),
    (Role.admin, '/a/discover'),
    (null, '/guest'),
  ]) {
    testWidgets('$route has an end', (t) async {
      final r = Robot(t);
      await r.open(role, route);
      ScrollPosition page() => t
          .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
          .map((s) => s.position)
          .where((p) => p.axis == Axis.vertical)
          .last;
      // The first pass measures parts that were not laid out before.
      for (var i = 0; i < 3; i++) {
        page().jumpTo(page().maxScrollExtent);
        await r.settle();
      }
      final end = page().maxScrollExtent;
      for (var i = 0; i < 4; i++) {
        page().jumpTo(page().maxScrollExtent);
        await r.settle();
      }
      expect(page().maxScrollExtent, end);
      expect(t.takeException(), isNull);
      await r.close();
    });
  }

  testWidgets('a long list grows only when asked', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: MoreList([for (var i = 1; i <= 14; i++) Text('row $i')]),
          ),
        ),
      ),
    );
    expect(find.text('row 10'), findsOneWidget);
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -900));
    await t.pumpAndSettle();
    expect(find.text('row 11'), findsNothing);
    await t.ensureVisible(find.text('Show more'));
    await t.tap(find.text('Show more'));
    await t.pumpAndSettle();
    expect(find.text('row 14'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
  });

  // A screen reader follows the list, also while another page covers it.
  testWidgets('home changes safely under an open story', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c');
    Future<void> frames() async {
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(t.takeException(), isNull);
    }

    Future<void> tap(String label) async {
      final text = find.text(label).hitTestable();
      final named = find
          .byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == label,
          )
          .hitTestable();
      await t.tap(text.evaluate().isEmpty ? named.last : text.last);
      await frames();
    }

    await frames();
    for (final x in ['Azania', 'Next campaign', 'See brief', 'Apply']) {
      await tap(x);
    }
    t.view.viewInsets = const FakeViewPadding(bottom: 330);
    await t.enterText(find.byType(EditableText).last, 'Bread with my mum.');
    await frames();
    FocusManager.instance.primaryFocus?.unfocus();
    t.view.viewInsets = FakeViewPadding.zero;
    await frames();
    for (final x in ['Send proposal', 'Next campaign', 'Next campaign']) {
      await tap(x);
    }
    await r.close();
  });
}
