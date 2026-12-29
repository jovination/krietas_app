import 'dart:async';

import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/mobile_money.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import 'api_json.dart';
import 'api_store.dart';

/// Sends a payment request to a phone and asks how it went until the person
/// has approved it there. Krietas never sees the PIN.
class ApiMobileMoney implements MobileMoney {
  ApiMobileMoney(this._store);

  final ApiStore _store;
  final _payments = <String, ApiPayment>{};

  void forget() => _payments.clear();

  @override
  PhonePayment? find(String purchase, String? id) {
    final payment = _payments[purchase];
    return payment?.id == id ? payment : null;
  }

  @override
  PhonePayment badge(Role role, String network, String phone) => _begin(
    role == Role.brand ? '/b/badge' : '/c/badge',
    role == Role.brand ? BrandBadgePrice.total : BadgePrice.total,
    network,
    phone,
    ask: '/kyc/fee/initiate',
    check: '/kyc/fee/sync-status',
    read: (a) => a.flag('paid')
        ? 'completed'
        : a.str('provider_status', a.str('status')),
  );

  @override
  PhonePayment funding(Proposal p, String network, String phone) => _begin(
    '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
    FundingTotal(p.price).total,
    network,
    phone,
    ask: '/escrow/${p.fundId}/fund',
    check: '/escrow/${p.fundId}/fund/sync-status',
    read: (a) => a.str('payment_status', a.str('status')),
  );

  @override
  PhonePayment views(EarnCampaign c, String network, String phone) => _begin(
    '${c.byKrietas ? '/a' : '/b'}/earn/${c.id}/pay',
    FundingTotal(c.budget).total,
    network,
    phone,
    ask: '${c.byKrietas ? '/admin' : ''}/earn/campaigns/${c.id}/fund',
    check:
        '${c.byKrietas ? '/admin' : ''}/earn/campaigns/${c.id}/fund/sync-status',
    read: (a) => a.str('payment_status', a.str('status')),
  );

  PhonePayment _begin(
    String purchase,
    int amount,
    String network,
    String phone, {
    required String ask,
    required String check,
    required String Function(Json) read,
  }) {
    final old = _payments[purchase];
    // A second tap must not ask for the money twice.
    if (old != null &&
        const {
          PaymentStatus.pending,
          PaymentStatus.confirmed,
        }.contains(old.status)) {
      return old;
    }
    return _payments[purchase] = ApiPayment._(
      _store,
      amount,
      network,
      phone,
      ask,
      check,
      read,
    ).._ask();
  }
}

class ApiPayment implements PhonePayment {
  ApiPayment._(
    this._store,
    this.amount,
    this.network,
    this.phone,
    this._path,
    this._check,
    this._read,
  );

  /// How long the request stays on the phone.
  static const _wait = Duration(minutes: 2);
  static const _every = Duration(seconds: 4);

  final ApiStore _store;
  final String _path, _check;
  final String Function(Json) _read;

  @override
  final String id = uuid();
  @override
  final String network, phone;
  @override
  final int amount;
  @override
  PaymentStatus status = PaymentStatus.pending;
  @override
  String? problem;

  final _expires = DateTime.now().add(_wait);
  bool _asked = false, _busy = false;
  DateTime _next = DateTime.now().add(_every);

  @override
  int get secondsLeft =>
      _expires.difference(DateTime.now()).inSeconds.clamp(0, _wait.inSeconds);

  Future<void> _ask() async {
    try {
      final answer = await _store.api.post(_path, {
        'phone': phoneDigits(phone),
      }, const Duration(seconds: 60));
      _asked = true;
      _take(answer);
    } on ApiException catch (e) {
      // 409 means that an earlier request is still waiting on the phone.
      if (e.status == 409 || e.status >= 500) {
        _asked = true;
        problem = e.message;
      } else {
        problem = e.message;
        status = PaymentStatus.failed;
      }
    } on OfflineException {
      // It may have arrived, so keep asking instead of charging again.
      _asked = true;
    }
  }

  void _take(Object? answer) {
    if (answer is! Map || status != PaymentStatus.pending) return;
    final a = Json.from(answer);
    status = switch (_read(a).toLowerCase()) {
      'completed' || 'paid' || 'funded' || 'success' => PaymentStatus.confirmed,
      'failed' || 'expired' || 'rejected' => PaymentStatus.failed,
      'cancelled' || 'voided' => PaymentStatus.cancelled,
      _ => PaymentStatus.pending,
    };
    if (status == PaymentStatus.confirmed) _store.changed();
  }

  @override
  void refresh() {
    if (status != PaymentStatus.pending || !_asked || _busy) return;
    if (secondsLeft == 0) {
      status = PaymentStatus.timedOut;
      return;
    }
    if (DateTime.now().isBefore(_next)) return;
    _next = DateTime.now().add(_every);
    _busy = true;
    unawaited(_look());
  }

  Future<void> _look() async {
    try {
      _take(await _store.api.post(_check));
    } on Exception {
      // The next look may work.
    } finally {
      _busy = false;
    }
  }

  /// Stops waiting here. The request itself runs out on the phone.
  @override
  void cancel() {
    if (status == PaymentStatus.pending) status = PaymentStatus.cancelled;
  }
}
