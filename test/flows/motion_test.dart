import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:krietas/ui/features/chats/views/chat_views.dart';
import 'package:krietas/ui/features/creator_home/views/creator_home_view.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/profile/views/profile_views.dart';
import 'package:krietas/ui/features/sign_in/views/sign_in_view.dart';

import 'helpers.dart';

/// Gestures: what a thumb does besides tapping.
void motionFlows() => group('gestures', () {
  Finder sheet() => find.byType(KSheet);

  Future<void> openSheet(Robot r) async {
    await r.tap('Share');
    expect(sheet(), findsOneWidget);
  }

  flow('a sheet can be thrown away', Role.creator, '/c/profile', (r) async {
    await openSheet(r);
    final top = r.t.getTopLeft(sheet()) + const Offset(150, 20);
    await r.t.flingFrom(top, const Offset(0, 200), 1500);
    await r.settle();
    expect(sheet(), findsNothing);
  });

  flow('a small pull leaves the sheet open', Role.creator, '/c/profile', (
    r,
  ) async {
    await openSheet(r);
    final at = r.t.getTopLeft(sheet());
    final g = await r.t.startGesture(at + const Offset(150, 20));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 10));
      await r.t.pump(const Duration(milliseconds: 60));
    }
    expect(r.t.getTopLeft(sheet()).dy, greaterThan(at.dy + 20));
    await r.t.pump(const Duration(milliseconds: 200));
    await g.up();
    await r.settle();
    expect(r.t.getTopLeft(sheet()).dy, closeTo(at.dy, 1));
  });

  flow(
    'pulling a sheet up stretches it and lets it back',
    Role.creator,
    '/c/profile',
    (r) async {
      await openSheet(r);
      final at = r.t.getTopLeft(sheet());
      final g = await r.t.startGesture(at + const Offset(150, 20));
      await g.moveBy(const Offset(0, -30));
      await g.moveBy(const Offset(0, -60));
      await r.t.pump();
      expect(r.t.getTopLeft(sheet()).dy, lessThan(at.dy - 4));
      await g.up();
      await r.settle();
      expect(r.t.getTopLeft(sheet()).dy, closeTo(at.dy, 1));
    },
  );

  flow('withdrawing asks for the passkey only', Role.creator, '/c/withdraw', (
    r,
  ) async {
    await r.tap('Withdraw TSH 200,000');
    r.sees('Confirm with your passkey');
    r.sees('Use passkey');
    expect(find.byType(CodeBoxes), findsNothing);
  });

  flow(
    'the profile photo starts below the status bar',
    Role.creator,
    '/c/profile',
    (r) async {
      final bar = r.t.view.viewPadding.top / r.t.view.devicePixelRatio;
      final cover = r.t.getTopLeft(find.byType(ProfileCover)).dy;
      expect(cover, greaterThanOrEqualTo(bar - .5));
    },
  );

  flow('tabs can be dragged', Role.creator, '/c/profile', (r) async {
    final tabs = find.byType(GlassTabs);
    await r.t.ensureVisible(tabs);
    await r.settle();
    final box = r.t.getRect(tabs);
    await r.t.dragFrom(
      Offset(box.left + box.width / 6, box.center.dy),
      Offset(box.width * 2 / 3, 0),
    );
    await r.settle();
    expect(r.t.widget<GlassTabs>(tabs).index, 2);
  });

  flow('a page can be swiped back', Role.creator, '/c/settings', (r) async {
    await r.tap('Appearance');
    r.sees('Dark');
    final h = r.t.view.physicalSize.height / r.t.view.devicePixelRatio;
    await r.t.timedDragFrom(
      Offset(4, h / 2),
      const Offset(300, 0),
      const Duration(milliseconds: 200),
    );
    await r.settle();
    r.misses('Dark');
  });

  flow('pulling down loads the page again', Role.creator, '/c/campaigns', (
    r,
  ) async {
    final g = await r.t.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, 30));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 40));
      await r.t.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(PullSpokes), findsOneWidget);
    await g.up();
    await r.settle();
    await r.settle();
    expect(find.byType(PullSpokes), findsNothing);
  });

  testWidgets('coming back to a main page does not load it again', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c');
    await r.tap('Profile');
    await r.tap('Home');
    // The outgoing Profile stays mounted during the dissolve. Inspect only
    // Home's content before the transition finishes, excluding its floating bar.
    String page() => t
        .widgetList<Text>(
          find.descendant(
            of: find.descendant(
              of: find.byType(CreatorHomeView),
              matching: find.byType(KPage),
            ),
            matching: find.byType(Text),
          ),
        )
        .map((w) => w.data ?? w.textSpan?.toPlainText())
        .join(' | ');
    final before = page();
    expect(before, contains('Ready to withdraw'));
    await r.tap('Profile');
    await t.tap(find.bySemanticsLabel('Home').hitTestable().last);
    await t.pump();
    await t.pump();
    expect(page(), before);
    await r.close();
  });
});

