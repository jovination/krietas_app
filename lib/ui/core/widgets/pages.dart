import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../feel.dart';
import '../motion.dart';
import '../theme/icons.dart';
import '../theme/palette.dart';
import '../theme/photos.dart';
import '../theme/type.dart';
import 'basics.dart';
import 'chevron_wave.dart';
import 'controls.dart';
import 'more_list.dart';

/// White time and battery icons, for pages whose top is dark in both themes.
///
/// [backdrop] repeats the page background behind those icons, so content that
/// scrolls up never mixes with them. [scrim] darkens the top of a photo.
class LightStatusBar extends StatelessWidget {
  const LightStatusBar({
    super.key,
    this.backdrop,
    this.scrim = false,
    required this.child,
  });

  final Decoration? backdrop;
  final bool scrim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          if (backdrop != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ClipRect(
                  clipper: _TopStrip(top),
                  child: DecoratedBox(decoration: backdrop!),
                ),
              ),
            ),
          if (scrim)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: top * 1.6,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopStrip extends CustomClipper<Rect> {
  const _TopStrip(this.height);

  final double height;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, height);

  @override
  bool shouldReclip(_TopStrip old) => old.height != height;
}

/// Shown when a result page is opened for something that has not happened.
class NotDoneYet extends StatelessWidget {
  const NotDoneYet({
    super.key,
    required this.title,
    required this.sub,
    required this.action,
    required this.route,
  });

  final String title, sub, action, route;

  @override
  Widget build(BuildContext context) => KPage(
    title: '',
    onBack: () => goBack(context, route),
    children: [
      EmptyState(
        photos: const [Photos.coffee, Photos.funkyPhone, Photos.tote],
        title: title,
        sub: sub,
        action: action,
        onAction: () => context.pushReplacement(route),
      ),
    ],
  );
}

/// Content never grows wider than this, so tablets, desktop and web keep the
/// phone design readable.
const kContentWidth = 560.0;

/// Space above the first row: under the status bar on phones, a margin elsewhere.
double topInset(BuildContext c) {
  final t = MediaQuery.viewPaddingOf(c).top;
  return t > 0 ? t + 5 : 20;
}

/// Extra space at the end of a page.
abstract final class Room {
  /// The bar that floats over a page, with a small gap above it.
  static const bar = 71.0;

  /// The round buttons at the top of a page, and so the height of that row.
  static const round = 48.0;
}

/// Room under the last thing on a page, clear of the phone's own bar.
double bottomInset(BuildContext c) {
  final v = MediaQuery.viewPaddingOf(c).bottom;
  // At least 50, also on phones with a thin bar or none.
  return v + 16 < 50 ? 50 : v + 16;
}

void goBack(BuildContext c, [String fallback = '/']) =>
    c.canPop() ? c.pop() : c.go(fallback);

/// Back button, centred title and an optional action.
class TopBar extends StatelessWidget {
  const TopBar(
    this.title, {
    super.key,
    this.close = false,
    this.onBack,
    this.action,
    this.onDark = false,
  });

  final String title;
  final bool close, onDark;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Skeleton(
    active: false,
    child: SizedBox(
      height: Room.round,
      child: Row(
        children: [
          RoundBtn(
            close ? KIcons.x : KIcons.chevronLeft,
            onBack ?? () => goBack(context),
            label: close ? 'Close' : 'Back',
            glass: true,
            bg: onDark ? Brand.glassOnDark : null,
            fg: onDark ? Colors.white : null,
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Center(
                child: KText(
                  title,
                  b(18),
                  max: 1,
                  color: onDark ? Colors.white : null,
                ),
              ),
            ),
          ),
          SizedBox(
            width: Room.round,
            // It looks ready, but has nothing to work with yet.
            child: IgnorePointer(ignoring: Skeleton.of(context), child: action),
          ),
        ],
      ),
    ),
  );
}

/// The standard page: soft background, scrolling content, optional fixed footer.
class KPage extends StatelessWidget {
  const KPage({
    super.key,
    this.title,
    this.top,
    required this.children,
    this.footer = const [],
    this.action,
    this.gap = 16,
    this.glow = false,
    this.close = false,
    this.white = false,
    this.onBack,
    this.onRefresh,
    this.bottomSpace = 0,
    this.controller,
  });

