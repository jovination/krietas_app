import 'dart:math' as math;
import 'dart:math' show min;

import 'package:flutter/physics.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/uploads/local_upload.dart';
import '../../../data/uploads/upload.dart';
import '../feel.dart';
import '../motion.dart';
import '../saved_picture.dart';
import '../theme/icons.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'glass_lens.dart';

/// Turns everything below it into its own loading screen: text becomes bars,
/// photos become blocks. Each page therefore has a skeleton with its own layout.
class Skeleton extends InheritedWidget {
  const Skeleton({super.key, required this.active, required super.child});

  final bool active;

  static bool of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Skeleton>()?.active ?? false;

  /// The one grey of loading shapes, lighter on the dark money pages.
  static Color tone(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<OnDark>() == null
      ? c.k.quiet
      : const Color(0x1FFFFFFF);

  @override
  bool updateShouldNotify(Skeleton old) => old.active != active;
}

/// Marks the dark green part of a page.
class OnDark extends InheritedWidget {
  const OnDark({super.key, required super.child});

  @override
  bool updateShouldNotify(OnDark old) => false;
}

/// While a page loads, text is a thin line for every line it will have.
class _Lines extends CustomPainter {
  _Lines(this.text, this.color, this.scaler);

  final Text text;
  final Color color;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final p = TextPainter(
      text: TextSpan(text: text.data, style: text.style),
      textAlign: text.textAlign ?? TextAlign.start,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: text.maxLines,
    )..layout(minWidth: size.width, maxWidth: size.width + .5);
    final thick = (text.style!.fontSize! * .58).clamp(8.0, 16.0);
    for (final l in p.computeLineMetrics()) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            l.left,
            l.baseline - l.ascent + (l.height - thick) / 2,
            l.width.clamp(min(thick, size.width), size.width),
            thick,
          ),
          Radius.circular(thick / 2),
        ),
        Paint()..color = color,
      );
    }
    p.dispose();
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.text.data != text.data || old.color != color;
}

/// Text in the app's type scale.
/// Tells buttons and icons that they sit on a white card, so they turn grey
/// there and white on the page.
class OnCard extends InheritedWidget {
  const OnCard({super.key, required super.child});

  static Color plain(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<OnCard>() == null
      ? c.k.card
      : c.k.soft;

  @override
  bool updateShouldNotify(OnCard old) => false;
}

class KText extends StatelessWidget {
  const KText(
    this.text,
    this.style, {
    super.key,
    this.color,
    this.align,
    this.max,
  });

  final String text;
  final TextStyle style;
  final Color? color;
  final TextAlign? align;
  final int? max;

  @override
  Widget build(BuildContext context) {
    final t = Text(
      text,
      style: style.copyWith(color: color ?? context.k.ink),
      textAlign: align,
      maxLines: max,
      overflow: max == null ? null : TextOverflow.ellipsis,
    );
    if (!Skeleton.of(context)) return t;
    return ExcludeSemantics(
      child: CustomPaint(
        foregroundPainter: _Lines(
          t,
          Skeleton.tone(context),
          MediaQuery.textScalerOf(context),
        ),
        child: Opacity(opacity: 0, child: t),
      ),
    );
  }
}

class KIcon extends StatelessWidget {
  const KIcon(this.icon, {super.key, this.size = 22, this.color});

  final KIcons icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Skeleton.of(context)
        ? null
        : SvgPicture.asset(
            icon.asset,
            excludeFromSemantics: true,
            colorFilter: ColorFilter.mode(
              color ?? context.k.ink,
              BlendMode.srcIn,
            ),
          ),
  );
}

/// Anything that can be pressed. It sinks under the finger, springs back when
/// let go, and is announced as a button by screen readers.
class Tap extends StatefulWidget {
  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.label,
    this.selected,
    this.dim = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;

