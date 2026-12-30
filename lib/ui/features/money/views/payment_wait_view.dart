import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/repositories/mobile_money.dart';
import '../../../core/kit.dart';

const demoCheckoutNotice =
    'Demo payment · No phone prompt or charge will be sent.';

class PaymentStatusLoading extends StatelessWidget {
  const PaymentStatusLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('Checking payment status…')));
}

/// Shared by both badge checkouts and project funding. Opening this view only
/// observes a request created by an explicit checkout action.
class PaymentWaitView extends StatefulWidget {
  const PaymentWaitView({
    super.key,
    required this.payment,
    required this.rows,
    required this.checkout,
    required this.confirmed,
  });
  final PhonePayment? payment;
  final List<(String, String)> rows;
  final String checkout;
  final WidgetBuilder confirmed;

  @override
  State<PaymentWaitView> createState() => _PaymentWaitViewState();
}

class _PaymentWaitViewState extends State<PaymentWaitView>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _observe();
  }

  @override
  void didUpdateWidget(PaymentWaitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payment != widget.payment) _observe();
  }

  void _observe() {
    _timer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tick();
      if (widget.payment?.status == PaymentStatus.pending) {
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
    });
  }

  void _tick() {
    final payment = widget.payment;
    if (payment == null) return;
    payment.refresh();
    if (payment.status != PaymentStatus.pending) _timer?.cancel();
    setState(() {});
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final status = payment?.status;
    final outcome = switch (status) {
      PaymentStatus.confirmed => 'Payment confirmed',
      PaymentStatus.failed => 'Payment didn’t go through',
      PaymentStatus.timedOut => 'Payment request expired',
      PaymentStatus.cancelled => 'Payment cancelled',
      _ => null,
    };
    final child = Semantics(
      key: ValueKey(status),
      container: true,
      explicitChildNodes: true,
      liveRegion: outcome != null,
      label: outcome,
      child: status == PaymentStatus.confirmed
          ? widget.confirmed(context)
          : _request(context, payment, outcome),
    );
    if (Motion.still(context)) return child;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: Brand.money),
      child: AnimatedSwitcher(
        duration: Motion.quick,
        switchInCurve: Motion.smooth,
        switchOutCurve: Motion.smooth.flipped,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [
            for (final old in previous)
              ExcludeSemantics(child: IgnorePointer(child: old)),
            ?current,
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _request(
    BuildContext context,
    PhonePayment? payment,
    String? outcome,
  ) {
    final sample = isSample(context);
    if (payment?.status == PaymentStatus.pending) {
      return MoneyResult(
        mark: const PhonePulse(),
        value: payment!.amount,
        sub: payment.fromWallet
            ? 'Paying from ${payment.network == 'Krietas wallet' ? 'the' : 'your'} wallet'
            : 'Enter your PIN on ${payment.phone} to approve',
        statusLine: Semantics(
          liveRegion: true,
          child: KText(
            'Waiting for confirmation...',
            r(15),
            color: const Color(0xB3FFFFFF),
          ),
        ),
        chip: payment.fromWallet ? null : PaymentTimeLeft(payment.secondsLeft),
        rows: widget.rows,
        buttons: [
          if (sample) _demoLabel(),
          // A request that is on the phone can't be called back.
          Btn(sample ? 'Cancel payment' : 'Stop waiting', () {
            payment.cancel();
            _tick();
          }, kind: BtnKind.onDark),
        ],
      );
    }
    return MoneyResult(
      good: false,
      icon:
          payment?.status == PaymentStatus.failed ||
              payment?.status == PaymentStatus.cancelled
          ? KIcons.x
          : KIcons.clock,
      title: outcome ?? 'No payment request',
      sub: payment == null
          ? 'Return to checkout to start a ${sample ? 'demo ' : ''}payment.'
          : sample
          ? 'This demo request has ended. No money was moved.'
          : payment.problem ??
                (payment.status == PaymentStatus.failed
                    ? 'No money was taken. Check your balance and try again.'
                    : payment.fromWallet
                    ? 'Look in your wallet before you try again.'
                    : 'If you approve it later, it still counts.'),
      rows: payment == null
          ? const []
          : [
              ('Amount', tsh(payment.amount)),
              ('Pay with', payment.network),
              if (!payment.fromWallet) ('Number', payment.phone),
            ],
      buttons: [
        Btn(
          'Return to checkout',
          () => context.go(widget.checkout),
          kind: BtnKind.onDark,
        ),
      ],
    );
  }

  Widget _demoLabel() => KText(
    'Demo · No charge',
    r(12),
    color: const Color(0xB3FFFFFF),
    align: TextAlign.center,
  );
}

/// Two reciprocal variants. Each holds for 100 ms, then eases for 900 ms.
class PhonePulse extends StatefulWidget {
  const PhonePulse({super.key});
  @override
  State<PhonePulse> createState() => _PhonePulseState();
}

class _PhonePulseState extends State<PhonePulse>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.still(context)) {
      _loop.stop();
      _loop.value = 0;
    } else if (!TickerMode.valuesOf(context).enabled) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: 132,
      child: AnimatedBuilder(
        animation: _loop,
        builder: (_, phone) {
          final phase = _loop.value * 2;
          final t = Curves.easeInOut.transform(
            ((phase % 1 - .1) / .9).clamp(0, 1),
          );
          final pulse = phase < 1 ? t : 1 - t;
          Widget ring(double size, double opacity) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Brand.green.withValues(alpha: opacity),
              shape: BoxShape.circle,
            ),
          );
          return Stack(
            alignment: Alignment.center,
            children: [
              ring(132 - 12 * pulse, .14 + .08 * pulse),
              ring(104 - 6 * pulse, .28 + .08 * pulse),
              phone!,
            ],
          );
        },
        child: Container(
          width: 76,
          height: 76,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Brand.green,
          ),
          child: const KIcon(KIcons.mobile, size: 34, color: Colors.black),
        ),
      ),
    ),
  );
}
