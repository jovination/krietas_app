import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  final logo = find.byWidgetPredicate(
    (w) => w is MoneyIcon && w.photo == Photos.krietasMark,
  );

  for (final (role, start) in const [
    (Role.creator, '/c/payments'),
    (Role.brand, '/b/payments'),
  ]) {
    flow('${role.name} sees the logo on a payment to Krietas', role, start, (
      r,
    ) async {
      r.sees('Verified badge');
      expect(logo, findsWidgets);
    });
  }

  flow(
    'a transaction has no button to check it',
    Role.admin,
    '/a/transactions',
    (r) async {
      await r.tap('Azania Foods');
      r.sees('Full record');
      r.sees('Delete record');
      r.misses('Check with Snippe');
    },
  );
}
