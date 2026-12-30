import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../feel.dart';
import '../theme/palette.dart';
import 'basics.dart';

/// Shared single- and dual-thumb control. While dragging, the pill follows the
/// finger continuously and the parent receives only changes to a discrete stop.
class PillSlider extends StatefulWidget {
  const PillSlider({
    super.key,
    required this.values,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.endLabel,
    this.startLabel,
    required this.format,
    this.lowerLimit,
    this.inactiveTrack,
    this.centerInset = 21,
    this.height = 48,
  }) : assert(divisions >= 0),
       assert(max >= min);
  final RangeValues values;
  final double min, max, centerInset, height;
  final int divisions;
  final Color? inactiveTrack;
  final double? lowerLimit;
  final String? startLabel;
  final String endLabel;
  final String Function(double) format;
  final ValueChanged<RangeValues> onChanged;

  @override
  State<PillSlider> createState() => _PillSliderState();
}

class _PillSliderState extends State<PillSlider> {
  static const _thumbWidth = 42.0;
  static const _target = 48.0;
  static const _pill = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    boxShadow: [
      BoxShadow(color: Color(0x1F000000), offset: Offset(0, 2), blurRadius: 4),
    ],
  );

  late RangeValues _before, _latest;
  late double _origin, _grabOffset;
  late bool _onHandle;
  RangeValues? _visual;
  Thumb? _dragging, _focus;
  bool get _rtl => Directionality.of(context) == TextDirection.rtl;

  double _travel(double width) => math.max(1, width - 2 * widget.centerInset);

  double _position(double x, double width) =>
      widget.min +
      ((_rtl ? width - x : x) - widget.centerInset) / _travel(width) * _span;
  double get _span => widget.max - widget.min;

  int get _intervals => math.max(1, widget.divisions);
  double _stop(int index) {
    if (index <= 0) return widget.min;
    if (index >= _intervals) return widget.max;
    return widget.min + index * _span / _intervals;
  }

  int _index(double value) =>
      _span == 0 ? 0 : ((value - widget.min) / _span * _intervals).round();

  void _begin(double x, double width) {
    _before = _latest = widget.values;
    _origin = _position(x, width);
    final fromLower = _origin - _before.start;
    final fromUpper = _origin - _before.end;
    _dragging = widget.startLabel != null && fromLower.abs() <= fromUpper.abs()
        ? Thumb.start
        : Thumb.end;
    final distance = _dragging == Thumb.start ? fromLower : fromUpper;
    _onHandle = distance.abs() <= (_target / 2) / _travel(width) * _span;
    _grabOffset = _onHandle ? distance : 0;
    if (widget.startLabel != null && _before.start == _before.end) {
      _dragging = _onHandle
          ? null
          : (_origin < _before.start ? Thumb.start : Thumb.end);
    }
  }

  RangeValues _bounded(Thumb thumb, double value, RangeValues current) =>
      thumb == Thumb.start
      ? RangeValues(
          value.clamp(
            widget.min,
            math.min(current.end, widget.lowerLimit ?? widget.max),
          ),
          current.end,
        )
      : RangeValues(current.start, value.clamp(current.start, widget.max));

  void _move(double x, double width) {
    final value = _position(x, width);
    if (_dragging == null && value == _origin) return;
    final thumb = _dragging ??= value < _origin ? Thumb.start : Thumb.end;
    final raw = _bounded(thumb, value - _grabOffset, _before);
    if (raw != _visual) setState(() => _visual = raw);
    // Only the moving thumb snaps; the other may hold a typed or preset value.
    final active = thumb == Thumb.start ? raw.start : raw.end;
    final next = _onHandle && value == _origin
        ? _before
        : _bounded(thumb, _stop(_index(active)), _before);
    if (next != _latest) {
      _latest = next;
      widget.onChanged(next);
    }
  }

  void _finish() {
    if (_latest != _before) {
      switch (Theme.of(context).platform) {
        case TargetPlatform.iOS:
        case TargetPlatform.android:
          Feel.pick();
        default:
          break;
      }
    }
    _release();
  }

  void _release() {
    _dragging = null;
    if (_visual != null) setState(() => _visual = null);
  }

  Widget _handle(Thumb thumb, double center, double width) {
    final lower = thumb == Thumb.start;
    final values = widget.values;
    final value = lower ? values.start : values.end;
    final label = lower ? widget.startLabel! : widget.endLabel;
    final plus = _bounded(thumb, _stop(_index(value) + 1), values);
    final minus = _bounded(thumb, _stop(_index(value) - 1), values);
    void adjust(RangeValues next) {
      if (next != values) widget.onChanged(next);
    }

    final start = (center - _target / 2)
        .clamp(0.0, math.max(0.0, width - _target))
        .toDouble();
    return PositionedDirectional(
      start: start,
      top: 0,
      width: _target,
      height: widget.height,
      child: Semantics(
        container: true,
        slider: true,
        label: label,
        value: widget.format(value),
        increasedValue: widget.format(lower ? plus.start : plus.end),
        decreasedValue: widget.format(lower ? minus.start : minus.end),
        onIncrease: plus == values ? null : () => adjust(plus),
        onDecrease: minus == values ? null : () => adjust(minus),
        child: FocusableActionDetector(
          onShowFocusHighlight: (on) => setState(
            () => _focus = on
                ? thumb
                : _focus == thumb
                ? null
                : _focus,
          ),
          shortcuts: {
            SingleActivator(LogicalKeyboardKey.arrowRight): _Adjust(!_rtl),
            SingleActivator(LogicalKeyboardKey.arrowLeft): _Adjust(_rtl),
            const SingleActivator(LogicalKeyboardKey.arrowUp): const _Adjust(
              true,
            ),
            const SingleActivator(LogicalKeyboardKey.arrowDown): const _Adjust(
              false,
            ),
          },
          actions: {
            _Adjust: CallbackAction<_Adjust>(
              onInvoke: (intent) {
                adjust(intent.increase ? plus : minus);
                return null;
              },
            ),
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                start: center - start - _thumbWidth / 2,
                top: (widget.height - 28) / 2,
                width: _thumbWidth,
                height: 28,
                child: DecoratedBox(
                  decoration: _focus == thumb
                      ? _pill.copyWith(
                          color: context.k.tintStrong,
                          boxShadow: [
                            ...?_pill.boxShadow,
                            BoxShadow(
                              color: context.k.tintText,
                              spreadRadius: 2,
                            ),
                          ],
                        )
                      : _pill,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Only the track, until there is a value to show and to change.
    if (Skeleton.of(context)) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              color: Skeleton.tone(context),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        double center(double value) =>
            widget.centerInset +
            (_span == 0 ? 0 : (value - widget.min) / _span) * _travel(width);
        final visual = _visual ?? widget.values;
        final lower = widget.startLabel == null ? 0.0 : center(visual.start);
        final upper = center(visual.end);
        Widget rail(Color color) => DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: _span == 0
              ? null
              : (d) => _begin(d.localPosition.dx, width),
          onHorizontalDragUpdate: _span == 0
              ? null
              : (d) => _move(d.localPosition.dx, width),
          onHorizontalDragEnd: _span == 0 ? null : (_) => _finish(),
          onHorizontalDragCancel: _span == 0 ? null : _release,
          onTapUp: _span == 0
              ? null
              : (d) {
                  _begin(d.localPosition.dx, width);
                  _move(d.localPosition.dx, width);
                  _finish();
                },
          child: SizedBox(
            height: widget.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: (widget.height - 10) / 2,
                  height: 10,
                  child: rail(widget.inactiveTrack ?? context.k.quiet),
                ),
                PositionedDirectional(
                  start: lower,
                  width: upper - lower,
                  top: (widget.height - 10) / 2,
                  height: 10,
                  child: rail(Brand.green),
                ),
                if (widget.startLabel != null)
                  _handle(Thumb.start, lower, width),
                _handle(Thumb.end, upper, width),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Adjust extends Intent {
  const _Adjust(this.increase);
  final bool increase;
}
