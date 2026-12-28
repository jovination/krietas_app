import 'package:material_ui/material_ui.dart';

import '../../../core/theme/palette.dart';
import '../../../core/theme/type.dart';
import '../../../core/widgets/pill_slider.dart';

enum CreatorMetric {
  followers('Followers', 100, 1),
  engagement('Engagement rate (ER)', 10, 10);

  const CreatorMetric(this.label, this.limit, this.precision);
  final String label;
  final double limit;
  final int precision;

  // Reserve a distinct last stop so 100K and 10% are selectable finite caps.
  double get openEnd => limit + 1 / precision;

  String format(double value) {
    if (this == followers) return '${value.round()}K';
    return value == value.roundToDouble()
        ? '${value.round()}%'
        : '${value.toStringAsFixed(1)}%';
  }

  String rangeLabel(RangeValues values) => values.end == openEnd
      ? '${format(values.start)} and up'
      : '${format(values.start)} – ${format(values.end)}';
}

/// The last upper stop keeps the filter open to larger audiences/rates.
class CreatorFilterSlider extends StatelessWidget {
  const CreatorFilterSlider(
    this.metric,
    this.values,
    this.onChanged, {
    super.key,
  });
  final CreatorMetric metric;
  final RangeValues values;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final name = metric == CreatorMetric.followers
        ? 'followers'
        : 'engagement rate';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(metric.label, style: b(14)),
            Text(
              metric.rangeLabel(values),
              style: b(14).copyWith(color: context.k.tintText),
            ),
          ],
        ),
        const SizedBox(height: 2),
        PillSlider(
          key: ValueKey(metric),
          values: values,
          min: 0,
          max: metric.openEnd,
          divisions: (metric.openEnd * metric.precision).round(),
          lowerLimit: metric.limit,
          startLabel: 'Minimum $name',
          endLabel: 'Maximum $name',
          format: (value) => value == metric.openEnd
              ? 'No upper limit'
              : metric == CreatorMetric.followers
              ? '${(value * 1000).round()} followers'
              : metric.format(value),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
