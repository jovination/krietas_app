import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';

import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('home has verified new brands and nothing from creators', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c');
    r.misses('Alice');
    await t.scrollUntilVisible(
      find.text('New brands on Krietas'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    r.sees('Zuri Skin');
    final card = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == 'NewBrandsCard',
    );
    expect(
      find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (w) => w is KIcon && w.icon == KIcons.verifiedFill,
        ),
      ),
      findsWidgets,
    );
  });

  testWidgets('Discover and search only have brands and campaigns', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/discover');
    r.sees('Search brands and campaigns');
    r.sees('Azania Foods');
    for (final name in ['Alice', 'Joel', 'Joyce', 'Jo Jackson']) {
      r.misses(name);
    }
    await r.close();
    await r.open(Role.creator, '/c/search');
    r.sees('Azania Foods');
    r.misses('Creators');
    r.misses('Alice');
  });

  testWidgets('posts are the best four of one account at a time', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/profile');
    r.sees('Instagram');
    r.sees('2.4K');
    r.misses('8.4K');
    await r.tap('TikTok');
    r.sees('8.4K');
    r.misses('2.4K');
    // YouTube is not connected.
    r.misses('YouTube');
  });
}
