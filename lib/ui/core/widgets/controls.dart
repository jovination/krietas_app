import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/use_cases/format.dart';
import '../feel.dart';
import '../motion.dart';
import '../theme/icons.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'basics.dart';
import 'glass_lens.dart';
import 'pages.dart';
import 'pill_slider.dart';

enum BtnKind { primary, dark, light, outline, danger, glass, onDark }

/// Full width button, 50 high as in Apple's guidelines and the design.
class Btn extends StatelessWidget {
  const Btn(
    this.label,
    this.onTap, {
    super.key,
    this.kind = BtnKind.primary,
    this.enabled = true,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final bool enabled, busy;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (bg, fg) = switch (kind) {
      BtnKind.primary => (Brand.green, Colors.black),
      BtnKind.dark => (k.inkFill, k.onInk),
      BtnKind.light => (OnCard.plain(context), k.ink),
      BtnKind.outline => (k.card, k.ink),
      // White, so it never looks like a button that is off.
      BtnKind.danger => (OnCard.plain(context), k.ink),
      BtnKind.glass => (Brand.glassOnPhoto, Colors.white),
      BtnKind.onDark => (const Color(0x1FFFFFFF), Colors.white),
    };
    final skeleton = Skeleton.of(context);
    final off = !enabled && !busy;
    final surface = AnimatedContainer(
      duration: Motion.of(context, Motion.quick),
      curve: Motion.smooth,
      height: 54,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: skeleton
            ? Skeleton.tone(context)
            : off
            ? k.quiet
            : bg,
        borderRadius: BorderRadius.circular(27),
        border: kind == BtnKind.outline ? Border.all(color: k.line) : null,
      ),
      child: skeleton
          ? null
          : AnimatedSwitcher(
              duration: Motion.of(context, Motion.quick),
              reverseDuration: Motion.of(
                context,
                const Duration(milliseconds: 90),
              ),
              switchInCurve: Motion.smooth,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(
                  scale: Tween(begin: .8, end: 1.0).animate(a),
                  child: child,
                ),
              ),
              child: busy
                  ? Spinner(color: fg, size: 22)
                  : ExcludeSemantics(
                      key: const ValueKey('label'),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: b(17).copyWith(
                          color: off ? k.muted : fg,
                          letterSpacing: -.43,
                        ),
                      ),
                    ),
            ),
    );
    final glass = kind == BtnKind.glass && !off && !skeleton;
    return Tap(
      label: label,
      onTap: enabled && !busy && onTap != null
          ? () {
              // The stronger the step, the more the finger feels of it.
              switch (kind) {
                case BtnKind.danger:
                  Feel.firm();
                case BtnKind.primary || BtnKind.dark || BtnKind.glass:
                  Feel.light();
                case BtnKind.light || BtnKind.outline || BtnKind.onDark:
                  Feel.pick();
              }
              onTap!();
            }
          : null,
      child: glass ? GlassLens(radius: 27, frost: 12, child: surface) : surface,
    );
  }
}