  final String? title;

  /// Replaces the standard top bar.
  final Widget? top;
  final List<Widget> children, footer;
  final Widget? action;
  final double gap, bottomSpace;
  final bool glow, close, white;
  final VoidCallback? onBack;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final bar =
        top ??
        (title == null
            ? null
            : TopBar(title!, close: close, onBack: onBack, action: action));
    final list = CustomScrollView(
      controller: controller,
      physics: onRefresh == null
          ? null
          : const AlwaysScrollableScrollPhysics(parent: TopBounce()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (onRefresh != null)
          PullRefresh(onRefresh!, top: bar == null ? topInset(context) : 0),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            20,
            bar == null ? topInset(context) : gap,
            20,
            footer.isEmpty ? bottomSpace + bottomInset(context) : 24,
          ),
          sliver: SliverList.list(
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) Gap(gap),
                Reveal(
                  key: c.key is LocalKey ? c.key : null,
                  index: i,
                  child: c,
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final page = white ? k.pageWhite : k.page;
    // The colour of the page at a height, which the glow changes.
    Color at(double y) => glow
        ? Color.alphaBlend(
            k.glow.withValues(
              alpha: ((1 - y / 252 - .06) / .92).clamp(0, 1).toDouble(),
            ),
            page,
          )
        : page;
    final clock = MediaQuery.viewPaddingOf(context).top;
    return Scaffold(
      backgroundColor: page,
      body: Stack(
        children: [
          if (glow)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 252,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [k.glow.withValues(alpha: 0), k.glow],
                    stops: const [.06, .98],
                  ),
                ),
              ),
            ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kContentWidth),
              child: Column(
                children: [
                  // The title stays while the page moves under it.
                  if (bar != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        topInset(context),
                        20,
                        0,
                      ),
                      child: bar,
                    ),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        list,
                        if (bar != null)
                          SoftEdge(
                            at(topInset(context) + Room.round),
                            min(gap, 16),
                          )
                        else if (clock > 0)
                          SoftEdge(at(clock), 5, above: clock, start: at(0)),
                        if (footer.isNotEmpty) SoftEdge(page, 24, bottom: true),
                      ],
                    ),
                  ),
                  if (footer.isNotEmpty) Footer(footer),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A title that stays while [list] moves under it. The list starts with
/// [gap] of empty space.
class UnderTitle extends StatelessWidget {
  const UnderTitle({
    super.key,
    required this.bar,
    required this.list,
    required this.color,
    this.gap = 16,
  });

  final Widget bar, list;
  final Color color;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(20, topInset(context), 20, 0),
        child: bar,
      ),
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [list, SoftEdge(color, gap)],
        ),
      ),
    ],
  );
}

/// Lets a page fade out where it slides under a title, the clock or a button,
/// so nothing is cut in a hard line.
class SoftEdge extends StatelessWidget {
  const SoftEdge(
    this.color,
    this.height, {
    super.key,
    this.above = 0,
    this.start,
    this.bottom = false,
  });

  final Color color;

  /// Length of the fade, and of the solid part before it.
  final double height, above;

  /// Colour at the very edge, when it differs.
  final Color? start;
  final bool bottom;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: bottom ? null : 0,
    bottom: bottom ? 0 : null,
    height: height + above,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: bottom ? Alignment.bottomCenter : Alignment.topCenter,
            end: bottom ? Alignment.topCenter : Alignment.bottomCenter,
            colors: [start ?? color, color, color.withValues(alpha: 0)],
            stops: [0, above / (height + above), 1],
          ),
        ),
      ),
    ),
  );
}

class Footer extends StatelessWidget {
  const Footer(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset(context)),
    child: VStack(10, children),
  );
}

/// Green bars that show how far a form is.
class Steps extends StatelessWidget {
  const Steps(this.step, this.of, {super.key});

