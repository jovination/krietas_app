/// How a project price is split. The creator's fee is called "Platform fee",
/// the brand's is "Project funding fee"; they are never mixed up.
class CreatorSplit {
  const CreatorSplit(this.price);

  static const percent = 5;

  final int price;

  int get fee => price * percent ~/ 100;
  int get receives => price - fee;
}

/// What the verified badge costs with the payment provider's fee.
abstract final class BadgePrice {
  static const badge = 10000;
  static const checkoutFee = 150;
  static const total = badge + checkoutFee;
}

abstract final class Withdrawals {
  static const minimum = 10000;

  static String? problem(int amount, int available) => amount < minimum
      ? 'The minimum is TSH 10,000'
      : amount > available
      ? 'That is more than your balance'
      : null;
}

/// What a brand pays to start a project: the creator's price, Krietas'
/// "Project funding fee" and the payment provider's "Checkout fee".
class FundingTotal {
  const FundingTotal(this.price);

  static const percent = 10;

  final int price;

  int get fundingFee => price * percent ~/ 100;
  int get checkoutFee => ((price + fundingFee) * 15 / 1000).round();
  int get total => price + fundingFee + checkoutFee;
}

abstract final class BrandBadgePrice {
  static const badge = 50000;
  static const checkoutFee = 750;
  static const total = badge + checkoutFee;
}