/// Small button inside cards and rows, 44 high.
class SmallBtn extends StatelessWidget {
  const SmallBtn(this.label, this.onTap, {super.key, this.kind = BtnKind.dark});

  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (bg, fg) = switch (kind) {
      BtnKind.primary => (Brand.green, Colors.black),
      BtnKind.light => (OnCard.plain(context), k.ink),
      BtnKind.outline => (k.card, k.ink),
      BtnKind.danger => (OnCard.plain(context), k.ink),
      BtnKind.onDark => (const Color(0x24FFFFFF), Colors.white),
      _ => (k.inkFill, k.onInk),
    };
    final skeleton = Skeleton.of(context);
    return Tap(
      label: label,
      onTap: Feel.after(onTap),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: skeleton ? Skeleton.tone(context) : bg,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Center(
          widthFactor: 1,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: skeleton ? 0 : 1,
              child: Text(label, style: b(15).copyWith(color: fg)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon button. [glass] is used in top bars, the solid ones elsewhere.
class RoundBtn extends StatelessWidget {
  const RoundBtn(
    this.icon,
    this.onTap, {
    super.key,
    required this.label,
    this.size = Room.round,
    this.iconSize = 28,
    this.bg,
    this.fg,
    this.glass = false,
    this.onPhoto = false,
  });

  final KIcons icon;
  final VoidCallback? onTap;
  final String label;
  final double size, iconSize;
  final Color? bg, fg;
  final bool glass, onPhoto;

  @override
  Widget build(BuildContext context) {
    assert(glass || bg != Brand.glassOnDark, '$label is glass without glass');
    final k = context.k;
    final child = Center(
      child: KIcon(
        icon,
        size: iconSize,
        color: fg ?? (onPhoto ? Colors.white : k.ink),
      ),
    );
    return Tap(
      label: label,
      onTap: Feel.after(onTap),
      dim: !glass && !onPhoto,
      child: onPhoto
          ? Glass.photo(
              color: bg ?? Brand.glassOnPhoto,
              radius: size / 2,
              width: size,
              height: size,
              child: child,
            )
          : glass
          ? Glass(
              line: bg == Brand.glassOnDark ? Colors.transparent : null,
              radius: size / 2,
              width: size,
              height: size,
              color: bg,
              child: child,
            )
          : Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Skeleton.of(context)
                    ? Skeleton.tone(context)
                    : bg ?? k.soft,
                shape: BoxShape.circle,
              ),
              child: child,
            ),
    );
  }
}

/// A quiet circle holding an icon, at the start of rows.
class IconDot extends StatelessWidget {
  const IconDot(
    this.icon, {
    super.key,
    this.size = 46,
    this.iconSize = 24,
    this.bg,
    this.fg,
  });

  final KIcons icon;
  final double size, iconSize;
  final Color? bg, fg;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Skeleton.of(context)
          ? Skeleton.tone(context)
          : bg ?? OnCard.plain(context),
      shape: BoxShape.circle,
    ),
    child: KIcon(icon, size: iconSize, color: fg),
  );
}

/// Green circle with a check. Used instead of the word "Complete".
class CheckDot extends StatelessWidget {
  const CheckDot({super.key, this.size = 26, this.on = true});

  final double size;
  final bool on;

  @override
  Widget build(BuildContext context) => Semantics(
    label: on ? 'Done' : null,
    child: IconDot(
      KIcons.check,
      size: size,
      iconSize: size * .6,
      bg: on ? Brand.green : context.k.quiet,
      fg: on ? Colors.black : context.k.ink,
    ),
  );
}

enum Tone { good, wait, info, quiet, bad }

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.tone, {super.key});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (bg, fg) = switch (tone) {
      Tone.good => (k.tint, k.tintText),
      Tone.wait => (k.amber, k.amberText),
      Tone.info => (k.info, k.infoText),
      Tone.quiet => (k.quiet, k.ink),
      Tone.bad => (k.quietStrong, k.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Skeleton.of(context) ? null : bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Opacity(
        opacity: Skeleton.of(context) ? 0 : 1,
        child: Text(label, style: b(12).copyWith(color: fg)),
      ),
    );
  }
}

/// Status on top of a photo.
class GlassBadge extends StatelessWidget {
  const GlassBadge(
    this.label, {
    super.key,
    this.tone = Tone.good,
    this.dot = true,
  });

  final String label;
  final Tone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) => Glass.label(
    lens: false,
    radius: 15,
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 11),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (dot)
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: switch (tone) {
                Tone.good => Brand.green,
                Tone.info => const Color(0xFF7CC4FF),
                Tone.wait => const Color(0xFFFFC94D),
                _ => const Color(0xFFDDDDDD),
              },
            ),
          ),
        Text(label, style: b(13).copyWith(color: Colors.white)),
      ],
    ),
  );
}

class ChipBtn extends StatelessWidget {
  const ChipBtn(
    this.label, {
    super.key,
    required this.on,
    this.onTap,
    this.icon,
  });