  /// Off for glass, which only blurs what is behind it at full strength.
  final bool dim;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> with SingleTickerProviderStateMixin {
  static final _in = Motion.spring(.2), _out = Motion.spring(.38, .3);

  late final _press = AnimationController.unbounded(vsync: this)
    ..addListener(_settle);
  double _shrink = .03;
  bool _focus = false, _letGo = false;

  void _spring(SpringDescription s, double to) => _press.animateWith(
    SpringSimulation(s, _press.value, to, _press.velocity, snapToEnd: true),
  );

  void _down() {
    // Small buttons move as many points as large cards do.
    final size = context.size ?? const Size.square(100);
    _shrink = Motion.still(context)
        ? 0
        : (6 / size.longestSide).clamp(.014, .07);
    _letGo = false;
    _spring(_in, 1);
  }

  void _up() {
    _letGo = true;
    _settle();
  }

  /// A quick touch still sinks far enough to be seen before it comes back.
  void _settle() {
    if (_letGo && _press.value > .7) {
      _letGo = false;
      _spring(_out, 0);
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null && !Skeleton.of(context);
    if (!on) return widget.child;
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      selected: widget.selected,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap!(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _down(),
          onTapCancel: _up,
          onTapUp: (_) => _up(),
          onTap: () {
            if (widget.selected != null) Feel.pick();
            widget.onTap!();
          },
          child: AnimatedBuilder(
            animation: _press,
            builder: (_, child) => Opacity(
              opacity: widget.dim
                  ? (1 - .24 * _press.value.clamp(0, 1)) * (_focus ? .8 : 1)
                  : 1,
              child: Transform.scale(
                scale: 1 - _shrink * _press.value,
                child: child,
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Liquid glass: blurs what is behind it, with a tint and light on the edge.
/// Every glass part of the app is made here, so they all look the same.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 22,
    this.color,
    this.line,
    this.blur = 12,
    this.lens = true,
    this.padding,
    this.width,
    this.height,
  });

  /// Dark glass, used for buttons on photos.
  const Glass.photo({
    super.key,
    required this.child,
    this.radius = 22,
    this.color = Brand.glassOnPhoto,
    this.line = Colors.transparent,
    this.blur = 12,
    this.lens = true,
    this.padding,
    this.width,
    this.height,
  });

  /// Darker, with a light line: labels on photos.
  const Glass.label({
    super.key,
    required this.child,
    this.radius = 22,
    this.lens = true,
    this.padding,
    this.width,
    this.height,
  }) : color = Brand.glassBadge,
       line = Brand.glassBadgeLine,
       blur = 12;

  /// Darkest and softest: bars and boxes with text on photos.
  const Glass.panel({
    super.key,
    required this.child,
    this.radius = 28,
    this.padding,
    this.width,
    this.height,
  }) : color = Brand.glassPanel,
       line = Colors.transparent,
       blur = 18,
       lens = true;

  final Widget child;
  final double radius, blur;

  /// Bends what is behind the edge. Off for small parts in long lists, where
  /// it can't be seen but still costs time to draw.
  final bool lens;
  final Color? color, line;
  final EdgeInsets? padding;
  final double? width, height;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    if (Skeleton.of(context)) {
      return Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: Skeleton.tone(context),
          borderRadius: br,
        ),
        child: Opacity(opacity: 0, child: child),
      );
    }
    final surface = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.k.glass,
        borderRadius: br,
        // A see-through line would still take a point of room.
        border: line == Colors.transparent
            ? null
            : Border.all(color: line ?? context.k.glassLine),
      ),
      child: child,
    );
    return GlassLens(radius: radius, frost: blur, bend: lens, child: surface);
  }
}

/// A photo from the app bundle or the network, with the design's corner shapes.
class Photo extends StatelessWidget {
  const Photo(
    this.src, {
    super.key,
    this.width,
    this.height,
    this.radius = 0,
    this.border,
    this.shade,
    this.child,
    this.padding,
    this.align = Alignment.center,
    this.zoom = 1,
    this.drift = false,
    this.pull = false,
    this.blank = KIcons.profile,
  });

  /// A round profile photo.
  const Photo.round(this.src, double size, {super.key, this.border})
    : width = size,
      height = size,
      radius = size / 2,
      shade = null,
      child = null,
      padding = null,
      align = Alignment.center,
      drift = false,
      pull = false,
      blank = KIcons.profile,
      zoom = 1;

