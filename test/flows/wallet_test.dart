import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/api/api_creator.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/mobile_money.dart';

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
      r.sees(role == Role.brand ? 'In your wallet' : 'In the wallet');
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

  for (final role in const [Role.brand, Role.admin]) {
    testWidgets('${role.name} deposits money', (t) async {
      final semantics = t.ensureSemantics();
      final r = Robot(t);
      var status = PaymentStatus.pending;
      await r.open(
        role,
        role == Role.brand ? '/b/billing/wallet' : '/a/withdrawals/wallet',
        data: SampleRepositories(
          delay: Duration.zero,
          paymentStatus: (_) => status,
        ),
      );
      await r.tap('Deposit');
      r.sees('Checkout fee TSH 3,000');
      await r.tap('50,000');
      r.sees('Checkout fee TSH 750');
      await r.tap('Pay TSH 50,750');
      r.sees('Waiting for confirmation...');
      status = PaymentStatus.confirmed;
      await t.pump(const Duration(seconds: 1));
      await r.settle();
      r.sees('Money added');
      await r.tap('See wallet');
      r.sees('450,000');
      await r.tap('Money out');
      r.misses('+ TSH 50,000');
      await r.tap('Money in');
      await r.tap('+ TSH 50,000');
      r.sees('TSH 50,750');
      r.misses('Cancel withdrawal');
      await t.tapAt(const Offset(200, 80));
      await r.settle();

      // The next deposit is a new one.
      status = PaymentStatus.pending;
      await r.tap('Deposit');
      await r.tap('50,000');
      await r.tap('Pay TSH 50,750');
      r.sees('Waiting for confirmation...');
      await r.close();
      semantics.dispose();
    });
  }

  flow(
    'a brand pays for its badge from the wallet',
    Role.brand,
    '/b/badge/pay',
    (r) async {
      r.sees('From your wallet');
      r.sees('Paid right away, with no checkout fee.');
      await r.tap('Change');
      r.sees('TSH 400,000 · no checkout fee');
      await r.tap('Airtel Money');
      await r.tap('Pay with this number');
      r.sees('From Airtel Money');
      r.sees('Pay TSH 50,750');
      await r.tap('Change');
      await r.tap('Your wallet');
      await r.tap('Pay TSH 50,000');
      r.sees('You’re verified');
    },
  );

  testWidgets('a wallet payment is taken from the wallet once', (t) async {
    final repo = SampleRepositories(delay: Duration.zero);
    PhonePayment pay() => repo.mobileMoney.badge(
      Role.brand,
      'M-Pesa',
      '+255 612 345 678',
      walletCode: '',
    );
    final first = pay()..refresh();
    expect(first.status, PaymentStatus.confirmed);
    expect((first.amount, first.fromWallet), (50000, true));
    expect(pay(), same(first));
    first.refresh();
    final w = await repo.unusedMoney(Role.brand);
    expect(w.available, 350000);
    expect(w.onTheWay, 200000);
    expect(w.moves.first.kind, MoveKind.spent);
  });

  testWidgets('a wallet with too little sends a brand to deposit', (t) async {
    final r = Robot(t);
    final repo = SampleRepositories(delay: Duration.zero);
    await repo.withdrawUnused(Role.brand, 380000, (
      network: 'M-Pesa',
      phone: '+255 612 345 678',
      bank: null,
    ));
    await r.open(Role.brand, '/b/badge/pay', data: repo);
    r.misses('From your wallet');
    await r.tap('Change');
    r.sees('TSH 20,000 · deposit more to use it');
    await r.tap('Your wallet');
    r.sees('Checkout fee TSH 3,000');
    await r.close();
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
    expect(
      appRoute(Role.admin, '/admin/withdrawals/deposit'),
      '/a/withdrawals/wallet',
    );
    expect(appRoute(Role.admin, '/admin/withdrawals/1'), '/a/withdrawals/1');
  });
}
