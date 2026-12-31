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
    this.minDeposit = 1000,
    this.maxDeposit = 20000000,
    this.minViews = 1000,
    this.maxViews = 20000000,
    this.reviewDays = 3,
    this.perView = 1,
  });

  static Fees now = const Fees();

  final num brandPercent, creatorPercent, checkoutPercent, providerPercent;
  final int checkoutFixed, providerFixed, minWithdrawal;
  final int creatorBadge, creatorBadgeFee, brandBadge, brandBadgeFee;
  final int minDeposit, maxDeposit, minViews, maxViews;

  /// A brand has this long for each video, then Krietas reviews it.
  final int reviewDays;

  /// What one view in Create and earn pays.
  final int perView;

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
    int? minDeposit,
    int? maxDeposit,
    int? minViews,
    int? maxViews,
    int? reviewDays,
    int? perView,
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
    minDeposit: minDeposit ?? this.minDeposit,
    maxDeposit: maxDeposit ?? this.maxDeposit,
    minViews: minViews ?? this.minViews,
    maxViews: maxViews ?? this.maxViews,
    reviewDays: reviewDays ?? this.reviewDays,
    perView: perView ?? this.perView,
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
  const FundingTotal(this.price) : _fee = null, _checkout = null, _rate = null;

  /// The amounts the API will charge, which stay when the fees change later.
  const FundingTotal.fixed(
    this.price, {
    required int fundingFee,
    required int checkoutFee,
    required num this._rate,
  }) : _fee = fundingFee,
       _checkout = checkoutFee;

  static num get percent => Fees.now.brandPercent;

  final int price;
  final int? _fee, _checkout;
  final num? _rate;

  num get rate => _rate ?? percent;
  int get fundingFee => _fee ?? Fees.share(price, percent);

  /// The checkout fee is counted on the price, the provider's on everything.
  int get checkoutFee {
    if (_checkout case final fixed?) return fixed;
    final f = Fees.now;
    final checkout = Fees.share(price, f.checkoutPercent) + f.checkoutFixed;
    return checkout +
        Fees.share(price + fundingFee + checkout, f.providerPercent) +
        f.providerFixed;
  }

  int get total => price + fundingFee + checkoutFee;

  /// From the wallet there is no checkout fee: it was paid when the money
  /// came in.
  int get fromWallet => price + fundingFee;
}

/// Money put into the wallet. The payer covers the checkout fee.
abstract final class Deposits {
  static int get minimum => Fees.now.minDeposit;
  static int get maximum => Fees.now.maxDeposit;

  static int fee(int amount) {
    if (amount <= 0) return 0;
    final f = Fees.now;
    final checkout = Fees.share(amount, f.checkoutPercent) + f.checkoutFixed;
    return checkout +
        Fees.share(amount + checkout, f.providerPercent) +
        f.providerFixed;
  }

  static String? problem(int amount) => amount < minimum
      ? 'The minimum is ${tsh(minimum)}'
      : amount > maximum
      ? 'The maximum is ${tsh(maximum)}'
      : null;
}

abstract final class BrandBadgePrice {
  static int get badge => Fees.now.brandBadge;
  static int get checkoutFee => Fees.now.brandBadgeFee;
  static int get total => badge + checkoutFee;
}
