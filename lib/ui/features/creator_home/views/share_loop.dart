import 'dart:async';
import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/kit.dart';
import '../../../core/widgets/plays_in_view.dart';

/// The moving picture on "Share & earn", as on krietas.com: the person's own
/// photo, then content slides past, gets ticked, turns into money and is
/// celebrated, before the photo comes back.
class ShareLoop extends StatefulWidget {
  const ShareLoop(this.photo, {super.key});

  /// The profile photo of the person who is signed in. May be empty.
  final String photo;

  static const forest = Color(0xFF163300);
  static const circle = Color(0xFF2F5711);

  static const height = 200.0;

  /// When each part starts, in milliseconds.
  static const slide = 4000, check = 7000, pay = 8100, party = 9400;
  static const total = 11100;

  /// The photo has landed by then.
  static const settled = 900;

  @override
  State<ShareLoop> createState() => _ShareLoopState();
}

class _ShareLoopState extends State<ShareLoop>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, PlaysInView {
  @override
  late final loop = AnimationController(
    duration: const Duration(milliseconds: ShareLoop.total),
    vsync: this,
    value: rest,
  );

  @override
  double get rest => ShareLoop.settled / ShareLoop.total;

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  static const _size = 117.0, _slot = 132.0, _start = 18.0, _photo = 148.0;
  static const _step = 1000;
  static const _ease = Cubic(.2, .8, .2, 1);
  static const _icons = [
    KIcons.playFill,
    KIcons.camera,
    KIcons.heartFill,
    KIcons.chatRoundDotsFill,
    KIcons.share,
  ];

  // Built once, so a frame only moves them.
  static final _circles = [
    for (final icon in _icons) _disc(ShareLoop.circle, icon, Brand.green),
  ];
  static final _tick = _disc(Brand.green, KIcons.check, ShareLoop.forest);
  static final _plain = _disc(Brand.green, null, ShareLoop.forest);

  static Widget _disc(Color color, KIcons? icon, Color ink) => Container(
    width: _size,
    height: _size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: icon == null ? null : KIcon(icon, size: 40, color: ink),
  );

  /// How far something that starts at [from] and takes [time] has come.
  static double _part(double now, num from, num time, [Curve curve = _ease]) =>
      curve.transform(((now - from) / time).clamp(0.0, 1.0));

  static double _mix(double a, double b, double t) => a + (b - a) * t;

