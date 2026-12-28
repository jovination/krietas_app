/// Plain data used by every screen. Nothing here knows about Flutter or the API.
library;

enum Role { creator, brand, admin }

enum Platform { instagram, tiktok, youtube }

extension PlatformName on Platform {
  String get label => switch (this) {
    Platform.instagram => 'Instagram',
    Platform.tiktok => 'TikTok',
    Platform.youtube => 'YouTube',
  };
}

class Person {
  const Person({
    required this.id,
    required this.name,
    required this.handle,
    required this.photo,
    this.cover,
    this.verified = false,
    this.city = '',
    this.about = '',
    this.bio = '',
    this.stats = const [],
    this.isBrand = false,
    this.website,
    this.portfolio = const [],
    this.priceRange,
  });

  final String id, name, handle, photo, city, about, bio;
  final String? cover, website;
  final bool verified, isBrand;
  final List<(String value, String label)> stats;
  final List<Work> portfolio;
  final (int, int)? priceRange;

  Person edited({
    String? photo,
    String? name,
    String? handle,
    String? city,
    String? bio,
    String? website,
    List<Work>? portfolio,
    (int, int)? priceRange,
  }) => Person(
    id: id,
    name: name ?? this.name,
    handle: handle ?? this.handle,
    photo: photo ?? this.photo,
    city: city ?? this.city,
    bio: bio ?? this.bio,
    about: about,
    verified: verified,
    cover: cover,
    isBrand: isBrand,
    stats: stats,
    website: website ?? this.website,
    portfolio: portfolio ?? this.portfolio,
    priceRange: priceRange ?? this.priceRange,
  );
}

/// Only information that may be shown to another account.
class PublicProfile {
  const PublicProfile(
    this.person, {
    this.rating,
    this.completedGigs,
    this.reviews = const [],
    this.openCampaigns = const [],
  });

  final Person person;
  final double? rating;
  final String? completedGigs;
  final List<Review> reviews;
  final List<Campaign> openCampaigns;

  String? metric(String label) =>
      person.stats.where((s) => s.$2 == label).firstOrNull?.$1;

  List<(String, String)> get metrics => person.isBrand
      ? person.stats
      : [
          (metric('Followers') ?? '—', 'Followers'),
          (metric('ER') ?? '—', 'ER'),
          (metric('Rating') ?? rating?.toStringAsFixed(1) ?? '—', 'Rating'),
          (metric('Gigs done') ?? completedGigs ?? '—', 'Gigs done'),
        ];
}

class Work {
  const Work(
    this.photo,
    this.likes, {
    this.title = '',
    this.comments = '',
    this.files = const [],
    this.link = '',
  });
  final List<String> files;
  final String link;

  final String photo, likes, title, comments;
}

class WorkSelection {
  const WorkSelection(this.work, {this.author, this.platform});
  final Work work;
  final Person? author;
  final Platform? platform;
}

class Campaign {
  const Campaign({
    required this.id,
    required this.title,
    required this.brand,
    required this.photo,
    required this.min,
    required this.max,
    required this.closes,
    this.category = '',
    this.platforms = const [Platform.instagram, Platform.tiktok],
    this.creators = 2,
    this.followers = '10,000+ followers',
    this.brief = '',
    this.needs = const [],
    this.contentTypes = const [],
    this.deadline = '',
    this.minFollowers = '10,000',
  });

  final String id, title, photo, closes, category, followers, brief;
  final Person brand;
  final int min, max, creators;
  final List<Platform> platforms;
  final List<String> needs, contentTypes;
  final String deadline, minFollowers;

  Campaign copyWith({
    String? title,
    String? photo,
    String? brief,
    int? min,
    int? max,
    String? closes,
    String? deadline,
  }) => Campaign(
    id: id,
    title: title ?? this.title,
    brand: brand,
    photo: photo ?? this.photo,
    min: min ?? this.min,
    max: max ?? this.max,
    closes: closes ?? this.closes,
    category: category,
    platforms: platforms,
    creators: creators,
    followers: followers,
    brief: brief ?? this.brief,
    needs: needs,
    contentTypes: contentTypes,
    deadline: deadline ?? this.deadline,
    minFollowers: minFollowers,
  );
}

sealed class FeedItem {
  const FeedItem();
}

