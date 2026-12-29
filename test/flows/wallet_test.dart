import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/api/api_creator.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final (role, start, open) in const [
    (Role.brand, '/b/billing', 'In your wallet, TSH 400K'),
    (Role.admin, '/a/withdrawals', 'Unused money, Our wallet'),
  ]) {
    flow('${role.name} withdraws unused money, then cancels', role, start, (
      r,
    ) async {
      await r.tap(open);
      r.sees('Available to withdraw');
      r.sees('400,000');
      r.sees('Held for creators');
      await r.tap('Withdraw');
      await r.tap('50,000');
      await r.tap('Withdraw TSH 50,000');
      await r.tap('Use passkey');
      r.sees('On its way to your M-Pesa');
      await r.tap('See withdrawals');
      r.sees('350,000');
      await r.tap('TSH 50,000');
      await r.tap('Cancel withdrawal');
      await r.tap('Cancel it');
      r.sees('400,000');
      r.misses('TSH 50,000');
    });
  }

  flow('withdraw to another number once', Role.brand, '/b/billing/wallet', (
    r,
  ) async {
    await r.tap('Withdraw');
    await r.tap('Change');
    await r.type('0754 000 111');
    await r.tap('Save number');
    r.sees('0754 000 111');
    await r.tap('Change');
    await r.tap('Use a bank account');
    await r.type('CRDB Bank');
    await r.type('Azania Foods', field: 1);
    await r.type('0150123456', field: 2);
    await r.tap('Use this account');
    r.sees('To CRDB Bank');
    r.sees('0150123456');
  });

  test('website links open the wallet', () {
    expect(appRoute(Role.brand, '/brand/billing'), '/b/billing');
    expect(
      appRoute(Role.brand, '/brand/billing/withdrawals/1'),
      '/b/billing/wallet',
    );
    expect(
      appRoute(Role.admin, '/admin/withdrawals/withdraw'),
      '/a/withdrawals/wallet',
    );
    expect(appRoute(Role.admin, '/admin/withdrawals/1'), '/a/withdrawals/1');
  });
}
