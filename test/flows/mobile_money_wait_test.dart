import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/demo_mobile_money.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/money/views/payment_wait_view.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _fund = '/b/campaigns/ramadan/fund/alice';

void main() {
  setUpAll(loadFonts);
  paymentWaitFlows();
  testWidgets('phone pulse holds each variant for 100 ms and repeats', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: PhonePulse())));
    double width() => t
        .getSize(
          find
              .descendant(
                of: find.byType(PhonePulse),
                matching: find.byType(Container),
              )
              .first,
        )
        .width;
    expect(width(), closeTo(132, .001));
    await t.pump(const Duration(milliseconds: 100));
    expect(width(), closeTo(132, .001));
    await t.pump(const Duration(milliseconds: 450));
    expect(width(), closeTo(126, .1));
    await t.pump(const Duration(milliseconds: 450));
    expect(width(), closeTo(120, .001));
    await t.pump(const Duration(milliseconds: 100));
    expect(width(), closeTo(120, .001));
    await t.pump(const Duration(milliseconds: 900));
    expect(width(), closeTo(132, .001));
    await t.pump(const Duration(milliseconds: 550));
    expect(width(), closeTo(126, .1));
    await t.pumpWidget(const SizedBox());
  });
}

/// Picks mobile money when the wallet is ready to pay.
Future<void> _byPhone(Robot r) async {
  if (find.text('From your wallet').evaluate().isEmpty) return;
  await r.tap('Change');
  await r.tap('Pay with this number');
}