  static Widget _show(
    double opacity,
    double scale,
    Widget child, [
    double turn = 0,
  ]) => Opacity(
    opacity: opacity.clamp(0, 1),
    child: Transform.rotate(
      angle: turn,
      child: Transform.scale(scale: scale, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    checkPlay();
    final photo = widget.photo.isEmpty
        ? Container(
            width: _photo,
            height: _photo,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: ShareLoop.circle,
              shape: BoxShape.circle,
            ),
            child: const KIcon(KIcons.profile, size: 56, color: Brand.green),
          )
        : Photo.round(widget.photo, _photo);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: SizedBox(
            height: ShareLoop.height,
            child: LayoutBuilder(
              builder: (context, box) => AnimatedBuilder(
                animation: loop,
                builder: (_, _) =>
                    _frame(loop.value * ShareLoop.total, box.maxWidth, photo),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _frame(double now, double width, Widget photo) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      if (now >= ShareLoop.slide && now < ShareLoop.pay + 450)
        for (var n = 0; n < 6; n++) _content(now, n, width),
      if (now < ShareLoop.slide + 300) _own(now, photo),
      if (now >= ShareLoop.pay + 300) _payout(now),
      // What is left of the celebration fades while the photo lands.
      if (now < 250) _show(1 - now / 250, 1 - .4 * now / 250, _gift),
      if (now >= ShareLoop.party)
        Positioned.fill(
          child: CustomPaint(painter: _Confetti(now - ShareLoop.party)),
        ),
    ],
  );

  static final _gift = _disc(Brand.green, KIcons.gift, ShareLoop.forest);

  static final _landing = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 260, damping: 20),
    .5,
    1,
    0,
  );

  Widget _own(double now, Widget photo) {
    if (now >= ShareLoop.slide) {
      final out = _part(now, ShareLoop.slide, 300);
      return _show(1 - out, 1 - .15 * out, photo);
    }
    if (now >= ShareLoop.settled) return photo;
    final size = _landing.x(now / 1000);
    return _show((size - .5) * 2, size, photo);
  }

  /// One circle. Three of them pass the front place, one each second.
  Widget _content(double now, int n, double width) {
    final middle = (width - _size) / 2;
    var x = middle, seen = 0.0, scale = .7;
    for (var k = 0; k < 3; k++) {
      final t = _part(now, ShareLoop.slide + k * _step, 700);
      final gone = n < k;
      x = _mix(x, _start + (n - k) * _slot, t);
      seen = _mix(seen, gone ? 0 : 1, t);
      scale = _mix(scale, gone ? .85 : 1, t);
    }
    final merge = _part(now, ShareLoop.pay, 450);
    x = _mix(x, middle, merge);
    seen = _mix(seen, 0, merge);
    scale = _mix(scale, .7, merge);
    final tick = _part(now, ShareLoop.check + max(0, n - 2) * 140, 350);
    return Positioned(
      left: x,
      top: (ShareLoop.height - _size) / 2,
      child: _show(
        seen,
        scale,
        Stack(
          children: [
            _circles[n % _circles.length],
            if (tick > 0) _show(tick, .6 + .4 * tick, _tick),
          ],
        ),
      ),
    );
  }

  Widget _payout(double now) {
    final into = _part(now, ShareLoop.pay + 300, 450);
    // Grows a little and comes back as the party starts.
    final beat = _part(now, ShareLoop.party, 225);
    final back = _part(now, ShareLoop.party + 225, 225);
    final leave = _part(now, ShareLoop.party, 300);
    final gift = _part(now, ShareLoop.party + 300, 300);
    return _show(
      into,
      (.4 + .6 * into) * (1 + .12 * (beat - back)),
      Stack(
        alignment: Alignment.center,
        children: [
          _plain,
          if (leave < 1)
            _show(
              1 - leave,
              1 - .5 * leave,
              const KIcon(KIcons.moneySend, size: 40, color: ShareLoop.forest),
            ),
          if (gift > 0)
            _show(
              gift,
              .5 + .5 * gift,
              const KIcon(KIcons.gift, size: 40, color: ShareLoop.forest),
              -pi / 9 * (1 - gift),
            ),
        ],
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  _Confetti(this.now);

  /// Milliseconds since the party started.
  final double now;

  static const _ease = Cubic(.1, .7, .3, 1);

  @override
  void paint(Canvas canvas, Size size) {
    for (var n = 0; n < 18; n++) {
      final time = ((now - 100 - n % 5 * 25) / 1300).clamp(0.0, 1.0);
      if (time == 0 || time == 1) continue;
      final t = _ease.transform(time);
      final angle = n / 18 * pi * 2 + n % 3 * .17;
      final far = (92 + n % 4 * 14) * .75;
      final seen = min(1.0, min(time, 1 - time) * 3);
      final paint = Paint()
        ..color = (n % 4 == 0 ? const Color(0xFFE8EBE6) : Brand.green)
            .withValues(alpha: seen);
      canvas
        ..save()
        ..translate(
          size.width / 2 + cos(angle) * far * t,
          size.height / 2 + sin(angle) * far * .85 * t,
        )
        ..rotate((n.isOdd ? 1 : -1) * (120 + n * 14) * pi / 180 * t);
      if (n % 3 == 0) {
        canvas.drawCircle(Offset.zero, 3, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 4.5, height: 9),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => old.now != now;
}

/// Copies a link and says so in its own place for a moment.
class CopyPill extends StatefulWidget {
  const CopyPill(this.link, {super.key});

  final String link;

  @override
  State<CopyPill> createState() => _CopyPillState();
}

class _CopyPillState extends State<CopyPill> {
  Timer? _back;
  bool _copied = false;

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.link));
    } on PlatformException {
      if (mounted) toast(context, 'Couldn’t copy. Try again.');
      return;
    }
    if (!mounted) return;
    Feel.light();
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 1800), () {
      setState(() => _copied = false);
    });
    setState(() => _copied = true);
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = _copied ? 'Copied' : 'Copy';
    final time = Motion.of(context, const Duration(milliseconds: 200));
    return Tap(
      onTap: _copy,
      child: Semantics(
        liveRegion: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ColoredBox(
            color: const Color(0x338FF466),
            child: AnimatedSize(
              duration: time,
              curve: const Cubic(.2, .8, .2, 1),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: AnimatedSwitcher(
                  duration: time,
                  layoutBuilder: (now, before) => Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final old in before)
                        Positioned.fill(
                          child: OverflowBox(
                            maxWidth: double.infinity,
                            child: ExcludeSemantics(child: old),
                          ),
                        ),
                      ?now,
                    ],
                  ),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: Offset(
                          0,
                          child.key == ValueKey(word) ? .7 : -.7,
                        ),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: SizedBox(
                    key: ValueKey(word),
                    height:
                        44 *
                        (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
                          1,
                          2,
                        ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        if (_copied)
                          const KIcon(
                            KIcons.check,
                            size: 16,
                            color: Brand.green,
                          ),
                        KText(word, b(14), color: Brand.green),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