  final String label;
  final KIcons? icon;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final sk = Skeleton.of(context);
    return Tap(
      label: label,
      selected: on,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        curve: Motion.smooth,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: sk ? Skeleton.tone(context) : (on ? k.inkFill : k.card),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: on || sk ? Colors.transparent : k.line),
        ),
        child: Center(
          widthFactor: 1,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: sk ? 0 : 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (icon != null)
                    KIcon(icon!, size: 18, color: on ? k.onInk : k.ink),
                  Text(
                    label,
                    style: m(15).copyWith(color: on ? k.onInk : k.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One-line, sideways scrolling filter chips that reach the screen edge.
class ChipRow<T> extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.items,
    required this.value,
    required this.label,
    required this.onChanged,
    this.icon,
    this.bleed = 20,
  });

  final List<T> items;
  final T value;
  final String Function(T) label;
  final KIcons? Function(T)? icon;
  final ValueChanged<T> onChanged;
  final double bleed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      itemCount: items.length,
      separatorBuilder: (_, _) => const Gap(8),
      itemBuilder: (_, i) => ChipBtn(
        label(items[i]),
        icon: icon?.call(items[i]),
        on: items[i] == value,
        onTap: () => onChanged(items[i]),
      ),
    ),
  );
}

/// Wrapping chips for choices in forms and filters.
class ChipWrap extends StatelessWidget {
  const ChipWrap(this.items, this.isOn, this.onTap, {super.key});

  final List<String> items;
  final bool Function(String) isOn;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final i in items) ChipBtn(i, on: isOn(i), onTap: () => onTap(i)),
    ],
  );
}

/// The glass tab switcher at the top of home and profile pages. The pill
/// stretches like a drop while it travels and can be dragged.
class GlassTabs extends StatefulWidget {
  const GlassTabs(this.tabs, this.index, this.onChanged, {super.key});

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  State<GlassTabs> createState() => _GlassTabsState();
}