void paymentWaitFlows() {
  for (final (role, base, amount) in [
    (Role.brand, _fund, 580580),
    (Role.brand, '/b/badge', 50750),
    (Role.creator, '/c/badge', 10150),
  ]) {
    testWidgets('$base waits, animates and settles only a confirmed status', (
      t,
    ) async {
      final r = Robot(t);
      final statuses = <String, PaymentStatus>{};
      final repo = SampleRepositories(
        delay: Duration.zero,
        paymentStatus: (id) => statuses[id] ?? PaymentStatus.pending,
      );
      final project = base == _fund;
      final before = await repo.brandWallet();
      await r.open(role, project ? base : '$base/pay', data: repo);
      await _byPhone(r);
      await r.tap('Pay ${tsh(amount)}');
      final wait = find.byType(PaymentWaitView);
      final request = t.widget<PaymentWaitView>(wait).payment!;
      expect(request.amount, amount);
      r.sees('Waiting for confirmation...');
      r.sees('Enter your PIN on ${request.phone} to approve');
      r.sees(request.network);
      r.sees(project ? 'Ramadan breakfast stories' : 'Checkout fee');
      r.misses('I’ve entered my PIN');
      final pulse = find.byType(PhonePulse);
      final ring = find
          .descendant(of: pulse, matching: find.byType(Container))
          .first;
      final widths = <double>{};
      for (var i = 0; i < 13; i++) {
        await t.pump(const Duration(milliseconds: 180));
        widths.add(t.getSize(ring).width);
      }
      expect(widths.length, greaterThan(1));
      expect(t.getSize(pulse), const Size.square(132));
      expect(
        t.getBottomLeft(pulse).dy,
        lessThan(t.getTopLeft(find.byType(MoneyText).hitTestable()).dy),
      );
      expect(
        t.getBottomLeft(find.text('Waiting for confirmation...')).dy,
        lessThan(t.getTopLeft(find.byType(PaymentTimeLeft)).dy),
      );
      expect(find.text('Cancel payment').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(request.status, PaymentStatus.pending);
      if (project) {
        expect(
          (await repo.proposal('ramadan', 'alice'))!.stage,
          ProposalStage.accepted,
        );
        expect((await repo.brandWallet()).spent, before.spent);
      } else {
        expect((await repo.account()).badge, false);
        expect((await repo.business()).badge, false);
      }
      final router = GoRouter.of(t.element(wait));
      final waitingRoute = router.state.uri;
      expect(
        find.descendant(of: wait, matching: find.byType(Burst)),
        findsNothing,
      );
      final switcher = t.widget<AnimatedSwitcher>(
        find
            .descendant(of: wait, matching: find.byType(AnimatedSwitcher))
            .first,
      );
      expect(switcher.duration, Motion.quick);
      expect(switcher.switchInCurve, same(Motion.smooth));
      statuses[request.id] = PaymentStatus.confirmed;
      await t.pump(const Duration(seconds: 1));
      await r.settle();
      r.sees(project ? 'Project funded' : 'You’re verified');
      expect(router.state.uri, waitingRoute);
      expect(find.byType(PaymentStatusLoading), findsNothing);
      expect(
        find.descendant(of: wait, matching: find.byType(Pop)),
        findsWidgets,
      );
      expect(
        find.descendant(of: wait, matching: find.byType(Burst)),
        findsOneWidget,
      );
      expect(find.byType(PhonePulse), findsNothing);
      request.refresh();
      request.cancel();
      expect(request.status, PaymentStatus.confirmed);
      if (project) {
        expect(
          (await repo.proposal('ramadan', 'alice'))!.stage,
          ProposalStage.funded,
        );
        expect((await repo.brandWallet()).spent, before.spent + amount);
        expect(
          (await repo.brandWallet()).payments.length,
          before.payments.length + 1,
        );
      } else {
        expect((await repo.account()).badge, role == Role.creator);
        expect((await repo.business()).badge, role == Role.brand);
      }
      await r.close();
    });
  }

  testWidgets('cancel, retry and failed status never grant a badge', (t) async {
    final r = Robot(t);
    final responses = <String, PaymentStatus>{};
    final repo = SampleRepositories(
      delay: Duration.zero,
      paymentStatus: (id) => responses[id] ?? PaymentStatus.pending,
    );
    await repo.setBrandNumber('Airtel Money', '+255 700 123 456');
    await r.open(Role.brand, '/b/badge/pay', data: repo);
    Future<PhonePayment> pay() async {
      await _byPhone(r);
      await r.tap('Pay TZS 50,750');
      return t.widget<PaymentWaitView>(find.byType(PaymentWaitView)).payment!;
    }

    final first = await pay();
    r.sees('Airtel Money');
    r.sees('+255 700 123 456');
    expect(repo.mobileMoney.badge(Role.brand, 'M-Pesa', 'other'), same(first));
    await r.tap('Cancel payment');
    r.sees('Payment cancelled');
    responses[first.id] = PaymentStatus.confirmed;
    first.refresh();
    expect(first.status, PaymentStatus.cancelled);
    await r.tap('Return to checkout');
    final next = await pay();
    expect(next.id, isNot(first.id));
    responses[next.id] = PaymentStatus.failed;
    await t.pump(const Duration(seconds: 1));
    await r.settle();
    r.sees('Payment didn’t go through');
    r.misses('Cancel payment');
    expect((await repo.business()).badge, isFalse);
    expect(repo.mobileMoney.find('/c/badge', next.id), isNull);
    expect(repo.mobileMoney.find('/b/badge', first.id), isNull);
    await r.close();
  });

  testWidgets(
    'reduced motion keeps the phone still and the request deadline on resume',
    (t) async {
      final dispatcher = t.view.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      var now = DateTime.utc(2026, 12, 28);
      final repo = SampleRepositories(
        delay: Duration.zero,
        paymentClock: () => now,
      );
      final r = Robot(t);
      await r.open(Role.creator, '/c/badge/pay', data: repo);
      await r.tap('Pay TZS 10,150');
      final first = t
          .widget<PaymentWaitView>(find.byType(PaymentWaitView))
          .payment!;
      final ring = find
          .descendant(
            of: find.byType(PhonePulse),
            matching: find.byType(Container),
          )
          .first;
      final initial = t.getSize(ring);
      await t.pump(const Duration(milliseconds: 550));
      expect(t.getSize(ring), initial);
      r.sees('2:00 left');
      now = now.add(const Duration(seconds: 18));
      await t.pump(const Duration(seconds: 1));
      await r.settle();
      r.sees('1:42 left');
      final context = t.element(find.byType(PaymentWaitView));
      final router = GoRouter.of(context);
      router.go('/c/badge/pay');
      await r.settle();
      router.go('/c/badge/confirm?attempt=${first.id}');
      await r.settle();
      r.sees('1:42 left');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(seconds: 103));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await r.settle();
      r.sees('Payment request expired');
      expect((await repo.account()).badge, isFalse);
      expect(t.takeException(), isNull);
      await r.close();
    },
  );

  testWidgets(
    'native Reduce Motion suppresses the loop and result transition',
    (t) async {
      final dispatcher = t.view.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      var state = PaymentStatus.pending;
      final repo = SampleRepositories(
        delay: Duration.zero,
        paymentStatus: (_) => state,
      );
      final payment = repo.mobileMoney.badge(
        Role.creator,
        'M-Pesa',
        '0123456789',
      );
      final r = Robot(t);
      await r.open(
        Role.creator,
        '/c/badge/confirm?attempt=${payment.id}',
        data: repo,
      );
      final pulse = find.byType(PhonePulse);
      final controller =
          t
                  .widget<AnimatedBuilder>(
                    find
                        .descendant(
                          of: pulse,
                          matching: find.byType(AnimatedBuilder),
                        )
                        .first,
                  )
                  .listenable
              as AnimationController;
      expect(controller.isAnimating, isFalse);
      state = PaymentStatus.confirmed;
      await t.pump(const Duration(seconds: 1));
      await r.settle();
      r.sees('You’re verified');
      final pop = t.widget<TweenAnimationBuilder<double>>(
        find
            .descendant(
              of: find.byType(Pop),
              matching: find.byType(TweenAnimationBuilder<double>),
            )
            .first,
      );
      expect(pop.duration, Duration.zero);
      expect(find.byType(PhonePulse), findsNothing);
      await r.close();
    },
  );

  testWidgets('success links require a funded proposal or an active badge', (
    t,
  ) async {
    final r = Robot(t);
    final repo = SampleRepositories(delay: Duration.zero);
    await r.open(Role.brand, '$_fund/done', data: repo);
    r.misses('Project funded');
    r.sees('Add project funds');
    final router = GoRouter.of(t.element(find.byType(MoneyPage).last));
    router.go('/b/badge/active');
    await r.settle();
    r.misses('You’re verified');
    r.sees('Pay for the badge');
    await r.close();
  });
}
