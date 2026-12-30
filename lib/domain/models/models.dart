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
    this.makes = const [],
  });

  /// Kinds of content, only known for the signed-in creator.
  final List<String> makes;
  final String id, name, handle, photo, city, about, bio;
  final String? cover, website;
  final bool verified, isBrand;
  final List<(String value, String label)> stats;

  /// What a brand has done so far, as everyone sees it.
  List<(String, String)> get record => [
    for (final s in stats)
      if (s.$2 != 'Rating') s,
  ];
  final List<Work> portfolio;
  final (int, int)? priceRange;

  String? _stat(String label) =>
      stats.where((s) => s.$2 == label).firstOrNull?.$1;

  /// Engagement, once it is known.
  String? get er => _stat('ER');

  /// "84K followers · 5.2% ER".
  String get reach => [
    if (stats.isNotEmpty) '${stats.first.$1} followers',
    if (er case final er?) '$er ER',
  ].join(' · ');

  Person edited({
    String? photo,
    String? name,
    String? handle,
    String? city,
    String? bio,
    String? website,
    List<Work>? portfolio,
    (int, int)? priceRange,
    List<String>? makes,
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
    makes: makes ?? this.makes,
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
    this.accounts = const [],
    this.posts = const [],
    this.top = const [],
    this.averageViews,
    this.history = const [],
  });

  /// Connected accounts of a creator, and the best posts on each.
  final List<SocialAccount> accounts;
  final List<AccountPosts> posts;

  /// The most liked posts of all accounts.
  final List<Work> top;

  /// Views a post gets on average.
  final String? averageViews;

  /// All followers together on the days they were counted, oldest first.
  final List<(DateTime, int)> history;

  final Person person;
  final double? rating;
  final String? completedGigs;
  final List<Review> reviews;
  final List<Campaign> openCampaigns;

  String? metric(String label) =>
      person.stats.where((s) => s.$2 == label).firstOrNull?.$1;

  List<(String, String)> get metrics => person.isBrand
      ? person.record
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
  /// The same campaign with more known about its brand.
  Campaign.by(this.brand, Campaign c)
    : id = c.id,
      title = c.title,
      photo = c.photo,
      min = c.min,
      max = c.max,
      closes = c.closes,
      category = c.category,
      platforms = c.platforms,
      creators = c.creators,
      followers = c.followers,
      brief = c.brief,
      needs = c.needs,
      contentTypes = c.contentTypes,
      deadline = c.deadline,
      minFollowers = c.minFollowers;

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

  /// The last day, or that it stays open.
  String get lastDay => deadline.isEmpty ? 'When full' : deadline;
  String get dueText => deadline.isEmpty ? 'closes when full' : 'due $closes';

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

class CampaignItem extends FeedItem {
  const CampaignItem(this.campaign);

  final Campaign campaign;
}

enum HomeSection { earn, tips, newBrands, share }

/// A part of creator home that is not a campaign.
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
    this.newBrands = const [],
  });

  final List<Person> newBrands;
  final List<Story> stories;
  final List<NextStep> next;
  final List<FeedItem> feed;
}

class SocialAccount {
  const SocialAccount(
    this.platform, {
    this.handle,
    this.followers,
    this.er,
    this.link,
  });

  /// Where the account can be seen.
  final String? link;

  final Platform platform;
  final String? handle, followers, er;

  bool get connected => handle != null;
}

/// How the connected accounts of a creator are doing.
class CreatorInsights {
  const CreatorInsights({
    required this.accounts,
    this.followers = '0',
    this.er = '–',
    this.history = const [],
    this.top = const [],
  });

  final List<SocialAccount> accounts;
  final String followers, er;

  /// All followers together on the days they were counted, oldest first.
  final List<(DateTime, int)> history;

  /// Posts with the most views, linked to where they are.
  final List<Work> top;
}

/// The best posts of one connected account.
typedef AccountPosts = ({Platform platform, List<Work> posts});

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
    this.funded = true,
    this.changeTopics = const [],
    this.changeFile,
  });

  /// The brand's money is held, so work can start.
  final bool funded;
  final List<String> changeTopics;
  final String? changeFile;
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
    funded: funded,
    changeTopics: changeTopics,
    changeFile: changeFile,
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

enum MoveKind {
  received,
  withdrawal,
  payment,

  /// Put into the wallet with mobile money.
  deposit,

  /// Paid for something on Krietas from the wallet.
  spent;

  bool get into => this == received || this == deposit;
}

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

  /// The same money, paid out to somewhere else.
  Wallet to(PayTo to) => Wallet(
    available: available,
    held: held,
    total: total,
    month: month,
    paid: paid,
    onTheWay: onTheWay,
    months: months,
    moves: moves,
    bank: to.bank,
    network: to.network,
    phone: to.phone,
  );

  PayTo get payTo => (network: network, phone: phone, bank: bank);
}

