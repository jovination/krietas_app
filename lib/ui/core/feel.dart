import 'package:flutter/services.dart';

/// What the phone lets the finger feel. Each touch means one thing everywhere,
/// so people learn it without thinking about it.
abstract final class Feel {
  /// Something else was chosen: a tab, a chip, a step of a slider.
  static void pick() => _do(HapticFeedback.selectionClick);

  /// A small thing happened at once: sent, liked, switched, copied.
  static void light() => _do(HapticFeedback.lightImpact);

  /// Something gave way: a menu after holding, a pull, a slide to the end.
  static void firm() => _do(HapticFeedback.mediumImpact);

  /// It worked, for moments that matter such as a payment.
  static void good() => _do(HapticFeedback.successNotification, first: true);

  /// It did not work.
  static void bad() => _do(HapticFeedback.warningNotification, first: true);

  /// [tap] with a small tick, unless it lets the finger feel something itself.
  static VoidCallback? after(VoidCallback? tap) => tap == null
      ? null
      : () {
          tap();
          pick();
        };

  static final _clock = Stopwatch()..start();
  static int _last = -1000;

  /// Two touches at once feel like a fault, so the second one waits its turn.
  /// Good and bad news always come through.
  static void _do(Future<void> Function() touch, {bool first = false}) {
    final now = _clock.elapsedMilliseconds;
    if (!first && now - _last < 60) return;
    _last = now;
    touch();
  }
}
