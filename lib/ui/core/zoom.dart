import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'widgets/basics.dart';

/// The photo that was touched last. A page that opens right after can continue
/// from it, so the picture grows into the page.
class Zoom {
  Zoom._(this.photo);

  final String photo;

  static Zoom? _touched;
  static DateTime _at = DateTime(0);
  static final _routes = Expando<(Zoom?,)>();

  static void _touch(Zoom z) {
    _touched = z;
    _at = DateTime.now();
  }

  /// The photo this page grew out of, or null when it opened another way.
  static Zoom? of(ModalRoute<Object?>? route) {
    if (route == null) return null;
    final known = _routes[route];
    if (known != null) return known.$1;
    final fresh = DateTime.now().difference(_at).inMilliseconds < 600;
    final z = fresh ? _touched : null;
    _touched = null;
    _routes[route] = (z,);
    return z;
  }
}

/// Put around a card that opens a page with a big cover.
class ZoomArea extends StatefulWidget {
  const ZoomArea(this.photo, {super.key, required this.child});

  final String photo;
  final Widget child;

  @override
  State<ZoomArea> createState() => _ZoomAreaState();
}

class _ZoomAreaState extends State<ZoomArea> {
  late Zoom _zoom = Zoom._(widget.photo);

  @override
  void didUpdateWidget(ZoomArea old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo) _zoom = Zoom._(widget.photo);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerUp: (_) => Zoom._touch(_zoom),
    child: _ZoomScope(_zoom, child: widget.child),
  );
}

class _ZoomScope extends InheritedWidget {
  const _ZoomScope(this.zoom, {required super.child});

  final Zoom zoom;

  @override
  bool updateShouldNotify(_ZoomScope old) => old.zoom != zoom;
}

/// The photo inside a [ZoomArea].
class ZoomPhoto extends StatelessWidget {
  const ZoomPhoto({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = context.dependOnInheritedWidgetOfExactType<_ZoomScope>()?.zoom;
    return z == null || Skeleton.of(context) || Motion.still(context)
        ? child
        : Hero(tag: z, flightShuttleBuilder: _fly, child: child);
  }
}

/// The big cover that a [ZoomPhoto] grows into. It shows the touched photo from
/// the first moment, also while the rest of the page still loads.
class ZoomCover extends StatefulWidget {
  const ZoomCover({
    super.key,
    required this.height,
    required this.radius,
    required this.child,
  });

  final double height, radius;
  final Widget child;

  @override
  State<ZoomCover> createState() => _ZoomCoverState();
}

class _ZoomCoverState extends State<ZoomCover> {
  ModalRoute<Object?>? _route;
  Animation<double>? _page;
  bool _landed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final page = _route?.animation;
    if (page == _page) return;
    _page?.removeStatusListener(_arrive);
    _page = page?..addStatusListener(_arrive);
    _landed = _done;
  }

  /// While the photo's way is measured, the hidden page also says completed.
  bool get _done =>
      _page == null || _page!.isCompleted && !(_route?.offstage ?? false);

  void _arrive(AnimationStatus _) {
    if (!_done || _landed) return;
    // The photo is put back on the page in this frame; fade from the next one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _landed = true);
    });
  }

  @override
  void dispose() {
    _page?.removeStatusListener(_arrive);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ZoomCover(:height, :radius, :child) = widget;
    final z = Zoom.of(ModalRoute.of(context));
    if (z == null || Motion.still(context)) return child;
    return Hero(
      tag: z,
      flightShuttleBuilder: _fly,
      // The words fade in once the photo has landed and they have loaded.
      child: AnimatedSwitcher(
        duration: Motion.move,
        transitionBuilder: (c, a) =>
            c.key == _bare ? c : FadeTransition(opacity: a, child: c),
        child: !_landed || Skeleton.of(context)
            ? Skeleton(
                key: _bare,
                active: false,
                child: Photo(z.photo, height: height, radius: radius),
              )
            : KeyedSubtree(key: const ValueKey('ready'), child: child),
      ),
    );
  }
}

const _bare = ValueKey('bare');

/// The photo travels alone; what is written on it at the other end fades in on
/// the way.
Widget _fly(
  BuildContext context,
  Animation<double> a,
  HeroFlightDirection d,
  BuildContext from,
  BuildContext to,
) {
  final end = to.widget as Hero;
  final size = (to.findRenderObject()! as RenderBox).size;
  final there = d == HeroFlightDirection.push ? a : ReverseAnimation(a);
  return Stack(
    fit: StackFit.expand,
    children: [
      Photo((end.tag as Zoom).photo, radius: 38),
      ClipRRect(
        borderRadius: BorderRadius.circular(38),
        child: FadeTransition(
          opacity: there.drive(CurveTween(curve: const Interval(.45, 1))),
          child: OverflowBox(
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            // Text needs a page under it, or it is underlined in yellow.
            child: Material(type: MaterialType.transparency, child: end.child),
          ),
        ),
      ),
    ],
  );
}

/// Covers that already show their photo do not fade in once more.
abstract interface class KeepsStill {}