  final int step, of;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step $step of $of',
    child: Row(
      spacing: 8,
      children: [
        for (var i = 0; i < of; i++)
          Expanded(
            child: AnimatedContainer(
              duration: Motion.move,
              curve: Motion.smooth,
              height: 4,
              decoration: BoxDecoration(
                color: i < step ? Brand.green : context.k.quietStrong,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.title, [this.sub]) : super(key: null);

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) => VStack(6, [
    Semantics(header: true, child: KText(title, h(32))),
    if (sub != null) KText(sub!, r(15), color: context.k.tintText),
  ]);
}

/// One page of a stepped form.
class StepPage extends StatelessWidget {
  const StepPage({
    super.key,
    required this.step,
    required this.of,
    required this.title,
    this.sub,
    required this.children,
    required this.next,
    required this.onNext,
    this.enabled = true,
    this.busy = false,
    this.skip,
    this.onSkip,
    this.action,
    this.aboveButton,
    this.onBack,
  });

  final int step, of;
  final String title, next;
  final String? sub, skip;
  final List<Widget> children;
  final VoidCallback onNext;
  final VoidCallback? onSkip, onBack;
  final bool enabled, busy;
  final Widget? action, aboveButton;

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Step $step of $of',
    gap: 20,
    action: action,
    onBack: onBack,
    footer: [
      ?aboveButton,
      Btn(next, onNext, enabled: enabled, busy: busy),
      if (skip != null) Btn(skip!, onSkip, kind: BtnKind.light),
    ],
    children: [Steps(step, of), Heading(title, sub), ...children],
  );
}

/// White rounded card.
class KCard extends StatelessWidget {
  const KCard(
    this.children, {
    super.key,
    this.gap = 14,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.radius = 32,
    this.onTap,
    this.gradient,
    this.title,
  });

  final List<Widget> children;
  final double gap, radius;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final String? title;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        // Plain cards vanish while loading; coloured ones become one block.
        color: !Skeleton.of(context)
            ? color ?? context.k.card
            : color == null && gradient == null
            ? null
            : Skeleton.tone(context),
        gradient: Skeleton.of(context) ? null : gradient,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Opacity(
        opacity: Skeleton.of(context) && (color != null || gradient != null)
            ? 0
            : 1,
        child: OnCard(
          child: VStack(gap, [
            if (title != null)
              Align(
                alignment: Alignment.centerLeft,
                child: KText(title!, b(18)),
              ),
            for (final c in children)
              if (c is KText)
                Align(alignment: Alignment.centerLeft, child: c)
              else
                c,
          ]),
        ),
      ),
    ),
  );
}

/// Card whose rows are split by hair lines.
class RowsCard extends StatelessWidget {
  const RowsCard(
    this.rows, {
    super.key,
    this.title,
    this.gap = 16,
    this.lines = true,
  });

  final List<Widget> rows;
  final String? title;
  final double gap;
  final bool lines;

  @override
  Widget build(BuildContext context) => KCard(title: title, [
    MoreList(gap: gap, [
      for (final (i, r) in rows.indexed)
        if (i > 0 && lines) VStack(gap, [const HairLine(), r]) else r,
    ]),
  ]);
}

/// The bare icon at the start of a row.
class RowIcon extends StatelessWidget {
  const RowIcon(this.icon, {super.key, this.height = 46});

  final KIcons icon;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: height,
    child: Center(
      child: Skeleton.of(context)
          ? IconDot(icon, size: 28)
          : KIcon(icon, size: 24),
    ),
  );
}

/// Icon or photo, title, line below, and an arrow or another widget at the end.
class LinkRow extends StatelessWidget {
  const LinkRow(
    this.title, {
    super.key,
    this.sub,
    this.icon,
    this.photo,
    this.onTap,
    this.trailing,
    this.verified = false,
    this.online = false,
    this.size = 46,
    this.small = false,
  });

  /// Slightly smaller words, for rows with an amount or time at the end.
  final bool small;
  final String title;
  final String? sub, photo;
  final KIcons? icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool online;
  final bool verified;
  final double size;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    label: [title, if (online) 'active now', ?sub].join(', '),
    child: Row(
      spacing: size > 50 ? 12 : 14,
      children: [
        if (icon != null) RowIcon(icon!, height: size),
        if (photo != null) FacePhoto(photo!, size, online: online),
        Expanded(
          child: TitleSub(
            title,
            sub,
            verified: verified,
            size: small ? 15 : 16,
            subSize: small ? 12 : 14,
            // A choice has no page that shows the rest.
            brief:
                onTap != null && trailing is! RadioDot && trailing is! KSwitch,
          ),
        ),
        trailing ??
            (onTap == null
                ? const SizedBox.shrink()
                : const KIcon(KIcons.chevronRight, size: 20)),
      ],
    ),
  );
}

