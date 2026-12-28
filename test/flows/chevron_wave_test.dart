import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/widgets/chevron_wave.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

List<double> _alphas(WidgetTester t) => t
    .widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(ChevronWave, skipOffstage: false),
        matching: find.byType(FadeTransition, skipOffstage: false),
        skipOffstage: false,
      ),
    )
    .map((fade) => fade.opacity.value)
    .toList();

void main() {
  setUpAll(loadFonts);
  chevronButtonFlows();

  testWidgets(
    'each wave variant holds 100 ms, eases out for 300 ms and wraps',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: Center(child: ChevronWave(color: Colors.white)),
        ),
      );
      await t.pump();
      const variants = [
        [.33, .57, 1.0],
        [1.0, .33, .57],
        [.57, 1.0, .33],
      ];
      for (var i = 0; i < 3; i++) {
        final start = variants[i], end = variants[(i + 1) % 3];
        await t.pump(const Duration(milliseconds: 100));
        expect(_alphas(t), start);
        await t.pump(const Duration(milliseconds: 150));
        final actual = _alphas(t);
        for (var j = 0; j < 3; j++) {
          expect(
            actual[j],
            closeTo(
              start[j] + (end[j] - start[j]) * Curves.easeOut.transform(.5),
              .001,
            ),
          );
        }
        await t.pump(const Duration(milliseconds: 150));
        expect(_alphas(t), end);
      }
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'clipped, offstage, backgrounded and ticker-muted waves stop scheduling frames',
    (t) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      bool hidden = false, muted = false;
      late StateSetter change;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, set) {
                change = set;
                return SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    children: [
                      Offstage(
                        offstage: hidden,
                        child: TickerMode(
                          enabled: !muted,
                          child: const ChevronWave(color: Colors.black),
                        ),
                      ),
                      const SizedBox(height: 2000),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await t.pump();
      Future<void> stopped() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 30));
        final values = _alphas(t);
        await t.pump(const Duration(milliseconds: 250));
        expect(_alphas(t), values);
        expect(t.binding.transientCallbackCount, 0);
      }

      Future<void> running() async {
        await t.pump();
        await t.pump();
        final values = _alphas(t);
        await t.pump(const Duration(milliseconds: 240));
        expect(_alphas(t), isNot(values));
      }

      await running();
      scroll.jumpTo(800);
      await stopped();
      scroll.jumpTo(0);
      await running();
      change(() => hidden = true);
      await stopped();
      change(() => hidden = false);
      await running();
      change(() => muted = true);
      await stopped();
      change(() => muted = false);
      await running();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await stopped();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await running();
      await t.pumpWidget(const SizedBox());
    },
  );
}

