import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoPageTransitionsBuilder,
        CupertinoSliverRefreshControl,
        RefreshIndicatorMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/palette.dart';
import 'widgets/basics.dart';
import 'widgets/controls.dart';
import 'zoom.dart';

/// How everything in the app moves. Movement follows springs, as on iOS: it
/// starts at once, slows down softly and can be caught by the finger.
abstract final class Motion {
  /// Colours, small controls and fades.
  static const quick = Duration(milliseconds: 320);

  /// Things that travel: tab pills, cards, steps.
  static const move = Duration(milliseconds: 520);

  /// Charts and progress that fill up.
  static const fill = Duration(milliseconds: 900);

  static const smooth = SpringCurve();
  static const lively = SpringCurve(.28);

  static SpringDescription spring(double seconds, [double bounce = 0]) =>
      SpringDescription.withDurationAndBounce(
        duration: Duration(milliseconds: (seconds * 1000).round()),
        bounce: bounce,
      );

  /// True when the person asked their phone for less movement.
  static bool still(BuildContext c) =>
      MediaQuery.disableAnimationsOf(c) || MediaQuery.reduceMotionOf(c);

  static Duration of(BuildContext c, Duration d) =>
      still(c) ? Duration.zero : d;
}

/// A spring that has come to rest when the animation ends.
class SpringCurve extends Curve {
  const SpringCurve([this.bounce = 0]);

  final double bounce;

  @override
  double transformInternal(double t) {
    if (bounce == 0) {
      final s = 9.2 * t;
      return 1 - (1 + s) * exp(-s);
    }
    final z = 1 - bounce, w = sqrt(1 - z * z), s = 7 / z * t;
    return 1 - exp(-z * s) * (cos(w * s) + z / w * sin(w * s));
  }
}

/// Carries a pill from one page to the next: the bar on the new page starts
/// where the bar on the old page stood.
abstract final class Glide {
  static (Object, int, DateTime)? _last;
  static final _bars = <Glides>{};

  static void leave(Object bar, int from, int to) {
    _last = (bar, from, DateTime.now());
    for (final b in _bars) {
      if (b.bar == bar && b.place == to) b.arriveFrom(from);
    }
  }

  static int from(Object bar, int index) => switch (_last) {
    (final b, final i, final at)
        when b == bar && DateTime.now().difference(at).inMilliseconds < 700 =>
      i,
    _ => index,
  };
}

/// For bars that take part in [Glide].
mixin Glides<T extends StatefulWidget> on State<T>, TickerProvider {
  late final glide = AnimationController(
    vsync: this,
    duration: Motion.move,
    value: 1,
  );

  Object get bar;
  int get place;

  /// This bar is about to be seen again, coming from [index].
  void arriveFrom(int index);

  @override
  void initState() {
    super.initState();
    Glide._bars.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    glide.duration = Motion.of(context, Motion.move);
  }

  @override
  void dispose() {
    Glide._bars.remove(this);
    glide.dispose();
    super.dispose();
  }
}

/// Fades and lifts its child in when it first appears, or when [id] changes.
class Arrive extends StatelessWidget {
  Arrive(this.id, this.child, {this.rise = 10, this.scale = 1})
    : super(key: ValueKey(('arrive', id)));

  final Object id;
  final Widget child;
  final double rise, scale;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: Skeleton.of(context) ? 1.0 : 0.0, end: 1.0),
    duration: Motion.of(context, Motion.move),
    curve: Motion.smooth,
    builder: (_, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, rise * (1 - t)),
        child: Transform.scale(scale: scale + (1 - scale) * t, child: child),
      ),
    ),
    child: child,
  );
}

/// Pops in with a small bounce. Used for the check after something worked.
class Pop extends StatefulWidget {
  const Pop({super.key, required this.child, this.good = true, this.wait = 0});

  final Widget child;
  final bool good;

  /// Part of the time to wait first, so rings can follow each other.
  final double wait;

  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> {
  @override
  void initState() {
    super.initState();
    if (widget.wait == 0) {
      widget.good
          ? HapticFeedback.successNotification()
          : HapticFeedback.warningNotification();
    }
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: Motion.of(context, const Duration(milliseconds: 800)),
    curve: Interval(widget.wait, 1, curve: Motion.lively),
    builder: (_, t, child) => Opacity(
      opacity: (t * 2).clamp(0, 1),
      child: Transform.scale(scale: .5 + .5 * t, child: child),
    ),
    child: widget.child,
  );
}

/// A part of a page that breathes while it loads and then fades to the real
/// thing, instead of jumping.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;