  final String src;

  /// Stands here while nobody has added a picture.
  final KIcons blank;
  final double? width, height;
  final double radius;
  final Border? border;
  final Gradient? shade;
  final Widget? child;
  final EdgeInsets? padding;
  final Alignment align;

  /// Lets the picture move a little slower than the page while scrolling.
  final bool drift;

  /// Lets the picture grow while the page is pulled down.
  final bool pull;

  /// Enlarges the picture around [align], like a crop in Figma.
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    if (Skeleton.of(context)) {
      return Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: Skeleton.tone(context),
          borderRadius: br,
        ),
        child: child == null ? null : Opacity(opacity: 0, child: child),
      );
    }
    if (isWebFile(src) && !isPublicVideo(src) ||
        isLocalAttachment(src) && !isImageAttachment(src)) {
      return Container(
        width: width,
        height: height,
        padding: padding,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: shade == null ? context.k.quiet : Colors.black,
          borderRadius: br,
        ),
        child:
            child ??
            Semantics(
              label: attachmentName(src),
              child: KIcon(
                RegExp(
                      r'\.(mp4|mov|m4v|webm)$',
                      caseSensitive: false,
                    ).hasMatch(Uri.tryParse(src)?.path ?? src)
                    ? KIcons.playFill
                    : KIcons.document,
                size: 26,
              ),
            ),
      );
    }
    if (src.isEmpty) {
      // Nobody has added a picture yet.
      return Container(
        width: width,
        height: height,
        padding: padding,
        alignment: child == null ? Alignment.center : null,
        decoration: BoxDecoration(
          color: shade == null ? context.k.quiet : const Color(0xFF1F2A20),
          borderRadius: br,
          border: border,
        ),
        child: child != null
            ? Stack(
                fit: StackFit.passthrough,
                children: [
                  Positioned.fill(
                    child: Center(
                      child: KIcon(
                        blank,
                        size: 56,
                        color: shade == null
                            ? context.k.muted
                            : const Color(0x40FFFFFF),
                      ),
                    ),
                  ),
                  child!,
                ],
              )
            : LayoutBuilder(
                builder: (context, box) => KIcon(
                  blank,
                  size: (box.biggest.shortestSide * .42).clamp(12, 40),
                  color: context.k.muted,
                ),
              ),
      );
    }
    final image = isLocalAttachment(src)
        ? localImage(src)
        : src.startsWith('http')
        ? webPicture(
            src,
            side:
                // A tile that shares its row is about as wide as it is high.
                math.max(width ?? 0, height ?? (width == null ? 390 : 0)) *
                math.min(MediaQuery.devicePixelRatioOf(context), 2.5),
          )
        : AssetImage(src) as ImageProvider;
    final picture = DecoratedBox(
      decoration: BoxDecoration(
        color: src.startsWith('http') ? context.k.quiet : null,
        image: DecorationImage(
          image: image,
          fit: BoxFit.cover,
          alignment: align,
          // A picture that is gone leaves the quiet colour behind it.
          onError: (_, _) {},
        ),
      ),
    );
    return Container(
      width: width,
      height: height,
      foregroundDecoration: border == null
          ? null
          : BoxDecoration(border: border, borderRadius: br),
      child: ClipRRect(
        borderRadius: br,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: Transform.scale(
                scale: zoom,
                alignment: align,
                child: drift || pull
                    ? Drift(pull: pull, child: picture)
                    : picture,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(gradient: shade),
              child: Padding(
                padding: padding ?? EdgeInsets.zero,
                child: child ?? const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dark gradients that keep text readable on photos.
abstract final class Shades {
  static LinearGradient _v(List<double> a, List<double> stops) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [for (final x in a) Colors.black.withValues(alpha: x)],
        stops: stops,
      );

  static final card = _v([.35, .1, .88], [0, .35, 1]);
  static final cover = _v([.5, 0, .86], [0, .35, 1]);
  static final post = _v([.3, 0, .8], [0, .3, 1]);
  static final moment = _v([.12, .05, .92], [0, .35, .92]);
  static final tile = _v([0, .88], [.25, 1]);
}

/// The Krietas word mark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.height = 30, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Krietas',
    child: SvgPicture.asset(
      'assets/brand/wordmark.svg',
      height: height,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(
        color ?? context.k.tintText,
        BlendMode.srcIn,
      ),
    ),
  );
}

class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size);
}