void chevronButtonFlows() {
  testWidgets(
    'all five onboarding buttons keep their tap, partial slide and full slide behavior',
    (t) async {
      final r = Robot(t);
      await r.open(null, '/intro');
      final button = find.byType(SlideButton);
      final router = GoRouter.of(t.element(button));
      for (final (i, label) in [
        'Get Started',
        'Continue',
        'Continue',
        'Continue',
        'Start Now',
      ].indexed) {
        expect(t.widget<SlideButton>(button).label, label);
        expect(t.widget<SlideButton>(button).solid, i == 4);
        expect(
          t.widget<PageView>(find.byType(PageView)).controller!.page,
          closeTo(i, .01),
        );
        await _checkVisibleWave(t);
        final rect = t.getRect(button);
        final handle = Offset(rect.right - 35, rect.center.dy);
        if (i == 0) {
          await t.timedDragFrom(
            handle,
            const Offset(-30, 0),
            const Duration(milliseconds: 350),
          );
          await r.settle();
          expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 0);
        }
        if (i == 1 || i == 4) {
          await t.timedDragFrom(
            handle,
            Offset(-rect.width * .74, 0),
            const Duration(milliseconds: 420),
          );
          await r.settle();
        } else {
          await r.tap(label);
        }
      }
      expect(router.state.uri.path, '/welcome');
      await r.close();
    },
  );

  for (final (role, route, label, target) in <(Role?, String, String, String)>[
    (null, '/update', 'Update Krietas', '/'),
    (null, '/setup/ready', 'Browse campaigns', '/c/campaigns'),
    (null, '/setup/ready?later', 'Browse campaigns', '/c/campaigns'),
    (null, '/setup/passkey', 'Add a passkey', '/setup/notifications'),
    (null, '/setup/notifications', 'Turn on notifications', '/welcome'),
    (null, '/setup/brand/ready', 'Verify my business', '/b/verification/edit'),
    (
      Role.creator,
      '/c/campaigns/ocean/sent',
      'See my applications',
      '/c/applications',
    ),
    (Role.creator, '/c/work/golden-hour', 'See my earnings', '/c/earnings'),
    (Role.brand, '/b/post/sent', 'See my campaigns', '/b/campaigns'),
    (Role.creator, '/c/badge', 'Pay with mobile money', '/c/badge/pay'),
    (Role.brand, '/b/badge', 'Pay with mobile money', '/b/badge/pay'),
    (Role.creator, '/c/badge/active', 'Browse campaigns', '/c/campaigns'),
    (Role.brand, '/b/badge/active', 'Find creators', '/b/discover'),
  ]) {
    testWidgets('$route shows the wave and $label keeps its destination', (
      t,
    ) async {
      final repo = SampleRepositories(delay: Duration.zero);
      if (route == '/c/badge/active') {
        await repo.saveAccount((await repo.account()).copyWith(badge: true));
      }
      if (route == '/b/badge/active') {
        await repo.saveBusiness((await repo.business()).copyWith(badge: true));
      }
      final r = Robot(t);
      await r.open(role, route, data: repo);
      final button = find.byType(SlideButton).hitTestable();
      expect(button, findsOneWidget);
      expect(t.widget<SlideButton>(button).label, label);
      final router = GoRouter.of(t.element(button));
      await _checkVisibleWave(t);
      await r.tap(label);
      if (route == '/update') {
        expect(router.state.uri.path, anyOf('/', '/welcome'));
      } else {
        expect(router.state.uri.path, target);
      }
      expect(t.takeException(), isNull);
      await r.close();
    });
  }

  testWidgets(
    'both reduced-motion settings keep the original chevron opacities',
    (t) async {
      final dispatcher = t.view.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      final r = Robot(t);
      await r.open(null, '/intro');
      for (final features in [
        const FakeAccessibilityFeatures(reduceMotion: true),
        const FakeAccessibilityFeatures(disableAnimations: true),
      ]) {
        dispatcher.accessibilityFeaturesTestValue = features;
        await t.pump();
        await t.pump(const Duration(milliseconds: 650));
        expect(_alphas(t), [.33, .57, 1.0]);
      }
      await r.tap('Get Started');
      r.sees('Continue');
      await r.close();
    },
  );
}

Future<void> _checkVisibleWave(WidgetTester t) async {
  final wave = find.byType(ChevronWave).hitTestable();
  expect(wave, findsOneWidget);
  expect(t.getSize(wave), const Size(30, 20));
  final button = find.byType(SlideButton).hitTestable();
  expect(
    t.getSize(button).height,
    t.widget<SlideButton>(button).solid ? 70 : 72,
  );
  expect(
    t.getTopLeft(wave).dx - t.getTopLeft(button).dx,
    closeTo(t.widget<SlideButton>(button).solid ? 15 : 16, .25),
  );
  final icons = t.widgetList<KIcon>(
    find.descendant(of: wave, matching: find.byType(KIcon)),
  );
  expect(icons.length, 3);
  final currentColor = t.widget<ChevronWave>(wave).color;
  expect(
    icons.every(
      (i) =>
          i.icon == KIcons.chevronRight &&
          i.size == 20 &&
          i.color == currentColor,
    ),
    isTrue,
  );
  final before = _alphas(t);
  await t.pump(const Duration(milliseconds: 215));
  expect(_alphas(t), isNot(before));
}