void navigationMotionFlows() {
  for (final (role, home) in [
    (Role.creator, '/c'),
    (Role.brand, '/b'),
    (Role.admin, '/a'),
  ]) {
    flow(
      '${role.name} dashboard opens Chats with a brief dissolve',
      role,
      home,
      (r) async {
        final t = r.t;
        final bar = find.byType(NavBar);
        final chat = find.descendant(
          of: bar,
          matching: find.byWidgetPredicate(
            (w) => w is Tap && (w.label ?? '').startsWith('Chats'),
          ),
        );
        final chats = find.byType(ChatsView);
        late FadeTransition fade;
        // Inspect a partial frame even on a loaded debug simulator. The route
        // keeps its production duration; restore playback before settling/back.
        final speed = timeDilation;
        try {
          if (Robot.onDevice) timeDilation = 8;
          await t.tap(chat);
          await t.pump();
          await t.pump(const Duration(milliseconds: 60));
          final route = ModalRoute.of(t.element(chats))! as PageRoute;
          expect(route.transitionDuration, const Duration(milliseconds: 180));
          fade = t.widget<FadeTransition>(
            find
                .ancestor(of: chats, matching: find.byType(FadeTransition))
                .first,
          );
          expect(fade.opacity.value, inExclusiveRange(0, 1));
        } finally {
          timeDilation = speed;
        }
        await r.settle();
        expect(fade.opacity.value, 1);
        await r.tap('Home');
        expect(chats, findsNothing);
      },
    );
  }

  flow(
    'Admin user sections change under the same tabs',
    Role.admin,
    '/a/users/jovination',
    (r) async {
      final t = r.t;
      final tabs = find.byType(GlassTabs);
      final box = t.getRect(tabs);
      await r.tap('Activity');
      expect(t.getRect(tabs), box);
      r.sees('Signed in');
      await r.tap('Social');
      expect(t.widget<GlassTabs>(tabs).index, 2);
      await r.tap('Overview');
      r.sees('Compliance and trust');
    },
  );

  testWidgets(
    'reduced motion keeps edge-back navigation and shared feedback accessible',
    (t) async {
      t.view.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
        t.view.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final r = Robot(t);
      await r.open(Role.creator, '/c/settings');
      await r.tap('Appearance');
      expect(Motion.still(t.element(find.text('Dark'))), isTrue);
      final h = t.view.physicalSize.height / t.view.devicePixelRatio;
      await t.timedDragFrom(
        Offset(4, h / 2),
        const Offset(300, 0),
        const Duration(milliseconds: 220),
      );
      await r.settle();
      r.misses('Dark');
      await r.close();

      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.light),
          home: const Scaffold(
            body: Column(children: [Spinner(), RadioDot(true)]),
          ),
        ),
      );
      await t.pump();
      final spinner = find.byType(Spinner);
      final clock =
          t
                  .widget<AnimatedBuilder>(
                    find.descendant(
                      of: spinner,
                      matching: find.byType(AnimatedBuilder),
                    ),
                  )
                  .listenable
              as AnimationController;
      expect(clock.isAnimating, isFalse);
      expect(t.getSemantics(spinner).label, contains('Loading'));
      expect(
        t.widget<AnimatedContainer>(find.byType(AnimatedContainer)).duration,
        Duration.zero,
      );
      t.view.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await t.pump();
      expect(clock.isAnimating, isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );
}

void main() {
  setUpAll(loadFonts);
  motionFlows();
  navigationMotionFlows();
}
