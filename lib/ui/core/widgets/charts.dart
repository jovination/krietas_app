import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../kit.dart';

/// Smooth line with a soft fill and a label on the last point.
class CurveChart extends StatelessWidget {
  const CurveChart(
    this.points,
    this.tip, {
    super.key,
    this.height = 110,
    this.color = Colors.black,
    this.dot = Brand.green,
    this.labels = true,
  });

  final List<(String, double)> points;
  final String tip;
  final double height;
  final Color color, dot;
  final bool labels;

  @override
  Widget build(BuildContext context) => Semantics(
    label: Skeleton.of(context) ? null : 'Chart. ${points.last.$1}: $tip',
    child: ExcludeSemantics(
      child: Column(
        spacing: 10,
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: Skeleton.of(context)
                ? null
                : _Values(
                    [for (final p in points) p.$2],
                    (v) => Fill(
                      (t) =>
                          CustomPaint(painter: _Curve(v, tip, color, dot, t)),
                    ),
                  ),
          ),
          if (labels)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (i, p) in points.indexed)
                  KText(
                    p.$1,
                    i == points.length - 1 ? b(12) : r(12),
                    color: i == points.length - 1
                        ? color
                        : color.withValues(alpha: .62),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Runs from 0 to 1 once the real numbers are there, to draw a chart.
class Fill extends StatelessWidget {
  const Fill(this.draw, {super.key});

  final Widget Function(double t) draw;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: Skeleton.of(context) ? 0.0 : 1.0),
    duration: Motion.of(context, Motion.fill),
    curve: Motion.smooth,
    builder: (_, t, _) => draw(t.clamp(0, 1)),
  );
}

/// Lets numbers slide to their new place when another period is chosen.
class _Values extends StatelessWidget {
  const _Values(this.values, this.draw);

  final List<double> values;
  final Widget Function(List<double>) draw;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: _ListTween(values),
    duration: Motion.of(context, Motion.move),
    curve: Motion.smooth,
    builder: (_, v, _) => draw(v),
  );
}

class _ListTween extends Tween<List<double>> {
  _ListTween(List<double> end) : super(end: end);

  @override
  List<double> lerp(double t) {
    final a = begin!, b = end!;
    if (a.length != b.length) return b;
    return [for (var i = 0; i < b.length; i++) a[i] + (b[i] - a[i]) * t];
  }
}

class _Curve extends CustomPainter {
  _Curve(this.v, this.tip, this.color, this.dot, this.t);

  /// How much of the line is drawn, 0 to 1.
  final double t;

  final List<double> v;
  final String tip;
  final Color color, dot;

  @override
  void paint(Canvas canvas, Size s) {
    const top = 34.0, side = 6.0;
    Offset at(int i) => Offset(
      side + (s.width - side * 2) * i / (v.length - 1),
      top + (s.height - top - 6) * (1 - v[i].clamp(0, 1)),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = at(i - 1), b = at(i), x = (a.dx + b.dx) / 2;
      line.cubicTo(x, a.dy, x, b.dy, b.dx, b.dy);
    }
    final end = at(v.length - 1);
    final metric = line.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * t);
    final last = t >= 1
        ? end
        : metric.getTangentForOffset(metric.length * t)?.position ?? at(0);
    final fill = Path.from(drawn)
      ..lineTo(last.dx, s.height)
      ..lineTo(side, s.height)
      ..close();
    canvas
      ..drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: .22), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & s),
      )
      ..drawPath(
        drawn,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.5,
      )
      ..drawCircle(last, 7, Paint()..color = color)
      ..drawCircle(last, 4, Paint()..color = dot);
    if (t < .75) return;
    final show = ((t - .75) * 4).clamp(0.0, 1.0);
    final text = TextPainter(
      text: TextSpan(
        text: tip,
        style: b(12).copyWith(
          color: (color.computeLuminance() > .5 ? Colors.black : Colors.white)
              .withValues(alpha: show),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = text.width + 20;
    final box = Rect.fromLTWH(s.width - w, max(0, end.dy - 42), w, 28);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(20)),
      Paint()..color = color.withValues(alpha: show),
    );
    text.paint(canvas, box.topLeft + Offset(10, (28 - text.height) / 2));
  }

  @override
  bool shouldRepaint(_Curve old) =>
      old.v != v || old.t != t || old.tip != tip || old.color != color;
}

