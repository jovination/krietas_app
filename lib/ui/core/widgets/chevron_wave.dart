import 'package:material_ui/material_ui.dart';

import '../theme/icons.dart';
import 'basics.dart';
import 'plays_in_view.dart';

/// The three overlapping 20-point chevrons in a slide button.
class ChevronWave extends StatefulWidget {
  const ChevronWave({super.key, required this.color});

  final Color color;

  @override
  State<ChevronWave> createState() => _ChevronWaveState();
}

class _ChevronWaveState extends State<ChevronWave>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, PlaysInView {
  @override
  late final loop = AnimationController(
    duration: const Duration(milliseconds: 1200),
    vsync: this,
  );

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    checkPlay();
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < 3; i++)
          Align(
            widthFactor: .5,
            child: FadeTransition(
              opacity: loop.drive(_ChevronOpacity(i)),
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
