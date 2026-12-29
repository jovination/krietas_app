import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/kit.dart';

void main() {
  const centre = Offset(90, 90);
  Offset at(double distance, double angle) =>
      centre + Offset.fromDirection(angle, distance);

  test('the ends of a donut piece are round, not sharp', () {
    for (final sweep in [.5, 1.2, pi, 5.0]) {
      final p = ringPiece(centre, 90, 27, 0, sweep);
      expect(p.contains(at(76.5, sweep / 2)), isTrue, reason: '$sweep');
      expect(p.contains(at(76.5, .02)), isTrue, reason: 'middle of the end');
      for (final edge in [.01, sweep - .01]) {
        expect(p.contains(at(89, edge)), isFalse, reason: 'outer corner');
        expect(p.contains(at(64, edge)), isFalse, reason: 'inner corner');
      }
    }
  });

  test('small pieces and thin rings still draw inside their place', () {
    for (final (stroke, sweep) in [(27.0, .02), (27.0, .1), (9.0, .3)]) {
      final p = ringPiece(centre, 52, stroke, 0, sweep);
      final box = p.getBounds();
      expect(box.isEmpty || !box.isFinite, isFalse);
      expect(p.contains(at(52 - stroke / 2, sweep / 2)), isTrue);
      expect(p.contains(at(52 - stroke / 2, sweep + .05)), isFalse);
    }
  });
}
