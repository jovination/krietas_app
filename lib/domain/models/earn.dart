import '../use_cases/format.dart';
import 'models.dart';

/// "Create and earn": creators post a video and earn from every view.
enum EarnStage { draft, review, changes, open, closed }

enum EarnWho {
  everyone('Everyone'),
  verified('Verified'),
  notVerified('Not verified');

  const EarnWho(this.label);
  final String label;
}

class EarnCampaign {
  const EarnCampaign({
    required this.id,
    required this.title,
    required this.photo,
    required this.brand,
    required this.closes,
    this.brief = '',
    this.checklist = const [],
    this.views = 500000,
    this.creators = 20,
    this.platforms = const [Platform.instagram, Platform.tiktok],
    this.who = EarnWho.verified,
    this.minFollowers = 10000,
    this.categories = const ['Food', 'Lifestyle'],
    this.payAfter = 14,
    this.stage = EarnStage.open,
    this.joined = 0,
    this.counted = 0,
    this.note = '',
    this.fit,
    this.held,
  });

  /// Krietas pays this for one view.
  static const perView = 1;

  /// A brand has this long for each video, then Krietas reviews it.
  static const reviewDays = 3;

  final String id, title, photo, brief, note;
  final Person brand;
  final DateTime closes;
  final List<String> checklist, categories;

  /// [views] is everything that is paid for, [counted] what came in so far.
  final int views, creators, minFollowers, payAfter, joined, counted;
  final List<Platform> platforms;
  final EarnWho who;
  final EarnStage stage;

  /// Which rules the signed-in creator meets, when the API checked them.
  final ({bool verified, bool followers, bool category})? fit;

  /// Money that is still held, when the API counted it.
  final int? held;

  /// Views are shared equally.
  int get each => views ~/ creators;
  int get budget => views * perView;
  bool get full => joined >= creators;
  bool get byKrietas => brand.id == 'krietas';

  EarnCampaign copyWith({
    EarnStage? stage,
    String? note,
    int? joined,
    int? counted,
  }) => EarnCampaign(
    id: id,
    title: title,
    photo: photo,
    brand: brand,
    closes: closes,
    brief: brief,
    checklist: checklist,
    views: views,
    creators: creators,
    platforms: platforms,
    who: who,
    minFollowers: minFollowers,
    categories: categories,
    payAfter: payAfter,
    stage: stage ?? this.stage,
    joined: joined ?? this.joined,
    counted: counted ?? this.counted,
    note: note ?? this.note,
    fit: fit,
    held: held,
  );
}

enum EarnStatus { review, fix, rejected, approved, paid }

/// A video a creator sent to a campaign.
class EarnVideo {
  const EarnVideo({
    required this.id,
    required this.campaignId,
    required this.creator,
    required this.platform,
    required this.views,
    required this.likes,
    required this.comments,
    required this.shares,
    this.watched = 40,
    this.status = EarnStatus.review,
    this.daysLeft = EarnCampaign.reviewDays,
    this.pays,
    this.when = 'Yesterday, 14:20',
    this.link = '',
    this.note = '',
    this.topics = const [],
    this.file,
    this.topComment = '',
    this.topLikes = 0,
    this.photo,
    this.days,
    this.average = (reacted: 6.1, shares: 80),
    this.audience = true,
    this.amount,
    this.counting = false,
  });

  /// The platform hasn’t shown the views yet, so [views] is 0 for now.
  final bool counting;

  /// The cover of the video itself.
  final String? photo;

  /// Views that came in on each day, oldest first. Null for sample videos,
  /// which share one made-up week.
  final List<(DateTime, int)>? days;

  /// What is usual on Krietas, once there are enough videos to say.
  final ({double reacted, int shares})? average;

  /// Whether [watched], [fake] and who watched are known. Platforms don't
  /// share these for someone else's video, so the API has none.
  final bool audience;

  /// The final amount, once it was paid.
  final int? amount;

  final String id, campaignId, when, link, note, topComment;
  final String? file;
  final Person creator;
  final Platform platform;
  final int views, likes, comments, shares, topLikes;

  /// Percent of viewers who saw all of it.
  final int watched;

  /// Days the campaign owner has left. None left means Krietas reviews it.
  final int daysLeft;
  final EarnStatus status;
  final List<String> topics;

  /// The day the money goes, or went, to the creator.
  final DateTime? pays;

  String get viewsText =>
      counting ? 'Counting views' : '${groupDigits(views)} views';

  String get reactedText => counting ? '–' : '${reacted.toStringAsFixed(1)}%';

  int get reactions => likes + comments + shares;
  double get reacted => views == 0 ? 0 : reactions * 100 / views;

  /// Repeat or fake views, which nobody pays for.
  int get fake => (views * .021).round();
  bool get accepted =>
      status == EarnStatus.approved || status == EarnStatus.paid;
  bool get late => status == EarnStatus.review && daysLeft <= 0;

  /// TSH 1 for each view, up to the creator's share of the campaign.
  int earned(EarnCampaign c) =>
      amount ?? (views < c.each ? views : c.each) * EarnCampaign.perView;

  EarnVideo decided(
    EarnStatus status, {
    DateTime? pays,
    String note = '',
    List<String> topics = const [],
    String? file,
  }) => EarnVideo(
    id: id,
    campaignId: campaignId,
    creator: creator,
    platform: platform,
    views: views,
    likes: likes,
    comments: comments,
    shares: shares,
    watched: watched,
    status: status,
    daysLeft: daysLeft,
    pays: pays,
    when: when,
    link: link,
    note: note,
    topics: topics,
    file: file,
    topComment: topComment,
    topLikes: topLikes,
    photo: photo,
    days: days,
    average: average,
    audience: audience,
    amount: amount,
    counting: counting,
  );
}

/// What a pasted link shows before it is sent.
class FoundVideo {
  const FoundVideo({
    required this.views,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.length,
    this.photo,
    this.author = '',
  });

  /// Null when the platform doesn’t show it.
  final int? views, likes, comments, shares;
  final String length, author;
  final String? photo;
}

/// A short read for creators.
class GrowthTip {
  const GrowthTip(this.photo, this.title, this.steps, this.action, this.route);
  final String photo, title, action, route;
  final List<String> steps;
}
