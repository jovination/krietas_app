import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  const pages = {
    Role.creator: [
      '/c', '/c/menu', '/c/create', '/c/chats', '/c/chats/azania', //
      '/c/notifications', '/c/search', '/c/campaigns', '/c/discover',
      '/c/earnings', '/c/settings', '/c/me', '/c/earn', '/people/azania',
    ],
    Role.brand: [
      '/b', '/b/menu', '/b/create', '/b/chats', '/b/chats/jovination', //
      '/b/notifications', '/b/search', '/b/campaigns', '/b/discover',
      '/b/post', '/b/earn/new', '/b/settings', '/people/alice',
    ],
    Role.admin: [
      '/a', '/a/menu', '/a/chats', '/a/notifications', '/a/search', //
      '/a/earn', '/a/settings', '/people/alice',
    ],
  };
  for (final MapEntry(key: role, value: all) in pages.entries) {
    testWidgets('round buttons stay round for a ${role.name}', (t) async {
      final squeezed = <String>[];
      for (final page in all) {
        final r = Robot(t);
        await r.open(role, page);
        for (final e in find.byType(RoundBtn).evaluate()) {
          final b = e.widget as RoundBtn;
          if (e.size != Size.square(b.size)) {
            squeezed.add('$page ${b.label} ${e.size}');
          }
        }
        await r.close();
      }
      expect(squeezed, isEmpty);
    });
  }

  testWidgets('the menu has a small close button that is easy to hit', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/menu');
    final close = find
        .byWidgetPredicate((w) => w is Tap && w.label == 'Close')
        .first;
    final circle = find.descendant(of: close, matching: find.byType(RoundBtn));
    expect(t.getSize(circle), const Size.square(36));
    expect(t.getSize(close), const Size.square(48));
    expect(t.getRect(circle).right, t.getRect(close).right);
    await t.tapAt(t.getTopLeft(close) + const Offset(3, 3));
    await r.settle();
    expect(find.byType(MenuPanel), findsNothing);
    await r.close();
  });
}