class PostItem extends FeedItem {
  const PostItem({
    required this.author,
    required this.forBrand,
    required this.photo,
    required this.caption,
    required this.likes,
    required this.comments,
    this.platform = Platform.instagram,
  });

  final Person author;
  final String forBrand, photo, caption, likes, comments;
  final Platform platform;
}

class CampaignItem extends FeedItem {
  const CampaignItem(this.campaign);

  final Campaign campaign;
}

class PhotoSetItem extends FeedItem {
  const PhotoSetItem(this.author, this.forBrand, this.photos, this.caption);

  final Person author;
  final String forBrand, caption;
  final List<String> photos;
}

enum HomeSection { earn, tips, newBrands, share }

/// A part of creator home that is not one post or campaign.
class SectionItem extends FeedItem {
  const SectionItem(this.section);

  final HomeSection section;
}

/// Something the person can finish now, shown at the top of home.
class NextStep {
  const NextStep(
    this.title,
    this.sub,
    this.route, {
    this.photo,
    this.icon = NextIcon.wallet,
  });

  final String title, sub, route;
  final String? photo;
  final NextIcon icon;
}

enum NextIcon { wallet, pay, edit, eye, plus, check }

class Story {
  const Story(
    this.person, {
    this.campaignId,
    this.fresh = false,
    this.shortName,
  });

  final Person person;
  final String? campaignId, shortName;
  final bool fresh;
}

class CreatorHomeData {
  const CreatorHomeData({
    required this.stories,
    required this.next,
    required this.feed,
  });

  final List<Story> stories;
  final List<NextStep> next;
  final List<FeedItem> feed;
}

class SocialAccount {
  const SocialAccount(this.platform, {this.handle, this.followers, this.er});

  final Platform platform;
  final String? handle, followers, er;

  bool get connected => handle != null;
}

/// Numbers shown on menus and the tab bar.
class Counts {
  const Counts({
    this.chats = 0,
    this.notices = 0,
    this.work = 0,
    this.toFix = 0,
    this.payouts = 0,
    this.reports = 0,
  });

  final int chats, notices, work, toFix, payouts, reports;
}

enum JobStatus { pending, accepted, review, revision, approved, notChosen }

/// A creator's proposal and, once accepted, the work that follows it.
class Job {
  const Job({
    required this.id,
    required this.campaign,
    required this.price,
    required this.status,
    required this.when,
    this.idea = '',
    this.change,
    this.pastWork = const [],
    this.note = '',
    this.postedOn = '',
    this.link = '',
    this.files = const [],
    this.version = 1,
    this.earlier = const [],
  });

  final String id, when, idea;
  final Campaign campaign;
  final int price;
  final JobStatus status;

  /// What the brand asked to change.
  final String? change;
  final List<String> files, pastWork;
  final String note, postedOn, link;

  /// Number of the version in [files]. [earlier] holds the ones before it.
  final int version;
  final List<List<String>> earlier;

  bool get isWork =>
      status == JobStatus.review ||
      status == JobStatus.revision ||
      status == JobStatus.approved;

  bool get acceptsFiles => const {
    JobStatus.accepted,
    JobStatus.revision,
    JobStatus.review,
  }.contains(status);

  Job copyWith({
    JobStatus? status,
    String? when,
    List<String>? files,
    String? note,
    String? postedOn,
    String? link,
    int? version,
    List<List<String>>? earlier,
  }) => Job(
    id: id,
    campaign: campaign,
    price: price,
    idea: idea,
    change: change,
    pastWork: pastWork,
    note: note ?? this.note,
    postedOn: postedOn ?? this.postedOn,
    link: link ?? this.link,
    status: status ?? this.status,
    when: when ?? this.when,
    files: files ?? this.files,
    version: version ?? this.version,
    earlier: earlier ?? this.earlier,
  );
}

enum MoveKind { received, withdrawal, payment }

enum MoveStatus { done, pending, rejected }

/// One line of money in or out.
class MoneyMove {
  const MoneyMove({
    required this.id,
    required this.kind,
    required this.title,
    required this.party,
    required this.amount,
    required this.day,
    required this.date,
    this.time = '',
    this.photo,
    this.status = MoveStatus.done,
    this.reference = '',
    this.gross = 0,
    this.note = '',
  });

  final String id, title, party, day, date, time, reference, note;
  final MoveKind kind;
  final int amount, gross;
  final String? photo;
  final MoveStatus status;
}

