import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/welcome/views/welcome_view.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _titles = [
  'Discover opportunities made for you',
  'Connect with brands that fit your style',
  'Create together and grow together',
];

Finder _indicator(int index) =>
    find.bySemanticsLabel('Welcome slide ${index + 1} of 3').hitTestable();
Finder get _pager => find.byKey(const ValueKey('welcome-background'));

void _checkPage(WidgetTester t, int index) {
  final title = find.bySemanticsLabel(_titles[index]).hitTestable();
  expect(title, findsOneWidget);
  final sem = t.widget<Semantics>(
    find
        .byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'Welcome slide ${index + 1} of 3',
        )
        .hitTestable(),
  );
  expect(sem.properties.selected, isTrue);
  final photo = t.widget<Photo>(find.byType(Photo).hitTestable());
  expect(
    photo.src,
    [
      Photos.goldenHour,
      'assets/images/welcome_brands.webp',
      'assets/images/welcome_community.webp',
    ][index],
  );
  expect(photo.radius, 50);
  final icons = t
      .widgetList<KIcon>(find.byType(KIcon).hitTestable())
      .map((w) => w.icon);
  expect(icons, [
    if (index == 0) ...[KIcons.tiktok, KIcons.welcomeInstagram],
    if (index == 1) ...[KIcons.briefcase, KIcons.link],
    if (index == 2) ...[KIcons.trendingUp, KIcons.users],
  ]);
}

void welcomeFlows() {
  flow(
    'Welcome swipes through every draft and both auth routes retain the current slide',
    null,
    '/welcome',
    (r) async {
      final t = r.t;
      final anchors = [
        _pager,
        find.byType(Wordmark),
        find.text('Sign up'),
        find.text('Login'),
        for (var index = 0; index < 3; index++) _indicator(index),
      ];
      final frames = anchors.map(t.getRect).toList();
      void checkAnchors() => expect(anchors.map(t.getRect).toList(), frames);

      Future<void> swipe(int from, int to) async {
        final width = t.getSize(_pager).width;
        final direction = (from - to).sign;
        final finger = await t.startGesture(t.getCenter(_pager));
        await finger.moveBy(Offset(direction * 24, 0));
        await t.pump();
        await finger.moveBy(Offset(direction * width * .24, 0));
        await t.pump();
        checkAnchors();
        for (final index in [from, to]) {
          final photo = find.byType(Photo).at(index);
          final fade = find
              .ancestor(of: photo, matching: find.byType(Opacity))
              .first;
          expect(
            t.widget<Opacity>(fade).opacity,
            index < (from > to ? from : to)
                ? equals(1.0)
                : allOf(greaterThan(0), lessThan(1)),
          );
        }
        await finger.moveBy(Offset(direction * width * .36, 0));
        await finger.up();
        await r.settle();
        checkAnchors();
        _checkPage(t, to);
      }

      for (var i = 0; i < 3; i++) {
        if (i > 0) {
          await swipe(i - 1, i);
        }
        _checkPage(t, i);
        for (final (button, path, title) in [
          ('Sign up', '/sign-up', 'Create your account'),
          ('Login', '/login', 'Welcome back'),
        ]) {
          final router = GoRouter.of(t.element(_pager));
          await r.tap(button);
          expect(router.state.uri.path, path);
          r.sees(title);
          router.pop();
          await r.settle();
          _checkPage(t, i);
        }
      }
      await t.tap(_indicator(0));
      await r.settle();
      _checkPage(t, 0);
      await t.tap(_indicator(2));
      await r.settle();
      await swipe(2, 1);
      await swipe(1, 0);
    },
  );
}

void main() {
  setUpAll(loadFonts);
  welcomeFlows();

  testWidgets('the slides play by themselves in a loop', (t) async {
    final r = Robot(t);
    await r.open(null, '/welcome');
    Future<void> turn() async {
      await t.pump(const Duration(milliseconds: 4100));
      await t.pump(const Duration(milliseconds: 350));
    }

    Future<void> rest() async {
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
    }

    double shown(int i) => t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(Photo).at(i),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    // Starts the time anew.
    await t.tap(_indicator(0));
    await t.pump(const Duration(milliseconds: 400));
    for (final next in [1, 2]) {
      await turn();
      await rest();
      _checkPage(t, next);
    }
    // From the last straight to the first, without the one between them.
    await turn();
    expect(shown(0), 1);
    expect(shown(1), 0);
    expect(shown(2), allOf(greaterThan(0), lessThan(1)));
    await rest();
    _checkPage(t, 0);
    await turn();
    await rest();
    _checkPage(t, 1);

    // A finger holds it, and so does another page.
    final finger = await t.startGesture(t.getCenter(_pager));
    await finger.moveBy(const Offset(-30, 0));
    await t.pump(const Duration(seconds: 9));
    _checkPage(t, 1);
    await finger.moveBy(const Offset(30, 0));
    await finger.up();
    await t.pump(const Duration(milliseconds: 400));
    final router = GoRouter.of(t.element(_pager));
    await r.tap('Login');
    await t.pump(const Duration(seconds: 20));
    router.pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    _checkPage(t, 1);
    await r.close();
  });

  testWidgets(
    'keyboard navigation respects reduced motion and horizontal bounds',
    (t) async {
      t.view.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        t.view.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final r = Robot(t);
      await r.open(null, '/welcome');
      for (final (key, index) in [
        (LogicalKeyboardKey.arrowLeft, 0),
        (LogicalKeyboardKey.arrowRight, 1),
        (LogicalKeyboardKey.arrowRight, 2),
        (LogicalKeyboardKey.arrowRight, 2),
      ]) {
        await t.sendKeyEvent(key);
        await t.pump();
        _checkPage(t, index);
      }
      await t.pump(const Duration(seconds: 9));
      _checkPage(t, 2);
      await r.close();
    },
  );

  testWidgets(
    'larger text can scroll to both welcome actions on a short display',
    (t) async {
      t.view
        ..physicalSize = const Size(360, 620)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.light),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const WelcomeView(),
          ),
        ),
      );
      await t.pump();
      await t.ensureVisible(find.text('Login').first);
      await t.pump();
      expect(find.text('Login').hitTestable(), findsOneWidget);
      expect(find.text('Sign up').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
