import 'dart:collection';

import 'brand.dart';
import 'earn.dart';

/// What the team asks a list for, in the API's own words, and which page.
typedef AdminSearch = ({Map<String, Object> ask, int page});

const everything = (ask: <String, Object>{}, page: 1);

/// One page of a list that is too long for a phone. The API searches, orders
/// and counts it. The sample lists are short and come [whole].
class AdminPage<T> extends UnmodifiableListView<T> {
  AdminPage(
    super.items, {
    required this.total,
    this.more = false,
    this.sums = const {},
  }) : whole = false;

  AdminPage.whole(Iterable<T> items)
    : this._whole(items is List<T> ? items : items.toList());

  AdminPage._whole(List<T> super.items)
    : total = items.length,
      more = false,
      sums = const {},
      whole = true;

  /// How many there are on all pages.
  final int total;
  final bool more, whole;

  /// Totals over the whole list, whatever was searched for.
  final Map<String, int> sums;

  /// The [name]d total, or the same counted here when everything is here.
  int sum(String name, int Function(List<T>) count) =>
      whole ? count(this) : sums[name] ?? 0;
}

/// A hire campaign or one from Create and earn.
typedef AnyCampaign = ({BrandCampaign? hire, EarnCampaign? earn});

/// What the team has to decide.
class AdminWaiting {
  const AdminWaiting({
    this.checks = 0,
    this.checkFaces = const [],
    this.campaigns = 0,
    this.earnCampaigns = 0,
    this.earnVideos = 0,
    this.funds = 0,
    this.fundsAmount = 0,
    this.payouts = 0,
    this.payoutsAmount = 0,
    this.reports = 0,
  });

  final int checks, campaigns, earnCampaigns, earnVideos, reports;
  final int funds, fundsAmount, payouts, payoutsAmount;

  /// Pictures of the newest people who wait.
  final List<String> checkFaces;
}
