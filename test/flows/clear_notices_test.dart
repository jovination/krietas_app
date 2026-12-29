import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  testWidgets('a notification opens in a sheet and can be cleared', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final before = (await data.notices(Role.creator)).length;
    final r = Robot(t);
    await r.open(Role.creator, '/c/notifications', data: data);
    await r.tap('Azania Foods accepted your proposal');
    r.sees('9 min ago');
    await r.tap('Clear');
    expect(await data.notices(Role.creator), hasLength(before - 1));
    r.misses('Azania Foods accepted your proposal');
    await r.close();
  });

  for (final (role, home) in [
    (Role.creator, 'c'),
    (Role.brand, 'b'),
    (Role.admin, 'a'),
  ]) {
    testWidgets('${role.name} clears every notification once sure', (t) async {
      final data = SampleRepositories(delay: Duration.zero);
      final r = Robot(t);
      await r.open(role, '/$home/notifications', data: data);
      await r.tap('More');
      await r.tap('Clear all');
      await r.tap('Cancel');
      expect(await data.notices(role), isNotEmpty);
      await r.tap('More');
      await r.tap('Clear all');
      await r.tap('Clear all');
      expect(await data.notices(role), isEmpty);
      r.sees('You’re up to date');
      await r.close();
    });
  }
}
