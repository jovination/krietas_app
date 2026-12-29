import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import 'basics.dart';

/// Repeats [loop] only while someone can see it: on the open page, scrolled
/// into view, with the app in front and movement allowed on the phone.
mixin PlaysInView<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  AnimationController get loop;

  /// Where the loop stands when it may not play.
  double get rest => 0;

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

  /// Call this first in build.
  void checkPlay() {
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
      loop.stop();
      loop.value = rest;
    } else if (!_queued) {
      _queued = true;
      // A post-frame callback observes the next layout without requesting a
      // frame. A clipped loop can wake on a scroll without running a ticker.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (!mounted || !_active || !_enabled || !_foreground) return;
        if (_isVisible()) {
          if (!loop.isAnimating) loop.repeat();
        } else {
          loop.stop();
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
    loop.stop();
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
    super.dispose();
  }
}
