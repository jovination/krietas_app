import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/account/views/invite_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

double _contrast(Color ink, Color background) {
  final a = Color.alphaBlend(ink, background).computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}

Color _text(WidgetTester t, String label) =>
    t.widget<Text>(find.text(label).first).style!.color!;

void adminContrastChartFlows() {
  for (final theme in ['light', 'dark']) {
    testWidgets(
      'Admin earnings and Analytics navigation and selection in $theme',
      (t) async {
        final r = Robot(t);
        await r.open(Role.admin, '/a', theme: theme);
        final card = find
            .ancestor(
              of: find.text('Platform earnings'),
              matching: find.byType(KCard),
            )
            .first;
        expect(t.widget<KCard>(card).gradient, Brand.money);
        expect(_text(t, 'Platform earnings'), const Color(0xE6FFFFFF));
        expect(_text(t, 'TZS '), Colors.white.withValues(alpha: .8));
        expect(_text(t, '1.39M'), Colors.white);
        expect(_text(t, 'Jul'), const Color(0xCCFFFFFF));
        expect(_text(t, 'Dec'), Colors.white);
        expect(_contrast(_text(t, 'Jul'), Brand.forest), greaterThan(4.5));
        for (final (month, expected) in [
          ('Jul', const Color(0x808FF466)),
          ('Dec', Brand.green),
        ]) {
          final column = find
              .ancestor(of: find.text(month), matching: find.byType(Column))
              .first;
          final bar = find
              .descendant(of: column, matching: find.byType(Container))
              .first;
          final color =
              (t.widget<Container>(bar).decoration! as BoxDecoration).color!;
          expect(color, expected);
          expect(_contrast(color, Brand.forest), greaterThan(3));
        }
        final router = GoRouter.of(t.element(card));
        await r.tap('Platform earnings');
        expect(router.state.uri.path, '/a/earnings');
        // The bars have no line around them, in dark as in light.
        final bars = t.widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byType(SmallBars),
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(bars, isNotEmpty);
        for (final bar in bars) {
          expect((bar.decoration! as BoxDecoration).border, isNull);
        }
        // What Krietas earned shows its logo, like other transactions.
        expect(
          t
              .widgetList<MoneyIcon>(
                find.byType(MoneyIcon, skipOffstage: false),
              )
              .map((i) => (i.photo, i.incoming))
              .toSet(),
          {(Photos.krietasMark, true)},
        );
        await r.tap('6 months');
        router.pop();
        await r.settle();
        await r.tap('Menu');
        await t.ensureVisible(find.text('Analytics'));
        await r.settle();
        await r.tap('Analytics');
        expect(router.state.uri.path, '/a/analytics');
        Finder chart() => find.byType(BarsChart);
        BarsChart model() => t.widget<BarsChart>(chart());
        Finder button(String label) => find.descendant(
          of: chart(),
          matching: find.byWidgetPredicate(
            (w) => w is Tap && (w.label ?? '').startsWith('$label,'),
          ),
        );
        void selected(String label, String tip) {
          final m = model();
          // Check the painted fills and borders as selection moves.
          for (final (month, _) in m.bars) {
            final bar = t
                .widgetList<DecoratedBox>(
                  find.descendant(
                    of: button(month),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .map((widget) => widget.decoration)
                .whereType<BoxDecoration>()
                .singleWhere(
                  (d) => d.borderRadius == BorderRadius.circular(m.radius),
                );
            expect(bar.border, isNull, reason: month);
            expect(bar.color, month == label ? Colors.black : Brand.lightBar);
          }
          expect(m.bars[m.selectedIndex!].$1, label);
          expect(t.widget<Tap>(button(label)).selected, true);
          expect(
            find.descendant(of: chart(), matching: find.text(tip)),
            findsOneWidget,
          );
        }

        void checkPeriodSheet(String current) {
          final sheet = find.byType(KSheet);
          final palette = t.element(sheet).k;
          for (final name in ['6 months', '3 months', 'This month']) {
            final option = find.descendant(
              of: sheet,
              matching: find.byWidgetPredicate(
                (w) => w is Tap && w.label == name,
              ),
            );
            final radio = find.descendant(
              of: option,
              matching: find.byType(RadioDot),
            );
            expect(t.widget<Tap>(option).selected, name == current);
            final ring =
                t
                        .widget<AnimatedContainer>(
                          find.descendant(
                            of: radio,
                            matching: find.byType(AnimatedContainer),
                          ),
                        )
                        .decoration!
                    as BoxDecoration;
            final edge = (ring.border! as Border).top;
            expect(edge.width, name == current ? 6 : 2);
            if (name == current) {
              expect(ring.color, Brand.green);
              expect(edge.color, palette.inkFill);
            } else {
              expect(ring.color, palette.card);
              expect(
                edge.color,
                theme == 'dark' ? palette.muted : palette.line,
              );
              if (theme == 'dark') {
                expect(_contrast(edge.color, palette.card), greaterThan(4.5));
              }
            }
          }
        }

        selected('Dec', '8.4M');
        expect(t.widget<Tap>(button('Dec')).label, 'Dec, TZS 8,400,000');
        final aggregate = find
            .ancestor(of: chart(), matching: find.byType(KCard))
            .first;
        Finder total(String s) =>
            find.descendant(of: aggregate, matching: find.text(s));
        expect(total('TZS 31M'), findsOneWidget);
        final jul = button('Jul');
        await t.ensureVisible(jul);
        await r.settle();
        expect(t.getSize(jul).width, greaterThanOrEqualTo(48));
        await t.tapAt(t.getRect(jul).bottomCenter - const Offset(0, 34));
        await r.settle();
        selected('Jul', '2.7M');
        expect(total('TZS 31M'), findsOneWidget);
        expect(t.widget<Tap>(jul).label, 'Jul, TZS 2,700,000');
        await t.tap(find.descendant(of: chart(), matching: find.text('Oct')));
        await r.settle();
        selected('Oct', '5.4M');
        t.semantics.tap(find.semantics.byLabel('Dec, TZS 8,400,000'));
        await r.settle();
        selected('Dec', '8.4M');
        await r.tap('6 months');
        checkPeriodSheet('6 months');
        await r.tap('3 months');
        selected('Dec', '8.4M');
        expect(total('TZS 21M'), findsOneWidget);
        await r.tap('3 months');
        checkPeriodSheet('3 months');
        await r.tap('This month');
        selected('Wk 4', '2.6M');
        await r.tap('Wk 1');
        selected('Wk 1', '1.5M');
        expect(total('TZS 8.4M'), findsOneWidget);
        await r.tap('Creators');
        r.sees('Top categories');
        await r.tap('Brands');
        r.sees('Top industries');
        await r.tap('Platform');
        selected('Wk 1', '1.5M');
        await r.close();
      },
    );

    testWidgets(
      'Admin chart segments and role controls use their card surfaces in $theme',
      (t) async {
        final r = Robot(t);
        await r.open(Role.admin, '/a/referrals', theme: theme);
        await t.scrollUntilVisible(
          find.byType(Donut),
          320,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await r.settle();
        final colors = t
            .widget<Donut>(find.byType(Donut))
            .parts
            .map((p) => p.$2)
            .toList();
        final k = t.element(find.byType(Donut)).k;
        if (theme == 'dark') {
          for (final c in colors) {
            expect(_contrast(c, k.card), greaterThanOrEqualTo(3));
          }
        } else {
          expect(colors, [
            Colors.black,
            Brand.green,
            Brand.leaf,
            k.quietStrong,
          ]);
        }
        await r.close();
        await r.open(Role.admin, '/a/admins', theme: theme);
        final radio = t
            .widgetList<RadioDot>(find.byType(RadioDot))
            .singleWhere((w) => !w.on);
        if (theme == 'dark') {
          expect(_contrast(radio.offBorder!, k.card), greaterThanOrEqualTo(3));
        } else {
          expect(radio.offBorder, isNull);
        }
        await r.tap('Support');
        expect(t.widgetList<RadioDot>(find.byType(RadioDot)).last.on, isTrue);
        await r.close();
      },
    );
    testWidgets('Admin switches and budget track in $theme', (t) async {
      final r = Robot(t);
      await r.open(Role.admin, '/a/platform/badge', theme: theme);
      final toggle = find.byWidgetPredicate(
        (w) => w is KSwitch && w.label == 'Charge for the badge',
      );
      final prior = t.widget<KSwitch>(toggle);
      final k = t.element(toggle).k;
      if (theme == 'dark') {
        expect(_contrast(prior.inactiveTrack!, k.card), greaterThan(3));
        expect(_contrast(Colors.white, prior.inactiveTrack!), greaterThan(3));
      } else {
        expect(prior.inactiveTrack, isNull);
      }
      await t.tap(toggle);
      await r.settle();
      expect(t.widget<KSwitch>(toggle).on, !prior.on);
      await r.close();
      await r.open(Role.admin, '/a/campaigns', theme: theme);
      await r.tap('Filter');
      final range = t.widget<PriceRange>(find.byType(PriceRange));
      if (theme == 'dark') {
        expect(_contrast(range.inactiveTrack!, k.sheet), greaterThan(3));
        expect(_contrast(Brand.green, range.inactiveTrack!), greaterThan(3));
      } else {
        expect(range.inactiveTrack, isNull);
      }
      await r.tap('Up to TZS 400K');
      expect(t.widget<PriceRange>(find.byType(PriceRange)).values.end, 400000);
      await r.close();
    });
  }
}

void main() {
  setUpAll(loadFonts);
  adminContrastChartFlows();
  testWidgets(
    'Compact large-text chart scrolls and accepts keyboard selection',
    (t) async {
      int selected = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 240,
                child: StatefulBuilder(
                  builder: (context, set) => BarsChart(
                    const [
                      ('Jul', .3),
                      ('Aug', .4),
                      ('Sep', .5),
                      ('Oct', .6),
                      ('Nov', .74),
                      ('Dec', 1.0),
                    ],
                    selected == 5 ? '8.4M' : 'No data',
                    selectedIndex: selected,
                    valueLabels: const [
                      'No amount available',
                      'No amount available',
                      'No amount available',
                      'No amount available',
                      'No amount available',
                      'TZS 8,400,000',
                    ],
                    onSelected: (i) => set(() => selected = i),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final dec = find.byWidgetPredicate(
        (w) => w is Tap && w.label == 'Dec, TZS 8,400,000',
      );
      await t.ensureVisible(dec);
      await t.pumpAndSettle();
      final leaf = find.descendant(
        of: dec,
        matching: find.byType(GestureDetector),
      );
      Focus.of(t.element(leaf)).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(selected, 5);
      expect(t.getSize(dec).width, greaterThanOrEqualTo(48));
      expect(t.takeException(), isNull);
    },
  );
}