class _GlassTabsState extends State<GlassTabs>
    with SingleTickerProviderStateMixin, Glides {
  // Edges of the pill, counted in tabs.
  late double _left0, _right0, _left, _right;
  int? _under;

  @override
  Object get bar => widget.tabs.join();
  @override
  int get place => widget.index;

  @override
  void initState() {
    super.initState();
    final from = Glide.from(bar, place).toDouble();
    _left0 = _left = from;
    _right0 = _right = from + 1;
    glide.addListener(_move);
    if (from != place) glide.forward(from: 0);
  }

  @override
  void arriveFrom(int index) {
    _left = index.toDouble();
    _right = index + 1;
    _go();
  }

  @override
  void didUpdateWidget(GlassTabs old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _go();
  }

  void _go() {
    _left0 = _left;
    _right0 = _right;
    glide.forward(from: 0);
  }

  void _move() {
    final t = glide.value;
    // The edge in front runs ahead of the one behind.
    final front = Motion.smooth.transform(t);
    final back = Motion.smooth.transform(t * t * .4 + t * .6);
    final right = place >= _left0;
    setState(() {
      _left = _left0 + (place - _left0) * (right ? back : front);
      _right = _right0 + (place + 1 - _right0) * (right ? front : back);
    });
  }

  void _pick(int i) {
    if (i != place) Glide.leave(bar, place, i);
    widget.onChanged(i);
  }

  @override
  Widget build(BuildContext context) => Glass(
    line: Colors.transparent,
    radius: 50,
    height: 54,
    padding: const EdgeInsets.all(4),
    child: LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / widget.tabs.length;
        return GestureDetector(
          excludeFromSemantics: true,
          onHorizontalDragStart: Skeleton.of(context)
              ? null
              : (_) {
                  glide.stop();
                  _under = place;
                },
          onHorizontalDragUpdate: (d) {
            final at = (d.localPosition.dx / w - .5).clamp(
              0.0,
              widget.tabs.length - 1.0,
            );
            if (at.round() != _under) Feel.pick();
            setState(() {
              _under = at.round();
              _left = at;
              _right = at + 1;
            });
          },
          onHorizontalDragEnd: (_) {
            final to = _under ?? place;
            _under = null;
            if (to != place) {
              widget.onChanged(to);
            }
            // Also when the tab opened another page and this one stays put.
            _go();
          },
          child: Stack(
            children: [
              Positioned(
                left: w * _left,
                width: w * (_right - _left),
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Skeleton.of(context)
                        ? Skeleton.tone(context)
                        : context.k.inkFill,
                    borderRadius: BorderRadius.circular(42),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, t) in widget.tabs.indexed)
                    Expanded(
                      child: Tap(
                        label: t,
                        selected: i == place,
                        onTap: () => _pick(i),
                        child: Center(
                          child: ExcludeSemantics(
                            child: KText(
                              t,
                              b(14),
                              color: Color.lerp(
                                context.k.ink,
                                context.k.onInk,
                                (1 - ((_left + _right - 1) / 2 - i).abs())
                                    .clamp(0, 1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Equal width pills inside charts and lists.
class Pills extends StatelessWidget {
  const Pills(
    this.items,
    this.index,
    this.onChanged, {
    super.key,
    this.onBg,
    this.onFg,
    this.offBg,
    this.offFg,
  });

  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  final Color? onBg, onFg, offBg, offFg;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final (i, t) in items.indexed)
        Expanded(
          child: Tap(
            label: t,
            selected: i == index,
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.quick),
              curve: Motion.smooth,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Skeleton.of(context)
                    ? Skeleton.tone(context)
                    : i == index
                    ? onBg ?? context.k.inkFill
                    : offBg ?? context.k.soft,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Skeleton.of(context)
                  ? null
                  : ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t,
                          style: m(14).copyWith(
                            color: i == index
                                ? onFg ?? context.k.onInk
                                : offFg ?? context.k.ink,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
    ],
  );
}

/// A switch whose knob grows under the finger and can be dragged across.
class KSwitch extends StatefulWidget {
  const KSwitch(
    this.on,
    this.onChanged, {
    super.key,
    required this.label,
    this.inactiveTrack,
  });

  final Color? inactiveTrack;

  final bool on;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  State<KSwitch> createState() => _KSwitchState();
}

class _KSwitchState extends State<KSwitch> {
  bool _down = false;

  void _hold(bool v) => setState(() => _down = v);

  void _set(bool v) {
    if (v == widget.on) return;
    Feel.light();
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    // Nobody knows yet whether it is on, so there is nothing to change.
    if (Skeleton.of(context)) {
      return Container(
        width: 52,
        height: 32,
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Skeleton.tone(context),
          borderRadius: BorderRadius.circular(32),
        ),
      );
    }
    return Semantics(
      toggled: widget.on,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _hold(true),
        onTapUp: (_) => _hold(false),
        onTapCancel: () => _hold(false),
        onTap: () => _set(!widget.on),
        onHorizontalDragStart: (_) => _hold(true),
        onHorizontalDragUpdate: (d) {
          if (d.localPosition.dx > 34) _set(true);
          if (d.localPosition.dx < 18) _set(false);
        },
        onHorizontalDragEnd: (_) => _hold(false),
        onHorizontalDragCancel: () => _hold(false),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.quick),
            curve: Motion.smooth,
            width: 52,
            height: 32,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: widget.on
                  ? Brand.green
                  : widget.inactiveTrack ?? context.k.quietStrong,
              borderRadius: BorderRadius.circular(32),
            ),
            child: AnimatedAlign(
              duration: Motion.of(context, Motion.quick),
              curve: Motion.smooth,
              alignment: widget.on
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.quick),
                curve: Motion.smooth,
                width: _down ? 32 : 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RadioDot extends StatelessWidget {
  const RadioDot(this.on, {super.key, this.offBorder});

  final Color? offBorder;

  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    key: ValueKey(Skeleton.of(context)),
    duration: Motion.of(context, Motion.quick),
    curve: Motion.smooth,
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Skeleton.of(context)
          ? Skeleton.tone(context)
          : on
          ? Brand.green
          : context.k.card,
      border: Skeleton.of(context)
          ? null
          : Border.all(
              color: on ? context.k.inkFill : offBorder ?? context.k.line,
              width: on ? 6 : 2,
            ),
    ),
  );
}

/// Labelled text field, 52 high and fully round.
class Field extends StatelessWidget {
  const Field(
    this.label, {
    super.key,
    this.controller,
    this.hint,
    this.value,
    this.icon,
    this.onTap,
    this.keyboard,
    this.lines = 1,
    this.onChanged,
    this.autofill,
    this.error,
    this.formatters,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hint, value, error;
  final KIcons? icon;

  /// When set, the field opens a picker instead of the keyboard.
  final VoidCallback? onTap;
  final TextInputType? keyboard;
  final int lines;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofill;
  final List<TextInputFormatter>? formatters;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final area = lines > 1;
    final style = m(17).copyWith(color: k.ink, letterSpacing: -.43);
    final box = Container(
      constraints: BoxConstraints(minHeight: area ? 140 : 52),
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: area ? 18 : 0),
      alignment: area ? Alignment.topLeft : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: k.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: error == null ? k.line : k.amberText),
      ),
      child: Row(
        crossAxisAlignment: area
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        spacing: 10,
        children: [
          if (icon != null) KIcon(icon!, size: 20),
          Expanded(
            child: onTap != null || Skeleton.of(context)
                ? KText(
                    value ?? hint ?? '',
                    style,
                    max: area ? null : 1,
                    color: value == null ? k.muted : k.ink,
                  )
                : TextFormField(
                    controller: controller,
                    initialValue: controller == null ? value : null,
                    onChanged: onChanged,
                    minLines: area ? lines : 1,
                    maxLines: area ? null : 1,
                    keyboardType: area ? TextInputType.multiline : keyboard,
                    autofillHints: autofill,
                    inputFormatters: formatters,
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: style.copyWith(color: k.muted),
                    ),
                  ),
          ),
          if (onTap != null) const KIcon(KIcons.chevronDown, size: 20),
        ],
      ),
    );
    return Semantics(
      label: label,
      child: VStack(8, [
        if (label != null)
          ExcludeSemantics(
            child: KText(label!, m(15).copyWith(letterSpacing: -.23)),
          ),
        onTap == null ? box : Tap(onTap: onTap, label: label, child: box),
        if (error != null) KText(error!, r(13), color: k.amberText),
      ]),
    );
  }
}

/// Search field with a round button beside it.
class SearchField extends StatelessWidget {
  const SearchField(
    this.hint, {
    super.key,
    this.onTap,
    this.onChanged,
    this.controller,
    this.button,
    this.onButton,
    this.buttonLabel = 'Filter',
  });

  final String hint, buttonLabel;
  final VoidCallback? onTap, onButton;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final KIcons? button;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final style = m(14).copyWith(color: k.ink);
    final field = Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: Skeleton.of(context) ? Skeleton.tone(context) : k.card,
        borderRadius: BorderRadius.circular(54),
      ),
      child: Row(
        spacing: 10,
        children: [
          KIcon(KIcons.search, size: 20, color: k.muted),
          Expanded(
            child: Skeleton.of(context)
                ? const SizedBox()
                : onTap != null
                ? KText(hint, style, color: k.muted, max: 1)
                : TextField(
                    controller: controller,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: style.copyWith(color: k.muted),
                    ),
                  ),
          ),
        ],
      ),
    );
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: onTap == null
              ? field
              : Tap(onTap: onTap, label: hint, child: field),
        ),
        if (button != null)
          RoundBtn(
            button!,
            onButton,
            label: buttonLabel,
            size: 54,
            bg: k.inkFill,
            fg: k.onInk,
            iconSize: 22,
          ),
      ],
    );
  }
}

