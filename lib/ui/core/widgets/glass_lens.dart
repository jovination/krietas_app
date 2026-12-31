import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// A frosted lens behind the control's own tint, stroke and content.
/// Only the rounded rim bends the backdrop. The label never passes through
/// either filter, even while the button is being pressed or scrolled.
class GlassLens extends StatelessWidget {
  const GlassLens({
    super.key,
    required this.radius,
    required this.frost,
    required this.child,
    this.bend = true,
  });

  final double radius, frost;
  final bool bend;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: frost, sigmaY: frost),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (bend)
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipPath(
                    clipper: _Bevel(radius),
                    child: LayoutBuilder(
                      builder: (_, box) => RawMagnifier(
                        size: box.biggest,
                        // Keep displacement local on wide pills and on circles.
                        magnificationScale:
                            1 + 5 / math.max(44, box.biggest.longestSide),
                      ),
                    ),
                  ),
                ),
              ),
            // A bar across the whole page has no edge to light.
            if (radius == 0)
              child
            else
              CustomPaint(foregroundPainter: _RimLight(radius), child: child),
          ],
        ),
      ),
    );
  }
}

class _Bevel extends CustomClipper<Path> {
  const _Bevel(this.radius);
  final double radius;

  @override
  Path getClip(Size size) {
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).scaleRadii();
    final depth = math.min(4.0, size.shortestSide / 8);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outer)
      ..addRRect(outer.deflate(depth));
  }

  @override
  bool shouldReclip(_Bevel old) => old.radius != radius;
}

class _RimLight extends CustomPainter {
  const _RimLight(this.radius);
  final double radius;

  // Feather a warm upper-left glint and a cool return along the inside edge.
  // The existing fill and any explicit 1-point stroke remain independent.
  static const _light = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0x52FFF6EB),
      Color(0x04FFFFFF),
      Color(0x00FFFFFF),
      Color(0x26DEEFFF),
    ],
    stops: [0, .28, .69, 1],
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outline = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius),
    ).scaleRadii();
    canvas.drawRRect(
      outline.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = _light.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimLight old) => old.radius != radius;
}
