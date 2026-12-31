import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/brand/views/creator_filter_slider.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  creatorFilterFlows();
  accessibilityChecks();
  responsiveChecks();
}

void creatorFilterFlows() {
  flow(
    'creator ranges update during drag, apply, reopen and clear',
    Role.brand,
    '/b/discover',
    (r) async {
      final t = r.t;
      await r.tap('Filter creators');
      final sliders = find.byType(CreatorFilterSlider);
      expect(sliders, findsNWidgets(2));
      final er = find.byKey(const ValueKey(CreatorMetric.engagement));
      final box = t.getRect(er);
      final left = box.centerLeft + const Offset(21, 0);
      final right = box.centerRight - const Offset(21, 0);
      final drag = await t.startGesture(right);
      await drag.moveTo(
        Offset.lerp(left, right, 7 / CreatorMetric.engagement.openEnd)!,
      );
      await t.pump();
      expect(find.text('0% – 7%'), findsOneWidget);
      // The number comes from the API, a moment after the last change.
      expect(find.text('Show creators'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 300));
      await t.pump();
      expect(find.text('Show 5 creators'), findsOneWidget);
      await drag.up();

      final audience = t.getRect(
        find.byKey(const ValueKey(CreatorMetric.followers)),
      );
      final start = audience.centerLeft + const Offset(21, 0);
      final end = audience.centerRight - const Offset(21, 0);
      final lower = await t.startGesture(start);
      await lower.moveTo(
        Offset.lerp(start, end, 20 / CreatorMetric.followers.openEnd)!,
      );
      await t.pump();
      await lower.up();
      final upper = await t.startGesture(end);
      await upper.moveTo(
        Offset.lerp(start, end, 50 / CreatorMetric.followers.openEnd)!,
      );
      await t.pump();
      await upper.up();
      expect(find.text('20K – 50K'), findsOneWidget);
      await r.tap('Show 2 creators');
      r.sees('Neema');
      await r.tap('Filter creators');
      r.sees('20K – 50K');
      r.sees('0% – 7%');
      await r.tap('Clear');
      await r.tap('Filter creators');
      r.sees('Show 9 creators');
      r.sees('0% and up');
    },
  );

  flow(
    'thumbs clamp at both limits, meet and separate',
    Role.brand,
    '/b/discover',
    (r) async {
      final t = r.t;
      await r.tap('Filter creators');
      for (final slider in [
        find.byType(CreatorFilterSlider).first,
        find.byType(CreatorFilterSlider).last,
      ]) {
        final metric = t.widget<CreatorFilterSlider>(slider).metric;
        final rect = t.getRect(find.byKey(ValueKey(metric)));
        final left = rect.centerLeft + const Offset(21, 0);
        final right = rect.centerRight - const Offset(21, 0);
        final max = metric.limit;
        final lower = await t.startGesture(left);
        await lower.moveTo(right + const Offset(55, 0));
        await t.pump();
        expect(
          t.widget<CreatorFilterSlider>(slider).values,
          RangeValues(max, metric.openEnd),
        );
        await lower.up();
        final separate = await t.startGesture(
          Offset.lerp(left, right, max / metric.openEnd)!,
        );
        await separate.moveTo(left - const Offset(55, 0));
        await t.pump();
        await separate.up();
        expect(
          t.widget<CreatorFilterSlider>(slider).values,
          RangeValues(0, metric.openEnd),
        );
        final upper = await t.startGesture(right);
        await upper.moveTo(left - const Offset(55, 0));
        await t.pump();
        await upper.up();
        expect(
          t.widget<CreatorFilterSlider>(slider).values,
          const RangeValues(0, 0),
        );
      }
    },
  );
}