/// Dashed box that opens the camera or the file picker.
class UploadBox extends StatelessWidget {
  const UploadBox(
    this.title,
    this.sub,
    this.onTap, {
    super.key,
    this.icon = KIcons.camera,
    this.height = 150,
  });

  final String title, sub;
  final VoidCallback onTap;
  final KIcons icon;
  final double height;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    label: title,
    child: CustomPaint(
      foregroundPainter: _Dashes(context.k.lineStrong, 30),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: context.k.card,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            KIcon(icon, size: 28),
            KText(title, b(16)),
            KText(sub, r(14), color: context.k.muted, align: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class _Dashes extends CustomPainter {
  _Dashes(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// Apple style loader with eight fading spokes.
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 26, this.color});

  final double size;
  final Color? color;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.still(context)) {
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _Spokes(_c.value, widget.color ?? context.k.ink),
      ),
    ),
  );
}

/// The spinner while the page is pulled: spokes appear one by one, then turn.
class PullSpokes extends StatelessWidget {
  const PullSpokes(this.part, {super.key, required this.color});

  final double? part;
  final Color color;

  @override
  Widget build(BuildContext context) => part == null
      ? Spinner(color: color)
      : CustomPaint(
          size: const Size.square(26),
          painter: _Spokes(0, color, shown: (part! * 8).round()),
        );
}

