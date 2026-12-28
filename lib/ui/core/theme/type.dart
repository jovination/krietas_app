import 'package:material_ui/material_ui.dart';

/// The type scale from the design: Inter, with tighter tracking as text grows.
TextStyle _inter(
  double size,
  FontWeight weight,
  double height,
  double tracking,
) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  height: height,
  letterSpacing: size * tracking,
  leadingDistribution: TextLeadingDistribution.even,
);

double _height(double s) => s < 15 ? 1.35 : 1.25;
double _tracking(double s) => s < 15.5 ? -.012 : -.03;

/// Regular, medium and semi bold text.
TextStyle r(double s) => _inter(s, FontWeight.w400, _height(s), _tracking(s));
TextStyle m(double s) => _inter(s, FontWeight.w500, _height(s), _tracking(s));
TextStyle b(double s) => _inter(s, FontWeight.w600, _height(s), _tracking(s));

/// Page headings: medium weight, tight tracking.
TextStyle h(double s) =>
    _inter(s, FontWeight.w500, 1.04, s <= 24 ? -.045 : -.061);

/// Large money amounts.
TextStyle amount(double s) => _inter(s, FontWeight.w500, 1.12, -.05);
