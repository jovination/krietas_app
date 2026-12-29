import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/services/sample_data.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';

import 'helpers.dart';

void main() {
  testWidgets('My work says what comes next and what it pays', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/applications');
    r.sees('Send work by 12 Jan');
    r.sees('TSH 450,000');
    r.sees('Sent 3 days ago');
    await r.close();
    await r.open(Role.creator, '/c/work');
    r.sees('A change is needed');
  });

  testWidgets('a chat shows its campaign and opens it', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/chats');
    r.sees('Lime case unboxing');
    r.sees('Funky phone launch');
    await r.close();
    await r.open(Role.creator, '/c/chats/case-bar');
    r.sees('Revision requested · TSH 300,000');
    r.sees('krietas.com');
    r.misses('Open campaign');
    await r.tap('Revision requested · TSH 300,000');
    r.sees('Deliverable');
    await r.close();
    await r.open(Role.brand, '/b/chats/ben');
    r.sees('Ramadan breakfast stories');
    await r.close();
    await r.open(Role.brand, '/b/chats/alice');
    r.sees('Lunchbox week');
    await r.tap('krietas.com');
    r.misses('krietas.com');
    r.sees('Lunchbox week');
  });

  testWidgets('users start with the most followers', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/users');
    r.sees('Creator · 56K followers');
    double y(String s) => t.getTopLeft(find.text(s).first).dy;
    expect(y('Alice'), lessThan(y('Jovination')));
    expect(y('Jovination'), lessThan(y('Jack')));
    expect(y('Jack'), lessThan(y('Ben')));
    expect(y('Ben'), lessThan(y('Azania Foods')));
    await r.tap('Most followers');
    r.sees('Newest');
  });

  testWidgets('admin Discover can be searched and has topics', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/discover');
    r.sees('Search creators');
    r.sees('Jovination');
    r.sees('6.8% ER');
    r.sees('34.2K · Dar');
    await r.tap('Tech');
    r.sees('Jack');
    r.misses('Jovination');
  });

  testWidgets('the checkout fee is always there', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/funds/ramadan');
    r.sees('Paid by the brand');
    r.sees('TSH 7,425');
    r.sees('TSH 502,425');
    await r.close();
    await r.open(Role.creator, '/c/badge');
    r.sees('TSH 10,150 with checkout fee');
  });

  testWidgets('the verified pages show the own picture', (t) async {
    final r = Robot(t);
    for (final (role, route) in [
      (Role.creator, '/c/badge'),
      (Role.brand, '/b/badge'),
    ]) {
      await r.open(role, route);
      final own = find.byWidgetPredicate(
        (w) => '${w.runtimeType}' == '_Portrait',
      );
      expect(own, findsOneWidget);
      expect(
        t.getRect(own).overlaps(t.getRect(find.text('Krietas verified'))),
        isFalse,
      );
      await r.close();
    }
  });

  testWidgets('approved work has the profile picture on the whole page', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/work/golden-hour');
    r.sees('They loved it');
    final photo = t.widget<Photo>(find.byType(Photo).first);
    expect(photo.src, Sample.jovination.photo);
    expect(
      find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Portrait'),
      findsNothing,
    );
  });
}
