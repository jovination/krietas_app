import 'dart:math' show max;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'basics.dart';
import 'pages.dart';

/// A bottom sheet that moves on a spring. It follows the finger, can be thrown
/// away or caught on its way, and stretches a little when pulled up.
class SheetRoute<T> extends PopupRoute<T> {
  SheetRoute(this.builder, {super.settings});

  final WidgetBuilder builder;

  /// Speed of the finger when it let go, in sheet heights per second.
  double _speed = 0;

  static final _spring = Motion.spring(.42);

  @override
  Color get barrierColor => Brand.scrim;
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => 'Close';
  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  Simulation _to(double end) {
    final speed = _speed;
    _speed = 0;
    return SpringSimulation(
      _spring,
      controller!.value,
      end,
      speed,
      tolerance: const Tolerance(distance: .001, velocity: .01),
      snapToEnd: true,
    );
  }

  @override
  Simulation createSimulation({required bool forward}) => _to(forward ? 1 : 0);

  bool get _moving => controller!.isAnimating;

  void _grab() => controller!.stop();

  void _drag(double part) => controller!.value -= part;

  Future<void> _release(BuildContext context, double speed) async {
    final away = speed > 1.4 || (controller!.value < .6 && speed > -.4);
    _speed = -speed;
    if (away && await Navigator.of(context).maybePop() && !isActive) return;
    if (isActive) controller!.animateWith(_to(1));
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
  ) => _SheetBody(this);
}

class _SheetBody extends StatefulWidget {
  const _SheetBody(this.route);

  final SheetRoute<dynamic> route;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody>
    with SingleTickerProviderStateMixin {
  final _box = GlobalKey();

  /// How far the sheet is pulled above its place.
  late final _stretch = AnimationController.unbounded(vsync: this);

  double get _height => _box.currentContext?.size?.height ?? 400;

  @override
  void dispose() {
    _stretch.dispose();
    super.dispose();
  }

  void _drag(double dy) {
    final r = widget.route;
    if (r.animation!.value >= 1 && (dy < 0 || _stretch.value > 0)) {
      _stretch.value = (_stretch.value - dy / (3 + _stretch.value / 6)).clamp(
        0,
        60,
      );
    } else {
      r._drag(dy / _height);
    }
  }

  void _end(double speed) {
    if (_stretch.value > 0) {
      _stretch.animateWith(
        SpringSimulation(
          Motion.spring(.4),
          _stretch.value,
          0,
          0,
          snapToEnd: true,
        ),
      );
    }
    if (widget.route.animation!.value < 1 || speed > 0) {
      widget.route._release(context, speed / _height);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      widget.route._grab();
      widget.route._drag(-n.overscroll / _height);
    } else if (n is ScrollEndNotification &&
        widget.route.animation!.value < 1) {
      if (widget.route.isActive && !widget.route._moving) {
        _end(n.dragDetails?.primaryVelocity ?? 0);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.route.animation!;
    final sheet = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragStart: (_) => widget.route._grab(),
        onVerticalDragUpdate: (d) => _drag(d.delta.dy),
        onVerticalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
        onVerticalDragCancel: () => _end(0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: Material(
                key: _box,
                type: MaterialType.transparency,
                child: Builder(builder: widget.route.builder),
              ),
            ),
            AnimatedBuilder(
              animation: _stretch,
              builder: (context, _) =>
                  Container(height: _stretch.value, color: context.k.sheet),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 10),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kContentWidth),
            child: AnimatedBuilder(
              animation: a,
              builder: (context, child) => Motion.still(context)
                  ? Opacity(opacity: a.value, child: child)
                  : FractionalTranslation(
                      translation: Offset(0, 1 - a.value),
                      child: child,
                    ),
              child: sheet,
            ),
          ),
        ),
      ),
    );
  }
}

/// The look of a sheet: grip, title and content that scrolls below them. When
/// the content changes, the sheet grows or shrinks to fit.
class KSheet extends StatelessWidget {
  const KSheet({
    super.key,
    this.title,
    required this.child,
    this.animateSize = true,
  });

  final String? title;
  final bool animateSize;
  final Widget child;

  /// Room under the last button, so it never sits on the edge of the screen.
  /// It shrinks as the keyboard comes up, which already lifts the sheet.
  static double _below(BuildContext context) =>
      max(20, bottomInset(context) - MediaQuery.viewInsetsOf(context).bottom);

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.k.sheet,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
    ),
    padding: EdgeInsets.only(
      top: 12,
      bottom: MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: context.k.quietStrong,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
        const Gap(18),
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
            child: Semantics(
              header: true,
              namesRoute: true,
              child: KText(title!, h(24), max: 2),
            ),
          ),
        Flexible(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  20,
                  title == null ? 0 : 16,
                  20,
                  _below(context),
                ),
                child: animateSize
                    ? AnimatedSize(
                        duration: Motion.of(context, Motion.move),
                        curve: Motion.smooth,
                        alignment: Alignment.topCenter,
                        clipBehavior: Clip.none,
                        child: child,
                      )
                    : child,
              ),
              if (title != null) SoftEdge(context.k.sheet, 16),
            ],
          ),
        ),
      ],
    ),
  );
}
