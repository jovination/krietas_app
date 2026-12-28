import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/use_cases/fees.dart';

enum PaymentStatus { pending, confirmed, cancelled, failed, timedOut }

/// In-memory checkout. No network calls, device prompts or money movement.
/// A test can supply a status source. The app's default source stays pending.
class DemoMobileMoney {
  DemoMobileMoney({
    required this._grantBadge,
    required this._recordFunding,
    required this._recordViews,
    this._statusFor,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final void Function(Role) _grantBadge;
  final void Function(Proposal) _recordFunding;
  final void Function(EarnCampaign) _recordViews;
  final PaymentStatus Function(String id)? _statusFor;
  final DateTime Function() _now;
  final _purchases = <String, DemoPayment>{};
  // A link from a previous app run must not identify a new checkout.
  final _sessionId = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  int _sequence = 0;

  DemoPayment? find(String purchase, String? id) {
    final payment = _purchases[purchase];
    return payment?.id == id ? payment : null;
  }

  DemoPayment badge(Role role, String network, String phone) {
    final brand = role == Role.brand;
    return _begin(
      brand ? '/b/badge' : '/c/badge',
      brand ? BrandBadgePrice.total : BadgePrice.total,
      network,
      phone,
      () => _grantBadge(role),
    );
  }

  DemoPayment funding(Proposal p, String network, String phone) => _begin(
    '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
    FundingTotal(p.price).total,
    network,
    phone,
    () => _recordFunding(p),
  );

  /// Paying for views in Create and earn.
  DemoPayment views(EarnCampaign c, String network, String phone) => _begin(
    '/b/earn/${c.id}/pay',
    FundingTotal(c.budget).total,
    network,
    phone,
    () => _recordViews(c),
  );

  DemoPayment _begin(
    String purchase,
    int amount,
    String network,
    String phone,
    void Function() settle,
  ) {
    final previous = _purchases[purchase];
    if (previous != null) {
      previous.refresh();
      if (previous.status == PaymentStatus.pending ||
          previous.status == PaymentStatus.confirmed) {
        return previous;
      }
    }
    return _purchases[purchase] = DemoPayment._(
      'demo-$_sessionId-${++_sequence}',
      amount,
      network,
      phone,
      _now().add(const Duration(minutes: 2)),
      _now,
      _statusFor,
      settle,
    );
  }
}

class DemoPayment {
  DemoPayment._(
    this.id,
    this.amount,
    this.network,
    this.phone,
    this.expires,
    this._now,
    this._statusFor,
    this._settle,
  );

  final String id, network, phone;
  final int amount;
  final DateTime expires;
  final DateTime Function() _now;
  final PaymentStatus Function(String)? _statusFor;
  final void Function() _settle;
  PaymentStatus _status = PaymentStatus.pending;
  PaymentStatus get status => _status;

  int get secondsLeft =>
      (expires.difference(_now()).inMilliseconds / 1000).ceil().clamp(0, 120);

  void refresh() {
    if (_status != PaymentStatus.pending) return;
    final result = _statusFor?.call(id) ?? PaymentStatus.pending;
    if (result == PaymentStatus.confirmed) _settle();
    _status = result == PaymentStatus.pending && secondsLeft == 0
        ? PaymentStatus.timedOut
        : result;
  }

  void cancel() {
    refresh();
    if (_status == PaymentStatus.pending) _status = PaymentStatus.cancelled;
  }
}
