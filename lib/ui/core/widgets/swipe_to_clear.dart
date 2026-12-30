import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../kit.dart';

/// A row that is swiped to the left to clear it. A short swipe shows the
/// "Clear" button, a long one clears at once.
class SwipeToClear extends StatefulWidget {
  const SwipeToClear({
    super.key,
    required this.child,
    required this.onClear,
    required this.opened,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;

  /// Called once the row is gone. It comes back when the answer is false.
  final Future<bool> Function() onClear;

  /// The row that shows its button. Rows of one list share it, so opening one
  /// closes the other.
  final ValueNotifier<Object?> opened;

  /// Space around the row that folds away with it.
  final EdgeInsets padding;

  @override
  State<SwipeToClear> createState() => _SwipeToClearState();
}

class _SwipeToClearState extends State<SwipeToClear>
    with TickerProviderStateMixin {
  static const _go = Duration(milliseconds: 240);
  static const _button = 88.0, _space = 12.0, _open = _button + _space;

  late final _x = AnimationController.unbounded(vsync: this, value: 0);
  late final _fold = AnimationController(vsync: this);
  bool _far = false, _leaving = false, _told = false;

  @override
  void initState() {
    super.initState();
    widget.opened.addListener(_other);
  }

  @override
  void didUpdateWidget(SwipeToClear old) {
    super.didUpdateWidget(old);
    if (old.opened == widget.opened) return;
    old.opened.removeListener(_other);
    widget.opened.addListener(_other);
  }

  @override
  void dispose() {
    widget.opened.removeListener(_other);
    // Leaving the page while the row slides away still clears it.
    if (_leaving && !_told) unawaited(widget.onClear());
    _x.dispose();
    _fold.dispose();
    super.dispose();
  }

  void _other() {
    if (widget.opened.value != this && !_leaving && _x.value != 0) _to(0);
  }

  TickerFuture _to(double x) => _x.animateTo(
    x,
    duration: Motion.of(context, Motion.quick),
    curve: Motion.smooth,
  );

  void _close() {
    if (widget.opened.value == this) widget.opened.value = null;
    unawaited(_to(0));
  }

  void _drag(DragUpdateDetails d) {
    if (_leaving) return;
    final width = context.size!.width;
    _x.value = (_x.value + d.delta.dx).clamp(-width, 0);
    final far = -_x.value > width * .55;
    if (far != _far) Feel.firm();
    _far = far;
  }

  void _drop(DragEndDetails d) {
    if (_leaving) return;
    final speed = d.primaryVelocity ?? 0;
    if (_far && speed < 300) {
      unawaited(_clear());
    } else if (speed < -300 || (speed < 300 && -_x.value > _open / 2)) {
      widget.opened.value = this;
      unawaited(_to(-_open));
    } else {
      _close();
    }
  }

  Future<void> _clear() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    if (widget.opened.value == this) widget.opened.value = null;
    await _x.animateTo(
      -context.size!.width - _space,
      duration: Motion.of(context, _go),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;
    await _fold.animateTo(
      1,
      duration: Motion.of(context, _go),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;
    _told = true;
    if (await widget.onClear() || !mounted) return;
    // It is still there, so show it again.
    _x.value = 0;
    _far = false;
    setState(() => _leaving = _told = false);
    unawaited(_fold.animateTo(0, duration: Motion.of(context, Motion.quick)));
  }

  @override
  Widget build(BuildContext context) {
    if (Skeleton.of(context)) {
      return Padding(padding: widget.padding, child: widget.child);
    }
    return AnimatedBuilder(
      animation: Listenable.merge([_x, _fold]),
      child: widget.child,
      builder: (context, child) {
        final out = -_x.value, wide = out - _space;
        final row = Padding(
          padding: widget.padding,
          child: GestureDetector(
            onHorizontalDragStart: (_) => _x.stop(),
            onHorizontalDragUpdate: _drag,
            onHorizontalDragEnd: _drop,
            onHorizontalDragCancel: () => _far ? null : _drop(DragEndDetails()),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.translate(
                  offset: Offset(_x.value, 0),
                  // A tap on an open row only closes it.
                  child: AbsorbPointer(
                    absorbing: out > 0,
                    // For people who can't swipe.
                    child: Semantics(
                      customSemanticsActions: {
                        const CustomSemanticsAction(label: 'Clear'): _clear,
                      },
                      child: child,
                    ),
                  ),
                ),
                if (out > 0)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: _leaving ? null : _close,
                    ),
                  ),
                if (wide > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: wide,
                    child: Center(child: _pill(context)),
                  ),
              ],
            ),
          ),
        );
        if (_fold.value == 0) return row;
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1 - _fold.value,
            child: row,
          ),
        );
      },
    );
  }

  Widget _pill(BuildContext context) => Tap(
    label: 'Clear',
    onTap: _clear,
    child: Container(
      height: 50,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: context.k.inkFill,
        borderRadius: BorderRadius.circular(25),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 6,
          children: [
            KIcon(KIcons.trash2, size: 20, color: context.k.onInk),
            KText('Clear', m(14), color: context.k.onInk),
          ],
        ),
      ),
    ),
  );
}