  /// Place on the page. Parts arrive one shortly after the other.
  final int index;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  // Parts scrolled out of view come back as they were, without starting over.
  @override
  bool get wantKeepAlive => true;

  late final _c = AnimationController(vsync: this, value: 1);
  bool? _loading, _still;
  double _lift = 0;

  Duration get _wait => Duration(milliseconds: 55 * min(widget.index, 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final loading = Skeleton.of(context);
    final still = Motion.still(context);
    if (loading == _loading && still == _still) return;
    _still = still;
    final was = _loading;
    _loading = loading;
    if (still) {
      _lift = 0;
      _c.value = 1;
    } else if (loading) {
      _c.repeat(
        min: .5,
        max: 1,
        reverse: true,
        period: const Duration(milliseconds: 900),
      );
    } else if (was ?? false) {
      _c
        ..value = .25
        ..animateTo(
          1,
          duration: Motion.move + _wait,
          curve: Interval(
            _wait.inMilliseconds / (Motion.move + _wait).inMilliseconds,
            1,
            curve: Motion.smooth,
          ),
        );
      _lift = 14;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child is KeepsStill && Zoom.of(ModalRoute.of(context)) != null
        ? widget.child
        : AnimatedBuilder(
            animation: _c,
            builder: (_, child) => Opacity(
              opacity: _c.value,
              child: Transform.translate(
                offset: Offset(0, _lift * (1 - _c.value)),
                child: child,
              ),
            ),
            child: widget.child,
          );
  }
}

/// Moves between the steps of a form like pages: forward comes from the right,
/// back comes from the left.
class StepTurn extends StatefulWidget {
  const StepTurn({super.key, required this.step, required this.child});

  final int step;
  final Widget child;

  @override
  State<StepTurn> createState() => _StepTurnState();
}

class _StepTurnState extends State<StepTurn> {
  bool _back = false;

  @override
  void didUpdateWidget(StepTurn old) {
    super.didUpdateWidget(old);
    if (old.step == widget.step) return;
    _back = widget.step < old.step;
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final still = Motion.still(context);
    return AnimatedSwitcher(
      duration: Motion.of(context, Motion.move),
      switchInCurve: Motion.smooth,
      switchOutCurve: Motion.smooth.flipped,
      layoutBuilder: (now, before) {
        final all = [...before, ?now];
        // Going back, the page that leaves lies on top.
        return Stack(
          fit: StackFit.expand,
          children: _back ? all.reversed.toList() : all,
        );
      },
      transitionBuilder: (child, a) {
        if (still) return child;
        final entering = child.key == ValueKey(widget.step);
        final right = entering != _back;
        return SlideTransition(
          key: child.key,
          position: Tween(
            begin: Offset(right ? 1 : -.3, 0),
            end: Offset.zero,
          ).animate(a),
          child: child,
        );
      },
      child: KeyedSubtree(key: ValueKey(widget.step), child: widget.child),
    );
  }
}

/// Pages stop where their content stops. Only a page that can be pulled to
/// refresh moves past its top. Rows that scroll sideways still bounce.
class TopBounce extends BouncingScrollPhysics {
  const TopBounce({super.parent, this.top = true});

  /// Whether the page can be pulled down past its start.
  final bool top;

  @override
  TopBounce applyTo(ScrollPhysics? ancestor) =>
      TopBounce(parent: buildParent(ancestor), top: top);

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (position.axis == Axis.horizontal) return 0;
    final end = position.maxScrollExtent;
    if (position.pixels >= end && value > position.pixels) {
      return value - position.pixels;
    }
    if (position.pixels < end && end < value) return value - end;
    if (top) return 0;
    final start = position.minScrollExtent;
    if (position.pixels <= start && value < position.pixels) {
      return value - position.pixels;
    }
    if (position.pixels > start && value < start) return value - start;
    return 0;
  }
}

/// Pages slide over each other and can be swiped back. On wide screens, where
/// a slide would travel too far, they fade.
class KTransitions extends PageTransitionsBuilder {
  const KTransitions();

  static const _slide = CupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _slide.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _slide.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => null;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
    Widget child,
  ) {
    if (Motion.still(context)) {
      final fade = FadeTransition(opacity: animation, child: child);
      if (route.isFirst) return fade;
      // Keep the Cupertino edge-back recognizer with its translation at rest.
      return _slide.buildTransitions(
        route,
        context,
        kAlwaysCompleteAnimation,
        kAlwaysDismissedAnimation,
        fade,
      );
    }
    if (MediaQuery.sizeOf(context).width >= 900) {
      return FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
        child: child,
      );
    }
    if (Zoom.of(route) == null) {
      return _slide.buildTransitions(
        route,
        context,
        animation,
        secondary,
        child,
      );
    }
    // The photo flies into place while the page appears around it. A swipe
    // back still slides, as on every other page.
    final swiping = route.popGestureInProgress;
    return _slide.buildTransitions(
      route,
      context,
      swiping ? animation : kAlwaysCompleteAnimation,
      secondary,
      FadeTransition(
        opacity: swiping
            ? kAlwaysCompleteAnimation
            : animation.drive(CurveTween(curve: Curves.easeOut)),
        child: child,
      ),
    );
  }
}

