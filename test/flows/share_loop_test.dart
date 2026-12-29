// "Share & earn" in the For you feed moves as on krietas.com and in Figma.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/creator_home/views/share_loop.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Finder _icon(KIcons icon) => find.descendant(
  of: find.byType(ShareLoop),
  matching: find.byWidgetPredicate((w) => w is KIcon && w.icon == icon),
);

Finder get _photo =>
    find.descendant(of: find.byType(ShareLoop), matching: find.byType(Photo));

String _src(WidgetTester t) => t.widget<Photo>(_photo).src;

Future<void> _alone(WidgetTester t, {bool still = false}) async {
  await t.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: const Center(
          child: SizedBox(width: 362, child: ShareLoop(Photos.jovination)),
        ),
      ),
    ),
  );
  await t.pump();
}

/// Goes to [ms] after the photo landed, in steps a phone would take.
Future<void> _until(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 50) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _toCard(Robot r) async {
  await r.t.scrollUntilVisible(
    find.text('SHARE & EARN'),
    250,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await r.settle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('photo, content, ticks, money, party and the photo again', (
    t,
  ) async {
    await _alone(t);
    expect(_photo, findsOneWidget);
    expect(_icon(KIcons.camera), findsNothing);

    // The photo stands until four seconds, and .9 of them are over.
    await _until(t, 3900);
    expect(_photo, findsNothing);
    expect(_icon(KIcons.check), findsNothing);
    final frame = t.getRect(find.byType(ShareLoop));
    double x(KIcons i) => t.getCenter(_icon(i).first).dx - frame.left;
    expect(x(KIcons.playFill), closeTo(76.5, 1));
    expect(x(KIcons.camera), closeTo(208.5, 1));
    expect(x(KIcons.heartFill), closeTo(340.5, 1));

    await _until(t, 1000);
    expect(x(KIcons.camera), closeTo(76.5, 1));
    await _until(t, 1000);
    expect(x(KIcons.heartFill), closeTo(76.5, 1));

    await _until(t, 1000);
    expect(_icon(KIcons.check), findsWidgets);
    await _until(t, 1100);
    expect(_icon(KIcons.moneySend), findsOneWidget);
    expect(_icon(KIcons.check), findsNothing);
    await _until(t, 1300);
    expect(_icon(KIcons.gift), findsOneWidget);
    expect(_icon(KIcons.moneySend), findsNothing);
    await _until(t, 1700);
    expect(_photo, findsOneWidget);
    expect(_icon(KIcons.gift), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('only the photo with reduced motion', (t) async {
    await _alone(t, still: true);
    expect(t.binding.hasScheduledFrame, isFalse);
    await _until(t, 5000);
    expect(_photo, findsOneWidget);
    expect(_icon(KIcons.playFill), findsNothing);
  });

  testWidgets('rests while scrolled out of view', (t) async {
    final list = ScrollController();
    addTearDown(list.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          controller: list,
          child: const Column(
            children: [ShareLoop(Photos.jovination), SizedBox(height: 3000)],
          ),
        ),
      ),
    );
    await t.pump();
    expect(t.binding.hasScheduledFrame, isTrue);
    list.jumpTo(1500);
    await t.pump();
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    list.jumpTo(0);
    await t.pump();
    await t.pump();
    expect(t.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('shows the own profile photo, also after it changed', (t) async {
    final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
    await r.open(Role.creator, '/c', data: data);
    await _toCard(r);
    expect(_src(t), data.ownerProfile(Role.creator).photo);

    await data.editOwner(Role.creator, (p) => p.edited(photo: Photos.alice));
    await r.settle();
    await _toCard(r);
    // The loop may be past the photo by now.
    for (var i = 0; i < 120 && _photo.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(_src(t), Photos.alice);

    await r.tap('Share');
    expect(
      find.byWidgetPredicate(
        (w) => w is Photo && w.src == Photos.alice && w.width == 50,
      ),
      findsOneWidget,
    );
    await r.close();
  });

  testWidgets('copies the link and says so for a moment', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final r = Robot(t);
    await r.open(Role.creator, '/c');
    await _toCard(r);
    await r.tap('Copy');
    expect(copied, 'https://krietas.com/c/jovination');
    r.sees('Copied');
    r.misses('Copy');
    await t.pump(const Duration(seconds: 2));
    await r.settle();
    r.sees('Copy');
    r.misses('Copied');
    await r.close();
  });

  testWidgets('the card opens Invite & earn', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c');
    await _toCard(r);
    await r.tap('SHARE & EARN');
    r.sees('Invite people you know');
    await r.close();
  });

  for (final (role, page, link) in [
    (Role.creator, '/c/invite', 'https://krietas.com/c/jovination'),
    (Role.brand, '/b/invite', 'https://krietas.com/invite/azania'),
  ]) {
    testWidgets('Invite & earn shows it to a ${role.name}', (t) async {
      String? copied;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
      await r.open(role, page, data: data);
      r.sees('SHARE & EARN');
      r.misses('Your invitation link');
      expect(_src(t), data.ownerProfile(role).photo);
      expect(
        find.textContaining('in Krietas credit'),
        role == Role.brand ? findsOneWidget : findsNothing,
      );
      await r.tap('Copy');
      expect(copied, link);
      await t.pump(const Duration(seconds: 2));
      await r.tap('Share');
      r.sees('Your invitation link');
      await r.close();
    });
  }
}