/// Label on the left, value on the right.
class Fact extends StatelessWidget {
  const Fact(
    this.label,
    this.value, {
    super.key,
    this.big = false,
    this.onDark = false,
    this.size = 15,
  });

  final String label, value;
  final bool big, onDark;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    spacing: 12,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 210),
        child: KText(
          label,
          r(size),
          color: onDark ? const Color(0x99FFFFFF) : context.k.muted,
          max: 1,
        ),
      ),
      Expanded(
        child: LongText(
          value,
          b(big ? 20 : size),
          align: TextAlign.end,
          color: onDark ? Colors.white : null,
          max: 1,
          fits: 22,
          cue: false,
        ),
      ),
    ],
  );
}

/// Profile and dashboard metrics, separated by vertical rules.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key, this.size = 20});

  final List<(String value, String label)> stats;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (stats.length != 4) return _row(context, stats);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth / 4 >=
            MediaQuery.textScalerOf(context).scale(size) * 3.5) {
          return _row(context, stats);
        }
        return Column(
          spacing: 8,
          children: [
            _row(context, stats.take(2)),
            _row(context, stats.skip(2)),
          ],
        );
      },
    );
  }

  Widget _row(BuildContext context, Iterable<(String, String)> items) =>
      IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, s) in items.indexed) ...[
              if (i > 0)
                Container(
                  width: 1,
                  color: Skeleton.of(context) ? null : context.k.line,
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.$1 == '—' && !Skeleton.of(context))
                        Semantics(
                          label: 'Unavailable',
                          excludeSemantics: true,
                          child: KText(s.$1, b(size)),
                        )
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: KText(s.$1, b(size), max: 1),
                        ),
                      KText(
                        s.$2,
                        r(12),
                        color: context.k.muted,
                        align: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Soft green note with an icon.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = KIcons.shieldTick});

  final String text;
  final KIcons icon;

  @override
  Widget build(BuildContext context) => KCard(
    radius: 22,
    padding: const EdgeInsets.all(16),
    color: context.k.tint,
    [
      Row(
        spacing: 12,
        children: [
          KIcon(icon),
          Expanded(child: KText(text, r(14), color: context.k.tintText)),
        ],
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.onAll});

  final String title;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: KText(title, b(18))),
      if (onAll != null)
        Tap(
          label: 'See all, $title',
          onTap: onAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: KText('See all', b(14), color: context.k.muted),
          ),
        ),
    ],
  );
}

/// Tick box with a sentence, needed before sensitive steps.
class Consent extends StatelessWidget {
  const Consent(this.text, this.on, this.onChanged, {super.key, this.onRead});

