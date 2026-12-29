import 'format.dart';

/// The fees Krietas has set. They start with the usual ones and are replaced
/// by what the API says, so every page counts with the same numbers.
class Fees {
  const Fees({
    this.brandPercent = 10,
    this.creatorPercent = 5,
    this.checkoutPercent = 0,
    this.checkoutFixed = 0,
    this.providerPercent = 1.5,
    this.providerFixed = 0,
    this.minWithdrawal = 10000,
    this.creatorBadge = 10000,
    this.creatorBadgeFee = 150,
    this.brandBadge = 50000,
    this.brandBadgeFee = 750,
  });

  static Fees now = const Fees();

  final num brandPercent, creatorPercent, checkoutPercent, providerPercent;
  final int checkoutFixed, providerFixed, minWithdrawal;
  final int creatorBadge, creatorBadgeFee, brandBadge, brandBadgeFee;

  Fees copyWith({
    num? brandPercent,
    num? creatorPercent,
    num? checkoutPercent,
    int? checkoutFixed,
    num? providerPercent,
    int? providerFixed,
    int? minWithdrawal,
    int? creatorBadge,
    int? creatorBadgeFee,
    int? brandBadge,
    int? brandBadgeFee,
  }) => Fees(
    brandPercent: brandPercent ?? this.brandPercent,
    creatorPercent: creatorPercent ?? this.creatorPercent,
    checkoutPercent: checkoutPercent ?? this.checkoutPercent,
    checkoutFixed: checkoutFixed ?? this.checkoutFixed,
    providerPercent: providerPercent ?? this.providerPercent,
    providerFixed: providerFixed ?? this.providerFixed,
    minWithdrawal: minWithdrawal ?? this.minWithdrawal,
    creatorBadge: creatorBadge ?? this.creatorBadge,
    creatorBadgeFee: creatorBadgeFee ?? this.creatorBadgeFee,
    brandBadge: brandBadge ?? this.brandBadge,
    brandBadgeFee: brandBadgeFee ?? this.brandBadgeFee,
  );

  static int share(int amount, num percent) => (amount * percent / 100).round();
}

/// How a project price is split. The creator's fee is called "Platform fee",
/// the brand's is "Project funding fee"; they are never mixed up.
class CreatorSplit {
  const CreatorSplit(this.price);

  static num get percent => Fees.now.creatorPercent;

  final int price;

  int get fee => Fees.share(price, percent);
  int get receives => price - fee;
}

/// What the verified badge costs with the payment provider's fee.
abstract final class BadgePrice {
  static int get badge => Fees.now.creatorBadge;
  static int get checkoutFee => Fees.now.creatorBadgeFee;
  static int get total => badge + checkoutFee;
}

abstract final class Withdrawals {
  static int get minimum => Fees.now.minWithdrawal;

  static String? problem(int amount, int available) => amount < minimum
      ? 'The minimum is ${tsh(minimum)}'
      : amount > available
      ? 'That is more than your balance'
      : null;
}

/// What a brand pays to start a project: the creator's price, Krietas'
/// "Project funding fee" and the payment provider's "Checkout fee".
class FundingTotal {
  const FundingTotal(this.price);

  static num get percent => Fees.now.brandPercent;

  final int price;

  int get fundingFee => Fees.share(price, percent);

  /// The checkout fee is counted on the price, the provider's on everything.
  int get checkoutFee {
    final f = Fees.now;
    final checkout = Fees.share(price, f.checkoutPercent) + f.checkoutFixed;
    return checkout +
        Fees.share(price + fundingFee + checkout, f.providerPercent) +
        f.providerFixed;
  }

  int get total => price + fundingFee + checkoutFee;
}

abstract final class BrandBadgePrice {
  static int get badge => Fees.now.brandBadge;
  static int get checkoutFee => Fees.now.brandBadgeFee;
  static int get total => badge + checkoutFee;
}
