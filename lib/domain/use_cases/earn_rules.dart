import '../models/earn.dart';
import '../models/models.dart';

/// "34.2K" becomes 34200.
int followerCount(String text) {
  final n = double.tryParse(text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
  final up = text.toUpperCase();
  return (n *
          (up.contains('M')
              ? 1000000
              : up.contains('K')
              ? 1000
              : 1))
      .round();
}

String followersOf(Person p) =>
    p.stats.where((s) => s.$2 == 'Followers').firstOrNull?.$1 ?? '0';

/// Whether a creator may join a campaign, rule by rule.
class EarnFit {
  EarnFit(this.campaign, Person me, List<String> makes)
    : verified = switch (campaign.who) {
        EarnWho.everyone => true,
        EarnWho.verified => me.verified,
        EarnWho.notVerified => !me.verified,
      },
      followers = followerCount(followersOf(me)) >= campaign.minFollowers,
      category =
          campaign.categories.isEmpty ||
          campaign.categories.any(makes.contains);

  final EarnCampaign campaign;
  final bool verified, followers, category;
  bool get ok => verified && followers && category;
  ({bool verified, bool followers, bool category}) get rules =>
      (verified: verified, followers: followers, category: category);
}

/// Finds the platform a link belongs to, or null when it is something else.
Platform? platformOfLink(String text) {
  final t = text.trim();
  if (t.isEmpty || t.contains(' ')) return null;
  final uri = Uri.tryParse(t.contains('://') ? t : 'https://$t');
  if (uri == null || uri.path.length < 2) return null;
  final host = uri.host.toLowerCase();
  bool at(String site) => host == site || host.endsWith('.$site');
  if (at('tiktok.com')) return Platform.tiktok;
  if (at('instagram.com')) return Platform.instagram;
  if (at('youtube.com') || at('youtu.be')) return Platform.youtube;
  return null;
}
