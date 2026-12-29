import '../models/brand.dart';
import '../models/earn.dart';
import '../models/models.dart';

enum PaymentStatus { pending, confirmed, cancelled, failed, timedOut }

/// Payments a person approves on their own phone.
abstract interface class MobileMoney {
  /// The payment behind an address, or null when it is not from this run.
  PhonePayment? find(String purchase, String? id);
  PhonePayment badge(Role role, String network, String phone);
  PhonePayment funding(Proposal proposal, String network, String phone);

  /// Paying for views in Create and earn.
  PhonePayment views(EarnCampaign campaign, String network, String phone);
}

abstract interface class PhonePayment {
  String get id;
  String get network;
  String get phone;
  int get amount;
  PaymentStatus get status;
  int get secondsLeft;

  /// Why it ended, in words, or null.
  String? get problem;

  /// Asks again how it stands. Called every second while a page waits.
  void refresh();

  /// Stops waiting.
  void cancel();
}
