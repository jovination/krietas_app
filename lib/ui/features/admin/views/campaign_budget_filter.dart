import 'package:material_ui/material_ui.dart';

import '../../../core/kit.dart';

/// Admin filters the advertised maximum. Keep an open upper bound in the
/// filter model so Any and Above also match newly loaded, higher budgets.
class CampaignBudgetFilter extends StatelessWidget {
  const CampaignBudgetFilter(
    this.values,
    this.highestBudget,
    this.onChanged, {
    super.key,
  });

  static const any = RangeValues(0, double.infinity);
  static const _upTo = RangeValues(0, 400000);
  // Budgets are whole shillings; the existing preset is strictly above 400K.
  static const _above = RangeValues(400001, double.infinity);
  static const _presets = {
    'Any': any,
    'Up to TSH 400K': _upTo,
    'Above TSH 400K': _above,
  };
  static const _step = 50000.0;

  final RangeValues values;
  final int highestBudget;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final highest = [
      1000000.0,
      highestBudget.toDouble(),
      values.start,
      if (values.end.isFinite) values.end,
    ].reduce((a, b) => a > b ? a : b);
    final openEnd = ((highest / _step).ceil() + 1) * _step;
    final selection = RangeValues(
      values.start,
      values.end.isFinite ? values.end : openEnd,
    );
    String amount(double v) =>
        v == 400001 ? tsh(400001) : 'TSH ${short(v.round())}';
    final preset = _presets.entries
        .where((entry) => entry.value == values)
        .firstOrNull;
    final label =
        preset?.key ??
        (values.end.isInfinite
            ? '${amount(values.start)} and up'
            : '${amount(values.start)} – ${amount(values.end)}');
    return VStack(8, [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          KText('Budget', b(14)),
          KText(label, b(14), color: context.k.tintText),
        ],
      ),
      PriceRange(
        selection,
        0,
        openEnd,
        (v) {
          onChanged(
            RangeValues(v.start, v.end == openEnd ? double.infinity : v.end),
          );
        },
        step: _step,
        inactiveTrack: context.darkTrack,
        lowerLimit: openEnd - _step,
        format: (v) => v == openEnd ? 'No upper limit' : tsh(v.round()),
      ),
      ChipWrap(
        _presets.keys.toList(),
        (key) => _presets[key] == values,
        (key) => onChanged(_presets[key]!),
      ),
    ]);
  }
}
