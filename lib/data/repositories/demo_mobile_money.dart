import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/mobile_money.dart';
import '../../domain/use_cases/fees.dart';

export '../../domain/repositories/mobile_money.dart';

/// In-memory checkout. No network calls, device prompts or money movement.
/// A test can supply a status source. The app's default source stays pending.
class DemoMobileMoney implements MobileMoney {
  DemoMobileMoney({
    required this._grantBadge,
    required this._recordFunding,
    required this._recordViews,
    required this._recordWallet,
    this._statusFor,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final void Function(Role) _grantBadge;
  final void Function(Proposal) _recordFunding;
  final void Function(EarnCampaign) _recordViews;

  /// Money in (more than 0) or out of a wallet, and what it was for.
  final void Function(Role, int, String) _recordWallet;
  final PaymentStatus Function(String id)? _statusFor;
  final DateTime Function() _now;
  final _purchases = <String, DemoPayment>{};
  // A link from a previous app run must not identify a new checkout.
  final _sessionId = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  int _sequence = 0;

  @override
  DemoPayment? find(String purchase, String? id) {
    final payment = _purchases[purchase];
    return payment?.id == id ? payment : null;
  }

  @override
  DemoPayment badge(
    Role role,
    String network,
    String phone, {
    String? walletCode,
  }) {
    final brand = role == Role.brand;
    return _begin(
      brand ? '/b/badge' : '/c/badge',
      walletCode != null
          ? BrandBadgePrice.badge
          : brand
          ? BrandBadgePrice.total
          : BadgePrice.total,
      network,
      phone,
      () => _grantBadge(role),
      wallet: walletCode == null ? null : (role, 'Verified badge'),
    );
  }

  @override
  DemoPayment funding(
    Proposal p,
    String network,
    String phone, {
    String? walletCode,
  }) => _begin(
    '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
    walletCode == null
        ? FundingTotal(p.price).total
        : FundingTotal(p.price).fromWallet,
    network,
    phone,
    () => _recordFunding(p),
    wallet: walletCode == null ? null : (Role.brand, 'Project funds'),
  );

  @override
  DemoPayment views(
    EarnCampaign c,
    String network,
    String phone, {
    String? walletCode,
  }) => _begin(
    '${c.byKrietas ? '/a' : '/b'}/earn/${c.id}/pay',
    walletCode == null
        ? FundingTotal(c.budget).total
        : FundingTotal(c.budget).fromWallet,
    network,
    phone,
    () => _recordViews(c),
    wallet: walletCode == null
        ? null
        : (c.byKrietas ? Role.admin : Role.brand, c.title),
  );

  @override
  DemoPayment deposit(
    Role role,
    int amount,
    String network,
    String phone,
  ) => _begin(
    '${role == Role.admin ? '/a/withdrawals' : '/b/billing'}/wallet/deposit',
    amount + Deposits.fee(amount),
    network,
    phone,
    () => _recordWallet(role, amount, 'Deposit'),
    again: true,
  );

  DemoPayment _begin(
    String purchase,
    int amount,
    String network,
    String phone,
    void Function() settle, {
    (Role, String)? wallet,
    bool again = false,
  }) {
    final previous = _purchases[purchase];
    if (previous != null) {
      previous.refresh();
      if (previous.status == PaymentStatus.pending
          ? previous.fromWallet == (wallet != null) && previous.amount == amount
          : previous.status == PaymentStatus.confirmed && !again) {
        return previous;
      }
    }
    final payment = _purchases[purchase] = DemoPayment._(
      'demo-$_sessionId-${++_sequence}',
      amount,
      switch (wallet) {
        null => network,
        (Role.admin, _) => 'Krietas wallet',
        _ => 'Your wallet',
      },
      phone,
      _now().add(const Duration(minutes: 2)),
      _now,
      wallet == null ? _statusFor : (_) => PaymentStatus.confirmed,
      () {
        if (wallet != null) _recordWallet(wallet.$1, -amount, wallet.$2);
        settle();
      },
      fromWallet: wallet != null,
    );
    return payment;
  }
}

class DemoPayment implements PhonePayment {
  DemoPayment._(
    this.id,
    this.amount,
    this.network,
    this.phone,
    this.expires,
    this._now,
    this._statusFor,
    this._settle, {
    this.fromWallet = false,
  });

  @override
  final bool fromWallet;

  @override
  final String id, network, phone;
  @override
  final int amount;
  final DateTime expires;
  final DateTime Function() _now;
  final PaymentStatus Function(String)? _statusFor;
  final void Function() _settle;
  PaymentStatus _status = PaymentStatus.pending;
  @override
  PaymentStatus get status => _status;

  @override
  String? get problem => null;

  @override
  int get secondsLeft =>
      (expires.difference(_now()).inMilliseconds / 1000).ceil().clamp(0, 120);

  @override
  void refresh() {
    if (_status != PaymentStatus.pending) return;
    final result = _statusFor?.call(id) ?? PaymentStatus.pending;
    if (result == PaymentStatus.confirmed) _settle();
    _status = result == PaymentStatus.pending && secondsLeft == 0
        ? PaymentStatus.timedOut
        : result;
  }

  @override
  void cancel() {
    refresh();
    if (_status == PaymentStatus.pending) _status = PaymentStatus.cancelled;
  }
}