class Wallet {
  const Wallet({
    required this.available,
    required this.held,
    required this.total,
    required this.month,
    required this.paid,
    required this.onTheWay,
    required this.months,
    required this.moves,
    this.bank,
    this.network = 'M-Pesa',
    this.phone = '+255 612 345 678',
  });

  final int available, held, total, month, paid, onTheWay;
  final List<(String, double)> months;
  final List<MoneyMove> moves;
  final String network, phone;
  final ({String name, String holder, String account})? bank;
  String get payoutProvider => bank?.name ?? network;
  String get payoutAccount => bank?.account ?? phone;
}

class ChatMessage {
  const ChatMessage(
    this.text, {
    this.mine = false,
    this.photo,
    this.file,
    this.liked = false,
    this.edited = false,
    this.campaign,
    this.campaignLabel = 'Campaign invite',
    this.campaignRoute,
  });

  final String text, campaignLabel;
  final String? photo, campaignRoute, file;
  final Campaign? campaign;
  final bool mine, liked, edited;

  ChatMessage copyWith({String? text, bool? liked, bool? edited}) =>
      ChatMessage(
        text ?? this.text,
        mine: mine,
        photo: photo,
        campaign: campaign,
        file: file,
        campaignLabel: campaignLabel,
        campaignRoute: campaignRoute,
        liked: liked ?? this.liked,
        edited: edited ?? this.edited,
      );
}

class Chat {
  const Chat({
    required this.id,
    required this.person,
    required this.last,
    required this.when,
    required this.messages,
    this.unread = 0,
    this.online = false,
    this.about = '',
  });

  Chat seen() => Chat(
    id: id,
    person: person,
    last: last,
    when: when,
    messages: messages,
    online: online,
    about: about,
  );

  final String id, last, when, about;
  final Person person;
  final int unread;
  final bool online;
  final List<ChatMessage> messages;
}

enum NoticeKind { accepted, secured, message, money, revision, review, alert }

class Notice {
  const Notice(
    this.kind,
    this.title,
    this.sub,
    this.photo,
    this.action,
    this.route, {
    this.unread = false,
    this.needsAction = false,
    this.today = true,
  });

  Notice read() => Notice(
    kind,
    title,
    sub,
    photo,
    action,
    route,
    needsAction: needsAction,
    today: today,
  );

  final NoticeKind kind;
  final String title, sub, photo, action, route;
  final bool unread, needsAction, today;
}

class Review {
  const Review(this.title, this.person, this.photo, this.stars, this.text);

  final String title, person, photo, text;
  final double stars;
}

enum Kyc { none, review, approved, declined }

class TrackedLink {
  const TrackedLink(this.place, this.use, this.stats, {this.name = ''});

  final String place, use, stats, name;
  String get title => name.isEmpty ? '$place $use' : name;
}

/// Sign-in, identity and preferences of the person using the app.
class Account {
  const Account({
    required this.email,
    required this.phone,
    required this.legalName,
    this.nida = '',
    this.document,
    this.kyc = Kyc.approved,
    this.reviewReason = '',
    this.badge = false,
    this.twoStep = true,
    this.passkeys = const [],
    this.alerts = const {},
    this.apps = const {},
    this.links = const [],
  });

  final String email, phone, legalName, nida, reviewReason;
  final String? document;
  final Kyc kyc;
  final bool badge, twoStep;

  /// Device and the day it was added.
  final List<(String, String)> passkeys;
  final Set<String> alerts, apps;
  final List<TrackedLink> links;

  Account copyWith({
    String? email,
    String? phone,
    String? legalName,
    String? nida,
    String? document,
    Kyc? kyc,
    String? reviewReason,
    bool? badge,
    bool? twoStep,
    List<(String, String)>? passkeys,
    Set<String>? alerts,
    Set<String>? apps,
    List<TrackedLink>? links,
  }) => Account(
    email: email ?? this.email,
    phone: phone ?? this.phone,
    legalName: legalName ?? this.legalName,
    nida: nida ?? this.nida,
    document: document ?? this.document,
    kyc: kyc ?? this.kyc,
    reviewReason: reviewReason ?? this.reviewReason,
    badge: badge ?? this.badge,
    twoStep: twoStep ?? this.twoStep,
    passkeys: passkeys ?? this.passkeys,
    alerts: alerts ?? this.alerts,
    apps: apps ?? this.apps,
    links: links ?? this.links,
  );
}