void accessibilityChecks() {
  testWidgets('filter sheet opens and adjusts with reduced motion', (t) async {
    t.view.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final r = Robot(t);
    await r.open(Role.brand, '/b/discover');
    await r.tap('Filter creators');
    t.semantics.decrease(find.semantics.byLabel('Maximum followers'));
    await t.pump();
    expect(find.text('0K – 100K'), findsOneWidget);
    expect(t.takeException(), isNull);
    await r.close();
  });
  testWidgets(
    'reduced motion, accessible values and one selection haptic per changed drag',
    (t) async {
      t.view.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        t.view.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var values = RangeValues(0, CreatorMetric.engagement.openEnd);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.light),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: StatefulBuilder(
                  builder: (_, set) => CreatorFilterSlider(
                    CreatorMetric.engagement,
                    values,
                    (next) => set(() => values = next),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final finder = find.byKey(const ValueKey(CreatorMetric.engagement));
      expect(t.getSize(finder).height, 48);
      final pills = t
          .widgetList<DecoratedBox>(
            find.descendant(of: finder, matching: find.byType(DecoratedBox)),
          )
          .where((w) => (w.decoration as BoxDecoration).boxShadow != null);
      expect(pills, hasLength(2));
      for (final pill in pills) {
        expect(t.getSize(find.byWidget(pill)), const Size(42, 28));
        final style = pill.decoration as BoxDecoration;
        expect(style.border, isNull);
        expect(
          style.boxShadow!.single,
          const BoxShadow(
            color: Color(0x1F000000),
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        );
      }
      t.semantics.decrease(find.semantics.byLabel('Maximum engagement rate'));
      await t.pump();
      expect(find.text('0% – 10%'), findsOneWidget);
      t.semantics.increase(find.semantics.byLabel('Maximum engagement rate'));
      await t.pump();
      expect(find.text('0% and up'), findsOneWidget);
      final rails = find.descendant(
        of: finder,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              (w.decoration as BoxDecoration).boxShadow == null,
        ),
      );
      expect(rails, findsNWidgets(2));
      expect(t.getSize(rails.first).height, 10);
      expect(t.getSize(rails.last).height, 10);
      final haptics = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final box = t.getRect(finder);
      final touch = await t.startGesture(box.centerLeft + const Offset(21, 0));
      final midpoint = Offset.lerp(
        box.centerLeft + const Offset(21, 0),
        box.centerRight - const Offset(21, 0),
        5 / CreatorMetric.engagement.openEnd,
      )!;
      await touch.moveTo(midpoint);
      await t.pump();
      expect(find.text('5% and up'), findsOneWidget);
      expect(haptics, isEmpty);
      await touch.up();
      await t.pump();
      expect(haptics.map((c) => c.arguments), [
        'HapticFeedbackType.selectionClick',
      ]);
      await t.tapAt(midpoint);
      await t.pump();
      expect(haptics, hasLength(1));
      t.semantics.increase(find.semantics.byLabel('Minimum engagement rate'));
      await t.pump();
      expect(
        t
            .widget<CreatorFilterSlider>(find.byType(CreatorFilterSlider).last)
            .values
            .start,
        greaterThan(5),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

void responsiveChecks() {
  testWidgets(
    'large text, RTL gestures and keyboard adjustment at compact width',
    (t) async {
      var values = const RangeValues(10, 100);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: StatefulBuilder(
                      builder: (_, set) => CreatorFilterSlider(
                        CreatorMetric.followers,
                        values,
                        (v) => set(() => values = v),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('10K – 100K'), findsOneWidget);
      final finder = find.byKey(const ValueKey(CreatorMetric.followers));
      final rail = t.getRect(finder);
      Offset point(double v) => Offset.lerp(
        rail.centerRight - const Offset(21, 0),
        rail.centerLeft + const Offset(21, 0),
        v / CreatorMetric.followers.openEnd,
      )!;
      final offCenter = point(10) + const Offset(6, 0);
      final drag = await t.startGesture(offCenter);
      await drag.moveTo(point(25) + const Offset(6, 0));
      await t.pump();
      expect(values, const RangeValues(25, 100));
      await drag.up();
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pump();
      expect(values, const RangeValues(26, 100));
      expect(t.takeException(), isNull);
    },
  );
}