/// Rounded bars with a value bubble. Read-only charts highlight the last bar.
class BarsChart extends StatelessWidget {
  const BarsChart(
    this.bars,
    this.tip, {
    super.key,
    this.height = 170,
    this.notes = const [],
    this.radius = 30,
    this.gap = 14,
    this.selectedIndex,
    this.onSelected,
    this.valueLabels,
  }) : assert(
         onSelected == null || (selectedIndex != null && valueLabels != null),
       ),
       assert(valueLabels == null || valueLabels.length == bars.length);

  /// Label and size from 0 to 1.
  final List<(String, double)> bars;
  final List<String> notes;
  final String tip;
  final double height, radius, gap;

  final int? selectedIndex;
  final ValueChanged<int>? onSelected;
  final List<String>? valueLabels;

  Widget _column(
    BuildContext context,
    int i,
    bool selected, {
    bool constrainTip = false,
  }) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    spacing: 8,
    children: [
      if (selected && !Skeleton.of(context))
        FittedBox(
          alignment: !constrainTip || (i != 0 && i != bars.length - 1)
              ? Alignment.center
              : i == 0
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          fit: BoxFit.none,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              tip,
              maxLines: 1,
              style: b(12).copyWith(color: Colors.white),
            ),
          ),
        )
      else if (i < notes.length && notes[i].isNotEmpty)
        KText(notes[i], b(11), color: Brand.forest),
      TweenAnimationBuilder(
        // Real bars grow from the ground, never from those of the placeholder.
        key: ValueKey(Skeleton.of(context)),
        tween: Tween(begin: .04, end: Skeleton.of(context) ? .4 : bars[i].$2),
        duration: Motion.of(context, Motion.fill),
        curve: Motion.smooth,
        builder: (_, v, bar) => SizedBox(
          height: (height - 40) * v.clamp(.04, 1),
          width: double.infinity,
          child: bar,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected ? Colors.black : const Color(0xFFC9FBB0),
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      if (bars[i].$1.isNotEmpty)
        KText(bars[i].$1, selected ? b(12) : r(12), color: Colors.black),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final select = onSelected;
    if (select == null) {
      return Semantics(
        label: Skeleton.of(context) ? null : 'Chart. ${bars.last.$1}: $tip',
        child: ExcludeSemantics(
          child: SizedBox(
            height: height + 30,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++) ...[
                  if (i > 0) Gap(gap),
                  Expanded(child: _column(context, i, i == bars.length - 1)),
                ],
              ],
            ),
          ),
        ),
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        // Split the visual gaps between neighbouring targets. On compact screens
        // allow horizontal scrolling rather than squeezing the touch targets.
        final barWidth = max(
          48.0 - gap / 2,
          (box.maxWidth - gap * (bars.length - 1)) / bars.length,
        );
        final scrolls =
            barWidth * bars.length + gap * (bars.length - 1) >
            box.maxWidth + .01;
        final chartHeight = height + 30 + max(0.0, scaler.scale(12) - 12) * 3;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: scrolls ? Clip.hardEdge : Clip.none,
          child: SizedBox(
            height: chartHeight,
            child: Row(
              children: [
                for (var i = 0; i < bars.length; i++)
                  Tap(
                    label: '${bars[i].$1}, ${valueLabels![i]}',
                    selected: i == selectedIndex,
                    onTap: () => select(i),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: i == 0 ? 0 : gap / 2,
                        end: i == bars.length - 1 ? 0 : gap / 2,
                      ),
                      child: SizedBox(
                        width: barWidth,
                        height: chartHeight,
                        child: ExcludeSemantics(
                          child: _column(
                            context,
                            i,
                            i == selectedIndex,
                            constrainTip: scrolls || scaler.scale(12) > 15,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class Donut extends StatelessWidget {
  const Donut(
    this.parts, {
    super.key,
    required this.child,
    this.size = 180,
    this.stroke = 27,
  });

  final List<(double, Color)> parts;
  final Widget child;
  final double size, stroke;

  /// Long amounts get smaller so they stay inside the ring.
  Widget get _middle => Center(
    child: SizedBox.square(
      dimension: (size - stroke * 2) * .82,
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Skeleton.of(context)
        ? CustomPaint(
            painter: _Donut([(1, context.k.quiet)], stroke, 1),
            child: _middle,
          )
        : _Values(
            [for (final p in parts) p.$1],
            (v) => Fill(
              (t) => CustomPaint(
                painter: _Donut(
                  [for (final (i, x) in v.indexed) (x, parts[i].$2)],
                  stroke,
                  t,
                ),
                child: _middle,
              ),
            ),
          ),
  );
}

/// A piece of the ring whose four corners are rounded by 10, or by less
/// where the ring or the piece is too small for that.
Path ringPiece(
  Offset centre,
  double outer,
  double stroke,
  double from,
  double sweep,
) {
  final inner = outer - stroke, half = sin(min(sweep, pi) / 2);
  final fits = half >= 1 ? stroke / 2 : inner * half / (1 - half);
  final r = min(10.0, min(stroke / 2, fits));
  final out = asin(r / (outer - r)), into = asin(r / (inner + r));
  final to = from + sweep, round = Radius.circular(r);
  Offset on(double distance, double angle) =>
      centre + Offset.fromDirection(angle, distance);
  final outEdge = (outer - r) * cos(out), inEdge = (inner + r) * cos(into);
  final outerBox = Rect.fromCircle(center: centre, radius: outer);
  final innerBox = Rect.fromCircle(center: centre, radius: inner);
  final path = Path()..moveTo(on(outEdge, from).dx, on(outEdge, from).dy);
  void corner(Offset end) => path.arcToPoint(end, radius: round);
  void line(Offset end) => path.lineTo(end.dx, end.dy);
  corner(on(outer, from + out));
  path.arcTo(outerBox, from + out, sweep - out * 2, false);
  corner(on(outEdge, to));
  line(on(inEdge, to));
  corner(on(inner, to - into));
  path.arcTo(innerBox, to - into, into * 2 - sweep, false);
  corner(on(inEdge, from));
  return path..close();
}

class _Donut extends CustomPainter {
  _Donut(this.parts, this.stroke, this.t);

  final double t;

  final List<(double, Color)> parts;
  final double stroke;

  @override
  void paint(Canvas canvas, Size s) {
    final total = parts.fold(0.0, (a, p) => a + p.$1);
    if (total == 0) return;
    final gap = parts.length > 1 ? .06 : 0.0;
    var at = -pi / 2;
    for (final (v, c) in parts) {
      final sweep = pi * 2 * v / total * t;
      if (sweep > gap) {
        final paint = Paint()..color = c;
        if (sweep - gap > pi * 2 - .001) {
          canvas.drawCircle(
            s.center(Offset.zero),
            (s.width - stroke) / 2,
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = stroke,
          );
        } else {
          canvas.drawPath(
            ringPiece(
              s.center(Offset.zero),
              s.width / 2,
              stroke,
              at + gap / 2,
              sweep - gap,
            ),
            paint,
          );
        }
      }
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(_Donut old) => true;
}

/// A row with a number and a track, used in funnels and score lists.
class TrackRow extends StatelessWidget {
  const TrackRow(
    this.title,
    this.value,
    this.part, {
    super.key,
    this.sub,
    this.color,
  });

  final String title, value;
  final String? sub;
  final double part;
  final Color? color;

  @override
  Widget build(BuildContext context) => VStack(8, [
    Row(
      children: [
        Expanded(child: TitleSub(title, sub, subSize: 13)),
        KText(value, b(18)),
      ],
    ),
    Track(part, color: color),
  ]);
}

class Track extends StatelessWidget {
  const Track(
    this.part, {
    super.key,
    this.color,
    this.height = 12,
    this.bg,
    this.slow = true,
  });

  /// Off when [part] already moves by itself, such as in a video.
  final bool slow;

  final double part, height;
  final Color? color, bg;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: bg ?? context.k.soft,
      borderRadius: BorderRadius.circular(height),
    ),
    child: TweenAnimationBuilder(
      key: ValueKey(Skeleton.of(context)),
      tween: Tween(
        begin: 0.0,
        end: Skeleton.of(context)
            ? .5
            : part == 0
            ? 0.0
            : part.clamp(.04, 1).toDouble(),
      ),
      duration: Motion.of(context, slow ? Motion.fill : Duration.zero),
      curve: Motion.smooth,
      builder: (_, v, bar) => FractionallySizedBox(widthFactor: v, child: bar),
      child: Container(
        decoration: BoxDecoration(
          color: Skeleton.of(context)
              ? Skeleton.tone(context)
              : color ?? Brand.green,
          borderRadius: BorderRadius.circular(height),
        ),
      ),
    ),
  );
}

/// White pill on a green card that opens the list of periods.
class PeriodPill extends StatelessWidget {
  const PeriodPill(this.period, this.onTap, {super.key});

  final String period;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Period, $period',
    onTap: onTap,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        spacing: 4,
        children: [
          KText(period, b(12), color: Colors.black),
          const KIcon(KIcons.chevronRight, size: 14, color: Colors.black),
        ],
      ),
    ),
  );
}
