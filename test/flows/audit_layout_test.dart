import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  for (final (role, route) in [
    (Role.creator, '/c'),
    (Role.brand, '/b/discover'),
    (Role.admin, '/a'),
  ]) {
    testWidgets('Compact 320-wide dark dashboard $route', (t) async {
      t.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        KrietasApp(
          settings: MemorySettings(role)..theme = 'dark',
          repositories: SampleRepositories(delay: Duration.zero),
          start: route,
        ),
      );
      final r = Robot(t);
      await r.settle();
      if (role == Role.creator) {
        for (var i = 0; i < 4; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
          await r.settle();
        }
      }
      await r.close();
    });
  }
}