/// Pull down to refresh, with the app's own spinner filling up as you pull.
class PullRefresh extends StatelessWidget {
  const PullRefresh(this.onRefresh, {super.key, this.color, this.top = 0});

  final Future<void> Function() onRefresh;
  final Color? color;

  /// Space above the page's content, where the spinner sits.
  final double top;

  @override
  Widget build(BuildContext context) => CupertinoSliverRefreshControl(
    refreshTriggerPullDistance: 90,
    refreshIndicatorExtent: 56,
    onRefresh: () async {
      HapticFeedback.mediumImpact();
      await onRefresh();
    },
    builder: (context, mode, pulled, trigger, extent) {
      final part = (pulled / trigger).clamp(0.0, 1.0);
      final pulling = mode == RefreshIndicatorMode.drag;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: top + pulled / 2 - 26,
            child: Center(
              child: Opacity(
                opacity: part,
                child: PullSpokes(
                  pulling ? part : null,
                  color: color ?? context.k.ink,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// A few dots that fly out once, for the moment something worked.
class Burst extends StatelessWidget {
  const Burst({super.key, required this.child, this.on = true});

  final Widget child;
  final bool on;

  @override
  Widget build(BuildContext context) => !on || Motion.still(context)
      ? child
      : TweenAnimationBuilder(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 1100),
          curve: const Interval(.12, 1, curve: Curves.easeOutQuart),
          builder: (_, t, child) =>
              CustomPaint(painter: _Dots(t), child: child),
          child: child,
        );
}

class _Dots extends CustomPainter {
  _Dots(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 14; i++) {
      final a = i * pi / 7 + (i.isEven ? .14 : 0);
      final far = size.width * (i.isEven ? .95 : .72);
      canvas.drawCircle(
        c + Offset.fromDirection(a, size.width * .3 + far * .6 * t),
        (i % 3 + 2.5) * (1 - t * .5),
        Paint()
          ..color = (i % 3 == 0 ? Brand.leaf : Brand.green).withValues(
            alpha: 1 - t * t,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.t != t;
}

/// Holds a picture that is a little taller than its frame and slides it as the
/// page scrolls.
class Drift extends StatelessWidget {
  const Drift({super.key, required this.child, this.pull = false});

  final Widget child;

  /// Only grows while the page is pulled down, and rests as designed.
  final bool pull;

  @override
  Widget build(BuildContext context) {
    final list = Scrollable.maybeOf(context, axis: Axis.vertical);
    return list == null || Motion.still(context)
        ? child
        : Flow(delegate: _DriftFlow(list, context, pull), children: [child]);
  }
}

class _DriftFlow extends FlowDelegate {
  _DriftFlow(this.list, this.frame, this.pull) : super(repaint: list.position);

  final ScrollableState list;
  final BuildContext frame;
  final bool pull;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints c) =>
      BoxConstraints.tight(Size(c.maxWidth, c.maxHeight * (pull ? 1 : 1.14)));

  @override
  void paintChildren(FlowPaintingContext context) {
    if (pull) {
      final size = context.size;
      final over = max(0.0, -list.position.pixels);
      final grow = 1 + over / size.height * .6;
      return context.paintChild(
        0,
        transform: Matrix4.translationValues(
          size.width * (1 - grow) / 2,
          size.height * (1 - grow) / 2,
          0,
        )..scaleByDouble(grow, grow, 1, 1),
      );
    }
    final view = list.context.findRenderObject()! as RenderBox;
    final box = frame.findRenderObject()! as RenderBox;
    final y = box
        .localToGlobal(box.size.center(Offset.zero), ancestor: view)
        .dy;
    final part = (y / view.size.height).clamp(0.0, 1.0);
    final room = context.getChildSize(0)!.height - context.size.height;
    context.paintChild(
      0,
      transform: Matrix4.translationValues(0, -room * (1 - part), 0),
    );
  }

  @override
  bool shouldRepaint(_DriftFlow old) =>
      old.list != list || old.frame != frame || old.pull != pull;
}