/// Where money is sent: a mobile money number, or a bank account.
typedef PayTo = ({
  String network,
  String phone,
  ({String name, String holder, String account})? bank,
});

class ChatMessage {
  const ChatMessage(
    this.text, {
    this.id = '',
    this.mine = false,
    this.photo,
    this.file,
    this.liked = false,
    this.edited = false,
    this.campaign,
    this.campaignLabel = 'Campaign invite',
    this.campaignRoute,
    this.day = 'Today',
    this.removed = false,
  });

  /// The day it was sent, as shown between messages.
  final String day;

  /// Unsent by the person who wrote it.
  final bool removed;

  /// Empty until the message was sent.
  final String id, text, campaignLabel;
  final String? photo, campaignRoute, file;
  final Campaign? campaign;
  final bool mine, liked, edited;

  ChatMessage copyWith({String? text, bool? liked, bool? edited}) =>
      ChatMessage(
        text ?? this.text,
        id: id,
        mine: mine,
        photo: photo,
        campaign: campaign,
        file: file,
        campaignLabel: campaignLabel,
        campaignRoute: campaignRoute,
        day: day,
        removed: removed,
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
    this.campaign,
    this.campaignTitle = '',
    this.blocked = false,
  });

  /// This person blocked the other one.
  final bool blocked;

  Chat seen() => copyWith(unread: 0);

  Chat copyWith({
    String? last,
    String? when,
    int? unread,
    List<ChatMessage>? messages,
    Campaign? campaign,
    bool? online,
    bool? blocked,
  }) => Chat(
    blocked: blocked ?? this.blocked,
    id: id,
    person: person,
    last: last ?? this.last,
    when: when ?? this.when,
    messages: messages ?? this.messages,
    unread: unread ?? this.unread,
    online: online ?? this.online,
    about: about,
    campaign: campaign ?? this.campaign,
    campaignTitle: campaignTitle,
  );

  final String id, last, when, about, campaignTitle;

  /// The campaign this conversation belongs to.
  final Campaign? campaign;

  /// The campaign people talk about: the one of the conversation, or else the
  /// last one that was shared.
  Campaign? get topic =>
      campaign ?? messages.reversed.map((m) => m.campaign).nonNulls.firstOrNull;

  String get topicTitle =>
      campaignTitle.isEmpty ? topic?.title ?? '' : campaignTitle;

  final Person person;
  final int unread;
  final bool online;
  final List<ChatMessage> messages;
}

enum NoticeKind { accepted, secured, message, money, revision, review, alert }

/// People and brands are round, Krietas and campaigns are square.
enum NoticeFace { round, square }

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
    this.id = '',
    this.face = NoticeFace.round,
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
    id: id,
    face: face,
  );

  final NoticeKind kind;
  final NoticeFace face;
  final String title, sub, photo, action, route, id;
  final bool unread, needsAction, today;
}

class Review {
  const Review(this.title, this.person, this.photo, this.stars, this.text);

  final String title, person, photo, text;
  final double stars;
}

enum Kyc { none, review, approved, declined }

class TrackedLink {
  const TrackedLink(
    this.place,
    this.use,
    this.stats, {
    this.name = '',
    this.id = '',
    this.url = '',
  });

  final String place, use, stats, name, id, url;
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

/// How a person's invitations are doing.
class Invites {
  const Invites({
    required this.link,
    required this.totals,
    this.open = true,
    this.closedText = '',
    this.earned = 0,
    this.ready = 0,
    this.waiting = 0,
    this.holdDays = 7,
    this.reward = 0,
    this.days = const [],
    this.places = const [],
    this.people = const [],
    this.links = const [],
  });

  Invites withLinks(List<TrackedLink> links) => Invites(
    link: link,
    totals: totals,
    open: open,
    closedText: closedText,
    earned: earned,
    ready: ready,
    waiting: waiting,
    holdDays: holdDays,
    reward: reward,
    days: days,
    places: places,
    people: people,
    links: links,
  );

  /// Without https://, or empty while inviting is closed.
  final String link;
  final bool open;
  final String closedText;

  /// Visits, joined, verified and badges of the last 30 days.
  final List<int> totals;
  final int earned, ready, waiting, holdDays;

  /// What one verified person brings in.
  final int reward;

  /// The same four, in up to ten groups of days from old to new.
  final List<List<int>> days;

  /// Place, visits, joined and verified.
  final List<(String, int, int, int)> places;

  /// Name, how far they are and what they brought in.
  final List<(String, String, int)> people;
  final List<TrackedLink> links;
}
