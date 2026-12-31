import '../models/brand.dart';
import '../models/earn.dart';
import '../models/models.dart';
import '../use_cases/fees.dart';

enum PaymentStatus { pending, confirmed, cancelled, failed, timedOut }

/// Payments a person approves on their own phone, or makes from the wallet when
/// a [walletCode] is given (their 2-step code, or empty when they have none).
abstract interface class MobileMoney {
  /// The payment behind an address, or null when it is not from this run.
  PhonePayment? find(String purchase, String? id);
  PhonePayment badge(
    Role role,
    String network,
    String phone, {
    String? walletCode,
  });
  PhonePayment funding(
    Proposal proposal,
    String network,
    String phone, {
    String? walletCode,
  });

  /// Paying for views in Create and earn.
  PhonePayment views(
    EarnCampaign campaign,
    String network,
    String phone, {
    String? walletCode,
    FundingTotal? cost,
  });

  /// Puts [amount] into the wallet. The checkout fee comes on top.
  PhonePayment deposit(Role role, int amount, String network, String phone);
}

abstract interface class PhonePayment {
  String get id;

  /// Paid with money in the wallet, so no phone is asked.
  bool get fromWallet;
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
