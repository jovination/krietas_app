import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'flows/helpers.dart';

void main() {
  setUpAll(loadFonts);

  flow(
    'the title fades in after the photo lands',
    Role.creator,
    '/c/campaigns',
    (r) async {
      final card = find.byType(ZoomPhoto).first;
      await r.t.tapAt(r.t.getTopLeft(card) + const Offset(150, 120));
      final seen = <double>[];
      for (var i = 0; i < 80; i++) {
        await r.t.pump(const Duration(milliseconds: 16));
        final title = find.byKey(const ValueKey('ready'));
        if (title.evaluate().isEmpty) continue;
        final fades = find.ancestor(
          of: title,
          matching: find.byType(FadeTransition),
        );
        seen.add(r.t.widgetList<FadeTransition>(fades).first.opacity.value);
      }
      expect(seen.first, lessThan(.1));
      expect(seen.where((v) => v > .2 && v < .8).length, greaterThan(5));
      expect(seen.last, 1);
    },
  );
}
