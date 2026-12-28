import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/icons.dart';
import 'basics.dart';

/// The three overlapping 20-point chevrons in a slide button.
class ChevronWave extends StatefulWidget {
  const ChevronWave({super.key, required this.color});

  final Color color;

  @override
  State<ChevronWave> createState() => _ChevronWaveState();
}

class _ChevronWaveState extends State<ChevronWave>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _wave = AnimationController(
    duration: const Duration(milliseconds: 1200),
    vsync: this,
  );
  bool _enabled = false;
  bool _queued = false;
  bool _active = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final state = binding.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  void _updateEligibility() {
    _enabled =
        !Motion.still(context) &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false &&
        !Skeleton.of(context);
    _sync();
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (_active) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
    if (_foreground && _active && _enabled) {
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  void _sync() {
    if (!_active || !_enabled || !_foreground) {
      _wave.stop();
      _wave.value = 0;
    } else if (!_queued) {
      _queued = true;
      // A post-frame callback observes the next layout without requesting a
      // frame. A clipped button can wake on a scroll without running a ticker.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (!mounted || !_active || !_enabled || !_foreground) return;
        if (_isVisible()) {
          if (!_wave.isAnimating) _wave.repeat();
        } else {
          _wave.stop();
        }
        _sync();
      });
    }
  }

  bool _isVisible() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return false;
    Rect? visible;
    RenderObject child = box;
    while (child.parent != null) {
      final parent = child.parent!;
      if (!parent.paintsChild(child)) return false;
      final clip = parent is RenderView
          ? Offset.zero & parent.size
          : parent.describeApproximatePaintClip(child);
      if (clip != null) {
        visible ??= MatrixUtils.transformRect(
          box.getTransformTo(null),
          box.paintBounds,
        );
        visible = visible.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(null), clip),
        );
        if (visible.isEmpty) return false;
      }
      child = parent;
    }
    return true;
  }

  @override
  void deactivate() {
    _active = false;
    _wave.stop();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _updateEligibility();
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < 3; i++)
          Align(
            widthFactor: .5,
            child: FadeTransition(
              opacity: _wave.drive(_ChevronOpacity(i)),
              child: KIcon(KIcons.chevronRight, size: 20, color: widget.color),
            ),
          ),
      ],
    );
  }
}

class _ChevronOpacity extends Animatable<double> {
  const _ChevronOpacity(this.index);
  final int index;
  static const levels = [.33, .57, 1.0];

  @override
  double transform(double t) {
    final phase = t * 3;
    final step = phase.floor();
    final start = levels[(index - step) % 3];
    final end = levels[(index - step - 1) % 3];
    // Each 400 ms phase holds for 100 ms, then eases for 300 ms.
    final blend = Curves.easeOut.transform(
      ((phase - step - .25) / .75).clamp(0, 1),
    );
    return start + (end - start) * blend;
  }
}