class _Spokes extends CustomPainter {
  _Spokes(this.t, this.color, {this.shown = 8});

  final int shown;

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.translate(r, r);
    final step = (t * 8).floor();
    for (var i = 0; i < shown; i++) {
      final age = (step - i) % 8;
      canvas.drawLine(
        Offset(0, -r * .5),
        Offset(0, -r * .92),
        Paint()
          ..color = color.withValues(alpha: 1 - age * .11)
          ..strokeWidth = size.width * .1
          ..strokeCap = StrokeCap.round,
      );
      canvas.rotate(3.14159265 / 4);
    }
  }

  @override
  bool shouldRepaint(_Spokes old) => old.t != t || old.shown != shown;
}

/// Prices retain their existing 44-point row and discrete stop positions.
class PriceRange extends StatelessWidget {
  const PriceRange(
    this.values,
    this.min,
    this.max,
    this.onChanged, {
    super.key,
    this.step = 10000,
    this.label = 'budget',
    this.inactiveTrack,
    this.format,
    this.lowerLimit,
  });
  final RangeValues values;
  final Color? inactiveTrack;
  final double? lowerLimit;
  final double min, max, step;
  final String label;
  final String Function(double)? format;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) => PillSlider(
    values: values,
    min: min,
    max: max,
    lowerLimit: lowerLimit,
    inactiveTrack: inactiveTrack,
    divisions: ((max - min) / step).round(),
    onChanged: onChanged,
    startLabel: 'Minimum $label',
    endLabel: 'Maximum $label',
    format: format ?? _spokenPrice,
    height: 44,
    // Previously 14 points of thumb padding + half the 5-point rounded track.
    centerInset: 16.5,
  );
}

class PriceSlider extends StatelessWidget {
  const PriceSlider(
    this.value,
    this.min,
    this.max,
    this.onChanged, {
    super.key,
    this.step = 10000,
    this.label = 'Your price',
    this.format,
  });
  final double value, min, max, step;
  final ValueChanged<double> onChanged;
  final String label;
  final String Function(double)? format;

  @override
  Widget build(BuildContext context) => PillSlider(
    values: RangeValues(min, value),
    min: min,
    max: max,
    divisions: ((max - min) / step).round(),
    onChanged: (range) => onChanged(range.end),
    endLabel: label,
    format: format ?? _spokenPrice,
    height: 44,
    // Single sliders previously used only the rounded track's half-height.
    centerInset: 2.5,
  );
}

String _spokenPrice(double v) => tsh(v.round());