  final String text;
  final bool on;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: on,
    child: Tap(
      label: text,
      onTap: () => onChanged(!on),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: on ? Brand.green : context.k.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: on ? Brand.green : context.k.lineStrong,
                  width: 1.5,
                ),
              ),
              child: on
                  ? const Center(
                      child: KIcon(KIcons.check, size: 14, color: Colors.black),
                    )
                  : null,
            ),
            Expanded(child: KText(text, r(14), color: context.k.muted)),
            if (onRead != null)
              Tap(
                onTap: onRead,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: KText('Learn more', b(13)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Full photo page for good moments, such as "Proposal sent".
class MomentPage extends StatelessWidget {
  const MomentPage({
    super.key,
    required this.photo,
    required this.title,
    required this.sub,
    required this.action,
    required this.onAction,
    this.second,
    this.onSecond,
    this.chipIcon,
    this.chipMark,
    this.chipTitle,
    this.chipSub,
    this.extra,
    this.back = false,
    this.portrait,
  });

  /// The person's own picture, shown round with the badge on it instead of
  /// [photo].
  final String? portrait;
  final String photo, title, sub, action;
  final VoidCallback onAction;
  final String? second, chipTitle, chipSub;
  final VoidCallback? onSecond;
  final KIcons? chipIcon;
  final Widget? extra, chipMark;
  final bool back;

  Widget _backdrop(Widget child) {
    final own = portrait;
    if (own == null) return Photo(photo, shade: Shades.moment, child: child);
    if (own.isEmpty) return ColoredBox(color: Colors.black, child: child);
    return Stack(
      fit: StackFit.expand,
      children: [
        // The same picture, very soft, so small ones look good too.
        ClipRect(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: 36,
              sigmaY: 36,
              tileMode: TileMode.clamp,
            ),
            child: ExcludeSemantics(child: Photo(own)),
          ),
        ),
        const DecoratedBox(decoration: BoxDecoration(color: Color(0x40000000))),
        DecoratedBox(decoration: BoxDecoration(gradient: Shades.moment)),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LightStatusBar(
    scrim: true,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: _backdrop(
        SizedBox.expand(
          child: Stack(
            children: [
              if (back)
                Positioned(
                  left: 20,
                  top: topInset(context),
                  child: RoundBtn(
                    KIcons.chevronLeft,
                    () => goBack(context),
                    label: 'Back',
                    onPhoto: true,
                  ),
                ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kContentWidth),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      0,
                      20,
                      bottomInset(context),
                    ),
                    child: Column(
                      mainAxisSize: portrait == null
                          ? MainAxisSize.min
                          : MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: 16,
                      children: [
                        if (portrait case final own?)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                top: topInset(context) + 56,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _Portrait(own),
                              ),
                            ),
                          ),
                        if (chipTitle != null)
                          Glass.label(
                            radius: 60,
                            padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 12,
                              children: [
                                chipMark ??
                                    IconDot(
                                      chipIcon ?? KIcons.check,
                                      bg: Brand.green,
                                      fg: Colors.black,
                                    ),
                                Flexible(
                                  child: TitleSub(
                                    chipTitle!,
                                    chipSub,
                                    subSize: 12,
                                    color: Colors.white,
                                    subColor: const Color(0xCCFFFFFF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        KText(
                          title,
                          h(40),
                          color: Colors.white,
                          align: TextAlign.center,
                        ),
                        KText(
                          sub,
                          r(16),
                          color: Colors.white,
                          align: TextAlign.center,
                        ),
                        ?extra,
                        SlideButton(action, onAction),
                        if (second != null)
                          Tap(
                            onTap: onSecond,
                            label: second,
                            child: SizedBox(
                              height: 44,
                              width: double.infinity,
                              child: Center(
                                child: KText(
                                  second!,
                                  m(18),
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A profile picture as it looks with the verified badge.
class _Portrait extends StatelessWidget {
  const _Portrait(this.photo);

  final String photo;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 230,
    child: Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: const BoxDecoration(
            color: Brand.green,
            shape: BoxShape.circle,
          ),
          child: Photo.round(photo, 220),
        ),
        const Positioned(
          right: 8,
          bottom: 8,
          child: Stack(
            alignment: Alignment.center,
            children: [
              IconDot(KIcons.check, size: 40, bg: Colors.black),
              KIcon(KIcons.verifiedFill, size: 64, color: Brand.green),
            ],
          ),
        ),
      ],
    ),
  );
}

/// "Slide to continue" button. A tap works too, so nobody gets stuck.
class SlideButton extends StatefulWidget {
  const SlideButton(this.label, this.onDone, {super.key, this.solid = false});

  final String label;
  final VoidCallback onDone;
  final bool solid;

  @override
  State<SlideButton> createState() => _SlideButtonState();
}

class _SlideButtonState extends State<SlideButton>
    with SingleTickerProviderStateMixin {
  /// The part of the way after which it goes on by itself.
  static const _far = .55;

  /// How far the thumb is from its place, in points.
  late final _x = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  void _home([double speed = 0]) => _x.animateWith(
    SpringSimulation(
      Motion.spring(.45, .2),
      _x.value,
      0,
      speed,
      snapToEnd: true,
    ),
  );

  Future<void> _end(double room, double speed) async {
    if (_x.value < room * _far && speed < 900) return _home(speed);
    await _x.animateTo(
      room,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    Feel.firm();
    widget.onDone();
    _home();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _x,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - 70;
        final fg = widget.solid ? context.k.onInk : Colors.white;
        final body = SizedBox(
          height: 70,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(left: 15, child: ChevronWave(color: fg)),
              Opacity(
                opacity: (1 - _x.value / room * 1.6).clamp(0, 1),
                child: Text(
                  widget.label,
                  style: m(widget.label.length > 14 ? 16 : 20)
                      .copyWith(color: fg),
                ),
              ),
              Positioned(
                right: 7.5 + _x.value,
                child: GestureDetector(
                  onHorizontalDragStart: (_) => _x.stop(),
                  onHorizontalDragUpdate: (d) {
                    final before = _x.value >= room * _far;
                    _x.value = (_x.value - d.delta.dx).clamp(0, room);
                    // From here on, letting go is enough.
                    if (before != _x.value >= room * _far) Feel.pick();
                  },
                  onHorizontalDragEnd: (d) =>
                      _end(room, -(d.primaryVelocity ?? 0)),
                  child: Container(
                    width: 55,
                    height: 55,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Brand.green,
                      shape: BoxShape.circle,
                    ),
                    child: const RotatedBox(
                      quarterTurns: 3,
                      child: KIcon(
                        KIcons.arrowDown,
                        size: 24,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        return Tap(
          label: widget.label,
          dim: false,
          onTap: () {
            Feel.firm();
            widget.onDone();
          },
          child: ExcludeSemantics(
            child: widget.solid
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.k.inkFill,
                      borderRadius: BorderRadius.circular(70),
                    ),
                    child: body,
                  )
                : Glass.photo(
                    radius: 70,
                    color: const Color(0x7D000000),
                    child: body,
                  ),
          ),
        );
      },
    ),
  );
}

/// Empty, offline and error pages share this block: three fanned photos.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.photos,
    required this.title,
    required this.sub,
    this.action,
    this.onAction,
  });

  final List<String> photos;
  final String title, sub;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      spacing: 12,
      children: [
        PhotoFan(photos),
        const Gap(8),
        KText(title, h(32), align: TextAlign.center),
        KText(sub, r(15), color: context.k.muted, align: TextAlign.center),
        if (action != null) SmallBtn(action!, onAction),
      ],
    ),
  );
}

/// Three photos that open like a hand of cards. A touch shuffles them.
class PhotoFan extends StatefulWidget {
  const PhotoFan(this.photos, {super.key});

  final List<String> photos;

  @override
  State<PhotoFan> createState() => _PhotoFanState();
}

class _PhotoFanState extends State<PhotoFan> {
  late int _first = widget.photos.length > 1 ? 1 : 0;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _open = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.photos, n = all.length;
    final time = Motion.of(context, const Duration(milliseconds: 700));
    // Place 0 is in front; 1 and 2 stand to its sides.
    Widget card(int i) {
      final place = (i - _first) % n;
      final side = !_open || place == 0 ? 0.0 : (place == 1 ? 1.0 : -1.0);
      return AnimatedAlign(
        key: ValueKey(i),
        duration: time,
        curve: Motion.lively,
        alignment: Alignment(side * .85, side == 0 ? 0 : .3),
        child: AnimatedRotation(
          duration: time,
          curve: Motion.lively,
          turns: side * .13 / 6.2832,
          child: AnimatedContainer(
            duration: time,
            curve: Motion.smooth,
            width: place == 0 ? 142 : 110,
            height: place == 0 ? 206 : 150,
            child: Photo(
              all[i],
              radius: place == 0 ? 34 : 28,
              border: place == 0
                  ? Border.all(color: context.k.card, width: 4)
                  : null,
            ),
          ),
        ),
      );
    }

    final order = [for (var i = 0; i < n; i++) i]
      ..sort((a, b) => ((b - _first) % n).compareTo((a - _first) % n));
    return Tap(
      dim: false,
      label: 'Shuffle the photos',
      onTap: n < 2 ? null : () => setState(() => _first = (_first + 1) % n),
      child: SizedBox(
        height: 220,
        width: 300,
        child: Stack(children: [for (final i in order) card(i)]),
      ),
    );
  }
}