class HairLine extends StatelessWidget {
  const HairLine({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    color: Skeleton.of(context) ? null : color ?? context.k.quiet,
  );
}

/// Smaller helper for vertical lists with equal spacing.
class VStack extends StatelessWidget {
  const VStack(
    this.gap,
    this.children, {
    super.key,
    this.align = CrossAxisAlignment.stretch,
  });

  final double gap;
  final List<Widget> children;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: align,
    mainAxisSize: MainAxisSize.min,
    spacing: gap,
    children: children,
  );
}

/// People's own words, cut after a few lines. A tap shows all of them.
class LongText extends StatefulWidget {
  const LongText(
    this.text,
    this.style, {
    super.key,
    this.color,
    this.align,
    this.max = 3,
    this.fits = 110,
    this.cue = true,
  });

  final String text;
  final TextStyle style;
  final Color? color;
  final TextAlign? align;
  final int max;

  /// Texts up to this length are never cut, so they aren't tappable.
  final int fits;

  /// Writes "Read more" under the text.
  final bool cue;

  @override
  State<LongText> createState() => _LongTextState();
}

class _LongTextState extends State<LongText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final long =
        w.text.length > w.fits || '\n'.allMatches(w.text).length >= w.max;
    final text = KText(
      w.text,
      w.style,
      color: w.color,
      align: w.align,
      max: long && !_open ? w.max : null,
    );
    if (!long) return text;
    return Tap(
      label: '${w.text}. ${_open ? 'Show less' : 'Read more'}',
      onTap: () => setState(() => _open = !_open),
      child: w.cue
          ? VStack(6, [
              text,
              KText(_open ? 'Show less' : 'Read more', b(14), color: w.color),
            ])
          : text,
    );
  }
}

/// Round photo with the green "active" dot.
class FacePhoto extends StatelessWidget {
  const FacePhoto(
    this.photo,
    this.size, {
    super.key,
    this.online = false,
    this.edge,
    this.ring = false,
  });

  final String photo;
  final double size;
  final bool online;

  /// Also a green line around someone who is there.
  final bool ring;

  /// What the photo lies on, a card unless told.
  final Color? edge;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      children: [
        if (ring && online)
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Brand.green, width: 2),
            ),
            child: Photo.round(photo, size - 8),
          )
        else
          Photo.round(photo, size),
        if (online && !Skeleton.of(context))
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size < 50 ? 14 : 16,
              height: size < 50 ? 14 : 16,
              decoration: BoxDecoration(
                color: Brand.green,
                shape: BoxShape.circle,
                border: Border.all(color: edge ?? context.k.card, width: 3),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Title above a muted line, used in nearly every row.
/// Title above a muted line, used in nearly every row.
class TitleSub extends StatelessWidget {
  const TitleSub(
    this.title,
    this.sub, {
    super.key,
    this.size = 16,
    this.subSize = 14,
    this.color,
    this.subColor,
    this.verified = false,
    this.brief = false,
  });

  /// One line for each, in lists where a tap shows all of it.
  final bool brief;
  final String title;
  final String? sub;
  final double size, subSize;
  final Color? color, subColor;
  final bool verified;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 2,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Flexible(
            child: KText(title, b(size), color: color, max: brief ? 1 : 2),
          ),
          if (verified)
            KIcon(KIcons.verifiedFill, size: size + 1, color: Brand.green),
        ],
      ),
      if (sub?.isNotEmpty ?? false)
        KText(
          sub!,
          r(subSize),
          color: subColor ?? context.k.muted,
          max: brief ? 1 : null,
        ),
    ],
  );
}
